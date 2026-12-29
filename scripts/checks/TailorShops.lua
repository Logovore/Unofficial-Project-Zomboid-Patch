-- Test tool only, never part of the mod.
-- The game's own loot tables, and the names of the tailors' rooms on its map (TAILOR_ROOMS).

local parsed = 0
IsoWorld = { parseDistributions = function() parsed = parsed + 1 end }
load(TOOLS .. "/loot_tables.lua")

local function getUnknownRooms()
    local unknown = {}
    for i = 1, #TAILOR_ROOMS do
        if not SuburbsDistributions[TAILOR_ROOMS[i]] then unknown[#unknown + 1] = TAILOR_ROOMS[i] end
    end
    table.sort(unknown)
    return table.concat(unknown, " ")
end

local function countRooms()
    local count = 0
    for _ in pairs(SuburbsDistributions) do count = count + 1 end
    return count
end

check("the loot tables know the other tailors' rooms", SuburbsDistributions.tailoringworkshop)
check("without an entry of their own, rooms get the loot for any room", SuburbsDistributions.all)
local before = countRooms()

loadFix()
fire("OnInitGlobalModData", false)
checkBug("two rooms of tailors on the map aren't in the loot tables", getUnknownRooms() == "tailorstorage tailorworkshop", getUnknownRooms())
if IS_FIXED then
    check("they have the same loot as the other tailors", SuburbsDistributions.tailorworkshop == SuburbsDistributions.tailoringworkshop
        and SuburbsDistributions.tailorstorage == SuburbsDistributions.tailoringworkshop)
end
check("no other room is added", countRooms() == before + (IS_FIXED and 2 or 0), countRooms() - before)
check("the game reads its tables again only if something has changed", parsed == (IS_FIXED and 1 or 0), parsed)
fire("OnInitGlobalModData", false)
check("a second time, there is nothing left to do", parsed == (IS_FIXED and 1 or 0), parsed)
check("no errors", #errors == 0, errors[1])
