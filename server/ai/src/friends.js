// Study with friends: people pick a name and a code, like Mia#PH1, or get a
// number for a code. They send friend requests by name and code, and see
// their friends' study time and who's studying now once a request is
// accepted. Many can have the same name, or the same code, but only one
// both. Everything lives in one Durable Object with SQLite storage, on
// Cloudflare's free plan.
//
// The app keeps a random token from joining and sends it as
// `Authorization: Bearer <token>`; the server keeps only its SHA-256.
//
// While its friends screen is open, the app keeps a live connection: a
// WebSocket at /v1/friends/live, opened with the same token. The server
// sends changes down it as they happen:
// - `{"type": "study", "study": {...}}`: someone's new study time, the
//   person's own or a friend's;
// - `{"type": "overview", ...}`: everything GET /v1/friends answers, when
//   friends or requests change, or when the app sends `{"type": "overview"}`.
// The app sends its own study time up it as `{"type": "status", ...}`, like
// POST /v1/friends/status. Connections use Cloudflare's hibernation API, so
// quiet ones cost nothing.
//
// Anyone can find the server's address in the app and talk to it without
// the app, so everything sent is checked here and everything has a limit.

import { problem, sha256 } from './requests.js';

/** Most friends, and requests sent, one person can have. */
export const maxFriends = 200;

/** Most requests that can wait for one person's answer. */
export const maxWaiting = 100;

/** Most people made from one network in a day. */
export const maxJoinsPerDay = 20;

/** Most times one person can look for someone by name and code in a day. */
export const maxAsksPerDay = 50;

/** Most times one person can change their name or code in a day. */
export const maxRenamesPerDay = 20;

/** How long a name and code somebody changed stay theirs, in days. */
export const keptDays = 30;

/** Most of those kept for one person: the last ones. */
export const maxKept = 3;

/** Most study times one person can send in a minute. */
export const maxStatusesPerMinute = 30;

/** Most requests, or live messages, one person can send in a minute. */
export const maxCallsPerMinute = 90;

/** How long someone who was turned down isn't heard again, in days. */
export const quietDays = 30;

/** Most live connections one person can have open at once. */
export const maxLivePerPerson = 5;

/** The longest message the app may send down a live connection. */
export const maxLiveMessage = 4096;

/** How the server closes a live connection when it doesn't know the person. */
export const signedOutCode = 4001;

/** How it closes one that's sent too much. */
export const tooManyCode = 4003;

/** Live connections, for a store that has none. */
const noLive = {
  anyone: () => false,
  connected: () => false,
  send() {},
  close() {},
};

const schema = [
  `CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    name_key TEXT NOT NULL,
    tag TEXT NOT NULL,
    token_hash TEXT NOT NULL UNIQUE,
    created_at INTEGER NOT NULL,
    studying_until INTEGER,
    today INTEGER NOT NULL DEFAULT 0,
    week INTEGER NOT NULL DEFAULT 0,
    month INTEGER NOT NULL DEFAULT 0,
    total INTEGER NOT NULL DEFAULT 0,
    day TEXT,
    updated_at INTEGER,
    subject TEXT,
    looks TEXT,
    UNIQUE (name_key, tag)
  )`,
  // The names and codes people had before, as `looksOf` has them. Somebody
  // else with one would be taken for them.
  `CREATE TABLE IF NOT EXISTS former (
    looks TEXT PRIMARY KEY,
    who TEXT NOT NULL,
    at INTEGER NOT NULL
  )`,
  // A request from `a` to `b`, or friends when accepted.
  `CREATE TABLE IF NOT EXISTS links (
    a TEXT NOT NULL,
    b TEXT NOT NULL,
    accepted INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL,
    PRIMARY KEY (a, b)
  )`,
  'CREATE INDEX IF NOT EXISTS links_by_b ON links (b)',
  // Who turned whom down, so they don't have to again and again.
  `CREATE TABLE IF NOT EXISTS declined (
    a TEXT NOT NULL,
    b TEXT NOT NULL,
    at INTEGER NOT NULL,
    PRIMARY KEY (a, b)
  )`,
  // How often someone did something today.
  `CREATE TABLE IF NOT EXISTS counts (
    what TEXT NOT NULL,
    who TEXT NOT NULL,
    day TEXT NOT NULL,
    count INTEGER NOT NULL,
    PRIMARY KEY (what, who, day)
  )`,
  // Counted new people before `counts`.
  'DROP TABLE IF EXISTS joins',
];

