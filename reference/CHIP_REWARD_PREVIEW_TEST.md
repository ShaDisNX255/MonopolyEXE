# Free chip reward preview

Branch: chip-reward-preview

When a grass-corner or Mystery Data chip reward arrives with no free
inventory slot, the player first sees a NEW CHIP menu. The incoming chip
name is on the left in green, and existing chip artwork/description stays
visible on the right for both YES and NO. No price is shown. NO is the
initial choice and timeout/cancel default.

YES opens REPLACE CHIP with a visible incoming-chip row and the existing
held-chip previews. The two stages have independent 20-second server-tick
deadlines (config.reward_offer_seconds and config.reward_replace_seconds).
Decline, Cancel, timeout, or an invalid/same-chip replacement keeps the
original inventory. Active Invis is listed as non-selectable and retains
its reserved slot. The free chip is chosen once, not rerolled on reconnect.

Free rewards with an empty slot still automatically fill it. Shop visits
keep the existing shared 30-second budget and purchase-confirmation flow;
their replacement menu gains the explicit incoming-chip row only.

Run: lua reference/reward_preview_test.lua

Live tests:
1. Full inventory, land on grass or find a chip in Mystery Data. Verify art
   and description are visible regardless of YES/NO cursor position.
2. Spend 19 seconds reading, select YES, verify a fresh 20-second deadline.
3. NO, Cancel, and timeout on either stage preserve both old chips.
4. Replace each held slot; verify just one reward and no Zenny charge.
5. Active Invis + one held chip: cannot select the active defense.
6. Disconnect/rejoin on either screen; same incoming reward, remaining
   deadline and cursor restored, no duplicate reward.
7. Shop replacement still shares the original visit countdown.
8. Check left/right panels on Android and desktop; no new assets required.
