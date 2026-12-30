// A shop to try plans with on this computer, where nobody pays: it takes the
// word of the app's own pretend shop for what was bought. It's never online:
// nothing in src/ uses it, and a test checks that.

import { addMonths, everyMonths } from '../src/plans.js';

export const pretendShop = {
  async check(proof) {
    let said;
    try {
      said = JSON.parse(proof) ?? {};
    } catch {
      return null;
    }
    if (said.refill) return { refill: true, isCounted: false };
    // A change that waited until what was paid for was over.
    const hasChanged = Date.parse(said.next?.from) <= Date.now();
    const { plan, every, from } = hasChanged ? said.next : said;
    const { renews = true, paid, follows = null } = said;
    const start = Date.parse(from);
    const months = everyMonths[every];
    if (!plan || !months || !Number.isFinite(start)) return null;
    // How often it was paid for before the user ended it.
    let times = !hasChanged && Number.isInteger(paid) && paid > 0 ? paid : 1;
    while (renews && addMonths(start, times * months) <= Date.now()) times++;
    const until = addMonths(start, times * months);
    const next = hasChanged ? null : said.next ?? null;
    return { plan, every, until, renews, next, unpaid: false, follows, isCounted: false };
  },
  async done() {},
};
