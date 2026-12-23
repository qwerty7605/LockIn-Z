// What both parts of the server need to take requests from anyone: readers
// that stop at a size, and answers that say what's wrong.

/** An error the app understands: [code] says which. */
export function problem(status, code, message) {
  return Response.json(
    { error: { message, type: 'server_error', code } },
    { status },
  );
}

/**
 * The text [request] brings, or null if that's more than [most] bytes. It
 * stops reading there, so a huge one can't fill the server's memory.
 */
export async function readText(request, most) {
  if (Number(request.headers.get('Content-Length') ?? 0) > most) return null;
  if (!request.body) return '';
  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let text = '';
  let size = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) return text + decoder.decode();
    size += value.byteLength;
    if (size > most) {
      await reader.cancel();
      return null;
    }
    text += decoder.decode(value, { stream: true });
  }
}

/**
 * The network [address] is in, to count what comes from there: the address
 * itself, or for IPv6 its first half, as every home and phone has all
 * addresses that start with that.
 */
export function networkOf(address) {
  const [start, end] = address.toLowerCase().split('::');
  if (!address.includes(':') || start.includes('.') || end?.includes('.')) return address;
  const before = start.split(':').filter(Boolean);
  const after = end?.split(':').filter(Boolean) ?? [];
  const zeros = Math.max(0, 8 - before.length - after.length);
  const groups = [...before, ...Array(end === undefined ? 0 : zeros).fill('0'), ...after];
  return `${groups.slice(0, 4).map((group) => group.replace(/^0+(?=.)/, '')).join(':')}::/64`;
}

/** The SHA-256 of [text], in hexadecimal. */
export async function sha256(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
