-- Unofficial Project Zomboid Patch: race cars cause no error because of their radio.
--
-- The script of the race car names a function that the game doesn't have, Vehicles.Init.Radio. All other radios do without it. This file
-- adds it, with nothing to do.

require("Vehicles/Vehicles")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local function addMissingFunction()
    ---The game looks the functions up here, by the names in the vehicle scripts.
    ---@type table<string, function?>
    local initFunctions = Vehicles.Init
    if initFunctions.Radio or not Switches.isOn("RaceCarRadio") then return end

    function initFunctions.Radio() end
end

Events.OnInitGlobalModData.Add(addMissingFunction)
