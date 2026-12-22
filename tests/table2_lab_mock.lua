-- Run from the repository root with lua tests/table2_lab_mock.lua.
-- Simulates the ONB API, not the client's rendering or network timing.
local objects,named,tiles={},{},{}
local file=assert(io.open("areas/table2.tmx","r"))
local xml=file:read("*a");file:close()
for tag in xml:gmatch("<object%s+([^>]+)>") do
    local a={}
    for k,v in tag:gmatch('([%w_]+)="([^"]*)"') do a[k]=v end
    local obj={x=tonumber(a.x)/32,y=tonumber(a.y)/32,z=0,data={gid=tonumber(a.gid)}}
    objects[tonumber(a.id)]=obj
    if a.name then named[a.name]=obj end
end
local function key(x,y,z) return string.format("%d:%d:%d",x,y,z) end
do
    local y=0
    for line in xml:match('<data encoding="csv">%s*(.-)%s*</data>'):gmatch("[^\r\n]+") do
        local x=0
        for n in line:gmatch("%d+") do tiles[key(x,y,0)]={gid=tonumber(n)};x=x+1 end
        y=y+1
    end
end
local handlers,bots,draws,sprites={},{},{},{}
local function clone(t) local o={} for k,v in pairs(t) do o[k]=v end return o end
local function size(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
local function emit(event,data) for _,fn in ipairs(handlers[event] or {}) do fn(data) end end
local present,area,locked=true,"default",false
local counter,invalid=0,0
local sounds={}
local indicators={}
local camera
local function player(id)
    if id~="tester" or not present then invalid=invalid+1;error("invalid player: "..tostring(id)) end
    return true
end
Net={}
function Net:on(name,fn) handlers[name]=handlers[name] or {};table.insert(handlers[name],fn) end
function Net.is_player(id) return id=="tester" and present end
function Net.get_player_area(id) player(id);return area end
function Net.get_player_position(id) player(id);return {x=1,y=2,z=0} end
function Net.get_player_direction(id) player(id);return "Down Right" end
function Net.get_player_name(id) player(id);return "Tester" end
function Net.lock_player_input(id) player(id);locked=true end
function Net.unlock_player_input(id) player(id);locked=false end
function Net.transfer_player(id,to,...) player(id);area=to;emit("player_area_transfer",{player_id=id}) end
function Net.get_object_by_name(a,n) assert(a=="table2");return named[n] end
function Net.get_object_by_id(a,n) assert(a=="table2");return objects[n] end
function Net.get_tile(a,x,y,z) assert(a=="table2");return clone(assert(tiles[key(x,y,z)],key(x,y,z))) end
function Net.set_tile(a,x,y,z,gid) assert(a=="table2");tiles[key(x,y,z)]={gid=gid} end
function Net.set_object_data(a,i,data) assert(a=="table2");objects[i].data=clone(data) end
function Net.get_tileset(a,path) assert(a=="table2");return {first_gid=60} end
function Net.create_object(a,data) assert(a=="table2");counter=counter+1;indicators[counter]=clone(data);return counter end
function Net.remove_object(a,i) assert(a=="table2" and indicators[i]);indicators[i]=nil end
function Net.list_players(a) assert(a=="table2");return {"tester"} end
function Net.move_player_camera(id,x,y,z) player(id);camera={x=x,y=y,z=z} end
function Net.create_bot(data) assert(data.area_id=="table2");counter=counter+1;bots[counter]=clone(data);return counter end
function Net.is_bot(i) return bots[i]~=nil end
function Net.remove_bot(i) assert(bots[i]);bots[i]=nil end
function Net.get_bot_position(i) return clone(assert(bots[i])) end
function Net.move_bot(i,x,y,z) local p=assert(bots[i]);p.x,p.y,p.z=x,y,z end
function Net.set_bot_direction(i,d) assert(bots[i]);bots[i].direction=d end
function Net.animate_bot(i,state,loop) assert(bots[i]);assert(state=="DEFAULT" and loop==true) end
function Net.play_sound_for_player(id,path) player(id);sounds[path]=(sounds[path] or 0)+1 end
function Net.player_alloc_sprite(id,k,data) player(id);sprites[k]=true end
function Net.player_draw_sprite(id,sp,data) player(id);assert(sprites[sp]);draws[data.id]=clone(data) end
function Net.player_erase_sprite(id,i) player(id);draws[i]=nil end
function Net.player_dealloc_sprite(id,sp) player(id);sprites[sp]=nil end
setmetatable(Net,{__index=function(_,k) return function(id,...) return player(id) end end})
local Menu=require("scripts/monopoly/menu")
local original,origclose=Menu.open,Menu.close
local current
function Menu.close(id,disc) current=nil;return origclose(id,disc) end
function Menu.open(id,spec) local ok=original(id,spec);if ok then current=spec end;return ok end
local Visuals=require("scripts/monopoly/visuals")
local origbegin=Visuals.begin
local g
function Visuals.begin(match) g=match;origbegin(match) end
local Chips=require("scripts/monopoly/chips")
local Enums=require("scripts/libs/enums")
local function tick(n) for i=1,n or 1 do emit("tick",{delta_time=.25}) end end
local function input(name) emit("virtual_input",{player_id="tester",events={{state=Enums.InputState.PRESSED,name=name}}}) end
local function open()
    if not current then input(Enums.InputEvent.CONFIRM);tick(2) end
    assert(current,"menu did not open")
end
local function select(id)
    open();local s=current
    local enabled,index,start={}
    for _,row in ipairs(s.rows) do
        if row.enabled~=false then
            enabled[#enabled+1]=row.id
            if row.id==id then index=#enabled end
            if s.initial_id~=nil and row.id==s.initial_id then start=#enabled end
        end
    end
    assert(index,"row missing "..tostring(id).." in "..s.title)
    tick(2)
    for _=1,(index-(start or 1))%#enabled do input(Enums.InputEvent.UI_DOWN) end
    input(Enums.InputEvent.CONFIRM);tick(2)
end
local function await_menu(title)
    for _=1,160 do
        if current then assert(current.title==title,"expected "..title.." got "..current.title);return end
        tick()
    end
    error("timed out waiting for "..title)
end
local function dismiss()
    while current and (current.title=="BATTLE CHIP" or current.title=="PROPERTY" or current.title=="DEVELOP CURRENT" or current.title=="MYSTERY DATA" or current.title=="MYSTERY REWARD" or current.title=="CHIP REWARD" or current.title=="CATCHER") do
        select("continue")
    end
end
local function ready()
    assert(not current or current.title=="TABLE 2 TEST",current and current.title or "hidden")
    open()
    assert(current.title=="TABLE 2 TEST")
end
local function action(id) ready();select(id) end
local function position(n) action("position");select(n) end
local function piece(n) action("piece");select(n) end
local function force(n) action("forced");select(n) end
local function force_warp(from,dest) action("force_warp");select(from);select(dest);await_menu("WARP PANEL");select("continue") end
local function force_conveyor(n,delta) action("force_conveyor");select(n);select(delta);await_menu("CONVEYOR");select("continue") end
local function assert_no_invalid() assert(invalid==0,invalid.." calls to fake player handles") end
math.randomseed(41)
require("scripts/monopoly/table2_test").install({initial_players=6})
emit("player_join",{player_id="tester"});tick(5)
assert(locked and area=="table2" and size(bots)==6)
local p,q=g.players[1],g.players[2]
-- Direct Synchro landing, then 5-way collision; full synchro used once.
action("trigger");select(8)
assert(p.full_synchro and size(bots)==7)
piece(2);action("synchro")
assert(q.full_synchro and size(bots)==8)
piece(1);action("collision_setup")
force(1);await_menu("COLLISION ATTACK")
local effect,piece_pos=bots[p.synchro_bot],bots[p.bot_id]
assert(math.abs(effect.x-piece_pos.x-.03)<.001 and math.abs(effect.y-piece_pos.y-.03)<.001)
select("Sword")
await_menu("BATTLE CHIP");assert(not p.full_synchro and not q.full_synchro and size(bots)==6)
for i=2,6 do assert(g.players[i].money==2100) end
dismiss();await_menu("BUY PROPERTY");assert(current.initial_id==1);select(0)
assert(p.position==2 and p.money==2500 and #p.chips==0)
-- A backwards conveyor directly to Start pays absolutely nothing.
force_conveyor(4,-3);tick(14)
assert(p.position==1 and p.money==2500 and #p.chips==0)
-- Backwards across Start followed by a proper clockwise roll awards the lap.
force_conveyor(4,-4);await_menu("BUY PROPERTY");select(0)
assert(p.position==30 and p.money==2500)
force(1);tick(18)
assert(p.position==1 and p.money==2850 and #p.chips==1)
-- Full inventory: real chip profiles and confirmation/selection, even
-- when the real controller is controlling a simulated player.
p.chips={"FullCust","AntiDmg"}
position(30);force(1);await_menu("NEW CHIP");select("yes")
await_menu("REPLACE CHIP");select(1)
assert(p.money==3200 and #p.chips==2 and p.chips[1]~="FullCust")
piece(2);q.chips={"FullCust","AntiDmg"}
position(30);force(1);await_menu("NEW CHIP");select("no")
assert(q.money==2450 and q.chips[1]=="FullCust" and q.chips[2]=="AntiDmg")
-- Warp directly to Jack-In never awards another wage/chip.
force_warp(28,1)
assert(q.position==1 and q.money==2450 and #q.chips==2)
-- Test the destination's existing rent, then AirShot forced crossing/rent.
piece(1);action("owners")
local owner=g.owners[29]
assert(owner==g.players[6])
local before=p.money
force_warp(6,29);await_menu("PROPERTY");dismiss()
assert(p.position==29 and p.money==before-500)
-- AirShot from 29 pushes P2 from 30 past Jack-In to P1's property, without
-- wages, collision offers, or other landing-event triggers for P2.
q.position=30;q.chips={"Barrier"};q.money=2500
p.chips={"AirShot2"};p.lab_turn_open=false
for i=3,6 do g.players[i].position=12 end
position(29);action("use_chip");select("AirShot2");select(1)
await_menu("BATTLE CHIP");assert(q.position==2 and q.money==2300 and #q.chips==1)
dismiss()
-- Development gives feedback, and works for a complete ownership set.
position(4);action("develop");await_menu("DEVELOP CURRENT");dismiss()
position(2);action("develop")
assert(g.levels[2]==1 and size(bots)==7)
-- Phase 3: actual profiled chip menus, QuickGauge, sequential FullCust,
-- DashAttack with lap reward, Catcher, and shop decisions on dummy seats.
action("reset")
p,q=g.players[1],g.players[2]
action("chip");assert(current.title=="GIVE CHIP")
assert(current.profile({id="Catcher"}).width==64)
select("QuickGauge")
p.chips={"QuickGauge"}
action("use_chip");select("QuickGauge")
assert(p.roll_chip=="quickgauge")
position(7);force(1);await_menu("BUY PROPERTY");select(0)
assert(p.position==10 and not p.roll_chip)
p.chips={"FullCust"}
action("use_chip");select("FullCust")
assert(p.roll_chip=="double")
position(10);action("forced");select(2)
await_menu("FORCE SECOND DIE");select(3)
local saw_spin,saw_settle=false,false
for _=1,100 do
    local d=g.dice_view
    if d and d.die==3 then
        if d.settled then assert(d.details=="2 PLUS 3");saw_settle=true
        else assert(d.details=="FULLCUST SECOND DIE");saw_spin=true end
    end
    if current then break end
    tick()
end
assert(saw_spin and saw_settle,"second die reveal timing")
await_menu("BUY PROPERTY");select(0)
assert(p.position==15 and not p.roll_chip)
-- Dash replaces dice and earns its normal Jack-In award.
p.chips={"DashAttack"};p.lab_turn_open=false
q.position=30;g.players[3].position=1
for i=4,6 do g.players[i].position=12 end
position(29);local oldmoney=p.money;local qmoney=q.money
action("use_chip");select("DashAttack")
assert(size(indicators)==2 and camera,"dash aim should show two panels")
select(1);assert(size(indicators)==0,"aim cleanup")
await_menu("BATTLE CHIP");dismiss()
assert(p.position==1 and p.money==oldmoney+350 and q.money==qmoney-100 and #p.chips==1)
-- Catcher targets the chosen nearest seat holding a chip; consuming it
-- makes room when the user's inventory already contains two chips.
p.chips={"Catcher","WideSword"};p.lab_turn_open=false
q.chips={"M-Cannon"};q.position=2;g.players[3].position=2
position(1);action("use_chip");select("Catcher");await_menu("CATCHER TARGET");assert(size(indicators)==1);select(2);assert(size(indicators)==0);dismiss()
assert(p.chips[1]=="WideSword" and p.chips[2]=="M-Cannon" and #q.chips==0)
-- Mystery Data plays the reward cue, and the event preview distinguishes
-- it from direct movement. Force an ordinary cash reward for this check.
local Mystery=require("scripts/monopoly/mystery");local origchoose=Mystery.choose
Mystery.choose=function() return {kind="money",amount=100} end
local num=sounds["/server/assets/sfx/item_get.ogg"] or 0
action("trigger");select(5);await_menu("MYSTERY DATA");select("continue");await_menu("MYSTERY REWARD")
assert(sounds["/server/assets/sfx/item_get.ogg"]==num+1);dismiss()
Mystery.choose=origchoose
-- Purchases use the actual shop stock and price, and can replace a chip.
p.chips={};p.money=2500
action("trigger");select(24);await_menu("ASTRO LAND")
select("QuickGauge");await_menu("BUY CHIP");select(1)
assert(p.chips[1]=="QuickGauge" and p.money==2400)
piece(2);q.chips={"Roll","WideSword"};q.money=2500
action("trigger");select(16);await_menu("HIGSBY'S")
select("Cannon");await_menu("REPLACE CHIP");select(1);await_menu("BUY CHIP");select(1)
assert(q.chips[1]=="Cannon" and q.chips[2]=="WideSword" and q.money>=2350 and q.money<2500)
action("spectator");action("spectator")
action("players");assert(size(bots)==2 and tiles[key(11,14,0)].gid==207)
for _,count in ipairs({3,4,5,6}) do action("players");assert(size(bots)==count) end
action("exit");assert(area=="default" and not locked and size(bots)==0 and size(draws)==0 and size(sprites)==0)
emit("player_join",{player_id="tester"});tick(5);assert(size(bots)==6)
-- Disconnect while an inventory reward is awaiting a decision.
p=g.players[1];p.chips={"FullCust","AntiDmg"}
position(30);force(1);await_menu("NEW CHIP")
present=false;emit("player_disconnect",{player_id="tester"})
assert(size(bots)==0 and tiles[key(11,14,0)].gid==207)
assert_no_invalid()
print("PASS: six-seat lab, real menu input, collision, Synchro, signed conveyor, lap reward, profiled replacement, warp, push/rent, development, spectator, reset, disconnect, Phase 3 chips, two-dice rolls, real shop purchases/replacement")
