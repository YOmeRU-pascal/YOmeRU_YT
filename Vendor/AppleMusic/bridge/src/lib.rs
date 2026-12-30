//! The C interface YOmeRU YT calls to pair with the iPhone it runs on and add
//! one song to its Music library. Each call takes and returns JSON; the
//! returned string is freed with `yomeru_music_free`. Calls block: never make
//! one on the main thread.
use std::{
    collections::BTreeMap,
    ffi::{CStr, CString, c_char, c_void},
    fs,
    io::Write,
    net::{IpAddr, Ipv4Addr, Ipv6Addr},
    os::unix::fs::{DirBuilderExt, OpenOptionsExt},
    path::{Path, PathBuf},
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, Ordering},
    },
    time::{Duration, SystemTime, UNIX_EPOCH},
};

use anyhow::{Context, Result, anyhow, bail, ensure};
use idevice::remote_pairing::{PairableHost, PairableHostInfo, RpPairingFile, RpPairingSocket};
use rustunes::engine::{
    ArtistSettings, Config, DeviceConfig, Engine, Event, InitOutcome, InitRequest, PlanOptions,
    PullRequest, SelectionOptions, SyncOutcome, SyncRequest, tunnel,
};
use serde::Deserialize;
use serde_json::{Value, json};

/// Tells the app about progress: `kind` is a fixed word, `text` JSON or empty.
type Callback = extern "C" fn(context: *mut c_void, kind: *const c_char, text: *const c_char);

const HOST: &str = "YOmeRU YT";
/// Bound for each phase of one engine call.
const SECONDS: u64 = 300;
/// Bound for a whole call.
const TOTAL: Duration = Duration::from_secs(1200);
const PAIRING_WAIT: Duration = Duration::from_secs(300);
/// Bound for one connection, long enough to type the code.
const PAIRING_TRY: Duration = Duration::from_secs(120);
/// Connections one pairing attempt answers: the code stays the same.
const PAIRING_TRIES: usize = 5;

/// One call at a time: two would act on the same phone.
static BUSY: Mutex<()> = Mutex::new(());
static CANCELLED: Mutex<Option<Arc<AtomicBool>>> = Mutex::new(None);

#[derive(Clone, Copy)]
struct App {
    callback: Callback,
    context: *mut c_void,
}
// SAFETY: the app's callback may be called from any thread, and its context
// outlives the call (yomeru_music.h).
unsafe impl Send for App {}
unsafe impl Sync for App {}
impl App {
    fn tell(self, kind: &str, text: &str) {
        if let (Ok(kind), Ok(text)) = (CString::new(kind), CString::new(text)) {
            (self.callback)(self.context, kind.as_ptr(), text.as_ptr());
        }
    }
}

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case")]
enum Request {
    /// Wait for the user to pair from iOS Settings with `pin`.
    Pair { pairing: PathBuf, pin: String },
    /// Read-only: what the phone's library is.
    Check {
        pairing: PathBuf,
        state: PathBuf,
        address: Option<IpAddr>,
        /// Ports the phone announces its pairing service on.
        #[serde(default)]
        ports: Vec<u16>,
    },
    /// Add the one song in the directory `source`.
    Add {
        pairing: PathBuf,
        state: PathBuf,
        source: PathBuf,
        address: Option<IpAddr>,
        #[serde(default)]
        ports: Vec<u16>,
        /// The user agreed to prepare a phone no computer has synced.
        #[serde(default)]
        allow_init: bool,
        /// The user agreed to clear what another program left.
        #[serde(default)]
        allow_clear: bool,
    },
}

/// A refusal with a code the app has its own words for.
#[derive(Debug)]
struct Refusal(&'static str, String);
impl std::fmt::Display for Refusal {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(&self.1)
    }
}
impl std::error::Error for Refusal {}
fn refuse(code: &'static str, why: impl Into<String>) -> anyhow::Error {
    Refusal(code, why.into()).into()
}

