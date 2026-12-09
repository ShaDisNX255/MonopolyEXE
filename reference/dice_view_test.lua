-- lua reference/dice_view_test.lua
local frames,allocated,erased,labels,tints,draws,sounds={},{},{},{},{},0,{}
local function key(id,name) return id..":"..name end
Net={is_player=function() return true end,
    provide_asset_for_player=function() end,
    play_sound_for_player=function(id,path) sounds[#sounds+1]={id=id,path=path} end,
    player_alloc_sprite=function(id,name) allocated[key(id,name)]=true end,
    player_draw_sprite=function(id,name,props)
        assert(allocated[key(id,name)])
        frames[id]=props.anim_state
        tints[id]={props.r,props.g,props.b,props.color_mode}
        draws=draws+1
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
assert(frames.p=="ROLL_ANIMATION" and frames.q=="ROLL_ANIMATION")
assert(tints.p[3]==255 and tints.p[2]<tints.p[1])
local before=draws
D.tick(g,.5)
assert(draws==before) -- client plays the native animation without redraw spam
D.tick(g,C.dice_spin_seconds)
assert(frames.p=="ROLL_3" and frames.q=="ROLL_3")
assert(labels["p:dice_total"]=="TOTAL 3" and done==0)
D.tick(g,C.dice_hold_seconds)
assert(done==1 and g.dice_view==nil and next(allocated)==nil and next(labels)==nil)
D.tick(g,99)
assert(done==1)
D.start(g,p,6,"hpmemory",8,true,function() done=done+1 end)
D.tick(g,C.dice_spin_seconds)
assert(frames.p=="ROLL_6" and labels["q:dice_total"]=="TOTAL 8")
D.clear(g)
D.tick(g,99)
assert(done==1 and next(allocated)==nil and next(labels)==nil)
print("Dice presentation mock tests passed")

-- FullEnergy tint applies to the bonus roll even without a roll modifier.
D.start(g,p,4,nil,4,false,function() end,true)
assert(tints.p[2]==255 and tints.p[1]<255 and tints.p[3]<255)
D.clear(g)
D.start(g,p,3,"bugfrag",3,false,function() end,true)
assert(tints.p[3]==255 and tints.p[2]<tints.p[1])
D.clear(g)
sounds={}
C.dice_roll_sfx="/server/assets/sfx/test_roll.ogg"
C.dice_stop_sfx="/server/assets/sfx/test_stop.ogg"
D.start(g,p,4,nil,4,false,function() end)
assert(tints.p[1]==255 and tints.p[2]==255 and tints.p[3]==255)
assert(#sounds==2 and sounds[1].path==C.dice_roll_sfx)
D.tick(g,C.dice_spin_seconds)
assert(#sounds==4 and sounds[3].path==C.dice_stop_sfx)
D.clear(g)
print("Supplied animation, tint priority and sound hooks mock tests passed")

-- A suspended animation retains its already chosen die and callback.
local prior=done
D.start(g,p,2,nil,2,false,function() done=done+1 end)
D.tick(g,.3)
D.suspend(g)
assert(g.dice_view.die==2 and next(allocated)==nil and done==prior)
p.player_id="p-rejoined"
D.resume(g)
assert(frames["p-rejoined"]=="ROLL_ANIMATION")
D.tick(g,C.dice_spin_seconds)
assert(frames["p-rejoined"]=="ROLL_2")
D.tick(g,C.dice_hold_seconds)
assert(done==prior+1 and next(allocated)==nil and next(labels)==nil)
print("Dice resume mock test passed")

-- Result-only extreme tint; special dice preserve their original tint.
D.start(g,p,1,nil,1,false,function() end)
assert(tints.p[1]==255 and tints.p[2]==255)
D.tick(g,C.dice_spin_seconds)
assert(tints.p[1]==255 and tints.p[2]<255)
D.clear(g)
D.start(g,p,6,nil,6,false,function() end)
D.tick(g,C.dice_spin_seconds)
assert(tints.p[2]==255 and tints.p[1]<255)
D.clear(g)
D.start(g,p,1,"bugfrag",1,false,function() end)
D.tick(g,C.dice_spin_seconds)
assert(tints.p[3]==255 and tints.p[2]<tints.p[1])
D.clear(g)
print("Extreme dice face colors passed")

-- Read-only viewer can leave mid-roll without stopping the shared animation.
local Audience=require("scripts/monopoly/audience")
local spectator={player_id="spectator",seat=3,disqualified=true}
Audience.add(g,spectator)
local completed=0
D.start(g,p,4,nil,4,false,function() completed=completed+1 end)
assert(frames.spectator=="ROLL_ANIMATION")
assert(allocated["spectator:monopoly_dice_face"])
assert(Audience.remove(g,spectator))
D.remove_viewer(g,spectator,false)
assert(not allocated["spectator:monopoly_dice_face"])
assert(labels["spectator:dice_title"]==nil)
assert(completed==0 and g.dice_view)
D.tick(g,C.dice_spin_seconds)
assert(frames[p.player_id]=="ROLL_4" and frames[q.player_id]=="ROLL_4")
D.tick(g,C.dice_hold_seconds)
assert(completed==1 and next(allocated)==nil and next(labels)==nil)
print("Spectator dice departure mock test passed")
