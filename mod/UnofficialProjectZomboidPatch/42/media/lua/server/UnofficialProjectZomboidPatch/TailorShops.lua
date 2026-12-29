-- Unofficial Project Zomboid Patch: two tailor's shops have the loot of a tailor.
--
-- On the map, the rooms of the shops in Muldraugh and Rosewood are called "tailorworkshop" and "tailorstorage". The loot tables only have
-- "tailoringworkshop", as other shops are called. So the game fills the two shops with the loot for any room.

if isClient() then return end

require("Items/SuburbsDistributions")
local LootTables = require("UnofficialProjectZomboidPatch/LootTables")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@return boolean isChanged
local function addTailorShops()
    ---@type table<string, table?>
    local rooms = SuburbsDistributions
    if rooms.tailorworkshop or rooms.tailorstorage or not Switches.isOn("TailorShops") then return false end

    -- The game's own tables do the same for the rooms of the sewing stores.
    rooms.tailorworkshop = rooms.tailoringworkshop
    rooms.tailorstorage = rooms.tailoringworkshop
    return true
end

LootTables.addChange(addTailorShops)
