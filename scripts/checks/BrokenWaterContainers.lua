-- Test tool only, never part of the mod.
-- Land that the game puts away and loads again. The stand-ins follow GameEntityManager, GameEntityFactory, MapObjects, IsoFeedingTrough and
-- IsoWorldInventoryObject. The list of the feeding troughs is the game's own.

require("FeedingTrough/Definitions/FeedingTroughDefinitions")
local TROUGH, OTHER_HALF = FeedingTroughDef.doublemetal.spriteW[1], FeedingTroughDef.doublemetal.spriteW[2]
local BARREL, RACK, TABLE = "carpentry_02_54", "vegetation_drying_01_20", "furniture_tables_high_01_1"

-- ---------------------------------------------------------------- components
---@param staysAwake boolean whether it goes on while its land isn't loaded, such as a barrel that catches rain
local function newType(staysAwake)
    local componentType = {}
    function componentType:isRunInMeta() return staysAwake end
    function componentType:CreateComponent() return { type = self } end
    function componentType:CreateComponentFromScript(script)
        return { type = self, amount = 0, rain = script.rain, getCapacity = function() return script.capacity end }
    end
    return componentType
end
ComponentType = { FluidContainer = newType(true), DryingCraftLogic = newType(true), SpriteConfig = newType(false), MetaTag = newType(false) }
function ComponentType.GetList() return javaList({ ComponentType.SpriteConfig, ComponentType.FluidContainer, ComponentType.DryingCraftLogic, ComponentType.MetaTag }) end

