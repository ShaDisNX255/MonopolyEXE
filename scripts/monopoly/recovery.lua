-- Pure helpers. Session ids are transient; secret identifiers are private.
-- The order retains original seat indices even after a participant forfeits.
local R={}
function R.next_index(g)
    local n=#g.order
    for step=1,n do
        local i=(g.turn+step-1)%n+1
        if not g.order[i].disqualified then
            return i,g.turn>0 and i<=g.turn
        end
    end
end
function R.find(g,secret)
    if type(secret)~="string" or secret=="" then return end
    for _,p in ipairs(g.players) do
        if p.offline and not p.disqualified and not p.forfeit_pending
            and not p.rejoining and p.secret==secret then return p end
    end
end
function R.claim(g,secret,id,transfer_grace)
    local p=R.find(g,secret)
    if not p then return end
    p.player_id=id
    p.rejoining=true
    p.arrived=false
    if not p.transfer_grace_used then
        p.reconnect_left=math.max(p.reconnect_left,transfer_grace or 15)
        p.transfer_grace_used=true
    end
    return p
end
function R.waiting(g)
    for _,p in ipairs(g.players) do
        if p.offline and not p.forfeit_pending then return true end
    end
    return false
end
function R.tick(g,dt)
    for _,p in ipairs(g.players) do
        if p.offline and not p.forfeit_pending then
            p.reconnect_left=math.max(0,p.reconnect_left-dt)
            if p.reconnect_left<=0 then p.forfeit_pending=true end
        end
    end
end
return R
