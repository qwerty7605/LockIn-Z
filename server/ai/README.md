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

## Plans
The server can have people pay for the study tools: a plan with so many PDFs each month. **Without a plan nobody can use them**, unless the variable `PLANS` is `off` on Cloudflare's website: then everyone uses them for free, within the limits above. Plans are bought in Google Play (`src/google_play.js`); `src/shops.js` says what a shop has to be able to do.

To ask Google Play what was paid for, the server needs the key of a service account. In the Play Console, under Users and permissions, that account gets only what it takes to see and answer purchases of this app. Its key file goes on Cloudflare as the **secret** `GOOGLE_PLAY_KEY`, by the owner, with `npx wrangler secret put GOOGLE_PLAY_KEY < key.json`, and never in the repo. Until it's there, purchases wait in the app.

In the Play Console there are two subscriptions, `basic` and `plus`, each with the base plans `month` and `year`, and the one-time product `refill`.

| | PDFs | |
|---|---|---|
| Free try | none, unless the variable `FREE_PDFS` says how many (20 at most), once for each phone | `trialPdfsOf` |
| Basic | 15 a month | `planPdfs` |
| Plus | 50 a month | `planPdfs` |
| Refill, once a plan is used up | 35 more, until the month ends; on a yearly plan for a month | `refillPdfs` |

What they cost is set in the shop, and the app shows the shop's prices.

- **What a PDF is:** 1.3 US cents of OpenAI's charges (`pdf`), what a summary, 50 flashcards and 50 quiz questions of 50 pages cost when each is made on another day. The server counts what OpenAI really charges, so longer PDFs count as more than one and shorter ones as less.
- **The last one goes through** as long as anything is left, since nobody can tell before how long an answer gets. What it takes beyond that is on the house.
- **Who has a plan:** nobody signs in. The phone shows the server its purchase, the server asks the shop whether that's true, and the app gets a pass, a long random word it sends along. Another phone gets its own pass for showing the same purchase, up to ten. The storage has only fingerprints of passes.
- **The shop is asked again** once a day and whenever a plan ends or renews. If it can't be asked then, the plan goes on for two more days.
- **Who pays isn't held to the limits above**, as their plan has its own. Free tries are.

To try it on this computer, `pretend/worker.js` has a shop that believes whatever it's shown. It's never online, and a test checks that:
`npx wrangler dev pretend/worker.js --var OPENAI_API_KEY:made-up`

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

## Reports of what the AI wrote
Someone who finds a summary, flashcard or quiz question wrong or harmful can report it in the app, which Google Play asks for. The app sends the AI's words, the reason and what they add to `POST /v1/reports` (see `src/ai_reports.js`). The server keeps them for 90 days with the day they came, and nothing about who sent them. It takes 10 a day from one network.

To read them: Cloudflare's website → Workers & Pages → Durable Objects → `lockin-z-ai_AiSpending` → Data Studio, with `all` as the name, and then the table `ai_reports`. The server itself gives them to nobody. Take what's in them for what it is: words from strangers.

## Study with friends
The same Worker serves study with friends under `/v1/friends` (see `src/friends.js`). Its data lives in a Durable Object with SQLite storage, which the free plan includes. People are known only by the name and code they pick, which together only one can have, and a random token their app keeps, of which the server only has a fingerprint. How often each may ask, rename and look is limited, and so is how many new people one network may add in a day.

While its friends screen is open, the app keeps a live connection, a WebSocket at `/v1/friends/live` opened with the same token, and the server sends changes down it as they happen. Quiet connections cost nothing, thanks to Cloudflare's hibernation API.
