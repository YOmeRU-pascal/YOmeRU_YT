#import "AppleMusicExport.h"
#import "DownloadLog.h"
#import "../../Runtime/Localization.h"
#import "../../Runtime/Preferences.h"
#import "../../UI/Notice.h"
#import "../../YTKACE.h"
#import "yomeru_music.h"

#import <AVFoundation/AVFoundation.h>

// iOS has no public way to add a song to Music, so this talks to the same sync
// service a computer uses, over the iPhone's own pairing and a loopback VPN.

typedef void (^YTKACEMusicAnswer)(NSDictionary *answer);

@interface YTKACEAppleMusic : NSObject <NSNetServiceDelegate, NSNetServiceBrowserDelegate>
@property(nonatomic, strong) NSMutableArray<NSURL *> *queue;
@property(nonatomic, assign) NSUInteger added;
@property(nonatomic, assign) BOOL running;
// The user agreed to prepare the library, for the song being added only.
@property(nonatomic, assign) BOOL mayPrepare;
@property(nonatomic, assign) BOOL mayClear;
@property(nonatomic, copy) YTKACEPresenterProvider presenter;
@property(nonatomic, strong) NSNetService *service;
@property(nonatomic, strong) NSNetServiceBrowser *browser;
@property(nonatomic, strong) NSMutableArray<NSNetService *> *announced;
@property(nonatomic, strong) AVAudioPlayer *silence;
@property(nonatomic, copy) AVAudioSessionCategory previousCategory;
@property(nonatomic, copy) AVAudioSessionMode previousMode;
@property(nonatomic, assign) AVAudioSessionCategoryOptions previousOptions;
@property(nonatomic, strong) UIAlertController *codeAlert;
@property(nonatomic, copy) NSDictionary *record;
@property(nonatomic, strong) NSNetServiceBrowser *ownBrowser;
@property(nonatomic, strong) NSTimer *pairingTimer;
@property(nonatomic, strong) NSDate *lastTick;
@property(nonatomic, assign) NSUInteger ticks;
@property(nonatomic, assign) BOOL published;
@property(nonatomic, assign) BOOL seen;
@property(nonatomic, assign) BOOL cancelledPairing;
+ (instancetype)shared;
- (void)progress:(NSString *)kind text:(NSString *)text;
@end

static void YTKACEMusicProgress(__unused void *context, const char *kind, const char *text) {
    NSString *kindText = @(kind) ?: @"";
    NSString *value = @(text) ?: @"";
    dispatch_async(dispatch_get_main_queue(), ^{
        [YTKACEAppleMusic.shared progress:kindText text:value];
    });
}

static NSURL *YTKACEMusicDirectory(void) {
    NSURL *url = [YTKACEApplicationSupportDirectory()
        URLByAppendingPathComponent:@"AppleMusic" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:url withIntermediateDirectories:YES
        attributes:@{NSFilePosixPermissions: @0700} error:nil];
    // It holds the pairing key: never in a backup.
    [url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    return url;
}

static NSString *YTKACEMusicPath(NSString *name) {
    return [YTKACEMusicDirectory() URLByAppendingPathComponent:name].path;
}

// One second of 8-bit silence, looped: keeps the app running while the user is
// in Settings.
static NSData *YTKACESilentWave(void) {
    const uint32_t rate = 8000;
    struct __attribute__((packed)) {
        char riff[4]; uint32_t size; char wave[4]; char fmt[4]; uint32_t fmtSize;
        uint16_t format, channels; uint32_t rate, bytes; uint16_t align, bits;
        char data[4]; uint32_t dataSize;
    } header = {{'R','I','F','F'}, 36 + rate, {'W','A','V','E'}, {'f','m','t',' '}, 16,
                1, 1, rate, rate, 1, 8, {'d','a','t','a'}, rate};
    NSMutableData *wave = [NSMutableData dataWithBytes:&header length:sizeof(header)];
    NSMutableData *body = [NSMutableData dataWithLength:rate];
    memset(body.mutableBytes, 0x80, rate);
    [wave appendData:body];
    return wave;
}

@implementation YTKACEAppleMusic

+ (instancetype)shared {
    static YTKACEAppleMusic *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        shared = [self new];
        shared.queue = [NSMutableArray array];
    });
    return shared;
}

