-- Test tool only, never part of the mod.
-- The crafting window of a primitive forge, with the game's own window and recipes.

load(TOOLS .. "/game_items.lua")
load(TOOLS .. "/screen.lua")
require("Entity/ISUI/CraftRecipe/ISTiledIconPanel")
loadFix()
startGameWorld()

local names = { "ExtractIronFromIronBloom", "ExtractIronFromBloom", "ForgeSaw" }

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

---@return table<string, boolean?>
local function getShownRecipes()
    local list, panel = ArrayList.new(), setmetatable({ dataList = ArrayList.new() }, ISTiledIconPanel)
    for i = 1, #names do
        local recipe = getScriptManager():getCraftRecipe(names[i])
        if recipe then list:add(recipe) end
    end
    panel:setDataList({ getAllRecipes = function() return list end })
    local shown = {}
    for i = 0, panel.dataList:size() - 1 do shown[panel.dataList:get(i):getName()] = true end
    return shown
end

local charcoal, chunks = countCosts("ExtractIronFromIronBloom")
check("one recipe takes 18 pieces of charcoal for 12 chunks", charcoal == 18 and chunks == 12, charcoal .. " " .. chunks)
charcoal, chunks = countCosts("ExtractIronFromBloom")
check("the other one takes 4 for the same", charcoal == 4 and chunks == 12, charcoal .. " " .. chunks)

local shown = getShownRecipes()
checkBug("the window shows both", shown.ExtractIronFromIronBloom and shown.ExtractIronFromBloom)
check("it shows the better one", shown.ExtractIronFromBloom)
if IS_FIXED then
    check("it doesn't show the worse one", not shown.ExtractIronFromIronBloom)
    SandboxVars.UnofficialProjectZomboidPatch = { DoubleForgeRecipe = false }
    check("without the fix, it shows both at once", getShownRecipes().ExtractIronFromIronBloom)
end
sameRecipe("ExtractIronFromIronBloom", "nothing")
