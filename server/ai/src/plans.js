// The plans people pay for to use the study tools. Only who has one may use
// them, unless the variable PLANS is `off`: then everyone may, within the
// limits in limits.js. There can be a free try before them, but there's none
// unless the variable FREE_PDFS says how much.
//
// Nobody signs in. Who buys a plan gets a pass for it: a long random word
// the app keeps and brings along. Their other phones get one too, for
// showing the same purchase. Only a pass's fingerprint is kept here, so
// nobody who sees the storage can use one.
//
// What's used is counted by what OpenAI charges, and told in PDFs, which
// people can picture. A request first holds the most it can cost, and then
// pays what it did, like the limits. All of it is kept beside their counts,
// in the same Durable Object.

/**
 * What one PDF counts as, in millionths of a dollar: some 50 pages, with a
 * summary, 50 flashcards and a quiz of 50 questions, each made on another
 * day. Made in one go they cost less, as OpenAI remembers the notes for a
 * while, so most people get more PDFs than their plan says.
 */
export const pdf = 13000;

/** How many PDFs each plan has in a month. */
export const planPdfs = { basic: 15, plus: 50 };

/** How many more a refill has, for a plan that's used up. */
export const refillPdfs = 35;

/** The most FREE_PDFS can give, so a slip there can't cost much. */
const mostTrialPdfs = 20;

/**
 * How many PDFs each phone may try the study tools with, once and for free:
 * what the variable FREE_PDFS says, and none if that's nothing sensible.
 */
export function trialPdfsOf(env) {
  const text = String(env?.FREE_PDFS ?? '').trim();
  const pdfs = /^\d{1,3}$/.test(text) ? Number(text) : 0;
  return pdfs <= mostTrialPdfs ? pdfs : 0;
}

/** What a plan is paid for at a time, in months. */
export const everyMonths = { month: 1, year: 12 };

const minute = 60 * 1000;
const hour = 60 * minute;
const day = 24 * hour;

/** How long the shop's word on a plan holds, and on one that ended. */
const asksAgainAfter = day;
const asksEndedAgainAfter = 10 * minute;

/** How long after its end a paid plan goes on if its shop can't be asked. */
const mercy = 2 * day;

/** How long an answer can take. After that it's lost. */
const longestAnswer = 10 * minute;

/** How many phones and tablets can use one plan. */
export const mostPasses = 10;

/**
 * How many free tries can start on one network in a day, and how many times
 * somebody there can show a purchase that isn't one.
 */
export const mostTrialsADay = 20;
export const mostRefusedADay = 100;

/** How many homes or phones all of one range of networks counts as. */
const homesInRange = 5;

/** How long a plan is remembered after it ended, and a refill. */
const rememberedFor = 180 * day;
const refillRememberedFor = 2 * 365 * day;

const schema = [
  `CREATE TABLE IF NOT EXISTS plans (
    id TEXT PRIMARY KEY,
    plan TEXT NOT NULL,
    every TEXT,
    shop TEXT,
    proof TEXT,
    purchase TEXT UNIQUE,
    paid_until INTEGER,
    good_until INTEGER,
    renews INTEGER NOT NULL DEFAULT 0,
    next_plan TEXT,
    next_every TEXT,
    unpaid INTEGER NOT NULL DEFAULT 0,
    ask_at INTEGER,
    month_from INTEGER,
    used INTEGER NOT NULL DEFAULT 0,
    refill INTEGER NOT NULL DEFAULT 0,
    refill_until INTEGER
  )`,
  `CREATE TABLE IF NOT EXISTS passes (
    pass TEXT PRIMARY KEY,
    plan TEXT NOT NULL,
    made_at INTEGER NOT NULL
  )`,
  // So a refill counts once, and a phone has one free try.
  'CREATE TABLE IF NOT EXISTS refills (purchase TEXT PRIMARY KEY, at INTEGER NOT NULL)',
  'CREATE TABLE IF NOT EXISTS trials (device TEXT PRIMARY KEY, plan TEXT NOT NULL)',
  // What answers still being made hold: the most they can cost, and what
  // they count as if they get lost.
  `CREATE TABLE IF NOT EXISTS held (
    id TEXT PRIMARY KEY,
    plan TEXT NOT NULL,
    most INTEGER NOT NULL,
    likely INTEGER NOT NULL,
    at INTEGER NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS tries (
    who TEXT NOT NULL,
    what TEXT NOT NULL,
    day TEXT NOT NULL,
    times INTEGER NOT NULL,
    PRIMARY KEY (who, what)
  )`,
];

