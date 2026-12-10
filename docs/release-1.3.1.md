# Life in the UK 1.3.1

Candidate version 1.3.1+15. Production package com.zenovtech.citizentest; preview package com.example.exampro preserves the installed phone prototype.

The Home screen uses an animated progress ring with correct, revise and remaining segments, readiness percentage and a Continue learning button. The old introductory text and three-free-tests promotion card are removed. Upgrade uses a contrasting gold button; the locked-test screen has a short description, native price/purchase, restore and Not now controls.

The library defaults to five handbook chapters and topic practice; a separate Tests view groups naturally ordered free tests, mixed practice, mocks and pure chapter sets. All question/test IDs and memberships are retained. See [research and audit](library-research.md).

Optional daily learning reminders have a local-time picker, encrypted preferences, permission feedback and separate notification IDs from test-date reminders. They use the device's native time-zone identifier and account for UK daylight-saving transitions. Reminders are off until the user enables them, and scheduling/delivery remains subject to device notification settings.

The existing three free tests and their practice remain free; topic practice filters to the same free question IDs until a verified purchase unlocks everything. No ads are included. Store products/receipt-verifier deployment still require configuration; no store listing or server is published by building locally.

Native iOS source includes the same UI and reminders. Signing and an IPA still require a Mac with Xcode and the Apple account setup.

## Validation

- All 43 Flutter tests passed on the final application source; Flutter analysis reported no issues.
- Question-content audit: all 2,176 question records retain their question text, options, answers, IDs and source data; all 115 test IDs and memberships are unchanged.
- Production Android AAB: version 1.3.1, code 15, package com.zenovtech.citizentest; bundletool validation passed. Encrypted bank matches the source asset, no raw question/private signing files are packaged, and all six ELF64 libraries meet 16 KB segment alignment. Billing permission is present; advertising-ID permission is absent.
- Production signing certificate matches the previous local release. Compare the public upload certificate and highest version code in Play Console before uploading.
- AAB SHA256: ed30bc344eba79ed514b1a1bc04a22cecd8cba81e70457fd237fe1d0db9d43fb.
- iOS source ZIP verified against all 141 current source files, with an executable Unix-line-ending Mac build script and no raw question bank or private keys. This is not an Xcode build or signed IPA.

- Preview APK: version 1.3.1, code 15, package com.example.exampro; Android v2 signature verified, debug certificate matches the installed prototype's previous release, all three ABIs included, 16 KB ZIP/ELF alignment passed, and the encrypted bank matches the current source.
- Preview APK SHA256: 64458ee6180150aedfede7a48671d844fa784c0fa41c5f6c134605d282d326a6.
- Phone installation completed on 10 December 2026: adb install -r succeeded on Samsung SM-S918U; installed version 1.3.1/code 15 confirmed. Saved progress remains visible (12 answered: 7 correct, 5 revise; 2,164 remaining; 5% readiness) and Continue learning remains available. Verified Home chart/gold Upgrade/default-off learning reminder, ordered chapter/topic expansion, three free tests in Tests view, locked-test Upgrade screen and Not now navigation. Returned the app to Home. No app data was cleared, no new test was started and no notification preference was changed. Actual notification delivery and live store purchases were not exercised.

Artifacts:
- build/releases/life-in-the-uk-play-1.3.1.aab
- build/releases/life-in-the-uk-preview-1.3.1.apk
- build/ios-handoff/life-in-the-uk-ios-source-1.3.1.zip
