-- Provisional playtest balance; all currency amounts are multiples of 50Z.
local C = {min_players=2, max_players=4, starting_money=1500, start_reward=250,
    round_options={10,15,25,0}, use_custom_menus=true}
-- Round option 0 is unlimited; 15 remains the default.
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
-- Initial Phase 6 balance. All direct damage is in multiples of 50Z.
C.chips = {
    Cannon={damage=100,range="line"},
    MiniBomb={damage=150,range="bomb"},
    Sword={damage=200,range="sword"},
    AirShot1={damage=50,range="line",push=1},
    AirShot2={damage=100,range="line",push=2},
    Spreader={damage=100,range="row"},
    LongSword={damage=200,range="longsword"},
    Thunder={damage=50,range="line",slow=true},
    Barrier={shield="barrier"},
    AntiDmg={shield="antidmg"},
    Invis={shield="invis"},
    NorthWind={utility="wind"},
    FullCust={utility="reroll"},
    AreaSteal={utility="steal"},
}
C.barrier_reduction=50
C.antidmg_counter=100
C.invis_turns=2
-- Conditional weights within the chip reward of each color.
C.chip_rewards = {
    green={{chip="Cannon",weight=25},{chip="MiniBomb",weight=20},
        {chip="Sword",weight=15},{chip="AirShot1",weight=20},
        {chip="Barrier",weight=10},{chip="Thunder",weight=10}},
    blue={{chip="AirShot2",weight=20},{chip="Spreader",weight=20},
        {chip="LongSword",weight=15},{chip="Invis",weight=15},
        {chip="FullCust",weight=15},{chip="NorthWind",weight=10},
        {chip="AreaSteal",weight=4},{chip="AntiDmg",weight=1}},
}
-- Grass corner: guaranteed chip on a normal landing; 70% basic,
-- 24% mid-tier, 6% high-tier. Independent of position/net worth.
C.grass_space=6
C.chip_rewards.grass={
    {chip="Cannon",weight=16},{chip="AirShot1",weight=14},
    {chip="MiniBomb",weight=12},{chip="Sword",weight=10},
    {chip="Barrier",weight=10},{chip="Thunder",weight=8},
    {chip="NorthWind",weight=5},{chip="AirShot2",weight=5},
    {chip="Spreader",weight=5},{chip="LongSword",weight=5},
    {chip="FullCust",weight=4},{chip="Invis",weight=3},
    {chip="AntiDmg",weight=2},{chip="AreaSteal",weight=1},
}
-- Add a 20% green / 30% blue chip chance while retaining 100 total weight.
-- Preserve all Phase 5 item effects; rebalance cash probabilities only.
C.mystery_rewards.green[1].weight=15
C.mystery_rewards.green[2].weight=15
C.mystery_rewards.green[3].weight=15
C.mystery_rewards.green[#C.mystery_rewards.green+1]={kind="chip",weight=20}
C.mystery_rewards.blue[1].weight=15
C.mystery_rewards.blue[2].weight=15
C.mystery_rewards.blue[3].weight=15
C.mystery_rewards.blue[#C.mystery_rewards.blue+1]={kind="chip",weight=30}
C.blocked_chip_cash={green=100,blue=250}
-- Optional local engine test overrides. Leave empty for normal games.
-- Example: [1]="Cannon", [2]="Barrier"; positions [1]=2,[2]=5.
C.test_start_chips={}
C.test_start_positions={}
-- Character selection shares one server-tick countdown across participants.
C.selection_seconds=60
C.reconnect_seconds=60
C.spectate_offer_seconds=30
C.shop_seconds=30
-- Normal landing only; space 6 is the free chip corner.
C.shop_spaces={[11]="HIGSBY'S",[16]="ASTER LAND"}
-- One roll per Higsby's visit, then 1 or 2 distinct higher-tier chips.
C.higsby_space=11
C.higsby_special_chance=3 -- 1 in 3
C.higsby_special_max=2
C.higsby_trailing_discount=50
C.shop_stock={
    {chip="Cannon",price=100,tier=0,lines={"100Z DAMAGE","NEAREST TARGET","STRAIGHT LINE"}},
    {chip="AirShot1",price=100,tier=0,lines={"50Z DAMAGE","PUSH 1 SPACE","STRAIGHT LINE"}},
    {chip="Barrier",price=100,tier=0,lines={"ABSORB 50Z","BLOCK PUSH","ONE HIT"}},
    {chip="Thunder",price=150,tier=0,lines={"50Z DAMAGE","NEXT ROLL 1 3","STRAIGHT LINE"}},
    {chip="MiniBomb",price=150,tier=0,lines={"150Z DAMAGE","HIT EXACTLY","3 SPACES AHEAD"}},
    {chip="Sword",price=150,tier=0,lines={"200Z DAMAGE","ADJACENT SPACE","EITHER WAY"}},
    {chip="NorthWind",price=100,tier=1,lines={"REMOVE ALL","FOE DEFENSES"}},
    {chip="AirShot2",price=150,tier=1,lines={"100Z DAMAGE","PUSH 2 SPACES","STRAIGHT LINE"}},
    {chip="Spreader",price=200,tier=1,lines={"100Z DAMAGE","WHOLE SIDE","OF BOARD"}},
    {chip="LongSword",price=200,tier=1,lines={"200Z DAMAGE","NEXT 2 SPACES","EITHER WAY"}},
    {chip="FullCust",price=150,tier=1,lines={"REROLL AFTER","ROLLING DICE"}},
    {chip="Invis",price=200,tier=2,lines={"AVOID ATTACKS","2 TURN CYCLES","USES 1 SLOT"}},
    {chip="AntiDmg",price=200,tier=2,lines={"BLOCK ATTACK","COUNTER 100Z","ONE HIT"}},
    {chip="AreaSteal",price=300,tier=2,lines={"TAKE PROPERTY","INSTEAD OF","PAYING RENT"}},
}
-- All match deadlines use server tick delta, not wall clock.
C.turn_seconds=60
C.purchase_seconds=15
C.trade_seconds=20
C.confirm_seconds=15
-- Free chip rewards with full inventory: separate read/replace budgets.
C.reward_offer_seconds=20
C.reward_replace_seconds=20
C.notice_seconds=8
-- Cosmetic only: neither animation duration affects the actual dice RNG.
-- ROLL_ANIMATION has 18 frames at 0.06s each.
C.dice_spin_seconds=1.08
C.dice_hold_seconds=0.9
-- Fixed-length roll sound matches the automatic dice animation.
C.dice_roll_sfx="/server/assets/sfx/Dice_roll_short.ogg"
C.dice_stop_sfx="/server/assets/sfx/Dice_hit.ogg"
return C
