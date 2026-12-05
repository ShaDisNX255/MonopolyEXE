-- MonopolyEXE Phase 6: Battle Chips.
local Direction = require("scripts/libs/direction")
local Visuals = require("scripts/monopoly/visuals")
local Config = require("scripts/monopoly/config")
local Economy = require("scripts/monopoly/economy")
local Menu = require("scripts/monopoly/menu")
local Actions = require("scripts/monopoly/actions")
local Mystery = require("scripts/monopoly/mystery")
local Chips = require("scripts/monopoly/chips")
local Preview = require("scripts/monopoly/attack_preview")
local ChipMenu = require("scripts/monopoly/chip_menu")
local LobbyView = require("scripts/monopoly/lobby_view")
local VirusSelect = require("scripts/monopoly/virus_select")

local LOBBY, BOARD = "default", "Table1"
local MIN_PLAYERS, MAX_PLAYERS = Config.min_players, Config.max_players
local SPACE_COUNT = 20
local STEP_SECONDS, ARRIVAL_SECONDS = 0.40, 0.50
local TRANSFER_TIMEOUT = 60
local MUG = "resources/ow/prog/prog_mug.png"
local MUG_ANIM = "resources/ow/prog/prog_mug.animation"
local MYSTERY_SFX = "/server/assets/sfx/item_get.ogg"
local HOLDING_IDS = {38, 39, 41, 42}
local OFFSETS = {{-.18,-.18}, {.18,-.18}, {-.18,.18}, {.18,.18}}
local spaces, holding = {}, {}
for i = 1, SPACE_COUNT do
    local point = assert(Net.get_object_by_name(BOARD, tostring(i)),
        "Missing Table1 walk point " .. i)
    spaces[i] = {x=point.x, y=point.y, z=point.z}
end
for seat, id in ipairs(HOLDING_IDS) do
    holding[seat] = assert(Net.get_object_by_id(BOARD, id),
        "Missing Player_" .. seat .. " holding point")
end
local spawn = assert(Net.get_object_by_name(LOBBY, "Bot Spawn"), "Missing lobby Bot Spawn")
local host_id = Net.create_bot({
    name="", area_id=LOBBY, solid=true,
    texture_path="/server/assets/prog.png",
    animation_path="/server/assets/prog.animation",
    x=spawn.x, y=spawn.y, z=spawn.z,
})

local lobby, game
local prompts = {}
local return_pending = {} -- Keep late transfer recovery independent of game lifetime.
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
    return "TABLE 1: " .. #l.players .. "/" .. MAX_PLAYERS ..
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
    local point = spaces[index]
    local shared = false
    for _, other in ipairs(g.players) do
        if other ~= p and other.position == index then
            shared = true
            break
        end
    end
    local offset = shared and OFFSETS[p.seat] or {0,0}
    return {x=point.x+offset[1], y=point.y+offset[2], z=point.z}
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
            end
        end
    end
end

