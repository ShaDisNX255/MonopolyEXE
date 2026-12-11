-- lua reference/audience_test.lua
local A=require("scripts/monopoly/audience")
local R=require("scripts/monopoly/recovery")
local E=require("scripts/monopoly/economy")
local p,q,r={player_id="a",seat=1},{player_id="b",seat=2},{player_id="c",seat=3}
local g={players={p,q,r},order={p,q,r},turn=1}
E.begin(g)
q.bankrupt=true
local losers,ended=R.bankruptcy(g)
assert(#losers==1 and losers[1]==q and not ended)
q.disqualified=true
table.remove(g.players,2)
A.add(g,q)
assert(#g.players==2 and #A.all(g)==3 and A.find(g,"b")==q)
assert(R.next_index(g)==3)
assert(#E.standings(g)==2)
assert(not R.waiting(g))
q.offline=true; q.secret="eliminated-identity"
assert(not R.waiting(g) and not R.find(g,q.secret))
assert(A.remove(g,q) and not A.remove(g,q))
assert(#A.all(g)==2 and not A.find(g,"b"))
assert(#g.players==2 and R.next_index(g)==3)
print("Spectator separation, lookup, removal and turn order passed")
