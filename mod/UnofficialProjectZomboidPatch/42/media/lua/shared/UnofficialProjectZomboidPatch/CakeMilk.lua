-- Unofficial Project Zomboid Patch: the batters for cakes and muffins take any animal milk, not only cow's milk.
--
-- Sheep's milk and powdered milk are fluids of their own, and these two recipes name only the one from cows. Other recipes take all three
-- kinds, also when they are mixed in one jug.

local RecipeInputs = require("UnofficialProjectZomboidPatch/RecipeInputs")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local recipeNames = { "MakeCakeBatter", "PrepareMuffins" }

---@param recipe CraftRecipe
local function allowAnyMilk(recipe)
    local inputs = recipe:getInputs()
    for i = 0, inputs:size() - 1 do
        ---@type InputScript
        local container = inputs:get(i)
        local milk = container:getConsumeFromItemScript()
        if milk and string.contains(milk:getOriginalLine(), "[CowMilk]") then
            local milkLine = milk:getOriginalLine():gsub("%[CowMilk%]", "[CowMilk;SheepMilk;AnimalMilk]")
            -- Both lines, because the game reads the item and the fluid in it together.
            RecipeInputs.replace(recipe, container, string.format("%s, -%s mode:mixture", container:getOriginalLine(), milkLine))
        end
    end
end

local function allowAnyMilkInBatters()
    if not Switches.isOn("CakeMilk") then return end

    for i = 1, #recipeNames do
        local recipe = getScriptManager():getCraftRecipe(recipeNames[i])
        if recipe then allowAnyMilk(recipe) end
    end
end

Events.OnInitGlobalModData.Add(allowAnyMilkInBatters)
