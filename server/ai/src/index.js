// LockIn Z's AI server: passes the app's study-tool requests to OpenAI with
// the developer's key, so the key is never in the app or this repo. It runs
// on Cloudflare Workers. The key is the secret OPENAI_API_KEY, set with
// `npx wrangler secret put OPENAI_API_KEY`; MODELS lists the models the app
// may ask for, comma-separated (defaultModels unless set).
//
// Anyone can find the server's address in the app, so it takes everything
// it's sent for an attacker's. Only requests like the app's pass, with only
// the fields the app sends, so the key can't be used for anything else; and
// they stop once they've cost what AI_DOLLARS_A_MONTH, AI_DOLLARS_A_DAY and
// AI_DOLLARS_A_DAY_EACH allow, unless one is `none` (see limits.js).
//
// The study tools need a plan, unless the variable PLANS is `off` (see
// plans.js). The app asks about plans under /v1/plans.
//
// It keeps reports of what the AI wrote, sent to /v1/reports (see
// ai_reports.js), and holds study with friends, under /v1/friends (see friends.js).
//
// Cloudflare takes nothing from this file but what answers requests, so
// what tests need too is in the others.

import { takeReport } from './ai_reports.js';
import { askSpending, dollars, mostBytes, mostLetters, none } from './limits.js';
import { answerAboutPlans, holdPlan, placesOf, plansAreOn, settlePlan } from './plan_requests.js';
import { networkOf, problem, readText } from './requests.js';

export { FriendsHub } from './friends.js';
export { AiSpending } from './limits.js';

const openAi = 'https://api.openai.com/v1/chat/completions';

// gpt-4o-mini is for copies of the app from before gpt-6-luna, until OpenAI
// turns it off on 2027-01-14.
const defaultModels = 'gpt-6-luna, gpt-4o-mini';

/**
 * What a million tokens cost in US dollars: `read`, read `again` soon after,
 * which OpenAI remembers, and `written` (thinking counts as writing); and
 * the most of them one answer may have. A model not here counts as a dear
 * one.
 */
const prices = {
  'gpt-6-luna': { read: 0.125, again: 0.01, written: 0.5, longest: 24000 },
  'gpt-4o-mini': { read: 0.15, again: 0.075, written: 0.6, longest: 16000 },
};
const unknownPrice = { read: 5, again: 5, written: 30, longest: 16000 };

// How long a reasoning model may think before it answers. More costs more,
// and notes don't need it.
const efforts = ['none', 'low', 'medium'];

const mostMessages = 4;
const mostSchemaLetters = 20000;

/**
 * What OpenAI says when the account has no credit left, or it or the key
 * reached the hard limit set there. The app knows the first.
 */
const outOfCredit = [
  'insufficient_quota',
  'credit_balance_exhausted',
  'organization_spend_limit_exceeded',
  'project_spend_limit_exceeded',
  'api_key_spend_limit_exceeded',
];

/** What else OpenAI says is wrong that the app does something with. */
const knownCodes = [
  'context_length_exceeded',
  'model_not_found',
  'rate_limit_exceeded',
];

export default {
  async fetch(request, env, ctx) {
    // Browsers say which website a request is from. The app is none, and a
    // website could have each of its visitors ask for something.
    if (request.headers.has('Origin')) {
      return problem(403, 'no_websites', 'Not for websites.');
    }
    const url = new URL(request.url);
    if (url.pathname === '/v1/friends' || url.pathname.startsWith('/v1/friends/')) {
      return friends(request, env);
    }
    if (url.pathname === '/v1/plans' || url.pathname.startsWith('/v1/plans/')) {
      return answerAboutPlans(request, env);
    }
    if (url.pathname === '/v1/reports') return takeReport(request, env);
    if (url.pathname !== '/v1/chat/completions') {
      return problem(404, 'not_found', 'Nothing here.');
    }
    if (request.method !== 'POST') {
      return problem(405, 'method_not_allowed', 'Only POST.');
    }
    const answer = study(request, env);
    // So what it cost is counted, though the app may be gone by then.
    ctx?.waitUntil(answer.catch(() => {}));
    return answer;
  },
};

