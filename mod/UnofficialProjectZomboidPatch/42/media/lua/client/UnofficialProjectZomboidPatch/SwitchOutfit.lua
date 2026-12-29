-- Unofficial Project Zomboid Patch: "Switch Outfit" at a mannequin works with a wound or a bandage, too.
--
-- The game shows wounds and bandages as something that the character wears, and "Switch Outfit" takes them for clothes. A server refuses to
-- put a wound on a mannequin. Then the game drops the rest of the switch. Without a server, the wound ends up on the mannequin.
--
-- UnequipOnServer.lua repairs the other half of this bug.

require("ISUI/LootWindow/Handlers/MannequinSwitchOutfit")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@class ISLootWindowObjectControlHandler_MannequinSwitchOutfit
---@field object IsoMannequin?
---@field playerObj IsoPlayer
local Handler = ISLootWindowObjectControlHandler_MannequinSwitchOutfit

---@param wornItems WornItems
---@return WornItem[] wounds also bandages
local function takeOutWounds(wornItems)
    local wounds = {}
    for i = wornItems:size() - 1, 0, -1 do
        ---@type WornItem
        local wornItem = wornItems:get(i)
        if wornItem:isBandageOrWound() then
            wounds[#wounds + 1] = wornItem
            wornItems:remove(wornItem:getItem())
        end
    end
    return wounds
end

---@param wornItems WornItems
---@param wounds WornItem[]
local function putWoundsBack(wornItems, wounds)
    for i = 1, #wounds do wornItems:setItem(wounds[i]:getLocation(), wounds[i]:getItem()) end
end

local originalPerform = Handler.perform

function Handler:perform()
    if not self.object or not Switches.isOn("SwitchOutfit") then
        originalPerform(self)
        return
    end

    local playerItems, mannequinItems = self.playerObj:getWornItems(), self.object:getWornItems()
    -- The mannequin can have a wound from an earlier switch.
    local playerWounds, mannequinWounds = takeOutWounds(playerItems), takeOutWounds(mannequinItems)
    -- pcall, because an error must not leave the player without them.
    local isDone, message = pcall(originalPerform, self)
    putWoundsBack(playerItems, playerWounds)
    putWoundsBack(mannequinItems, mannequinWounds)
    if not isDone then error(message) end
end
