// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';
import { afterEach, beforeEach, test } from 'node:test';

import { pretendShop } from '../pretend/shop.js';
import server, { AiSpending } from '../src/index.js';
import { addMonths, mostRefusedADay, mostTrialsADay, pdf, planPdfs } from '../src/plans.js';
import { shops } from '../src/shops.js';

const realFetch = globalThis.fetch;

/** How big the free try is where a test has one. */
const trialPdfs = 5;

let env;
let db;
let now;

/** A shop where a test says what each proof is of. */
let shop;

beforeEach(() => setUp({ FREE_PDFS: String(trialPdfs) }));

/** A new server with these [variables]. */
function setUp(variables) {
  db = new DatabaseSync(':memory:');
  now = Date.parse('2027-01-10T08:00:00Z');
  const spending = new AiSpending(
    {
      storage: {
        sql: {
          exec: (query, ...params) => ({ toArray: () => db.prepare(query).all(...params) }),
        },
      },
    },
    variables,
    { now: () => now },
  );
  env = {
    OPENAI_API_KEY: 'sk-secret',
    ...variables,
    SPENDING: { idFromName: (name) => name, get: () => spending },
  };
  shop = {
    sold: new Map(),
    asked: [],
    told: [],
    isOpen: true,
    async check(proof) {
      this.asked.push(proof);
      if (!this.isOpen) throw new Error('Closed.');
      const what = this.sold.get(proof);
      return what && { ...what, isCounted: this.told.includes(proof) };
    },
    async done(proof) {
      if (!this.isOpen) throw new Error('Closed.');
      this.told.push(proof);
    },
  };
  shops.test = shop;
}

afterEach(() => {
  globalThis.fetch = realFetch;
  delete shops.test;
});

/** Has OpenAI answer, each time costing [cost] millionths of a dollar. */
function openAiAnswers({ cost = pdf, status = 200 } = {}) {
  const asked = [];
  globalThis.fetch = async (_, init) => {
    asked.push(JSON.parse(init.body));
    return Response.json(
      { choices: [], usage: { prompt_tokens: cost * 8, completion_tokens: 0 } },
      { status },
    );
  };
  return asked;
}

async function send(
  path,
  { method = 'GET', body, pass, address = '203.0.113.5', headers = {}, ctx } = {},
) {
  const response = await server.fetch(
    new Request(`https://ai.example.test${path}`, {
      method,
      headers: {
        'Content-Type': 'application/json',
        'CF-Connecting-IP': address,
        ...(pass ? { Authorization: `Bearer ${pass}` } : {}),
        ...headers,
      },
      body: body === undefined ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
    }),
    env,
    ctx,
  );
  const plan = response.headers.get('X-Plan');
  return {
    status: response.status,
    json: await response.json(),
    ...(plan ? { plan: JSON.parse(plan) } : {}),
  };
}

const study = (pass, more) =>
  send('/v1/chat/completions', {
    method: 'POST',
    pass,
    body: {
      model: 'gpt-6-luna',
      messages: [{ role: 'user', content: 'Notes' }],
      response_format: { type: 'json_schema', json_schema: { name: 'summary' } },
    },
    ...more,
  });
const overview = (pass, more) => send('/v1/plans', { pass, ...more });
const device = (n) => n.toString(16).padStart(64, '0');
const tryOut = (n = 1, more) =>
  send('/v1/plans/try', { method: 'POST', body: { device: device(n) }, ...more });
const claim = (proof, more) =>
  send('/v1/plans/claim', { method: 'POST', body: { shop: 'test', proof }, ...more });

/** Sells [plan] for [proof], and gives the pass for it. */
async function buy(proof = 'proof-1', plan = 'basic', every = 'month', more = {}) {
  shop.sold.set(proof, {
    plan,
    every,
    until: addMonths(now, every === 'year' ? 12 : 1),
    renews: true,
    unpaid: false,
    ...more,
  });
  const { json } = await claim(proof);
  return json.pass;
}

