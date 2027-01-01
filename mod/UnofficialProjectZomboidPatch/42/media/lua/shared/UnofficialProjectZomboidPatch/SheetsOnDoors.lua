-- Unofficial Project Zomboid Patch: on a server, a room gets light again when a player takes a closed sheet off a glass door.
--
-- The server tells the players' games that the sheet is gone. IsoDoor.removeSheet() then wants to give the sheet to a player, but the
-- message doesn't name one. That is an error, just before the game would calculate the light again. When somebody opens a sheet, the games
-- do calculate it. So the mod opens the sheet first.

require("TimedActions/ISRemoveSheetAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalComplete = ISRemoveSheetAction.complete

---@return boolean isDone
function ISRemoveSheetAction:complete()
    local door = self.item
    if isServer() and Switches.isOn("SheetsOnDoors") and instanceof(door, "IsoDoor") then
        ---@cast door IsoDoor
        if door:HasCurtains() and not door:isCurtainOpen() then door:toggleCurtain() end
    end
    return originalComplete(self)
end
