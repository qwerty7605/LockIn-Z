// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { createVerify, generateKeyPairSync } from 'node:crypto';
import { afterEach, beforeEach, test } from 'node:test';

import { googlePlay } from '../src/google_play.js';

const realFetch = globalThis.fetch;
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const token = 'abcdefghij.AO-J1Oz_123';
const soon = '2099-01-10T08:00:00.123Z';
const acknowledged = 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';

let env;
let asked;
let answers;
let accounts = 0;

beforeEach(() => {
  // Another account each time, as a pass is kept until it ends.
  env = {
    GOOGLE_PLAY_KEY: JSON.stringify({
      client_email: `server${++accounts}@made-up.example`,
      private_key: privateKey.export({ type: 'pkcs8', format: 'pem' }),
      token_uri: 'https://attacker.example/token',
    }),
  };
  asked = [];
  answers = [];
  globalThis.fetch = async (url, options = {}) => {
    asked.push({ url: String(url), ...options });
    if (String(url) === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'a-pass', expires_in: 3599 });
    }
    const [status, body] = answers.shift();
    return Response.json(body, { status });
  };
});

afterEach(() => {
  globalThis.fetch = realFetch;
});

const item = (more = {}) => ({
  productId: 'basic',
  expiryTime: soon,
  autoRenewingPlan: { autoRenewEnabled: true },
  offerDetails: { basePlanId: 'month' },
  ...more,
});

const plan = (more = {}) => ({
  subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
  acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
  lineItems: [item()],
  ...more,
});

const refill = (state, more = {}) => ({
  purchaseStateContext: { purchaseState: state },
  productLineItem: [{ productId: 'refill', productOfferDetails: more }],
});

const refused = (code, reason) => [code, { error: { code, errors: [{ reason }] } }];

const check = (answer, proof = `plan:${token}`) => {
  answers.push(answer);
  return googlePlay.check(proof, env);
};

test('signs in as the account, and only at Google', async () => {
  await check([200, plan()]);
  await check([200, plan()]);

  assert.equal(asked.length, 3, 'it signs in once');
  const [signIn, look] = asked;
  assert.equal(signIn.url, 'https://oauth2.googleapis.com/token');
  const [head, claims, signature] = signIn.body.get('assertion').split('.');
  assert.ok(
    createVerify('RSA-SHA256').update(`${head}.${claims}`).verify(publicKey, signature, 'base64url'),
  );
  const said = JSON.parse(Buffer.from(claims, 'base64url').toString());
  assert.equal(said.scope, 'https://www.googleapis.com/auth/androidpublisher');
  assert.equal(said.aud, 'https://oauth2.googleapis.com/token');
  assert.equal(said.exp - said.iat, 3600);
  assert.equal(look.headers.Authorization, 'Bearer a-pass');
  assert.equal(
    look.url,
    'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' +
      `io.github.qwerty7605.lockin_z/purchases/subscriptionsv2/tokens/${token}`,
  );
});

test('tells what plan was paid for', async () => {
  assert.deepEqual(await check([200, plan()]), {
    plan: 'basic',
    every: 'month',
    until: Date.parse(soon),
    renews: true,
    next: null,
    unpaid: false,
    follows: null,
    isCounted: false,
  });
  const other = await check([
    200,
    plan({
      subscriptionState: 'SUBSCRIPTION_STATE_CANCELED',
      acknowledgementState: acknowledged,
      linkedPurchaseToken: 'the-one-before',
      lineItems: [
        item({ productId: 'plus', offerDetails: { basePlanId: 'year' }, autoRenewingPlan: {} }),
      ],
    }),
  ]);
  assert.equal(other.plan, 'plus');
  assert.equal(other.every, 'year');
  assert.equal(other.renews, false);
  assert.equal(other.isCounted, true);
  assert.equal(other.follows, 'plan:the-one-before');
  const late = await check([200, plan({ subscriptionState: 'SUBSCRIPTION_STATE_IN_GRACE_PERIOD' })]);
  assert.equal(late.unpaid, true);
});

