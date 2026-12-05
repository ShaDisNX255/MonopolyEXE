-- Run with lua from the repository root. No Net calls needed.
local R=require("scripts/monopoly/virus_roster")
local g={virus_claims={}}
local a,b,c={},{},{}
local v1,v2=R.get(1,1),R.get(1,2)
assert(R.claim(g,a,v1))
assert(not R.available(g,v1))
assert(not R.claim(g,b,v1))
assert(R.claim(g,b,v2))
assert(not R.claim(g,a,R.get(1,3)))
assert(R.auto(g,c,v1))
assert(c.selected_virus~=v1 and c.selected_virus~=v2)
assert(c.texture==c.selected_virus.texture and c.animation==c.selected_virus.animation)
assert(R.available({virus_claims={}},v1))
print("Virus roster reservation tests passed")
