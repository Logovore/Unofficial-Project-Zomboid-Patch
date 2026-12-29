-- Test tool only, never part of the mod.
-- What the game's farming code expects to find, and what isn't running here: the clock, the weather, the land, the players and the network.
-- The farming itself is the game's own code. stand_ins.lua has the rest.

-- ---------------------------------------------------------------- the clock and the weather
tens = 9 * 6                        -- steps of ten minutes since the first midnight
month = 5                           -- 1 is January
local worldData = {}
GameTime = { getInstance = function() return getGameTime() end }
function getGameTime()
    return {
        getTimeOfDay = function() return (tens % 144) / 6 end,
        getDay = function() return math.floor(tens / 144) % 30 end,
        getMonth = function() return month - 1 end,
        getWorldAgeHours = function() return tens / 6 end,
        getModData = function() return worldData end,
        isDay = function() return tens % 144 >= 6 * 6 and tens % 144 < 21 * 6 end,
        getMultiplier = function() return 1 end,
    }
end

---What the weather really is like. The temperature is in °C, and rain and clouds go from 0 to 1.
temperature, rain, clouds, seasonName = 20, 0, 0, "Spring"
function getClimateManager()
    return {
        getSeasonName = function() return seasonName end,
        getSeason = function() return { getDawn = function() return 6 end } end,
        getPrecipitationIntensity = function() return rain end,
        getTemperature = function() return temperature end,
        getCloudIntensity = function() return clouds end,
    }
end
RainManager = { isRaining = function() return rain > 0 end }

-- The game's old weather script starts like this, and nothing changes it any more.
weather = "sunny"
season = { weather = "normal", moonCycle = 10, currentTemp = -1 }

---The rooms on the map, as lists of the numbers minX, minY, maxX, maxY and z, and a name. The game knows them all, also on unloaded land.
rooms = {}
local function getRoomDef(x, y, z)
    for i = 1, #rooms do
        local room = rooms[i]
        if x >= room[1] and y >= room[2] and x <= room[3] and y <= room[4] and z == room[5] then
            return { getName = function() return room[6] end }
        end
    end
    return nil
end
function getWorld()
    return {
        getWeather = function() return weather end,
        setWeather = function(_, value) weather = value end,
        getMetaGrid = function() return { getRoomAt = function(_, x, y, z) return getRoomDef(x, y, z) end } end,
    }
end

SandboxVars.PlantResilience = 3
sandbox = { PlantGrowingSeasons = true, KillInsideCrops = true, FarmingSpeedNew = 1, FarmingAmountNew = 1, PlaceDirtAboveground = false }
function getSandboxOptions()
    return { getOptionByName = function(_, name) return { getValue = function() return sandbox[name] end } end }
end

-- ---------------------------------------------------------------- the players of a server
serverOptions = { SleepAllowed = false }
function getServerOptions() return { getBoolean = function(_, name) return serverOptions[name] end } end

