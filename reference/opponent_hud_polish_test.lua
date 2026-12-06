-- Test cached opponent visuals and signed cash changes with a mock sprite API.
local drawn,erased,allocated={}, {}, {}
local calls=0
local function key(id,line) return id..":"..line end
package.loaded["scripts/monopoly/font"]={
    draw=function(p,line,value,x,y,scale,opts)
        calls=calls+1
        drawn[key(p.player_id,line)]={value=value,tint=opts.tint}
        return true
    end,
    erase=function(p,line) drawn[key(p.player_id,line)]=nil end,
}
Net={is_player=function() return true end,
    player_alloc_sprite=function(id,sprite) allocated[key(id,sprite)]=true end,
    player_draw_sprite=function(id,sprite) assert(allocated[key(id,sprite)]) end,
    player_erase_sprite=function() end,
    player_dealloc_sprite=function(id,sprite) allocated[key(id,sprite)]=nil end}
local H=require("scripts/monopoly/opponent_hud")
local p={seat=1,player_id="p",money=1500,texture="p.png",animation="p.animation"}
local q={seat=2,player_id="q",money=1500,texture="q.png",animation="q.animation"}
local g={players={p,q},active=q,phase="question",ui_elapsed=0}
H.refresh(g)
assert(drawn["p:opp_turn_2"].value=="TURN" and not drawn["q:opp_turn_1"])
assert(not drawn["p:opp_delta_2"])
local prior=calls
H.refresh(g)
assert(calls==prior)
q.money=1250
H.refresh(g)
assert(drawn["p:opp_delta_2"].value=="-250Z" and drawn["p:opp_delta_2"].tint.r==255)
p.money=1750
H.refresh(g)
assert(drawn["q:opp_delta_1"].value=="+250Z" and drawn["q:opp_delta_1"].tint.g==246)
g.ui_elapsed=1
H.refresh(g)
assert(drawn["p:opp_delta_2"])
g.ui_elapsed=2
H.refresh(g)
assert(not drawn["p:opp_delta_2"] and not drawn["q:opp_delta_1"])
g.active=p
H.refresh(g)
assert(not drawn["p:opp_turn_2"] and drawn["q:opp_turn_1"])
H.clear(q,false)
g.players={p}
H.refresh(g)
assert(not drawn["p:opp_cash_2"] and next(allocated)==nil)
print("Opponent HUD polish tests passed")
