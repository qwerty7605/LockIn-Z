// Where plans can be bought. The app only says what was paid for; the server
// takes nobody's word for it, and asks the shop itself.
//
// There's no shop yet: Google Play goes here once the app may be sold there.
// Each shop is an object under the name the app calls it by, with:
//
// - `check(proof, env)`: what was bought with [proof], the text the shop gave
//   the phone for the purchase. It throws if the shop can't be asked now.
//   Otherwise it's one of these:
//   - a plan: `{plan, every, until, renews, next, unpaid, follows,
//     isCounted}`. `plan` is `basic` or `plus`, `every` is `month` or
//     `year`, and `until` is when it ends, or is paid again, in
//     milliseconds. `renews` says whether it goes on then, and `next`, a
//     `{plan, every}`, as what, if that's another. `unpaid` is for one that
//     goes on for a few days though its payment failed; `until` is then when
//     those are over. `follows` is the proof of the purchase it took the
//     place of, if any.
//   - a refill: `{refill: true, isCounted}`.
//   - `{wait: true}`, for what isn't paid yet.
//   - null, for what was never bought, given back or over for good.
//   `isCounted` says whether the shop was told already that it counts.
// - `done(proof, bought, env)`: tells the shop that it counts, once the
//   server has kept it. Otherwise the shop gives the money back.

export const shops = {};
