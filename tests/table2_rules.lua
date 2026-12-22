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

-- Shared expanded definitions; board geometry and lap rewards remain distinct.
local Config=require("scripts/monopoly/config")
local Shops=require("scripts/monopoly/shops")
local function reset_positions(g,p,position,far)
    p.position=position
    for i=2,#g.players do g.players[i].position=far end
end
classic,old=match(B.classic)
assert(C.info(old,"Catcher") and C.can_store(old,"QuickGauge"))
assert(C.info(old,"FullCust").utility=="double")
assert(not B.classic.special_panels and not B.classic.lap_chip and old.money==1500)
assert(C.store(old,"FullCust") and R.activate_roll_chip(old,"FullCust"))
assert(R.roll(old,nil,2,4).total==6)
C.begin_turn(old);C.store(old,"MiniBomb")
assert(#R.collision_targets(classic,old)==3)
local ordinary=R.attack(classic,old,"MiniBomb",1,true)
assert(not ordinary.doubled and #ordinary.hits==3 and classic.players[2].money==1350)
old.chips={};C.begin_turn(old)
old.position=20
assert(C.plan(classic,old,"WideSword",1).path[2]==1)
assert(C.plan(classic,old,"DashAttack",1).path[1]==1)
g,p,q=match(B.expanded)
assert(C.info(p,"FullCust").utility=="double")
assert(C.info(p,"HiCannon").damage==200 and C.info(p,"M-Cannon").damage==300)
reset_positions(g,p,1,15)
q.position=30;g.players[3].position=2
plan=C.plan(g,p,"WideSword",1)
assert(#plan.targets==2 and plan.path[1]==30 and plan.path[2]==2)
C.store(p,"WideSword")
hit=R.attack(g,p,"WideSword",1,false)
assert(q.money==2350 and g.players[3].money==2350 and #hit.hits==2)
g,p,q=match(B.expanded)
reset_positions(g,p,2,15)
q.position=3;g.players[3].position=9
plan=C.plan(g,p,"ShockWave",1)
assert(plan.path[#plan.path]==9 and #plan.targets==2)
C.store(p,"ShockWave")
hit=R.attack(g,p,"ShockWave",1,false)
assert(q.money==2400 and g.players[3].money==2400 and g.players[4].money==2500)
-- Circular closest distance; Roll ties, actual Zenny lost, and synchro.
g,p,q=match(B.expanded)
reset_positions(g,p,1,15)
q.position=30;g.players[3].position=2;q.money=50
p.full_synchro=true;C.store(p,"Roll")
hit=R.attack(g,p,"Roll",1,false)
assert(#hit.hits==2 and hit.gain==350 and p.money==2850 and q.bankrupt)
assert(g.players[3].money==2200 and not p.full_synchro)
-- Jealousy hits only tied nearest opponents, destroys held chips but not
-- active abilities, and scales damage by number destroyed.
g,p,q=match(B.expanded)
reset_positions(g,p,1,15)
q.position=30;g.players[3].position=2
q.chips={"Sword","Cannon"};g.players[3].chips={"FullCust"};g.players[4].chips={"Barrier"}
C.store(p,"Jealousy")
hit=R.attack(g,p,"Jealousy",1,false)
assert(#hit.hits==2 and q.money==2400 and #q.chips==0 and g.players[3].money==2450)
assert(#g.players[4].chips==1)
-- Nearest target with no chips must not cause Catcher to reach a farther foe.
g,p,q=match(B.expanded)
reset_positions(g,p,1,15);q.position=2;g.players[3].position=3
g.players[3].chips={"Roll"};C.store(p,"Catcher")
assert(#R.catcher_targets(g,p)==0 and not R.catch_chip(g,p,g.players[3]))
q.chips={"M-Cannon","Sword"};C.store(p,"QuickGauge")
assert(R.catch_chip(g,p,q,rng_min)=="M-Cannon")
assert(#p.chips==2 and p.chips[1]=="QuickGauge" and p.chips[2]=="M-Cannon" and #q.chips==1)
-- DashAttack hits all passed panels to the next corner, not the origin;
-- collision use is damage-only and must not permit a second movement.
g,p,q=match(B.expanded)
reset_positions(g,p,29,29)
q.position=30;g.players[3].position=1
C.store(p,"DashAttack")
hit=R.attack(g,p,"DashAttack",1,false)
assert(hit.steps==2 and #hit.hits==2 and q.money==2400 and g.players[4].money==2500)
C.begin_turn(p);C.store(p,"DashAttack")
hit=R.attack(g,p,"DashAttack",1,true)
assert(not hit.steps and #hit.hits==3)
-- Gauge modifiers are consumed exactly once; forced rolls still test
-- chip effects, and FullCust rolls two real dice.
g,p,q=match(B.expanded)
C.store(p,"QuickGauge");assert(R.activate_roll_chip(p,"QuickGauge"))
local dice=R.roll(p,nil,4)
assert(dice.first==4 and dice.total==6 and not dice.second and not p.roll_chip)
assert(R.roll(p,nil,4).total==4)
C.begin_turn(p);C.store(p,"FullCust");assert(R.activate_roll_chip(p,"FullCust"))
p.roll_modifier="bugfrag";dice=R.roll(p,rng_max)
assert(dice.first==3 and dice.second==3 and dice.total==6 and not p.roll_modifier)
C.begin_turn(p);C.store(p,"FullCust");assert(R.activate_roll_chip(p,"FullCust"))
p.roll_modifier="hpmemory";dice=R.roll(p,rng_max)
assert(dice.first==6 and dice.second==6 and dice.total==14)
-- Shop stock stays separate; snapshot prices do not mutate source config.
local function set(rows) local m={} for _,entry in ipairs(rows) do assert(not m[entry.chip]);m[entry.chip]=entry end return m end
g,p,q=match(B.expanded);p.position=16
local damage=set(Shops.visit_stock(g,p,16,rng_max))
local utility=set(Shops.visit_stock(g,p,24,rng_max))
assert(damage.Cannon and damage.WideSword and not damage.QuickGauge and not damage.Barrier)
assert(utility.QuickGauge and utility.Barrier and utility.Cannon and utility.MiniBomb)
local rare=set(Shops.visit_stock(g,p,16,rng_min));assert(rare.HiCannon)
p.money=500
damage=set(Shops.visit_stock(g,p,16,rng_max));utility=set(Shops.visit_stock(g,p,24,rng_max))
assert(damage["M-Cannon"] and damage.Roll and not damage.Jealousy)
assert(utility.Jealousy and utility.FullCust and utility.Catcher and not utility.Roll)
classic,old=match(B.classic)
local classic_damage=set(Shops.visit_stock(classic,old,11,rng_max))
local classic_utility=set(Shops.visit_stock(classic,old,16,rng_max))
assert(classic_damage.Cannon and classic_damage.WideSword and not classic_damage.Barrier)
assert(classic_utility.QuickGauge and classic_utility.Barrier and classic_utility.Cannon and classic_utility.MiniBomb)
assert(C.choose("blue",rng_min,B.classic)=="HiCannon")
-- All expanded drop/shop entries are valid and have an appropriate preview.
local defs=C.catalog(p)
for _,pool in pairs(Config.table2_chip_rewards) do
    for _,entry in ipairs(pool) do assert(defs[entry.chip] and entry.weight>0) end
end
local basic=set((function()
    local entries={}
    for _,r in ipairs(Config.table2_chip_rewards.jack_in) do entries[#entries+1]={chip=r.chip} end
    return entries
end)())
assert(basic.QuickGauge and not basic.Roll and not basic.Jealousy and not basic["M-Cannon"])
for _,entry in ipairs(Config.table2_shop_stock) do assert(defs[entry.chip] and entry.price%50==0) end
print("PASS: expanded chip mechanics, dice modifiers, shops, pools")
