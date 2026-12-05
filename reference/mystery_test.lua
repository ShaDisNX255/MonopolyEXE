-- Run from repository root: lua reference/mystery_test.lua
local C=require("scripts/monopoly/config")
local M=require("scripts/monopoly/mystery")
local E=require("scripts/monopoly/economy")
local p={seat=1}
local g={players={p},round_limit=10}
E.begin(g)
g.blue_id=34
assert(M.color(g,4)=="blue" and M.color(g,8)=="green" and not M.color(g,2))
for i=1,3 do assert(M.next_blue(34,function(lo,hi) assert(lo==1 and hi==3);return i end)~=34) end
for color,pool in pairs(C.mystery_rewards) do
    local total=0
    for _,r in ipairs(pool) do
        assert(r.weight>0 and (not r.amount or r.amount%50==0))
        if color=="blue" then assert(r.kind~="bugfrag" and r.kind~="corrupted") end
        local first=total+1
        total=total+r.weight
        assert(M.choose(color,function() return first end)==r)
        assert(M.choose(color,function() return total end)==r)
    end
    assert(total==100)
end
M.apply(p,{kind="money",amount=250}); assert(p.money==1750)
M.apply(p,{kind="hpmemory"})
local n,modifier,die=M.roll(p,function(lo,hi) assert(hi==6);return 6 end)
assert(n==8 and die==6 and modifier=="hpmemory" and not p.roll_modifier)
M.apply(p,{kind="bugfrag"}); M.apply(p,{kind="hpmemory"})
assert(p.roll_modifier=="hpmemory")
M.apply(p,{kind="bugfrag"})
assert(M.roll(p,function(lo,hi) assert(hi==3);return 3 end)==3)
assert(not p.roll_modifier)
M.apply(p,{kind="hpmemory"})
local _,extra=M.apply(p,{kind="fullenergy"})
assert(extra and p.roll_modifier=="hpmemory")
assert(g.blue_id==34 and g.completed_turns==0 and g.round==1)
p.money=50
M.apply(p,{kind="corrupted",amount=50});assert(p.money==0 and not p.bankrupt)
M.apply(p,{kind="corrupted",amount=100});assert(p.money==0 and p.bankrupt)
E.begin(g);assert(not p.roll_modifier and not p.bankrupt)
print("Mystery Data rule tests passed")
