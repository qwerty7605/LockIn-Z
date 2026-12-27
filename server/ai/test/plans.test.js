// Run with: npm test, in server/ai
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { beforeEach, test } from 'node:test';

import {
  addMonths,
  mostPasses,
  mostTrialsADay,
  pdf,
  planPdfs,
  PlanStore,
  refillPdfs,
  trialPdfsOf,
} from '../src/plans.js';

const minute = 60 * 1000;
const hour = 60 * minute;
const day = 24 * hour;
const at = (text) => Date.parse(text);

/** How big the free try is here. Online there's none unless it's set. */
const trialPdfs = 5;

let db;
let now;
let store;

beforeEach(() => {
  db = new DatabaseSync(':memory:');
  now = at('2027-01-10T08:00:00Z');
  let ids = 0;
  store = new PlanStore((query, ...params) => db.prepare(query).all(...params), {
    now: () => now,
    newId: () => `id${++ids}`,
    trialPdfs,
  });
});

/** What the shop says of a plan bought now, unless [more] says otherwise. */
function bought(plan = 'basic', every = 'month', more = {}) {
  return {
    plan,
    every,
    until: addMonths(now, every === 'year' ? 12 : 1),
    renews: true,
    unpaid: false,
    ...more,
  };
}

function claim(what, { purchase = 'p1', pass = null, newPass = 'pass1', follows = null } = {}) {
  return store.claim({ shop: 'shop', proof: `of ${purchase}`, purchase, follows, bought: what, pass, newPass });
}

/** Has [pass] use [pdfs], one request for each half. */
function use(pdfs, pass = 'pass1') {
  for (let left = pdfs * pdf; left > 0; left -= pdf / 2) {
    const { held, ...more } = store.reserve({ pass, most: pdf, likely: pdf / 2 });
    assert.ok(held, `used ${pdfs - left / pdf} of ${pdfs}: ${JSON.stringify(more)}`);
    store.settle({ held, micros: Math.min(left, pdf / 2) });
  }
}

const refused = (pass = 'pass1') =>
  store.reserve({ pass, most: pdf, likely: pdf / 2 }).refused ?? null;

/** What the app shows, with the shop saying [says] if it's asked. */
function yours(pass = 'pass1', says) {
  let told = store.yours({ pass });
  if (told.ask) {
    store.told({ id: told.ask.id, bought: says });
    told = store.yours({ pass });
  }
  assert.ok(!told.ask, 'asks the shop twice');
  return told.yours;
}

test('counts months from day to day, and to the last day of short ones', () => {
  for (const [from, months, to] of [
    ['2027-01-10T08:00:00Z', 1, '2027-02-10T08:00:00Z'],
    ['2027-01-31T08:00:00Z', 1, '2027-02-28T08:00:00Z'],
    ['2028-01-31T08:00:00Z', 1, '2028-02-29T08:00:00Z'],
    ['2027-12-31T23:59:59Z', 2, '2028-02-29T23:59:59Z'],
    ['2028-02-29T08:00:00Z', 12, '2029-02-28T08:00:00Z'],
    ['2027-03-31T08:00:00Z', -1, '2027-02-28T08:00:00Z'],
    ['2027-01-10T08:00:00Z', -12, '2026-01-10T08:00:00Z'],
    ['2027-01-10T08:00:00Z', 0, '2027-01-10T08:00:00Z'],
  ]) {
    assert.equal(new Date(addMonths(at(from), months)).toISOString(), new Date(to).toISOString());
  }
});

