-- Unofficial Project Zomboid Patch: the game draws farm plants into the chunk textures instead of one by one in every frame.
--
-- The game draws the floors and objects of a chunk into a texture (FBORenderChunk). It only draws them again when something in the chunk
-- changes. Sprites with the tile property "Translucent" are left out of the texture, and drawn in every frame instead. The game's
-- file tileGeometry.txt gives that property to all farm plants. removeTranslucent() takes it away in memory. No file and no save changes.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local PROPERTY = "Translucent"
---Crops and herbs are in the first three, and roses, poppies and lavender in the last one. "%s" stands for the plant's state.
local TILESETS = { "vegetation_farming_%s01", "vegetation_farming_%s01b", "vegetation_farming_%s02", "vegetation_gardening_%s01" }
local PLANT_STATES = { "", "unhealthy_", "dying_", "dead_", "trampled_" }
local TILESET_COLUMNS = 8
local TILESET_ROWS = 32

---@param tilesetName string
---@return integer count how many sprites had the property
local function removeTranslucentFrom(tilesetName)
    local tileGeometry, count = TileGeometryManager.getInstance(), 0
    for row = 0, TILESET_ROWS - 1 do
        for column = 0, TILESET_COLUMNS - 1 do
            if tileGeometry:getTileProperty("game", tilesetName, column, row, PROPERTY) == "true" then
                -- nil removes the property.
                ---@diagnostic disable-next-line: param-type-mismatch
                tileGeometry:setTileProperty("game", tilesetName, column, row, PROPERTY, nil)
                count = count + 1
            end
        end
    end
    return count
end

---IsoWorld.init() triggers this event while a world starts, right before it copies the properties to the sprites. No chunk is loaded yet.
local function removeTranslucent()
    if not Switches.isOn("FarmDrawing") then return end

    local count = 0
    for i = 1, #PLANT_STATES do
        for j = 1, #TILESETS do
            count = count + removeTranslucentFrom(string.format(TILESETS[j], PLANT_STATES[i]))
        end
    end
    if count == 0 then
        print("[UnofficialProjectZomboidPatch] The game's farm plants don't have the tile property \"Translucent\" any more, so "
            .. "FarmDrawing.lua has nothing to do. If a big farm slows your game down, look for an update of the mod.")
    end
end

Events.OnLoadedTileDefinitions.Add(removeTranslucent)
