-- Phase 2 pure rules. Can be driven by the lab now and a real match later.
local Boards=require("scripts/monopoly/boards")
local Economy=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local Config=require("scripts/monopoly/config")
local R={}
local sources={dice=true,dash=true}
function R.jack_in(g,p,from,to,dir,source,random)
    local board=Boards.match(g)
    if not sources[source] or dir~=1 or from~=board.space_count or to~=1 or p.bankrupt or p.disqualified then return end
    local reward={money=Economy.pass_start(p)}
    -- Table 1 retains the familiar cash-only start reward.
    if board==Boards.expanded then
        reward.chip=Chips.choose("green",random)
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
        if Config.chips[chip].damage and Chips.can_use(p,chip) then list[#list+1]=chip end
    end
    return list
end
function R.attack(g,p,chip,dir,collision)
    local info=Config.chips[chip]
    if not info or not info.damage or not Chips.can_use(p,chip) then return end
    local targets=collision and R.collision_targets(g,p) or Chips.plan(g,p,chip,dir).targets
    if collision and #targets==0 then return end
    if not Chips.consume(p,chip) then return end
    local doubled=p.full_synchro==true
    -- Snapshot damage once per chip, not once per opponent.
    p.full_synchro=false
    local attack={}
    for k,v in pairs(info) do attack[k]=v end
    attack.damage=attack.damage*(doubled and 2 or 1)
    local result={doubled=doubled,damage=attack.damage,hits={}}
    for _,q in ipairs(targets) do
        local hit=Chips.hit(p,q,attack,dir)
        -- A fully blocked hit does not break synchro; any actual damage does.
        -- A non-blocked zero-cash hit still counts, even if Zenny is exhausted.
        if (hit.damage or 0)>0 then q.full_synchro=false end
        hit.target=q
        result.hits[#result.hits+1]=hit
    end
    return result
end
return R
