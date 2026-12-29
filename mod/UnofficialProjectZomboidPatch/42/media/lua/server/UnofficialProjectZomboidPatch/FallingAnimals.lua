-- Unofficial Project Zomboid Patch: an animal that falls from a height doesn't stop the game.
--
-- After one in four hard falls, the game tears a hole into the character's clothes (IsoGameCharacter.fallenOnKnees). An animal has no
-- clothes, so that fails, and the game goes back to the main menu. Each level in Nimble makes the hole less likely. This file gives the
-- animals so many levels that it doesn't happen any more. The game neither saves an animal's levels nor uses them for anything but falls.

if isClient() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game adds 4 to this level, and one fall in so many tears a hole. The sum has to fit into 31 bits.
local NIMBLE_LEVEL = 2000000000

---The game calls this while it creates a player or an animal, so no fall can come before it.
---@param character IsoGameCharacter
local function protectAnimal(character)
    if not instanceof(character, "IsoAnimal") or not Switches.isOn("FallingAnimals") then return end

    character:setPerkLevelDebug(Perks.Nimble, NIMBLE_LEVEL)
end

Events.OnCreateLivingCharacter.Add(protectAnimal)
