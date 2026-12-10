# Public source checkout

The GitHub repository contains application source, tests, branding and setup documentation. The question bank and its raw curation/database exports stay outside public Git history, along with credentials, signing keys and local build artifacts.

To build a fresh checkout, securely copy the private encrypted asset to assets/content/uk_questions.enc from the maintained local project or the private iOS handoff. The app and content-dependent tests require that file; do not commit it to the public repository. Maintainers keep the curation files separately under tool/content_sources/.

Use Flutter 3.38.10 or later. Follow docs/store-setup.md and docs/billing-server.md for store and server configuration. Production Android signing uses a local LIFEUK_KEY_PROPERTIES path; no signing passwords or private keys belong in Git. Keep deployment credentials in the hosting service's secret configuration.

The maintained local version is 1.3.1+15. Its 43 Flutter tests and analysis passed with the private bank present, and its preview was installed on the Samsung without clearing progress.
