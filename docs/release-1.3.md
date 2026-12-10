# Life in the UK 1.3

Display name: Life in the UK. Production Android package: com.zenovtech.citizentest, reusing the approved app. Candidate build 14 follows original local build 13; verify the highest uploaded Play code before submission. Production release requires the original upload signing configuration, with no debug fallback. The preview package com.example.exampro updates the earlier phone prototype and cannot be uploaded to the production listing.

UK Tests 1, 2 and 3 (IDs 7, 10, 11), their practice/explanations and unlimited repeats are free. Non-consumable unlock_all_tests unlocks all 115 tests and 2,176 questions. Store-localized price, restore, pending/cancel handling, verified encrypted offline access and online revocation checks are included. Access guards cover catalogue, details, player/deep links, saved study, quick practice and session creation. Existing progress is retained when access changes.

Store products, API credentials, receipt-verifier deployment and listing changes must be configured before live purchases. See [store-setup.md](store-setup.md) and [billing-server.md](billing-server.md). No remote publication/deployment is performed by a local build. Complete a real internal-track/Sandbox purchase and restore before public rollout.

Native iOS source uses com.zenovtech.lifeintheuktest, team FM7YBPLVLB. Compile/sign on a Mac. The eight-second welcome, offline encrypted bank/progress, password visibility, optional date countdown/reminders and occasional store-rating prompt remain included. Encryption raises the extraction barrier but cannot make offline content unextractable.

## Validation

Flutter 3.38.10 / Dart 3.10.9: all 31 automated tests passed and `flutter analyze --no-pub lib test` reported no issues. The tests cover the actual encrypted question bank, the three free tests, practice/deep-link access checks, purchase cancellation/pending states, verification failures, save-before-acknowledge, restore and acknowledgement retries, offline entitlement retention and revocation races. Existing progress, sign-in, welcome, date and reminder checks also passed.

The receipt service passed all three Node test groups; its production dependency audit reported zero known vulnerabilities. Real Google Play and Apple Sandbox purchases remain a required store-configuration check. Windows cannot compile or sign the native iOS target.

## Production Android artifact

`build/releases/life-in-the-uk-play-1.3.0.aab` built successfully and passed Google bundletool validation. Its packaged manifest confirms com.zenovtech.citizentest, version 1.3.0, code 14 and billing permission, with no advertising-ID permission. The encrypted bank matches the source asset, no raw question/signing-secret assets are present, and all six ELF64 libraries passed 16 KB load alignment checks. Notification icon ic_stat_test is retained.

Size: 46,866,277 bytes. SHA256: `75593a23540873b695d265ec16b4456884f0b61d58f908032c97b415f71f00b2`.

Public upload-certificate SHA256: `1B:3A:25:89:E5:63:0B:6F:88:DF:7E:EA:65:B6:65:BF:BD:EB:2A:A4:93:7E:AD:47:B8:5C:6B:48:0C:C7:CF:56`. Compare this with the existing Play Console upload certificate before uploading. R8 mapping is retained beside the AAB; Flutter symbol files are in build/symbols/android-play.

This certificate matches the original local project's release APK, verified with Android apksigner.

## Samsung preview

`build/releases/life-in-the-uk-preview-1.3.0.apk` built successfully with the prototype package com.example.exampro and development signature. It supports arm64, ARMv7 and x86_64. Its manifest, APK signature, 16 KB ZIP alignment, six ELF64 libraries, encrypted bank and absence of private/raw assets passed checks. Size: 58,929,119 bytes. SHA256: `bfd3b79902bc7e5fab9632b9e0afb43f4aa354f7d45fbfcc4c7a3d9f022c0764`.

Installed in place over version 1.2.0 on the connected Samsung SM-S918U. Android reports version 1.3.0/code 14; the main activity launches successfully. On-device checks confirmed the retained Continue where you left off entry, the first three free tests, Test 1's Practice/Timed test controls, the fourth catalogue item's unlock screen, restore/continue-free controls and a disabled purchase button while billing is unconfigured. No uninstall, clear-data operation or new practice session was performed. Real store billing requires the production package installed through its testing track.
