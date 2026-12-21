// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import server from '../src/index.js';

const realFetch = globalThis.fetch;
afterEach(() => {
  globalThis.fetch = realFetch;
});

const env = { OPENAI_API_KEY: 'sk-secret', STUDY_CODES: 'ABCD-EFGH-JKLM, NPQR-STUV-WXYZ' };

function chat(
  body,
  { path = '/v1/chat/completions', method = 'POST', code = 'ABCD-EFGH-JKLM' } = {},
) {
  return new Request(`https://ai.example.test${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(code ? { 'X-Study-Code': code } : {}),
    },
    body: method === 'POST' ? JSON.stringify(body) : undefined,
  });
}

const question = {
  model: 'gpt-6-luna',
  messages: [{ role: 'user', content: 'Notes' }],
  response_format: { type: 'json_schema', json_schema: { name: 'summary' } },
  reasoning_effort: 'low',
};

test('passes chat requests to OpenAI with the key', async () => {
  let sent;
  globalThis.fetch = async (url, init) => {
    sent = { url, init };
    return new Response('{"choices": []}', { status: 200 });
  };

  const response = await server.fetch(
    chat({ ...question, n: 50, max_tokens: 100000 }),
    env,
  );

  assert.equal(response.status, 200);
  assert.equal(await response.text(), '{"choices": []}');
  assert.equal(sent.url, 'https://api.openai.com/v1/chat/completions');
  assert.equal(sent.init.headers.Authorization, 'Bearer sk-secret');
  // Only what the app sends.
  assert.deepEqual(JSON.parse(sent.init.body), question);
});

test("passes OpenAI's errors back as they are", async () => {
  globalThis.fetch = async () =>
    new Response('{"error": {"code": "insufficient_quota"}}', { status: 429 });

  const response = await server.fetch(chat(question), env);

  assert.equal(response.status, 429);
  assert.equal((await response.json()).error.code, 'insufficient_quota');
});

test('refuses anything else, without asking OpenAI', async () => {
  globalThis.fetch = async () => assert.fail('Asked OpenAI');

  const cases = [
    [chat(question, { path: '/v1/models', method: 'GET' }), 404],
    [chat(question, { method: 'GET' }), 405],
    [chat({ ...question, model: 'gpt-4o' }), 404],
    [chat({ ...question, messages: [] }), 400],
    [chat({ ...question, reasoning_effort: 'max' }), 400],
    [chat({ ...question, reasoning_effort: 2 }), 400],
  ];
  for (const [request, status] of cases) {
    assert.equal((await server.fetch(request, env)).status, status);
  }
  const noKey = await server.fetch(chat(question), { STUDY_CODES: env.STUDY_CODES });
  assert.equal(noKey.status, 500);
  assert.equal((await noKey.json()).error.code, 'no_server_key');
});

test('allows the models in MODELS', async () => {
  globalThis.fetch = async () => new Response('{}', { status: 200 });

  const response = await server.fetch(chat({ ...question, model: 'gpt-4.1-mini' }), {
    ...env,
    MODELS: 'gpt-4o-mini, gpt-4.1-mini',
  });

  assert.equal(response.status, 200);
});

test('still allows gpt-4o-mini, for older copies of the app', async () => {
  let sent;
  globalThis.fetch = async (url, init) => {
    sent = init;
    return new Response('{}', { status: 200 });
  };
  const older = {
    model: 'gpt-4o-mini',
    messages: question.messages,
    response_format: question.response_format,
  };

  const response = await server.fetch(chat(older), env);

  assert.equal(response.status, 200);
  // It can't think, so nothing about effort is added.
  assert.deepEqual(JSON.parse(sent.body), older);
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

test('lets only people with a code use the study tools', async () => {
  let asked = 0;
  globalThis.fetch = async () => {
    asked++;
    return new Response('{"choices": []}', { status: 200 });
  };
  const status = async (code, withEnv = env) =>
    (await server.fetch(chat(question, { code }), withEnv)).status;

  assert.equal(await status(null), 403);
  assert.equal(await status('ABCD-EFGH-JKLX'), 403);
  const refused = await server.fetch(chat(question, { code: 'nope' }), env);
  assert.equal((await refused.json()).error.code, 'locked');
  assert.equal(asked, 0);

  // Either code works, typed in any case, with or without dashes.
  assert.equal(await status('abcd efgh jklm'), 200);
  assert.equal(await status('NPQRSTUVWXYZ'), 200);
  assert.equal(asked, 2);

  // Without codes set, or with only short ones, nobody gets in.
  assert.equal(await status('ABCD-EFGH-JKLM', { OPENAI_API_KEY: 'sk-secret' }), 403);
  assert.equal(await status('ABC', { ...env, STUDY_CODES: 'ABC' }), 403);
  assert.equal(asked, 2);
});

test('checks a code without asking OpenAI', async () => {
  globalThis.fetch = async () => assert.fail('Asked OpenAI');
  const access = (code) =>
    server.fetch(
      new Request('https://ai.example.test/v1/access', {
        headers: code ? { 'X-Study-Code': code } : {},
      }),
      env,
    );

  const open = await access('abcd-efgh-jklm');
  assert.equal(open.status, 200);
  assert.deepEqual(await open.json(), { open: true });
  assert.equal((await access('WRONG-CODE-HERE')).status, 403);
  assert.equal((await access(null)).status, 403);
});
