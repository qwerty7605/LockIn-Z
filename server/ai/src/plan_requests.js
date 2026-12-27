// What the app asks about plans, under /v1/plans, and what a study request
// needs of one. Who has what is in plans.js, and who sells it in shops.js.
//
// - `GET /v1/plans`: whether plans count here, what there is, and what the
//   app's pass has: `yours`.
// - `POST /v1/plans/try` with `{device}`: starts the free try, if
//   there is one.
// - `POST /v1/plans/claim` with `{shop, proof}`: takes what was bought.
//
// The app sends its pass as `Authorization: Bearer <pass>`, if it has one.

import { askSpending } from './limits.js';
import { planPdfs, refillPdfs, trialPdfsOf } from './plans.js';
import { networkOf, problem, readText, sha256 } from './requests.js';
import { shops } from './shops.js';

/** The longest proof of a purchase, and request about plans. */
const mostProofLetters = 16000;
const mostBytes = 20000;

/**
 * The answers to who can't have something now. The app has its own words for
 * each. These are for copies of it from before there were plans.
 */
const refusals = {
  needs_plan: [402, 'The study tools need a plan now. Update LockIn Z to get one.'],
  plan_ended: [402, 'Your plan has ended.'],
  trial_used: [402, 'Your free PDFs are used up.'],
  used_up: [402, "Your plan's PDFs for this month are used up."],
  one_at_a_time: [429, 'Another answer is still being made.'],
  too_often: [429, 'Too many tries from here today.'],
  not_bought: [402, "That purchase doesn't count."],
  no_plan: [402, 'A refill needs a plan.'],
};

function refuse(why, yours) {
  const [status, message] = refusals[why];
  return problem(status, why, message, yours ? { yours } : {});
}

/**
 * Whether only who has a plan may use the study tools. They stay shut if
 * nothing says so, or something odd, as every use costs money.
 */
export function plansAreOn(env) {
  return String(env.PLANS ?? '').trim().toLowerCase() !== 'off';
}

/** Fingerprints of the network [request] is from, and of the wider range. */
export async function placesOf(request) {
  const address = request.headers.get('CF-Connecting-IP') ?? 'unknown';
  return {
    network: await sha256(networkOf(address)),
    range: await sha256(networkOf(address, 48)),
  };
}

/** Answers a [request] under /v1/plans. */
export async function answerAboutPlans(request, env) {
  const { pathname } = new URL(request.url);
  const isPost = { '/v1/plans': false, '/v1/plans/try': true, '/v1/plans/claim': true }[pathname];
  const isOn = plansAreOn(env);
  if (isPost === undefined || (isPost && !isOn)) return problem(404, 'not_found', 'Nothing here.');
  if (request.method !== (isPost ? 'POST' : 'GET')) {
    return problem(405, 'method_not_allowed', `Only ${isPost ? 'POST' : 'GET'}.`);
  }
  if (!isOn) return Response.json({ on: false });
  if (!env.SPENDING) {
    return problem(500, 'no_limits', "The server can't count what it spends.");
  }
  if (!isPost) return overview(request, env);

  const text = await readText(request, mostBytes);
  if (text === null) return problem(413, 'too_long', 'The request is too long.');
  let body;
  try {
    body = JSON.parse(text) ?? {};
  } catch {
    return problem(400, 'bad_request', 'The request is not JSON.');
  }
  return pathname === '/v1/plans/try'
    ? startTrial(request, env, body)
    : claim(request, env, body);
}

async function overview(request, env) {
  const pass = await passOf(request);
  const { yours } = pass ? await askAfterShop(env, 'yours', { pass }) : {};
  const trialPdfs = trialPdfsOf(env);
  return Response.json({
    on: true,
    trial: trialPdfs > 0 ? { pdfs: trialPdfs } : null,
    plans: Object.entries(planPdfs).map(([plan, pdfs]) => ({ plan, pdfs })),
    refill: { pdfs: refillPdfs },
    yours: yours ?? null,
  });
}

