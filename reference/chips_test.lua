-- Run from repository root: lua reference/chips_test.lua
local C=require("scripts/monopoly/config")
local B=require("scripts/monopoly/chips")
local function player(seat,pos)
    local p={seat=seat,position=pos,money=1500}
    B.begin(p); return p
end
local a,b,c,d=player(1,2),player(2,4),player(3,5),player(4,7)
local g={players={a,b,c,d}}
local function eq(x,y) assert(x==y,tostring(x).." ~= "..tostring(y)) end
local function plan(chip,dir) return B.plan(g,a,chip,dir or 1) end
local p=plan("Cannon")
eq(#p.targets,1);eq(p.targets[1],b);eq(p.path[#p.path],4)
c.position=4
p=plan("Cannon");eq(#p.targets,2);eq(p.targets[2],c)
c.position=5
p=plan("Spreader");eq(#p.targets,2);eq(p.path[#p.path],6)
p=plan("Cannon",-1);eq(#p.targets,0);eq(p.path[#p.path],1)
b.position=2
p=plan("Cannon");eq(#p.targets,1);eq(p.path[1],2)
p=plan("Spreader");eq(#p.targets,2)
a.position=20;b.position=3;c.position=1;d.position=19
eq(plan("MiniBomb").targets[1],b)
eq(plan("Sword").targets[1],c)
eq(plan("Sword",-1).targets[1],d)
eq(plan("Cannon").targets[1],c)
a.position=1;b.position=3;c.position=19;d.position=6
eq(#plan("Spreader",1).targets,2)
eq(#plan("Spreader",-1).targets,1)
eq(plan("Spreader",-1).targets[1],c)
a.chips={"Cannon"};eq(B.consume(a,"Cannon"),true)
a.chips={"Sword"};eq(B.can_use(a,"Sword"),false)
B.begin_turn(a);eq(B.can_use(a,"Sword"),true)
b.chips={"Barrier"};assert(B.defend(b,"Barrier"))
local h=B.hit(a,b,C.chips.AirShot2)
eq(h.lost,50);eq(h.push,0);eq(b.shield,nil)
h=B.hit(a,b,C.chips.AirShot2);eq(h.lost,100);eq(h.push,2)
B.begin_turn(b);b.chips={"Invis"};assert(B.defend(b,"Invis"))
eq(B.can_receive(b),false)
h=B.hit(a,b,C.chips.AirShot2);eq(h.lost,0);eq(h.push,0)
B.begin_turn(b);eq(b.invis_remaining,1);eq(B.can_receive(b),false)
B.begin_turn(b);eq(b.shield,nil);eq(B.can_receive(b),true)
b.chips={"AntiDmg"};assert(B.defend(b,"AntiDmg"))
h=B.hit(a,b,C.chips.Sword);eq(h.lost,0);eq(h.counter,100);eq(b.shield,nil)
eq(a.money,1400)
B.hit(a,b,C.chips.Thunder);eq(b.roll_modifier,"bugfrag")
b.money=50;h=B.hit(a,b,C.chips.AirShot2)
eq(b.money,0);eq(b.bankrupt,true);eq(h.push,0)
for color,pool in pairs(C.chip_rewards) do
    local total=0
    for _,entry in ipairs(pool) do
        assert(C.chips[entry.chip]); total=total+entry.weight
        eq(B.choose(color,function() return total end),entry.chip)
    end
    eq(total,100)
end
-- Check both AirShot directions, including wrap and defensive effects.
local attacker,victim=player(1,4),player(2,2)
for _,dir in ipairs({1,-1}) do
    for _,name in ipairs({"AirShot1","AirShot2"}) do
        local info=C.chips[name]
        local result=B.hit(attacker,victim,info,dir)
        eq(result.push,info.push*dir)
        eq(result.lost,info.damage)
        victim.shield="barrier"
        result=B.hit(attacker,victim,info,dir)
        eq(result.push,0)
        victim.money=1500
        victim.shield="invis"
        eq(B.hit(attacker,victim,info,dir).push,0)
        B.clear_shield(victim)
    end
end
eq(B.wrap(1-1),20)
eq(B.wrap(2-2),20)
eq(B.wrap(20+1),1)
eq(B.wrap(19+2),1)
print("Battle chip rule tests passed")

local p2=player(1,1)
assert(B.store(p2,"FullCust") and B.store(p2,"AreaSteal"))
assert(#B.inventory(p2)==2 and B.can_use(p2,"AreaSteal"))
assert(not B.store(p2,"Cannon"))
assert(B.store(p2,"Cannon",1) and B.has(p2,"AreaSteal"))
assert(B.consume(p2,"AreaSteal") and B.has(p2,"Cannon") and not B.can_use(p2,"Cannon"))
assert(B.store(p2,"Cannon") and #B.inventory(p2)==2)
B.begin_turn(p2)
assert(B.consume(p2,"Cannon") and #B.inventory(p2)==1)
assert(not B.can_use(p2,"Cannon"))
B.begin_turn(p2)
assert(B.consume(p2,"Cannon") and #B.inventory(p2)==0)
print("Two-slot chip inventory tests passed")
