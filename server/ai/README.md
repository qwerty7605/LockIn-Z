# LockIn Z AI server

A small Cloudflare Worker that passes the app's study-tool requests to OpenAI with the developer's key. The key stays on Cloudflare; it's never in the app or this repo. Cloudflare's free plan allows 100,000 requests a day and needs no card.

Anyone can find the server's address in the app, so it trusts nothing it's sent. It only passes chat requests like the app's: for the models it allows, in plain text, up to 400,000 letters, with an answer in a set shape and only the fields the app sends. A model that thinks before it answers may do so at `none`, `low` or `medium` effort; more costs more. Websites are refused. The models are gpt-6-luna, plus gpt-4o-mini for older copies of the app until OpenAI turns it off on 2027-01-14.

## Spending limits
The server counts what each answer costs and refuses once a limit is reached, until the next day or month (in UTC). Each request first sets aside the most it can cost, so many at once can't slip through together.

| Variable | The most in US dollars | Unless set |
|---|---|---|
| `AI_DOLLARS_A_MONTH` | for everyone together, in a month | 5 |
| `AI_DOLLARS_A_DAY` | for everyone together, in a day | 0.5 |
| `AI_DOLLARS_A_DAY_EACH` | for one home or phone, in a day | 0.2 |

To change one, add it on Cloudflare's website: Workers → lockin-z-ai → Settings → Variables and secrets. It counts at once, and stays when the server is deployed again. 0 turns the study tools off, and `none` takes that limit away.

A home or phone is told by its internet address, as there are no accounts: everyone on one Wi-Fi counts as one. Of IPv6, all addresses that start with the same 56 bits count as one, since most homes have all of those, and all that start with the same 48 as five at most.

Whatever these are, set a **hard limit** on OpenAI's website too: API keys → edit the server's key → Monthly spend limit → Set hard limit. A spend alert there only sends a message. When it's reached, or the credit runs out, the app says so. Give the server a restricted key that may only use chat completions, so a key that leaks is worth little.

## Set up (once)
In `server/ai`:
1. `npm ci`: installs Cloudflare's tool, wrangler, at the version in `package-lock.json`, so nothing newer and unchecked runs.
2. `npx wrangler login`: signs in to your Cloudflare account in the browser. Make a free account there if you have none.
3. `npm run deploy`: puts the server online and prints its address, like `https://lockin-z-ai.<your-name>.workers.dev`. The storage for friends and for what's spent is set up by itself.
4. `npx wrangler secret put OPENAI_API_KEY`: asks for the OpenAI key; paste it there. Or add it on Cloudflare's website, where the variables are, as a secret.
5. Give the app the address: `lockin ai https://lockin-z-ai.<your-name>.workers.dev`, which keeps it in `~/.config/lockin/ai.json`, out of the repo, and builds it into the app as `AI_SERVER_URL`.

## Changing things
- New key: run step 4 again. No app update needed.
- Other models: add the model to `defaultModels` and what it costs to `prices` in `src/index.js`, deploy it, then change `AiRepository.model` in the app. One without a price counts as a dear one, so the limits come sooner. The variable `MODELS`, a list with commas, goes before `defaultModels`.
- After any change: `npm test`, then `npm run deploy`.
- To try it on this computer: `npx wrangler dev --var OPENAI_API_KEY:made-up` runs it at `http://127.0.0.1:8787` in Cloudflare's own engine. OpenAI refuses the made-up key, so nothing is spent.

## Study with friends
The same Worker serves study with friends under `/v1/friends` (see `src/friends.js`). Its data lives in a Durable Object with SQLite storage, which the free plan includes. People are known only by the name and code they pick, which together only one can have, and a random token their app keeps, of which the server only has a fingerprint. How often each may ask, rename and look is limited, and so is how many new people one network may add in a day.

While its friends screen is open, the app keeps a live connection, a WebSocket at `/v1/friends/live` opened with the same token, and the server sends changes down it as they happen. Quiet connections cost nothing, thanks to Cloudflare's hibernation API.
