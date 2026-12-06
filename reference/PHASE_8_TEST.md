# Phase 8
Install the separate 11 preview PNGs at repository root. Barrier, Invis and AreaSteal are copied from WCity. All names case sensitive.
- Pre-roll active-player confirmations share 60s. Short notices and recipient trade deadline still expire independently; HUD shows turn budget in question phase. Movement and chip effects pause budget. Post-roll decisions retain own timers.
- Opponent HUD: exact native virus previews, seat color, cash, stacked bottom left. Cached values; clear on disconnect/forfeit/end, redraw on reconnect. Menus overlay HUD.
- Normal landing at 6/11/16 opens shop. No corner NPCs; landing opens the shop directly. Same inventory/prices, rank by net worth; tied leaders basic, trailing middle, last all. One purchase per visit, replacement confirmation, Invis blocks buying, chip_used retained. 30s shared browse and confirm; timeout exits without charge.
- Reconnect suspends existing menu and deadline.
## Test
1. Two and four players; Beetank, wave 1 and wave 2 previews; verify cash changes and HUD bounds.
2. Chip/develop/trade confirm no timer jumps; auto roll at zero; recipient 20s deadline remains.
3. Each corner, all 14 previews/descriptions, affordability, replacement, cancel/back/timeout, one purchase per visit.
4. Ties, ranks, net worth vs cash; forced push no shop, Invis blocks buy.
5. Reconnect browse/confirm, forfeits, clean second match, shop profile alignment and bottom-right price.
6. Run reference/timed_dialog_test.lua and reference/shops_test.lua.

Profile panel now 2.5x native scale (25% larger than 2x); chip art centered in its well; title aligned to header; price right-aligned at bottom. Shop list reduced from 1.75x to 1.6x to fit both panels.
