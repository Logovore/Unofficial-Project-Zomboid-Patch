-- Test tool only, never part of the mod.
-- Crops of the game's own farming code, in weather that this file sets. "season" and getWorld():getWeather() stay as the game leaves them.

load(TOOLS .. "/farm.lua")
loadFarming()
loadFix()
local farm = startFarming()

local tomato = growCrop(farm, newSquare(1, 1, 0, true), "Tomato")
---This one stands the cold.
local cabbage = growCrop(farm, newSquare(5, 5, 0, true), "Cabbages")

---Lets two hours pass from a time of the day. The game looks at the health of its plants once in this time.
---@return string change of the tomato plant's health
---@return string change of the cabbage's health
local function getHealthChanges(hour)
    tens = math.ceil(tens / 144) * 144 + hour * 6
    farm.previousHour, farm.previousHourHealth = hour, 0
    local plants = { tomato, cabbage }
    for i = 1, #plants do
        local plant = plants[i]
        plant.health, plant.waterLvl, plant.nextGrowing = 50, 95, farm.hoursElapsed + 1000
    end
    passTime(2)
    return string.format("%.1f", tomato.health - 50), string.format("%.1f", cabbage.health - 50)
end

---How often one of the pests appears on the cabbage in 6,000 tries.
local function countPests(name, level)
    local count = 0
    for _ = 1, 6000 do
        cabbage[level] = 0
        cabbage[name](cabbage)
        if cabbage[level] > 0 then count = count + 1 end
    end
    cabbage[level] = 0
    return count
end

-- Each time, water gives a plant 0.4 points of health, sunshine 1 point, and cold takes 0.5 points.
temperature = 25
local tomatoChange, cabbageChange = getHealthChanges(10)
checkBug("a tomato plant takes damage from the cold on a warm day in May", tomatoChange == "0.9", tomatoChange)
if IS_FIXED then check("it grows without damage", tomatoChange == "1.4", tomatoChange) end
check("a cabbage stands the cold, so it grows as before", cabbageChange == "1.4", cabbageChange)
checkBug("aphids never appear", countPests("aphid", "aphidLvl") == 0)
checkBug("flies never appear", countPests("flies", "fliesLvl") == 0)
checkBug("slugs never appear", countPests("slugs", "slugsLvl") == 0)

_, cabbageChange = getHealthChanges(23)
checkBug("plants get sunshine at night", cabbageChange == "1.4", cabbageChange)
rain = 0.3
_, cabbageChange = getHealthChanges(10)
checkBug("plants get sunshine in the rain", cabbageChange == "1.4", cabbageChange)
rain, clouds = 0, 0.8
_, cabbageChange = getHealthChanges(10)
checkBug("plants get sunshine under a cloudy sky", cabbageChange == "1.4", cabbageChange)
if IS_FIXED then check("without the sun, a plant only grows from the water", cabbageChange == "0.4", cabbageChange) end
clouds = 0.2

temperature = 5
tomatoChange, cabbageChange = getHealthChanges(10)
check("on a cold day, a tomato plant takes damage, and a cabbage doesn't", tomatoChange == "0.9" and cabbageChange == "1.4", tomatoChange .. " " .. cabbageChange)
check("on a cold day, no pests appear", countPests("aphid", "aphidLvl") + countPests("flies", "fliesLvl") + countPests("slugs", "slugsLvl") == 0)

if IS_FIXED then
    temperature = 25
    season.currentTemp, weather = 12, "rain"
    passTime(24)
    check("while another mod sets the temperature and the weather for farming, the fix leaves them alone", season.currentTemp == 12 and weather == "rain",
        season.currentTemp .. " " .. weather)
end
check("no errors", #errors == 0, errors[1])

if IS_FIXED then
    local original = SFarmingSystem.EveryTenMinutes
    SIDE = "client"
    load(FIX_FILE)
    check("a joined player's game leaves the weather to the server", SFarmingSystem.EveryTenMinutes == original)
end
