# Table 2 — Phase 1 visual lab

This is a **private development-only mode**, not a second playable board yet.
The default lobby and Table 1 remain active when the flag is disabled. The
edited `areas/table2.tmx` is unchanged.

## Start

On the `table2-map` branch, change
`scripts/monopoly/table2_test_config.lua` to:

```lua
return {enabled=true, initial_players=6}
```

Start the server as usual and connect one ONB client. The first tester is
transferred from the normal starting map to Table 2, with up to five simulated
opponents. Extra logins are not added to the test. The test deliberately
bypasses public lobby/game logic. Keep the normal default map (including its
home warp). Do not enable this flag on a public server.

## Controls

Use the normal menu arrows and Confirm. Cancel or HIDE MENU hides the menu;
Confirm reopens it. After a visual preview the menu hides automatically.

| Control | What to verify |
| --- | --- |
| PLAYERS | Cycles 6 → 2 → 3 → 4 → 5 → 6, resetting the scenario each time. The HUD should shrink only at 5/6. |
| TEST PIECE | Select any seat and focus the camera on it. |
| ROLL DICE / FORCE ROLL | Real tick-based dice animation plus clockwise movement around the 30 spaces, including wraparound. |
| SET POSITION | Move the selected virus directly to any numbered square. |
| GROUP VIRUSES / SPREAD VIRUSES | Shared-panel positioning and recentering when separated. |
| OWNERSHIP DEMO / CLEAR OWNERSHIP | Color all properties by group/seat, or restore their original tiles. |
| BUY CURRENT / DEVELOP CURRENT | Try an actual property purchase or a development for the selected seat. A development requires a full set, money, and a free upgrade level. |
| GIVE CHIP / DAMAGE 100Z | Adjust inventory or cash and verify the HUD; giving to a full inventory replaces slot 1. |
| FULL SYNCHRO | Toggle the experimental counter-reveal effect on the selected virus, then move it with a roll or position change. |
| CONVEYOR 4 / CONVEYOR 23 | Cycle green, red, purple marker tiles using the tile API. |
| SHUFFLE DATA | Relocate the blue Mystery Data using the object API. |
| EVENT PREVIEW | Direct position selection limited to special spaces, for camera/asset inspection. |
| SPECTATOR HUD | Switch the real client between P1 and the six-seat read-only HUD preview. |
| RESET / EXIT LAB | Restore board tiles, remove pieces/developments/effects, and reset or return to the original lobby position. Reconnect to start again after exiting. |

The lab starts with 2,500Z per seat as provisional balance. The board
metadata also specifies a 350Z lap wage; rolls in the lab are **visual only** —
they don't grant wages, chips, rewards, charge rent, or resolve landing events.
Conveyor and warp travel, new chip mechanics, combat triggers, actual
Full Synchro damage, six-client matchmaking and turn logic will be implemented
in later phases. The counter-reveal effect is a visual experiment; report
any animation, layering, camera, or sprite-retention problems.

Set `enabled=false` and restart to return to ordinary Table 1.
