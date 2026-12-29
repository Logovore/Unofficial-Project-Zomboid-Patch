-- Test tool only, never part of the mod.
-- Tomato plants of the game's own farming code, which die in each way that the game knows.

load(TOOLS .. "/farm.lua")
loadFarming()
loadFix()
local farm = startFarming()

local column = 0
local function growRipeTomato()
    column = column + 1
    local plant = growCrop(farm, newSquare(column, 0, 0, true), "Tomato")
    plant.nbOfGrow, plant.hasVegetable, plant.hasSeed = 6, true, true
    plant:saveData()
    return plant
end

local ripe = growRipeTomato()
check("a ripe plant is in bloom", farming_vegetableconf.getObjectPhase(ripe) == "Farming_In_bloom")

local deaths = { killThis = "a sick plant that died", dryThis = "a dried-up plant", rottenThis = "a rotten plant", destroyThis = "a trampled plant" }
for death, name in pairs(deaths) do
    local plant = growRipeTomato()
    plant[death](plant)
    checkBug("the window about " .. name .. " says that it is in bloom", farming_vegetableconf.getObjectPhase(plant) == "Farming_In_bloom")
    checkBug("the game saves " .. name .. " with seeds, and sends them to the players", plant.hasSeed and plant:getIsoObject():getModData().hasSeed)
end

local seeds = 0
local character = newCharacter()
function character:getInventory() return { AddItems = function(_, name, count) if name == "Base.Tomato" then seeds = seeds + count end return {} end } end
farming_vegetableconf.props.Tomato.vegetableName = nil      -- the seeds of a tomato plant are tomatoes, too
farm:harvest(ripe, character)
check("a living plant still gives its seeds", seeds > 0, seeds)
check("no errors", #errors == 0, errors[1])

if IS_FIXED then
    local original = SPlantGlobalObject.deadPlant
    SIDE = "client"
    load(FIX_FILE)
    check("a joined player's game leaves the plants to the server", SPlantGlobalObject.deadPlant == original)
end
