# Phase 5 — Independent tables and shared Battle Chips

The normal lobby supports one independent lobby and match per physical table
(up to four players at Table 1 and six at Table 2 simultaneously). The separate **private development-only lab** is still available.
The edited `areas/table2.tmx` is unchanged. The lab has one actual client
controlling up to six simulated seats, not a six-client match.

## Phase 5 multiplayer test

Leave `scripts/monopoly/table2_test_config.lua` set to
`{enabled=false, initial_players=6}` and launch the normal server.
Talk to the lobby Mr. Prog. SELECT TABLE displays the live status of both
tables. Choose a table to host, join, change rounds, or spectate.
Each player can hold only one table reservation. Back returns to SELECT
TABLE; leave or cancel your existing lobby before joining the other table.

- Host both tables from two different clients. Ready players independently.
  Table 1 supports 2–4 players; Table 2 supports 2–6. Choose different round
  limits and start both matches without waiting for either one to finish.
- Confirm both virus selectors work at once (the same virus variant is
  allowed on different boards). Roll both dice at the same time, use shops
  and chips, develop and trade property. Check both turn timers progress
  independently, and neither board's camera follows the other.
- Inspect chip aim directions, properties to develop/trade, and the
  recipient's GET/GIVE rows: highlights should be private and removed on
  cancel/use. Check that clearing one table's previews leaves the other.
- Both tables use the expanded chip catalog, basic/rare chip reward pools
  from grass/Mystery Data, specialized shop inventories, same-panel
  collision attacks (when the chip has not already been used that turn),
  QuickGauge and two-die FullCust. Higsby's focuses on damage; Astro Land
  on utility plus Cannon, MiniBomb and AirShot. Both tables use their own
  native shop locations and chip ranges.
- Check FullCust's second result and arithmetic appear only when the second
  die settles. Test collision attacks against multiple occupants on both
  tables; AirShot's forced movement must not trigger a collision attack.
- Table 1 retains 20 spaces, 1500Z starting balance, 250Z cash-only lap
  reward, original property prices, and its four-seat cap. It has no warp,
  conveyor or Full Synchro panels.
- Table 2 retains 30 spaces, 2500Z starting balance, 350Z and basic chip at
  Jack-In on eligible crossings, warps, conveyors and Full Synchro panels.
- Spectate each board independently. Disconnect/reconnect during an active
  turn/preview and check the other board continues. Verify bankruptcy,
  forfeit and cleanup affect only the selected board. End and restart one
  table while the other is still playing, then repeat in reverse.

## Start the optional private lab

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
  The animation now uses the player's supplied corrected file verbatim,
  including complete directional animation frames. The actual client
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
| ROLL DICE / FORCE ROLL | Normal or deterministic movement with actual special-space landing resolution. Forced rolls ignore and consume pending Mystery Data modifiers, but retain chip effects. |
| SET POSITION / EVENT PREVIEW | Visual-only debug placement, without triggering events or rewards. Use TRIGGER EVENT instead for actual events. |
| GROUP / SPREAD VIRUSES | Test shared-panel positioning and recentering. |
| OWNERSHIP DEMO / CLEAR OWNERSHIP | Preview or restore all ownership tiles. |
| BUY / DEVELOP CURRENT | Manually purchase or develop selected property; development validates full set, funds and level. |
| GIVE CHIP | Debug inventory assignment; if full, replace slot 1. |
| USE CHIP | Expanded damaging, defense and utility chips; artwork and descriptions. |
| NEW TURN | Reset the selected seat's chip-use budget; ordinary rolls begin a new turn unless the seat already used a chip before rolling. |
| FULL SYNCHRO | Manually toggle the selected virus's buff/effect. |
| CONVEYOR 4 / CONVEYOR 23 / SHUFFLE CONVEYORS | Cycle or randomize marker tiles using the tile API. |
| SHUFFLE DATA | Relocate Blue Mystery Data using the object API. |
| DAMAGE 100Z | Debug cash change, not a battle-chip hit. |
| SPECTATOR HUD | Switch between P1 and the read-only spectator HUD preview. |
| RESET / EXIT LAB | Remove pieces/developments/effects, restore original map tiles, and reset or return to the origin lobby position. Reconnect after exiting. |

## Phase 3 chips and shops