test('nobody gets anything without a plan, unless something is set', async () => {
  for (const PLANS of [undefined, '', 'on', 'no', '0', 'false', 'of']) {
    setUp({ PLANS });
    const asked = openAiAnswers();

    const { json } = await overview();
    assert.equal(json.on, true, String(PLANS));
    assert.equal(json.trial, null);
    const { status, json: tried } = await tryOut();
    assert.equal(status, 402);
    assert.equal(tried.error.code, 'needs_plan');
    assert.equal(tried.pass, undefined);
    for (const pass of [undefined, 'f'.repeat(64)]) {
      const { status, json } = await study(pass);
      assert.equal(status, 402);
      assert.equal(json.error.code, 'needs_plan');
    }
    assert.equal(asked.length, 0);

    assert.equal((await study(await buy())).status, 200);
    assert.equal(asked.length, 1);
  }
});

test('switched off, the study tools are free, and there are no plans', async () => {
  for (const off of ['off', ' OFF ']) {
    env.PLANS = off;
    const asked = openAiAnswers({ cost: 1 });

    assert.deepEqual((await overview()).json, { on: false });
    assert.equal((await tryOut()).status, 404);
    assert.equal((await claim('proof-1')).status, 404);
    for (const pass of [undefined, 'f'.repeat(64)]) {
      const { status, plan } = await study(pass);
      assert.equal(status, 200);
      assert.equal(plan, undefined);
    }
    assert.equal(asked.length, 2);
  }
  assert.deepEqual(shop.asked, []);
  const tables = db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all();
  assert.deepEqual(tables.map(({ name }) => name), ['spent']);
});

test('tells what there is', async () => {
  const { status, json } = await overview();

  assert.equal(status, 200);
  assert.deepEqual(json, {
    on: true,
    trial: { pdfs: 5 },
    plans: [
      { plan: 'basic', pdfs: 15 },
      { plan: 'plus', pdfs: 50 },
    ],
    refill: { pdfs: 35 },
    yours: null,
  });
});

test('the study tools need a plan or a free try, and OpenAI is not asked', async () => {
  const asked = openAiAnswers();
  await buy();

  for (const pass of [
    undefined,
    'f'.repeat(64),
    'F'.repeat(64),
    'f'.repeat(63),
    "' OR 1=1 --",
    'proof-1',
  ]) {
    const { status, json } = await study(pass);
    assert.equal(status, 402);
    assert.equal(json.error.code, 'needs_plan');
  }
  assert.equal(asked.length, 0);
});

test('the free try works until it is used up', async () => {
  const asked = openAiAnswers();

  const { status, json } = await tryOut();
  assert.equal(status, 200);
  assert.match(json.pass, /^[0-9a-f]{64}$/);
  assert.equal(json.yours.left, trialPdfs);

  // The network's own limit is for less than a try.
  env.AI_DOLLARS_A_DAY_EACH = 'none';
  for (let left = trialPdfs - 1; left >= 0; left--) {
    const { status, plan } = await study(json.pass);
    assert.equal(status, 200);
    assert.equal(plan.left, left);
  }
  const { status: refused, json: why } = await study(json.pass);
  assert.equal(refused, 402);
  assert.equal(why.error.code, 'trial_used');
  assert.ok(why.yours.usedUp);
  assert.equal(asked.length, trialPdfs);

  // Installing the app again doesn't give another.
  const again = await tryOut();
  assert.notEqual(again.json.pass, json.pass);
  assert.equal((await study(again.json.pass)).json.error.code, 'trial_used');
  assert.ok((await overview(again.json.pass)).json.yours.usedUp);
});

test('free tries stay within the limits for everyone, and who pays does not', async () => {
  openAiAnswers({ cost: pdf });
  env.AI_DOLLARS_A_DAY_EACH = '0.03';

  // Made-up phones, one after another.
  let answered = 0;
  for (let n = 1; n <= 10; n++) {
    const { json } = await tryOut(n);
    const { status, json: why } = await study(json.pass);
    if (status === 200) answered++;
    else assert.equal(why.error.code, 'daily_limit');
  }
  assert.equal(answered, 2);
  // What was held for those that were refused is free again.
  const { json } = await tryOut(9);
  assert.equal(json.yours.left, trialPdfs);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM held').get().n, 0);

  env.AI_DOLLARS_A_MONTH = '0';
  env.AI_DOLLARS_A_DAY = '0';
  const pass = await buy();
  for (let n = 0; n < planPdfs.basic; n++) assert.equal((await study(pass)).status, 200);
  assert.equal((await study(pass)).json.error.code, 'used_up');
});

