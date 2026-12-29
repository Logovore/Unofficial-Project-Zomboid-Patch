-- Unofficial Project Zomboid Patch: occupations that see well in the dark get their foraging bonus.
--
-- forageSystem.skillDefs.occupation is sorted by the names of the occupations. forageSystem.getDarknessEffectReduction() looks for the
-- occupation itself there instead of its name, and finds nothing.

require("Foraging/forageSystem")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalGetDarknessEffectReduction = forageSystem.getDarknessEffectReduction

---@param character IsoGameCharacter
---@return number factor 1 is the full darkness, and 0 none
function forageSystem.getDarknessEffectReduction(character)
    if not Switches.isOn("ForagingInTheDark") then return originalGetDarknessEffectReduction(character) end

    local occupation = character:getDescriptor():getCharacterProfession()
    ---@type table<string|CharacterProfession, umbrella.Foraging.SkillDefinition?>
    local definitions = forageSystem.skillDefs.occupation
    -- For this one call, the definition stands where the game looks for it.
    definitions[occupation] = definitions[occupation:getName()]
    local factor = originalGetDarknessEffectReduction(character)
    definitions[occupation] = nil
    return factor
end
