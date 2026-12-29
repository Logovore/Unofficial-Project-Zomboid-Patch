-- Test tool only, never part of the mod.
-- A character cooks with food from cans and jars, with the game's own dishes and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param foodName string
---@param cookingLevel integer
---@param isRotten boolean
---@param count integer
---@return integer dishes how many dishes the food was enough for
---@return integer emptyCans
---@return InventoryItem food
local function cook(foodName, emptyCanName, cookingLevel, isRotten, count)
    local character, dishes = newGameCharacter(), 0
    character:setPerkLevelDebug(Perks.Cooking, cookingLevel)
    ---@type Food
    local food = give(character, foodName)
    if isRotten then food:setAge(food:getOffAgeMax() + 1) end
    while food:getContainer() and dishes < count do
        addToDish(character, "Salad", give(character, "Base.Bowl"), food)
        dishes = dishes + 1
    end
    return dishes, countItems(character, emptyCanName), food
end

local dishes, emptyCans, food
for _, level in ipairs({ 0, 10 }) do
    local who = ", cooking level " .. level
    dishes, emptyCans, food = cook("Base.CannedTomatoOpen", "Base.TinCanEmpty", level, true, 1)
    check("one dish leaves something of a can of old tomatoes" .. who, dishes == 1 and food:getContainer())
    checkBug("there is an empty can already" .. who, emptyCans == 1, emptyCans)
    if IS_FIXED then check("there is no empty can yet" .. who, emptyCans == 0, emptyCans) end

    dishes, emptyCans, food = cook("Base.CannedTomatoOpen", "Base.TinCanEmpty", level, true, 50)
    checkBug("the cook gets an empty can with every dish from one can" .. who, emptyCans > 1 and emptyCans == dishes, emptyCans)
    check("the tomatoes are used up then" .. who, not food:getContainer(), dishes)
    if IS_FIXED then check("there is one empty can" .. who, emptyCans == 1, emptyCans) end
    print("COUNT " .. dishes .. " dishes from one can of old tomatoes" .. who)
end

for _, level in ipairs({ 0, 10 }) do
    dishes, emptyCans, food = cook("Base.CannedTomatoOpen", "Base.TinCanEmpty", level, false, 50)
    check("fresh tomatoes give one empty can as before, level " .. level, emptyCans == 1 and not food:getContainer(), emptyCans)
    SAME("dishes from fresh tomatoes, level " .. level, dishes)
    dishes, emptyCans, food = cook("Base.CannedTomato_Open", "Base.EmptyJar", level, false, 50)
    check("a jar of tomatoes gives one empty jar as before, level " .. level, emptyCans == 1 and not food:getContainer(), emptyCans)
end
