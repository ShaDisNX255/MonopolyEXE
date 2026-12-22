local Dialog=require("scripts/monopoly/timed_dialog")
-- Turn actions: short, cancellable native menus. The match owns input locks.
local Menu=require("scripts/monopoly/menu")
local Economy=require("scripts/monopoly/economy")
local Config=require("scripts/monopoly/config")
local Visuals=require("scripts/monopoly/visuals")
local A={}
local Boards=require("scripts/monopoly/boards")
local Preview=require("scripts/monopoly/attack_preview")
local Names=require("scripts/monopoly/names")
local function notice(ctx,text)
    if not ctx.valid() then return end
    Dialog.notice(ctx.g,ctx.p,"TURN ACTION",text,function()
        if ctx.valid() then ctx.back() end
    end)
end
-- Camera preview is private to the browsing player. Stop following the virus
-- before moving to a fixed point; the other players keep their normal camera.
local function restore_preview(ctx)
    if not ctx.preview or not ctx.valid() then return end
    Preview.clear(ctx.g)
    Net.track_with_player_camera(ctx.p.player_id,ctx.track_bot_id or ctx.p.bot_id)
    ctx.preview=false
end
local function preview(ctx,row)
    if not ctx.valid() then return end
    local point=row.space and ctx.spaces[row.space]
    if not point then restore_preview(ctx); return end
    ctx.preview=true
    Preview.focus(ctx.g,ctx.p,ctx.spaces,{path={row.space},hit_tiles={[row.space]=true},focus=row.space})
end
function A.restore_preview(ctx)
    restore_preview(ctx)
