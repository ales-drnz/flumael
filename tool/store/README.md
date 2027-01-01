# The stores

What each store asks for, ready to paste, in English and in Italian. The sizes were checked on the stores' own pages on 24 December 2026, Apple's again on the 27th and Google's on the 29th.

| Store | Pictures | Video | Package |
| :--- | :--- | :--- | :--- |
| Google Play | Ready | Ready, to put on YouTube | `store-android` of the Build workflow |
| Microsoft Store | Ready | Ready | `store-windows-*` of the Build workflow |
| App Store, iPhone and iPad | Ready | Ready | Needs a Mac and what is listed below |
| App Store, Mac | Ready | Ready | `tool/store/mac.sh`, on a Mac, and what is listed below |
| Linux | Ready | Not used | `.AppImage` and `.tar.gz` of the GitHub release |

## Texts

**Name:** Flumael

**Short description (Play, 80 characters):**
- en: `A music player for Plex, Jellyfin, your NAS and the files on your device.`
- it: `Un player per la tua musica su Plex, su Jellyfin, su un NAS o sul dispositivo.`

**Short description (Microsoft, 270 characters), which must not repeat the description:**
- en: `Plays your own music on Windows, from a Plex or Jellyfin server, a NAS or a folder on the PC. Songs, albums and playlists can be downloaded from the server or NAS for offline listening, and the lyrics scroll with the song when they are synced.`
- it: `Riproduce la tua musica sul PC, da un server Plex o Jellyfin, da un NAS o da una cartella. Brani, album e playlist si possono scaricare dal server o dal NAS per ascoltarli offline, e i testi scorrono con il brano quando sono sincronizzati.`

**Full description, en:**

> Flumael is a music player for people who keep their own music. It plays from a Plex or Jellyfin server, from a shared folder on a NAS (SMB), or from a folder on your device. You can add several of these and switch between them.
>
> The app does not include any music. You need your own files, or a server that has them.
>
> Features:
> - Downloads of songs, albums and playlists from your server or NAS, for offline listening
> - New mixes every day, based on what you listen to and put together on your device
> - Radio from any song, album or artist in your library, and similar music when the queue ends
> - Widgets for the song that is playing and for the day's mixes
> - A timer that stops the music after a while, or at the end of the song
> - Lyrics from the server, the file's tags or an .lrc file. Synced lyrics scroll with the song
> - MP3, AAC, FLAC, ALAC, Opus, WAV, DSD and other formats
> - Gapless playback, ReplayGain and a ten-band equalizer
> - Separate sound settings for headphones, small speakers and listening at night
> - Friends on the same network, if you turn this on: once you have both accepted, each of you sees what the other is playing and has played. You can block people
> - Rooms, where people on the same network hear your music in sync, each on their own device
> - Discord, if you turn this on: your profile shows what you are playing. For people aged 16 or over
>
> The player takes the color of the album cover. If you prefer it gray, you can change that in the settings.
>
> There are no ads, and you do not need a Flumael account. The developer receives no data from the app. If you turn on Discord, Discord receives what you play.
>
> Plex, Jellyfin and Discord are trademarks of their respective owners. Flumael is not affiliated with them.

**Full description, it:**

> Flumael è un player musicale per chi ha la propria musica su un server Plex o Jellyfin, in una cartella condivisa di un NAS (SMB) o sul dispositivo. Puoi aggiungere più sorgenti e passare dall'una all'altra.
>
> L'app non contiene musica: servono i tuoi file, sul dispositivo, su un NAS o su un server.
>
> Funzioni:
> - Download di brani, album e playlist dal server o dal NAS, per l'ascolto offline
> - Nuovi mix ogni giorno, preparati sul dispositivo in base a quello che ascolti
> - Radio a partire da un brano, un album o un artista della tua libreria, e musica simile quando la coda finisce
> - Widget per il brano in riproduzione e per i mix del giorno
> - Un timer che ferma la musica dopo un po' o alla fine del brano
> - Testi che scorrono con il brano se sono sincronizzati, presi dal server, dai tag o da un file .lrc
> - MP3, AAC, FLAC, ALAC, Opus, WAV, DSD e altri formati
> - Riproduzione senza pause tra i brani, ReplayGain ed equalizzatore a dieci bande
> - Impostazioni del suono separate per cuffie, casse piccole e ascolto notturno
> - Amici sulla stessa rete, da attivare: quando avete accettato entrambi, ognuno vede che cosa ascolta e ha ascoltato l'altro. Le persone si possono bloccare
> - Stanze, per ascoltare la tua musica in sincronia con altri sulla stessa rete, ognuno sul proprio dispositivo
> - Discord, da attivare: il tuo profilo mostra che cosa ascolti. Dai 16 anni in su
>
> Il player prende il colore della copertina. Dalle impostazioni puoi anche lasciarlo grigio.
>
> Non c'è pubblicità e non serve un account Flumael. Lo sviluppatore non riceve dati dall'app. Se attivi Discord, Discord riceve quello che ascolti.
>
> Plex, Jellyfin e Discord sono marchi dei rispettivi proprietari. Flumael non è affiliato a loro.

