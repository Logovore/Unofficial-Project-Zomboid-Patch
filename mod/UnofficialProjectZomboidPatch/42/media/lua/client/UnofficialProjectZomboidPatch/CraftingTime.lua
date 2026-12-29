-- Unofficial Project Zomboid Patch: the crafting window shows the right number of minutes.
--
-- The window rounds the minutes and then adds the seconds. So a minute and a half becomes "02m 30s".

require("Entity/ISUI/CraftRecipe/ISWidgetHandCraftControl")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalPrerender = ISWidgetHandCraftControl.prerender

function ISWidgetHandCraftControl:prerender()
    originalPrerender(self)
    local recipe = self.durationLabel and self.logic and self.logic:getRecipe()
    if not recipe or not Switches.isOn("CraftingTime") then return end

    local seconds = recipe:getTime(self.player)
    local minutes = math.floor(seconds / 60)
    local label = getText("IGUI_CraftingWindow_TimeRequired")
    self.durationLabel:setName(string.format(label .. " %02dm %02ds", minutes, seconds - minutes * 60))
end
