-- Unofficial Project Zomboid Patch: switches off the animations of this mod whose fix is off.
--
-- The files in media/AnimSets can't look at the sandbox settings, but at variables of the character. While these aren't set, the
-- animations are on.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The variable that switches the animation off, by the name of the fix.
---@type table<string, string>
local variableNames = {
    KnifeDefense = "UnofficialProjectZomboidPatchNoKnifeDefense",
    HeadacheWithSpear = "UnofficialProjectZomboidPatchNoHeadacheWithSpear",
}

---@param _ integer
---@param player IsoPlayer
local function setVariables(_, player)
    for fixName, variableName in pairs(variableNames) do
        player:setVariable(variableName, not Switches.isOn(fixName))
    end
end

Events.OnCreatePlayer.Add(setVariables)
