# UI polish pass

No new assets, economy changes, deadlines, or dice RNG changes.
- START GAME green only when enabled (previous commit).
- Shop prices green if affordable and red if not, both list and profile.
- Opponent HUD: two-second signed net cash change since previous refresh;
  red loss, mint gain. No indicator on initial draw or reconnect baseline.
  A gold TURN label beside the active opponent's virus marks their turn.
  Updates cached and transient lifetime uses server tick; pause freezes it.
- Property purchase completing a color pair has green header and explanation,
  previews doubled base rent, and green completion notice. No change to price.
- Trade GET green, GIVE orange, including split cash lines; property camera
  previews unchanged.
- Countdown alternates warm red and pale amber every half second at <=5s,
  remains legible, no additional audio or timer resets.
- Empty target rows and confirmation warning red; still legal to confirm.
- Normal die face 1 red, 6 green, settled result label likewise; special
  modifier face tint preserved, label reflects actual die, not modified total.
  Reconnect restores same settled result and color.

## Test on client
1. Ready/unready, third player joins, start enabled color changes.
2. Shop affordable and unaffordable prices, both panes, same prices.
3. Cash gains/losses from START, rent, chip, trade, shop; after 2s no stale
   delta, no false gain at initial draw/reconnect, no HUD overlaps in 4P.
4. Gold active opponent marker follows turn and disappears on results.
5. Buy second property in pair vs unrelated property, decline and timeout.
6. Review cash/property trade from recipient perspective, confirm/cancel.
7. Timer pulse stops on expiration/pause; existing time budget unchanged.
8. No-target chip still selectable; normal and special dice face 1/6;
   FullCust reroll and HPMemory total, pause/reconnect, finish and replay.

Mock scripts: reference/lobby_view_test.lua, reference/dice_view_test.lua,
reference/opponent_hud_polish_test.lua. Visual integration requires client.
