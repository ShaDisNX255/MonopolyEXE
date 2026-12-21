local P={}
local small={{-.18,-.18},{.18,-.18},{-.18,.18},{.18,.18}}
local large={{-.26,-.18},{0,-.18},{.26,-.18},{-.26,.18},{0,.18},{.26,.18}}
function P.point(g,spaces,p,index)
    local point=assert(spaces[index])
    local shared=false
    for _,other in ipairs(g.players) do
        if other~=p and other.position==index then shared=true;break end
    end
    local offsets=#g.players>4 and large or small
    -- Seats remain stable even if eliminated: match starting size is retained.
    if (g.seat_count or #g.players)>4 then offsets=large end
    local d=shared and assert(offsets[p.seat]) or {0,0}
    return {x=point.x+d[1],y=point.y+d[2],z=point.z}
end
return P
