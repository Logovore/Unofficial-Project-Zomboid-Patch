-- Unofficial Project Zomboid Patch: removes a triangle of grass from a road in Ekron.
--
-- Where a lawn meets a road, the game's map hides the steps between the squares with blend tiles. A corner can have grass on the road, or
-- road on the lawn. One corner in Ekron has both. The road cuts the grass off from the lawn there, and the grass is left over in the
-- middle of the road. This file removes that piece of grass when its land loads.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---In squares.
local CHUNK_SIZE = 8

---@class UnofficialProjectZomboidPatch.MapLeftover
---@field x integer
---@field y integer
---@field blendTile string the piece that is left over
---@field cutOffBy string the blend tile on the square to the north that cuts it off from the lawn

---@type UnofficialProjectZomboidPatch.MapLeftover[]
local leftovers = {
    { x = 815, y = 9673, blendTile = "blends_natural_01_36", cutOffBy = "blends_street_01_83" },
}

---Returns the position of a blend tile among the sprites that are attached to the floor.
---@param square IsoGridSquare?
---@param blendTile string
---@return integer?
local function findBlendTile(square, blendTile)
    local floor = square and square:getFloor()
    if not floor or not floor:hasAttachedAnimSprites() then return nil end

    local attachedSprites = floor:getAttachedAnimSprite()
    for i = 0, attachedSprites:size() - 1 do
        if attachedSprites:get(i):getParentSprite():getName() == blendTile then return i end
    end
    return nil
end

---@param leftover UnofficialProjectZomboidPatch.MapLeftover
---@param square IsoGridSquare
local function removeLeftover(leftover, square)
    -- If an update of the game takes the road off the lawn instead, the grass is right where it is.
    if not findBlendTile(getSquare(leftover.x, leftover.y - 1, 0), leftover.cutOffBy) then return end

    local index = findBlendTile(square, leftover.blendTile)
    if index then square:getFloor():RemoveAttachedAnim(index) end
end

---The frame rate dips while land loads, so this has to be quick. It looks at one square of the chunk for each leftover.
---@param chunk IsoChunk
local function checkLoadedLand(chunk)
    for i = 1, #leftovers do
        local leftover = leftovers[i]
        local square = chunk:getGridSquare(leftover.x % CHUNK_SIZE, leftover.y % CHUNK_SIZE, 0)
        if square and square:getX() == leftover.x and square:getY() == leftover.y and Switches.isOn("MapLeftovers") then
            removeLeftover(leftover, square)
        end
    end
end

Events.LoadChunk.Add(checkLoadedLand)
