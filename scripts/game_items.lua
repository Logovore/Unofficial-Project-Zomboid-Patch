-- Test tool only, never part of the mod.
-- Gives a check the game's own items, recipes and characters, and lets a character craft with them. The game reads them from its script files.
-- In a check, call loadFix() after this, and then startGameWorld().

local game = loadGameScripts()

-- stand_ins.lua has empty tables for these.
for _, name in pairs({ "BodyPartType", "CharacterActionAnims", "Metabolics", "MoodleType", "Perks" }) do
    _G[name] = game[name] or error("The game has no class " .. name .. ". Correct the list in game_items.lua.")
end

local isStandIn = instanceof
---Works for the stand-ins of the other checks and for the game's own objects.
---@param object any
---@param name string
---@return boolean
function instanceof(object, name)
    if type(object) == "table" then return isStandIn(object, name) end
    return game.instanceof(object, name)
end

require("ActionManager")
-- When a character is about to do something with an item, a recipe leaves it alone. The game looks for that in these two.
if not isServer() then require("TimedActions/ISTimedActionQueue") end
-- A server doesn't have this queue and doesn't look at it. But here, the game's Java code doesn't know that it is one.
ISTimedActionQueue = ISTimedActionQueue or { queues = {} }
require("Entity/TimedActions/ISHandcraftAction")
require("TimedActions/ISAddItemInRecipe")
require("NPCs/BodyLocations")
-- The game's own window redraws itself after some of these actions.
ISInventoryPage = ISInventoryPage or { dirtyUI = function() end }

SurvivorDesc.addHairColor(ColorInfo.new(0.5, 0.3, 0.1, 1))

---A character with empty pockets, who isn't in any world.
---@return IsoPlayer
function newGameCharacter() return IsoPlayer.new(nil, SurvivorDesc.new(), 0, 0, 0) end

---What the game does with its scripts when a world starts.
function startGameWorld()
    fire("OnInitGlobalModData")
    getScriptManager():PostWorldDictionaryInit()
end

---@param character IsoPlayer
---@param itemName string such as "Base.Apple"
---@param count integer? 1 without it
---@return InventoryItem item the last one
function give(character, itemName, count)
    local item
    for _ = 1, count or 1 do item = character:getInventory():AddItem(itemName) end
    return item or error("The game has no item " .. itemName .. ". Correct the name in the check.")
end

---@param character IsoPlayer
---@param itemName string
---@return integer
function countItems(character, itemName)
    local items, count = character:getInventory():getItems(), 0
    for i = 0, items:size() - 1 do
        if items:get(i):getFullType() == itemName then count = count + 1 end
    end
    return count
end

---Lets a character craft once with everything that is in the pockets, as ISHandcraftAction does it.
---@param character IsoPlayer
---@param recipeName string
---@return boolean isDone false if something is missing for the recipe
function craft(character, recipeName)
    local containers = ArrayList.new()
    containers:add(character:getInventory())
    local recipe, logic = getScriptManager():getCraftRecipe(recipeName), HandcraftLogic.new(character, nil, nil)
    character:learnRecipe(recipeName)
    logic:setContainers(containers)
    logic:setRecipe(recipe)
    if not logic:getRecipeData():canPerform(character, logic:getSourceResources(), logic:getAllItems(), true, containers) then return false end

    ISHandcraftAction.performRecipe({ logic = logic, character = character, craftRecipe = recipe, eatPercentage = 0 })
    return true
end

---What a fix must not change in a recipe: the order of its lines. A server and a player's game name them by their numbers.
---@param recipeName string
---@param ignoredText string part of the lines that the fix changes
function sameRecipe(recipeName, ignoredText)
    local lists = { inputs = getScriptManager():getCraftRecipe(recipeName):getInputs(), lines = getScriptManager():getCraftRecipe(recipeName):getIoLines() }
    for listName, list in pairs(lists) do
        for i = 0, list:size() - 1 do
            local line = list:get(i):getOriginalLine()
            SAME(recipeName .. ", " .. listName .. " " .. i, line:contains(ignoredText) and ignoredText or line)
        end
    end
end

---Lets a character put an item into a dish, as ISAddItemInRecipe does it.
---@param character IsoPlayer
---@param dishName string such as "Soup"
---@param base InventoryItem the pot, the bread or the dish so far
---@param item InventoryItem
---@return InventoryItem dish
function addToDish(character, dishName, base, item)
    local action = setmetatable({ character = character, recipe = getScriptManager():getEvolvedRecipe(dishName), baseItem = base, usedItem = item }, ISAddItemInRecipe)
    action:complete()
    return action.baseItem
end
