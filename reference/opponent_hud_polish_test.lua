-- Test cached opponent visuals and signed cash changes with a mock sprite API.
local drawn,erased,allocated={}, {}, {}
local calls=0
local bindings,frames={},{}
local failed_alloc,failed_draw=false,false
local alloc_count,draw_count=0,0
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
    provide_asset_for_player=function() end,
    player_alloc_sprite=function(id,sprite,props)
        local k=key(id,sprite)
        local binding=props.texture_path.."|"..props.anim_path.."|"..props.anim_state
        assert(not bindings[k] or bindings[k]==binding,"Sprite ID rebound to another virus")
        if failed_alloc then failed_alloc=false; error("mock allocation failure") end
        bindings[k]=binding
        allocated[k]=true
        alloc_count=alloc_count+1
    end,
    player_draw_sprite=function(id,sprite,props)
        assert(allocated[key(id,sprite)])
        if failed_draw then failed_draw=false; return false end
        frames[key(id,props.id)]=props.anim_state
        draw_count=draw_count+1
    end,
    player_erase_sprite=function(id,obj) frames[key(id,obj)]=nil end,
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

-- Replay several matches as the same connected client, with different
-- virus packs and variants in the same seat. Native bindings persist.
g.players={p,q}; g.active=q
q.selected_virus={preview="V1"}
H.refresh(g)
local first=p.opponent_hud[2].id
assert(frames[key("p",first.."_obj")]=="V1")
H.clear(p,false); H.clear(q,false)
q.selected_virus={preview="W2_1",preview_pack="wave2"}
H.refresh(g)
local second=p.opponent_hud[2].id
assert(first~=second and frames[key("p",second.."_obj")]=="W2_1")
H.clear(p,false); H.clear(q,false)
q.selected_virus={preview="V2"}
H.refresh(g)
local third=p.opponent_hud[2].id
assert(third~=first and third~=second and frames[key("p",third.."_obj")]=="V2")
H.clear(p,false); H.clear(q,false)
q.selected_virus=nil
q.texture="new-beetank.png"
failed_alloc=true
H.refresh(g)
local rec=p.opponent_hud[2]
assert(not rec.allocated and not rec.drawn_y)
g.ui_elapsed=g.ui_elapsed+.5
H.refresh(g)
assert(not rec.allocated)
g.ui_elapsed=g.ui_elapsed+.5
failed_draw=true
H.refresh(g)
-- The failure can occur on either viewer depending on retry ordering.
assert(rec.allocated and not rec.drawn_y)
g.ui_elapsed=g.ui_elapsed+1
H.refresh(g)
assert(rec.drawn_y and frames[key("p",rec.id.."_obj")]=="IDLE_DL")
local ac,dc=alloc_count,draw_count
H.refresh(g)
assert(ac==alloc_count and dc==draw_count)
H.clear(p,false); H.clear(q,false)
assert(next(allocated)==nil and next(frames)==nil)
print("Opponent HUD stable IDs, allocation/draw retries and idle caching passed")
