-- lua reference/lobby_view_test.lua
local L=require("scripts/monopoly/lobby_view")
local l={host="a",players={{player_id="a",name="Host",ready=true},
    {player_id="b",name="Guest",ready=false}}}
local function row(rows,id)
    for _,r in ipairs(rows) do if r.id==id then return r end end
end
local function get(id,busy) return L.rows(l,id,2,4,15,busy) end
assert(row(get("a"),"start").enabled==false)
assert(row(get("b"),"ready").text=="SET READY")
assert(row(get("c"),"join").enabled)
assert(row(get("b"),"seat1").right=="HOST")
assert(row(get("a"),"seat2").right=="WAIT")
local sig=L.signature(get("a"))
l.players[2].ready=true
assert(L.signature(get("a"))~=sig)
assert(row(get("a"),"start").enabled)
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
