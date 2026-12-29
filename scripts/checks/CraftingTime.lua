-- Test tool only, never part of the mod.
-- The time that the game's own crafting window shows, in the game's own label.

load(TOOLS .. "/screen.lua")
require("luautils")
require("ISUI/ISUIElement")
require("ISUI/ISLabel")
require("Entity/ISUI/CraftRecipe/ISWidgetHandCraftControl")
loadFix()

---Where the game puts the label, to the right of the buttons for the quantity.
local PLACE = 200

---@param seconds number? how long the recipe takes, or nil when the player has selected none
---@return string text
---@return number x
local function getShownTime(seconds)
    local recipe = seconds and { getTime = function() return seconds end }
    local logic = { getRecipe = function() return recipe end, isCraftActionInProgress = function() return false end }
    local label = ISLabel:new(0, 0, 20, "", 1, 1, 1, 1, UIFont.Small, true)
    local window = setmetatable({ player = {}, logic = logic, durationLabel = label }, ISWidgetHandCraftControl)
    window:prerender()
    -- The game puts the label in its place only now and then.
    label:setX(PLACE)
    window:prerender()

    local shown
    function label:drawText(text) shown = text end
    label:prerender()
    return shown:match("%d+m %d+s") or shown, label:getX()
end

checkBug("90 seconds are two and a half minutes", getShownTime(90) == "02m 30s", getShownTime(90))
if IS_FIXED then
    check("90 seconds are a minute and a half", getShownTime(90) == "01m 30s", getShownTime(90))
    check("119 seconds are not yet two minutes", getShownTime(119) == "01m 59s", getShownTime(119))
    check("an hour and a half has 90 minutes", getShownTime(5400) == "90m 00s", getShownTime(5400))
end
for _, seconds in ipairs({ 5, 59, 60, 80, 120, 200 }) do SAME(seconds .. " seconds", getShownTime(seconds)) end
SAME("no recipe", getShownTime(nil))
for _, seconds in ipairs({ 59, 90 }) do
    local _, x = getShownTime(seconds)
    check("the label stays in its place with " .. seconds .. " seconds", x == PLACE, x)
end
check("no errors", #errors == 0, errors[1])
