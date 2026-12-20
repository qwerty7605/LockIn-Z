// Study with friends: people pick a name and get a number, like Mia#4821,
// send friend requests by name and number, and see their friends' study
// time and who's studying now once a request is accepted. Everything lives
// in one Durable Object with SQLite storage, on Cloudflare's free plan.
//
// The app keeps a random token from joining and sends it as
// `Authorization: Bearer <token>`; the server keeps only its SHA-256.

/** Most friends and requests one person can have. */
export const maxFriends = 200;

/** Most people one network address can make in a day. */
export const maxJoinsPerDay = 20;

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
 * returns the rows as objects.
 */
export class FriendsStore {
  constructor(exec, { now = () => Date.now() } = {}) {
    this.exec = exec;
    this.now = now;
    for (const statement of schema) exec(statement);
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
        return this.setStatus(me, body);
      case 'POST /v1/friends/request':
        return this.request(me, body);
      case 'POST /v1/friends/accept':
        return this.accept(me, body);
      case 'POST /v1/friends/decline':
      case 'POST /v1/friends/remove':
        return this.unlink(me, body);
      case 'POST /v1/friends/leave':
        this.exec('DELETE FROM links WHERE a = ? OR b = ?', me.id, me.id);
        this.exec('DELETE FROM users WHERE id = ?', me.id);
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
    return Response.json({ name, tag });
  }

  setStatus(me, body) {
    const seconds = (value, most) =>
      Number.isFinite(value) ? Math.max(0, Math.min(Math.round(value), most)) : 0;
    const now = this.now();
    const until = Number.isFinite(body.studyingUntil)
      ? Math.min(body.studyingUntil, now + 4 * 3600 * 1000)
      : null;
    const day = typeof body.day === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.day)
      ? body.day
      : null;
    this.exec(
      `UPDATE users SET studying_until = ?, today = ?, week = ?, month = ?,
       total = ?, day = ?, updated_at = ? WHERE id = ?`,
      until && until > now ? until : null,
      seconds(body.today, 86400),
      seconds(body.week, 7 * 86400),
      seconds(body.month, 31 * 86400),
      seconds(body.total, 100 * 365 * 86400),
      day,
      now,
      me.id,
    );
    return Response.json({ saved: true });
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
      return Response.json({ friends: true });
    }
    this.exec(
      'INSERT OR IGNORE INTO links (a, b, accepted, created_at) VALUES (?, ?, 0, ?)',
      me.id,
      them.id,
      this.now(),
    );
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
    return Response.json({ friends: true });
  }

  /** Declines or cancels a request, or ends a friendship. */
  unlink(me, body) {
    const id = String(body.id ?? '');
    this.exec(
      'DELETE FROM links WHERE (a = ? AND b = ?) OR (a = ? AND b = ?)',
      me.id,
      id,
      id,
      me.id,
    );
    return Response.json({ removed: true });
  }

  links(id) {
    return this.exec('SELECT * FROM links WHERE a = ? OR b = ?', id, id);
  }

  overview(me) {
    const now = this.now();
    const person = (user) => ({ id: user.id, name: user.name, tag: user.tag });
    const study = (user) => ({
      ...person(user),
      studyingUntil:
        user.studying_until && user.studying_until > now ? user.studying_until : null,
      today: user.today,
      week: user.week,
      month: user.month,
      total: user.total,
      day: user.day,
      updatedAt: user.updated_at,
    });
    const friends = [];
    const incoming = [];
    const outgoing = [];
    for (const link of this.links(me.id)) {
      const otherId = link.a === me.id ? link.b : link.a;
      const other = this.one('SELECT * FROM users WHERE id = ?', otherId);
      if (!other) continue;
      if (link.accepted) friends.push(study(other));
      else if (link.b === me.id) incoming.push(person(other));
      else outgoing.push(person(other));
    }
    return { me: study(me), friends, incoming, outgoing };
  }
}

/**
 * The Durable Object all friends' requests go to, so they share one
 * database.
 */
export class FriendsHub {
  constructor(ctx) {
    const sql = ctx.storage.sql;
    this.store = new FriendsStore((query, ...params) =>
      sql.exec(query, ...params).toArray(),
    );
  }

  fetch(request) {
    return this.store.handle(request, {
      address: request.headers.get('X-Friends-Address') ?? 'unknown',
    });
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
