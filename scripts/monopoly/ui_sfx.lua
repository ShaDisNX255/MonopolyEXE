-- Exact UI audio from WCity MenuAPI/LMenu.
local S={}
local paths={select="/server/assets/sfx/card_select.ogg",
    choose="/server/assets/sfx/card_choose.ogg",
    cancel="/server/assets/sfx/card_cancel.ogg"}
function S.preload(id)
    for _,path in pairs(paths) do
        if Net.provide_asset_for_player then pcall(Net.provide_asset_for_player,id,path) end
    end
end
function S.play(id,key)
    local path=paths[key]
    if path and Net.play_sound_for_player then
        pcall(Net.play_sound_for_player,id,path)
    end
end
return S
