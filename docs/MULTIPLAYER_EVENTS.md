# Colyseus Multiplayer Protocol & Events

Room Name: `business_empire`
Wire Transport: Colyseus 0.15 WebSocket (`Protocol.ROOM_DATA_BYTES = 17` with UTF-8 JSON payloads, compatible with both `colyseus.js` and the Flutter `ColyseusRoomConnection`).

## Server -> Client Messages
- `state_sync` — Full authoritative `RoomRuntimeState` snapshot broadcast on join, reconnection, and every validated mutation/tick.
- `action_result` — `{ type, ok, data }` sent to the acting client.
- `action_error` — `{ type, error }` sent when server validation rejects an action.

## Client -> Server Actions
All financial actions support optional `idempotencyKey` to prevent duplicate execution on retries.

### Lobby & Setup
- `player_ready` `{ isReady }`
- `select_team` `{ teamCode: "ALPHA" | "OMEGA" }`
- `update_rules` `{ rules }` (Host only)
- `start_match` `{}` (Host only)

### Turn & Movement
- `roll_dice` `{}` — Server generates cryptographic dice, checks doubles/3-doubles penalty, moves clockwise across 48 tiles, awards Start bonus, and resolves tile.
- `travel_choose_tile` `{ tileIndex }`
- `end_turn` `{}` — Grants bonus roll on doubles, or advances turn & settles round revenues/interest/dividends/taxes when a round completes.

### City Ownership & Development
- `buy_city` `{ citySlug }`
- `decline_city` `{ citySlug }` — Starts auction if enabled.
- `sell_city_bank` `{ citySlug }`
- `mortgage_city` `{ citySlug }` / `redeem_mortgage` `{ citySlug }`
- `build_infrastructure` `{ citySlug, infrastructureCode }`
- `upgrade_infrastructure` `{ citySlug, buildingId }`
- `demolish_infrastructure` `{ citySlug, buildingId }`
- `upgrade_city` `{ citySlug }` / `downgrade_city` `{ citySlug }`

### Banking, Stock Market, Currency Exchange
- `bank_deposit` `{ amount }` / `bank_withdraw` `{ amount }`
- `bank_take_loan` `{ amount, repaymentRounds, collateralCitySlugs? }`
- `bank_repay_loan` `{ loanId, amount? }`
- `stock_order` `{ ticker, side: "BUY"|"SELL", orderType: "MARKET"|"LIMIT", quantity, limitPrice? }`
- `exchange_currency` `{ fromCurrency, toCurrency, amount }`

### Trading, Auctions, Bankruptcy & Chat
- `trade_create` `{ recipientId, offeredItems, requestedItems, message?, parentOfferId? }`
- `trade_accept` / `trade_reject` / `trade_cancel` `{ offerId }`
- `auction_start` `{ citySlug, startingBid? }`
- `auction_bid` `{ amount }` — Reserves bidder cash, releases outbid player's cash, extends timer on anti-snipe.
- `distress_emergency_loan` / `distress_team_assist` / `distress_settle` / `declare_bankruptcy`
- `chat_message` `{ channel: "GLOBAL"|"TEAM", content }`