async function startTrial(request, env, { device }) {
  if (typeof device !== 'string' || !/^[0-9a-f]{64}$/.test(device)) {
    return problem(400, 'bad_request', 'No device.');
  }
  const pass = newPass();
  const { refused, yours } = await askPlans(env, 'startTrial', {
    device,
    newPass: await sha256(pass),
    ...(await placesOf(request)),
  });
  return refused ? refuse(refused) : Response.json({ yours, pass });
}

async function claim(request, env, { shop, proof }) {
  if (
    typeof shop !== 'string' ||
    !Object.hasOwn(shops, shop) ||
    typeof proof !== 'string' ||
    proof.length === 0 ||
    proof.length > mostProofLetters
  ) {
    return problem(400, 'bad_request', 'No purchase.');
  }
  const places = await placesOf(request);
  const { may } = await askPlans(env, 'mayClaim', places);
  if (!may) return refuse('too_often');

  const bought = await askShop(env, shop, proof);
  if (bought === undefined) {
    return problem(503, 'shop_silent', "The shop can't be asked right now.");
  }
  if (bought?.wait) return Response.json({ wait: true });
  if (!bought) {
    await askPlans(env, 'claimRefused', places);
    return refuse('not_bought');
  }
  const pass = newPass();
  const given = await askPlans(env, 'claim', {
    shop,
    proof,
    purchase: await sha256(`${shop} ${proof}`),
    follows: bought.follows ? await sha256(`${shop} ${bought.follows}`) : null,
    bought,
    pass: await passOf(request),
    newPass: await sha256(pass),
  });
  if (given.refused) return refuse(given.refused);
  await tellShop(env, shop, proof, bought);
  return Response.json({ yours: given.yours, ...(given.isNew ? { pass } : {}) });
}

/**
 * Holds what a study [request] can cost for the plan it's from: [most], and
 * [likely] if its answer gets lost. Returns `{held, isPaid}`, or the answer
 * to what's `wrong`.
 */
export async function holdPlan(request, env, { most, likely }) {
  const pass = await passOf(request);
  if (!pass) return { wrong: refuse('needs_plan') };
  const { refused, yours, held, isPaid } = await askAfterShop(env, 'reserve', {
    pass,
    most,
    likely,
  });
  return refused ? { wrong: refuse(refused, yours) } : { held, isPaid };
}

/** Counts [micros] for what was [held], and returns what's left. */
export async function settlePlan(env, held, micros) {
  const { yours } = await askPlans(env, 'settle', { held, micros });
  return yours;
}

/** Has the plans' store do [what], after asking the plan's shop if it has to. */
async function askAfterShop(env, what, body) {
  const told = await askPlans(env, what, body);
  if (!told.ask) return told;
  const { id, shop, proof } = told.ask;
  const bought = await askShop(env, shop, proof);
  await askPlans(env, 'told', { id, bought: bought && !bought.plan ? null : bought });
  if (bought?.plan) await tellShop(env, shop, proof, bought);
  const again = await askPlans(env, what, body);
  // It's just been asked, so this can't be.
  return again.ask ? { refused: 'plan_ended' } : again;
}

/** What the [shop] says was bought with [proof]; undefined if it can't say. */
async function askShop(env, shop, proof) {
  if (!Object.hasOwn(shops, shop)) return undefined;
  try {
    return (await shops[shop].check(proof, env)) ?? null;
  } catch {
    return undefined;
  }
}

/** Tells the [shop] that what was [bought] counts, unless it knows. */
async function tellShop(env, shop, proof, bought) {
  if (bought.isCounted) return;
  try {
    await shops[shop].done(proof, bought, env);
  } catch {
    // The next time it's asked it's told again. The app shows it what it
    // doesn't know of too.
  }
}

function askPlans(env, what, body) {
  return askSpending(env, `/plans/${what}`, body);
}

/** A pass nobody can guess. */
function newPass() {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return [...bytes].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

/** The fingerprint of the pass [request] brings; null without one. */
async function passOf(request) {
  const [, pass] =
    /^Bearer ([0-9a-f]{64})$/.exec(request.headers.get('Authorization') ?? '') ?? [];
  return pass ? sha256(pass) : null;
}
