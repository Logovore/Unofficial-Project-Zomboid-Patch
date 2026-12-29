-- Unofficial Project Zomboid Patch: recipes give back the empty can, pot or bowl of an ingredient.
--
-- Eating an ingredient hands out its empty container, but crafting doesn't (ItemUser.UseItem). A recipe has to name the container as one of
-- its results. The nine recipes below don't, so an empty can, a pot or a bowl disappears.

require("Entity/TimedActions/ISHandcraftAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@type table<string, boolean?>
local losesContainers = {
    MakeBowlOfBeans = true,
    MakeCakeBatter = true,
    MakeChocolateChipCookieDough = true,
    MakeChocolateCookieDough = true,
    MakeOatmealCookieDough = true,
    MakeShortbreadCookieDough = true,
    MakeSugarCookieDough = true,
    PrepareMuffins = true,
    PressOil = true,
}

---@param character IsoGameCharacter
---@param item InventoryItem an ingredient
local function giveContainerBack(character, item)
    local containerType = item:getReplaceOnUseFullType()
    -- An ingredient that still is somewhere isn't used up.
    if not containerType or item:getContainer() then return end

    local container = instanceItem(containerType)
    container:copyConditionStatesFrom(item)
    Actions.addOrDropItem(character, container)
end

local originalPerformRecipe = ISHandcraftAction.performRecipe

---Runs in single-player and on a server.
function ISHandcraftAction:performRecipe()
    originalPerformRecipe(self)
    if not self.logic or not losesContainers[self.craftRecipe:getName()] or not Switches.isOn("RecipeContainers") then return end

    local ingredients = self.logic:getRecipeData():getAllConsumedItems()
    for i = 0, ingredients:size() - 1 do giveContainerBack(self.character, ingredients:get(i)) end
end