test('a monthly plan has its PDFs until the month ends, and again after it', () => {
  const { yours: first, isNew } = claim(bought('basic'));

  assert.ok(isNew);
  assert.deepEqual(first, {
    plan: 'basic',
    every: 'month',
    pdfs: 15,
    left: 15,
    usedUp: false,
    again: '2027-02-10T08:00:00.000Z',
    until: '2027-02-10T08:00:00.000Z',
    renews: true,
    next: null,
    unpaid: false,
    ended: false,
    refill: null,
    refillUntil: '2027-02-10T08:00:00.000Z',
  });

  use(12.5);
  assert.equal(yours().left, 2.5);
  use(2.5);
  assert.equal(yours().left, 0);
  assert.ok(yours().usedUp);
  assert.equal(refused(), 'used_up');

  // Paid again, for the next month.
  now = at('2027-02-10T08:00:00Z');
  const next = yours('pass1', bought('basic', 'month', { until: at('2027-03-10T08:00:00Z') }));
  assert.equal(next.left, 15);
  assert.equal(next.again, '2027-03-10T08:00:00.000Z');
  use(15);
  assert.equal(refused(), 'used_up');
});

test('what is not used is not kept for the next month', () => {
  claim(bought('plus'));
  use(3);
  now = at('2027-02-10T09:00:00Z');

  assert.equal(yours('pass1', bought('plus', 'month', { until: at('2027-03-10T08:00:00Z') })).left, 50);
});

test('a yearly plan starts again each month, on the day it was bought', () => {
  now = at('2027-01-31T08:00:00Z');
  const what = bought('basic', 'year');
  claim(what);
  use(15);
  assert.equal(refused(), 'used_up');
  assert.equal(yours().again, '2027-02-28T08:00:00.000Z');
  assert.equal(yours().until, '2028-01-31T08:00:00.000Z');

  for (const [from, again] of [
    ['2027-02-28T08:00:00Z', '2027-03-31T08:00:00.000Z'],
    ['2027-03-31T08:00:00Z', '2027-04-30T08:00:00.000Z'],
    ['2027-12-31T08:00:00Z', '2028-01-31T08:00:00.000Z'],
  ]) {
    now = at(from) - minute;
    yours('pass1', what);
    now = at(from);
    assert.equal(yours('pass1', what).left, 15, from);
    assert.equal(yours().again, again);
    use(1);
    assert.equal(yours().left, 14);
  }
});

test('the last month of a plan that was cancelled has none after it', () => {
  const what = bought('plus', 'year', { renews: false });
  claim(what);
  assert.equal(yours().again, '2027-02-10T08:00:00.000Z');

  now = at('2027-12-20T08:00:00Z');
  const last = yours('pass1', what);
  assert.equal(last.again, null);
  assert.equal(last.until, '2028-01-10T08:00:00.000Z');
  assert.equal(last.left, 50);
  assert.equal(refused(), null);

  now = at('2028-01-10T08:00:00Z');
  assert.ok(yours('pass1', null).ended);
  assert.equal(refused(), 'plan_ended');
});

test('one goes through while anything is left, and the rest is on the house', () => {
  claim(bought('basic'));
  use(14.98);
  const { held } = store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 });

  const { yours: after } = store.settle({ held, micros: pdf });

  assert.equal(after.left, 0);
  assert.equal(refused(), 'used_up');
  // It isn't taken from the next month.
  now = at('2027-02-10T08:00:00Z');
  assert.equal(yours('pass1', bought()).left, 15);
});

test('many at once cannot take more than there is', () => {
  claim(bought('basic'));
  use(13);
  const answers = Array.from({ length: 20 }, () =>
    store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 }),
  );

  assert.equal(answers.filter(({ held }) => held).length, 2);
  assert.ok(answers.slice(2).every((answer) => answer.refused === 'one_at_a_time'));
  // Those took less than they might have, so there's more again.
  for (const { held } of answers.slice(0, 2)) store.settle({ held, micros: pdf / 4 });
  assert.equal(yours().left, 1.5);
  assert.equal(refused(), null);
});

