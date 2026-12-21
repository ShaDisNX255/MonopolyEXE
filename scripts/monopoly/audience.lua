-- Spectators are visual recipients only, never participants in game rules.
local A={}
-- Pending bankruptcy offers are not yet visual viewers (dice and pause
-- overlays could cover their menu), but still need match-end cleanup.
function A.all(g)
    local list={}
    for _,p in ipairs(g.players) do if not p.simulated then list[#list+1]=p end end
    for _,p in ipairs(g.spectators or {}) do
        if not p.spectator_offer then list[#list+1]=p end
    end
    return list
end
function A.everyone(g)
    local list={}
    for _,p in ipairs(g.players) do list[#list+1]=p end
    for _,p in ipairs(g.spectators or {}) do list[#list+1]=p end
    return list
end
function A.can_watch(g)
    return g and g.hud_ready and g.phase~="results" and g.phase~="ending"
        and #g.players>=2
end
function A.can_join(g,id,secret)
    if not A.can_watch(g) or type(secret)~="string" or secret=="" or A.find(g,id) then return false end
    for _,p in ipairs(g.players) do
        if p.player_id==id or p.secret==secret then return false end
    end
    return true
end
function A.find(g,id)
    for _,p in ipairs(g.spectators or {}) do
        if p.player_id==id then return p end
    end
end
function A.add(g,p)
    assert(p.disqualified or p.spectator_guest,"Only read-only viewers can spectate")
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
