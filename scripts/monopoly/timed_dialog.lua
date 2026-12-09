-- Dismissible match dialogs and server-tick deadlines. No native textbox
-- or prompt can be left open when the server advances the match.
local Menu=require("scripts/monopoly/menu")
local C=require("scripts/monopoly/config")
local D={}
local INFO={r=18,g=42,b=100,color_mode=2}
local function windows(g)
    g.timed_windows=g.timed_windows or {}
    return g.timed_windows
end
local function resolve(g,p,token,choice)
    local list=windows(g)
    if list[p]~=token then return false end
    -- Retire the exact decision BEFORE invoking a callback or changing money.
    list[p]=nil
    Menu.close(p.player_id,not Net.is_player(p.player_id))
    token.callback(choice)
    return true
end
function D.open(g,p,spec,seconds,default,callback)
    local list=windows(g)
    list[p]=nil
    if g.phase=="question" and g.turn_remaining~=nil and p==g.active and spec.share_turn then
        seconds=nil
    end
    local token={remaining=seconds,default=default,callback=callback}
    list[p]=token
    spec.font_owner=spec.font_owner or p
    spec.on_confirm=function(choice) resolve(g,p,token,choice) end
    spec.on_cancel=function() resolve(g,p,token,default) end
    if not Menu.open(p.player_id,spec) then
        print("[MonopolyEXE] Timed menu could not open; applying default")
        resolve(g,p,token,default)
    end
    return token
end
local function wrap(text)
    -- Existing font supports ASCII uppercase and digits; normalize punctuation
    -- to spaces so words and currency amounts remain legible.
    text=tostring(text):upper():gsub("[^A-Z0-9 _%.%+%-']"," ")
    local rows,line={},""
    for word in text:gmatch("%S+") do
        while #word>20 do
            if #line>0 then rows[#rows+1]=line; line="" end
            rows[#rows+1]=word:sub(1,20); word=word:sub(21)
        end
        if #word>0 then
            if #line>0 and #line+#word+1>20 then rows[#rows+1]=line; line="" end
            line=(#line>0 and line.." " or "")..word
        end
    end
    if #line>0 then rows[#rows+1]=line end
    return rows
end
local function info_rows(lines,first,last,tint)
    local rows={}
    for i=first,last do
        rows[#rows+1]={id="info"..i,text=lines[i],enabled=false,info=true,tint=tint or INFO}
    end
    return rows
end
function D.ask(g,p,title,text,seconds,callback,initial_id,style)
    style=style or {}
    local lines=wrap(text)
    local rows=info_rows(lines,1,#lines,style.info_tint)
    rows[#rows+1]={id=0,text="NO"}
    rows[#rows+1]={id=1,text="YES"}
    return D.open(g,p,{title=title,rows=rows,large=#rows>4,initial_id=initial_id,share_turn=true,title_tint=style.title_tint},seconds,0,callback)
end
function D.notice(g,p,title,text,callback,style)
    style=style or {}
    local lines=wrap(text)
    local function page(first)
        if p.disqualified then callback(); return end
        local last=math.min(#lines,first+6)
        local rows=info_rows(lines,first,last,style.info_tint)
        rows[#rows+1]={id="continue",text="CONTINUE"}
        D.open(g,p,{title=title,rows=rows,large=#rows>4,title_tint=style.title_tint},
            C.notice_seconds,"continue",function()
                if last<#lines then page(last+1) else callback() end
            end)
    end
    page(1)
end
-- Retire a removed observer's pending acknowledgement exactly once.
function D.default_player(g,p)
    local token=windows(g)[p]
    if not token then return end
    windows(g)[p]=nil
    token.callback(token.default)
end
function D.drop_player(g,p)
    windows(g)[p]=nil
end
function D.clear(g,disconnected_id)
    -- Invalidate all callbacks first, including any queued menu Confirm.
    g.timed_windows={}
    for _,p in ipairs(g.players) do
        Menu.close(p.player_id,p.player_id==disconnected_id or not Net.is_player(p.player_id))
    end
end
function D.start_turn(g,seconds,on_expire)
    g.turn_remaining=seconds
    g.turn_expire=on_expire
end
function D.stop_turn(g)
    g.turn_remaining,g.turn_expire=nil,nil
end
local function turn_running(g)
    return g.phase=="question" and g.turn_remaining~=nil and not g.trade_wait
end
function D.remaining(g)
    if turn_running(g) then return math.ceil(math.max(0,g.turn_remaining)) end
    local seconds
    for _,token in pairs(windows(g)) do
        if token.remaining~=nil then
            seconds=seconds and math.min(seconds,token.remaining) or token.remaining
        end
    end
    return seconds and math.ceil(math.max(0,seconds)) or nil
end
function D.tick(g,dt)
    -- Pre-roll budget includes building an offer, but freezes while the
    -- recipient's independent response deadline runs, and during chip effects.
    if turn_running(g) then
        g.turn_remaining=math.max(0,g.turn_remaining-dt)
        if g.turn_remaining<=0 then
            local expire=g.turn_expire
            D.stop_turn(g)
            D.clear(g)
            if expire then expire() end
            return true
        end
    end
    local expired={}
    for p,token in pairs(windows(g)) do
        if token.remaining~=nil then
            token.remaining=math.max(0,token.remaining-dt)
            if token.remaining<=0 then expired[#expired+1]={p=p,token=token} end
        end
    end
    local changed=false
    for _,e in ipairs(expired) do
        if resolve(g,e.p,e.token,e.token.default) then changed=true end
    end
    return changed
end
return D
