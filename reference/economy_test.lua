-- Run manually from repository root: lua reference/economy_test.lua
local E = require("scripts/monopoly/economy")
local function eq(actual, expected) assert(actual == expected, tostring(actual).." ~= "..tostring(expected)) end
local a,b={seat=1},{seat=2}
local g={players={a,b},round_limit=10}
E.begin(g)
eq(a.money,1500); eq(b.money,1500)
eq(E.buy(g,a,2),true); eq(a.money,1300); eq(E.rent(g,2),50)
eq(E.buy(g,b,2),false); eq(b.money,1500)
eq(E.pay_rent(g,a,2),nil)
eq(E.buy(g,a,3),true); eq(E.rent(g,2),100); eq(E.rent(g,3),100)
eq(E.net_worth(g,a),1500)
local paid=E.pay_rent(g,b,2)
eq(paid.paid,100); eq(a.money,1200); eq(b.money,1400)
eq(E.pass_start(b),250); eq(b.money,1650)
b.money=100
paid=E.pay_rent(g,b,2); eq(b.money,0); eq(paid.bankrupt,false)
paid=E.pay_rent(g,b,2); eq(paid.bankrupt,true); eq(paid.paid,0)
eq(E.standings(g)[2].player,b)
E.begin(g); b.money=50; eq(E.buy(g,b,20),false); eq(g.owners[20],nil)
eq(E.buy(g,a,20),true); paid=E.pay_rent(g,b,20)
eq(paid.paid,50); eq(b.money,0); eq(a.money,850); eq(b.bankrupt,true)
E.begin(g); eq(E.standings(g)[2].rank,1)
for i=1,19 do eq(E.complete_turn(g),false); eq(g.round,math.floor(i/2)+1) end
eq(E.complete_turn(g),true); eq(g.round,10)
for _,limit in ipairs({10,15,25}) do
    for n=1,4 do
        local players={}
        for i=1,n do players[i]={seat=i} end
        local game={players=players,round_limit=limit}
        E.begin(game)
        for i=1,n*limit-1 do eq(E.complete_turn(game),false) end
        eq(E.complete_turn(game),true)
        eq(game.round,limit)
    end
end
print("Economy tests passed")

for n=2,4 do
    local players={}
    for i=1,n do players[i]={seat=i} end
    local game={players=players,round_limit=0}
    E.begin(game)
    for i=1,n*1000 do eq(E.complete_turn(game),false) end
    eq(game.round,1001)
end
print("Unlimited economy round tests passed")
