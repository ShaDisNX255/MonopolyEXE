# Phase 2 — Multiplayer foundation

One shared Table1 supports 1–4 players. MIN_PLAYERS in scripts/main.lua is 1
for local solo testing and can be set to 2 for release. No economy yet.

## Lobby
- First player talks to the Prog and answers YES to host. Host is ready by
  default, then dismisses the confirmation. Talk again to start.
- Guests talk to the Prog, accept joining and answer the ready question.
  Guests can talk again to change readiness or leave. Host sees the counts.
- Host may start only when all registered players are ready, in the lobby,
  and not interacting with a widget. Host NO on start opens a cancel prompt.
- Host disconnect before start passes host status to the earliest remaining
  registrant. Cancellation clears the lobby; stale replies are ignored.
- Only one lobby/match at a time. A full or active table rejects other players.

## Gameplay
- Registration order assigns P1 red, P2 green, P3 blue, P4 pink. Randomized
  turn order is independent of seat assignment. Unique random Beetank textures.
- Actual Navis transfer to holding markers 38, 39, 41, 42. All players must
  arrive before the first turn. Pieces are centered whenever alone on a tile.
  Shared tiles use the previous per-seat offsets; stationary pieces reflow
  on departure/arrival of another piece, including intermediate dice steps.
- Everyone follows the active virus. Only active player receives the roll
  dialogue and result. Everyone sees their own P# 1500Z and turn label.
- Each landing increments only the active player's dummy counter by 50Z.
  Property tiles change to that player's color (not real purchases);
  one blue Mystery Data moves on every completed turn.
- NO on any active player's roll prompt ends the entire test. Any participant
  disconnecting mid-match also ends it for everyone. Board and HUD reset;
  bots removed; connected participants return to their original lobby spots.
  No actual Zenny, rent, or persistence.

## Test checklist
1. Solo: host then interact again to start. Confirm movement, HUD, NO return.
2. Two players: host creates, guest joins but answers NO to ready; host cannot
   start. Guest talks again, marks ready, host starts.
3. Check distinct pieces, correct holding slots, shared camera, active-only
   dialog, independent positions, correct seat color and independent counters.
4. Complete multiple turns, including corners and 20 -> 1; order repeats.
5. Try 3/4 players if available, fifth cannot join. Check overlap/visibility.
6. NO from active player: all return, all HUD glyphs gone, zero Table1 bots.
7. Disconnect active player and separately a waiting player; remaining players
   should return, with no leftover HUD/bot/board state. Test while a roll
   dialogue is open: native widget behavior during forced transfer requires
   engine validation; report if a textbox remains open after return.
8. Test guest leaving, host cancelling or disconnecting before start, and
   starting again after cleanup. Try repeated games without reconnect.
9. If possible, test slow loading and first-time font assets (player_join).

Logs include player seats, textures, turn order, roll/landing, board color,
HUD erase calls and remaining bots. The font module retains the explicit
glyph erasure proven in Phase 1. The new multiplayer paths are not engine tested.

## Phase 2 polish retest

All 28 original checklist items passed in the user's engine tests. Two visual
refinements follow: occupancy-dependent offsets and removal of the extra empty
animation frames in THICK_9 and THICK_A in the server font copy. Test centered
pieces on separate tiles, shared tiles, and the last remaining piece recentering
when others leave. Check the counter at 1900Z or 1950Z (8 or 9 completed turns
for that player), and the A when future HUD text uses that character. The
PNG and other glyph definitions are unchanged. No lobby or turn rules changed.
