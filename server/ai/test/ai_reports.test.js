// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import { keptDays, mostADay, mostText, mostWords, ReportStore } from '../src/ai_reports.js';
import server, { AiSpending } from '../src/index.js';

const day = 24 * 60 * 60 * 1000;
let db;
let now;
let env;
let alarms;
let spending;
beforeEach(() => {
  db = new DatabaseSync(':memory:');
  now = Date.UTC(2026, 11, 27, 9);
  alarms = [];
  spending = new AiSpending(
    {
      storage: {
        sql: { exec: (query, ...params) => ({ toArray: () => db.prepare(query).all(...params) }) },
        setAlarm: async (at) => alarms.push(at),
      },
    },
    {},
    { now: () => now },
  );
  env = { SPENDING: { idFromName: (name) => name, get: () => spending } };
});

const good = { what: 'summary', why: 'wrong', text: 'Plants eat rocks.', words: "They don't" };

async function send(body, { address = '203.0.113.5', method = 'POST', headers = {} } = {}) {
  const response = await server.fetch(
    new Request('https://ai.example.test/v1/reports', {
      method,
      headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': address, ...headers },
      body: method !== 'POST' ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
    }),
    env,
  );
  return { status: response.status, json: await response.json() };
}
const kept = () => db.prepare('SELECT * FROM ai_reports').all();

test('keeps a report, with the day and nothing about who sent it', async () => {
  assert.deepEqual(await send(good), { status: 200, json: {} });
  assert.deepEqual(kept().map((row) => ({ ...row })), [{ id: 1, day: '2026-12-27', ...good }]);
  assert.ok(!JSON.stringify(kept()).includes('203.0.113'));
});

test('works without a key, a plan or words of one’s own', async () => {
  const { words, ...without } = good;
  assert.equal((await send(without)).status, 200);
});

test('gives no reports out', async () => {
  await send(good);
  for (const method of ['GET', 'DELETE']) {
    const answer = await send('', { method });
    assert.equal(answer.status, 405);
    assert.ok(!JSON.stringify(answer.json).includes('rocks'));
  }
});

test('takes nothing else', async () => {
  for (const bad of [
    'no JSON',
    'null',
    '[]',
    { ...good, what: 'essay' },
    { ...good, what: ['summary'] },
    { ...good, why: 'constructor' },
    { ...good, text: ' \n\u200b ' },
    { ...good, text: { length: 1 } },
    { ...good, text: 'a'.repeat(mostText + 1) },
    { ...good, words: 'a'.repeat(mostWords + 1) },
    { ...good, words: 7 },
  ]) {
    assert.equal((await send(bad)).status, 400, JSON.stringify(bad).slice(0, 60));
  }
  assert.equal((await send('a'.repeat(50000))).status, 413);
  assert.equal((await send(good, { headers: { 'Content-Type': 'text/plain' } })).status, 415);
  assert.equal((await send(good, { headers: { Origin: 'https://evil.example' } })).status, 403);
});

test('hidden letters and SQL are only words', async () => {
  await send({ ...good, text: "a\u202Eb\u0000c\n'); DROP TABLE ai_reports; --" });
  assert.equal(kept()[0].text, "a b c\n'); DROP TABLE ai_reports; --");
});

test('nobody can fill it up', async () => {
  for (let i = 0; i < mostADay.network; i++) assert.equal((await send(good)).status, 200);
  assert.deepEqual((await send(good)).json.error.code, 'too_often');
  assert.equal((await send(good, { address: '203.0.113.6' })).status, 200);
  // Many addresses of one range of IPv6.
  let taken = 0;
  for (let i = 0; i < mostADay.range + 20; i++) {
    const { status } = await send(good, { address: `2001:db8:1:${(i * 256).toString(16)}::1` });
    if (status === 200) taken++;
  }
  assert.equal(taken, mostADay.range);
  // The next day there's room again.
  now += day;
  assert.equal((await send(good)).status, 200);
});

test('there is a most for everyone together', () => {
  const store = new ReportStore((query, ...params) => db.prepare(query).all(...params), {
    now: () => now,
  });
  let taken = 0;
  for (let i = 0; i < mostADay.everyone + 50; i++) {
    if (store.add({ network: `n${i}`, range: `r${i}`, report: good }).kept) taken++;
  }
  assert.equal(taken, mostADay.everyone);
});

test('reports go by themselves after a while', async () => {
  await send(good);
  assert.deepEqual(alarms, [now + day]);
  now += keptDays * day;
  await spending.alarm();
  assert.equal(kept().length, 1);
  now += day;
  await spending.alarm();
  assert.equal(kept().length, 0);
  // Nothing left to come back for.
  assert.equal(alarms.length, 2);
});
