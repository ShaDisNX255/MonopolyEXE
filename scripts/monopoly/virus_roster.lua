-- A variant, not an entire family, is reserved when a player confirms.
local R={}
local root="/server/assets/players/Beetank/"
local beetank={name="Beetank",variants={}}
for _,name in ipairs({"Beetank","BeetankEX","Beetank2","Beetank2EX","Beetank3","Beetank3EX"}) do
    beetank.variants[#beetank.variants+1]={name=name,texture=root..name.."OW.png",
        animation=root.."overworld.animation"}
end
R.families={beetank}
-- The supplied archive is installed separately at the repository root.
local ok,pack=pcall(require,"scripts/monopoly/virus_pack")
if ok and type(pack)=="table" then
    for _,family in ipairs(pack) do R.families[#R.families+1]=family end
else
    print("[MonopolyEXE] Optional Wave 1 virus pack missing.")
end
R.has_pack=ok and type(pack)=="table" and #pack>0
-- Wave 2 is optional and uses its own atlas, leaving Wave 1 untouched.
local wave2_ok,wave2=pcall(require,"scripts/monopoly/virus_pack_wave2")
R.has_wave2=wave2_ok and type(wave2)=="table" and #wave2>0
if R.has_wave2 then
    for _,family in ipairs(wave2) do R.families[#R.families+1]=family end
end
function R.get(family,variant) return R.families[family].variants[variant] end
function R.available(g,v) return not g.virus_claims[v.texture] end
function R.claim(g,p,v)
    if p.selected_virus or not R.available(g,v) then return false end
    g.virus_claims[v.texture]=p
    p.selected_virus=v
    p.texture,p.animation=v.texture,v.animation
    return true
end
function R.auto(g,p,v)
    if R.claim(g,p,v) then return true end
    for _,family in ipairs(R.families) do
        for _,variant in ipairs(family.variants) do
            if R.claim(g,p,variant) then return true end
        end
    end
    return false
end
return R