- (void)run:(NSDictionary *)request then:(YTKACEMusicAnswer)then {
    UIApplication *app = UIApplication.sharedApplication;
    const BOOL pairing = [request[@"op"] isEqual:@"pair"];
    __block UIBackgroundTaskIdentifier task = UIBackgroundTaskInvalid;
    dispatch_block_t endTask = ^{
        if (task == UIBackgroundTaskInvalid) return;
        [app endBackgroundTask:task];
        task = UIBackgroundTaskInvalid;
    };
    task = [app beginBackgroundTaskWithName:@"AppleMusic" expirationHandler:^{
        // Stop at a safe point rather than be frozen in the middle of a transfer.
        if (!pairing) yomeru_music_cancel();
        endTask();
    }];
    NSData *body = [NSJSONSerialization dataWithJSONObject:request options:0 error:nil];
    NSString *json = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        char *raw = yomeru_music_run(json.UTF8String, YTKACEMusicProgress, NULL);
        NSData *data = [NSData dataWithBytes:raw length:strlen(raw)];
        yomeru_music_free(raw);
        id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSDictionary *answer = [value isKindOfClass:NSDictionary.class] ? value
                                                                       : @{@"code": @"internal"};
        dispatch_async(dispatch_get_main_queue(), ^{
            YTKACEDownloadLog(@"music", @"%@ code=%@ %@", request[@"op"], answer[@"code"],
                answer[@"message"] ?: @"");
            then(answer);
            endTask();
        });
    });
}

// As run:then:, and once more on the ports the iPhone announces its pairing
// service on when it does not answer on the usual one.
- (void)runFindingPort:(NSDictionary *)request then:(YTKACEMusicAnswer)then {
    [self run:request then:^(NSDictionary *answer) {
        if (![answer[@"code"] isEqual:@"unreachable"]) {
            then(answer);
            return;
        }
        self.announced = [NSMutableArray array];
        self.browser = [NSNetServiceBrowser new];
        self.browser.delegate = self;
        [self.browser searchForServicesOfType:@"_remotepairing._tcp." inDomain:@""];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
                       dispatch_get_main_queue(), ^{
            [self.browser stop];
            self.browser = nil;
            NSMutableOrderedSet<NSNumber *> *ports = [NSMutableOrderedSet orderedSet];
            for (NSNetService *service in self.announced) {
                [service stop];
                if (service.port > 0) [ports addObject:@(service.port)];
            }
            self.announced = nil;
            if (ports.count == 0) {
                then(answer);
                return;
            }
            NSMutableDictionary *again = [request mutableCopy];
            again[@"ports"] = ports.array;
            [self run:again then:then];
        });
    }];
}

- (void)netServiceBrowser:(NSNetServiceBrowser *)browser
           didFindService:(NSNetService *)service
               moreComing:(__unused BOOL)moreComing {
    if (browser == self.ownBrowser) {
        if (self.seen || ![service.name isEqualToString:self.record[@"id"]]) return;
        YTKACEDownloadLog(@"music", @"announcement seen on the network");
        self.seen = YES;
        [self stopLooking];
        if (![self present:self.codeAlert]) {
            self.cancelledPairing = YES;
            yomeru_music_cancel();
        }
        return;
    }
    [self.announced addObject:service];
    [service resolveWithTimeout:4.0];
}

- (void)progress:(NSString *)kind text:(NSString *)text {
    if ([kind isEqualToString:@"advertise"]) {
        [self advertise:text];
        return;
    }
    YTKACEDownloadLog(@"music", @"progress %@ %@", kind, text);
    if ([kind isEqualToString:@"sending"]) {
        YTKACEShowNotice(YTKACELocalized(@"Sending to Apple Music. Keep YouTube open."));
    }
}

- (UIAlertController *)alert:(NSString *)title message:(NSString *)message {
    return [UIAlertController alertControllerWithTitle:YTKACELocalized(title) message:message
                                        preferredStyle:UIAlertControllerStyleAlert];
}

