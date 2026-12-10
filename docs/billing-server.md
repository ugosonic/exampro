# Receipt verification service

server/billing adds /billing/config and /billing/verify to https://citizentest.zenovtech.com. It does not replace existing authentication/progress routes or require the question database. It has not been deployed by the local build. Until the configured service and native product are available, the purchase button stays disabled; the three free tests still work.

## Deployment

Use Node 20+ (Dockerfile uses 22). Run npm ci, npm test, npm start. Default port 8001. Set variables from .env.example through the server secret manager. Keep private keys out of the client, repository, Docker image and handoff ZIP. Bind to a private interface/container network, use a restart policy and the existing HTTPS reverse proxy.

Example addition inside the existing Nginx HTTPS server block, if the verifier runs on the same host:

```nginx
location /billing/ {
    proxy_pass http://127.0.0.1:8001;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $remote_addr;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_connect_timeout 5s;
    proxy_read_timeout 30s;
    client_max_body_size 16k;
}
```

Set TRUST_PROXY_HOPS=1 only when this single trusted proxy is the sole public entry. Adapt networking for containers. Validate Nginx configuration before reloading. Keep other routes unchanged. Verification has per-IP rate limits and avoids logging tokens/upstream errors; do not log request bodies in the proxy.

## Google Play

Enable Google Play Android Developer API in Google Cloud. Create a dedicated service account and grant the Play Console permissions needed to read orders/purchases for **com.zenovtech.citizentest**. Use Application Default Credentials (workload identity preferred, or GOOGLE_APPLICATION_CREDENTIALS pointing to a server-only JSON). Enable GOOGLE_BILLING_ENABLED only after permissions/credentials work. Product is the non-consumable **unlock_all_tests**.

The service calls purchases.products.get with the fixed package and product. Pending, cancelled/refunded, consumed and invalid purchases are rejected. API/network failures return 503 and preserve cached offline access. The native app acknowledges after server verification AND encrypted saving. Test acknowledgement on a real internal-track purchase; Google automatically refunds transactions not acknowledged by its deadline. [Google security guidance](https://developer.android.com/google/play/billing/security), [one-time lifecycle](https://developer.android.com/google/play/billing/lifecycle/one-time).

## Apple

Set APPLE_BILLING_ENABLED, APPLE_KEY_ID, APPLE_ISSUER_ID, APPLE_PRIVATE_KEY_FILE, numeric APPLE_APP_ID and APPLE_ROOT_CA_DIR. Get certificates only from [Apple PKI](https://www.apple.com/certificateauthority/). Fixed bundle **com.zenovtech.lifeintheuktest**, product **unlock_all_tests**. Apple's official library fetches transactions and verifies the signature/certificate chain, environment, bundle and app ID before checking product/type/revocation.

Set APPLE_ALLOW_SANDBOX=true deliberately for TestFlight/review tests: it allows Sandbox fallback when production reports the transaction absent. Test both environments. Server credentials are necessary; unverified client receipts never grant access. [Apple server library](https://github.com/apple/app-store-server-library-node).

## Validation and limits

/billing/config returns productId unlock_all_tests and true only for configured stores. Invalid requests return 400, unconfigured/upstream failures 503. A real valid receipt returns matching store/product and active:true. Complete actual Play internal-track and Apple Sandbox purchase/cancel/pending/restore/offline/refund checks before rollout. Automated tests use fake store responses and cannot replace these account-specific checks.

No server notification database is included. Online refresh checks refunds; verified offline access survives temporary disconnection. Immediate offline revocation and impossible-to-extract offline question content cannot be guaranteed. Purchases remain store-account based, separate from app profile sign-in.
