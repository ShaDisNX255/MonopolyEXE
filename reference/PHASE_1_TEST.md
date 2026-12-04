# Phase 1 — Board movement and visual API tests

The first movement prototype passed the user's engine test except for the lobby
return position. Return now uses the player's exact pre-game lobby position and
direction. The original examples remain archived in reference/.

## Test procedure

1. Start the server normally, connect, and talk to the lobby Prog.
2. Choose YES, then check that a random Beetank appears at space 1 and your
   camera follows it. Your actual Navi remains on the Player_1 holding tile.
3. Look for a small 1500Z counter near the top-left. Answer YES if it appears.
   If it is missing, answer NO to request a fresh allocation after two seconds.
   Report whether the second attempt worked; either answer continues the test.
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
The HUD assets are provided on player_connect and allocated upon board arrival.
There is no documented asset-ready confirmation; the retry is a test, not a
guaranteed solution. No real player money is modified. No new maps or existing
assets/libraries were changed. The visual API behavior still requires engine
testing.

## HUD font assets

The temporary digit atlas has been replaced by the OpenNetBattle client font
atlas from ShaDisNX255/OpenNetBattle, android branch, at
`BattleNetwork/resources/fonts/fonts.png` and `fonts.animation`.
The PNG is identical to the source; the animation file only omits the original
editor-specific absolute imagePath. All original glyph states are retained.
The HUD uses `THICK_` glyphs at 2x scale. The earlier preload, reallocation,
and cleanup tests are unchanged. No real player money is modified.
