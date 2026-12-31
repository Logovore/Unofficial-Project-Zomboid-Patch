-- Unofficial Project Zomboid Patch: the game shows the right numbers for the XP boosts of occupations and traits.
--
-- With a boost of 1, 2 or 3, a character gets 100%, 133% or 166% of the XP for a skill, and without one only 25%. Four traits change that
-- once more, such as Fast Learner (IsoGameCharacter.XP.AddXP). The game shows "+75%", "+100%" and "+125%" instead. These are fixed texts
-- in three windows.

require("ISUI/PlayerStats/ISPlayerStatsUI")
require("OptionScreens/CharacterCreationProfession")
require("XpSystem/ISUI/ISSkillProgressBar")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The window for a new character also counts the levels above this, but they don't bring more XP.
local HIGHEST_BOOST = 3

---What the game shows, by the boost.
---@type table<integer, string?>
local shownNumbers = { [0] = "50%", "75%", "100%", "125%" }
---How much of the XP a character gets, by the boost.
---@type table<integer, number>
local boostFactors = { [0] = 0.25, 1, 1.33, 1.66 }
---@type table<integer, number>
local boostFactorsForSprinting = { [0] = 1, 1.25, 1.33, 1.66 }

---Fitness and strength get all of the XP, with and without a boost, and none of the traits changes that.
---@param perk PerkFactory.Perk
---@return boolean
local function canHaveBoost(perk) return perk ~= Perks.Fitness and perk ~= Perks.Strength end

---The skills that a Reluctant Fighter learns more slowly.
---@type table<PerkFactory.Perk, boolean?>
local fightingSkills = {
    [Perks.Aiming] = true,
    [Perks.Axe] = true,
    [Perks.Blunt] = true,
    [Perks.LongBlade] = true,
    [Perks.SmallBlade] = true,
    [Perks.SmallBlunt] = true,
    [Perks.Spear] = true,
}

---A trait that makes a character learn some skills faster or more slowly.
---@class UnofficialProjectZomboidPatch.LearningTrait
---@field trait CharacterTrait
---@field factor number how much of the XP it leaves
---@field countsFor fun(perk: PerkFactory.Perk): boolean?

---@type UnofficialProjectZomboidPatch.LearningTrait[]
local learningTraits = {
    { trait = CharacterTrait.FAST_LEARNER, factor = 1.3, countsFor = canHaveBoost },
    {
        trait = CharacterTrait.SLOW_LEARNER,
        factor = 0.7,
        countsFor = function(perk) return canHaveBoost(perk) and perk ~= Perks.Sprinting end,
    },
    {
        trait = CharacterTrait.CRAFTY,
        factor = 1.3,
        countsFor = function(perk) return PerkFactory.getPerk(perk):getParent() == Perks.Crafting end,
    },
    -- The game's name for Reluctant Fighter
    { trait = CharacterTrait.PACIFIST, factor = 0.75, countsFor = function(perk) return fightingSkills[perk] end },
}

---@param perk PerkFactory.Perk
---@param boost integer
---@param hasTrait fun(trait: CharacterTrait): boolean
---@return string
local function getRightNumber(perk, boost, hasTrait)
    if not canHaveBoost(perk) then return "100%" end

    local factors = perk == Perks.Sprinting and boostFactorsForSprinting or boostFactors
    local factor = factors[math.min(boost, HIGHEST_BOOST)]
    for i = 1, #learningTraits do
        local learning = learningTraits[i]
        if learning.countsFor(perk) and hasTrait(learning.trait) then factor = factor * learning.factor end
    end
    return math.floor(factor * 100 + 0.5) .. "%"
end

---@param character IsoGameCharacter
---@return fun(trait: CharacterTrait): boolean
local function getTraitTest(character)
    return function(trait) return character:hasTrait(trait) end
end

---While a player creates a character, there is only the list of the chosen traits.
---@param trait CharacterTrait
---@return boolean
local function isChosen(trait)
    local window = CharacterCreationProfession.instance --[[@as CharacterCreationProfession]]
    local rows = window.listboxTraitSelected.items
    for i = 1, #rows do
        if rows[i].item:getType() == trait then return true end
    end
    return false
end

---@param number string
---@return string
local function getTooltipLine(number)
    -- The type checker only knows this function with a list.
    ---@diagnostic disable-next-line: param-type-mismatch
    return " <LINE> " .. getText("IGUI_XP_tooltipxpboost", number)
end

local originalUpdateTooltip = ISSkillProgressBar.updateTooltip

---The tooltip of a skill in the character window.
---@param level integer
function ISSkillProgressBar:updateTooltip(level)
    originalUpdateTooltip(self, level)
    local message, perk = self.message --[[@as string]], self.perk:getType()
    local boost = self.char:getXp():getPerkBoost(perk)
    local shownNumber = shownNumbers[boost]
    if not shownNumber or not Switches.isOn("XpBoosts") then return end

    -- This line is the last one. It isn't there without a boost, or when an update of the game has repaired the bug.
    local lineStart = message:find(getTooltipLine(shownNumber), 1, true)
    if not lineStart then return end

    local rightLine = ""
    -- The game's text has a plus in front of the number. But the number is all that the character gets, and not an extra.
    if canHaveBoost(perk) then rightLine = getTooltipLine(getRightNumber(perk, boost, getTraitTest(self.char))):gsub("%+ ?", "") end
    self.message = message:sub(1, lineStart - 1) .. rightLine
end

local originalDrawXpBoostMap = CharacterCreationProfession.drawXpBoostMap

---A row in the list of skills when a player creates a character. The self is the list, and not the window.
---@param y number
---@param row umbrella.ISScrollingListBox.Item
---@param isAlternate boolean
---@return number nextY
function CharacterCreationProfession:drawXpBoostMap(y, row, isAlternate)
    if not Switches.isOn("XpBoosts") then return originalDrawXpBoostMap(self, y, row, isAlternate) end

    local list = self
    local skill = row.item --[[@as { perk: PerkFactory.Perk, level: integer }]]
    local shownText = "+ " .. (shownNumbers[math.min(skill.level, HIGHEST_BOOST)] or "")
    -- The game's function draws on this stand-in. It writes the right number, and does everything else like the list. When another mod has
    -- changed that function and keeps something in the list, it goes into the real one.
    local listWithRightNumber = {
        drawTextRight = function(_, text, ...)
            list:drawTextRight(text == shownText and getRightNumber(skill.perk, skill.level, isChosen) or text, ...)
        end,
    }
    return originalDrawXpBoostMap(setmetatable(listWithRightNumber, { __index = list, __newindex = list }), y, row, isAlternate)
end

local originalLoadPerks = ISPlayerStatsUI.loadPerks

---The list of skills that an admin sees for each player.
function ISPlayerStatsUI:loadPerks()
    originalLoadPerks(self)
    if not Switches.isOn("XpBoosts") then return end

    local rows, hasTrait = self.xpListBox.items, getTraitTest(self.char)
    for i = 1, #rows do
        local skill = rows[i].item --[[@as { perk: PerkFactory.Perk, boost: string }]]
        local boost = self.char:getXp():getPerkBoost(skill.perk)
        if skill.boost == shownNumbers[boost] then skill.boost = getRightNumber(skill.perk, boost, hasTrait) end
    end
end