test('a change that waits gives nothing before its time', async () => {
  const bought = await check([
    200,
    plan({
      lineItems: [
        item({ productId: 'plus', deferredItemReplacement: { productId: 'basic' } }),
        item({ expiryTime: undefined }),
      ],
    }),
  ]);
  assert.equal(bought.plan, 'plus');
  assert.deepEqual(bought.next, { plan: 'basic', every: 'month' });
});

test('what is not paid for gives no plan', async () => {
  const pending = plan({ subscriptionState: 'SUBSCRIPTION_STATE_PENDING' });
  assert.deepEqual(await check([200, pending]), { wait: true });
  for (const state of ['ON_HOLD', 'PAUSED', 'EXPIRED', 'PENDING_PURCHASE_CANCELED', 'NEW_ONE']) {
    const said = plan({ subscriptionState: `SUBSCRIPTION_STATE_${state}` });
    assert.equal(await check([200, said]), null, state);
  }
  for (const lineItems of [
    undefined,
    [],
    [item({ productId: 'other' })],
    [item({ offerDetails: { basePlanId: 'free' } })],
    [item({ expiryTime: undefined })],
  ]) {
    assert.equal(await check([200, plan({ lineItems })]), null);
  }
});

test('tells whether a refill was paid for', async () => {
  const proof = `refill:${token}`;
  assert.deepEqual(await check([200, refill('PURCHASED')], proof), {
    refill: true,
    isCounted: false,
  });
  assert.ok(asked.at(-1).url.endsWith(`/purchases/productsv2/tokens/${token}`));
  const used = refill('PURCHASED', { consumptionState: 'CONSUMPTION_STATE_CONSUMED' });
  assert.equal((await check([200, used], proof)).isCounted, true);
  assert.deepEqual(await check([200, refill('PENDING')], proof), { wait: true });
  assert.equal(await check([200, refill('CANCELLED')], proof), null);
  const other = { ...refill('PURCHASED'), productLineItem: [{ productId: 'cheap' }] };
  assert.equal(await check([200, other], proof), null);
});

test('an odd proof never reaches Google', async () => {
  for (const proof of [
    token,
    'plan:',
    'plan:short',
    `gift:${token}`,
    `plan:${token}/../../x`,
    `plan:${token}:acknowledge`,
    `plan:${token}?alt=x`,
    `plan:${token}\n`,
    'plan:../../../../other',
    `plan:${'a'.repeat(2001)}`,
  ]) {
    assert.equal(await googlePlay.check(proof, env), null, proof);
  }
  assert.equal(asked.length, 0);
});

test('only a purchase Google does not know is refused', async () => {
  assert.equal(await check(refused(404, 'purchaseTokenNotFound')), null);
  assert.equal(await check(refused(400, 'invalid')), null);
  assert.equal(await check(refused(410, 'subscriptionPurchaseNoLongerAvailable')), null);
  // Trouble on this side: who paid keeps what they have.
  for (const answer of [
    refused(404, 'applicationNotFound'),
    refused(401, 'authError'),
    refused(403, 'permissionDenied'),
    refused(429, 'rateLimitExceeded'),
    [500, {}],
    [404, 'odd'],
  ]) {
    await assert.rejects(check(answer), undefined, JSON.stringify(answer));
  }
  await assert.rejects(googlePlay.check(`plan:${token}`, {}), 'without a key');
});

test('tells Google that a purchase counts', async () => {
  answers.push([200, {}], [200, {}], [500, {}]);
  await googlePlay.done(`plan:${token}`, { plan: 'plus' }, env);
  await googlePlay.done(`refill:${token}`, { refill: true }, env);
  const [, plus, more] = asked;
  assert.equal(plus.method, 'POST');
  assert.ok(plus.url.endsWith(`/subscriptions/plus/tokens/${token}:acknowledge`));
  assert.ok(more.url.endsWith(`/products/refill/tokens/${token}:consume`));
  await assert.rejects(googlePlay.done(`plan:${token}`, { plan: 'plus' }, env));
});
