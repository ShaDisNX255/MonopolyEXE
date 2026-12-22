-- Lobby row model, adapted from WCity tournament menu's status/action rows.
-- No net-games or Displayer dependency. All data comes from the match lobby.
local L={}
local Boards=require("scripts/monopoly/boards")
local Rounds=require("scripts/monopoly/rounds")
local GREEN={r=0,g=105,b=35,color_mode=2}
local GOLD={r=135,g=91,b=0,color_mode=2}
local GRAY={r=95,g=100,b=108,color_mode=2}
local RED={r=155,g=42,b=42,color_mode=2}
local BLUE={r=18,g=42,b=100,color_mode=2}
function L.name(name)
    -- The current atlas renderer supports uppercase ASCII letters/digits.
    return tostring(name or "PLAYER"):upper():gsub("[^A-Z0-9 ]"," "):sub(1,16)
end
function L.rows(l,id,minimum,maximum,rounds,busy,match,watch)
    if busy and match then
        local rows={{id="board",text=Boards.match(match).label,enabled=false,info=true}}
        for seat=1,maximum do
            local p
            for _,q in ipairs(match.players) do if q.seat==seat then p=q; break end end
            if p then
                rows[#rows+1]={id="seat"..seat,text=L.name(p.name),
                    right=p.offline and "AWAY" or (match.active==p and "TURN" or "P"..seat),
                    enabled=false,info=true,tint=GRAY,right_tint=p.offline and RED or BLUE}
            else
                local eliminated
                for _,q in ipairs(match.eliminated or {}) do
                    if q.seat==seat then eliminated=q; break end
                end
                rows[#rows+1]={id="seat"..seat,text=eliminated and L.name(eliminated.name) or "EMPTY SEAT",
                    right=eliminated and "OUT" or nil,enabled=false,info=true,tint=GRAY,right_tint=RED}
            end
        end
        rows[#rows+1]={id="progress",text=Rounds.progress(match),
            enabled=false,info=true,tint=BLUE}
        rows[#rows+1]={id="busy",text=match.paused and "MATCH PAUSED" or
            (match.phase=="results" and "GAME OVER" or "TABLE IN USE"),enabled=false,info=true}
        if watch then rows[#rows+1]={id="spectate",text="SPECTATE",tint=GREEN} end
        rows[#rows+1]={id="exit",text="EXIT"}
        return rows
    end
    local rows,member,ready={},nil,0
    local host=l and l.host==id
    for i=1,maximum do
        local p=l and l.players[i]
        if p then
            if p.player_id==id then member=p end
            if p.ready then ready=ready+1 end
            local label=p.player_id==l.host and "HOST" or (p.ready and "READY" or "WAIT")
            local name=L.name(p.name)
            if not name:match("%S") then name="PLAYER "..i end
            rows[#rows+1]={id="seat"..i,text=name,right=label,
                enabled=false,info=true,tint=p.player_id==id and BLUE or GRAY,
                right_tint=p.player_id==l.host and GOLD or (p.ready and GREEN or RED)}
        else
            rows[#rows+1]={id="seat"..i,text="OPEN SLOT",right="EMPTY",
                enabled=false,info=true,tint=GRAY,right_tint=GRAY}
        end
    end
    local function add(id,text,enabled,right,tint)
        rows[#rows+1]={id=id,text=text,enabled=enabled,right=right,tint=tint}
    end
    local function add_round_setting(id,editable)
        add(id,"ROUNDS",editable,rounds==Rounds.unlimited and "UNLIMITED" or tostring(rounds))
        -- The round label is short enough to fit a nine-character value.
        rows[#rows].right_max=9
    end
    if busy then
        add("busy","TABLE IN USE",false)
    elseif not l then
        add("host","HOST GAME",true)
    elseif host then
        add("board","BOARD",#l.players<=4,Boards.match(l).label)
        rows[#rows].right_max=7
        add_round_setting("rounds",true)
        local can_start=#l.players>=minimum and ready==#l.players
        add("start",can_start and "START GAME" or
            (#l.players<minimum and ("NEED "..minimum.." PLAYERS") or "WAITING FOR READY"),can_start,nil,can_start and GREEN or nil)
        add("cancel_lobby","CANCEL LOBBY",true,nil,RED)
    elseif member then
        add("ready",member.ready and "SET NOT READY" or "SET READY",true,
            nil,member.ready and GOLD or GREEN)
        add("leave","LEAVE LOBBY",true,nil,RED)
    else
        add("join",#l.players<maximum and "JOIN GAME" or "TABLE FULL",#l.players<maximum)
    end
    if l and not host and not busy then
        add("board_info","BOARD",false,Boards.match(l).label)
        rows[#rows].right_max=7
        add_round_setting("length",false)
    end
    add("exit","EXIT",true)
    return rows
end
function L.signature(rows)
    local parts={}
    for _,row in ipairs(rows) do
        local t,rt=row.tint or {},row.right_tint or {}
        parts[#parts+1]=table.concat({row.id,row.text,row.right or "",
            tostring(row.enabled),tostring(row.right_max),tostring(t.r),tostring(t.g),tostring(t.b),
            tostring(rt.r),tostring(rt.g),tostring(rt.b)},"|")
    end
    return table.concat(parts,"\n")
end
function L.next_round(rounds,options)
    for i,n in ipairs(options) do
        if n==rounds then return options[i%#options+1] end
    end
    return options[1]
end
return L

