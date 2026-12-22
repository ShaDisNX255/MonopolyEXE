-- Table 2 lab is opt-in and deliberately bypasses the public lobby.
local LabConfig=require("scripts/monopoly/table2_test_config")
if LabConfig.enabled then
    require("scripts/monopoly/table2_test").install(LabConfig)
    return
end
-- MonopolyEXE public beta: reconnect recovery and rules guide.
local Direction = require("scripts/libs/direction")
local Visuals = require("scripts/monopoly/visuals")
local Config = require("scripts/monopoly/config")
local Rounds = require("scripts/monopoly/rounds")
local Economy = require("scripts/monopoly/economy")
local Menu = require("scripts/monopoly/menu")
local Actions = require("scripts/monopoly/actions")
local Mystery = require("scripts/monopoly/mystery")
local Chips = require("scripts/monopoly/chips")
local Preview = require("scripts/monopoly/attack_preview")
local ChipMenu = require("scripts/monopoly/chip_menu")
local LobbyView = require("scripts/monopoly/lobby_view")
local VirusSelect = require("scripts/monopoly/virus_select")
local Dialog = require("scripts/monopoly/timed_dialog")
local Dice = require("scripts/monopoly/dice_view")
local Shops = require("scripts/monopoly/shops")
local Recovery = require("scripts/monopoly/recovery")
local Rules = require("scripts/monopoly/rules")
local Font = require("scripts/monopoly/font")
local Names = require("scripts/monopoly/names")
local Inventory = require("scripts/monopoly/inventory")
local Audience = require("scripts/monopoly/audience")
local Enums = require("scripts/libs/enums")

local Boards=require("scripts/monopoly/boards")
local Expanded=require("scripts/monopoly/table2_rules")
local Synchro=require("scripts/monopoly/synchro_visual")
local board=Boards.classic
local LOBBY, BOARD = "default", board.area
local MIN_PLAYERS, MAX_PLAYERS = board.min_players, board.max_players
local STEP_SECONDS, ARRIVAL_SECONDS = 0.40, 0.50
local TRANSFER_TIMEOUT = 60
local MUG = "resources/ow/prog/prog_mug.png"
local MUG_ANIM = "resources/ow/prog/prog_mug.animation"
local MYSTERY_SFX = "/server/assets/sfx/item_get.ogg"
local Pieces=require("scripts/monopoly/pieces")
-- One match at a time: the active layout remains bound until cleanup.
local classic_spaces,classic_holding=Boards.load(board)
local spaces,holding=classic_spaces,classic_holding
local expanded_spaces,expanded_holding=Boards.load(Boards.expanded)
local spawn = assert(Net.get_object_by_name(LOBBY, "Bot Spawn"), "Missing lobby Bot Spawn")
local host_id = Net.create_bot({
    name="", area_id=LOBBY, solid=true,
    texture_path="/server/assets/prog.png",
    animation_path="/server/assets/prog.animation",
    x=spawn.x, y=spawn.y, z=spawn.z,
    direction=Direction.DOWN_RIGHT,
})

-- Prefer the user's Tiled marker. Main may still have the older map; in
-- that case choose an adjacent walkable floor tile without editing the map.
local ok,rule_spawn=pcall(Net.get_object_by_name,LOBBY,"Bot Spawn2")
if not ok then rule_spawn=nil end
if not rule_spawn then
    for _,offset in ipairs({{1,0},{0,1},{-1,0},{0,-1},{2,0},{0,2}}) do
        local x,y=spawn.x+offset[1],spawn.y+offset[2]
        local success,tile=pcall(Net.get_tile,LOBBY,math.floor(x),math.floor(y),math.floor(spawn.z))
        if success and tile and tile.gid and tile.gid>0 then
            rule_spawn={x=x,y=y,z=spawn.z}; break
        end
    end
end
local rules_id
if rule_spawn then
    rules_id=Net.create_bot({name="",area_id=LOBBY,solid=true,warp_in=false,
        texture_path="/server/assets/normal-navi-bn4_green.png",
        animation_path="/server/assets/normal-navi-bn4_green.animation",
        x=rule_spawn.x,y=rule_spawn.y,z=rule_spawn.z,
        direction=Direction.DOWN_LEFT})
end
local lobby, game
local pause_match,try_resume,forfeit_player,tick_recovery,release_player,settle_bankruptcy
local open_player_turn,next_turn,show_results,complete_turn,resolve_landing,execute_chip
local prompts = {}
local reconnect_candidates={}
local return_pending = {} -- Keep late transfer recovery independent of game lifetime.
local spectate_pending = {} -- Guest transfers are not gameplay participants.
local function log(message) print("[MonopolyEXE] " .. message) end
local function in_area(id, area)
    return Net.is_player(id) and Net.get_player_area(id) == area
end
local function copy_pos(p) return {x=p.x, y=p.y, z=p.z} end
local function find_player(g, id)
    for _, p in ipairs(g.players) do
        if p.player_id == id then return p end
    end
end
local function ready_count(l)
    local n = 0
    for _, p in ipairs(l.players) do if p.ready then n = n + 1 end end
    return n
end
local function status(l)
    return Boards.match(l).label .. ": " .. #l.players .. "/" .. Boards.match(l).max_players ..
        " PLAYERS, " .. ready_count(l) .. "/" .. #l.players .. " READY."
