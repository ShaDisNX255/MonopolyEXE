-- Zero is the unlimited-round option; round counters still advance normally.
local R={}
R.unlimited=0
function R.reached(g)
    return g.round_limit~=R.unlimited and g.round>=g.round_limit
end
function R.length(limit)
    return limit==R.unlimited and "UNLIMITED" or (limit.." ROUNDS")
end
function R.setting(limit)
    return limit==R.unlimited and "ROUNDS UNLIMITED" or ("ROUNDS "..limit)
end
function R.progress(g)
    local n=g.round or 1
    return "ROUND "..n..(g.round_limit==R.unlimited and " NO LIMIT" or (" OF "..g.round_limit))
end
function R.log_progress(g)
    return g.round.."/"..(g.round_limit==R.unlimited and "UNLIMITED" or g.round_limit)
end
return R
