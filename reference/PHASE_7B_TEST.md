# Phase 7B — Virus selection

Install the supplied MonopolyEXE-virus-assets.zip at the repository root
before testing. It contains assets/players, assets/ui/virus_previews.*
and scripts/monopoly/virus_pack.lua. It is separate from the GitHub branch
because the uploaded binary pack cannot be passed directly to the GitHub
connector. Without it only the six existing Beetank variants are available.
Commit the extracted files to the test branch before merging if desired.

WCity reference: lpets.lua LPets.show_sp_gauge_gain opens MenuAPI Type 7,
which draws the profile card and SP gauge. Reuse its card design, specifically
menu3.png (same card without the SP gauge) from WCity's menuAPI assets.
No MenuAPI, net-games or Displayer dependency. Imported preview atlas contains
cropped original IDLE_DL frames with original timing/origins/flip flags;
board PNGs and original animation bytes are retained, filenames normalized.
21 new virus families / 116 variants + Beetank 6 = 22 families / 122 variants.
KnightMettaur uses its own animation. No gameplay stat differences.

All players transfer to holding blocks first. After all arrivals, start shared
60s selection. Left/right change family, up/down change variant. Confirm
reserves exact texture and locks choice, other players see TAKEN. A taken
variant cannot be confirmed. Two different variants of same family are legal.
At timeout, confirm current choice if available, otherwise assign first
unclaimed variant. Start when all locked, preprovide selected assets, close
selection, spawn actual board pieces and begin normal game. Ownership colors
and randomized turn order unchanged. Timer uses tick delta, updates once
per displayed second. No custom turn/reconnect timer implemented yet.
Existing disconnect abort remains in place until separate reconnect milestone.

## Test
- Install pack, restart, join with two to four clients.
- Each player reaches holding block before selection opens.
- Left/right wraps families; up/down wraps variants; animation preview shows
  exact colors, including KnightMettaur; Beetank remains available.
- Both browse same variant; first Confirm wins, second cannot claim it.
- Confirm different variants of same family; confirmed player cannot change.
- Timeout assigns free variants, all confirmed starts immediately.
- Correct pieces on board; walk and directions; original ownership color;
  normal game, disconnect during selection, cleanup, replay.
- Check timer, text alignment, preview origin and asset loading in engine.
- lua reference/virus_roster_test.lua (pure rule test).
