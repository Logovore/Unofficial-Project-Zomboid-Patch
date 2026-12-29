-- Test tool only, never part of the mod.
-- A radio in a house speaks. One player is still joining, and another one stands beside the radio.

local function newSquare(isOutside) return { isOutside = function() return isOutside end } end
local house, street = newSquare(false), newSquare(true)
function getCell() return { getGridSquare = function() return house end } end

local listeners = {}
local function newPlayer(name, square)
    return {
        getSquare = function() return square end, isAsleep = function() return false end, isDead = function() return false end,
        isKnownMediaLine = function() return false end, addKnownMediaLine = function() listeners[#listeners + 1] = name end,
        getX = function() return 10 end, getY = function() return 10 end, getZ = function() return 0 end,
    }
end
SIDE = "server"
local players = { newPlayer("joining", nil), newPlayer("inside", house), newPlayer("outside", street) }
function getOnlinePlayers() return javaList(players) end

require("RadioCom/ISRadioInteractions")
loadFix()
fire("OnGameBoot")
fire("OnDeviceText", "line", "", 10, 10, 0, "Hello")
checkBug("a radio that speaks while a player joins causes an error", #errors == 1, #errors)
checkBug("and the other players on the server miss the line", #listeners == 0, table.concat(listeners, " "))
check("somebody outside doesn't hear the radio in the house", listeners[1] ~= "outside" and listeners[2] ~= "outside", table.concat(listeners, " "))

errors, listeners, players = {}, {}, { newPlayer("inside", house) }
fire("OnDeviceText", "line", "", 10, 10, 0, "Hello")
check("without a player who joins, everything is as before", #errors == 0 and listeners[1] == "inside", errors[1])