/// # Safety
/// `request` is a NUL-terminated string; `context` stays valid until return.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn yomeru_music_run(
    request: *const c_char,
    callback: Callback,
    context: *mut c_void,
) -> *mut c_char {
    let request = if request.is_null() {
        String::new()
    } else {
        // SAFETY: the caller's promise.
        unsafe { CStr::from_ptr(request) }.to_string_lossy().into_owned()
    };
    let app = App { callback, context };
    // Its own thread: the engine's futures need more stack than an app thread
    // has, and a panic there ends only this call.
    let result = std::thread::Builder::new()
        .name("yomeru-music".into())
        .stack_size(32 << 20)
        .spawn(move || run(&request, app))
        .map_err(anyhow::Error::from)
        .and_then(|thread| {
            thread
                .join()
                .unwrap_or_else(|_| Err(refuse("internal", "the music engine stopped unexpectedly")))
        });
    let answer = result.unwrap_or_else(|error| json!({"code": code(&error), "message": format!("{error:#}")}));
    CString::new(answer.to_string().replace('\0', ""))
        .unwrap_or_default()
        .into_raw()
}

/// # Safety
/// `text` came from `yomeru_music_run` and is freed once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn yomeru_music_free(text: *mut c_char) {
    if !text.is_null() {
        // SAFETY: the caller's promise.
        drop(unsafe { CString::from_raw(text) });
    }
}

/// Ask the running call to stop at its next safe point.
#[unsafe(no_mangle)]
pub extern "C" fn yomeru_music_cancel() {
    if let Some(flag) = &*CANCELLED.lock().unwrap_or_else(|e| e.into_inner()) {
        flag.store(true, Ordering::Relaxed);
    }
}

fn code(error: &anyhow::Error) -> &'static str {
    if let Some(Refusal(code, _)) = error.downcast_ref::<Refusal>() {
        return code;
    }
    // The tunnel's contexts, wherever they are in the chain.
    let text = format!("{error:#}");
    if text.contains(tunnel::UNREACHABLE) {
        "unreachable"
    } else if text.contains(tunnel::UNPAIRED) {
        "unpaired"
    } else if text.contains("does not take Music from a computer") {
        "sync_library"
    } else {
        "failed"
    }
}

fn run(request: &str, app: App) -> Result<Value> {
    let request: Request = serde_json::from_str(request).context("reading the request")?;
    let _one = BUSY
        .try_lock()
        .or_else(|error| match error {
            // A call that panicked left nothing half-written here.
            std::sync::TryLockError::Poisoned(held) => Ok(held.into_inner()),
            std::sync::TryLockError::WouldBlock => {
                Err(refuse("busy", "another song is being added"))
            }
        })?;
    let cancelled = Arc::new(AtomicBool::new(false));
    *CANCELLED.lock().unwrap_or_else(|e| e.into_inner()) = Some(Arc::clone(&cancelled));
    let runtime = tokio::runtime::Builder::new_multi_thread()
        .worker_threads(3)
        .thread_stack_size(16 << 20)
        .enable_all()
        .build()?;
    let result = runtime.block_on(async {
        match request {
            Request::Pair { pairing, pin } => pair(&pairing, pin, &cancelled, app).await,
            Request::Check { pairing, state, address, ports } => {
                let phone = Phone::open(&pairing, &state, address, &ports, &cancelled, app).await?;
                let report = phone.inspect("check").await?;
                phone.engine.check_takes_music().await?;
                Ok(json!({"code": "ok", "readiness": report["readiness"], "device": report["device"]}))
            }
            Request::Add { pairing, state, source, address, ports, allow_init, allow_clear } => {
                let source = fs::canonicalize(source)?;
                let phone = Phone::open(&pairing, &state, address, &ports, &cancelled, app).await?;
                phone.add(&source, allow_init, allow_clear).await
            }
        }
    });
    *CANCELLED.lock().unwrap_or_else(|e| e.into_inner()) = None;
    runtime.shutdown_timeout(Duration::from_secs(2));
    result
}

