# Phase 5 - Mystery Data

MD spaces 4,8,12,15 correspond to objects 34,35,36,37. Exactly one blue
and three green at match start; choose a different blue location between
completed player turns (not after individual rolls or on passing a tile).
No relocation after the final turn because results begin instead.
Landing, not passing, triggers "Accessing mystery data..." without mug,
then a reward message. Reward drawn from the color at landing.

## Provisional reward pool (weights total 100 per color)

Green: 50Z 20%, 100Z 25%, 150Z 20%, HPMemory 10%, FullEnergy 5%,
BugFrag 10%, corrupted -50Z 5%, corrupted -100Z 5%.
Blue: 200Z 25%, 250Z 25%, 300Z 25%, HPMemory 15%, FullEnergy 10%.
Blue has no negative rewards. Future chips and encounters not implemented.
All cash is match cash. HPMemory adds 2 to next roll (3-8), BugFrag
limits next roll to 1-3. Only one pending modifier; latest replaces previous.
Modifier is shown on HUD and consumed only when rolling, not on opening
menus. FullEnergy gives another roll in the SAME turn, no round advance,
no player rotation, no blue relocation. Extra roll can earn another
FullEnergy; no artificial chain cap. Property/trade actions remain available.
Corrupted data deducts up to available cash; failure to pay full penalty
causes bankruptcy, exact payment to zero does not. No reward on corners.

## Engine test
- Confirm one blue, three green; blue changes once at turn boundary.
- Pass a data tile without landing: no reward. Land: access and reward text.
- Green/blue reward amounts and negative outcomes; balance and HUD update.
- HPMemory next roll 3-8, BugFrag next roll 1-3; modifier consumed once.
- FullEnergy: same active player, same round, same blue location, no rotation;
  after extra roll completes, exactly one relocation/turn advance.
- Test solo and multiplayer, normal property/trade/development after a reward,
  passing Start during modified/extra rolls, end on final round and bankruptcy.
- Disconnect during access/reward; reset board/HUD/modifiers and restart.
- For targeted testing temporarily replace a pool with one entry of weight 100
  (restore config before release), e.g. {kind="fullenergy",weight=100}.
- Standalone rules: lua reference/mystery_test.lua (not engine integration).

## Reward reveal sound

The exact `sfx/item_get.ogg` asset from Keristero/ezlibs-assets (Git blob
60e6f40c16490316acf8d9daf2aac3f1c50fedbb) is copied to `assets/sfx/item_get.ogg`.
Preloaded on player_join; played with Net.play_sound_for_player immediately
before revealing each Mystery Data reward, including corrupted data. No ezlibs
runtime dependency. Test that the sound occurs once per reward, not on the
access message or passing a data tile, and is heard only by the recipient.
