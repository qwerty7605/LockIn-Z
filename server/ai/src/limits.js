// Keeps count of what the study tools cost, so nobody can run up the bill:
// the server's address is in the app, for anyone to find. Counts are in
// millionths of a US dollar, kept in a Durable Object with SQLite storage,
// on Cloudflare's free plan.
//
// Each request first sets aside the most it can cost, and then pays what it
// did, so many at once can't slip through together.

import { ReportStore } from './ai_reports.js';
import { PlanStore, trialPdfsOf } from './plans.js';

/** Instead of an amount, for a limit that isn't there. */
export const none = 'none';

/**
 * The most the study tools may cost, in US dollars: everyone together in a
 * month and in a day, and one home or phone in a day. A variable of the
 * same name on Cloudflare goes before these: another amount, 0 to turn the
 * study tools off, or [none].
 */
export const dollars = {
  AI_DOLLARS_A_MONTH: 5,
  AI_DOLLARS_A_DAY: 0.5,
  AI_DOLLARS_A_DAY_EACH: 0.2,
};

/** The most a request may have: the app sends 300,000 letters of notes. */
export const mostLetters = 400000;
export const mostBytes = 1600000;

const schema = `CREATE TABLE IF NOT EXISTS spent (
  who TEXT NOT NULL,
  period TEXT NOT NULL,
  micros INTEGER NOT NULL,
  PRIMARY KEY (who, period)
)`;

/** Whose count is everybody's together. */
const everyone = 'everyone';

/** How many homes or phones all of one range of networks counts as. */
const homesInRange = 5;

/**
 * What was spent, on any SQLite that runs `exec(sql, ...params)` and returns
 * the rows as objects.
 */
export class SpendingStore {
  constructor(exec, { now = () => Date.now() } = {}) {
    this.exec = exec;
    this.now = now;
    exec(schema);
  }

  /**
   * Sets [micros] aside for a request from [network], if [limits] leave room
   * for it: the most `month` and `day` may cost for everyone together, and
   * `each` day for one network. [range] is the wider one it's in, if any:
   * some have thousands of networks that start the same. Returns `{counts}`
   * to settle it with, or `{reached}` with the limit there's no room under.
   */
  reserve({ network, range, micros, limits }) {
    const at = new Date(this.now()).toISOString();
    const [day, month] = [at.slice(0, 10), at.slice(0, 7)];
    const checks = [
      ['month', everyone, month, limits.month],
      ['day', everyone, day, limits.day],
      ['each', network, day, limits.each],
    ];
    if (range && range !== network) {
      const most = limits.each === none ? none : limits.each * homesInRange;
      checks.push(['each', range, day, most]);
    }
    for (const [name, who, period, most] of checks) {
      if (most === none) continue;
      // As not a number is never more, so this can't be left open by mistake.
      if (!(this.spent(who, period) + micros <= most)) return { reached: name };
    }
    // Only this day's and month's counts are needed.
    this.exec('DELETE FROM spent WHERE period NOT IN (?, ?)', day, month);
    const counts = checks.map(([, who, period]) => ({ who, period }));
    this.settle({ counts, micros });
    return { counts };
  }

  /** Changes what's in [counts] by [micros]. */
  settle({ counts, micros }) {
    for (const { who, period } of counts) this.add(who, period, micros);
  }

  spent(who, period) {
    const [row] = this.exec('SELECT micros FROM spent WHERE who = ? AND period = ?', who, period);
    return row?.micros ?? 0;
  }

  add(who, period, micros) {
    this.exec(
      `INSERT INTO spent (who, period, micros) VALUES (?, ?, ?)
       ON CONFLICT (who, period) DO UPDATE SET micros = MAX(0, micros + excluded.micros)`,
      who,
      period,
      micros,
    );
  }
}

/** What the server can ask about plans (see PlanStore). */
const aboutPlans = [
  'reserve',
  'settle',
  'yours',
  'startTrial',
  'mayClaim',
  'claimRefused',
  'claim',
  'told',
];

/** The Durable Object that counts for all of the server. */
export class AiSpending {
  constructor(ctx, env, { now } = {}) {
    this.storage = ctx.storage;
    this.trialPdfs = trialPdfsOf(env);
    const sql = ctx.storage.sql;
    this.exec = (query, ...params) => sql.exec(query, ...params).toArray();
    this.now = now;
    this.store = new SpendingStore(this.exec, { now });
  }

  /** Only the server itself can reach this. */
  async fetch(request) {
    const { pathname } = new URL(request.url);
    const body = await request.json();
    if (pathname === '/reserve') return Response.json(this.store.reserve(body));
    if (pathname === '/settle') {
      this.store.settle(body);
      return Response.json({});
    }
    if (pathname === '/report') {
      const kept = this.reports.add(body);
      await this.storage.setAlarm?.(this.reports.forgetOld());
      return Response.json(kept);
    }
    const what = pathname.replace('/plans/', '');
    if (!aboutPlans.includes(what)) return new Response(null, { status: 404 });
    // Made when it's first needed, as plans can be off.
    this.plans ??= new PlanStore(this.exec, { now: this.now, trialPdfs: this.trialPdfs });
    return Response.json(this.plans[what](body));
  }

  /** Made when it's first needed. */
  get reports() {
    return (this.reportStore ??= new ReportStore(this.exec, { now: this.now }));
  }

  /** Once a day while there are reports, so none stays too long. */
  async alarm() {
    const again = this.reports.forgetOld();
    if (again !== null) await this.storage.setAlarm(again);
  }
}

/** Has the one AiSpending do what [path] says with [body]. */
export async function askSpending(env, path, body) {
  const spending = env.SPENDING.get(env.SPENDING.idFromName('all'));
  const answer = await spending.fetch(
    new Request(`https://spending${path}`, { method: 'POST', body: JSON.stringify(body) }),
  );
  return answer.json();
}
