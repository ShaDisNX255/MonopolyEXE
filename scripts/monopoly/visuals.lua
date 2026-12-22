-- Shared board visuals and individual match HUDs.
local Font = require("scripts/monopoly/font")
local Mystery = require("scripts/monopoly/mystery")
local V = {}
local Opponents=require("scripts/monopoly/opponent_hud")
local Chips=require("scripts/monopoly/chips")
local Names=require("scripts/monopoly/names")
local Audience=require("scripts/monopoly/audience")
local Rounds=require("scripts/monopoly/rounds")
local Boards=require("scripts/monopoly/boards")
local Direction=require("scripts/libs/direction")
local DEV_ASSETS={"prog","normal-navi-bn4_green"}
local GREEN, BLUE = 28, 20

local function attempt(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("[MonopolyEXE] " .. label .. " failed: " .. tostring(err)) end
    return ok
end

V.preload = Font.preload
function V.clear_hud(p,disconnected)
    Opponents.clear(p,disconnected)
    Font.clear(p,disconnected)
end
V.refresh_opponents=Opponents.refresh

-- Bright colored HUD lettering with a small dark shadow, so labels remain
-- legible over changing board backgrounds. Keep cash digits untouched.
local GOLD={r=255,g=213,b=96,color_mode=2}
local CYAN={r=134,g=220,b=255,color_mode=2}
local MINT={r=158,g=246,b=177,color_mode=2}
function V.show_spectator(p)
    Font.allocate(p)
    Font.draw(p,"spectator","SPECTATING",8,42,1.65,{tint=GOLD,shadow=true})
    Font.draw(p,"spectator_leave","CANCEL TO LEAVE",8,88,1,{tint=CYAN,shadow=true})
end
function V.show_spectator_result(p,headline)
    local scale=math.min(1.5,464/(math.max(1,#headline)*7))
    Font.draw(p,"spectator_result",headline,math.max(8,math.floor((480-#headline*7*scale)/2)),125,scale,
        {z=270,tint=GOLD,shadow=true})
end
function V.update_money(p)
    Font.draw(p,"seat","P" .. p.seat,8,42,2,{tint=Boards.player(p).colors[p.seat].tint,shadow=true})
    Font.draw(p,"money",p.money .. "Z",50,40,2,
        {style="GRADIENT_GREEN",tint=MINT,shadow=true})
end

function V.show_modifier(p)
    if p.roll_chip then
        local text=p.roll_chip=="double" and "FULLCUST TWO DICE" or "QUICKGAUGE PLUS 2"
        if p.roll_modifier=="hpmemory" then text=text.." HP PLUS 2"
        elseif p.roll_modifier=="bugfrag" then text=text.." BUGFRAG" end
        Font.draw(p,"modifier",text,8,88,1,{tint=MINT,shadow=true})
    elseif p.roll_modifier=="hpmemory" then
        Font.draw(p,"modifier","HPMEMORY NEXT ROLL",8,88,1,{tint=MINT,shadow=true})
    elseif p.roll_modifier=="bugfrag" then
        Font.draw(p,"modifier","BUGFRAG NEXT ROLL",8,88,1,
            {tint={r=255,g=138,b=112,color_mode=2},shadow=true})
    else Font.erase(p,"modifier",false) end
end

function V.show_chip(p)
    local list=Chips.inventory(p)
    if #list>0 then
        Font.draw(p,"chip","CHIPS "..table.concat(list," ")..(p.chip_used and " LOCKED" or ""),8,100,1,
            {tint=GOLD,shadow=true})
    elseif p.chip_used then
        Font.draw(p,"chip","CHIP USED",8,100,1,{tint=GOLD,shadow=true})
    else Font.erase(p,"chip",false) end
    local shield=p.shield
    if shield then
        local text=shield=="invis" and ("INVIS "..p.invis_remaining.." TURNS 1 SLOT") or
            (shield=="barrier" and "BARRIER READY" or "ANTIDMG READY")
        Font.draw(p,"shield",text,8,112,1,{tint=CYAN,shadow=true})
    else Font.erase(p,"shield",false) end
end

-- Draw only on second changes or a half-second color pulse in the last 5s.
-- The number never disappears and no deadline is altered.
function V.show_timer(g,seconds)
    for _,p in ipairs(Audience.all(g)) do
        local frozen=g.trade_wait and g.trade_wait.a==p
        local shown=frozen and math.ceil(math.max(0,g.turn_remaining or 0)) or seconds
        local label=g.trade_wait and not frozen and "TRADE " or "TIME "
        local text=shown and (label..shown.."S") or nil
        local pulse=not frozen and shown and shown<=5 and math.floor((g.ui_elapsed or 0)*2)%2==1
        local key=text and (text..(frozen and " frozen" or (pulse and " bright" or ""))) or nil
        if not p.offline and not p.result_left and Net.is_player(p.player_id) and p.timer_text~=key then
            p.timer_text=key
            if text then
                local tint=pulse and {r=255,g=220,b=180,color_mode=2}
                    or (frozen and CYAN or (shown<=10 and {r=255,g=120,b=100,color_mode=2}
                    or (shown<=20 and GOLD or {r=225,g=241,b=255,color_mode=2})))
                Font.draw(p,"timer",text,365,42,1.5,{tint=tint,shadow=true})
            else Font.erase(p,"timer",false) end
        end
    end
end

function V.show_turn(g, active)
    for _, p in ipairs(Audience.all(g)) do
        Font.draw(p, "turn", p == active and "YOUR TURN" or
            ("P" .. active.seat .. " TURN"), 8, 64, 1,
            {tint=p==active and GOLD or CYAN,shadow=true})
        Font.draw(p, "round", Rounds.progress(g), 8, 76, 1,
            {tint=CYAN,shadow=true})
    end
end

function V.show_trade_wait(a,b)
    Font.draw(a,"turn","WAITING FOR P"..b.seat,8,64,1,{tint=GOLD,shadow=true})
end

function V.show_pause(g)
    local seats,seconds={},nil
    for _,p in ipairs(g.players) do
        if p.offline and not p.forfeit_pending then
            seats[#seats+1]=Names.short(p,10)
            seconds=seconds and math.min(seconds,p.reconnect_left) or p.reconnect_left
        end
    end
    local line="WAITING FOR "..table.concat(seats," ")
    local timer=math.ceil(seconds or 0).."S TO RECONNECT"
    for _,p in ipairs(Audience.all(g)) do
        if not p.offline and not p.forfeit_pending and Net.is_player(p.player_id) then
            Font.allocate(p)
            if p.timer_text then Font.erase(p,"timer",false); p.timer_text=nil end
            if p.pause_text~=line or p.pause_timer~=timer then
                p.pause_text,p.pause_timer=line,timer
                local scale=math.min(1.5,464/(#line*7))
                Font.draw(p,"pause_title",line,math.max(8,math.floor((480-#line*7*scale)/2)),125,scale,
                    {z=270,tint=GOLD,shadow=true})
                Font.draw(p,"pause_timer",timer,math.floor((480-#timer*10.5)/2),150,1.5,
                    {z=270,tint=CYAN,shadow=true})
            end
        end
    end
end
function V.clear_pause(p,disconnected)
    Font.erase(p,"pause_title",disconnected)
    Font.erase(p,"pause_timer",disconnected)
    p.pause_text,p.pause_timer=nil,nil
end
function V.release(g,space)
    local entry=g.original_tiles and g.original_tiles[space]
    if entry then
        attempt("Release property",function()
            local t=entry.tile
            Net.set_tile(Boards.match(g).area,entry.x,entry.y,entry.z,t.gid,
                t.flipped_horizontally,t.flipped_vertically,t.rotated)
        end)
    end
    local bot=g.dev_bots and g.dev_bots[space]
    if bot and Net.is_bot(bot) then Net.remove_bot(bot,false) end
    if g.dev_bots then g.dev_bots[space]=nil end
    g.owners[space],g.levels[space]=nil,nil
end
function V.show_results(g)
    for _, p in ipairs(Audience.all(g)) do
        Font.draw(p, "turn", "GAME OVER", 8, 64, 1,{tint=GOLD,shadow=true})
    end
end

function V.shuffle_data(g)
    local board=Boards.match(g)
    local blue=Mystery.next_blue(g.blue_id,nil,board)
    if attempt("Mystery Data recolor", function()
        for _, id in pairs(board.mystery_spaces) do
            local object = assert(Net.get_object_by_id(Boards.match(g).area, id), "Missing Mystery Data " .. id)
            if not g.original_objects[id] then g.original_objects[id] = object.data end
            local data = {}
            for k, v in pairs(object.data) do data[k] = v end
            data.gid = id == blue and BLUE or GREEN
            Net.set_object_data(Boards.match(g).area, id, data)
        end
    end) then
        g.blue_id = blue
        print("[MonopolyEXE] Blue Mystery Data: object " .. blue)
    end
end

function V.begin(g)
    g.original_tiles = {}
    g.original_objects = {}
    V.shuffle_data(g)
    for _,p in ipairs(Audience.all(g)) do
        if p.seat then Font.allocate(p); V.update_money(p)
        else V.show_spectator(p) end
    end
    V.refresh_opponents(g)
end

-- Only successful purchases change ownership tiles.
function V.claim(g, p, point, space)
    attempt("Property recolor", function()
        local x, y, z = math.floor(point.x), math.floor(point.y), math.floor(point.z)
        if not g.original_tiles[space] then
            local tile = assert(Net.get_tile(Boards.match(g).area, x, y, z), "Missing floor tile")
            g.original_tiles[space] = {x=x, y=y, z=z, tile=tile}
        end
        local gid = Boards.match(g).colors[p.seat].gid
        Net.set_tile(Boards.match(g).area, x, y, z, gid)
        print("[MonopolyEXE] P" .. p.seat .. " property " .. space .. " -> GID " .. gid)
    end)
end

-- One visual bot per developed space. Ownership changes do not change its level.
function V.develop(g,space,point,level)
    g.dev_bots=g.dev_bots or {}
    local asset=DEV_ASSETS[level]
    local marker=Net.get_object_by_id(Boards.match(g).area,Boards.match(g).dev_ids[space])
    if not marker or not asset then return false end
    local old=g.dev_bots[space]
    local id
    if not attempt("Development spawn",function()
        id=assert(Net.create_bot({name="",area_id=Boards.match(g).area,warp_in=false,solid=false,
            texture_path="/server/assets/"..asset..".png",
            animation_path="/server/assets/"..asset..".animation",
            x=marker.x,y=marker.y,z=marker.z,
            direction=Direction.diagonal_from_points(marker,point)}))
    end) then return false end
    if old and Net.is_bot(old) then Net.remove_bot(old,false) end
    g.dev_bots[space]=id
    return true
end
function V.development_mug(g,space)
    local level=g.levels[space] or 0
    if level>0 then return "/server/assets/"..DEV_ASSETS[level].."_mug.png",
        "/server/assets/mug.animation" end
end
function V.conveyor_color(g,space,color)
    local event=Boards.match(g).conveyors and Boards.match(g).conveyors[space]
    if not event or not event.gids[color] then return false end
    g.event_tiles=g.event_tiles or {}
    return attempt("Conveyor color",function()
        if not g.event_tiles[space] then
            local tile=assert(Net.get_tile(Boards.match(g).area,event.x,event.y,event.z))
            g.event_tiles[space]={x=event.x,y=event.y,z=event.z,tile=tile}
        end
        Net.set_tile(Boards.match(g).area,event.x,event.y,event.z,event.gids[color])
        g.conveyor_colors=g.conveyor_colors or {}
        g.conveyor_colors[space]=color
    end)
end
function V.show_synchro(p)
    if p.full_synchro then
        Font.draw(p,"synchro","FULL SYNCHRO",8,124,1,{tint=GOLD,shadow=true})
    else Font.erase(p,"synchro",false) end
end
function V.restore_board(g)
    for _,id in pairs(g.dev_bots or {}) do
        if Net.is_bot(id) then Net.remove_bot(id,false) end
    end
    g.dev_bots={}
    for _, entry in pairs(g.original_tiles or {}) do
        attempt("Restore tile", function()
            local t = entry.tile
            Net.set_tile(Boards.match(g).area, entry.x, entry.y, entry.z, t.gid,
                t.flipped_horizontally, t.flipped_vertically, t.rotated)
        end)
    end
    for _,entry in pairs(g.event_tiles or {}) do
        attempt("Restore event tile",function()
            local t=entry.tile
            Net.set_tile(Boards.match(g).area,entry.x,entry.y,entry.z,t.gid,
                t.flipped_horizontally,t.flipped_vertically,t.rotated)
        end)
    end
    g.event_tiles,g.conveyor_colors={},{}
    for id, data in pairs(g.original_objects or {}) do
        attempt("Restore Mystery Data", function()
            Net.set_object_data(Boards.match(g).area, id, data)
        end)
    end
    g.original_tiles, g.original_objects = {}, {}
end

return V
