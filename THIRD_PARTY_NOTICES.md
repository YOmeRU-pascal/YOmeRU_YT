# Third-Party Notices

YTKACE source is licensed under MIT. The following components and services have separate terms.

## FFmpeg

YTKACE statically links FFmpeg 8.1.2 for local media processing. It is built from the official release tarball by `Scripts/build-ffmpeg.sh`, without `--enable-gpl` and without `--enable-nonfree`, so the result is LGPL only. Licence texts ship in the repository at `Vendor/FFmpeg/COPYING.LGPLv2.1` and `COPYING.LGPLv3`. See https://ffmpeg.org/legal.html.

## SponsorBlock and DeArrow

SponsorBlock and DeArrow community data is provided by the SponsorBlock service under CC BY-NC-SA 4.0. See https://sponsor.ajay.app/. The shield image shipped in `YTKACE.bundle` is SponsorBlock's artwork, taken from the same site and used to mark the integration.

## AiSList

Hide AI Channels uses the AiSList blocklist and warnlist from [aisloplist.com](https://aisloplist.com), maintained by the AiSList community at [Override92/AiSList](https://github.com/Override92/AiSList) and licensed under [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). The lists are downloaded unmodified and only read to match channels in the feed and search. The list locations and the idea of matching channel handles in feed data came from the [Morphe](https://github.com/MorpheApp/morphe-patches) AiSList patch. No Morphe code is used.

## Return YouTube Dislike

Return YouTube Dislike counts on the watch page and in Shorts come from the [Return YouTube Dislike](https://www.returnyoutubedislike.com) API. Only the video ID is sent to fetch a count. With Submit Votes on, the video ID, the vote and a random ID made on the device are sent, after the proof-of-work puzzle the API requires. The vote client was written for YTKACE from the API's behaviour; no code from the [Return YouTube Dislike](https://github.com/Anarios/return-youtube-dislike) extension is used.

## SABR reference

The download path implements YouTube's SABR streaming protocol. It was written for YTKACE, developed against an iPad on iOS 16. Protocol understanding came in part from reading [LuanRT/googlevideo](https://github.com/LuanRT/googlevideo), an MIT-licensed library implementing UMP and SABR. No code from that project is included.

## YTPlaybackFix

The playback error recovery in `Tweak/Features/Playback/PlaybackFixHooks.mm` is adapted from [YTPlaybackFix](https://github.com/Mark02-2012/YTPlaybackFix) by Mark02, used under the MIT licence. It is his `Refresh.xm` method: intercept `handleError:` for playback error codes 14 and 0, send a `YTPlayerTapToRetryResponderEvent`, seek back to the last known position, and re-check after a second. The overall control flow is his. Changes here: the port off Logos to the runtime hooking used elsewhere, the preference gate and the logging; recovery now reloads only the player through `player:reloadWithContext:`, falling back to his retry event when that is unavailable, since the retry event reloads the whole watch page; the re-check waits three seconds instead of one, so a reload still in progress is not retried a second time; and the replay step was dropped because the selector no longer exists. The full licence text is reproduced in the header of that file.

MIT License, Copyright (c) 2026 Mark02.

## yt-dlp EJS challenge solver

`Resources/YTKACE.bundle/ejs/yt.solver.core.min.js` and `yt.solver.lib.min.js` are the JavaScript challenge solver from [yt-dlp/ejs](https://github.com/yt-dlp/ejs), built by its CI from main at commit 6ff3d801 (after release 0.8.0, which fails on newer YouTube players), used unmodified by `Tweak/Features/Playback/ChallengeSolver.mm` to compute the `n` parameter of TV client stream URLs from YouTube's player script. The solver is released under the Unlicense. The library bundle includes [meriyah](https://github.com/meriyah/meriyah) (ISC License, Copyright (c) 2019 and later, KFlash and others) and [astring](https://github.com/davidbonnet/astring) (MIT License, Copyright (c) 2015, David Bonnet); their licence texts are reproduced in the header of that file.

## TV client identifiers

`Tweak/Features/Streaming/TVClient.mm` requests streams as YouTube's TV client. The client name, version, device fields and user agent it sends, and the order of requests (a visitor ID from `/guide`, then `/player` with the player's signature timestamp), follow the values and approach published by the [Morphe](https://github.com/MorpheApp/morphe-patches) project. No Morphe code is used.

## visionOS client identifiers

`Tweak/Features/Streaming/HLSPlayback.mm` and `Tweak/Features/Downloads/DirectDownloader.mm` request streams as YouTube's visionOS client. The client name, version, device and OS fields and user agent they send are the values published by [yt-dlp](https://github.com/yt-dlp/yt-dlp), which is released under the Unlicense. No yt-dlp code is used.

## YTLiquidGlass

The Liquid Glass tab bar and top bar in `Tweak/Features/Navigation/TabBarHooks.mm` and `GlassChrome.mm` build on ideas from [YTLiquidGlass](https://github.com/UltraGeek0102/YTLiquidGlassEXTRA) by UltraGeek0102, used with permission: fading YouTube's own tab bar background instead of removing it, selecting tabs through the pivot bar controller, and placing glass behind the top right buttons, search bar and header buttons. The code here was written for YTKACE.

## LiquidLens

The tab bar selection lens uses UIKit's private `_UILiquidLensView`. How to create and drive it was learned from [Livsy90/LiquidLens](https://github.com/Livsy90/LiquidLens), a research demo released under the MIT licence. No code from that project is included.

## VolumeBoostYT

How to raise YouTube's volume past 100% in `Tweak/Features/Playback/YouTubeVolume.mm` was learned from [VolumeBoostYT](https://github.com/irum0320/VolumeBoostYT) by vasirakcalgux, released under the MIT licence. No code from that project is included.

## Apple Music destination

`Vendor/AppleMusic/libyomeru_bridge.a` adds a download to the iPhone's Music library. It is [rustunes](https://github.com/fbiba/rustunes) by Feim Biba (MIT, commit ac43aecd) with the changes in `Vendor/AppleMusic/patches/rustunes.patch`, and [idevice](https://github.com/jkcoxson/idevice) 0.1.68 by Jackson Coxson (MIT) with those in `patches/idevice-0.1.68.patch`, behind the small C interface in `Vendor/AppleMusic/bridge`, written for YOmeRU YT. How a device-initiated pairing is announced on the local network was learned from [ByeTunes](https://github.com/EduAlexxis/ByeTunes); no code from it is included.

rustunes:

MIT License

Copyright (c) 2026 Feim Biba

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

The library also contains these Rust crates, unmodified, from crates.io, where the source and full licence text of each is published. The Symphonia crates are under the Mozilla Public License 2.0; their source is at <https://github.com/pdeljanov/Symphonia>.

adler2 v2.0.1 (0BSD OR MIT OR Apache-2.0), aead v0.5.2 (MIT OR Apache-2.0), aes v0.8.4 (MIT OR Apache-2.0), anstream v1.0.0 (MIT OR Apache-2.0), anstyle v1.0.14 (MIT OR Apache-2.0), anstyle-parse v1.0.0 (MIT OR Apache-2.0), anstyle-query v1.1.5 (MIT OR Apache-2.0), anyhow v1.0.104 (MIT OR Apache-2.0), arrayvec v0.7.8 (MIT OR Apache-2.0), async-stream v0.3.6 (MIT), async-stream-impl v0.3.6 (MIT), base64 v0.21.7 (MIT OR Apache-2.0), base64 v0.22.1 (MIT OR Apache-2.0), base64 v0.23.1 (MIT OR Apache-2.0), base64ct v1.8.3 (Apache-2.0 OR MIT), bitflags v1.3.2 (MIT/Apache-2.0), bitflags v2.13.2 (MIT OR Apache-2.0), block-buffer v0.10.4 (MIT OR Apache-2.0), block-padding v0.3.3 (MIT OR Apache-2.0), bytemuck v1.25.2 (Zlib OR Apache-2.0 OR MIT), byteorder v1.5.0 (Unlicense OR MIT), byteorder-lite v0.1.0 (Unlicense OR MIT), bytes v1.12.1 (MIT), cbc v0.1.2 (MIT OR Apache-2.0), cfg-if v1.0.5 (MIT OR Apache-2.0), chacha20 v0.10.2 (MIT OR Apache-2.0), chacha20 v0.9.1 (Apache-2.0 OR MIT), chacha20poly1305 v0.10.1 (Apache-2.0 OR MIT), chrono v0.4.45 (MIT OR Apache-2.0), cipher v0.4.4 (MIT OR Apache-2.0), clap v4.6.7 (MIT OR Apache-2.0), clap_builder v4.6.7 (MIT OR Apache-2.0), clap_complete v4.6.11 (MIT OR Apache-2.0), clap_derive v4.6.7 (MIT OR Apache-2.0), clap_lex v1.1.1 (MIT OR Apache-2.0), color_quant v1.1.0 (MIT), colorchoice v1.0.5 (MIT OR Apache-2.0), const-oid v0.9.6 (Apache-2.0 OR MIT), cpufeatures v0.2.17 (MIT OR Apache-2.0), crc32fast v1.5.2 (MIT OR Apache-2.0), crypto-common v0.1.7 (MIT OR Apache-2.0), curve25519-dalek v4.1.4 (BSD-3-Clause), data-encoding v2.11.1 (MIT), der v0.7.10 (Apache-2.0 OR MIT), deranged v0.5.8 (MIT OR Apache-2.0), digest v0.10.7 (MIT OR Apache-2.0), ed25519 v2.2.3 (Apache-2.0 OR MIT), ed25519-dalek v2.2.0 (BSD-3-Clause), encoding_rs v0.8.42 ((Apache-2.0 OR MIT) AND BSD-3-Clause), equivalent v1.0.2 (Apache-2.0 OR MIT), fallible-iterator v0.3.0 (MIT/Apache-2.0), fallible-streaming-iterator v0.1.9 (MIT/Apache-2.0), fastrand v2.5.0 (Apache-2.0 OR MIT), fax v0.2.7 (MIT), fdeflate v0.3.7 (MIT OR Apache-2.0), flate2 v1.1.10 (MIT OR Apache-2.0), flume v0.12.0 (Apache-2.0/MIT), futures v0.3.34 (MIT OR Apache-2.0), futures-channel v0.3.34 (MIT OR Apache-2.0), futures-core v0.3.34 (MIT OR Apache-2.0), futures-executor v0.3.34 (MIT OR Apache-2.0), futures-io v0.3.34 (MIT OR Apache-2.0), futures-macro v0.3.34 (MIT OR Apache-2.0), futures-sink v0.3.34 (MIT OR Apache-2.0), futures-task v0.3.34 (MIT OR Apache-2.0), futures-util v0.3.34 (MIT OR Apache-2.0), generic-array v0.14.7 (MIT), getrandom v0.2.17 (MIT OR Apache-2.0), getrandom v0.3.4 (MIT OR Apache-2.0), getrandom v0.4.3 (MIT OR Apache-2.0), gif v0.14.2 (MIT OR Apache-2.0), half v2.7.1 (MIT OR Apache-2.0), hashbrown v0.17.1 (MIT OR Apache-2.0), heck v0.5.0 (MIT OR Apache-2.0), hkdf v0.12.4 (MIT OR Apache-2.0), hmac v0.12.1 (MIT OR Apache-2.0), http v1.5.0 (MIT OR Apache-2.0), httparse v1.10.1 (MIT OR Apache-2.0), idevice v0.1.68 (MIT), idevice-srp v0.6.0 (MIT OR Apache-2.0), if-addrs v0.15.0 (MIT OR BSD-3-Clause), image v0.25.10 (MIT OR Apache-2.0), indexmap v2.14.2 (Apache-2.0 OR MIT), inout v0.1.4 (MIT OR Apache-2.0), is_terminal_polyfill v1.70.2 (MIT OR Apache-2.0), itoa v1.0.18 (MIT OR Apache-2.0), jktcp v0.1.8 (MIT), jpeg-encoder v0.7.1 ((MIT OR Apache-2.0) AND IJG), lazy_static v1.5.1 (MIT OR Apache-2.0), libc v0.2.190 (MIT OR Apache-2.0), libm v0.2.16 (MIT), libsqlite3-sys v0.38.2 (MIT), lock_api v0.4.14 (MIT OR Apache-2.0), lofty v0.22.4 (MIT OR Apache-2.0), lofty_attr v0.11.1 (MIT OR Apache-2.0), log v0.4.34 (MIT OR Apache-2.0), md-5 v0.10.6 (MIT OR Apache-2.0), mdns-sd v0.21.5 (Apache-2.0 OR MIT), memchr v2.8.3 (Unlicense OR MIT), miniz_oxide v0.8.9 (MIT OR Zlib OR Apache-2.0), miniz_oxide v0.9.1 (MIT OR Zlib OR Apache-2.0), mio v1.2.4 (MIT), moxcms v0.8.1 (BSD-3-Clause OR Apache-2.0), multiversion_no_op v1.0.0 (Apache-2.0 OR MIT), num-bigint v0.4.8 (MIT OR Apache-2.0), num-bigint-dig v0.8.6 (MIT/Apache-2.0), num-conv v0.2.2 (MIT OR Apache-2.0), num-integer v0.1.47 (MIT OR Apache-2.0), num-iter v0.1.46 (MIT OR Apache-2.0), num-traits v0.2.19 (MIT OR Apache-2.0), ogg_pager v0.7.2 (MIT OR Apache-2.0), once_cell v1.21.4 (MIT OR Apache-2.0), opaque-debug v0.3.1 (MIT OR Apache-2.0), paste v1.0.15 (MIT OR Apache-2.0), pem-rfc7468 v0.7.0 (Apache-2.0 OR MIT), percent-encoding v2.3.2 (MIT OR Apache-2.0), pin-project-lite v0.2.19 (Apache-2.0 OR MIT), pkcs1 v0.7.5 (Apache-2.0 OR MIT), pkcs8 v0.10.2 (Apache-2.0 OR MIT), plist v1.10.1 (MIT), plist-macro v0.1.6 (MIT), png v0.18.1 (MIT OR Apache-2.0), poly1305 v0.8.0 (Apache-2.0 OR MIT), powerfmt v0.2.1 (MIT OR Apache-2.0), ppv-lite86 v0.2.21 (MIT OR Apache-2.0), proc-macro2 v1.0.107 (MIT OR Apache-2.0), pxfm v0.1.30 (BSD-3-Clause OR Apache-2.0), quick-error v2.0.1 (MIT/Apache-2.0), quick-xml v0.42.0 (MIT), quote v1.0.47 (MIT OR Apache-2.0), rand v0.10.3 (MIT OR Apache-2.0), rand v0.8.8 (MIT OR Apache-2.0), rand v0.9.5 (MIT OR Apache-2.0), rand_chacha v0.3.1 (MIT OR Apache-2.0), rand_chacha v0.9.0 (MIT OR Apache-2.0), rand_core v0.10.1 (MIT OR Apache-2.0), rand_core v0.6.4 (MIT OR Apache-2.0), rand_core v0.9.5 (MIT OR Apache-2.0), ring v0.17.14 (Apache-2.0 AND ISC), rsa v0.9.10 (MIT OR Apache-2.0), rusqlite v0.40.2 (MIT), rustls v0.23.46 (Apache-2.0 OR ISC OR MIT), rustls-pki-types v1.15.1 (MIT OR Apache-2.0), rustls-webpki v0.103.15 (ISC), scopeguard v1.2.0 (MIT OR Apache-2.0), serde v1.0.230 (MIT OR Apache-2.0), serde_core v1.0.230 (MIT OR Apache-2.0), serde_derive v1.0.230 (MIT OR Apache-2.0), serde_json v1.0.151 (MIT OR Apache-2.0), sha1 v0.10.6 (MIT OR Apache-2.0), sha2 v0.10.9 (MIT OR Apache-2.0), sharded-slab v0.1.7 (MIT), signature v2.2.0 (Apache-2.0 OR MIT), simd-adler32 v0.3.10 (MIT), simdutf8 v0.1.5 (MIT OR Apache-2.0), siphasher v1.0.6 (MIT OR Apache-2.0), slab v0.4.12 (MIT), smallvec v1.16.2 (MIT OR Apache-2.0), socket-pktinfo v0.4.1 (MIT), socket2 v0.6.5 (MIT OR Apache-2.0), spin v0.9.9 (MIT), spki v0.7.3 (Apache-2.0 OR MIT), strsim v0.11.1 (MIT), subtle v2.6.1 (BSD-3-Clause), symphonia-bundle-mp3 v0.5.4 (MPL-2.0), symphonia-core v0.5.4 (MPL-2.0), symphonia-metadata v0.5.4 (MPL-2.0), syn v2.0.119 (MIT OR Apache-2.0), syn v3.0.6 (MIT OR Apache-2.0), thiserror v2.0.21 (MIT OR Apache-2.0), thiserror-impl v2.0.21 (MIT OR Apache-2.0), thread_local v1.1.10 (MIT OR Apache-2.0), tiff v0.11.3 (MIT), time v0.3.55 (MIT OR Apache-2.0), time-core v0.1.9 (MIT OR Apache-2.0), tokio v1.53.2 (MIT), tokio-macros v2.7.2 (MIT), tokio-rustls v0.26.6 (MIT OR Apache-2.0), tracing v0.1.44 (MIT), tracing-attributes v0.1.31 (MIT), tracing-core v0.1.36 (MIT), tracing-subscriber v0.3.23 (MIT), typenum v1.20.1 (MIT OR Apache-2.0), unicode-ident v1.0.26 ((MIT OR Apache-2.0) AND Unicode-3.0), universal-hash v0.5.1 (MIT OR Apache-2.0), untrusted v0.9.0 (ISC), ureq v3.5.2 (MIT OR Apache-2.0), ureq-proto v0.7.1 (MIT OR Apache-2.0), utf8-zero v0.8.1 (MIT OR Apache-2.0), utf8parse v0.2.2 (Apache-2.0 OR MIT), uuid v1.27.0 (Apache-2.0 OR MIT), webpki-roots v1.0.12 (CDLA-Permissive-2.0), weezl v0.1.12 (MIT OR Apache-2.0), x25519-dalek v2.0.1 (BSD-3-Clause), zerocopy v0.8.63 (BSD-2-Clause OR Apache-2.0 OR MIT), zerocopy-derive v0.8.63 (BSD-2-Clause OR Apache-2.0 OR MIT), zeroize v1.9.0 (Apache-2.0 OR MIT), zeroize_derive v1.5.0 (Apache-2.0 OR MIT), zmij v1.0.23 (MIT), zune-core v0.5.3 (MIT OR Apache-2.0 OR Zlib), zune-jpeg v0.5.15 (MIT OR Apache-2.0 OR Zlib)

## Apple frameworks

YTKACE uses UIKit, AVFoundation and SF Symbols supplied by iOS. SF Symbols artwork is requested at runtime and is not included as a redistributed asset pack.
