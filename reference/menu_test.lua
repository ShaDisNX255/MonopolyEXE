-- Run manually from the repository root: lua reference/menu_test.lua
-- Mock the native calls; engine integration still needs real client testing.
local handlers, sprites, objects = {}, {}, {}
local sounds={}
-- Simulate a client retaining a sprite ID's original texture binding.
local texture_history={}
local function key(id,name) return id .. ":" .. name end
Net = {
    on=function(_,name,fn) handlers[name]=fn end,
    provide_asset_for_player=function() end,
    play_sound_for_player=function(id,path) sounds[#sounds+1]={id=id,path=path} end,
    player_alloc_sprite=function(id,name,props)
        local k=key(id,name)
        assert(not texture_history[k] or texture_history[k]==props.texture_path,
            "native sprite ID rebound to a different texture: "..k)
        texture_history[k]=props.texture_path
        sprites[k]=true
    end,
    player_draw_sprite=function(id,name,props)
        assert(sprites[key(id,name)],"draw without allocation")
        objects[key(id,props.id)]=name
    end,
    player_erase_sprite=function(id,obj) objects[key(id,obj)]=nil end,
    player_dealloc_sprite=function(id,name)
        -- Intentionally leave objects behind: explicit erase is required.
        sprites[key(id,name)]=nil
    end,
}
local Font=require("scripts/monopoly/font")
local Menu=require("scripts/monopoly/menu")
local function press(id,name,state)
    handlers.virtual_input({player_id=id,events={{name=name,state=state or 1}}})
end
local function eq(a,b) assert(a==b,tostring(a).." ~= "..tostring(b)) end
local p={player_id="p1",seat=1}
assert(Font.allocate(p))
assert(Font.draw(p,"money","1500Z",8,40,2))
local picked
local rows={{id=1,text="ONE"},{id=2,text="TWO",enabled=false},
    {id=3,text="THREE"},{id=4,text="FOUR"},{id=5,text="FIVE"}}
local function open()
    assert(Menu.open("p1",{title="TEST",rows=rows,font_owner=p,
        on_confirm=function(id) picked=id end,on_cancel=function() picked="cancel" end}))
end
open()
press("p1","Confirm")
Menu.tick(.3)
eq(picked,nil)
press("other","Confirm")
press("p1","Move Down",2)
press("p1","UI Down") -- skips disabled row
press("p1","Move Down")
press("p1","Move Down") -- scrolls to fifth row
press("p1","Confirm")
eq(picked,nil)
Menu.tick(.2)
eq(picked,5)
eq(objects["p1:monopoly_font_money_1"],"monopoly_font")
for id in pairs(objects) do assert(not id:find("menu_",1,true),id) end
open()
Menu.tick(.3)
press("p1","Cancel")
Menu.tick(.2)
eq(picked,"cancel")
open()
Menu.tick(.3)
press("p1","Confirm")
Menu.close("p1",false) -- stale queued selection must not execute
Menu.tick(.2)
eq(picked,"cancel")
Font.clear(p,false)
eq(next(objects),nil)
eq(next(sprites),nil)
-- Standalone lobby menu allocates/cleans its own font.
assert(Menu.open("host",{title="LENGTH",rows={{id=10,text="10 ROUNDS"}},
    on_confirm=function(id) picked=id end}))
Menu.tick(.3)
press("host","Confirm")
Menu.tick(.2)
eq(picked,10)
eq(next(objects),nil)
eq(next(sprites),nil)
print("Menu mock tests passed")

-- An offer detail row is focusable but must not submit or close on Confirm.
local reviewed, decision = {}, nil
assert(Menu.open("review",{title="OFFER",rows={
    {id="get",text="GET PROP2",inspect_only=true},
    {id="give",text="GIVE PROP3",inspect_only=true},
    {id="accept",text="ACCEPT"},{id="decline",text="DECLINE"},
},on_cursor_change=function(row) reviewed[#reviewed+1]=row.id end,
on_confirm=function(id) decision=id end}))
Menu.tick(.3)
press("review","Confirm")
Menu.tick(.3)
assert(decision==nil and reviewed[1]=="get")
press("review","Move Down")
press("review","Confirm")
Menu.tick(.3)
assert(decision==nil and reviewed[2]=="give")
press("review","Move Down")
press("review","Confirm")
Menu.tick(.3)
assert(decision=="accept")
assert(next(objects)==nil and next(sprites)==nil)
print("Offer inspection mock test passed")

-- Live large-menu refresh must retain cursor and not reallocate the panel.
local rows_live={{id="name",text="PLAYER ONE",right="HOST",enabled=false,info=true},
    {id="ready",text="SET READY"},{id="exit",text="EXIT"}}
local count=0
assert(Menu.open("live",{title="TABLE 1",large=true,live=true,rows=rows_live,
    on_confirm=function(id) picked=id; count=count+1 end}))
Menu.tick(.3)
press("live","Confirm")
eq(picked,"ready")
eq(count,1)
assert(next(sprites))
assert(Menu.set_rows("live",{{id="name",text="PLAYER TWO",right="READY",enabled=false},
    {id="ready",text="SET NOT READY"},{id="exit",text="EXIT"}}))
Menu.tick(.2)
press("live","Confirm")
eq(picked,"ready")
eq(count,2)
assert(Menu.set_rows("live",{{id="name",text="PLAYER TWO",right="WAIT",enabled=false},
    {id="ready",text="SET READY",enabled=false},{id="exit",text="EXIT"}}))
Menu.tick(.2)
press("live","Confirm")
eq(picked,"exit")
Menu.close("live",false)
eq(next(objects),nil)
eq(next(sprites),nil)
print("Live menu mock tests passed")

-- Switching between lobby and compact confirmation/turn menus for the
-- SAME player must never bind a new texture to an old panel sprite ID.
local function verify_panel(large)
    assert(Menu.open("switch",{title="TEST",large=large,
        rows={{id="exit",text="EXIT"}}}))
    local expected="monopoly_menu_panel_"..(large and "large" or "small")
    local other="monopoly_menu_panel_"..(large and "small" or "large")
    eq(objects["switch:"..expected.."_obj"],expected)
    eq(objects["switch:"..other.."_obj"],nil)
    eq(texture_history["switch:"..expected],
        large and "/server/assets/ui/menu1.png" or "/server/assets/ui/menu2.png")
end
verify_panel(true)
verify_panel(false)
verify_panel(true)
Menu.close("switch",false)
verify_panel(false)
Menu.close("switch",false)
eq(next(objects),nil)
eq(next(sprites),nil)
print("Panel texture switch mock tests passed")

-- Compact amount selector: horizontal input changes the value without
-- changing the Confirm/Back cursor; closed menus ignore later input.
local amount, horizontal_calls, choice=50,0,nil
local function cash_rows()
    return {{id="amount",text="AMOUNT "..amount.."Z",enabled=false,info=true},
        {id="max",text="MAX 150Z",enabled=false,info=true},
        {id="confirm",text="CONFIRM"},{id="back",text="BACK"}}
end
assert(Menu.open("cash",{title="L R CHANGE ZENNY",large=false,live=true,
    rows=cash_rows(),on_horizontal=function(dir)
        horizontal_calls=horizontal_calls+1
        amount=math.max(50,math.min(150,amount+dir*50))
        assert(Menu.set_rows("cash",cash_rows()))
    end,on_confirm=function(id) choice=id end}))
press("cash","UI Right") -- initial arm
eq(amount,50)
Menu.tick(.3)
press("cash","Move Right")
eq(amount,100)
press("cash","UI Right")
eq(amount,150)
press("cash","Move Right")
eq(amount,150)
press("cash","Move Down") -- Back
press("cash","UI Left")
eq(amount,100)
press("cash","Confirm")
eq(choice,"back")
Menu.tick(.2)
press("cash","Move Up") -- Confirm
press("cash","Move Left")
eq(amount,50)
press("cash","UI Left")
eq(amount,50)
press("cash","UI Right",2) -- held event is not a second press
eq(amount,50)
press("cash","Confirm")
eq(choice,"confirm")
Menu.close("cash",false)
press("cash","Move Right")
eq(amount,50)
eq(horizontal_calls,6)
eq(next(objects),nil)
eq(next(sprites),nil)
print("Horizontal amount selector mock tests passed")

-- Initial selection is independent from the timeout default.
local answer
assert(Menu.open("purchase",{title="BUY",initial_id=1,rows={
    {id=0,text="NO"},{id=1,text="YES"}},
    on_confirm=function(id) answer=id end}))
Menu.tick(.3)
local before=#sounds
press("purchase","Confirm")
Menu.tick(.2)
eq(answer,1)
eq(#sounds,before+1)
eq(sounds[#sounds].path,"/server/assets/sfx/card_choose.ogg")
assert(Menu.open("sounds",{title="TEST",rows={{id="one",text="ONE"},{id="back",text="BACK"}},
    on_confirm=function() end,on_cancel=function() end}))
Menu.tick(.3)
before=#sounds
press("sounds","Move Down")
eq(#sounds,before+1)
eq(sounds[#sounds].path,"/server/assets/sfx/card_select.ogg")
press("sounds","Confirm")
Menu.tick(.2)
eq(sounds[#sounds].path,"/server/assets/sfx/card_cancel.ogg")
eq(next(objects),nil)
eq(next(sprites),nil)
print("Initial selection and UI sound mock tests passed")

-- Disconnect after Confirm was pressed but before its delayed callback:
-- restore the cursor under the new session ID, never execute the old press.
local resumed=0
local reconnect_owner={player_id="old",seat=1}
assert(Menu.open("old",{title="BUY",font_owner=reconnect_owner,initial_id=1,
    rows={{id=0,text="NO"},{id=1,text="YES"}},
    on_confirm=function(choice) assert(choice==1); resumed=resumed+1 end}))
Menu.tick(.3)
press("old","Confirm")
local saved=assert(Menu.suspend("old",true))
Font.clear(reconnect_owner,true)
Menu.tick(1)
assert(resumed==0)
-- Simulate the engine removing the old client's native sprite resources.
for k in pairs(objects) do if k:sub(1,4)=="old:" then objects[k]=nil end end
for k in pairs(sprites) do if k:sub(1,4)=="old:" then sprites[k]=nil end end
reconnect_owner.player_id="new"
assert(Menu.resume("new",saved))
Menu.tick(.3)
press("old","Confirm")
Menu.tick(.2)
assert(resumed==0)
press("new","Confirm")
Menu.tick(.2)
assert(resumed==1)
Font.clear(reconnect_owner,false)
assert(next(objects)==nil and next(sprites)==nil)
print("Menu suspend and new session mock test passed")
