# Crossword English

A Flutter app for practicing English vocabulary through generated crossword
puzzles. Its bundled 7,061-word vocabulary is organized into primary, junior
high, senior high, CET4, and CET6 levels. Players can use across and down clues,
check or reveal answers, choose American or British spelling and audio, and
track learning progress. The app also includes Chinese translations, searchable
word lists, customizable themes, local save/load, and backup import/export.

## Run

```sh
flutter pub get
flutter run
```

## Features

- Generated 31x31 crossword puzzles with up to 12 words
- American and British English spelling and pronunciation
- Vocabulary grouped by primary, junior high, senior high, CET4, and CET6 levels
- English and Chinese meanings
- Learning progress and manually marked learned words
- Saved games and JSON backup import/export
- Light, dark, system, and custom-accent themes
- Flutter desktop, mobile, and web builds

## Development

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Android release

The Android release configuration reads a local `android/key.properties` file.
Keep the keystore and `key.properties` outside version control.

Example `android/key.properties`:

```properties
storePassword=<keystore password>
keyPassword=<upload key password>
keyAlias=upload
storeFile=app/upload-keystore.jks
```

Build a release with:

```sh
flutter build appbundle --release
```

Back up the upload keystore securely. Losing it prevents later app updates
from being signed with the same Android application identity.

## macOS release

The macOS bundle identifier is `io.github.sheepstand.crossword_english`.
For distribution outside local testing, configure an Apple Developer Team,
signing certificate, provisioning profile if required, and notarization in Xcode.

## Assets and licensing

The bundled word list and pronunciation audio are under `assets/`. Verify the
applicable source and redistribution licenses for the vocabulary data and all
audio files before public distribution. Third-party assets must not be
published until their licensing permits redistribution.
