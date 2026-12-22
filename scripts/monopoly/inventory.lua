-- Reuse shop profile without price; select by slot, not chip ID.
local C=require("scripts/monopoly/config")
local B=require("scripts/monopoly/chips")
local Boards=require("scripts/monopoly/boards")
local Menu=require("scripts/monopoly/menu")
local Dialog=require("scripts/monopoly/timed_dialog")
local I={}
local descriptions={}
for _,entry in ipairs(C.shop_stock) do descriptions[entry.chip]=entry.lines end
local expanded_descriptions={}
for _,entry in ipairs(C.table2_shop_stock) do expanded_descriptions[entry.chip]=entry.lines end
local INFO={r=18,g=42,b=100,color_mode=2}
local GREEN={r=0,g=100,b=48,color_mode=2}
local RED={r=155,g=42,b=42,color_mode=2}
function I.profile(p,chip)
    local lines={}
    local desc=Boards.player(p).expanded_chips and expanded_descriptions[chip] or descriptions[chip]
    for _,line in ipairs(desc or {}) do lines[#lines+1]=line end
    local size=C.preview_sizes[chip] or {56,48}
    return {title=chip,texture="/server/assets/chips/previews/"..chip..".png",lines=lines,
        width=size[1],height=size[2]}
end
function I.spec(p,title,replace,new_chip)
    local rows={}
    if replace then
        rows[#rows+1]={id="incoming",text="NEW "..new_chip,enabled=false,info=true,tint=GREEN}
        rows[#rows+1]={id="prompt",text="REPLACE WHICH CHIP",enabled=false,info=true,tint=INFO}
    end
    if p.shield=="invis" then
        rows[#rows+1]={id="invis_active",text="INVIS ACTIVE",enabled=false,info=true}
    end
    for i,chip in ipairs(B.inventory(p)) do
        rows[#rows+1]={id=i,text=chip}
    end
    rows[#rows+1]={id="back",text="BACK"}
    return {title=title,large=true,font_owner=p,rows=rows,profile_back="BACK",
        profile=function(row)
            local chip=B.inventory(p)[row.id]
            if not chip then return end
            local profile=I.profile(p,chip)
            local lines=profile.lines
            if replace then
                lines[#lines+1]=chip==new_chip and "SAME CHIP" or "REPLACE THIS"
            elseif p.chip_used then lines[#lines+1]="USED THIS TURN"
            elseif B.info(p,chip).utility=="steal" then lines[#lines+1]="ON LANDING"
            elseif B.info(p,chip).utility=="reroll" then lines[#lines+1]="AFTER ROLL" end
            return profile
        end}
end
function I.open(ctx,choose)
    local p=ctx.p
    local spec=I.spec(p,"CHIP INVENTORY")
    spec.on_cancel=ctx.back
    spec.on_confirm=function(slot)
        if not ctx.valid() then return end
        local chip=B.inventory(p)[slot]
        if not chip then ctx.back(); return end
        if p.chip_used then
            Dialog.notice(ctx.g,p,"BATTLE CHIP","ONE CHIP PER TURN!",function()
                if ctx.valid() then ctx.back() end
            end)
        else choose(chip) end
    end
    if not Menu.open(p.player_id,spec) then ctx.back() end
end
function I.replace(g,p,chip,seconds,callback,viewer)
    local spec=I.spec(p,"REPLACE CHIP",true,chip)
    spec.font_owner=viewer or p
    return Dialog.open(g,viewer or p,spec,seconds,"back",callback)
end

-- Free rewards reveal the incoming chip before asking for a replacement.
-- Both answers always display the same reward artwork and description.
-- No inventory mutation occurs here: the caller commits a valid slot.
function I.reward_offer(g,p,chip,valid,callback,viewer)
    if not valid() then return end
    local rows={
        {id="found",text="YOU GOT",enabled=false,info=true,tint=INFO},
        {id="incoming",text=chip,enabled=false,info=true,tint=GREEN},
        {id="full",text="INVENTORY FULL",enabled=false,info=true,tint=INFO},
        {id="prompt",text="REPLACE A CHIP",enabled=false,info=true,tint=INFO},
        {id="yes",text="YES",tint=GREEN},
        {id="no",text="NO",tint=RED},
    }
    return Dialog.open(g,viewer or p,{
        title="NEW CHIP",large=true,font_owner=viewer or p,rows=rows,initial_id="no",
        profile=function() return I.profile(p,chip) end,
    },C.reward_offer_seconds,"no",function(choice)
        if not valid() then return end
        if choice~="yes" then callback("back"); return end
        -- Fresh replacement deadline, independent of time spent reading.
        I.replace(g,p,chip,C.reward_replace_seconds,function(slot)
            if not valid() then return end
            if type(slot)=="number" and B.can_store(p,chip,slot) then
                callback(slot)
            else callback("back") end
        end,viewer)
    end)
end
return I

