// LockIn Z's AI server: passes the app's study-tool requests to OpenAI with
// the developer's key, so the key is never in the app or this repo. It runs
// on Cloudflare Workers. The key is the secret OPENAI_API_KEY, set with
// `npx wrangler secret put OPENAI_API_KEY`; MODELS lists the models the app
// may ask for, comma-separated (gpt-4o-mini unless set).
//
// Only chat requests pass, with only the fields the app sends, so the key
// can't be used for anything else.

const openAi = 'https://api.openai.com/v1/chat/completions';

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname !== '/v1/chat/completions') {
      return problem(404, 'not_found', 'Nothing here.');
    }
    if (request.method !== 'POST') {
      return problem(405, 'method_not_allowed', 'Only POST.');
    }
    if (!env.OPENAI_API_KEY) {
      return problem(500, 'no_server_key', 'The server has no OpenAI key.');
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return problem(400, 'bad_request', 'The request is not JSON.');
    }
    const { model, messages, response_format: responseFormat } = body ?? {};
    const models = (env.MODELS || 'gpt-4o-mini')
      .split(',')
      .map((name) => name.trim())
      .filter(Boolean);
    if (!models.includes(model)) {
      return problem(404, 'model_not_found', `The server doesn't allow ${model}.`);
    }
    if (!Array.isArray(messages) || messages.length === 0) {
      return problem(400, 'bad_request', 'No messages.');
    }

    const answer = await fetch(openAi, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.OPENAI_API_KEY}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        model,
        messages,
        ...(responseFormat ? { response_format: responseFormat } : {}),
      }),
    });
    return new Response(answer.body, {
      status: answer.status,
      headers: { 'Content-Type': 'application/json' },
    });
  },
};

function problem(status, code, message) {
  return Response.json(
    { error: { message, type: 'server_error', code } },
    { status },
  );
}