test('an answer that got lost counts as much as one mostly does', () => {
  claim(bought('basic'));
  const { held } = store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 });
  now += 9 * minute;
  store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 });
  assert.equal(yours().left, 15);

  now += minute;
  store.settle({ held: store.reserve({ pass: 'pass1', most: pdf, likely: 0 }).held, micros: 0 });
  assert.equal(yours().left, 14.5);

  // Should it come after all, it isn't counted again.
  assert.equal(store.settle({ held, micros: pdf }).yours.left, 14.5);
});

test('an answer is counted once', () => {
  claim(bought('basic'));
  const { held } = store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 });

  store.settle({ held, micros: pdf });
  store.settle({ held, micros: pdf });
  store.settle({ held: { id: 'made-up', plan: held.plan }, micros: pdf });
  store.settle({ held: { id: held.id, plan: 'made-up' }, micros: pdf });

  assert.equal(yours().left, 14);
});

test('a refill is used first and ends with the month', () => {
  claim(bought('basic'));
  use(15);
  now = at('2027-01-20T08:00:00Z');
  yours('pass1', bought('basic', 'month', { until: at('2027-02-10T08:00:00Z') }));

  const { yours: after, isNew } = claim({ refill: true }, { purchase: 'r1', pass: 'pass1' });

  assert.ok(!isNew);
  assert.deepEqual(after.refill, { left: refillPdfs, until: '2027-02-10T08:00:00.000Z' });
  assert.equal(after.left, 0);
  assert.ok(!after.usedUp);
  use(5);
  assert.equal(yours().refill.left, 30);

  now = at('2027-02-10T08:00:00Z');
  const next = yours('pass1', bought('basic', 'month', { until: at('2027-03-10T08:00:00Z') }));
  assert.equal(next.refill, null);
  assert.equal(next.left, 15);
});

test('an answer can take the last of a refill and the rest of the month', () => {
  claim(bought('basic'));
  use(14);
  claim({ refill: true }, { purchase: 'r1', pass: 'pass1' });
  use(34.5);
  const { held } = store.reserve({ pass: 'pass1', most: pdf, likely: pdf / 2 });

  const { yours: after } = store.settle({ held, micros: pdf });

  assert.equal(after.refill, null);
  assert.equal(after.left, 0.5);
});

test('a refill of a yearly plan ends in a month, but not after the plan', () => {
  const what = bought('plus', 'year');
  claim(what);
  now = at('2027-03-05T08:00:00Z');
  assert.equal(yours('pass1', what).refillUntil, '2027-04-05T08:00:00.000Z');
  claim({ refill: true }, { purchase: 'r1', pass: 'pass1' });
  // The month starts again on the 10th, and the refill stays.
  now = at('2027-03-12T08:00:00Z');
  assert.equal(yours('pass1', what).refill.left, refillPdfs);
  now = at('2027-04-05T08:00:00Z');
  assert.equal(yours('pass1', what).refill, null);

  now = at('2027-12-20T08:00:00Z');
  assert.equal(yours('pass1', what).refillUntil, '2028-01-10T08:00:00.000Z');
});

test('a refill counts once, whoever shows it', () => {
  claim(bought('basic'));
  claim(bought('basic'), { purchase: 'p2', newPass: 'pass2' });
  claim({ refill: true }, { purchase: 'r1', pass: 'pass1' });

  // Again, as when the answer got lost, and for somebody else.
  assert.equal(claim({ refill: true }, { purchase: 'r1', pass: 'pass1' }).yours.refill.left, 35);
  assert.equal(claim({ refill: true }, { purchase: 'r1', pass: 'pass2' }).yours.refill, null);
  // One the shop knows as counted, though it isn't known here.
  assert.equal(
    claim({ refill: true, isCounted: true }, { purchase: 'r2', pass: 'pass1' }).refused,
    'not_bought',
  );
  assert.equal(yours().refill.left, 35);
});

