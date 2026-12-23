// Keeps count of what the study tools cost, so nobody can run up the bill:
// the server's address is in the app, for anyone to find. Counts are in
// millionths of a US dollar, kept in a Durable Object with SQLite storage,
// on Cloudflare's free plan.
//
// Each request first sets aside the most it can cost, and then pays what it
// did, so many at once can't slip through together.

/**
 * The most the study tools may cost, in US dollars: everyone together in a
 * month and in a day, and one home or phone in a day. A variable of the
 * same name on Cloudflare goes before these; 0 turns the study tools off.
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
   * `each` day for one network. Returns `{period}` to settle it with, or
   * `{reached}` with the limit there's no room under.
   */
  reserve({ network, micros, limits }) {
    const at = new Date(this.now()).toISOString();
    const period = { day: at.slice(0, 10), month: at.slice(0, 7) };
    const counts = [
      ['month', everyone, period.month, limits.month],
      ['day', everyone, period.day, limits.day],
      ['each', network, period.day, limits.each],
    ];
    for (const [name, who, when, most] of counts) {
      // As not a number is never more, so this can't be left open by mistake.
      if (!(this.spent(who, when) + micros <= most)) return { reached: name };
    }
    // Only this day's and month's counts are needed.
    this.exec('DELETE FROM spent WHERE period NOT IN (?, ?)', period.day, period.month);
    for (const [, who, when] of counts) this.add(who, when, micros);
    return { period };
  }

  /** Changes what [network]'s request in [period] cost by [micros]. */
  settle({ network, micros, period }) {
    this.add(everyone, period.month, micros);
    this.add(everyone, period.day, micros);
    this.add(network, period.day, micros);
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

/** The Durable Object that counts for all of the server. */
export class AiSpending {
  constructor(ctx) {
    const sql = ctx.storage.sql;
    this.store = new SpendingStore((query, ...params) => sql.exec(query, ...params).toArray());
  }

  /** Only the server itself can reach this. */
  async fetch(request) {
    const { pathname } = new URL(request.url);
    const body = await request.json();
    if (pathname === '/reserve') return Response.json(this.store.reserve(body));
    this.store.settle(body);
    return Response.json({});
  }
}
