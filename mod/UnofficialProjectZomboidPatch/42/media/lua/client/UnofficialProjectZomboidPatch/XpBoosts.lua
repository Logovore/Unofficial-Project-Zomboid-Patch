-- Unofficial Project Zomboid Patch: the game shows the right numbers for the XP boosts of occupations and traits.
--
-- With a boost of 1, 2 or 3, a character gets 100%, 133% or 166% of the XP for a skill, and without one only 25%
-- (IsoGameCharacter.XP.AddXP). The game shows "+75%", "+100%" and "+125%" instead. These are fixed texts in three windows.

require("ISUI/PlayerStats/ISPlayerStatsUI")
require("OptionScreens/CharacterCreationProfession")
require("XpSystem/ISUI/ISSkillProgressBar")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The window for a new character also counts the levels above this, but they don't bring more XP.
local HIGHEST_BOOST = 3

---What the game shows, by the boost.
---@type table<integer, string?>
local shownNumbers = { [0] = "50%", "75%", "100%", "125%" }
---What a character gets, by the boost.
---@type table<integer, string>
local rightNumbers = { [0] = "25%", "100%", "133%", "166%" }
---@type table<integer, string>
local rightNumbersForSprinting = { [0] = "100%", "125%", "133%", "166%" }

---Fitness and strength get all of the XP, with and without a boost.
---@param perk PerkFactory.Perk
---@return boolean
local function canHaveBoost(perk) return perk ~= Perks.Fitness and perk ~= Perks.Strength end

---@param perk PerkFactory.Perk
---@param boost integer
---@return string
local function getRightNumber(perk, boost)
    if not canHaveBoost(perk) then return "100%" end

    local numbers = perk == Perks.Sprinting and rightNumbersForSprinting or rightNumbers
    return numbers[math.min(boost, HIGHEST_BOOST)]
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
    if canHaveBoost(perk) then rightLine = getTooltipLine(getRightNumber(perk, boost)):gsub("%+ ?", "") end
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
    -- The game's function draws on this stand-in. It writes the right number, and does everything else like the list.
    local listWithRightNumber = {
        drawTextRight = function(_, text, ...)
            list:drawTextRight(text == shownText and getRightNumber(skill.perk, skill.level) or text, ...)
        end,
    }
    return originalDrawXpBoostMap(setmetatable(listWithRightNumber, { __index = list }), y, row, isAlternate)
end

local originalLoadPerks = ISPlayerStatsUI.loadPerks

---The list of skills that an admin sees for each player.
function ISPlayerStatsUI:loadPerks()
    originalLoadPerks(self)
    if not Switches.isOn("XpBoosts") then return end

    local rows = self.xpListBox.items
    for i = 1, #rows do
        local skill = rows[i].item --[[@as { perk: PerkFactory.Perk, boost: string }]]
        local boost = self.char:getXp():getPerkBoost(skill.perk)
        if skill.boost == shownNumbers[boost] then skill.boost = getRightNumber(skill.perk, boost) end
    end
end
