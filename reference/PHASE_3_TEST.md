# Phase 3 — Economy and finite matches

From the Phase 2 lobby, the host selects START and then chooses 10, 15 or
25 rounds through native yes/no questions. Decline all three to return to
the lobby without starting. One player is still permitted for development.

## Rules

- 1500Z initial match cash, 250Z on every crossing 20 -> 1, including landing
  exactly on Start. No bonus for the initial spawn. No actual Navi money changes.
- 12 properties: 2/3 (200Z, 50Z rent); 5/7 (300Z, 100Z);
  9/10 (400Z, 100Z); 13/14 (500Z, 150Z); 17/18 (600Z, 200Z);
  19/20 (700Z, 250Z). Numbers are temporary names. Values are provisional.
- Unowned property: buy with YES if affordable, or decline. No auctions.
  Only purchase changes the walkable tile; the adjacent group tile stays.
- Own property: no charge. Opponent property: transfer rent to owner;
  completing a pair doubles its base rent. No development/trading yet.
- Cannot pay full rent: transfer remaining cash, mark bankrupt, end match.
  Exact payment down to zero is legal. No property liquidation or mortgages.
- Net worth = cash + original purchase values of owned properties. Bankrupt
  player ranks last, equal non-bankrupt net worth ties. No artificial tie break.
- One round is one turn per player, and bankruptcy ends the match immediately.
  All participants receive standings; after acknowledgments (or 120 seconds)
  all return to lobby. NO at roll prompt and disconnect still abort test.
- Mystery Data still changes blue location per completed turn, no rewards yet.
  Other corners have no special mechanics. No automatic +50Z per turn.

## Tests

1. Solo game, choose 10 rounds, confirm 1500Z/round indicator. Buy property,
   decline property, revisit own property, and cross Start. Confirm money changes
   only for purchase/start. Try finishing all 10 rounds, inspect rankings, reset.
2. Host choose 15 and 25 rounds in separate games; verify correct HUD limit.
3. Two players: buy properties, land on opponent property, verify both HUDs
   update and tile stays the owner's color. Own both members of one pair,
   verify rent doubles. Try to land on unaffordable unowned property.
4. Spend cash down and land on opponent property with insufficient funds.
   Verify only available cash transfers, bankrupt player ranks last, all players
   see final results. Test exactly enough cash separately if possible.
5. Finish a multiplayer round-limit match: everyone gets exactly the selected
   number of turns; inspect final net worth and tie behavior.
6. Disconnect or abort during a purchase or results dialog, check cleanup and
   a fresh match starts at 1500Z with no ownership.
7. Standalone rule assertions: from repository root, run
   `lua reference/economy_test.lua` with Lua 5.3+ if installed.

The native asynchronous dialogs, HUD, and multiplayer changes require ONB engine
testing. All balance values and the minimum player count live in config.lua.
