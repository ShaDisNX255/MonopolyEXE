-- Adapted indicator-object technique from Template-Liberation-Missions
-- (ninjaman255, GPL-3.0). No Liberation/ezlibs dependency.
local P={}
local Boards=require("scripts/monopoly/boards")
local ASSET="/server/assets/tiles/attack_indicator.tsx"
function P.clear(g)
    for _,id in ipairs(g.attack_indicators or {}) do
        local ok,err=pcall(Net.remove_object,Boards.match(g).area,id)
        if not ok then print("[MonopolyEXE] Indicator cleanup failed: "..tostring(err)) end
    end
    g.attack_indicators={}
    g.attack_preview=nil
end
function P.show(g,p,spaces,plan,viewer)
    local BOARD=Boards.match(g).area
    local id_viewer=viewer or p.player_id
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
                if other~=id_viewer then Net.exclude_object_for_player(other,id) end
            end
        end
    end)
    if not ok then
        P.clear(g)
        print("[MonopolyEXE] Attack preview failed: "..tostring(err))
    end
    if ok then g.attack_preview={p=p,spaces=spaces,plan=plan,viewer=viewer} end
    return ok
end
function P.restore(g,record)
    if not record then return end
    local p,spaces,plan=record.p,record.spaces,record.plan
    P.show(g,p,spaces,plan,record.viewer) -- still focus the camera if an indicator fails
    local origin=spaces[plan.focus or p.position]
    local minx,maxx,miny,maxy=origin.x,origin.x,origin.y,origin.y
    for _,space in ipairs(plan.path) do
        local point=spaces[space]
        minx,maxx,miny,maxy=math.min(minx,point.x),math.max(maxx,point.x),
            math.min(miny,point.y),math.max(maxy,point.y)
    end
    Net.track_with_player_camera(record.viewer or p.player_id)
    Net.move_player_camera(record.viewer or p.player_id,(minx+maxx)/2,(miny+maxy)/2,origin.z,0)
end
function P.focus(g,p,spaces,plan,viewer)
    P.restore(g,{p=p,spaces=spaces,plan=plan,viewer=viewer})
end
return P

