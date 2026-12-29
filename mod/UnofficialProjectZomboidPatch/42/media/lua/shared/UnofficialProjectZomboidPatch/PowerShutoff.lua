-- Unofficial Project Zomboid Patch: fridges and freezers keep food fresh when the setting "Electricity Shutoff" is "Disabled".
--
-- For "Disabled", the game saves 2,147,483,647 days, the largest number that it can hold. Then it multiplies the days by 24 to get hours
-- (Food.updateAge), and by 1,440 to get minutes (IsoLightSwitch.update). The results are too large and turn negative, as if the power had
-- gone out before the first day. This file sets a million days instead. No save lasts that long.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In days. The game can hold the minutes of up to 1,491,308 days.
local LONGEST_SHUTOFF = 1000000

local function limitPowerShutoff()
    local options = getSandboxOptions()
    if options:getElecShutModifier() <= LONGEST_SHUTOFF or not Switches.isOn("PowerShutoff") then return end

    options:set("ElecShutModifier", LONGEST_SHUTOFF)
    SandboxVars.ElecShutModifier = LONGEST_SHUTOFF
end

Events.OnInitGlobalModData.Add(limitPowerShutoff)
-- An admin can choose "Disabled" while the server runs.
Events.EveryHours.Add(limitPowerShutoff)
