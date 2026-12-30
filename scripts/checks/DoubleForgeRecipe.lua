-- Test tool only, never part of the mod.
-- The crafting window of a primitive forge, with the game's own window and recipes. A window of another mod takes another way to the same
-- list: it copies the recipes first, and it reads the list while the game is still filtering.

load(TOOLS .. "/game_items.lua")
load(TOOLS .. "/screen.lua")
require("Entity/ISUI/CraftRecipe/ISHandCraftPanel")
loadFix()
startGameWorld()
setFirstPlayer(newGameCharacter())

local WORSE, BETTER = "ExtractIronFromIronBloom", "ExtractIronFromBloom"
-- What the script of the primitive forge asks for.
local FORGE = "PrimitiveForge;Forge"

---@param recipeName string
---@return integer charcoal
---@return integer chunks
local function countCosts(recipeName)
    local character = newGameCharacter()
    give(character, "Base.Tongs")
    give(character, "Base.Hammer")
    give(character, "Base.IronBloom")
    give(character, "Base.Charcoal", 20)
    check(recipeName .. " works", craft(character, recipeName))
    return 20 - countItems(character, "Base.Charcoal"), countItems(character, "Base.IronChunk")
end

---@param recipes List<CraftRecipe>
---@return table<string, boolean?> names
---@return integer count
local function readNames(recipes)
    local names = {}
    for i = 0, recipes:size() - 1 do names[recipes:get(i):getName()] = true end
    return names, recipes:size()
end

---@param logic HandcraftLogic
---@return table<string, boolean?> names
---@return integer count
local function getShownRecipes(logic) return readNames(logic:getRecipeList():getAllRecipes()) end

---Fills the game's own window, as it does when it opens at a workstation.
---@return table<string, boolean?> names
---@return integer count
local function openGameWindow()
    local logic = HandcraftLogic.new(newGameCharacter(), nil, nil)
    local craftBench = { getRecipes = function() return CraftRecipeManager.queryRecipes(FORGE) end }
    local window = { logic = logic, craftBench = craftBench, updateContainers = function() return true end }
    ISHandCraftPanel.refreshRecipeList(window, true)
    return getShownRecipes(logic)
end

local charcoal, chunks = countCosts(WORSE)
check("one recipe takes 18 pieces of charcoal for 12 chunks", charcoal == 18 and chunks == 12, charcoal .. " " .. chunks)
charcoal, chunks = countCosts(BETTER)
check("the other one takes 4 for the same", charcoal == 4 and chunks == 12, charcoal .. " " .. chunks)

local _, forgeCount = readNames(CraftRecipeManager.queryRecipes(FORGE))
local names, count = openGameWindow()
checkBug("the game's window shows both", names[WORSE] and names[BETTER])
check("it shows the better one", names[BETTER])
check("it shows all others", count == forgeCount - (IS_FIXED and 1 or 0), count .. " of " .. forgeCount)

-- A window of another mod
local logic, seenWhileFiltering = HandcraftLogic.new(newGameCharacter(), nil, nil), nil
logic:addEventListener("onUpdateRecipeList", function() seenWhileFiltering = getShownRecipes(logic) end)
local copy = ArrayList.new()
copy:addAll(CraftRecipeManager.queryRecipes(FORGE))
logic:setRecipes(copy)
checkBug("a window of another mod shows both", getShownRecipes(logic)[WORSE] and getShownRecipes(logic)[BETTER])
checkBug("it does so while the game is filtering", seenWhileFiltering and seenWhileFiltering[WORSE])
check("it has the better one then", seenWhileFiltering and seenWhileFiltering[BETTER])
check("the mod's own list is as before", copy:size() == forgeCount, copy:size())

local withoutBetter = ArrayList.new()
withoutBetter:add(getScriptManager():getCraftRecipe(WORSE))
logic:setRecipes(withoutBetter)
check("without the better one, the worse one stays", getShownRecipes(logic)[WORSE])

names, count = readNames(CraftRecipeManager.queryRecipes(FORGE))
check("the game's list for the forge is as before", names[WORSE] and count == forgeCount, count)
if IS_FIXED then
    SandboxVars.UnofficialProjectZomboidPatch = { DoubleForgeRecipe = false }
    check("without the fix, it shows both at once", openGameWindow()[WORSE])
end
sameRecipe(WORSE, "nothing")