// NO when there is nowhere to show it; the queue has ended then.
- (BOOL)present:(UIAlertController *)alert {
    UIViewController *top = self.presenter == nil ? nil : self.presenter();
    if (top.viewIfLoaded.window == nil) {
        // The page that asked may be gone by now.
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *window in ((UIWindowScene *)scene).windows) {
                if (window.isKeyWindow) top = window.rootViewController;
            }
        }
    }
    while (top.presentedViewController != nil &&
           !top.presentedViewController.isBeingDismissed) top = top.presentedViewController;
    if (top.viewIfLoaded.window == nil) {
        YTKACEShowNotice(alert.message ?: alert.title);
        [self stopQueue];
        return NO;
    }
    if (top.presentedViewController != nil) {
        // Still closing: UIKit would drop the alert without a word.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2),
                       dispatch_get_main_queue(), ^{ [self present:alert]; });
        return YES;
    }
    [top presentViewController:alert animated:YES completion:nil];
    return YES;
}

// Ends the queue; its files are all still in the YTKACE library.
- (void)stopQueue {
    [self.queue removeAllObjects];
    self.added = 0;
    self.mayPrepare = self.mayClear = NO;
    self.running = NO;
}

#pragma mark - Pairing

- (void)advertise:(NSString *)text {
    if (self.cancelledPairing) return;
    self.record = [NSJSONSerialization
        JSONObjectWithData:[text dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    [self publish];
    [self look];
}

- (void)publish {
    NSDictionary *record = self.record;
    self.published = NO;
    self.service.delegate = nil;
    [self.service stop];
    NSMutableDictionary<NSString *, NSData *> *values = [NSMutableDictionary dictionary];
    [record[@"txt"] enumerateKeysAndObjectsUsingBlock:^(NSString *key, NSString *value,
                                                        __unused BOOL *stop) {
        values[key] = [value dataUsingEncoding:NSUTF8StringEncoding];
    }];
    self.service = [[NSNetService alloc] initWithDomain:@""
        type:@"_remotepairing-pairable-host._tcp." name:record[@"id"]
        port:[record[@"port"] intValue]];
    self.service.delegate = self;
    [self.service setTXTRecordData:[NSNetService dataFromTXTRecordDictionary:values]];
    [self.service publish];
}

// Without local network access iOS announces nothing, so the code is shown
// only once the announcement can be found on the network.
- (void)look {
    [self stopLooking];
    self.ownBrowser = [NSNetServiceBrowser new];
    self.ownBrowser.delegate = self;
    [self.ownBrowser searchForServicesOfType:@"_remotepairing-pairable-host._tcp." inDomain:@""];
}

- (void)stopLooking {
    self.ownBrowser.delegate = nil;
    [self.ownBrowser stop];
    self.ownBrowser = nil;
}

- (void)netServiceDidPublish:(__unused NSNetService *)sender {
    self.published = YES;
    YTKACEDownloadLog(@"music", @"announced");
}

- (void)netServiceBrowser:(__unused NSNetServiceBrowser *)browser
             didNotSearch:(NSDictionary<NSString *, NSNumber *> *)error {
    YTKACEDownloadLog(@"music", @"browse failed %@", error);
}

// Every two seconds while pairing.
- (void)pairingTick {
    const NSTimeInterval gap = -self.lastTick.timeIntervalSinceNow;
    if (gap > 6) YTKACEDownloadLog(@"music", @"iOS had paused the app for %.0f s", gap);
    self.lastTick = NSDate.date;
    if (!self.silence.playing) {
        // YouTube may let go of the audio when it leaves the screen.
        AVAudioSession *session = AVAudioSession.sharedInstance;
        [session setCategory:AVAudioSessionCategoryPlayback
                 withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
        [session setActive:YES error:nil];
        const BOOL playing = [self.silence play];
        YTKACEDownloadLog(@"music", @"keep-alive restarted=%d", playing);
    }
    // Not active: iOS is asking about the local network.
    if (self.seen || self.record == nil ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    self.ticks++;
    if (self.ticks >= 15) {
        yomeru_music_cancel();
    } else if (self.ticks % 3 == 0) {
        if (!self.published) [self publish];
        [self look];
    }
}

- (void)netService:(__unused NSNetService *)sender
     didNotPublish:(NSDictionary<NSString *, NSNumber *> *)error {
    YTKACEDownloadLog(@"music", @"advertise failed %@", error);
}

- (void)keepAlive:(BOOL)on {
    AVAudioSession *session = AVAudioSession.sharedInstance;
    if (on) {
        self.previousCategory = session.category;
        self.previousMode = session.mode;
        self.previousOptions = session.categoryOptions;
        [session setCategory:AVAudioSessionCategoryPlayback
                 withOptions:AVAudioSessionCategoryOptionMixWithOthers error:nil];
        [session setActive:YES error:nil];
        self.silence = [[AVAudioPlayer alloc] initWithData:YTKACESilentWave() error:nil];
        self.silence.numberOfLoops = -1;
        [self.silence play];
        self.lastTick = NSDate.date;
        self.pairingTimer = [NSTimer scheduledTimerWithTimeInterval:2 target:self
            selector:@selector(pairingTick) userInfo:nil repeats:YES];
    } else if (self.previousCategory != nil) {
        [self.pairingTimer invalidate];
        self.pairingTimer = nil;
        [self.silence stop];
        self.silence = nil;
        [session setCategory:self.previousCategory mode:self.previousMode
                     options:self.previousOptions error:nil];
        self.previousCategory = nil;
    }
}

- (void)pairThen:(void (^)(BOOL paired))then {
    UIAlertController *intro = [self alert:@"Apple Music Setup"
        message:YTKACELocalized(@"Done once, without a computer. Before you start:\n\n1. Turn Wi-Fi on.\n2. Turn on the loopback VPN you use for SideStore or LiveContainer.\n\niOS may ask for local network access: allow it.\n\nBefore connecting this iPhone to a computer, turn off automatic syncing in iTunes or Apple Devices and do not sync music there or in 3uTools: it can remove songs from this iPhone.")];
    [intro addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) { then(NO); }]];
    [intro addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Continue")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            [self showCodeThen:then];
        }]];
    [self present:intro];
}

