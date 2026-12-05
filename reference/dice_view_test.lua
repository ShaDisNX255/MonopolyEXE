-- lua reference/dice_view_test.lua
local frames,allocated,erased,labels={},{},{},{}
local function key(id,name) return id..":"..name end
Net={is_player=function() return true end,
    provide_asset_for_player=function() end,
    player_alloc_sprite=function(id,name) allocated[key(id,name)]=true end,
    player_draw_sprite=function(id,name,props)
        assert(allocated[key(id,name)])
        frames[id]=props.anim_state
    end,
    player_erase_sprite=function(id,name) erased[key(id,name)]=true end,
    player_dealloc_sprite=function(id,name) allocated[key(id,name)]=nil end}
package.loaded["scripts/monopoly/font"]={
    draw=function(p,line,value) labels[key(p.player_id,line)]=value end,
    erase=function(p,line) labels[key(p.player_id,line)]=nil end}
local D=require("scripts/monopoly/dice_view")
local C=require("scripts/monopoly/config")
local p,q={player_id="p",seat=1},{player_id="q",seat=2}
local g={players={p,q}}
local done=0
D.start(g,p,3,"bugfrag",3,false,function() done=done+1 end)
for i=1,10 do
    D.tick(g,.08)
    assert(frames.p==frames.q)
    assert(tonumber(frames.p:match("%d+"))<=3)
end
D.tick(g,C.dice_spin_seconds)
assert(frames.p=="FACE_3" and frames.q=="FACE_3")
assert(labels["p:dice_total"]=="TOTAL 3" and done==0)
D.tick(g,C.dice_hold_seconds)
assert(done==1 and g.dice_view==nil and next(allocated)==nil and next(labels)==nil)
D.tick(g,99)
assert(done==1)
D.start(g,p,6,"hpmemory",8,true,function() done=done+1 end)
D.tick(g,C.dice_spin_seconds)
assert(frames.p=="FACE_6" and labels["q:dice_total"]=="TOTAL 8")
D.clear(g)
D.tick(g,99)
assert(done==1 and next(allocated)==nil and next(labels)==nil)
print("Dice presentation mock tests passed")