/**
 * The friends' data, on any SQLite that runs `exec(sql, ...params)` and
 * returns the rows as objects. [live] reaches people's live connections:
 * `anyone()`, `connected(id)`, `send(id, message)` and `close(id)`.
 */
export class FriendsStore {
  constructor(exec, { now = () => Date.now(), live = noLive } = {}) {
    this.exec = exec;
    this.now = now;
    this.live = live;
    // What was sent this minute, by kind and person.
    this.sent = new Map();
    for (const statement of schema) exec(statement);
    // Columns added after the first people joined.
    const columns = exec('PRAGMA table_info(users)').map((column) => column.name);
    if (!columns.includes('subject')) exec('ALTER TABLE users ADD COLUMN subject TEXT');
    if (!columns.includes('looks')) exec('ALTER TABLE users ADD COLUMN looks TEXT');
    exec('CREATE INDEX IF NOT EXISTS users_by_looks ON users (looks)');
    for (const { id, name, tag } of exec('SELECT * FROM users WHERE looks IS NULL')) {
      exec('UPDATE users SET looks = ? WHERE id = ?', looksOf(name, tag), id);
    }
  }

  one(sql, ...params) {
    return this.exec(sql, ...params)[0] ?? null;
  }

  async handle(request, { address = 'unknown' } = {}) {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '');
    let body = {};
    if (request.method === 'POST') {
      try {
        body = (await request.json()) ?? {};
      } catch {
        return problem(400, 'bad_request', 'The request is not JSON.');
      }
    }
    if (path === '/v1/friends/join' && request.method === 'POST') {
      return this.join(body, address);
    }
    const me = await this.signedIn(request);
    if (!me) return problem(401, 'signed_out', 'Unknown or missing token.');
    if (!this.countNow('calls', me.id, maxCallsPerMinute)) {
      return problem(429, 'too_many', 'Too many requests this minute.');
    }
    switch (`${request.method} ${path}`) {
      case 'GET /v1/friends':
        return Response.json(this.overview(me));
      case 'POST /v1/friends/name':
        return this.rename(me, body);
      case 'POST /v1/friends/status':
        return this.saveStatus(me, body)
          ? Response.json({ saved: true })
          : problem(429, 'too_many', 'Too many study times this minute.');
      case 'POST /v1/friends/request':
        return this.request(me, body);
      case 'POST /v1/friends/accept':
        return this.accept(me, body);
      case 'POST /v1/friends/decline':
      case 'POST /v1/friends/remove':
        return this.unlink(me, body);
      case 'POST /v1/friends/leave':
        this.leave(me);
        return Response.json({ left: true });
      default:
        return problem(404, 'not_found', 'Nothing here.');
    }
  }

  async join(body, address) {
    const name = cleanName(body.name);
    if (!name) return problem(400, 'bad_name', 'Pick a name of 1 to 24 letters.');
    const picked = body.tag == null ? null : cleanTag(body.tag);
    if (body.tag != null && !picked) return badTag();
    const token = randomHex(32);
    const tokenHash = await sha256(token);
    const network = await sha256(address);
    // Nothing else runs from here on, so the code stays free.
    if (!this.countToday('join', network, maxJoinsPerDay)) {
      return problem(429, 'too_many', 'Too many new names today.');
    }
    if (picked && this.isTaken(name, picked)) return tagTaken();
    const tag = picked ?? this.freeTag(name);
    if (!tag) return problem(409, 'name_full', 'That name is taken; try another.');
    const id = randomHex(12);
    this.exec(
      `INSERT INTO users (id, name, name_key, tag, looks, token_hash, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      id,
      name,
      name.toLowerCase(),
      tag,
      looksOf(name, tag),
      tokenHash,
      this.now(),
    );
    return Response.json({ id, name, tag, token });
  }

  /** Counts [what] by [who] today; false if they did it [most] times. */
  countToday(what, who, most) {
    const day = new Date(this.now()).toISOString().slice(0, 10);
    const counted = this.one(
      'SELECT count FROM counts WHERE what = ? AND who = ? AND day = ?',
      what,
      who,
      day,
    );
    if ((counted?.count ?? 0) >= most) return false;
    if (this.forgotOn !== day) this.forgetOld(day);
    this.exec(
      `INSERT INTO counts (what, who, day, count) VALUES (?, ?, ?, 1)
       ON CONFLICT (what, who, day) DO UPDATE SET count = count + 1`,
      what,
      who,
      day,
    );
    return true;
  }

  /** Counts [what] by [who] this minute; false if they did it [most] times. */
  countNow(what, who, most) {
    const minute = Math.floor(this.now() / 60000);
    const key = `${what} ${who}`;
    const sent = this.sent.get(key);
    const count = sent?.minute === minute ? sent.count : 0;
    if (count >= most) return false;
    // Forget old minutes now and then, so this stays small.
    if (this.sent.size > 10000) this.sent.clear();
    this.sent.set(key, { minute, count: count + 1 });
    return true;
  }

  /** Deletes what's only kept for a while, once it's older; it's [day] now. */
  forgetOld(day) {
    this.forgotOn = day;
    const before = (days) => this.now() - days * 86400000;
    this.exec('DELETE FROM counts WHERE day < ?', day);
    this.exec('DELETE FROM former WHERE at <= ?', before(keptDays));
    this.exec('DELETE FROM declined WHERE at <= ?', before(quietDays));
  }

  /** A number from 1000 to 9999 nobody but [id] has with [name] yet. */
  freeTag(name, id) {
    for (let i = 0; i < 40; i++) {
      const tag = String(1000 + Math.floor(randomUnit() * 9000));
      if (!this.isTaken(name, tag, id)) return tag;
    }
    return null;
  }

  /**
   * Whether somebody but [id] has [name] and [tag], had them until lately,
   * or has ones that look the same.
   */
  isTaken(name, tag, id = '') {
    const looks = looksOf(name, tag);
    const has = this.one(
      `SELECT 1 AS x FROM users
       WHERE (looks = ? OR (name_key = ? AND tag = ?)) AND id <> ?`,
      looks,
      name.toLowerCase(),
      tag,
      id,
    );
    const had = this.one('SELECT 1 AS x FROM former WHERE looks = ? AND who <> ?', looks, id);
    return Boolean(has ?? had);
  }

  /** Keeps what [me] is called theirs for a while, before it's [looks]. */
  keepFormer(me, looks) {
    if (me.looks === looks) return;
    this.exec(
      `INSERT INTO former (looks, who, at) VALUES (?, ?, ?)
       ON CONFLICT (looks) DO UPDATE SET who = excluded.who, at = excluded.at`,
      me.looks,
      me.id,
      this.now(),
    );
    // Not all of them, or one person could keep every good code of a name.
    this.exec(
      `DELETE FROM former WHERE who = ? AND looks NOT IN
       (SELECT looks FROM former WHERE who = ? ORDER BY at DESC, rowid DESC LIMIT ?)`,
      me.id,
      me.id,
      maxKept,
    );
  }

  async signedIn(request) {
    const header = request.headers.get('Authorization') ?? '';
    const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
    if (!token) return null;
    return this.one('SELECT * FROM users WHERE token_hash = ?', await sha256(token));
  }

  rename(me, body) {
    const name = cleanName(body.name);
    if (!name) return problem(400, 'bad_name', 'Pick a name of 1 to 24 letters.');
    const picked = body.tag == null ? null : cleanTag(body.tag);
    if (body.tag != null && !picked) return badTag();
    // Or every code could be tried, to find who's here.
    if (!this.countToday('rename', me.id, maxRenamesPerDay)) {
      return problem(429, 'too_many', 'Too many new names today.');
    }
    let tag = picked ?? me.tag;
    if (this.isTaken(name, tag, me.id)) {
      if (picked) return tagTaken();
      // Copies of the app from before codes could be picked send none.
      tag = this.freeTag(name, me.id);
      if (!tag) return problem(409, 'name_full', 'That name is taken; try another.');
    }
    const looks = looksOf(name, tag);
    this.keepFormer(me, looks);
    this.exec(
      'UPDATE users SET name = ?, name_key = ?, tag = ?, looks = ? WHERE id = ?',
      name,
      name.toLowerCase(),
      tag,
      looks,
      me.id,
    );
    this.pushOverviews([me.id, ...this.linkedIds(me.id)]);
    return Response.json({ name, tag });
  }

  /**
   * Saves [me]'s study time from [body] and sends it to their friends.
   * False if they've sent too many this minute.
   */
  saveStatus(me, body) {
    const now = this.now();
    if (!this.countNow('status', me.id, maxStatusesPerMinute)) return false;
    const seconds = (value, most) =>
      Number.isFinite(value) ? Math.max(0, Math.min(Math.round(value), most)) : 0;
    const until = Number.isFinite(body.studyingUntil)
      ? Math.round(Math.min(body.studyingUntil, now + 4 * 3600 * 1000))
      : null;
    const status = {
      studying_until: until && until > now ? until : null,
      today: seconds(body.today, 86400),
      week: seconds(body.week, 7 * 86400),
      month: seconds(body.month, 31 * 86400),
      total: seconds(body.total, 100 * 365 * 86400),
      day: isDay(body.day) ? body.day : null,
      // What they're studying, only while they are.
      subject: until && until > now ? cleanSubject(body.subject) : null,
    };
    // Nothing new, as when the app connects again: nothing to write or send.
    if (Object.entries(status).every(([key, value]) => me[key] === value)) {
      return true;
    }
    this.exec(
      `UPDATE users SET studying_until = ?, today = ?, week = ?, month = ?,
       total = ?, day = ?, subject = ?, updated_at = ? WHERE id = ?`,
      status.studying_until,
      status.today,
      status.week,
      status.month,
      status.total,
      status.day,
      status.subject,
      now,
      me.id,
    );
    this.pushStudy(me.id);
    return true;
  }

  request(me, body) {
    // Or every code of a name could be tried, to find or bother people.
    if (!this.countToday('ask', me.id, maxAsksPerDay)) {
      return problem(429, 'too_many', 'Too many requests today.');
    }
    const name = cleanName(body.name);
    const tag = cleanTag(body.tag);
    const them = name && tag
      ? this.one(
          'SELECT * FROM users WHERE name_key = ? AND tag = ?',
          name.toLowerCase(),
          tag,
        )
      : null;
    if (!them) return problem(404, 'no_one', 'No one has that name and code.');
    if (them.id === me.id) return problem(400, 'yourself', "That's you.");
    // Not those waiting for [me]: strangers could fill it with them.
    const mine = this.one(
      'SELECT COUNT(*) AS n FROM links WHERE a = ? OR (b = ? AND accepted = 1)',
      me.id,
      me.id,
    );
    if (mine.n >= maxFriends) {
      return problem(429, 'too_many', 'You have the most friends and requests allowed.');
    }
    const theirs = this.one('SELECT * FROM links WHERE a = ? AND b = ?', them.id, me.id);
    if (theirs) {
      // They asked first: now they're friends.
      this.exec('UPDATE links SET accepted = 1 WHERE a = ? AND b = ?', them.id, me.id);
      this.pushOverviews([me.id, them.id]);
      return Response.json({ friends: true });
    }
    const declined = this.one('SELECT at FROM declined WHERE a = ? AND b = ?', me.id, them.id);
    if (declined && declined.at > this.now() - quietDays * 86400000) {
      // They said no lately. It isn't said, and they aren't asked again.
      return Response.json({ sent: true });
    }
    const waiting = this.one(
      'SELECT COUNT(*) AS n FROM links WHERE b = ? AND accepted = 0',
      them.id,
    );
    if (waiting.n >= maxWaiting) {
      return problem(429, 'too_many', 'Too many requests wait for their answer.');
    }
    // Asking is a change of mind.
    this.exec('DELETE FROM declined WHERE a = ? AND b = ?', them.id, me.id);
    this.exec(
      'INSERT OR IGNORE INTO links (a, b, accepted, created_at) VALUES (?, ?, 0, ?)',
      me.id,
      them.id,
      this.now(),
    );
    this.pushOverviews([me.id, them.id]);
    return Response.json({ sent: true });
  }

  accept(me, body) {
    const id = String(body.id ?? '');
    const changed = this.exec(
      'UPDATE links SET accepted = 1 WHERE a = ? AND b = ? RETURNING a',
      id,
      me.id,
    );
    if (changed.length === 0) return problem(404, 'no_request', 'No such request.');
    this.pushOverviews([me.id, id]);
    return Response.json({ friends: true });
  }

  /** Declines or cancels a request, or ends a friendship. */
  unlink(me, body) {
    const id = String(body.id ?? '');
    const removed = this.exec(
      `DELETE FROM links WHERE (a = ? AND b = ?) OR (a = ? AND b = ?)
       RETURNING a, accepted`,
      me.id,
      id,
      id,
      me.id,
    );
    if (removed.some((link) => link.a === id && !link.accepted)) {
      this.exec(
        `INSERT INTO declined (a, b, at) VALUES (?, ?, ?)
         ON CONFLICT (a, b) DO UPDATE SET at = excluded.at`,
        id,
        me.id,
        this.now(),
      );
    }
    if (removed.length > 0) this.pushOverviews([me.id, id]);
    return Response.json({ removed: true });
  }

  /**
   * Deletes [me]'s name, code and friends, and tells the people they knew.
   * Nothing of theirs is kept, so their code is free at once.
   */
  leave(me) {
    const others = this.linkedIds(me.id);
    this.exec('DELETE FROM links WHERE a = ? OR b = ?', me.id, me.id);
    this.exec('DELETE FROM declined WHERE a = ? OR b = ?', me.id, me.id);
    this.exec('DELETE FROM counts WHERE who = ?', me.id);
    this.exec('DELETE FROM former WHERE who = ?', me.id);
    this.exec('DELETE FROM users WHERE id = ?', me.id);
    this.live.close(me.id);
    this.pushOverviews(others);
  }

  links(id) {
    return this.exec('SELECT * FROM links WHERE a = ? OR b = ?', id, id);
  }

  /** The ids of everyone [id] is friends with or has a request with. */
  linkedIds(id) {
    return this.links(id).map((link) => (link.a === id ? link.b : link.a));
  }

  /** The ids of [id]'s friends. */
  friendIds(id) {
    return this.exec(
      'SELECT a, b FROM links WHERE (a = ? OR b = ?) AND accepted = 1',
      id,
      id,
    ).map((link) => (link.a === id ? link.b : link.a));
  }

  /** [user]'s name and study time, as the app shows them. */
  studyOf(user) {
    const now = this.now();
    const studying = user.studying_until && user.studying_until > now;
    return {
      id: user.id,
      name: user.name,
      tag: user.tag,
      studyingUntil: studying ? user.studying_until : null,
      subject: studying ? (user.subject ?? null) : null,
      today: user.today,
      week: user.week,
      month: user.month,
      total: user.total,
      day: user.day,
      updatedAt: user.updated_at,
    };
  }

  overview(me) {
    const person = (user) => ({ id: user.id, name: user.name, tag: user.tag });
    const friends = [];
    const incoming = [];
    const outgoing = [];
    for (const link of this.links(me.id)) {
      const otherId = link.a === me.id ? link.b : link.a;
      const other = this.one('SELECT * FROM users WHERE id = ?', otherId);
      if (!other) continue;
      if (link.accepted) friends.push(this.studyOf(other));
      else if (link.b === me.id) incoming.push(person(other));
      else outgoing.push(person(other));
    }
    return { me: this.studyOf(me), friends, incoming, outgoing };
  }

  /** Sends [id]'s study time down their live connections and their friends'. */
  pushStudy(id) {
    if (!this.live.anyone()) return;
    const user = this.one('SELECT * FROM users WHERE id = ?', id);
    if (!user) return;
    const message = { type: 'study', study: this.studyOf(user) };
    for (const to of [id, ...this.friendIds(id)]) {
      if (this.live.connected(to)) this.live.send(to, message);
    }
  }

  /** Sends everything they see to those of [ids] with a live connection open. */
  pushOverviews(ids) {
    if (!this.live.anyone()) return;
    for (const id of new Set(ids)) {
      if (!this.live.connected(id)) continue;
      const user = this.one('SELECT * FROM users WHERE id = ?', id);
      if (user) this.live.send(id, { type: 'overview', ...this.overview(user) });
    }
  }

  /**
   * Handles [text], which person [id] sent down a live connection. Returns
   * `{answer}` to send back, `{close}` with the code to close it with, or
   * `{}` for nothing.
   */
  liveMessage(id, text) {
    if (!this.countNow('live', id, maxCallsPerMinute)) return { close: tooManyCode };
    const me = this.one('SELECT * FROM users WHERE id = ?', id);
    if (!me) return { close: signedOutCode };
    let body;
    try {
      body = JSON.parse(text);
    } catch {
      return {};
    }
    switch (body?.type) {
      case 'status':
        this.saveStatus(me, body);
        return {};
      case 'overview':
        return { answer: { type: 'overview', ...this.overview(me) } };
      default:
        return {};
    }
  }
}

/**
 * The Durable Object all friends' requests go to, so they share one
 * database. It also holds the live connections, each tagged with its
 * person's id.
 */
export class FriendsHub {
  constructor(ctx) {
    this.ctx = ctx;
    const sql = ctx.storage.sql;
    this.store = new FriendsStore(
      (query, ...params) => sql.exec(query, ...params).toArray(),
      { live: liveConnections(ctx) },
    );
  }

  fetch(request) {
    const path = new URL(request.url).pathname.replace(/\/+$/, '');
    if (path === '/v1/friends/live') return this.goLive(request);
    return this.store.handle(request, {
      address: request.headers.get('X-Friends-Address') ?? 'unknown',
    });
  }

  /** Opens a live connection for the person whose token [request] has. */
  async goLive(request) {
    if ((request.headers.get('Upgrade') ?? '').toLowerCase() !== 'websocket') {
      return problem(426, 'upgrade_required', 'Open this as a WebSocket.');
    }
    const me = await this.store.signedIn(request);
    if (!me) return problem(401, 'signed_out', 'Unknown or missing token.');
    // One per device is plenty: close the oldest beyond that.
    const open = this.ctx.getWebSockets(me.id);
    const extra = Math.max(0, open.length - maxLivePerPerson + 1);
    for (const old of open.slice(0, extra)) {
      closeQuietly(old, 4002, 'Too many live connections.');
    }
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server, [me.id]);
    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, message) {
    const [id] = this.ctx.getTags(ws);
    // One that's too long counts, but isn't read.
    const readable = typeof message === 'string' && message.length <= maxLiveMessage;
    const { answer, close } = this.store.liveMessage(id, readable ? message : '');
    if (close) closeQuietly(ws, close, 'Unknown person, or too many messages.');
    else if (answer) sendQuietly(ws, JSON.stringify(answer));
  }

  webSocketClose(ws, code, reason) {
    // Answer the app's goodbye.
    closeQuietly(ws, code, reason);
  }

  webSocketError(ws) {
    closeQuietly(ws, 1011, 'Something went wrong.');
  }
}

/** The live connections [ctx] holds, as [FriendsStore] reaches them. */
function liveConnections(ctx) {
  return {
    anyone: () => ctx.getWebSockets().length > 0,
    connected: (id) => ctx.getWebSockets(id).length > 0,
    send(id, message) {
      const text = JSON.stringify(message);
      for (const ws of ctx.getWebSockets(id)) sendQuietly(ws, text);
    },
    close(id) {
      for (const ws of ctx.getWebSockets(id)) {
        closeQuietly(ws, signedOutCode, 'Left study with friends.');
      }
    },
  };
}

function sendQuietly(ws, text) {
  try {
    ws.send(text);
  } catch {
    // It's closing.
  }
}

/** Closes [ws], with [code] if a close may carry it. */
function closeQuietly(ws, code, reason) {
  try {
    if (code >= 1000 && code <= 4999 && ![1004, 1005, 1006, 1015].includes(code)) {
      ws.close(code, reason);
    } else {
      ws.close();
    }
  } catch {
    // Closed already.
  }
}

/** Whether [day] is a day of the calendar, like 2026-12-23. */
function isDay(day) {
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
  const time = Date.parse(`${day}T00:00:00Z`);
  return !Number.isNaN(time) && new Date(time).toISOString().startsWith(day);
}

/**
 * [name] trimmed, if it's 1 to 24 characters with no control characters or
 * halves of emoji, which friends' phones couldn't show, and not all blank.
 */
export function cleanName(name) {
  if (typeof name !== 'string' || !name.isWellFormed()) return null;
  const clean = name.normalize('NFC').trim().replace(/\s+/g, ' ');
  if (clean.length < 1 || [...clean].length > 24) return null;
  if (/^[\p{Default_Ignorable_Code_Point}\p{White_Space}\u2800]*$/u.test(clean)) return null;
  // No control characters, and no # since it comes before the code.
  if (/[\p{Cc}\p{Cf}#]/u.test(clean)) return null;
  return clean;
}

/** [tag] as a code: 3 to 5 letters or digits, in capitals; null if it isn't. */
export function cleanTag(tag) {
  if (typeof tag !== 'string') return null;
  const clean = tag.trim();
  return /^[A-Za-z0-9]{3,5}$/.test(clean) ? clean.toUpperCase() : null;
}

function badTag() {
  return problem(400, 'bad_tag', 'Pick a code of 3 to 5 letters or digits.');
}

function tagTaken() {
  return problem(409, 'tag_taken', 'Somebody has that name and code; try another code.');
}

/** Letters easily taken for another, by the plain one each looks like. */
const lookalikes = new Map(
  Object.entries({
    a: 'АаΑαɑ',
    b: 'ВвЬьΒβ',
    c: 'СсϹϲ',
    d: 'ԀԁĐđ',
    e: 'ЕеΕε',
    g: 'ɡց',
    h: 'НнҺһΗհĦħ',
    i: 'ІіӀӏΙιıɪ',
    j: 'ЈјϳͿ',
    k: 'КкΚκ',
    l: 'Łłǀ',
    m: 'МмΜ',
    n: 'пΝηո',
    o: 'ОоΟοσՕօØø',
    p: 'РрΡρ',
    q: 'Ԛԛզ',
    r: 'г',
    s: 'Ѕѕ',
    t: 'ТтΤτ',
    u: 'υμս',
    v: 'Ѵѵν',
    w: 'Ԝԝω',
    x: 'ХхΧχ',
    y: 'УуΥγ',
    z: 'Ζ',
  }).flatMap(([latin, others]) => [...others].map((other) => [other, latin])),
);

/**
 * How [name] and [tag] look at a glance: the same for all that are easily
 * taken for each other, as when a name is written with letters of another
 * alphabet, so nobody can pass for somebody else.
 */
export function looksOf(name, tag) {
  const seen = [...name.normalize('NFKD')]
    .map((letter) => lookalikes.get(letter) ?? letter)
    .join('')
    .toLowerCase()
    .replace(/[i1|]/g, 'l')
    .replace(/0/g, 'o')
    .replace(/rn/g, 'm')
    .replace(/vv/g, 'w')
    // Accents are easy to miss, and some letters can't be seen at all.
    .replace(/[\p{Script=Inherited}\p{Default_Ignorable_Code_Point}]/gu, '');
  // So are spaces, dots and pictures beside letters.
  const letters = seen.replace(/[^\p{L}\p{N}\p{M}]/gu, '');
  const code = tag.replaceAll('O', '0').replaceAll('I', '1');
  return `${letters || seen}#${code}`;
}

/**
 * [subject] as a subject's name to show friends: trimmed, at most 40
 * characters, with no control characters; null if there's none.
 */
export function cleanSubject(subject) {
  if (typeof subject !== 'string') return null;
  const clean = subject.toWellFormed().replace(/[\p{Cc}\p{Cf}]/gu, '').trim().replace(/\s+/g, ' ');
  if (!clean) return null;
  const characters = [...clean];
  return characters.length > 40 ? characters.slice(0, 40).join('').trimEnd() : clean;
}

function randomHex(bytes) {
  const values = crypto.getRandomValues(new Uint8Array(bytes));
  return [...values].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function randomUnit() {
  return crypto.getRandomValues(new Uint32Array(1))[0] / 2 ** 32;
}
