-- Table 2 lab is opt-in and deliberately bypasses the public lobby.
local LabConfig=require("scripts/monopoly/table2_test_config")
if LabConfig.enabled then
    require("scripts/monopoly/table2_test").install(LabConfig)
    return
end
-- MonopolyEXE public beta: reconnect recovery and rules guide.
-- A single shared lobby dispatcher plus one independent match per board.
local Config=require("scripts/monopoly/config")
local Direction=require("scripts/libs/direction")
local Visuals=require("scripts/monopoly/visuals")
local Menu=require("scripts/monopoly/menu")
local VirusSelect=require("scripts/monopoly/virus_select")
local Dice=require("scripts/monopoly/dice_view")
local Shops=require("scripts/monopoly/shops")
local Synchro=require("scripts/monopoly/synchro_visual")
local Rules=require("scripts/monopoly/rules")
local LobbyView=require("scripts/monopoly/lobby_view")
local Boards=require("scripts/monopoly/boards")
local NewController=require("scripts/monopoly/match_controller")
local LOBBY="default"
local MUG="resources/ow/prog/prog_mug.png"
local MUG_ANIM="resources/ow/prog/prog_mug.animation"
local MYSTERY_SFX="/server/assets/sfx/item_get.ogg"
local spawn = assert(Net.get_object_by_name(LOBBY, "Bot Spawn"), "Missing lobby Bot Spawn")
local host_id = Net.create_bot({
    name="", area_id=LOBBY, solid=true,
    texture_path="/server/assets/prog.png",
    animation_path="/server/assets/prog.animation",
    x=spawn.x, y=spawn.y, z=spawn.z,
    direction=Direction.DOWN_RIGHT,
})

-- Prefer the user's Tiled marker. Main may still have the older map; in
-- that case choose an adjacent walkable floor tile without editing the map.
local ok,rule_spawn=pcall(Net.get_object_by_name,LOBBY,"Bot Spawn2")
if not ok then rule_spawn=nil end
if not rule_spawn then
    for _,offset in ipairs({{1,0},{0,1},{-1,0},{0,-1},{2,0},{0,2}}) do
        local x,y=spawn.x+offset[1],spawn.y+offset[2]
        local success,tile=pcall(Net.get_tile,LOBBY,math.floor(x),math.floor(y),math.floor(spawn.z))
        if success and tile and tile.gid and tile.gid>0 then
            rule_spawn={x=x,y=y,z=spawn.z}; break
        end
    end
end
local rules_id
if rule_spawn then
    rules_id=Net.create_bot({name="",area_id=LOBBY,solid=true,warp_in=false,
        texture_path="/server/assets/normal-navi-bn4_green.png",
        animation_path="/server/assets/normal-navi-bn4_green.animation",
        x=rule_spawn.x,y=rule_spawn.y,z=rule_spawn.z,
        direction=Direction.DOWN_LEFT})
end

local hub={} -- only shared lobby selector/rules windows, never a match window
local router={has_rules_npc=rules_id~=nil}
local controllers={
    NewController(Boards.classic,router),
    NewController(Boards.expanded,router),
}
local function in_lobby(id)
    return Net.is_player(id) and Net.get_player_area(id)==LOBBY
end
local function log_connection(kind,id)
    local ok,name=pcall(Net.get_player_name,id)
    name=ok and type(name)=="string" and name or "Unknown"
    print("[MonopolyEXE] "..kind..": "..name:gsub("[%c]"," "))
end
function router.secret(id)
    local ok,secret=pcall(Net.get_player_secret,id)
    if ok and type(secret)=="string" and secret~="" then return secret end
end
function router.can_open(controller,id)
    if not in_lobby(id) then return false end
    local secret=router.secret(id)
    if not secret then return false end
    for _,c in ipairs(controllers) do
        local reservation=c.reservation(id,secret)
        if reservation and (c~=controller or reservation~="member") then return false end
    end
    return true
end
function router.may_rejoin(controller,id,secret)
    if not in_lobby(id) or type(secret)~="string" or secret=="" or Net.is_player_in_widget(id) then return false end
    for _,c in ipairs(controllers) do
        if c~=controller and c.reservation(id,secret) then return false end
    end
    return controller.can_claim(id,secret)
end
local function transferring(id)
    for _,c in ipairs(controllers) do if c.in_transit(id) then return true end end
    return false
end
local function has_controller_prompt(id)
    for _,c in ipairs(controllers) do if c.has_prompt(id) then return true end end
    return false
end
function router.hub_is_open(id) return hub[id]~=nil end
function router.hub_allows_transfer(id)
    return not hub[id] or (hub[id].mode=="selector" and not Net.is_player_in_widget(id))
end
function router.close_hub(id,keep_lock,disconnected)
    if not hub[id] then return end
    hub[id]=nil
    Menu.close(id,disconnected or not Net.is_player(id))
    if not disconnected and not keep_lock and Net.is_player(id) then Net.unlock_player_input(id) end
end

function router.close_lobby_views(id)
    router.close_hub(id,true)
    for _,c in ipairs(controllers) do c.close_prompt(id) end
end

