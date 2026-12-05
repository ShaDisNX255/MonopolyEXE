-- Adapted indicator-object technique from Template-Liberation-Missions
-- (ninjaman255, GPL-3.0). No Liberation/ezlibs dependency.
local P={}
local BOARD="Table1"
local ASSET="/server/assets/tiles/attack_indicator.tsx"
function P.clear(g)
    for _,id in ipairs(g.attack_indicators or {}) do
        local ok,err=pcall(Net.remove_object,BOARD,id)
        if not ok then print("[MonopolyEXE] Indicator cleanup failed: "..tostring(err)) end
    end
    g.attack_indicators={}
end
function P.show(g,p,spaces,plan)
    P.clear(g)
    local ok,err=pcall(function()
        local gid=assert(Net.get_tileset(BOARD,ASSET),"Missing attack indicator tileset").first_gid
        for _,space in ipairs(plan.path) do
            local point=assert(spaces[space])
            local z=math.floor(point.z)
            -- Same top-aligned 64x32 object dimensions and 1px offsets as
            -- Liberation's selection.lua. ONB object coordinates are tile units.
            local id=assert(Net.create_object(BOARD,{
                x=math.floor(point.x)+1/32,y=math.floor(point.y)+1/32,z=z,
                width=64/32,height=32/32,data={type="tile",gid=gid+(plan.hit_tiles[space] and 1 or 0)}
            }))
            g.attack_indicators[#g.attack_indicators+1]=id
            for _,other in ipairs(Net.list_players(BOARD)) do
                if other~=p.player_id then Net.exclude_object_for_player(other,id) end
            end
        end
    end)
    if not ok then
        P.clear(g)
        print("[MonopolyEXE] Attack preview failed: "..tostring(err))
    end
    return ok
end
return P
