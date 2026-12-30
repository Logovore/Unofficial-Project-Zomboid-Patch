-- Test tool only, never part of the mod.
-- A character makes hot drinks and a cake with the game's own items, and the check adds up what helps against tiredness.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local TOLERANCE = 0.0001

---@class CoffeeAndTeaDish
---@field item InventoryItem
---@field portions number[] what each ingredient has lost
---@field total number

---@param dishName string such as "HotDrinkWhite"
---@param baseName string
---@param ingredientNames string[] one after the other. The same name twice takes the second portion from what is left of the item
---@return CoffeeAndTeaDish
local function make(dishName, baseName, ingredientNames)
    local character, ingredients = newGameCharacter(), {}
    ---@type CoffeeAndTeaDish
    local dish = { item = give(character, baseName), portions = {}, total = 0 }
    for i = 1, #ingredientNames do
        local name = ingredientNames[i]
        local ingredient = ingredients[name]
        if not ingredient or not ingredient:getContainer() then ingredient = give(character, name) end
        ingredients[name] = ingredient
        local before = ingredient:getFatigueChange()
        dish.item = addToDish(character, dishName, dish.item, ingredient)
        dish.portions[i] = before - ingredient:getFatigueChange()
        dish.total = dish.total + dish.portions[i]
    end
    return dish
end

---@param dish CoffeeAndTeaDish
---@return boolean
local function hasAll(dish) return math.abs(dish.item:getFatigueChange() - dish.total) < TOLERANCE end

local COFFEE, TEA, SUGAR, BEANS = "Base.Coffee2", "Base.Teabag2", "Base.Sugar", "Base.ChocolateCoveredCoffeeBeans"
---@type table<string, CoffeeAndTeaDish>
local drinks = {
    ["three portions of coffee"] = make("HotDrinkWhite", "Base.MugWhite", { COFFEE, COFFEE, COFFEE }),
    ["coffee and tea"] = make("HotDrinkWhite", "Base.MugWhite", { COFFEE, TEA }),
    ["tea and coffee"] = make("HotDrink", "Base.Mugl", { TEA, COFFEE }),
}
for name, drink in pairs(drinks) do
    checkBug(name .. " help only as much as the last one", not hasAll(drink), drink.item:getFatigueChange() .. " instead of " .. drink.total)
    SAME(name .. ", calories", drink.item:getCalories())
    SAME(name .. ", name", drink.item:getName())
end
SAME("a portion of coffee", drinks["three portions of coffee"].portions[1])

local cake = make("Cake", "Base.CakePrep", { BEANS, BEANS })
checkBug("two portions of coffee beans in a cake help only as much as one", not hasAll(cake), cake.item:getFatigueChange() .. " instead of " .. cake.total)

local coffee = make("HotDrinkWhite", "Base.MugWhite", { COFFEE })
check("one portion of coffee stays one", hasAll(coffee) and coffee.total < 0, coffee.item:getFatigueChange())
local coffeeWithSugar = make("HotDrinkWhite", "Base.MugWhite", { COFFEE, SUGAR })
check("sugar changes nothing about the coffee", hasAll(coffeeWithSugar) and coffeeWithSugar.total == coffee.total, coffeeWithSugar.item:getFatigueChange())
local sugarFirst = make("HotDrinkWhite", "Base.MugWhite", { SUGAR, COFFEE })
check("neither does it when it comes first", hasAll(sugarFirst) and sugarFirst.total == coffee.total, sugarFirst.item:getFatigueChange())

-- A game in which each ingredient adds up already. The fix must not add the portion again.
local character, action = newGameCharacter(), nil
local cup, bag = drinks["coffee and tea"].item, give(character, COFFEE)
character:getInventory():AddItem(cup)
local before = cup:getFatigueChange()
---@type EvolvedRecipe
local repairedRecipe = { addItem = function(_, dish, ingredient)
    dish:setFatigueChange(dish:getFatigueChange() - 0.1)
    ingredient:setFatigueChange(ingredient:getFatigueChange() + 0.1)
    return dish
end }
local nameDish, setTemperature = ISAddItemInRecipe.checkName, ISAddItemInRecipe.checkTemperature
ISAddItemInRecipe.checkName, ISAddItemInRecipe.checkTemperature = function() end, function() end
action = setmetatable({ character = character, recipe = repairedRecipe, baseItem = cup, usedItem = bag }, ISAddItemInRecipe)
action:complete()
ISAddItemInRecipe.checkName, ISAddItemInRecipe.checkTemperature = nameDish, setTemperature
check("a portion counts only once when the game adds it up itself", math.abs(cup:getFatigueChange() - (before - 0.1)) < TOLERANCE, cup:getFatigueChange())
