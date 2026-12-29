-- Test tool only, never part of the mod.
-- Tomato plants of the game's own farming code in two greenhouses and a kitchen. The land of the second greenhouse isn't loaded.

load(TOOLS .. "/farm.lua")
loadFarming()
loadFix()
rooms = { { 0, 0, 9, 9, 0, "greenhouse" }, { 20, 0, 29, 9, 0, "Greenhouse" }, { 40, 0, 49, 9, 0, "kitchen" }, { 60, 0, 69, 9, 0, "kitchen" } }
local farm = startFarming()

local function growTomato(x, isOutside)
    local square = newSquare(x, 1, 0, isOutside)
    local plant = growCrop(farm, square, "Tomato")
    plant.nbOfGrow = 3
    return plant, square
end
local near = growTomato(1, false)
local far, farSquare = growTomato(21, false)
local furrowSquare = newSquare(25, 1, 0, false)
local furrow = growCrop(farm, furrowSquare)
local furrowHealth = furrow.health
local kitchen = growTomato(41, false)
local farKitchen, farKitchenSquare = growTomato(61, false)
local outside, outsideSquare = growTomato(81, true)
farSquare.isLoaded, furrowSquare.isLoaded, farKitchenSquare.isLoaded, outsideSquare.isLoaded = false, false, false, false

---Lets a day pass, in which the game looks at the health of its plants twelve times.
local function passDay()
    local plants = { near, far, kitchen, farKitchen, outside }
    for _ = 1, 24 do
        for i = 1, #plants do plants[i].waterLvl, plants[i].nextGrowing, plants[i].mildewLvl = 95, farm.hoursElapsed + 1000, 0 end
        passTime(1)
    end
end
local function setHealth(value) near.health, far.health, kitchen.health, farKitchen.health, outside.health = value, value, value, value, value end
local function healthOf(plant) return string.format("%.2f", plant.health) end

setHealth(50)
passDay()
checkBug("a crop in a greenhouse gets sick while no player is near", far.health < 40 and near.health > 50, healthOf(near) .. " " .. healthOf(far))
if IS_FIXED then check("it is as healthy as one in a greenhouse with a player", healthOf(far) == healthOf(near), healthOf(near) .. " " .. healthOf(far)) end
check("a crop in a kitchen gets sick, with or without a player", kitchen.health < 40 and healthOf(kitchen) == healthOf(farKitchen), healthOf(kitchen) .. " " .. healthOf(farKitchen))
check("a crop outside grows as before", outside.health > 55, healthOf(outside))
SAME("the kitchen's crop", healthOf(kitchen))
SAME("the crop outside", healthOf(outside))
SAME("the greenhouse with a player", healthOf(near))
check("the crop itself stays as it is", farming_vegetableconf.props.Tomato.isHouseplant == nil)
check("an empty furrow stays as it is", furrow.state == "plow" and furrow.health == furrowHealth, furrow.health)

for _ = 1, 9 do passDay() end
checkBug("it dies after some days", not far:isAlive(), far.state)

if IS_FIXED then
    setHealth(50)
    farSquare.isLoaded = true
    passDay()
    check("when a player comes back, it goes on in the same way", healthOf(far) == healthOf(near), healthOf(near) .. " " .. healthOf(far))
    farSquare.isLoaded = false
    sandbox.KillInsideCrops = false
    setHealth(50)
    passDay()
    check("without the setting 'Kill Crops Grown Inside', it is the same", healthOf(far) == healthOf(near), healthOf(near) .. " " .. healthOf(far))
    sandbox.KillInsideCrops = true
    far.typeOfSeed = "CropOfAModThatIsGone"
    local isDone, message = pcall(farm.changeHealth, farm)
    check("a crop from a mod that is gone causes no error", isDone, message)
    far:killThis()
    local health = far.health
    farm:changeHealth()
    check("a dead plant stays dead", far.health == health and far.state == "dead")
end
check("no errors", #errors == 0, errors[1])

if IS_FIXED then
    local original = SFarmingSystem.changeHealth
    SIDE = "client"
    load(FIX_FILE)
    check("a joined player's game leaves the plants to the server", SFarmingSystem.changeHealth == original)
end
