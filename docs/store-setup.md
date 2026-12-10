# Life in the UK: store setup

## Existing Google Play app

Your approved app is Citizenship Test. Its package **com.zenovtech.citizentest** appears below its name in your screenshot. Keep that identifier and update the existing listing. The name can change without changing the permanent package. [Google app setup](https://support.google.com/googleplay/android-developer/answer/9859152).

1. Open the existing app in Play Console. Go to **Grow users > Store presence > Main store listing** and change **App name** to **Life in the UK**. Update its UK icon, screenshots and description. Save for review.
2. Keep **Monetize with Play > Products > App pricing** set to **Free**. There is no upfront download charge.
3. Under **Products > One-time products** (older consoles: In-app products), create product ID **unlock_all_tests**, name **Unlock all tests**. Configure one permanent non-consumable Buy purchase option and leave it marked as the backwards-compatible option. Do not add rentals or multiple offers for this release. Set the UK price to **GBP 5.00**, or your chosen price, and activate the product, purchase option and regions. The app displays the store's localized price.
4. Upload the production AAB to this existing app's **internal testing track** first. If the console requires a billing-enabled build before creating the product, upload this AAB before step 3. It must use com.zenovtech.citizentest and the existing upload key. Compare its public signing certificate with **Setup > App integrity > App signing > Upload key certificate**. Keep passwords/private keys out of chat.
5. Candidate version code is **15**, following code 13 in the original local source. Check App Bundle Explorer and all tracks; increase the code if any uploaded build already used 15 or higher.
6. Deploy the receipt verifier from server/billing, enable the Google Play Android Developer API, and give its dedicated service account access to this app's purchase/order information. See [billing-server.md](billing-server.md).
7. Add a Play license tester and internal tester, and install from the internal-track Play link. Test free Tests 1-3, locked Test 4, purchase, cancellation, pending payment, restore after reinstall, offline access after verification, and refund/revocation. A sideloaded preview does not prove live billing works. [Google billing testing](https://developer.android.com/google/play/billing/test).
8. Submit the listing/build for review after these checks pass. Local builds do not publish or change the listing automatically.

Tests 1, 2 and 3 and their practice/explanations are free to repeat without an attempt limit. Other tests and practice require one purchase, with no subscription. Restore uses the same platform store account; Google purchases do not transfer to Apple.

## Apple App Store

The native project uses explicit Bundle ID **com.zenovtech.lifeintheuktest** and team **FM7YBPLVLB** from your Apple screenshot. On Register an App ID, enter description **Life in the UK**, select **Explicit**, and keep that Bundle ID. These app features need no extra App ID capability checkboxes. Local reminders use runtime permissions, not Push Notifications.

1. On a Mac install Xcode and its components, Flutter **3.38.10 or later**, and CocoaPods. Run flutter pub get and pod install, then open ios/Runner.xcworkspace. Select your team in Signing & Capabilities. [Flutter iOS release guide](https://docs.flutter.dev/deployment/ios).
2. In [App Store Connect](https://appstoreconnect.apple.com), choose Apps > + > New App. Name **Life in the UK**, platform iOS, select your registered bundle, a primary language and an internal SKU such as LIFEUK001. Set the download price to Free.
3. Under General > App Information, copy the numeric **Apple ID**. This differs from your email and Team ID. [Apple app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information).
4. Under Monetization > In-App Purchases create a **Non-Consumable**, product ID **unlock_all_tests**, named **Unlock all tests**. Configure its price, localization and review screenshot. Submit the first purchase with the app version. Complete Apple's paid-app agreement, tax and banking requirements.
5. Under Users and Access > Integrations > In-App Purchase, create an App Store Server API key. Configure its issuer ID, key ID, private .p8 file, numeric Apple ID and Apple root certificates on the server. Never bundle private credentials in the app/source archive.
6. Run `bash tool/build_ios.sh --archive` on the Mac to produce a signed IPA; without `--archive`, the script produces an unsigned device build. Validate with Xcode and test purchases/restoration in TestFlight/Sandbox. The Windows handoff is native iOS source, not a signed IPA.

Needed for live completion: numeric Apple ID, access to the build Mac and the normal secure server deployment process. Leave private API/signing credentials in platform/server secret stores.

The Android client uses the standard backwards-compatible Buy option. Google makes the first created Buy option backwards compatible by default. [Google one-time purchase options](https://developer.android.com/google/play/billing/one-time-product-multi-purchase-options-offers).
