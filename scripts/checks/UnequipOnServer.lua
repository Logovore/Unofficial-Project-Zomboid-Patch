-- Test tool only, never part of the mod.
-- A server runs the end of "take off", with the game's own action, items and characters.

load(TOOLS .. "/game_items.lua")
require("TimedActions/ISEquipWeaponAction")
require("TimedActions/ISUnequipAction")
-- This file belongs to the fix for "Switch Outfit" and has the same switch.
SandboxVars.UnofficialProjectZomboidPatch = { SwitchOutfit = RUN ~= "with the fix off" }
loadFix()

---@param character IsoPlayer
---@param item InventoryItem?
---@return boolean isDone
---@return any answer what the action says, or the error
local function takeOff(character, item)
    local isDone, answer = pcall(ISUnequipAction.complete, setmetatable({ character = character, item = item }, ISUnequipAction))
    -- The error counts here, so it must not count as one of the check itself.
    if not isDone then takeGameErrors() end
    return isDone, answer
end

local character = newGameCharacter()
local isDone, answer = takeOff(character, nil)
checkBug("taking off something that the server doesn't know is an error", not isDone and tostring(answer):contains("isTwoHandWeapon"), tostring(answer))
if IS_FIXED then check("the server goes on", isDone and answer == true) end

local shirt = give(character, "Base.Tshirt_ArmyGreen")
character:setWornItem(shirt:getBodyLocation(), shirt)
check("the character wears a shirt", character:getWornItems():size() == 1)
isDone, answer = takeOff(character, shirt)
check("the shirt comes off as before", isDone and answer == true and character:getWornItems():size() == 0 and shirt:getContainer() == character:getInventory(), tostring(answer))

local axe = give(character, "Base.Axe")
character:setPrimaryHandItem(axe)
character:setSecondaryHandItem(axe)
isDone, answer = takeOff(character, axe)
check("an axe leaves both hands as before", isDone and answer == true and not character:getPrimaryHandItem() and not character:getSecondaryHandItem(), tostring(answer))
