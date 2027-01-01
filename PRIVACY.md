# Privacy policy

Last updated: 1 January 2027. [In italiano](PRIVACY.it.md)

Flumael is made by Alessandro Di Ronza, in Italy, who receives no data from the app. Flumael has no accounts and no server of its own, no crash reporting and no advertising, and no analytics of its own. Some data goes to the services you choose to use with it: they are listed below.

## What stays on your device

- The servers you add. Passwords and tokens are kept in the system's protected storage (the keychain, or its equivalent), never in a plain file.
- Your listening history, your recent searches, the music you say you like, what you choose for your Library, the albums and playlists you pin, the favourites you keep on this device, playlists of local folders, downloads, covers and settings.
- An error log, with addresses stripped of passwords and tokens. It never leaves the device by itself.

Removing a server deletes what the app kept for it, and "Erase all data" in the settings deletes everything. A Library you export is a file you save where you like: it holds names, years and the ids your server gives them, never an address or a sign-in. On Android the app's data is left out of cloud backups. On iPhone, iPad and Mac, downloads and covers are left out, while history, playlists and settings are part of the backup you make of the device, on iCloud or on a computer.

## What the app connects to

- **The servers you add** (Plex, Jellyfin, network shares), with the sign-in you give it. Plex and Jellyfin are told what you play, as with their own apps. They also receive the app's version, the name or model of your device and an identifier made for this installation. Their own privacy policies apply to them. While you add a network folder or a Jellyfin server, the app asks the local network which ones are there. The question says nothing about you. If a server's address starts with http://, what goes to it is not encrypted, sign-in included: use https:// outside your home.
- **plex.tv**, when you sign in to a Plex server. You either type a code on Plex's own page, and the app never sees your password, or give the app your user name and password, which go to Plex over an encrypted connection. Either way Plex answers with the token your server asks for.
- **Friends and listening rooms**, off until you turn them on. Devices connect to each other directly and find each other on the local network: while Friends is on, or a room you host is open, your name, at first that of your device, can be seen by the other devices on that network. The connection between them is encrypted, except for the audio and the pictures of a room, which travel as plain HTTP between the devices in it. Friends receive your name, your picture, what you play and what you have played, unless you turn on a private session. If you block someone, their name, their kind of device and the date are kept on your device, and nobody is told.
- **Discord**, off until you turn it on. The app tells Discord what you are playing, through Discord's own software (the Discord Social SDK): by way of the Discord app on your device, or of your Discord account if you link it. In a room it also tells Discord how many people are listening, or their names if you choose so. While Discord is on, its software may also send Discord statistics about how it is used. The developer does not receive them. The sign-in of a linked account stays in your device's keychain, and disconnecting the account removes it. In this app Discord is only for people aged 16 or over. Before it turns on, the app may ask for the month and year of your birth. It checks them on your device and keeps only whether you are old enough, or when you were found too young, never the date.
- **Your age range**, on an iPhone, an iPad or an Android device, only where the law makes every app ask for it. When it opens, the app asks Apple or Google Play for the range your account shares, such as 13 to 15. Your device may ask you first. The app uses the range only to keep Discord off for people under 16. It does not keep the range or send it to anyone.

Nothing else is contacted.

## Permissions

- **Music and audio** (Android): to read the folders you choose on the device.
- **Notifications**: requests from friends and rooms, and the player's controls.
- **Local network** (Apple systems): to reach your servers and friends.

## Children

The app has no content of its own, and its author receives nothing from anyone, children included. Discord cannot be turned on by people under 16.

## How long data is kept, and your rights

What is on your device stays until you erase it. The author holds none of it, so there is nothing there to see, correct or delete. For what Plex, Discord or a server keeps, ask them.

If you write to the author, your message and address are used only to answer you. You may ask to see, correct or delete them, and you may complain to your data protection authority: in Italy, the Garante per la protezione dei dati personali.

## Contact

About privacy, write to ales.drnz@gmail.com. For anything else, open an issue at <https://github.com/ales-drnz/flumael/issues>, which everybody can read.
