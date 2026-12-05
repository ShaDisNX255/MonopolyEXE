-- Run manually from the repository root: lua reference/menu_test.lua
-- Mock the native calls; engine integration still needs real client testing.
local handlers, sprites, objects = {}, {}, {}
local function key(id,name) return id .. ":" .. name end
Net = {
    on=function(_,name,fn) handlers[name]=fn end,
    provide_asset_for_player=function() end,
    player_alloc_sprite=function(id,name) sprites[key(id,name)]=true end,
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
