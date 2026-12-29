-- Unofficial Project Zomboid Patch: a primitive forge offers one recipe for iron from a bloom, and not two.
--
-- The game has the recipe twice, with nearly the same name. One takes 18 pieces of charcoal and gives no experience. The other one takes 4,
-- and it gives experience for blacksmithing. Both give the same iron.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local WORSE_RECIPE, BETTER_RECIPE = "ExtractIronFromIronBloom", "ExtractIronFromBloom"
local FUNCTION_NAME = "UnofficialProjectZomboidPatch_isWorseForgeRecipeShown"

---The game asks each time when it shows the recipes.
---@return boolean
local function isWorseRecipeShown() return not Switches.isOn("DoubleForgeRecipe") end

-- A global function, because the game looks for it by its name.
_G[FUNCTION_NAME] = isWorseRecipeShown

local function hideWorseRecipe()
    local scriptManager = getScriptManager()
    local recipe = scriptManager:getCraftRecipe(WORSE_RECIPE)
    if not recipe or not scriptManager:getCraftRecipe(BETTER_RECIPE) or recipe:getOnAddToMenu() then return end

    recipe:Load(WORSE_RECIPE, string.format("craftRecipe %s { OnAddToMenu = %s, }", WORSE_RECIPE, FUNCTION_NAME))
end

Events.OnInitGlobalModData.Add(hideWorseRecipe)
