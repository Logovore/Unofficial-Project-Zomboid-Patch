-- Test tool only, never part of the mod.
-- The corner of the lawn in Ekron, with the tiles from the game's own map. The squares and chunks are stand-ins.

local X, Y, CHUNK_SIZE = 815, 9673, 8
local GRASS, ROAD = "blends_natural_01_36", "blends_street_01_83"

local squares = {}
function getSquare(x, y) return squares[x .. " " .. y] end

---Follows CellLoader.DoTileObjectCreation(): a full tile becomes the floor, and a blend tile is attached to the floor.
local function newSquare(x, y, tiles)
    local square, attached, floor = {}, {}, {}
    for i = 1, #tiles do
        local number = tonumber(tiles[i]:match("^blends_%a+_01_(%d+)$"))
        if number and (number % 16 == 0 or number % 16 >= 5 and number % 16 <= 7) then
            floor.tile, attached = tiles[i], {}
        elseif number then
            attached[#attached + 1] = { getParentSprite = function() return { getName = function() return tiles[i] end } end }
        end
    end
    function floor:hasAttachedAnimSprites() return #attached > 0 end
    function floor:getAttachedAnimSprite() return javaList(attached) end
    function floor:RemoveAttachedAnim(index) table.remove(attached, index + 1) end
    function square:getX() return x end
    function square:getY() return y end
    function square:getFloor() return floor.tile and floor or nil end
    squares[x .. " " .. y] = square
end

local function loadLand(tilesBySquare)
    squares = {}
    for place, tiles in pairs(tilesBySquare) do
        local x, y = place:match("^(%d+) (%d+)$")
        newSquare(tonumber(x), tonumber(y), tiles)
    end
end

local function announceChunk(x, y)
    local firstX, firstY = x - x % CHUNK_SIZE, y - y % CHUNK_SIZE
    fire("LoadChunk", { getGridSquare = function(_, squareX, squareY, z) return z == 0 and getSquare(firstX + squareX, firstY + squareY) or nil end })
end

---Everything on the ground of a square, from the bottom to the top.
local function describe(x, y)
    local floor = getSquare(x, y):getFloor()
    if not floor then return "nothing" end
    local names, attached = { floor.tile }, floor:getAttachedAnimSprite()
    for i = 0, attached:size() - 1 do names[#names + 1] = attached:get(i):getParentSprite():getName() end
    return table.concat(names, " ")
end

local function has(x, y, tile) return (" " .. describe(x, y) .. " "):find(" " .. tile .. " ", 1, true) ~= nil end

loadFix()

loadLand(MAP_CORNER)
announceChunk(X, Y)
local isCutOff = has(X, Y - 1, ROAD) and has(X + 1, Y, ROAD)
checkBug("a triangle of grass is left over on the road", has(X, Y, GRASS) and isCutOff, describe(X, Y))
check("the road under it stays", getSquare(X, Y):getFloor() ~= nil)
for x = X - 1, X + 1 do
    for y = Y - 1, Y + 1 do
        if x ~= X or y ~= Y then SAME(x .. " " .. y, describe(x, y)) end
    end
end
announceChunk(X, Y)
check("the second time, nothing else is removed", isCutOff and has(X, Y - 1, ROAD) and has(X + 1, Y, ROAD))

loadLand({ [X .. " " .. Y - 1] = { "blends_natural_01_32" }, [X .. " " .. Y] = MAP_CORNER[X .. " " .. Y] })
announceChunk(X, Y)
check("if the game takes the road off the lawn instead, the grass stays", has(X, Y, GRASS), describe(X, Y))

local farX, farY = X + 10 * CHUNK_SIZE, Y + 3 * CHUNK_SIZE
loadLand({ [farX .. " " .. farY - 1] = MAP_CORNER[X .. " " .. Y - 1], [farX .. " " .. farY] = MAP_CORNER[X .. " " .. Y] })
announceChunk(farX, farY)
check("other places stay as they are", has(farX, farY, GRASS), describe(farX, farY))

loadLand({ [X .. " " .. Y] = {} })
announceChunk(X, Y)
loadLand({})
announceChunk(X, Y)
check("no errors where a floor or a square is missing", #errors == 0, errors[1])
