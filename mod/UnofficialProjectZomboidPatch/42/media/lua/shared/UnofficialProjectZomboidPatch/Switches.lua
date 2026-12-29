-- Unofficial Project Zomboid Patch: tells a fix whether it is switched on.

local Switches = {}

---Other mods that repair the same bug as a fix of this mod. While one of them is active, the fix stays off.
---@type table<string, string[]>
local modsWithSameFix = {
    BeltTooltips = { "various_bug_fixes" },
    Greenhouses = { "mimeWinterFarm" },
    KnifeDefense = { "CombatStateFix" },
}

---@param fixName string
---@return boolean
local function isDoneByOtherMod(fixName)
    local otherMods, activeMods = modsWithSameFix[fixName], getActivatedMods()
    if not otherMods then return false end

    for i = 1, #otherMods do
        if activeMods:contains(otherMods[i]) then return true end
    end
    return false
end

---The game knows the sandbox settings only once a world has started. So a fix asks here each time it is about to do something, and not
---while its file loads.
---@param fixName string the name of the option in sandbox-options.txt, without the mod's name
---@return boolean
function Switches.isOn(fixName)
    local settings = SandboxVars.UnofficialProjectZomboidPatch
    -- Before a world has started, there can be no settings. A fix is on unless somebody has switched it off.
    if settings and settings[fixName] == false then return false end

    return not isDoneByOtherMod(fixName)
end

return Switches
