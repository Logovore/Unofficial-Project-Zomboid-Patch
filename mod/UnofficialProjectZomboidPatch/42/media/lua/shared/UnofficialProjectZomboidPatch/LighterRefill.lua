-- Unofficial Project Zomboid Patch: refilling a lighter always adds to what is in it.
--
-- RecipeCodeOnCreate.refillLighter() fills the lighter to 30% more than what is left in the can, and doesn't look at the lighter. So when the
-- can is nearly empty, a lighter can have less in it afterwards than before.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---What the game adds, as a share of a full lighter.
local REFILL = 0.3

local originalRefillLighter = RecipeCodeOnCreate.refillLighter

---The game finds this function by its name, which is in the recipe.
---@param recipeData CraftRecipeData
---@param character IsoGameCharacter
function RecipeCodeOnCreate.refillLighter(recipeData, character)
    local lighter = recipeData:getAllKeepInputItems():get(0)
    ---@cast lighter DrainableComboItem
    local newLevel = math.min(lighter:getCurrentUsesFloat() + REFILL, 1)
    originalRefillLighter(recipeData, character)
    if lighter:getCurrentUsesFloat() < newLevel and Switches.isOn("LighterRefill") then lighter:setCurrentUsesFloat(newLevel) end
end
