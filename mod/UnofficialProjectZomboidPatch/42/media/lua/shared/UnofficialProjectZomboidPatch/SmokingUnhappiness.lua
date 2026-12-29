-- Unofficial Project Zomboid Patch: smoking makes smokers happier, and not only calmer.
--
-- RecipeCodeOnEat.consumeNicotine() lowers a smoker's stress and unhappiness by the same number. But stress goes up to 1, and unhappiness up
-- to 100. So 5% less stress comes with only 0.05% less unhappiness.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The highest stress is 1, and the highest unhappiness is 100.
local UNHAPPINESS_PER_STRESS = 100

local originalConsumeNicotine = RecipeCodeOnEat.consumeNicotine

---The game finds this function by its name, which is in the scripts of cigarettes, cigars, pipes and tobacco.
---@param item Food|DrainableComboItem
---@param character IsoGameCharacter
---@param share number? how much of a food the character takes, from 0 to 1. The game gives no share for other items.
function RecipeCodeOnEat.consumeNicotine(item, character, share)
    local stats = character:getStats()
    local unhappinessBefore = stats:get(CharacterStat.UNHAPPINESS)
    if share then
        ---@cast item Food
        originalConsumeNicotine(item, character, share)
    else
        ---@cast item DrainableComboItem
        originalConsumeNicotine(item, character)
    end
    if not character:hasTrait(CharacterTrait.SMOKER) or not Switches.isOn("SmokingUnhappiness") then return end

    local change = item:getStressChange() * (share or 1) * UNHAPPINESS_PER_STRESS
    local unhappiness = math.max(unhappinessBefore + change, 0)
    if stats:get(CharacterStat.UNHAPPINESS) > unhappiness then stats:set(CharacterStat.UNHAPPINESS, unhappiness) end
end
