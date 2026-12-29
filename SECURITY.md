# Security

## Reporting a vulnerability

Please report privately through
[GitHub Security Advisories](https://github.com/ales-drnz/flumael/security/advisories/new),
not in a public issue. Do not include real tokens, or logs you have not read:
`flumael.log` can hold server addresses and file paths.

## Threat model

Flumael treats every network peer as potentially hostile, friends, room hosts
and media servers included, and every file in a library or share as untrusted
input.

- **What it protects:** server credentials, the device identity key, the
  library, listening history and local files.
- **Friends and rooms** run on a mutually authenticated, encrypted channel
  (`lib/infrastructure/room/secure_channel.dart`). Nothing goes through a
  Flumael server: there is none. What a device holds about offline friends is
  a copy.
- **In scope:** remote code execution, writing outside the app's directories,
  credential leaks, impersonation, unauthorised access to a library or its
  audio, crashes a stranger can cause before authenticating.
- **Out of scope:** a compromised operating system, or a malicious local user
  on the same account.

## Known limits

- **A room's audio and covers travel over plain HTTP.** `/stream`, `/art` and
  `/avatar` are opened by the media player, outside the encrypted channel. A
  token in the URL limits them to what the room shows, but someone on the
  same network can read that traffic and that token.
- **A device's identity is only as checked as its fingerprint.** The
  symbols compared when befriending or letting someone in are a short check
  (about 42 bits), meant for a person comparing them on the spot. An invite
  link, a friend link and a friend's room pin the other device's key; a room found on the network or
  typed by address does not.
- **Plex and Jellyfin over `http://`** send their tokens in the clear, as any
  client would. Use HTTPS where the server offers it.