/**
 * The time [months] after [at], or before it if that's less than 0: on the
 * same day of the month, or its last day if it has no such day.
 */
export function addMonths(at, months) {
  const to = new Date(at);
  const dayOfMonth = to.getUTCDate();
  to.setUTCDate(1);
  to.setUTCMonth(to.getUTCMonth() + months);
  const days = new Date(Date.UTC(to.getUTCFullYear(), to.getUTCMonth() + 1, 0)).getUTCDate();
  to.setUTCDate(Math.min(dayOfMonth, days));
  return to.getTime();
}

/**
 * Who has which plan and how much of it is left, on any SQLite that runs
 * `exec(sql, ...params)` and returns the rows as objects.
 */
export class PlanStore {
  constructor(
    exec,
    { now = () => Date.now(), newId = () => crypto.randomUUID(), trialPdfs = 0 } = {},
  ) {
    this.exec = exec;
    this.trialPdfs = trialPdfs;
    this.now = now;
    this.newId = newId;
    for (const table of schema) exec(table);
  }

  /**
   * Holds [most], what a request can cost, for the plan of [pass]. Returns
   * `{held}` to settle it with, and `isPaid` for a plan somebody pays for;
   * or `{refused}` with why; or `{ask}`, the purchase whose shop has to say
   * first whether it still counts. [likely] is what it counts as if its
   * answer gets lost, such as when the phone goes offline: OpenAI charges
   * for it all the same.
   *
   * One goes through as long as anything is left. What it takes beyond that
   * is on the house, as nobody can tell before how long an answer gets.
   */
  reserve({ pass, most, likely }) {
    let plan = this.planOf(pass);
    if (!plan) return { refused: 'needs_plan' };
    if (this.hasToAsk(plan)) return { ask: this.purchaseOf(plan) };
    this.countLost(plan);
    plan = this.find('id', plan.id);
    const refuse = (why) => ({ refused: why, yours: this.toShow(plan) });
    if (!this.isGood(plan)) return refuse('plan_ended');
    if (this.isUsedUp(plan)) return refuse(plan.plan === 'trial' ? 'trial_used' : 'used_up');
    if (this.leftOf(plan) <= this.heldBy(plan)) return refuse('one_at_a_time');
    const id = this.newId();
    this.exec(
      'INSERT INTO held (id, plan, most, likely, at) VALUES (?, ?, ?, ?, ?)',
      id,
      plan.id,
      most,
      likely,
      this.now(),
    );
    return { held: { id, plan: plan.id }, isPaid: plan.plan !== 'trial' };
  }

  /** Counts [micros] for what was [held]. Returns what's left as `{yours}`. */
  settle({ held, micros }) {
    const plan = this.find('id', held.plan);
    const [holding] = this.exec('SELECT id FROM held WHERE id = ?', held.id);
    // Not twice, and not after it counted as lost.
    if (plan && holding) {
      this.exec('DELETE FROM held WHERE id = ?', held.id);
      this.use(plan, micros);
    }
    return { yours: plan && this.toShow(this.find('id', plan.id)) };
  }

  /** Takes [micros] of [plan]: of its refill first, as that ends first. */
  use(plan, micros) {
    if (!(micros > 0)) return;
    const ofRefill = Math.min(plan.refill, micros);
    this.exec(
      'UPDATE plans SET month_from = ?, used = ?, refill = ? WHERE id = ?',
      plan.month_from,
      plan.used + micros - ofRefill,
      plan.refill - ofRefill,
      plan.id,
    );
  }