- (void)showCodeThen:(void (^)(BOOL paired))then {
    NSString *code = [NSString stringWithFormat:@"%u", 100000 + arc4random_uniform(900000)];
    self.cancelledPairing = NO;
    UIAlertController *alert = [self alert:@"Your code"
        message:[NSString stringWithFormat:YTKACELocalized(@"%@\n\nRemember this code. Leave YouTube open and go to Settings > Privacy & Security > Developer Mode, tap Pair with YOmeRU YT at the bottom and type it. Then come back here.\n\nIf it is not listed, go back from the Developer Mode page and open it again."), code]];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) {
            self.cancelledPairing = YES;
            yomeru_music_cancel();
        }]];
    // Shown by netServiceBrowser:didFindService:moreComing:.
    self.codeAlert = alert;
    self.record = nil;
    self.seen = NO;
    self.ticks = 0;
    YTKACEShowNotice(YTKACELocalized(@"Preparing to pair…"));
    [self keepAlive:YES];
    [self run:@{@"op": @"pair", @"pairing": YTKACEMusicPath(@"pairing.plist"), @"pin": code}
         then:^(NSDictionary *answer) {
        [self stopLooking];
        [self.service stop];
        self.service = nil;
        [self keepAlive:NO];
        UIAlertController *codeAlert = self.codeAlert;
        self.codeAlert = nil;
        const BOOL paired = [answer[@"code"] isEqual:@"ok"];
        dispatch_block_t done = ^{
            if (paired || self.cancelledPairing) then(paired);
            else [self showFailure:answer retry:^{ [self showCodeThen:then]; }];
        };
        if (codeAlert.presentingViewController != nil) {
            [codeAlert dismissViewControllerAnimated:YES completion:done];
        } else {
            done();
        }
    }];
}

- (void)setUp {
    self.running = YES;
    if ([NSFileManager.defaultManager fileExistsAtPath:YTKACEMusicPath(@"pairing.plist")]) {
        [self test];
        return;
    }
    [self pair];
}

- (void)pair {
    [self pairThen:^(BOOL paired) {
        if (!paired) {
            [self stopQueue];
            return;
        }
        [self test];
    }];
}

