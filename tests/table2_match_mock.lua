-- Run from repo root. Exercise both normal match controllers concurrently
-- with mocked Net APIs and real menus; test-mode flag must be disabled.
local objects,named,tiles={},{},{}
local file=assert(io.open("areas/table2.tmx","r"))
local xml=file:read("*a");file:close()
local function clone(t) local o={} for k,v in pairs(t) do o[k]=v end return o end
local function size(t) local n=0 for _ in pairs(t) do n=n+1 end return n end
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
local handlers,bots,players,indicators,classic_tiles,classic_objects={},{},{},{},{},{}
local nextid=0
local function counter() nextid=nextid+1;return nextid end
local function emit(event,data) for _,fn in ipairs(handlers[event] or {}) do fn(data) end end
local function player(id) return assert(players[id],"invalid player: "..tostring(id)) end
local function real_players(area)
    local ids={}
    for id,p in pairs(players) do if p.area==area then ids[#ids+1]=id end end
    return ids
end
Net={}
function Net:on(name,fn) handlers[name]=handlers[name] or {};table.insert(handlers[name],fn) end
function Net.is_player(id) return players[id]~=nil end
function Net.get_player_area(id) return player(id).area end
function Net.get_player_name(id) return player(id).name end
function Net.get_player_secret(id) return player(id).secret end
function Net.get_player_position(id) return {x=1,y=2,z=0} end
function Net.get_player_direction(id) return "Down Right" end
function Net.is_player_in_widget(id) player(id);return false end
function Net.is_player_busy(id) player(id);return false end
function Net.lock_player_input(id) player(id).locked=true end
function Net.unlock_player_input(id) player(id).locked=false end
function Net.transfer_player(id,to,...) player(id).area=to;emit("player_area_transfer",{player_id=id}) end
function Net.get_object_by_name(a,n)
    if a=="default" then return {x=n=="Bot Spawn" and 1 or 2,y=2,z=0} end
    if a=="Table1" then return {x=tonumber(n),y=0,z=0} end
    assert(a=="table2");return named[n]
end
function Net.get_object_by_id(a,n)
    if a=="Table1" then classic_objects[n]=classic_objects[n] or {x=n,y=1,z=0,data={gid=28}};return classic_objects[n] end
    assert(a=="table2");return objects[n]
end
function Net.get_tile(a,x,y,z)
    local k=key(x,y,z)
    if a=="Table1" then return clone(classic_tiles[k] or {gid=1}) end
    assert(a=="table2");return clone(assert(tiles[k],k))
end
function Net.set_tile(a,x,y,z,gid)
    local t=a=="Table1" and classic_tiles or tiles;t[key(x,y,z)]={gid=gid}
end
function Net.set_object_data(a,i,data) Net.get_object_by_id(a,i).data=clone(data) end
function Net.get_tileset(a,path) assert(a=="table2" or a=="Table1");return {first_gid=60} end
function Net.create_object(a,data) local i=counter();indicators[i]={area=a,data=data,excluded={}};return i end
function Net.remove_object(a,i) assert(indicators[i] and indicators[i].area==a);indicators[i]=nil end
function Net.exclude_object_for_player(id,i) assert(player(id).area==indicators[i].area,"cross-table exclusion");indicators[i].excluded[id]=true end
Net.list_players=real_players
function Net.create_bot(data) local i=counter();bots[i]=clone(data);return i end
function Net.list_bots(a) local t={} for id,b in pairs(bots) do if b.area_id==a then t[#t+1]=id end end return t end
function Net.is_bot(i) return bots[i]~=nil end
function Net.remove_bot(i) assert(bots[i]);bots[i]=nil end
function Net.get_bot_position(i) return clone(assert(bots[i])) end
function Net.move_bot(i,x,y,z) local p=assert(bots[i]);p.x,p.y,p.z=x,y,z end
function Net.set_bot_direction(i,d) assert(bots[i]);bots[i].direction=d end
function Net.animate_bot(i,state,loop) assert(bots[i]);assert(state=="DEFAULT" and loop==true) end
function Net.track_with_player_camera(id,bot)
    if bot then assert(bots[bot] and bots[bot].area_id==player(id).area,"cross-table camera tracking") end
    player(id).camera=bot
end
function Net.move_player_camera(id,x,y,z) player(id).camera={x=x,y=y,z=z} end
function Net.player_alloc_sprite(id,k,data) player(id).sprites[k]=true end
function Net.player_draw_sprite(id,sp,data) assert(player(id).sprites[sp],sp);player(id).draws[data.id]=clone(data) end
function Net.player_erase_sprite(id,i) player(id).draws[i]=nil end
function Net.player_dealloc_sprite(id,sp) player(id).sprites[sp]=nil end
setmetatable(Net,{__index=function(_,k) return function(id,...) player(id);return true end end})
local Menu=require("scripts/monopoly/menu")
local current={}
local original,origclose,origset,origresume=Menu.open,Menu.close,Menu.set_rows,Menu.resume
function Menu.close(id,disc) current[id]=nil;return origclose(id,disc) end
function Menu.open(id,spec)
    local ok=original(id,spec)
    if ok then current[id]=spec end
    return ok
end
function Menu.set_rows(id,rows)
    local ok=origset(id,rows)
    if ok and current[id] then current[id].rows=rows end
    return ok
end
function Menu.resume(id,s)
    local ok=origresume(id,s)
    if ok and s then current[id]=s end
    return ok
end
local Economy=require("scripts/monopoly/economy")
local g,matches=nil,{}
local origbegin=Economy.begin
function Economy.begin(match) g=match;matches[match.board.area]=match;origbegin(match) end
local Expanded=require("scripts/monopoly/table2_rules")
local force_roll,force_conveyor,force_warp
local oroll,oconveyor,owarp=Expanded.roll,Expanded.conveyor,Expanded.warp
function Expanded.roll(p)
    if force_roll then
        local a,b=table.unpack(force_roll);force_roll=nil
        return oroll(p,nil,a,b)
    end
    return oroll(p)
end
function Expanded.conveyor(g,n)
    if force_conveyor then local d=force_conveyor;force_conveyor=nil;return d,d>0 and "green" or "red" end
    return oconveyor(g,n)
end
function Expanded.warp(g,n)
    if force_warp then local d=force_warp;force_warp=nil;return d end
    return owarp(g,n)
end
local Config=require("scripts/monopoly/config")
-- Match speed only; unchanged gameplay logic.
Config.selection_seconds=5
Config.turn_seconds=600
for i=1,6 do Config.test_start_chips[i]="Cannon" end
local menu_ticks=0
local orig_tick=Menu.tick
function Menu.tick(dt) menu_ticks=menu_ticks+1;return orig_tick(dt) end
local function tick(n)
    for _=1,n or 1 do
        local previous=menu_ticks
        emit("tick",{delta_time=.25})
        assert(menu_ticks==previous+1,"shared menu tick ran more or less than once")
    end
end
-- Use callbacks directly when a choice is already identified from the real
-- model; cursor callbacks and cleanup are still the actual production ones.
local function choose(id,choice)
    local s=assert(current[id],"no menu for "..id)
    local row
    for _,r in ipairs(s.rows) do if r.id==choice then row=r;break end end
    assert(row and row.enabled~=false and not row.inspect_only,"missing choice "..tostring(choice).." in "..s.title)
    if s.on_cursor_change then s.on_cursor_change(row) end
    if not s.live then Menu.close(id,false) end
    s.on_confirm(choice)
    tick()
end
local function inspect(id,choice)
    local s=assert(current[id])
    for _,r in ipairs(s.rows) do if r.id==choice then s.on_cursor_change(r);return end end
    error("missing preview row")
end
local function await(id,title)
    for _=1,400 do
        if current[id] and current[id].title==title then return end
        tick()
    end
    error("timed out waiting for "..title.." phase "..tostring(g and g.phase).." got "..tostring(current[id] and current[id].title))
end
local function join(id,secret)
    players[id]={name=id,area="default",secret=secret or id,sprites={},draws={}}
    emit("player_join",{player_id=id})
end
local function interact(id) emit("actor_interaction",{player_id=id,actor_id=1,button=0}) end
local function acknowledge()
    for _=1,30 do
        local ids={}
        for _,p in ipairs(g.players) do
            local s=current[p.player_id]
            if s and (s.title=="BATTLE CHIP" or s.title=="PROPERTY" or s.title=="FULL SYNCHRO") then ids[#ids+1]=p.player_id end
        end
        if #ids==0 then return end
        for _,id in ipairs(ids) do if current[id] then choose(id,"continue") end end
    end
    error("too many acknowledgement pages")
end
local function place(p,n)
    p.position=n
    local point=g.spaces[n];Net.move_bot(p.bot_id,point.x,point.y,point.z)
end
local function active_turn()
    for _=1,300 do if g.phase=="question" and current[g.active.player_id] and current[g.active.player_id].title=="YOUR TURN" then return g.active end;tick() end
    error("next turn missing")
end
local function private(id,n)
    local count=0
    for _,ind in pairs(indicators) do
        if ind.area==g.board.area then
            count=count+1
            assert(not ind.excluded[id])
            for _,other in ipairs(Net.list_players(g.board.area)) do if other~=id then assert(ind.excluded[other]) end end
        end
    end
    assert(count==n,"unexpected indicator count for "..g.board.area..": "..count)
end
local function row(id,choice)
    for _,r in ipairs(assert(current[id]).rows) do if r.id==choice then return r end end
end
local function select_table(id,area)
    interact(id);assert(current[id].title=="SELECT TABLE");choose(id,area)
end
local Enums=require("scripts/libs/enums")
local function confirm_virus(id)
    emit("virtual_input",{player_id=id,events={{state=Enums.InputState.PRESSED,name=Enums.InputEvent.CONFIRM}}})
end
math.randomseed(21)
dofile("scripts/main.lua")
for i=1,7 do join("P"..i) end
for i=1,5 do join("C"..i) end
interact("P1");assert(current.P1.title=="SELECT TABLE")
tick(2)
emit("virtual_input",{player_id="P1",events={{state=Enums.InputState.PRESSED,name=Enums.InputEvent.UI_DOWN}}})
confirm_virus("P1") -- real selector CONFIRM, not yet a virus picker
assert(current.P1.title=="TABLE 2 LOBBY")
choose("P1","host")
select_table("C1","Table1");choose("C1","host")
choose("C1","rounds");choose("C1","rounds");choose("C1","rounds") -- 10
choose("P1","rounds");choose("P1","rounds") -- unlimited
-- A host or ready guest cannot open the other table until leaving.
choose("P1","exit");assert(current.P1.title=="SELECT TABLE")
assert(row("P1","Table1").enabled==false and row("P1","table2").enabled)
choose("P1","table2")
-- Leaving a lobby releases its membership immediately, so the other table
-- can be joined. The original hosts retain their own rosters and settings.
select_table("P7","Table1");choose("P7","join");choose("P7","leave");choose("P7","yes");choose("P7","exit")
assert(row("P7","Table1").enabled and row("P7","table2").enabled)
choose("P7","table2");choose("P7","join");choose("P7","leave");choose("P7","yes");choose("P7","exit");choose("P7","exit")
for i=2,6 do
    local id="P"..i;select_table(id,"table2");choose(id,"join");choose(id,"ready")
end
for i=2,4 do
    local id="C"..i;select_table(id,"Table1");choose(id,"join");choose(id,"ready")
end
-- A ready member viewing SELECT TABLE must still transfer properly.
choose("C4","exit")
assert(current.C4.title=="SELECT TABLE" and row("C4","table2").enabled==false)
interact("C5");assert(row("C5","Table1").right=="4/4 WAITING" and row("C5","table2").right=="6/6 WAITING")
choose("C1","start");local classic=matches.Table1
choose("P1","start");local expanded=matches.table2
assert(classic.phase=="selecting" and expanded.phase=="selecting")
assert(not current.C4 and player("C4").area=="Table1")
tick(2);confirm_virus("C1");confirm_virus("P1")
assert(classic.players[1].selected_virus and expanded.players[1].selected_virus)
assert(classic.players[1].texture==expanded.players[1].texture,"virus claims should be independent")
assert(classic.round_limit==10 and expanded.round_limit==0)
g=expanded
assert(g.board.area=="table2" and #g.players==6 and g.seat_count==6)
for _,p in ipairs(g.players) do assert(p.money==2500 and players[p.player_id].area=="table2") end
local a=active_turn()
assert(#Net.list_bots("table2")==6)
g=classic;local ca=active_turn()
assert(#Net.list_bots("Table1")==4)
for _,p in ipairs(g.players) do assert(p.money==1500 and players[p.player_id].area=="Table1") end
assert(row("C5","Table1").right=="IN PROGRESS" and row("C5","table2").right=="IN PROGRESS")
-- Independent spectators choose their physical board from the same hub.
choose("C5","Table1");choose("C5","spectate")
assert(player("C5").area=="Table1" and #classic.spectators==1)
-- Roll on both boards in the same tick window: each animation and movement
-- must complete, with independent lap rewards and no cross-map cameras.
g=classic;place(ca,20)
for _,p in ipairs(classic.players) do if p~=ca then place(p,12) end end
ca.chips={};force_roll={1};local classic_cash=ca.money;choose(ca.player_id,"roll")
g=expanded;place(a,30)
for _,p in ipairs(expanded.players) do if p~=a then place(p,12) end end
a.chips={};force_roll={1};local expanded_cash=a.money;choose(a.player_id,"roll")
assert(classic.phase=="dice_animation" and expanded.phase=="dice_animation")
for _=1,60 do if ca.position==1 and a.position==1 then break end;tick() end
assert(ca.position==1 and a.position==1 and ca.money==classic_cash+250 and #ca.chips==0)
assert(a.money==expanded_cash+350 and #a.chips==1)
g=classic;ca=active_turn();g=expanded;a=active_turn()
-- Independent clocks and previews, including reset of just one preview.
local t1,t2=classic.turn_remaining,expanded.turn_remaining
tick(4);assert(classic.turn_remaining==t1-1 and expanded.turn_remaining==t2-1)
g=classic;ca.chips={"WideSword","Cannon"};ca.chip_used=false
choose(ca.player_id,"chip");choose(ca.player_id,1);private(ca.player_id,2)
g=expanded;a.chips={"WideSword","Cannon"};a.chip_used=false
choose(a.player_id,"chip");choose(a.player_id,1);private(a.player_id,2)
assert(size(indicators)==4)
-- A spectator can exit one board without clearing either active preview,
-- then re-enter and be excluded from the existing private markers.
tick(4)
emit("virtual_input",{player_id="C5",events={{state=Enums.InputState.PRESSED,name=Enums.InputEvent.CANCEL}}})
assert(player("C5").area=="default" and #classic.spectators==0 and size(indicators)==4)
select_table("C5","Table1");choose("C5","spectate")
g=classic;private(ca.player_id,2);g=expanded
choose(a.player_id,"back");assert(size(indicators)==2)
choose(a.player_id,"back")
g=classic;private(ca.player_id,2)
choose(ca.player_id,"back");choose(ca.player_id,"back")
assert(size(indicators)==0)
-- Table 1 FullCust is the two-die version, but the lap is cash only.
ca.chips={"FullCust","Sword"};ca.chip_used=false
choose(ca.player_id,"chip");choose(ca.player_id,1);choose(ca.player_id,1);choose(ca.player_id,1);acknowledge()
assert(ca.roll_chip=="double" and #ca.chips==1)
place(ca,20)
for _,p in ipairs(classic.players) do if p~=ca then place(p,12) end end
local cash=ca.money
force_roll={1,2};choose(ca.player_id,"roll")
await(ca.player_id,"BUY PROPERTY")
assert(ca.position==3 and ca.money==cash+250 and #ca.chips==1 and not ca.roll_chip)
choose(ca.player_id,0)
ca=active_turn()
-- Table 1 shared collision attack (MiniBomb ignores usual three-ahead range).
local cb=classic.players[ca.seat%4+1]
local cc=classic.players[(ca.seat+1)%4+1]
place(ca,1);place(cb,2);place(cc,2)
for _,p in ipairs(classic.players) do if p~=ca and p~=cb and p~=cc then place(p,12) end end
ca.chips={"MiniBomb"};ca.chip_used=false
local cb_cash,cc_cash=cb.money,cc.money
force_roll={1};choose(ca.player_id,"roll")
await(ca.player_id,"COLLISION ATTACK");choose(ca.player_id,"MiniBomb");acknowledge()
assert(cb.money==cb_cash-150 and cc.money==cc_cash-150 and not ca.full_synchro)
await(ca.player_id,"BUY PROPERTY");choose(ca.player_id,1);acknowledge()
local classic_owner=ca
assert(classic.owners[2]==classic_owner)
local classic_owned_tile=classic_tiles[key(math.floor(classic.spaces[2].x),math.floor(classic.spaces[2].y),0)].gid
ca=active_turn()
-- Shop inventories use Table 1's own shop-space numbers.
place(ca,10);ca.chips={};force_roll={1};choose(ca.player_id,"roll")
await(ca.player_id,"HIGSBY'S")
assert(row(ca.player_id,"WideSword") and not row(ca.player_id,"QuickGauge") and not row(ca.player_id,"Barrier"))
choose(ca.player_id,"exit")
ca=active_turn()
place(ca,15);ca.chips={};force_roll={1};choose(ca.player_id,"roll")
await(ca.player_id,"ASTRO LAND")
assert(row(ca.player_id,"Cannon") and row(ca.player_id,"MiniBomb") and row(ca.player_id,"QuickGauge") and not row(ca.player_id,"WideSword"))
choose(ca.player_id,"exit")
ca=active_turn()
-- A timeout on one table must not stop the other timer or its menu.
place(ca,20);ca.chips={};classic.turn_remaining=.1;force_roll={1}
for _,p in ipairs(classic.players) do if p~=ca then p.chips={"WideSword"} end end
local before_timeout=expanded.turn_remaining
tick();assert(classic.phase=="dice_animation" and expanded.turn_remaining==before_timeout-.25)
ca=active_turn()
-- Table 1 space 8 is ordinary Mystery Data, never Full Synchro.
assert(not classic.board.special_panels and not classic.board.lap_chip and not classic.event_tiles)
-- Same authenticated identity cannot claim another seat on either table.
join("DUPLICATE",player(ca.player_id).secret)
interact("DUPLICATE")
assert(not row("DUPLICATE","Table1").enabled and not row("DUPLICATE","table2").enabled)
choose("DUPLICATE","exit")
players.DUPLICATE=nil;emit("player_disconnect",{player_id="DUPLICATE"})
g=expanded;a=active_turn()
local b=g.players[a.seat%6+1]
local c=g.players[(a.seat+1)%6+1]
-- Develop property 26, which is outside Table 1, highlighting it only for
-- the browsing player. A three-property color set is required.
for _,n in ipairs({25,26,27}) do g.owners[n]=a end
choose(a.player_id,"develop");inspect(a.player_id,26);private(a.player_id,1)
assert(player(a.player_id).camera.x==g.spaces[26].x)
choose(a.player_id,26);choose(a.player_id,1);assert(g.levels[26]==1)
await(a.player_id,"TURN ACTION");choose(a.player_id,"continue");assert(size(indicators)==0)
-- Trade preview for sender and recipient. Acceptance restores tracking.
g.owners[29]=b
choose(a.player_id,"trade");choose(a.player_id,b);choose(a.player_id,"swap")
inspect(a.player_id,26);private(a.player_id,1)
choose(a.player_id,26);inspect(a.player_id,29);private(a.player_id,1)
choose(a.player_id,29);choose(a.player_id,0);choose(a.player_id,1)
inspect(b.player_id,"GET");private(b.player_id,1)
inspect(b.player_id,"GIVE");private(b.player_id,1)
choose(b.player_id,"accept");assert(g.owners[26]==b and g.owners[29]==a)
await(a.player_id,"TURN ACTION");choose(a.player_id,"continue");assert(size(indicators)==0)
-- A normal attack uses the exact same preview as the lab, excluding
-- opponents, then consumes one chip and hits all occupants in range.
place(a,29);place(b,30);place(c,30)
for _,p in ipairs(g.players) do if p~=a and p~=b and p~=c then place(p,12) end end
a.chips={"WideSword","Cannon"};a.chip_used=false
choose(a.player_id,"chip");choose(a.player_id,1);private(a.player_id,2)
local bm,cm=b.money,c.money
choose(a.player_id,1);choose(a.player_id,1)
acknowledge();assert(b.money==bm-150 and c.money==cm-150)
assert(g.phase=="question" and size(indicators)==0)
-- Spectate from lobby on the correct board.
select_table("P7","table2");choose("P7","spectate");assert(player("P7").area=="table2" and #g.spectators==1)
-- Lap chip reward and full inventory prompt. FullCust checks both rolls.
a.chip_used=false;a.chips={"FullCust","Sword"}
choose(a.player_id,"chip");choose(a.player_id,1);choose(a.player_id,1);choose(a.player_id,1);acknowledge()
assert(a.roll_chip=="double" and #a.chips==1)
place(a,28);a.chips={"Sword","Barrier"};force_roll={1,2}
local money=a.money
choose(a.player_id,"roll")
await(a.player_id,"NEW CHIP");assert(a.position==1 and a.money==money+350)
choose(a.player_id,"no");assert(#a.chips==2)
a=active_turn()
-- Land on a conveyor; no Jack-In rewards even when it takes the player to
-- Start. The collision menu is skipped here by clearing chips.
place(a,3);a.chips={};force_roll={1};force_conveyor=-3;money=a.money
choose(a.player_id,"roll");await(a.player_id,"CONVEYOR");choose(a.player_id,"continue")
for _=1,40 do if g.phase=="landed" then break end;tick() end
assert(a.position==1 and a.money==money)
a=active_turn()
-- Warp to a property and resolve the actual property purchase.
place(a,5);a.chips={};force_roll={1};force_warp=3;g.owners[3]=nil
choose(a.player_id,"roll");await(a.player_id,"WARP PANEL");choose(a.player_id,"continue")
await(a.player_id,"BUY PROPERTY");assert(current[a.player_id].initial_id==1);choose(a.player_id,1)
acknowledge();assert(g.owners[3]==a)
a=active_turn()
-- Gain Synchro BEFORE collision; hit every opponent on the same tile.
place(a,7);b=g.players[a.seat%6+1];c=g.players[(a.seat+1)%6+1]
place(b,8);place(c,8);b.shield=nil;c.shield=nil
for _,p in ipairs(g.players) do if p~=a and p~=b and p~=c then place(p,12) end end
a.chip_used=false;a.chips={"Sword"};force_roll={1}
bm,cm=b.money,c.money
choose(a.player_id,"roll");await(a.player_id,"FULL SYNCHRO");assert(a.full_synchro and a.synchro_bot)
choose(a.player_id,"continue");await(a.player_id,"COLLISION ATTACK");choose(a.player_id,"Sword")
acknowledge();assert(b.money==bm-400 and c.money==cm-400 and not a.full_synchro and not a.synchro_bot)
a=active_turn()
-- Reconnection preserves match and view; spectator and all pieces remain.
a.chips={"Cannon"};a.chip_used=false;choose(a.player_id,"chip");choose(a.player_id,1);assert(size(indicators)>0)
local old=a.player_id;local identity=player(old).secret
players[old]=nil;emit("player_disconnect",{player_id=old});assert(g.paused and size(indicators)==0)
assert(not classic.paused and current[classic.active.player_id],"other board should not pause or close menus")
local unaffected=classic.turn_remaining
tick(4);assert(classic.turn_remaining==unaffected-1)
join("REJOIN",identity);tick(5);assert(not g.paused and a.player_id=="REJOIN" and size(indicators)>0)
assert(player("REJOIN").area=="table2")
assert(not classic.paused and player("C5").area=="Table1")
-- Bankrupt a participant on Table 2 and accept its spectating offer.
-- The other board stays active; the eliminated seat cannot be used there
-- until the player returns to the lobby.
local eliminated
for _,p in ipairs(g.players) do if p~=a then eliminated=p;break end end
place(eliminated,a.position);eliminated.money=50;eliminated.shield=nil
choose(a.player_id,1);choose(a.player_id,1);acknowledge()
assert(#g.players==5 and eliminated.disqualified and current[eliminated.player_id].title=="BANKRUPT")
choose(eliminated.player_id,"yes")
assert(#g.spectators==2 and player(eliminated.player_id).area=="table2" and not classic.paused)
-- End Table 2 without touching Table 1's board, timer, HUD, spectator,
-- active preview or properties. After cleanup it can host a second match.
g=classic;ca=active_turn()
ca.chips={"WideSword"};ca.chip_used=false
-- Inventory row is based on the state when the turn menu opened.
-- The active turn here still has its starter Cannon.
choose(ca.player_id,"chip");choose(ca.player_id,1);private(ca.player_id,2)
local classic_count=#Net.list_bots("Table1")
g=expanded
for _,p in ipairs(g.players) do players[p.player_id]=nil;emit("player_disconnect",{player_id=p.player_id}) end
tick(300)
assert(#Net.list_bots("table2")==0 and player("P7").area=="default" and player(eliminated.player_id).area=="default")
assert(#Net.list_bots("Table1")==classic_count and not classic.paused and player("C5").area=="Table1")
assert(classic.owners[2]==classic_owner and classic_tiles[key(math.floor(classic.spaces[2].x),math.floor(classic.spaces[2].y),0)].gid==classic_owned_tile)
g=classic;private(ca.player_id,2)
choose(ca.player_id,"back");choose(ca.player_id,"back")
g=expanded
join("N1");join("N2")
select_table("N1","table2");choose("N1","host")
select_table("N2","table2");choose("N2","join");choose("N2","ready")
choose("N1","start");local restarted=matches.table2
g=restarted;active_turn()
assert(restarted~=expanded and #restarted.players==2)
assert(#Net.list_bots("Table1")==classic_count and not classic.paused)
-- Ending Table 1 now leaves the new Table 2 match alone.
for _,p in ipairs(classic.players) do players[p.player_id]=nil;emit("player_disconnect",{player_id=p.player_id}) end
tick(300)
assert(#Net.list_bots("Table1")==0 and player("C5").area=="default")
assert(#Net.list_bots("table2")==2 and not restarted.paused)
print("PASS: simultaneous 4+6-seat matches, isolated lobby/selection/timers/preview/spectate/reconnect/cleanup, shared Table 1 chip rules, Table 2 exclusive panels and lap chips")
