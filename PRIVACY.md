# Privacy policy

Last updated: 30 December 2026.

Flumael itself does not collect any data and sends nothing to its author. It has no accounts and no server of its own, no crash reporting and no advertising, and no analytics of its own.

## What stays on your device

- The servers you add. Passwords and tokens are kept in the system's protected storage (the keychain, or its equivalent), never in a plain file.
- Your listening history, the music you say you like, what you choose for your Library, the albums and playlists you pin, the favourites you keep on this device, playlists of local folders, downloads, covers and settings.
- An error log, with addresses stripped of passwords and tokens. It never leaves the device by itself.

Removing a server deletes what the app kept for it, and "Erase all data" in the settings deletes everything. A Library you export is a file you save where you like: it holds names, years and the ids your server gives them, never an address or a sign-in. On Android the app's data is left out of cloud backups. On iPhone, iPad and Mac, downloads and covers are left out, while history, playlists and settings are part of the backup you make of the device, on iCloud or on a computer.

## What the app connects to

- **The servers you add** (Plex, Jellyfin, network shares), with the sign-in you give it. Plex and Jellyfin are told what you play, as with their own apps. Their own privacy policies apply to them. While you add a network folder or a Jellyfin server, the app asks the local network which ones are there. The question says nothing about you.
- **plex.tv**, when you sign in to a Plex server. You either type a code on Plex's own page, and the app never sees your password, or give the app your user name and password, which go to Plex over an encrypted connection. Either way Plex answers with the token your server asks for.
- **Friends and listening rooms**, off until you turn them on. Devices connect to each other directly and find each other on the local network: while Friends is on, or a room you host is open, your name can be seen by the other devices on that network. The connection between them is encrypted, except for the audio and the pictures of a room, which travel as plain HTTP between the devices in it. Friends receive your name, your picture, what you play and what you have played, unless you turn on a private session.
- **Discord**, off until you turn it on. The app tells Discord what you are playing, through Discord's own software (the Discord Social SDK): by way of the Discord app on your device, or of your Discord account if you link it. In a room it also tells Discord how many people are listening, or their names if you choose so. While Discord is on, its software may also send Discord statistics about how it is used. The developer does not receive them. The sign-in of a linked account stays in your device's keychain, and unlinking it withdraws it.

Nothing else is contacted.

## Permissions

- **Music and audio** (Android): to read the folders you choose on the device.
- **Notifications**: requests from friends and rooms, and the player's controls.
- **Local network** (Apple systems): to reach your servers and friends.

## Children

The app has no content of its own and collects nothing from anyone, children included.

## Contact

Questions: open an issue at <https://github.com/ales-drnz/flumael/issues>.