end
local function register(l, id, ready)
    local p = {player_id=id, name=Net.get_player_name(id), ready=ready}
    l.players[#l.players + 1] = p
    log(p.name .. " joined lobby; " .. status(l))
    return p
end
local function leave_lobby(l, id)
    if lobby ~= l then return end
    for i, p in ipairs(l.players) do
        if p.player_id == id then
            table.remove(l.players, i)
            log(p.name .. " left lobby")
            break
        end
    end
    if #l.players == 0 then lobby = nil
    elseif l.host == id then
        l.host = l.players[1].player_id
        l.players[1].ready = true
        log("Lobby host reassigned to " .. l.players[1].name)
    end
end

-- A per-player token prevents stale asynchronous lobby replies from changing
-- a newer menu or a game that has already begun.
local function finish_menu(id, token)
    if prompts[id] ~= token then return end
    prompts[id] = nil
    Menu.close(id, not Net.is_player(id))
    if Net.is_player(id) then Net.unlock_player_input(id) end
end
local function ask_menu(id, token, text, callback)
    Async.question_player(id, text, MUG, MUG_ANIM).and_then(function(response)
        if prompts[id] ~= token then return end
        if response == nil or not in_area(id, LOBBY) then
            finish_menu(id, token)
            return
        end
        callback(response == 1)
    end)
end
local function message_menu(id, token, text)
    Async.message_player(id, text, MUG, MUG_ANIM).and_then(function()
        finish_menu(id, token)
    end)
end

-- Predict occupancy with p on index, even before its logical move completes.
-- Retain the proven seat offsets only when a tile is shared.
local function piece_point(g, p, index)
    return Pieces.point(g,spaces,p,index)
end

-- Only adjust stationary pieces on the affected tiles, after the step lands.
-- The moving piece has already reached its occupancy-aware destination.
local function reflow_tile(g, index, moving)
    for _, p in ipairs(g.players) do
        if p ~= moving and p.position == index and p.bot_id then
            local target = piece_point(g, p, index)
            local current = Net.get_bot_position(p.bot_id)
            if math.abs(current.x-target.x) > 0.001 or
                math.abs(current.y-target.y) > 0.001 or
                math.abs(current.z-target.z) > 0.001 then
                Net.move_bot(p.bot_id, target.x, target.y, target.z)
                Synchro.move(p,target)
            end
        end
    end
end

local function remove_piece(p)
    Synchro.clear(p)
    if not p.bot_id then return end
    local id = p.bot_id
    if Net.is_bot(id) then Net.remove_bot(id, false) end
    log("Piece " .. tostring(id) .. " still exists: " ..
        tostring(Net.is_bot(id)) .. "; board bots remaining: " .. #Net.list_bots(BOARD))
    p.bot_id = nil
end

local function complete_return(id)
    local p = return_pending[id]
    if not p then return end
    return_pending[id] = nil
    if Net.is_player(id) then
        Visuals.clear_hud(p, false)
        Net.unlock_player_camera(id)
        Net.unlock_player_input(id)
        if p.return_notice then
            local notice=p.return_notice
            p.return_notice=nil
            Net.message_player(id,notice,MUG,MUG_ANIM)
        end
    end
end
local function request_return(p)
    local id = p.player_id
    if not Net.is_player(id) then return end
    return_pending[id] = p
    p.return_elapsed = 0
    local pos = p.lobby_position
    Net.transfer_player(id, LOBBY, false, pos.x, pos.y, pos.z, p.lobby_direction)
end
-- Leaving as a spectator is independent of turn state and reconnect recovery.
local function leave_spectator(g,p,disconnected,return_to_lobby)
    if not Audience.remove(g,p) then return end
    Dice.remove_viewer(g,p,disconnected)
    Menu.close(p.player_id,disconnected)
    Visuals.clear_hud(p,disconnected)
    if not disconnected and Net.is_player(p.player_id) then
        Net.unlock_player_camera(p.player_id)
        if return_to_lobby then request_return(p)
        else Net.unlock_player_input(p.player_id) end
    end
    log(Names.display(p).." stopped spectating")
end
Net:on("virtual_input",function(event)
    local g=game
    local p=g and Audience.find(g,event.player_id)
    if not p or p.spectator_offer or p.spectator_arm>0 then return end
    for _,input in ipairs(event.events or {}) do
        if input.state==Enums.InputState.PRESSED and input.name==Enums.InputEvent.CANCEL then
            leave_spectator(g,p,false,true)
            return
        end
    end
end)

-- Spectators join an already-running board without claiming a player seat.
local function enter_spectator(g,p)
    if game~=g or not Audience.can_watch(g) or not in_area(p.player_id,BOARD) then return false end
    for _,indicator in ipairs(g.attack_indicators or {}) do
        Net.exclude_object_for_player(p.player_id,indicator)
    end
    p.spectator_offer=nil
    p.spectator_arm=.8
    p.arrived=true
    Font.erase(p,"timer",false)
    p.timer_text=nil
    Net.lock_player_input(p.player_id)
    Visuals.show_spectator(p)
    local tracked=g.phase=="chip_push" and g.push_target or g.active
    if not tracked or tracked.disqualified then tracked=g.players[1] end
    if tracked and tracked.bot_id then Net.track_with_player_camera(p.player_id,tracked.bot_id) end
    if g.active and not g.active.disqualified then Visuals.show_turn(g,g.active) end
    Visuals.refresh_opponents(g)
    if g.paused then Visuals.show_pause(g)
    else
        Visuals.show_timer(g,Dialog.remaining(g))
        Dice.add_viewer(g,p)
    end
    log(Names.display(p).." is spectating")
    return true
end
local function decide_spectate(g,p,yes)
    if game~=g or Audience.find(g,p.player_id)~=p or not p.spectator_offer then return end
    Menu.close(p.player_id,not Net.is_player(p.player_id))
    if yes and enter_spectator(g,p) then return end
    p.spectator_offer=nil
    leave_spectator(g,p,false,true)
end
local function offer_spectate(g,p)
    p.spectator_offer=Config.spectate_offer_seconds
    Audience.add(g,p)
    Net.lock_player_input(p.player_id)
    local rows={
        {id="lost",text="YOU WENT BANKRUPT",enabled=false,info=true,tint={r=155,g=42,b=42,color_mode=2}},
        {id="released1",text="YOUR PROPERTIES",enabled=false,info=true},
        {id="released2",text="RETURNED TO BANK",enabled=false,info=true},
        {id="prompt",text="SPECTATE THE MATCH",enabled=false,info=true},
        {id="yes",text="YES",tint={r=0,g=105,b=35,color_mode=2}},
        {id="no",text="NO - RETURN TO LOBBY"},
    }
    if not Menu.open(p.player_id,{title="BANKRUPT",large=true,font_owner=p,rows=rows,
        initial_id="yes",on_confirm=function(choice) decide_spectate(g,p,choice=="yes") end,
        on_cancel=function() decide_spectate(g,p,false) end}) then
        decide_spectate(g,p,false)
    end
end
local function guest_allowed(g,id)
    if not Audience.can_watch(g) or not in_area(id,LOBBY) or return_pending[id] or spectate_pending[id]
        or Net.is_player_in_widget(id) then return false end
    local ok,secret=pcall(Net.get_player_secret,id)
    return ok and Audience.can_join(g,id,secret)
end
local function complete_spectate_transfer(g,p)
    local id=p.player_id
    if spectate_pending[id]~=p then return end
    spectate_pending[id]=nil
    if game~=g or not Audience.can_watch(g) or not in_area(id,BOARD) then
        request_return(p); return
    end
    Audience.add(g,p)
    if not enter_spectator(g,p) then leave_spectator(g,p,false,true) end
end
local function start_spectate(id,token)
    local g=game
    if prompts[id]~=token or not guest_allowed(g,id) then return false end
    local p={player_id=id,name=Net.get_player_name(id),spectator_guest=true,board=g.board,
        lobby_position=copy_pos(Net.get_player_position(id)),
        lobby_direction=Net.get_player_direction(id),match=g,transfer_elapsed=0}
    prompts[id]=nil
    Menu.close(id,false)
    reconnect_candidates[id]=nil
    spectate_pending[id]=p
    local ok=pcall(function()
        Net.lock_player_input(id)
        -- Transfer to a holding point, never spawn a new board piece.
        for _,member in ipairs(g.players) do
            if member.texture then
                Net.provide_asset_for_player(id,member.texture)
                Net.provide_asset_for_player(id,member.animation)
            end
        end
        local point=holding[1]
        Net.transfer_player(id,BOARD,false,point.x,point.y,point.z)
    end)
    if not ok and spectate_pending[id]==p then
        spectate_pending[id]=nil
        -- A failed transfer may still arrive; use normal return tracking.
        return_pending[id]=p
        p.return_elapsed=0
        if in_area(id,BOARD) then request_return(p) end
    end
    return true
end

local function finish_game(g, reason, disconnected_id)
    if game ~= g or g.phase == "ending" then return end
    g.phase = "ending" -- invalidate all old turn callbacks immediately
    g.paused,g.pause_menus,g.paused_preview=nil,nil,nil
    log("Ending match: " .. reason)
    Preview.clear(g)
    VirusSelect.close_all(g,disconnected_id)
    Dice.clear(g,disconnected_id)
    Dialog.clear(g,disconnected_id)
    Dialog.stop_turn(g)
    for _, p in ipairs(Audience.everyone(g)) do
        if p.spectator_offer and not p.return_notice then
            p.return_notice="YOU WENT BANKRUPT! THE MATCH HAS ENDED."
        end
        local disconnected = p.player_id == disconnected_id or not Net.is_player(p.player_id)
        Menu.close(p.player_id, disconnected)
        Visuals.clear_hud(p, disconnected)
        if not disconnected then Net.unlock_player_camera(p.player_id) end
    end
    for _, p in ipairs(Audience.everyone(g)) do remove_piece(p) end
    Visuals.restore_board(g)
    game = nil
    reconnect_candidates={}
    -- Pending guest transfers can finish after the board is cleaned up.
    for id,p in pairs(spectate_pending) do
        if p.match==g then
            spectate_pending[id]=nil
            if id~=disconnected_id and Net.is_player(id) then
                return_pending[id]=p
                p.return_elapsed=0
                if in_area(id,BOARD) then request_return(p) end
            end
        end
    end
    for _, p in ipairs(Audience.everyone(g)) do
        local id = p.player_id
        if id ~= disconnected_id and Net.is_player(id) then
            -- A transfer still in flight may complete after the abort. Keep
            -- its reservation until the transfer event or timeout.
            if p.arrived or not p.transfer_requested then
                if in_area(id, LOBBY) then
                    Net.unlock_player_input(id)
                else
                    request_return(p)
                end
            else
                return_pending[id] = p
                p.return_elapsed = 0
                if in_area(id, BOARD) then request_return(p) end
            end
        end
    end
    log("Match cleanup complete; board bots remaining: " .. #Net.list_bots(BOARD))
end

local function start_match(l, id, round_limit)
    if lobby ~= l or l.host ~= id or game or next(return_pending) then return false end
    local selected=Boards.match(l)
    if #l.players < selected.min_players or #l.players>selected.max_players or ready_count(l) ~= #l.players then return false end
    for _, p in ipairs(l.players) do
        -- The host has just answered the start question. Its response callback
        -- may run before the engine clears the busy flag, as in Phase 1.
        local token=prompts[p.player_id]
        if not in_area(p.player_id, LOBBY) then return false end
        -- An open live lobby is safe to transfer from, but not a confirmation
        -- submenu or another native widget. Closed-menu players must be free.
        if token then
            if not token.live or token.mode~="lobby" or Net.is_player_in_widget(p.player_id) then
                return false
            end
        elseif p.player_id~=id and Net.is_player_busy(p.player_id) then return false end
    end
    local g = {board=selected,seat_count=#l.players,players=l.players, order={}, phase="transferring", elapsed=0, turn=0,
        round_limit=round_limit}
    -- Require distinct stable identities so a reconnect cannot claim a
    -- different seat. Secrets remain in memory and are never displayed/logged.
    local seen={}
    for _,p in ipairs(g.players) do
        local ok,secret=pcall(Net.get_player_secret,p.player_id)
        if not ok or type(secret)~="string" or secret=="" or seen[secret] then
            log("Cannot start: missing or duplicate player identity")
            return false
        end
        seen[secret]=true
        p.secret=secret
    end
    BOARD=selected.area
    if selected==Boards.expanded then spaces,holding=expanded_spaces,expanded_holding
    else spaces,holding=classic_spaces,classic_holding end
    g.spaces,g.holding=spaces,holding
    Economy.begin(g)
    for seat, p in ipairs(g.players) do
        Chips.begin(p)
        p.seat, p.position = seat, Config.test_start_positions[seat] or 1
        assert(p.position%1==0 and p.position>=1 and p.position<=selected.space_count,
            "Invalid test start space")
        local test_chip=Config.test_start_chips[seat]
        if test_chip then
            assert(Chips.info(p,test_chip),"Invalid test start chip")
            assert(Chips.store(p,test_chip))
        end
        p.lobby_position = copy_pos(Net.get_player_position(p.player_id))
        p.lobby_direction = Net.get_player_direction(p.player_id)
        g.order[seat] = p
    end
    for i = #g.order, 2, -1 do
        local j = math.random(i)
        g.order[i], g.order[j] = g.order[j], g.order[i]
    end
    -- Close every live lobby viewer before transfer. Participants retain the
    -- existing input lock; nonparticipants regain control immediately.
    local viewers={}
    for pid,token in pairs(prompts) do
        if token.live then viewers[#viewers+1]=pid end
    end
    for _,pid in ipairs(viewers) do
        local token=prompts[pid]
        if find_player(l,pid) then
            prompts[pid]=nil
            Menu.close(pid,false)
        else finish_menu(pid,token) end
    end
    reconnect_candidates={}
    lobby, game = nil, g
    local order = {}
    for _, p in ipairs(g.order) do order[#order+1] = "P"..p.seat.." ("..Names.display(p)..")" end
    log("Starting "..selected.label..": " .. #g.players .. " player match, " ..
        (round_limit==Rounds.unlimited and "unlimited rounds" or (round_limit.." rounds")) ..
        "; turn order: " .. table.concat(order, ", "))
    for _, p in ipairs(g.players) do
        if game ~= g then break end
        Net.lock_player_input(p.player_id)
        local point = holding[p.seat]
        p.transfer_requested = true
        Net.transfer_player(p.player_id, BOARD, false, point.x, point.y, point.z)
    end
    return true
end

local function log_connection(kind,id)
    local ok,name=pcall(Net.get_player_name,id)
    name=ok and type(name)=="string" and name or "Unknown"
    -- Single-line activity records; never include private player secrets.
    log(kind..": "..name:gsub("[%c]"," "))
end

Net:on("player_join", function(event)
    -- Queue before asset preload; identity lookup and transfer occur on tick.
    if game and game.phase~="results" and game.phase~="ending" then
        reconnect_candidates[event.player_id]={age=0,game=game}
    end
    log_connection("PLAYER_JOIN",event.player_id)
    Visuals.preload(event.player_id)
    Menu.preload(event.player_id)
    VirusSelect.preload(event.player_id)
    Dice.preload(event.player_id)
    Shops.preload(event.player_id)
    Shops.preload(event.player_id,Boards.expanded)
    Synchro.preload(event.player_id)
    Net.provide_asset_for_player(event.player_id, MYSTERY_SFX)
end)

local function complete_rejoin(g,p)
    if game~=g or not p.rejoining or p.forfeit_pending then return end
    p.offline,p.rejoining,p.reconnect_left=nil,nil,nil
    p.transfer_grace_used,p.rejoin_elapsed,p.rejoin_retry=nil,nil,nil
    p.arrived=true
    Net.lock_player_input(p.player_id)
    log("P"..p.seat.." ("..Names.display(p)..") reconnected")
    try_resume(g)
end

local function poll_reconnect(g,dt)
    for id,candidate in pairs(reconnect_candidates) do
        if candidate.game~=g or not Net.is_player(id) then reconnect_candidates[id]=nil
        else
            candidate.age=candidate.age+dt
            if g.paused and candidate.age>=.5 and in_area(id,LOBBY) then
                candidate.age=0 -- retry lookup at most twice per second
                local ok,secret=pcall(Net.get_player_secret,id)
                local p=ok and Recovery.claim(g,secret,id,15)
                if p then
                    reconnect_candidates[id]=nil
                    log("P"..p.seat.." reconnect identity matched; transferring new session")
                    Visuals.clear_hud(p,true)
                    p.timer_text,p.pause_text,p.pause_timer=nil,nil,nil
                    p.rejoin_retry=0
                    local success=pcall(function()
                        Net.lock_player_input(id)
                        local point=holding[p.seat]
                        for _,member in ipairs(g.players) do
                            if member.texture then
                                Net.provide_asset_for_player(id,member.texture)
                                Net.provide_asset_for_player(id,member.animation)
                            end
                        end
                        Net.transfer_player(id,BOARD,false,point.x,point.y,point.z)
                    end)
                    if not success then
                        p.rejoining=nil
                        reconnect_candidates[id]={age=0,game=g,reported=true}
                        pcall(Net.unlock_player_input,id)
                        log("P"..p.seat.." reconnect transfer failed; retrying")
                    end
                    if game~=g or not g.paused then return end
                elseif not candidate.reported then
                    candidate.reported=true
                    local named,name=pcall(Net.get_player_name,id)
                    log("Reconnect candidate "..Names.display({name=named and name or "Unknown"})..
                        (ok and type(secret)=="string" and secret~="" and
                            ": no waiting identity match" or ": identity not available yet"))
                end
            end
        end
    end
    -- Usually the transfer event completes rejoin. If the engine omits it,
    -- a stable board arrival under the authenticated new PID is sufficient.
    for _,p in ipairs(g.players) do
        if p.rejoining and not p.forfeit_pending then
            if in_area(p.player_id,BOARD) then
                p.rejoin_elapsed=(p.rejoin_elapsed or 0)+dt
                if p.rejoin_elapsed>=1 then complete_rejoin(g,p); return end
            elseif in_area(p.player_id,LOBBY) then
                p.rejoin_elapsed=nil
                p.rejoin_retry=(p.rejoin_retry or 0)+dt
                if p.rejoin_retry>=5 then
                    p.rejoin_retry=0
                    local point=holding[p.seat]
                    local success=pcall(Net.transfer_player,p.player_id,BOARD,false,point.x,point.y,point.z)
                    log("P"..p.seat.." reconnect transfer retry: "..(success and "requested" or "failed"))
                    if game~=g or not g.paused then return end
                end
            else p.rejoin_elapsed=nil end
        end
    end
end

-- WCity tournament-style live lobby: roster + actions, with no chained
-- question_player dialogs. The original lobby remains a config fallback.
local open_rules
local function lobby_rows(id)
    local selected=Boards.match(game or lobby)
    local rows=LobbyView.rows(lobby,id,selected.min_players,selected.max_players,
        lobby and lobby.round_limit or Config.round_options[2] or Config.round_options[1],
        game~=nil or next(return_pending)~=nil,game,guest_allowed(game,id))
    if not rules_id then table.insert(rows,#rows,{id="rules",text="HOW TO PLAY"}) end
    return rows
end
local function refresh_lobby_views()
    local viewers={}
    for id,token in pairs(prompts) do
        if token.live and token.mode=="lobby" then viewers[#viewers+1]=id end
    end
    for _,id in ipairs(viewers) do
        local token=prompts[id]
        if token and token.live then
            if not in_area(id,LOBBY) then finish_menu(id,token)
            else
                local rows=lobby_rows(id)
                local signature=LobbyView.signature(rows)
                if signature~=token.signature then
                    if Menu.set_rows(id,rows) then token.signature=signature
                    else finish_menu(id,token) end
                end
            end
        end
    end
end

local function open_live_lobby(id,token)
    if prompts[id]~=token or not in_area(id,LOBBY) then finish_menu(id,token); return end
    token.live=true
    token.mode="lobby"
    local rows=lobby_rows(id)
    token.signature=LobbyView.signature(rows)
    local function back()
        if prompts[id]==token then open_live_lobby(id,token) end
    end
    local function confirm_lobby(title,callback)
        token.mode="confirm"
        local opened=Menu.open(id,{title=title,large=false,live=true,
            rows={{id="no",text="NO"},{id="yes",text="YES"}},
            on_confirm=function(choice)
                if prompts[id]~=token or not in_area(id,LOBBY) then return end
                if choice=="yes" then callback() end
                back()
                refresh_lobby_views()
            end,
            on_cancel=back})
        if not opened then finish_menu(id,token) end
    end
    local function choose(choice)
        if prompts[id]~=token or not in_area(id,LOBBY) then return end
        if choice=="exit" then finish_menu(id,token); return end
        if choice=="rules" then open_rules(id,token); return end
        if choice=="spectate" then
            if not start_spectate(id,token) then refresh_lobby_views() end
            return
        end
        if game or next(return_pending) then refresh_lobby_views(); return end
        local l=lobby
        local member=l and find_player(l,id)
        if choice=="host" and not l then
            lobby={board=Boards.classic,host=id,players={},round_limit=Config.round_options[2] or Config.round_options[1]}
            register(lobby,id,true)
        elseif choice=="join" and l and not member and #l.players<Boards.match(l).max_players then
            register(l,id,false)
        elseif choice=="ready" and member and l.host~=id then
            member.ready=not member.ready
            log(member.name.." ready: "..tostring(member.ready))
        elseif choice=="board" and member and l.host==id and #l.players<=4 then
            l.board=Boards.match(l)==Boards.classic and Boards.expanded or Boards.classic
            for _,q in ipairs(l.players) do q.ready=q.player_id==l.host end
        elseif choice=="rounds" and member and l.host==id then
            l.round_limit=LobbyView.next_round(l.round_limit,Config.round_options)
        elseif choice=="start" and member and l.host==id then
            if start_match(l,id,l.round_limit) then return end
            -- Stay in the live view and explain failure without native widgets.
            token.mode="notice"
            if not Menu.open(id,{title="CANNOT START",large=false,live=true,
                rows={{id="reason",text="PLAYERS NOT FREE",enabled=false,info=true},
                    {id="back",text="BACK"}},
                on_confirm=back,on_cancel=back}) then finish_menu(id,token) end
            return
        elseif choice=="cancel_lobby" and member and l.host==id then
            confirm_lobby("CANCEL LOBBY",function()
                if lobby==l and l.host==id then lobby=nil; log("Host cancelled lobby") end
            end)
            return
        elseif choice=="leave" and member and l.host~=id then
            confirm_lobby("LEAVE LOBBY",function()
                if lobby==l then leave_lobby(l,id) end
            end)
            return
        end
        refresh_lobby_views()
    end
    if not Menu.open(id,{title="GAME LOBBY",rows=rows,large=true,live=true,
        on_confirm=choose,on_cancel=function() finish_menu(id,token) end}) then
        finish_menu(id,token)
    end
end

open_rules=function(id,token)
    if prompts[id]~=token or not in_area(id,LOBBY) then finish_menu(id,token); return end
    token.live=true
    token.mode="rules"
    local rows={}
    for i,topic in ipairs(Rules.topics) do rows[#rows+1]={id=i,text=topic.title} end
    rows[#rows+1]={id="exit",text="EXIT"}
    if not Menu.open(id,{title="HOW TO PLAY",large=true,rows=rows,
        on_cancel=function() finish_menu(id,token) end,
        on_confirm=function(choice)
            if prompts[id]~=token or not in_area(id,LOBBY) then return end
            if choice=="exit" then finish_menu(id,token); return end
            token.live=false
            local pages=Rules.topics[choice].pages
            local function send(index)
                if prompts[id]~=token then return end
                if not in_area(id,LOBBY) then finish_menu(id,token); return end
                if not pages[index] then open_rules(id,token); return end
                Async.message_player(id,pages[index],"/server/assets/normal-navi-bn4_green_mug.png",
                    "/server/assets/mug.animation").and_then(function(response)
                    if prompts[id]~=token then return end
                    if response==nil then finish_menu(id,token) else send(index+1) end
                end)
            end
            send(1)
        end}) then finish_menu(id,token) end
end
Net:on("actor_interaction", function(event)
    if event.button~=0 or (event.actor_id~=host_id and event.actor_id~=rules_id) then return end
    if rules_id and event.actor_id==rules_id then
        local id=event.player_id
        if not in_area(id,LOBBY) or prompts[id] or return_pending[id] or Net.is_player_in_widget(id) then return end
        local token={}
        prompts[id]=token
        Net.lock_player_input(id)
        -- Keep the rules Navi facing down-left.
        open_rules(id,token)
        return
    end
    local id = event.player_id
    if not in_area(id, LOBBY) or prompts[id] or return_pending[id] then return end
    if not Config.use_custom_menus and (game or next(return_pending)) then
        Net.message_player(id, "TABLE 1 IS CURRENTLY IN USE!", MUG, MUG_ANIM)
        return
    end
    local token = {}
    prompts[id] = token
    Net.lock_player_input(id)
    -- Keep the host Prog facing down-right.
    if Config.use_custom_menus then open_live_lobby(id,token); return end
    local l = lobby
    if not l then
        ask_menu(id, token, "HOST A NEW GAME AT TABLE 1?", function(yes)
            if yes and not lobby and not game and not next(return_pending) then
                lobby = {host=id, players={}}
                register(lobby, id, true)
                message_menu(id, token, "YOU ARE THE HOST AND READY! TALK TO ME AGAIN TO START.")
            elseif yes then
                message_menu(id, token, "TABLE 1 HAS CHANGED. TALK TO ME AGAIN.")
            else finish_menu(id, token) end
        end)
        return
    end
    local p = find_player(l, id)
    if not p then
        if #l.players >= MAX_PLAYERS then
            message_menu(id, token, "TABLE 1 IS FULL!")
            return
        end
        ask_menu(id, token, status(l) .. " JOIN?", function(yes)
            if yes and lobby == l and #l.players < MAX_PLAYERS then
                register(l, id, false)
                ask_menu(id, token, "ARE YOU READY TO PLAY?", function(ready)
                    local member = lobby == l and find_player(l, id)
                    if member then member.ready = ready; log(member.name .. " ready: " .. tostring(ready)) end
                    finish_menu(id, token)
                end)
            elseif yes then message_menu(id, token, "TABLE 1 HAS CHANGED. TALK TO ME AGAIN.")
            else finish_menu(id, token) end
        end)
        return
    end
    if l.host == id then
        local function cancel_prompt()
            ask_menu(id, token, "CANCEL THIS LOBBY?", function(yes)
                if yes and lobby == l and l.host == id then
                    lobby = nil
                    log("Host cancelled lobby")
                end
                finish_menu(id, token)
            end)
        end
        if #l.players >= MIN_PLAYERS and ready_count(l) == #l.players then
            ask_menu(id, token, status(l) .. " START THE GAME?", function(yes)
                if not yes then cancel_prompt(); return end
                -- Use the already-tested yes/no response convention rather
                -- than assuming quiz response indices.
                local function choose_rounds(index)
                    local rounds = Config.round_options[index]
                    ask_menu(id, token, "PLAY " .. Rounds.length(rounds) .. "?", function(accept)
                        if lobby ~= l or l.host ~= id then finish_menu(id, token); return end
                        if not accept then
                            if index < #Config.round_options then choose_rounds(index + 1)
                            else finish_menu(id, token) end
                            return
                        end
                        finish_menu(id, token)
                        if not start_match(l, id, rounds) then
                            Net.message_player(id, "NOT EVERYONE IS READY OR FREE. TRY AGAIN!", MUG, MUG_ANIM)
                        end
                    end)
                end
                if Config.use_custom_menus then
                    local rows={}
                    for _, rounds in ipairs(Config.round_options) do
                        rows[#rows+1]={id=rounds,text=Rounds.length(rounds)}
                    end
                    rows[#rows+1]={id="back",text="BACK"}
                    local opened=Menu.open(id,{
                        title="GAME LENGTH",rows=rows,large=#rows>4,
                        on_cancel=function() finish_menu(id,token) end,
                        on_confirm=function(rounds)
                            if prompts[id] ~= token then return end
                            finish_menu(id,token)
                            if rounds=="back" or lobby~=l or l.host~=id then return end
                            if not start_match(l,id,rounds) then
                                Net.message_player(id,"NOT EVERYONE IS READY OR FREE. TRY AGAIN!",MUG,MUG_ANIM)
                            end
                        end,
                    })
                    if opened then return end
                end
                choose_rounds(1)
            end)
        else
            ask_menu(id, token, status(l) .. " WAIT FOR PLAYERS?", function(yes)
                if yes then finish_menu(id, token) else cancel_prompt() end
            end)
        end
    else
        local text = p.ready and "YOU ARE READY. STAY READY?" or "ARE YOU READY TO PLAY?"
        ask_menu(id, token, text, function(yes)
            if lobby ~= l or not find_player(l, id) then finish_menu(id, token); return end
            p.ready = yes
            log(p.name .. " ready: " .. tostring(yes))
            if yes then finish_menu(id, token)
            else
                ask_menu(id, token, "LEAVE THIS LOBBY?", function(leave)
                    if leave then leave_lobby(l, id) end
                    finish_menu(id, token)
                end)
            end
        end)
    end
end)

local function spawn_piece(g, p)
    local point = piece_point(g, p, p.position)
    p.bot_id = Net.create_bot({
        name="", area_id=BOARD, texture_path=p.texture,
        animation_path=p.animation,
        x=point.x, y=point.y, z=point.z,
        direction=Direction.diagonal_from_points(spaces[p.position],spaces[Chips.wrap(p.position+1,g.board)]),
        warp_in=false, solid=false,
    })
    log("P" .. p.seat .. " (" .. p.name .. ") spawned " .. p.texture ..
        " at space " .. p.position .. " (bot " .. tostring(p.bot_id) .. ")")
end

Net:on("player_area_transfer", function(event)
    local id = event.player_id
    if not Net.is_player(id) then return end
    local area = Net.get_player_area(id)
    local pending = return_pending[id]
    if pending then
        if area == LOBBY then complete_return(id)
        elseif area == BOARD then request_return(pending)
        else request_return(pending) end
        return
    end
    local guest=spectate_pending[id]
    if guest then
        if area==BOARD then complete_spectate_transfer(guest.match,guest)
        elseif area~=LOBBY then spectate_pending[id]=nil; request_return(guest) end
        return
    end
    if area ~= LOBBY and lobby and find_player(lobby, id) then leave_lobby(lobby, id) end
    if area ~= LOBBY and prompts[id] then finish_menu(id, prompts[id]) end
    local g = game
    local spectator=g and Audience.find(g,id)
    if spectator then
        if area~=BOARD then leave_spectator(g,spectator,false,false) end
        return
    end
    local p = g and find_player(g, id)
    if not p then return end
    if p.rejoining then
        if area~=BOARD then return end
        if p.forfeit_pending then try_resume(g); return end
        complete_rejoin(g,p)
        return
    end
    if p.offline or p.forfeit_pending then return end
    if g.phase == "transferring" and area == BOARD and not p.arrived then
        p.arrived = true
        Net.lock_player_input(id)
        if g.paused then try_resume(g); return end
        for _, member in ipairs(g.players) do if not member.arrived then return end end
        g.phase,g.elapsed="selecting",0
        if not VirusSelect.start(g) then finish_game(g,"virus selection could not open") end
    elseif area ~= BOARD and g.phase ~= "transferring" then
        if g.phase=="results" then
            p.result_left=true
            Menu.close(id,false)
            Visuals.clear_hud(p,false)
            Net.unlock_player_camera(id)
            Net.unlock_player_input(id)
            if g.result_done then g.result_done(p) end
        else forfeit_player(g,p) end
    end
end)

Net:on("player_disconnect", function(event)
    local id = event.player_id
    log_connection("PLAYER_LEAVE",id)
    prompts[id], return_pending[id], reconnect_candidates[id], spectate_pending[id] = nil, nil, nil, nil
    if lobby then leave_lobby(lobby, id) end
    local g=game
    local spectator=g and Audience.find(g,id)
    if spectator then leave_spectator(g,spectator,true,false); return end
    local p=g and find_player(g,id)
    if not p then Menu.close(id,true); return end
    if g.phase=="results" then
        p.offline=true
        Menu.close(id,true)
        Visuals.clear_hud(p,true)
        if g.result_done then g.result_done(p,id) end
        return
    end
    if p.forfeit_pending then Menu.close(id,true); p.rejoining=nil; Visuals.clear_hud(p,true); return end
    if not p.offline then
        p.reconnect_left=Config.reconnect_seconds
        p.transfer_grace_used=nil
    end
    p.offline=true
    p.rejoining,p.rejoin_elapsed,p.rejoin_retry=nil,nil,nil
    pause_match(g,id)
    log("P"..p.seat.." disconnected; waiting for reconnect")
end)

local function start_step(g, p, direction)
    -- Normal rolls advance; forced movement follows the selected attack direction.
    -- Start at the actual bot position to avoid jumping when leaving a group.
    g.from = copy_pos(Net.get_bot_position(p.bot_id))
    g.next_position = Chips.wrap(p.position + (direction or 1),g.board)
    g.target = piece_point(g, p, g.next_position)
    g.elapsed = 0
    Net.set_bot_direction(p.bot_id,
        Direction.diagonal_from_points(spaces[p.position], spaces[g.next_position]))
end
local function is_turn(g, p, phase)
    return game == g and not g.paused and g.active == p and g.phase == phase
end
-- Native results messages are acknowledged independently by each player.
show_results=function(g, reason)
    if game ~= g then return end
    Dialog.clear(g)
    Dialog.stop_turn(g)
    g.phase, g.elapsed = "results", 0
    local ranked = Economy.standings(g)
    local winners = {}
    for _, entry in ipairs(ranked) do
        if entry.rank == 1 and not entry.player.bankrupt then winners[#winners+1] = Names.display(entry.player) end
    end
    local headline = #winners==0 and "NO SOLVENT PLAYERS REMAIN! DRAW!" or
        (#winners == 1 and (winners[1] .. " WINS!") or (table.concat(winners, " AND ") .. " TIE!"))
    log("Results: " .. reason .. "; " .. headline)
    local messages = {reason .. " " .. headline}
    for _, entry in ipairs(ranked) do
        local p = entry.player
        local text = entry.rank .. " - " .. Names.display(p) .. ": " .. entry.worth ..
            "Z NET WORTH (" .. p.money .. "Z CASH)" .. (p.bankrupt and " BANKRUPT" or "")
        messages[#messages+1] = text
        log(text)
    end
    for _,entry in ipairs(g.eliminated or {}) do
        messages[#messages+1]=entry.name.." ELIMINATED: BANKRUPT"
    end
    g.results_remaining = #g.players
    local acknowledged={}
    g.result_done=function(p,disconnected_id)
        if game~=g or g.phase~="results" or acknowledged[p] then return end
        acknowledged[p]=true
        Dialog.drop_player(g,p)
        g.results_remaining=g.results_remaining-1
        if g.results_remaining==0 then finish_game(g,reason,disconnected_id) end
    end
    Visuals.show_results(g)
    for _,p in ipairs(Audience.everyone(g)) do
        if Audience.find(g,p.player_id)==p then
            p.return_notice=reason.." "..headline
            if p.spectator_offer then
                p.return_notice="YOU WENT BANKRUPT! "..p.return_notice
                leave_spectator(g,p,false,true)
            else Visuals.show_spectator_result(p,headline) end
        end
    end
    local function send(p, index)
        if game ~= g or g.phase ~= "results" or acknowledged[p] then return end
        if not in_area(p.player_id, BOARD) or index > #messages then
            g.result_done(p)
            return
        end
        Dialog.notice(g,p,"RESULTS",messages[index],function()
            if game ~= g or g.phase ~= "results" then return end
            send(p,index+1)
        end)
    end
    for _, p in ipairs(g.players) do send(p, 1) end
end

complete_turn=function(g, p)
    if game ~= g or g.active ~= p then return end
    g.trade_wait=nil
    Dialog.clear(g)
    Dialog.stop_turn(g)
    if settle_bankruptcy(g) then return end
    g.completed_turns=g.completed_turns+1
    local _,wrapped=Recovery.next_index(g)
    if wrapped and Rounds.reached(g) then show_results(g,"ROUND LIMIT REACHED!"); return end
    -- Exactly one relocation at the boundary between completed turns.
    Visuals.shuffle_data(g)
    if g.board.expanded_chips then
        local colors={"green","red","purple"}
        for n in pairs(g.board.conveyors) do Visuals.conveyor_color(g,n,colors[math.random(#colors)]) end
    end
    g.landing_flow,g.lap_rewards=nil,nil
    g.phase, g.elapsed = "landed", 0
end

-- Both Mystery Data and the grass corner use the same two-slot reward
-- flow. The chosen chip is captured once, even across reconnects.
local function award_chip(g,p,chip,title)
    g.phase="chip_reward"
    Net.play_sound_for_player(p.player_id,MYSTERY_SFX)
    local function received(slot,accept)
        if not is_turn(g,p,"chip_reward") then return end
        if accept then Chips.store(p,chip,slot) end
        Visuals.show_chip(p)
        log(Names.display(p).." found "..chip.."; held "..table.concat(Chips.inventory(p),", "))
        complete_turn(g,p)
    end
    if not Chips.has_room(p) then
        Inventory.reward_offer(g,p,chip,function()
            return is_turn(g,p,"chip_reward")
        end,function(slot)
            received(slot,type(slot)=="number")
        end)
    else
        assert(Chips.store(p,chip))
        Visuals.show_chip(p)
        Dialog.notice(g,p,title,"Got "..chip.." Battle Chip!",function()
            received(nil,false)
        end)
    end
end

local function resolve_mystery(g,p,color)
    g.phase="mystery_access"
    Dialog.notice(g,p,"MYSTERY DATA","Accessing mystery data...",function()
        if not is_turn(g,p,"mystery_access") then return end
        local reward=Mystery.choose(color)
        if reward.kind=="chip" then
            if not Config.use_custom_menus then
                reward={kind="money",amount=Config.blocked_chip_cash[color]}
            else
                award_chip(g,p,Chips.choose(color,nil,g.board),"CHIP REWARD")
                return
            end
        end
        local message,extra=Mystery.apply(p,reward)
        Visuals.update_money(p)
        Visuals.show_modifier(p)
        log("P"..p.seat.." "..color.." Mystery Data at "..p.position..
            ": "..reward.kind.." "..tostring(reward.amount or "")..
            "; balance "..p.money.."; blue object "..tostring(g.blue_id))
        g.phase="mystery_reward"
        -- Same item-get cue as ezmystery, played only at reward reveal.
        Net.play_sound_for_player(p.player_id, MYSTERY_SFX)
        Dialog.notice(g,p,"MYSTERY REWARD",message,function()
            if not is_turn(g,p,"mystery_reward") then return end
            if extra and not p.bankrupt then
                -- Same active player, same round and same BMD position.
                g.phase,g.elapsed="extra_roll",0
            else complete_turn(g,p) end
        end)
    end)
end

local SET_GREEN={r=0,g=100,b=48,color_mode=2}
local SET_STYLE={title_tint=SET_GREEN,info_tint=SET_GREEN}
local function landing_message(g, p, message, full_set)
    g.phase = "landing_message"
    Dialog.notice(g,p,full_set and "COLOR SET COMPLETE" or "PROPERTY",message,function()
        if not is_turn(g,p,"landing_message") then return end
        complete_turn(g, p)
    end,full_set and SET_STYLE or nil)
end

local function resolve_space(g, p,flow)
    local space = p.position
    if g.board.expanded_chips then
        if g.board.conveyors[space] and not flow.visited[space] then
            flow.visited[space]=true
            local delta,color=Expanded.conveyor(g,space)
            g.phase="transport_notice"
            Dialog.notice(g,p,"CONVEYOR",color:upper().." CONVEYOR! MOVE "..math.abs(delta)..
                (delta>0 and " FORWARD!" or " BACKWARD!"),function()
                if not is_turn(g,p,"transport_notice") then return end
                g.phase,g.remaining,g.move_direction,g.move_source="moving",math.abs(delta),delta>0 and 1 or -1,"conveyor"
                start_step(g,p,g.move_direction)
            end)
            return
        elseif g.board.warps[space] and not flow.visited[space] then
            flow.visited[space]=true
            local target=Expanded.warp(g,space)
            g.phase="transport_notice"
            Dialog.notice(g,p,"WARP PANEL","WARP TO "..g.board.properties[target].name.."!",function()
                if not is_turn(g,p,"transport_notice") then return end
                local previous=p.position
                p.position=target
                local point=piece_point(g,p,target)
                Net.move_bot(p.bot_id,point.x,point.y,point.z)
                Synchro.move(p,point)
                reflow_tile(g,previous,p);reflow_tile(g,target,p)
                g.move_source,g.move_direction="warp",1
                resolve_landing(g,p)
            end)
            return
        end
    end
    if space==g.board.grass_space then
        award_chip(g,p,Chips.choose("grass",nil,g.board),"FREE CHIP")
        return
    end
    local color=Mystery.color(g,space)
    if color then resolve_mystery(g,p,color); return end
    if g.board.shop_spaces[space] then
        g.phase="chip_shop"
        local function valid() return is_turn(g,p,"chip_shop") end
        Shops.open(g,p,valid,function()
            if valid() then complete_turn(g,p) end
        end)
        return
    end
    local info = g.board.properties[space]
    if not info then
        -- START has no extra landing reward beyond the pass bonus.
        complete_turn(g, p)
        return
    end
    local owner = g.owners[space]
    if owner == p then
        landing_message(g, p, info.name .. " IS YOURS!")
    elseif owner then
        local function pay()
            local result = Economy.pay_rent(g,p,space)
            Visuals.update_money(p)
            Visuals.update_money(owner)
            log("P"..p.seat.." paid P"..owner.seat.." "..result.paid..
                "Z of "..result.due.."Z rent; balance "..p.money)
            if result.bankrupt then complete_turn(g,p)
            else landing_message(g,p,"PAID "..Names.display(owner).." "..result.paid..
                "Z RENT AT "..info.name.."!") end
        end
        if Chips.can_use(p,"AreaSteal") then
            g.phase="area_steal"
            Dialog.ask(g,p,"AREASTEAL","TAKE "..info.name..
                " INSTEAD OF PAYING RENT?",Config.confirm_seconds,function(response)
                if not is_turn(g,p,"area_steal") then return end
                if response==1 and g.owners[space]==owner and Chips.consume(p,"AreaSteal") then
                    g.owners[space]=p
                    Visuals.claim(g,p,spaces[space],space)
                    Visuals.show_chip(p)
                    landing_message(g,p,info.name.." STOLEN! DEVELOPMENT RETAINED!")
                else pay() end
            end)
        else pay() end
    elseif p.money < info.price then
        landing_message(g, p, info.name .. " COSTS " .. info.price ..
            "Z. NOT ENOUGH ZENNY!")
    else
        g.phase = "purchase"
        local completes_set=true
        for _,other in ipairs(g.board.groups[info.group]) do
            if other~=space and g.owners[other]~=p then completes_set=false;break end
        end
        local rent=info.rent*(completes_set and 2 or 1)
        local question="BUY "..info.name.." FOR "..info.price.."Z? RENT "..rent.."Z."
        if completes_set then question=question.." COMPLETES COLOR SET!" end
        Dialog.ask(g,p,completes_set and "COMPLETE COLOR SET" or "BUY PROPERTY",question,Config.purchase_seconds,function(response)
            if not is_turn(g,p,"purchase") then return end
            if response ~= 1 then
                log("P" .. p.seat .. " declined property " .. space)
                complete_turn(g, p)
                return
            end
            local bought, full_set = Economy.buy(g, p, space)
            if not bought then
                landing_message(g, p, "PURCHASE COULD NOT BE COMPLETED!")
                return
            end
            Visuals.claim(g, p, spaces[space], space)
            Visuals.update_money(p)
            log("P" .. p.seat .. " bought property " .. space .. " for " ..
                info.price .. "Z; balance " .. p.money .. "; full set " .. tostring(full_set))
            landing_message(g, p, full_set and
                "COLOR SET COMPLETE! BASE RENT DOUBLED!" or (info.name .. " PURCHASED!"),full_set)
        end,1,completes_set and SET_STYLE or nil) -- YES highlighted; timeout still declines.
    end
end

-- The move may have crossed Jack-In with a full inventory. Resolve that
-- offer once, before the final square. Transport never pays lap rewards.
resolve_landing=function(g,p)
    if game~=g or g.active~=p then return end
    if p.bankrupt or p.disqualified then complete_turn(g,p);return end
    if not g.board.expanded_chips then resolve_space(g,p);return end
    local reward=table.remove(g.lap_rewards or {},1)
    if reward then
        g.phase="lap_reward"
        Inventory.reward_offer(g,p,reward,function() return is_turn(g,p,"lap_reward") end,function(slot)
            if not is_turn(g,p,"lap_reward") then return end
            if type(slot)=="number" then Chips.store(p,reward,slot) end
            Visuals.show_chip(p)
            resolve_landing(g,p)
        end)
        return
    end
    local flow=g.landing_flow or {visited={}}
    g.landing_flow=flow
    local function land() resolve_space(g,p,flow) end
    local function collision()
        if not g.board.expanded_chips then land();return end
        local chips=Expanded.collision_chips(g,p,g.move_source)
        if #chips==0 then land();return end
        local rows,seen={},{}
        for _,chip in ipairs(chips) do
            if not seen[chip] then rows[#rows+1]={id=chip,text=chip:upper()};seen[chip]=true end
        end
        rows[#rows+1]={id="skip",text="SKIP"}
        g.phase="collision"
        local plan={path={p.position},hit_tiles={[p.position]=true}}
        Dialog.open(g,p,{title="COLLISION ATTACK",rows=rows,large=true,font_owner=p,initial_id="skip",
            profile=function(row) if row.id~="skip" then return Inventory.profile(p,row.id) end end,
            property_preview=true,on_cursor_change=function(row)
                if row.id=="skip" then Preview.clear(g);Net.track_with_player_camera(p.player_id,p.bot_id)
                else Preview.focus(g,p,spaces,plan) end
            end},Config.confirm_seconds,"skip",function(chip)
                if not is_turn(g,p,"collision") then return end
                Preview.clear(g);Net.track_with_player_camera(p.player_id,p.bot_id)
                if chip=="skip" or not Chips.can_use(p,chip) or #Expanded.collision_targets(g,p)==0 then land()
                else execute_chip(g,p,chip,g.move_direction or 1,land,true) end
            end)
    end
    if g.board.synchro[p.position] and not flow.visited[p.position] then
        flow.visited[p.position]=true
        Synchro.set(g,p,true);Visuals.show_synchro(p)
        g.phase="synchro_notice"
        Dialog.notice(g,p,"FULL SYNCHRO","YOUR NEXT DAMAGE CHIP DEALS DOUBLE DAMAGE!",function()
            if is_turn(g,p,"synchro_notice") then collision() end
        end)
    else collision() end
end

-- Resolve all direct hits before forced movement. One shared results
-- message per participant; no turn rotation until everyone acknowledges.
execute_chip=function(g,p,chip,dir,back,collision)
    local phase=collision and "collision" or "question"
    if not is_turn(g,p,phase) or not Chips.can_use(p,chip) then return end
    local info=Chips.info(p,chip)
    local plan=info.range and info.utility~="catch" and not collision and Chips.plan(g,p,chip,dir) or nil
    g.phase="chip_effect"
    Preview.clear(g)
    local messages={Names.display(p).." USED "..chip:upper().."!"}
    local queue,dash_steps={},nil
    local function hit_message(q,hit)
        local text=Names.display(q).." LOST "..hit.lost.."Z"
        if hit.block then text=text.." ("..hit.block..")" end
        if hit.counter>0 then text=text.."; "..Names.display(p).." COUNTERED FOR "..hit.counter.."Z" end
        if hit.slow then text=text.." SLOWED" end
        if hit.empty then text=Names.display(q).." HAS NO CHIPS" end
        if hit.destroyed and #hit.destroyed>0 then text=text.."; LOST "..table.concat(hit.destroyed,", ") end
        if hit.push~=0 then
            queue[#queue+1]={player=q,steps=math.abs(hit.push),direction=hit.push<0 and -1 or 1}
            text=text.." PUSHED "..math.abs(hit.push)..(hit.push<0 and " BACKWARD" or " FORWARD")
        end
        messages[#messages+1]=text.."!"
        Net.shake_player_camera(q.player_id,2,0.25)
    end
    if info.utility=="catch" then
        local stolen=Expanded.catch_chip(g,p,dir)
        if not stolen then g.phase=phase;back();return end
        messages[#messages+1]="STOLE "..stolen.." FROM "..Names.display(dir).."!"
    elseif info.utility=="quickgauge" or info.utility=="double" then
        if not Expanded.activate_roll_chip(p,chip) then g.phase=phase;back();return end
        messages[#messages+1]=chip:upper().." ACTIVE FOR NEXT ROLL!"
    elseif info.shield then
        assert(Chips.defend(p,chip))
        messages[#messages+1]=chip:upper().." ACTIVE!"
    elseif info.utility=="wind" then
        assert(Chips.consume(p,chip))
        local count=0
        for _,q in ipairs(g.players) do
            if q~=p and q.shield then
                Chips.clear_shield(q); count=count+1
                messages[#messages+1]=Names.display(q).." LOST DEFENSE!"
            end
        end
        if count==0 then messages[#messages+1]="NO DEFENSES TO REMOVE!" end
    elseif g.board.expanded_chips and info.damage then
        local result=Expanded.attack(g,p,chip,dir,collision)
        if not result then g.phase=phase;back();return end
        dash_steps=result.steps
        if result.doubled then messages[#messages+1]="FULL SYNCHRO! DOUBLE DAMAGE!" end
        if #result.hits==0 then messages[#messages+1]="NO TARGETS HIT!" end
        for _,hit in ipairs(result.hits) do hit_message(hit.target,hit) end
        if result.gain>0 then messages[#messages+1]="RECOVERED "..result.gain.."Z!" end
    elseif plan then
        assert(Chips.consume(p,chip))
        if #plan.targets==0 then messages[#messages+1]="NO TARGETS HIT!" end
        for _,q in ipairs(plan.targets) do hit_message(q,Chips.hit(p,q,info,dir)) end
    else g.phase=phase; back(); return end
    for _,q in ipairs(g.players) do
        Visuals.update_money(q)
        Visuals.show_modifier(q)
        Visuals.show_chip(q)
        if g.board.expanded_chips then Synchro.sync(g,q);Visuals.show_synchro(q) end
    end
    local function finish()
        if game~=g or g.active~=p then return end
        if p.disqualified then complete_turn(g,p); return end
        g.phase="chip_message"
        for _,q in ipairs(Audience.all(g)) do Net.track_with_player_camera(q.player_id,p.bot_id) end
        local remaining=#g.players
        for _,q in ipairs(g.players) do
            if q.bankrupt then messages[#messages+1]=Names.display(q).." IS BANKRUPT!" end
        end
        local text=table.concat(messages," ")
        for _,q in ipairs(g.players) do
            Dialog.notice(g,q,"BATTLE CHIP",text,function()
                if not is_turn(g,p,"chip_message") then return end
                remaining=remaining-1
                if remaining==0 then
                    if settle_bankruptcy(g) then return end
                    if p.disqualified then complete_turn(g,p); return end
                    if dash_steps and dash_steps>0 then
                        g.decision_epoch=(g.decision_epoch or 0)+1
                        Dialog.stop_turn(g)
                        g.phase,g.remaining,g.move_direction,g.move_source="moving",dash_steps,1,"dash"
                        g.landing_flow,g.lap_rewards=nil,nil
                        start_step(g,p,1)
                    else g.phase=phase;back() end
                end
            end)
        end
    end
    local function push_next()
        if game~=g or g.active~=p then return end
        local push=table.remove(queue,1)
        if not push then finish(); return end
        local q=push.player
        if q.bankrupt or q.disqualified then push_next(); return end
        g.phase="chip_push"
        g.push_target=q
        g.push_remaining=push.steps
        g.push_direction=push.direction
        for _,member in ipairs(Audience.all(g)) do
            Net.track_with_player_camera(member.player_id,q.bot_id)
        end
        g.push_done=function()
            local owner=g.owners[q.position]
            if owner and owner~=q and not owner.bankrupt and not q.bankrupt and not q.disqualified then
                local rent=Economy.pay_rent(g,q,q.position)
                Visuals.update_money(q); Visuals.update_money(owner)
                messages[#messages+1]=Names.display(q).." PAID "..Names.display(owner)..
                    " "..rent.paid.."Z FORCED RENT!"
            end
            g.push_target,g.push_done,g.push_direction=nil,nil,nil
            push_next()
        end
        start_step(g,q,g.push_direction)
    end
    push_next()
end

open_player_turn=function(g,p,extra,remaining)
    if game ~= g or g.active~=p then return end
    g.phase = "question"
    g.extra_turn=extra
    log("Round " .. Rounds.log_progress(g) .. ": P" .. p.seat ..
        " (" .. p.name .. "), space " .. p.position .. ", balance " .. p.money ..
        (extra and " (extra roll)" or ""))
    local function roll()
        if not is_turn(g,p,"question") then return end
        -- Invalidate every action from this decision window before rolling.
        g.decision_epoch=(g.decision_epoch or 0)+1
        g.trade_wait=nil
        Dialog.clear(g)
        Dialog.stop_turn(g)
        Preview.clear(g)
        for _,member in ipairs(Audience.all(g)) do
            Net.track_with_player_camera(member.player_id,p.bot_id)
        end
        Visuals.show_turn(g,p)
        if g.board.expanded_chips then
            local result=Expanded.roll(p)
            g.roll=result.total
            Visuals.show_modifier(p);Visuals.show_chip(p)
            g.phase="dice_animation"
            local function move()
                if not is_turn(g,p,"dice_animation") then return end
                g.phase,g.remaining,g.move_direction,g.move_source="moving",result.total,1,"dice"
                g.landing_flow,g.lap_rewards=nil,nil
                start_step(g,p,1)
            end
            if result.second then
                Dice.start(g,p,result.first,result.modifier,result.first,false,function()
                    if not is_turn(g,p,"dice_animation") then return end
                    local label=result.first.." PLUS "..result.second..(result.bonus>0 and (" BONUS "..result.bonus) or "")
                    Dice.start(g,p,result.second,result.modifier,result.total,false,move,extra,
                        {title="SECOND DIE",label="FULLCUST SECOND DIE",settled_label=label})
                end,extra,{title="FIRST DIE",label="FULLCUST TWO DICE"})
            else
                local details=result.chip=="quickgauge" and {title="ROLLING",label="QUICKGAUGE PLUS 2"..(result.bonus>2 and " HP PLUS 2" or "")} or nil
                Dice.start(g,p,result.first,result.modifier,result.total,false,move,extra,details)
            end
            return
        end
        local modifier,die
        g.roll,modifier,die=Mystery.roll(p)
        Visuals.show_modifier(p)
        local function move_after_roll()
            if game~=g or g.active~=p then return end
            g.remaining=g.roll
            log("P"..p.seat.." rolled "..g.roll.." from space "..p.position..
                " (die "..die..", modifier "..tostring(modifier)..")")
            g.phase,g.move_direction,g.move_source="moving",1,"dice"
            start_step(g,p)
        end
        local function animate(reroll,after)
            g.phase="dice_animation"
            Dice.start(g,p,die,modifier,g.roll,reroll,function()
                if not is_turn(g,p,"dice_animation") then return end
                after()
            end,extra)
        end
        animate(false,function()
            if Chips.can_use(p,"FullCust") then
                g.phase="fullcust"
                Dialog.ask(g,p,"FULLCUST","ROLLED "..g.roll.."! USE FULLCUST TO REROLL?",
                    Config.confirm_seconds,function(response)
                    if not is_turn(g,p,"fullcust") then return end
                    if response==1 and Chips.consume(p,"FullCust") then
                        -- The original roll modifier applies to the replacement roll.
                        p.roll_modifier=modifier
                        g.roll,modifier,die=Mystery.roll(p)
                        Visuals.show_modifier(p); Visuals.show_chip(p)
                        animate(true,move_after_roll)
                    else move_after_roll() end
                end)
            else move_after_roll() end
        end)
    end
    local epoch=g.decision_epoch or 0
    local function valid_decision()
        return is_turn(g,p,"question") and (g.decision_epoch or 0)==epoch
    end
    Dialog.start_turn(g,remaining or Config.turn_seconds,function()
        if valid_decision() then
            log("P"..p.seat.." turn timed out; automatic roll")
            roll()
        end
    end)
    local function open_turn_menu()
        if not valid_decision() then return end
        local opened=Menu.open(p.player_id,{
            title=extra and "EXTRA ROLL" or "YOUR TURN",font_owner=p,large=false,
            rows={{id="roll",text="ROLL DICE"},
                {id="chip",text="USE CHIP",enabled=#Chips.inventory(p)>0},
                {id="develop",text="PROPERTIES"},{id="trade",text="TRADE",enabled=#g.players>1},
                {id="end",text="FORFEIT GAME"}},
            on_confirm=function(choice)
                if not valid_decision() then return end
                if choice=="roll" then roll(); return end
                if choice=="chip" then
                    ChipMenu.open({
                        g=g,p=p,spaces=spaces,back=open_turn_menu,
                        valid=valid_decision,
                        use=function(chip,dir) execute_chip(g,p,chip,dir,open_turn_menu) end,
                    })
                    return
                end
                if choice=="develop" or choice=="trade" then
                    local ctx={g=g,p=p,spaces=spaces,
                        valid=valid_decision}
                    ctx.back=function()
                        if not ctx.valid() then return end
                        Actions.restore_preview(ctx)
                        open_turn_menu()
                    end
                    if choice=="develop" then Actions.develop(ctx) else Actions.trade(ctx) end
                    return
                end
                Dialog.ask(g,p,"FORFEIT GAME","LEAVE AND FORFEIT THIS MATCH?",Config.confirm_seconds,function(response)
                    if not valid_decision() then return end
                    if response==1 then forfeit_player(g,p)
                    else open_turn_menu() end
                end)
            end,
        })
        -- Never fall back to a native widget that cannot be dismissed.
        if not opened then roll() end
    end
    open_turn_menu()
end

next_turn=function(g)
    if game ~= g then return end
    local index,wrapped=Recovery.next_index(g)
    if not index then finish_game(g,"no players remain"); return end
    if wrapped then
        if Rounds.reached(g) then show_results(g,"ROUND LIMIT REACHED!"); return end
        g.round=g.round+1
    end
    g.turn=index
    local p = g.order[g.turn]
    g.active = p
    for _, member in ipairs(g.players) do
        if not in_area(member.player_id, BOARD) then
            finish_game(g, "player unavailable"); return
        end
        Net.track_with_player_camera(member.player_id, p.bot_id)
    end
    for _,viewer in ipairs(g.spectators or {}) do
        Net.track_with_player_camera(viewer.player_id,p.bot_id)
    end
    Chips.begin_turn(p)
    Visuals.show_turn(g,p)
    for _,member in ipairs(g.players) do Visuals.show_chip(member) end
    open_player_turn(g,p,false)
end

-- Pause leaves all game state and committed transactions in place. Store
-- the UI independently, so it can be redrawn under the new connection id.
pause_match=function(g,disconnected_id)
    if game~=g then return end
    if not g.paused then
        g.paused=true
        g.pause_menus={}
        g.paused_preview=g.attack_preview
        Preview.clear(g)
        VirusSelect.suspend(g,disconnected_id)
        Dice.suspend(g,disconnected_id)
        for _,p in ipairs(g.players) do
            local disconnected=p.player_id==disconnected_id or p.offline
            g.pause_menus[p]=Menu.suspend(p.player_id,disconnected)
        end
    end
    for _,p in ipairs(g.players) do
        if p.player_id==disconnected_id then
            Visuals.clear_hud(p,true)
            p.timer_text,p.pause_text,p.pause_timer=nil,nil,nil
        end
    end
    Visuals.show_pause(g)
end

release_player=function(g,p,bankruptcy)
    p.disqualified=true
    p.forfeit_pending=nil
    if g.pause_menus then g.pause_menus[p]=nil end
    if bankruptcy then Dialog.drop_player(g,p) end
    local released={}
    for space,owner in pairs(g.owners) do
        if owner==p then released[#released+1]=space end
    end
    for _,space in ipairs(released) do Visuals.release(g,space) end
    if p.texture and g.virus_claims and g.virus_claims[p.texture]==p then
        g.virus_claims[p.texture]=nil
    end
    local online=Net.is_player(p.player_id) and (not p.offline or p.rejoining)
    Visuals.clear_pause(p,not online)
    Menu.close(p.player_id,not online)
    Visuals.clear_hud(p,not online)
    p.selection=nil
    remove_piece(p)
    for i,member in ipairs(g.players) do
        if member==p then table.remove(g.players,i); break end
    end
    if online and bankruptcy and in_area(p.player_id,BOARD) then
        -- The eliminated seat no longer participates in gameplay. Its
        -- choice uses a private menu and never holds up the next turn.
        offer_spectate(g,p)
    elseif online then
        Net.unlock_player_camera(p.player_id)
        -- Keep an in-flight reconnect reservation until its transfer lands.
        if p.rejoining and not in_area(p.player_id,BOARD) then
            return_pending[p.player_id]=p
            p.return_elapsed=0
        elseif in_area(p.player_id,LOBBY) then Net.unlock_player_input(p.player_id)
        else request_return(p) end
    end
    log("P"..p.seat.." ("..Names.display(p)..") "..(bankruptcy and "bankrupt" or "forfeited").."; properties returned to bank")
end

-- Resolve all bankrupt participants at a committed action boundary.
-- With two active players keep the original immediate game-over behavior.
settle_bankruptcy=function(g)
    local bankrupt,end_now=Recovery.bankruptcy(g)
    if #bankrupt==0 then return false end
    local labels={}
    for _,p in ipairs(bankrupt) do labels[#labels+1]=Names.display(p) end
    local reason=table.concat(labels," AND ")..(#labels==1 and " IS BANKRUPT!" or " ARE BANKRUPT!")
    if end_now then show_results(g,reason); return true end
    g.eliminated=g.eliminated or {}
    for _,p in ipairs(bankrupt) do
        g.eliminated[#g.eliminated+1]={name=Names.display(p),seat=p.seat}
        release_player(g,p,true)
        reflow_tile(g,p.position)
    end
    local tracked=g.active
    if not tracked or tracked.disqualified then tracked=g.players[1] end
    for _,p in ipairs(Audience.everyone(g)) do
        Net.track_with_player_camera(p.player_id,tracked.bot_id)
    end
    if g.active and not g.active.disqualified then Visuals.show_turn(g,g.active)
    else
        for _,p in ipairs(g.spectators or {}) do
            Font.erase(p,"turn",false)
        end
    end
    Visuals.refresh_opponents(g)
    if #g.players==1 then show_results(g,reason); return true end
    return false
end

local function restore_hud(g)
    for _,p in ipairs(g.players) do
        Visuals.clear_pause(p,false)
        p.timer_text=nil
        if g.hud_ready then
            Font.allocate(p)
            Visuals.update_money(p)
            Visuals.show_modifier(p)
            Visuals.show_chip(p)
            Visuals.show_synchro(p)
        else Font.clear(p,false) end
    end
    for _,p in ipairs(g.spectators or {}) do
        if not p.spectator_offer then
            Visuals.clear_pause(p,false)
            p.timer_text=nil
            Visuals.show_spectator(p)
        end
    end
    if g.hud_ready then Visuals.refresh_opponents(g) end
    if g.hud_ready and g.active and not g.active.disqualified then
        Visuals.show_turn(g,g.active)
        if g.trade_wait and not g.trade_wait.b.disqualified then
            Visuals.show_trade_wait(g.trade_wait.a,g.trade_wait.b)
        end
    end
    local tracked=g.phase=="chip_push" and g.push_target or g.active
    if not tracked or tracked.disqualified then tracked=g.players[1] end
    if tracked and tracked.bot_id then
        for _,p in ipairs(Audience.all(g)) do Net.track_with_player_camera(p.player_id,tracked.bot_id) end
    end
end

try_resume=function(g)
    if game~=g or not g.paused or Recovery.waiting(g) then return end
    local removed={}
    for _,p in ipairs(g.players) do
        if p.forfeit_pending then removed[#removed+1]=p end
    end
    for _,p in ipairs(removed) do release_player(g,p) end
    local phase=g.phase
    local menus,attack=g.pause_menus,g.paused_preview
    g.paused,g.pause_menus,g.paused_preview=nil,nil,nil
    if #g.players==0 then finish_game(g,"all players forfeited"); return end
    restore_hud(g)
    if #g.players==1 and #removed>0 then
        VirusSelect.close_all(g)
        Dice.clear(g)
        Font.allocate(g.players[1])
        if not in_area(g.players[1].player_id,BOARD) then
            local winner=g.players[1]
            finish_game(g,"last player remaining")
            if in_area(winner.player_id,LOBBY) then
                Net.message_player(winner.player_id,"YOU WIN! ALL OTHER PLAYERS FORFEITED.",MUG,MUG_ANIM)
            end
        else show_results(g,"ALL OTHER PLAYERS FORFEITED!") end
        return
    end

    -- Selection, transfer and arrival have no active turn yet.
    if phase=="transferring" then
        for _,p in ipairs(g.players) do if not p.arrived then return end end
        g.phase,g.elapsed="selecting",0
        if not VirusSelect.start(g) then finish_game(g,"virus selection could not open") end
        return
    elseif phase=="selecting" then
        if not VirusSelect.resume(g) then finish_game(g,"virus selection could not resume") end
        return
    elseif phase=="arriving" then return end

    local active=g.active
    if #removed>0 then
        local moving=(phase=="chip_push" and g.push_target) or (phase=="moving" and active)
        for _,p in ipairs(removed) do reflow_tile(g,p.position,moving) end
        if moving and not moving.disqualified then
            g.target=piece_point(g,moving,g.next_position)
        end
        if phase=="chip_push" then
            -- Already committed attack damage stays committed. Finish surviving
            -- forced movement; skip a removed target without charging it rent.
            if g.push_target.disqualified then g.push_done() end
            return
        end
        if active and active.disqualified then
            Dice.clear(g)
            Dialog.clear(g)
            Dialog.stop_turn(g)
            if phase=="landed" then return end -- turn already completed
            complete_turn(g,active)
            return
        end
        if phase=="question" then
            -- A removed trade partner/target invalidates the whole action.
            -- Keep the remaining turn budget, money and chip usage.
            local remaining=g.turn_remaining
            g.trade_wait=nil
            g.decision_epoch=(g.decision_epoch or 0)+1
            Dialog.clear(g)
            open_player_turn(g,active,g.extra_turn,remaining)
            return
        end
        if phase=="area_steal" and not g.owners[active.position] then
            -- Property returned to the bank while the old offer was open.
            Dialog.clear(g)
            resolve_space(g,active,g.landing_flow or {visited={}})
            return
        end
        for _,p in ipairs(removed) do
            if phase~="chip_message" then Dialog.drop_player(g,p) end
        end
    end
    if phase=="dice_animation" then Dice.resume(g) end
    if attack and #removed==0 then Preview.restore(g,attack) end
    for _,p in ipairs(g.players) do
        if not Menu.resume(p.player_id,menus[p]) then
            finish_game(g,"could not restore player menu")
            return
        end
    end
    if phase=="chip_message" then
        for _,p in ipairs(removed) do
            if game~=g or g.phase~="chip_message" then break end
            Dialog.default_player(g,p)
        end
    end
    if game==g then Visuals.show_timer(g,Dialog.remaining(g)) end
    log("Match resumed")
end

forfeit_player=function(g,p)
    if game~=g or p.disqualified or p.forfeit_pending then return end
    p.forfeit_pending=true
    pause_match(g)
    try_resume(g)
end
tick_recovery=function(g,dt)
    poll_reconnect(g,dt)
    if game~=g or not g.paused then return end
    Recovery.tick(g,dt)
    if Recovery.waiting(g) then Visuals.show_pause(g)
    else try_resume(g) end
end

Net:on("tick", function(event)
    local dt = event.delta_time
    -- Expire timers before queued Confirm callbacks on the same tick.
    local before=game
    if before then
        for _,p in ipairs(Audience.everyone(before)) do
            if p.spectator_offer then
                p.spectator_offer=math.max(0,p.spectator_offer-dt)
                if p.spectator_offer<=0 then decide_spectate(before,p,false)
                else
                    local time="TIME "..math.ceil(p.spectator_offer).."S"
                    if p.timer_text~=time then
                        p.timer_text=time
                        Font.draw(p,"timer",time,365,42,1.5,{shadow=true})
                    end
                end
            elseif p.spectator_arm then p.spectator_arm=math.max(0,p.spectator_arm-dt) end
        end
    end
    -- Cosmetic elapsed time is driven by the server tick, frozen on pause.
    if before and not before.paused then before.ui_elapsed=(before.ui_elapsed or 0)+dt end
    if before and not before.paused and Dialog.tick(before,dt) then
        if game==before then
            Visuals.show_timer(before,Dialog.remaining(before))
            if before.hud_ready then Visuals.refresh_opponents(before) end
        end
        return
    end
    Menu.tick(dt)
    for id,p in pairs(spectate_pending) do
        p.transfer_elapsed=p.transfer_elapsed+dt
        if not Net.is_player(id) then spectate_pending[id]=nil
        elseif in_area(id,BOARD) then complete_spectate_transfer(p.match,p)
        elseif p.transfer_elapsed>=TRANSFER_TIMEOUT then
            spectate_pending[id]=nil
            request_return(p)
        end
    end
    refresh_lobby_views()
    for id, p in pairs(return_pending) do
        p.return_elapsed = p.return_elapsed + dt
        if p.return_elapsed >= TRANSFER_TIMEOUT then
            log("Return timed out for " .. Names.display(p))
            if in_area(id, BOARD) then
                request_return(p)
            else complete_return(id) end
        end
    end
    local g = game
    if not g then return end
    if g.paused then tick_recovery(g,dt); return end
    -- Retain candidates that may have joined before the old disconnect event.
    for id,candidate in pairs(reconnect_candidates) do
        if candidate.game~=g or not Net.is_player(id) then reconnect_candidates[id]=nil
        else candidate.age=candidate.age+dt end
    end
    Visuals.show_timer(g,Dialog.remaining(g))
    if g.hud_ready then Visuals.refresh_opponents(g) end
    if g.phase == "transferring" then
        g.elapsed = g.elapsed + dt
        if g.elapsed >= TRANSFER_TIMEOUT then finish_game(g, "start transfer timed out") end
    elseif g.phase == "selecting" then
        local result=VirusSelect.tick(g,dt)
        if result=="error" then finish_game(g,"virus selection failed")
        elseif result=="done" then
            if not VirusSelect.prepare_pieces(g) then
                finish_game(g,"selected virus asset unavailable"); return
            end
            VirusSelect.close_all(g)
            g.phase,g.elapsed="arriving",0
        end
    elseif g.phase == "arriving" then
        g.elapsed = g.elapsed + dt
        if g.elapsed >= ARRIVAL_SECONDS then
            for _,p in ipairs(g.players) do spawn_piece(g,p) end
            Visuals.begin(g)
            g.hud_ready=true
            next_turn(g)
        end
    elseif g.phase == "dice_animation" then
        Dice.tick(g,dt)
    elseif g.phase == "moving" or g.phase == "chip_push" then
        local forced=g.phase=="chip_push"
        local p = forced and g.push_target or g.active
        g.elapsed = g.elapsed + dt
        local t = math.min(g.elapsed / STEP_SECONDS, 1)
        local a, b = g.from, g.target
        local point={x=a.x+(b.x-a.x)*t,y=a.y+(b.y-a.y)*t,z=a.z+(b.z-a.z)*t}
        Net.move_bot(p.bot_id,point.x,point.y,point.z)
        Synchro.move(p,point)
        if t >= 1 then
            local previous = p.position
            p.position = g.next_position
            if not forced then
                local reward=Expanded.jack_in(g,p,previous,p.position,g.move_direction or 1,g.move_source or "dice")
                if reward then
                    Visuals.update_money(p);Visuals.show_chip(p)
                    if reward.chip and not reward.stored then
                        g.lap_rewards=g.lap_rewards or {}
                        g.lap_rewards[#g.lap_rewards+1]=reward.chip
                    end
                    log("P"..p.seat.." passed START: +"..reward.money.."Z; balance "..p.money)
                end
            end
            reflow_tile(g, previous, p)
            reflow_tile(g, p.position, p)
            if forced then
                g.push_remaining=g.push_remaining-1
                if g.push_remaining>0 then start_step(g,p,g.push_direction)
                else g.push_done() end
            else
                g.remaining = g.remaining - 1
                if g.remaining > 0 then start_step(g,p,g.move_direction)
                else
                    log("P"..p.seat.." landed on space "..p.position)
                    resolve_landing(g,p)
                end
            end
        end
    elseif g.phase == "extra_roll" then
        g.elapsed=g.elapsed+dt
        if g.elapsed>=ARRIVAL_SECONDS then open_player_turn(g,g.active,true) end
    elseif g.phase == "landed" then
        g.elapsed = g.elapsed + dt
        if g.elapsed >= ARRIVAL_SECONDS then next_turn(g) end
    elseif g.phase == "results" then
        g.elapsed = g.elapsed + dt
        if g.elapsed >= 120 then finish_game(g, "results timeout") end
    end
end)

log("Table 1 and Table 2 ready; up to 6 players on Table 2.")
