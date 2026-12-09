-- lua reference/recovery_test.lua
local R=require("scripts/monopoly/recovery")
local a,b,c,d={secret="a"},{secret="b"},{secret="c"},{secret="d"}
local g={players={a,b,c,d},order={a,b,c,d},turn=1}
assert(R.next_index(g)==2)
b.disqualified=true
assert(R.next_index(g)==3)
g.turn=3
d.disqualified=true
local i,wrap=R.next_index(g)
assert(i==1 and wrap)
g.turn=1
c.disqualified=true
i,wrap=R.next_index(g)
assert(i==1 and wrap)
a.offline=true; a.reconnect_left=60
assert(R.find(g,"a")==a and not R.find(g,"wrong"))
assert(R.waiting(g))
R.tick(g,30)
assert(a.reconnect_left==30)
a.rejoining=true
assert(not R.find(g,"a") and R.waiting(g))
R.tick(g,30)
assert(a.forfeit_pending and not R.waiting(g) and not R.find(g,"a"))
print("Recovery identity, deadline and stable order tests passed")

local p={secret="stable",player_id="old",offline=true,reconnect_left=2}
local g2={players={p}}
assert(not R.claim(g2,"wrong","new",15))
assert(R.claim(g2,"stable","new",15)==p and p.player_id=="new" and p.reconnect_left==15)
assert(not R.claim(g2,"stable","other",15))
R.tick(g2,5)
p.rejoining=nil
assert(R.claim(g2,"stable","newer",15)==p and p.reconnect_left==10)
print("Reconnect claim and bounded transfer grace tests passed")

local a,b,c,d={},{},{},{}
local g3={players={a,b,c,d},order={a,b,c,d},turn=2}
b.bankrupt=true
local losers,ended=R.bankruptcy(g3)
assert(#losers==1 and losers[1]==b and not ended)
b.disqualified=true
table.remove(g3.players,2)
assert(R.next_index(g3)==3)
c.bankrupt=true
losers,ended=R.bankruptcy(g3)
assert(#losers==1 and losers[1]==c and not ended)
c.disqualified=true
table.remove(g3.players,2)
assert(R.next_index(g3)==4)
d.bankrupt=true
losers,ended=R.bankruptcy(g3)
assert(#losers==1 and losers[1]==d and ended)
a.bankrupt=true
losers,ended=R.bankruptcy(g3)
assert(#losers==2 and ended)
print("Multiplayer bankruptcy and seat-order tests passed")
