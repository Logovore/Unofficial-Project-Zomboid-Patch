-- Unofficial Project Zomboid Patch: a radio or TV that speaks while a player joins a server causes no error.
--
-- ISRadioInteractions compares the square of the radio with the square of the player. A player who is still joining stands on none yet.

require("RadioCom/ISRadioInteractions")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local function waitForPlayers()
    local interactions = ISRadioInteractions:getInstance()
    local originalCheckPlayer = interactions.checkPlayer

    ---@param player IsoPlayer
    ---@param ... any
    function interactions.checkPlayer(player, ...)
        if not player:getSquare() and Switches.isOn("RadioAtLogin") then return end

        originalCheckPlayer(player, ...)
    end
end

-- The game creates the interactions in the same event, before this.
Events.OnGameBoot.Add(waitForPlayers)
