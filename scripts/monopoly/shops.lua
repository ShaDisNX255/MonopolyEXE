-- Same corner shop inventory rules everywhere; placement by net worth.
local C=require("scripts/monopoly/config")
local E=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local S={}
local GREEN={r=0,g=100,b=48,color_mode=2}
local RED={r=155,g=42,b=42,color_mode=2}
local function price_tint(p,entry)
    return p.money>=entry.price and GREEN or RED
end
function S.preload(id)
    for _,entry in ipairs(C.shop_stock) do
        local path="/server/assets/chips/previews/"..entry.chip..".png"
        local ok,err=pcall(Net.provide_asset_for_player,id,path)
        if not ok then print("[MonopolyEXE] Chip preview preload: "..tostring(err)) end
    end
end
local function stock_tier(g,p)
    local worth=E.net_worth(g,p)
    local ahead,behind=false,false
    for _,q in ipairs(g.players) do
        if q~=p and not q.bankrupt and not q.disqualified then
            local w=E.net_worth(g,q)
            if w>worth then ahead=true elseif w<worth then behind=true end
        end
    end
    if not ahead then return 0 end
    return behind and 1 or 2
end
function S.stock(g,p)
    local tier=stock_tier(g,p)
    local rows={}
    for _,entry in ipairs(C.shop_stock) do
        if entry.tier<=tier then rows[#rows+1]=entry end
    end
    return rows
end
function S.buy(g,p,entry)
    if p.bankrupt or p.disqualified or p.money<entry.price or p.chip==entry.chip
        or not Chips.can_receive(p) then return false end
    local found=false
    for _,allowed in ipairs(S.stock(g,p)) do if allowed==entry then found=true; break end end
    if not found then return false end
    p.money=p.money-entry.price
    p.chip=entry.chip
    return true
end
function S.open(g,p,valid,finish)
    local Dialog=require("scripts/monopoly/timed_dialog")
    local V=require("scripts/monopoly/visuals")
    local by_id,rows={},{}
    for _,entry in ipairs(S.stock(g,p)) do
        by_id[entry.chip]=entry
        rows[#rows+1]={id=entry.chip,text=entry.chip,right=entry.price.."Z",
            right_tint=price_tint(p,entry)}
    end
    rows[#rows+1]={id="exit",text="EXIT"}
    local function profile(row)
        local entry=by_id[row.id]
        if not entry then return end
        local lines={}
        for _,line in ipairs(entry.lines) do lines[#lines+1]=line end
        if p.chip==entry.chip then lines[#lines+1]="ALREADY OWNED"
        elseif p.money<entry.price then lines[#lines+1]="NOT ENOUGH Z"
        elseif p.chip then lines[#lines+1]="REPLACES CHIP" end
        return {title=entry.chip,texture="/server/assets/chips/previews/"..entry.chip..".png",
            lines=lines,price=entry.price,price_tint=price_tint(p,entry)}
    end
    local browse
    browse=function(seconds,initial)
        if not valid() then return end
        if seconds<=0 then finish(); return end
        local token
        token=Dialog.open(g,p,{title="CHIP SHOP",large=true,rows=rows,initial_id=initial,
            profile=profile,font_owner=p},seconds,"exit",function(choice)
            if not valid() then return end
            if choice=="exit" then finish(); return end
            local entry=by_id[choice]
            local left=token and token.remaining or 0
            if not entry or left<=0 then finish(); return end
            if p.money<entry.price or p.chip==entry.chip or not Chips.can_receive(p) then
                browse(left,choice); return
            end
            local confirm
            local question="BUY "..entry.chip.." FOR "..entry.price.."Z?"
            if p.chip then question=question.." REPLACE "..p.chip.."?" end
            confirm=Dialog.ask(g,p,"BUY CHIP",question,left,function(answer)
                if not valid() then return end
                if answer==1 and S.buy(g,p,entry) then
                    V.update_money(p); V.show_chip(p)
                    print("[MonopolyEXE] P"..p.seat.." bought chip "..entry.chip.." for "..entry.price.."Z")
                    finish()
                else browse(confirm and confirm.remaining or 0,choice) end
            end)
        end)
    end
    if not Chips.can_receive(p) then
        Dialog.notice(g,p,"CHIP SHOP","INVIS PREVENTS YOU FROM RECEIVING CHIPS!",finish)
    else browse(C.shop_seconds) end
end
return S
