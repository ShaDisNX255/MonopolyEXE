-- Temporary Phase 1 visual diagnostics. No actual game economy.
local V = {}
local BOARD = "Table1"
local SPRITE = "monopoly_test_font"
local TEXTURE = "/server/assets/ui/fonts.png"
local ANIMATION = "/server/assets/ui/fonts.animation"
-- THICK glyphs are 6x10 pixels; at 2x, use a 14px advance.
local FONT_STYLE = "THICK_"
local FONT_SCALE = 2
local GLYPH_ADVANCE = 7 * FONT_SCALE
local PROPERTIES = { [2]=true, [3]=true, [5]=true, [7]=true,
    [9]=true, [10]=true, [13]=true, [14]=true, [17]=true,
    [18]=true, [19]=true, [20]=true }
local COLORS = {1, 4, 8, 10}
local MD_IDS = {34, 35, 36, 37}
local GREEN, BLUE = 28, 20

-- Keep optional visual tests from breaking the verified movement loop.
local function attempt(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("[MonopolyEXE] " .. label .. " failed: " .. tostring(err)) end
    return ok
end

function V.preload(player_id)
    attempt("HUD preload", function()
        Net.provide_asset_for_player(player_id, TEXTURE)
        Net.provide_asset_for_player(player_id, ANIMATION)
    end)
end

function V.draw_hud(s)
    return attempt("HUD draw", function()
        local value = tostring(s.test_money) .. "Z"
        -- Track attempted IDs even if drawing fails partway through the text.
        local previous_length = s.hud_length or 0
        s.hud_length = math.max(previous_length, #value)
        for i = 1, #value do
            Net.player_draw_sprite(s.player_id, SPRITE, {
                id = SPRITE .. "_" .. i,
                x = 8 + (i - 1) * GLYPH_ADVANCE, y = 40, z = 10,
                sx = FONT_SCALE, sy = FONT_SCALE,
                anim_state = FONT_STYLE .. value:sub(i, i),
            })
        end
        for i = #value + 1, previous_length do
            Net.player_erase_sprite(s.player_id, SPRITE .. "_" .. i)
        end
        s.hud_length = #value
    end)
end

-- Erase the individual glyph objects before deallocating their shared atlas.
-- A successful API call confirms server dispatch, not client rendering.
function V.clear_hud(s, disconnected)
    if disconnected then
        s.hud_length = 0
        s.hud_allocated = false
        return
    end
    if not s.hud_allocated and (s.hud_length or 0) == 0 then return end

    local length = s.hud_length or 0
    local erased = 0
    for i = 1, length do
        if attempt("HUD erase glyph " .. i, function()
            Net.player_erase_sprite(s.player_id, SPRITE .. "_" .. i)
        end) then
            erased = erased + 1
        end
    end
    local deallocated = attempt("HUD deallocation", function()
        Net.player_dealloc_sprite(s.player_id, SPRITE)
    end)
    print("[MonopolyEXE] HUD erase calls: " .. erased .. "/" .. length ..
        "; atlas deallocation call: " .. tostring(deallocated))
    -- Retain failed cleanup state so release() can retry after transfer.
    if erased == length then s.hud_length = 0 end
    if deallocated then s.hud_allocated = false end
end

function V.allocate_hud(s)
    V.clear_hud(s, false)
    s.hud_length = 0
    s.hud_allocated = attempt("HUD allocation", function()
        Net.player_alloc_sprite(s.player_id, SPRITE, {
            texture_path = TEXTURE, anim_path = ANIMATION, anim_state = FONT_STYLE .. "0",
        })
    end)
    if s.hud_allocated then V.draw_hud(s) end
end

function V.shuffle_data(s)
    local choices = {}
    for _, id in ipairs(MD_IDS) do
        if id ~= s.blue_id then choices[#choices + 1] = id end
    end
    local blue = choices[math.random(#choices)]
    if attempt("Mystery Data recolor", function()
        for _, id in ipairs(MD_IDS) do
            local object = assert(Net.get_object_by_id(BOARD, id), "Missing Mystery Data " .. id)
            if not s.original_objects[id] then s.original_objects[id] = object.data end
            local data = {}
            for k, v in pairs(object.data) do data[k] = v end
            data.gid = id == blue and BLUE or GREEN
            Net.set_object_data(BOARD, id, data)
        end
    end) then
        s.blue_id = blue
        print("[MonopolyEXE] Blue Mystery Data: object " .. blue)
    end
end

function V.begin(s)
    s.test_money = 1500
    s.original_tiles = {}
    s.original_objects = {}
    s.color_index = 0
    V.shuffle_data(s)
    V.allocate_hud(s)
end

function V.landed(s, point)
    -- Cycle ownership colors only on property landings, for diagnostics.
    if PROPERTIES[s.position] then
        attempt("Property recolor", function()
            local x, y, z = math.floor(point.x), math.floor(point.y), math.floor(point.z)
            if not s.original_tiles[s.position] then
                local tile = assert(Net.get_tile(BOARD, x, y, z), "Missing floor tile")
                s.original_tiles[s.position] = {x=x, y=y, z=z, tile=tile}
            end
            s.color_index = s.color_index % #COLORS + 1
            local gid = COLORS[s.color_index]
            Net.set_tile(BOARD, x, y, z, gid)
            print("[MonopolyEXE] Property " .. s.position .. " -> GID " .. gid)
        end)
    end
    s.test_money = s.test_money + 50
    if s.hud_allocated then V.draw_hud(s) end
    V.shuffle_data(s)
end

function V.cleanup(s, disconnected)
    for _, entry in pairs(s.original_tiles or {}) do
        attempt("Restore tile", function()
            local t = entry.tile
            Net.set_tile(BOARD, entry.x, entry.y, entry.z, t.gid,
                t.flipped_horizontally, t.flipped_vertically, t.rotated)
        end)
    end
    for id, data in pairs(s.original_objects or {}) do
        attempt("Restore Mystery Data", function()
            Net.set_object_data(BOARD, id, data)
        end)
    end
    s.original_tiles, s.original_objects = {}, {}
    V.clear_hud(s, disconnected)
end

return V
