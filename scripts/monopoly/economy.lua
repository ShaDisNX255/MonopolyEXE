-- Pure match rules; no server API dependencies.
local C = require("scripts/monopoly/config")
local Rounds = require("scripts/monopoly/rounds")
local E = {}
local Boards=require("scripts/monopoly/boards")
local function properties(g) return Boards.match(g).properties end

function E.begin(g)
    g.owners, g.round, g.completed_turns = {}, 1, 0
    g.levels = {}
    for _, p in ipairs(g.players) do
        p.board=Boards.match(g)
        p.money, p.bankrupt = p.board.starting_money, false
        p.roll_modifier=nil
    end
end
function E.pass_start(p)
    local reward=Boards.player(p).start_reward
    p.money=p.money+reward
    return reward
end
function E.has_set(g,p,group)
    if not Boards.match(g).groups[group] then return false end
    for _, space in ipairs(Boards.match(g).groups[group] or {}) do
        if g.owners[space] ~= p then return false end
    end
    return true
end
function E.buy(g,p,space)
    local info = properties(g)[space]
    if not info or g.owners[space] or p.bankrupt or p.money < info.price then return false end
    p.money = p.money - info.price
    g.owners[space] = p
    return true, E.has_set(g,p,info.group)
end
function E.rent(g,space)
    local info, owner = properties(g)[space], g.owners[space]
    if not info or not owner then return 0 end
    local level = g.levels[space] or 0
    return info.rent * (C.development.rent_multiplier[level] or
        (E.has_set(g,owner,info.group) and 2 or 1))
end
function E.upgrade_cost(space,g)
    return math.ceil(properties(g)[space].price * C.development.cost_fraction / 50) * 50
end
function E.develop_reason(g,p,space)
    local info=properties(g)[space]
    if not info then return "NOT A PROPERTY" end
    if p.bankrupt then return "PLAYER IS BANKRUPT" end
    if g.owners[space]~=p then return "YOU DO NOT OWN IT" end
    if not E.has_set(g,p,info.group) then return "NEED FULL COLOR SET" end
    if (g.levels[space] or 0)>=2 then return "MAXIMUM LEVEL" end
    local cost=E.upgrade_cost(space,g)
    if p.money<cost then return "NEED "..cost.."Z TO DEVELOP" end
end
function E.can_develop(g,p,space)
    return E.develop_reason(g,p,space)==nil
end
function E.develop(g,p,space)
    if not E.can_develop(g,p,space) then return false end
    p.money=p.money-E.upgrade_cost(space,g)
    g.levels[space]=(g.levels[space] or 0)+1
    return true
end
-- Positive money is paid by proposer; negative money by recipient.
-- Each side offers at most one property. At least one property changes hands.
function E.valid_trade(g,a,b,t)
    if a==b or a.bankrupt or b.bankrupt then return false end
    local found_a,found_b=false,false
    for _,p in ipairs(g.players) do
        if p==a then found_a=true elseif p==b then found_b=true end
    end
    if not found_a or not found_b then return false end
    local give,want,money=t.give,t.want,t.money
    if type(money)~="number" or money~=money or math.abs(money)==math.huge or money%50~=0 then return false end
    if not give and not want then return false end
    if give and (not properties(g)[give] or g.owners[give]~=a) then return false end
    if want and (not properties(g)[want] or g.owners[want]~=b) then return false end
    if give and not want and money>=0 then return false end
    if want and not give and money<=0 then return false end
    return a.money>=math.max(0,money) and b.money>=math.max(0,-money)
end
function E.trade(g,a,b,t)
    if not E.valid_trade(g,a,b,t) then return false end
    a.money=a.money-t.money
    b.money=b.money+t.money
    if t.give then g.owners[t.give]=b end
    if t.want then g.owners[t.want]=a end
    return true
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
        if owner == p then
            worth = worth + properties(g)[space].price +
                (g.levels[space] or 0)*E.upgrade_cost(space,g)
        end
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
        if Rounds.reached(g) then return true end
        g.round = g.round + 1
    end
    return false
end
return E
