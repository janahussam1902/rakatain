# Rakatain

Quran and daily worship companion for Android and iOS, built with Flutter. It works offline first: the mushaf, prayer times, adhkar, habits and memorization all run on the device, and an account only adds sync and community features.

## About the author

**Jana Hussam** is a software engineer focused on AI solutions and business systems, with a B.Sc. in Computer Science (AI specialization) from the Arab Open University, Egypt.

## Requirements

- Flutter stable (3.35 or newer; checked against 3.47)
- Android Studio with the Android SDK, and JDK 17
- A Mac with Xcode, or a cloud Mac such as Codemagic, for iOS builds

## Run

```bash
flutter pub get
flutter analyze
flutter run
```

Without configuration the app runs in device-only mode. To enable accounts, sync and the community features, create a Supabase project and run with your keys:

```bash
cp config/example.json config/dev.json
flutter run --dart-define-from-file=config/dev.json
```

## Project layout

```
lib/
  app/            application shell, routes, providers, notification and alarm routing
  core/
    content/      read-only content: mushaf, hadith table, lessons
    data/         AppStore (all user data) and the sync service
    db/           encrypted SQLite store and forward-only migrations
    domain/       pure logic: prayer schedule, hijri, khatma, spaced review, intent matching
    platform/     contracts for device features and their implementations
    theme/, ui/   design tokens and the shared widget kit
  features/       one folder per product area
assets/content/   bundled religious content (see docs/CONTENT_REVIEW.md)
supabase/         database migrations and edge functions
```

## Principles the code enforces

- **Religious text comes from data, by id.** Verses are read from the bundled mushaf by surah and ayah, and every verse and hadith shown carries its reference. The SHA-256 fingerprint of the bundled mushaf is kept in `docs/quran.sha256`.
- **"Agreed upon" is computed.** A hadith shows as agreed upon only if its sources include both Sahih collections. Weak narrations are not displayed.
- **Private stays on the device.** Repentance notes, personal duas, kin lists and children's progress are never added to the sync outbox.
- **Default deny on the server.** Every table has row level security, users can only reach their own rows, and deleting an account removes all of them.
- **The model never writes scripture.** Fixed commands are matched on the device. The optional gateway returns verse numbers only, and replies that quote text are rejected.

See [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md) before publishing.

## Licence

Copyright (c) 2026 Jana Hussam. All rights reserved. Third-party notices are in [NOTICE.md](NOTICE.md).