  /** Counts the answers for [plan] that never came. */
  countLost({ id: plan }) {
    const lost = this.exec(
      'SELECT id, likely FROM held WHERE plan = ? AND at <= ?',
      plan,
      this.now() - longestAnswer,
    );
    for (const { id, likely } of lost) this.settle({ held: { id, plan }, micros: likely });
  }

  /**
   * What the app shows of the plan of [pass] as `{yours}`, null if it has
   * none; or `{ask}`, as [reserve] does.
   */
  yours({ pass }) {
    const plan = this.planOf(pass);
    if (!plan) return { yours: null };
    if (this.hasToAsk(plan)) return { ask: this.purchaseOf(plan) };
    return { yours: this.toShow(plan) };
  }

  /**
   * Gives [device], a phone's fingerprint, the free try, or the one it had
   * before: each phone gets it once, also when the app is installed again.
   * [newPass] is one more pass for it. [network] is where it asks from, in
   * the wider [range].
   */
  startTrial({ device, newPass, network, range }) {
    if (!this.trialPdfs) return { refused: 'needs_plan' };
    const [known] = this.exec('SELECT plan FROM trials WHERE device = ?', device);
    let id = known?.plan;
    if (!id) {
      if (!this.may('trial', mostTrialsADay, network, range)) return { refused: 'too_often' };
      this.countTry('trial', network, range);
      id = this.newId();
      this.exec("INSERT INTO plans (id, plan) VALUES (?, 'trial')", id);
      this.exec('INSERT INTO trials (device, plan) VALUES (?, ?)', device, id);
    }
    this.addPass(id, newPass);
    return { yours: this.toShow(this.find('id', id)) };
  }

  /** Whether anyone on [network] may still show a purchase today. */
  mayClaim({ network, range }) {
    return { may: this.may('claim', mostRefusedADay, network, range) };
  }

  /** Counts a purchase shown from [network] that wasn't one. */
  claimRefused({ network, range }) {
    this.countTry('claim', network, range);
    return {};
  }

  /**
   * Gives what was [bought], in its shop's words (see shops.js), to who
   * shows it. [purchase] is the fingerprint of its [proof] in that [shop],
   * [follows] that of the purchase it took the place of, if any, and [pass]
   * that of the app's pass, if it has one. For a plan the app gets [newPass],
   * unless [pass] is for the same: `isNew` says which.
   */
  claim({ shop, proof, purchase, follows, bought, pass, newPass }) {
    return bought.refill
      ? this.addRefill({ purchase, bought, pass })
      : this.addPlan({ shop, proof, purchase, follows, bought, pass, newPass });
  }

  addPlan({ shop, proof, purchase, follows, bought, pass, newPass }) {
    this.forgetOld();
    let id = (this.find('purchase', purchase) ?? (follows && this.find('purchase', follows)))?.id;
    if (!id) {
      if (bought.until <= this.now()) return { refused: 'plan_ended' };
      id = this.newId();
      this.exec('INSERT INTO plans (id, plan) VALUES (?, ?)', id, bought.plan);
    }
    this.exec(
      'UPDATE plans SET shop = ?, proof = ?, purchase = ? WHERE id = ?',
      shop,
      proof,
      purchase,
      id,
    );
    this.keep(id, bought);
    const isNew = this.planOf(pass)?.id !== id;
    if (isNew) this.addPass(id, newPass);
    return { yours: this.toShow(this.find('id', id)), isNew };
  }

  addRefill({ purchase, bought, pass }) {
    const plan = this.planOf(pass);
    const [known] = this.exec('SELECT at FROM refills WHERE purchase = ?', purchase);
    // Shown again, such as when the first answer got lost.
    if (known) return { yours: plan && this.toShow(plan), isNew: false };
    if (bought.isCounted) return { refused: 'not_bought' };
    // Without a plan it isn't taken, and the shop gives the money back.
    if (!plan || !this.refillEnds(plan)) return { refused: 'no_plan' };
    this.exec('INSERT INTO refills (purchase, at) VALUES (?, ?)', purchase, this.now());
    this.exec(
      'UPDATE plans SET month_from = ?, used = ?, refill = ?, refill_until = ? WHERE id = ?',
      plan.month_from,
      plan.used,
      plan.refill + refillPdfs * pdf,
      Math.max(plan.refill > 0 ? plan.refill_until : 0, this.refillEnds(plan)),
      plan.id,
    );
    return { yours: this.toShow(this.find('id', plan.id)), isNew: false };
  }

