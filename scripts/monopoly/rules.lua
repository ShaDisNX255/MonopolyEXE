-- Lobby rule guide. Topic text describes the current rules rather than
-- traditional Monopoly rules that are not implemented in MonopolyEXE.
local R={}
R.topics={
    {title="GETTING STARTED",pages={
        "Welcome to MonopolyEXE! Talk to the Mr. Prog to host or join a game for 2 to 4 players.",
        "Everyone must be ready. The host chooses 10, 15, 25 or unlimited rounds. Pick a virus and color before the match starts.",
        "If a match is already running, choose Spectate at the host Mr. Prog to watch. Press Cancel to return to the lobby. Spectators do not take turns.",
        "Everyone starts with 1500 Zenny. Turn order is random. On your turn, use the menu to roll, use a chip, manage properties or trade.",
    }},
    {title="MOVEMENT AND MONEY",pages={
        "Roll a die to advance 1 to 6 spaces. Passing START gives you 250 Zenny. Higsby's and Aster Land are Battle Chip shops. Landing on the grass corner gives a random free Battle Chip, with stronger chips being rarer.",
        "Your pre-roll decisions share one 60-second countdown. If you run out of time, you automatically roll. Property purchases and shop visits have their own timers.",
    }},
    {title="PROPERTIES",pages={
        "Land on an unowned property to buy it, if you have enough Zenny. If you decline or time out, it remains available.",
        "Land on another player's property and you must pay rent. Owning both properties of the same color doubles their base rent.",
        "Own a full color set to develop its properties through the Properties menu. Each upgrade costs half the property price, rounded up to 50Z.",
        "A Mr. Prog raises rent to three times base rent. A normal Navi raises it to four times. Existing developments stay with traded properties.",
    }},
    {title="TRADING",pages={
        "On your turn, use Trade to buy or sell a property, or exchange one property for another. You may add Zenny to a swap.",
        "Use left and right to set Zenny in steps of 50. Confirm the offer. The other player has 20 seconds to accept or decline while your turn timer pauses.",
    }},
    {title="MYSTERY DATA",pages={
        "Green and blue Mystery Data give Zenny, Battle Chips or special effects. Blue data generally has better rewards. Green data may be corrupted.",
        "HPMemory adds 2 to your next roll. BugFrag limits your next roll to 1 through 3. FullEnergy gives you another roll this turn.",
        "You can hold two Battle Chips. If your inventory is full, a free chip reward shows its artwork and effects first. Choose Yes to select a chip to replace, or No to keep your current chips. The blue Mystery Data changes position between completed turns.",
    }},
    {title="BATTLE CHIPS",pages={
        "Hold up to two Battle Chips but use only one per turn. Open Use Chip to see their artwork and effects. Attack chips make opponents lose Zenny, and some push or slow them. Check the marked tiles before confirming.",
        "Barrier absorbs up to 50Z of one attack and blocks its push. Invis protects you for the next two own-turn cycles, and reserves one chip slot while active. AntiDmg counters an attack for 100Z.",
        "NorthWind removes opponents' defenses. FullCust lets you reroll after rolling. AreaSteal can take an opponent's property instead of paying rent.",
        "Landing on a shop lets you buy one chip in 30 seconds. Trailing players get better stock based on net worth. Tied leaders get basic stock by default.",
        "Higsby's has a one-in-three chance per visit to offer one or two higher-tier chips to any player. Trailing players get 50Z off those chips. Aster Land keeps standard stock and prices.",
        "Buying fills a free chip slot or lets you replace one if both are full. While Invis is active, you may buy or receive chips in the other slot, or replace the chip held there. The active Invis slot cannot be replaced. Forced movement does not open shops or grant START, Mystery Data or grass-corner rewards. If pushed onto an opponent's property, you must pay rent.",
    }},
    {title="WINNING AND LEAVING",pages={
        "Bankrupt players are eliminated and their properties return to the bank. If the match continues, they are asked whether to spectate or return to the lobby. Spectators can press Cancel to leave. With two players left, bankruptcy ends the match. In a limited-round match, reaching the chosen round limit ends the game and the highest net worth among survivors wins. In unlimited mode, there is no round limit: the last remaining player wins.",
        "Net worth includes cash, property purchase prices and development investments. Equal net worth can result in a tie.",
        "If a player disconnects, the match pauses for up to 60 seconds while they reconnect. A player who fails to return forfeits and their properties return to the bank.",
        "You can forfeit from your turn menu. If only one player remains, that player wins. Please do not leave a match just because you are losing!",
    }},
}
return R
