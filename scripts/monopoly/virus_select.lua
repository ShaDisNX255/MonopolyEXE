-- Native character selection card, inspired by WCity LPets Type 7.
-- The same profile-card art without the SP gauge (menu3) fits this UI.
local R=require("scripts/monopoly/virus_roster")
local C=require("scripts/monopoly/config")
local Font=require("scripts/monopoly/font")
local UI=require("scripts/monopoly/ui")
local I=require("scripts/libs/enums")
local Sfx=require("scripts/monopoly/ui_sfx")
local S={}
local active={} -- independently selecting matches
local PANEL="/server/assets/ui/menu3.png"
local ATLAS="/server/assets/ui/virus_previews.png"
local ANIM="/server/assets/ui/virus_previews.animation"
local ATLAS2="/server/assets/ui/virus_previews_wave2.png"
local ANIM2="/server/assets/ui/virus_previews_wave2.animation"
local BLUE={r=18,g=42,b=100,color_mode=2}
local GREEN={r=0,g=105,b=35,color_mode=2}
local RED={r=155,g=42,b=42,color_mode=2}
local WHITE={r=225,g=241,b=255,color_mode=2}
local Z=240
local function attempt(fn)
    local ok,err=pcall(fn)
    if not ok then print("[MonopolyEXE] Virus selector: "..tostring(err)) end
    return ok
end
function S.preload(id)
    UI.preload(id,PANEL)
    if R.has_pack then UI.preload(id,ATLAS); UI.preload(id,ANIM) end
    if R.has_wave2 then UI.preload(id,ATLAS2); UI.preload(id,ANIM2) end
    for _,v in ipairs(R.families[1].variants) do
        UI.preload(id,v.texture)
    end
    UI.preload(id,R.families[1].variants[1].animation)
end
local function erase_preview(s,disconnected)
    if not s.preview_id then return end
    if not disconnected then
        attempt(function() Net.player_erase_sprite(s.player_id,s.preview_id.."_obj") end)
        attempt(function() Net.player_dealloc_sprite(s.player_id,s.preview_id) end)
    end
    s.preview_id,s.preview_state=nil,nil
end
local function draw_preview(s,v)
    -- Atlas state changes never rebind texture IDs. Each old Beetank
    -- texture has its own stable ID, avoiding the earlier menu cache issue.
    local wave2=v.preview_pack=="wave2"
    local id=v.preview and (wave2 and "monopoly_pick_atlas_wave2" or "monopoly_pick_atlas")
        or ("monopoly_pick_beetank_"..s.variant)
    local state=v.preview or "IDLE_DL"
    local texture=v.preview and (wave2 and ATLAS2 or ATLAS) or v.texture
    local animation=v.preview and (wave2 and ANIM2 or ANIM) or v.animation
    if s.preview_id~=id then
        erase_preview(s,false)
        if not attempt(function()
            Net.player_alloc_sprite(s.player_id,id,{
                texture_path=texture,anim_path=animation,anim_state=state})
        end) then return false end
        s.preview_id=id
    end
    if s.preview_state~=state then
        if not attempt(function()
            Net.player_draw_sprite(s.player_id,id,{id=id.."_obj",
                x=155,y=221,z=Z+2,sx=2,sy=2,anim_state=state})
        end) then return false end
        s.preview_state=state
    end
    return true
end
local function write(p,line,text,x,y,scale,tint)
    return Font.draw(p,"pick_"..line,text,x,y,scale,{z=Z+3,tint=tint})
