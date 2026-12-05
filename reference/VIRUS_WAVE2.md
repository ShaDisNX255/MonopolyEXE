# Wave 2 playable virus pack

Extract at MonopolyEXE repository root, alongside the existing virus pack.
Requires the Wave 2 roster/selector support from the corresponding development branch.
14 families, 84 variants; no gameplay-stat changes.
All 84 original PNGs are byte-identical. Original animation files are renamed
overworld.animation; only Zomon's animation is adjusted: eight rectangles
with x=-1 are clipped to x=0, width 35, originx 16 to retain alignment.
Wave 2 has its own preview atlas, preserving original IDLE_DL timing,
origins and flip flags. Wave 1 assets are not overwritten.
