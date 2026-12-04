# Phase 1 — Board movement prototype

This branch is a single-player engine test. The original examples and engine tests
are preserved in `reference/` so the server does not auto-run them. The original
libraries and all maps/assets are untouched. Archived examples retain their
original require paths and are reference material, not runnable entry points.

## Test procedure

1. Start the server normally. Look for the Phase 1 ready message in the console.
2. Connect and interact with the lobby Mr. Prog. Choose YES.
3. Confirm your real Navi is moved to the Player_1 holding point on Table1 and
   remains input-locked.
4. Confirm a randomly chosen Beetank is at space 1 and the camera follows it.
5. Choose YES to roll, dismiss the result message, and watch the piece move
   through the numbered points. Check corner direction and the 20 -> 1 wrap.
6. At the next roll prompt choose NO. Confirm the bot is removed, the player
   returns to the lobby, and normal camera and movement are restored.
7. Repeat to verify a fresh session and random texture. Disconnect mid-test and
   reconnect to confirm the table becomes available again.

Only one player can use Table1 at a time. Movement is tick-driven and each space
takes approximately 0.4 seconds. The real player holding point is object 38
in the current Table1 map; the board positions are read by name using Net.
No custom sprites, economy, property rules, encounters, or multiplayer lobby
are included. Camera tracking, transfer event timing and automatic walking
animation need in-engine validation. If a transfer stalls for 60 seconds,
the test releases its reservation and unlocks the player's input/camera.

Report console errors and which step failed during testing.
