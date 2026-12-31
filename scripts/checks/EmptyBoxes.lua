-- Test tool only, never part of the mod.
-- The game's own loot tables. ITEMS has the names of all items in the game's scripts.

local parsed = 0
IsoWorld = { parseDistributions = function() parsed = parsed + 1 end }
load(TOOLS .. "/loot_tables.lua")

local BOXES = { "CigarBox_Gaming", "CigarBox_Keepsakes", "CigarBox_Kids", "Hatbox" }

local items = {}
for i = 1, #ITEMS do items[ITEMS[i]] = true end

---The game puts loot into a box only if this list has an entry with the name of the box (ItemPickerJava).
local function getEmptyBoxes()
    local empty = {}
    for i = 1, #BOXES do
        if not SuburbsDistributions[BOXES[i]] then empty[#empty + 1] = BOXES[i] end
    end
    return table.concat(empty, " ")
end

local function countContainers()
    local count = 0
    for _ in pairs(SuburbsDistributions) do count = count + 1 end
    return count
end

---@param name string
---@return integer places how many loot tables have this item
local function countPlaces(name)
    local places = 0
    for _, lootTable in pairs(ProceduralDistributions.list) do
        for i = 1, #(lootTable.items or {}), 2 do
            if lootTable.items[i] == name then places = places + 1 end
        end
    end
    return places
end

local before = countContainers()
for i = 1, #BOXES do
    local name = BOXES[i]
    local loot = BagsAndContainers[name].items
    local unknown = {}
    for j = 1, #loot, 2 do
        if not items[loot[j]] then unknown[#unknown + 1] = loot[j] end
    end
    check(name .. ": the game puts this box somewhere", items[name] and countPlaces(name) > 0, countPlaces(name))
    check(name .. ": the game has loot for it, and all of these items exist", #loot > 0 and #unknown == 0, table.concat(unknown, " "))
end
check("another box has its entry", SuburbsDistributions.PencilCase and SuburbsDistributions.PencilCase == BagsAndContainers.PencilCase)

loadFix()
fire("OnInitGlobalModData", false)
checkBug("four kinds of boxes have no entry in the loot tables", getEmptyBoxes() == table.concat(BOXES, " "), getEmptyBoxes())
if IS_FIXED then
    for i = 1, #BOXES do
        check(BOXES[i] .. ": it gets the loot that the game has for it", SuburbsDistributions[BOXES[i]] == BagsAndContainers[BOXES[i]])
    end
end
check("no other entry is added", countContainers() == before + (IS_FIXED and #BOXES or 0), countContainers() - before)
check("the game reads its tables again only if something has changed", parsed == (IS_FIXED and 1 or 0), parsed)
fire("OnInitGlobalModData", false)
check("a second time, there is nothing left to do", parsed == (IS_FIXED and 1 or 0), parsed)

local loot = {}
SuburbsDistributions.Hatbox = loot
fire("OnInitGlobalModData", false)
check("an entry from an update of the game or from another mod stays", SuburbsDistributions.Hatbox == loot)
check("no errors", #errors == 0, errors[1])