async fn pair(path: &Path, pin: String, cancelled: &AtomicBool, app: App) -> Result<Value> {
    ensure!(
        pin.len() == 6 && pin.bytes().all(|b| b.is_ascii_digit()),
        "the pairing code must be six digits"
    );
    let mut host = PairableHostInfo::generate(HOST, "Mac17,7");
    host.setup_pin = Some(pin);
    let file = RpPairingFile::generate(HOST);
    // Takes IPv4 too: Settings may use any address this iPhone announces.
    let listener = tokio::net::TcpListener::bind((Ipv6Addr::UNSPECIFIED, 0)).await?;
    let records: serde_json::Map<_, _> = host
        .mdns_txt_records(&file.identifier)
        .into_iter()
        .map(|(key, value)| (key, value.into()))
        .collect();
    app.tell(
        "advertise",
        &json!({"id": file.identifier, "port": listener.local_addr()?.port(), "txt": records})
            .to_string(),
    );
    let wait = async {
        let mut last = None;
        for _ in 0..PAIRING_TRIES {
            let (stream, _) = listener.accept().await?;
            app.tell("connected", "");
            let mut attempt = PairableHost::new(RpPairingSocket::new_device(stream), host.clone());
            let mut paired = file.clone();
            let error = match tokio::time::timeout(
                PAIRING_TRY,
                attempt.accept(&mut paired, |_| async {}),
            )
            .await
            {
                Ok(Ok(_)) => return Ok(paired),
                Ok(Err(error)) => error.to_string(),
                Err(_) => "the connection went quiet".to_owned(),
            };
            app.tell("retry", &error);
            last = Some(error);
        }
        Err(refuse(
            "pairing_failed",
            last.unwrap_or_default(),
        ))
    };
    let stopped = async {
        while !cancelled.load(Ordering::Relaxed) {
            tokio::time::sleep(Duration::from_millis(200)).await;
        }
    };
    let paired = tokio::select! {
        result = tokio::time::timeout(PAIRING_WAIT, wait) =>
            result.map_err(|_| refuse("pairing_timeout", "no pairing was started in Settings"))??,
        () = stopped => bail!(refuse("cancelled", "pairing cancelled")),
    };
    save_private(path, &paired.to_bytes())?;
    Ok(json!({"code": "ok"}))
}

/// Replace the private file at `path` whole.
fn save_private(path: &Path, bytes: &[u8]) -> Result<()> {
    let directory = path.parent().context("the pairing file needs a directory")?;
    private_directory(directory)?;
    let part = path.with_extension("part");
    let _ = fs::remove_file(&part);
    let mut file = fs::OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&part)?;
    file.write_all(bytes)?;
    file.sync_all()?;
    fs::rename(&part, path)?;
    Ok(())
}
fn private_directory(path: &Path) -> Result<()> {
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(path)
        .with_context(|| format!("creating {}", path.display()))
}

