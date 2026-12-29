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
loadFix()

---@param perk PerkFactory.Perk
---@param boost integer
---@return IsoPlayer
local function newCharacterWithBoost(perk, boost)
    local character = newGameCharacter()
    character:getXp():setPerkBoost(perk, boost)
    return character
end

---@param perk PerkFactory.Perk
---@param boost integer
---@return string number how much of the XP the character gets
local function getRealNumber(perk, boost)
    local xp = newCharacterWithBoost(perk, boost):getXp()
    local before = xp:getXP(perk)
    xp:AddXP(perk, 10, false, true, false)
    return math.floor((xp:getXP(perk) - before) * 10 + 0.5) .. "%"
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
    CharacterCreationProfession.instance = {}
    local nextY = CharacterCreationProfession.drawXpBoostMap(list, 40, { text = "", item = { perk = perk, level = boost } }, false)
    check("the next row comes right below", nextY == 60, nextY)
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

for name, perk in pairs({ carpentry = Perks.Woodwork, sprinting = Perks.Sprinting }) do
    for boost = 1, 3 do
        local real, skill = getRealNumber(perk, boost), name .. " with a boost of " .. boost
        local tooltip, rest = getTooltip(perk, boost)
        checkBug("the tooltip of " .. skill .. " is wrong", tooltip ~= real, tooltip .. " instead of " .. real)
        SAME("the rest of the tooltip of " .. skill, rest)
        local creation = getNumberInCharacterCreation(perk, boost)
        checkBug("the number for a new character in " .. skill .. " is wrong", creation ~= real, creation .. " instead of " .. real)
        local list = getNumberForAdmins(perk, boost)
        checkBug("the number for admins in " .. skill .. " is wrong", list ~= real, list .. " instead of " .. real)
    end
    local real, list = getRealNumber(perk, 0), getNumberForAdmins(perk, 0)
    checkBug("the number for admins in " .. name .. " without a boost is wrong", list ~= real, list .. " instead of " .. real)
    check("the tooltip of " .. name .. " doesn't mention a boost when there is none", not getTooltip(perk, 0), getTooltip(perk, 0))
end

-- The window for a new character counts the levels of the occupation and the traits together, such as 4 for a carpenter.
SAME("a higher boost brings as much as 3", getRealNumber(Perks.Woodwork, 4) == getRealNumber(Perks.Woodwork, 3))
local carpenter = getNumberInCharacterCreation(Perks.Woodwork, 4)
checkBug("the number for a new carpenter is wrong", carpenter ~= getRealNumber(Perks.Woodwork, 3), carpenter)

-- Each character has a boost of 3 for these two, because they start at level 5. But it brings nothing.
for name, perk in pairs({ fitness = Perks.Fitness, strength = Perks.Strength }) do
    check("a boost brings nothing for " .. name, getRealNumber(perk, 0) == "100%" and getRealNumber(perk, 3) == "100%", getRealNumber(perk, 3))
    checkBug("the tooltip of " .. name .. " promises a boost", getTooltip(perk, 3) ~= nil, getTooltip(perk, 3))
    checkBug("the list for admins has a boost for " .. name, getNumberForAdmins(perk, 3) ~= "100%", getNumberForAdmins(perk, 3))
    SAME("a new character's number for " .. name, getNumberInCharacterCreation(perk, 5))
end
check("no errors", #errors == 0, errors[1])
