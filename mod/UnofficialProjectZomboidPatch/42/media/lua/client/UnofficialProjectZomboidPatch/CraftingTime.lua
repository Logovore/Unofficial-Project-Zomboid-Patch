-- Unofficial Project Zomboid Patch: the crafting window shows the right number of minutes.
--
-- The window rounds the minutes and then adds the seconds. So a minute and a half becomes "02m 30s".

require("Entity/ISUI/CraftRecipe/ISWidgetHandCraftControl")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param seconds number
---@return string
local function getTimeText(seconds)
    local minutes = math.floor(seconds / 60)
    return string.format(getText("IGUI_CraftingWindow_TimeRequired") .. " %02dm %02ds", minutes, seconds - minutes * 60)
end

local originalPrerender = ISWidgetHandCraftControl.prerender

function ISWidgetHandCraftControl:prerender()
    originalPrerender(self)
    local label = self.durationLabel
    if not label then return end

    local recipe = self.logic and self.logic:getRecipe()
    local isFixed = recipe and Switches.isOn("CraftingTime")
    -- A label shows its translation instead of its name. With a new name, it would jump back to the left end of the window.
    label.translation = isFixed and getTimeText(recipe:getTime(self.player)) or nil
end
