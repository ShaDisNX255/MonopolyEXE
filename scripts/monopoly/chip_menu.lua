local Dialog=require("scripts/monopoly/timed_dialog")
-- Native chip aim menu. Preview and actual targeting share chips.plan().
local B=require("scripts/monopoly/chips")
local P=require("scripts/monopoly/attack_preview")
local C=require("scripts/monopoly/config")
local Menu=require("scripts/monopoly/menu")
local Inventory=require("scripts/monopoly/inventory")
local M={}
local function aim(ctx,chip)
    local g,p=ctx.g,ctx.p
    if not ctx.valid() or not B.can_use(p,chip) then return end
    local info=C.chips[chip]
    local function reset()
        P.clear(g)
        if ctx.valid() then Net.track_with_player_camera(p.player_id,p.bot_id) end
    end
    local function back()
        reset()
        if ctx.valid() then ctx.back() end
    end
    local function notice(text)
        Dialog.notice(g,p,"BATTLE CHIP",text,function()
            if ctx.valid() then back() end
        end)
    end
    if info.utility=="reroll" then notice("FULLCUST IS USED AFTER YOUR DICE ROLL."); return end
    if info.utility=="steal" then notice("AREASTEAL IS USED WHEN LANDING ON AN OPPONENT'S PROPERTY."); return end
    local rows={}
    if info.range then
        for _,dir in ipairs(B.aims(p,chip)) do
            local plan=B.plan(g,p,chip,dir)
            local label=info.range=="bomb" and "3 AHEAD" or
                (info.range=="row" and #B.aims(p,chip)==1 and "WHOLE ROW" or
                (dir==1 and "FORWARD" or "BACKWARD"))
            rows[#rows+1]={id=dir,text=label.." "..#plan.targets.." TARGETS",
                tint=#plan.targets==0 and {r=155,g=42,b=42,color_mode=2} or nil}
        end
    else rows[1]={id=1,text="ACTIVATE"} end
    rows[#rows+1]={id="back",text="BACK"}
    local function preview(row)
        if not ctx.valid() then return end
        if row.id=="back" then reset(); return end
        if not info.range then return end
        local plan=B.plan(g,p,chip,row.id)
        P.show(g,p,ctx.spaces,plan)
        -- Include all marked tiles when choosing the camera midpoint.
        local origin=ctx.spaces[p.position]
        local minx,maxx,miny,maxy=origin.x,origin.x,origin.y,origin.y
        for _,space in ipairs(plan.path) do
            local point=ctx.spaces[space]
            minx,maxx=math.min(minx,point.x),math.max(maxx,point.x)
            miny,maxy=math.min(miny,point.y),math.max(maxy,point.y)
        end
        Net.track_with_player_camera(p.player_id)
        Net.move_player_camera(p.player_id,(minx+maxx)/2,(miny+maxy)/2,origin.z,0)
    end
    local function confirm(dir)
        if not ctx.valid() then return end
        if dir=="back" then back(); return end
        local plan=info.range and B.plan(g,p,chip,dir)
        local question="USE "..chip:upper().."?"
        if plan and #plan.targets==0 then question="NO TARGETS! USE "..chip:upper().." ANYWAY?"
        elseif info.shield and p.shield then question="REPLACE CURRENT DEFENSE WITH "..chip:upper().."?" end
        Dialog.ask(g,p,chip:upper(),question,C.confirm_seconds,function(response)
            if not ctx.valid() then return end
            if response~=1 then back(); return end
            reset()
            ctx.use(chip,dir)
        end,nil,plan and #plan.targets==0 and
            {info_tint={r=155,g=42,b=42,color_mode=2}} or nil)
    end
    local opened=Menu.open(p.player_id,{title=chip:upper(),rows=rows,font_owner=p,
        property_preview=not not info.range,on_cursor_change=preview,
        on_confirm=confirm,on_cancel=back})
    if not opened then back() end
end
function M.open(ctx)
    if not ctx.valid() then return end
    local function browse()
        if not ctx.valid() then return end
        Inventory.open(ctx,function(chip)
            local selected={}
            for k,v in pairs(ctx) do selected[k]=v end
            selected.back=browse
            aim(selected,chip)
        end)
    end
    browse()
end
return M
