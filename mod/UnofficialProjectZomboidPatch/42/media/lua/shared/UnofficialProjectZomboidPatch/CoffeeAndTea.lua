-- Unofficial Project Zomboid Patch: each portion of coffee or tea in a drink helps against tiredness.
--
-- With calories and most other values, the game adds an ingredient to what is in the dish already. But the value for tiredness of a new
-- ingredient replaces the old one (EvolvedRecipe.addItem). So a cup with three portions of coffee helps only as much as a cup with one.

require("TimedActions/ISAddItemInRecipe")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game stores these values less precisely than Lua calculates.
local TOLERANCE = 0.0001

local originalComplete = ISAddItemInRecipe.complete

---Runs in single-player and on a server.
---@return boolean success
function ISAddItemInRecipe:complete()
    local dish, ingredient = self.baseItem, self.usedItem
    local dishBefore, ingredientBefore = dish:getFatigueChange(), ingredient:getFatigueChange()
    local isDone = originalComplete(self)

    -- The game takes what it puts into the dish away from the ingredient.
    local portion = ingredientBefore - ingredient:getFatigueChange()
    -- The first ingredient turns an empty mug into a drink, which is a new item.
    if self.baseItem ~= dish or dishBefore == 0 or portion == 0 then return isDone end

    -- When an update of the game has repaired the bug, the dish has more than this portion.
    local hasOnlyThisPortion = math.abs(dish:getFatigueChange() - portion) < TOLERANCE
    if hasOnlyThisPortion and Switches.isOn("CoffeeAndTea") then
        dish:setFatigueChange(dishBefore + portion)
        if isServer() then sendItemStats(dish) end
    end
    return isDone
end
