-- Test tool only, never part of the mod.
-- The game's own action, with a stand-in for the hutch that follows IsoHutch.addAnimalInside().

require("TimedActions/ISTimedActionQueue")
require("TimedActions/Animals/ISPutAnimalInHutch")
loadFix()

local function newChicken(place)
    local chicken = {}
    function chicken:getData() return { getPreferredHutchPosition = function() return place end, setPreferredHutchPosition = function(_, value) place = value end } end
    function chicken:getBehavior() return { setHourBeforeLeavingHutch = function() end } end
    return chicken
end

local PLACES, NEST_BOXES = 4, 2
---@param inPlaces integer how many places have a chicken
---@param inBoxes integer how many nest boxes have one. These keep their places too.
---@param dead integer how many places have a dead one
local function newHutch(inPlaces, inBoxes, dead)
    local hutch = { places = {}, boxes = {}, bodies = {} }
    for i = 0, inPlaces - 1 do hutch.places[i] = newChicken(i) end
    for i = 0, inBoxes - 1 do hutch.boxes[i] = newChicken(inPlaces + i) end
    for i = 0, dead - 1 do hutch.bodies[inPlaces + inBoxes + i] = {} end
    -- As in the game, the last number is the number of nest boxes minus one.
    function hutch:getMaxNestBox() return NEST_BOXES - 1 end
    function hutch:getMaxAnimals() return PLACES end
    function hutch:getAnimal(place) return self.places[place] end
    function hutch:getDeadBody(place) return self.bodies[place] end
    function hutch:getAnimalInNestBox(box) return self.boxes[box] end
    local function isOccupied(place)
        for box = 0, NEST_BOXES - 1 do
            if hutch.boxes[box] and hutch.boxes[box]:getData():getPreferredHutchPosition() == place then return true end
        end
        return hutch.places[place] ~= nil or hutch.bodies[place] ~= nil
    end
    function hutch:addAnimalInside(chicken)
        local data = chicken:getData()
        if data:getPreferredHutchPosition() == -1 then data:setPreferredHutchPosition(ZombRand(0, PLACES)) end
        if isOccupied(data:getPreferredHutchPosition()) then
            local free
            for place = 0, PLACES - 1 do if not isOccupied(place) then free = place end end
            if not free then return false end
            data:setPreferredHutchPosition(free)
        end
        self.places[data:getPreferredHutchPosition()] = chicken
        return true
    end
    return hutch
end

---Puts a chicken into the hutch and tells where it is after that.
---@return string where
---@return string? message
local function put(hutch, ownPlace)
    local character, chicken = newCharacter(), newChicken(ownPlace)
    local item = { javaType = "AnimalInventoryItem", getAnimal = function() return chicken end }
    local hand = item
    function character:getPrimaryHandItem() return hand end
    function character:setPrimaryHandItem(value) hand = value end
    function character:setSecondaryHandItem() end
    function character:getInventory() return { Remove = function() end } end
    ISTimedActionQueue.add(ISPutAnimalInHutch:new(character, hutch))
    workUntilDone(character)
    for place = 0, PLACES + 5 do if hutch.places[place] == chicken then return "in the hutch", character.says[1] end end
    return hand and "in the hands" or "nowhere", character.says[1]
end
function sendRemoveItemFromContainer() end

local MESSAGE = "IGUI_PutAnimalInHutch_HutchFull"
local sides = { "single-player", "client" }
for i = 1, #sides do
    SIDE = sides[i]
    local place = i == 1 and " (single-player)" or " (server)"
    local where, message = put(newHutch(4, 0, 0), -1)
    checkBug("a chicken that doesn't fit into a full hutch is gone" .. place, where == "nowhere", where)
    checkBug("and nobody says that the hutch is full" .. place, message ~= MESSAGE, message)
    where = put(newHutch(2, 2, 0), -1)
    checkBug("the same when some of the chickens sit in nest boxes" .. place, where == "nowhere", where)
    where = put(newHutch(3, 0, 1), 2)
    checkBug("and with a dead one inside" .. place, where == "nowhere", where)
    where, message = put(newHutch(3, 0, 0), -1)
    check("a chicken that fits goes in" .. place, where == "in the hutch" and message == nil, where)
    where = put(newHutch(2, 1, 0), 0)
    check("also when its own place is taken, but another one is free" .. place, where == "in the hutch", where)
    where = put(newHutch(4, 0, 0), 9)
    check("the game's own rule stays: a place from a larger hutch still counts" .. place, where == "in the hutch", where)
end
