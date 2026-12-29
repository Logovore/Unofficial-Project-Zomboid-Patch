-- Unofficial Project Zomboid Patch: a zombie that gets up staggers when somebody pushes it.
--
-- Two of the game's rules for zombies that get up, after sitting or after eating, ask for the variable "useRagdollVehicle". But its name is
-- "useRagdollVehicleCollision". The game takes a rule with an unknown variable for not met. So a push has no effect until the zombie stands,
-- and by then it already attacks. The game reads these rules only from its own folder, so this file sets the variable instead.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The game calls this just before the zombie looks at the rules.
---@param zombie IsoZombie
local function setMissingVariable(zombie)
    if Switches.isOn("ZombiesGettingUp") then zombie:setVariable("useRagdollVehicle", false) end
end

Events.OnHitZombie.Add(setMissingVariable)
