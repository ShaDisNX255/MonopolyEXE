# Unlimited rounds
- Host cycles 10 -> 15 -> 25 -> UNLIMITED -> 10. Default is still 15.
- Unlimited uses numeric round_limit=0. Round completion checks share the
  rounds helper; the counter keeps increasing without a cap.
- Lobby and spectator progress/HUD say ROUND N NO LIMIT.
- Existing bankruptcy, forfeit, reconnect and spectator behavior is unchanged.
  Last solvent player wins. If everyone becomes bankrupt together, the
  existing draw handling remains. No change to timers or economy.
- Matches remain in memory only; server restarts do not preserve them.

## Regression
Run from repository root:
- lua reference/rounds_test.lua
- lua reference/lobby_view_test.lua
- lua reference/economy_test.lua
- lua reference/recovery_test.lua
- lua reference/spectator_offer_test.lua

Live tests: host cycles all options; guests see unlimited; reach past round
25; 4P -> 3P -> 2P -> winner via bankruptcy; forfeit to one remaining;
reconnect while unlimited; spectator joins and leaves; verify finite modes
still finish at their configured limit. No new assets.
