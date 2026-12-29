-- Test tool only, never part of the mod.
-- The game's own action, with items that hold amounts from 0 to 1.

require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISConsolidateDrainable")
loadFix()

local inventory = {}
local function isInside(id)
    for i = 1, #inventory do if inventory[i].id == id then return true end end
    return false
end
function sendItemStats() end

local lastId = 0
local function newItem(amount)
    lastId = lastId + 1
    local item = { id = lastId, amount = amount }
    function item:getID() return self.id end
    function item:getCurrentUsesFloat() return self.amount end
    function item:setUsedDelta(value) self.amount = value end
    function item:canConsolidate() return true end
    function item:getConsolidateOption() return nil end
    function item:setJobDelta() end
    function item:setJobType() end
    function item:UseAndSync()
        for i = 1, #inventory do if inventory[i] == self then table.remove(inventory, i) return end end
    end
    return item
end

---@return string amounts what is left, sorted
---@return number sum
local function consolidate(amounts)
    local character = newCharacter()
    function character:getInventory()
        return {
            contains = function(_, item) return item ~= nil and isInside(item.id) end,
            containsID = function(_, id) return isInside(id) end,
            getItemById = function(_, id) for i = 1, #inventory do if inventory[i].id == id then return inventory[i] end end end,
        }
    end
    inventory = {}
    for i = 1, #amounts do inventory[i] = newItem(amounts[i]) end
    local others = {}
    for i = 3, #amounts do others[#others + 1] = inventory[i] end
    ISTimedActionQueue.add(ISConsolidateDrainable:new(character, inventory[2], inventory[1], others))
    workUntilDone(character)
    local left, sum = {}, 0
    for i = 1, #inventory do left[i], sum = string.format("%.2f", inventory[i].amount), sum + inventory[i].amount end
    table.sort(left)
    return table.concat(left, " "), sum
end

-- In a joined player's game, the server does the pouring in small steps while the time passes.
local originalServerStart = sendToServer
function sendToServer(luaAction)
    originalServerStart(luaAction)
    luaAction.drainable:setUsedDelta(luaAction.fromTarget)
    luaAction.intoItem:setUsedDelta(luaAction.intoTarget)
end

local sides = { "single-player", "client" }
for i = 1, #sides do
    SIDE = sides[i]
    local place = i == 1 and " (single-player)" or " (server)"
    local left, sum = consolidate({ 0.5, 0.5, 0.5, 0.5, 0.5, 0.5 })
    checkBug("'Consolidate all' stops after two halves, and leaves the rest" .. place, left == "0.50 0.50 0.50 0.50 1.00", left)
    if IS_FIXED then check("six halves become three full ones" .. place, left == "1.00 1.00 1.00", left) end
    check("nothing is lost" .. place, math.abs(sum - 3) < 0.001, sum)
    left, sum = consolidate({ 0.3, 0.9, 0.5, 0.2, 0.7 })
    check("other amounts end as before" .. place, left == "0.60 1.00 1.00" and math.abs(sum - 2.6) < 0.001, left)
    left = consolidate({ 0.5, 0.5 })
    check("two halves become one full one" .. place, left == "1.00", left)
end
check("no errors", #errors == 0, errors[1])
