-- Test tool only, never part of the mod.
-- A character crafts with ingredients in cans, pots and bowls, with the game's own recipes and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local baking = { ["Base.Spoon"] = 1, ["Base.Bowl"] = 1, ["Base.Butter"] = 2, ["Base.Egg"] = 2, ["Base.Flour2"] = 6 }
local cookies = { ["Base.RollingPin"] = 1, ["Base.BakingTray"] = 1, ["Base.BakingSoda"] = 1, ["Base.ChocolateChips"] = 6, ["Base.CocoaPowder"] = 10, ["Base.OatsRaw"] = 10 }
for itemName, count in pairs(baking) do cookies[itemName] = count end
local cake = { ["Base.Yeast"] = 1, ["Base.MuffinTray"] = 1 }
for itemName, count in pairs(baking) do cake[itemName] = count end

---@class ContainerCheck
---@field recipe string
---@field ingredient string the one with a container
---@field uses integer how much of it the recipe takes
---@field container string
---@field others table<string, integer> what the recipe needs besides
---@field fluid string?

---@type ContainerCheck[]
local kinds = {
    { recipe = "MakeBowlOfBeans", ingredient = "Base.OpenBeans", uses = 24, container = "Base.TinCanEmpty", others = { ["Base.Bowl"] = 1 } },
    { recipe = "MakeCakeBatter", ingredient = "Base.SugarBeetSugarPot", uses = 2, container = "Base.Pot", others = cake, fluid = "CowMilk" },
    { recipe = "PrepareMuffins", ingredient = "Base.SugarBeetSugarPot", uses = 5, container = "Base.Pot", others = cake, fluid = "CowMilk" },
    { recipe = "MakeChocolateChipCookieDough", ingredient = "Base.SugarBeetSugarPot", uses = 5, container = "Base.Pot", others = cookies, fluid = "Water" },
    { recipe = "MakeChocolateCookieDough", ingredient = "Base.SugarBeetSugarPot", uses = 5, container = "Base.Pot", others = cookies, fluid = "Water" },
    { recipe = "MakeOatmealCookieDough", ingredient = "Base.SugarBeetSugarPot", uses = 5, container = "Base.Pot", others = cookies, fluid = "Water" },
    { recipe = "MakeShortbreadCookieDough", ingredient = "Base.SugarBeetSugarPot", uses = 10, container = "Base.Pot", others = cookies, fluid = "Water" },
    { recipe = "MakeSugarCookieDough", ingredient = "Base.SugarBeetSugarPot", uses = 10, container = "Base.Pot", others = cookies, fluid = "Water" },
    { recipe = "PressOil", ingredient = "Base.SeedPasteBowl", uses = 30, container = "Base.Bowl", others = { ["Base.OilPress"] = 1, ["Base.StoneBlock"] = 1, ["Base.CheeseCloth"] = 1 } },
}

---@param kind ContainerCheck
---@param uses integer how much of the ingredient there is
---@return integer containers how many the character has got back
---@return InventoryItem ingredient
---@return IsoPlayer
local function craftWithContainer(kind, uses)
    local character = newGameCharacter()
    for itemName, count in pairs(kind.others) do give(character, itemName, count) end
    if kind.fluid then
        local bucket = give(character, "Base.Bucket"):getFluidContainer()
        bucket:Empty()
        bucket:addFluid(kind.fluid, 1)
    end
    local ingredient = give(character, kind.ingredient)
    ingredient:setCurrentUses(uses)
    local before = countItems(character, kind.container)
    check(kind.recipe .. " works", craft(character, kind.recipe))
    return countItems(character, kind.container) - before, ingredient, character
end

for i = 1, #kinds do
    local kind = kinds[i]
    -- The bowl for the beans goes with the dish.
    local containers, ingredient = craftWithContainer(kind, kind.uses)
    check(kind.recipe .. " uses the ingredient up", ingredient:getContainer() == nil)
    checkBug(kind.recipe .. " gives back no " .. kind.container, containers == 0, containers)
    if IS_FIXED then check("it gives back one", containers == 1, containers) end
end

local containers, ingredient = craftWithContainer(kinds[2], 30)
check("a pot with sugar left stays as it is", containers == 0 and ingredient:getCurrentUses() == 28, ingredient:getCurrentUses())

---@param recipe CraftRecipe
---@param containerName string
---@return boolean
local function givesBack(recipe, containerName)
    local outputs = recipe:getOutputs()
    for i = 0, outputs:size() - 1 do
        local results = outputs:get(i):getPossibleResultItems()
        for j = 0, results:size() - 1 do
            if results:get(j):getFullName() == containerName then return true end
        end
    end
    return false
end

---@param recipe CraftRecipe
---@return boolean
local function losesContainer(recipe)
    local inputs = recipe:getInputs()
    for i = 0, inputs:size() - 1 do
        local input = inputs:get(i)
        if not input:isKeep() and not input:isAcceptsAnyItem() then
            local items = input:getPossibleInputItems()
            for j = 0, items:size() - 1 do
                local containerName = items:get(j):getReplaceOnUse()
                -- A pumpkin leaves a seed, and that isn't a container.
                local isContainer = containerName and containerName ~= "Base.PumpkinSeed" and items:get(j):getItemType() == ItemType.FOOD
                if isContainer and not givesBack(recipe, containerName) then return true end
            end
        end
    end
    return false
end

local losing = {}
-- RecipeCodeOnCreate.makeSushi() gives the pot of the rice back.
local expected = { MakeCabbageRolls = true, MakeMaki = true, MakeOnigiri = true, MakeSushi = true }
for i = 1, #kinds do expected[kinds[i].recipe] = true end
local recipes = getScriptManager():getAllCraftRecipes()
for i = 0, recipes:size() - 1 do
    local recipe = recipes:get(i)
    if losesContainer(recipe) and not expected[recipe:getName()] then losing[#losing + 1] = recipe:getName() end
end
check("no other recipe of the game loses a container", #losing == 0, table.concat(losing, ", "))
