-- Test tool only, never part of the mod.
-- The game's own loot tables. In them, a container names the lists that its loot can come from.

local parsed = 0
IsoWorld = { parseDistributions = function() parsed = parsed + 1 end }
load(TOOLS .. "/loot_tables.lua")

---@param roomName string
---@param containerName string
---@return string names the container's lists that the game doesn't have
---@return integer count of all its lists
local function getUnknownLists(roomName, containerName)
    local entries, unknown = SuburbsDistributions[roomName][containerName].procList, {}
    for i = 1, #entries do
        if not ProceduralDistributions.list[entries[i].name] then unknown[#unknown + 1] = entries[i].name end
    end
    table.sort(unknown)
    return table.concat(unknown, " "), #entries
end

---Every list that a container can have, with its place in the tables
---@return table<string, string>
local function getAllNames()
    local names = {}
    for roomName, room in pairs(SuburbsDistributions) do
        for containerName, container in pairs(room) do
            local entries = type(container) == "table" and container.procList or {}
            for i = 1, #entries do names[roomName .. " " .. containerName .. " " .. i] = entries[i].name end
        end
    end
    return names
end

-- "other" is for every container without an entry of its own, such as boxes and shelves.
local WORKSHOP, CLASSROOM = { "leatherworkshop", "other" }, { "classroom_medieval", "displaycase" }
local before = getAllNames()
loadFix()
fire("OnInitGlobalModData", false)

local unknown, count = getUnknownLists(WORKSHOP[1], WORKSHOP[2])
checkBug("a list for the boxes and shelves of the leather workshop is misspelled", unknown == "CrateLeather_Large", unknown)
check("they have another list as well", count == 2, count)
unknown = getUnknownLists(CLASSROOM[1], CLASSROOM[2])
checkBug("no list for the classroom's showcases exists", select(2, unknown:gsub("MedievalDisplay", "")) == #SuburbsDistributions[CLASSROOM[1]][CLASSROOM[2]].procList,
    unknown)

---@type table<string, string>
local changes = {}
local changed, known = 0, 0
for place, name in pairs(getAllNames()) do
    if name ~= before[place] then
        changes[before[place]], changed = name, changed + 1
        if ProceduralDistributions.list[name] then known = known + 1 end
    end
end
check("every changed name is one of an existing list", known == changed, known .. " of " .. changed)
check("only misspelled names change", (changes.CrateLeather_Large or "CrateLeatherLarge") == "CrateLeatherLarge" and (changed > 0) == IS_FIXED, changed)
check("a list with a right name stays as it is", not changes.CrateLeather and not changes.MedievalWeapons)
check("the game reads its tables again only if something has changed", parsed == (IS_FIXED and 1 or 0), parsed)
fire("OnInitGlobalModData", false)
check("a second time, there is nothing left to do", parsed == (IS_FIXED and 1 or 0), parsed)

-- As after an update of the game that adds a list with the other name
SuburbsDistributions[WORKSHOP[1]][WORKSHOP[2]].procList[1].name = "CrateLeather_Large"
ProceduralDistributions.list.CrateLeather_Large = ProceduralDistributions.list.CrateLeatherLarge
fire("OnInitGlobalModData", false)
check("a list that the game has keeps its name", SuburbsDistributions[WORKSHOP[1]][WORKSHOP[2]].procList[1].name == "CrateLeather_Large")
check("no errors", #errors == 0, errors[1])
