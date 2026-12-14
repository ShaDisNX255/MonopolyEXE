-- Run from repository root: lua reference/rounds_test.lua
local R=require("scripts/monopoly/rounds")
for _,limit in ipairs({10,15,25}) do
    local g={round_limit=limit,round=1}
    for n=1,limit-1 do
        g.round=n
        assert(not R.reached(g))
    end
    g.round=limit
    assert(R.reached(g))
    assert(R.length(limit)==limit.." ROUNDS")
    assert(R.setting(limit)=="ROUNDS "..limit)
    assert(R.progress(g)=="ROUND "..limit.." OF "..limit)
    assert(R.log_progress(g)==limit.."/"..limit)
end
local g={round_limit=R.unlimited}
assert(R.progress(g)=="ROUND 1 NO LIMIT")
for n=1,100000 do
    g.round=n
    assert(not R.reached(g))
end
assert(R.length(R.unlimited)=="UNLIMITED")
assert(R.setting(R.unlimited)=="ROUNDS UNLIMITED")
assert(R.progress(g)=="ROUND 100000 NO LIMIT")
assert(R.log_progress(g)=="100000/UNLIMITED")
print("Finite limits and unlimited round progression passed")
