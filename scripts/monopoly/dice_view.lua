-- Shared cosmetic dice animation. The server has already chosen the result
-- through Mystery.roll; cycling faces does not consume any RNG or input.
local C=require("scripts/monopoly/config")
local Font=require("scripts/monopoly/font")
local D={}
local TEX="/server/assets/ui/dice_faces.png"
local ANIM="/server/assets/ui/dice_faces.animation"
local ID="monopoly_dice_face"
local WHITE={r=225,g=241,b=255,color_mode=2}
local GOLD={r=255,g=213,b=96,color_mode=2}
local RED={r=255,g=138,b=112,color_mode=2}
local MINT={r=158,g=246,b=177,color_mode=2}
local Z=235
local function attempt(fn,...)
    if not fn then return false end
    local ok,err=pcall(fn,...)
    if not ok then print("[MonopolyEXE] Dice UI: "..tostring(err)) end
    return ok
end
function D.preload(id)
    attempt(Net.provide_asset_for_player,id,TEX)
    attempt(Net.provide_asset_for_player,id,ANIM)
end
local function text(p,line,value,y,scale,tint)
    Font.draw(p,"dice_"..line,value,math.floor((480-#value*7*scale)/2),y,scale,
        {z=Z+2,tint=tint,shadow=true})
end
local function face(g,s,n,y)
    for _,p in ipairs(g.players) do
        if s.allocated[p] then
            attempt(Net.player_draw_sprite,p.player_id,ID,{
                id=ID.."_obj",x=240,y=y,z=Z,sx=3,sy=3,anim_state="FACE_"..n})
        end
    end
end
function D.clear(g,disconnected_id)
    local s=g.dice_view
    if not s then return end
    g.dice_view=nil -- retire callback before erasing UI
    for _,p in ipairs(g.players) do
        local disconnected=p.player_id==disconnected_id or not Net.is_player(p.player_id)
        if s.allocated[p] and not disconnected then
            attempt(Net.player_erase_sprite,p.player_id,ID.."_obj")
            attempt(Net.player_dealloc_sprite,p.player_id,ID)
        end
        Font.erase(p,"dice_title",disconnected)
        Font.erase(p,"dice_modifier",disconnected)
        Font.erase(p,"dice_total",disconnected)
    end
end
function D.start(g,active,die,modifier,total,reroll,callback)
    D.clear(g)
    local s={elapsed=0,die=die,modifier=modifier,total=total,
        limit=modifier=="bugfrag" and 3 or 6,allocated={},callback=callback,
        frame=-1,settled=false}
    g.dice_view=s
    for _,p in ipairs(g.players) do
        s.allocated[p]=attempt(Net.player_alloc_sprite,p.player_id,ID,
            {texture_path=TEX,anim_path=ANIM,anim_state="FACE_1"})
        text(p,"title","P"..active.seat..(reroll and " REROLL" or " ROLLING"),65,1.5,WHITE)
        if modifier=="hpmemory" then text(p,"modifier","HPMEMORY PLUS 2",183,1.25,MINT)
        elseif modifier=="bugfrag" then text(p,"modifier","BUGFRAG 1 TO 3",183,1.25,RED) end
    end
    face(g,s,1,127)
end
function D.tick(g,delta)
    local s=g.dice_view
    if not s then return end
    s.elapsed=s.elapsed+delta
    if not s.settled and s.elapsed>=C.dice_spin_seconds then
        s.settled=true
        s.elapsed=0 -- preserve full result hold even after a long tick
        face(g,s,s.die,127)
        for _,p in ipairs(g.players) do
            text(p,"total","TOTAL "..s.total,205,2,GOLD)
        end
        return
    end
    if s.settled then
        if s.elapsed>=C.dice_hold_seconds then
            local callback=s.callback
            D.clear(g)
            callback()
        end
        return
    end
    -- Advance at 12.5 fps; deterministic changing faces, no math.random().
    local frame=math.floor(s.elapsed/0.08)
    if frame~=s.frame then
        s.frame=frame
        local n=(frame*5+1)%s.limit+1
        local y=127-math.floor(math.abs(math.sin(frame*0.9))*13)
        face(g,s,n,y)
    end
end
return D