struct Phone {
    engine: Engine,
    state: PathBuf,
    app: App,
    /// The reasons the last sync gave for sending nothing.
    held: Arc<Mutex<Vec<(String, String)>>>,
    cancelled: Arc<AtomicBool>,
    _awake: Option<tunnel::Held>,
}
impl Phone {
    async fn open(
        pairing: &Path,
        state: &Path,
        address: Option<IpAddr>,
        ports: &[u16],
        cancelled: &Arc<AtomicBool>,
        app: App,
    ) -> Result<Self> {
        if !pairing.is_file() {
            return Err(refuse("unpaired", "not paired yet"));
        }
        private_directory(state)?;
        // One spelling everywhere: the engine compares paths it resolved itself.
        let state = fs::canonicalize(state)?;
        app.tell("connecting", "");
        let address = address.unwrap_or(IpAddr::V4(Ipv4Addr::new(10, 7, 0, 1)));
        let tunnel = tunnel::Tunnel::open(address, ports, pairing).await?;
        // Only helps a long transfer: a phone that does not answer it in time
        // goes on without.
        let awake = tokio::time::timeout(Duration::from_secs(20), tunnel.hold())
            .await
            .ok();
        let held = Arc::new(Mutex::new(Vec::new()));
        let seen = Arc::clone(&held);
        let engine = Engine::new(
            Config {
                device: DeviceConfig::default().over_tunnel(tunnel.clone()),
                deadline: Some(tokio::time::Instant::now() + TOTAL),
                cancelled: Arc::clone(cancelled),
                artists: || Ok(ArtistSettings::default()),
            },
            move |event| {
                match event {
                    Event::ReadingDeviceSnapshot => app.tell("reading", ""),
                    Event::AdditionStarted { .. } => app.tell("sending", ""),
                    Event::AudioInsertionVerified => app.tell("verifying", ""),
                    Event::SyncBlocked(holds) => {
                        *seen.lock().unwrap_or_else(|e| e.into_inner()) = holds
                            .holds
                            .iter()
                            .map(|hold| (hold.code.clone(), hold.reason.clone()))
                            .collect();
                    }
                    _ => {}
                }
                Ok(())
            },
        );
        Ok(Self {
            engine,
            state,
            app,
            held,
            cancelled: Arc::clone(cancelled),
            _awake: awake,
        })
    }

    /// Read-only inspection. Its copy of the phone's music database stays in
    /// `backups`: the first one ever and the latest few.
    async fn inspect(&self, label: &str) -> Result<Value> {
        self.app.tell("checking", "");
        let backups = self.state.join("backups");
        private_directory(&backups)?;
        let now = SystemTime::now().duration_since(UNIX_EPOCH)?.as_nanos();
        let report = self
            .engine
            .check_device(&self.state, &backups.join(format!("{now:020}-{label}")))
            .await?;
        prune_backups(&backups);
        Ok(report)
    }

    async fn add(&self, source: &Path, allow_init: bool, allow_clear: bool) -> Result<Value> {
        let before = self.inspect("before").await?;
        // Without a list to compare with afterwards, nothing is written.
        let songs_before = songs(&before)
            .ok_or_else(|| refuse("library_state", "the iPhone's songs could not be listed"))?;
        // The list from before a run that was cut short, so nothing it lost
        // goes unnoticed. Reported once: the owner may have deleted a song.
        let baseline = self.state.join("songs-before.json");
        if baseline.try_exists()? {
            let saved: Songs = serde_json::from_slice(&fs::read(&baseline)?)
                .context("reading the saved song list")?;
            let lost = lost(&saved, &songs_before);
            let _ = fs::remove_file(&baseline);
            if !lost.is_empty() {
                return Err(refuse(
                    "shrank",
                    format!("{} songs missing: {}", lost.len(), lost.join(", ")),
                ));
            }
        }
        let result = self
            .change(source, before, &songs_before, &baseline, allow_init, allow_clear)
            .await;
        if matches!(baseline.try_exists(), Ok(false)) {
            return result;
        }
        // Whatever stopped it, the iPhone may have been written to.
        let failed = result.as_ref().err().map(|e| format!("{e:#}\n"));
        let compared = self
            .compare("after", &songs_before, &failed.unwrap_or_default())
            .await;
        let unchecked = compared.as_ref().is_err_and(|error| {
            error
                .downcast_ref::<Refusal>()
                .is_some_and(|refusal| refusal.0 == "unchecked")
        });
        if !unchecked {
            let _ = fs::remove_file(&baseline);
        }
        let after = songs(&compared?).unwrap_or_default();
        result.map_err(|error| {
            // A step after the transfer failed: sending again would double it.
            if after.keys().any(|number| !songs_before.contains_key(number)) {
                return refuse("unchecked", format!("{error:#}"));
            }
            error
        })
    }