test('free tries from one network come to an end', async () => {
  for (let n = 1; n <= mostTrialsADay; n++) assert.equal((await tryOut(n)).status, 200);

  const { status, json } = await tryOut(1000);

  assert.equal(status, 429);
  assert.equal(json.error.code, 'too_often');
  assert.equal((await tryOut(1000, { address: '198.51.100.7' })).status, 200);
});

test('a free try needs a phone', async () => {
  for (const body of [
    {},
    { device: 5 },
    { device: null },
    { device: 'phone' },
    { device: device(1).toUpperCase().replace('0', 'A') },
    { device: `${device(1)}0` },
    { device: [device(1)] },
    null,
    5,
    'nonsense',
    '',
  ]) {
    const { status } = await send('/v1/plans/try', { method: 'POST', body });
    assert.equal(status, 400, JSON.stringify(body));
  }
});

test('only what the shop knows of gives a plan', async () => {
  shop.sold.set('waiting', { wait: true });
  shop.sold.set('over', { plan: 'plus', every: 'month', until: now, renews: false });

  const made = await claim('made-up');
  assert.equal(made.status, 402);
  assert.equal(made.json.error.code, 'not_bought');
  assert.equal((await claim('over')).json.error.code, 'plan_ended');
  assert.deepEqual((await claim('waiting')).json, { wait: true });
  assert.deepEqual(shop.told, []);
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM plans').get().n, 0);
});

test('a purchase needs a shop there is, and a proof', async () => {
  for (const body of [
    {},
    { shop: 'test' },
    { shop: 'test', proof: '' },
    { shop: 'test', proof: 5 },
    { shop: 'test', proof: ['proof-1'] },
    { shop: 'test', proof: 'x'.repeat(16001) },
    { shop: 'pretend', proof: 'proof-1' },
    { shop: 'constructor', proof: 'proof-1' },
    { shop: '__proto__', proof: 'proof-1' },
    { shop: ['test'], proof: 'proof-1' },
    { proof: 'proof-1' },
    null,
    'nonsense',
  ]) {
    const { status } = await send('/v1/plans/claim', { method: 'POST', body });
    assert.equal(status, 400, JSON.stringify(body)?.slice(0, 80));
  }
  const { status } = await claim('x'.repeat(30000));
  assert.equal(status, 413);
  assert.deepEqual(shop.asked, []);
});

test('trying made-up purchases comes to an end, and buying does not', async () => {
  for (let n = 0; n < 150; n++) assert.ok(await buy(`proof-${n}`), n);

  for (let n = 0; n < mostRefusedADay; n++) {
    assert.equal((await claim(`made-up-${n}`)).status, 402);
  }
  const asked = shop.asked.length;
  assert.equal((await claim('one more')).json.error.code, 'too_often');
  assert.equal(shop.asked.length, asked);
  // Elsewhere, and the day after.
  assert.equal((await claim('proof-1', { address: '198.51.100.7' })).status, 200);
  now += 24 * 60 * 60 * 1000;
  assert.equal((await claim('proof-1')).status, 200);
});

test('a plan works on each phone that shows the purchase, and they share it', async () => {
  openAiAnswers();
  const first = await buy();
  const { json } = await claim('proof-1');

  assert.notEqual(json.pass, first);
  await study(first);
  assert.equal((await overview(json.pass)).json.yours.left, planPdfs.basic - 1);

  // One that has a pass for it keeps that.
  const again = await claim('proof-1', { pass: first });
  assert.equal(again.json.pass, undefined);
  assert.equal(again.json.yours.left, planPdfs.basic - 1);
  // The shop needs to hear only once that it counts.
  assert.deepEqual(shop.told, ['proof-1']);
});

test('what was paid is not lost when the shop does not answer', async () => {
  shop.sold.set('proof-1', { plan: 'plus', every: 'month', until: addMonths(now, 1), renews: true });
  shop.isOpen = false;

  const { status, json } = await claim('proof-1');
  assert.equal(status, 503);
  assert.equal(json.error.code, 'shop_silent');

  // It doesn't count as a made-up one, and can be shown again.
  shop.isOpen = true;
  const done = shop.done;
  shop.done = async () => {
    throw new Error('Closed.');
  };
  const { pass, yours } = (await claim('proof-1')).json;
  assert.equal(yours.plan, 'plus');
  assert.deepEqual(shop.told, []);

  // The shop hears that it counts the next time it's asked.
  shop.done = done;
  now += 24 * 60 * 60 * 1000;
  assert.equal((await overview(pass)).json.yours.plan, 'plus');
  assert.deepEqual(shop.told, ['proof-1']);
});

