-- Unofficial Project Zomboid Patch: "Open and Eat" with a half or a quarter eats that share in single-player.
--
-- RecipeCodeOnCreate.openAndEat() divides the chosen percentage by 100 as a whole number. So 50 and 25 become 0, and the character eats
-- nothing. A server does the sum in another line, and gets it right.

require("Entity/TimedActions/ISHandcraftAction")
require("TimedActions/ISEatFoodAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The share that the player has chosen, from 0 to 1, while the recipe finishes. openAndEat() creates the eating action in this time.
---@type number?
local chosenShare

local originalPerformRecipe = ISHandcraftAction.performRecipe
local originalNew = ISEatFoodAction.new

function ISHandcraftAction:performRecipe()
    chosenShare = self.eatPercentage / 100
    originalPerformRecipe(self)
    chosenShare = nil
end

---@param character IsoGameCharacter
---@param item InventoryItem
---@param percentage number the share to eat, from 0 to 1
---@return ISEatFoodAction
function ISEatFoodAction:new(character, item, percentage)
    if percentage == 0 and chosenShare and Switches.isOn("OpenAndEat") then percentage = chosenShare end

    return originalNew(self, character, item, percentage)
end
