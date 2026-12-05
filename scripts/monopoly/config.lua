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
-- Permanent group colors, independent of ownership. Darkened for contrast
-- against the light menu2 panel. Groups match Table1 floor GIDs 11,6,9,2,3,16.
C.group_tints = {
    {r=140,g=76,b=23,color_mode=2},  -- brown
    {r=0,g=116,b=105,color_mode=2},  -- teal
    {r=176,g=0,b=104,color_mode=2},  -- pink
    {r=184,g=76,b=0,color_mode=2},   -- orange
    {r=139,g=106,b=0,color_mode=2},  -- yellow/gold
    {r=104,g=55,b=189,color_mode=2}, -- purple
}
-- Each upgrade costs half the purchase price, at either level.
-- Developed rent is retained even if a trade breaks the original set.
C.development = {cost_fraction=0.5, rent_multiplier={3,4}}
return C
