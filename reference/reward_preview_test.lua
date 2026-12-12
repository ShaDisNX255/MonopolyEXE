-- lua reference/reward_preview_test.lua
-- Exercise the real inventory and timed-dialog logic with a mock menu.
local C=require("scripts/monopoly/config")
local B=require("scripts/monopoly/chips")
local active={}
package.loaded["scripts/monopoly/menu"]={
    open=function(id,spec) active[id]=spec; return true end,
    close=function(id) active[id]=nil end,
}
Net={is_player=function() return true end}
local D=require("scripts/monopoly/timed_dialog")
local I=require("scripts/monopoly/inventory")
local p={player_id="p",seat=1}
local g={players={p},active=p,phase="chip_reward"}
local completed=0
local function begin(invis)
    D.clear(g)
    B.begin(p)
    if invis then
        assert(B.store(p,"Invis") and B.defend(p,"Invis"))
        assert(B.store(p,"Cannon"))
    else
        assert(B.store(p,"Cannon") and B.store(p,"Barrier"))
    end
    completed=0
    g.phase="chip_reward"
end
local function offer()
    return I.reward_offer(g,p,"Sword",function()
        return g.phase=="chip_reward"
    end,function(slot)
        completed=completed+1
        if type(slot)=="number" then assert(B.store(p,"Sword",slot)) end
        g.phase="landed"
    end)
end
local function preserved()
    assert(B.has(p,"Cannon") and B.has(p,"Barrier") and not B.has(p,"Sword"))
end
begin(false)
offer()
local first=active.p
assert(first.title=="NEW CHIP" and first.initial_id=="no")
assert(first.rows[2].text=="Sword")
for _,row in ipairs(first.rows) do
    local profile=first.profile(row)
    assert(profile.title=="Sword" and profile.price==nil)
    assert(profile.texture=="/server/assets/chips/previews/Sword.png")
    assert(profile.lines[1]=="200Z DAMAGE")
end
assert(D.remaining(g)==20)
D.tick(g,19)
assert(D.remaining(g)==1)
first.on_confirm("yes")
assert(completed==0 and D.remaining(g)==20)
preserved()
local second=active.p
assert(second.title=="REPLACE CHIP" and second.rows[1].text=="NEW Sword")
assert(second.profile({id=1}).title=="Cannon")
assert(second.profile({id=2}).title=="Barrier")
first.on_confirm("yes") -- stale callback cannot reopen or grant a reward
assert(active.p==second)
second.on_confirm(2)
assert(completed==1 and B.has(p,"Sword") and B.has(p,"Cannon") and not B.has(p,"Barrier"))
second.on_confirm(1)
assert(completed==1 and B.has(p,"Cannon"))

for _,choice in ipairs({"no","cancel","timeout","replace_cancel","replace_timeout"}) do
    begin(false)
    offer()
    if choice=="no" then active.p.on_confirm("no")
    elseif choice=="cancel" then active.p.on_cancel()
    elseif choice=="timeout" then D.tick(g,20)
    else
        active.p.on_confirm("yes")
        if choice=="replace_cancel" then active.p.on_cancel()
        else D.tick(g,20) end
    end
    assert(completed==1 and active.p==nil)
    preserved()
end

begin(true)
offer()
active.p.on_confirm("yes")
local spec=active.p
assert(spec.rows[3].id=="invis_active" and spec.rows[3].enabled==false)
assert(spec.rows[4].id==1 and spec.rows[5].id=="back")
spec.on_confirm(1)
assert(completed==1 and B.has(p,"Sword") and not B.has(p,"Cannon"))
assert(p.shield=="invis" and B.slot_limit(p)==1)

begin(false)
offer()
g.phase="landed"
active.p.on_confirm("yes")
assert(completed==0 and active.p==nil)
preserved()
print("Reward preview, fresh deadlines, decline, cancellation, stale decisions and Invis replacement passed")
