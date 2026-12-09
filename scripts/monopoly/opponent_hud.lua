-- Compact animated opponent HUD; separate native allocation per seat.
local Font=require("scripts/monopoly/font")
local H={}
local Audience=require("scripts/monopoly/audience")
local COLORS={{r=255,g=91,b=91,color_mode=2},{r=118,g=238,b=86,color_mode=2},
    {r=97,g=167,b=255,color_mode=2},{r=255,g=116,b=191,color_mode=2}}
local MINT={r=158,g=246,b=177,color_mode=2}
local RED={r=255,g=115,b=105,color_mode=2}
local GOLD={r=255,g=213,b=96,color_mode=2}
local DELTA_SECONDS=2
local function safe(fn,...)
    local ok,err=pcall(fn,...)
    if not ok then print("[MonopolyEXE] Opponent HUD: "..tostring(err)) end
    return ok
end
local function erase(viewer,seat,disconnected)
    local rec=viewer.opponent_hud and viewer.opponent_hud[seat]
    if not rec then return end
    if not disconnected and rec.allocated then
        safe(Net.player_erase_sprite,viewer.player_id,rec.id.."_obj")
        safe(Net.player_dealloc_sprite,viewer.player_id,rec.id)
    end
    Font.erase(viewer,"opp_seat_"..seat,disconnected)
    Font.erase(viewer,"opp_cash_"..seat,disconnected)
    Font.erase(viewer,"opp_delta_"..seat,disconnected)
    Font.erase(viewer,"opp_turn_"..seat,disconnected)
    viewer.opponent_hud[seat]=nil
end
function H.clear(viewer,disconnected)
    for seat=1,4 do erase(viewer,seat,disconnected) end
    viewer.opponent_hud=nil
end
function H.refresh(g)
    local now=g.ui_elapsed or 0
    for _,viewer in ipairs(Audience.all(g)) do
        if not viewer.offline and not viewer.result_left and not viewer.forfeit_pending and Net.is_player(viewer.player_id) then
            viewer.opponent_hud=viewer.opponent_hud or {}
            local targets={}
            for _,q in ipairs(g.players) do
                if q~=viewer and not q.disqualified then targets[#targets+1]=q end
            end
            table.sort(targets,function(a,b) return a.seat<b.seat end)
            local used={}
            for i,q in ipairs(targets) do
                local seat=q.seat
                used[seat]=true
                local y=303-(#targets-i)*36
                local rec=viewer.opponent_hud[seat]
                if not rec then
                    local v=q.selected_virus
                    local suffix=v and v.preview_pack=="wave2" and "_wave2" or ""
                    local texture=v and v.preview and ("/server/assets/ui/virus_previews"..suffix..".png") or q.texture
                    local anim=v and v.preview and ("/server/assets/ui/virus_previews"..suffix..".animation") or q.animation
                    local state=v and v.preview or "IDLE_DL"
                    rec={id="monopoly_opp_"..seat,state=state}
                    viewer.opponent_hud[seat]=rec
                    if texture and anim then
                        rec.allocated=safe(Net.player_alloc_sprite,viewer.player_id,rec.id,
                            {texture_path=texture,anim_path=anim,anim_state=state})
                    end
                end
                local moved=rec.y~=y
                if moved then
                    rec.y=y
                    if rec.allocated then safe(Net.player_draw_sprite,viewer.player_id,rec.id,
                        {id=rec.id.."_obj",x=22,y=y,z=11,sx=.85,sy=.85,anim_state=rec.state}) end
                    Font.draw(viewer,"opp_seat_"..seat,"P"..seat,44,y-17,1.25,
                        {tint=COLORS[seat],shadow=true})
                end
                local changed=rec.money~=q.money
                if changed and rec.money~=nil then
                    rec.delta=q.money-rec.money
                    rec.delta_until=now+DELTA_SECONDS
                end
                if changed or moved then
                    Font.draw(viewer,"opp_cash_"..seat,q.money.."Z",68,y-18,1.35,
                        {style="GRADIENT_GREEN",tint=MINT,shadow=true})
                    rec.money=q.money
                end
                if rec.delta and now>=rec.delta_until then
                    rec.delta,rec.delta_until=nil,nil
                    Font.erase(viewer,"opp_delta_"..seat,false)
                elseif rec.delta and (changed or moved) then
                    local value=(rec.delta>0 and "+" or "-")..math.abs(rec.delta).."Z"
                    Font.draw(viewer,"opp_delta_"..seat,value,75,y-4,1,
                        {tint=rec.delta>0 and MINT or RED,shadow=true})
                end
                -- Gold marker alongside the active preview, leaving its
                -- original sprite colors and permanent seat tint intact.
                local active=g.active==q and g.phase~="results" and g.phase~="ending"
                if moved or rec.active~=active then
                    rec.active=active
                    if active then
                        Font.draw(viewer,"opp_turn_"..seat,"TURN",44,y-4,.85,
                            {tint=GOLD,shadow=true})
                    else Font.erase(viewer,"opp_turn_"..seat,false) end
                end
            end
            for seat=1,4 do if not used[seat] then erase(viewer,seat,false) end end
        end
    end
end
return H
