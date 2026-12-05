# Phase 4A - Native menus

No net-games, Displayer or additional libraries are imported. The compact
menu2.png (135x75) and cursor.png (10x11) are copied from shadis_hp
assets/ui/menuAPI. The UI module uses direct native sprite allocation, drawing,
erasure and deallocation. Menu code follows WCity's selectable list and
virtual_input pattern with a small tick-based arming/selection delay instead
of os.clock. Menu text uses the existing font atlas and independent line IDs.

## Test
1. Host as before, then start. GAME LENGTH menu offers 10, 15, 25 ROUNDS and
   BACK. Move up/down, including wrapping at the ends; Confirm selects.
   Cancel/BACK closes the menu without starting or cancelling registration.
   Reopen and select the desired length. No accidental first selection.
2. Verify panel/cursor/title/rows alignment and readability at your client
   resolution. Native positions are pixels (WCity logical coordinates x2);
   the centered layout is x=105,y=85 on the 480x320 native canvas, panel
   scale 2, text scale 1.5.
3. Active player sees YOUR TURN with ROLL DICE and END GAME. Confirm Roll,
   dismiss native roll result, buy/pay rent as before. No menu overlaps
   native dialogue. Only active player sees the menu; spectators see HUD only.
4. End Game opens native confirmation; NO reopens menu, YES ends the match.
   Cancel on turn menu is intentionally ignored (not an accidental end).
5. Verify HUD remains visible throughout, with no stale menu glyphs or panels.
   Repeat with multiplayer, disconnect during an open turn menu, and restart.
6. Finish a short game normally; results, cleanup, economy and HUD still work.
7. Test slow/cold-cache client if feasible. Assets preloaded on player_join.
   If menu is not usable, set use_custom_menus=false in config.lua to fall
   back to Phase 3 native questions without changing game rules.

Only pressed inputs are handled (Move Up/Down or UI Up/Down, Confirm, Cancel).
No repeat/scrollbar/stack or full text layout engine; list supports >4 entries
through a simple visible window. Caller owns input locking; menu never unlocks
game input. Custom menu callbacks are invalidated on cleanup/disconnect.
Native sprite API calls can succeed even if client assets are missing, so
automatic fallback only covers server-side errors, not missing client visuals.
Native engine verification is still required.

## Optional standalone mock test

From the repository root, run `lua reference/menu_test.lua` with Lua 5.3+
installed. It checks pressed-only input, arming, disabled rows, scrolling,
selection delay, cancellation, stale callback invalidation and HUD isolation.
This mock does not verify actual client drawing or input delivery.

## Centering retest

All 25 original engine checks passed. Both GAME LENGTH and YOUR TURN share
one top-left origin, calculated from the scaled panel dimensions. Verify the
left/right and top/bottom margins match and that title, cursor and rows remain
aligned. The HUD, menu behavior and economy are unchanged.
