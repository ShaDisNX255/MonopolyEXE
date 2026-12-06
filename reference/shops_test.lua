local C=require("scripts/monopoly/config")
local E=require("scripts/monopoly/economy")
local S=require("scripts/monopoly/shops")
local p,q,r={seat=1},{seat=2},{seat=3}
local g={players={p,q,r}}
E.begin(g)
assert(#S.stock(g,p)==6)
p.money=2000; q.money=1500; r.money=1000
assert(#S.stock(g,p)==6 and #S.stock(g,q)==11 and #S.stock(g,r)==14)
assert(not S.buy(g,p,C.shop_stock[14]))
assert(S.buy(g,r,C.shop_stock[14]) and r.money==700 and r.chip=="AreaSteal")
assert(not S.buy(g,r,C.shop_stock[14]))
r.shield="invis"
assert(not S.buy(g,r,C.shop_stock[1]))
r.shield=nil
r.chip_used=true
assert(S.buy(g,r,C.shop_stock[1]) and r.chip_used and r.money==600)
r.money=50
assert(not S.buy(g,r,C.shop_stock[2]))
q.money=2000
assert(#S.stock(g,q)==6)
g.players={p,r}
assert(#S.stock(g,r)==14)
print("Shop rank, inventory and purchase tests passed")
