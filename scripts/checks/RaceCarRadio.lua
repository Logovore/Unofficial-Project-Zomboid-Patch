-- Test tool only, never part of the mod.
-- VEHICLE_FUNCTIONS has all functions that the game's own vehicle scripts name.

require("Vehicles/Vehicles")
local ownFunction = Vehicles.Init.Door
loadFix()
fire("OnInitGlobalModData", false)

---Finds a function by its name, such as "Vehicles.Init.Radio", like the game does.
local function find(name)
    local value = _G
    for part in name:gmatch("[^.]+") do value = value and value[part] end
    return value
end
local missing = {}
for i = 1, #VEHICLE_FUNCTIONS do
    if VEHICLE_FUNCTIONS[i]:find("^Vehicles%.Init%.") and not find(VEHICLE_FUNCTIONS[i]) then missing[#missing + 1] = VEHICLE_FUNCTIONS[i] end
end
checkBug("the script of the race car names a function that doesn't exist", #missing == 1 and missing[1] == "Vehicles.Init.Radio", table.concat(missing, " "))
check("the game's other functions stay as they are", Vehicles.Init.Door == ownFunction and ownFunction ~= nil)
check("no errors", #errors == 0, errors[1])

local gamesFunction = function() end
Vehicles.Init.Radio = gamesFunction
fire("OnInitGlobalModData", false)
check("when the game has the function itself one day, that one stays", Vehicles.Init.Radio == gamesFunction)
