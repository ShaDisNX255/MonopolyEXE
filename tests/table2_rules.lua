-- Run from the repository root with lua tests/table2_rules.lua.
local B=require("scripts/monopoly/boards")
local E=require("scripts/monopoly/economy")
local C=require("scripts/monopoly/chips")
local R=require("scripts/monopoly/table2_rules")
local function rng_min(lo) return lo end
local function rng_max(_,hi) return hi end
local function match(board)
    local g={board=board,players={}}
    for i=1,board.max_players do
        local p={seat=i,position=1}
        C.begin(p)
        g.players[i]=p
    end
    E.begin(g)
    return g,g.players[1],g.players[2]
end
local g,p,q=match(B.expanded)
assert(p.money==2500)
-- Reward exactly one eligible crossing, even after moving back past Start.
for _,source in ipairs({"conveyor","warp","airshot","debug"}) do
    assert(not R.jack_in(g,p,30,1,1,source,rng_min))
    assert(not R.jack_in(g,p,1,30,-1,source,rng_min))
end
assert(not R.jack_in(g,p,1,30,-1,"dice",rng_min))
assert(not R.jack_in(g,p,29,1,1,"dice",rng_min))
assert(not R.jack_in(g,p,1,1,1,"dice",rng_min))
local earned=R.jack_in(g,p,30,1,1,"dice",rng_min)
assert(earned.money==350 and earned.chip=="Cannon" and earned.stored and p.money==2850)
earned=R.jack_in(g,p,30,1,1,"dash",rng_min)
assert(earned.stored and #C.inventory(p)==2 and p.money==3200)
earned=R.jack_in(g,p,30,1,1,"dice",rng_min)
assert(not earned.stored and #C.inventory(p)==2 and p.money==3550)
local classic,old=match(B.classic)
assert(R.jack_in(classic,old,20,1,1,"dice",rng_min).money==250 and #C.inventory(old)==0)
assert(R.conveyor(g,4,rng_min)==1 and R.conveyor(g,23,rng_max)==-5)
g.conveyor_colors={[4]="purple"}
assert(R.conveyor(g,4,rng_min)==1 and R.conveyor(g,4,rng_max)==-5)
assert(R.warp(g,6,rng_min)==2 and R.warp(g,28,rng_max)==30)
E.buy(g,q,2)
assert(R.warp(g,6,rng_min)==2 and g.owners[2]==q)
-- Side boundaries on the rectangular board: Cannon stops at next corner,
-- Spreader gets the whole side, Sword/MiniBomb wrap over Start.
g,p,q=match(B.expanded)
p.position=2
local plan=C.plan(g,p,"Cannon",1)
assert(plan.path[1]==3 and plan.path[#plan.path]==9 and #plan.path==7)
p.position=9
plan=C.plan(g,p,"Spreader",-1)
assert(plan.path[1]==1 and plan.path[#plan.path]==8)
p.position=30
assert(C.plan(g,p,"MiniBomb",1).path[1]==3)
assert(C.plan(g,p,"Sword",1).path[1]==1)
-- One chip hits every colocated opponent even with normal range 3 ahead.
g,p,q=match(B.expanded)
C.store(p,"MiniBomb")
p.full_synchro=true
for i=2,6 do g.players[i].full_synchro=true end
assert(#R.collision_targets(g,p)==5 and #R.collision_chips(g,p,"dice")==1)
assert(#R.collision_chips(g,p,"airshot")==0)
local hit=R.attack(g,p,"MiniBomb",1,true)
assert(hit.doubled and hit.damage==300 and #hit.hits==5 and not p.full_synchro and #C.inventory(p)==0)
for i=2,6 do assert(g.players[i].money==2200 and not g.players[i].full_synchro) end
assert(not R.attack(g,p,"MiniBomb",1,true))
-- Shield resolution and damage modifier: a full barrier block and Invis
-- retain the buff, partial damage removes it, and using a chip consumes it.
g,p,q=match(B.expanded)
C.store(p,"AirShot1");p.full_synchro=true;q.full_synchro=true;q.shield="barrier"
hit=R.attack(g,p,"AirShot1",1,true)
assert(hit.hits[1].lost==50 and hit.hits[1].push==0 and not q.full_synchro)
g,p,q=match(B.expanded)
C.store(p,"AirShot1");q.full_synchro=true;q.shield="barrier"
hit=R.attack(g,p,"AirShot1",1,true);assert(hit.hits[1].lost==0 and q.full_synchro)
g,p,q=match(B.expanded)
C.store(p,"Sword");p.full_synchro=true;q.full_synchro=true;q.shield="invis"
hit=R.attack(g,p,"Sword",1,true);assert(hit.hits[1].lost==0 and q.full_synchro and not p.full_synchro)
g,p,q=match(B.expanded)
C.store(p,"Sword");p.full_synchro=true
for i=2,6 do g.players[i].position=15 end
hit=R.attack(g,p,"Sword",1,false);assert(#hit.hits==0 and not p.full_synchro)
g,p,q=match(B.expanded)
C.store(p,"AirShot2")
hit=R.attack(g,p,"AirShot2",-1,true)
assert(hit.hits[1].push==-2 and #hit.hits==5)
-- Development feedback does not change the original purchase/rent rules.
g,p,q=match(B.expanded)
assert(E.develop_reason(g,p,4)=="NOT A PROPERTY")
assert(E.develop_reason(g,p,2)=="YOU DO NOT OWN IT")
assert(E.buy(g,p,2));assert(E.develop_reason(g,p,2)=="NEED FULL COLOR SET")
assert(E.buy(g,p,3) and E.can_develop(g,p,2));assert(E.develop(g,p,2));assert(E.develop(g,p,2))
assert(E.develop_reason(g,p,2)=="MAXIMUM LEVEL")
print("PASS: Table 2 rules")