local function selector_rows(id)
    local rows={}
    local blocked=false
    for _,c in ipairs(controllers) do
        local available=router.can_open(c,id)
        blocked=blocked or not available
        rows[#rows+1]={id=c.board.area,text=c.board.label,right=c.status(),right_max=11,
            enabled=available}
    end
    if blocked then
        rows[#rows+1]={id="reservation",text=router.secret(id) and "ONE TABLE PER PLAYER" or "WAIT FOR CONNECTION",enabled=false,info=true}
    end
    if not rules_id then rows[#rows+1]={id="rules",text="HOW TO PLAY"} end
    rows[#rows+1]={id="exit",text="EXIT"}
    return rows
end

function router.open_selector(id)
    if not in_lobby(id) or hub[id] or has_controller_prompt(id) or transferring(id) then return end
    Net.lock_player_input(id)
    local token={mode="selector"}
    hub[id]=token
    local function choose(choice)
        if hub[id]~=token or not in_lobby(id) then return end
        if choice=="exit" then router.close_hub(id,false);return end
        if choice=="rules" then router.close_hub(id,true);router.open_rules(id);return end
        for _,c in ipairs(controllers) do
            if c.board.area==choice and router.can_open(c,id) then
                router.close_hub(id,true)
                if c.open(id)==false then Net.unlock_player_input(id) end
                return
            end
        end
    end
    if not Config.use_custom_menus then
        -- Preserve the optional legacy native lobby flow.
        token.mode="native_selector"
        local function ask(index)
            local c=controllers[index]
            if not c then router.close_hub(id,false);return end
            if not router.can_open(c,id) then ask(index+1);return end
            Async.question_player(id,"VIEW "..c.board.label.." ("..c.status()..")?",MUG,MUG_ANIM).and_then(function(response)
                if hub[id]~=token or not in_lobby(id) then return end
                if response==1 then
                    if router.can_open(c,id) then choose(c.board.area) else router.close_hub(id,false) end
                elseif response==nil then router.close_hub(id,false)
                else ask(index+1) end
            end)
        end
        ask(1)
        return
    end
    local rows=selector_rows(id)
    token.signature=LobbyView.signature(rows)
    if not Menu.open(id,{title="SELECT TABLE",rows=rows,large=true,live=true,
        on_confirm=choose,on_cancel=function() if hub[id]==token then router.close_hub(id,false) end end}) then
        router.close_hub(id,false)
    end
end

function router.open_rules(id)
    if not in_lobby(id) or hub[id] or has_controller_prompt(id) or transferring(id) then return end
    Net.lock_player_input(id)
    local token={mode="rules"}
    hub[id]=token
    local function open()
        if hub[id]~=token or not in_lobby(id) then return end
        local rows={}
        for i,topic in ipairs(Rules.topics) do rows[#rows+1]={id=i,text=topic.title} end
        rows[#rows+1]={id="exit",text="EXIT"}
        if not Menu.open(id,{title="HOW TO PLAY",large=true,rows=rows,
            on_cancel=function() router.close_hub(id,false) end,
            on_confirm=function(choice)
                if hub[id]~=token or not in_lobby(id) then return end
                if choice=="exit" then router.close_hub(id,false);return end
                local pages=Rules.topics[choice].pages
                local function send(index)
                    if hub[id]~=token or not in_lobby(id) then return end
                    if not pages[index] then open();return end
                    Async.message_player(id,pages[index],"/server/assets/normal-navi-bn4_green_mug.png",
                        "/server/assets/mug.animation").and_then(function(response)
                        if hub[id]~=token then return end
                        if response==nil then router.close_hub(id,false) else send(index+1) end
                    end)
                end
                send(1)
            end}) then router.close_hub(id,false) end
    end
    open()
end

Net:on("actor_interaction",function(event)
    local id=event.player_id
    if event.button~=0 or not in_lobby(id) or hub[id] or has_controller_prompt(id)
        or transferring(id) or Net.is_player_in_widget(id) then return end
    if event.actor_id==host_id then router.open_selector(id)
    elseif rules_id and event.actor_id==rules_id then router.open_rules(id) end
end)
Net:on("player_join",function(event)
    for _,c in ipairs(controllers) do c.player_join(event) end
    local id=event.player_id
    log_connection("PLAYER_JOIN",id)
    Visuals.preload(id);Menu.preload(id);VirusSelect.preload(id);Dice.preload(id)
    Shops.preload(id,Boards.expanded)
    Synchro.preload(id)
    Net.provide_asset_for_player(id,MYSTERY_SFX)
end)
Net:on("player_disconnect",function(event)
    log_connection("PLAYER_LEAVE",event.player_id)
    for _,c in ipairs(controllers) do c.player_disconnect(event) end
    router.close_hub(event.player_id,false,true)
    -- Nonparticipants and abandoned menus also release their UI record.
    Menu.close(event.player_id,true)
end)
Net:on("player_area_transfer",function(event)
    if hub[event.player_id] and not in_lobby(event.player_id) then router.close_hub(event.player_id,false) end
    for _,c in ipairs(controllers) do c.area_transfer(event) end
end)
Net:on("virtual_input",function(event)
    for _,c in ipairs(controllers) do c.virtual_input(event) end
end)
Net:on("tick",function(event)
    -- Both decision clocks expire before queued confirmations; the shared
    -- menu engine advances exactly once, regardless of running table count.
    local skip={}
    for _,c in ipairs(controllers) do skip[c]=c.tick_timers(event) end
    Menu.tick(event.delta_time)
    for _,c in ipairs(controllers) do c.tick(event,skip[c]) end
    local viewers={}
    for id,token in pairs(hub) do if token.mode=="selector" then viewers[#viewers+1]=id end end
    for _,id in ipairs(viewers) do
        local token=hub[id]
        if token then
            if not in_lobby(id) then router.close_hub(id,false)
            else
                local rows=selector_rows(id)
                local signature=LobbyView.signature(rows)
                if signature~=token.signature then
                    if Menu.set_rows(id,rows) then token.signature=signature
                    else router.close_hub(id,false) end
                end
            end
        end
    end
end)
print("[MonopolyEXE] TABLE 1 and TABLE 2 available independently.")
