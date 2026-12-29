-- Unofficial Project Zomboid Patch: a generator that runs while the power goes out counts what it has to supply from then on.
--
-- A generator counts only what the power grid doesn't supply. It does this when somebody switches it on, or when something near it changes
-- (IsoGenerator.setSurroundingElectricity). The end of the grid isn't among these. So a generator that is running at that moment goes on
-- with nearly no load, and its fuel lasts for months.
--
-- This runs on a server and in each player's game, because each of them counts for itself.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@type boolean?
local hadPowerGrid

local function countAgain()
    local objects = getCell():getProcessIsoObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if instanceof(object, "IsoGenerator") then
            ---@cast object IsoGenerator
            if object:isActivated() then object:setSurroundingElectricity() end
        end
    end
end

local function watchPowerGrid()
    local hasPowerGrid = getSandboxOptions():doesPowerGridExist()
    local isChanged = hadPowerGrid ~= nil and hadPowerGrid ~= hasPowerGrid
    hadPowerGrid = hasPowerGrid
    if isChanged and Switches.isOn("GeneratorLoad") then countAgain() end
end

---The last world can have been one with power.
local function forgetLastWorld() hadPowerGrid = nil end

Events.OnInitGlobalModData.Add(forgetLastWorld)
Events.EveryTenMinutes.Add(watchPowerGrid)
