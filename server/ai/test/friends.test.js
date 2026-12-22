// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import {
  FriendsStore,
  cleanName,
  cleanSubject,
  maxJoinsPerDay,
  maxStatusesPerMinute,
  signedOutCode,
} from '../src/friends.js';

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

async function befriend(asker, asked) {
  await call('/v1/friends/request', {
    token: asker.token,
    body: { name: asked.name, tag: asked.tag },
  });
  await call('/v1/friends/accept', { token: asked.token, body: { id: asker.id } });
}

/** Pretend live connections for [ids], keeping what each person was sent. */
function fakeLive(...ids) {
  const sent = new Map(ids.map((id) => [id, []]));
  const closed = [];
  return {
    sent,
    closed,
    anyone: () => sent.size > 0,
    connected: (id) => sent.has(id),
    send: (id, message) => sent.get(id).push(message),
    close(id) {
      closed.push(id);
      sent.delete(id);
    },
  };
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

test('study times reach friends with a live connection at once', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  const ana = await join('Ana');
  await befriend(mia, leo);
  const live = fakeLive(mia.id, leo.id, ana.id);
  store.live = live;
  const status = {
    studyingUntil: now + 25 * 60000,
    today: 600,
    week: 600,
    month: 600,
    total: 600,
    day: '2026-12-20',
  };

  await call('/v1/friends/status', { token: mia.token, body: status });

  const study = {
    type: 'study',
    study: {
      id: mia.id,
      name: 'Mia',
      tag: mia.tag,
      subject: null,
      ...status,
      updatedAt: now,
    },
  };
  assert.deepEqual(live.sent.get(leo.id), [study]);
  // Mia's own screen hears it too.
  assert.deepEqual(live.sent.get(mia.id), [study]);
  // Ana isn't Mia's friend.
  assert.deepEqual(live.sent.get(ana.id), []);

  // The same again, as when the app connects again: nothing to send.
  now += 1000;
  await call('/v1/friends/status', { token: mia.token, body: status });
  assert.equal(live.sent.get(leo.id).length, 1);
});

test('requests, answers and new names reach both people live', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  const live = fakeLive(mia.id, leo.id);
  store.live = live;
  const last = (person) => live.sent.get(person.id).at(-1);

  await call('/v1/friends/request', { token: mia.token, body: { name: 'Leo', tag: leo.tag } });
  assert.equal(last(leo).type, 'overview');
  assert.deepEqual(last(leo).incoming, [{ id: mia.id, name: 'Mia', tag: mia.tag }]);
  assert.deepEqual(last(mia).outgoing, [{ id: leo.id, name: 'Leo', tag: leo.tag }]);

  await call('/v1/friends/accept', { token: leo.token, body: { id: mia.id } });
  assert.equal(last(mia).friends[0].id, leo.id);
  assert.equal(last(leo).friends[0].id, mia.id);

  await call('/v1/friends/name', { token: leo.token, body: { name: 'Leonardo' } });
  assert.equal(last(mia).friends[0].name, 'Leonardo');

  await call('/v1/friends/remove', { token: mia.token, body: { id: leo.id } });
  assert.deepEqual(last(leo).friends, []);
  // Removing again changes nothing, so nothing is sent.
  const count = live.sent.get(leo.id).length;
  await call('/v1/friends/remove', { token: mia.token, body: { id: leo.id } });
  assert.equal(live.sent.get(leo.id).length, count);
});

test('leaving closes the live connection and tells friends', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  await befriend(mia, leo);
  const live = fakeLive(mia.id, leo.id);
  store.live = live;

  await call('/v1/friends/leave', { token: mia.token, body: {} });

  assert.deepEqual(live.closed, [mia.id]);
  assert.deepEqual(live.sent.get(leo.id).at(-1).friends, []);
});

test('answers what the app sends down the live connection', async () => {
  const mia = await join('Mia');
  const live = fakeLive(mia.id);
  store.live = live;

  const { answer } = store.liveMessage(mia.id, JSON.stringify({ type: 'overview' }));
  assert.equal(answer.type, 'overview');
  assert.equal(answer.me.name, 'Mia');

  const status = { type: 'status', today: 60, week: 60, month: 60, total: 60, day: '2026-12-20' };
  assert.deepEqual(store.liveMessage(mia.id, JSON.stringify(status)), {});
  assert.equal(live.sent.get(mia.id).at(-1).study.today, 60);

  assert.deepEqual(store.liveMessage(mia.id, 'not JSON'), {});
  assert.deepEqual(store.liveMessage(mia.id, JSON.stringify({ type: 'other' })), {});
  // Someone the server doesn't know is told so.
  assert.deepEqual(store.liveMessage('gone', '{}'), { close: signedOutCode });
});

test('takes only a few study times a minute from one person', async () => {
  const mia = await join('Mia');
  const send = (today) =>
    call('/v1/friends/status', { token: mia.token, body: { today, day: '2026-12-20' } });

  for (let i = 0; i < maxStatusesPerMinute; i++) {
    assert.equal((await send(i)).status, 200);
  }
  assert.equal((await send(99)).status, 429);

  now += 60000;
  assert.equal((await send(99)).status, 200);
});

test('friends see the subject while it is being studied', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  await call('/v1/friends/request', { token: mia.token, body: { name: 'leo', tag: leo.tag } });
  await call('/v1/friends/accept', { token: leo.token, body: { id: mia.id } });

  await call('/v1/friends/status', {
    token: leo.token,
    body: { studyingUntil: now + 20 * 60000, subject: '  Math\u0000  21 ', today: 60 },
  });
  let mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.equal(mias.friends[0].subject, 'Math 21');

  // Not while they're not studying, even if the app sends one.
  await call('/v1/friends/status', {
    token: leo.token,
    body: { studyingUntil: null, subject: 'Math', today: 120 },
  });
  mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.equal(mias.friends[0].subject, null);

  // Nor once their time is up.
  await call('/v1/friends/status', {
    token: leo.token,
    body: { studyingUntil: now + 60000, subject: 'Biology', today: 180 },
  });
  now += 2 * 60000;
  mias = (await call('/v1/friends', { token: mia.token })).json;
  assert.equal(mias.friends[0].subject, null);
});

test('subject names are cleaned and kept short', () => {
  assert.equal(cleanSubject('  Organic   Chemistry '), 'Organic Chemistry');
  assert.equal(cleanSubject('x'.repeat(50)), 'x'.repeat(40));
  assert.equal(cleanSubject('   '), null);
  assert.equal(cleanSubject(42), null);
  assert.equal(cleanSubject(undefined), null);
});

test('a database from before subjects gets the column', () => {
  const db = new DatabaseSync(':memory:');
  db.exec(`CREATE TABLE users (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL,
    tag TEXT NOT NULL, token_hash TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL, studying_until INTEGER,
    today INTEGER NOT NULL DEFAULT 0, week INTEGER NOT NULL DEFAULT 0,
    month INTEGER NOT NULL DEFAULT 0, total INTEGER NOT NULL DEFAULT 0,
    day TEXT, updated_at INTEGER, UNIQUE (name_key, tag))`);
  const exec = (sql, ...params) => db.prepare(sql).all(...params);
  new FriendsStore(exec);
  new FriendsStore(exec); // Twice is fine.
  const columns = exec('PRAGMA table_info(users)').map((column) => column.name);
  assert.ok(columns.includes('subject'));
});