test('a refill needs a plan that still goes', () => {
  store.startTrial({ device: 'd1', newPass: 'try1', network: 'n', range: 'r' });
  claim(bought('basic', 'month', { renews: false }));
  const refill = { refill: true };

  assert.equal(claim(refill, { purchase: 'r1' }).refused, 'no_plan');
  assert.equal(claim(refill, { purchase: 'r1', pass: 'made-up' }).refused, 'no_plan');
  assert.equal(claim(refill, { purchase: 'r1', pass: 'try1' }).refused, 'no_plan');
  now = at('2027-02-10T08:00:00Z');
  yours('pass1', null);
  assert.equal(yours().refillUntil, null);
  assert.equal(claim(refill, { purchase: 'r1', pass: 'pass1' }).refused, 'no_plan');
  // It still counts for a plan got afterwards.
  claim(bought('basic'), { purchase: 'p2', newPass: 'pass2' });
  assert.equal(claim(refill, { purchase: 'r1', pass: 'pass2' }).yours.refill.left, 35);
});

test('changing to another plan keeps what was used this month', () => {
  const until = at('2027-02-10T08:00:00Z');
  claim(bought('basic'));
  use(15);
  now = at('2027-01-20T08:00:00Z');

  const { yours: after, isNew } = claim(bought('plus', 'month', { until }), {
    purchase: 'p2',
    follows: 'p1',
    pass: 'pass1',
    newPass: 'pass2',
  });

  // The same pass, on all their phones.
  assert.ok(!isNew);
  assert.equal(after.plan, 'plus');
  assert.equal(after.left, planPdfs.plus - 15);
  // The old purchase isn't one any more.
  assert.equal(
    claim(bought('basic', 'month', { until: now }), { purchase: 'p1' }).refused,
    'plan_ended',
  );
  assert.equal(yours().plan, 'plus');
});

test('a smaller plan can wait until this one is over', () => {
  claim(bought('plus'));
  const end = addMonths(now, 1);
  use(40);
  now += day;
  // Until then nothing changes, whichever purchase the shop knows it by.
  const waits = bought('plus', 'month', { until: end, next: { plan: 'basic', every: 'month' } });
  const { yours: changed, isNew } = claim(waits, { purchase: 'p2', follows: 'p1', pass: 'pass1' });
  assert.equal(isNew, false);
  assert.deepEqual(changed.next, { plan: 'basic', every: 'month' });
  assert.deepEqual([changed.plan, changed.pdfs, changed.left], ['plus', 50, 10]);

  now = end;
  const then = yours('pass1', bought('basic'));
  assert.deepEqual([then.plan, then.pdfs, then.left, then.next], ['basic', 15, 15, null]);
});

test('money given back takes a change that waits along', () => {
  claim(bought('plus', 'month', { next: { plan: 'basic', every: 'month' } }));
  now += day;
  const ended = yours('pass1', null);
  assert.deepEqual([ended.ended, ended.next], [true, null]);
});

test('changing to a yearly plan starts the count again', () => {
  claim(bought('basic'));
  use(15);
  now = at('2027-01-20T08:00:00Z');

  // With what was left of the month added to the year.
  const { yours: after } = claim(bought('basic', 'year', { until: at('2028-02-07T08:00:00Z') }), {
    purchase: 'p2',
    follows: 'p1',
    pass: 'pass1',
  });

  assert.equal(after.left, 15);
  assert.equal(after.again, '2027-02-07T08:00:00.000Z');
});

test('a late payment keeps the plan going, without a new month', () => {
  claim(bought('basic'));
  use(12);
  now = at('2027-02-10T08:00:00Z');
  const late = bought('basic', 'month', { until: at('2027-02-17T08:00:00Z'), unpaid: true });

  const during = yours('pass1', late);
  assert.ok(during.unpaid);
  assert.ok(!during.ended);
  assert.equal(during.left, 3);
  assert.equal(during.again, null);
  assert.equal(during.refillUntil, null);
  assert.equal(refused(), null);

  // Then it's paid.
  now = at('2027-02-12T08:00:00Z');
  const paid = yours('pass1', bought('basic', 'month', { until: at('2027-03-10T08:00:00Z') }));
  assert.equal(paid.left, 15);
  assert.ok(!paid.unpaid);

  // Or it never is.
  now = at('2027-03-10T08:00:00Z');
  yours('pass1', { ...late, until: at('2027-03-17T08:00:00Z') });
  now = at('2027-03-17T08:00:00Z');
  assert.ok(yours('pass1', null).ended);
  assert.equal(refused(), 'plan_ended');
});

