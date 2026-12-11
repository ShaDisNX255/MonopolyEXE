-- Spectators are visual recipients only, never participants in game rules.
local A={}
function A.all(g)
    local list={}
    for _,p in ipairs(g.players) do list[#list+1]=p end
    for _,p in ipairs(g.spectators or {}) do list[#list+1]=p end
    return list
end
function A.find(g,id)
    for _,p in ipairs(g.spectators or {}) do
        if p.player_id==id then return p end
    end
end
function A.add(g,p)
    assert(p.disqualified,"Only eliminated players can spectate")
    for _,q in ipairs(g.players) do assert(q~=p,"Remove active seat first") end
    assert(not A.find(g,p.player_id),"Duplicate spectator")
    g.spectators=g.spectators or {}
    g.spectators[#g.spectators+1]=p
    p.spectator_arm=.8
end
function A.remove(g,p)
    for i,q in ipairs(g.spectators or {}) do
        if q==p then table.remove(g.spectators,i); return true end
    end
    return false
end
return A
