-- Unofficial Project Zomboid Patch: containers whose loot list is misspelled get the list that was meant for them.
--
-- The loot tables say which lists a container can have. When there is no list with such a name, the game leaves the container empty. This
-- is about the boxes and shelves of the leather workshop in Rosewood and the showcases of a classroom in Louisville.

if isClient() then return end

require("Items/ProceduralDistributions")
require("Items/SuburbsDistributions")
local LootTables = require("UnofficialProjectZomboidPatch/LootTables")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The right name of a list by the misspelled one. Nothing else in the game uses the lists for the showcases.
---@type table<string, string>
local rightNames = {
    CrateLeather_Large = "CrateLeatherLarge",
    MedievalDisplayAlchemy = "MedievalAlchemy",
    MedievalDisplayBible = "MedievalBible",
    MedievalDisplayCooking = "MedievalCooking",
    MedievalDisplayTools = "MedievalTools",
    MedievalDisplayWeapons = "MedievalWeapons",
    MedievalDisplayWeaponsJapan = "MedievalWeaponsJapan",
}

---@class UnofficialProjectZomboidPatch.LootContainer
---@field procList { name: string }[]? the lists that the container can have

---@param container UnofficialProjectZomboidPatch.LootContainer
---@return boolean isChanged
local function correctContainer(container)
    local entries, lists, isChanged = container.procList or {}, ProceduralDistributions.list, false
    for i = 1, #entries do
        local entry = entries[i]
        ---@cast entry { name: string }
        local rightName = rightNames[entry.name]
        -- An update of the game can add a list with the other name.
        if rightName and lists[rightName] and not lists[entry.name] then
            entry.name = rightName
            isChanged = true
        end
    end
    return isChanged
end

---@return boolean isChanged
local function correctLootTables()
    if not Switches.isOn("LootListNames") then return false end

    local isChanged = false
    for _, room in pairs(SuburbsDistributions) do
        for _, container in pairs(room) do
            if type(container) == "table" and correctContainer(container) then isChanged = true end
        end
    end
    return isChanged
end

LootTables.addChange(correctLootTables)
