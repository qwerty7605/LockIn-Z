// LockIn Z's AI server: passes the app's study-tool requests to OpenAI with
// the developer's key, so the key is never in the app or this repo. It runs
// on Cloudflare Workers. The key is the secret OPENAI_API_KEY, set with
// `npx wrangler secret put OPENAI_API_KEY`; MODELS lists the models the app
// may ask for, comma-separated (defaultModels unless set).
//
// Only chat requests pass, with only the fields the app sends, so the key
// can't be used for anything else.
//
// Each use is paid for from the developer's OpenAI account, so the study
// tools are only for people with a code: the app sends it as X-Study-Code,
// and the secret STUDY_CODES lists the codes that work, comma-separated,
// so one can be taken back without the others. Without it, nobody gets in.
// GET /v1/access checks a code without asking OpenAI anything.
//
// It also holds study with friends, under /v1/friends (see friends.js).

export { FriendsHub } from './friends.js';

const openAi = 'https://api.openai.com/v1/chat/completions';

// gpt-4o-mini is for copies of the app from before gpt-6-luna, until OpenAI
// turns it off on 2027-01-14.
const defaultModels = 'gpt-6-luna, gpt-4o-mini';

// How long a reasoning model may think before it answers. More costs more,
// and notes don't need it.
const efforts = ['none', 'low', 'medium'];

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/v1/friends' || url.pathname.startsWith('/v1/friends/')) {
      return friends(request, env);
    }
    if (url.pathname === '/v1/access') {
      if (request.method !== 'GET') {
        return problem(405, 'method_not_allowed', 'Only GET.');
      }
      return (await hasCode(request, env)) ? Response.json({ open: true }) : locked();
    }
    if (url.pathname !== '/v1/chat/completions') {
      return problem(404, 'not_found', 'Nothing here.');
    }
    if (request.method !== 'POST') {
      return problem(405, 'method_not_allowed', 'Only POST.');
    }
    if (!(await hasCode(request, env))) return locked();
    if (!env.OPENAI_API_KEY) {
      return problem(500, 'no_server_key', 'The server has no OpenAI key.');
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return problem(400, 'bad_request', 'The request is not JSON.');
    }
    const {
      model,
      messages,
      response_format: responseFormat,
      reasoning_effort: effort,
    } = body ?? {};
    const models = (env.MODELS || defaultModels)
      .split(',')
      .map((name) => name.trim())
      .filter(Boolean);
    if (!models.includes(model)) {
      return problem(404, 'model_not_found', `The server doesn't allow ${model}.`);
    }
    if (!Array.isArray(messages) || messages.length === 0) {
      return problem(400, 'bad_request', 'No messages.');
    }
    if (effort != null && !efforts.includes(effort)) {
      return problem(400, 'bad_request', "The server doesn't allow that effort.");
    }

    const answer = await fetch(openAi, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.OPENAI_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model,
        messages,
        ...(responseFormat ? { response_format: responseFormat } : {}),
        ...(effort != null ? { reasoning_effort: effort } : {}),
      }),
    });
    return new Response(answer.body, {
      status: answer.status,
      headers: { 'Content-Type': 'application/json' },
    });
  },
};

/** Passes [request] to the one FriendsHub, with the address it came from. */
function friends(request, env) {
  if (!env.FRIENDS) {
    return problem(500, 'no_friends', 'The server has no friends storage.');
  }
  // Only WebSockets go on to the live connection, so stray visits don't
  // count against the friends' storage.
  const path = new URL(request.url).pathname.replace(/\/+$/, '');
  if (
    path === '/v1/friends/live' &&
    (request.method !== 'GET' ||
      (request.headers.get('Upgrade') ?? '').toLowerCase() !== 'websocket')
  ) {
    return problem(426, 'upgrade_required', 'Open this as a WebSocket.');
  }
  const forwarded = new Request(request);
  forwarded.headers.set(
    'X-Friends-Address',
    request.headers.get('CF-Connecting-IP') ?? 'unknown',
  );
  return env.FRIENDS.get(env.FRIENDS.idFromName('all')).fetch(forwarded);
}

/** The shortest code that counts, so a weak one can't be set by mistake. */
const shortestCode = 8;

/** Whether [request] has one of the codes in STUDY_CODES. */
async function hasCode(request, env) {
  const given = plainCode(request.headers.get('X-Study-Code'));
  if (given.length < shortestCode) return false;
  const codes = (env.STUDY_CODES ?? '')
    .split(',')
    .map(plainCode)
    .filter((code) => code.length >= shortestCode);
  // Compared as hashes, so how long a comparison takes says nothing.
  const givenHash = await sha256(given);
  for (const code of codes) {
    if ((await sha256(code)) === givenHash) return true;
  }
  return false;
}

/** [code] in capitals without spaces or dashes, so it can be typed either way. */
function plainCode(code) {
  return typeof code === 'string' ? code.toUpperCase().replace(/[^A-Z0-9]/g, '') : '';
}

async function sha256(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function locked() {
  return problem(403, 'locked', 'The study tools are closed for now.');
}

function problem(status, code, message) {
  return Response.json(
    { error: { message, type: 'server_error', code } },
    { status },
  );
}
