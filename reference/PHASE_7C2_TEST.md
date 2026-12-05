# Phase 7C-2 — Public beta preparation

## Changes
- Minimum 2 players. Test overrides remain empty; temporarily set min_players=1 only for local solo tests.
- Rules Navi uses Bot Spawn2 when present, otherwise an adjacent walkable tile. If neither is available, the live host menu offers HOW TO PLAY. Topics cover the actual game mechanics. No default.tmx changes in this branch.
- Disconnect pauses the match and closes all match menus. A private stable secret identifies the same seat on a new session id; it is never logged, transmitted to other players, or persisted. Rejoin must finish transferring to the holding point within 60 server-tick seconds. Each absent player has their own deadline. Timed UI, selection, movement, dice result, money, ownership, chip use and shields remain in memory. No restart persistence.
- On reconnect, restore HUD, camera, selection/dice view and pending menus; any queued confirmation must be entered again. Cosmetic rolling animation may restart, but RNG is not repeated. Turn/purchase/trade timers are frozen while waiting.
- On expiry or deliberate Forfeit Game, the player is disqualified, their owned properties/developments return to the bank, and their virus piece is removed. Seat colors and original turn order are retained. If only one player remains, they win. If a partner/target forfeits during pre-roll choices, cancel those choices and retain the remaining turn time. Committed chip damage stays applied; surviving forced movements finish, removed targets are skipped.
- Disconnect or leave after results begin retires only that player's acknowledgement. Other participants can continue reading their standings. No reconnect grace is needed for an already decided match.
- Dice sounds remain disabled.

## Engine checks
1. Two players minimum; host can't start alone; verify both rules Navi and topic navigation.
2. Reconnect the active and inactive player in turn menu, Zenny input, trade review, chip aim, chip confirmation, purchase, FullCust, Mystery Data, dice animation, normal movement and AirShot push. Verify no duplicated charge, roll, move, chip or reward; same seat/virus/ownership/cash and remaining time. Test pending Confirm on the disconnect tick.
3. Disconnect while choosing viruses, before and after confirming. Selected variants stay claimed and timer freezes. Check initial transfer and multiple absent players, different deadlines, second disconnect while rejoining.
4. Let a nonactive player time out in a 3+ player match: their color tiles/developments reset, turn order/round wrap skip seat, surviving match continues.
5. Let active player time out during a move, during a purchase and during chip push. Check committed damage retained and remaining valid pushes complete.
6. Let recipient time out from the match while reviewing trade, ensure no trade occurs. Reconnect after grace expired: cannot reclaim removed seat.
7. Two-player timeout and voluntary forfeit: remaining player wins; all pieces/menus/tiles clear and next match works. All disconnect: no game reserved forever.
8. Run lua reference/recovery_test.lua and existing regression tests. Mock coverage is not an ONB integration test.

9. Disconnect or leave while reading results; others continue viewing standings.
10. Additional mock coverage: menu suspend/resume under a different ID and stale Confirm; dice suspend/resume retaining the selected result; solo lobby disabled.