  /**
   * Keeps what the shop said about the plan called [id]: what's [bought], or
   * null if that doesn't count any more. Without either it couldn't be
   * asked, and who paid doesn't have to wait for that.
   */
  told({ id, bought }) {
    const plan = this.find('id', id);
    if (!plan) return {};
    const now = this.now();
    if (bought) {
      this.keep(id, bought);
    } else if (bought === null) {
      this.exec(
        `UPDATE plans SET good_until = ?, renews = 0, next_plan = NULL, next_every = NULL,
           ask_at = ? WHERE id = ?`,
        Math.min(plan.good_until, now),
        now + asksEndedAgainAfter,
        id,
      );
    } else {
      this.exec(
        'UPDATE plans SET good_until = ?, ask_at = ? WHERE id = ?',
        now < plan.paid_until + mercy ? Math.max(plan.good_until, now + hour) : plan.good_until,
        now + asksEndedAgainAfter,
        id,
      );
    }
    return {};
  }

  /** Keeps what's [bought] for the plan called [id]. */
  keep(id, { plan, every, until, renews, unpaid, next }) {
    const now = this.now();
    // While a payment is late the plan goes on for a few days, but no new
    // month of it starts.
    const paidUntil = (unpaid && this.find('id', id).paid_until) || until;
    this.exec(
      `UPDATE plans SET plan = ?, every = ?, paid_until = ?, good_until = ?, renews = ?,
         next_plan = ?, next_every = ?, unpaid = ?, ask_at = ? WHERE id = ?`,
      plan,
      every,
      paidUntil,
      until,
      renews ? 1 : 0,
      next?.plan ?? null,
      next?.every ?? null,
      unpaid ? 1 : 0,
      until > now ? Math.min(until, now + (unpaid ? hour : asksAgainAfter)) : now + asksEndedAgainAfter,
      id,
    );
  }

  /** The plan [pass] is for, as it is now; null if it's for none. */
  planOf(pass) {
    if (!pass) return null;
    const [row] = this.exec('SELECT plan FROM passes WHERE pass = ?', pass);
    const plan = row ? this.find('id', row.plan) : null;
    // A free try is over for good once there are none.
    return plan?.plan === 'trial' && !this.trialPdfs ? null : plan;
  }

  /**
   * The plan whose [column] is [value], as it is now: what was used counts
   * for the month it was used in, and a refill until it ends. Null if there
   * is none.
   */
  find(column, value) {
    const [plan] = this.exec(`SELECT * FROM plans WHERE ${column} = ?`, value);
    if (!plan) return null;
    const { from, until } = this.monthOf(plan);
    if (plan.month_from !== from) plan.used = 0;
    plan.month_from = from;
    plan.month_until = until;
    if (!(plan.refill_until > this.now())) plan.refill = 0;
    return plan;
  }

  /**
   * The month of a plan it is now, counted back from when it's paid until:
   * the last one, once that's over. A free try has no months.
   */
  monthOf({ every, paid_until: paidUntil }) {
    if (!every) return { from: null, until: null };
    let back = 1;
    while (back < 1200 && addMonths(paidUntil, -back) > this.now()) back++;
    return { from: addMonths(paidUntil, -back), until: addMonths(paidUntil, 1 - back) };
  }

  /**
   * When a refill bought now for [plan] would end: with the month, or for
   * a yearly plan in a month, but never after the plan. Null if it can't
   * have one.
   */
  refillEnds(plan) {
    if (plan.plan === 'trial' || !this.isGood(plan)) return null;
    const until =
      plan.every === 'year'
        ? Math.min(addMonths(this.now(), 1), plan.paid_until)
        : plan.month_until;
    return until > this.now() ? until : null;
  }

  isGood(plan) {
    return plan.plan === 'trial' || plan.good_until > this.now();
  }

