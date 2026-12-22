-- Shared cosmetic dice animation. The server has already chosen the result
-- through Mystery.roll; the supplied native animation consumes no RNG.
local C=require("scripts/monopoly/config")
local Font=require("scripts/monopoly/font")
local D={}
local Names=require("scripts/monopoly/names")
local Audience=require("scripts/monopoly/audience")
local TEX="/server/assets/ui/DICE_ROLL.png"
local ANIM="/server/assets/ui/DICE_ROLL.animation"
local ID="monopoly_dice_face"
local WHITE={r=225,g=241,b=255,color_mode=2}
local GOLD={r=255,g=213,b=96,color_mode=2}
local PURPLE={r=219,g=161,b=255,color_mode=2}
local MINT={r=158,g=246,b=177,color_mode=2}
local RED={r=255,g=115,b=105,color_mode=2}
local function result_tint(s)
    return s.die==1 and RED or (s.die==6 and MINT or GOLD)
end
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
    if C.dice_roll_sfx then attempt(Net.provide_asset_for_player,id,C.dice_roll_sfx) end
    if C.dice_stop_sfx then attempt(Net.provide_asset_for_player,id,C.dice_stop_sfx) end
end
local function sound(g,path)
    if not path then return end
    for _,p in ipairs(Audience.all(g)) do
        attempt(Net.play_sound_for_player,p.player_id,path)
    end
end
local function text(p,line,value,y,scale,tint)
    Font.draw(p,"dice_"..line,value,math.floor((480-#value*7*scale)/2),y,scale,
        {z=Z+2,tint=tint,shadow=true})
end
local function draw_state(g,s,state)
    local r,gc,b=s.r,s.g,s.b
    -- Only ordinary white dice change face tint at the extremes.
    -- Preserve infection and beneficial-effect colors on special dice.
    if s.settled and r==255 and gc==255 and b==255 then
        if s.die==1 then r,gc,b=255,145,145
        elseif s.die==6 then r,gc,b=134,255,145 end
    end
    for _,p in ipairs(Audience.all(g)) do
        if s.allocated[p] then
            attempt(Net.player_draw_sprite,p.player_id,ID,{
                id=ID.."_obj",x=240,y=127,z=Z,sx=3,sy=3,anim_state=state,
                r=r,g=gc,b=b,color_mode=0})
        end
    end
end
-- Remove one viewer without altering the dice animation, RNG or callback.
function D.remove_viewer(g,p,disconnected)
    local s=g.dice_view
    if not s then return end
    if s.allocated[p] and not disconnected then
        attempt(Net.player_erase_sprite,p.player_id,ID.."_obj")
        attempt(Net.player_dealloc_sprite,p.player_id,ID)
    end
    s.allocated[p]=nil
    Font.erase(p,"dice_title",disconnected)
    Font.erase(p,"dice_modifier",disconnected)
    Font.erase(p,"dice_total",disconnected)
end
function D.suspend(g,disconnected_id)
    if not g.dice_view then return end
    for _,p in ipairs(Audience.all(g)) do
        D.remove_viewer(g,p,p.player_id==disconnected_id or not Net.is_player(p.player_id))
    end
end
function D.clear(g,disconnected_id)
    D.suspend(g,disconnected_id)
    g.dice_view=nil -- retire callback before gameplay continues
end
local function allocate_viewer(p,s)
        s.allocated[p]=attempt(Net.player_alloc_sprite,p.player_id,ID,
            {texture_path=TEX,anim_path=ANIM,anim_state="ROLL_ANIMATION"})
        text(p,"title",s.title,65,math.min(1.5,464/(#s.title*7)),WHITE)
        if s.details then text(p,"modifier",s.details,183,1.25,MINT)
        elseif s.modifier=="hpmemory" then text(p,"modifier","HPMEMORY PLUS 2",183,1.25,MINT)
        elseif s.modifier=="bugfrag" then text(p,"modifier","BUGFRAG 1 TO 3",183,1.25,PURPLE)
        elseif s.extra then text(p,"modifier","FULLENERGY",183,1.25,MINT) end
        if s.settled then text(p,"total","TOTAL "..s.total,205,2,result_tint(s)) end
end
local function restore_view(g,s)
    for _,p in ipairs(Audience.all(g)) do allocate_viewer(p,s) end
    draw_state(g,s,s.settled and ("ROLL_"..s.die) or "ROLL_ANIMATION")
end
function D.add_viewer(g,p)
    local s=g.dice_view
    if not s or g.paused or s.allocated[p] then return end
    allocate_viewer(p,s)
    -- draw_state accepts a visual-only roster; don't reset other animations.
    draw_state({players={p}},s,s.settled and ("ROLL_"..s.die) or "ROLL_ANIMATION")
end
function D.resume(g)
    local s=g.dice_view
    if not s then return end
    -- Restart only the cosmetic spin, never the already chosen RNG result.
    if not s.settled then s.elapsed=0 end
    restore_view(g,s)
end
function D.start(g,active,die,modifier,total,reroll,callback,extra,details)
    D.clear(g)
    local s={elapsed=0,die=die,modifier=modifier,total=total,
        allocated={},callback=callback,settled=false,r=255,g=255,b=255}
    -- Multiply tint preserves the dark pips and shading of the original art.
    -- Infection takes priority over an extra roll or a FullCust reroll.
    if modifier=="bugfrag" then s.r,s.g,s.b=208,143,255
    elseif modifier=="hpmemory" or extra or reroll then s.r,s.g,s.b=134,255,145 end
    s.title=Names.short(active,24)..(reroll and " REROLL" or (extra and " EXTRA ROLL" or " ROLLING"))
    if details then
        s.title=Names.short(active,18).." "..(details.title or "ROLLING")
        s.details=details.label
        s.settled_details=details.settled_label
        if modifier~="bugfrag" then s.r,s.g,s.b=134,255,145 end
    end
    s.extra=extra
    g.dice_view=s
    restore_view(g,s)
    sound(g,C.dice_roll_sfx)
end
function D.tick(g,delta)
    local s=g.dice_view
    if not s then return end
    s.elapsed=s.elapsed+delta
    if not s.settled and s.elapsed>=C.dice_spin_seconds then
        s.settled=true
        if s.settled_details then s.details=s.settled_details end
        s.elapsed=0 -- preserve full result hold even after a long tick
        draw_state(g,s,"ROLL_"..s.die)
        sound(g,C.dice_stop_sfx)
        for _,p in ipairs(Audience.all(g)) do
            if s.settled_details then text(p,"modifier",s.details,183,1.25,MINT) end
            text(p,"total","TOTAL "..s.total,205,2,result_tint(s))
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
end
return D

