// Reports of what the AI wrote: `POST /v1/reports`, sent by the app when
// someone finds a summary, flashcard or quiz question wrong or harmful and
// taps Send. Google Play asks for a way to do that within the app.
//
// They're kept for whoever runs the server, who reads them on Cloudflare's
// website (see README.md). Nothing here gives them out, so there's nothing to
// break into. With each is only the day it came: not who sent it, nor from
// where. How many come from one network is counted apart, for that day.

import { askSpending } from './limits.js';
import { placesOf } from './plan_requests.js';
import { problem, readText } from './requests.js';

const kinds = ['summary', 'flashcard', 'question'];
const reasons = ['wrong', 'harmful', 'offensive', 'other'];

/** The most letters of the AI's words, and of what the sender adds. */
export const mostText = 4000;
export const mostWords = 500;
const mostBytes = 40000;

/** The most in a day from one network, from a wider range, and from all. */
export const mostADay = { network: 10, range: 40, everyone: 300 };

/** How many are kept, the oldest going first, and for how many days. */
export const mostKept = 2000;
export const keptDays = 90;

const day = 24 * 60 * 60 * 1000;

/** Answers a [request] to /v1/reports. */
export async function takeReport(request, env) {
  if (request.method !== 'POST') return problem(405, 'method_not_allowed', 'Only POST.');
  if (!env.SPENDING) return problem(500, 'no_limits', "The server can't keep reports.");
  if (!/^application\/json\b/i.test(request.headers.get('Content-Type') ?? '')) {
    return problem(415, 'bad_request', 'The request is not JSON.');
  }
  const sent = await readText(request, mostBytes);
  if (sent === null) return problem(413, 'too_long', 'The report is too long.');
  let report;
  try {
    report = JSON.parse(sent);
  } catch {
    return problem(400, 'bad_request', 'The request is not JSON.');
  }
  const { what, why, text, words = '' } = report ?? {};
  if (
    !kinds.includes(what) ||
    !reasons.includes(why) ||
    typeof text !== 'string' ||
    typeof words !== 'string' ||
    text.length > mostText ||
    words.length > mostWords ||
    !clean(text)
  ) {
    return problem(400, 'bad_request', 'Not a report.');
  }
  const { kept } = await askSpending(env, '/report', {
    ...(await placesOf(request)),
    report: { what, why, text: clean(text), words: clean(words) },
  });
  return kept ? Response.json({}) : problem(429, 'too_often', 'Too many reports from here today.');
}

/** [text] without what could hide or turn around words where it's read. */
function clean(text) {
  return text
    .replace(/[\p{Cc}\p{Cf}\p{Cs}\p{Zl}\p{Zp}]/gu, (letter) => (letter === '\n' ? letter : ' '))
    .trim();
}

/** Keeps reports, on any SQLite like SpendingStore's. */
export class ReportStore {
  constructor(exec, { now = () => Date.now() } = {}) {
    this.exec = exec;
    this.now = now;
    exec(`CREATE TABLE IF NOT EXISTS ai_reports (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      day TEXT NOT NULL,
      what TEXT NOT NULL,
      why TEXT NOT NULL,
      text TEXT NOT NULL,
      words TEXT NOT NULL
    )`);
    exec(`CREATE TABLE IF NOT EXISTS ai_report_counts (
      who TEXT NOT NULL PRIMARY KEY,
      day TEXT NOT NULL,
      count INTEGER NOT NULL
    )`);
  }

  /** Keeps [report], unless too many came today. */
  add({ network, range, report }) {
    this.forgetOld();
    const today = this.dayOf(this.now());
    const counts = [
      [network, mostADay.network],
      [`range ${range}`, mostADay.range],
      ['everyone', mostADay.everyone],
    ];
    for (const [who, most] of counts) {
      const [row] = this.exec('SELECT count FROM ai_report_counts WHERE who = ?', who);
      if ((row?.count ?? 0) >= most) return { kept: false };
    }
    for (const [who] of counts) {
      this.exec(
        `INSERT INTO ai_report_counts (who, day, count) VALUES (?, ?, 1)
         ON CONFLICT (who) DO UPDATE SET count = count + 1`,
        who,
        today,
      );
    }
    this.exec(
      'INSERT INTO ai_reports (day, what, why, text, words) VALUES (?, ?, ?, ?, ?)',
      today,
      report.what,
      report.why,
      report.text,
      report.words,
    );
    this.exec(
      `DELETE FROM ai_reports WHERE id NOT IN
       (SELECT id FROM ai_reports ORDER BY id DESC LIMIT ?)`,
      mostKept,
    );
    return { kept: true };
  }

  /**
   * Deletes reports kept long enough, and other days' counts. Returns when
   * to do it again, or null if there's nothing left.
   */
  forgetOld() {
    const now = this.now();
    this.exec('DELETE FROM ai_reports WHERE day < ?', this.dayOf(now - keptDays * day));
    this.exec('DELETE FROM ai_report_counts WHERE day <> ?', this.dayOf(now));
    const [left] = this.exec(
      `SELECT (SELECT COUNT(*) FROM ai_reports) + (SELECT COUNT(*) FROM ai_report_counts) AS count`,
    );
    return left.count > 0 ? now + day : null;
  }

  dayOf(time) {
    return new Date(time).toISOString().slice(0, 10);
  }
}
