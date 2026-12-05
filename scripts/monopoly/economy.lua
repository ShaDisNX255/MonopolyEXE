-- Pure match rules; no server API dependencies.
local C = require("scripts/monopoly/config")
local E = {}
local groups = {}
for space, info in pairs(C.properties) do
    assert(info.price > 0 and info.price % 50 == 0 and info.rent > 0 and info.rent % 50 == 0)
    groups[info.group] = groups[info.group] or {}
    table.insert(groups[info.group], space)
end
for _, members in pairs(groups) do assert(#members == 2) end

function E.begin(g)
    g.owners, g.round, g.completed_turns = {}, 1, 0
    for _, p in ipairs(g.players) do p.money, p.bankrupt = C.starting_money, false end
end
function E.pass_start(p)
    p.money = p.money + C.start_reward
    return C.start_reward
end
function E.has_set(g,p,group)
    for _, space in ipairs(groups[group]) do
        if g.owners[space] ~= p then return false end
    end
    return true
end
function E.buy(g,p,space)
    local info = C.properties[space]
    if not info or g.owners[space] or p.bankrupt or p.money < info.price then return false end
    p.money = p.money - info.price
    g.owners[space] = p
    return true, E.has_set(g,p,info.group)
end
function E.rent(g,space)
    local info, owner = C.properties[space], g.owners[space]
    if not info or not owner then return 0 end
    return info.rent * (E.has_set(g,owner,info.group) and 2 or 1)
end
function E.pay_rent(g,p,space)
    local owner = g.owners[space]
    if not owner or owner == p or p.bankrupt then return nil end
    local due = E.rent(g,space)
    local paid = math.min(due,p.money)
    p.money = p.money - paid
    owner.money = owner.money + paid
    p.bankrupt = paid < due -- Zero cash after exact payment is not bankruptcy.
    return {owner=owner,due=due,paid=paid,bankrupt=p.bankrupt}
end
function E.net_worth(g,p)
    local worth = p.money
    for space, owner in pairs(g.owners) do
        if owner == p then worth = worth + C.properties[space].price end
    end
    return worth
end
function E.standings(g)
    local ranked = {}
    for _, p in ipairs(g.players) do ranked[#ranked+1] = {player=p,worth=E.net_worth(g,p)} end
    table.sort(ranked,function(a,b)
        if a.player.bankrupt ~= b.player.bankrupt then return not a.player.bankrupt end
        if a.worth ~= b.worth then return a.worth > b.worth end
        return a.player.seat < b.player.seat
    end)
    local rank = 1
    for i, entry in ipairs(ranked) do
        local prev = ranked[i-1]
        if prev and (entry.worth ~= prev.worth or entry.player.bankrupt ~= prev.player.bankrupt) then rank=i end
        entry.rank=rank
    end
    return ranked
end
function E.complete_turn(g)
    g.completed_turns = g.completed_turns + 1
    if g.completed_turns % #g.players == 0 then
        if g.round >= g.round_limit then return true end
        g.round = g.round + 1
    end
    return false
end
return E
