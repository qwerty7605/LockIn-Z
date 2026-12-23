// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import {
  FriendsHub,
  maxCallsPerMinute,
  signedOutCode,
  tooManyCode,
} from '../src/friends.js';

/** A pretend Durable Object state: SQLite in memory, and live connections. */
function fakeState() {
  const db = new DatabaseSync(':memory:');
  const accepted = [];
  return {
    storage: {
      sql: {
        exec: (query, ...params) => ({ toArray: () => db.prepare(query).all(...params) }),
      },
    },
    acceptWebSocket(ws, tags) {
      accepted.push({ ws, tags });
    },
    getWebSockets(tag) {
      return accepted
        .filter(({ ws, tags }) => !ws.closed && (tag === undefined || tags.includes(tag)))
        .map(({ ws }) => ws);
    },
    getTags(ws) {
      return accepted.find((socket) => socket.ws === ws).tags;
    },
  };
}

/** A pretend WebSocket, keeping what it was sent. */
class FakeSocket {
  sent = [];
  closed = null;

  send(text) {
    if (this.closed) throw new TypeError('Closed.');
    this.sent.push(JSON.parse(text));
  }

  close(code, reason) {
    this.closed = { code, reason };
  }
}

let state;
let hub;

beforeEach(() => {
  state = fakeState();
  hub = new FriendsHub(state);
});

async function post(path, body, token) {
  const response = await hub.fetch(
    new Request(`https://ai.example.test${path}`, {
      method: 'POST',
      headers: token ? { Authorization: `Bearer ${token}` } : {},
      body: JSON.stringify(body),
    }),
  );
  return response.json();
}

test('opens live connections only as WebSockets, for people it knows', async () => {
  const live = (headers) =>
    hub.fetch(new Request('https://ai.example.test/v1/friends/live', { headers }));

  assert.equal((await live({})).status, 426);
  const stranger = await live({ Upgrade: 'websocket', Authorization: 'Bearer made-up' });
  assert.equal(stranger.status, 401);
  assert.equal((await stranger.json()).error.code, 'signed_out');
});

test('answers live connections and sends study times to friends', async () => {
  const mia = await post('/v1/friends/join', { name: 'Mia' });
  const leo = await post('/v1/friends/join', { name: 'Leo' });
  await post('/v1/friends/request', { name: 'Leo', tag: leo.tag }, mia.token);
  await post('/v1/friends/accept', { id: mia.id }, leo.token);
  const mias = new FakeSocket();
  const leos = new FakeSocket();
  state.acceptWebSocket(mias, [mia.id]);
  state.acceptWebSocket(leos, [leo.id]);

  hub.webSocketMessage(mias, JSON.stringify({ type: 'overview' }));
  assert.equal(mias.sent.at(-1).type, 'overview');
  assert.equal(mias.sent.at(-1).friends[0].name, 'Leo');

  hub.webSocketMessage(
    mias,
    JSON.stringify({
      type: 'status',
      studyingUntil: Date.now() + 60000,
      today: 60,
      week: 60,
      month: 60,
      total: 60,
      day: '2026-12-20',
    }),
  );
  assert.equal(leos.sent.at(-1).type, 'study');
  assert.equal(leos.sent.at(-1).study.id, mia.id);
  assert.equal(leos.sent.at(-1).study.today, 60);

  // Messages too long, or not text, aren't read.
  const count = mias.sent.length;
  hub.webSocketMessage(mias, JSON.stringify({ type: 'overview', pad: 'x'.repeat(5000) }));
  hub.webSocketMessage(mias, new ArrayBuffer(8));
  assert.equal(mias.sent.length, count);

  // Leaving closes Mia's connection and tells Leo.
  await post('/v1/friends/leave', {}, mia.token);
  assert.equal(mias.closed.code, signedOutCode);
  assert.deepEqual(leos.sent.at(-1).friends, []);
});

test('closes live connections that send without end', async () => {
  const mia = await post('/v1/friends/join', { name: 'Mia' });
  const mias = new FakeSocket();
  state.acceptWebSocket(mias, [mia.id]);

  // Even what isn't read counts.
  for (let i = 0; i < 2 * maxCallsPerMinute && !mias.closed; i++) {
    hub.webSocketMessage(mias, i % 2 ? 'x'.repeat(5000) : new ArrayBuffer(8));
  }

  assert.equal(mias.closed.code, tooManyCode);
});

test('closes live connections of people it no longer knows', () => {
  const ghost = new FakeSocket();
  state.acceptWebSocket(ghost, ['gone']);

  hub.webSocketMessage(ghost, JSON.stringify({ type: 'overview' }));

  assert.equal(ghost.closed.code, signedOutCode);
  assert.deepEqual(ghost.sent, []);
});

test("answers the app's goodbye", () => {
  const polite = new FakeSocket();
  hub.webSocketClose(polite, 1000, 'Bye');
  assert.deepEqual(polite.closed, { code: 1000, reason: 'Bye' });

  // A connection that dropped can't be closed with its code.
  const dropped = new FakeSocket();
  hub.webSocketClose(dropped, 1006, '');
  assert.deepEqual(dropped.closed, { code: undefined, reason: undefined });
});