end
local function display_name(s,n) return tostring(s):upper():gsub("[^A-Z0-9 ]"," "):sub(1,n) end
local function draw(g,p)
    local s=p.selection
    local family=R.families[s.family]
    local v=p.selected_virus or R.get(s.family,s.variant)
    local available=R.available(g,v)
    local status=p.selected_virus and "LOCKED IN" or (available and "AVAILABLE" or "TAKEN")
    if not draw_preview(s,v) then return false end
    return write(p,"title","SELECT VIRUS",145,78,1.5,BLUE)
        and write(p,"family",display_name(family.name,16),215,116,1.25,BLUE)
        and write(p,"name",display_name(v.name,17),215,137,1.15,BLUE)
        and write(p,"color","COLOR "..s.variant.." OF "..#family.variants,215,158,1.25,BLUE)
        and write(p,"status",status,215,182,1.25,(available or p.selected_virus) and GREEN or RED)
        and write(p,"confirm",p.selected_virus and "WAITING" or "CONFIRM",215,205,1.25,BLUE)
end
local function timer(g,p,seconds)
    local s=p.selection
    if s.last_second==seconds then return true end
    s.last_second=seconds
    return Font.draw(p,"pick_timer","TIME "..seconds.."S",184,45,1.5,
        {z=Z+3,tint=seconds<=10 and {r=255,g=120,b=100,color_mode=2} or WHITE,shadow=true})
end
local function refresh(g)
    for _,p in ipairs(g.players) do
        if not draw(g,p) then g.selection_error=true end
    end
end
local function reopen(g,p)
    local s=p.selection
    s.player_id=p.player_id
    s.last_second=nil
    s.arm=.25
    if not Font.allocate(p) or not UI.draw(s,"virus_select_panel",PANEL,
        {x=94,y=73,z=Z,sx=3,sy=3}) then return false end
    return write(p,"controls1","LEFT RIGHT VIRUS",155,255,1,WHITE)
        and write(p,"controls2","UP DOWN COLOR",166,270,1,WHITE)
        and draw(g,p) and timer(g,p,math.ceil(g.selection_remaining))
end
function S.start(g)
    active[g]=true
    g.virus_claims={}
    g.selection_remaining=C.selection_seconds
    for _,p in ipairs(g.players) do
        p.selected_virus=nil
        p.selection={player_id=p.player_id,family=1,variant=p.seat,arm=.25}
        if not reopen(g,p) then return false end
    end
    return true
end
function S.suspend(g,disconnected_id)
    for _,p in ipairs(g.players) do
        if p.selection then
            local disconnected=p.player_id==disconnected_id or not Net.is_player(p.player_id)
            erase_preview(p.selection,disconnected)
            UI.clear(p.selection,disconnected)
            Font.clear(p,disconnected)
        end
    end
end
function S.resume(g)
    active[g]=true
    for _,p in ipairs(g.players) do
        if not reopen(g,p) then return false end
    end
    return true
end
function S.close_all(g,disconnected_id)
    active[g]=nil
    for _,p in ipairs(g.players) do
        if p.selection then
            local disconnected=p.player_id==disconnected_id or not Net.is_player(p.player_id)
            erase_preview(p.selection,disconnected)
            UI.clear(p.selection,disconnected)
            Font.clear(p,disconnected)
            p.selection=nil
        end
    end
end
function S.prepare_pieces(g)
    return attempt(function()
        for _,p in ipairs(g.players) do
            assert(p.selected_virus,"Missing confirmed virus")
            for _,viewer in ipairs(g.players) do
                Net.provide_asset_for_player(viewer.player_id,p.texture)
                Net.provide_asset_for_player(viewer.player_id,p.animation)
            end
        end
    end)
end
function S.tick(g,dt)
    if not active[g] or g.selection_error then return "error" end
    g.selection_remaining=math.max(0,g.selection_remaining-dt)
    local done=true
    for _,p in ipairs(g.players) do
        p.selection.arm=math.max(0,p.selection.arm-dt)
        if not p.selected_virus then
            if g.selection_remaining==0 then
                local v=R.get(p.selection.family,p.selection.variant)
                if not R.auto(g,p,v) then return "error" end
            else done=false end
        end
        if not timer(g,p,math.ceil(g.selection_remaining)) then return "error" end
    end
    if done then return "done" end
end
Net:on("virtual_input",function(event)
    local g,p
    for match in pairs(active) do
        if not match.paused and match.phase=="selecting" and not match.selection_error then
            for _,member in ipairs(match.players) do
                if member.player_id==event.player_id then g,p=match,member;break end
            end
        end
        if p then break end
    end
    if not p or p.selected_virus or not p.selection or p.selection.arm>0 then return end
    local s=p.selection
    local E=I.InputEvent
    for _,input in ipairs(event.events or {}) do
        if input.state==I.InputState.PRESSED then
            local name=input.name
            local old_family,old_variant=s.family,s.variant
            if name==E.MOVE_LEFT or name==E.UI_LEFT or name==E.MOVE_RIGHT or name==E.UI_RIGHT then
                local d=(name==E.MOVE_LEFT or name==E.UI_LEFT) and -1 or 1
                s.family=(s.family-1+d)%#R.families+1
                s.variant=1
            elseif name==E.MOVE_UP or name==E.UI_UP or name==E.MOVE_DOWN or name==E.UI_DOWN then
                local d=(name==E.MOVE_UP or name==E.UI_UP) and -1 or 1
                s.variant=(s.variant-1+d)%#R.families[s.family].variants+1
            elseif name==E.CONFIRM then
                if R.claim(g,p,R.get(s.family,s.variant)) then
                    Sfx.play(p.player_id,"choose")
                    refresh(g)
                end
                return
            end
            if old_family~=s.family or old_variant~=s.variant then
                Sfx.play(p.player_id,"select")
                if not draw(g,p) then g.selection_error=true end
                return
            end
        end
    end
end)
return S

