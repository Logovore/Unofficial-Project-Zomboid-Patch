-- Test tool only, never part of the mod.
-- Switches.lua itself. It isn't a fix, so this check needs only the run with the mod.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

SandboxVars.UnofficialProjectZomboidPatch = nil
check("before the sandbox settings are loaded, every fix is on", Switches.isOn("LootNames"))
SandboxVars.UnofficialProjectZomboidPatch = {}
check("a fix without a setting is on", Switches.isOn("LootNames"))
SandboxVars.UnofficialProjectZomboidPatch = { LootNames = false, BeltTooltips = true }
check("a fix that is switched off is off", Switches.isOn("LootNames") == false)
check("and the others stay on", Switches.isOn("BeltTooltips"))
otherMods = { "various_bug_fixes" }
check("while another mod does the same, the fix stays off", Switches.isOn("BeltTooltips") == false)
check("and the fixes that this mod doesn't have stay on", Switches.isOn("Greenhouses"))
