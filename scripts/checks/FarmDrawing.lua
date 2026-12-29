-- Test tool only, never part of the mod.
-- Stands in for the game's TileGeometryManager, with the tile properties from the game's own file tileGeometry.txt.
-- TRANSLUCENT_TILES has every tile of the game with the property "Translucent", as "tileset column row".

local farmTilesets, farmTilesetCount = {}, 0
for _, state in pairs({ "", "unhealthy_", "dying_", "dead_", "trampled_" }) do
    for _, name in pairs({ "vegetation_farming_%s01", "vegetation_farming_%s01b", "vegetation_farming_%s02", "vegetation_gardening_%s01" }) do
        farmTilesets[string.format(name, state)], farmTilesetCount = true, farmTilesetCount + 1
    end
end
local function isFarmTile(key) return farmTilesets[key:match("^(%S+)")] end

local translucent, otherRequests
---The game reads the file again for each world.
local function startGame()
    translucent, otherRequests = {}, 0
    for i = 1, #TRANSLUCENT_TILES do translucent[TRANSLUCENT_TILES[i]] = "true" end
end
TileGeometryManager = { getInstance = function() return {
    getTileProperty = function(_, modId, tileset, column, row, property)
        if modId ~= "game" or property ~= "Translucent" then otherRequests = otherRequests + 1 end
        return translucent[tileset .. " " .. column .. " " .. row]
    end,
    setTileProperty = function(_, modId, tileset, column, row, property, value)
        if modId ~= "game" or property ~= "Translucent" then otherRequests = otherRequests + 1 end
        translucent[tileset .. " " .. column .. " " .. row] = value
    end,
} end }

---@return integer farmTiles how many farm plants still have the property
---@return integer otherTiles
local function count()
    local farmTiles, otherTiles = 0, 0
    for key in pairs(translucent) do if isFarmTile(key) then farmTiles = farmTiles + 1 else otherTiles = otherTiles + 1 end end
    return farmTiles, otherTiles
end

local logLines = {}
local function startWorld()
    local originalPrint = print
    logLines = {}
    print = function(text) logLines[#logLines + 1] = text end
    fire("OnLoadedTileDefinitions")
    print = originalPrint
end

loadFix()
if HAS_MOD then check("the fix runs only once, while a world starts", countAllHandlers() == 1 and countHandlers("OnLoadedTileDefinitions") == 1, countAllHandlers()) end

startGame()
local farmTiles, otherTiles = count()
check("the game has farm plants with the property, and other tiles as well", farmTiles > 1900 and otherTiles > 100, farmTiles .. " " .. otherTiles)
startWorld()
local farmTilesLeft, otherTilesLeft = count()
checkBug("the game draws all pictures of farm plants again in every frame", farmTilesLeft == farmTiles, farmTilesLeft)
if IS_FIXED then check("none of the farm plants is left", farmTilesLeft == 0, farmTilesLeft) end
check("the other tiles stay as they are", otherTilesLeft == otherTiles, otherTilesLeft)
check("no other property and no tile of a mod is touched", otherRequests == 0, otherRequests)
check("nothing is written to the log", #logLines == 0, logLines[1])
print("COUNT pictures of farm plants that the game draws again in every frame: " .. farmTilesLeft)

-- Every picture that the game's farming code can give a plant
for _, name in pairs({ "ISBaseObject", "luautils", "Farming/farming_vegetableconf", "Farming/farming_vegetableconf_herbs", "Farming/farming_vegetableconf_herbs_sprites",
        "Farming/farming_vegetableconf_vegetables", "Farming/farming_vegetableconf_vegetables_sprites" }) do
    require(name)
end
local missing = {}
for _, state in pairs({ "sprite", "unhealthySprite", "dyingSprite", "deadSprite", "trampledSprite" }) do
    for crop, sprites in pairs(farming_vegetableconf[state] or {}) do
        for _, sprite in pairs(sprites) do
            local tileset = tostring(sprite):match("^(.+)_%d+$")
            if not (tileset and farmTilesets[tileset]) then missing[#missing + 1] = crop .. " " .. tostring(sprite) end
        end
    end
end
check("every picture that the farming code can give a plant is on one of the " .. farmTilesetCount .. " tilesets", #missing == 0, table.concat(missing, ", "))

if IS_FIXED then
    startGame()
    startWorld()
    check("a second world without closing the game: the same again", count() == 0)
    startGame()
    local farmKeys = {}
    for key in pairs(translucent) do if isFarmTile(key) then farmKeys[#farmKeys + 1] = key end end
    for i = 1, #farmKeys do translucent[farmKeys[i]] = nil end
    startWorld()
    farmTilesLeft, otherTilesLeft = count()
    check("if the game gives farm plants the property no more, nothing goes wrong, and the log says so", farmTilesLeft == 0 and otherTilesLeft == otherTiles
        and #logLines == 1 and logLines[1]:find("look for an update of the mod", 1, true), logLines[1])
end
check("no errors", #errors == 0, errors[1])
