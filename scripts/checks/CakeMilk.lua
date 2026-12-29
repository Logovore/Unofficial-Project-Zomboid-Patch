-- Test tool only, never part of the mod.
-- A character makes batter with different kinds of milk, with the game's own recipes and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local ingredients = {
    MakeCakeBatter = { ["Base.Spoon"] = 1, ["Base.Bowl"] = 1, ["Base.Flour2"] = 2, ["Base.Butter"] = 2, ["Base.Sugar"] = 2, ["Base.Egg"] = 2, ["Base.Yeast"] = 1 },
    PrepareMuffins = { ["Base.Spoon"] = 1, ["Base.Bowl"] = 1, ["Base.MuffinTray"] = 1, ["Base.Egg"] = 2, ["Base.Butter"] = 2, ["Base.Sugar"] = 5, ["Base.Flour2"] = 6 },
}
local results = { MakeCakeBatter = "Base.CakeBatter", PrepareMuffins = "Base.BakingTray_Muffin" }

---@param recipeName string
---@param fluids table<string, number> liters by the name of the fluid
---@return boolean isDone
---@return number litersLeft
local function makeBatter(recipeName, fluids)
    local character = newGameCharacter()
    for itemName, count in pairs(ingredients[recipeName]) do give(character, itemName, count) end
    local bucket = give(character, "Base.Bucket"):getFluidContainer()
    bucket:Empty()
    for fluid, liters in pairs(fluids) do bucket:addFluid(fluid, liters) end
    local isDone = craft(character, recipeName)
    check(recipeName .. ": there is batter only if the recipe worked", (countItems(character, results[recipeName]) == 1) == isDone)
    return isDone, bucket:getAmount()
end

for recipeName in pairs(ingredients) do
    local isDone, litersLeft = makeBatter(recipeName, { CowMilk = 1.5 })
    check(recipeName .. " takes one liter of cow's milk as before", isDone and math.abs(litersLeft - 0.5) < 0.01, litersLeft)
    checkBug(recipeName .. " refuses sheep's milk", not makeBatter(recipeName, { SheepMilk = 1.5 }))
    checkBug(recipeName .. " refuses powdered milk", not makeBatter(recipeName, { AnimalMilk = 1.5 }))
    if IS_FIXED then
        isDone, litersLeft = makeBatter(recipeName, { CowMilk = 0.75, SheepMilk = 0.75 })
        check(recipeName .. " takes one liter of mixed milk", isDone and math.abs(litersLeft - 0.5) < 0.01, litersLeft)
    end
    check(recipeName .. " takes no water", not makeBatter(recipeName, { Water = 1.5 }))
    check(recipeName .. " needs a whole liter", not makeBatter(recipeName, { CowMilk = 0.5 }))
    sameRecipe(recipeName, "[CowMilk")
end
