# Phase 8
Install the separate 11 preview PNGs at repository root. Barrier, Invis and AreaSteal are copied from WCity. All names case sensitive.
- Pre-roll active-player confirmations share 60s. Short notices and recipient trade deadline still expire independently; HUD shows turn budget in question phase. Movement and chip effects pause budget. Post-roll decisions retain own timers.
- Opponent HUD: exact native virus previews, seat color, cash, stacked bottom left. Cached values; clear on disconnect/forfeit/end, redraw on reconnect. Menus overlay HUD.
- Normal landing at 11 (Higsby's) or 16 (Aster Land) opens a shop; 6 is neutral. No corner NPCs. Base inventory/prices rank by net worth; tied leaders basic, trailing middle, last all. Higsby's has a 1/3 chance per visit of one or two distinct higher-tier selections; trailing visitors get 50Z off those selections. Aster Land always uses normal stock/prices. One purchase per visit, replacement confirmation, Invis blocks buying, chip_used retained. 30s shared browse and confirm; timeout exits without charge.
- Reconnect suspends existing menu and deadline.
## Test
1. Two and four players; Beetank, wave 1 and wave 2 previews; verify cash changes and HUD bounds.
2. Chip/develop/trade confirm no timer jumps; auto roll at zero; recipient 20s deadline remains.
3. Green corner no shop; both named stores, all 14 previews/descriptions, affordability, replacement, cancel/back/timeout, one purchase per visit. Verify Higsby's chance, 1 or 2 distinct selections, discounts only for trailing visitors, no stock/price rerolls on cancel or reconnect, and Aster Land unaffected.
4. Ties, ranks, net worth vs cash; forced push no shop, Invis blocks buy.
5. Reconnect browse/confirm, forfeits, clean second match, shop profile alignment and bottom-right price.
6. Run reference/timed_dialog_test.lua and reference/shops_test.lua.

Profile panel now 2.5x native scale (25% larger than 2x); chip art centered in its well; title aligned to header; price right-aligned at bottom. Shop list reduced from 1.75x to 1.6x to fit both panels.
