-- Rank-based stock at both shops; Higsby's occasionally has rare offers.
local C=require("scripts/monopoly/config")
local E=require("scripts/monopoly/economy")
local Chips=require("scripts/monopoly/chips")
local Boards=require("scripts/monopoly/boards")
local S={}
local GREEN={r=0,g=100,b=48,color_mode=2}
local RED={r=155,g=42,b=42,color_mode=2}
local function price_tint(p,entry)
    return p.money>=entry.price and GREEN or RED
end
local function catalog(board)
    return (board or Boards.classic).expanded_chips and C.table2_shop_stock or C.shop_stock
end
local function stock_for(g,space)
    local board=Boards.match(g)
    if not board.expanded_chips then return C.shop_stock end
    local kind=space==board.higsby_space and "damage" or "utility"
    local rows={}
    for _,entry in ipairs(catalog(board)) do
        if entry.shop==kind or entry.shop=="both" then rows[#rows+1]=entry end
    end
    return rows
end
function S.preload(id,board)
    for _,entry in ipairs(catalog(board)) do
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
function S.stock(g,p,space)
    local tier=stock_tier(g,p)
    local rows={}
    for _,entry in ipairs(stock_for(g,space or p.position)) do
        if entry.tier<=tier then rows[#rows+1]=entry end
    end
    return rows
end
-- Build a single visit's inventory. No RNG is used by Aster Land.
-- The baseline tier is unchanged, including ties for first place.
function S.visit_stock(g,p,space,random)
    local rows=S.stock(g,p,space)
    local board=Boards.match(g)
    if space~=(board.higsby_space or C.higsby_space) then return rows end
    local entries=stock_for(g,space)
    local rng=random or math.random
    if rng(1,C.higsby_special_chance)~=1 then return rows end
    local tier=stock_tier(g,p)
    local pool={}
    for _,entry in ipairs(entries) do
        if entry.tier>0 then pool[#pool+1]=entry end
    end
    local count=math.min(#pool,rng(1,C.higsby_special_max))
    local featured={}
    for _=1,count do
        local entry=table.remove(pool,rng(1,#pool))
        featured[entry.chip]=true
    end
    -- Replace any already-available featured chip rather than duplicating it.
    -- Never mutate the shared config, so a discount cannot leak to another visit.
    rows={}
    for _,entry in ipairs(entries) do
        if entry.tier<=tier or featured[entry.chip] then
            if featured[entry.chip] and tier>0 then
                local copy={}
                for k,v in pairs(entry) do copy[k]=v end
                copy.price=math.max(50,entry.price-C.higsby_trailing_discount)
                rows[#rows+1]=copy
            else rows[#rows+1]=entry end
        end
    end
    return rows
end
function S.buy(g,p,entry,visit_stock,slot)
    if p.money<entry.price or not Chips.can_store(p,entry.chip,slot) then return false end
    local found=false
    -- The visit snapshot is server-owned and retained through confirmation,
    -- cancellation and reconnect. Never reroll a special when validating a buy.
    for _,allowed in ipairs(visit_stock or S.stock(g,p)) do
        if allowed==entry then found=true; break end
    end
    if not found then return false end
    if not Chips.store(p,entry.chip,slot) then return false end
    p.money=p.money-entry.price
    return true
end
function S.open(g,p,valid,finish,viewer)
    local Dialog=require("scripts/monopoly/timed_dialog")
    local V=require("scripts/monopoly/visuals")
    local Inventory=require("scripts/monopoly/inventory")
    viewer=viewer or p
    local title=assert(Boards.match(g).shop_spaces[p.position],"Not a shop space")
    local stock=S.visit_stock(g,p,p.position)
    local by_id,rows={},{}
    for _,entry in ipairs(stock) do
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
        if p.money<entry.price then lines[#lines+1]="NOT ENOUGH Z"
        elseif not Chips.has_room(p) then lines[#lines+1]="INVENTORY FULL" end
        local profile=Inventory.profile(p,entry.chip)
        profile.lines,profile.price,profile.price_tint=lines,entry.price,price_tint(p,entry)
        return profile
    end
    local browse
    browse=function(seconds,initial)
        if not valid() then return end
        if seconds<=0 then finish(); return end
        local token
        token=Dialog.open(g,viewer,{title=title,large=true,rows=rows,initial_id=initial,
            profile=profile,font_owner=viewer},seconds,"exit",function(choice)
            if not valid() then return end
            if choice=="exit" then finish(); return end
            local entry=by_id[choice]
            local left=token and token.remaining or 0
            if not entry or left<=0 then finish(); return end
            if p.money<entry.price then
                browse(left,choice); return
            end
            local function confirm_purchase(seconds,slot)
                if not valid() then return end
                if seconds<=0 then finish(); return end
                local question="BUY "..entry.chip.." FOR "..entry.price.."Z?"
                if slot then question=question.." REPLACE "..Chips.inventory(p)[slot].."?" end
                local confirm
                confirm=Dialog.ask(g,viewer,"BUY CHIP",question,seconds,function(answer)
                    if not valid() then return end
                    if answer==1 and S.buy(g,p,entry,stock,slot) then
                        if viewer==p then V.update_money(p); V.show_chip(p) end
                        print("[MonopolyEXE] "..p.name.." bought chip "..entry.chip.." for "..entry.price.."Z")
                        finish()
                    else browse(confirm and confirm.remaining or 0,choice) end
                end)
            end
            if Chips.has_room(p) then confirm_purchase(left)
            else
                local replace
                replace=Inventory.replace(g,p,entry.chip,left,function(slot)
                    if not valid() then return end
                    local remaining=replace and replace.remaining or 0
                    if remaining<=0 then finish()
                    elseif Chips.can_store(p,entry.chip,slot) then confirm_purchase(remaining,slot)
                    else browse(remaining,choice) end
                end,viewer)
            end
        end)
    end
    browse(C.shop_seconds)
end
return S

