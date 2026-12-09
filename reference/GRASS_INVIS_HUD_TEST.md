# Spectator branch follow-up: grass reward, Invis and HUD previews

- Invis continues to block Mystery Data chip rewards (existing cash substitute),
  but does not block shopping or the dedicated free chip from grass space 6.
  No change to damage immunity, duration, shop prices, or one use per turn.
- Grass: exactly one random chip on a normal landing; 70% basic / 24% mid /
  6% high. All 14 chips are possible. Empty slots fill automatically, full
  inventories use the existing replacement menu; cancel keeps both old chips.
  Passing or being pushed onto grass does not grant a reward. No new assets.
- Opponent preview IDs now include atlas/state (or escaped overworld paths)
  instead of being reused across different textures at the same seat. Explicit
  asset provision before allocation, and a one-second retry for reported
  allocation/draw failures. No extra redraws once successful.
- All 116 Wave 1 and 84 Wave 2 preview state references match the committed
  animation definitions. The six Beetank variants use their own OW textures.
  Actual client rendering still needs verification.

## Playtest
1. Activate Invis as only held chip, then land on either shop. Buy Cannon;
   shield remains active, no second use this turn. Repeat with full inventory.
2. Land on grass with 0/1/2 chips. Accept replacement, cancel, timeout, reconnect
   during replacement. Verify no extra money cost and no reward on pass/push.
3. Start multiple matches without restarting the client; switch virus selections
   across Beetank, Wave 1 and Wave 2 in the same seats. Check all HUD previews,
   including spectators, and after a reconnect. Watch for Opponent HUD errors.

Pure/mock tests: chips_test.lua, shops_test.lua, opponent_hud_polish_test.lua.
