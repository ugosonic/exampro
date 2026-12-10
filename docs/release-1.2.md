# Life in the UK Test 1.2.0 (3)

The display name is now Life in the UK Test throughout Android, iOS, web, welcome, login and Profile. Offline entry remains available to users who have installed the app. There is no advertising SDK, advertising permission, ad network configuration or ad placement in the app. The £5 purchase price is set separately by the owner in Play Console; this update does not publish the app or change store pricing.

Home now has a dedicated Practice test entry: 24 questions, no timer, immediate answer explanations. Users can start one while retaining an older saved session. The existing timed mock and 115 UK test library remain available.

## Optional test date

On first visiting Home after this update, a calendar/date and time picker offers test-date setup. Skip for now and the normal Back action let the user continue practising. Home and Profile also offer Set test date afterwards. Setting a date shows a live days/hours/minutes/seconds countdown. The date and all preferences are encrypted and saved locally in a separate file, preserving existing answers and progress.

Reminder notifications are optional. Permission is requested only when the user saves a date with reminders enabled. Upcoming reminders are scheduled one day and one hour before the chosen time. Android uses inexact alarms, with no special exact-alarm permission; device power settings can delay delivery. Changing the date replaces old reminders; removing it cancels them. A permission refusal or notification error leaves the date and countdown saved, with an explanatory status. The app records a personal test-date reminder; it does not book an official test or write to a Google/Apple calendar account.

Date and time are entered and displayed in the device's local time, stored as a UTC instant. Reminder times use that instant, including the timezone offset applicable on the chosen date. Expired dates show that the test date has arrived.

## Occasional store ratings

The native Google Play / Apple StoreKit review flow is requested at a completed-test results screen, after at least three completed 24-question tests and three days of use. It waits two seconds for the results screen and only runs if that screen is still visible. Requests are separated by at least 120 days, persisted across restarts, and are independent of test score. Store unavailability never interrupts practice. The platform controls whether its dialog appears; a request is not proof that a rating was shown or submitted. Sideloaded Android builds cannot validate production Play review behavior.

Plugin reference: https://github.com/britannio/in_app_review

## Android build and store preparation

The phone-test application ID remains com.example.exampro so that the APK can update the previous installation and keep its private progress. The current local release uses the existing development signing key. It is a test APK, not a Play-ready signed upload.

Before first publication, choose a production application ID outside com.example and configure an upload keystore / Play App Signing. Changing the application ID creates a separate installation, so consider exporting or syncing results first. The owner then configures the paid price in Play Console. No in-app purchase or payment screen has been added.

Build the current test APK:

```text
flutter pub get
flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols
```

## Native iOS project

The project includes the Swift Runner, iOS app icons and native launch image, CocoaPods configuration, notification delegate setup, secure storage, native notification scheduling and StoreKit review plugin. The app is built from Flutter into a native iOS application; it is not a hosted web wrapper.

An iOS binary has not been compiled or device-tested in this Windows environment. Xcode and macOS are required: https://docs.flutter.dev/deployment/ios

On a Mac with Flutter, Xcode and CocoaPods installed:

```bash
flutter pub get
cd ios && pod install && cd ..
bash tool/build_ios.sh
```

This produces an unsigned device build at build/ios/iphoneos/Runner.app. For a distributable archive, open ios/Runner.xcworkspace, select Runner, choose the Apple Developer signing Team, replace com.example.exampro with the registered Bundle Identifier, then run:

```bash
bash tool/build_ios.sh --archive
```

The archive command uses flutter build ipa and needs valid Apple signing/provisioning. The resulting archive and IPA are in build/ios. No Apple account, certificate, provisioning profile, store listing or upload was created automatically.

## Validation on 9 December 2026

- Full 20-test suite passed; an additional calendar-confirm/save widget test also passed with the other two calendar widget tests (21 tests covered).
- Flutter analyzer reported no issues in lib and test.
- Version 1.2.0 (3) ARM64 release APK built and installed successfully on the Samsung SM-S918U, retaining the existing application ID and progress.
- APK size: 24,096,020 bytes. SHA-256: dafb67ee921dc99f39587865b58baf471e04457de31b2620022037b81187f76b.
- APK inspection confirmed the display name, encrypted bank integrity, absence of raw question banks and advertising permissions, and preservation of the notification icon resource after shrinking.
- The test-date screen and date picker opened correctly on-device. Reminder permission/scheduling was verified with a fake platform in tests; live notification delivery was not tested while the phone was in use. No temporary test date was saved by the verification steps.
- App-scoped Flutter and Android runtime error logs were empty. Store review display requires store distribution and platform quota; it has not been verified against a live store listing.
- iOS plist, native launch storyboard, and all required icon sizes were statically validated. iOS compilation and signing remain pending access to macOS/Xcode and the owner's Apple signing configuration.

See [store account setup](store-setup.md) for the details to provide later.
