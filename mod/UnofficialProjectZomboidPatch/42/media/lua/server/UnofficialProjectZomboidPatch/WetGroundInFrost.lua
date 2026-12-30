-- Unofficial Project Zomboid Patch: frost doesn't make the ground wet.
--
-- While no rain falls, IsoPuddles.update() dries the ground, and the warmer it is, the faster it dries. For this, the game multiplies by
-- the temperature in °C. Below 0 °C, the result is negative, so the ground gets wetter in each frame until it's soaked. Characters are
-- slower on wet grass, and their clothes get dirty there. This file takes back what the frost adds, so frozen ground stays as it is.

-- A server tells its players how wet the ground is.
if isClient() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---How wet the ground was in the last frame, from 0 to 1.
---@type number
local lastWetness = 1

---The game calls this after IsoPuddles.update(), and before it draws the frame.
local function keepFrozenGround()
    local climate = getClimateManager()
    local wetGround = getPuddlesManager():getPuddlesFloat(IsoPuddles.FLOAT_WETGROUND)
    local wetness = wetGround:getFinalValue()
    local isFreezing = climate:getTemperature() < 0 and climate:getRainIntensity() == 0
    if isFreezing and wetness > lastWetness and Switches.isOn("WetGroundInFrost") then
        wetGround:setFinalValue(lastWetness)
    else
        lastWetness = wetness
    end
end

Events.OnTick.Add(keepFrozenGround)
