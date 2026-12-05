-- Shared board diagnostics, separate per-player HUDs; not actual economy.
local Font = require("scripts/monopoly/font")
local V = {}
local BOARD = "Table1"
local PROPERTIES = { [2]=true, [3]=true, [5]=true, [7]=true,
    [9]=true, [10]=true, [13]=true, [14]=true, [17]=true,
    [18]=true, [19]=true, [20]=true }
local COLORS = {1, 4, 8, 10}
local MD_IDS = {34, 35, 36, 37}
local GREEN, BLUE = 28, 20

local function attempt(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("[MonopolyEXE] " .. label .. " failed: " .. tostring(err)) end
    return ok
end

V.preload = Font.preload
V.clear_hud = Font.clear

local function draw_money(p)
    Font.draw(p, "money", "P" .. p.seat .. " " .. p.test_money .. "Z", 8, 40, 2)
end

function V.show_turn(g, active)
    for _, p in ipairs(g.players) do
        Font.draw(p, "turn", p == active and "YOUR TURN" or
            ("P" .. active.seat .. " TURN"), 8, 64, 1)
    end
end

function V.shuffle_data(g)
    local choices = {}
    for _, id in ipairs(MD_IDS) do
        if id ~= g.blue_id then choices[#choices + 1] = id end
    end
    local blue = choices[math.random(#choices)]
    if attempt("Mystery Data recolor", function()
        for _, id in ipairs(MD_IDS) do
            local object = assert(Net.get_object_by_id(BOARD, id), "Missing Mystery Data " .. id)
            if not g.original_objects[id] then g.original_objects[id] = object.data end
            local data = {}
            for k, v in pairs(object.data) do data[k] = v end
            data.gid = id == blue and BLUE or GREEN
            Net.set_object_data(BOARD, id, data)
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
    for _, p in ipairs(g.players) do
        p.test_money = 1500
        Font.allocate(p)
        draw_money(p)
    end
end

function V.landed(g, p, point)
    if PROPERTIES[p.position] then
        attempt("Property recolor", function()
            local x, y, z = math.floor(point.x), math.floor(point.y), math.floor(point.z)
            if not g.original_tiles[p.position] then
                local tile = assert(Net.get_tile(BOARD, x, y, z), "Missing floor tile")
                g.original_tiles[p.position] = {x=x, y=y, z=z, tile=tile}
            end
            local gid = COLORS[p.seat]
            Net.set_tile(BOARD, x, y, z, gid)
            print("[MonopolyEXE] P" .. p.seat .. " property " .. p.position .. " -> GID " .. gid)
        end)
    end
    p.test_money = p.test_money + 50
    draw_money(p)
    V.shuffle_data(g)
end

function V.restore_board(g)
    for _, entry in pairs(g.original_tiles or {}) do
        attempt("Restore tile", function()
            local t = entry.tile
            Net.set_tile(BOARD, entry.x, entry.y, entry.z, t.gid,
                t.flipped_horizontally, t.flipped_vertically, t.rotated)
        end)
    end
    for id, data in pairs(g.original_objects or {}) do
        attempt("Restore Mystery Data", function()
            Net.set_object_data(BOARD, id, data)
        end)
    end
    g.original_tiles, g.original_objects = {}, {}
end

return V
