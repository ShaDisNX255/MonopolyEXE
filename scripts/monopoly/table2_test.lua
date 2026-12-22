-- Opt-in local Table 2 mechanics and visual lab. No fake Net player handles or public matches.
local Boards=require("scripts/monopoly/boards")
local Pieces=require("scripts/monopoly/pieces")
local Economy=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local Rules=require("scripts/monopoly/table2_rules")
local Mystery=require("scripts/monopoly/mystery")
local Inventory=require("scripts/monopoly/inventory")
local Shops=require("scripts/monopoly/shops")
local Dialog=require("scripts/monopoly/timed_dialog")
local Config=require("scripts/monopoly/config")
local Visuals=require("scripts/monopoly/visuals")
local Menu=require("scripts/monopoly/menu")
local Font=require("scripts/monopoly/font")
local Dice=require("scripts/monopoly/dice_view")
local Roster=require("scripts/monopoly/virus_roster")
local Synchro=require("scripts/monopoly/synchro_visual")
local Direction=require("scripts/libs/direction")
local Enums=require("scripts/libs/enums")
local Preview=require("scripts/monopoly/attack_preview")
local T={}
local STEP=.4
local MYSTERY_SFX="/server/assets/sfx/item_get.ogg"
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
    local open_menu,cleanup,reset,move_step,start_move,resolve_landing,roll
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
        Preview.clear(g)
        Dice.clear(g,disconnected and s.id or nil)
        g.timed_windows={}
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
    local function menu(s,title,rows,confirm,back,initial,profile,cursor)
        if not live(s) then return end
        Preview.clear(s.g)
        s.hidden=false
        if not Menu.open(s.id,{title=title,large=cursor==nil,font_owner=viewer(s),rows=rows,
            initial_id=initial,profile=profile,profile_back="BACK",property_preview=cursor~=nil,
            on_cursor_change=cursor,on_confirm=function(id)
                if live(s) then
                    if cursor then Preview.clear(s.g);track(s,active(s)) end
                    local ok,err=pcall(confirm,id)
                    if not ok then log("Action failed: "..tostring(err));cleanup(s,false,true) end
                end
            end,on_cancel=function() if live(s) then if cursor then Preview.clear(s.g);track(s,active(s)) end; (back or function() open_menu(s) end)() end end}) then
            s.hidden=true
            log("Menu could not open; press Confirm to retry")
            return false
        end
        return true
    end
    local function hide(s)
        Menu.close(s.id,false);s.hidden=true
        Font.draw(viewer(s),"lab_hint","CONFIRM TEST MENU",200,22,1,{shadow=true})
    end
    -- Always visible in the HUD and recorded in the server console. The
    -- separate history menu keeps intermediate transport/reward messages.
    local function report(s,message)
        log(message)
        s.history=s.history or {}
        s.history[#s.history+1]=message
        if #s.history>12 then table.remove(s.history,1) end
        Font.draw(viewer(s),"lab_status",message:sub(1,65),8,8,1,{shadow=true})
    end
    local function notice(s,title,message,done)
        s.hidden=false
        Dialog.notice(s.g,viewer(s),title,message,function()
            if live(s) then done() end
        end)
    end
    local function ask(s,title,message,done,initial)
        s.hidden=false
        Dialog.ask(s.g,viewer(s),title,message,Config.confirm_seconds,function(choice)
            if live(s) then done(choice==1) end
        end,initial)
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
        s.g,s.selected,s.hidden,s.history=g,1,false,{}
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
        if s.history and #s.history>0 then
            Font.draw(viewer(s),"lab_status",s.history[#s.history]:sub(1,65),8,8,1,{shadow=true})
        end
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
        local p=active(s)
        for chip in pairs(Chips.catalog(p)) do chips[#chips+1]=chip end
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
        end,nil,nil,function(r) if r.id~="back" then return Inventory.profile(p,r.id) end end)
    end
    local function cycle_conveyor(s,n)
        local event=board.conveyors[n]
        local current=(s.g.conveyor_colors or {})[n] or event.initial
        local next_color=({green="red",red="purple",purple="green"})[current]
        Visuals.conveyor_color(s.g,n,next_color)
        report(s,"CONVEYOR "..n.." "..next_color:upper())
        Net.track_with_player_camera(s.id)
        Net.move_player_camera(s.id,event.x+.5,event.y+.5,event.z,0)
        hide(s)
    end
    -- The piece can be a mock seat, but every dialog/sprite is sent only
    -- to the connected controller. New reward offers reuse the real chip UI.
    local function reward_offer(s,p,chip,done)
        s.hidden=false
        Inventory.reward_offer(s.g,p,chip,function() return live(s) end,function(slot)
            if type(slot)=="number" and Chips.store(p,chip,slot) then
                report(s,"P"..p.seat.." REPLACED CHIP WITH "..chip:upper())
            else report(s,"P"..p.seat.." DECLINED "..chip:upper()) end
            refresh(s);done()
        end,viewer(s))
    end
    local function grant_chip(s,p,chip,done)
        if Chips.store(p,chip) then
            report(s,"P"..p.seat.." GOT "..chip:upper())
            refresh(s)
            notice(s,"CHIP REWARD","GOT "..chip.." BATTLE CHIP!",done)
        else reward_offer(s,p,chip,done) end
    end
    local function begin_turn(s,p)
        if p.bankrupt then report(s,"P"..p.seat.." BANKRUPT - RESET LAB");hide(s);return false end
        if not p.lab_turn_open then
            Chips.begin_turn(p)
            p.lab_turn_open=true
            refresh(s)
        end
        return true
    end
    local function shuffle_conveyors(s)
        local colors={"green","red","purple"}
        for _,n in ipairs({4,23}) do
            Visuals.conveyor_color(s.g,n,colors[math.random(1,#colors)])
        end
    end
    local function finish_turn(s,p)
        p.lab_turn_open=false
        -- Change the hints at the turn boundary, never during a movement
        -- or landing chain. The next roller can see the new colors.
        shuffle_conveyors(s)
        Visuals.shuffle_data(s.g)
        refresh(s);track(s,p);hide(s)
    end
    local function property_landing(s,p,done)
        local g,n=s.g,p.position
        local info=board.properties[n]
        if not info or p.bankrupt then done();return end
        local owner=g.owners[n]
        if owner and owner~=p and not owner.bankrupt then
            local function pay()
                local rent=Economy.pay_rent(g,p,n)
                report(s,"P"..p.seat.." PAID P"..owner.seat.." "..rent.paid.."Z RENT")
                refresh(s)
                notice(s,"PROPERTY",info.name.." RENT "..rent.paid.."Z"..(rent.bankrupt and " BANKRUPT" or ""),done)
            end
            if Chips.can_use(p,"AreaSteal") then
                ask(s,"AREASTEAL","TAKE "..info.name.." INSTEAD OF PAYING RENT?",function(yes)
                    if yes and g.owners[n]==owner and Chips.consume(p,"AreaSteal") then
                        g.owners[n]=p
                        Visuals.claim(g,p,spaces[n],n)
                        refresh(s)
                        report(s,"P"..p.seat.." STOLE "..info.name)
                        notice(s,"AREASTEAL",info.name.." STOLEN!",done)
                    else pay() end
                end)
            else pay() end
        elseif not owner and p.money>=info.price then
            ask(s,"BUY PROPERTY",info.name.." FOR "..info.price.."Z?",function(yes)
                if yes and Economy.buy(g,p,n) then
                    Visuals.claim(g,p,spaces[n],n)
                    report(s,"P"..p.seat.." BOUGHT "..info.name)
                    refresh(s)
                else report(s,"P"..p.seat.." DECLINED "..info.name) end
                done()
            end,1) -- highlight YES; timeout and Cancel still decline
        else
            report(s,owner==p and ("P"..p.seat.." OWNS "..info.name) or ("P"..p.seat.." NO PURCHASE AT "..info.name))
            done()
        end
    end
    -- Tick-driven signed movement. Only the explicit movement source may
    -- grant a Jack-In reward. Every pending full-inventory offer is resolved
    -- before the landing effect, without awarding the wage a second time.
    move_step=function(s)
        local m=s.movement
        if not m then return end
        local p=m.p
        m.from=Net.get_bot_position(p.bot_id)
        m.next=Boards.wrap(p.position+m.dir,board)
        m.to=Pieces.point(s.g,spaces,p,m.next)
        m.elapsed=0
        Net.set_bot_direction(p.bot_id,Direction.diagonal_from_points(spaces[p.position],spaces[m.next]))
    end
    start_move=function(s,p,steps,dir,source,done)
        assert(steps>0 and (dir==1 or dir==-1))
        s.hidden=false
        Font.erase(viewer(s),"lab_hint",false)
        track(s,p)
        s.movement={p=p,remaining=steps,dir=dir,source=source,done=done,rewards={}}
        move_step(s)
    end
    local function finish_move(s,m)
        local function next_reward()
            local chip=table.remove(m.rewards,1)
            if not chip then m.done();return end
            if Chips.store(m.p,chip) then
                report(s,"P"..m.p.seat.." GOT "..chip:upper())
                refresh(s);next_reward()
            else reward_offer(s,m.p,chip,next_reward) end
        end
        next_reward()
    end
    -- Resolve the entire multi-target chip before animating any knockback.
    -- AntiDmg/Barrier/Invis keep their existing rules; AirShot may cause
    -- forced rent, but cannot trigger Jack-In, conveyors, warps or collisions.
    local function attack(s,p,chip,dir,collision,done)
        local result=Rules.attack(s.g,p,chip,dir,collision)
        if not result then report(s,"CHIP UNAVAILABLE");done();return end
        local messages={"P"..p.seat.." USED "..chip:upper()..(result.doubled and " X2 FULL SYNCHRO" or "")}
        local pushes={}
        Synchro.sync(s.g,p)
        for _,h in ipairs(result.hits) do
            local q=h.target
            Synchro.sync(s.g,q)
            local line="P"..q.seat.." LOST "..h.lost.."Z"
            if h.empty then line="P"..q.seat.." HAD NO CHIPS" end
            if h.destroyed and #h.destroyed>0 then
                line=line.." LOST "..table.concat(h.destroyed," ")
            end
            if h.block then line=line.." "..h.block end
            if h.counter>0 then line=line.." COUNTER "..h.counter.."Z" end
            if h.slow then line=line.." SLOWED" end
            if q.bankrupt then line=line.." BANKRUPT" end
            messages[#messages+1]=line
            if h.push~=0 then pushes[#pushes+1]={p=q,n=h.push} end
        end
        if #result.hits==0 then messages[#messages+1]="NO TARGETS HIT" end
        if result.gain>0 then messages[#messages+1]="P"..p.seat.." GAINED "..result.gain.."Z" end
        if result.steps then messages[#messages+1]="DASH "..result.steps.." SPACES" end
        for _,line in ipairs(messages) do report(s,line) end
        refresh(s)
        if #result.hits>0 then Net.shake_player_camera(s.id,2,.25) end
        local function push_next()
            local push=table.remove(pushes,1)
            if not push then
                track(s,p)
                notice(s,"BATTLE CHIP",table.concat(messages,". "),done)
                return
            end
            local q=push.p
            if q.bankrupt then push_next();return end
            start_move(s,q,math.abs(push.n),push.n>0 and 1 or -1,"airshot",function()
                report(s,"P"..q.seat.." PUSHED TO "..q.position)
                local owner=s.g.owners[q.position]
                if owner and owner~=q and not owner.bankrupt then
                    local rent=Economy.pay_rent(s.g,q,q.position)
                    local line="P"..q.seat.." FORCED RENT "..rent.paid.."Z"
                    messages[#messages+1]=line;report(s,line);refresh(s)
                end
                push_next()
            end)
        end
        if result.steps and not p.bankrupt then
            start_move(s,p,result.steps,1,"dash",push_next)
        else push_next() end
    end
    local function collision_offer(s,p,flow,done)
        local chips=Rules.collision_chips(s.g,p,flow.source)
        if #chips==0 then done();return end
        local count=#Rules.collision_targets(s.g,p)
        local rows={{id="targets",text=count.." TARGETS ON PANEL",enabled=false,info=true}}
        local seen={}
        for _,chip in ipairs(chips) do
            if not seen[chip] then
                seen[chip]=true
                local info=Chips.info(p,chip)
                local damage=info.damage*(p.full_synchro and 2 or 1)
                rows[#rows+1]=row(chip,chip:upper(),damage.."Z"..(info.break_chips and " EA" or ""))
            end
        end
        rows[#rows+1]=row("skip","SKIP ATTACK")
        report(s,"P"..p.seat.." COLLISION - "..count.." TARGETS")
        if not menu(s,"COLLISION ATTACK",rows,function(id)
            if id=="skip" then done()
            else attack(s,p,id,flow.dir or 1,true,done) end
        end,done,"skip",function(r)
            if r.id~="skip" and r.id~="targets" then return Inventory.profile(p,r.id) end
        end) then done() end
    end
    resolve_landing=function(s,p,flow)
        flow.visited=flow.visited or {}
        local n=p.position
        if p.bankrupt then finish_turn(s,p);return end
        -- Gain Synchro before offering the same-panel attack, so the
        -- very next damaging chip can benefit from it immediately.
        if board.synchro[n] then
            Synchro.set(s.g,p,true);refresh(s)
            report(s,"P"..p.seat.." FULL SYNCHRO")
        end
        collision_offer(s,p,flow,function()
            if p.bankrupt then finish_turn(s,p);return end
            local function done() finish_turn(s,p) end
            -- A transport destination resolves normally, including another
            -- distinct transport. Each transport panel may fire only once
            -- in this landing chain, preventing conveyor cycling forever.
            if board.conveyors[n] and not flow.visited[n] then
                flow.visited[n]=true
                local delta,color=Rules.conveyor(s.g,n)
                if flow.force_conveyor then delta=flow.force_conveyor;flow.force_conveyor=nil end
                local dir=delta>0 and 1 or -1
                report(s,"P"..p.seat.." CONVEYOR "..color:upper().." "..(dir==1 and "FORWARD " or "BACKWARD ")..math.abs(delta))
                notice(s,"CONVEYOR","P"..p.seat.." WILL MOVE "..math.abs(delta).." SPACE"..(math.abs(delta)==1 and "" or "S")..
                    (dir==1 and " FORWARD!" or " BACKWARD!"),function()
                    start_move(s,p,math.abs(delta),dir,"conveyor",function()
                        flow.source,flow.dir="conveyor",dir
                        resolve_landing(s,p,flow)
                    end)
                end)
            elseif board.warps[n] and not flow.visited[n] then
                flow.visited[n]=true
                local dest=flow.force_warp or Rules.warp(s.g,n)
                flow.force_warp=nil
                local name=board.properties[dest] and board.properties[dest].name or "JACK IN"
                notice(s,"WARP PANEL","P"..p.seat.." WILL WARP TO "..name.." AT SPACE "..dest.."!",function()
                    teleport(s,p,dest)
                    report(s,"P"..p.seat.." WARP "..n.." TO "..dest)
                    flow.source,flow.dir="warp",1
                    resolve_landing(s,p,flow)
                end)
            elseif n==board.grass_space then
                Net.play_sound_for_player(s.id,MYSTERY_SFX)
                grant_chip(s,p,Chips.choose("grass",nil,board),done)
            elseif board.mystery_spaces[n] then
                local color=Mystery.color(s.g,n)
                notice(s,"MYSTERY DATA","Accessing "..color.." Mystery Data...",function()
                    local reward=Mystery.choose(color)
                    Net.play_sound_for_player(s.id,MYSTERY_SFX)
                    if reward.kind=="chip" then grant_chip(s,p,Chips.choose(color,nil,board),done)
                    else
                        local message,extra=Mystery.apply(p,reward)
                        report(s,"P"..p.seat.." "..message:upper())
                        refresh(s)
                        notice(s,"MYSTERY REWARD",message,function()
                            if extra and not p.bankrupt then
                                -- Keep the same chip-use budget for the extra roll.
                                report(s,"FULLENERGY - ROLL AGAIN IN LAB")
                                refresh(s);track(s,p);hide(s)
                            else done() end
                        end)
                    end
                end)
            elseif board.shop_spaces[n] then
                report(s,"P"..p.seat.." AT "..board.shop_spaces[n])
                s.hidden=false
                Shops.open(s.g,p,function() return live(s) end,done,viewer(s))
            else property_landing(s,p,done) end
        end)
    end
    roll=function(s,forced,second)
        local p=active(s)
        if not begin_turn(s,p) then return end
        local result=Rules.roll(p,nil,forced,second)
        s.hidden=false
        Font.erase(viewer(s),"lab_hint",false)
        track(s,p);refresh(s)
        local function move()
            if not live(s) then return end
            report(s,"P"..p.seat.." ROLLED "..result.total)
            start_move(s,p,result.total,1,"dice",function()
                report(s,"P"..p.seat.." LANDED ON "..p.position)
                resolve_landing(s,p,{source="dice",dir=1})
            end)
        end
        if result.second then
            Dice.start(s.g,p,result.first,result.modifier,result.first,false,function()
                if not live(s) then return end
                local label=result.first.." PLUS "..result.second..(result.bonus>0 and (" BONUS "..result.bonus) or "")
                Dice.start(s.g,p,result.second,result.modifier,result.total,false,move,false,
                    {title="SECOND DIE",label="FULLCUST SECOND DIE",settled_label=label})
            end,false,{title="FIRST DIE",label="FULLCUST TWO DICE"})
        else
            local details=result.chip=="quickgauge" and {title="ROLLING",label="QUICKGAUGE PLUS 2"..(result.bonus>2 and " HP PLUS 2" or "")} or nil
            Dice.start(s.g,p,result.first,result.modifier,result.total,false,move,false,details)
        end
    end
    -- Normal chip attacks, utility chips and movement all use the same
    -- single-turn budget; landing collision attacks are an additional aim
    -- option, not a free second chip.
    local function use_chip(s)
        local p=active(s)
        if not begin_turn(s,p) then return end
        local rows,seen={},{}
        for _,chip in ipairs(Chips.inventory(p)) do
            local info=Chips.info(p,chip)
            if not seen[chip] and info then
                seen[chip]=true
                rows[#rows+1]={id=chip,text=chip:upper(),enabled=Chips.can_use(p,chip)}
            end
        end
        rows[#rows+1]=row("back","BACK")
        menu(s,"USE CHIP",rows,function(id)
            if id=="back" then open_menu(s);return end
            local info=Chips.info(p,id)
            if info.shield then
                if Chips.defend(p,id) then report(s,"P"..p.seat.." "..id:upper().." ACTIVE") end
                refresh(s);hide(s)
            elseif info.utility=="wind" then
                if Chips.consume(p,id) then
                    for _,q in ipairs(s.g.players) do if q~=p then Chips.clear_shield(q) end end
                    report(s,"P"..p.seat.." NORTHWIND CLEARED DEFENSES")
                end
                refresh(s);hide(s)
            elseif info.utility=="quickgauge" or info.utility=="double" then
                if Rules.activate_roll_chip(p,id) then report(s,"P"..p.seat.." "..id:upper().." NEXT ROLL") end
                refresh(s);hide(s)
            elseif info.utility=="steal" then
                notice(s,"AREASTEAL","OFFERED WHEN LANDING ON AN OWNED PROPERTY",function() hide(s) end)
            elseif info.utility=="catch" then
                local candidates=Rules.catcher_targets(s.g,p)
                if #candidates==0 then
                    notice(s,"CATCHER","NO CLOSEST OPPONENT HAS A CHIP",function() hide(s) end)
                    return
                end
                local targets={}
                for _,q in ipairs(candidates) do targets[#targets+1]=row(q.seat,"P"..q.seat,#Chips.inventory(q).." CHIP") end
                targets[#targets+1]=row("back","BACK")
                menu(s,"CATCHER TARGET",targets,function(seat)
                    if seat=="back" then use_chip(s);return end
                    local stolen=Rules.catch_chip(s.g,p,s.g.players[seat])
                    if stolen then
                        local message="P"..p.seat.." STOLE "..stolen.." FROM P"..seat
                        report(s,message);refresh(s)
                        notice(s,"CATCHER",message,function() hide(s) end)
                    else notice(s,"CATCHER","CHIP UNAVAILABLE",function() hide(s) end) end
                end,function() use_chip(s) end,nil,nil,function(r)
                    if r.id=="back" then Preview.clear(s.g);track(s,p);return end
                    local q=s.g.players[r.id]
                    Preview.focus(s.g,p,spaces,{path={q.position},hit_tiles={[q.position]=true}},s.id)
                end)
            else
                local aims={}
                for _,dir in ipairs(Chips.aims(p,id)) do
                    local plan=Chips.plan(s.g,p,id,dir)
                    local label=info.range=="wide" and "BOTH SIDES" or info.range=="nearest" and "CLOSEST FOES"
                        or info.range=="dash" and ("DASH "..#plan.path.." SPACES")
                        or info.range=="bomb" and "3 AHEAD" or (dir==1 and "FORWARD" or "BACKWARD")
                    aims[#aims+1]=row(dir,label,#plan.targets.." HIT")
                end
                aims[#aims+1]=row("back","BACK")
                menu(s,id:upper(),aims,function(dir)
                    if dir=="back" then use_chip(s)
                    else
                        attack(s,p,id,dir,false,function()
                            if info.movement then
                                resolve_landing(s,p,{source="dash",dir=1})
                            else hide(s) end
                        end)
                    end
                end,function() use_chip(s) end,nil,nil,function(r)
                    if r.id=="back" then Preview.clear(s.g);track(s,p);return end
                    Preview.focus(s.g,p,spaces,Chips.plan(s.g,p,id,r.id),s.id)
                end)
            end
        end,nil,nil,function(r) if r.id~="back" then return Inventory.profile(p,r.id) end end)
    end
    local function forced_conveyor(s)
        menu(s,"FORCE CONVEYOR",{row(4,"CONVEYOR 4"),row(23,"CONVEYOR 23"),row("back","BACK")},function(n)
            if n=="back" then open_menu(s);return end
            local rows={}
            for i=1,5 do rows[#rows+1]=row(i,"FORWARD "..i) end
            for i=1,5 do rows[#rows+1]=row(-i,"BACKWARD "..i) end
            rows[#rows+1]=row("back","BACK")
            menu(s,"CONVEYOR DISTANCE",rows,function(delta)
                if delta=="back" then forced_conveyor(s);return end
                local p=active(s)
                if not begin_turn(s,p) then return end
                Visuals.conveyor_color(s.g,n,delta>0 and "green" or "red")
                teleport(s,p,n)
                resolve_landing(s,p,{source="test_event",dir=1,force_conveyor=delta})
            end)
        end)
    end
    local function forced_warp(s)
        menu(s,"FORCE WARP",{row(6,"WARP 6"),row(28,"WARP 28"),row("back","BACK")},function(n)
            if n=="back" then open_menu(s);return end
            local rows={row(1,"1 JACK IN")}
            for k=2,board.space_count do
                if board.properties[k] then rows[#rows+1]=row(k,k.." "..board.properties[k].name,s.g.owners[k] and ("P"..s.g.owners[k].seat) or "FREE") end
            end
            rows[#rows+1]=row("back","BACK")
            menu(s,"WARP DESTINATION",rows,function(dest)
                if dest=="back" then forced_warp(s);return end
                local p=active(s)
                if not begin_turn(s,p) then return end
                teleport(s,p,n)
                resolve_landing(s,p,{source="test_event",dir=1,force_warp=dest})
            end)
        end)
    end
    local function event_test(s)
        local rows={}
        for n=1,board.space_count do
            local name=board.conveyors[n] and "CONVEYOR" or board.warps[n] and "WARP" or board.synchro[n] and "FULL SYNCHRO"
                or board.shop_spaces[n] or board.mystery_spaces[n] and "MYSTERY DATA" or n==board.grass_space and "GRASS"
            if name then rows[#rows+1]=row(n,n.." "..name) end
        end
        rows[#rows+1]=row("back","BACK")
        menu(s,"TRIGGER EVENT",rows,function(n)
            if n=="back" then open_menu(s);return end
            local p=active(s)
            if not begin_turn(s,p) then return end
            teleport(s,p,n)
            resolve_landing(s,p,{source="test_event",dir=1})
        end)
    end
    local function collision_setup(s)
        local p=active(s)
        -- Use space 2 as a quiet panel for the basic attack test.
        p.position=1
        p.lab_turn_open=false
        for _,q in ipairs(s.g.players) do if q~=p then q.position=2 end end
        reflow(s);track(s,p)
        report(s,"COLLISION READY - FORCE ROLL 1")
        hide(s)
    end
    local function history(s)
        local rows={}
        for i=math.max(1,#s.history-5),#s.history do
            local msg=s.history[i]
            -- Short readable lines; full history remains in the console.
            local text=msg
            while #text>20 do
                local part=text:sub(1,20):match("^(.+) ") or text:sub(1,20)
                rows[#rows+1]={id="line"..#rows,text=part,enabled=false,info=true}
                text=text:sub(#part+1):gsub("^%s+","")
            end
            if #text>0 then rows[#rows+1]={id="line"..#rows,text=text,enabled=false,info=true} end
        end
        -- Disabled history rows would auto-scroll to BACK; use selectable
        -- inspection rows so the controller can scroll without decisions.
        for _,r in ipairs(rows) do r.enabled=true;r.inspect_only=true end
        rows[#rows+1]=row("back","BACK")
        menu(s,"LAST EVENTS",rows,function() open_menu(s) end)
    end
    local function forced_roll(s)
        local rows={}
        for n=1,6 do rows[#rows+1]=row(n,"ROLL "..n) end
        rows[#rows+1]=row("back","BACK")
        menu(s,"FORCE ROLL",rows,function(id)
            if id=="back" then open_menu(s)
            elseif active(s).roll_chip=="double" then
                menu(s,"FORCE SECOND DIE",rows,function(second)
                    if second=="back" then forced_roll(s) else roll(s,id,second) end
                end,function() forced_roll(s) end)
            else roll(s,id) end
        end)
    end
    open_menu=function(s)
        if not live(s) or s.g.dice_view or s.movement then return end
        Font.erase(viewer(s),"lab_hint",false)
        local p=active(s)
        local rows={
            row("players","PLAYERS",tostring(#s.g.players)),row("piece","TEST PIECE","P"..s.selected),
            row("roll","ROLL DICE"),row("forced","FORCE ROLL"),row("position","SET POSITION","AT "..p.position),
            row("trigger","TRIGGER EVENT"),row("force_conveyor","FORCE CONVEYOR"),row("force_warp","FORCE WARP"),
            row("collision_setup","COLLISION SETUP"),row("use_chip","USE CHIP"),row("new_turn","NEW TURN"),
            row("group","GROUP VIRUSES"),row("spread","SPREAD VIRUSES"),row("owners","OWNERSHIP DEMO"),
            row("clear","CLEAR OWNERSHIP"),row("buy","BUY CURRENT"),row("develop","DEVELOP CURRENT"),
            row("chip","GIVE CHIP"),row("synchro","FULL SYNCHRO",p.full_synchro and "ON" or "OFF"),
            row("conveyor4","CONVEYOR 4"),row("conveyor23","CONVEYOR 23"),row("shuffle_conveyors","SHUFFLE CONVEYORS"),row("mystery","SHUFFLE DATA"),
            row("event","EVENT PREVIEW"),row("damage","DAMAGE 100Z"),row("spectator","SPECTATOR HUD",s.viewer and "ON" or "OFF"),
            row("history","LAST EVENTS"),row("reset","RESET"),row("hide","HIDE MENU"),row("exit","EXIT LAB")}
        menu(s,"TABLE 2 TEST",rows,function(id)
            if id=="players" then reset(s,#s.g.players>=6 and 2 or #s.g.players+1)
            elseif id=="piece" then selection(s)
            elseif id=="roll" then roll(s)
            elseif id=="forced" then forced_roll(s)
            elseif id=="position" then positions(s,false)
            elseif id=="event" then positions(s,true)
            elseif id=="trigger" then event_test(s)
            elseif id=="force_conveyor" then forced_conveyor(s)
            elseif id=="force_warp" then forced_warp(s)
            elseif id=="collision_setup" then collision_setup(s)
            elseif id=="use_chip" then use_chip(s)
            elseif id=="new_turn" then
                p.lab_turn_open=false
                if begin_turn(s,p) then report(s,"P"..p.seat.." NEW TURN");open_menu(s) end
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
                local reason=Economy.develop_reason(s.g,p,p.position)
                if reason then
                    report(s,"DEVELOP FAILED - "..reason)
                    notice(s,"DEVELOP CURRENT",reason,function() hide(s) end)
                else
                    local level=(s.g.levels[p.position] or 0)+1
                    if Visuals.develop(s.g,p.position,spaces[p.position],level) then
                        assert(Economy.develop(s.g,p,p.position))
                        report(s,"P"..p.seat.." DEVELOPED TO LEVEL "..level)
                    else report(s,"DEVELOP FAILED - BOT SPAWN") end
                    refresh(s);hide(s)
                end
            elseif id=="chip" then give(s)
            elseif id=="synchro" then
                Synchro.set(s.g,p,not p.full_synchro)
                report(s,"P"..p.seat.." FULL SYNCHRO "..(p.full_synchro and "ON" or "OFF"))
                refresh(s);hide(s)
            elseif id=="conveyor4" then cycle_conveyor(s,4)
            elseif id=="conveyor23" then cycle_conveyor(s,23)
            elseif id=="shuffle_conveyors" then
                shuffle_conveyors(s)
                report(s,"CONVEYOR COLORS SHUFFLED");hide(s)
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
                    Net.provide_asset_for_player(q.id,MYSTERY_SFX)
                    Shops.preload(q.id,board)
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
            Dialog.tick(s.g,dt)
            if session~=s or not s.g then return end
            Dice.tick(s.g,dt)
            if session~=s or not s.g then return end
            local m=s.movement
            if m then
                m.elapsed=m.elapsed+dt
                local t=math.min(1,m.elapsed/STEP)
                local pos={x=m.from.x+(m.to.x-m.from.x)*t,y=m.from.y+(m.to.y-m.from.y)*t,z=m.from.z+(m.to.z-m.from.z)*t}
                Net.move_bot(m.p.bot_id,pos.x,pos.y,pos.z);Synchro.move(m.p,pos)
                if t>=1 then
                    local previous=m.p.position
                    m.p.position=m.next;reflow(s)
                    local reward=Rules.jack_in(s.g,m.p,previous,m.next,m.dir,m.source)
                    if reward then
                        local msg="P"..m.p.seat.." JACK IN +"..reward.money.."Z"
                        if reward.chip then
                            if reward.stored then msg=msg.." "..reward.chip:upper()
                            else m.rewards[#m.rewards+1]=reward.chip;msg=msg.." CHIP OFFER" end
                        end
                        report(s,msg);refresh(s)
                        Net.play_sound_for_player(s.id,MYSTERY_SFX)
                    end
                    m.remaining=m.remaining-1
                    if m.remaining>0 then move_step(s)
                    else s.movement=nil;finish_move(s,m) end
                end
            end
            Visuals.refresh_opponents(s.g)
        end)
        if not ok then log("Tick failed: "..tostring(err));cleanup(s,false,true) end
    end)
    log("ENABLED: development-only Table 2 lab, one real tester")
end
return T