    /// The part of `add` that writes to the phone. Saves `songs_before` at
    /// `baseline` before the first write.
    async fn change(
        &self,
        source: &Path,
        mut before: Value,
        songs_before: &Songs,
        baseline: &Path,
        allow_init: bool,
        allow_clear: bool,
    ) -> Result<Value> {
        let save = || save_private(baseline, &serde_json::to_vec(songs_before)?);
        // A sync asks this itself; clearing files must not come before it.
        if before["readiness"]["state"] != "synced" {
            self.engine.check_takes_music().await?;
        }
        if before["readiness"]["state"] == "unclear"
            && before["clearable"].as_array().is_some_and(|files| !files.is_empty())
        {
            if !allow_clear {
                return Ok(json!({"code": "needs_clear", "songs": songs_before.len()}));
            }
            save()?;
            self.app.tell("clearing", "");
            let now = SystemTime::now().duration_since(UNIX_EPOCH)?.as_nanos();
            let (kept, traces) = (self.state.join("leftovers"), self.state.join("clearing"));
            private_directory(&kept)?;
            private_directory(&traces)?;
            self.engine
                .clear_leftovers(&traces.join(now.to_string()), &kept.join(now.to_string()))
                .await?;
            before = self.compare("cleared", songs_before, "").await?;
        }
        let readiness = &before["readiness"];
        let ours = readiness["initialised_by_rustunes"] == true;
        match readiness["state"].as_str().unwrap_or_default() {
            "synced" => {}
            "interrupted_sync" if ours => {}
            "interrupted_sync" => {
                return Err(refuse(
                    "interrupted",
                    "another program's music sync did not finish on this iPhone",
                ));
            }
            "never_synced" | "init_unfinished" => {
                if !allow_init {
                    return Ok(json!({"code": "needs_init", "songs": songs_before.len()}));
                }
                save()?;
                self.app.tell("preparing", "");
                let outcome = self
                    .engine
                    .init(
                        InitRequest {
                            state: &self.state,
                            host_name: HOST,
                            dry_run: false,
                            seconds: SECONDS,
                        },
                        &mut |_| Ok(!self.cancelled.load(Ordering::Relaxed)),
                    )
                    .await?;
                self.compare("prepared", songs_before, "").await?;
                if let InitOutcome::Initialised { playlist: false, .. } = outcome {
                    return Err(refuse(
                        "sync_library",
                        "the iPhone ignores songs from a computer while Sync Library is on",
                    ));
                }
            }
            other => {
                return Err(refuse(
                    "library_state",
                    format!("the iPhone's music library is {other}: {readiness}"),
                ));
            }
        }
        // A library another program synced has no record here yet.
        let recorded = self.state.join("recorded");
        if !ours && readiness["state"] == "synced" && !recorded.exists() {
            self.record().await?;
            fs::write(&recorded, b"")?;
        }
        save()?;
        let mut result = self.sync(source).await;
        // Only a sync that was held, which sent nothing, is tried again.
        let stale = matches!(&result, Ok(None))
            && self
                .held()
                .iter()
                .any(|(_, reason)| reason.contains("`rustunes pull`"));
        if stale {
            self.record().await?;
            result = self.sync(source).await;
        }
        let Some(answer) = result? else {
            let reasons: Vec<_> = self
                .held()
                .into_iter()
                .map(|(code, reason)| format!("{code}: {reason}"))
                .collect();
            return Err(refuse("held", reasons.join("\n")));
        };
        let _ = rustunes::engine::prune_runs(&self.state);
        Ok(answer)
    }

