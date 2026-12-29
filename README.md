<picture><img src="imgs/figures/banner.svg" width="100%" alt="Flumael. Plays the music on your server, your NAS or this device."></picture>

<p>
<a href="https://github.com/ales-drnz/flumael/releases/latest"><picture><img src="imgs/figures/badge_release.svg" width="113" alt="release 0.1.0"></picture></a>
<a href="https://flutter.dev"><picture><img src="imgs/figures/badge_engine.svg" width="108" alt="Flutter 3.50"></picture></a>
<a href="LICENSE"><picture><img src="imgs/figures/badge_license.svg" width="134" alt="PolyForm Strict"></picture></a>
<a href="https://github.com/ales-drnz/flumael"><picture><img src="imgs/figures/badge_stars.svg" width="66" alt="Star"></picture></a>
<a href="https://discord.gg/g2Qf4Mq9MP"><picture><img src="imgs/figures/badge_discord.svg" width="88" alt="Discord"></picture></a>
<a href="https://www.patreon.com/cw/ales_drnz"><picture><img src="imgs/figures/badge_patreon.svg" width="88" alt="Patreon"></picture></a>
<a href="https://www.buymeacoffee.com/ales.drnz"><picture><img src="imgs/figures/badge_coffee.svg" width="138" alt="Buy Me a Coffee"></picture></a>
</p>

Flumael is a music player for your own collection. It plays from a Plex or Jellyfin server, a network share or a folder on the device. You do not need to register, and there is no server of ours in between.

<p><a href="https://github.com/ales-drnz/flumael/releases/latest"><picture><img src="imgs/figures/link_download.svg" width="136" alt="Download"></picture></a><a href="doc/guide.md"><picture><img src="imgs/figures/link_guide.svg" width="107" alt="Guide"></picture></a><a href="CHANGELOG.md"><picture><img src="imgs/figures/link_changelog.svg" width="140" alt="Changelog"></picture></a></p>

<picture><img src="imgs/figures/home.webp" width="100%" alt="Home on a desktop: an album is opened and played, and the player beside it takes the colour of its cover"></picture>

---

## Features

<table>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_1.svg" width="28" align="absmiddle" alt=""></picture> Your sources</h3>
<p><picture><img src="imgs/figures/feature_1.svg" width="100%" alt="The sources: Plex, Jellyfin, a Samba share and a folder of this device, with Jellyfin chosen. On the right the albums of that server, with the filters for the downloaded and the unplayed ones"></picture></p>
<p>Plex, Jellyfin, Samba shares and local folders. Add as many as you like and switch between them: each has its own library, downloads and history.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_2.svg" width="28" align="absmiddle" alt=""></picture> A player in colour</h3>
<p><picture><img src="imgs/figures/feature_2.svg" width="100%" alt="The player: the cover, the title and the artist, a wavy progress bar and three buttons: previous, a wide pause, next. The next song is already loaded"></picture></p>
<p>The player takes the colour of the cover that is playing, and the rest of the app a lighter tint of it. You can turn off either.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_3.svg" width="28" align="absmiddle" alt=""></picture> Synced lyrics</h3>
<p><picture><img src="imgs/figures/feature_3.svg" width="100%" alt="Five lines of the lyrics of a song: the one being sung is larger, on a card of its own"></picture></p>
<p>Lyrics scroll line by line with the song. They come from the server, the tags of the file or an <code>.lrc</code> file next to it.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_4.svg" width="28" align="absmiddle" alt=""></picture> Daily mixes</h3>
<p><picture><img src="imgs/figures/feature_4.svg" width="100%" alt="On the left the plays of a week, as an example, day by day. On the right the mixes made of them: a daily mix, songs not heard in a while, less played ones by artists you like, and some never played"></picture></p>
<p>New mixes every day, based on what you listen to. They are put together on your device.</p>
</td>
</tr>
<tr></tr>
<tr>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_5.svg" width="28" align="absmiddle" alt=""></picture> Listen together</h3>
<p><picture><img src="imgs/figures/feature_5.svg" width="100%" alt="A listening room: your device plays its own music to three others, a laptop, a phone and a tablet, all in sync. One of them may also add songs. There is no account and no server in between"></picture></p>
<p>Open a room, and friends on the same network hear your music in sync on their own devices. The devices connect to each other directly.</p>
</td>
<td width="50%" valign="top">
<h3><picture><img src="imgs/figures/icon_6.svg" width="28" align="absmiddle" alt=""></picture> Offline</h3>
<p><picture><img src="imgs/figures/feature_6.svg" width="100%" alt="The downloads: 6.4 GB used and 3.6 GB free, two albums on the device and a playlist at 18 songs of 31. They play without a network too"></picture></p>
<p>Download songs, albums and playlists and play them without a connection. A downloaded playlist follows its later changes.</p>
</td>
</tr>
</table>

---

## Install

