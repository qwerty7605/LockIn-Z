// Google Play as a shop (see shops.js): asks Google what was paid for.
//
// It signs in as a service account that may only see and answer purchases.
// The account's key, the JSON file Google gives for it, is the secret
// GOOGLE_PLAY_KEY on Cloudflare. Without it, Google can't be asked, and
// purchases wait in the app.
//
// A proof is `plan:<token>` or `refill:<token>`, with the purchase token
// Google Play gave the phone.

const app = 'io.github.qwerty7605.lockin_z';
const api = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${app}/purchases`;
const signInAt = 'https://oauth2.googleapis.com/token';
const scope = 'https://www.googleapis.com/auth/androidpublisher';

/** What it sells, as it's set up in the Play Console. */
const plans = ['basic', 'plus'];
const periods = ['month', 'year'];
const refill = 'refill';

/** How long Google may take to answer. */
const mostMs = 10000;

/** What Google says of a token that was never one, or isn't any more. */
const unknown = ['invalid', 'purchaseTokenNotFound', 'purchaseTokenNoLongerValid'];

/** Google's pass for the service account, until it ends. */
let signedIn = null;

export const googlePlay = {
  async check(proof, env) {
    const { kind, token } = read(proof) ?? {};
    if (!token) return null;
    return kind === 'plan' ? checkPlan(token, env) : checkRefill(token, env);
  },

  async done(proof, bought, env) {
    const { token } = read(proof);
    const what = bought.refill
      ? `products/${refill}/tokens/${token}:consume`
      : `subscriptions/${bought.plan}/tokens/${token}:acknowledge`;
    const answer = await ask(what, env, 'POST');
    if (!answer.ok) throw new Error(`Google Play said ${answer.status}.`);
  },
};

/** Only letters a token has, so a proof can't ask Google for anything else. */
function read(proof) {
  const [, kind, token] = /^(plan|refill):([A-Za-z0-9_-][A-Za-z0-9._-]{9,1999})$/.exec(proof) ?? [];
  return token ? { kind, token } : null;
}

async function checkPlan(token, env) {
  const said = await look(`subscriptionsv2/tokens/${token}`, env);
  if (!said) return null;
  const state = String(said.subscriptionState).replace('SUBSCRIPTION_STATE_', '');
  if (state === 'PENDING') return { wait: true };
  if (!['ACTIVE', 'CANCELED', 'IN_GRACE_PERIOD'].includes(state)) return null;

  const items = (said.lineItems ?? [])
    .map((item) => ({ ...paidPlanOf(item), until: Date.parse(item.expiryTime), item }))
    .filter(({ plan }) => plan);
  // What a change that waits goes on as has no end yet.
  const now = items
    .filter(({ until }) => Number.isFinite(until))
    .sort((one, other) => other.until - one.until)[0];
  if (!now) return null;
  const waiting = now.item.deferredItemReplacement?.productId;
  const next = items.find((other) => other !== now && other.plan === waiting);
  return {
    plan: now.plan,
    every: now.every,
    until: now.until,
    renews: now.item.autoRenewingPlan?.autoRenewEnabled === true,
    next: next ? { plan: next.plan, every: next.every } : null,
    unpaid: state === 'IN_GRACE_PERIOD',
    follows: said.linkedPurchaseToken ? `plan:${said.linkedPurchaseToken}` : null,
    isCounted: said.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED',
  };
}

function paidPlanOf({ productId, offerDetails }) {
  const every = offerDetails?.basePlanId;
  return plans.includes(productId) && periods.includes(every) ? { plan: productId, every } : {};
}

async function checkRefill(token, env) {
  const said = await look(`productsv2/tokens/${token}`, env);
  if (!said) return null;
  const item = (said.productLineItem ?? []).find(({ productId }) => productId === refill);
  if (!item) return null;
  const state = said.purchaseStateContext?.purchaseState;
  if (state === 'PENDING') return { wait: true };
  if (state !== 'PURCHASED') return null;
  return {
    refill: true,
    isCounted: item.productOfferDetails?.consumptionState === 'CONSUMPTION_STATE_CONSUMED',
  };
}

/**
 * What Google says about [what]; null if it knows of no such purchase. Throws
 * for everything else, such as a key that's missing or not allowed to look:
 * that's never the fault of who paid.
 */
async function look(what, env) {
  const answer = await ask(what, env);
  if (answer.ok) return answer.json();
  const reasons = await answer.json().then(
    (said) => (said.error?.errors ?? []).map(({ reason }) => reason),
    () => [],
  );
  if (answer.status === 410) return null;
  if ([400, 404].includes(answer.status) && reasons.some((reason) => unknown.includes(reason))) {
    return null;
  }
  throw new Error(`Google Play said ${answer.status}.`);
}

async function ask(what, env, method = 'GET') {
  const answer = await fetch(`${api}/${what}`, {
    method,
    headers: { Authorization: `Bearer ${await passOf(env)}` },
    signal: AbortSignal.timeout(mostMs),
  });
  // A pass Google took back is asked for anew the next time.
  if (answer.status === 401) signedIn = null;
  return answer;
}

async function passOf(env) {
  const { client_email: name, private_key: key } = JSON.parse(env.GOOGLE_PLAY_KEY);
  const now = Math.floor(Date.now() / 1000);
  if (signedIn?.name === name && signedIn.until > now + 60) return signedIn.pass;
  const claims = { iss: name, scope, aud: signInAt, iat: now, exp: now + 3600 };
  const text = `${encoded({ alg: 'RS256', typ: 'JWT' })}.${encoded(claims)}`;
  const answer = await fetch(signInAt, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: `${text}.${await signed(text, key)}`,
    }),
    signal: AbortSignal.timeout(mostMs),
  });
  if (!answer.ok) throw new Error(`Google said ${answer.status}.`);
  const { access_token: pass, expires_in: seconds } = await answer.json();
  if (!pass) throw new Error('Google gave no pass.');
  signedIn = { name, pass, until: now + (Number(seconds) || 0) };
  return pass;
}

async function signed(text, key) {
  const bytes = Uint8Array.from(atob(key.replace(/-----[^-]+-----|\s/g, '')), (letter) =>
    letter.charCodeAt(0),
  );
  const algorithm = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
  const mine = await crypto.subtle.importKey('pkcs8', bytes, algorithm, false, ['sign']);
  const signature = await crypto.subtle.sign(algorithm, mine, new TextEncoder().encode(text));
  return forWeb(String.fromCharCode(...new Uint8Array(signature)));
}

const encoded = (value) => forWeb(JSON.stringify(value));
const forWeb = (text) =>
  btoa(text).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
