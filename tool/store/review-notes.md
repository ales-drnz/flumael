# Notes for the reviewers, from 0.1.1

What to paste in each store. They say what Friends and rooms are, and where **Block** is. Nothing in them may say more than the app does: read them again when Friends, rooms or the rules change.

There is no way to report a person, and the notes say so. The reason is in the text: there is no server and no account, so nothing could be done with a report. If a store asks for one anyway, decide then.

Before sending them: the guide with the sharing rules must be public, and the walk to the demo server tried once in the app of that version.

## App Store

*App Review Information, Notes.* For TestFlight too.

```text
No account is needed. On the first screen press "Jellyfin", type https://demo.jellyfin.org/stable and press "Continue". The username is demo: leave the password empty and press "Connect". It is the public demo server of the Jellyfin project, with a few songs. "Later" skips the questions that follow.

FRIENDS AND LISTENING ROOMS (Guideline 1.2)
Flumael is a music player. These two features are optional and off at first. People who know each other can see what the other is playing, or hear the same song together.

What people see of each other: a name, a picture, a room's name and the music. There is no chat, no comments, no posts and no public feed. The only people the app can find are on the same local network.

How it works: devices connect directly to each other, on the same network or through a link that a person sends. We run no server and there are no Flumael accounts. Names and pictures never reach us, so there is nothing we could review or remove. For this reason the safeguard is blocking, in the hands of the person using the app, and not a report sent to us.

Safeguards:
1. Rules. Before Friends is turned on, or a room is opened or joined, the app shows "Sharing rules" and asks to accept them: nothing sexual, violent, hateful or illegal in names and pictures, no impersonation, no harassment.
2. Consent. Friends must accept each other. Unless the host changes it, the host decides about each new person who asks to come in.
3. Pictures. An unknown person who sends a request is shown with an initial, not with their picture.
4. Block. It is in the menu of a friend, in a request, and for a person in your room. It ends the friendship, takes them out of your room and refuses their device from then on.
5. The list of blocked people is in Settings, Sharing, Blocked people.
6. Contact: our address is in the privacy policy.

To test it, use two devices on the same network:
1. On both, open Friends, press "Turn on", then "Accept and continue".
2. On one, press "Add friend" and add the other. On the other, accept the request.
3. Open the menu of the friend and press "Block".

Discord (Settings, Sharing) is optional and off at first. It is only for people aged 16 or over, and the app needs no Discord account.
```

## Google Play

*App content, App access.* Short on purpose: the field is small.

```text
No account needed. Press Jellyfin, type https://demo.jellyfin.org/stable, Continue. Username demo, no password, Connect. "Later" skips the questions.

Friends and rooms: optional, off at first. No chat or public feed, no server of ours: devices connect directly. Rules must be accepted first. People see a name, a picture and the music. "Block" is in a friend's menu, in requests and in a room's people. Blocked people: Settings, Sharing. Test with two devices on one network.
```

In the content rating: users can interact, yes. Users can be blocked, yes. Users can be reported, no.

## Microsoft Store

*Submission options, Notes for certification.*

```text
No account is needed. On the first screen press "Jellyfin", type https://demo.jellyfin.org/stable and press "Continue". The username is demo: leave the password empty and press "Connect". It is a public demo server with a few songs. "Later" skips the questions that follow.

FRIENDS AND LISTENING ROOMS (policy 11.12)
Optional and off at first. People who know each other can see what the other is playing, or hear the same song together. They see a name, a picture, a room's name and the music. There is no chat, no posts and no public feed.

Devices connect directly to each other. We run no server and there are no Flumael accounts. Names and pictures never reach us, so there is nothing we could review or remove. For this reason the safeguard is blocking, and not a report sent to us.

1. Rules: the app shows "Sharing rules" and asks to accept them before these features are used. They are also in the guide on our site.
2. Consent: friends must accept each other. Unless the host changes it, the host decides about each new person who asks to come in.
3. Pictures: an unknown person who sends a request is shown with an initial.
4. "Block" is in the menu of a friend, in a request, and for a person in your room. It refuses their device from then on. The list is in Settings, Sharing, Blocked people.

To test it, use two devices on the same network. On both, open Friends, press "Turn on", then "Accept and continue". On one, press "Add friend" and add the other. Accept on the other, then press "Block" in the friend's menu.

Discord (Settings, Sharing) is optional and off at first, only for people aged 16 or over.
```
