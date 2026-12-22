-- Board geometry and visual metadata, shared by the original game and the lab.
local C=require("scripts/monopoly/config")
local B={}
local tints={{r=255,g=91,b=91,color_mode=2},{r=118,g=238,b=86,color_mode=2},
    {r=97,g=167,b=255,color_mode=2},{r=255,g=116,b=191,color_mode=2},
    {r=255,g=213,b=96,color_mode=2},{r=93,g=229,b=232,color_mode=2}}
local function palette(gids)
    local out={}
    for seat,gid in ipairs(gids) do out[seat]={gid=gid,tint=tints[seat]} end
    return out
end
B.classic={area="Table1",label="TABLE 1",space_count=20,max_players=C.max_players,
    min_players=C.min_players,expanded_chips=true,higsby_space=C.higsby_space,starting_money=C.starting_money,start_reward=C.start_reward,
    properties=C.properties,mystery_spaces=C.mystery_spaces,
    holding_ids={38,39,41,42},corners={1,6,11,16},grass_space=C.grass_space,
    shop_spaces=C.shop_spaces,colors=palette({1,4,8,10}),
    dev_ids={[2]=43,[3]=44,[5]=45,[7]=46,[9]=48,[10]=49,[13]=50,[14]=51,[17]=52,[18]=53,[19]=54,[20]=55}}
local prop={}
local members={{2,3},{7,10,11},{13,14,15},{18,19,20},{25,26,27},{29,30}}
local base={2,5,9,13,17,19}
local names={"ACDC","SCILAB","YOKA","BEACH","UNDRNT","SECRET"}
for group,spaces in ipairs(members) do
    local info=C.properties[base[group]]
    for i,space in ipairs(spaces) do
        prop[space]={name=names[group].." "..i,group=group,price=info.price,rent=info.rent}
    end
end
B.expanded={area="table2",label="TABLE 2",space_count=30,max_players=6,min_players=2,
    expanded_chips=true,special_panels=true,lap_chip=true,higsby_space=16,
    starting_money=2500,start_reward=350,properties=prop,
    mystery_spaces={[5]=34,[12]=35,[17]=36,[22]=37},
    holding_ids={38,39,41,42,82,83},corners={1,9,16,24},grass_space=9,
    shop_spaces={[16]="HIGSBY'S",[24]="ASTRO LAND"},
    colors=palette({161,159,164,166,162,160}),
    dev_ids={[2]=43,[3]=44,[7]=45,[10]=46,[11]=67,[13]=48,[14]=49,[15]=68,
        [18]=50,[19]=51,[20]=69,[25]=52,[26]=53,[27]=70,[29]=54,[30]=55},
    -- Markers are adjacent tiles, not the numbered walk spaces.
    conveyors={
        [4]={x=11,y=14,z=0,initial="green",gids={green=207,red=195,purple=183}},
        [23]={x=13,y=5,z=0,initial="red",gids={green=207,red=195,purple=183}},
    },
    warps={[6]={x=9,y=14,z=0},[28]={x=15,y=10,z=0}},
    synchro={[8]={x=7,y=14,z=0},[21]={x=11,y=5,z=0}},
}
for _,board in ipairs({B.classic,B.expanded}) do
    board.groups={}
    for space,info in pairs(board.properties) do
        assert(info.price>0 and info.price%50==0 and info.rent>0 and info.rent%50==0)
        board.groups[info.group]=board.groups[info.group] or {}
        table.insert(board.groups[info.group],space)
    end
    for _,group in pairs(board.groups) do table.sort(group) end
end
function B.match(g) return g and g.board or B.classic end
function B.player(p) return p and p.board or B.classic end
function B.wrap(n,board) return (n-1)%(board or B.classic).space_count+1 end
function B.load(board)
    local spaces,holding={},{}
    for i=1,board.space_count do
        local obj=assert(Net.get_object_by_name(board.area,tostring(i)),
            "Missing "..board.area.." Walk point "..i)
        spaces[i]={x=obj.x,y=obj.y,z=obj.z}
    end
    for seat,id in ipairs(board.holding_ids) do
        holding[seat]=assert(Net.get_object_by_id(board.area,id),"Missing holding point "..seat)
    end
    return spaces,holding
end
return B
