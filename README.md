# Leeeft

Simple iOS workout progress tracker.

## Firebase App Distribution

The project is configured with bundle id `com.joetr.leeeft` and includes `Leeeft/GoogleService-Info.plist` for Firebase project `leeeft-84014`.

Firebase App Distribution uploads an `.ipa`, so you still need Apple signing set up in Xcode with an Apple Developer account and a Development, Ad Hoc, or Enterprise provisioning profile that includes your testers' devices.

### Build an IPA

1. Open `Leeeft.xcodeproj` in Xcode.
2. Select the `Leeeft` target, then set your Apple developer team under **Signing & Capabilities**.
3. Pick **Product > Archive**.
4. In Organizer, choose **Distribute App** and export an Ad Hoc or Development `.ipa`.

### Upload with Firebase CLI

Install or update the Firebase CLI, then sign in:

```sh
firebase login
```

Upload the exported `.ipa`:

```sh
firebase appdistribution:distribute /path/to/Leeeft.ipa \
  --app 1:1058043802802:ios:21f0c55922c8ed7ac205ab \
  --release-notes "Leeeft beta build" \
  --testers "person@example.com"
```

You can replace `--testers` with a tester group:

```sh
firebase appdistribution:distribute /path/to/Leeeft.ipa \
  --app 1:1058043802802:ios:21f0c55922c8ed7ac205ab \
  --release-notes "Leeeft beta build" \
  --groups "ios-testers"
```
