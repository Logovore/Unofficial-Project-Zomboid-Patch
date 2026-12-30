-- Unofficial Project Zomboid Patch: a primitive forge offers one recipe for iron from a bloom, and not two.
--
-- The game has the recipe twice, with nearly the same name. One takes 18 pieces of charcoal and gives no experience. The other one takes 4,
-- and it gives experience for blacksmithing. Both give the same iron.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local WORSE_RECIPE, BETTER_RECIPE = "ExtractIronFromIronBloom", "ExtractIronFromBloom"

---@param recipes List<CraftRecipe>
---@return List<CraftRecipe>
local function withoutWorseRecipe(recipes)
    if not Switches.isOn("DoubleForgeRecipe") then return recipes end

    local scriptManager = getScriptManager()
    local worse, better = scriptManager:getCraftRecipe(WORSE_RECIPE), scriptManager:getCraftRecipe(BETTER_RECIPE)
    if not recipes:contains(worse) or not recipes:contains(better) then return recipes end

    -- A copy, because the game keeps one list for all workstations of a kind, and nobody can change it.
    local otherRecipes = ArrayList.new() --[[@as ArrayList<CraftRecipe>]]
    otherRecipes:addAll(recipes)
    otherRecipes:remove(worse)
    return otherRecipes
end

-- A recipe can hide itself with OnAddToMenu, but only the game's own crafting window asks for that. Windows of other mods don't. But each
-- window gives its recipes to a HandcraftLogic, so the worse one is taken out there.
local handcraftLogicMethods = __classmetatables[HandcraftLogic.class].__index
local originalSetRecipes = handcraftLogicMethods.setRecipes

---@param handcraftLogic HandcraftLogic
---@param recipes List<CraftRecipe>
function handcraftLogicMethods.setRecipes(handcraftLogic, recipes)
    originalSetRecipes(handcraftLogic, withoutWorseRecipe(recipes))
end
