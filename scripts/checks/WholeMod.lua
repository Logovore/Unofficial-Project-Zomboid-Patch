-- Test tool only, never part of the mod.
-- Loads all files in the mod's folder media/lua together, in the game's order, and lets a world start and two days pass. check_mod.py runs
-- this file as single-player, as a dedicated server, which has no client files, and as the game of a player who has joined a server.
-- registries.lua isn't among the files, because the game runs it long before them. Its own check loads it in the same way as the game.

SIDE = WHOLE_MOD_SIDE
load(TOOLS .. "/screen.lua")
load(TOOLS .. "/farm.lua")

-- ---------------------------------------------------------------- what isn't running here, and what the mod asks for
JoypadState = { players = {} }
function string.sort(a, b) return a > b end
local isParsed = false
IsoWorld = { parseDistributions = function() isParsed = true end }
local changedTiles = 0
TileGeometryManager = { getInstance = function() return {
    getTileProperty = function() return "true" end,
    setTileProperty = function() changedTiles = changedTiles + 1 end,
} end }
local watchedTiles = 0
MapObjects = { OnLoadWithSprite = function(sprites) watchedTiles = watchedTiles + (type(sprites) == "table" and #sprites or 1) end }
SpriteConfigManager = { GetObjectInfoList = function() return javaList({}) end }

local shutoff, hasPowerGrid = 2147483647, true
local getOptions = getSandboxOptions
function getSandboxOptions()
    local options = getOptions()
    function options:getElecShutModifier() return shutoff end
    function options:set(_, days) shutoff = days end
    function options:doesPowerGridExist() return hasPowerGrid end
    return options
end

local countedLoads = 0
local generator = { javaType = "IsoGenerator", isActivated = function() return true end,
    setSurroundingElectricity = function() countedLoads = countedLoads + 1 end }
local getSquares = getCell
function getCell()
    local cell = getSquares()
    function cell:getAnimals() return javaList({}) end
    function cell:getZombieList() return javaList({}) end
    function cell:getProcessIsoObjects() return javaList({ generator }) end
    return cell
end

-- The helicopter's hours are over as soon as it is there.
local endHour = 16
local getClock = getGameTime
function getGameTime()
    local clock = getClock()
    function clock:getNightsSurvived() return 7 end
    function clock:getHelicopterDay() return 7 end
    function clock:getHelicopterStartHour() return 12 end
    function clock:getHelicopterEndHour() return endHour end
    function clock:setHelicopterEndHour(hour) endHour = hour end
    return clock
end
function isHelicopterActive() return true end

-- The game's default. Without a player, no land is loaded here where the mod could look for corpses.
SandboxVars.HoursForCorpseRemoval = 216
function getNumActivePlayers() return 0 end

-- The game's own puddles need a screen.
local wetness = 0
IsoPuddles = { FLOAT_WETGROUND = 1 }
local wetGround = { getFinalValue = function() return wetness end, setFinalValue = function(_, value) wetness = value end }
function getPuddlesManager() return { getPuddlesFloat = function() return wetGround end } end
local getClimate = getClimateManager
function getClimateManager()
    local climate = getClimate()
    function climate:getRainIntensity() return rain end
    return climate
end

-- The game's own items, recipes and characters
load(TOOLS .. "/game_items.lua")
require("luautils")
require("FeedingTrough/Definitions/FeedingTroughDefinitions")
if not isClient() then
    loadFarming()
    load(TOOLS .. "/loot_tables.lua")
end
if not isServer() then
    -- This file opens the game's windows for a new player.
    require("ISUI/PlayerData/ISPlayerData")
    loadCharacterCreation()
    require("ISUI/ISPanelJoypad")
    require("RadioCom/RadioWindowModules/RWMChannel")
    removeHandlers("OnCreatePlayer")
end

-- ---------------------------------------------------------------- the files
local problems = {}
for i = 1, #MOD_FILES do
    local isDone, message = pcall(require, (MOD_FILES[i]:gsub("^%l+/", ""):gsub("%.lua$", "")))
    if not isDone then problems[#problems + 1] = MOD_FILES[i] .. ": " .. tostring(message) end
end
check("all " .. #MOD_FILES .. " files in media/lua load without an error", #problems == 0, table.concat(problems, "\n"))

-- ---------------------------------------------------------------- a world starts, and time passes
local player = { variables = {} }
function player:setVariable(name, value) self.variables[name] = value end
local function startWorld()
    fire("OnGameBoot")
    if SIDE ~= "client" then for _, name in pairs({ "OnPreDistributionMerge", "OnDistributionMerge", "OnPostDistributionMerge" }) do fire(name) end end
    fire("OnLoadedTileDefinitions")
    startGameWorld()
    if SIDE ~= "server" then fire("OnCreatePlayer", 0, player) end
end

---@return string lines what all of the game's recipes ask for
local function getRecipeLines()
    local recipes, lines = getScriptManager():getAllCraftRecipes(), {}
    for i = 0, recipes:size() - 1 do
        local inputs = recipes:get(i):getInputs()
        for j = 0, inputs:size() - 1 do lines[#lines + 1] = inputs:get(j):getOriginalLine() end
    end
    return table.concat(lines, "\n")
end

local linesBefore = getRecipeLines()
startWorld()
if SIDE ~= "server" then
    check("the big farms are ready for the screen", changedTiles > 1000, changedTiles)
    check("the player can defend with a knife", player.variables.UnofficialProjectZomboidPatchNoKnifeDefense == false)
end
check("the feeding troughs are watched on every side", watchedTiles > 20, watchedTiles)
check("the power stays on", shutoff == 1000000, shutoff)
check("only the side with the loot tables corrects them", isParsed == (SIDE ~= "client"))

-- A server and the players' games have to know the same recipes.
local lines = getRecipeLines()
check("the recipes have changed", lines ~= linesBefore)
startWorld()
check("the next world doesn't change them once more", getRecipeLines() == lines)

if SIDE ~= "client" then
    local cook = newGameCharacter()
    give(cook, "Base.OpenBeans")
    give(cook, "Base.Bowl")
    give(cook, "Base.Spoon")
    check("a character can make a bowl of beans", craft(cook, "MakeBowlOfBeans"))
    check("the empty can is still there", countItems(cook, "Base.TinCanEmpty") == 1, countItems(cook, "Base.TinCanEmpty"))
end

local farm, crops = nil, {}
if not isClient() then
    rooms = { { 0, 0, 3, 3, 0, "greenhouse" } }
    farm = startFarming()
    for x = 0, 9 do
        local square = newSquare(x, 1, 0, x > 3)
        crops[x] = growCrop(farm, square, x % 2 == 0 and "Tomato" or "Cabbages")
        square.isLoaded = x % 3 ~= 0
    end
    addPlayer("Ann", true, 5, 5)
end
local function passDays(days)
    for i = 1, days * 144 do
        temperature, clouds, rain = 15 + 10 * math.sin(i / 20), i % 50 / 50, i % 70 < 10 and 0.3 or 0
        if i % 6 == 0 then fire("EveryHours") end
        for _ = 1, 10 do fire("EveryOneMinute") end
        serverRound(true)
        for _ = 1, 3 do serverRound() end
    end
end
---@return number wetness after a frame in frost, on ground that was dry before
local function freeze()
    temperature, rain, wetness = -10, 0, 0
    fire("OnTick", 0)
    wetness = 0.1
    fire("OnTick", 0)
    return wetness
end
passDays(1)
hasPowerGrid = false
passDays(1)
check("the world runs for two days without an error", #errors == 0, errors[1])
check("the generator notices the end of the power grid", countedLoads == 1, countedLoads)
check("only the side with the clock sends the helicopter away", (endHour == 12) == (SIDE ~= "client"), endHour)
if farm then
    check("crops notice the weather", season.currentTemp == temperature or season.currentTemp ~= -1, season.currentTemp)
    crops[4].hasSeed = true
    crops[4]:killThis()
    check("a dead plant has no seeds", crops[4].hasSeed == false)
end

check("only the side with the weather keeps frozen ground dry", freeze() == (SIDE ~= "client" and 0 or 0.1), wetness)

-- ---------------------------------------------------------------- the same with everything switched off
errors, SandboxVars.UnofficialProjectZomboidPatch = {}, setmetatable({}, { __index = function() return false end })
isParsed, shutoff, changedTiles, endHour, countedLoads, hasPowerGrid = false, 2147483647, 0, 16, 0, true
startWorld()
passDays(1)
hasPowerGrid = false
passDays(1)
check("with all switches off, the mod does nothing", not isParsed and shutoff == 2147483647 and changedTiles == 0 and endHour == 16 and countedLoads == 0
    and freeze() == 0.1)
if SIDE ~= "server" then check("also the animations are off", player.variables.UnofficialProjectZomboidPatchNoKnifeDefense and player.variables.UnofficialProjectZomboidPatchNoHeadacheWithSpear) end
check("and the world runs without an error", #errors == 0, errors[1])
