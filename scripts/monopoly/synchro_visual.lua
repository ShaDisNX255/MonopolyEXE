-- A non-solid looping effect follows the piece. Game state is independent
-- from whether the client's experimental effect is rendered successfully.
local B=require("scripts/monopoly/boards")
local S={}
S.texture="/server/assets/effects/counter_reveal.png"
S.animation="/server/assets/effects/counter_reveal.animation"
function S.preload(id)
    Net.provide_asset_for_player(id,S.texture)
    Net.provide_asset_for_player(id,S.animation)
end
local function remove(p)
    local id=p.synchro_bot
    p.synchro_bot=nil
    if id and Net.is_bot(id) then Net.remove_bot(id,false) end
end
function S.clear(p)
    p.full_synchro=false
    remove(p)
end
function S.move(p,point)
    if p.synchro_bot and Net.is_bot(p.synchro_bot) then
        Net.move_bot(p.synchro_bot,point.x+.03,point.y+.03,point.z)
    end
end
function S.sync(g,p)
    if not p.full_synchro then remove(p);return true end
    if p.synchro_bot and Net.is_bot(p.synchro_bot) then return true end
    local point=Net.get_bot_position(p.bot_id)
    local ok,id=pcall(Net.create_bot,{name="",area_id=B.match(g).area,solid=false,warp_in=false,
        texture_path=S.texture,animation_path=S.animation,animation="DEFAULT",
        x=point.x+.03,y=point.y+.03,z=point.z})
    if not ok or not id then print("[Table2 lab] Synchro spawn failed: "..tostring(id));return false end
    p.synchro_bot=id
    local success,result=pcall(Net.animate_bot,id,"DEFAULT",true)
    if not success or result==false then
        print("[Table2 lab] Synchro animation failed: "..tostring(result))
        remove(p);return false
    end
    return true
end
function S.set(g,p,on)
    p.full_synchro=on and true or false
    return S.sync(g,p)
end
return S
