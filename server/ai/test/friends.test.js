// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import { FriendsStore, cleanName, maxJoinsPerDay } from '../src/friends.js';

let store;
let now;

beforeEach(() => {
  const db = new DatabaseSync(':memory:');
  now = Date.UTC(2026, 11, 20, 10);
  store = new FriendsStore(
    (sql, ...params) => db.prepare(sql).all(...params),
    { now: () => now },
  );
});

async function call(path, { token, body, method = body ? 'POST' : 'GET', address } = {}) {
  const response = await store.handle(
    new Request(`https://ai.example.test${path}`, {
      method,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    }),
    { address: address ?? 'phone' },
  );
  return { status: response.status, json: await response.json() };
}

async function join(name, address) {
  const { status, json } = await call('/v1/friends/join', { body: { name }, address });
  assert.equal(status, 200);
  return json;
}

test('people find each other by name and number, and see study time once accepted', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  assert.match(mia.tag, /^\d{4}$/);

  // Unknown numbers aren't found.
  const wrong = await call('/v1/friends/request', {
    token: mia.token,
    body: { name: 'Leo', tag: leo.tag === '1000' ? '1001' : '1000' },
  });
  assert.equal(wrong.status, 404);

  const sent = await call('/v1/friends/request', {
    token: mia.token,
    body: { name: 'leo', tag: leo.tag },
  });
  assert.deepEqual(sent.json, { sent: true });

  await call('/v1/friends/status', {
    token: leo.token,
    body: { studyingUntil: now + 20 * 60000, today: 3600, week: 7200, month: 9000, total: 99999, day: '2026-12-20' },
  });

  // Before Leo accepts, Mia sees only her request.
  let mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.deepEqual(mias.friends, []);
  assert.deepEqual(mias.outgoing, [{ id: leo.id, name: 'Leo', tag: leo.tag }]);
  const leos = (await call('/v1/friends', { token: leo.token })).json;
  assert.deepEqual(leos.incoming, [{ id: mia.id, name: 'Mia', tag: mia.tag }]);

  await call('/v1/friends/accept', { token: leo.token, body: { id: mia.id } });
  mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.equal(mias.friends.length, 1);
  assert.equal(mias.friends[0].name, 'Leo');
  assert.equal(mias.friends[0].today, 3600);
  assert.equal(mias.friends[0].studyingUntil, now + 20 * 60000);

  // Once the time is up, Leo isn't studying.
  now += 30 * 60000;
  mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.equal(mias.friends[0].studyingUntil, null);

  await call('/v1/friends/remove', { token: mia.token, body: { id: leo.id } });
  assert.deepEqual((await call('/v1/friends', { token: leo.token })).json.friends, []);
});

test('asking someone who asked you first makes you friends', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  await call('/v1/friends/request', { token: mia.token, body: { name: 'Leo', tag: leo.tag } });
  const back = await call('/v1/friends/request', {
    token: leo.token,
    body: { name: 'Mia', tag: mia.tag },
  });
  assert.deepEqual(back.json, { friends: true });
});

test('needs a token, a good name, and limits new names', async () => {
  assert.equal((await call('/v1/friends')).status, 401);
  assert.equal((await call('/v1/friends', { token: 'made-up' })).status, 401);
  assert.equal((await call('/v1/friends/join', { body: { name: '  ' } })).status, 400);
  assert.equal(cleanName('a#b'), null);
  assert.equal(cleanName('  Mia   Cruz '), 'Mia Cruz');
  assert.equal(cleanName('x'.repeat(25)), null);

  for (let i = 0; i < maxJoinsPerDay; i++) await join(`P${i}`, 'busy');
  const refused = await call('/v1/friends/join', { body: { name: 'One more' }, address: 'busy' });
  assert.equal(refused.status, 429);
});

test('leaving deletes the name and its friends', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  await call('/v1/friends/request', { token: mia.token, body: { name: 'Leo', tag: leo.tag } });
  await call('/v1/friends/leave', { token: mia.token, body: {} });
  assert.equal((await call('/v1/friends', { token: mia.token })).status, 401);
  assert.deepEqual((await call('/v1/friends', { token: leo.token })).json.incoming, []);
});
