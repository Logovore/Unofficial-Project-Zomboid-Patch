-- Unofficial Project Zomboid Patch: silver jewelry with a diamond gives the diamond back when it is taken apart.
--
-- RecipeCodeOnCreate.scrapJewellery() hands out a diamond for each item with the tag "DiamondJewellery". Four rings and a necklace have
-- the tag "DiamondScrap" instead, which nothing in the game asks for.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local jewelry = {
    "Base.NecklaceLong_SilverDiamond",
    "Base.Ring_Left_MiddleFinger_SilverDiamond",
    "Base.Ring_Left_RingFinger_SilverDiamond",
    "Base.Ring_Right_MiddleFinger_SilverDiamond",
    "Base.Ring_Right_RingFinger_SilverDiamond",
}

local function tagJewelry()
    if not Switches.isOn("DiamondJewelry") then return end

    for i = 1, #jewelry do
        local item = getScriptManager():FindItem(jewelry[i])
        -- The game keeps each tag only once.
        if item then item:getTags():add(ItemTag.DIAMOND_JEWELLERY) end
    end
end

Events.OnInitGlobalModData.Add(tagJewelry)
