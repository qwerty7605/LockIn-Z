# LockIn Z AI server

A small Cloudflare Worker that passes the app's study-tool requests to OpenAI with the developer's key. The key stays on Cloudflare; it's never in the app or this repo. Cloudflare's free plan allows 100,000 requests a day and needs no card.

It only passes chat requests for the models in `MODELS`, with only the fields the app sends. Unless `MODELS` is set, that's gpt-6-luna, plus gpt-4o-mini for older copies of the app until OpenAI turns it off on 2027-01-14. A model that thinks before it answers may do so at `none`, `low` or `medium` effort; more costs more. Each use is paid for from the developer's OpenAI account, so only people with a code can use the study tools (see below). Also set a monthly budget on OpenAI's website (Settings → Limits) to cap spending.

## Set up (once)
In `server/ai`:
1. `npx wrangler login`: signs in to your Cloudflare account in the browser. Make a free account there if you have none.
2. `npx wrangler deploy`: puts the server online and prints its address, like `https://lockin-z-ai.<your-name>.workers.dev`.
3. `npx wrangler secret put OPENAI_API_KEY`: asks for the OpenAI key; paste it there. Or add it in Cloudflare's dashboard: Workers → lockin-z-ai → Settings → Variables and secrets → Add → Secret.
4. Give the app the address: `lockin ai https://lockin-z-ai.<your-name>.workers.dev`, which keeps it in `~/.config/lockin/ai.json`, out of the repo, and builds it into the app as `AI_SERVER_URL`.
5. `npx wrangler secret put STUDY_CODES`: the codes that open the study tools, separated by commas. Each person types theirs once in the app (Study → Enter code). Case, spaces and dashes don't matter; a code needs at least 8 letters or digits. Without any, nobody can use the study tools.

## Changing things
- New key: run step 3 again. No app update needed.
- Give someone the study tools, or take them back: run step 5 again with the new list. A code taken off the list stops working at once, and the app forgets it.
- Check a code without asking OpenAI: `GET /v1/access` with the header `X-Study-Code`.
- Other models: change `defaultModels` in `src/index.js` and deploy it, then change `AiRepository.model` in the app.
- After changing `src/index.js`: `npm test`, then `npx wrangler deploy`.

## Study with friends
The same Worker serves study with friends under `/v1/friends` (see `src/friends.js`). Its data lives in a Durable Object with SQLite storage, which the free plan includes; `npx wrangler deploy` sets it up the first time, with nothing to fill in. People are known only by the name and number they pick and a random token their app keeps.

While its friends screen is open, the app keeps a live connection, a WebSocket at `/v1/friends/live` opened with the same token, and the server sends changes down it as they happen. Quiet connections cost nothing, thanks to Cloudflare's hibernation API. To try it on this computer, run `npx wrangler dev` and connect to `ws://127.0.0.1:8787/v1/friends/live`.
