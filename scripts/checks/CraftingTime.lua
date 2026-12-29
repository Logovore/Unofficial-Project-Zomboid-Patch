-- Test tool only, never part of the mod.
-- The time that the game's own crafting window shows.

load(TOOLS .. "/screen.lua")
require("luautils")
require("Entity/ISUI/CraftRecipe/ISWidgetHandCraftControl")
loadFix()

---@param seconds number? how long the recipe takes, or nil when the player has selected none
---@return string
local function getShownTime(seconds)
    local shown
    local recipe = seconds and { getTime = function() return seconds end }
    local logic = { getRecipe = function() return recipe end, isCraftActionInProgress = function() return false end }
    local window = setmetatable({ player = {}, logic = logic, durationLabel = { setName = function(_, text) shown = text end } }, ISWidgetHandCraftControl)
    window:prerender()
    return shown:match("%d+m %d+s") or shown
end

checkBug("90 seconds are two and a half minutes", getShownTime(90) == "02m 30s", getShownTime(90))
if IS_FIXED then
    check("90 seconds are a minute and a half", getShownTime(90) == "01m 30s", getShownTime(90))
    check("119 seconds are not yet two minutes", getShownTime(119) == "01m 59s", getShownTime(119))
    check("an hour and a half has 90 minutes", getShownTime(5400) == "90m 00s", getShownTime(5400))
end
for _, seconds in ipairs({ 5, 59, 60, 80, 120, 200 }) do SAME(seconds .. " seconds", getShownTime(seconds)) end
SAME("no recipe", getShownTime(nil))
check("no errors", #errors == 0, errors[1])
