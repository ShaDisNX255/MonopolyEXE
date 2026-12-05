-- Provisional playtest balance; all currency amounts are multiples of 50Z.
local C = {min_players=1, max_players=4, starting_money=1500, start_reward=250,
    round_options={10,15,25}, use_custom_menus=true}
-- Properties use space numbers until final names are chosen.
C.properties = {
    [2]={group=1,price=200,rent=50}, [3]={group=1,price=200,rent=50},
    [5]={group=2,price=300,rent=100}, [7]={group=2,price=300,rent=100},
    [9]={group=3,price=400,rent=100}, [10]={group=3,price=400,rent=100},
    [13]={group=4,price=500,rent=150}, [14]={group=4,price=500,rent=150},
    [17]={group=5,price=600,rent=200}, [18]={group=5,price=600,rent=200},
    [19]={group=6,price=700,rent=250}, [20]={group=6,price=700,rent=250},
}
-- Each upgrade costs half the purchase price, at either level.
-- Developed rent is retained even if a trade breaks the original set.
C.development = {cost_fraction=0.5, rent_multiplier={3,4}}
return C