---`sees` says whether messages reach the player's game: it has to be near enough, and it has to have the land loaded.
---`copy` is what this game knows of each plant.
players = {}
function addPlayer(name, sees, x, y)
    local id = #players
    local player = { name = name, alive = true, asleep = false, sees = sees, copy = {}, x = x, y = y }
    function player:getOnlineID() return id end
    function player:getX() return self.x end
    function player:getY() return self.y end
    function player:isAlive() return self.alive end
    function player:isAsleep() return self.asleep end
    function player:getPerkLevel() return 5 end
    function player:getInventory() return { AddItems = function() return {} end } end
    players[#players + 1] = player
    return player
end
function getOnlinePlayers() return javaList(players) end
function sendAddItemsToContainer() end

-- ---------------------------------------------------------------- the network
messages = 0                        -- how many times a plant's data went out
lost = 0                            -- and how many times the server threw it away
fast = false                        -- does the server run fast because everybody is asleep?

function copyOf(data)
    local copy = {}
    for key, value in pairs(data) do copy[key] = type(value) == "table" and copyOf(value) or value end
    return copy
end
function nameOf(square) return square.x .. "," .. square.y .. "," .. square.z end
local function tell(object)
    for i = 1, #players do
        if players[i].sees then players[i].copy[nameOf(object.square)] = copyOf(object.data) end
    end
end

---One round of the server's main loop. It decides at the end whether the next one is fast, like GameServer.
function serverRound(isStep, isStepLast)
    if isStep and not isStepLast then tens = tens + 1 fire("EveryTenMinutes") end
    fire("OnTick")
    if isStep and isStepLast then tens = tens + 1 fire("EveryTenMinutes") end
    local living, asleep = 0, 0
    for i = 1, #players do
        if players[i].alive then
            living = living + 1
            if players[i].asleep then asleep = asleep + 1 end
        end
    end
    fast = serverOptions.SleepAllowed and living > 0 and living == asleep
end

-- ---------------------------------------------------------------- the land and what stands on it
IsoObjectChange = { NAME = "name", SPRITE = "sprite" }
IsoFlagType, IsoObjectType, IsoPropertyType = {}, {}, {}
ISRemovePlantCursor = { getRemovableObject = function() return nil end }

IsoObject = {}
function IsoObject.new(square, sprite, name)
    local object = { square = square, sprite = sprite, name = name, data = {} }
    function object:getSquare() return self.square end
    function object:getModData() return self.data end
    function object:hasModData() return true end
    function object:getName() return self.name end
    function object:setName(name) self.name = name end
    function object:getSpriteName() return self.sprite end
    function object:setSpriteFromName(name) self.sprite = name end
    function object:getSprite() return nil end
    function object:getAttachedAnimSprite() return nil end
    function object:setSpecialTooltip() end
    function object:sendObjectChange() end
    function object:transmitCompleteItemToClients() tell(self) end
    function object:transmitModData()
        if fast then lost = lost + 1 return end
        messages = messages + 1
        self.messages = (self.messages or 0) + 1
        self.lastMessage = tens
        tell(self)
    end
    return object
end

---z is the floor: 0 is the ground, and below it are the cellars.
---@return table square one that isn't on the map yet
function makeSquare(x, y, z, isOutside)
    local square = { x = x, y = y, z = z, objects = {}, data = {}, isLoaded = true, isOutside = function() return isOutside end }
    function square:getX() return self.x end
    function square:getY() return self.y end
    function square:getZ() return self.z end
    function square:getModData() return self.data end
    function square:getObjects() return javaList(self.objects) end
    function square:HasTree() return false end
    function square:hasGrave() return false end
    function square:isFree() return true end
    function square:getFloor() return nil end
    function square:getRoom()
        local roomDef = getRoomDef(self.x, self.y, self.z)
        return roomDef and { getRoomDef = function() return roomDef end }
    end
    function square:setHasFlies() end
    function square:AddTileObject(object) self.objects[#self.objects + 1] = object end
    function square:transmitRemoveItemFromSquare(object)
        fire("OnObjectAboutToBeRemoved", object)
        for i = 1, #self.objects do if self.objects[i] == object then table.remove(self.objects, i) break end end
        for i = 1, #players do if players[i].sees then players[i].copy[nameOf(self)] = nil end end
    end
    return square
end

local land = {}
---Puts a square on the map.
function newSquare(x, y, z, isOutside)
    local square = makeSquare(x, y, z, isOutside)
    land[nameOf(square)] = square
    return square
end
function getCell()
    return { getGridSquare = function(_, x, y, z)
        local square = land[x .. "," .. y .. "," .. z]
        return square and square.isLoaded and square or nil
    end }
end

-- ---------------------------------------------------------------- the game's list of plants, which is a Java class
savedKeys = {}
---The server has one, and each player's game has one.
function newGlobalObjectSystem()
    local system = { objects = {}, data = {} }
    function system:getModData() return self.data end
    function system:setModDataKeys() end
    function system:setObjectModDataKeys(keys) savedKeys = keys end
    function system:loadedWorldVersion() return 0 end
    function system:getObjectCount() return #self.objects end
    function system:getObjectByIndex(i) return self.objects[i + 1] end
    function system:getObjectAt(x, y, z)
        for i = 1, #self.objects do
            local object = self.objects[i]
            if object.x == x and object.y == y and object.z == z then return object end
        end
        return nil
    end
    function system:getObjectsAdjacentTo(x, y, z)
        local found = {}
        for i = 1, #self.objects do
            local object = self.objects[i]
            if object.z == z and math.abs(object.x - x) <= 1 and math.abs(object.y - y) <= 1 then found[#found + 1] = object end
        end
        return javaList(found)
    end
    function system:finishedWithList() end
    function system:newObject(x, y, z)
        local object = { x = x, y = y, z = z, data = {} }
        function object:getModData() return self.data end
        function object:getX() return self.x end
        function object:getY() return self.y end
        function object:getZ() return self.z end
        self.objects[#self.objects + 1] = object
        return object
    end
    ---The game empties the table of an object that it removes. For a plant, that is the plant's own Lua table.
    function system:removeObject(object)
        for i = 1, #self.objects do if self.objects[i] == object then table.remove(self.objects, i) break end end
        table.wipe(object.data)
    end
    function system:sendCommand() end
    function system:addGlobalObjectOnClient() end
    function system:removeGlobalObjectOnClient() end
    function system:updateGlobalObjectOnClient() end
    return system
end
SGlobalObjects = { getSystemCount = function() return 0 end, registerSystem = newGlobalObjectSystem }
CGlobalObjects = { getSystemCount = function() return 0 end, registerSystem = newGlobalObjectSystem }

---Loads the game's farming code.
function loadFarming()
    local files = { "ISBaseObject", "luautils", "Farming/farming_vegetableconf", "Farming/farming_vegetableconf_herbs",
        "Farming/farming_vegetableconf_herbs_sprites", "Farming/farming_vegetableconf_vegetables", "Farming/farming_vegetableconf_vegetables_sprites",
        "Farming/SPlantGlobalObject", "Farming/SFarmingSystem", "Farming/farmingCommands" }
    for i = 1, #files do require(files[i]) end
end

---Starts the game's farming.
---@return table farm the game's SFarmingSystem
function startFarming()
    fire("OnSGlobalObjectSystemInit")
    return SFarmingSystem.instance
end

---Lets the time pass in steps of ten minutes, without a server.
---@param hours number
function passTime(hours)
    for _ = 1, hours * 6 do
        tens = tens + 1
        fire("EveryTenMinutes")
    end
end

---Digs a furrow, and sows and waters it.
---@param farm table the game's SFarmingSystem
---@param square table
---@param typeOfSeed string? without it, the furrow stays empty
---@return table plant
function growCrop(farm, square, typeOfSeed)
    farm:plow(square)
    local plant = farm:getLuaObjectOnSquare(square)
    if typeOfSeed then
        plant:seed(typeOfSeed, 5)
        plant:water(nil, 8)
    end
    return plant
end
