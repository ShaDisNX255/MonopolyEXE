-- Turn actions: short, cancellable native menus. The match owns input locks.
local Menu=require("scripts/monopoly/menu")
local Economy=require("scripts/monopoly/economy")
local Config=require("scripts/monopoly/config")
local Visuals=require("scripts/monopoly/visuals")
local A={}
local MUG="/server/assets/prog_mug.png"
local MUG_ANIM="/server/assets/mug.animation"
local function notice(ctx,text)
    if not ctx.valid() then return end
    Async.message_player(ctx.p.player_id,text,MUG,MUG_ANIM).and_then(function()
        if ctx.valid() then ctx.back() end
    end)
end
local function select(ctx,title,rows,callback)
    if not ctx.valid() then return end
    rows[#rows+1]={id="back",text="BACK"}
    local opened=Menu.open(ctx.p.player_id,{title=title,rows=rows,font_owner=ctx.p,
        on_cancel=function() if ctx.valid() then ctx.back() end end,
        on_confirm=function(choice)
            if not ctx.valid() then return end
            if choice=="back" then ctx.back() else callback(choice) end
        end})
    if not opened then notice(ctx,"MENU COULD NOT OPEN!") end
end
local function properties(g,p,with_level)
    local rows={}
    for space=1,20 do
        if g.owners[space]==p then
            local level=g.levels[space] or 0
            local text="PROP "..space
            if with_level then text=text.." LV"..level.." "..Economy.rent(g,space).."Z" end
            rows[#rows+1]={id=space,text=text}
        end
    end
    return rows
end
function A.develop(ctx)
    local g,p=ctx.g,ctx.p
    local rows=properties(g,p,true)
    select(ctx,"YOUR PROPERTIES",rows,function(space)
        local level=g.levels[space] or 0
        if level>=2 then notice(ctx,"THIS PROPERTY IS FULLY DEVELOPED!"); return end
        if not Economy.has_set(g,p,Config.properties[space].group) then
            notice(ctx,"OWN BOTH PROPERTIES IN THE COLOR SET TO DEVELOP!"); return
        end
        local cost=Economy.upgrade_cost(space)
        if not Economy.can_develop(g,p,space) then notice(ctx,"NOT ENOUGH ZENNY!"); return end
        local npc=level==0 and "MR. PROG" or "NORMAL NAVI"
        Async.question_player(p.player_id,"ADD "..npc.." TO PROPERTY "..space.." FOR "..cost..
            "Z? NEW RENT "..Config.properties[space].rent*Config.development.rent_multiplier[level+1].."Z.",
            MUG,MUG_ANIM).and_then(function(response)
            if not ctx.valid() then return end
            if response~=1 then ctx.back(); return end
            if not Economy.can_develop(g,p,space) then notice(ctx,"CANNOT DEVELOP THIS PROPERTY!"); return end
            if not Visuals.develop(g,space,ctx.spaces[space],level+1) then
                notice(ctx,"DEVELOPMENT COULD NOT BE PLACED!"); return
            end
            assert(Economy.develop(g,p,space))
            Visuals.update_money(p)
            print("[MonopolyEXE] P"..p.seat.." developed property "..space.." to level "..g.levels[space])
            notice(ctx,"DEVELOPMENT COMPLETE!")
        end)
    end)
end

local function describe(space)
    return space and ("PROPERTY "..space) or "NO PROPERTY"
end
local function offer(ctx,b,t)
    local g,a=ctx.g,ctx.p
    if not ctx.valid() then return end
    if not Economy.valid_trade(g,a,b,t) then notice(ctx,"TRADE IS NO LONGER VALID!"); return end
    local give,want=describe(t.give),describe(t.want)
    if t.money>0 then give=(t.give and give.." AND " or "")..t.money.."Z"
    elseif t.money<0 then want=(t.want and want.." AND " or "")..(-t.money).."Z" end
    Async.question_player(a.player_id,"OFFER P"..b.seat.." "..give.." FOR "..want.."?",
        MUG,MUG_ANIM).and_then(function(response)
        if not ctx.valid() then return end
        if response~=1 then ctx.back(); return end
        if not Economy.valid_trade(g,a,b,t) or not Net.is_player(b.player_id) then
            notice(ctx,"TRADE IS NO LONGER VALID!"); return
        end
        Async.question_player(b.player_id,"P"..a.seat.." OFFERS "..give.." FOR YOUR "..want..
            ". ACCEPT?",MUG,MUG_ANIM).and_then(function(accepted)
            if not ctx.valid() then return end
            if accepted~=1 then notice(ctx,"TRADE DECLINED!"); return end
            if not Economy.trade(g,a,b,t) then notice(ctx,"TRADE COULD NOT BE COMPLETED!"); return end
            if t.give then Visuals.claim(g,b,ctx.spaces[t.give],t.give) end
            if t.want then Visuals.claim(g,a,ctx.spaces[t.want],t.want) end
            Visuals.update_money(a); Visuals.update_money(b)
            print("[MonopolyEXE] Trade P"..a.seat.." -> P"..b.seat..
                " give "..tostring(t.give).." want "..tostring(t.want).." money "..t.money)
            notice(ctx,"TRADE ACCEPTED!")
        end)
    end)
end

local function cash(ctx,b,t,sign)
    if not ctx.valid() then return end
    local payer=sign==1 and ctx.p or b
    if payer.money<50 then notice(ctx,"NOT ENOUGH ZENNY FOR THIS TRADE!"); return end
    Async.message_player(ctx.p.player_id,"ENTER ZENNY IN MULTIPLES OF 50. MAX "..payer.money.."Z.",
        MUG,MUG_ANIM).and_then(function(response)
        if not ctx.valid() then return end
        if response==nil then ctx.back(); return end
        Async.prompt_player(ctx.p.player_id,8,"50").and_then(function(value)
            if not ctx.valid() then return end
            local n=type(value)=="string" and value:match("^%d+$") and tonumber(value)
            if not n or n<50 or n%50~=0 or n>payer.money then notice(ctx,"INVALID ZENNY AMOUNT!"); return end
            t.money=n*sign
            offer(ctx,b,t)
        end)
    end)
end
function A.trade(ctx)
    local g,a=ctx.g,ctx.p
    local partners={}
    for _,b in ipairs(g.players) do
        if b~=a then partners[#partners+1]={id=b,text="PLAYER "..b.seat} end
    end
    select(ctx,"TRADE WITH",partners,function(b)
        select(ctx,"TRADE TYPE",{
            {id="buy",text="BUY PROPERTY"},{id="sell",text="SELL PROPERTY"},
            {id="swap",text="SWAP PROPERTIES"},
        },function(kind)
            if kind=="buy" then
                select(ctx,"BUY WHICH PROP",properties(g,b,true),function(space)
                    cash(ctx,b,{want=space},1)
                end)
            elseif kind=="sell" then
                select(ctx,"SELL WHICH PROP",properties(g,a,true),function(space)
                    cash(ctx,b,{give=space},-1)
                end)
            else
                select(ctx,"OFFER PROPERTY",properties(g,a,true),function(give)
                    select(ctx,"REQUEST PROPERTY",properties(g,b,true),function(want)
                        local t={give=give,want=want,money=0}
                        select(ctx,"ADD ZENNY",{
                            {id=0,text="NO ZENNY"},{id=1,text="I PAY ZENNY"},{id=-1,text="THEY PAY ZENNY"}
                        },function(sign)
                            if sign==0 then offer(ctx,b,t) else cash(ctx,b,t,sign) end
                        end)
                    end)
                end)
            end
        end)
    end)
end
return A
