-- Unofficial Project Zomboid Patch: players can move crates, shelves and other solid furniture as often as they like.
--
-- While such a thing is in the inventory, the item keeps a copy of everything that the game has noted about it (its modData). When a player
-- puts the thing down, that copy gets into the notes of the thing itself. So the next copy has the last one in it, and so on. The game can
-- save such nested notes, but it can't load them again when they are nested more than 255 times. Then the piece of land where the thing
-- stands is missing, 8 by 8 tiles.

require("Moveables/ISMoveableSpriteProps")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalSaveThumpableParameters = ISMoveableSpriteProps.saveThumpableParameters

---@param itemData table the modData of the item, which gets everything that the game has noted about the thing
---@param object IsoThumpable
function ISMoveableSpriteProps:saveThumpableParameters(itemData, object)
    originalSaveThumpableParameters(self, itemData, object)

    -- Everything in the old copy is in the thing's own notes as well, since the player put it down the last time.
    if Switches.isOn("MovedFurniture") and itemData.modData then itemData.modData.modData = nil end
end
