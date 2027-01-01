-- Test tool only, never part of the mod.
-- A player picks up a crate and puts it down again, many times, with the game's own functions.

local SPRITE = "carpentry_01_19"                              -- the simplest crate that players can build
local MOVES = 30

---A Java object that answers every question with nothing, except what the check gives it
---@param values table?
local function newSilent(values) return setmetatable(values or {}, { __index = function() return function() end end }) end
---Java's constants. Each one is its own name.
local function newNames() return setmetatable({}, { __index = function(_, name) return name end }) end

IsoFlagType, IsoObjectType, IsoPropertyType, ComponentType = newNames(), newNames(), newNames(), newNames()
IsoGridSquare = { ignoreBlockingSprites = newSilent() }
IsoGenerator = newSilent()
GameEntityFactory = newSilent()
function getCore() return newSilent() end
function getCell() return newSilent() end
function getTileOverlays() return newSilent() end
function getSprite(name)
    local properties = newSilent({ has = function(_, property) return property == "solid" end })
    return newSilent({ getName = function() return name end, getProperties = function() return properties end })
end
---The game has this one in Java.
function copyTable(from)
    local copy = {}
    for key, value in pairs(from) do copy[key] = type(value) == "table" and not value.javaType and copyTable(value) or value end
    return copy
end

---@param values table
local function withModData(values)
    local modData
    function values:getModData()
        modData = modData or {}
        return modData
    end
    function values:hasModData() return modData ~= nil end
    return newSilent(values)
end

local function newCrate()
    local crate = withModData({ javaType = "IsoThumpable", health = 1, maxHealth = 1, containers = {} })
    for name, field in pairs({ Name = "name", Health = "health", MaxHealth = "maxHealth", ThumpSound = "thumpSound", CustomColor = "color", KeyId = "keyId" }) do
        crate["get" .. name] = function(self) return rawget(self, field) end
        crate["set" .. name] = function(self, value) self[field] = value end
    end
    function crate:getLockedByCode() return rawget(self, "code") or 0 end
    function crate:setLockedByCode(code) self.code = code end
    function crate:canBeLockByPadlock() return rawget(self, "takesPadlock") == true end
    function crate:setCanBeLockByPadlock(isPossible) self.takesPadlock = isPossible end
    function crate:isLockedByPadlock() return rawget(self, "hasPadlock") == true end
    function crate:setLockedByPadlock(hasPadlock) self.hasPadlock = hasPadlock end
    function crate:getLightSourceRadius() return 0 end
    function crate:getContainerCount() return 0 end
    function crate:getSprite() return getSprite(SPRITE) end
    return crate
end
IsoThumpable = { new = newCrate, GetBreakFurnitureSound = function() return "BreakWood" end }

function instanceItem()
    return withModData({
        javaType = "Moveable",
        ReadFromWorldSprite = function() return true end,
        getConditionMax = function() return 10 end,
        getCondition = function() return 10 end,
    })
end
function sendAddItemToContainer() end

local objects = {}
local square = newSilent({
    getObjects = function() return javaList(objects) end,
    AddSpecialObject = function(_, object) objects[#objects + 1] = object end,
    transmitRemoveItemFromSquare = function(_, object)
        for i = #objects, 1, -1 do if objects[i] == object then table.remove(objects, i) end end
    end,
    getCountertopObject = function() end,
})
local inventory = newSilent()
local character = newSilent({ getInventory = function() return inventory end })
ISMoveableDefinitions = { cheat = true }                       -- nothing breaks by chance

require("luautils")
require("Moveables/ISMoveableSpriteProps")
loadFix()
local movedThing = setmetatable({ isMoveable = true, type = "Object", isoType = "IsoObject", spriteName = SPRITE, rawWeight = 1, weight = 1 }, { __index = ISMoveableSpriteProps })
function movedThing:getTotalTableHeight() return 0 end
function movedThing:getObjectHealth() return 100 end

---@return table item
local function pickUp() return movedThing:pickUpMoveableInternal(character, square, objects[1], nil, SPRITE, true) end
local function putDown(item) movedThing:placeMoveableInternal(character, square, item, SPRITE) end

---How many copies of the notes about a thing are inside one another
local function countCopies(modData)
    local count = 0
    while modData.modData do count, modData = count + 1, modData.modData end
    return count
end

---Everything that players can notice about a crate, apart from the copies
local function describe(crate)
    local notes = {}
    for key, value in pairs(crate:getModData()) do
        if type(value) ~= "table" then notes[#notes + 1] = key .. "=" .. tostring(value) end
    end
    table.sort(notes)
    return table.concat({ tostring(crate:getName()), crate:getHealth(), crate:getMaxHealth(), tostring(crate:getThumpSound()), tostring(crate:getKeyId()), crate:getLockedByCode(),
        tostring(crate:canBeLockByPadlock()), tostring(crate:isLockedByPadlock()), table.concat(notes, " ") }, ", ")
end

local function newFilledCrate()
    local crate = newCrate()
    crate:setName("Nails")
    crate:setHealth(73)
    crate:setMaxHealth(250)
    crate:setThumpSound("ZombieThumpWood")
    crate:setCanBeLockByPadlock(true)
    crate:setLockedByPadlock(true)
    crate:setKeyId(4711)
    crate:setLockedByCode(123)
    crate:getModData()["need:Base.Plank"] = "3"
    crate:getModData().crate_customContainerName = "Nails"
    return crate
end

for _, side in ipairs({ "single-player", "server" }) do
    SIDE = side
    objects = { newFilledCrate() }
    putDown(pickUp())
    local afterOneMove = describe(objects[1])
    SAME(side .. ": a crate after one move", afterOneMove)
    for _ = 2, MOVES do putDown(pickUp()) end
    local copies = countCopies(objects[1]:getModData())
    checkBug(side .. ": the notes about a crate get one more copy with each move", copies == MOVES, copies)
    if IS_FIXED then check(side .. ": there is never more than one copy", copies == 1, copies) end
    check(side .. ": the crate is the same after " .. MOVES .. " moves as after one", #objects == 1 and describe(objects[1]) == afterOneMove, describe(objects[1]))

    -- Somebody has added the mod to a save with a crate that has been moved often.
    local modData = objects[1]:getModData()
    for _ = 1, 200 do modData.modData = copyTable(modData) end
    putDown(pickUp())
    copies = countCopies(objects[1]:getModData())
    if IS_FIXED then check(side .. ": one more move takes away all the old copies", copies == 1, copies) end
    check(side .. ": the crate is the same after that", describe(objects[1]) == afterOneMove, describe(objects[1]))
end
check("no errors", #errors == 0, errors[1])
