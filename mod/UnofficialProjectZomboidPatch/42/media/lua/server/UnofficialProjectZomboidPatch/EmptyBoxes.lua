-- Unofficial Project Zomboid Patch: hat boxes and three kinds of cigar boxes can have something in them.
--
-- The game has loot for them. But its list of all containers has "Hatbox" instead of "BagsAndContainers.Hatbox", and leaves out the others.

if isClient() then return end

require("Items/SuburbsDistributions")
local LootTables = require("UnofficialProjectZomboidPatch/LootTables")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The items' names, which are also the names of their loot.
local boxes = { "CigarBox_Gaming", "CigarBox_Keepsakes", "CigarBox_Kids", "Hatbox" }

---@return boolean isChanged
local function addLootForBoxes()
    if not Switches.isOn("EmptyBoxes") then return false end

    ---@type table<string, table?>
    local containers = SuburbsDistributions
    local isChanged = false
    for i = 1, #boxes do
        local name = boxes[i]
        if not containers[name] and BagsAndContainers[name] then
            containers[name] = BagsAndContainers[name]
            isChanged = true
        end
    end
    return isChanged
end

LootTables.addChange(addLootForBoxes)
