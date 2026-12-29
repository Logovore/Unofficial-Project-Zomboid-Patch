-- Unofficial Project Zomboid Patch: the tooltips of the belt slots come back after a drive or after Esc.
--
-- When the belt slots are hidden, their tooltip takes itself off the screen (ISToolTipInv:prerender). ISHotbar keeps the tooltip and only
-- makes it visible again later, but the screen doesn't know it any more. Without a tooltip, ISHotbar creates a new one.

require("Hotbar/ISHotbar")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalUpdate = ISHotbar.update

function ISHotbar:update()
    local tooltip = self.toolRender
    if tooltip and tooltip:isRemoved() and Switches.isOn("BeltTooltips") then
        -- The mark for "removed" stays even when something puts the tooltip back. This way, an old one can't stay on the screen.
        tooltip:setVisible(false)
        tooltip:removeFromUIManager()
        self.toolRender = nil
    end
    originalUpdate(self)
end
