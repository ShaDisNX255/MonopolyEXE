-- Cached match name for UI; never a reconnect credential.
local N={}
function N.display(p)
    local s=tostring(p.name or ""):gsub("[%c]"," "):gsub("[^A-Za-z0-9 _%.%+%-']"," "):gsub("%s+"," "):match("^%s*(.-)%s*$")
    if s=="" then return "PLAYER "..tostring(p.seat or "?") end
    return s
end
function N.short(p,n) return N.display(p):sub(1,n or 16) end
return N