The line on widgets is for phones and tablets: leave it out on the Mac and on Windows. Microsoft takes the lines under *Features* one by one in a field of their own, and the rest as the description. **CarPlay is in no text** until Apple allows it: then add `Works with CarPlay` / `Funziona con CarPlay` to the App Store's features.

**What is new in 0.1.1:** in [whats-new.md](whats-new.md).

**App Store, 30 characters each:**

| | en | it |
| :--- | :--- | :--- |
| Name | Flumael | Flumael |
| Subtitle | Player for your own music | Player per la tua musica |

**App Store, keywords (100 characters), with no name of another product, which Apple refuses:**
- en: `library,offline,lyrics,flac,gapless,replaygain,equalizer,server,nas,smb,album,mix,friends,radio`
- it: `lettore,libreria,offline,testi,flac,gapless,replaygain,equalizzatore,server,nas,smb,album,amici,mix`

**Microsoft, keywords (7, of 40 characters and 21 words in all):**
- en: `music player`, `offline music`, `FLAC player`, `NAS music`, `music server`, `synced lyrics`, `equalizer`
- it: `player musicale`, `musica offline`, `lettore FLAC`, `musica dal NAS`, `server musicale`, `testi sincronizzati`, `equalizzatore`

**Microsoft, title of the video:** `Flumael on Windows`, `Flumael su Windows`

**App Store, promotional text (170 characters):**
- en: `Plays the music on your Plex or Jellyfin server, your NAS or your device. You can download albums for offline listening, and there are new mixes every day.`
- it: `Riproduce la musica del tuo server Plex o Jellyfin, del NAS o del dispositivo. Puoi scaricare gli album per ascoltarli offline, e ogni giorno ci sono nuovi mix.`

The full description is the same on Google Play and the App Store. The Microsoft Store shows a list of its own: there the ten lines go in *Product features*, one each and without the dash, and the description is the rest, without the word over them. Linux has its own in [the metainfo file](../../linux/packaging/io.github.ales_drnz.flumael.metainfo.xml).

**What each picture shows**, for the captions of Microsoft and the alternative text of Google:

| Screen | en | it |
| :--- | :--- | :--- |
| Home | Home, with the player beside it | La Home, con il player accanto |
| Player | The player, in the color of the album cover | Il player, nel colore della copertina dell'album |
| Lyrics | Synced lyrics, with the current line highlighted | Il testo sincronizzato, con la riga corrente evidenziata |
| Library | The albums in the library | Gli album della libreria |
| Friends | Friends, with what they are playing | Gli amici, con quello che stanno ascoltando |
| Album | The page of a downloaded album | La pagina di un album scaricato |
| Feature graphic | The name Flumael beside a player in the blue of its album cover | Il nome Flumael accanto a un player nel blu della copertina |

**TestFlight, description:**
- en: `Flumael is a free music player. Its source code is public to read. It plays the music you already have: from your own Plex or Jellyfin server, a shared folder on a NAS (SMB), or files on your device.`
- it: `Flumael è un player musicale gratuito. Il suo codice sorgente è pubblico e si può leggere. Riproduce la musica che hai già: dal tuo server Plex o Jellyfin, da una cartella condivisa di un NAS (SMB) o dai file sul dispositivo.`

Never "open source", in any store: [the license](../../LICENSE) does not make it so.

**Spelling:** the stores' English is American, since the listing is *English (United States)*. The app's own is British.

## Answers