test('a refill the shop could not be told of counts once', async () => {
  const pass = await buy();
  shop.sold.set('refill-1', { refill: true });
  const done = shop.done;
  shop.done = async () => {
    throw new Error('Closed.');
  };
  await claim('refill-1', { pass });
  shop.done = done;

  const { json } = await claim('refill-1', { pass });

  assert.equal(json.yours.refill.left, 35);
  assert.equal(json.pass, undefined);
  assert.deepEqual(shop.told, ['proof-1', 'refill-1']);
});

test('a refill without a plan is left for the shop to give back', async () => {
  shop.sold.set('refill-1', { refill: true });
  const { json: trial } = await tryOut();

  for (const pass of [undefined, 'f'.repeat(64), trial.pass]) {
    assert.equal((await claim('refill-1', { pass })).json.error.code, 'no_plan');
  }
  assert.deepEqual(shop.told, []);
});

test('a plan ends when the shop says so, and goes on when it is paid', async () => {
  openAiAnswers();
  const pass = await buy('proof-1', 'basic', 'month');
  for (let n = 0; n < 15; n++) await study(pass);
  assert.equal((await study(pass)).json.error.code, 'used_up');

  // Paid again.
  now = addMonths(now, 1);
  shop.sold.get('proof-1').until = addMonths(now, 1);
  const { status, plan } = await study(pass);
  assert.equal(status, 200);
  assert.equal(plan.left, 14);

  // Given back.
  shop.sold.delete('proof-1');
  assert.equal((await study(pass)).status, 200);
  now += 24 * 60 * 60 * 1000;
  const ended = await study(pass);
  assert.equal(ended.status, 402);
  assert.equal(ended.json.error.code, 'plan_ended');
  assert.ok(ended.json.yours.ended);
});

test('the shop is not asked for each request', async () => {
  openAiAnswers();
  const pass = await buy();
  for (let n = 0; n < 5; n++) await study(pass);
  for (let n = 0; n < 5; n++) await overview(pass);
  assert.equal(shop.asked.length, 1);

  // Nor over and over when it doesn't answer.
  shop.isOpen = false;
  now += 24 * 60 * 60 * 1000;
  for (let n = 0; n < 5; n++) assert.equal((await study(pass)).status, 200);
  assert.equal(shop.asked.length, 2);
});

test('counts what OpenAI remembered as the little it costs', async () => {
  const pass = await buy();
  globalThis.fetch = async () =>
    Response.json({
      choices: [],
      usage: {
        prompt_tokens: 20000,
        completion_tokens: 2000,
        prompt_tokens_details: { cached_tokens: 18000 },
      },
    });

  await study(pass);

  // 2,000 read, 18,000 read again, and 2,000 written.
  assert.equal(db.prepare('SELECT used FROM plans').get().used, 250 + 180 + 1000);
});

test('errors take nothing from a plan', async () => {
  const pass = await buy();
  for (const answer of [
    async () => Response.json({ error: { code: 'server_error' } }, { status: 500 }),
    async () => new Response('<h1>Bad gateway</h1>', { status: 502 }),
    async () => {
      throw new TypeError('Network connection lost.');
    },
  ]) {
    globalThis.fetch = answer;
    const { status, json } = await study(pass);
    assert.ok(status >= 500);
    assert.equal(json.error.code, 'openai_error');
    assert.doesNotMatch(JSON.stringify(json), /connection lost|sk-/);
  }
  assert.equal((await overview(pass)).json.yours.left, planPdfs.basic);
});

test('an answer is counted though the app is gone by then', async () => {
  const waits = [];
  openAiAnswers();
  const pass = await buy();

  await study(pass, { ctx: { waitUntil: (promise) => waits.push(promise) } });

  assert.equal(waits.length, 1);
  await waits[0];
});