test('asks the shop once a day and when the plan ends, not each time', () => {
  claim(bought('basic'));
  const asks = () => !!store.yours({ pass: 'pass1' }).ask;
  assert.ok(!asks());
  now += day - minute;
  assert.ok(!asks());
  now += minute;
  assert.ok(asks());
  assert.deepEqual(store.reserve({ pass: 'pass1', most: 1, likely: 1 }), {
    ask: { id: 'id1', shop: 'shop', proof: 'of p1' },
  });
  store.told({ id: 'id1', bought: bought('basic', 'month', { until: now + 2 * hour }) });
  assert.ok(!asks());
  // Just when it ends, as it may be paid again.
  now += 2 * hour;
  assert.ok(asks());
  store.told({ id: 'id1', bought: null });
  assert.ok(!asks());
  now += 10 * minute;
  assert.ok(asks());
});

test('money given back ends a plan at once', () => {
  claim(bought('plus', 'year'));
  now += day;

  assert.ok(yours('pass1', null).ended);

  assert.equal(refused(), 'plan_ended');
  assert.equal(yours().left, 50);
  assert.equal(yours().again, null);
});

test('who paid need not wait for a shop that cannot be asked', () => {
  claim(bought('basic'));
  now += 5 * day;
  assert.ok(!yours('pass1', undefined).ended);
  assert.equal(refused(), null);

  // Not past its end by more than two days.
  now = at('2027-02-10T08:00:00Z') + 2 * day - hour;
  assert.ok(!yours('pass1', undefined).ended);
  assert.equal(refused(), null);
  now += hour;
  assert.ok(yours('pass1', undefined).ended);
  assert.equal(refused(), 'plan_ended');

  // It answers again.
  now += 10 * minute;
  assert.ok(!yours('pass1', bought('basic', 'month', { until: at('2027-03-10T08:00:00Z') })).ended);
});

test('the free try is once for each phone, also after installing again', () => {
  const start = (device, newPass) =>
    store.startTrial({ device, newPass, network: 'n1', range: 'r1' });
  assert.deepEqual(start('d1', 'try1').yours, {
    plan: 'trial',
    every: null,
    pdfs: trialPdfs,
    left: trialPdfs,
    usedUp: false,
    again: null,
    until: null,
    renews: false,
    next: null,
    unpaid: false,
    ended: false,
    refill: null,
    refillUntil: null,
  });
  use(trialPdfs, 'try1');
  assert.equal(refused('try1'), 'trial_used');

  now += 400 * day;
  assert.ok(start('d1', 'try2').yours.usedUp);
  assert.equal(refused('try2'), 'trial_used');
  assert.equal(start('d2', 'try3').yours.left, trialPdfs);
});

test('there is no free try unless it is set, and never a big one', () => {
  for (const FREE_PDFS of [undefined, null, '', '0', 'none', 'five', '-5', '5.5', '1e3', '21', '999']) {
    assert.equal(trialPdfsOf({ FREE_PDFS }), 0, String(FREE_PDFS));
  }
  assert.equal(trialPdfsOf(undefined), 0);
  assert.equal(trialPdfsOf({ FREE_PDFS: ' 5 ' }), 5);
});