local function newFluidScript(capacity, rain) return { type = ComponentType.FluidContainer, capacity = capacity, rain = rain, getRainCatcher = function() return rain end } end
---What the game's scripts say about these tiles
local scripts = {
    [BARREL] = { { type = ComponentType.SpriteConfig }, newFluidScript(400, 0.4) },
    [RACK] = { { type = ComponentType.SpriteConfig }, { type = ComponentType.DryingCraftLogic } },
    [TABLE] = { { type = ComponentType.SpriteConfig } },
}
SpriteConfigManager = { GetObjectInfoList = function()
    local infos = {}
    for sprite, components in pairs(scripts) do
        local entity = { containsComponent = function(_, componentType)
            for i = 1, #components do if components[i].type == componentType then return true end end
            return false
        end }
        local config = { getParent = function() return entity end, getAllTileNames = function() return javaList({ sprite }) end }
        infos[#infos + 1] = { getScript = function() return config end }
    end
    return javaList(infos)
end }

-- ---------------------------------------------------------------- objects
---What the game keeps in entity_data.bin: the components of the objects whose land isn't loaded
local file = {}

---@param javaType string
---@param sprite string?
local function newObject(javaType, sprite)
    local object = { javaType = javaType, sprite = sprite, components = {}, index = 1, requests = 0 }
    function object:get(componentType)
        for i = 1, #self.components do if self.components[i].type == componentType then return self.components[i], i end end
        return nil
    end
    function object:put(component)
        local _, i = self:get(component.type)
        self.components[i or #self.components + 1] = component
    end
    function object:hasComponents() return #self.components > 0 end
    function object:hasComponent(componentType) return self:get(componentType) ~= nil end
    function object:getFluidContainer() return self:get(ComponentType.FluidContainer) end
    function object:getObjectIndex() return self.index end
    function object:sendRequestSyncGameEntity() if self:hasComponent(ComponentType.MetaTag) then self.requests = self.requests + 1 end end
    ---Follows GameEntityManager.RegisterEntity()
    function object:addToWorld()
        if not self:hasComponents() then return end
        if isClient() then return self:sendRequestSyncGameEntity() end

        local _, mark = self:get(ComponentType.MetaTag)
        if mark then
            table.remove(self.components, mark)
            if not file[self] then return end
            for i = 1, #file[self] do self:put(file[self][i]) end
            file[self] = nil
        end
        self.isRegistered = true
    end
    ---Follows GameEntityManager.UnregisterEntity()
    function object:putAway()
        for i = 1, #self.components do
            local component = self.components[i]
            -- A bottle doesn't catch rain, so it has nothing to do in the meantime.
            if self.isRegistered and component.type:isRunInMeta() and component.rain ~= 0 then
                file[self], self.components = self.components, { { type = ComponentType.MetaTag } }
                break
            end
        end
        self.isRegistered = false
    end
    return object
end
GameEntityFactory = {}
function GameEntityFactory.AddComponent(object, component) object:put(component) end
function GameEntityFactory.CreateIsoEntityFromCellLoading(object)
    if object:hasComponents() then error("Calling CreateEntity on entity that already has components.") end
    for i = 1, #scripts[object.sprite] do
        local script = scripts[object.sprite][i]
        object:put(script.type:CreateComponentFromScript(script))
    end
end

local function newTrough(sprite, master)
    local trough = newObject("IsoFeedingTrough", sprite)
    function trough:getMasterTrough() return master or self end
    function trough:getContainer() return self.food and { isEmpty = function() return self.food == 0 end } or nil end
    function trough:createFluidContainer() self:put(ComponentType.FluidContainer:CreateComponentFromScript(newFluidScript(100, 0.55))) end
    return trough
end
---@param fluidScript table? what the game's script says about the water that the item holds
local function newItem(fluidScript)
    local worldObject = newObject("IsoWorldInventoryObject")
    local item = {}
    function item:getFluidContainerFromSelfOrWorldItem() return worldObject:getFluidContainer() end
    function item:getScriptItem() return { getComponentScriptFor = function() return fluidScript end } end
    function worldObject:getItem() return item end
    if fluidScript then worldObject:put(ComponentType.FluidContainer:CreateComponentFromScript(fluidScript)) end
    return worldObject
end

-- ---------------------------------------------------------------- land
---The functions that wait for a tile, by the tile and their priority
local waiting = {}
MapObjects = { OnLoadWithSprite = function(sprites, work, priority)
    for _, sprite in pairs(type(sprites) == "string" and { sprites } or sprites) do
        waiting[sprite] = waiting[sprite] or {}
        waiting[sprite][priority] = work
    end
end }
---The game's own functions have this priority. They have to find a container that works.
local isReadyForGame = {}
MapObjects.OnLoadWithSprite({ BARREL, RACK, TROUGH }, function(object) isReadyForGame[object] = object:hasComponents() end, 5)

---Follows IsoChunk.doLoadGridsquare(). The objects stand in one square on the ground, and the items lie in one on the first floor.
---@return integer squares how many squares somebody has asked for
local function loadLand(objects, items, isNew)
    for i = 1, #objects do
        local object = objects[i]
        -- The game makes each trough with a container that takes 0.05 liters, and then puts the real one in its place.
        if object.javaType == "IsoFeedingTrough" and not object:getFluidContainer() then object:put(ComponentType.FluidContainer:CreateComponentFromScript(newFluidScript(0.05, 0))) end
        object:addToWorld()
        local priorities = {}
        for priority in pairs(waiting[object.sprite] or {}) do priorities[#priorities + 1] = priority end
        table.sort(priorities, function(a, b) return a > b end)
        for j = 1, #priorities do waiting[object.sprite][priorities[j]](object) end
    end
    for i = 1, #items do items[i]:addToWorld() end
    local squares = 0
    fire("LoadChunk", {
        isNewChunk = function() return isNew or false end,
        getMinLevel = function() return 0 end,
        getMaxLevel = function() return 1 end,
        getGridSquare = function(_, x, y, z)
            squares = squares + 1
            if x == 7 and y == 7 and z == 1 then return { getWorldObjects = function() return javaList(items) end } end
            return x == 0 and y == 0 and z == 0 and { getWorldObjects = function() return javaList({}) end } or nil
        end,
    })
    return squares
end
local function putAwayAll(...)
    for _, list in pairs({ ... }) do for i = 1, #list do list[i]:putAway() end end
end

---How many liters it takes, or 0
local function capacity(object)
    local container = object:getFluidContainer()
    return container and container:getCapacity() or 0
end

loadFix()
fire("OnLoadedTileDefinitions")

-- ---------------------------------------------------------------- one player, or a server
local barrel, rack, trough, pot = newObject("IsoThumpable", BARREL), newObject("IsoThumpable", RACK), newTrough(TROUGH), newItem(newFluidScript(1.5, 0.8))
local otherHalf, foodTrough = newTrough(OTHER_HALF, trough), newTrough(TROUGH)
local plank, bottle, woodenTable = newItem(), newItem(newFluidScript(1, 0)), newObject("IsoObject", TABLE)
local objects, items = { barrel, rack, trough, otherHalf, foodTrough, woodenTable }, { plank, pot, bottle }
for _, object in pairs({ barrel, rack, woodenTable }) do GameEntityFactory.CreateIsoEntityFromCellLoading(object) end
trough:createFluidContainer()
foodTrough.food = 12
loadLand(objects, items, true)
barrel:getFluidContainer().amount, trough:getFluidContainer().amount, pot:getFluidContainer().amount = 40, 30, 1
putAwayAll(objects, items)
loadLand(objects, items)
check("without a crash, everything comes back with its water", capacity(barrel) == 400 and barrel:getFluidContainer().amount == 40
    and trough:getFluidContainer().amount == 30 and pot:getFluidContainer().amount == 1 and rack:hasComponent(ComponentType.DryingCraftLogic))

putAwayAll(objects, items)
file = {}
isReadyForGame = {}
loadLand(objects, items)
checkBug("after a crash, a rain barrel takes no water", capacity(barrel) == 0, capacity(barrel))
checkBug("after a crash, a drying rack has no recipes", not rack:hasComponent(ComponentType.DryingCraftLogic))
checkBug("after a crash, a feeding trough takes only 0.05 liters", capacity(trough) == 0.05, capacity(trough))
checkBug("after a crash, a pot on the ground takes no water", capacity(pot) == 0, capacity(pot))
check("a trough with food keeps to food", capacity(foodTrough) == 0.05, capacity(foodTrough))
check("the other half of a trough stays as it is", capacity(otherHalf) == 0.05, capacity(otherHalf))
check("things that can't lose anything stay as they are", not plank:hasComponents() and capacity(bottle) == 1 and #woodenTable.components == 1)

if IS_FIXED then
    check("the game's own functions already find containers that work", isReadyForGame[barrel] and isReadyForGame[rack] and isReadyForGame[trough])
    check("the game knows them again", barrel.isRegistered and rack.isRegistered and trough.isRegistered and pot.isRegistered)
    barrel:getFluidContainer().amount, trough:getFluidContainer().amount, pot:getFluidContainer().amount = 25, 20, 1.5
    putAwayAll(objects, items)
    loadLand(objects, items)
    check("a repaired container keeps its water from then on", barrel:getFluidContainer().amount == 25 and trough:getFluidContainer().amount == 20
        and pot:getFluidContainer().amount == 1.5)
    check("on new land, nothing is searched", loadLand({}, {}, true) == 0)
    check("tiles that can't break aren't watched", waiting[TABLE] == nil)
end
check("no errors", #errors == 0, errors[1])

-- ---------------------------------------------------------------- the game of a player who has joined a server
if IS_FIXED then
    SIDE, waiting, file, errors = "client", {}, {}, {}
    load(FIX_FILE)
    fire("OnLoadedTileDefinitions")

    -- The server's file has land where a crash has taken everything, and land that is as it should be, with the mark.
    local broken, marked = newObject("IsoThumpable", BARREL), newObject("IsoThumpable", BARREL)
    local brokenTrough, brokenPot = newTrough(TROUGH), newItem(newFluidScript(1.5, 0.8))
    marked.components, brokenPot.components = { { type = ComponentType.MetaTag } }, {}
    local all = { broken, marked, brokenTrough, brokenPot }
    loadLand({ broken, marked, brokenTrough }, { brokenPot })
    local function countRequests()
        local counts = {}
        for i = 1, #all do counts[i] = all[i].requests end
        return table.concat(counts, " ")
    end
    check("a joined player's game asks the server for what is missing, once for each object", countRequests() == "1 1 1 1", countRequests())

    ---Follows GameEntity.receiveSyncEntity(): the server's components replace all others.
    local function answer(object, script) object.components = { script.type:CreateComponentFromScript(script) } end
    answer(marked, newFluidScript(400, 0.4))
    answer(brokenPot, newFluidScript(1.5, 0.8))
    fire("EveryOneMinute")
    check("it asks again a minute later, but only for those without an answer", countRequests() == "2 1 2 1", countRequests())
    answer(brokenTrough, newFluidScript(100, 0.55))
    broken.index = -1
    fire("EveryOneMinute")
    check("it doesn't ask for an object that is gone", countRequests() == "2 1 2 1", countRequests())

    local silent = newObject("IsoThumpable", BARREL)
    loadLand({ silent }, {})
    for _ = 1, 100 do fire("EveryOneMinute") end
    check("it gives up after ten requests", silent.requests == 10, silent.requests)
    check("no errors in a joined player's game", #errors == 0, errors[1])
end
