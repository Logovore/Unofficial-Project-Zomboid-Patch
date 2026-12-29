-- Unofficial Project Zomboid Patch: items whose names are misspelled in the game's loot tables turn up where they should.
--
-- When no item has the name, the game leaves the entry out without a word. This file corrects the names and lets the game read its tables
-- once more.

if isClient() then return end

require("Items/SuburbsDistributions")
require("Items/ProceduralDistributions")
require("Vehicles/VehicleDistributions")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The right name of an item by the misspelled one.
---@type table<string, string>
local rightNames = {
    BookKnapping1 = "BookFlintKnapping1",
    BookKnapping2 = "BookFlintKnapping2",
    BookKnapping3 = "BookFlintKnapping3",
    BookKnapping4 = "BookFlintKnapping4",
    BookKnapping5 = "BookFlintKnapping5",
    Book_ClassicNonFiction = "Book_ClassicNonfiction",
    Bullets308Box = "308Box",
    CDPlayer = "CDplayer",
    FirstAidKit_Pro = "FirstAidKit_NewPro",
    FleshingTool = "Fleshing_Tool",
    Magazine_Cars_New = "Magazine_Car_New",
    Paperback_ClassicNonFiction = "Paperback_ClassicNonfiction",
    SoybeanBagSeed = "SoybeansBagSeed",
    Thistles = "Thistle",
    Trousers_Suit_TEXTURE = "Trousers_SuitTEXTURE",
}

---Leaves out the names that belong to an item by now, for example one from an update or from another mod.
---@return table<string, string>
local function getMisspelledNames()
    local scriptManager, misspelledNames = getScriptManager(), {}
    for name, rightName in pairs(rightNames) do
        if not scriptManager:FindItem(name) and scriptManager:FindItem(rightName) then misspelledNames[name] = rightName end
    end
    return misspelledNames
end

---Goes through a loot table and all tables in it.
---@param lootTable table
---@param misspelledNames table<string, string>
---@param visited table<table, boolean?> many places share a table
---@return integer count
local function correctNames(lootTable, misspelledNames, visited)
    if visited[lootTable] then return 0 end

    visited[lootTable] = true
    local count = 0
    for key, value in pairs(lootTable) do
        if type(value) == "table" then
            count = count + correctNames(value, misspelledNames, visited)
        elseif type(key) == "number" and misspelledNames[value] then
            lootTable[key] = misspelledNames[value]
            count = count + 1
        end
    end
    return count
end

local function correctLootTables()
    if not Switches.isOn("LootNames") then return end

    local misspelledNames, visited = getMisspelledNames(), {}
    local count = correctNames(SuburbsDistributions, misspelledNames, visited)
        + correctNames(ProceduralDistributions, misspelledNames, visited)
        + correctNames(VehicleDistributions, misspelledNames, visited)
    -- The game has read its tables shortly before. That was too early for this file, because the sandbox settings weren't known yet.
    if count > 0 then IsoWorld.parseDistributions() end
end

Events.OnInitGlobalModData.Add(correctLootTables)
