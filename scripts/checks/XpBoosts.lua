-- Test tool only, never part of the mod.
-- The numbers for XP boosts in the game's own windows, compared with the XP that the game's Java code gives a character.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/game_items.lua")
require("luautils")
loadCharacterCreation()
require("ISUI/PlayerStats/ISPlayerStatsUI")
require("XpSystem/XpSystem_text")
require("XpSystem/ISUI/ISSkillProgressBar")
function getText(key, number) return key == "IGUI_XP_tooltipxpboost" and "XP Boost: +" .. number or key end

-- Another mod can change the rows for a new character before this one does, and keep something in their list.
local originalDrawXpBoostMap = CharacterCreationProfession.drawXpBoostMap
function CharacterCreationProfession:drawXpBoostMap(y, row, isAlternate)
    self.lastRowOfOtherMod = row
    return originalDrawXpBoostMap(self, y, row, isAlternate)
end
loadFix()

---@type CharacterTrait[]
local traits = {}

---@param perk PerkFactory.Perk
---@param boost integer
---@return IsoPlayer
local function newCharacterWithBoost(perk, boost)
    local character = newGameCharacter()
    character:getXp():setPerkBoost(perk, boost)
    for i = 1, #traits do character:getCharacterTraits():add(traits[i]) end
    return character
end

---@param perk PerkFactory.Perk
---@param boost integer
---@return number percentage how much of the XP the character gets
local function getRealPercentage(perk, boost)
    local xp = newCharacterWithBoost(perk, boost):getXp()
    local before = xp:getXP(perk)
    xp:AddXP(perk, 10, false, true, false)
    return (xp:getXP(perk) - before) * 10
end

---@param number string? such as "133%"
---@param percentage number
---@return boolean isWrong false also when only the last digit is rounded another way, such as in 124.5
local function isWrong(number, percentage)
    local shown = tonumber((tostring(number):gsub("%%", "")))
    return not shown or math.abs(shown - percentage) > 0.51
end

---@param perk PerkFactory.Perk
---@param boost integer
---@return string? number nil when the tooltip says nothing about a boost
---@return string rest of the tooltip
local function getTooltip(perk, boost)
    local skill = { perk = PerkFactory.getPerk(perk), char = newCharacterWithBoost(perk, boost), level = 0, xp = 0, xpForLvl = 75 }
    setmetatable(skill, ISSkillProgressBar):updateTooltip(0)
    return skill.message:match("XP Boost: (.+)$"), (skill.message:gsub(" <LINE> XP Boost: .+$", ""))
end

local function nothing() end

---@param perk PerkFactory.Perk
---@param boost integer
---@return string? number nil when the row has none
local function getNumberInCharacterCreation(perk, boost)
    local shown
    local list = {
        itemheight = 20, fontHgt = 20, width = 300, borderColor = { r = 1, g = 1, b = 1 }, getWidth = function() return 300 end,
        drawText = nothing, drawTextureScaled = nothing, drawRectBorder = nothing, drawTextRight = function(_, text) shown = text end,
    }
    local chosenTraits = {}
    for i = 1, #traits do chosenTraits[i] = { item = CharacterTraitDefinition.getCharacterTraitDefinition(traits[i]) } end
    CharacterCreationProfession.instance = { listboxTraitSelected = { items = chosenTraits } }
    local row = { text = "", item = { perk = perk, level = boost } }
    local nextY = CharacterCreationProfession.drawXpBoostMap(list, 40, row, false)
    check("the next row comes right below", nextY == 60, nextY)
    check("what another mod keeps in the list is there", list.lastRowOfOtherMod == row, list.lastRowOfOtherMod)
    return shown
end

