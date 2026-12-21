# Table 2 — Phase 2 mechanics lab

This is a **private development-only mode**, not a second playable board yet.
The default lobby and Table 1 remain active when the flag is disabled.
The edited `areas/table2.tmx` is unchanged. The lab has one actual client
controlling up to six simulated seats, not a six-client match.

## Start

On the `table2-map` branch, change
`scripts/monopoly/table2_test_config.lua` to:

```lua
return {enabled=true, initial_players=6}
```

Start the server normally and connect one ONB client. The first tester is
transferred from the normal lobby to Table 2. Extra logins are not added.
Keep the normal default map (including its home warp). Do not enable this
flag on a public server.

## Phase 2 rules

- Green conveyors move forward 1–5 panels; red move backward 1–5;
  purple picks either direction. Both markers randomize at the completed
  turn boundary, so the colors remain valid throughout a landing chain.
- Warps choose a random property (owned or unowned). The forced warp
  test additionally permits Jack-In. Destination landing rules apply.
  A transport panel fires at most once in a landing chain, but a different
  transport panel can still activate.
- A clockwise dice crossing from 30 to 1 earns 350Z and a basic chip
  (the green reward pool). DashAttack's future movement source also
  qualifies. AirShot, conveyors, warps and debug placement cannot earn this
  reward, including landing directly on 1. A subsequent clockwise dice
  crossing counts even after the player went backwards past Jack-In.
  Cash and chips with free slots are granted without a modal; a full
  inventory shows the existing chip preview and replacement confirmation
  after movement. Declining the chip does not forfeit the wage.
- Landing on an occupied panel offers the mover one damaging chip, hitting
  every non-bankrupt opponent there. Range is ignored for that collision,
  but defense chips and the existing one-chip-per-turn rule still apply.
  AirShot displacement never offers a collision attack and only resolves
  forced rent if applicable, consistent with Table 1.
- Full Synchro doubles the damage of the next damaging chip, including
  every victim of a multi-target hit. The charge is spent on use even if
  no targets are hit. Getting hit for positive damage also removes the
  charge; fully blocked hits do not. Utility/defense chips do not consume it.
  The animation now includes the required directional states and has a
  provisional 10 pixel upward origin adjustment. The actual client
  rendering still needs verification.

## Quick test recipes

Use the usual menu arrows and Confirm. Cancel or HIDE MENU hides the lab menu;
Confirm reopens it. Most actions display a brief result or hide the menu for
inspection. LAST EVENTS keeps recent reports; the server console has the full log.

| Test | Actions |
| --- | --- |
| Normal Jack-In | SET POSITION → 30, FORCE ROLL → 1. Check wage and basic chip. Use GIVE CHIP first to test a full inventory (YES/replacement and NO). |
| Backward conveyor | FORCE CONVEYOR → 4 → BACKWARD 3 (lands on 1 without cash/chip), or BACKWARD 4 (lands on 30). Follow the latter with FORCE ROLL → 1 to earn the normal reward. |
| Warp directly to Start | FORCE WARP → 28 → 1 JACK IN. No reward. |
| Warp to owned/unowned property | OWNERSHIP DEMO or CLEAR OWNERSHIP, then FORCE WARP → either origin → property. Test rent/purchase. |
| Random transport | TRIGGER EVENT → 4, 6, 23 or 28; optionally cycle the conveyor marker before triggering it. |
| Six-player collision | Select P1, GIVE CHIP if needed, COLLISION SETUP, FORCE ROLL → 1, select a damaging chip. All five opponents should be hit. |
| Synchro collision | TRIGGER EVENT → 8 or 21, COLLISION SETUP, FORCE ROLL → 1, use Sword (400Z to each unshielded foe). Effect disappears. |
| Synchro hit taken | Select an opponent, toggle FULL SYNCHRO, then attack them with another seat. Verify the effect is removed only when damage gets through. |
| AirShot across Start | Place shooter at 29 and target at 30 with SET POSITION and TEST PIECE; select AirShot2 under USE CHIP and FORWARD. Target ends at 2 with no Jack-In reward or collision prompt. |
| Development | DEVELOP CURRENT on an unowned property or incomplete set to see the reason. OWNERSHIP DEMO → P1 → SET POSITION 2 → DEVELOP CURRENT to upgrade if affordable. |

## Other controls

| Control | Purpose |
| --- | --- |
| PLAYERS | Cycle 2–6 seats; reset scenario each time. Compact HUD only at 5/6. |
| TEST PIECE | Select any seat and track its virus. Dummy-seat decisions are shown on the real tester's client. |
| ROLL DICE / FORCE ROLL | Normal or deterministic movement with actual special-space landing resolution. Forced rolls ignore and consume pending roll modifiers. |
| SET POSITION / EVENT PREVIEW | Visual-only debug placement, without triggering events or rewards. Use TRIGGER EVENT instead for actual events. |
| GROUP / SPREAD VIRUSES | Test shared-panel positioning and recentering. |
| OWNERSHIP DEMO / CLEAR OWNERSHIP | Preview or restore all ownership tiles. |
| BUY / DEVELOP CURRENT | Manually purchase or develop selected property; development validates full set, funds and level. |
| GIVE CHIP | Debug inventory assignment; if full, replace slot 1. |
| USE CHIP | Existing damaging chips (board-aware ranges), defenses and NorthWind. The real launcher remains isolated from this lab. |
| NEW TURN | Reset the selected seat's chip-use budget; ordinary rolls begin a new turn unless the seat already used a chip before rolling. |
| FULL SYNCHRO | Manually toggle the selected virus's buff/effect. |
| CONVEYOR 4 / CONVEYOR 23 / SHUFFLE CONVEYORS | Cycle or randomize marker tiles using the tile API. |
| SHUFFLE DATA | Relocate Blue Mystery Data using the object API. |
| DAMAGE 100Z | Debug cash change, not a battle-chip hit. |
| SPECTATOR HUD | Switch between P1 and the read-only spectator HUD preview. |
| RESET / EXIT LAB | Remove pieces/developments/effects, restore original map tiles, and reset or return to the origin lobby position. Reconnect after exiting. |

The lab retains the provisional 2,500Z starting balance. Normal landing
purchases, rent, Mystery Data and grass rewards are also testable, but
shop interactions remain previews; FullCust and AreaSteal are not activated
in the test menu. Expanded chips, shop inventories, real DashAttack,
full six-client match/turn rules, trading and lobby board selection belong
to later phases. No normal Table 1 rules are switched to the Phase 2
mechanics.

For local regression checks (Lua 5.4), run from the repository root:

```sh
lua tests/table2_rules.lua
lua tests/table2_lab_mock.lua
```

Set `enabled=false` and restart to return to ordinary Table 1.
