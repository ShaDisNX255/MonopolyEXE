# Phase 1 — Board movement and visual API tests

The first movement prototype passed the user's engine test except for the lobby
return position. Return now uses the player's exact pre-game lobby position and
direction. The original examples remain archived in reference/.

## Test procedure

1. Start the server normally, connect, and talk to the lobby Prog.
2. Choose YES, then check that a random Beetank appears at space 1 and your
   camera follows it. Your actual Navi remains on the Player_1 holding tile.
3. Look for a small 1500Z counter near the top-left. The temporary visibility
   and reallocation questions have been removed after the successful engine test.
   The first roll question should appear immediately after board setup.
4. Roll as before. Every landing adds a dummy 50Z to the test HUD, and the blue
   Mystery Data moves to a different one of the four Mystery Data objects.
5. On property landings the walkable tile cycles red, green, blue, pink across
   successive property landings. The adjacent property group tile is untouched.
   There is no real property ownership or economy yet.
6. Choose NO at the roll prompt. Check that you return to your original lobby
   position, the HUD and bot disappear and normal camera and movement resume.
7. Start a second test: the board should have reset to neutral ownership and
   the HUD to 1500Z. Only one of the four Mystery Data should be blue again.
8. Optionally disconnect mid-test and reconnect to check cleanup and availability.
   Try a cold client cache or slow connection if practical to test sprite loading.

Visual diagnostics use the native tile, object and sprite APIs; failures are
logged and do not deliberately stop movement. The script restores modified
tiles and Mystery Data from their original server values on exit/disconnect.
The HUD assets are provided on player_join and allocated upon board arrival.
There is no documented asset-ready confirmation. Cold-cache/slow-connection
recovery has not been verified. No real player money is modified. No new maps or
existing assets/libraries were changed.

## HUD font assets

The temporary digit atlas has been replaced by the OpenNetBattle client font
atlas from ShaDisNX255/OpenNetBattle, android branch, at
`BattleNetwork/resources/fonts/fonts.png` and `fonts.animation`.
The PNG is identical to the source; the animation file only omits the original
editor-specific absolute imagePath. All original glyph states are retained.
The HUD uses `THICK_` glyphs at 2x scale. No real player money is modified.

## Final cleanup retest

The first visual test passed except that the HUD remained visible in the lobby;
bot removal was not directly visible to the tester. HUD cleanup now explicitly
erases each drawn glyph object before deallocating the shared font atlas.
Check that the HUD disappears on return to the lobby, and that a second game
shows exactly one counter. Check the console for:

- `HUD erase calls: 5/5; atlas deallocation call: true` (for a five-character counter).
- `Piece <id> still exists: false; Table1 bots remaining: 0` on exit or disconnect.

The HUD log reports successful API calls, not proof of client-side erasure.
Repeat with a disconnect during a game and reconnect. The remaining bot count
should be zero after cleanup, and the new session should have just one piece.
