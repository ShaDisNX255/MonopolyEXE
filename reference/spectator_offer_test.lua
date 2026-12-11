-- lua reference/spectator_offer_test.lua
local A=require("scripts/monopoly/audience")
local L=require("scripts/monopoly/lobby_view")
local p={seat=1,player_id="a",secret="a",name="Alpha"}
local q={seat=2,player_id="b",secret="b",name="Beta"}
local gone={seat=3,player_id="c",disqualified=true,spectator_offer=30}
local g={players={p,q},phase="question",hud_ready=true,round=5,round_limit=15,active=p}
A.add(g,gone)
assert(#A.all(g)==2 and #A.everyone(g)==3)
assert(A.find(g,"c")==gone)
gone.spectator_offer=nil
assert(#A.all(g)==3)
assert(A.can_join(g,"guest","guest-secret"))
assert(not A.can_join(g,"new-pid","a")) -- reconnect identity cannot become guest
assert(not A.can_join(g,"b","other"))
assert(not A.can_join(g,"c","other"))
assert(not A.can_join(g,"guest",""))
local guest={player_id="guest",spectator_guest=true}
A.add(g,guest)
assert(#g.players==2 and #A.all(g)==4)
assert(A.remove(g,guest) and #g.players==2)
local rows=L.rows(nil,"guest",2,4,15,true,g,true)
assert(rows[1].text=="ALPHA" and rows[1].right=="TURN")
assert(rows[5].text=="ROUND 5 OF 15")
assert(rows[7].id=="spectate")
g.phase="results"
assert(not A.can_watch(g) and not A.can_join(g,"guest","guest-secret"))
rows=L.rows(nil,"guest",2,4,15,true,g,false)
for _,row in ipairs(rows) do assert(row.id~="spectate") end
print("Spectator offer isolation, guest identity and lobby status tests passed")
