# Phase 9 multiplayer refinements

- Bankruptcy: with 3+ active players, eliminate bankrupt seats at a committed action boundary; restore original property tiles and clear development bots/levels; return eliminated clients to lobby and retain names in results. With two active players, bankruptcy ends the match. If all remaining players go bankrupt together, draw.
- Recovery: exact cached Net.get_player_secret match only, never PID/name fallback. Join candidates retry secret lookup on ticks; authenticated rejoin transfer retried if still in lobby, with minimum 15s grace once per disconnect. Logs show no-match/unavailable identity, transfer requests/retries, completion, without secrets. Changed identities cannot reclaim a seat. Memory-only, no restart recovery.
- Trade: proposer budget frozen and visible during recipient's independent 20s countdown; others see TRADE timer. Normal turn resumes after decision.
- Two slots, duplicates allowed, one use per normal turn including FullEnergy. Automatic FullCust/AreaSteal search both. MD/shop fills free slot; full inventory requires replacement selection. Decline preserves both. Shared shop budget maintained through replacement and confirmation. Inventory reuses existing art/profile without prices.
- Cached match names in rent, chip effects, trade, results, dice and reconnect pause. Existing uppercase ASCII renderer and short labels limit exact display of unsupported or very long names; HUD seat labels remain.

## Client regression scenarios
1. 4P/3P bankruptcy from rent, corrupted MD, chip attacks, counters and pushed rent: tiles and development NPCs reset, removed player returns to lobby, next surviving seat and round limit correct. Active attacker survives/resumes or is eliminated/skipped. Two active players retain immediate game over.
2. Disconnect during turn, selection, shop, trade and movement; same secret/new PID; reconnect twice and close to deadline; wrong secret rejected. Inspect logs without exposing secrets.
3. Trade accept/decline/timeout at 2s remaining; recipient has 20s, proposer keeps 2s. Reconnect during offer and verify no stale commit.
4. Receive/buy two different or identical chips; use one; replace either slot from MD/shop; cancel/timeout without charge. FullCust and AreaSteal in second slot. Invis still blocks receiving.
5. Actual names in trades, rent, attacks, dice and results; P1–P4 remain in HUD. Check inventory profile bounds.

Reference Lua tests: chips_test.lua, shops_test.lua, timed_dialog_test.lua,
recovery_test.lua. Engine integration requires client testing.