    /// Inspect the phone and refuse when a song of `songs_before` is gone.
    async fn compare(&self, label: &str, songs_before: &Songs, failed: &str) -> Result<Value> {
        let unchecked = |error| refuse("unchecked", format!("{failed}{error:#}"));
        let report = self.inspect(label).await.map_err(unchecked)?;
        let after = songs(&report)
            .context("the iPhone's songs could not be listed")
            .map_err(unchecked)?;
        let lost = lost(songs_before, &after);
        if !lost.is_empty() {
            return Err(refuse(
                "shrank",
                format!("{failed}{} songs missing: {}", lost.len(), lost.join(", ")),
            ));
        }
        Ok(report)
    }

    fn held(&self) -> Vec<(String, String)> {
        self.held.lock().unwrap_or_else(|e| e.into_inner()).clone()
    }

    /// Bring the local record of the phone's songs up to date. Reads the phone
    /// only.
    async fn record(&self) -> Result<()> {
        self.app.tell("reading", "");
        self.engine
            .pull(PullRequest {
                state: &self.state,
                library: None,
                recursive: false,
                dry_run: false,
                seconds: SECONDS,
                tracks_into: None,
            })
            .await
            .map(|_| ())
    }

    /// Add what `source` holds; `None` when nothing was sent and `held` says
    /// why. Removes and edits nothing: no removals, no file clean-up, add-only.
    async fn sync(&self, source: &Path) -> Result<Option<Value>> {
        self.held.lock().unwrap_or_else(|e| e.into_inner()).clear();
        let result = self
            .engine
            .sync(SyncRequest {
                source,
                state: &self.state,
                snapshot: None,
                journal: None,
                selection: &SelectionOptions::default(),
                host_name: HOST,
                dry_run: false,
                seconds: SECONDS,
                add_only: true,
                batch_size: 1,
                plan_options: &PlanOptions::default(),
                pinned: None,
                library: None,
                removals: &[],
                leftover_files: None,
            })
            .await?;
        if result.outcome != SyncOutcome::Completed {
            return Ok(None);
        }
        if let Some(skipped) = result.skipped.first() {
            return Err(refuse(
                "skipped",
                format!("{}: {} ({})", skipped.code, skipped.reason, skipped.detail),
            ));
        }
        ensure!(result.sent_all(), anyhow!("part of the song was not sent"));
        Ok(Some(json!({"code": "ok", "cover_left_out": result.covers_left_out})))
    }
}

type Songs = BTreeMap<i64, String>;

/// The phone's songs in a device report, by number.
fn songs(report: &Value) -> Option<Songs> {
    serde_json::from_value::<Vec<(i64, String)>>(report["database"]["songs"].clone())
        .ok()
        .map(|songs| songs.into_iter().collect())
}
/// The titles of the songs `before` holds that `after` does not hold as they
/// were.
fn lost<'a>(before: &'a Songs, after: &Songs) -> Vec<&'a str> {
    before
        .iter()
        .filter(|(number, title)| after.get(number) != Some(title))
        .map(|(_, title)| title.as_str())
        .collect()
}

#[cfg(test)]
#[test]
fn a_replaced_song_counts_as_lost() {
    let list = |rows: &[(i64, &str)]| rows.iter().map(|(n, t)| (*n, (*t).to_owned())).collect();
    let before: Songs = list(&[(1, "a"), (2, "b")]);
    assert!(lost(&before, &list(&[(1, "a"), (2, "b"), (3, "c")])).is_empty());
    assert_eq!(lost(&before, &list(&[(1, "a"), (3, "c")])), ["b"]);
    assert_eq!(lost(&before, &list(&[(1, "a"), (2, "c")])), ["b"]);
}

fn prune_backups(directory: &Path) {
    const LATEST: usize = 4;
    let Ok(entries) = fs::read_dir(directory) else {
        return;
    };
    let mut names: Vec<_> = entries.flatten().map(|entry| entry.path()).collect();
    names.sort();
    // The first is the library as it was before the first song: kept.
    if names.len() > LATEST + 1 {
        for old in &names[1..names.len() - LATEST] {
            let _ = fs::remove_dir_all(old);
        }
    }
}