All builds are on the [releases page](https://github.com/ales-drnz/flumael/releases/latest).

| Platform&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | Minimum&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; | Download |
| :--- | :--- | :--- |
| <picture><img src="imgs/figures/os_android.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;Android | 8.0 (SDK 26) | An `.apk` for `arm64-v8a`, `armeabi-v7a` or `x86_64` |
| <picture><img src="imgs/figures/os_apple.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;iOS | 15.6 | An unsigned `.ipa`, to sign with your own Apple ID |
| <picture><img src="imgs/figures/os_apple.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;macOS | 12.4 | One app for Apple silicon and Intel, in a `.zip` |
| <picture><img src="imgs/figures/os_windows.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;Windows | 10 (1809) | A `.zip` for `x64` or `arm64`, to unpack and run |
| <picture><img src="imgs/figures/os_linux.svg" width="20" align="absmiddle" alt=""></picture>&nbsp;Linux | glibc 2.35 | An `.AppImage` for `x64` or `arm64`, in one file, or a `.tar.gz` |

The Windows and macOS builds are not signed, so the system shows a warning the first time you open them. The [guide](doc/guide.md#installing) explains how to continue.

---

## A look inside

### <picture><img src="imgs/figures/title_library_music.svg" width="28" align="absmiddle" alt=""></picture> Library

<picture><img src="imgs/figures/library.webp" width="100%" alt="The Library: the albums as a grid, then a search and the page of the artist it finds"></picture>

Albums, artists, songs, genres and playlists, with filters for favourites, downloads and music you have not played yet. On a computer, start typing on any page to search.

### <picture><img src="imgs/figures/title_play_circle.svg" width="28" align="absmiddle" alt=""></picture> Player

<picture><img src="imgs/figures/player.webp" width="100%" alt="The open player: the lyrics follow the song, then a song is dragged up in the queue"></picture>

The player has pages for the lyrics, the queue and the audio format. On a wide window it stays next to the page you are browsing.

### <picture><img src="imgs/figures/title_group.svg" width="28" align="absmiddle" alt=""></picture> Friends and rooms

<picture><img src="imgs/figures/together.webp" width="100%" alt="The page of a friend, then a listening room and what a guest may do in it"></picture>

Your friends and the songs they are playing. In a room the music comes from the host, who chooses what guests can do.

### <picture><img src="imgs/figures/title_home.svg" width="28" align="absmiddle" alt=""></picture> On a phone

<table>
<tr>
<td width="33%"><picture><img src="imgs/figures/mobile-home.webp" width="100%" alt="Home and an album on a phone"></picture></td>
<td width="33%"><picture><img src="imgs/figures/mobile-player.webp" width="100%" alt="The player and its lyrics on a phone"></picture></td>
<td width="33%"><picture><img src="imgs/figures/mobile-friends.webp" width="100%" alt="Friends on a phone"></picture></td>
</tr>
</table>

The same app on a small screen, with the player and the sections at the bottom.

---

## Documentation

- [Guide](doc/guide.md): how each part of the app works
- [Building from source](doc/building.md): requirements and commands
- [Privacy](PRIVACY.md) and [security](SECURITY.md): what stays on the device, and what the app connects to
- [CHANGELOG](CHANGELOG.md)

---

## Built with

<picture><img src="imgs/figures/ecosystem.svg" width="100%" alt="dart_plex and dart_jellyfin talk to the media servers, dart_smb2 to the Samba share and mpv_audio_kit plays the sound. Flumael puts them in one app for Android, iOS, macOS, Windows and Linux"></picture>

Flumael is built on four packages by the same author: [mpv_audio_kit](https://pub.dev/packages/mpv_audio_kit), [dart_plex](https://pub.dev/packages/dart_plex), [dart_jellyfin](https://pub.dev/packages/dart_jellyfin) and [dart_smb2](https://pub.dev/packages/dart_smb2). They are on pub.dev for use in other apps.

---

## License

The source code is public for reading, under the PolyForm Strict License with a few added permissions ([LICENSE](LICENSE)). Anyone may use the app. Republishing it, modified or unmodified, is not allowed.

The app bundles libmpv (LGPL, version 3 or later), libsmb2 (LGPL, version 2.1 or later), the Discord Social SDK (Discord's own, not open source) and other works under their own licenses. The full list is in the [guide](doc/guide.md#licenses) and in the app, under Settings, About.

Plex, Jellyfin, Samba and Discord are trademarks of their respective owners. Flumael is not affiliated with them. The music, the covers and the people in the pictures are invented.

You can support the development on [Patreon](https://www.patreon.com/cw/ales_drnz) or [Buy Me a Coffee](https://www.buymeacoffee.com/ales.drnz).

<p><a href="https://ales-drnz.com"><picture><img src="imgs/figures/foot_author.svg" width="50%" alt="Alessandro Di Ronza"></picture></a><a href="https://claude.com/claude-code"><picture><img src="imgs/figures/foot_claude.svg" width="50%" alt="Made with Claude"></picture></a></p>
