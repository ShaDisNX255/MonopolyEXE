-- Reuse shop profile without price; select by slot, not chip ID.
local C=require("scripts/monopoly/config")
local B=require("scripts/monopoly/chips")
local Menu=require("scripts/monopoly/menu")
local Dialog=require("scripts/monopoly/timed_dialog")
local I={}
local descriptions={}
for _,entry in ipairs(C.shop_stock) do descriptions[entry.chip]=entry.lines end
function I.spec(p,title,replace,new_chip)
    local rows={}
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
            local lines={}
            for _,line in ipairs(descriptions[chip] or {}) do lines[#lines+1]=line end
            if replace then
                lines[#lines+1]=chip==new_chip and "SAME CHIP" or "REPLACE THIS"
            elseif p.chip_used then lines[#lines+1]="USED THIS TURN"
            elseif C.chips[chip].utility=="steal" then lines[#lines+1]="ON LANDING"
            elseif C.chips[chip].utility=="reroll" then lines[#lines+1]="AFTER ROLL" end
            return {title=chip,texture="/server/assets/chips/previews/"..chip..".png",lines=lines}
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
function I.replace(g,p,chip,seconds,callback)
    return Dialog.open(g,p,I.spec(p,"NEW "..chip,true,chip),seconds,"back",callback)
end
return I
