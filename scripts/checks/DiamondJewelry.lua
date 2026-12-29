-- Test tool only, never part of the mod.
-- A character takes jewelry apart, with the game's own recipe and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param jewelry string
---@return integer diamonds
local function countDiamonds(jewelry)
    local character = newGameCharacter()
    give(character, "Base.Pliers")
    give(character, jewelry)
    local isDone = craft(character, "Scrap_Silver_Jewellery")
    check(jewelry .. " gives silver", isDone and countItems(character, "Base.SilverScrap") == 1 and countItems(character, jewelry) == 0)
    return countItems(character, "Base.Diamond")
end

local withoutDiamond = {
    "Base.NecklaceLong_SilverDiamond",
    "Base.Ring_Left_MiddleFinger_SilverDiamond",
    "Base.Ring_Left_RingFinger_SilverDiamond",
    "Base.Ring_Right_MiddleFinger_SilverDiamond",
    "Base.Ring_Right_RingFinger_SilverDiamond",
}
for i = 1, #withoutDiamond do
    local diamonds = countDiamonds(withoutDiamond[i])
    checkBug("the diamond of " .. withoutDiamond[i] .. " is lost", diamonds == 0, diamonds)
    if IS_FIXED then check("it gives one diamond", diamonds == 1, diamonds) end
end
check("other jewelry with a diamond gives one as before", countDiamonds("Base.Necklace_SilverDiamond") == 1)
check("jewelry without a diamond gives none", countDiamonds("Base.Necklace_Silver") == 0)

local items, wrong = getScriptManager():getAllItems(), {}
for i = 0, items:size() - 1 do
    local item = items:get(i)
    if item:getName():contains("SilverDiamond") and not item:hasTag(ItemTag.DIAMOND_JEWELLERY) and not item:hasTag(ItemTag.TWO_DIAMOND_JEWELLERY) then
        wrong[#wrong + 1] = item:getName()
    end
end
checkBug("the game has five kinds of silver jewelry whose diamond is lost", #wrong == 5, table.concat(wrong, ", "))
