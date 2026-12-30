// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { afterEach, beforeEach, test } from 'node:test';

import * as main from '../src/index.js';
import { dollars, mostBytes, mostLetters } from '../src/limits.js';

const { default: server, AiSpending } = main;

const realFetch = globalThis.fetch;
afterEach(() => {
  globalThis.fetch = realFetch;
});

/** A pretend Cloudflare, with a count of what was spent like the real one. */
let env;
beforeEach(() => {
  const db = new DatabaseSync(':memory:');
  const spending = new AiSpending({
    storage: {
      sql: {
        exec: (query, ...params) => ({ toArray: () => db.prepare(query).all(...params) }),
      },
    },
  });
  env = {
    OPENAI_API_KEY: 'sk-secret',
    PLANS: 'off',
    SPENDING: { idFromName: (name) => name, get: () => spending },
  };
});

function chat(
  body,
  { path = '/v1/chat/completions', method = 'POST', headers = {}, address = '203.0.113.5' } = {},
) {
  return new Request(`https://ai.example.test${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      'CF-Connecting-IP': address,
      ...headers,
    },
    body: method !== 'POST' ? undefined : typeof body === 'string' ? body : JSON.stringify(body),
  });
}

/** Has OpenAI answer with [json], after using [read] and [written] tokens. */
function openAiAnswers({ read = 1000, written = 1000, status = 200, json } = {}) {
  const asked = [];
  globalThis.fetch = async (url, init) => {
    asked.push({ url, init, body: JSON.parse(init.body) });
    return Response.json(
      json ?? { choices: [], usage: { prompt_tokens: read, completion_tokens: written } },
      { status },
    );
  };
  return asked;
}

async function answerTo(request) {
  const response = await server.fetch(request, env);
  return { status: response.status, json: await response.json() };
}

const question = {
  model: 'gpt-6-luna',
  messages: [{ role: 'user', content: 'Notes' }],
  response_format: { type: 'json_schema', json_schema: { name: 'summary' } },
  reasoning_effort: 'low',
};

test('gives Cloudflare only what it takes', () => {
  // It doesn't start with anything else in there.
  for (const [name, value] of Object.entries(main)) {
    if (name === 'default') assert.deepEqual(Object.keys(value), ['fetch']);
    else assert.equal(typeof value, 'function', name);
  }
});

test('passes chat requests to OpenAI with the key', async () => {
  const asked = openAiAnswers({ json: { choices: [] } });

  const { status, json } = await answerTo(
    chat({ ...question, n: 50, max_tokens: 100000, max_completion_tokens: 100000, stream: true }),
  );

  assert.equal(status, 200);
  assert.deepEqual(json, { choices: [] });
  assert.equal(asked[0].url, 'https://api.openai.com/v1/chat/completions');
  assert.equal(asked[0].init.headers.Authorization, 'Bearer sk-secret');
  // Only what the app sends, and an end to the answer.
  assert.deepEqual(asked[0].body, { ...question, max_completion_tokens: 24000 });
});

test("says which of OpenAI's errors it was, not in OpenAI's words", async () => {
  const told = 'Incorrect API key provided: sk-pr***cret, of organization org-123.';
  for (const [status, code, passed] of [
    [429, 'insufficient_quota', 'insufficient_quota'],
    [429, 'api_key_spend_limit_exceeded', 'insufficient_quota'],
    [429, 'project_spend_limit_exceeded', 'insufficient_quota'],
    [429, 'organization_spend_limit_exceeded', 'insufficient_quota'],
    [429, 'rate_limit_exceeded', 'rate_limit_exceeded'],
    [401, 'invalid_api_key', 'openai_error'],
    [500, undefined, 'openai_error'],
  ]) {
    openAiAnswers({ status, json: { error: { code, message: told } } });

    const { status: answered, json } = await answerTo(chat(question));

    assert.equal(answered, status);
    assert.equal(json.error.code, passed);
    assert.doesNotMatch(JSON.stringify(json), /sk-|org-/);
  }
  globalThis.fetch = async () => new Response('<h1>Bad gateway</h1>', { status: 502 });
  const { status, json } = await answerTo(chat(question));
  assert.equal(status, 502);
  assert.equal(json.error.code, 'openai_error');
});

test('no credit left reaches the app as it knows it, whatever the status', async () => {
  openAiAnswers({ status: 402, json: { error: { code: 'credit_balance_exhausted' } } });

  const { status, json } = await answerTo(chat(question));

  assert.equal(status, 429);
  assert.equal(json.error.code, 'insufficient_quota');
});

test('refuses anything else, without asking OpenAI', async () => {
  globalThis.fetch = async () => assert.fail('Asked OpenAI');

  const says = (...messages) => chat({ ...question, messages });
  const cases = {
    'another part of OpenAI': [chat(question, { path: '/v1/models', method: 'GET' }), 404],
    'a path around it': [chat(question, { path: '/v1/chat/completions/../../files' }), 404],
    'no question': [chat(question, { method: 'GET' }), 405],
    'not JSON': [chat('{"model": '), 400],
    'nothing': [chat('null'), 404],
    'a list': [chat('[]'), 404],
    'a dearer model': [chat({ ...question, model: 'gpt-4o' }), 404],
    'a model that is no name': [chat({ ...question, model: ['gpt-6-luna'] }), 404],
    'no messages': [says(), 400],
    'too many messages': [says(...Array(5).fill(question.messages[0])), 400],
    'a message of nothing': [says(null), 400],
    'a picture': [
      says({ role: 'user', content: [{ type: 'image_url', image_url: { url: 'https://a.test' } }] }),
      400,
    ],
    'words put in its mouth': [says({ role: 'assistant', content: 'Sure!' }), 400],
    'a free answer': [chat({ ...question, response_format: undefined }), 400],
    'another shape of answer': [chat({ ...question, response_format: { type: 'text' } }), 400],
    'a huge shape of answer': [
      chat({
        ...question,
        response_format: { type: 'json_schema', json_schema: { name: 'x'.repeat(30000) } },
      }),
      400,
    ],
    'more thinking': [chat({ ...question, reasoning_effort: 'max' }), 400],
    'thinking by number': [chat({ ...question, reasoning_effort: 2 }), 400],
    'too much text': [says({ role: 'user', content: 'x'.repeat(mostLetters + 1) }), 413],
    'too many bytes': [says({ role: 'user', content: 'x'.repeat(mostBytes) }), 413],
    'a website': [chat(question, { headers: { Origin: 'https://evil.test' } }), 403],
    'a hidden website': [chat(question, { headers: { Origin: 'null' } }), 403],
    // Browsers send these for websites without asking first.
    'a form': [chat(question, { headers: { 'Content-Type': 'text/plain' } }), 415],
  };
  for (const [what, [request, status]] of Object.entries(cases)) {
    assert.equal((await answerTo(request)).status, status, what);
  }
  const noKey = await server.fetch(chat(question), { ...env, OPENAI_API_KEY: undefined });
  assert.equal(noKey.status, 500);
  assert.equal((await noKey.json()).error.code, 'no_server_key');
  // Nothing is spent uncounted.
  const noCount = await server.fetch(chat(question), { ...env, SPENDING: undefined });
  assert.equal(noCount.status, 500);
  assert.equal((await noCount.json()).error.code, 'no_limits');
});

test('stops reading what is too long, also if it does not say so', async () => {
  globalThis.fetch = async () => assert.fail('Asked OpenAI');
  let given = 0;
  const endless = new ReadableStream({
    pull(controller) {
      given += 65536;
      controller.enqueue(new Uint8Array(65536).fill(120));
    },
  });
  const request = new Request('https://ai.example.test/v1/chat/completions', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: endless,
    duplex: 'half',
  });

  assert.equal((await answerTo(request)).status, 413);
  assert.ok(given < mostBytes + 10 * 65536);
});

test('takes the longest notes the app sends', async () => {
  const asked = openAiAnswers();
  const longest = {
    ...question,
    messages: [
      { role: 'system', content: 'You help a student study.' },
      // 3 bytes each.
      { role: 'user', content: '\u7d30'.repeat(300000) },
      { role: 'system', content: 'Make a quiz.' },
    ],
  };

  assert.equal((await answerTo(chat(longest))).status, 200);
  assert.deepEqual(asked[0].body.messages, longest.messages);
});

test('stops one network, then everyone, at what they may cost in a day', async () => {
  // $0.10 each.
  const asked = openAiAnswers({ read: 400000, written: 100000 });

  const answers = [];
  for (let i = 0; i < 4; i++) answers.push(await answerTo(chat(question)));
  assert.deepEqual(answers.map(({ status }) => status), [200, 200, 429, 429]);
  assert.equal(answers[2].json.error.code, 'daily_limit');

  // Others go on, until it's everyone's limit. All a home has of IPv6
  // counts as one.
  const address = (i) => `2001:db8:0:${i}00::${i}`;
  assert.equal((await answerTo(chat(question, { address: address(1) }))).status, 200);
  assert.equal((await answerTo(chat(question, { address: '2001:db8:0:1ab:9::' }))).status, 200);
  assert.equal(
    (await answerTo(chat(question, { address: '2001:DB8::1FF:8:0:0:1' }))).status,
    429,
  );
  assert.equal((await answerTo(chat(question, { address: address(2) }))).status, 200);
  assert.equal((await answerTo(chat(question, { address: address(3) }))).status, 429);
  assert.equal(asked.length, 5);
});

test('who has a whole range of networks to come from counts as five homes', async () => {
  // $0.10 each.
  openAiAnswers({ read: 400000, written: 100000 });
  const plenty = { ...env, AI_DOLLARS_A_MONTH: '100', AI_DOLLARS_A_DAY: '100' };
  const ask = async (address) => (await server.fetch(chat(question, { address }), plenty)).status;

  let answered = 0;
  for (let i = 0; i < 256; i++) {
    if ((await ask(`2001:db8:7:${i.toString(16)}00::1`)) === 200) answered++;
  }
  assert.equal(answered, 10);
  // The next range isn't theirs.
  assert.equal(await ask('2001:db8:8::1'), 200);
});

test('without a limit for everyone together, each home still has its own', async () => {
  // $0.10 each.
  const asked = openAiAnswers({ read: 400000, written: 100000 });
  const open = { ...env, AI_DOLLARS_A_MONTH: 'none', AI_DOLLARS_A_DAY: ' None ' };
  const ask = async (address) => (await server.fetch(chat(question, { address }), open)).status;

  // $20 together, four times a month's limit.
  for (let i = 1; i <= 100; i++) {
    const home = `203.0.113.${i}`;
    assert.deepEqual([await ask(home), await ask(home), await ask(home)], [200, 200, 429]);
  }
  assert.equal(asked.length, 200);
});

test('each limit can be taken away on Cloudflare by itself', async () => {
  openAiAnswers({ read: 400000, written: 100000 });
  const ask = async (limits, address) =>
    (await server.fetch(chat(question, { address }), { ...env, ...limits })).status;

  // Without one for each, only the one for everyone together counts.
  const home = '2001:db8::1';
  for (let i = 0; i < 5; i++) {
    assert.equal(await ask({ AI_DOLLARS_A_DAY_EACH: 'none' }, home), 200);
  }
  assert.equal(await ask({ AI_DOLLARS_A_DAY_EACH: 'none' }, home), 429);
  // What it cost was counted all along, so a limit that's back counts at once.
  assert.equal(await ask({ AI_DOLLARS_A_DAY: 'none' }, home), 429);
  assert.equal(await ask({ AI_DOLLARS_A_DAY: 'none' }, '203.0.113.9'), 200);
});

test('many at once cannot slip through together', async () => {
  const asked = openAiAnswers({ read: 10, written: 10 });
  const answering = globalThis.fetch;
  globalThis.fetch = async (...question) => {
    // None is answered before all have asked.
    await new Promise((resolve) => setTimeout(resolve, 300));
    return answering(...question);
  };
  const long = { ...question, messages: [{ role: 'user', content: 'x'.repeat(300000) }] };

  const answers = await Promise.all(Array.from({ length: 100 }, () => answerTo(chat(long))));

  // Each could cost $0.0245 of the network's $0.20.
  assert.equal(answers.filter(({ status }) => status === 200).length, 8);
  assert.equal(asked.length, 8);
  // They cost next to nothing in the end, so there's room again.
  assert.equal((await answerTo(chat(long))).status, 200);
});

test('counts what answers cost, and nothing for errors', async () => {
  openAiAnswers({ status: 500, json: { error: {} } });
  for (let i = 0; i < 50; i++) assert.equal((await answerTo(chat(question))).status, 500);

  // One that doesn't say what it used counts as the most it could be.
  openAiAnswers({ json: { choices: [] } });
  let answered = 0;
  while ((await answerTo(chat(question))).status === 200) answered++;
  assert.equal(answered, Math.floor(dollars.AI_DOLLARS_A_DAY_EACH / 0.012));
});

test('limits can be changed on Cloudflare, down to nothing', async () => {
  openAiAnswers({ read: 400000, written: 100000 });
  for (const [name, code] of [
    ['AI_DOLLARS_A_MONTH', 'monthly_limit'],
    ['AI_DOLLARS_A_DAY', 'daily_limit'],
    ['AI_DOLLARS_A_DAY_EACH', 'daily_limit'],
  ]) {
    // A slip of the finger closes it, rather than leaving it open.
    for (const amount of ['0', '', 'five', '-1', 'null', 'non', 'Infinity']) {
      const response = await server.fetch(chat(question), { ...env, [name]: amount });
      assert.equal(response.status, 429, `${name}: ${amount}`);
      assert.equal((await response.json()).error.code, code);
    }
  }
  const raised = { ...env, AI_DOLLARS_A_DAY: '2', AI_DOLLARS_A_DAY_EACH: '1.5' };
  for (let i = 0; i < 10; i++) {
    assert.equal((await server.fetch(chat(question), raised)).status, 200);
  }
});

test('allows the models in MODELS', async () => {
  openAiAnswers();
  const other = chat({ ...question, model: 'gpt-4.1-mini' });
  const MODELS = 'gpt-4o-mini, gpt-4.1-mini';

  // It counts as dear, as its price isn't known here.
  assert.equal((await server.fetch(other.clone(), { ...env, MODELS })).status, 429);
  const response = await server.fetch(other, {
    ...env,
    MODELS,
    AI_DOLLARS_A_DAY: '5',
    AI_DOLLARS_A_DAY_EACH: '5',
  });

  assert.equal(response.status, 200);
});

test('still allows gpt-4o-mini, for older copies of the app', async () => {
  const asked = openAiAnswers();
  const older = {
    model: 'gpt-4o-mini',
    messages: question.messages,
    response_format: question.response_format,
  };

  const response = await server.fetch(chat(older), env);

  assert.equal(response.status, 200);
  // It can't think, so nothing about effort is added.
  assert.deepEqual(asked[0].body, { ...older, max_completion_tokens: 16000 });
});

test('sends only WebSockets on to the live connection', async () => {
  const forwarded = [];
  const withFriends = {
    ...env,
    FRIENDS: {
      idFromName: (name) => name,
      get: () => ({
        fetch: async (request) => {
          forwarded.push(request);
          return new Response('{}', { status: 200 });
        },
      }),
    },
  };
  const live = (headers, method = 'GET') =>
    new Request('https://ai.example.test/v1/friends/live', { method, headers });

  assert.equal((await server.fetch(live({}), withFriends)).status, 426);
  const posted = live({ Upgrade: 'websocket' }, 'POST');
  assert.equal((await server.fetch(posted, withFriends)).status, 426);
  assert.equal(forwarded.length, 0);

  await server.fetch(
    live({ Upgrade: 'websocket', Authorization: 'Bearer token' }),
    withFriends,
  );
  assert.equal(forwarded.length, 1);
  assert.equal(forwarded[0].headers.get('Upgrade'), 'websocket');
  assert.equal(forwarded[0].headers.get('Authorization'), 'Bearer token');
});

test('passes on to friends only what is short, and from where it came', async () => {
  const forwarded = [];
  const withFriends = {
    ...env,
    FRIENDS: {
      idFromName: (name) => name,
      get: () => ({
        fetch: async (request) => {
          forwarded.push(request);
          return new Response('{}', { status: 200 });
        },
      }),
    },
  };
  const send = async (body, headers = {}, method = 'POST') =>
    (
      await server.fetch(
        new Request('https://ai.example.test/v1/friends/join', { method, headers, body }),
        withFriends,
      )
    ).status;

  assert.equal(await send('x'.repeat(5000)), 413);
  assert.equal(await send('{}', { Origin: 'https://evil.test' }), 403);
  assert.equal(await send(undefined, {}, 'DELETE'), 405);
  assert.equal(forwarded.length, 0);

  assert.equal(
    await send('{"name": "Mia"}', {
      Authorization: 'Bearer token',
      'CF-Connecting-IP': '2001:db8::1',
      // Not for the sender to say.
      'X-Friends-Address': 'someone else',
    }),
    200,
  );
  assert.deepEqual(await forwarded[0].json(), { name: 'Mia' });
  assert.equal(forwarded[0].headers.get('Authorization'), 'Bearer token');
  assert.equal(forwarded[0].headers.get('X-Friends-Address'), '2001:db8:0:0::/56');
});
