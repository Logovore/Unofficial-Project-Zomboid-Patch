-- Unofficial Project Zomboid Patch: a hacksaw can cut iron ingots into blocks, too.
--
-- The recipe knows that an iron ingot gives iron blocks, but the list of what it takes has only the steel ingot.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local IRON_INGOT = "Base.IronIngot"

local function allowIronIngots()
    local recipe = getScriptManager():getCraftRecipe("SawIngotIntoBlocks")
    if not recipe or not Switches.isOn("IronIngots") then return end

    -- The game turns these names into items shortly after this.
    local ingots = recipe:getInputs():get(0):getItems()
    if ingots:contains("Base.SteelIngot") and not ingots:contains(IRON_INGOT) then ingots:add(IRON_INGOT) end
end

Events.OnInitGlobalModData.Add(allowIronIngots)