- **Privacy policy:** a public address. `tool/store/privacy.py` writes [privacy.html](privacy.html) from [PRIVACY.md](../../PRIVACY.md) and [privacy.it.html](privacy.it.html) from [PRIVACY.it.md](../../PRIVACY.it.md), to put on any site. The Italian listings take the Italian one.
- **Data safety (Play):** not "no data". The author receives none, but for [Google](https://support.google.com/googleplay/android-developer/answer/10787469) what leaves the device counts as collected wherever it goes, and what a library sends too. So: *Yes*, all of it optional, for *App functionality*, none shared, since each transfer is one the user asks for. *App interactions* and *User IDs* are for *Analytics* too: Discord's software may send it statistics about its use while Discord is on. Name, email address and user IDs (the sign-in to plex.tv or to a server, the name in a room or on Discord), photos and music files (the picture and the audio of a room, which are not encrypted), search history and other actions (what is searched and played, told to the server, and to Discord what plays), device or other IDs (the one each installation gives a server). What goes between friends is encrypted from end to end and is not counted. Not all of it is encrypted in transit: a server may be on plain HTTP. What Discord's SDK sends by itself is still to be checked with Discord. The internal test does not need the form; the closed one does.
- **Foreground service, media playback:** "Plays music while the app is in the background, started by the user pressing Play and stopped from the notification." A short video of that is asked for.
- **User-initiated data transfer (Play), background processing (Apple):** "Finishes the downloads the user asked for when the app is left, with their progress and a way to stop them." Nothing else runs there.
- **Content rating:** a music player, no content of its own. Users can interact. A name can be seen on the local network while Friends or a room is on; what friends play, only after both accept. No chat and no public feed. Discord is off, and only for people aged 16 or over: the app asks for the month and year of birth before it turns on. From 0.1.1 people can be blocked; they cannot be reported.
- **Age range (Apple, Play):** at launch the app reads the age range of the account, only where the store says that the law wants it, and uses it to keep Discord off under 16. It is not kept, logged or sent, so it is not data collected. On an iPhone it needs the *Declared Age Range* capability on the app's id. The Windows package does not read it yet: `User.GetUserAgeRangeAsync`, with the `userAccountInformation` capability, is still to be written and tried on Windows.
- **`runFullTrust` (Microsoft):** "A Win32 desktop app built with Flutter. It needs full trust to run its native audio library and to show media controls."
- **For the reviewers, en:** from 0.1.1 the text of each store is in [review-notes.md](review-notes.md). Up to 0.1.0: "No account is needed to open the app. On the first screen press *Jellyfin*, type https://demo.jellyfin.org/stable and press *Continue*. The username is demo: leave the password empty and press *Connect*. It is the public demo server of the Jellyfin project, with a few songs. *Later* skips the questions that follow. For music on the device, press *On this device* and pick a folder with audio files. Friends and rooms need two devices on the same network. They have no chat and no public feed: friends must accept each other and can be removed, and a host can block a guest. Discord (Settings, Sharing) is optional and off by default. It is only for people aged 16 or over, and asks for the month and year of birth before it turns on. Their Discord profile then shows the current song. It can be turned off in the same place, and the app needs no Discord account." (username `demo`, no password. The server is [Jellyfin's own](https://demo.jellyfin.org/stable), tried on 29 December 2026: five songs, and their files open. The app itself was not tried on it. It is reset every day and is not ours, so it may be away: a server of our own would be safer for the closed test. The Play Console takes these details only with the box that says they open the whole app)

## Versions

- Play: the number after `+` in `pubspec.yaml`, higher at every upload. The APKs of a GitHub release carry it plus 1000, 2000 or 4000, so Play does not update them.
- Microsoft: `msix_version` in `pubspec.yaml`, on its own count. It cannot start with 0 and its fourth number stays 0.

## Pictures

`tool/store/render.sh` makes them all, in English for everybody and in Italian for Italy, from scenes of the real app over an invented library. They are in `images/<language>/<store>`. Nothing in them is a real name, cover or person, and the covers were made for Flumael alone.

| Files | Size | For |
| :--- | :--- | :--- |
| `google-play/phone_1` to `6` | 2160×3840 | Phones |
| `google-play/tablet-7_1` to `5` | 1350×2400 | Tablets of 7 inches, upright |
| `google-play/tablet-10_1` to `5` | 3840×2160 | Tablets of 10 inches, and Chromebooks |
| `google-play/foldable-outer_1` and `2` | 1320×2112 | Foldables, closed |
| `google-play/foldable-square_1` and `2` | 1680×1680 | Foldables, open, square |
| `google-play/foldable-wide_1` and `2` | 1840×1380 | Foldables, open, wide |
| `google-play/feature` | 1024×500 | Feature graphic, with no white ground and no icon, as Google advises. Its generator is kept outside this repository |
| `app-store/iphone_1` to `6` | 1320×2868 | iPhone, large display. Apple scales it for the others |
| `app-store/iphone-medio/iphone_1` to `6` | 1206×2622 | iPhone, medium display: the same pictures, smaller |
| `app-store/iphone-duo-outer_1` to `3` | 1398×2034 | iPhone Duo, closed |
| `app-store/iphone-duo-inner_1` to `3` | 2007×2853 | iPhone Duo, open |
| `app-store/ipad_1` to `5` | 2752×2064 | iPad, 13 inches. Apple scales it for the others |
| `desktop/screen_1` to `5` | 2880×1800 | Mac, Microsoft and Linux: the app on the whole screen, one set for all |

`images/all` has no words, so it serves both languages:

| File | Size | For |
| :--- | :--- | :--- |
| `google-play_icon` | 512×512 | Play, icon, in 32 bits. Play rounds the corners |
| `microsoft-store_tile` | 300×300 | Microsoft, 1:1 app tile icon, the logo of an app in the Store |
| `microsoft-store_poster` | 1440×2160 | Microsoft, poster art, called 9:16 there. Optional for an app |
| `microsoft-store_box` | 2160×2160 | Microsoft, 1:1 box art. Optional for an app |
| `microsoft-store_hero` | 1920×1080 | Microsoft, 16:9 super hero art. Without it the video is not at the top |
| `linux_banner` | 1920×640 | Snap Store, banner |
| `app-store_header` | 3840×1646 | App Store, header of the product page, still |
| `app-store_universal` | 5244×2950 | App Store, universal asset: for the header, the search results and where the app is featured |

The foldables' have a section of their own in the Play Console, *Foldable screenshots*: all six go there, and one of each shape is the least it takes.

Only the phones' have words over them: Google wants none on large screens, Microsoft none at all.

**No picture shows a device.** [Google's advice](https://support.google.com/googleplay/android-developer/answer/9866151) is to leave it out, since it ages and is not everybody's, and an app that does not follow it may be put forward less. Apple neither asks for one nor forbids it: it wants [the app in use](https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots) to be seen. So both stores have the app alone, drawn at the size of the picture: a phone's under its words, the others from edge to edge. They are not the same files, for the sizes differ and the open player has AirPlay on Apple's alone.

## Videos

`tool/store/video.sh` makes them in `videos/<language>`, which is not in git: they weigh 600 MB. It takes about five minutes, and `DEVICES=android` makes only one of them. One walk through the app, between 19 and 24 seconds: an album is opened and played, its colour takes the app, then the lyrics, the albums and the friends.

| File | Size | For |
| :--- | :--- | :--- |
| `app-store/iphone.mp4` | 886×1920 | App preview, every iPhone |
| `app-store/ipad.mp4` | 1600×1200 | App preview, iPad of 13 inches |
| `app-store/mac.mp4` | 1920×1080 | App preview, Mac |
| `google-play/phone.mp4` | 1080×1920 | Play, through YouTube |
| `microsoft-store/window.mp4` | 1920×1080 | Trailer, with `window_thumbnail.png` |
| `all/app-store_header.mp4` | 3840×1646 | App Store, header of the product page, for every language |
| `gif/phone.gif`, `tablet.gif`, `desktop.gif` | 432, 800 and 960 wide | A page or a post |

- **They have no sound.** `MUSIC=song.flac tool/store/video.sh` puts a song under them, at the level Microsoft suggests. It must be music that may be used everywhere: with somebody else's, YouTube puts advertising on the video and Play then refuses it.
- Apple's show the app alone, since a preview may hold only what is captured from it. The others have a line of text above.
- **The header** stands over the name of the app on an iPhone or an iPad with iOS 27 or later. The covers pass one after another over a slower row of shapes, and everything takes the colour of the one in the middle, as in the app. It has no words, lasts 24 seconds at 60 frames per second and starts again without a jump. What counts is inside the 1646×661 pixels in the middle, which [Apple's specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/) keep in sight on every screen. Its generator is kept outside this repository. In App Store Connect it goes in *Product Page Information*, *Header and Search Results*, *Header*; *Preview* shows it on each device. Leave *Search Results* empty: the preview and the pictures of the app stand there instead.
- Google Play takes a YouTube address, not a file: public or unlisted, with no advertising and no age limit. One for each language.
- [Play Shorts](https://support.google.com/googleplay/android-developer/answer/17165227) is a feed of upright videos inside Google Play, uploaded as files of 10 to 60 seconds. On 29 December 2026 it is only for the partners Google chooses, and only in the United States. `google-play/phone.mp4` in English has the right shape and length, should *Play Shorts* appear under *Store presence*.
- The frames come from the real interface, drawn on a computer over the invented library. Apple asks for footage captured on a device: if a reviewer objects, record the same walk on an iPhone.

## Steps

### Before any of them

- Put `privacy.html` at a public address.
- Better than the public demo: a test server for the reviewers, with a user of its own and music that may be shared.
- Install the signed build on a real phone, a real tablet and a real PC, and try sign-in, downloads and playback in the background.

### Google Play

1. The upload key exists already: never make another. Keep the file and its password in two safe places, outside the repository.
2. The Build workflow signs with it through the `ANDROID_KEYSTORE_*` secrets. To sign on this computer, write `android/key.properties`, which git ignores, with `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.
3. Build the bundle with `flutter build appbundle --release`, or take `store-android` from the workflow.
4. In the Play Console, create the app, accept Play App Signing, and paste the texts, the answers and the pictures of this page, and the YouTube address of the video.
5. A personal account made after November 2023 needs a closed test first: twelve testers for fourteen days in a row.
6. Record the video of the foreground service on a phone: press Play, go to the home screen, show the notification with the music going, stop it from there.

### Microsoft Store

1. In Partner Center, reserve the name Flumael and open **Product identity**.
2. Compare its three values with `identity_name`, `publisher` and `publisher_display_name` under `msix_config` in `pubspec.yaml`. They must be the same, to the letter.
3. Take the `store-windows-*` packages from the workflow. The Store signs them.
4. Paste the texts, the answers and the pictures of this page. Add the video with its thumbnail, and the super hero art.

### App Store

It needs a Mac and a paid Apple Developer account, signed in to in Xcode.

1. **Mac:** `tool/store/mac.sh` archives the app, signs it for the store and uploads it, each a step of its own. The same app of App Store Connect holds both: add **macOS** to its platforms first. The app runs in the App Sandbox, in every build. A folder of music opens again by its bookmark, and Discord works only through a linked account, since the sandbox does not reach the Discord app. Outside the store the Mac app needs a Developer ID signature and notarisation. Notarisation asks for the hardened runtime: turn on `ENABLE_HARDENED_RUNTIME` in `macos/Runner.xcodeproj` together with that signature, not before. In a release build signed ad hoc it refuses the bundled libraries, and the app does not open.
2. **Privacy manifest:** `PrivacyInfo.xcprivacy`, the same in `ios/Runner` and `macos/Runner`, declares no tracking, the data of a linked Discord account as App Store Connect has it, and the reasons for reading preferences, file dates, the free space and the system clock (Discord's SDK, which has no manifest). A new use of an API on Apple's list needs its reason there.
3. **Encryption:** rooms and friends use standard algorithms (Ed25519, X25519, ChaCha20-Poly1305) that the system does not provide, in a protocol of the app's own. For those Apple asks only for the French encryption declaration, and only of an app that is in France. So the app stays out of France: untick it in **Pricing and Availability** before the first submission. `ITSAppUsesNonExemptEncryption` is then `NO` in both `Info.plist`, and App Store Connect does not ask at each upload. To add France, upload the declaration first, then set the key to `YES` with the code Apple gives, in `ITSEncryptionExportComplianceCode`.
4. **Licences:** libmpv and libsmb2 are LGPL. The app has to keep them as separate frameworks and say where their sources are.
5. **iPhone and iPad:** archive in Xcode with the team, upload, and try it with TestFlight.
6. In App Store Connect create the app with English (U.S.) as its first language, add Italian, and paste the texts, the pictures and the videos of this page. Category: Music.
7. App privacy: **User ID** (App Functionality) and **Product Interaction** (Analytics, App Functionality), both linked to the user, none for tracking. It is what a linked Discord account sends to Discord.

### Linux

The AppImage and the `.tar.gz` of a GitHub release work without a store. [The license](../../LICENSE) lets nobody else republish the app: a store that builds or hosts it itself needs the owner's permission, and shows it as proprietary. The metainfo file, with the texts and the pictures in both languages, is ready, and its addresses open once the repository is public.

- **Flathub:** its rules, read on 24 December 2026, let nobody submit a manifest written with the help of an AI, nor let an AI open the request or answer the reviewers. The rest that was made with one must be declared, and a reviewer may refuse the app for it. So the manifest and the request are the owner's to write by hand. It must also build libmpv and libsmb2 from their sources.
- **Snap Store:** it takes the same pictures, five of them, up to 2 MB each, and the banner. The package is still to be made.
