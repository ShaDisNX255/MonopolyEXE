-- MonopolyEXE - Phase 1: single-player board movement test.
-- Native ONB APIs only. No economy, custom HUD, or multiplayer rules yet.

local Direction = require("scripts/libs/direction")
local Visuals = require("scripts/monopoly/visuals")

local LOBBY = "default"
local BOARD = "Table1"
local SPACE_COUNT = 20
local STEP_SECONDS = 0.40
local ARRIVAL_SECONDS = 0.50
local TRANSFER_TIMEOUT = 60
local MUG = "resources/ow/prog/prog_mug.png"
local MUG_ANIM = "resources/ow/prog/prog_mug.animation"
local VIRUS_PATH = "/server/assets/players/Beetank/"

local textures = {
    "BeetankOW.png", "BeetankEXOW.png",
    "Beetank2OW.png", "Beetank2EXOW.png",
    "Beetank3OW.png", "Beetank3EXOW.png",
}

local spaces = {}
for i = 1, SPACE_COUNT do
    local point = assert(Net.get_object_by_name(BOARD, tostring(i)),
        "Missing Table1 walk point " .. i)
    spaces[i] = { x = point.x, y = point.y, z = point.z }
end

-- Player_1 is a Tiled object type, not a name, in the current map.
local holding = assert(Net.get_object_by_id(BOARD, 38),
    "Missing Table1 Player_1 holding point (object 38)")
local spawn = assert(Net.get_object_by_name(LOBBY, "Bot Spawn"),
    "Missing lobby Bot Spawn")

local host_id = Net.create_bot({
    name = "",
    area_id = LOBBY,
    texture_path = "/server/assets/prog.png",
    animation_path = "/server/assets/prog.animation",
    x = spawn.x, y = spawn.y, z = spawn.z,
    solid = true,
})

-- Only one test session can occupy Table1 for this milestone.
local session
local lobby_prompts = {}

local function current(s, phase)
    return session == s and s.phase == phase
end

local function remove_piece(s)
    if s.bot_id then
        if Net.is_bot(s.bot_id) then Net.remove_bot(s.bot_id, false) end
        s.bot_id = nil
    end
end

local function release(s, disconnected)
    Visuals.cleanup(s, disconnected)
    remove_piece(s)
    if session == s then session = nil end
end

local function return_to_lobby(s)
    if session ~= s or s.phase == "returning" then return end
    s.phase = "returning"
    s.elapsed = 0
    Net.unlock_player_camera(s.player_id)
    Visuals.cleanup(s, false)
    remove_piece(s)
    if Net.get_player_area(s.player_id) == LOBBY then
        Net.unlock_player_input(s.player_id)
        release(s)
    else
        local p = s.lobby_position
        print("[MonopolyEXE] Returning to lobby at " .. p.x .. ", " .. p.y .. ", " .. p.z)
        Net.transfer_player(s.player_id, LOBBY, false, p.x, p.y, p.z, s.lobby_direction)
    end
end

local ask_roll

local function start_step(s)
    s.from = spaces[s.position]
    s.next_position = s.position % SPACE_COUNT + 1
    s.target = spaces[s.next_position]
    s.elapsed = 0
    Net.set_bot_direction(s.bot_id,
        Direction.diagonal_from_points(s.from, s.target))
end

ask_roll = function(s, text)
    if session ~= s then return end
    s.phase = "question"
    Async.question_player(s.player_id, text, MUG, MUG_ANIM)
        .and_then(function(response)
            if not current(s, "question") or response == nil then return end
            if response ~= 1 then
                return_to_lobby(s)
                return
            end
            s.roll = math.random(1, 6)
            s.remaining = s.roll
            s.phase = "roll_message"
            print("[MonopolyEXE] Rolled " .. s.roll .. " from space " .. s.position)
            Async.message_player(s.player_id,
                "YOU ROLLED A " .. s.roll .. "!", MUG, MUG_ANIM)
                .and_then(function(result)
                    if not current(s, "roll_message") or result == nil then return end
                    s.phase = "moving"
                    start_step(s)
                end)
        end)
end

