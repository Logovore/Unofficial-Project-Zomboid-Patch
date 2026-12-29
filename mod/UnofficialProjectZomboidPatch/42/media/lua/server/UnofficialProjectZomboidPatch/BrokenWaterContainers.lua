-- Unofficial Project Zomboid Patch: water containers and drying racks that a crash has broken work again.
--
-- The components of an object hold what it can do, such as a barrel's water. While its land isn't loaded, the game keeps them in a file of
-- their own, entity_data.bin (GameEntityManager). If the game or the server crashes before it has saved both this file and the land, the
-- components are lost, and the game never makes new ones. The barrel then has no options and takes no water. The same goes for wells, pots
-- on the ground, feeding troughs and drying racks. This file gives them new components when their land loads, as if they were just built.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In squares.
local CHUNK_SIZE = 8

---The game keeps only one function for each sprite and priority, so this is a number that no other mod is likely to have. The game's own
---functions have 5. The ones with a higher number run first, and a container has to work before the others look at it.
local PRIORITY = 1042

---In liters. Real troughs take 50 or more. One that has lost its components takes 0.05.
local SMALLEST_TROUGH = 1

---A joined player's game asks the server for the components of an object once a minute of game time, and not more often than this.
local MOST_REQUESTS = 10

---@class UnofficialProjectZomboidPatch.WaitingObject
---@field object IsoObject
---@field requests integer

---Objects that wait for the server's answer in a joined player's game
---@type UnofficialProjectZomboidPatch.WaitingObject[]
local waitingObjects = {}

---Some land comes from the server's files before the server has loaded and repaired it. So a joined player's game asks for the components.
---@param object IsoObject
local function askServer(object)
    -- The game marks an object with this component while the others are stored elsewhere, and asks the server for them when it adds the
    -- object to the world.
    if not object:hasComponent(ComponentType.MetaTag) then
        GameEntityFactory.AddComponent(object, ComponentType.MetaTag:CreateComponent())
        object:addToWorld()
    end
    waitingObjects[#waitingObjects + 1] = { object = object, requests = 1 }
end

---The server can't answer before it has loaded the land itself. The answer takes the mark away.
local function askServerAgain()
    for i = #waitingObjects, 1, -1 do
        local waiting = waitingObjects[i]
        local isWaiting = waiting.object:getObjectIndex() ~= -1 and waiting.object:hasComponent(ComponentType.MetaTag)
        if isWaiting and waiting.requests < MOST_REQUESTS then
            waiting.requests = waiting.requests + 1
            waiting.object:sendRequestSyncGameEntity()
        else
            table.remove(waitingObjects, i)
        end
    end
end

---@param object IsoObject
---@return boolean
local function hasLostComponents(object)
    -- In a joined player's game, the mark is there until the server has answered.
    return not object:hasComponents() or object:hasComponent(ComponentType.MetaTag)
end

---Barrels, wells and drying racks
---@param object IsoObject
local function checkEntity(object)
    if not hasLostComponents(object) or not Switches.isOn("BrokenWaterContainers") then return end

    if isClient() then
        askServer(object)
        return
    end
    GameEntityFactory.CreateIsoEntityFromCellLoading(object)
    -- The game has added the object already, but without its components.
    object:addToWorld()
end

---@param trough IsoFeedingTrough
---@return boolean
local function takesWater(trough)
    local fluidContainer = trough:getFluidContainer()
    return fluidContainer ~= nil and fluidContainer:getCapacity() >= SMALLEST_TROUGH
end

---@param object IsoObject
local function checkTrough(object)
    if not instanceof(object, "IsoFeedingTrough") then return end

    ---@cast object IsoFeedingTrough
    local isMaster, food = object:getMasterTrough() == object, object:getContainer()
    -- A trough holds either water or food, and only one of its halves holds it.
    if not isMaster or takesWater(object) or food and not food:isEmpty() or not Switches.isOn("BrokenWaterContainers") then return end

    if isClient() then
        askServer(object)
        return
    end
    object:createFluidContainer()
    object:addToWorld()
end

---@param worldObject IsoWorldInventoryObject
local function checkItem(worldObject)
    local item = worldObject:getItem()
    if not item or item:getFluidContainerFromSelfOrWorldItem() then return end

    -- The game stores a component elsewhere only if rain can fill the item.
    local fluidContainerScript = item:getScriptItem():getComponentScriptFor(ComponentType.FluidContainer)
    ---@cast fluidContainerScript FluidContainerScript?
    if not fluidContainerScript or fluidContainerScript:getRainCatcher() <= 0 then return end

    if isClient() then
        askServer(worldObject)
        return
    end
    GameEntityFactory.AddComponent(worldObject, ComponentType.FluidContainer:CreateComponentFromScript(fluidContainerScript))
    worldObject:addToWorld()
end

---@param chunk IsoChunk
local function checkItemsOnGround(chunk)
    -- Nothing on new land can have been lost.
    if chunk:isNewChunk() or not Switches.isOn("BrokenWaterContainers") then return end

    for z = chunk:getMinLevel(), chunk:getMaxLevel() do
        for x = 0, CHUNK_SIZE - 1 do
            for y = 0, CHUNK_SIZE - 1 do
                local square = chunk:getGridSquare(x, y, z)
                local worldObjects = square and square:getWorldObjects()
                for i = 0, worldObjects and worldObjects:size() - 1 or -1 do
                    checkItem(worldObjects:get(i))
                end
            end
        end
    end
end

---@param entityScript GameEntityScript
---@return boolean
local function canLoseComponents(entityScript)
    local componentTypes = ComponentType.GetList()
    for i = 0, componentTypes:size() - 1 do
        local componentType = componentTypes:get(i)
        if componentType:isRunInMeta() and entityScript:containsComponent(componentType) then return true end
    end
    return false
end

---Tells the game which objects to report when their land loads. Mods can add their own ones, so this waits until all of them are known.
local function watchSprites()
    local objectInfos = SpriteConfigManager.GetObjectInfoList()
    for i = 0, objectInfos:size() - 1 do
        local spriteConfig = objectInfos:get(i):getScript()
        local entityScript = spriteConfig:getParent()
        ---@cast entityScript GameEntityScript
        if canLoseComponents(entityScript) then
            local sprites = spriteConfig:getAllTileNames()
            for j = 0, sprites:size() - 1 do
                MapObjects.OnLoadWithSprite(sprites:get(j), checkEntity, PRIORITY)
            end
        end
    end
    for _, trough in pairs(FeedingTroughDef) do
        -- A trough of another mod can have tiles for only one direction.
        for _, sprites in pairs({ trough.spriteW, trough.spriteN }) do MapObjects.OnLoadWithSprite(sprites, checkTrough, PRIORITY) end
    end
end

Events.OnLoadedTileDefinitions.Add(watchSprites)
Events.LoadChunk.Add(checkItemsOnGround)
if isClient() then Events.EveryOneMinute.Add(askServerAgain) end
