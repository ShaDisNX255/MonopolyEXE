-- Native sprite helper. Coordinates are native screen pixels, not world tiles.
-- Pattern adapted from shadis_hp net-games add/update/remove_ui_element.
local U = {}
local function attempt(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("[MonopolyEXE] " .. label .. " failed: " .. tostring(err)) end
    return ok
end
function U.preload(id, path)
    return attempt("UI preload", function() Net.provide_asset_for_player(id, path) end)
end
function U.draw(s, key, path, props)
    s.sprites = s.sprites or {}
    local sprite = "monopoly_menu_" .. key
    local rec = s.sprites[key]
    if not rec then
        rec = {sprite=sprite, object=sprite .. "_obj"}
        s.sprites[key] = rec
        if not attempt("UI allocation", function()
            Net.player_alloc_sprite(s.player_id, sprite, {texture_path=path})
        end) then return false end
        rec.allocated = true
    end
    if not rec.allocated then return false end
    props.id = rec.object
    props.ox, props.oy = props.ox or 0, props.oy or 0
    return attempt("UI draw", function() Net.player_draw_sprite(s.player_id, sprite, props) end)
end
function U.clear(s, disconnected)
    for _, rec in pairs(s.sprites or {}) do
        if not disconnected then
            attempt("UI erase", function() Net.player_erase_sprite(s.player_id, rec.object) end)
            if rec.allocated then
                attempt("UI deallocate", function() Net.player_dealloc_sprite(s.player_id, rec.sprite) end)
            end
        end
    end
    s.sprites = {}
end
return U