local function remove_piece(p)
    if not p.bot_id then return end
    local id = p.bot_id
    if Net.is_bot(id) then Net.remove_bot(id, false) end
    log("Piece " .. tostring(id) .. " still exists: " ..
        tostring(Net.is_bot(id)) .. "; Table1 bots remaining: " .. #Net.list_bots(BOARD))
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
local function finish_game(g, reason, disconnected_id)
    if game ~= g or g.phase == "ending" then return end
    g.phase = "ending" -- invalidate all old turn callbacks immediately
    log("Ending match: " .. reason)
    Preview.clear(g)
    VirusSelect.close_all(g,disconnected_id)
    for _, p in ipairs(g.players) do
        local disconnected = p.player_id == disconnected_id or not Net.is_player(p.player_id)
        Menu.close(p.player_id, disconnected)
        Visuals.clear_hud(p, disconnected)
        if not disconnected then Net.unlock_player_camera(p.player_id) end
    end
    for _, p in ipairs(g.players) do remove_piece(p) end
    Visuals.restore_board(g)
    game = nil
    for _, p in ipairs(g.players) do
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
    log("Match cleanup complete; Table1 bots remaining: " .. #Net.list_bots(BOARD))
end

local function start_match(l, id, round_limit)
    if lobby ~= l or l.host ~= id or game or next(return_pending) then return false end
    if #l.players < MIN_PLAYERS or ready_count(l) ~= #l.players then return false end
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
    local g = {players=l.players, order={}, phase="transferring", elapsed=0, turn=0,
        round_limit=round_limit}
    Economy.begin(g)
    for seat, p in ipairs(g.players) do
        Chips.begin(p)
        p.seat, p.position = seat, Config.test_start_positions[seat] or 1
        assert(p.position%1==0 and p.position>=1 and p.position<=SPACE_COUNT,
            "Invalid test start space")
        local test_chip=Config.test_start_chips[seat]
        if test_chip then
            assert(Config.chips[test_chip],"Invalid test start chip")
            p.chip=test_chip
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
    lobby, game = nil, g
    local order = {}
    for _, p in ipairs(g.order) do order[#order+1] = "P" .. p.seat end
    log("Starting " .. #g.players .. " player match, " .. round_limit ..
        " rounds; turn order: " .. table.concat(order, ", "))
    for _, p in ipairs(g.players) do
        if game ~= g then break end
        Net.lock_player_input(p.player_id)
        local point = holding[p.seat]
        p.transfer_requested = true
        Net.transfer_player(p.player_id, BOARD, false, point.x, point.y, point.z)
    end
    return true
end

Net:on("player_join", function(event)
    Visuals.preload(event.player_id)
    Menu.preload(event.player_id)
    VirusSelect.preload(event.player_id)
    Net.provide_asset_for_player(event.player_id, MYSTERY_SFX)
end)

-- WCity tournament-style live lobby: roster + actions, with no chained
-- question_player dialogs. The original lobby remains a config fallback.
local function lobby_rows(id)
    return LobbyView.rows(lobby,id,MIN_PLAYERS,MAX_PLAYERS,
        lobby and lobby.round_limit or Config.round_options[2] or Config.round_options[1],
        game~=nil or next(return_pending)~=nil)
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
        if game or next(return_pending) then refresh_lobby_views(); return end
        local l=lobby
        local member=l and find_player(l,id)
        if choice=="host" and not l then
            lobby={host=id,players={},round_limit=Config.round_options[2] or Config.round_options[1]}
            register(lobby,id,true)
        elseif choice=="join" and l and not member and #l.players<MAX_PLAYERS then
            register(l,id,false)
        elseif choice=="ready" and member and l.host~=id then
            member.ready=not member.ready
            log(member.name.." ready: "..tostring(member.ready))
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
    if not Menu.open(id,{title="TABLE 1",rows=rows,large=true,live=true,
        on_confirm=choose,on_cancel=function() finish_menu(id,token) end}) then
        finish_menu(id,token)
    end
end

Net:on("actor_interaction", function(event)
    if event.actor_id ~= host_id or event.button ~= 0 then return end
    local id = event.player_id
    if not in_area(id, LOBBY) or prompts[id] or return_pending[id] then return end
    if not Config.use_custom_menus and (game or next(return_pending)) then
        Net.message_player(id, "TABLE 1 IS CURRENTLY IN USE!", MUG, MUG_ANIM)
        return
    end
    local token = {}
    prompts[id] = token
    Net.lock_player_input(id)
    Net.set_bot_direction(host_id, Direction.diagonal_from_points(spawn, Net.get_player_position(id)))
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
                    ask_menu(id, token, "PLAY " .. rounds .. " ROUNDS?", function(accept)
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
                        rows[#rows+1]={id=rounds,text=rounds .. " ROUNDS"}
                    end
                    rows[#rows+1]={id="back",text="BACK"}
                    local opened=Menu.open(id,{
                        title="GAME LENGTH",rows=rows,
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
        direction=Direction.diagonal_from_points(spaces[p.position],spaces[Chips.wrap(p.position+1)]),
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
    if area ~= LOBBY and lobby and find_player(lobby, id) then leave_lobby(lobby, id) end
    if area ~= LOBBY and prompts[id] then finish_menu(id, prompts[id]) end
    local g = game
    local p = g and find_player(g, id)
    if not p then return end
    if g.phase == "transferring" and area == BOARD and not p.arrived then
        p.arrived = true
        Net.lock_player_input(id)
        for _, member in ipairs(g.players) do if not member.arrived then return end end
        g.phase,g.elapsed="selecting",0
        if not VirusSelect.start(g) then finish_game(g,"virus selection could not open") end
    elseif area ~= BOARD and g.phase ~= "transferring" then
        finish_game(g, "player left board")
    end
end)

Net:on("player_disconnect", function(event)
    local id = event.player_id
    Menu.close(id,true)
    prompts[id], return_pending[id] = nil, nil
    if lobby then leave_lobby(lobby, id) end
    if game and find_player(game, id) then
        finish_game(game, "player disconnected", id)
    end
end)

local function start_step(g, p, direction)
    -- Normal rolls advance; forced movement follows the selected attack direction.
    -- Start at the actual bot position to avoid jumping when leaving a group.
    g.from = copy_pos(Net.get_bot_position(p.bot_id))
    g.next_position = Chips.wrap(p.position + (direction or 1))
    g.target = piece_point(g, p, g.next_position)
    g.elapsed = 0
    Net.set_bot_direction(p.bot_id,
        Direction.diagonal_from_points(spaces[p.position], spaces[g.next_position]))
end
local function is_turn(g, p, phase)
    return game == g and g.active == p and g.phase == phase
end
-- Native results messages are acknowledged independently by each player.
local function show_results(g, reason)
    if game ~= g then return end
    g.phase, g.elapsed = "results", 0
    local ranked = Economy.standings(g)
    local winners = {}
    for _, entry in ipairs(ranked) do
        if entry.rank == 1 then winners[#winners+1] = "P" .. entry.player.seat end
    end
    local headline = #winners == 1 and (winners[1] .. " WINS!") or
        (table.concat(winners, " AND ") .. " TIE!")
    log("Results: " .. reason .. "; " .. headline)
    local messages = {reason .. " " .. headline}
    for _, entry in ipairs(ranked) do
        local p = entry.player
        local text = entry.rank .. " - P" .. p.seat .. ": " .. entry.worth ..
            "Z NET WORTH (" .. p.money .. "Z CASH)" .. (p.bankrupt and " BANKRUPT" or "")
        messages[#messages+1] = text
        log(text)
    end
    g.results_remaining = #g.players
    Visuals.show_results(g)
    local function send(p, index)
        if game ~= g or g.phase ~= "results" then return end
        if not in_area(p.player_id, BOARD) then
            finish_game(g, "player unavailable during results"); return
        end
        if index > #messages then
            g.results_remaining = g.results_remaining - 1
            if g.results_remaining == 0 then finish_game(g, reason) end
            return
        end
        Async.message_player(p.player_id, messages[index], MUG, MUG_ANIM).and_then(function(response)
            if game ~= g or g.phase ~= "results" then return end
            if response == nil then finish_game(g, "results dialogue ended"); return end
            send(p, index+1)
        end)
    end
    for _, p in ipairs(g.players) do send(p, 1) end
end

local function complete_turn(g, p)
    if game ~= g or g.active ~= p then return end
    if p.bankrupt then show_results(g, "P" .. p.seat .. " IS BANKRUPT!"); return end
    if Economy.complete_turn(g) then show_results(g, "ROUND LIMIT REACHED!"); return end
    -- Exactly one relocation at the boundary between completed turns.
    Visuals.shuffle_data(g)
    g.phase, g.elapsed = "landed", 0
end

local function resolve_mystery(g,p,color)
    g.phase="mystery_access"
    Async.message_player(p.player_id,"Accessing mystery data...").and_then(function(response)
        if not is_turn(g,p,"mystery_access") then return end
        if response==nil then finish_game(g,"mystery dialogue ended"); return end
        local reward=Mystery.choose(color)
        if reward.kind=="chip" then
            if not Config.use_custom_menus or not Chips.can_receive(p) then
                reward={kind="money",amount=Config.blocked_chip_cash[color]}
            else
                local chip=Chips.choose(color)
                g.phase="chip_reward"
                Net.play_sound_for_player(p.player_id,MYSTERY_SFX)
                local function received(keep_new)
                    if not is_turn(g,p,"chip_reward") then return end
                    if keep_new then p.chip=chip end
                    Visuals.show_chip(p)
                    log("P"..p.seat.." found "..chip.."; held "..tostring(p.chip))
                    complete_turn(g,p)
                end
                if p.chip then
                    Async.question_player(p.player_id,"Got "..chip.."! Replace your "..p.chip.."?")
                        .and_then(function(response)
                            if not is_turn(g,p,"chip_reward") then return end
                            if response==nil then finish_game(g,"chip reward dialogue ended"); return end
                            received(response==1)
                        end)
                else
                    p.chip=chip
                    Visuals.show_chip(p)
                    Async.message_player(p.player_id,"Got "..chip.." Battle Chip!")
                        .and_then(function(response)
                            if not is_turn(g,p,"chip_reward") then return end
                            if response==nil then finish_game(g,"chip reward dialogue ended"); return end
                            received(true)
                        end)
                end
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
        Async.message_player(p.player_id,message).and_then(function(ack)
            if not is_turn(g,p,"mystery_reward") then return end
            if ack==nil then finish_game(g,"mystery reward dialogue ended"); return end
            if extra and not p.bankrupt then
                -- Same active player, same round and same BMD position.
                g.phase,g.elapsed="extra_roll",0
            else complete_turn(g,p) end
        end)
    end)
end

local function landing_message(g, p, message)
    g.phase = "landing_message"
    local mug, anim = Visuals.development_mug(g,p.position)
    Async.message_player(p.player_id, message, mug or MUG, anim or MUG_ANIM).and_then(function(response)
        if not is_turn(g, p, "landing_message") then return end
        if response == nil then finish_game(g, "landing dialogue ended"); return end
        complete_turn(g, p)
    end)
end

local function resolve_landing(g, p)
    local space = p.position
    local color=Mystery.color(g,space)
    if color then resolve_mystery(g,p,color); return end
    local info = Config.properties[space]
    if not info then
        -- Corners have no additional rewards yet.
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
            else landing_message(g,p,"PAID P"..owner.seat.." "..result.paid..
                "Z RENT AT "..info.name.."!") end
        end
        if Chips.can_use(p,"AreaSteal") then
            g.phase="area_steal"
            Async.question_player(p.player_id,"USE AREASTEAL TO TAKE "..info.name..
                " INSTEAD OF PAYING RENT?",MUG,MUG_ANIM).and_then(function(response)
                if not is_turn(g,p,"area_steal") then return end
                if response==nil then finish_game(g,"AreaSteal dialogue ended"); return end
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
        Async.question_player(p.player_id, "BUY " .. info.name .. " FOR " ..
            info.price .. "Z? RENT " .. info.rent .. "Z.", MUG, MUG_ANIM).and_then(function(response)
            if not is_turn(g, p, "purchase") then return end
            if response == nil then finish_game(g, "purchase dialogue ended"); return end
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
                "COLOR SET COMPLETE! BASE RENT DOUBLED!" or (info.name .. " PURCHASED!"))
        end)
    end
end

-- Resolve all direct hits before forced movement. One shared results
-- message per participant; no turn rotation until everyone acknowledges.
local function execute_chip(g,p,chip,dir,back)
    if not is_turn(g,p,"question") or not Chips.can_use(p,chip) then return end
    local info=Config.chips[chip]
    local plan=info.range and Chips.plan(g,p,chip,dir) or nil
    g.phase="chip_effect"
    Preview.clear(g)
    local messages={"P"..p.seat.." USED "..chip:upper().."!"}
    local queue={}
    if info.shield then
        assert(Chips.defend(p,chip))
        messages[#messages+1]=chip:upper().." ACTIVE!"
    elseif info.utility=="wind" then
        assert(Chips.consume(p,chip))
        local count=0
        for _,q in ipairs(g.players) do
            if q~=p and q.shield then
                Chips.clear_shield(q); count=count+1
                messages[#messages+1]="P"..q.seat.." LOST DEFENSE!"
            end
        end
        if count==0 then messages[#messages+1]="NO DEFENSES TO REMOVE!" end
    elseif plan then
        assert(Chips.consume(p,chip))
        if #plan.targets==0 then messages[#messages+1]="NO TARGETS HIT!" end
        for _,q in ipairs(plan.targets) do
            local hit=Chips.hit(p,q,info,dir)
            local text="P"..q.seat.." LOST "..hit.lost.."Z"
            if hit.block then text=text.." ("..hit.block..")" end
            if hit.counter>0 then text=text.."; P"..p.seat.." COUNTERED FOR "..hit.counter.."Z" end
            if hit.slow then text=text.." SLOWED" end
            if hit.push~=0 then
                queue[#queue+1]={player=q,steps=math.abs(hit.push),
                    direction=hit.push<0 and -1 or 1}
                text=text.." PUSHED "..math.abs(hit.push)..
                    (hit.push<0 and " BACKWARD" or " FORWARD")
            end
            messages[#messages+1]=text.."!"
            Net.shake_player_camera(q.player_id,2,0.25)
        end
    else g.phase="question"; back(); return end
    for _,q in ipairs(g.players) do
        Visuals.update_money(q)
        Visuals.show_modifier(q)
        Visuals.show_chip(q)
    end
    local function finish()
        if game~=g or g.active~=p then return end
        g.phase="chip_message"
        for _,q in ipairs(g.players) do Net.track_with_player_camera(q.player_id,p.bot_id) end
        local remaining=#g.players
        local text=table.concat(messages," ")
        for _,q in ipairs(g.players) do
            Async.message_player(q.player_id,text).and_then(function(response)
                if not is_turn(g,p,"chip_message") then return end
                if response==nil then finish_game(g,"chip dialogue ended"); return end
                remaining=remaining-1
                if remaining==0 then
                    for _,member in ipairs(g.players) do
                        if member.bankrupt then
                            show_results(g,"P"..member.seat.." IS BANKRUPT!"); return
                        end
                    end
                    g.phase="question"
                    back()
                end
            end)
        end
    end
    local function push_next()
        if game~=g or g.active~=p then return end
        local push=table.remove(queue,1)
        if not push then finish(); return end
        local q=push.player
        if q.bankrupt then push_next(); return end
        g.phase="chip_push"
        g.push_target=q
        g.push_remaining=push.steps
        g.push_direction=push.direction
        for _,member in ipairs(g.players) do
            Net.track_with_player_camera(member.player_id,q.bot_id)
        end
        g.push_done=function()
            local owner=g.owners[q.position]
            if owner and owner~=q and not q.bankrupt then
                local rent=Economy.pay_rent(g,q,q.position)
                Visuals.update_money(q); Visuals.update_money(owner)
                messages[#messages+1]="P"..q.seat.." PAID P"..owner.seat..
                    " "..rent.paid.."Z FORCED RENT!"
            end
            g.push_target,g.push_done,g.push_direction=nil,nil,nil
            push_next()
        end
        start_step(g,q,g.push_direction)
    end
    push_next()
end

local function open_player_turn(g,p,extra)
    if game ~= g or g.active~=p then return end
    g.phase = "question"
    log("Round " .. g.round .. "/" .. g.round_limit .. ": P" .. p.seat ..
        " (" .. p.name .. "), space " .. p.position .. ", balance " .. p.money ..
        (extra and " (extra roll)" or ""))
    local function roll()
        if not is_turn(g,p,"question") then return end
        local modifier,die
        g.roll,modifier,die=Mystery.roll(p)
        Visuals.show_modifier(p)
        local function move_after_roll()
            g.remaining=g.roll
            g.phase="roll_message"
            log("P"..p.seat.." rolled "..g.roll.." from space "..p.position..
                " (die "..die..", modifier "..tostring(modifier)..")")
            local message="YOU ROLLED A "..g.roll.."!"
            if modifier=="hpmemory" then message="YOU ROLLED A "..die.."! HPMEMORY ADDS 2! TOTAL "..g.roll.."!"
            elseif modifier=="bugfrag" then message="BUGFRAG LIMITS YOUR DICE! YOU ROLLED A "..g.roll.."!" end
            Async.message_player(p.player_id,message,MUG,MUG_ANIM).and_then(function(result)
                if not is_turn(g,p,"roll_message") then return end
                if result==nil then finish_game(g,"roll dialogue ended"); return end
                g.phase="moving"
                start_step(g,p)
            end)
        end
        if Chips.can_use(p,"FullCust") then
            g.phase="fullcust"
            Async.question_player(p.player_id,"ROLLED "..g.roll.."! USE FULLCUST TO REROLL?",
                MUG,MUG_ANIM).and_then(function(response)
                if not is_turn(g,p,"fullcust") then return end
                if response==nil then finish_game(g,"FullCust dialogue ended"); return end
                if response==1 and Chips.consume(p,"FullCust") then
                    -- The original roll modifier applies to the replacement roll.
                    p.roll_modifier=modifier
                    g.roll,modifier,die=Mystery.roll(p)
                    Visuals.show_modifier(p); Visuals.show_chip(p)
                end
                move_after_roll()
            end)
        else move_after_roll() end
    end
    local function native_prompt()
        Async.question_player(p.player_id, "P" .. p.seat .. ", SPACE " .. p.position ..
            ". ROLL THE DICE? (NO ENDS TEST)", MUG, MUG_ANIM).and_then(function(response)
            if not is_turn(g,p,"question") then return end
            if response==nil then finish_game(g,"turn dialogue ended"); return end
            if response~=1 then finish_game(g,"P" .. p.seat .. " ended test"); return end
            roll()
        end)
    end
    local function open_turn_menu()
        if not is_turn(g,p,"question") then return end
        if not Config.use_custom_menus then native_prompt(); return end
        local opened=Menu.open(p.player_id,{
            title=extra and "EXTRA ROLL" or "YOUR TURN",font_owner=p,large=false,
            rows={{id="roll",text="ROLL DICE"},
                {id="chip",text=p.chip and ("CHIP "..p.chip) or "NO CHIP",
                    enabled=p.chip~=nil and not p.chip_used},
                {id="develop",text="PROPERTIES"},{id="trade",text="TRADE",enabled=#g.players>1},
                {id="end",text="END GAME"}},
            on_confirm=function(choice)
                if not is_turn(g,p,"question") then return end
                if choice=="roll" then roll(); return end
                if choice=="chip" then
                    ChipMenu.open({
                        g=g,p=p,spaces=spaces,back=open_turn_menu,
                        valid=function() return is_turn(g,p,"question") end,
                        use=function(chip,dir) execute_chip(g,p,chip,dir,open_turn_menu) end,
                    })
                    return
                end
                if choice=="develop" or choice=="trade" then
                    local ctx={g=g,p=p,spaces=spaces,
                        valid=function() return is_turn(g,p,"question") end}
                    ctx.back=function()
                        if not ctx.valid() then return end
                        Actions.restore_preview(ctx)
                        open_turn_menu()
                    end
                    if choice=="develop" then Actions.develop(ctx) else Actions.trade(ctx) end
                    return
                end
                g.phase="end_confirm"
                Async.question_player(p.player_id,"END THIS GAME?",MUG,MUG_ANIM).and_then(function(response)
                    if not is_turn(g,p,"end_confirm") then return end
                    if response==nil or response==1 then finish_game(g,"P" .. p.seat .. " ended test")
                    else g.phase="question"; open_turn_menu() end
                end)
            end,
        })
        if not opened then native_prompt() end
    end
    open_turn_menu()
end

local function next_turn(g)
    if game ~= g then return end
    g.turn = g.turn % #g.order + 1
    local p = g.order[g.turn]
    g.active = p
    for _, member in ipairs(g.players) do
        if not in_area(member.player_id, BOARD) then
            finish_game(g, "player unavailable"); return
        end
        Net.track_with_player_camera(member.player_id, p.bot_id)
    end
    Chips.begin_turn(p)
    Visuals.show_turn(g,p)
    for _,member in ipairs(g.players) do Visuals.show_chip(member) end
    open_player_turn(g,p,false)
end

Net:on("tick", function(event)
    local dt = event.delta_time
    Menu.tick(dt)
    refresh_lobby_views()
    for id, p in pairs(return_pending) do
        p.return_elapsed = p.return_elapsed + dt
        if p.return_elapsed >= TRANSFER_TIMEOUT then
            log("Return timed out for P" .. p.seat)
            if in_area(id, BOARD) then
                request_return(p)
            else complete_return(id) end
        end
    end
    local g = game
    if not g then return end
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
            next_turn(g)
        end
    elseif g.phase == "moving" or g.phase == "chip_push" then
        local forced=g.phase=="chip_push"
        local p = forced and g.push_target or g.active
        g.elapsed = g.elapsed + dt
        local t = math.min(g.elapsed / STEP_SECONDS, 1)
        local a, b = g.from, g.target
        Net.move_bot(p.bot_id, a.x+(b.x-a.x)*t, a.y+(b.y-a.y)*t, a.z+(b.z-a.z)*t)
        if t >= 1 then
            local previous = p.position
            p.position = g.next_position
            if not forced and p.position == 1 then
                local reward = Economy.pass_start(p)
                Visuals.update_money(p)
                log("P" .. p.seat .. " passed START: +" .. reward .. "Z; balance " .. p.money)
            end
            reflow_tile(g, previous, p)
            reflow_tile(g, p.position, p)
            if forced then
                g.push_remaining=g.push_remaining-1
                if g.push_remaining>0 then start_step(g,p,g.push_direction)
                else g.push_done() end
            else
                g.remaining = g.remaining - 1
                if g.remaining > 0 then start_step(g,p)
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

log("Phase 6 ready: " .. SPACE_COUNT .. " board spaces; " .. MIN_PLAYERS .. "-" .. MAX_PLAYERS .. " players.")
