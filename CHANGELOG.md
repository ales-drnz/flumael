## [0.1.1] - Unreleased

**Added**
- The home screen has two widgets, for what is playing and for the day's mixes, in every size. On iPhone and iPad they are on the Lock Screen and in Control Center too.
- Works with CarPlay.
- The music can stop by itself, after some time or at the end of the song.
- The queue can go on with similar music when it ends.
- The profile lists the songs you played last.
- The search remembers the albums, artists, playlists and songs you opened from it.
- A long playlist can be searched, and looked at in another order.
- An artist's singles and EPs stand apart from the albums, and an album's page shows others by the same artist.
- Synced lyrics that run early or late can be moved, song by song.
- A room shows a QR code: point another phone's camera at it to join.
- The speed and the way you are listening can be changed from the player's menu.
- Songs you pick have their buttons at the bottom of the screen, always in sight. On a computer, ⌘A or Ctrl+A picks the whole list.
- On a computer, a cover has a Play button under the pointer, and songs, albums and playlists can be dropped on the player.
- On a Mac, the menu bar has the app's own commands, with keys for the sections and the settings.
- Going back from a page opened in the player brings the player back.
- As the player opens, the song's name and Play travel with the cover, and a new song's name comes in with its cover.
- On a phone, a menu's second level opens in the same card, with a way back.
- On an upright tablet the player fills the window.
- Albums, artists and playlists show their songs sooner, and keep their name and Play at the top while you scroll.
- The Library's sections are all in sight on a phone. Pressing the section you are in goes back to its first page, then to the top.
- An empty page says what to do next.
- With a filter or another order, covers move to their new place.
- A favourite song has a small heart after its name, in every list.
- A quality says how much data it can use in an hour.
- When the sound changes on its way to the speakers, track info shows the song you are playing, before and after, and why.
- A friend can add you by pointing a camera at your QR code, in Friends.
- You can block a person, from a friend's menu, from a request or in your room. They are not told, and the settings have a page with the people you blocked.

**Changed**
- Friends and rooms have a few rules, which you accept once. Friends stays off until you do.
- Who asks to come into your room is shown without their picture, unless you know them.
- Discord is for people aged 16 or over.
- Your profile starts with the device's name, or with its model where the system keeps the name to itself, as on iPhone. You can change it in the profile.
- On a Mac, folders are chosen again once: the app now runs in the system's sandbox.
- On a phone, the settings are a list in groups, and each row says how it is set now.
- In Friends, whoever is listening has a card in the colour of the cover, and one press listens with them.
- A list's order says what comes first, such as "Newest first".
- The settings' Server page is now "Listen from": a tile with a cover for each music library, and one tap to listen from it. If a server does not answer, the page says what to do and what you can listen to meanwhile.
- In Storage, the bar's colours are named under it.
- On a phone, the shuffle and repeat buttons above the queue say in words how they are set.
- The search does not list its best match again under it.

**Fixed**
- A page with nothing in it says so in the middle of the page, and the search says that it found nothing above the keyboard.
- On iPhone and iPad, a folder you added stopped opening once the app was closed. Choose it again once, in the settings, under Server.
- In a listening room, songs could stay silent on the other devices.
- When a list changed while a page was open, or as it closed, the cover went back to the wrong place.
- After a song that did not open, Play did nothing. It now tries again, and says when it can't.
- Plex songs could be skipped after a long pause.
- In the settings, a speed of 1.25 was shown as 1.3.
- Track info called a 24-bit song 32-bit in one place.
- On Android, the icon shown while the app opens was not sharp.
- A song paused near its end and finished later counted as skipped.
- The sleep timer could stop the music the morning after, and Play had to be pressed twice after the last song.
- Similar music did not come if you paused while it was being looked for.
- A song heard partly in a private session was told to your friends when it ended.
- Your friends saw what you had played while Friends was off. They now see only what you play from when you turn it on.
- From CarPlay or a widget, Discord could show a song in a private session.
- With Friends turned off, the device could still be found on your network until it changed.
- The last song before closing the app did not reach your friends.
- When a room's host disappeared, the others were left waiting. They now try to join again.
- A room's link and QR code follow the network, and a very long queue no longer keeps people out.
- A new cover in your files was not shown.
- Songs on a drive that was away lost their plays, and their place in playlists, when it came back.
- An M3U playlist lost songs when one of its folders did not open.
- When the network dropped while a folder was read, songs came in without a name.
- New music was not looked for again if the network was not ready as the app opened.
- With two addresses for a server, the app kept to the one that had stopped answering.
- A song cut short while downloading was kept as whole.
- A song that could not be downloaded never came back to its playlist.
- A heart that could not be removed came back at the top of the favourites.
- A heart given with the server out of reach was lost. It now stays, and the server is told when it answers.
- Removing a downloaded album took its songs from the downloaded playlists that have them too.

## [0.1.0] - 30-12-2026

The first public release.

**Added**
- Plays music from Plex, Jellyfin, Samba shares and local folders, on Android, iOS, macOS, Windows and Linux.
- The interface takes its colour from the cover of the album that is playing.
- Home has new mixes every day, made on your device from what you listen to.
- The Library can show all of your music, or only the albums, artists and songs you choose.
- Songs, albums and playlists can be downloaded. Downloaded playlists are kept up to date.
- The player has synced lyrics, gapless playback, ReplayGain, a ten-band equaliser, and effects for headphones and night listening.
- On Android and iOS, a home screen widget shows the current song, with Play and Next.
- Listening rooms play the same song in sync on several devices in the same network.
- Friends can see what each other is playing. Their devices connect directly, without an account. Off by default.
- Discord can show what you are playing. Off by default, and not available on Linux on Arm.
- The app is in English and Italian.

The [guide](https://github.com/ales-drnz/flumael/blob/main/doc/guide.md) describes everything in detail.
