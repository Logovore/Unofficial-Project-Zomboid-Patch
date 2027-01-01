-- Test tool only, never part of the mod.
-- A character carries something in both hands and gets a job, with the game's own queue and its action for putting something down.

require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISUnequipAction")
loadFix()

ISWearClothing = { isStopOnWalk = function() return false end }
ISInventoryPage, ItemTag = {}, {}
ISTransferAction = { GetDropItemOffset = function() return 0, 0, 0 end }
function getPlayerHotbar() end
function isForceDropHeavyItem(item) return item.isHeavy end
function sendEquip() end
function sendRemoveItemFromContainer() end

---A job that only counts
local ISTestJob = ISBaseTimedAction:derive("ISTestJob")
local jobsDone = 0
function ISTestJob:isValid() return true end
function ISTestJob:complete()
    jobsDone = jobsDone + 1
    return true
end
local function newJob(character, item)
    local action = ISBaseTimedAction.new(ISTestJob, character)
    action.item, action.maxTime = item, 5
    return action
end

---@param isHeavy boolean whether it falls to the ground, as a generator does
local function newThing(isHeavy)
    local thing = { isHeavy = isHeavy, timesDropped = 0 }
    function thing:getName() return "a thing" end
    function thing:isTwoHandWeapon() return true end
    for _, name in pairs({ "IsClothing", "IsInventoryContainer", "canBeActivated", "hasTag", "isRequiresEquippedBothHands" }) do
        thing[name] = function() return false end
    end
    for _, name in pairs({ "setJobType", "setJobDelta", "getUnequipSound", "getContainer" }) do thing[name] = function() end end
    return thing
end

local function newCarrier(primary, secondary)
    local character = newCharacter()
    local hands = { primary, secondary }
    function character:getPrimaryHandItem() return hands[1] end
    function character:getSecondaryHandItem() return hands[2] end
    function character:setPrimaryHandItem(item) hands[1] = item end
    function character:setSecondaryHandItem(item) hands[2] = item end
    function character:isHandItem(item) return item == hands[1] or item == hands[2] end
    function character:getWornItems() return { contains = function() return false end } end
    function character:removeWornItem() end
    function character:getInventory() return { Remove = function() end } end
    function character:getCurrentSquare()
        return { AddWorldInventoryItem = function(_, item) item.timesDropped = item.timesDropped + 1 end }
    end
    return character
end

---Queues putting down each of these things and then a job, and lets the character work.
---@return string result what has been done
local function work(character, things, jobCount)
    jobsDone = 0
    for i = 1, #things do ISTimedActionQueue.add(ISUnequipAction:new(character, things[i], 50)) end
    for _ = 1, jobCount do ISTimedActionQueue.add(newJob(character)) end
    workUntilDone(character)
    return jobsDone .. " of " .. jobCount .. " jobs"
end

---The server looks for the thing in the character's hands and bags, not on the ground.
function isKnownToServer(value) return type(value) ~= "table" or not value.timesDropped or value.timesDropped == 0 end

for _, side in ipairs({ "single-player", "client" }) do
    SIDE = side
    local generator = newThing(true)
    local character = newCarrier(generator, generator)
    local done = work(character, { generator }, 2)
    check(side .. ": a generator that is queued to be put down once gets put down, and both jobs get done",
        done == "2 of 2 jobs" and generator.timesDropped == 1 and not character:getPrimaryHandItem(), done)

    generator = newThing(true)
    character = newCarrier(generator, generator)
    done = work(character, { generator, generator, generator }, 2)
    checkBug(side .. ": the jobs are lost when the generator is queued more than once", done == "0 of 2 jobs", done)
    check(side .. ": there is only one generator on the ground", generator.timesDropped == 1, generator.timesDropped)

    local axe = newThing(false)
    character = newCarrier(axe, axe)
    done = work(character, { axe, axe }, 1)
    if side == "single-player" then checkBug(side .. ": the job is lost with an axe in both hands", done == "0 of 1 jobs", done) end
    check(side .. ": the axe is out of the hands and not on the ground", not character:getPrimaryHandItem() and axe.timesDropped == 0, axe.timesDropped)

    local left, right = newThing(false), newThing(false)
    character = newCarrier(right, left)
    done = work(character, { right, left }, 1)
    check(side .. ": different things in both hands are put away one after the other",
        done == "1 of 1 jobs" and not character:getPrimaryHandItem() and not character:getSecondaryHandItem(), done)

    -- Here, putting it away a second time is no repetition.
    character = newCarrier(axe, axe)
    ISTimedActionQueue.add(ISUnequipAction:new(character, axe, 50))
    local equip = newJob(character, axe)
    function equip:complete()
        character:setPrimaryHandItem(axe)
        return true
    end
    ISTimedActionQueue.add(equip)
    ISTimedActionQueue.add(ISUnequipAction:new(character, axe, 50))
    if side == "single-player" then
        workUntilDone(character)
        check(side .. ": an axe that the character takes out again in between gets put away again", not character:getPrimaryHandItem())
    end
end
check("no errors", #errors == 0, errors[1])
