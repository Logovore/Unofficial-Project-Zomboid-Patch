-- Test tool only, never part of the mod.
-- A character refills a lighter from a can, with the game's own recipe and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param lighterLevel number how full the lighter is, from 0 to 1
---@param canLevel number how full the can is
---@return number level of the lighter afterwards
---@return boolean isDone
local function refill(lighterLevel, canLevel)
    local character = newGameCharacter()
    ---@type DrainableComboItem
    local lighter = give(character, "Base.Lighter")
    ---@type DrainableComboItem
    local can = give(character, "Base.LighterFluid")
    lighter:setCurrentUsesFloat(lighterLevel)
    can:setCurrentUsesFloat(canLevel)
    local isDone = craft(character, "RefillLighter")
    return lighter:getCurrentUsesFloat(), isDone
end

local level = refill(0.75, 0.1)
checkBug("a lighter has less in it after a refill from a nearly empty can", level < 0.75, level)
if IS_FIXED then
    check("the lighter is full then", level == 1, level)
    level = refill(0.25, 0.1)
    check("each refill adds 30% of a lighter", level > 0.5 and level < 0.6, level)
end
SAME("the lighter after a refill from a full can", refill(0.25, 1))
local _, isDone = refill(1, 1)
check("a full lighter can't be refilled", not isDone)
