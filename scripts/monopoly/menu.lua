-- Lightweight selectable list, adapted from shadis_hp MenuAPI.
-- Caller owns player input lock. No net-games/Displayer and no os.clock.
local UI = require("scripts/monopoly/ui")
local Font = require("scripts/monopoly/font")
local Enums = require("scripts/libs/enums")
local M = {}
local active = {}
local PANEL = "/server/assets/ui/menu2.png"
local CURSOR = "/server/assets/ui/cursor.png"
-- ONB uses a 480x320 native UI canvas (240x160 logical pixels at 2x).
-- The 135x75 panel has a top-left origin, so center its scaled bounds.
local SCREEN_W, SCREEN_H = 480, 320
local PANEL_W, PANEL_H, PANEL_SCALE = 135, 75, 2
local X = math.floor((SCREEN_W - PANEL_W * PANEL_SCALE) / 2)
local Y = math.floor((SCREEN_H - PANEL_H * PANEL_SCALE) / 2)
local Z = 220
local TITLE = {r=18,g=42,b=100,color_mode=2}
local ROW = {r=95,g=100,b=108,color_mode=2}
local ARM_SECONDS = 0.25
local SELECT_SECONDS = 0.15
local function enabled(row) return row and row.enabled ~= false end

function M.preload(id)
    UI.preload(id, PANEL)
    UI.preload(id, CURSOR)
end

-- Normal menus remain centered. A property preview uses a smaller right
-- panel, leaving the center of the camera view clear.
local function cursor(s)
    local k=s.scale/PANEL_SCALE
    return UI.draw(s, "cursor", CURSOR, {
        x=s.x+math.floor(2*k), y=s.y+math.floor((28+(s.index-s.top)*26)*k),
        z=Z+2, sx=s.scale, sy=s.scale,
    })
end
local function cursor_changed(s)
    if s.on_cursor_change then
        local ok,err=pcall(s.on_cursor_change,s.rows[s.index])
        if not ok then print("[MonopolyEXE] Menu cursor callback failed: "..tostring(err)) end
    end
end
local function draw_rows(s)
    local ok = true
    for i=1,4 do
        local row = s.rows[s.top+i-1]
        local line = "menu_row_" .. i
        if row then
            local tint = enabled(row) and (row.tint or ROW) or {r=140,g=140,b=140,color_mode=2}
            local k=s.scale/PANEL_SCALE
            if not Font.draw(s.font,line,tostring(row.text):sub(1,20),
                s.x+math.floor(26*k),s.y+math.floor((32+(i-1)*26)*k),
                s.text_scale,{z=Z+1,tint=tint}) then ok=false end
        else Font.erase(s.font,line,false) end
    end
    return ok
end
local function draw(s)
    local k=s.scale/PANEL_SCALE
    if not UI.draw(s,"panel",PANEL,{x=s.x,y=s.y,z=Z,sx=s.scale,sy=s.scale}) then return false end
    if not Font.draw(s.font,"menu_title",s.title:sub(1,18),
        s.x+math.floor(34*k),s.y+math.floor(2*k),s.text_scale,{z=Z+1,tint=TITLE}) then
        return false
    end
    return draw_rows(s) and cursor(s)
end

function M.close(id, disconnected)
    local s=active[id]
    if not s then return end
    active[id]=nil -- invalidate before any cleanup or callback
    if not s.cleaned then
        UI.clear(s,disconnected)
        if s.owns_font then Font.clear(s.font,disconnected)
        else
            Font.erase(s.font,"menu_title",disconnected)
            for i=1,4 do Font.erase(s.font,"menu_row_"..i,disconnected) end
        end
        s.cleaned=true
    end
end

function M.open(id, spec)
    M.close(id,false)
    local index
    for i,row in ipairs(spec.rows or {}) do if enabled(row) then index=i; break end end
    if not index then return false end
    local s={player_id=id,title=spec.title or "MENU",rows=spec.rows,index=index,
        top=math.max(1,index-3),on_confirm=spec.on_confirm,on_cancel=spec.on_cancel,
        font=spec.font_owner or {player_id=id}, owns_font=not spec.font_owner,
        arm=ARM_SECONDS,on_cursor_change=spec.on_cursor_change,
        x=X,y=Y,scale=PANEL_SCALE,text_scale=1.5}
    if spec.property_preview then
        s.scale,s.text_scale=1.5,1.25
        s.x=math.floor(SCREEN_W-PANEL_W*s.scale-8)
        s.y=math.floor((SCREEN_H-PANEL_H*s.scale)/2)
    end
    active[id]=s
    if not Font.allocate(s.font) or not draw(s) then M.close(id,false); return false end
    cursor_changed(s)
    return true
end

local function move(s,dir)
    local old,old_top=s.index,s.top
    for _=1,#s.rows do
        s.index=(s.index-1+dir)%#s.rows+1
        if enabled(s.rows[s.index]) then break end
    end
    if old==s.index then return end
    if s.index<s.top then s.top=s.index
    elseif s.index>s.top+3 then s.top=s.index-3 end
    if s.top~=old_top then draw_rows(s) end
    cursor(s)
    cursor_changed(s)
end

-- Keep the selection state alive until a short tick-based delay has passed.
-- This prevents the same Confirm press from immediately dismissing a native
-- textbox opened by a menu callback.
local function select_row(s,cancel)
    if cancel and not s.on_cancel then return end
    local row=s.rows[s.index]
    -- Inspection rows remain navigable but Confirm must not close the menu.
    if not cancel and (not enabled(row) or row.inspect_only) then return end
    s.pending={callback=cancel and s.on_cancel or s.on_confirm, value=row.id}
    s.delay=SELECT_SECONDS
    UI.clear(s,false)
    if s.owns_font then Font.clear(s.font,false)
    else
        Font.erase(s.font,"menu_title",false)
        for i=1,4 do Font.erase(s.font,"menu_row_"..i,false) end
    end
    s.cleaned=true
end

function M.tick(dt)
    for id,s in pairs(active) do
        if s.pending then
            s.delay=s.delay-dt
            if s.delay<=0 then
                local pending=s.pending
                M.close(id,false)
                if pending.callback then pending.callback(pending.value) end
            end
        else s.arm=math.max(0,s.arm-dt) end
    end
end

Net:on("virtual_input",function(event)
    local s=active[event.player_id]
    if not s or s.arm>0 or s.pending then return end
    local I=Enums.InputEvent
    for _,input in ipairs(event.events or {}) do
        if input.state==Enums.InputState.PRESSED then
            if input.name==I.MOVE_UP or input.name==I.UI_UP then move(s,-1); return
            elseif input.name==I.MOVE_DOWN or input.name==I.UI_DOWN then move(s,1); return
            elseif input.name==I.CONFIRM then select_row(s,false); return
            elseif input.name==I.CANCEL then select_row(s,true); return end
        end
    end
end)
return M