local function start_test(player_id)
    local p = Net.get_player_position(player_id)
    local s = {
        lobby_position = {x=p.x, y=p.y, z=p.z},
        lobby_direction = Net.get_player_direction(player_id),
        player_id = player_id,
        position = 1,
        phase = "transferring",
        elapsed = 0,
        texture = textures[math.random(#textures)],
    }
    session = s
    Net.lock_player_input(player_id)
    Net.transfer_player(player_id, BOARD, false,
        holding.x, holding.y, holding.z)
end

Net:on("player_connect", function(event)
    Visuals.preload(event.player_id)
end)

Net:on("actor_interaction", function(event)
    if event.actor_id ~= host_id or event.button ~= 0 then return end
    local player_id = event.player_id
    if Net.get_player_area(player_id) ~= LOBBY or lobby_prompts[player_id] then return end
    if session then
        Net.message_player(player_id, "TABLE 1 IS CURRENTLY IN USE!", MUG, MUG_ANIM)
        return
    end

    lobby_prompts[player_id] = true
    Net.lock_player_input(player_id)
    Net.set_bot_direction(host_id, Direction.diagonal_from_points(
        spawn, Net.get_player_position(player_id)))

    Async.question_player(player_id, "START A BOARD MOVEMENT TEST?", MUG, MUG_ANIM)
        .and_then(function(response)
            if not lobby_prompts[player_id] then return end
            lobby_prompts[player_id] = nil
            if response == nil then return end
            if response == 1 and not session and Net.get_player_area(player_id) == LOBBY then
                start_test(player_id)
            else
                Net.unlock_player_input(player_id)
                if response == 1 and session then
                    Net.message_player(player_id, "TABLE 1 IS CURRENTLY IN USE!", MUG, MUG_ANIM)
                end
            end
        end)
end)

Net:on("player_area_transfer", function(event)
    local s = session
    if not s or s.player_id ~= event.player_id then return end
    local area = Net.get_player_area(s.player_id)
    if s.phase == "transferring" and area == BOARD then
        Net.lock_player_input(s.player_id)
        local p = spaces[1]
        s.bot_id = Net.create_bot({
            name = "",
            area_id = BOARD,
            texture_path = VIRUS_PATH .. s.texture,
            animation_path = VIRUS_PATH .. "overworld.animation",
            x = p.x, y = p.y, z = p.z,
            direction = Direction.diagonal_from_points(p, spaces[2]),
            warp_in = false,
            solid = false,
        })
        s.phase = "arriving"
        s.elapsed = 0
        print("[MonopolyEXE] Spawned " .. s.texture .. " at space 1")
    elseif s.phase == "returning" and area == LOBBY then
        Net.unlock_player_camera(s.player_id)
        Net.unlock_player_input(s.player_id)
        release(s)
    elseif area ~= BOARD and s.phase ~= "transferring" then
        Net.unlock_player_camera(s.player_id)
        Net.unlock_player_input(s.player_id)
        release(s)
    end
end)

Net:on("player_disconnect", function(event)
    lobby_prompts[event.player_id] = nil
    if session and session.player_id == event.player_id then
        release(session, true)
    end
end)

Net:on("tick", function(event)
    local s = session
    if not s then return end
    if s.phase == "transferring" or s.phase == "returning" then
        s.elapsed = s.elapsed + event.delta_time
        if s.elapsed >= TRANSFER_TIMEOUT then
            print("[MonopolyEXE] Transfer timed out: " .. s.phase)
            Net.unlock_player_camera(s.player_id)
            Net.unlock_player_input(s.player_id)
            release(s)
        end
    elseif s.phase == "arriving" then
        s.elapsed = s.elapsed + event.delta_time
        if s.elapsed >= ARRIVAL_SECONDS then
            Net.track_with_player_camera(s.player_id, s.bot_id)
            Visuals.begin(s)
            s.phase = "hud_question"
            Async.question_player(s.player_id, "CAN YOU SEE 1500Z NEAR THE TOP LEFT?", MUG, MUG_ANIM)
                .and_then(function(response)
                    if not current(s, "hud_question") or response == nil then return end
                    print("[MonopolyEXE] Initial HUD visible: " .. tostring(response == 1))
                    if response == 1 then
                        ask_roll(s, "YOU ARE ON SPACE 1! ROLL THE DICE?")
                    else
                        Visuals.preload(s.player_id)
                        s.phase = "hud_retry"
                        s.elapsed = 0
                    end
                end)
        end
    elseif s.phase == "hud_retry" then
        s.elapsed = s.elapsed + event.delta_time
        if s.elapsed >= 2 then
            Visuals.allocate_hud(s)
            s.phase = "hud_retry_question"
            Async.question_player(s.player_id, "CAN YOU SEE THE ZENNY COUNTER NOW?", MUG, MUG_ANIM)
                .and_then(function(response)
                    if not current(s, "hud_retry_question") or response == nil then return end
                    print("[MonopolyEXE] Reallocated HUD visible: " .. tostring(response == 1))
                    ask_roll(s, "YOU ARE ON SPACE 1! ROLL THE DICE?")
                end)
        end
    elseif s.phase == "moving" then
        s.elapsed = s.elapsed + event.delta_time
        local t = math.min(s.elapsed / STEP_SECONDS, 1)
        local a, b = s.from, s.target
        Net.move_bot(s.bot_id,
            a.x + (b.x - a.x) * t,
            a.y + (b.y - a.y) * t,
            a.z + (b.z - a.z) * t)

        if t >= 1 then
            s.position = s.next_position
            s.remaining = s.remaining - 1
            if s.remaining > 0 then
                start_step(s)
            else
                print("[MonopolyEXE] Landed on space " .. s.position)
                Visuals.landed(s, spaces[s.position])
                ask_roll(s, "YOU LANDED ON SPACE " .. s.position .. "! ROLL AGAIN?")
            end
        end
    end
end)

print("[MonopolyEXE] Phase 1 ready: " .. SPACE_COUNT .. " board spaces loaded.")
