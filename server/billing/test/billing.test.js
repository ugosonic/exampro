import assert from 'node:assert/strict';
import test from 'node:test';
import { once } from 'node:events';
import { createBillingApp } from '../app.js';
import { googlePurchaseResult, applePurchaseResult, PRODUCT_ID, APPLE_BUNDLE } from '../store-verifiers.js';

test('Google verification never grants pending, refunded, consumed or wrong-product receipts', () => {
  assert.equal(googlePurchaseResult({ purchaseState: 0, consumptionState: 0 }).active, true);
  assert.equal(googlePurchaseResult({ purchaseState: 2, consumptionState: 0 }).reason, 'pending');
  assert.equal(googlePurchaseResult({ purchaseState: 1, consumptionState: 0 }).reason, 'revoked');
  for (const data of [{}, { purchaseState: 0, consumptionState: 1 }, { purchaseState: 0, consumptionState: 0, productId: 'other' }, { purchaseState: 0, consumptionState: 0, quantity: 0 }]) {
    assert.equal(googlePurchaseResult(data).active, false);
  }
});
test('Apple grants only the intended non-consumable and rejects revocations', () => {
  const receipt = { bundleId: APPLE_BUNDLE, productId: PRODUCT_ID, transactionId: '1234', type: 'Non-Consumable' };
  assert.equal(applePurchaseResult(receipt).active, true);
  for (const fields of [{ bundleId: 'other' }, { productId: 'other' }, { type: 'Auto-Renewable Subscription' }, { revocationDate: Date.now() }]) {
    assert.equal(applePurchaseResult({ ...receipt, ...fields }).active, false);
  }
});
test('billing endpoints fail closed, validate product/proof, and rate-limit without granting access', async (t) => {
  const calls = [];
  const verifiers = { ready: { google_play: true, app_store: false },
    google: async token => { calls.push(token); if (token === 'outage-token') throw Error('network'); return { active: token === 'valid-token', reason: token === 'valid-token' ? 'verified' : 'pending' }; },
    apple: async () => { throw Error('must not call'); } };
  const server = createBillingApp(verifiers, { maxRequests: 8 }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => new Promise(resolve => server.close(resolve)));
  const base = `http://127.0.0.1:${server.address().port}`;
  const post = body => fetch(`${base}/billing/verify`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body) });
  assert.equal((await (await fetch(`${base}/billing/config`)).json()).stores.app_store, false);
  assert.equal((await post({ productId: 'other', store: 'google_play', purchaseToken: 'valid-token' })).status, 400);
  assert.equal((await post({ productId: PRODUCT_ID, store: 'google_play' })).status, 400);
  assert.equal((await post({ productId: PRODUCT_ID, store: 'app_store', transactionId: '1234' })).status, 503);
  assert.deepEqual(await (await post({ productId: PRODUCT_ID, store: 'google_play', purchaseToken: 'valid-token' })).json(),
    { store: 'google_play', productId: PRODUCT_ID, active: true, reason: 'verified' });
  assert.equal((await (await post({ productId: PRODUCT_ID, store: 'google_play', purchaseToken: 'pending-token' })).json()).active, false);
  assert.equal((await post({ productId: PRODUCT_ID, store: 'google_play', purchaseToken: 'outage-token' })).status, 503);
  await post({}); await post({});
  assert.equal((await post({ productId: PRODUCT_ID, store: 'google_play', purchaseToken: 'valid-token' })).status, 429);
  assert.deepEqual(calls, ['valid-token', 'pending-token', 'outage-token']);
});
