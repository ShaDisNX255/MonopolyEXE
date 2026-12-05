-- Provisional playtest balance; all currency amounts are multiples of 50Z.
local C = {min_players=1, max_players=4, starting_money=1500, start_reward=250,
    round_options={10,15,25}, use_custom_menus=true}
-- Board-space IDs are stable; names are the player-facing area labels.
C.properties = {
    [2]={name="ACDC 1",group=1,price=200,rent=50}, [3]={name="ACDC 2",group=1,price=200,rent=50},
    [5]={name="SCILAB 1",group=2,price=300,rent=100}, [7]={name="SCILAB 2",group=2,price=300,rent=100},
    [9]={name="YOKA 1",group=3,price=400,rent=100}, [10]={name="YOKA 2",group=3,price=400,rent=100},
    [13]={name="BEACH 1",group=4,price=500,rent=150}, [14]={name="BEACH 2",group=4,price=500,rent=150},
    [17]={name="UNDRNT 1",group=5,price=600,rent=200}, [18]={name="UNDRNT 2",group=5,price=600,rent=200},
    [19]={name="SECRET 1",group=6,price=700,rent=250}, [20]={name="SECRET 2",group=6,price=700,rent=250},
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
-- Mystery Data spaces map to the board's existing animated object IDs.
C.mystery_spaces = {[4]=34,[8]=35,[12]=36,[15]=37}
-- Relative weights. No chip or encounter rewards until their respective phases.
C.mystery_rewards = {
    green = {
        {kind="money",amount=50,weight=20},
        {kind="money",amount=100,weight=25},
        {kind="money",amount=150,weight=20},
        {kind="hpmemory",weight=10},
        {kind="fullenergy",weight=5},
        {kind="bugfrag",weight=10},
        {kind="corrupted",amount=50,weight=5},
        {kind="corrupted",amount=100,weight=5},
    },
    blue = {
        {kind="money",amount=200,weight=25},
        {kind="money",amount=250,weight=25},
        {kind="money",amount=300,weight=25},
        {kind="hpmemory",weight=15},
        {kind="fullenergy",weight=10},
    },
}
return C
