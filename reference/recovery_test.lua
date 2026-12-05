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
