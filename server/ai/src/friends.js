// Study with friends: people pick a name and get a number, like Mia#4821,
// send friend requests by name and number, and see their friends' study
// time and who's studying now once a request is accepted. Everything lives
// in one Durable Object with SQLite storage, on Cloudflare's free plan.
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

/** Most friends and requests one person can have. */
export const maxFriends = 200;

/** Most people one network address can make in a day. */
export const maxJoinsPerDay = 20;

/** Most study times one person can send in a minute. */
export const maxStatusesPerMinute = 30;

/** Most live connections one person can have open at once. */
export const maxLivePerPerson = 5;

/** The longest message the app may send down a live connection. */
export const maxLiveMessage = 4096;

/** How the server closes a live connection when it doesn't know the person. */
export const signedOutCode = 4001;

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
    UNIQUE (name_key, tag)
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
  `CREATE TABLE IF NOT EXISTS joins (
    address TEXT NOT NULL,
    day TEXT NOT NULL,
    count INTEGER NOT NULL,
    PRIMARY KEY (address, day)
  )`,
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
    // Study times sent this minute, by person.
    this.statuses = new Map();
    for (const statement of schema) exec(statement);
    // Columns added after the first people joined.
    const columns = exec('PRAGMA table_info(users)').map((column) => column.name);
    if (!columns.includes('subject')) exec('ALTER TABLE users ADD COLUMN subject TEXT');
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
    const day = new Date(this.now()).toISOString().slice(0, 10);
    const addressKey = await sha256(address);
    const joined = this.one(
      'SELECT count FROM joins WHERE address = ? AND day = ?',
      addressKey,
      day,
    );
    if ((joined?.count ?? 0) >= maxJoinsPerDay) {
      return problem(429, 'too_many', 'Too many new names today.');
    }
    this.exec('DELETE FROM joins WHERE day < ?', day);
    this.exec(
      `INSERT INTO joins (address, day, count) VALUES (?, ?, 1)
       ON CONFLICT (address, day) DO UPDATE SET count = count + 1`,
      addressKey,
      day,
    );
    const tag = this.freeTag(name);
    if (!tag) return problem(409, 'name_full', 'That name is taken; try another.');
    const token = randomHex(32);
    const id = randomHex(12);
    this.exec(
      `INSERT INTO users (id, name, name_key, tag, token_hash, created_at)
       VALUES (?, ?, ?, ?, ?, ?)`,
      id,
      name,
      name.toLowerCase(),
      tag,
      await sha256(token),
      this.now(),
    );
    return Response.json({ id, name, tag, token });
  }

  /** A number from 1000 to 9999 nobody with [name] has yet. */
  freeTag(name) {
    const key = name.toLowerCase();
    for (let i = 0; i < 40; i++) {
      const tag = String(1000 + Math.floor(randomUnit() * 9000));
      if (!this.one('SELECT 1 AS x FROM users WHERE name_key = ? AND tag = ?', key, tag)) {
        return tag;
      }
    }
    return null;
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
    let tag = me.tag;
    if (name.toLowerCase() !== me.name_key) {
      const taken = this.one(
        'SELECT 1 AS x FROM users WHERE name_key = ? AND tag = ?',
        name.toLowerCase(),
        tag,
      );
      if (taken) tag = this.freeTag(name);
      if (!tag) return problem(409, 'name_full', 'That name is taken; try another.');
    }
    this.exec(
      'UPDATE users SET name = ?, name_key = ?, tag = ? WHERE id = ?',
      name,
      name.toLowerCase(),
      tag,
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
    if (!this.countStatus(me.id, now)) return false;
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
      day: typeof body.day === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.day)
        ? body.day
        : null,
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

  /** Counts a study time from [id]; false if they've sent too many this minute. */
  countStatus(id, now) {
    const minute = Math.floor(now / 60000);
    const sent = this.statuses.get(id);
    const count = sent?.minute === minute ? sent.count : 0;
    if (count >= maxStatusesPerMinute) return false;
    // Forget old minutes now and then, so this stays small.
    if (this.statuses.size > 10000) this.statuses.clear();
    this.statuses.set(id, { minute, count: count + 1 });
    return true;
  }

  request(me, body) {
    const name = cleanName(body.name);
    const tag = typeof body.tag === 'string' ? body.tag.trim() : String(body.tag ?? '');
    const them = name
      ? this.one(
          'SELECT * FROM users WHERE name_key = ? AND tag = ?',
          name.toLowerCase(),
          tag,
        )
      : null;
    if (!them) return problem(404, 'no_one', 'No one has that name and number.');
    if (them.id === me.id) return problem(400, 'yourself', "That's you.");
    if (this.links(me.id).length >= maxFriends) {
      return problem(429, 'too_many', 'You have the most friends and requests allowed.');
    }
    const theirs = this.one('SELECT * FROM links WHERE a = ? AND b = ?', them.id, me.id);
    if (theirs) {
      // They asked first: now they're friends.
      this.exec('UPDATE links SET accepted = 1 WHERE a = ? AND b = ?', them.id, me.id);
      this.pushOverviews([me.id, them.id]);
      return Response.json({ friends: true });
    }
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
      'DELETE FROM links WHERE (a = ? AND b = ?) OR (a = ? AND b = ?) RETURNING a',
      me.id,
      id,
      id,
      me.id,
    );
    if (removed.length > 0) this.pushOverviews([me.id, id]);
    return Response.json({ removed: true });
  }

  /** Deletes [me]'s name and friends, and tells the people they knew. */
  leave(me) {
    const others = this.linkedIds(me.id);
    this.exec('DELETE FROM links WHERE a = ? OR b = ?', me.id, me.id);
    this.exec('DELETE FROM users WHERE id = ?', me.id);
    this.statuses.delete(me.id);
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
    if (typeof message !== 'string' || message.length > maxLiveMessage) return;
    const [id] = this.ctx.getTags(ws);
    const { answer, close } = this.store.liveMessage(id, message);
    if (close) closeQuietly(ws, close, 'Unknown person.');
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

/** [name] trimmed, if it's 1 to 24 characters with no control characters. */
export function cleanName(name) {
  if (typeof name !== 'string') return null;
  const clean = name.trim().replace(/\s+/g, ' ');
  if (clean.length < 1 || [...clean].length > 24) return null;
  // No control characters, and no # since it comes before the number.
  if (/[\p{Cc}\p{Cf}#]/u.test(clean)) return null;
  return clean;
}

/**
 * [subject] as a subject's name to show friends: trimmed, at most 40
 * characters, with no control characters; null if there's none.
 */
export function cleanSubject(subject) {
  if (typeof subject !== 'string') return null;
  const clean = subject.replace(/[\p{Cc}\p{Cf}]/gu, '').trim().replace(/\s+/g, ' ');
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

async function sha256(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

function problem(status, code, message) {
  return Response.json({ error: { message, code } }, { status });
}
