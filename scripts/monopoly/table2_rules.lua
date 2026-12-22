-- Shared chip/movement rules and optional Table 2 panel/lap mechanics.
local Boards=require("scripts/monopoly/boards")
local Economy=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local R={}
local sources={dice=true,dash=true}
function R.jack_in(g,p,from,to,dir,source,random)
    local board=Boards.match(g)
    if not sources[source] or dir~=1 or from~=board.space_count or to~=1 or p.bankrupt or p.disqualified then return end
    local reward={money=Economy.pass_start(p)}
    -- Table 1 retains the familiar cash-only start reward.
    if board.lap_chip then
        reward.chip=Chips.choose("jack_in",random,board)
        reward.stored=Chips.store(p,reward.chip)
    end
    return reward
end
function R.conveyor(g,space,random)
    local event=assert(Boards.match(g).conveyors[space],"Not a conveyor")
    local color=(g.conveyor_colors or {})[space] or event.initial
    local rng=random or math.random
    local dir=color=="green" and 1 or color=="red" and -1 or (rng(1,2)==1 and 1 or -1)
    return dir*rng(1,5),color
end
function R.warp(g,space,random)
    local board=Boards.match(g)
    assert(board.warps[space],"Not a warp")
    -- Only properties are normal random destinations. The lab can force
    -- Jack-In too in order to verify that warping there pays nothing.
    local candidates={}
    for n in pairs(board.properties) do if n~=space then candidates[#candidates+1]=n end end
    table.sort(candidates)
    return candidates[(random or math.random)(1,#candidates)]
end
function R.collision_targets(g,p)
    local targets={}
    for _,q in ipairs(g.players) do
        if q~=p and not q.bankrupt and not q.disqualified and q.position==p.position then
            targets[#targets+1]=q
        end
    end
    return targets
end
function R.collision_chips(g,p,source)
    local list={}
    if source=="airshot" or #R.collision_targets(g,p)==0 then return list end
    for _,chip in ipairs(Chips.inventory(p)) do
        if Chips.info(p,chip).damage and Chips.can_use(p,chip) then list[#list+1]=chip end
    end
    return list
end
function R.attack(g,p,chip,dir,collision)
    local info=Chips.info(p,chip)
    if not info or not info.damage or not Chips.can_use(p,chip) then return end
    local plan=not collision and Chips.plan(g,p,chip,dir) or nil
    local targets=collision and R.collision_targets(g,p) or plan.targets
    if collision and #targets==0 then return end
    if not Chips.consume(p,chip) then return end
    local doubled=Boards.match(g).special_panels and p.full_synchro==true or false
    -- Snapshot damage once per chip, not once per opponent.
    p.full_synchro=false
    local result={doubled=doubled,damage=info.damage*(doubled and 2 or 1),hits={},gain=0}
    if info.movement and plan then result.steps=#plan.path end
    for _,q in ipairs(targets) do
        local attack={}
        for k,v in pairs(info) do attack[k]=v end
        local inventory=Chips.inventory(q)
        local held=#inventory
        attack.damage=result.damage*(info.break_chips and held or 1)
        local hit
        if info.break_chips and held==0 then hit={lost=0,push=0,counter=0,empty=true}
        else
            hit=Chips.hit(p,q,attack,dir)
            -- Follows existing hit defenses. Barrier reduces money damage,
            -- but only an evaded/countered attack prevents chip destruction.
            if info.break_chips and hit.block~="INVIS" and hit.block~="ANTIDMG" then
                hit.destroyed={}
                for _,held_chip in ipairs(inventory) do hit.destroyed[#hit.destroyed+1]=held_chip end
                q.chips={}
            end
            if (hit.damage or 0)>0 then q.full_synchro=false end
            if info.drain and hit.lost>0 then result.gain=result.gain+hit.lost end
        end
        hit.target=q
        result.hits[#result.hits+1]=hit
    end
    -- Roll transfers the actual Zenny lost, never nominal or blocked damage.
    p.money=p.money+result.gain
    return result
end

-- Catcher is non-damaging. Among the closest opponents, let the user choose
-- one who actually holds a chip. Its own consumption opens a slot, even
-- with a full inventory or an Invis reservation. No defense/ability theft.
function R.catcher_targets(g,p)
    local list={}
    for _,q in ipairs(Chips.plan(g,p,"Catcher",1).targets) do
        if #Chips.inventory(q)>0 then list[#list+1]=q end
    end
    return list
end
function R.catch_chip(g,p,target,random)
    if not Chips.can_use(p,"Catcher") then return end
    local eligible=false
    for _,q in ipairs(R.catcher_targets(g,p)) do if q==target then eligible=true;break end end
    if not eligible or not Chips.consume(p,"Catcher") then return end
    local inventory=Chips.inventory(target)
    local chip=table.remove(inventory,(random or math.random)(1,#inventory))
    assert(Chips.store(p,chip),"Catcher should free one slot")
    return chip
end

function R.activate_roll_chip(p,chip)
    local info=Chips.info(p,chip)
    if not info or (info.utility~="quickgauge" and info.utility~="double") or p.roll_chip then return false end
    if not Chips.consume(p,chip) then return false end
    p.roll_chip=info.utility
    return true
end
-- Choose individual dice exactly once. Existing data modifiers are
-- applied once per roll; Double can roll twice while BugFrag caps each die.
-- Forced values bypass Mystery modifiers but retain chip modifications.
function R.roll(p,random,forced_first,forced_second)
    local rng=random or math.random
    local mod=not forced_first and p.roll_modifier or nil
    local chip=p.roll_chip
    local max=mod=="bugfrag" and 3 or 6
    local a=forced_first or rng(1,max)
    local b=chip=="double" and (forced_second or rng(1,max)) or nil
    local bonus=(mod=="hpmemory" and 2 or 0)+(chip=="quickgauge" and 2 or 0)
    p.roll_modifier,p.roll_chip=nil,nil
    return {first=a,second=b,bonus=bonus,total=a+(b or 0)+bonus,modifier=mod,chip=chip}
end
return R
