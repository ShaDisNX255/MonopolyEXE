-- Lightweight selectable list, adapted from shadis_hp MenuAPI.
-- Caller owns player input lock. No net-games/Displayer and no os.clock.
local UI = require("scripts/monopoly/ui")
local Font = require("scripts/monopoly/font")
local Enums = require("scripts/libs/enums")
local Sfx = require("scripts/monopoly/ui_sfx")
local M = {}
local active = {}
local PANEL = "/server/assets/ui/menu2.png"
local LARGE_PANEL = "/server/assets/ui/menu1.png"
local CURSOR = "/server/assets/ui/cursor.png"
local PROFILE_PANEL = "/server/assets/ui/menu3.png"
-- 97x58 original art, enlarged 25% from the previous 2x profile.
local PROFILE_X, PROFILE_Y, PROFILE_SCALE = 234, 85, 2.5
local PROFILE_W, PROFILE_H = 97, 58
local CHIP_SCALE = 1.4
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
    UI.preload(id, LARGE_PANEL)
    UI.preload(id, CURSOR)
    UI.preload(id, PROFILE_PANEL)
    Sfx.preload(id)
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
local function erase_profile(s,disconnected)
    for i=1,6 do Font.erase(s.font,"shop_desc_"..i,disconnected) end
    Font.erase(s.font,"shop_profile_title",disconnected)
    Font.erase(s.font,"shop_profile_price",disconnected)
    s.profile_key=nil