// Notices are lost while the user is still in Settings, so this uses alerts.
- (void)test {
    self.cancelledPairing = NO;
    UIAlertController *testing = [self alert:@"Apple Music"
        message:YTKACELocalized(@"Testing the connection…")];
    [testing addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) {
            self.cancelledPairing = YES;
            yomeru_music_cancel();
        }]];
    if (![self present:testing]) return;
    [self runFindingPort:@{@"op": @"check", @"pairing": YTKACEMusicPath(@"pairing.plist"),
                @"state": YTKACEMusicPath(@"state")}
         then:^(NSDictionary *answer) {
        dispatch_block_t done = ^{
            if (self.cancelledPairing) {
                [self stopQueue];
            } else if (![answer[@"code"] isEqual:@"ok"]) {
                [self showFailure:answer retry:^{
                    if ([answer[@"code"] isEqual:@"unpaired"]) [self pair];
                    else [self test];
                }];
            } else {
                UIAlertController *ready = [self alert:@"Apple Music"
                    message:YTKACELocalized(@"The connection works. You can send audio to Apple Music; the first song may ask to prepare the library.")];
                [ready addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK")
                    style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                        [self next];
                    }]];
                [self present:ready];
            }
        };
        if (testing.presentingViewController != nil && !testing.isBeingDismissed) {
            [testing dismissViewControllerAnimated:YES completion:done];
        } else {
            done();
        }
    }];
}

#pragma mark - Songs

- (void)next {
    NSURL *url = self.queue.firstObject;
    if (url == nil) {
        if (self.added != 0) YTKACEShowNotice(YTKACELocalized(@"Added to Apple Music"));
        self.added = 0;
        self.running = NO;
        return;
    }
    self.running = YES;
    if (![NSFileManager.defaultManager fileExistsAtPath:YTKACEMusicPath(@"pairing.plist")]) {
        [self setUp];
        return;
    }
    // The engine sends what one directory holds, so the song gets its own.
    NSFileManager *manager = NSFileManager.defaultManager;
    NSURL *outgoing = [YTKACEMusicDirectory() URLByAppendingPathComponent:@"outgoing"
                                                             isDirectory:YES];
    [manager removeItemAtURL:outgoing error:nil];
    NSURL *copy = [outgoing URLByAppendingPathComponent:
        [@"song." stringByAppendingString:url.pathExtension.lowercaseString]];
    NSError *error = nil;
    // Fails when an older song could not be cleared, which would go along.
    if (![manager createDirectoryAtURL:outgoing withIntermediateDirectories:NO
            attributes:@{NSFilePosixPermissions: @0700} error:&error] ||
        ![manager copyItemAtURL:url toURL:copy error:&error]) {
        [self showFailure:@{@"code": @"failed", @"message": error.localizedDescription ?: @""}
                    retry:nil];
        return;
    }
    YTKACEShowNotice(YTKACELocalized(@"Adding to Apple Music…"));
    [self runFindingPort:@{@"op": @"add", @"pairing": YTKACEMusicPath(@"pairing.plist"),
                @"state": YTKACEMusicPath(@"state"), @"source": outgoing.path,
                @"allow_init": @(self.mayPrepare), @"allow_clear": @(self.mayClear)}
         then:^(NSDictionary *answer) {
        [manager removeItemAtURL:outgoing error:nil];
        // Agreed to for the files found then, not for later ones.
        self.mayClear = NO;
        NSString *code = answer[@"code"];
        if ([code isEqualToString:@"ok"]) {
            self.added++;
            self.mayPrepare = self.mayClear = NO;
            [self.queue removeObjectAtIndex:0];
            [self next];
        } else if ([code isEqualToString:@"needs_init"]) {
            [self askToPrepare:[answer[@"songs"] unsignedIntegerValue] clearing:NO];
        } else if ([code isEqualToString:@"needs_clear"]) {
            [self askToPrepare:[answer[@"songs"] unsignedIntegerValue] clearing:YES];
        } else {
            [self showFailure:answer retry:^{
                if ([code isEqualToString:@"unpaired"]) [self pair];
                else [self next];
            }];
        }
    }];
}

