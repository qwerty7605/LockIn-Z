// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import {
  FriendsStore,
  cleanName,
  cleanSubject,
  cleanTag,
  keptDays,
  looksOf,
  maxAsksPerDay,
  maxCallsPerMinute,
  maxFriends,
  maxJoinsPerDay,
  maxKept,
  maxRenamesPerDay,
  maxStatusesPerMinute,
  maxWaiting,
  quietDays,
  signedOutCode,
  tooManyCode,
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

async function join(name, address, tag) {
  const { status, json } = await call('/v1/friends/join', { body: { name, tag }, address });
  assert.equal(status, 200);
  return json;
}

/** Changes [person]'s name and code to [name] and [tag]. */
const rename = (person, name, tag) =>
  call('/v1/friends/name', { token: person.token, body: { name, tag } });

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

test('people find each other by name and code, and see study time once accepted', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  assert.match(mia.tag, /^\d{4}$/);

  // Unknown codes aren't found.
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

test('people pick a code, and nobody else can have it with their name', async () => {
  const mia = await join('Mia', 'home', 'ph1');
  assert.equal(mia.tag, 'PH1');

  // Not when joining, nor by changing to it.
  const refused = await call('/v1/friends/join', { body: { name: 'mia', tag: 'PH1' } });
  assert.equal(refused.status, 409);
  assert.equal(refused.json.error.code, 'tag_taken');
  const other = await join('Mia', 'school', 'ph2');
  assert.equal((await rename(other, 'MIA', 'pH1')).json.error.code, 'tag_taken');
  assert.equal((await seen(other)).me.tag, 'PH2');

  // The same code with another name is somebody else's to have.
  const leo = await join('Leo', 'school', 'PH1');
  assert.equal(leo.tag, 'PH1');

  // Friends find them however they write it.
  await call('/v1/friends/request', { token: leo.token, body: { name: 'mia', tag: ' ph1 ' } });
  assert.equal((await seen(mia)).incoming[0].id, leo.id);

  // Without a code they get a number, as copies of the app from before do,
  // and keep what they have with a new name.
  const ana = await join('Ana');
  assert.match(ana.tag, /^[1-9]\d{3}$/);
  assert.deepEqual((await rename(ana, 'Anna')).json, { name: 'Anna', tag: ana.tag });
  assert.deepEqual((await rename(ana, 'Anna', 'cats')).json, { name: 'Anna', tag: 'CATS' });
  assert.deepEqual((await rename(ana, 'ANNA')).json, { name: 'ANNA', tag: 'CATS' });
  // Unless somebody has that already.
  assert.match((await rename(leo, 'Mia')).json.tag, /^[1-9]\d{3}$/);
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

test('a database from before subjects and codes gets the columns', async () => {
  const db = new DatabaseSync(':memory:');
  db.exec(`CREATE TABLE users (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, name_key TEXT NOT NULL,
    tag TEXT NOT NULL, token_hash TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL, studying_until INTEGER,
    today INTEGER NOT NULL DEFAULT 0, week INTEGER NOT NULL DEFAULT 0,
    month INTEGER NOT NULL DEFAULT 0, total INTEGER NOT NULL DEFAULT 0,
    day TEXT, updated_at INTEGER, UNIQUE (name_key, tag))`);
  db.exec(`INSERT INTO users (id, name, name_key, tag, token_hash, created_at)
    VALUES ('old', 'Mia', 'mia', '4821', 'made up', 1)`);
  const exec = (sql, ...params) => db.prepare(sql).all(...params);
  new FriendsStore(exec);
  store = new FriendsStore(exec, { now: () => now }); // Twice is fine.
  const columns = exec('PRAGMA table_info(users)').map((column) => column.name);
  assert.ok(columns.includes('subject'));

  // Who was there is found, and nobody can pass for them.
  const leo = await join('Leo');
  assert.equal((await ask(leo, { name: 'Mia', tag: '4821' })).status, 200);
  const copy = await call('/v1/friends/join', { body: { name: 'M\u0456a', tag: '4821' } });
  assert.equal(copy.json.error.code, 'tag_taken');
});

/** [count] new people, each from a network of their own. */
async function strangers(count) {
  const made = [];
  for (let i = 0; i < count; i++) made.push(await join(`S${i}`, `network ${i}`));
  return made;
}

const ask = (from, to) =>
  call('/v1/friends/request', { token: from.token, body: { name: to.name, tag: to.tag } });

const seen = async (person) => (await call('/v1/friends', { token: person.token })).json;

test('names that would break or fool others are refused', () => {
  for (const name of [
    // Half an emoji, which phones can't show.
    'Mia\ud83e',
    '\udd84Mia',
    // Nothing to see.
    '',
    '   ',
    '\u3164',
    '\u115f \u2800',
    '\ufe0f',
    // Turned around, or hiding something.
    '\u202eaiM',
    'Mi\u200ba',
    'Mia\u0000',
    'Mia\n',
    'Mia#1234',
    'x'.repeat(25),
    ['Mia'],
    { toString: () => 'Mia' },
    5,
    null,
  ]) {
    // Trimmed, that one's fine.
    if (name === 'Mia\n') assert.equal(cleanName(name), 'Mia');
    else assert.equal(cleanName(name), null, JSON.stringify(name));
  }
  assert.equal(cleanName('Mia \ud83e\udd84'), 'Mia \ud83e\udd84');
  assert.equal(cleanName('\u2764\ufe0f'), '\u2764\ufe0f');
  // The same name however the keyboard writes it.
  assert.equal(cleanName('Andre\u0301s'), 'Andr\u00e9s');
  assert.equal(cleanSubject('Bio\ud83e'), 'Bio\ufffd');
});

test('codes are 3 to 5 letters or digits', async () => {
  const mia = await join('Mia');
  for (const tag of [
    '',
    'PH',
    'PHILIP',
    'PH 1',
    'PH-1',
    'PH#1',
    '\u00e9t\u00e9',
    // Digits and letters of other alphabets, and one that turns into an S.
    '\uff11\uff12\uff13',
    '\u0420\u041d1',
    '\u017f\u017f\u017f',
    '\ud83e\udd84\ud83e',
    'PH\u200b1',
    "'--",
    1234,
    ['PH1'],
    { toString: () => 'PH1' },
    true,
  ]) {
    assert.equal(cleanTag(tag), null, JSON.stringify(tag));
    const joining = await call('/v1/friends/join', { body: { name: 'Leo', tag } });
    assert.equal(joining.json.error.code, 'bad_tag', JSON.stringify(tag));
    assert.equal((await rename(mia, 'Mia', tag)).json.error.code, 'bad_tag');
  }
  assert.equal((await seen(mia)).me.tag, mia.tag);
  assert.equal(cleanTag(' zed '), 'ZED');
  assert.equal(cleanTag('2Cool'), '2COOL');
});

test('nobody can pass for somebody with a name and code that look the same', async () => {
  const julia = await join('Julia Rose', 'home', 'PHI0');
  const eve = await join('Eve');
  for (const [name, tag] of [
    ['JULIA ROSE', 'PHI0'],
    // A capital i for an l, and digits for letters.
    ['JuIia Rose', 'PHI0'],
    ['Ju1ia R0se', 'PHI0'],
    ['Julia Rose', 'PH10'],
    ['Julia Rose', 'PHIO'],
    // Cyrillic and Greek letters.
    ['Juli\u0430 R\u043ese', 'PHI0'],
    ['\u0408ulia Rose', 'PHI0'],
    ['Jul\u03b9a Rose', 'PHI0'],
    // Wide and slanted letters, and what's easy to miss.
    ['\uff2aulia Rose', 'PHI0'],
    ['\ud835\udc71ulia Rose', 'PHI0'],
    ['Julia Ros\u00e9', 'PHI0'],
    ['Julia R\u00f8se', 'PHI0'],
    ['Julia Rose.', 'PHI0'],
    ['JuliaRose', 'PHI0'],
    // Letters that can't be seen.
    ['Julia Rose\u3164', 'PHI0'],
    ['Julia\uffa0Rose', 'PHI0'],
    ['Julia Rose\ufe0f', 'PHI0'],
  ]) {
    assert.equal((await rename(eve, name, tag)).json.error?.code, 'tag_taken', `${name}#${tag}`);
    now += 86400000;
    const joining = await call('/v1/friends/join', { body: { name, tag } });
    assert.equal(joining.json.error?.code, 'tag_taken', `${name}#${tag}`);
  }
  // With a code of her own she can: Julia's friends see it isn't hers.
  assert.equal((await rename(eve, 'Julia Rose', 'EVE')).status, 200);
  assert.equal((await rename(julia, 'Julia Rose', 'PH10')).status, 200);

  // Pictures are easy to miss beside letters, but not when they're all there is.
  assert.equal(looksOf('\u2764', 'PH1'), looksOf('\u2764\ufe0f', 'PH1'));
  // Names that only pictures or other alphabets tell apart stay apart.
  const looks = ['\ud83e\udd84', '\ud83d\udc31', '\u0e21\u0e35', '\u0e21\u0e34', '\uc544', 'Leo'];
  assert.equal(new Set(looks.map((name) => looksOf(name, 'PH1'))).size, looks.length);
  // Letters that look different big and small are one name all the same.
  await join('\u0397\u039d', 'greece', 'PH1');
  const small = await call('/v1/friends/join', { body: { name: '\u03b7\u03bd', tag: 'PH1' } });
  assert.equal(small.json.error.code, 'tag_taken');
});

test('a name and code somebody changed stay theirs for a while', async () => {
  const mia = await join('Mia', 'home', 'PH1');
  const eve = await join('Eve');
  await rename(mia, 'Mia', 'CATS');

  // Friends may still have the old one written down.
  assert.equal((await rename(eve, 'Mia', 'PH1')).json.error.code, 'tag_taken');
  assert.equal((await rename(eve, 'M\u0456a', 'PH1')).json.error.code, 'tag_taken');
  const joining = await call('/v1/friends/join', { body: { name: 'Mia', tag: 'PH1' } });
  assert.equal(joining.json.error.code, 'tag_taken');
  // Mia can have it back, and then the other one is kept.
  assert.equal((await rename(mia, 'Mia', 'PH1')).status, 200);
  assert.equal((await rename(eve, 'Mia', 'CATS')).json.error.code, 'tag_taken');

  now += keptDays * 86400000;
  assert.equal((await rename(eve, 'Mia', 'CATS')).status, 200);
  assert.equal((await rename(mia, 'Mia', 'CATS')).json.error.code, 'tag_taken');
});

test('what is only kept for a while is deleted after it', async () => {
  const mia = await join('Mia', 'home', 'PH1');
  const eve = await join('Eve');
  await rename(mia, 'Mia', 'CATS');
  await ask(eve, { name: 'Mia', tag: 'CATS' });
  await call('/v1/friends/decline', { token: mia.token, body: { id: eve.id } });
  const kept = () =>
    ['former', 'declined'].map((table) => store.exec(`SELECT * FROM ${table}`).length);
  assert.deepEqual(kept(), [1, 1]);

  now += Math.max(keptDays, quietDays) * 86400000;
  await join('Leo');
  assert.deepEqual(kept(), [0, 0]);
});

test('nobody can keep many codes, and leaving gives up all of them', async () => {
  const eve = await join('Mia', 'home', 'AAA');
  const codes = ['AAA', 'BBB', 'CCC', 'DDD', 'EEE', 'FFF'];
  for (const code of codes.slice(1)) {
    now += 1000;
    assert.equal((await rename(eve, 'Mia', code)).status, 200);
  }
  const free = () => codes.filter((code) => !store.isTaken('Mia', code));
  assert.deepEqual(free(), codes.slice(0, codes.length - 1 - maxKept));

  await call('/v1/friends/leave', { token: eve.token, body: {} });
  assert.deepEqual(free(), codes);
  assert.deepEqual(store.exec('SELECT * FROM former'), []);
  await join('Mia', 'home', 'FFF');
});

test('codes cannot be tried one after the other to see who is here', async () => {
  await join('Mia', 'home', 'PH1');
  const eve = await join('Eve', 'away');
  for (let i = 0; i < maxRenamesPerDay; i++) {
    assert.equal((await rename(eve, 'Mia', 'PH1')).status, 409);
  }
  assert.equal((await rename(eve, 'Mia', 'PH1')).status, 429);

  const joining = () =>
    call('/v1/friends/join', { body: { name: 'Mia', tag: 'PH1' }, address: 'busy' });
  for (let i = 0; i < maxJoinsPerDay; i++) assert.equal((await joining()).status, 409);
  assert.equal((await joining()).status, 429);
});

test('what is sent is only ever a value', async () => {
  const mia = await join("'); DROP TABLE users--");
  assert.equal((await seen(mia)).me.name, "'); DROP TABLE users--");
  const leo = await join('Leo');
  for (const tag of ["' OR '1'='1", { $ne: null }, ['1'], 1e999, null]) {
    const { status } = await call('/v1/friends/request', {
      token: mia.token,
      body: { name: 'Leo', tag },
    });
    assert.equal(status, 404);
  }
  for (const id of ["' OR 1=1--", '%', null, { a: 1 }]) {
    assert.equal(
      (await call('/v1/friends/accept', { token: mia.token, body: { id } })).status,
      404,
    );
  }
  assert.equal((await seen(leo)).incoming.length, 0);

  // Bodies that aren't what they should be.
  for (const body of ['[]', '5', '"Mia"', 'null', '{"__proto__": {"name": "Mia"}}', '{', '']) {
    const response = await store.handle(
      new Request('https://ai.example.test/v1/friends/join', { method: 'POST', body }),
    );
    assert.equal(response.status, 400, body);
  }
});

test('nobody gets in without their own token', async () => {
  const mia = await join('Mia');
  const [row] = store.exec('SELECT token_hash FROM users');
  for (const token of [
    '',
    'x',
    mia.id,
    // Not even somebody who read the server's database.
    row.token_hash,
    mia.token.toUpperCase(),
    mia.token.slice(0, -1),
    "' OR '1'='1",
  ]) {
    assert.equal((await call('/v1/friends', { token: token || ' ' })).status, 401, token);
  }
  assert.equal((await call('/v1/friends')).status, 401);
});

test('strangers see nobody, and change nothing between others', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  const eve = await join('Eve');
  await call('/v1/friends/status', {
    token: mia.token,
    body: { today: 60, day: '2026-12-20', studyingUntil: now + 60000, subject: 'Math' },
  });
  await ask(mia, leo);

  // Eve can't accept, cancel or end what's between Mia and Leo.
  for (const path of ['accept', 'decline', 'remove']) {
    for (const id of [mia.id, leo.id]) {
      await call(`/v1/friends/${path}`, { token: eve.token, body: { id } });
    }
  }
  assert.equal((await seen(leo)).incoming.length, 1);
  await call('/v1/friends/accept', { token: leo.token, body: { id: mia.id } });
  await call('/v1/friends/remove', { token: eve.token, body: { id: mia.id } });
  assert.equal((await seen(leo)).friends.length, 1);

  // Nor can Mia accept for Eve, or Eve see more than names before she does.
  await ask(eve, mia);
  await call('/v1/friends/accept', { token: eve.token, body: { id: mia.id } });
  const eves = await seen(eve);
  assert.deepEqual(eves.friends, []);
  assert.deepEqual(eves.outgoing, [{ id: mia.id, name: 'Mia', tag: mia.tag }]);
  const mias = await seen(mia);
  assert.deepEqual(mias.incoming, [{ id: eve.id, name: 'Eve', tag: eve.tag }]);
  assert.equal(mias.friends.length, 1);
});

test('somebody cannot be found by trying codes one after the other', async () => {
  const mia = await join('Mia', 'home');
  const eve = await join('Eve');
  const guess = (tag) =>
    call('/v1/friends/request', { token: eve.token, body: { name: 'Mia', tag } });
  const wrong = String(mia.tag === '1000' ? 1001 : 1000);
  for (let i = 0; i < maxAsksPerDay; i++) {
    assert.equal((await guess(wrong)).status, 404);
    now += 1000;
  }
  // Not even the right one.
  assert.equal((await guess(mia.tag)).status, 429);
  assert.equal((await seen(mia)).incoming.length, 0);

  now += 86400000;
  assert.equal((await guess(mia.tag)).status, 200);
});

test('many strangers cannot keep somebody from making friends', async () => {
  const mia = await join('Mia');
  const leo = await join('Leo');
  const others = await strangers(maxWaiting + 5);
  const answers = [];
  for (const other of others) answers.push((await ask(other, mia)).status);

  assert.equal(answers.filter((status) => status === 200).length, maxWaiting);
  assert.equal((await seen(mia)).incoming.length, maxWaiting);
  assert.ok(maxWaiting < maxFriends);
  // Mia still can.
  assert.equal((await ask(mia, leo)).status, 200);
});

test('somebody turned down is not heard again for a while', async () => {
  const mia = await join('Mia');
  const eve = await join('Eve');
  await ask(eve, mia);
  await call('/v1/friends/decline', { token: mia.token, body: { id: eve.id } });

  // Eve isn't told, and Mia isn't bothered.
  assert.deepEqual(await ask(eve, mia), { status: 200, json: { sent: true } });
  assert.deepEqual((await seen(mia)).incoming, []);

  now += (quietDays + 1) * 86400000;
  await ask(eve, mia);
  assert.equal((await seen(mia)).incoming.length, 1);

  // Mia may change her mind at any time.
  await call('/v1/friends/decline', { token: mia.token, body: { id: eve.id } });
  await ask(mia, eve);
  assert.equal((await seen(eve)).incoming.length, 1);
  assert.deepEqual((await ask(eve, mia)).json, { friends: true });

  // Taking back one's own request turns nobody down, nor does unfriending.
  const leo = await join('Leo');
  await ask(leo, mia);
  await call('/v1/friends/decline', { token: leo.token, body: { id: mia.id } });
  await ask(leo, mia);
  assert.equal((await seen(mia)).incoming.length, 1);
  await call('/v1/friends/accept', { token: mia.token, body: { id: leo.id } });
  await call('/v1/friends/remove', { token: mia.token, body: { id: leo.id } });
  await ask(leo, mia);
  assert.equal((await seen(mia)).incoming.length, 1);
});

test('takes only so much from one person', async () => {
  const mia = await join('Mia');
  for (let i = 0; i < maxCallsPerMinute; i++) {
    assert.equal((await call('/v1/friends', { token: mia.token })).status, 200);
  }
  assert.equal((await call('/v1/friends', { token: mia.token })).status, 429);
  now += 60000;
  assert.equal((await call('/v1/friends', { token: mia.token })).status, 200);

  for (let i = 0; i < maxRenamesPerDay; i++) {
    assert.equal((await rename(mia, `Mia ${i}`)).status, 200);
  }
  assert.equal((await rename(mia, 'Mia')).status, 429);

  // Down a live connection too, which is then closed.
  const text = JSON.stringify({ type: 'overview' });
  for (let i = 0; i < maxCallsPerMinute; i++) {
    assert.ok(store.liveMessage(mia.id, text).answer);
  }
  assert.deepEqual(store.liveMessage(mia.id, text), { close: tooManyCode });
});

test('study times friends get are ones there can be', async () => {
  const mia = await join('Mia');
  const send = async (body) => {
    await call('/v1/friends/status', { token: mia.token, body });
    now += 60000;
    return (await seen(mia)).me;
  };

  assert.deepEqual(
    Object.entries(
      await send({
        studyingUntil: 1e300,
        subject: ['Math'],
        today: 1e300,
        week: -5,
        month: '60',
        total: 1e300,
        day: '2026-02-31',
      }),
    )
      .filter(([key]) => ['subject', 'today', 'week', 'month', 'total', 'day'].includes(key))
      .map(([, value]) => value),
    [null, 86400, 0, 0, 100 * 365 * 86400, null],
  );
  // At most 4 hours ahead, however long the app says.
  assert.ok((await send({ studyingUntil: 1e300 })).studyingUntil <= now + 4 * 3600 * 1000);
  for (const day of ['9999-99-99', '2026-13-01', '0000-00-00', '2026-1-1', 20261220, '']) {
    assert.equal((await send({ day })).day, null, String(day));
  }
  assert.equal((await send({ day: '2028-02-29' })).day, '2028-02-29');
});