---@param perk PerkFactory.Perk
---@param boost integer
---@return string? number
local function getNumberForAdmins(perk, boost)
    local rows = {}
    local list = {
        items = rows, columnWidth = {}, itemheight = 20, clear = nothing, sort = nothing, setScrollHeight = nothing,
        size = function() return #rows end,
        addItem = function(_, text, item) rows[#rows + 1] = { text = text, item = item } end,
    }
    local window = { char = newCharacterWithBoost(perk, boost), xpListBox = list, updateColumns = nothing }
    setmetatable(window, ISPlayerStatsUI):loadPerks()
    for i = 1, #rows do
        if rows[i].item.perk == perk then return rows[i].item.boost end
    end
    return nil
end

---The numbers in all three windows
---@param skill string for the names of the checks
---@param perk PerkFactory.Perk
---@param boost integer
local function checkNumbers(skill, perk, boost)
    local real = getRealPercentage(perk, boost)
    local tooltip, rest = getTooltip(perk, boost)
    checkBug("the tooltip of " .. skill .. " is wrong", isWrong(tooltip, real), tooltip .. " instead of " .. real)
    SAME("the rest of the tooltip of " .. skill, rest)
    local creation = getNumberInCharacterCreation(perk, boost)
    checkBug("the number for a new character in " .. skill .. " is wrong", isWrong(creation, real), creation .. " instead of " .. real)
    local list = getNumberForAdmins(perk, boost)
    checkBug("the number for admins in " .. skill .. " is wrong", isWrong(list, real), list .. " instead of " .. real)
end

for name, perk in pairs({ carpentry = Perks.Woodwork, sprinting = Perks.Sprinting }) do
    for boost = 1, 3 do checkNumbers(name .. " with a boost of " .. boost, perk, boost) end
    local real, list = getRealPercentage(perk, 0), getNumberForAdmins(perk, 0)
    checkBug("the number for admins in " .. name .. " without a boost is wrong", isWrong(list, real), list .. " instead of " .. real)
    check("the tooltip of " .. name .. " doesn't mention a boost when there is none", not getTooltip(perk, 0), getTooltip(perk, 0))
end

-- The window for a new character counts the levels of the occupation and the traits together, such as 4 for a carpenter.
SAME("a higher boost brings as much as 3", getRealPercentage(Perks.Woodwork, 4) == getRealPercentage(Perks.Woodwork, 3))
local carpenter = getNumberInCharacterCreation(Perks.Woodwork, 4)
checkBug("the number for a new carpenter is wrong", isWrong(carpenter, getRealPercentage(Perks.Woodwork, 3)), carpenter)

-- Each character has a boost of 3 for these two, because they start at level 5. But it brings nothing.
for name, perk in pairs({ fitness = Perks.Fitness, strength = Perks.Strength }) do
    local without, with = getRealPercentage(perk, 0), getRealPercentage(perk, 3)
    check("a boost brings nothing for " .. name, without == with and not isWrong("100%", with), with)
    checkBug("the tooltip of " .. name .. " promises a boost", getTooltip(perk, 3) ~= nil, getTooltip(perk, 3))
    checkBug("the list for admins has a boost for " .. name, getNumberForAdmins(perk, 3) ~= "100%", getNumberForAdmins(perk, 3))
    SAME("a new character's number for " .. name, getNumberInCharacterCreation(perk, 5))
end
-- These traits change the XP for some skills, on top of the boost.
local learningTraits = {
    ["Fast Learner"] = { CharacterTrait.FAST_LEARNER },
    ["Slow Learner"] = { CharacterTrait.SLOW_LEARNER },
    Crafty = { CharacterTrait.CRAFTY },
    ["Reluctant Fighter"] = { CharacterTrait.PACIFIST },
    ["Fast Learner and Crafty"] = { CharacterTrait.FAST_LEARNER, CharacterTrait.CRAFTY },
}
for traitName, learningTrait in pairs(learningTraits) do
    traits = learningTrait
    local allPerks, different = PerkFactory.PerkList, {}
    for i = 0, allPerks:size() - 1 do
        ---@type PerkFactory.Perk
        local perk = allPerks:get(i):getType()
        -- The others are only the headings above the skills.
        if PerkFactory.getPerk(perk):getParent() ~= Perks.None then
            for boost = 1, 3 do
                local real = getRealPercentage(perk, boost)
                -- Fitness and strength have no number in the first two.
                local tooltip, creation = getTooltip(perk, boost) or real, getNumberInCharacterCreation(perk, boost) or real
                local list = getNumberForAdmins(perk, boost)
                if isWrong(tooltip, real) or isWrong(creation, real) or isWrong(list, real) then
                    different[#different + 1] = string.format("%s, boost %d: %s, %s and %s instead of %s", tostring(perk), boost, tooltip, creation, list, real)
                end
            end
        end
    end
    checkBug("the numbers with " .. traitName .. " are wrong", #different > 0, table.concat(different, "; "))
end
traits = {}
SAME("Fast Learner has the name that the game shows", CharacterTraitDefinition.getCharacterTraitDefinition(CharacterTrait.FAST_LEARNER):getUIName())

check("no errors", #errors == 0, errors[1])
