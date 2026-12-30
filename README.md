<div align="center">

# YOmeRU YT

**iOS'ta YouTube için reklam engelleme, video indirme ve ayrıntılı ayarlar sunan Türkçe bir eklenti**<br>
*A YouTube tweak for iOS with ad blocking, downloads and detailed settings, in Turkish*

![Version](https://img.shields.io/badge/version-1.4.0-8B5CF6)
![YouTube](https://img.shields.io/badge/YouTube-21.51.1-EC4899)
![iOS](https://img.shields.io/badge/iOS-15.0%2B-black)
![Rootless](https://img.shields.io/badge/jailbreak-rootless-F59E0B)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

[Türkçe](#türkçe) · [English](#english) · [Bağış / Donate](https://buymeacoffee.com/yomeru)

</div>

> [!NOTE]
> Bu proje, itzzace'in [YTKACE](https://github.com/itzzace/ytkace) projesinin değiştirilmiş bir sürümüdür (Aralık 2026).<br>
> This is a modified version of [YTKACE](https://github.com/itzzace/ytkace) by itzzace (December 2026).

---

# Türkçe

## Neler değişti?

- **Türkçe arayüz:** Ayarlar, indirme menüleri, oynatıcı düğmeleri ve uyarılar varsayılan olarak Türkçedir. Dili Ayarlar → Genel → Dil bölümünden değiştirebilirsiniz.
- **Doğrudan galeriye kaydetme:** İndirilen videolar paylaşım menüsü açılmadan Fotoğraflar'a kaydedilir ve "Galeriye kaydedildi" bildirimi görünür.
- **Gereksiz dönüştürme yok:** 1080p ve altında H.264 sürümü olan videolar yeniden kodlanmadan, özgün boyutlarına yakın kaydedilir. Fotoğraflar VP9 ve AV1 kabul etmediği için yalnızca bu videolar (genellikle 2K ve 4K) HEVC'ye dönüştürülür. Dönüştürme başarısız olursa video uygulama kitaplığında kalır.
- **Sesi istediğiniz yere kaydetme:** İndirilen ses uygulama kitaplığına, Dosyalar'a veya doğrudan [Apple Müzik'e](#apple-müzike-kaydetme) gidebilir.
- **Yeni görünüm:** YOmeRU YT adı ve el yazısı görünümlü, renk geçişli ayar başlığı.

## Özellikler

| Alan | İçerik |
|---|---|
| Reklam engelleme | Video, akış ve Shorts reklamları, ürün etiketleri, Premium önerileri |
| İndirme | Video, ses, Shorts ve oynatma listesi; kalite ve ses dili seçimi, altyazı ekleme |
| Oynatma | Arka planda oynatma, Resim İçinde Resim, döngü, uyku zamanlayıcısı, varsayılan hız ve kalite |
| SponsorBlock ve DeArrow | Sponsorlu bölümleri atlama, topluluk başlıkları ve küçük resimleri |
| Return YouTube Dislike | Videolarda ve Shorts'ta beğenmeme sayısı |
| Arayüz | OLED siyah, Liquid Glass, sekme düzenleme, Shorts ve ana sayfa temizliği |

## Video ve ses indirme

1. Ayarlar → İndirilenler → **İndirme Düğmesi** seçeneğini açın. Bu seçenek başlangıçta kapalıdır.
2. Videoyu açıp indirme düğmesine dokunun.
3. Videoyu veya sesi seçin, ardından listeden kaliteyi belirleyin. Listede yalnızca o videoda bulunan ve cihazınızın çözebildiği kaliteler görünür.

Her seferinde sormaması için aynı sayfadaki **Video Kalitesi** ayarından varsayılan bir kalite seçebilirsiniz. Ses dosyaları **M4A** olarak kaydedilir. MP3 desteklenmez. Sesin nereye gideceğini **Ses Kayıt Konumu** ayarından seçersiniz; başlangıçta uygulama kitaplığıdır.

## Apple Müzik'e kaydetme

Şarkı gönderirken bilgisayar gerekmez. Bir kez eşleştirmeniz yeterlidir:

1. iPhone'da Geliştirici Modu'nu, Wi-Fi'ı ve LocalDevVPN gibi bir geri döngü VPN'ini açın.
2. Ayarlar → İndirilenler → **Apple Müzik Kurulumu**'na dokunun ve ekrandaki kodu iPhone'un Geliştirici Modu sayfasındaki **YOmeRU YT** satırına yazın.
3. **Ses Kayıt Konumu**'nu **Apple Müzik** yapın. Gönderirken Wi-Fi ve VPN açık, YouTube ekranda olsun.

Şarkının bir kopyası uygulama kitaplığında da kalır.

> [!WARNING]
> Bu özellik deneyseldir ve Müzik arşivine yazar. Yalnızca bir cihazda (iPhone 15 Pro, iOS 27.3) denendi; hem LiveContainer'da hem de SideInstaller ile doğrudan kurulan IPA'da çalıştı. Yeniden indiremeyeceğiniz şarkı ve zil seslerini önce yedekleyin.
> - Jailbreak'li cihazda `.deb` ile Apple Müzik eşleştirmesi büyük olasılıkla çalışmaz: iOS, YouTube'un Info.plist dosyasında eşleştirme servislerinin yazılı olmasını ister ve paket bu dosyayı değiştiremez. Diğer özellikler etkilenmez.
> - iTunes, Apple Devices veya 3uTools ile müzik eşzamanlamak gönderilen şarkıları silebilir.
> - Arşivi Eşzamanla açıkken Müzik dışarıdan şarkı kabul etmez. Kapatmak, Apple Music'ten indirilenleri cihazdan siler.

## Gereksinimler

- Rootless jailbreak ve iOS 15.0 veya üzeri
- YouTube 21.51.1 (bu YouTube sürümü iOS 17 ister)

## Kurulum

1. [Releases](https://github.com/YOmeRU-pascal/YOmeRU_YT/releases) sayfasından `.deb` dosyasını indirin. Dosya yoksa [kaynaktan derleyin](#kaynaktan-derleme).
2. Dosyayı Sileo veya Zebra gibi bir paket yöneticisiyle kurun.
3. YouTube'u tamamen kapatıp yeniden açın.

> [!IMPORTANT]
> Paket kimliği YTKACE ile aynıdır (`com.itzzace.ytkace`). YTKACE kuruluysa bu paket onun yerine geçer ve ayarlarınız korunur. YTKACE deposu paket yöneticinizde ekliyse oradan gelen bir güncelleme bu sürümün üzerine yazabilir.

## Ayarları açma

YOmeRU YT sekmesindeki dişliye dokunun veya YouTube Ayarları'nda **YOmeRU YT** bölümünü açın.

## Kaynaktan derleme

[Theos](https://theos.dev) ve `iPhoneOS16.5.sdk` gerekir. Proje yolunda boşluk olmamalıdır; gerekirse klasörü önce boşluksuz bir yola kopyalayın.

```bash
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

Paket `packages/` klasöründe oluşur.

## Künye

- **Özgün geliştirici:** [itzzace / YTKACE](https://github.com/itzzace/ytkace), MIT lisansı. Özgün projeyi [Ko-fi](https://ko-fi.com/itzzace) üzerinden destekleyebilirsiniz.
- **Türkçe & Uyarlama:** [YOmeRU](https://github.com/YOmeRU-pascal/YOmeRU_YT)
- **Üçüncü taraf bileşenler:** [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## Gizlilik

Etkinleştirme hizmeti, analiz veya telemetri yoktur. Güncelleme Uyarıları açıksa günde bir kez GitHub'a bakılır.

---

# English

## What changed?

- **Turkish interface:** Settings, download menus, player buttons and alerts are in Turkish by default. To switch, open Ayarlar → Genel → Dil. The other 16 languages are still included.
- **Straight to Photos:** Downloaded videos are saved to Photos without the share sheet, followed by a short notice.
- **No needless conversion:** Videos with an H.264 version (1080p and below) are saved without re-encoding, close to their original size. Photos does not accept VP9 or AV1, so only those videos (usually 2K and 4K) are converted to HEVC. If the conversion fails, the video stays in the in-app library.
- **Save audio where you want:** Downloaded audio can go to the in-app library, Files or straight to [Apple Music](#saving-to-apple-music).
- **New look:** The YOmeRU YT name and a handwritten gradient settings title.

## Features

| Area | Included |
|---|---|
| Ad blocking | Video, feed and Shorts ads, product tags, Premium prompts |
| Downloads | Video, audio, Shorts and playlists, with quality and audio language choice and embedded subtitles |
| Playback | Background audio, Picture in Picture, loop, sleep timer, default speed and quality |
| SponsorBlock and DeArrow | Skip sponsored segments, community titles and thumbnails |
| Return YouTube Dislike | Dislike counts on videos and Shorts |
| Interface | OLED black, Liquid Glass, tab editor, Shorts and Home cleanup |

## Downloading

Turn on the **Download Button** in Settings → Downloads (it is off at first), open a video, tap the button, then choose video or audio and a quality. Set **Video Quality** on the same page to skip the question. Audio is saved as **M4A**; MP3 is not supported. Choose where it goes with **Save Audio To**, which starts as the in-app library.

## Saving to Apple Music

No computer is needed to send songs. Pair once:

1. On the iPhone, turn on Developer Mode, Wi-Fi and a loopback VPN such as LocalDevVPN.
2. Tap **Apple Music Setup** in Settings → Downloads, note the code it shows, then enter it in the **YOmeRU YT** row on the iPhone's Developer Mode page.
3. Set **Save Audio To** to **Apple Music**. Keep Wi-Fi and the VPN on and YouTube on screen while sending.

A copy of the song also stays in the in-app library.

> [!WARNING]
> This feature is experimental and writes to your Music library. It was tried on one device only (iPhone 15 Pro, iOS 27.3), where it worked both in LiveContainer and in an IPA installed directly with SideInstaller. First back up songs and ringtones you cannot download again.
> - On a jailbroken device, Apple Music pairing will most likely not work with the `.deb`: iOS requires the pairing services to be listed in YouTube's Info.plist, which the package cannot change. Other features are not affected.
> - Syncing music with iTunes, Apple Devices or 3uTools can remove the songs you sent.
> - Music takes no songs from outside while Sync Library is on. Turning it off removes Apple Music downloads from the device.

## Requirements

- A rootless jailbreak on iOS 15.0 or newer
- YouTube 21.51.1, which itself needs iOS 17

## Install

Download the `.deb` from [Releases](https://github.com/YOmeRU-pascal/YOmeRU_YT/releases), or build it yourself, and install it with Sileo or Zebra. Then restart YouTube.

> [!IMPORTANT]
> The package ID is the same as YTKACE (`com.itzzace.ytkace`), so this replaces YTKACE and keeps your settings. If the YTKACE repository is in your package manager, an update from there can overwrite this version.

## Build

You need [Theos](https://theos.dev) and `iPhoneOS16.5.sdk`. The project path must not contain spaces.

```bash
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

## Credits

- **Original developer:** [itzzace / YTKACE](https://github.com/itzzace/ytkace), MIT License. You can support the original project on [Ko-fi](https://ko-fi.com/itzzace).
- **Turkish & Adaptation:** [YOmeRU](https://github.com/YOmeRU-pascal/YOmeRU_YT)
- **Third-party components:** [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## Privacy

No activation service, analytics or telemetry. Update Alerts, when on, checks GitHub once a day.

## License

[MIT](LICENSE)
