# Guide

On a wide window the sidebar has Home, Library, Downloads and Friends, with the albums and playlists you pinned under them and your profile at its foot. Drag the edge of the sidebar or of the player to resize them, or fold them to have more room for the page. On a phone the same sections are in the pill at the bottom, with the search in a circle beside it. Settings and your profile are at the top of the page.

The first time you open it, the app helps you connect a source. It then asks which genres, artists and albums you like, and whether the Library should show everything or only what you choose. You can skip any step. All of this can be changed later in the settings.

## <picture><img src="../imgs/figures/title_download_for_offline.svg" width="28" align="absmiddle" alt=""></picture> Installing

Every file is on the [releases page](https://github.com/ales-drnz/flumael/releases/latest), built by GitHub Actions from the code in this repository.

- **Android**: open the `.apk`. Android asks once to allow installs from the app you opened it with, and Play Protect may say that it does not know the developer. Most devices take `arm64-v8a`.
- **Windows** (10 version 1809 or later, and 11): extract the whole folder and open `flumael.exe`. If SmartScreen stops it, choose **More info**, then **Run anyway**.
- **macOS**: move the app to Applications and open it. When macOS says it cannot check it, go to **System Settings**, **Privacy & Security**, and choose **Open Anyway**.
- **Linux**: the `.AppImage` is the whole app in one file. Make it executable, in its properties or with `chmod +x`, and open it. It needs GTK 3, which nearly every desktop has. To update it, replace the file with the new one: your library and settings are kept elsewhere. Friend links and the notification icon work only if the app is in the applications menu. For that, use a tool that integrates AppImages, or the folder below, which has an installer.
- **Linux, as a folder**: extract the `.tar.gz` where you want to keep it and run `./flumael`. `./install.sh` puts it in the applications menu, and `./install.sh --uninstall` takes it out. To update it, replace the folder.
- **iOS**: sign the `.ipa` with your own Apple ID, using a sideloading tool. With a free Apple ID you have to sign it again every seven days.

If macOS says the app is damaged, run this and open it again:

```bash
xattr -dr com.apple.quarantine /Applications/Flumael.app
```

---

## <picture><img src="../imgs/figures/title_home.svg" width="28" align="absmiddle" alt=""></picture> Home

<picture><img src="../imgs/figures/home.webp" width="100%" alt="Home, and an album opened from it"></picture>

Home shows the music you go back to most, what friends are playing and what was added recently. **For You** has mixes made on your device from your own listening, new every day. How much unfamiliar music they contain depends on how much of it you listen to. In the settings, under Home, you can choose which sections to show and in which order. **Recalibrate**, on the same page, asks again which genres, artists and albums you like. Your history stays as it is.

---

## <picture><img src="../imgs/figures/title_library_music.svg" width="28" align="absmiddle" alt=""></picture> Library

<picture><img src="../imgs/figures/library.webp" width="100%" alt="The Library page and a search"></picture>

- Albums, artists, songs, genres and playlists can each be sorted, and filtered by favourites, downloaded and unplayed. Your favourite songs are the first playlist.
- To keep an album or a playlist at hand, choose **Pin** in its menu. On a wide window pinned items are in the sidebar: drag a cover there to pin it, or drag a pinned item to move it. A song dragged from a list can be dropped on any playlist there. On a phone they come first on Home, in **Pick up where you left off**.
- The search covers all of them. On a computer, start typing on any page to open it.
- From a song, an album, an artist, a genre or a playlist you can start a **radio** of similar music.
- Playlists can be created, renamed and reordered where the server allows it. **Add to playlist**, in the menu of any song or album, shows them beside it: press one to add to it, or press the row to choose several.

---

## <picture><img src="../imgs/figures/title_play_circle.svg" width="28" align="absmiddle" alt=""></picture> Player

<picture><img src="../imgs/figures/player.webp" width="100%" alt="The open player, with its lyrics and its queue"></picture>

The player takes the colour of the cover that is playing, and the rest of the app a lighter tint of it. You can turn off either in the settings, under Appearance, or under Look and language on a phone. On a phone, swipe the player up to open it and down to close it. On a computer, lyrics, queue and room open in its column, or over the whole window.

- **Lyrics** come from the server, the tags of the file or an `.lrc` file next to it. If they include timings, they scroll with the song.
- **Queue**: drag a song to move it, or save the queue as a playlist. It comes back, paused, the next time you open the app.
- **Info** shows the audio format, and whether the server is converting it. When the sound changes on its way to the speakers, the question mark says how and why.

Albums play without gaps between songs. ReplayGain, a ten-band equaliser and the effects are in the settings, under Playback, or under Sound on a phone. Each way of listening, such as headphones or small speakers, keeps its own sound settings.

On Android and iOS, the home screen widget shows the current song in the colour of its cover, with Play and Next. When the app is closed it shows the last song, and Play resumes it without opening the app. On iOS the buttons need iOS 17, and the widget stays empty in an `.ipa` you sign yourself.

On an iPhone or iPad the open player has a button for AirPlay. It opens the system's list of speakers and, where there is room, shows the name of the one in use. As a guest in a room, a speaker over AirPlay can play late: correct it with **Audio delay** in the room, by half a second at most.

| Key | What it does |
| :--- | :--- |
| Ctrl+K, `/`, or just typing | Search (⌘K on a Mac) |
| Space | Play or pause |
| Shift+← and Shift+→ | Back or forward in the song |
| Esc, Alt+← | Back (⌘[ on a Mac) |

---

## <picture><img src="../imgs/figures/title_group.svg" width="28" align="absmiddle" alt=""></picture> Friends and rooms

<picture><img src="../imgs/figures/together.webp" width="100%" alt="A friend, then a listening room"></picture>

Friends are off until you turn them on. Devices then find each other on your network, or through a link you send, and connect directly over an encrypted connection. Compare the eight symbols on both screens before you accept somebody. Friends see your profile, what you are playing and what you have played. A private session hides it from everybody, and you can hide it from one friend alone. The settings, under Sharing, show a picture of what friends and Discord see.

In a **room** everybody hears the same song at the same time. The music comes from the host's library, so guests do not need a server. The host decides who can add songs, change the queue or control the player. The room's settings list the devices that can join without asking. [SECURITY.md](../SECURITY.md) says what these features protect and what they do not.

Discord can show what you are playing. This is off by default: turn it on in the settings, under Sharing. Discord is only for people aged 16 or over, and the app may ask for the month and year of your birth before it turns on. On Windows, Linux and Android the Discord app is enough. On a Mac, an iPhone or an iPad, link your Discord account. A linked account also shows what you play while Discord is closed. The Linux build for Arm does not have this setting, because Discord does not support it.

---

### Sharing rules

They apply to Friends and to rooms, and the app asks you to accept them once.

- Nothing sexual, violent, hateful or illegal in names and pictures.
- Don't use someone else's name or picture.
- Don't harass or threaten anyone.

You can block friends, anyone who sends you a request and anyone in your room: their device can't send you requests or join your rooms. The people you blocked are in the settings, under Sharing.

## <picture><img src="../imgs/figures/title_dns.svg" width="28" align="absmiddle" alt=""></picture> Sources

| Source | What it offers |
| :--- | :--- |
| Plex, Jellyfin | Your libraries, playlists and favourites. The server hears what you play, and changes made elsewhere show at once. The favourites can stay on this device only |
| Samba | A share on your network, read and indexed on the device. Its M3U files are playlists, and **Export playlist** in a playlist's menu writes one |
| Folder | The music already on the device, with the same playlists |

Add as many as you like. In the settings, under Server, each music library is a tile: press one to listen from it. Passwords and tokens are kept in the keychain of the system. On Linux this is the keyring of your desktop.

---

## <picture><img src="../imgs/figures/title_download_for_offline.svg" width="28" align="absmiddle" alt=""></picture> Downloads

Download a song, an album or a playlist from its menu. You can download as much as the device has room for: the app always leaves some space free. With no network, the app shows what is on the device and plays it as usual.

- **Storage**, in the settings, shows how much space is used and how much is free. It can also save the **last songs played** automatically, up to a size you choose. When that is full, the songs you have not played for longest are removed.
- **Mobile data**: large downloads wait for Wi-Fi, unless you confirm them. Automatic saving never uses mobile data.
- **In the background**: on Android 14, iOS 26 and later, downloads continue while you use other apps, and the system shows their progress. On older versions they continue when you open Flumael again.
- **Playlists**: a downloaded playlist is **kept up to date**. Songs added to it are downloaded, and songs taken out are removed from the device, unless you downloaded them separately. This happens only on Wi-Fi and when there is enough space. You can turn it off in the menu of the playlist.
- **Quality** is in the settings, under Playback, or under Quality and lyrics on a phone.

---

## Licenses

**Open source licences**, in the settings under About, has the texts of every license. Flumael itself is under the [PolyForm Strict License](../LICENSE), with a few more permissions: its source can be read, and nobody may republish it. It includes:

- The Dart packages, each under its own license.
- libmpv is LGPL, version 3 or later, and comes with mpv, FFmpeg and the libraries they link. It is built by [libmpv-scripts](https://github.com/ales-drnz/libmpv-scripts).
- libsmb2 is LGPL, version 2.1 or later, and comes with `dart_smb2`. It is built by [libsmb2-scripts](https://github.com/ales-drnz/libsmb2-scripts).
- The Discord Social SDK is Discord's own software, not open source, under its terms. It is in the builds released here, but not in the source.
- libsmb2 uses OpenSSL, and the icons are Google's Material Symbols: both are under the Apache License 2.0.
- The font is Google Sans Flex, under the SIL Open Font License 1.1.
