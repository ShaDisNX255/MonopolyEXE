-- Opt-in local Table 2 visual lab. No fake Net player handles or public matches.
local Boards=require("scripts/monopoly/boards")
local Pieces=require("scripts/monopoly/pieces")
local Economy=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local Config=require("scripts/monopoly/config")
local Visuals=require("scripts/monopoly/visuals")
local Menu=require("scripts/monopoly/menu")
local Font=require("scripts/monopoly/font")
local Dice=require("scripts/monopoly/dice_view")
local Roster=require("scripts/monopoly/virus_roster")
local Synchro=require("scripts/monopoly/synchro_visual")
local Direction=require("scripts/libs/direction")
local Enums=require("scripts/libs/enums")
local T={}
local STEP=.4
local function log(s) print("[Table2 lab] "..s) end
local function row(id,text,right) return {id=id,text=text,right=right} end
local function safe(fn,...)
    local ok,result=pcall(fn,...)
    if not ok then log(tostring(result)) end
    return ok,result
end
function T.install(opts)
    local board=Boards.expanded
    local spaces,holding=Boards.load(board)
    local session,pending
    local open_menu,cleanup,reset,move_step
    local function live(s)
        return session==s and Net.is_player(s.id) and Net.get_player_area(s.id)==board.area
    end
    local function viewer(s) return s.viewer or s.g.players[1] end
    local function active(s) return s.g.players[s.selected] end
    local function track(s,p)
        if live(s) and p and p.bot_id then Net.track_with_player_camera(s.id,p.bot_id) end
    end
    local function refresh(s)
        if not live(s) then return end
        local v=viewer(s)
        if v.seat then
            Visuals.update_money(v);Visuals.show_modifier(v);Visuals.show_chip(v);Visuals.show_synchro(v)
        end
        Visuals.refresh_opponents(s.g)
    end
    local function reposition(s,p)
        local pos=Pieces.point(s.g,spaces,p,p.position)
        local current=Net.get_bot_position(p.bot_id)
        if math.abs(current.x-pos.x)>.001 or math.abs(current.y-pos.y)>.001 or math.abs(current.z-pos.z)>.001 then
            Net.move_bot(p.bot_id,pos.x,pos.y,pos.z)
            Synchro.move(p,pos)
        end
    end
    local function reflow(s)
        for _,p in ipairs(s.g.players) do reposition(s,p) end
    end
    local function remove_world(s,disconnected)
        local g=s.g
        if not g then return end
        Dice.clear(g,disconnected and s.id or nil)
        Menu.close(s.id,disconnected)
        local v=viewer(s)
        if v then safe(Visuals.clear_hud,v,disconnected) end
        if not disconnected and Net.is_player(s.id) then safe(Net.unlock_player_camera,s.id) end
        for _,p in ipairs(g.players) do
            safe(Synchro.clear,p)
            if p.bot_id and Net.is_bot(p.bot_id) then safe(Net.remove_bot,p.bot_id,false) end
        end
        safe(Visuals.restore_board,g)
        s.g,s.viewer,s.movement=nil,nil,nil
    end
    cleanup=function(s,disconnected,return_lobby)
        if session~=s then return end
        session=nil
        if pending and pending.id==s.id then pending=nil end
        remove_world(s,disconnected)
        if not disconnected and Net.is_player(s.id) then
            safe(Net.unlock_player_camera,s.id)
            safe(Net.unlock_player_input,s.id)
            if return_lobby and s.origin then
                local pos=s.origin
                safe(Net.transfer_player,s.id,pos.area,false,pos.x,pos.y,pos.z,pos.direction)
            end
        end
        log("Test session closed")
    end
    local function refresh_turn(s)
        s.g.active=active(s)
        Visuals.show_turn(s.g,s.g.active)
        track(s,s.g.active)
        refresh(s)
    end
    local function menu(s,title,rows,confirm,back,initial)
        if not live(s) then return end
        s.hidden=false
        if not Menu.open(s.id,{title=title,large=true,font_owner=viewer(s),rows=rows,
            initial_id=initial,on_confirm=function(id)
                if live(s) then
                    local ok,err=pcall(confirm,id)
                    if not ok then log("Action failed: "..tostring(err));cleanup(s,false,true) end
                end
            end,on_cancel=function() if live(s) then (back or function() open_menu(s) end)() end end}) then
            s.hidden=true
            log("Menu could not open; press Confirm to retry")
        end
    end
    local function hide(s)
        Menu.close(s.id,false);s.hidden=true
        Font.draw(viewer(s),"lab_hint","CONFIRM TEST MENU",200,8,1,{shadow=true})
    end
    local function teleport(s,p,n)
        p.position=n
        Net.set_bot_direction(p.bot_id,Direction.diagonal_from_points(spaces[n],spaces[Boards.wrap(n+1,board)]))
        reflow(s)
        track(s,p)
        log("P"..p.seat.." placed on "..n)
    end
    reset=function(s,count)
        remove_world(s,false)
        local g={board=board,players={},order={},round_limit=0,phase="lab",ui_elapsed=0,seat_count=count}
        s.g,s.selected,s.hidden=g,1,false
        for i=1,count do
            local v=assert(Roster.families[1].variants[i],"Need six Beetank variants")
            local p={seat=i,simulated=i~=1,player_id=i==1 and s.id or nil,
                name=i==1 and Net.get_player_name(s.id) or ("DUMMY "..i),
                position=1,selected_virus=v,texture=v.texture,animation=v.animation}
            Chips.begin(p)
            g.players[i]=p;g.order[i]=p
        end
        Economy.begin(g);Chips.store(g.players[1],"Sword")
        for _,p in ipairs(g.players) do
            Net.provide_asset_for_player(s.id,p.texture)
            Net.provide_asset_for_player(s.id,p.animation)
            local point=Pieces.point(g,spaces,p,p.position)
            p.bot_id=assert(Net.create_bot({name="",area_id=board.area,solid=false,warp_in=false,
                texture_path=p.texture,animation_path=p.animation,
                x=point.x,y=point.y,z=point.z,
                direction=Direction.diagonal_from_points(spaces[1],spaces[2])}))
        end
        Visuals.begin(g)
        refresh_turn(s)
        log("Started "..count.." seats, P1 is the real tester")
        open_menu(s)
    end
    local function set_spectator(s)
        local g=s.g
        local p=g.players[1]
        Visuals.clear_hud(viewer(s),false)
        if s.viewer then
            s.viewer=nil;g.spectators=nil
            p.player_id=s.id;p.simulated=false
            Font.allocate(p);Visuals.update_money(p)
        else
            p.player_id=nil;p.simulated=true
            s.viewer={player_id=s.id,spectator_guest=true,board=board}
            g.spectators={s.viewer}
            Visuals.show_spectator(s.viewer)
            Font.erase(s.viewer,"spectator_leave",false)
        end
        refresh_turn(s)
    end
    local function selection(s)
        local rows={}
        for i,p in ipairs(s.g.players) do rows[#rows+1]=row(i,"P"..i.." "..(i==1 and "YOU" or "DUMMY"),"AT "..p.position) end
        rows[#rows+1]=row("back","BACK")
        menu(s,"TEST PIECE",rows,function(id)
            if id~="back" then s.selected=id;refresh_turn(s) end
            open_menu(s)
        end,nil,s.selected)
    end
    local function positions(s,events_only)
        local rows={}
        for n=1,board.space_count do
            local kind=board.properties[n] and board.properties[n].name
                or board.mystery_spaces[n] and "MYSTERY DATA"
                or board.conveyors[n] and "CONVEYOR"
                or board.warps[n] and "WARP"
                or board.synchro[n] and "FULL SYNCHRO"
                or board.shop_spaces[n] or (n==1 and "JACK IN") or "GRASS"
            if not events_only or not board.properties[n] then rows[#rows+1]=row(n,n.." "..kind) end
        end
        rows[#rows+1]=row("back","BACK")
        menu(s,events_only and "EVENT PREVIEW" or "SET POSITION",rows,function(id)
            if id~="back" then teleport(s,active(s),id);hide(s) else open_menu(s) end
        end)
    end
    local function ownership(s)
        local g=s.g
        -- Demo one complete group per color, without charging the dummies.
        for space,info in pairs(board.properties) do
            local p=g.players[(info.group-1)%#g.players+1]
            g.owners[space]=p;Visuals.claim(g,p,spaces[space],space)
        end
        log("Ownership preview applied to all properties")
        hide(s)
    end
    local function clear_properties(s)
        for space in pairs(board.properties) do Visuals.release(s.g,space) end
        hide(s)
    end
    local function give(s)
        local chips={}
        for chip in pairs(Config.chips) do chips[#chips+1]=chip end
        table.sort(chips)
        local rows={}
        for _,chip in ipairs(chips) do rows[#rows+1]=row(chip,chip:upper()) end
        rows[#rows+1]=row("back","BACK")
        menu(s,"GIVE CHIP",rows,function(id)
            if id=="back" then open_menu(s);return end
            local p=active(s)
            if Chips.has_room(p) then Chips.store(p,id)
            elseif Chips.inventory(p)[1]~=id then Chips.store(p,id,1) end
            refresh(s);open_menu(s)
        end)
    end
    local function cycle_conveyor(s,n)
        local event=board.conveyors[n]
        local current=(s.g.conveyor_colors or {})[n] or event.initial
        local next_color=({green="red",red="purple",purple="green"})[current]
        Visuals.conveyor_color(s.g,n,next_color)
        log("Conveyor "..n.." -> "..next_color)
        Net.track_with_player_camera(s.id)
        Net.move_player_camera(s.id,event.x+.5,event.y+.5,event.z,0)
        hide(s)
    end
    move_step=function(s)
        local m=s.movement
        if not m then return end
        local p=m.p
        m.from=Net.get_bot_position(p.bot_id)
        m.next=Boards.wrap(p.position+1,board)
        m.to=Pieces.point(s.g,spaces,p,m.next)
        m.elapsed=0
        Net.set_bot_direction(p.bot_id,Direction.diagonal_from_points(spaces[p.position],spaces[m.next]))
    end
    local function roll(s,forced)
        local p=active(s)
        local die=forced or math.random(1,6)
        s.hidden=false
        Font.erase(viewer(s),"lab_hint",false)
        track(s,p)
        Dice.start(s.g,p,die,nil,die,false,function()
            if not live(s) then return end
            s.movement={p=p,remaining=die}
            move_step(s)
        end)
    end
    local function forced_roll(s)
        local rows={}
        for n=1,6 do rows[#rows+1]=row(n,"ROLL "..n) end
        rows[#rows+1]=row("back","BACK")
        menu(s,"FORCE ROLL",rows,function(id) if id=="back" then open_menu(s) else roll(s,id) end end)
    end
    open_menu=function(s)
        if not live(s) or s.g.dice_view or s.movement then return end
        Font.erase(viewer(s),"lab_hint",false)
        local p=active(s)
        local rows={
            row("players","PLAYERS",tostring(#s.g.players)),row("piece","TEST PIECE","P"..s.selected),
            row("roll","ROLL DICE"),row("forced","FORCE ROLL"),row("position","SET POSITION","AT "..p.position),
            row("group","GROUP VIRUSES"),row("spread","SPREAD VIRUSES"),row("owners","OWNERSHIP DEMO"),
            row("clear","CLEAR OWNERSHIP"),row("buy","BUY CURRENT"),row("develop","DEVELOP CURRENT"),
            row("chip","GIVE CHIP"),row("synchro","FULL SYNCHRO",p.full_synchro and "ON" or "OFF"),
            row("conveyor4","CONVEYOR 4"),row("conveyor23","CONVEYOR 23"),row("mystery","SHUFFLE DATA"),
            row("event","EVENT PREVIEW"),row("damage","DAMAGE 100Z"),row("spectator","SPECTATOR HUD",s.viewer and "ON" or "OFF"),
            row("reset","RESET"),row("hide","HIDE MENU"),row("exit","EXIT LAB")}
        menu(s,"TABLE 2 TEST",rows,function(id)
            if id=="players" then reset(s,#s.g.players>=6 and 2 or #s.g.players+1)
            elseif id=="piece" then selection(s)
            elseif id=="roll" then roll(s)
            elseif id=="forced" then forced_roll(s)
            elseif id=="position" then positions(s,false)
            elseif id=="event" then positions(s,true)
            elseif id=="group" then
                for _,q in ipairs(s.g.players) do q.position=p.position end
                reflow(s);track(s,p);hide(s)
            elseif id=="spread" then
                local start=p.position
                for i,q in ipairs(s.g.players) do q.position=Boards.wrap(start+i-1,board) end
                reflow(s);track(s,p);hide(s)
            elseif id=="owners" then ownership(s)
            elseif id=="clear" then clear_properties(s)
            elseif id=="buy" then
                if Economy.buy(s.g,p,p.position) then Visuals.claim(s.g,p,spaces[p.position],p.position) end
                refresh(s);hide(s)
            elseif id=="develop" then
                if Economy.can_develop(s.g,p,p.position) then
                    local level=(s.g.levels[p.position] or 0)+1
                    if Visuals.develop(s.g,p.position,spaces[p.position],level) then Economy.develop(s.g,p,p.position) end
                end
                refresh(s);hide(s)
            elseif id=="chip" then give(s)
            elseif id=="synchro" then Synchro.set(s.g,p,not p.full_synchro);refresh(s);hide(s)
            elseif id=="conveyor4" then cycle_conveyor(s,4)
            elseif id=="conveyor23" then cycle_conveyor(s,23)
            elseif id=="mystery" then Visuals.shuffle_data(s.g);hide(s)
            elseif id=="damage" then Chips.damage(p,100);refresh(s);hide(s)
            elseif id=="spectator" then set_spectator(s);hide(s)
            elseif id=="reset" then reset(s,#s.g.players)
            elseif id=="hide" then hide(s)
            elseif id=="exit" then cleanup(s,false,true) end
        end,function() hide(s) end)
    end
    local function arrive(s)
        if session~=s or s.g or not live(s) then return end
        pending=nil
        local ok,err=pcall(reset,s,math.max(2,math.min(board.max_players,opts.initial_players or 6)))
        if not ok then log("Setup failed: "..tostring(err));cleanup(s,false,true) end
    end
    Net:on("player_join",function(event)
        local id=event.player_id
        if session or pending then log("Lab is already occupied");return end
        pending={id=id,elapsed=0}
    end)
    Net:on("player_area_transfer",function(event)
        local s=session
        if not s or s.id~=event.player_id or not Net.is_player(s.id) then return end
        if Net.get_player_area(s.id)==board.area then s.arrival_elapsed=0
        elseif s.g then cleanup(s,false,false) end
    end)
    Net:on("player_disconnect",function(event)
        if pending and pending.id==event.player_id then pending=nil end
        if session and session.id==event.player_id then cleanup(session,true,false) end
    end)
    Net:on("virtual_input",function(event)
        local s=session
        if not s or s.id~=event.player_id or not s.hidden or not s.g or not live(s) then return end
        for _,input in ipairs(event.events or {}) do
            if input.state==Enums.InputState.PRESSED and input.name==Enums.InputEvent.CONFIRM then
                track(s,active(s));open_menu(s);return
            end
        end
    end)
    Net:on("tick",function(event)
        local dt=event.delta_time
        if pending then
            local q=pending
            q.elapsed=q.elapsed+dt
            if not Net.is_player(q.id) then pending=nil
            elseif not session and q.elapsed>=.5 then
                local ok,err=pcall(function()
                    local pos=Net.get_player_position(q.id)
                    local origin={x=pos.x,y=pos.y,z=pos.z,area=Net.get_player_area(q.id),
                        direction=Net.get_player_direction(q.id)}
                    local s={id=q.id,origin=origin}
                    session=s
                    Visuals.preload(q.id);Menu.preload(q.id);Dice.preload(q.id);Synchro.preload(q.id)
                    Net.lock_player_input(q.id)
                    local point=holding[1]
                    Net.transfer_player(q.id,board.area,false,point.x,point.y,point.z)
                end)
                if not ok then
                    log("Transfer failed: "..tostring(err));pending=nil
                    if session then cleanup(session,false,true) end
                end
            elseif q.elapsed>=60 then pending=nil;if session then cleanup(session,false,true) end end
        end
        local s=session
        if not s then return end
        if not s.g then
            if live(s) then
                s.arrival_elapsed=(s.arrival_elapsed or 0)+dt
                if s.arrival_elapsed>=.5 then arrive(s) end
            end
            return
        end
        if not live(s) then cleanup(s,not Net.is_player(s.id),false);return end
        local ok,err=pcall(function()
            s.g.ui_elapsed=s.g.ui_elapsed+dt
            Menu.tick(dt)
            if session~=s or not s.g then return end
            Dice.tick(s.g,dt)
            local m=s.movement
            if m then
                m.elapsed=m.elapsed+dt
                local t=math.min(1,m.elapsed/STEP)
                local pos={x=m.from.x+(m.to.x-m.from.x)*t,y=m.from.y+(m.to.y-m.from.y)*t,z=m.from.z+(m.to.z-m.from.z)*t}
                Net.move_bot(m.p.bot_id,pos.x,pos.y,pos.z);Synchro.move(m.p,pos)
                if t>=1 then
                    m.p.position=m.next;reflow(s)
                    m.remaining=m.remaining-1
                    if m.remaining>0 then move_step(s)
                    else s.movement=nil;log("Roll ended on "..m.p.position.." (visual test)");hide(s) end
                end
            end
            Visuals.refresh_opponents(s.g)
        end)
        if not ok then log("Tick failed: "..tostring(err));cleanup(s,false,true) end
    end)
    log("ENABLED: development-only Table 2 lab, one real tester")
end
return T