test('without free tries nobody gets one, nor goes on with an old one', () => {
  store.startTrial({ device: 'd1', newPass: 'try1', network: 'n', range: 'r' });
  store = new PlanStore((query, ...params) => db.prepare(query).all(...params), { now: () => now });

  assert.deepEqual(
    store.startTrial({ device: 'd2', newPass: 'try2', network: 'n', range: 'r' }),
    { refused: 'needs_plan' },
  );
  assert.equal(refused('try1'), 'needs_plan');
  assert.equal(refused('try2'), 'needs_plan');
  assert.equal(store.yours({ pass: 'try1' }).yours, null);
  // Who had one can buy a plan all the same.
  assert.equal(claim(bought(), { pass: 'try1' }).yours.left, planPdfs.basic);
});

test('one network can start only so many free tries in a day', () => {
  const start = (n, network, range) =>
    store.startTrial({ device: `${network} ${n}`, newPass: `${network} ${n}`, network, range })
      .refused ?? null;
  for (let n = 0; n < mostTrialsADay; n++) assert.equal(start(n, 'n1', 'r1'), null);
  assert.equal(start('more', 'n1', 'r1'), 'too_often');
  // A phone that had its try gets it back all the same.
  assert.equal(start(3, 'n1', 'r1'), null);

  // The next network, and all of a range together.
  let started = mostTrialsADay;
  for (let network = 2; network < 20; network++) {
    for (let n = 0; n < mostTrialsADay; n++) if (!start(n, `n${network}`, 'r1')) started++;
  }
  assert.equal(started, 5 * mostTrialsADay);
  assert.equal(start(0, 'elsewhere', 'elsewhere'), null);

  now += day;
  assert.equal(start('tomorrow', 'n1', 'r1'), null);
});

test('a plan works on so many phones, and the last ones count', () => {
  for (let n = 1; n <= mostPasses + 2; n++) {
    assert.ok(claim(bought('basic'), { newPass: `pass${n}` }).isNew);
    now += 1;
  }
  assert.equal(store.yours({ pass: 'pass1' }).yours, null);
  assert.equal(store.yours({ pass: 'pass2' }).yours, null);
  // They share what's left.
  use(5, 'pass3');
  assert.equal(yours(`pass${mostPasses + 2}`).left, 10);
  // One that has a pass keeps it.
  assert.ok(!claim(bought('basic'), { pass: 'pass3', newPass: 'more' }).isNew);
});

test('a purchase that is over gives nobody a plan', () => {
  assert.equal(claim(bought('plus', 'month', { until: now })).refused, 'plan_ended');
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM plans').get().n, 0);
});

test('forgets plans half a year after they ended, but not free tries', () => {
  store.startTrial({ device: 'd1', newPass: 'try1', network: 'n', range: 'n' });
  claim(bought('basic', 'month', { renews: false }));
  store.reserve({ pass: 'pass1', most: 1, likely: 1 });
  now += 100 * day;
  claim(bought('basic'), { purchase: 'p2', newPass: 'pass2' });
  assert.equal(yours('pass1', null).plan, 'basic');

  now += 120 * day;
  claim(bought('basic'), { purchase: 'p3', newPass: 'pass3' });

  assert.equal(store.yours({ pass: 'pass1' }).yours, null);
  assert.equal(yours('try1').plan, 'trial');
  assert.deepEqual(
    db.prepare('SELECT purchase FROM plans WHERE purchase IS NOT NULL ORDER BY purchase').all(),
    [{ purchase: 'p2' }, { purchase: 'p3' }].map((row) => Object.assign(Object.create(null), row)),
  );
  assert.equal(db.prepare('SELECT COUNT(*) AS n FROM held').get().n, 0);
});

test('odd words stay words', () => {
  const odd = "'; DROP TABLE plans; --";
  assert.equal(refused(odd), 'needs_plan');
  store.startTrial({ device: odd, newPass: odd, network: odd, range: odd });
  claim(bought('basic'), { purchase: odd, newPass: 'pass1' });
  assert.equal(yours(odd).plan, 'trial');
  assert.equal(yours().plan, 'basic');
});
