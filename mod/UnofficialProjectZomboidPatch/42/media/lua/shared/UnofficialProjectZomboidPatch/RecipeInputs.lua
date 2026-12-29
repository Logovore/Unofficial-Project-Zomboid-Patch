-- Unofficial Project Zomboid Patch: changes what one of the game's recipes asks for.
--
-- The game has no function for this. But it can read additions to a recipe. So this file lets it read the new line as one more input, and
-- moves that input to the place of the old one.

local RecipeInputs = {}

---Finds the first input whose line has a text in it.
---@param recipe CraftRecipe
---@param text string
---@return InputScript? input
function RecipeInputs.find(recipe, text)
    local inputs = recipe:getInputs()
    for i = 0, inputs:size() - 1 do
        ---@type InputScript
        local input = inputs:get(i)
        if string.contains(input:getOriginalLine(), text) then return input end
    end
    return nil
end

---@param list ArrayList<any>
---@param oldInput InputScript
---@param newInput InputScript
local function moveToPlaceOf(list, oldInput, newInput)
    list:remove(newInput)
    list:set(list:indexOf(oldInput), newInput)
end

---The rest of the recipe stays as it is, also its order, because a server and a player's game name the inputs by their numbers.
---@param recipe CraftRecipe
---@param oldInput InputScript
---@param line string the new line, and a second one if it takes a fluid from the item, as in the game's script files
function RecipeInputs.replace(recipe, oldInput, line)
    local name = recipe:getScriptObjectName()
    recipe:Load(name, string.format("craftRecipe %s { inputs { %s, } }", name, line))

    local inputs, allLines = recipe:getInputs(), recipe:getIoLines()
    ---@type InputScript
    local newInput = inputs:get(inputs:size() - 1)
    moveToPlaceOf(inputs, oldInput, newInput)
    moveToPlaceOf(allLines, oldInput, newInput)
    local oldFluid, newFluid = oldInput:getConsumeFromItemScript(), newInput:getConsumeFromItemScript()
    if oldFluid and newFluid then moveToPlaceOf(allLines, oldFluid, newFluid) end
    -- What the character holds while working
    if recipe:getProp1() == oldInput then recipe:setProp1(newInput) end
    if recipe:getProp2() == oldInput then recipe:setProp2(newInput) end
end

return RecipeInputs
