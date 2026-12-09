# Bankruptcy spectators
- When bankruptcy leaves a match running, the eliminated connected player stays on Table1 as a read-only spectator. Original properties and development NPCs are released, and the eliminated piece is removed.
- The spectator roster is separate from players, turn order eligibility, standings, targeting, shops, trade, timed decisions and reconnect recovery. Spectator disconnections never pause the match.
- View active/forced movement, dice animation, round, timer, public balances and pause status. No private choice/confirmation menus.
- Cancel leaves after a short tick-based input arm. End of match automatically returns spectators to their original lobby position and reports the winner; no acknowledgement needed from spectators.
- Disconnecting ends spectator mode. No spectator rejoin or new lobby spectator entry in this change.
- Two active players retain original bankruptcy end condition.

## Playtest
1. 3P/4P bankruptcy; verify spectator camera, HUD, remaining turn order, released tiles and development NPCs.
2. Spectator sees next dice roll and AirShot forced movement; no purchase/trade/chip prompts.
3. Cancel during dice, pause, or other player's decision; no effect on match and no leaked sprites.
4. Spectator disconnect while others play; no pause. Active-player disconnect still pauses normally.
5. Round limit, final bankruptcy, forfeit/abort cleanup return spectators and clear camera/input locks. No spectator result acknowledgement delays completion.
6. 2P bankruptcy unchanged.

Run `lua reference/audience_test.lua` for roster separation; live ONB integration requires playtesting.
