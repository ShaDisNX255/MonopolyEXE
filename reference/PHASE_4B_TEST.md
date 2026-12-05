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

## Phase 4B visual refinements

32/33 original checks passed. Remaining feedback was HUD contrast. THICK HUD
labels now use gold/cyan/mint tints and a dark one- or two-pixel shadow; cash
digits remain green gradient. Shadows have tracked glyph IDs and use the same
atlas, so cleanup removes them too.

Property rows use permanent color group tints, not player ownership colors.
All nonempty property lists use a compact right-side panel and a cursor-change
callback on initial selection and navigation. The browsing player's camera
stops tracking their virus and moves directly to the selected board point.
BACK highlight restores tracking. Property confirmation keeps its preview;
non-property lists, cancel/back and returning to the turn menu restore tracking.
Other players' cameras are unchanged. Game termination retains the existing
camera unlock/cleanup. The exact tints, compact panel and camera behavior need
visual engine testing. No economy rules changed.

## Recipient offer review

All 10 visual-refinement tests passed. The recipient now receives a compact
four-row native sprite menu rather than the yes/no question: GET (property
and/or cash), GIVE (property and/or cash), ACCEPT and DECLINE. Property-only
rows also show development level. Mixed property/cash rows list both items.
Rows are colored by permanent property group. GET/GIVE are inspection-only:
Confirm on either does nothing; move the cursor to ACCEPT or DECLINE to submit.
Cancel declines. The selected property is previewed privately, including the
initial cursor position; cash and decision rows restore the active player's
camera. The proposer sees WAITING FOR P# on their HUD until the response.
A native question remains a fallback for server-side sprite failures. Both
participants' balances and ownership still change only on a valid acceptance.
No additional assets or dependencies. Test purchase, sale, swap and both cash
directions; check the recipient sees correct GET/GIVE, camera restore to the
active player, other spectators unaffected, confirm on inspection row, cancel,
and disconnect during review. No automatic offer timeout added.

## Named properties

All 11 recipient offer review checks passed. The 12 display names now live in
config.lua: ACDC 1/2 (2/3), SCILAB 1/2 (5/7), YOKA 1/2 (9/10), BEACH 1/2
(13/14), UNDERNET 1/2 (17/18), SECRET 1/2 (19/20). Names replace numeric labels
in property purchase, rent, development and trade UI. Server logs, ownership
keys and camera points keep their original numeric IDs. When a mixed trade
row would exceed the menu's 20-character limit, the cash appears on a separate
inspection row, so neither the name nor the amount is silently truncated.
No map, property price, rent, grouping or economy changes. Retest display names
and a long Undernet mixed trade with at least 1000Z, including scrolling to
Accept/Decline and cancellation.
