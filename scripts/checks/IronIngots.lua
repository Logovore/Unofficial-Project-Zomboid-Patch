-- Test tool only, never part of the mod.
-- A character saws ingots into blocks, with the game's own recipe and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param ingot string
---@return IsoPlayer
---@return boolean isDone
local function saw(ingot)
    local character = newGameCharacter()
    give(character, "Base.Saw")
    give(character, ingot)
    return character, craft(character, "SawIngotIntoBlocks")
end

local character, isDone = saw("Base.IronIngot")
checkBug("nobody can saw an iron ingot into blocks", not isDone)
if IS_FIXED then
    check("it gives three iron blocks, and the ingot is gone", countItems(character, "Base.IronBlock") == 3 and countItems(character, "Base.IronIngot") == 0
        and countItems(character, "Base.SteelBlock") == 0)
end
character, isDone = saw("Base.SteelIngot")
check("a steel ingot gives three steel blocks as before", isDone and countItems(character, "Base.SteelBlock") == 3 and countItems(character, "Base.IronBlock") == 0)
character, isDone = saw("Base.GoldBar")
check("the recipe takes no other metal", not isDone)
sameRecipe("SawIngotIntoBlocks", "nothing")
