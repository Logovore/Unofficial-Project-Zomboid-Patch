-- Test tool only, never part of the mod.
-- A character makes sandwiches with what is left of a sauce, with the game's own dishes and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param sauceName string
---@param hunger number how filling the rest of it is
---@param count integer
---@return integer dishes how many of the sandwiches have got the sauce
---@return IsoPlayer
local function makeSandwiches(sauceName, hunger, count)
    local character, dishes = newGameCharacter(), 0
    ---@type Food
    local sauce = give(character, sauceName)
    sauce:setHungChange(-hunger)
    for _ = 1, count do
        if not sauce:getContainer() then break end

        local sandwich = addToDish(character, "Sandwich", give(character, "Base.BreadSlices"), sauce)
        local spices = sandwich:getSpices()
        if spices and spices:size() == 1 then dishes = dishes + 1 end
    end
    return dishes, character
end

-- A sandwich takes 0.04 of it. The bug comes when at least 0.03 is missing for the last one.
local dishes, character = makeSandwiches("Base.Butter", 0.05, 12)
checkBug("butter for one and a quarter sandwiches is enough for twelve, and there is still some left", dishes == 12 and countItems(character, "Base.Butter") == 1, dishes)
if IS_FIXED then check("it is enough for two sandwiches, and then it's gone", dishes == 2 and countItems(character, "Base.Butter") == 0, dishes) end

dishes, character = makeSandwiches("Base.Butter", 0.1, 2)
check("what is left stays", dishes == 2 and countItems(character, "Base.Butter") == 1, dishes)
dishes, character = makeSandwiches("Base.Butter", 0.08, 12)
check("butter that comes out even is gone afterwards", dishes == 2 and countItems(character, "Base.Butter") == 0, dishes)
