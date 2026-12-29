-- Test tool only, never part of the mod.
-- The game's own crafting and eating actions, with a stand-in for RecipeCodeOnCreate.openAndEat(), which is Java code.

require("TimedActions/ISTimedActionQueue")
require("Entity/TimedActions/ISHandcraftAction")
require("TimedActions/ISEatFoodAction")
loadFix()

ItemTag = {}
ISInventoryPage = { dirtyUI = function() end }
Actions = { addOrDropItem = function() end }
ArrayList = { new = function() return javaList({}) end }

local can = {}
for name, value in pairs({ getBaseHunger = -0.3, getHungerChange = -0.3, getEatTime = 0, getEatType = "Can" }) do can[name] = function() return value end end
for _, name in pairs({ "getContainer", "hasTag", "getCustomEatSound", "getCustomMenuOption" }) do can[name] = function() end end
function isDebugEnabled() return false end

---Opens a can with "Open and Eat", and tells how much of it the character wants to eat then.
---@param percentage integer the choice in the menu
---@return number? share from 0 to 1
local function openAndEat(percentage)
    local character, eatPercentage, share = newCharacter(), nil, nil
    function character:getInventory() return { getFirstTagEvalRecurse = function() end, getFirstTypeEvalRecurse = function() end } end
    local recipeData = {
        setEatPercentage = function(_, value) eatPercentage = value end,
        -- A server sends eatPercentage / 100.0 to the player's game instead. That one is right.
        luaCallOnCreate = function()
            local wholeNumber = math.floor(eatPercentage / 100)
            share = ISEatFoodAction.new(ISEatFoodAction, character, can, wholeNumber).percentage
        end,
        processDestroyAndUsedItems = function() end,
    }
    local action = setmetatable({
        character = character, eatPercentage = percentage,
        logic = { performCurrentRecipe = function() return true end, getCreatedOutputItems = function() end, getRecipeData = function() return recipeData end },
        clearItemsProgressBar = function() end,
    }, { __index = ISHandcraftAction })
    ISHandcraftAction.perform(action)
    return share
end

local half, quarter, all = openAndEat(50), openAndEat(25), openAndEat(100)
checkBug("a half of the can is eaten as nothing", half == 0, half)
checkBug("and a quarter as well", quarter == 0, quarter)
if IS_FIXED then check("the character eats a half and a quarter", half == 0.5 and quarter == 0.25, half .. " " .. quarter) end
check("the whole can is eaten as before", all == 1, all)
local character = newCharacter()
function character:getInventory() return { getFirstTagEvalRecurse = function() end, getFirstTypeEvalRecurse = function() end } end
check("eating without a recipe stays as it is, also with a share of 0", ISEatFoodAction:new(character, can, 0).percentage == 0
    and ISEatFoodAction:new(character, can, 0.25).percentage == 0.25)
