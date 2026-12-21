-- Compact animated opponent HUD; separate native allocation per seat.
local Font=require("scripts/monopoly/font")
local H={}
local Audience=require("scripts/monopoly/audience")
local Boards=require("scripts/monopoly/boards")
local MINT={r=158,g=246,b=177,color_mode=2}
local RED={r=255,g=115,b=105,color_mode=2}
local GOLD={r=255,g=213,b=96,color_mode=2}
local DELTA_SECONDS=2
local function safe(fn,...)
    local ok,result=pcall(fn,...)
    if not ok or result==false then
        print("[MonopolyEXE] Opponent HUD: "..tostring(result))
        return false
    end
    return true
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
    for seat in pairs(viewer.opponent_hud or {}) do erase(viewer,seat,disconnected) end
    viewer.opponent_hud=nil
end
-- The client can retain sprite ID bindings even after deallocation.
-- Match the selector's stable texture/animation strategy, also including
-- state so a seat never inherits another virus's initial animation.
local function preview_spec(q)
    local v=q.selected_virus
    if v and v.preview then
        local suffix=v.preview_pack=="wave2" and "_wave2" or ""
        return "atlas"..suffix.."_"..v.preview,
            "/server/assets/ui/virus_previews"..suffix..".png",
            "/server/assets/ui/virus_previews"..suffix..".animation",v.preview
    end
    if not q.texture or not q.animation then return end
    -- Escape separators as well as punctuation so no two paths alias.
    local function key(path)
        return (path:gsub("[^A-Za-z0-9]",function(ch)
            return string.format("_%02x",string.byte(ch))
        end))
    end
    return "ow_"..key(q.texture).."__"..key(q.animation),q.texture,q.animation,"IDLE_DL"
end
local function draw_preview(viewer,rec,y,scale,now)
    if rec.drawn_y==y and rec.drawn_scale==scale then return end
    if rec.retry_at and now<rec.retry_at then return end
    if not rec.allocated then
        local ready=true
        if Net.provide_asset_for_player then
            ready=safe(Net.provide_asset_for_player,viewer.player_id,rec.texture)
                and safe(Net.provide_asset_for_player,viewer.player_id,rec.anim)
        end
        if ready then
            rec.allocated=safe(Net.player_alloc_sprite,viewer.player_id,rec.id,
                {texture_path=rec.texture,anim_path=rec.anim,anim_state=rec.state})
        end
    end
    if rec.allocated and safe(Net.player_draw_sprite,viewer.player_id,rec.id,
        {id=rec.id.."_obj",x=22,y=y,z=11,sx=scale,sy=scale,anim_state=rec.state}) then
        rec.drawn_y,rec.drawn_scale=y,scale
        rec.retry_at=nil
    else rec.retry_at=now+1 end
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
            local compact=#g.players>4
            local spacing=compact and 29 or 36
            local preview_scale=compact and .70 or .85
            local seat_scale=compact and 1.05 or 1.25
            local cash_scale=compact and 1.15 or 1.35
            local delta_scale=compact and .85 or 1
            for i,q in ipairs(targets) do
                local seat=q.seat
                used[seat]=true
                local y=303-(#targets-i)*spacing
                local key,texture,anim,state=preview_spec(q)
                local rec=viewer.opponent_hud[seat]
                if rec and rec.preview_key~=key then
                    erase(viewer,seat,false)
                    rec=nil
                end
                if not rec then
                    rec={id="monopoly_opp_"..seat.."_"..(key or "pending"),
                        preview_key=key,texture=texture,anim=anim,state=state}
                    viewer.opponent_hud[seat]=rec
                end
                if key then draw_preview(viewer,rec,y,preview_scale,now) end
                local moved=rec.y~=y or rec.compact~=compact
                if moved then
                    rec.y,rec.compact=y,compact
                    Font.draw(viewer,"opp_seat_"..seat,"P"..seat,44,y-17,seat_scale,
                        {tint=Boards.match(g).colors[seat].tint,shadow=true})
                end
                local changed=rec.money~=q.money
                if changed and rec.money~=nil then
                    rec.delta=q.money-rec.money
                    rec.delta_until=now+DELTA_SECONDS
                end
                if changed or moved then
                    Font.draw(viewer,"opp_cash_"..seat,q.money.."Z",68,y-18,cash_scale,
                        {style="GRADIENT_GREEN",tint=MINT,shadow=true})
                    rec.money=q.money
                end
                if rec.delta and now>=rec.delta_until then
                    rec.delta,rec.delta_until=nil,nil
                    Font.erase(viewer,"opp_delta_"..seat,false)
                elseif rec.delta and (changed or moved) then
                    local value=(rec.delta>0 and "+" or "-")..math.abs(rec.delta).."Z"
                    Font.draw(viewer,"opp_delta_"..seat,value,75,y-4,delta_scale,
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
            for seat in pairs(viewer.opponent_hud) do if not used[seat] then erase(viewer,seat,false) end end
        end
    end
end
return H
