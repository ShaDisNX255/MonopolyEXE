local C=require("scripts/monopoly/config")
local E=require("scripts/monopoly/economy")
local S=require("scripts/monopoly/shops")
local Chips=require("scripts/monopoly/chips")
local p,q,r={seat=1},{seat=2},{seat=3}
local g={players={p,q,r}}
E.begin(g)
assert(#S.stock(g,p)==6)
p.money=2000; q.money=1500; r.money=1000
assert(#S.stock(g,p)==6 and #S.stock(g,q)==11 and #S.stock(g,r)==14)
assert(not S.buy(g,p,C.shop_stock[14]))
assert(S.buy(g,r,C.shop_stock[14]) and r.money==700 and Chips.has(r,"AreaSteal"))
assert(S.buy(g,r,C.shop_stock[14]) and r.money==400)
assert(not S.buy(g,r,C.shop_stock[14],nil,1))
r.chip_used=true
assert(S.buy(g,r,C.shop_stock[1],nil,1) and r.chip_used and r.money==300)
r.money=50
assert(not S.buy(g,r,C.shop_stock[2]))
q.money=2000
assert(#S.stock(g,q)==6)
g.players={p,r}
assert(#S.stock(g,r)==14)
print("Shop rank, inventory and purchase tests passed")

-- Deterministic Higsby's rolls: fail, one special, two distinct specials.
local function rng(values)
    local i=0
    return function(lo,hi)
        i=i+1
        local v=assert(values[i],"Unexpected RNG call")
        assert(v>=lo and v<=hi,"RNG value outside bounds")
        return v
    end
end
local function lookup(rows,chip)
    local found
    for _,entry in ipairs(rows) do
        if entry.chip==chip then
            assert(not found,"Duplicate chip")
            found=entry
        end
    end
    return found
end
assert(not C.shop_spaces[6] and C.shop_spaces[11]=="HIGSBY'S" and C.shop_spaces[16]=="ASTER LAND")
g.players={p,q,r}
E.begin(g)
local no_rng=function() error("Aster Land must not roll special stock") end
assert(#S.visit_stock(g,p,16,no_rng)==6)
assert(#S.visit_stock(g,p,11,rng({2}))==6)
assert(#S.visit_stock(g,p,11,rng({3}))==6)
local one=S.visit_stock(g,p,11,rng({1,1,8}))
assert(#one==7 and lookup(one,"AreaSteal").price==300)
local two=S.visit_stock(g,p,11,rng({1,2,1,7}))
assert(#two==8 and lookup(two,"NorthWind").price==100 and lookup(two,"AreaSteal").price==300)
assert(not S.buy(g,p,C.shop_stock[14]))
assert(S.buy(g,p,lookup(one,"AreaSteal"),one) and p.money==1200 and Chips.has(p,"AreaSteal"))
-- Set an unambiguous leader/middle/last again.
p.money,p.chips=2000,{}
q.money,q.chips=1500,{}
r.money,r.chips=1000,{}
r.shield=nil
local middle=S.visit_stock(g,q,11,rng({1,2,1,7}))
assert(#middle==12 and lookup(middle,"NorthWind").price==50 and lookup(middle,"AreaSteal").price==250)
local last=S.visit_stock(g,r,11,rng({1,2,1,7}))
assert(#last==14 and lookup(last,"NorthWind").price==50 and lookup(last,"AreaSteal").price==250)
assert(C.shop_stock[7].price==100 and C.shop_stock[14].price==300)
assert(lookup(S.visit_stock(g,r,16,no_rng),"AreaSteal").price==300)
assert(lookup(S.visit_stock(g,r,11,rng({2})),"AreaSteal").price==300)
assert(not S.buy(g,r,lookup(last,"AreaSteal"))) -- discounted copy needs its visit
assert(S.buy(g,r,lookup(last,"AreaSteal"),last) and r.money==750)
assert(S.buy(g,r,lookup(last,"AreaSteal"),last) and r.money==500)
assert(not S.buy(g,r,lookup(last,"AreaSteal"),last,1))
print("Higsby's chance, ties, discounts, uniqueness and snapshot tests passed")

-- Same turn Invis was activated, with an empty inventory and both stores.
for _,space in ipairs({11,16}) do
    p.money=1500; p.position=space
    Chips.begin(p)
    assert(Chips.store(p,"Invis"))
    assert(Chips.defend(p,"Invis"))
    assert(#Chips.inventory(p)==0 and p.chip_used and Chips.has_room(p))
    local stock=S.visit_stock(g,p,space,function() return 2 end)
    assert(S.buy(g,p,stock[1],stock))
    assert(p.money==1400 and Chips.has(p,"Cannon") and p.shield=="invis")
    assert(p.invis_remaining==C.invis_turns and not Chips.can_use(p,"Cannon"))
    assert(not Chips.has_room(p))
    assert(not S.buy(g,p,C.shop_stock[2],stock) and p.money==1400)
    assert(not S.buy(g,p,C.shop_stock[2],stock,2) and p.money==1400)
    assert(S.buy(g,p,C.shop_stock[2],stock,1) and p.money==1300)
    assert(Chips.has(p,"AirShot1") and not Chips.has(p,"Cannon") and p.shield=="invis")
end
print("Invis shop purchases passed")
