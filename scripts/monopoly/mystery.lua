-- Mystery Data rules, independent of the server API.
local C=require("scripts/monopoly/config")
local M={}
local Boards=require("scripts/monopoly/boards")
local rng=math.random
function M.color(g,space)
    local id=Boards.match(g).mystery_spaces[space]
    if not id then return nil end
    return g.blue_id==id and "blue" or "green"
end
function M.next_blue(previous,random,board)
    local ids={}
    for _,id in pairs((board or Boards.classic).mystery_spaces) do
        if id~=previous then ids[#ids+1]=id end
    end
    table.sort(ids)
    return ids[(random or rng)(1,#ids)]
end
function M.choose(color,random)
    local pool=assert(C.mystery_rewards[color])
    local total=0
    for _,entry in ipairs(pool) do total=total+entry.weight end
    local n=(random or rng)(1,total)
    for _,entry in ipairs(pool) do
        n=n-entry.weight
        if n<=0 then return entry end
    end
end
function M.apply(p,reward)
    local kind=reward.kind
    if kind=="money" then
        p.money=p.money+reward.amount
        return "Got "..reward.amount.." Zenny!",false
    elseif kind=="corrupted" then
        local paid=math.min(p.money,reward.amount)
        p.money=p.money-paid
        p.bankrupt=paid<reward.amount
        return "Corrupted data! Lost "..paid.." Zenny!"..
            (p.bankrupt and " Unable to pay the full penalty!" or ""),false
    elseif kind=="hpmemory" then
        p.roll_modifier="hpmemory"
        return "Got HPMemory! Add 2 to your next roll!",false
    elseif kind=="bugfrag" then
        p.roll_modifier="bugfrag"
        return "Got a BugFrag! Your next roll is limited to 1-3!",false
    elseif kind=="fullenergy" then
        return "Got FullEnergy! Roll again this turn!",true
    end
    error("Unknown Mystery Data reward: "..tostring(kind))
end
function M.roll(p,random)
    local modifier=p.roll_modifier
    local die=(random or rng)(1,modifier=="bugfrag" and 3 or 6)
    p.roll_modifier=nil
    return die+(modifier=="hpmemory" and 2 or 0),modifier,die
end
return M
