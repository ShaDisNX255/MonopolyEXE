# Spectator choice and late arrivals
- On elimination in a continuing match, the player receives BANKRUPT with
  property release explanation and a YES/NO choice. YES follows the match;
  NO, Cancel or a 30-second timeout returns to the lobby.
- The choice is a separate menu, not a shared turn deadline. Remaining
  players continue immediately. Pending offers do not receive dice overlays.
- Live TABLE 1 lobby lists active seat names, current round and match status.
  SPECTATE is available once the board is ready, including a paused match,
  but not in virus selection, transfers or results. Guests do not take seats.
  A current player's stable secret cannot enter as a guest.
- Guests use the original lobby location for return. They receive existing
  camera/HUD and current dice view, and Cancel still leaves.
- Pending offers/transfers are cleaned up on match end; spectators do not
  delay results, turn rotation or reconnect.

Run lua reference/spectator_offer_test.lua. Live cases: bankruptcy from rent
or chips, yes/no/cancel/timeout, other players continuing during the choice,
match ending during choice, guest joins while rolling/moving/paused, guest
disconnect/cancel, match ending during transfer, reconnect identity rejected
from spectator entry, two-player bankruptcy unchanged.
