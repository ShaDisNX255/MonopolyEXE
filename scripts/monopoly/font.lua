-- Native sprite text renderer. Each player owns one atlas allocation.
local F = {}
local SPRITE = "monopoly_font"
local TEXTURE = "/server/assets/ui/fonts.png"
local ANIMATION = "/server/assets/ui/fonts.animation"

local function attempt(label, fn)
    local ok, err = pcall(fn)
    if not ok then print("[MonopolyEXE] " .. label .. " failed: " .. tostring(err)) end
    return ok
end

function F.preload(player_id)
    attempt("Font preload", function()
        Net.provide_asset_for_player(player_id, TEXTURE)
        Net.provide_asset_for_player(player_id, ANIMATION)
    end)
end

function F.allocate(p)
    p.glyphs = p.glyphs or {}
    if p.font_allocated then return true end
    p.font_allocated = attempt("Font allocation", function()
        Net.player_alloc_sprite(p.player_id, SPRITE, {
            texture_path = TEXTURE, anim_path = ANIMATION, anim_state = "THICK_0",
        })
    end)
    return p.font_allocated
end

-- THICK uppercase and numeric glyphs are 6x10. Space advances without drawing.
-- A line ID is independent of the text, so updates reuse the same objects.
function F.draw(p, line, value, x, y, scale, opts)
    if not p.font_allocated then return false end
    opts = opts or {}
    scale = scale or 2
    value = tostring(value):upper()
    p.glyphs = p.glyphs or {}
    local prefix = SPRITE .. "_" .. line .. "_"
    local used = {}
    return attempt("Font draw " .. line, function()
        for i = 1, #value do
            local char = value:sub(i, i)
            if char:match("[A-Z0-9_+%.%-]") or char==">" or char=="'" then
                local id = prefix .. i
                used[id] = true
                p.glyphs[id] = true
                local style = opts.style=="GRADIENT_GREEN" and char:match("%d") and
                    "GRADIENT_GREEN_" or "THICK_"
                local advance = opts.style=="GRADIENT_GREEN" and 8 or 7
                local props = {
                    id = id, x = x + math.floor((i - 1) * advance * scale), y = y, z = opts.z or 10,
                    sx = scale, sy = scale, anim_state = style .. char,
                }
                -- Preserve the atlas's green gradient; tint only THICK glyphs
                -- when a line mixes the two styles (e.g. cash + Z suffix).
                if opts.tint and style=="THICK_" then
                    props.r, props.g, props.b = opts.tint.r, opts.tint.g, opts.tint.b
                    props.color_mode = opts.tint.color_mode or 0
                end
                if opts.shadow and style=="THICK_" then
                    local shadow_id=id .. "_shadow"
                    used[shadow_id],p.glyphs[shadow_id]=true,true
                    local offset=math.max(1,math.floor(scale))
                    Net.player_draw_sprite(p.player_id,SPRITE,{
                        id=shadow_id,x=props.x+offset,y=y+offset,z=props.z-1,
                        sx=scale,sy=scale,anim_state=props.anim_state,
                        r=20,g=27,b=43,color_mode=2,
                    })
                end
                Net.player_draw_sprite(p.player_id, SPRITE, props)
            end
        end
        for id in pairs(p.glyphs) do
            if id:sub(1, #prefix) == prefix and not used[id] then
                Net.player_erase_sprite(p.player_id, id)
                p.glyphs[id] = nil
            end
        end
    end)
end

-- Remove one text line without disturbing other text using the same atlas.
function F.erase(p, line, disconnected)
    local prefix = SPRITE .. "_" .. line .. "_"
    for id in pairs(p.glyphs or {}) do
        if id:sub(1, #prefix) == prefix then
            if disconnected or attempt("Font erase " .. id, function()
                Net.player_erase_sprite(p.player_id, id)
            end) then p.glyphs[id] = nil end
        end
    end
end

function F.clear(p, disconnected)
    if disconnected then
        p.glyphs, p.font_allocated = {}, false
        return
    end
    local total, erased = 0, 0
    for id in pairs(p.glyphs or {}) do
        total = total + 1
        if attempt("Font erase " .. id, function()
            Net.player_erase_sprite(p.player_id, id)
        end) then
            p.glyphs[id] = nil
            erased = erased + 1
        end
    end
    if p.font_allocated or total > 0 then
        local ok = attempt("Font deallocation", function()
            Net.player_dealloc_sprite(p.player_id, SPRITE)
        end)
        if ok then p.font_allocated = false end
        print("[MonopolyEXE] " .. (p.seat and ("P" .. p.seat .. " HUD") or "Menu font") .. " erase calls: " ..
            erased .. "/" .. total .. "; atlas deallocation call: " .. tostring(ok))
    end
end

return F
