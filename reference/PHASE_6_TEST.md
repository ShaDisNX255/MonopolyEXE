# Phase 6 - Battle Chips (engine playtest)

## Rules
One held chip; one use per full player turn, including FullEnergy bonus rolls.
A chip reward offers to replace the held chip. During Invis (or if custom menus
are disabled), chip rewards become 100Z green / 250Z blue. Chip rewards are
20% of GMD, 30% of BMD. AntiDmg is 1% of blue chip rolls (0.3% of BMD).
AreaSteal is 4% of blue chip rolls (1.2% of BMD). See config.lua for weights.
No Fan, Repair or duplicate AreaGrab. Money removed by an attack disappears;
inability to pay full damage causes bankruptcy, exact payment to zero does not.

- Cannon 100Z, AirShot1 50Z +1 space, AirShot2 100Z +2 spaces,
  Thunder 50Z plus BugFrag dice restriction: choose a direction along the
  straightaway, stop at nearest occupied square and hit all opponents there.
  If sharing the attacker's tile, those opponents are the closest.
- Spreader 100Z hits every opponent on the entire selected straightaway once,
  including shared squares. Corners offer both adjacent straightaways.
- Sword 200Z hits an adjacent square, LongSword 200Z both squares in the
  chosen direction, MiniBomb 150Z exactly three spaces ahead (wrap permitted).
- Barrier reduces damage by 50Z one time and blocks pushback; Thunder's
  slowdown can still apply. AntiDmg blocks once and counters for 100Z.
  Invis blocks damage, push, and slow for two own-turn cycles, expires at
  start of the second subsequent turn. No chip acquisition while active.
  Only one defense at a time; replacement asks confirmation.
- NorthWind removes all other players' shields. FullCust is offered after
  rolling, before movement, with the same die modifier on mandatory reroll.
  AreaSteal is offered on landing on an opponent's property instead of rent;
  ownership transfers with upgrades, no price, no unowned property target.
- AirShot forced movement follows the chosen firing direction (forward or
  backward), animates stepwise and wraps at Start; only the destination
  owned by another player charges rent. No Start cash, Mystery Data, purchase
  or AreaSteal prompt, and no loss of victim turn.
- Empty offensive shots may be deliberately confirmed and consume the chip.

## Preview
Borrowed indicator PNG/TSX and temporary tile-object technique from
Template-Liberation-Missions (see attribution). No ezlibs imports. The tile
objects are excluded from other board players, created on cursor movement,
and removed on back/cancel/confirm/game cleanup. Base tile shows attack path,
second tile marks actual target squares. Camera centers on preview bounds.
No changes to ownership tiles. Preview and execution use the same pure plan.
Actual sprite geometry/exclusion and client behavior need engine verification.
No custom attack animations yet; camera shake, movement and shared result text
are used. The action waits for each participant to acknowledge its result.

## Targeted engine testing
To avoid depending on random drops, temporarily set in config.lua:
```lua
C.test_start_chips={[1]="Cannon",[2]="Barrier",[3]="Invis",[4]="Spreader"}
C.test_start_positions={[1]=2,[2]=4,[3]=4,[4]=5}
```
Values use registration seat, NOT shuffled turn order. Use different setups to
test each chip, no need to change the map. Restore both tables to {} afterward.
For a guaranteed MD chip reward, set the appropriate mystery reward pool to
{{kind="chip",weight=100}} and corresponding C.chip_rewards pool to
{{chip="AirShot2",weight=100}}, then restore original weights.

- Preview direction change and actual occupied squares; no-target shot consumes
  chip only after affirmative confirmation; Cancel restores camera and tiles.
- Cannon first occupied tile, shared tile hit twice, farther player untouched.
  Spreader whole row, including players behind the shooter; corner orientation.
- AirShot1/2 damage and push; final rent goes to owner; no intermediate rent,
  MD, purchase, or Start cash; victim still takes scheduled turn.
- Barrier 50Z reduction, no push, consumed; AntiDmg one counter; Invis prevents
  acquisition and hits for two cycles; NorthWind strips defenses.
- Single slot/replacement, one use per turn, FullEnergy doesn't refresh use,
  FullCust reroll and same modifier, AreaSteal preserves development.
- Damage and forced rent bankruptcy; cleanup on disconnect during aim, attack,
  forced movement and message; all indicators/HUDs cleared; new game resets.
- Standalone rules: lua reference/chips_test.lua.

## Final visual and movement refinements

All 29 original engine checks reported passing. Seat labels P1/P2/P3/P4
now use red/green/blue/pink HUD tints respectively, paired with the same
ownership GIDs. Dark shadows and other HUD colors remain unchanged.

AirShot1/2 push in the selected firing direction, including targets sharing
the shooter's tile. Test P1 on space 4, P2 on space 2 with AirShot1 or AirShot2
firing backward: P2 ends on 1 or 20 respectively. No Start reward, no
intermediate rent. With AirShot2 on a target at space 1, backward ends at 19.
Test forward pushes, defensive blocking and regular forward dice movement too.
Standalone tests now cover signed push results and wrapping. No balance changes.
