# Project audit report

Audit updated: 6 December 2026

## Fixed in phases 1-5

- Renamed the app to **Life in the Uk (Free)** across Flutter and every platform target.
- Verified the live VPS layout from Docker/Nginx evidence: `/opt/citizentest/app/.env`, `/opt/citizentest/app/docker-compose.yml`, `/var/www/citizentest-web`, and `https://citizentest.zenovtech.com`.
- Removed client dotenv loading, `vc.env`, bundled secret-capable fields, direct PostgreSQL access, and direct email API keys. The client now contains only public compile-time configuration and defaults to the confirmed HTTPS API origin.
- Removed local/offline password authentication and stopped caching plaintext passwords after API sign-in or registration.
- Removed Stripe/payment screens, routes, dependencies, backend endpoints, Compose variables, admin payment controls, and new-install database payment tables. Existing production payment records are left untouched for safe retention/migration decisions.
- Made all published categories, tests, and questions free; legacy `locked`/`is_pro` columns remain only for backward database compatibility and are no longer access gates.
- Added Google Mobile Ads interstitials on Android/iOS with UMP consent, test IDs, preloading, non-blocking failures, test-entry/test-completion placements, and a 20-unique-question practice checkpoint.
- Added a user-visible **Ad privacy choices** action.
- Protected progress read/write endpoints with JWT authentication and derives ownership from the verified token identity.
- Removed the weak JWT fallback and fail API startup unless `JWT_SECRET` is at least 32 characters.
- Upgraded Express, Firebase Admin, Nodemailer, Multer, PostgreSQL, bcrypt, and JWT dependencies. The API dependency lockfile was refreshed again on 6 December 2026; `npm audit --omit=dev` reports zero vulnerabilities.
- Restricted Android cleartext traffic to debug builds and removed the stale duplicate Android activity.
- Removed tracked credential/scratch/archive artifacts and vendored `node_modules`; added Docker-context exclusions for dependencies and secrets.
- Restored missing Windows CMake and iOS CocoaPods files and regenerated Drift bindings.

## Remaining actions before store release

1. **Rotate exposed credentials.** The removed `assets/env/vc.env` and `.tmp_signin.json` contained credentials. Rotate the VPS database password, JWT secret, sync admin token, and affected user password. Purge those files from Git history; deleting them in the latest commit alone is insufficient.
2. **Implement account recovery/deletion.** The Flutter flows exist, but Express still lacks verified forgot-password/reset and remote account-deletion endpoints. This is required functionality and a store-compliance risk.
3. **Add auth abuse controls.** Add route rate limiting, stronger password policy, normalized email uniqueness, refresh-token rotation/revocation, and session invalidation on password/account changes.
4. **Harden uploads.** Enforce file-size limits, MIME/extension and file-signature checks, non-guessable names, and explicit public/private storage rules.
5. **Protect answer keys if exam integrity matters.** Public snapshots currently include `choices.is_correct` because offline practice needs it. Move grading server-side or encrypt/scope content if answers must remain secret.
6. **Finish sync conflict semantics.** Push/pull logic does not fully propagate deletions and can retain stale local rows.
7. **Confirm Apple identity.** iOS/macOS still use `com.example.exampro`; choose the final Apple bundle ID, register it in Apple Developer and Firebase, then regenerate Firebase configuration before App Store submission.
8. **Configure production advertising IDs.** Replace Google sample App IDs in AndroidManifest/Info.plist, pass production interstitial unit IDs at build time, complete AdMob app verification, UMP messages, `app-ads.txt`, Play Data Safety, and App Store privacy disclosures.
9. **Choose web monetization separately.** AdMob does not support Flutter web or desktop. Use an approved AdSense/Google Ad Manager web integration; desktop has no official Google Mobile Ads SDK.
10. **Expand automated coverage.** Add backend integration tests for auth ownership, rate limits, database failures, uploads, password reset, deletion, and notification delivery.

## Validation evidence

- `flutter analyze`: passed with no issues.
- `flutter test`: all five tests passed.
- Flutter web release build with the confirmed production API: passed.
- Android debug APK with Google Mobile Ads: passed (`build/app/outputs/flutter-apk/app-debug.apk`).
- `node --check server/express/index.js`: passed.
- `npm audit --omit=dev`: zero vulnerabilities (6 December 2026).
- Windows native build reaches plugin compilation but the local Visual Studio installation lacks ATL headers; this is a machine prerequisite, not a Dart failure.
- iOS/macOS native compilation was not possible on Windows.

## December deployment update

- Release version: `1.1.2+13`.
- Fixed database connection failures escaping the reminder scheduler error handler; connection acquisition and queries now have time limits, idle connection errors are handled, and Express returns JSON for async handler failures.
- Added an integration test using a non-responsive PostgreSQL endpoint to verify bounded failures, scheduler retries, protected progress endpoints, and removed checkout endpoints.
- Added a VPS Compose override using the existing host PostgreSQL Unix socket and a database/user-specific password-authentication rule. No public PostgreSQL port or shared database restart is needed.
- The catalog and snapshots expose all content as unlocked; `/config` disables upgrade prompts for older clients. Existing content and historical payment records are retained.
- Updated deployment workflows for the current VPS. API deployments build and restart only CitizenTest; web deployments switch between retained releases and expose the deployed source commit.
- Production AdMob app and ad unit IDs remain pending from the owner; mobile adverts use Google test IDs.