- (void)askToPrepare:(NSUInteger)songs clearing:(BOOL)clearing {
    NSString *message = clearing
        ? YTKACELocalized(@"Another program, such as 3uTools, left unfinished music sync files on this iPhone.\n\nYOmeRU YT keeps a copy of them, removes them from the sync folders, then writes the sync files a computer would write the first time. Disconnect the iPhone from the computer first.\n\nSongs in Music now: %lu. No song file is touched, and YOmeRU YT checks each song after every step, but this could not be tested on every iPhone. Have a backup of songs and ringtones you cannot download again.")
        : YTKACELocalized(@"No computer has synced music to this iPhone yet. YOmeRU YT writes the sync files a computer would write the first time.\n\nSongs in Music now: %lu. This step is not meant to touch them, and YOmeRU YT checks each one afterwards, but it could not be tested on every iPhone. Have a backup of songs you cannot download again.");
    UIAlertController *alert = [self alert:@"Prepare the Music library?"
        message:[NSString stringWithFormat:message, (unsigned long)songs]];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) {
            [self stopQueue];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Prepare")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            self.mayPrepare = YES;
            self.mayClear = clearing;
            [self next];
        }]];
    [self present:alert];
}

- (void)showFailure:(NSDictionary *)answer retry:(dispatch_block_t)retry {
    NSDictionary<NSString *, NSString *> *reasons = @{
        @"unreachable": @"The iPhone could not reach itself. Turn on Wi-Fi and the loopback VPN, then try again.",
        @"unpaired": @"This iPhone is not paired with YOmeRU YT any more. Pair it again.",
        @"pairing_failed": @"Pairing failed. Check the code and try again.",
        @"pairing_timeout": @"No pairing was started in Settings.",
        @"cancelled": @"YOmeRU YT could not be seen on the local network. Go to Settings > Privacy & Security > Local Network and turn on LiveContainer (or YouTube). If it is already on, turn it off and on, restart the iPhone and try again.",
        @"sync_library": @"Music accepts no songs from outside while Sync Library is on. Turning it off in Settings > Apps > Music also removes Apple Music downloads from this iPhone, so decide first.",
        @"interrupted": @"Another program's music sync did not finish on this iPhone. Nothing was sent.",
        @"library_state": @"The state of the Music library is not one YOmeRU YT can safely write to. Nothing was sent.",
        @"held": @"The song was held back. Nothing was sent.",
        @"skipped": @"The song was not suitable. Nothing was sent.",
        @"shrank": @"The Music library has fewer songs than before. Do not add more songs; send the log.",
        @"unchecked": @"The Music library could not be checked afterwards, and the song may have been sent. Look in the Music app before adding it again.",
        @"busy": @"Another song is being added."
    };
    NSString *code = answer[@"code"];
    const BOOL final = [@[@"shrank", @"unchecked", @"sync_library"] containsObject:code];
    NSString *reason = YTKACELocalized(reasons[code] ?: @"The song could not be added.");
    NSString *detail = [answer[@"message"] description] ?: @"";
    if (detail.length > 400) detail = [[detail substringToIndex:400] stringByAppendingString:@"…"];
    NSString *kept = self.queue.count == 0 ? @"" :
        [@"\n\n" stringByAppendingString:YTKACELocalized(@"The file is kept in the YTKACE library.")];
    UIAlertController *alert = [self alert:@"Apple Music"
        message:[NSString stringWithFormat:@"%@%@\n\n%@", reason, kept, detail]];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK")
        style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *action) {
            [self stopQueue];
        }]];
    if (retry != nil && !final) {
        [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Try Again")
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                retry();
            }]];
    }
    [self present:alert];
}

@end

void YTKACEAddToAppleMusic(NSArray<NSURL *> *urls, YTKACEPresenterProvider presenter) {
    YTKACEAppleMusic *music = YTKACEAppleMusic.shared;
    music.presenter = presenter;
    [music.queue addObjectsFromArray:urls];
    if (!music.running) [music next];
}

void YTKACESetUpAppleMusic(YTKACEPresenterProvider presenter) {
    YTKACEAppleMusic *music = YTKACEAppleMusic.shared;
    if (music.running) {
        YTKACEShowNotice(YTKACELocalized(@"Another song is being added."));
        return;
    }
    music.presenter = presenter;
    [music setUp];
}
