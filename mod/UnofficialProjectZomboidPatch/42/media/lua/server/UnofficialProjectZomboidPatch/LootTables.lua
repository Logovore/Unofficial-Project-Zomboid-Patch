-- Unofficial Project Zomboid Patch: lets the fixes change the game's loot tables, and then lets the game read the tables once more.
--
-- The game reads its tables before a world's sandbox settings are known. So a fix can only change them after that.

if isClient() then return end

local LootTables = {}

---@type (fun(): boolean)[]
local changes = {}

---@param change fun(): boolean changes the tables, and tells whether there was something to change
function LootTables.addChange(change) changes[#changes + 1] = change end

---One event for all fixes, because reading the tables takes a moment.
local function changeTables()
    local isChanged = false
    for i = 1, #changes do
        if changes[i]() then isChanged = true end
    end
    if isChanged then IsoWorld.parseDistributions() end
end

Events.OnInitGlobalModData.Add(changeTables)

return LootTables