end
local function select(ctx,title,rows,callback)
    if not ctx.valid() then return end
    local property_list=false
    for _,row in ipairs(rows) do if row.space then property_list=true; break end end
    if not property_list then restore_preview(ctx) end
    rows[#rows+1]={id="back",text="BACK"}
    local opened=Menu.open(ctx.p.player_id,{title=title,rows=rows,font_owner=ctx.p,
        property_preview=property_list,
        on_cursor_change=property_list and function(row) preview(ctx,row) end or nil,
        on_cancel=function() if ctx.valid() then ctx.back() end end,
        on_confirm=function(choice)
            if not ctx.valid() then return end
            if choice=="back" then ctx.back() else callback(choice) end
        end})
    if not opened then notice(ctx,"MENU COULD NOT OPEN!") end
end
local function properties(g,p,with_level)
    local rows={}
    for space=1,Boards.match(g).space_count do
        if g.owners[space]==p then
            local level=g.levels[space] or 0
            local text=Boards.match(g).properties[space].name
            if with_level then text=text.." LV"..level.." "..Economy.rent(g,space).."Z" end
            rows[#rows+1]={id=space,text=text,space=space,
                tint=Config.group_tints[Boards.match(g).properties[space].group]}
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
        if not Economy.has_set(g,p,Boards.match(g).properties[space].group) then
            notice(ctx,"OWN ALL PROPERTIES IN THE COLOR SET TO DEVELOP!"); return
        end
        local cost=Economy.upgrade_cost(space,g)
        if not Economy.can_develop(g,p,space) then notice(ctx,"NOT ENOUGH ZENNY!"); return end
        local npc=level==0 and "MR. PROG" or "NORMAL NAVI"
        Dialog.ask(g,p,"DEVELOP PROPERTY","ADD "..npc.." TO "..Boards.match(g).properties[space].name.." FOR "..cost..
            "Z? NEW RENT "..Boards.match(g).properties[space].rent*Config.development.rent_multiplier[level+1].."Z.",
            Config.confirm_seconds,function(response)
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

local function describe(g,space)
    return space and Boards.match(g).properties[space].name or "NO PROPERTY"
end
-- The recipient sees the offer from their own perspective, not the proposer's.
-- Both property rows are inspectable, but only Accept/Decline submit a decision.
local function review_rows(g,label,space,cash)
    -- Recipient perspective: incoming value green, outgoing value orange.
    local tint=label=="GET" and {r=0,g=100,b=48,color_mode=2}
        or {r=155,g=70,b=0,color_mode=2}
    local text=label
    if space then
        text=text.." "..Boards.match(g).properties[space].name
        if cash>0 then
            local combined=text.." "..cash.."Z"
            if #combined<=20 then text=combined
            else
                -- Keep every cash digit visible. Existing list scroll handles
                -- the additional inspection row, even for long area names.
                return {
                    {id=label,text=text.." LV"..(g.levels[space] or 0),
                        space=space,inspect_only=true,
                        tint=tint},
                    {id=label.."_cash",text=label.." "..cash.."Z",
                        inspect_only=true,tint=tint},
                }
            end
        else text=text.." LV"..(g.levels[space] or 0) end
    else text=text.." "..cash.."Z" end
    return {{id=label,text=text,space=space,inspect_only=true,
        tint=tint}}
end
local function offer(ctx,b,t)
    local g,a=ctx.g,ctx.p
    if not ctx.valid() then return end
    if not Economy.valid_trade(g,a,b,t) then notice(ctx,"TRADE IS NO LONGER VALID!"); return end
    local give,want=describe(g,t.give),describe(g,t.want)
    if t.money>0 then give=(t.give and give.." AND " or "")..t.money.."Z"
    elseif t.money<0 then want=(t.want and want.." AND " or "")..(-t.money).."Z" end
    Dialog.ask(g,a,"CONFIRM OFFER","OFFER "..Names.display(b).." "..give.." FOR "..want.."?",
        Config.confirm_seconds,function(response)
        if not ctx.valid() then return end
        if response~=1 then ctx.back(); return end
        if not Economy.valid_trade(g,a,b,t) or not Net.is_player(b.player_id) then
            notice(ctx,"TRADE IS NO LONGER VALID!"); return
        end
        restore_preview(ctx)
        local review={g=g,p=b,spaces=ctx.spaces,track_bot_id=a.bot_id,valid=ctx.valid}
        local decided=false
        g.trade_wait={a=a,b=b}
        Visuals.show_trade_wait(a,b)
        local function resolve(accepted)
            if decided or not ctx.valid() then return end
            decided=true
            g.trade_wait=nil
            restore_preview(review)
            Visuals.show_turn(g,a)
            if not accepted then notice(ctx,"TRADE DECLINED!"); return end
            if not Economy.trade(g,a,b,t) then notice(ctx,"TRADE COULD NOT BE COMPLETED!"); return end
            if t.give then Visuals.claim(g,b,ctx.spaces[t.give],t.give) end
            if t.want then Visuals.claim(g,a,ctx.spaces[t.want],t.want) end
            Visuals.update_money(a); Visuals.update_money(b)
            print("[MonopolyEXE] Trade P"..a.seat.." -> P"..b.seat..
                " give "..tostring(t.give).." want "..tostring(t.want).." money "..t.money)
            notice(ctx,"TRADE ACCEPTED!")
        end
        local rows=review_rows(g,"GET",t.give,math.max(0,t.money))
        table.insert(rows,1,{id="sender",text="FROM "..Names.short(a,15),enabled=false,info=true})
        for _,row in ipairs(review_rows(g,"GIVE",t.want,math.max(0,-t.money))) do
            rows[#rows+1]=row
        end
        rows[#rows+1]={id="accept",text="ACCEPT",tint={r=0,g=100,b=48,color_mode=2}}
        rows[#rows+1]={id="decline",text="DECLINE",tint={r=155,g=35,b=35,color_mode=2}}
        Dialog.open(g,b,{
            title="TRADE OFFER",font_owner=b,property_preview=true,
            rows=rows,on_cursor_change=function(row) preview(review,row) end,
        },Config.trade_seconds,"decline",function(choice) resolve(choice=="accept") end)
    end)
end

local function cash(ctx,b,t,sign)
    if not ctx.valid() then return end
    local payer=sign==1 and ctx.p or b
    if payer.money<50 then notice(ctx,"NOT ENOUGH ZENNY FOR THIS TRADE!"); return end
    local amount=50
    local max=math.floor(payer.money/50)*50
    local function rows()
        return {
            {id="amount",text="AMOUNT "..amount.."Z",info=true,enabled=false},
            {id="max",text="MAX "..max.."Z",info=true,enabled=false},
            {id="confirm",text="CONFIRM"},{id="back",text="BACK"},
        }
    end
    -- Horizontal input changes the amount without moving the action cursor.
    -- Keep the same menu allocation and decision deadline as it changes.
    local opened=Menu.open(ctx.p.player_id,{title="L R CHANGE ZENNY",large=false,live=true,
        font_owner=ctx.p,rows=rows(),
        on_horizontal=function(direction)
            if not ctx.valid() then return end
            local next_amount=math.max(50,math.min(max,amount+direction*50))
            if next_amount==amount then return end
            amount=next_amount
            if not Menu.set_rows(ctx.p.player_id,rows()) then ctx.back(); return false end
            return true
        end,
        on_confirm=function(choice)
            if not ctx.valid() then return end
            if choice=="back" then ctx.back()
            elseif choice=="confirm" then
                t.money=amount*sign
                offer(ctx,b,t)
            end
        end,
        on_cancel=function() if ctx.valid() then ctx.back() end end})
    if not opened then ctx.back() end
end
function A.trade(ctx)
    local g,a=ctx.g,ctx.p
    local partners={}
    for _,b in ipairs(g.players) do
        if b~=a then partners[#partners+1]={id=b,text=Names.short(b,20)} end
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

