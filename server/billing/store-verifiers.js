import fs from 'node:fs';
import path from 'node:path';
import { GoogleAuth } from 'google-auth-library';
import { AppStoreServerAPIClient, Environment, SignedDataVerifier } from '@apple/app-store-server-library';

export const PRODUCT_ID = 'unlock_all_tests';
export const ANDROID_PACKAGE = 'com.zenovtech.citizentest';
export const APPLE_BUNDLE = 'com.zenovtech.lifeintheuktest';

export function googlePurchaseResult(data) {
  if (data.purchaseState === 2) return { active: false, reason: 'pending' };
  if (data.purchaseState === 1) return { active: false, reason: 'revoked' };
  if (data.purchaseState !== 0 || data.consumptionState !== 0 ||
      (data.productId && data.productId !== PRODUCT_ID) || (data.quantity != null && data.quantity < 1)) {
    return { active: false, reason: 'invalid' };
  }
  return { active: true, reason: 'verified' };
}

export function applePurchaseResult(data) {
  if (data.bundleId !== APPLE_BUNDLE || data.productId !== PRODUCT_ID ||
      data.type !== 'Non-Consumable' || !data.transactionId) return { active: false, reason: 'invalid' };
  if (data.revocationDate != null) return { active: false, reason: 'revoked' };
  return { active: true, reason: 'verified' };
}

export function createStoreVerifiers(env = process.env) {
  const googleReady = env.GOOGLE_BILLING_ENABLED === 'true';
  const googleAuth = new GoogleAuth({ scopes: ['https://www.googleapis.com/auth/androidpublisher'] });
  const roots = env.APPLE_ROOT_CA_DIR && fs.existsSync(env.APPLE_ROOT_CA_DIR)
    ? fs.readdirSync(env.APPLE_ROOT_CA_DIR).filter(n => /\.(cer|pem)$/i.test(n))
      .map(n => fs.readFileSync(path.join(env.APPLE_ROOT_CA_DIR, n))) : [];
  const appleReady = env.APPLE_BILLING_ENABLED === 'true' && Boolean(env.APPLE_KEY_ID && env.APPLE_ISSUER_ID &&
    env.APPLE_PRIVATE_KEY_FILE && fs.existsSync(env.APPLE_PRIVATE_KEY_FILE) &&
    /^\d+$/.test(env.APPLE_APP_ID || '') && roots.length);
  const appleKey = appleReady ? fs.readFileSync(env.APPLE_PRIVATE_KEY_FILE, 'utf8') : '';
  return {
    ready: { google_play: googleReady, app_store: appleReady },
    async google(purchaseToken) {
      const auth = await googleAuth.getClient();
      try {
        const response = await auth.request({
          url: `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${ANDROID_PACKAGE}/purchases/products/${PRODUCT_ID}/tokens/${encodeURIComponent(purchaseToken)}`,
          method: 'GET', timeout: 10000,
        });
        return googlePurchaseResult(response.data);
      } catch (error) {
        if ([404, 410].includes(error.response?.status)) return { active: false, reason: 'invalid' };
        throw new Error('store_unavailable');
      }
    },
    async apple(transactionId) {
      const environments = env.APPLE_ALLOW_SANDBOX === 'true'
        ? [Environment.PRODUCTION, Environment.SANDBOX] : [Environment.PRODUCTION];
      for (const environment of environments) {
        const client = new AppStoreServerAPIClient(appleKey, env.APPLE_KEY_ID, env.APPLE_ISSUER_ID, APPLE_BUNDLE, environment);
        try {
          // Fetch the transaction from Apple. Never decode an unverified client JWS.
          const response = await client.getTransactionInfo(transactionId);
          const verifier = new SignedDataVerifier(roots, true, environment, APPLE_BUNDLE, Number(env.APPLE_APP_ID));
          const data = await verifier.verifyAndDecodeTransaction(response.signedTransactionInfo);
          if (String(data.transactionId) !== transactionId) return { active: false, reason: 'invalid' };
          return applePurchaseResult(data);
        } catch (error) {
          if (error.httpStatusCode === 404 || error.apiError === 4040010) {
            if (environment !== environments.at(-1)) continue;
            return { active: false, reason: 'invalid' };
          }
          throw new Error('store_unavailable');
        }
      }
      return { active: false, reason: 'invalid' };
    },
  };
}
