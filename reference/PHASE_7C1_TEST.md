# Phase 7C-1 — Decision deadlines

All in-match blocking native messages/questions/prompts have been replaced by
server-owned, dismissible sprite menus. The documented native API has no
textbox-close call. Lobby legacy native prompts remain outside match timers.
No native fallback for timed decisions: if drawing fails use safe default.
The Config.use_custom_menus=false flag still controls the legacy lobby and
existing chip reward fallback, but in-match decisions now always use menus.

- 60s shared pre-roll decision budget, no reset from submenus or chip use.
  Count trade review within this budget; shorter of trade 20s and remaining
  turn time wins. FullEnergy bonus roll starts a fresh budget, does not reset
  chip usage. Pause budget for actual chip effects/movement/result notices.
- Purchase 15s declines; chip replacement/FullCust/AreaSteal/development/
  chip use/end-game confirmations 15s defaults NO. AreaSteal default pays rent.
- Trade review 20s defaults decline; turn expiry cancels both participants'
  UI and restores cameras before rolling. Cash entry is a compact live
  amount selector: left/right subtract/add 50Z, up/down select Confirm/Back.
  Starts at 50Z and clamps to the payer's available balance rounded down
  to a multiple of 50. Confirm opens the existing offer review flow.
  Test both input aliases, limits, cursor preservation and timeout cleanup.
- Informational menus auto-continue after 8s per page, including simultaneous
  attack results. Long messages use tall panels or pages; short ones compact.
  Native textbox mugs are temporarily absent in gameplay notices.
- Turn timeout retires decision epoch, clears all pending menu actions and
  preview markers, restores camera, rolls exactly once. Per-dialog identity
  token retired before callbacks. Tick timeouts run before Menu.tick.
- HUD TIME nS visible to everyone, white/yellow <=20/red <=10, updates once
  per displayed second; shows shortest active deadline. Hidden during movement
  without a pending decision. No os.clock. No reconnect changes yet.
- Match finish clears timed windows before returning participants.

## Regression checks
Use config.lua to lower durations temporarily, then restore normal defaults.
1. Let turn expire on turn menu, property list, development confirmation,
   trade amount entry, chip targeting/confirmation, end confirmation.
   Auto-roll once, no transaction or chip use from late input, camera restored.
2. Offer trade, let recipient timeout; both menus restore, no cash/owner change.
   Offer again near end of turn; proposer auto-roll, recipient menu disappears,
   late Confirm cannot accept. Check successful trades with cash as before.
3. Purchase, chip replacement, FullCust and AreaSteal timeout defaults and
   successful choices; no double charges. Test Confirm near deadline.
4. Ignore notices (including chip results on other clients); play continues.
   Test multi-page text, rent, Mystery Data, FullEnergy and game results.
5. HUD timing/colors/no spinner, no timer reset from submenu or chip action,
   regular movement unaffected, no stale menus on disconnect or replay.
6. Standalone lua reference/timed_dialog_test.lua.
