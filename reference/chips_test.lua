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
eq(B.has_room(b),true); eq(B.slot_limit(b),1)
h=B.hit(a,b,C.chips.AirShot2);eq(h.lost,0);eq(h.push,0)
B.begin_turn(b);eq(b.invis_remaining,1);eq(B.slot_limit(b),1)
B.begin_turn(b);eq(b.shield,nil);eq(B.slot_limit(b),2)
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

-- Every grass roll maps to exactly one of all 14 chips with configured odds.
local counts={}
for roll=1,100 do
    local chip=B.choose("grass",function(lo,hi)
        assert(lo==1 and hi==100); return roll
    end)
    counts[chip]=(counts[chip] or 0)+1
end
local tier_counts={[0]=0,[1]=0,[2]=0}
for _,entry in ipairs(C.shop_stock) do
    assert(counts[entry.chip]>0)
    tier_counts[entry.tier]=tier_counts[entry.tier]+counts[entry.chip]
end
assert(tier_counts[0]==70 and tier_counts[1]==24 and tier_counts[2]==6)
assert(counts.AreaSteal==1 and counts.AntiDmg==2)
local grass=player(1,C.grass_space)
assert(B.store(grass,"Invis") and B.defend(grass,"Invis"))
assert(B.has_room(grass) and B.slot_limit(grass)==1)
assert(B.store(grass,B.choose("grass",function() return 100 end)))
assert(B.has(grass,"AreaSteal") and grass.shield=="invis" and grass.chip_used)
assert(not B.has_room(grass) and not B.store(grass,"Cannon"))
assert(not B.store(grass,"Sword",2))
assert(B.store(grass,"Sword",1) and B.has(grass,"Sword") and grass.shield=="invis")
B.begin_turn(grass)
assert(B.slot_limit(grass)==1 and not B.has_room(grass))
B.begin_turn(grass)
assert(B.slot_limit(grass)==2 and B.has_room(grass))
assert(B.store(grass,"Cannon"))
-- Activating Invis from a full hand retains the other chip.
local full=player(1,6)
assert(B.store(full,"Invis") and B.store(full,"Thunder"))
assert(B.defend(full,"Invis") and B.has(full,"Thunder") and not B.has_room(full))
assert(not B.store(full,"Cannon") and not B.store(full,"Cannon",2))
B.clear_shield(full) -- NorthWind
assert(B.has_room(full) and B.store(full,"Cannon"))
-- Replacing the active shield with Barrier also releases the reservation.
local defense=player(1,6)
assert(B.store(defense,"Invis") and B.store(defense,"Barrier"))
assert(B.defend(defense,"Invis"))
B.begin_turn(defense)
assert(B.defend(defense,"Barrier"))
assert(B.slot_limit(defense)==2 and B.has_room(defense))
-- Both Mystery Data pools may now fill the other slot.
for _,color in ipairs({"green","blue"}) do
    local q=player(1,4)
    assert(B.store(q,"Invis") and B.defend(q,"Invis"))
    local chip=B.choose(color,function() return 1 end)
    assert(B.store(q,chip) and q.shield=="invis")
    assert(not B.has_room(q) and not B.store(q,chip))
end
print("Grass chip probability and inventory tests passed")
