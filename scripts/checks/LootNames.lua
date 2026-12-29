-- Test tool only, never part of the mod.
-- The game's own loot tables. ITEMS has the names of all items in the game's scripts.

local items = {}
for i = 1, #ITEMS do items[ITEMS[i]] = true end
local function findItem(name) return items[name:match("^Base%.(.+)$") or name] or nil end
---"BeerBottleEmpty" stands for the item "BeerBottle" with nothing in it.
local function isKnown(name) return findItem(name) or name:find("Empty$") and findItem(name:match("^(.+)Empty$")) end
function getScriptManager() return { FindItem = function(_, name) return findItem(name) end } end

local parsed = 0
IsoWorld = { parseDistributions = function() parsed = parsed + 1 end }

-- In this order, like the game
for _, name in pairs({ "Distribution_BagsAndContainers", "Distribution_BinJunk", "Distribution_ClosetJunk", "Distribution_CounterJunk", "Distribution_DeskJunk",
        "Distribution_ShelfJunk", "Distribution_SideTableJunk", "Distributions", "ProceduralDistributions", "SuburbsDistributions" }) do
    require("Items/" .. name)
end
require("Vehicles/VehicleDistributions")

---Follows ItemPickerJava, which reads the names at the odd places of "items" and "junk".
---@return table<string, integer> unknown how often each name without an item is there
---@return integer entries
local function readTables()
    local unknown, entries, visited = {}, 0, {}
    local function read(lootTable)
        if visited[lootTable] then return end
        visited[lootTable] = true
        for key, value in pairs(lootTable) do
            if type(value) == "table" then
                if key == "items" or key == "junk" then
                    local list = key == "junk" and value.items or value
                    for i = 1, #list, 2 do
                        entries = entries + 1
                        local name = list[i]
                        -- One list ends with a number too many, which the game leaves out as well.
                        if type(name) == "string" and not isKnown(name) then unknown[name] = (unknown[name] or 0) + 1 end
                    end
                end
                read(value)
            end
        end
    end
    read(SuburbsDistributions)
    read(ProceduralDistributions)
    read(VehicleDistributions)
    return unknown, entries
end
local function getNames(unknown)
    local names, count = {}, 0
    for name, times in pairs(unknown) do names[#names + 1], count = name, count + times end
    table.sort(names)
    return names, count
end

local before, entries = readTables()
local names, count = getNames(before)
check("the game's loot tables name 20 items that don't exist", #names == 20, table.concat(names, " "))

loadFix()
fire("OnInitGlobalModData", false)
local after, entriesNow = readTables()
local namesNow, countNow = getNames(after)
checkBug("15 of them are misspelled, so books, tools and seeds never turn up", #namesNow == 20, table.concat(namesNow, " "))
if IS_FIXED then
    check("only the 5 names without any item are left: " .. table.concat(namesNow, ", "), #namesNow == 5, table.concat(namesNow, " "))
    check("this corrects " .. count - countNow .. " entries", count - countNow == 17, count - countNow)
end
check("no entry is lost and none is added", entries == entriesNow and entries > 10000, entries .. " " .. entriesNow)
check("the game reads its tables again only if something has changed", parsed == (IS_FIXED and 1 or 0), parsed)
fire("OnInitGlobalModData", false)
check("a second time, there is nothing left to do", parsed == (IS_FIXED and 1 or 0), parsed)
check("no errors", #errors == 0, errors[1])
