-- lua reference/timed_dialog_test.lua
local active,callbacks={},{}
package.loaded["scripts/monopoly/menu"]={
    open=function(id,spec) active[id]=spec; return true end,
    close=function(id) active[id]=nil end,
}
Net={is_player=function() return true end}
local D=require("scripts/monopoly/timed_dialog")
local p,q={player_id="p"},{player_id="q"}
local g={players={p,q},phase="question"}
local n=0
D.ask(g,p,"BUY","BUY ACDC 1 FOR 200Z",15,function(choice)
    assert(choice==0); n=n+1
end)
local stale=active.p.on_confirm
assert(D.remaining(g)==15)
assert(not D.tick(g,14))
assert(D.tick(g,1))
assert(n==1 and active.p==nil)
stale(1)
assert(n==1)
D.ask(g,p,"BUY","BUY ACDC 1 FOR 200Z",15,function(choice)
    assert(choice==1); n=n+1
end)
stale(1)
assert(n==1)
active.p.on_confirm(1)
assert(n==2 and active.p==nil)
local rolled=0
D.start_turn(g,2,function() rolled=rolled+1 end)
D.open(g,q,{title="TRADE",rows={{id="accept",text="ACCEPT"}}},20,"decline",
    function() error("Expired turn must not execute a trade") end)
local old=active.q.on_confirm
assert(D.tick(g,2))
assert(rolled==1 and active.q==nil and active.p==nil)
old("accept")
assert(rolled==1)
D.start_turn(g,60,function() error("Paused turn expired") end)
g.phase="moving"
D.tick(g,30)
assert(g.turn_remaining==60 and D.remaining(g)==nil)
g.phase="question"
D.tick(g,1)
assert(D.remaining(g)==59)
D.clear(g)
D.stop_turn(g)
g.phase="chip_message"
local ack=0
for _,v in ipairs({p,q}) do D.notice(g,v,"CHIP","HIT",function() ack=ack+1 end) end
assert(D.tick(g,8))
assert(ack==2 and D.remaining(g)==nil)
D.ask(g,p,"TEST","TEST",15,function() error("Cancelled callback executed") end)
local late=active.p.on_confirm
D.clear(g)
late(1)
print("Timed dialogue tests passed")

local bought
D.ask(g,p,"BUY","BUY ACDC 1 FOR 200Z",15,function(choice) bought=choice end,1)
assert(active.p.initial_id==1)
assert(D.tick(g,15))
assert(bought==0) -- highlight YES does NOT auto-purchase.
print("Purchase initial selection timeout test passed")

g.phase="question"; g.active=p
local auto=0
D.start_turn(g,60,function() auto=auto+1 end)
D.tick(g,10)
D.ask(g,p,"CHIP","USE CANNON",15,function() error("Confirmation expired independently") end)
assert(D.remaining(g)==50)
D.tick(g,16)
assert(D.remaining(g)==34 and active.p)
D.clear(g)
D.open(g,q,{title="TRADE",rows={{id="accept",text="ACCEPT"}}},20,"decline",
    function(choice) assert(choice=="decline") end)
assert(D.remaining(g)==34)
D.tick(g,20)
assert(D.remaining(g)==14 and active.q==nil)
D.tick(g,14)
assert(auto==1)
print("Shared turn timer tests passed")

g.phase="question"; g.active=p
local trade_result
D.start_turn(g,10,function() error("Trade wait must not consume turn") end)
g.trade_wait={a=p,b=q}
D.open(g,q,{title="TRADE",rows={{id="accept",text="ACCEPT"}}},20,"decline",function(choice)
    trade_result=choice; g.trade_wait=nil
end)
assert(D.remaining(g)==20)
D.tick(g,12)
assert(g.turn_remaining==10 and D.remaining(g)==8)
D.tick(g,8)
assert(trade_result=="decline" and D.remaining(g)==10)
D.tick(g,1)
assert(D.remaining(g)==9)
print("Trade wait deadline test passed")
