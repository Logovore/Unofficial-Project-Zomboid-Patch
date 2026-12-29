-- Test tool only, never part of the mod.
-- Loads all files of the mod together, in the game's order, and lets a world start and two days pass. check_mod.py runs this file as
-- single-player, as a dedicated server, which has no client files, and as the game of a player who has joined a server.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/farm.lua")
SIDE = WHOLE_MOD_SIDE

-- ---------------------------------------------------------------- what the game's files ask for while they load, or an event later
JoypadState = { players = {} }
ItemTag, Fluid, ZomboidGlobals, CharacterStat = {}, {}, {}, {}
ArrayList = { new = function() return javaList({}) end }
function string.sort(a, b) return a > b end
local isItem = {}
for i = 1, #ITEMS do isItem[ITEMS[i]] = true end
function getScriptManager() return { FindItem = function(_, name) return isItem[name] end } end
local isParsed = false
IsoWorld = { parseDistributions = function() isParsed = true end }
local changedTiles = 0
TileGeometryManager = { getInstance = function() return {
    getTileProperty = function() return "true" end,
    setTileProperty = function() changedTiles = changedTiles + 1 end,
} end }
require("FeedingTrough/Definitions/FeedingTroughDefinitions")
local watchedTiles = 0
MapObjects = { OnLoadWithSprite = function(sprites) watchedTiles = watchedTiles + (type(sprites) == "table" and #sprites or 1) end }
SpriteConfigManager = { GetObjectInfoList = function() return javaList({}) end }
local shutoff = 2147483647
local getOptions = getSandboxOptions
function getSandboxOptions()
    local options = getOptions()
    function options:getElecShutModifier() return shutoff end
    function options:set(_, days) shutoff = days end
    return options
end
local getSquares = getCell
function getCell()
    local cell = getSquares()
    function cell:getAnimals() return javaList({}) end
    return cell
end
if not isClient() then
    loadFarming()
    for _, name in pairs({ "Distribution_BagsAndContainers", "Distribution_BinJunk", "Distribution_ClosetJunk", "Distribution_CounterJunk", "Distribution_DeskJunk",
            "Distribution_ShelfJunk", "Distribution_SideTableJunk", "Distributions" }) do
        require("Items/" .. name)
    end
end

-- ---------------------------------------------------------------- the files
local problems = {}
for i = 1, #MOD_FILES do
    local isDone, message = pcall(require, (MOD_FILES[i]:gsub("^%l+/", ""):gsub("%.lua$", "")))
    if not isDone then problems[#problems + 1] = MOD_FILES[i] .. ": " .. tostring(message) end
end
check("all " .. #MOD_FILES .. " files of the mod load without an error", #problems == 0, table.concat(problems, "\n"))

-- ---------------------------------------------------------------- a world starts, and time passes
local player = { variables = {} }
function player:setVariable(name, value) self.variables[name] = value end
local function startWorld()
    fire("OnGameBoot")
    if SIDE ~= "client" then for _, name in pairs({ "OnPreDistributionMerge", "OnDistributionMerge", "OnPostDistributionMerge" }) do fire(name) end end
    fire("OnLoadedTileDefinitions")
    fire("OnInitGlobalModData")
    if SIDE ~= "server" then fire("OnCreatePlayer", 0, player) end
end
startWorld()
if SIDE ~= "server" then
    check("the big farms are ready for the screen", changedTiles > 1000, changedTiles)
    check("the player can defend with a knife", player.variables.UnofficialProjectZomboidPatchNoKnifeDefense == false)
end
check("the feeding troughs are watched on every side", watchedTiles > 20, watchedTiles)
check("the power stays on", shutoff == 1000000, shutoff)
check("only the side with the loot tables corrects them", isParsed == (SIDE ~= "client"))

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
        serverRound(true)
        for _ = 1, 3 do serverRound() end
    end
end
passDays(2)
check("the world runs for two days without an error", #errors == 0, errors[1])
if farm then
    check("crops notice the weather", season.currentTemp == temperature or season.currentTemp ~= -1, season.currentTemp)
    crops[4].hasSeed = true
    crops[4]:killThis()
    check("a dead plant has no seeds", crops[4].hasSeed == false)
end

-- ---------------------------------------------------------------- the same with everything switched off
errors, SandboxVars.UnofficialProjectZomboidPatch = {}, setmetatable({}, { __index = function() return false end })
isParsed, shutoff, changedTiles = false, 2147483647, 0
startWorld()
passDays(1)
check("with all switches off, the mod does nothing", not isParsed and shutoff == 2147483647 and changedTiles == 0)
if SIDE ~= "server" then check("also the animations are off", player.variables.UnofficialProjectZomboidPatchNoKnifeDefense and player.variables.UnofficialProjectZomboidPatchNoHeadacheWithSpear) end
check("and the world runs without an error", #errors == 0, errors[1])
