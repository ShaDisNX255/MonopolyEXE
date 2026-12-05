# Phase 4B - Property development and trading

## UI
Cash digits now use the existing GRADIENT_GREEN font, with THICK seat label,
Z suffix, turn and round text. No new font resources. Confirm digits align,
remain visible, and disappear at cleanup. Native menus still center.

## Development
Open PROPERTIES before rolling; list shows owned properties, level and current
rent. Select a property and confirm. Complete both properties in a color group
before upgrading; each property independently has levels 0, 1 (Mr. Prog), 2
(green Normal Navi, replacing the Prog). Each level costs half purchase price
(100,150,200,250,300,350Z); rents are 3x and 4x original base rent. A developed
property retains its level and rent if traded even when its color set breaks.
No additional upgrades until the owner has the complete set. Net worth includes
original purchase price plus development investment. All values provisional.
The NPC faces the property tile and uses its supplied mug for ordinary owned
property and rent landing dialogue. Bankruptcy ends immediately as before.
Test one property from every group where possible; NPC must occupy its Dev
point and cleanup must remove all NPCs. No need to land on a property to upgrade.

## Trading
Active player's TRADE menu selects another player, then buy, sell or swap.
Buy/sell chooses one property and cash; swap chooses one from each side and
optionally cash in either direction. Cash is entered with native prompt, positive
multiple of 50Z within payer balance. Both proposer and recipient confirm a
native summary. Decline or invalid offer changes nothing; successful trade
updates both balances and ownership tiles. Developed levels and bots remain
on their respective spaces. No auctions, counteroffers or multi-property deals.
Trade/upgrade can repeat before rolling; menus return to turn menu on Back,
Cancel or completed action. A trade does not consume a turn or change round.
Solo TRADE is disabled. Native fallback config disables these new actions.

## Test checklist
- HUD font, four turn options, scroll through >4 properties, cancel/back.
- Develop without full set (reject), with full set (charge correct amount),
  upgrade twice, reject third, reject insufficient funds, verify NPC placement.
- Rent x3/x4 and matching mug; no rent on own property; net worth includes costs.
- Buy for cash, sell for cash, straight swap, swap with money each direction.
- Decline at proposer or recipient, invalid amount and insufficient funds.
- Trade developed property: NPC remains, ownership color updates, rent retained,
  former owner's lost set loses doubled undeveloped rent; new owner cannot
  develop further without full set.
- Disconnect during menus or trade prompt; all HUDs, pieces, NPCs and ownership
  cleaned. Finish normal round limit, verify results, replay.
- Rules are provisional and not engine-tested by the author.