/** Answers a study tool's [request] with OpenAI's answer to it. */
async function study(request, env) {
  if (!env.OPENAI_API_KEY) {
    return problem(500, 'no_server_key', 'The server has no OpenAI key.');
  }
  if (!env.SPENDING) {
    return problem(500, 'no_limits', "The server can't count what it spends.");
  }
  if (!/^application\/json\b/i.test(request.headers.get('Content-Type') ?? '')) {
    return problem(415, 'bad_request', 'The request is not JSON.');
  }
  const text = await readText(request, mostBytes);
  if (text === null) return tooLong();
  let body;
  try {
    body = JSON.parse(text);
  } catch {
    return problem(400, 'bad_request', 'The request is not JSON.');
  }
  const { question, letters, wrong } = questionFrom(body, env);
  if (wrong) return wrong;

  const price = prices[question.model] ?? unknownPrice;
  // A token is some 4 letters of English, and 1 of Chinese. What the answer
  // took is counted afterwards.
  const aside = Math.ceil((letters / 3) * price.read + price.longest * price.written);
  // Most answers are much shorter than they may be.
  const likely = Math.ceil((letters / 4) * price.read + (price.longest / 4) * price.written);
  const { held, isPaid, wrong: refused } = plansAreOn(env)
    ? await holdPlan(request, env, { most: aside, likely })
    : {};
  if (refused) return refused;

  // Who pays for a plan has that plan's limit instead of these.
  const { counts, reached } = isPaid
    ? {}
    : await askSpending(env, '/reserve', {
        ...(await placesOf(request)),
        micros: aside,
        limits: {
          month: micros(env, 'AI_DOLLARS_A_MONTH'),
          day: micros(env, 'AI_DOLLARS_A_DAY'),
          each: micros(env, 'AI_DOLLARS_A_DAY_EACH'),
        },
      });
  if (reached) {
    if (held) await settlePlan(env, held, 0);
    return reached === 'month'
      ? problem(429, 'monthly_limit', "The study tools reached this month's limit.")
      : problem(429, 'daily_limit', "The study tools reached today's limit.");
  }

  let answer;
  let answered;
  try {
    answer = await fetch(openAi, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.OPENAI_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ ...question, max_completion_tokens: price.longest }),
    });
    answered = await answer.text();
  } catch {
    // It may have cost something, so the limits keep what was set aside.
    // That isn't for whoever asked to pay.
    if (held) await settlePlan(env, held, 0);
    return problem(502, 'openai_error', "OpenAI couldn't be reached.");
  }
  let json = null;
  try {
    json = JSON.parse(answered);
  } catch {
    // Its own error page, most likely.
  }
  // OpenAI charges nothing for errors.
  const cost = answer.ok ? costOf(json?.usage, price) : 0;
  let yours = null;
  try {
    if (counts) await askSpending(env, '/settle', { counts, micros: (cost ?? aside) - aside });
    if (held) yours = await settlePlan(env, held, cost ?? likely);
  } catch {
    // It's made and paid for, so whoever asked gets it all the same. What was
    // set aside for it stays counted.
  }

  if (!answer.ok) {
    // Not in OpenAI's words, which can name the account or part of its key.
    const code = json?.error?.code;
    if (outOfCredit.includes(code)) {
      return problem(429, 'insufficient_quota', 'The OpenAI account has no credit left for this.');
    }
    return problem(
      answer.status,
      knownCodes.includes(code) ? code : 'openai_error',
      "OpenAI couldn't answer.",
    );
  }
  return new Response(answered, {
    headers: {
      'Content-Type': 'application/json',
      // What's left of the plan, so the app needn't ask.
      ...(yours ? { 'X-Plan': JSON.stringify(yours) } : {}),
    },
  });
}

/**
 * The question in [body] with only what the app sends, and how many
 * `letters` it has; or the answer to what's `wrong` with it.
 */
function questionFrom(body, env) {
  const {
    model,
    messages,
    response_format: shape,
    reasoning_effort: effort,
  } = body ?? {};
  const refuse = (why) => ({ wrong: problem(400, 'bad_request', why) });
  const models = (env.MODELS || defaultModels)
    .split(',')
    .map((name) => name.trim())
    .filter(Boolean);
  if (!models.includes(model)) {
    return { wrong: problem(404, 'model_not_found', "The server doesn't allow that model.") };
  }
  if (!Array.isArray(messages) || messages.length === 0) return refuse('No messages.');
  if (messages.length > mostMessages) return refuse('Too many messages.');
  let letters = 0;
  for (const message of messages) {
    // No pictures or sound, which cost more, and nothing said for the AI.
    if (!['system', 'user'].includes(message?.role) || typeof message.content !== 'string') {
      return refuse("The server doesn't allow those messages.");
    }
    letters += message.content.length;
  }
  if (letters > mostLetters) return { wrong: tooLong() };
  if (shape?.type !== 'json_schema') return refuse('No shape for the answer.');
  const schema = JSON.stringify(shape.json_schema ?? {});
  if (schema.length > mostSchemaLetters) return refuse('Too much shape for the answer.');
  if (effort != null && !efforts.includes(effort)) {
    return refuse("The server doesn't allow that effort.");
  }
  return {
    letters: letters + schema.length,
    question: {
      model,
      messages: messages.map(({ role, content }) => ({ role, content })),
      response_format: { type: 'json_schema', json_schema: shape.json_schema },
      ...(effort != null ? { reasoning_effort: effort } : {}),
    },
  };
}

function tooLong() {
  return problem(413, 'too_long', 'The request is too long.');
}

/** What [usage] cost, in millionths of a dollar; null if it doesn't say. */
function costOf(usage, price) {
  const { prompt_tokens: read, completion_tokens: written } = usage ?? {};
  if (!Number.isFinite(read) || !Number.isFinite(written)) return null;
  const remembered = usage.prompt_tokens_details?.cached_tokens;
  const again = Number.isFinite(remembered) ? Math.min(Math.max(remembered, 0), read) : 0;
  return Math.ceil((read - again) * price.read + again * price.again + written * price.written);
}

/** The limit called [name], in millionths of a dollar, or [none]. */
function micros(env, name) {
  const amount = env[name] ?? dollars[name];
  if (String(amount).trim().toLowerCase() === none) return none;
  return Math.round(Number(amount) * 1e6);
}

/** The most a request about friends brings: a name, or study times. */
const mostFriendsBytes = 4096;

/** Passes [request] to the one FriendsHub, with the network it came from. */
async function friends(request, env) {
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
  let forwarded = request;
  if (request.method === 'POST') {
    // Read here, so what's too long never reaches everyone's friends.
    const body = await readText(request, mostFriendsBytes);
    if (body === null) return tooLong();
    forwarded = new Request(request.url, {
      method: 'POST',
      headers: { Authorization: request.headers.get('Authorization') ?? '' },
      body,
    });
  } else if (request.method !== 'GET') {
    return problem(405, 'method_not_allowed', 'Only GET and POST.');
  }
  forwarded = new Request(forwarded);
  forwarded.headers.set(
    'X-Friends-Address',
    networkOf(request.headers.get('CF-Connecting-IP') ?? 'unknown'),
  );
  return env.FRIENDS.get(env.FRIENDS.idFromName('all')).fetch(forwarded);
}
