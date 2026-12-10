# Life in the UK Test (Free) — mobile update

## Delivered behaviour
- UK shield icon; Android, iOS and web display names and icons updated.
- Eight-second Flutter welcome animation: shield entrance, subtle movement, short welcome copy, Zenovtech and info@zenovtech.com. Reduced-motion settings suppress decorative motion.
- Redesigned sign-in, working password visibility, registration/password-reset requests through the existing service, and a free offline entry path.
- UK-only offline library: 2,176 unique questions, 115 tests of 24 distinct questions, practice explanations, multi-answer support, 45-minute timed tests, bookmarks and answer review.
- Answers, checked answers, resume position, timer deadline, bookmarks and completed results persist on each interaction.
- Account-scoped progress; first account may adopt guest progress once. Accounts thereafter keep separate saves.
- Profile can merge existing account results and upload completed numbered-test results/bookmarks using the existing authenticated /sync/user-progress API. Active tests and study-all sessions remain local to this installation. Restored historical scores are preserved.
- Local practice does not use catalog or question HTTP endpoints. The bank decrypts once and is preloaded during the requested welcome animation.

## Recovered content
The previous project is at C:/Users/ugoso/Documents/app/exampro. Its production service is https://citizentest.zenovtech.com.
Recovery used a read-only snapshot from the existing service, the saved study-guide question-bank.json, and UK CSV exports in Downloads. No production database records were edited.

The live snapshot contained 3,869 total questions and 165 tests across four country categories. Its UK category linked 2,108 questions across 115 tests. Recovery merged the UK material with the additional local banks and removed 1,169 repeated input entries. It excluded 50 non-UK tests.

See question-import-report.json for sources and counts. Ten malformed records were rejected; 70 alternative-answer variants with matching stems were recorded for review rather than added as duplicate questions. The first valid canonical version was retained. Valid duplicate questions were reused for legacy broken slots. Six tests still needed unique replacement questions to reach 24, so those slots were filled from the recovered UK bank, prioritising the same topic. The report lists those adjustments.

This is an import and structural validation, not a complete editorial or factual audit of the recovered material. The application's original content permission record is retained in the earlier project's December 6 import files.

## Encryption and its limits
The shipped question asset is assets/content/uk_questions.enc, authenticated with AES-256-GCM. Plaintext source JSON and CSV files are not Flutter assets and are not packaged in the APK.
Progress uses AES-256-GCM with a random per-installation key kept in platform secure storage. Saves are serialised and replaced via a flushed temporary file. A write error rolls back the visible change; an unreadable save is preserved rather than silently reset.
Android app backup is disabled. Release builds use Dart obfuscation; symbol files stay outside the APK.

An offline app must decrypt questions on the device. These measures deter casual extraction; they cannot guarantee that a determined person controlling the device cannot recover displayed content. The existing website's /sync/snapshot endpoint is publicly readable. Protecting that remote endpoint requires a separately reviewed server change; it has not been changed by this mobile update.

## Online service
API_BASE_URL defaults to https://citizentest.zenovtech.com and can be overridden with --dart-define. The app uses the existing sign-in/register/reset and authenticated progress endpoints, not Firebase admin credentials. No server secrets are bundled.
Only the user's explicit Update online action runs progress sync. Completed numbered-test results and existing account bookmarks can be restored. Historical scores are preserved without recalculating them against the deduplicated bank. In-progress answers and the precise active-test ordering remain local. Legacy deduplication can change the canonical question ID for a repeated question; unmatched legacy answer IDs are not restored as another question.
Cloud behaviour is verified with a mocked contract. A real user login and end-to-end cloud update require the user's credentials and have not been performed automatically.

## Branding asset
Built-in image_gen mode created the master at assets/branding/uk_logo.png. tool/prepare_branding.py produces platform sizes without changing the artwork.
Prompt: “Create one polished square mobile app icon for a British citizenship practice app called Life in the UK Test (Free). No text or lettering. A bold clean Union Jack motif inside a modern rounded shield, with a small clear white checkmark integrated into its lower half to signal learning and readiness. Midnight navy background, restrained royal blue and British red, crisp white, subtle depth, professional educational brand. Centered composition with generous safe margins suitable for Android adaptive icon cropping. Icon fills a square canvas, no outer device mockup, no watermark, no extra symbols. Flat vector-like clean edges, highly readable at small sizes.”

## Build and checks
Use Flutter 3.35 / Dart 3.9 or compatible versions. Restore packages with flutter pub get.
To regenerate bundled content: python tool/recover_question_bank.py, then dart run tool/package_bank.dart.
Run flutter test and flutter analyze.
Build: flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols.
The installation keeps the existing Android application ID com.example.exampro so it updates the previously installed app.

## Final validation (9 December 2026)
- Flutter analyzer: no issues in lib and test.
- All 11 unit, widget and golden tests passed, including encrypted-bank integrity, restart persistence, save failure, account isolation, cloud-contract failure and historical-score preservation.
- ARM64 obfuscated release APK: version 1.1.0 (2), 22,790,298 bytes. SHA-256: fba4f71f097398d4dffe07c705b808ec86e721ae4f99bd451cf82782895b84e7.
- APK inspection confirmed the encrypted bank matches the source asset and raw question-bank JSON files are absent.
- Installed successfully as an update on the connected Samsung SM-S918U.
- On-device checks confirmed free offline entry, answer checking, bookmarking, encrypted progress restoration and resuming at question 2 after a full process restart. No Flutter or Android runtime errors were found in the scoped app log.