All nine new artwork files are provided by the user, with the UFO preview
mapped to Catcher and the other unnamed image mapped to Jealousy.
Larger 64×56 previews are scaled to fit; the assets are untouched.

| Chip | Provisional behavior | Price / tier |
| --- | --- | --- |
| HiCannon | 200Z, Cannon targeting | 200Z / mid |
| M-Cannon | 300Z, Cannon targeting | 300Z / rare |
| WideSword | 150Z to both adjacent spaces | 150Z / basic |
| ShockWave | 100Z to everyone in the chosen straight direction to the next corner | 150Z / basic |
| DashAttack | Replaces roll, moves forward to next corner, 100Z per opponent on passed/destination panels; landing resolves normally | 200Z / mid |
| Roll | 150Z per closest opponent, including ties; user gains actual Zenny lost | 300Z / rare |
| Jealousy | Closest opponent(s), destroys all held inventory chips, 50Z per destroyed chip | 300Z / rare |
| Catcher | Choose a closest opponent with a chip; steal one random held chip | 200Z / mid |
| QuickGauge | +2 to next roll | 100Z / basic |
| FullCust | Two independent dice, added together on the next roll | 200Z / mid |

Jealousy does not destroy equipped defenses or abilities. Invis/AntiDmg
prevent destruction; Barrier reduces the Zenny damage. Catcher is a
non-damaging utility and steals from inventory only, not a defense.
For a collision, DashAttack can be used as a same-panel damaging chip
without moving again; all damaging chips respect the one-chip-use budget.
Roll/Jealousy use shortest circular board distance, so ties hit all closest
players. DashAttack applies damage to everyone on the planned path before
animating its movement. BugFrag restricts each FullCust die to 1–3;
HPMemory adds 2 once. Forced dice ignore the Mystery Data modifier but
still apply QuickGauge or the chosen two FullCust dice.

Higsby's (16) specializes in damage chips and retains occasional higher-tier
featured/discounted offers. Astro Land (24) specializes in tactical and
movement chips. AirShot, Cannon and MiniBomb appear in both. Rank-based catch-up stock is retained;
the leaders see basic stock, mid-ranked players see mid-tier, and last place
sees rare stock. Blue Mystery Data and grass can yield higher-tier new chips;
Jack-In rewards remain basic only, and green Mystery Data stays basic.
No existing Mystery Data cash/drop-kind probabilities were changed.

### Phase 3 quick tests

- GIVE CHIP, USE CHIP, and shop browsing show the supplied chip profiles.
- QuickGauge: give/use it, then FORCE ROLL 3; move 5 spaces.
- FullCust: give/use it, then FORCE ROLL 2 and FORCE SECOND DIE 4; watch both
  animations and move 6 spaces total.
- DashAttack: SET POSITION 29, place opponents on 30/1, give/use DashAttack;
  damage both, reach Jack-In, receive the eligible wage and basic chip.
- WideSword: set opponents one panel in each direction; use WideSword.
- ShockWave: group opponents ahead along the same side; watch all be hit.
- Roll: choose two equidistant foes, use Roll and verify actual Zenny transfer.
- Jealousy: give nearest opponent(s) chips; use Jealousy to destroy them.
- Catcher: give nearest opponent a chip, then use Catcher and select the
  target. Its consumed inventory slot makes room for the stolen chip.
- TRIGGER EVENT → 16 (Higsby's) or 24 (Astro Land) opens a real purchase menu;
  you may control a dummy seat to inspect trailing-player stock.
- TRIGGER EVENT → Mystery Data/grass checks the item-get cue/reward flow.
  BUY PROPERTY highlights YES, but Cancel/timeout still declines.

The lab retains the provisional 2,500Z starting balance. Normal landing
purchases, rent, Mystery Data, grass rewards, shops and AreaSteal are testable.
These mechanics now also run through the normal live match controller,
with turn rotation, bankruptcy elimination, trading and lobby board selection.
Both tables now share the expanded catalog, chip drop pools, specialized
shops, collision attacks and FullCust double dice; terrain, wages, lap chip
rewards and maximum seat counts remain board-specific.

For local regression checks (Lua 5.4), run from the repository root:

```sh
lua tests/table2_rules.lua
lua tests/table2_lab_mock.lua
lua tests/table2_match_mock.lua
```

Set `enabled=false` and restart to return to the normal board-selection lobby.
The Lua mock tests do not verify real client rendering or transport latency.
