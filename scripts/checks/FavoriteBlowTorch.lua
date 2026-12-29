-- Test tool only, never part of the mod.
-- A character refills a propane torch, with the game's own recipe and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param isFavorite boolean
---@param level number how full the torch is, from 0 to 1
---@return InventoryItem torch the one that the character has afterwards
---@return boolean isDone
local function refill(isFavorite, level)
    local character = newGameCharacter()
    local torch = give(character, "Base.BlowTorch")
    torch:setCurrentUsesFloat(level)
    torch:setFavorite(isFavorite)
    give(character, "Base.PropaneTank")
    local isDone = craft(character, "RefillBlowTorch")
    check("there is one torch", countItems(character, "Base.BlowTorch") == 1, countItems(character, "Base.BlowTorch"))
    return character:getInventory():getFirstType("Base.BlowTorch"), isDone
end

local torch, isDone = refill(true, 0.2)
checkBug("a torch that is a favorite can't be refilled", not isDone)
if IS_FIXED then check("the full torch is a favorite, too", torch:isFavorite() and torch:getCurrentUsesFloat() > 0.9, torch:getCurrentUsesFloat()) end
torch, isDone = refill(false, 0.2)
check("another torch can be refilled as before", isDone and torch:getCurrentUsesFloat() > 0.9, torch:getCurrentUsesFloat())
check("and it doesn't become a favorite", not torch:isFavorite())
torch, isDone = refill(true, 1)
check("a full torch can't be refilled", not isDone)
sameRecipe("RefillBlowTorch", "Base.BlowTorch")