test('an answer that could not be counted still comes, and counts later', async () => {
  const { json } = await tryOut();
  openAiAnswers();
  const { SPENDING } = env;
  const spending = SPENDING.get();
  env.SPENDING = {
    ...SPENDING,
    get: () => ({
      fetch: async (request) => {
        if (request.url.endsWith('/settle')) throw new Error('Busy.');
        return spending.fetch(request);
      },
    }),
  };
  const { status, plan } = await study(json.pass);
  assert.equal(status, 200);
  assert.equal(plan, undefined);

  env.SPENDING = SPENDING;
  now += 11 * 60 * 1000;
  const { left } = (await study(json.pass)).plan;
  assert.ok(left > 3 && left < 4, `${left} left`);
});

test('keeps no passes, only their fingerprints, and gives away no purchases', async () => {
  openAiAnswers();
  const pass = await buy('proof-secret');
  const { json: trial } = await tryOut();
  const answers = [await overview(pass), await study(pass), await claim('proof-secret', { pass })];

  const tables = db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all();
  const kept = JSON.stringify(tables.map(({ name }) => db.prepare(`SELECT * FROM ${name}`).all()));
  assert.ok(kept.includes('proof-secret'));
  assert.ok(!kept.includes(pass));
  assert.ok(!kept.includes(trial.pass));
  assert.ok(!kept.includes('203.0.113.5'));
  assert.doesNotMatch(JSON.stringify(answers), /proof-secret|sk-/);
});

test('takes nothing else about plans', async () => {
  const pass = await buy();
  for (const [path, method, status] of [
    ['/v1/plans', 'POST', 405],
    ['/v1/plans', 'DELETE', 405],
    ['/v1/plans/try', 'GET', 405],
    ['/v1/plans/claim', 'PUT', 405],
    ['/v1/plans/', 'GET', 404],
    ['/v1/plans/settle', 'POST', 404],
    ['/v1/plans/told', 'POST', 404],
    ['/v1/plans/constructor', 'POST', 404],
    ['/v1/plansx', 'GET', 404],
  ]) {
    const body = method === 'GET' ? undefined : { id: 'id1', bought: null };
    assert.equal((await send(path, { method, body, pass })).status, status, `${method} ${path}`);
  }
  const website = await overview(pass, { headers: { Origin: 'https://example.com' } });
  assert.equal(website.status, 403);
  delete env.SPENDING;
  assert.equal((await overview(pass)).status, 500);
});

test('the server online has no pretend shop', async () => {
  delete shops.test;
  assert.ok(!('pretend' in shops));
  for (const file of readdirSync(new URL('../src/', import.meta.url))) {
    const text = readFileSync(new URL(`../src/${file}`, import.meta.url), 'utf8');
    assert.doesNotMatch(text, /from '\.\.\//, file);
  }
  assert.match(
    readFileSync(new URL('../wrangler.toml', import.meta.url), 'utf8'),
    /^main = "src\/index\.js"$/m,
  );
});

test('the pretend shop sells what the pretend app says', async () => {
  shops.test = pretendShop;
  now = Date.now();
  const from = new Date(now - 1000).toISOString();
  const proof = JSON.stringify({ plan: 'plus', every: 'year', from, id: 1 });

  const { json } = await claim(proof);
  assert.equal(json.yours.plan, 'plus');
  assert.equal(json.yours.every, 'year');
  const refill = await claim(JSON.stringify({ refill: true, id: 2 }), { pass: json.pass });
  assert.equal(refill.json.yours.refill.left, 35);
  const basic = JSON.stringify({ plan: 'basic', every: 'month', from, follows: proof, id: 3 });
  assert.equal((await claim(basic, { pass: json.pass })).json.yours.plan, 'basic');
  // Ended in its third month, which is paid for.
  const day = (months) => new Date(addMonths(now, months)).toISOString();
  const ended = { plan: 'basic', every: 'month', from: day(-2), renews: false };
  const { yours } = (await claim(JSON.stringify({ ...ended, paid: 3, id: 4 }))).json;
  assert.equal(yours.renews, false);
  assert.equal(yours.until.slice(0, 7), day(1).slice(0, 7));
  assert.equal((await claim(JSON.stringify({ ...ended, id: 5 }))).status, 402);
  for (const wrong of ['nonsense', '{}', 'null', JSON.stringify({ plan: 'plus', every: 'day', from })]) {
    assert.equal((await claim(wrong)).status, 402, wrong);
  }
});
