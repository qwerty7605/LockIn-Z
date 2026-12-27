// The server with a pretend shop, to try plans on this computer:
//   npx wrangler dev pretend/worker.js --var PLANS:on --var OPENAI_API_KEY:made-up
// See shop.js. `npm run deploy` puts src/index.js online, not this.

import { shops } from '../src/shops.js';
import { pretendShop } from './shop.js';

shops.pretend = pretendShop;

export { default, AiSpending, FriendsHub } from '../src/index.js';
