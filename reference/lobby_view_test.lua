-- lua reference/lobby_view_test.lua
local L=require("scripts/monopoly/lobby_view")
local l={host="a",players={{player_id="a",name="Host",ready=true},
    {player_id="b",name="Guest",ready=false}}}
local function row(rows,id)
    for _,r in ipairs(rows) do if r.id==id then return r end end
end
local function get(id,busy) return L.rows(l,id,2,4,15,busy) end
assert(row(get("a"),"start").enabled==false)
assert(row(get("a"),"start").tint==nil)
assert(row(get("b"),"ready").text=="SET READY")
assert(row(get("c"),"join").enabled)
assert(row(get("b"),"seat1").right=="HOST")
assert(row(get("a"),"seat2").right=="WAIT")
local sig=L.signature(get("a"))
l.players[2].ready=true
assert(L.signature(get("a"))~=sig)
assert(row(get("a"),"start").enabled)
local green=row(get("a"),"start").tint
assert(green.r==0 and green.g==105 and green.b==35 and green.color_mode==2)
local ready_signature=L.signature(get("a"))
l.players[2].ready=false
assert(not row(get("a"),"start").enabled and row(get("a"),"start").tint==nil)
assert(L.signature(get("a"))~=ready_signature)
l.players[2].ready=true
l.players[3]={player_id="c",name="New guest",ready=false}
assert(not row(get("a"),"start").enabled and row(get("a"),"start").tint==nil)
table.remove(l.players,3)
assert(row(get("a"),"start").enabled and row(get("a"),"start").tint==green)
assert(row(get("b"),"ready").text=="SET NOT READY")
assert(row(get("a",true),"busy"))
assert(not row(get("a",true),"start"))
assert(#get("a")==8)
assert(L.next_round(10,{10,15,25})==15)
assert(L.next_round(25,{10,15,25})==10)
assert(row(L.rows(nil,"a",2,4,15,false),"host"))
print("Lobby view tests passed")

local solo={host="a",players={{player_id="a",name="Host",ready=true}}}
local start=row(L.rows(solo,"a",2,4,15,false),"start")
assert(not start.enabled and start.text=="NEED 2 PLAYERS")
print("Production minimum mock test passed")

-- Fourth option is unlimited; existing options retain their order.
local C=require("scripts/monopoly/config")
assert(C.round_options[2]==15)
assert(L.next_round(25,C.round_options)==0)
assert(L.next_round(0,C.round_options)==10)
for _,limit in ipairs(C.round_options) do
    local expected=limit==0 and "UNLIMITED" or tostring(limit)
    local host=row(L.rows(l,"a",2,4,limit,false),"rounds")
    local guest=row(L.rows(l,"b",2,4,limit,false),"length")
    assert(host.text=="ROUNDS" and host.right==expected and host.right_max==9 and host.enabled)
    assert(guest.text=="ROUNDS" and guest.right==expected and guest.right_max==9 and not guest.enabled)
end
assert(L.signature(L.rows(l,"a",2,4,25,false))~=L.signature(L.rows(l,"a",2,4,0,false)))
local live={players={{seat=1,name="Host"},{seat=2,name="Guest"}},round=101,round_limit=0}
assert(row(L.rows(nil,"guest",2,4,15,true,live,true),"progress").text=="ROUND 101 NO LIMIT")
print("Unlimited lobby and spectator display tests passed")
