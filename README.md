# Life in the Uk (Free)

Flutter practice-test app for Android, iOS, web, and desktop. The app uses the public API at `https://citizentest.zenovtech.com`; all database, JWT, SMTP, Firebase Admin, and operator secrets stay on the server.

## Run

Requirements: Flutter 3.35.x / Dart 3.9.x. Windows developers must enable Developer Mode for Flutter plugin symlinks.

```sh
flutter pub get
flutter run
```

No client `.env` file is used. To override the public API for a non-release build:

```sh
flutter run --dart-define=API_BASE_URL=https://citizentest.zenovtech.com
```

Release builds reject non-HTTPS and loopback API origins.

## Production configuration

The confirmed VPS deployment is:

- Compose project: `/opt/citizentest/app/docker-compose.yml`
- Server environment: `/opt/citizentest/app/.env`
- Web root: `/var/www/citizentest-web`
- Public origin: `https://citizentest.zenovtech.com`
- Local API proxy target: `127.0.0.1:18000`
- VPS database connection: private PostgreSQL Unix socket, enabled by `docker-compose.vps.yml`.

The Flutter client must never contain `DATABASE_URL`, `JWT_SECRET`, SMTP credentials, Firebase Admin credentials, or other server secrets.

## Ads

Android and iOS use Google Mobile Ads interstitials with UMP consent. The repository ships with Google's test App IDs and interstitial unit IDs. Replace the manifest App IDs before release and pass production unit IDs at build time:

```sh
flutter build appbundle --release \
  --dart-define=API_BASE_URL=https://citizentest.zenovtech.com \
  --dart-define=ADMOB_ANDROID_INTERSTITIAL_ID=ca-app-pub-REPLACE/REPLACE
```

```sh
flutter build ipa --release \
  --dart-define=API_BASE_URL=https://citizentest.zenovtech.com \
  --dart-define=ADMOB_IOS_INTERSTITIAL_ID=ca-app-pub-REPLACE/REPLACE
```

AdMob's Flutter SDK supports Android and iOS, not Flutter web or desktop. Web monetization requires a separate AdSense or Google Ad Manager web setup.

## Quality commands

```sh
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=https://citizentest.zenovtech.com
```

See `AUDIT_REPORT.md` for the audit findings and `docs/api_contract.md` for the API contract.

Pushes to `main` run the API and/or web deployment workflows when their files change. API deployments check database connectivity; web deployments retain the previous release and expose the deployed commit at `/deployment.json`. See `docs/DEPLOY_HOSTINGER.md` for the production paths and commands.