end
local function draw_profile(s)
    local data=s.profile(s.rows[s.index])
    local key=data and data.title
    if s.profile_key and s.profile_key~=key then
        local rec=s.sprites and s.sprites["chip_"..s.profile_key]
        if rec then
            pcall(Net.player_erase_sprite,s.player_id,rec.object)
            if rec.allocated then pcall(Net.player_dealloc_sprite,s.player_id,rec.sprite) end
            s.sprites["chip_"..s.profile_key]=nil
        end
    end
    s.profile_key=key
    -- Title sits inside the top header, clear of the baked-in arrow.
    Font.draw(s.font,"shop_profile_title",data and data.title or (s.profile_back or "LEAVE SHOP"),
        PROFILE_X+24,PROFILE_Y+4,1.35,{z=Z+1,tint=TITLE})
    for i=1,6 do
        if data and data.lines[i] then
            Font.draw(s.font,"shop_desc_"..i,data.lines[i],
                PROFILE_X+100,PROFILE_Y+36+(i-1)*12,1.1,{z=Z+1,tint=TITLE})
        else Font.erase(s.font,"shop_desc_"..i,false) end
    end
    if data then
        -- Center 56x48 art inside the original dark 33x39 preview well.
        local w,h=data.width or 56,data.height or 48
        local scale=CHIP_SCALE*math.min(56/w,48/h)
        local art_x=PROFILE_X+math.floor((4+33/2)*PROFILE_SCALE-w*scale/2)
        local art_y=PROFILE_Y+math.floor((13+39/2)*PROFILE_SCALE-h*scale/2)
        UI.draw(s,"chip_"..key,data.texture,
            {x=art_x,y=art_y,z=Z+2,sx=scale,sy=scale})
        if data.price~=nil then
        local price=data.price.."Z"
        local price_scale=1.35
        local price_x=PROFILE_X+math.floor(PROFILE_W*PROFILE_SCALE)-12-math.ceil(#price*7*price_scale)
        Font.draw(s.font,"shop_profile_price",price,price_x,
            PROFILE_Y+math.floor(PROFILE_H*PROFILE_SCALE)-20,price_scale,
            {z=Z+1,tint=data.price_tint or {r=0,g=100,b=48,color_mode=2}})
        else Font.erase(s.font,"shop_profile_price",false) end
    else
        Font.erase(s.font,"shop_profile_price",false)
        Font.draw(s.font,"shop_desc_1",s.profile_back and "RETURN" or "END VISIT",PROFILE_X+100,PROFILE_Y+36,1.1,{z=Z+1,tint=TITLE})
    end
end
local function cursor_changed(s)
    if s.profile then draw_profile(s) end
    if s.on_cursor_change then
        local ok,err=pcall(s.on_cursor_change,s.rows[s.index])
        if not ok then print("[MonopolyEXE] Menu cursor callback failed: "..tostring(err)) end
    end
end
local function row_signature(row)
    if not row then return "" end
    local tint,right=row.tint or {},row.right_tint or {}
    return table.concat({tostring(row.text),tostring(row.right or ""),
        tostring(row.enabled),tostring(row.info),tostring(row.right_max),tostring(tint.r),tostring(tint.g),
        tostring(tint.b),tostring(tint.color_mode),tostring(right.r),
        tostring(right.g),tostring(right.b),tostring(right.color_mode)}, "|")
end
local function draw_rows(s)
    local ok = true
    s.drawn_rows=s.drawn_rows or {}
    for i=1,s.visible do
        local row = s.rows[s.top+i-1]
        local line = "menu_row_" .. i
        local right_line = "menu_right_" .. i
        local signature=row_signature(row)
        if s.drawn_rows[i]~=signature then
            local drawn=true
            if row then
                local tint = (enabled(row) or row.info) and (row.tint or ROW)
                    or {r=140,g=140,b=140,color_mode=2}
                local k=s.scale/PANEL_SCALE
                local y=s.y+math.floor((32+(i-1)*26)*k)
                local right=s.large and row.right and tostring(row.right):sub(1,row.right_max or 6)
                if not Font.draw(s.font,line,tostring(row.text):sub(1,right and 16 or 20),
                    s.x+math.floor(26*k),y,s.text_scale,{z=Z+1,tint=tint}) then drawn=false end
                if right then
                    -- Right-align the status column inside the large panel.
                    local rx=s.x+math.floor(258*k)-math.floor(#right*7*s.text_scale)
                    if not Font.draw(s.font,right_line,right,rx,y,s.text_scale,
                        {z=Z+1,tint=row.right_tint or tint}) then drawn=false end
                else Font.erase(s.font,right_line,false) end
            else Font.erase(s.font,line,false); Font.erase(s.font,right_line,false) end
            if drawn then s.drawn_rows[i]=signature else ok=false end
        end
    end
    return ok
end
local function draw(s)
    local k=s.scale/PANEL_SCALE
    -- Give each texture its own sprite and object ID. Never rebind the
    -- same native sprite ID to a differently sized panel across menus.
    local panel_key=s.large and "panel_large" or "panel_small"
    local panel_path=s.large and LARGE_PANEL or PANEL
    if not UI.draw(s,panel_key,panel_path,{x=s.x,y=s.y,z=Z,sx=s.scale,sy=s.scale}) then return false end
    if not Font.draw(s.font,"menu_title",s.title:sub(1,18),
        s.x+math.floor(34*k),s.y+math.floor(2*k),s.text_scale,{z=Z+1,tint=s.title_tint or TITLE}) then
        return false
    end
    if s.profile and not UI.draw(s,"shop_profile_panel",PROFILE_PANEL,
        {x=PROFILE_X,y=PROFILE_Y,z=Z,sx=PROFILE_SCALE,sy=PROFILE_SCALE}) then return false end
    return draw_rows(s) and cursor(s)
end

function M.close(id, disconnected)
    local s=active[id]
    if not s then return end
    active[id]=nil -- invalidate before any cleanup or callback
    if not s.cleaned then
        UI.clear(s,disconnected)
        if s.profile then erase_profile(s,disconnected) end
        if s.owns_font then Font.clear(s.font,disconnected)
        else
            Font.erase(s.font,"menu_title",disconnected)
            for i=1,s.visible do
                Font.erase(s.font,"menu_row_"..i,disconnected)
                Font.erase(s.font,"menu_right_"..i,disconnected)
            end
        end
        s.cleaned=true
    end
end

-- Suspend a menu without losing its cursor, data or closures. Queued
-- selections are discarded; the player must confirm again after reconnect.
function M.suspend(id,disconnected)
    local s=active[id]
    if not s then return nil end
    M.close(id,disconnected)
    s.pending,s.delay=nil,nil
    return s
end
function M.resume(id,s)
    if not s then return true end
    M.close(id,false)
    s.player_id=id
    if s.owns_font then s.font={player_id=id} end
    s.cleaned,s.drawn_rows,s.pending,s.delay=nil,nil,nil,nil
    s.arm=ARM_SECONDS
    active[id]=s
    if not Font.allocate(s.font) or not draw(s) then M.close(id,false); return false end
    cursor_changed(s)
    return true
end

function M.open(id, spec)
    M.close(id,false)
    local index
    for i,row in ipairs(spec.rows or {}) do
        if enabled(row) then
            index=index or i
            if spec.initial_id~=nil and row.id==spec.initial_id then index=i; break end
        end
    end
    if not index then return false end
    local visible=spec.large and 8 or 4
    local s={player_id=id,title=spec.title or "MENU",title_tint=spec.title_tint,rows=spec.rows,index=index,
        top=math.max(1,index-visible+1),on_confirm=spec.on_confirm,on_cancel=spec.on_cancel,
        visible=visible,large=spec.large,live=spec.live,
        font=spec.font_owner or {player_id=id}, owns_font=not spec.font_owner,
        arm=ARM_SECONDS,on_cursor_change=spec.on_cursor_change,
        on_horizontal=spec.on_horizontal,profile=spec.profile,profile_back=spec.profile_back,
        x=X,y=Y,scale=PANEL_SCALE,text_scale=1.5}
    if spec.profile then
        -- Slightly narrower list keeps both panels inside the 480px screen.
        s.x,s.y,s.scale,s.text_scale=4,59,1.6,1.25
    elseif spec.large then
        s.x=math.floor((SCREEN_W-142*PANEL_SCALE)/2)
        s.y=math.floor((SCREEN_H-126*PANEL_SCALE)/2)
    elseif spec.property_preview then
        s.scale,s.text_scale=1.5,1.25
        s.x=math.floor(SCREEN_W-PANEL_W*s.scale-8)
        s.y=math.floor((SCREEN_H-PANEL_H*s.scale)/2)
    end
    active[id]=s
    if not Font.allocate(s.font) or not draw(s) then M.close(id,false); return false end
    cursor_changed(s)
    return true
end

-- Live lobby row replacement preserves the cursor ID when possible and
-- redraws only changed text; no allocation churn or idle sprite packets.
function M.set_rows(id,rows)
    local s=active[id]
    if not s or s.pending then return false end
    local old_id=s.rows[s.index].id
    local index,first
    for i,row in ipairs(rows) do
        if enabled(row) then
            first=first or i
            if row.id==old_id then index=i end
        end
    end
    if not first then return false end
    local old_index,old_top=s.index,s.top
    s.rows,s.index=rows,index or first
    s.top=math.max(1,math.min(s.top,#rows-s.visible+1))
    if s.index<s.top then s.top=s.index
    elseif s.index>=s.top+s.visible then s.top=s.index-s.visible+1 end
    if not draw_rows(s) then return false end
    if old_index~=s.index or old_top~=s.top then
        if not cursor(s) then return false end
    end
    if s.rows[s.index].id~=old_id then cursor_changed(s) end
    return true
end

local function move(s,dir)
    local old,old_top=s.index,s.top
    for _=1,#s.rows do
        s.index=(s.index-1+dir)%#s.rows+1
        if enabled(s.rows[s.index]) then break end
    end
    if old==s.index then return end
    Sfx.play(s.player_id,"select")
    if s.index<s.top then s.top=s.index
    elseif s.index>=s.top+s.visible then s.top=s.index-s.visible+1 end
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
    local back=cancel or row.id=="back" or row.id=="exit" or row.id=="decline"
    Sfx.play(s.player_id,back and "cancel" or "choose")
    -- Live menus have synchronous callbacks only: selection does not tear
    -- down/reallocate the panel. Keep native dialogue callers on old path.
    if s.live then
        local callback=cancel and s.on_cancel or s.on_confirm
        s.arm=SELECT_SECONDS
        if callback then callback(row.id) end
        return
    end
    s.pending={callback=cancel and s.on_cancel or s.on_confirm, value=row.id}
    s.delay=SELECT_SECONDS
    UI.clear(s,false)
    if s.profile then erase_profile(s,false) end
    if s.owns_font then Font.clear(s.font,false)
    else
        Font.erase(s.font,"menu_title",false)
        for i=1,s.visible do
            Font.erase(s.font,"menu_row_"..i,false)
            Font.erase(s.font,"menu_right_"..i,false)
        end
    end
    s.cleaned=true
end

function M.tick(dt)
    local ready={}
    for id,s in pairs(active) do
        if s.pending then
            s.delay=s.delay-dt
            if s.delay<=0 then ready[#ready+1]={id=id,s=s} end
        else s.arm=math.max(0,s.arm-dt) end
    end
    for _,entry in ipairs(ready) do
        local id,s=entry.id,entry.s
        if active[id]==s then
            local pending=s.pending
            M.close(id,false)
            if pending.callback then pending.callback(pending.value) end
        end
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
            elseif s.on_horizontal and (input.name==I.MOVE_LEFT or input.name==I.UI_LEFT) then
                if s.on_horizontal(-1) then Sfx.play(s.player_id,"select") end
                return
            elseif s.on_horizontal and (input.name==I.MOVE_RIGHT or input.name==I.UI_RIGHT) then
                if s.on_horizontal(1) then Sfx.play(s.player_id,"select") end
                return
            elseif input.name==I.CONFIRM then select_row(s,false); return
            elseif input.name==I.CANCEL then select_row(s,true); return end
        end
    end
end)
return M

