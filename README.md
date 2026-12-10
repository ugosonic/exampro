# Life in the UK

Offline UK citizenship practice by Zenovtech — info@zenovtech.com.

The app includes a UK shield icon, an eight-second welcome animation, a redesigned sign-in screen, 2,176 recovered and deduplicated UK questions, and 115 tests. Tests 1–3 and their practice are free to repeat. One store purchase unlocks the full library; after verification, study works offline without an app account. Answers, bookmarks, test results and resume positions save locally; Profile provides an explicit online results update through citizentest.zenovtech.com.

Question assets and local progress use authenticated AES-256-GCM encryption. Offline device content cannot be made completely unextractable.

## Run
- flutter pub get
- flutter run

## Verify and build
- flutter test
- flutter analyze
- flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols

See [mobile-update.md](docs/mobile-update.md) for recovery sources, import review notes, security limits, online sync scope, asset provenance and regeneration steps.

Version 1.2 adds an optional test-date countdown and local reminders, a dedicated practice-test entry, and occasional native store-rating requests. See [release notes and iOS build steps](docs/release-1.2.md).

Version 1.3 keeps the approved Play package, makes Tests 1-3 and their practice free, and adds a one-time store unlock. Requires Flutter 3.38.10 or later. See [store setup](docs/store-setup.md), [billing deployment](docs/billing-server.md) and [release notes](docs/release-1.3.md). Production Android builds require the original upload key through LIFEUK_KEY_PROPERTIES; LIFEUK_PREVIEW=true selects the local phone prototype package.

Version 1.3.1 adds a compact upgrade screen, animated progress and readiness chart, optional daily learning reminders, and a library arranged into five handbook chapters and 23 topics. See [release notes](docs/release-1.3.1.md) and [library research and audit](docs/library-research.md).

For a fresh public GitHub checkout, see [private content and build setup](docs/public-source.md). The question-bank asset and credentials are deliberately kept outside public Git history.
