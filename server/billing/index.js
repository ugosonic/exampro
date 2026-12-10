import { createBillingApp } from './app.js';
import { createStoreVerifiers } from './store-verifiers.js';

const app = createBillingApp(createStoreVerifiers(), {
  trustProxy: process.env.TRUST_PROXY_HOPS ? Number(process.env.TRUST_PROXY_HOPS) : false,
});
app.listen(Number(process.env.PORT || 8001), process.env.HOST || '127.0.0.1', () => console.log('Life in the UK billing verifier ready'));
