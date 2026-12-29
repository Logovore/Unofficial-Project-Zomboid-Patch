-- Unofficial Project Zomboid Patch: "Vehicle Mechanics" walks to a trailer or a burnt car.
--
-- These have no hood, so the game looks for a free place beside them (PathFindBehavior2.pathToVehicleAdjacent). But it looks on the floor
-- of the last walk. When it finds no place there, it causes an error, and the character walks to the target of the last walk.

require("Vehicles/TimedActions/ISPathFindAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local originalStart = ISPathFindAction.start

function ISPathFindAction:start()
    local vehicle = self.goal[1] == "VehicleAdjacent" and self.goal[2]
    if not vehicle or not Switches.isOn("VehicleMechanics") then
        originalStart(self)
        return
    end

    -- This sets the floor. The game replaces the rest of the target in the next step.
    self.character:getPathFindBehavior2():pathToLocation(math.floor(vehicle:getX()), math.floor(vehicle:getY()), math.floor(vehicle:getZ()))
    -- pcall, because the game still causes the error when all places are blocked. Then the character has nowhere to go.
    if not pcall(originalStart, self) then self:forceStop() end
end
