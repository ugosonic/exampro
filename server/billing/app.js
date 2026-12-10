import express from 'express';
import { PRODUCT_ID } from './store-verifiers.js';

export function createBillingApp(verifiers, { trustProxy = false, clock = Date.now, maxRequests = 60 } = {}) {
  const app = express();
  app.disable('x-powered-by');
  app.set('trust proxy', trustProxy);
  app.use(express.json({ limit: '16kb' }));
  app.use((req, res, next) => { res.set('Cache-Control', 'no-store'); next(); });
  const requests = new Map();
  app.get('/billing/config', (req, res) => res.json({ productId: PRODUCT_ID, stores: verifiers.ready }));
  app.get('/health', (req, res) => res.json({ ok: true }));
  app.post('/billing/verify', async (req, res) => {
    const now = clock();
    if (requests.size > 10000) for (const [ip, record] of requests) if (record.until <= now) requests.delete(ip);
    if (requests.size > 10000 && !requests.has(req.ip)) return res.status(429).json({ error: 'retry_later' });
    let counter = requests.get(req.ip);
    if (!counter || counter.until <= now) { counter = { count: 0, until: now + 60000 }; requests.set(req.ip, counter); }
    if (++counter.count > maxRequests) return res.status(429).json({ error: 'retry_later' });
    const { store, productId, purchaseToken, transactionId } = req.body || {};
    if (productId !== PRODUCT_ID || !['google_play', 'app_store'].includes(store)) return res.status(400).json({ error: 'invalid_product' });
    if (!verifiers.ready[store]) return res.status(503).json({ error: 'billing_not_configured' });
    if (store === 'google_play' && (typeof purchaseToken !== 'string' || purchaseToken.length < 8 || purchaseToken.length > 10000)) {
      return res.status(400).json({ error: 'invalid_proof' });
    }
    if (store === 'app_store' && (typeof transactionId !== 'string' || !/^\d{1,80}$/.test(transactionId))) {
      return res.status(400).json({ error: 'invalid_proof' });
    }
    try {
      const result = store === 'google_play' ? await verifiers.google(purchaseToken) : await verifiers.apple(transactionId);
      return res.json({ store, productId: PRODUCT_ID, active: result.active === true, reason: result.reason });
    } catch (_) {
      // Tokens, receipts, private keys and upstream request URLs are never logged.
      return res.status(503).json({ error: 'store_unavailable' });
    }
  });
  app.use((error, req, res, next) => {
    if (res.headersSent) return next(error);
    res.status(error.type === 'entity.too.large' ? 413 : 400).json({ error: 'invalid_request' });
  });
  return app;
}