  pdfsOf({ plan }) {
    return plan === 'trial' ? this.trialPdfs : planPdfs[plan] ?? 0;
  }

  /** What's left of [plan], in millionths of a dollar. */
  leftOf(plan) {
    return Math.max(0, this.pdfsOf(plan) * pdf - plan.used) + plan.refill;
  }

  /** Whether less is left than [toShow] shows. */
  isUsedUp(plan) {
    return this.leftOf(plan) < pdf / 100;
  }

  heldBy({ id }) {
    const [row] = this.exec('SELECT SUM(most) AS most FROM held WHERE plan = ?', id);
    return row?.most ?? 0;
  }

  hasToAsk(plan) {
    return plan.plan !== 'trial' && plan.ask_at <= this.now();
  }

  purchaseOf({ id, shop, proof }) {
    return { id, shop, proof };
  }

  /** What the app shows of [plan], with times in ISO and hundredths of PDFs. */
  toShow(plan) {
    const time = (at) => (at == null ? null : new Date(at).toISOString());
    const pdfs = (micros) => Math.floor((Math.max(0, micros) / pdf) * 100) / 100;
    const isGood = this.isGood(plan);
    const all = this.pdfsOf(plan);
    // After the last month of a plan that doesn't go on, none starts again.
    const goesOn = plan.renews === 1 || plan.month_until < plan.paid_until;
    return {
      plan: plan.plan,
      every: plan.every,
      pdfs: all,
      left: pdfs(all * pdf - plan.used),
      usedUp: this.isUsedUp(plan),
      again: isGood && goesOn && !plan.unpaid ? time(plan.month_until) : null,
      until: time(plan.good_until),
      renews: plan.renews === 1,
      next: plan.next_plan ? { plan: plan.next_plan, every: plan.next_every } : null,
      unpaid: plan.unpaid === 1,
      ended: !isGood,
      refill: plan.refill > 0 ? { left: pdfs(plan.refill), until: time(plan.refill_until) } : null,
      refillUntil: time(this.refillEnds(plan)),
    };
  }

  /** Has [pass] be for [plan], instead of the oldest if it has too many. */
  addPass(plan, pass) {
    this.exec(
      'INSERT OR REPLACE INTO passes (pass, plan, made_at) VALUES (?, ?, ?)',
      pass,
      plan,
      this.now(),
    );
    this.exec(
      `DELETE FROM passes WHERE plan = ? AND pass NOT IN (
         SELECT pass FROM passes WHERE plan = ? ORDER BY made_at DESC, rowid DESC LIMIT ?
       )`,
      plan,
      plan,
      mostPasses,
    );
  }

  /** Whether [what] was done less than [most] times today from [network]. */
  may(what, most, network, range) {
    const today = this.today();
    const times = (who) => {
      const [row] = this.exec(
        'SELECT times FROM tries WHERE who = ? AND what = ? AND day = ?',
        who,
        what,
        today,
      );
      return row?.times ?? 0;
    };
    return times(network) < most && (range === network || times(range) < most * homesInRange);
  }

  /** Counts that [what] was done from [network], in the wider [range]. */
  countTry(what, network, range) {
    const today = this.today();
    // Only today's are needed.
    this.exec('DELETE FROM tries WHERE day <> ?', today);
    for (const who of new Set([network, range])) {
      this.exec(
        `INSERT INTO tries (who, what, day, times) VALUES (?, ?, ?, 1)
         ON CONFLICT (who, what) DO UPDATE SET times = times + 1`,
        who,
        what,
        today,
      );
    }
  }

  today() {
    return new Date(this.now()).toISOString().slice(0, 10);
  }

  /** Forgets plans that ended long ago, with all that's kept for them. */
  forgetOld() {
    this.exec('DELETE FROM plans WHERE good_until < ?', this.now() - rememberedFor);
    this.exec('DELETE FROM passes WHERE plan NOT IN (SELECT id FROM plans)');
    this.exec('DELETE FROM held WHERE plan NOT IN (SELECT id FROM plans)');
    this.exec('DELETE FROM refills WHERE at < ?', this.now() - refillRememberedFor);
  }
}
