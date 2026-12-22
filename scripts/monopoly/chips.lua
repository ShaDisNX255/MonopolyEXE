-- Pure board-chip rules. Attack preview and execution use the same plan.
local C=require("scripts/monopoly/config")
local B={}
local Boards=require("scripts/monopoly/boards")
function B.wrap(n,board) return Boards.wrap(n,board) end
function B.info(p,chip)
    return (Boards.player(p).expanded_chips and C.table2_chips[chip]) or C.chips[chip]
end
function B.catalog(p)
    local catalog={}
    for k,v in pairs(C.chips) do catalog[k]=v end
    if Boards.player(p).expanded_chips then
        for k,v in pairs(C.table2_chips) do catalog[k]=v end
    end
    return catalog
end
local function corner(n,board)
    for _,space in ipairs(board.corners) do if space==n then return true end end
    return false
end
local function side_start(n,dir,board)
    local start=board.corners[1]
    for _,space in ipairs(board.corners) do
        if space<=n then start=space else break end
    end
    if n==start and dir==-1 then
        for _=1,board.space_count-1 do
            start=B.wrap(start-1,board)
            if corner(start,board) then break end
        end
    end
    return start
end
local function occupants(g,p,space)
    local hit={}
    for _,q in ipairs(g.players) do
        if q~=p and not q.bankrupt and not q.disqualified and q.position==space then hit[#hit+1]=q end
    end
    return hit
end
function B.plan(g,p,chip,dir)
    local board=Boards.match(g)
    local info=assert(B.info(p,chip))
    local path,hit,hit_tiles={},{},{}
    local function visit(space)
        path[#path+1]=space
        local targets=occupants(g,p,space)
        if #targets>0 then
            hit_tiles[space]=true
            for _,q in ipairs(targets) do hit[#hit+1]=q end
        end
        return #targets>0
    end
    if info.range=="bomb" then visit(B.wrap(p.position+3,board))
    elseif info.range=="sword" or info.range=="longsword" then
        for n=1,info.range=="sword" and 1 or 2 do visit(B.wrap(p.position+n*dir,board)) end
    elseif info.range=="wide" then
        visit(B.wrap(p.position-1,board));visit(B.wrap(p.position+1,board))
    elseif info.range=="pierce" or info.range=="dash" then
        -- Dash replaces the roll and hits passed spaces, including its
        -- destination. ShockWave penetrates the whole chosen straight line.
        if info.range=="pierce" and #occupants(g,p,p.position)>0 then visit(p.position) end
        local direction=info.range=="dash" and 1 or dir
        for n=1,board.space_count-1 do
            local space=B.wrap(p.position+n*direction,board)
            visit(space)
            if corner(space,board) then break end
        end
    elseif info.range=="nearest" then
        local closest=board.space_count
        for _,q in ipairs(g.players) do
            if q~=p and not q.bankrupt and not q.disqualified then
                local dist=math.abs(p.position-q.position)
                closest=math.min(closest,dist,board.space_count-dist)
            end
        end
        local forward,backward=B.wrap(p.position+closest,board),B.wrap(p.position-closest,board)
        if closest<board.space_count then
            visit(forward);if backward~=forward then visit(backward) end
        end
    elseif info.range=="line" then
        -- Other pieces sharing the shooter's square are the closest targets.
        if #occupants(g,p,p.position)>0 then visit(p.position)
        else
            for n=1,board.space_count-1 do
                local space=B.wrap(p.position+n*dir,board)
                if visit(space) or corner(space,board) then break end
            end
        end
    elseif info.range=="row" then
        -- At a corner, direction selects one of its two sides.
        -- At an interior tile either direction identifies the same entire side.
        local start=side_start(p.position,dir,board)
        for n=0,board.space_count-1 do
            local space=B.wrap(start+n,board)
            if space~=p.position or #occupants(g,p,space)>0 then visit(space) end
            if n>0 and corner(space,board) then break end
        end
    end
    return {path=path,targets=hit,hit_tiles=hit_tiles}
end
function B.aims(p,chip)
    local range=assert(B.info(p,chip)).range
    if range=="bomb" or range=="wide" or range=="dash" or range=="nearest" or (range=="row" and not corner(p.position,Boards.player(p))) then return {1} end
    return {1,-1}
end
function B.begin(p)
    p.full_synchro=false
    p.roll_chip=nil
    p.chips,p.shield={},nil
    p.invis_remaining=0
    p.chip_used=false
end
function B.begin_turn(p)
    p.chip_used=false
    if p.invis_remaining>0 then
        p.invis_remaining=p.invis_remaining-1
        if p.invis_remaining==0 and p.shield=="invis" then p.shield=nil end
    end
end
B.capacity=2
function B.inventory(p)
    p.chips=p.chips or {}
    return p.chips
end
-- Active Invis reserves one slot without remaining a usable inventory chip.
-- Expiration, NorthWind, or replacing the defense releases that reservation.
function B.slot_limit(p)
    return B.capacity-(p.shield=="invis" and 1 or 0)
end
function B.has_room(p)
    return #B.inventory(p)<B.slot_limit(p)
end
function B.has(p,chip)
    for _,held in ipairs(B.inventory(p)) do if held==chip then return true end end
    return false
end
function B.can_use(p,chip)
    return not p.bankrupt and not p.disqualified and not p.chip_used
        and B.info(p,chip)~=nil and B.has(p,chip)
end
function B.can_store(p,chip,slot)
    if p.bankrupt or p.disqualified or not B.info(p,chip) then return false end
    local list=B.inventory(p)
    if #list<B.slot_limit(p) then return slot==nil end
    return type(slot)=="number" and slot%1==0 and list[slot]~=nil and list[slot]~=chip
end
function B.store(p,chip,slot)
    if not B.can_store(p,chip,slot) then return false end
    local list=B.inventory(p)
    if slot then list[slot]=chip else list[#list+1]=chip end
    return true
end
function B.consume(p,chip)
    if not B.can_use(p,chip) then return false end
    for i,held in ipairs(B.inventory(p)) do
        if held==chip then table.remove(p.chips,i); p.chip_used=true; return true end
    end
    return false
end
function B.choose(color,random,board)
    local pool=assert(((board or Boards.classic).expanded_chips and C.table2_chip_rewards[color]) or C.chip_rewards[color])
    local total=0
    for _,r in ipairs(pool) do total=total+r.weight end
    local n=(random or math.random)(1,total)
    for _,r in ipairs(pool) do n=n-r.weight; if n<=0 then return r.chip end end
end
function B.defend(p,chip)
    local info=B.info(p,chip)
    local shield=info and info.shield
    if not shield or not B.consume(p,chip) then return false end
    p.shield=shield
    p.invis_remaining=shield=="invis" and C.invis_turns or 0
    return true
end
function B.clear_shield(p) p.shield=nil; p.invis_remaining=0 end
function B.damage(p,amount)
    local lost=math.min(p.money,amount)
    p.money=p.money-lost
    if lost<amount then p.bankrupt=true end
    return lost
end
-- Signed displacement: negative means backward around the board.
-- A shared-square target follows the selected firing direction as well.
function B.hit(a,b,info,dir)
    local result={lost=0,push=0,counter=0}
    if b.shield=="invis" then result.block="INVIS"; return result end
    if b.shield=="antidmg" then
        B.clear_shield(b)
        result.block="ANTIDMG"
        result.counter=B.damage(a,C.antidmg_counter)
        return result
    end
    local amount=info.damage
    if b.shield=="barrier" then
        B.clear_shield(b)
        result.block="BARRIER"
        amount=math.max(0,amount-C.barrier_reduction)
    else result.push=(info.push or 0)*(dir==-1 and -1 or 1) end
    result.damage=amount
    result.lost=B.damage(b,amount)
    if b.bankrupt then result.push=0 end
    if info.slow and not b.bankrupt then b.roll_modifier="bugfrag"; result.slow=true end
    return result
end
return B

