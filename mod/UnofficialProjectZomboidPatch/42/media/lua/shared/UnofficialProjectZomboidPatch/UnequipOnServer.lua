-- Unofficial Project Zomboid Patch: a server goes on when a player takes off something that the server doesn't know.
--
-- When a server can't find the item, the action has none. ISUnequipAction:complete() compares it with the item in the hand, and with empty
-- hands, both are nil. Then it asks the missing item whether it is a two-handed weapon. This is an error, and the game drops everything that
-- the player had queued. "Switch Outfit" at a mannequin does this, see SwitchOutfit.lua.

require("TimedActions/ISUnequipAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalComplete = ISUnequipAction.complete

---@return boolean success
function ISUnequipAction:complete()
    -- The game says the same when the hands aren't empty.
    if not self.item and Switches.isOn("SwitchOutfit") then return true end
    return originalComplete(self)
end
