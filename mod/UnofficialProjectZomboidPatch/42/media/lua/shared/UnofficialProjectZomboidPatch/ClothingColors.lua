-- Unofficial Project Zomboid Patch: clothes keep their colors when they are loaded.
--
-- Some clothes have a color in their item script. It's only for the icon, which would be white without it. But the game saves it with each
-- garment, and when it loads the garment, it takes it for a color that somebody has given to the whole garment (InventoryItem.load()). Then
-- the veteran's green T-shirt is nearly black, and nobody can read its print. On a server, every garment that a player gets has been through
-- that, because the server sends it as a save would keep it.
--
-- No Lua runs while the game loads an item. So this file takes the wrong color off where a player can see it: on characters, corpses,
-- mannequins and the ground. The icon keeps its color.
--
-- Three kinds can have any color, by chance or as the player has picked it for a new character. The game loses that color in the same way, and
-- it can't be found again. But their icon takes the garment's own color, so they don't need one in their script. Without it, the game saves the
-- right one.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---A chunk is this many squares wide and high.
local CHUNK_SIZE = 8
---The game rounds saved colors to 1/255.
local ROUNDING = 0.005
---In milliseconds.
local MANNEQUIN_CHECK_INTERVAL = 500

local clothesInAnyColor = { "Base.Boilersuit", "Base.Tshirt_EMD", "Base.Tshirt_HipHop" }

---On a server, the mannequins on the land around the player.
---@type IsoMannequin[]
local mannequins = {}
local nextMannequinCheck = 0

---@param item InventoryItem? nil when it came from a mod that is gone
---@return boolean isRepaired
local function repairColor(item)
    if not item or not item:isCustomColor() or not item:getClothingItem() or item:allowRandomTint() then return false end

    -- Any other color is one that somebody has given to the garment.
    local script = item:getScriptItem()
    if math.abs(item:getR() - script:getR()) > ROUNDING or math.abs(item:getG() - script:getG()) > ROUNDING
        or math.abs(item:getB() - script:getB()) > ROUNDING then
        return false
    end

    item:setCustomColor(false)
    return true
end

---@param wearer IsoPlayer|IsoZombie|IsoDeadBody|IsoMannequin
---@return boolean isAnyRepaired
local function repairWornClothes(wearer)
    local wornItems, isAnyRepaired = wearer:getWornItems(), false
    -- An animal's corpse wears nothing at all.
    for i = 0, wornItems and wornItems:size() - 1 or -1 do
        if repairColor(wornItems:getItemByIndex(i)) then isAnyRepaired = true end
    end
    return isAnyRepaired
end

---@param character IsoPlayer|IsoZombie
local function repairCharacter(character)
    if Switches.isOn("ClothingColors") and repairWornClothes(character) then character:resetModelNextFrame() end
end

---@param corpse IsoDeadBody
local function repairNewCorpse(corpse)
    if Switches.isOn("ClothingColors") then repairWornClothes(corpse) end
end

---@param mannequin IsoMannequin
local function repairMannequin(mannequin)
    -- The game keeps a picture of each piece of land, and the mannequin may be in it already.
    if repairWornClothes(mannequin) then mannequin:invalidateRenderChunkLevel(FBORenderChunk.DIRTY_OBJECT_MODIFY) end
end

---@param object IsoObject
local function repairObject(object)
    if instanceof(object, "IsoWorldInventoryObject") then
        ---@cast object IsoWorldInventoryObject
        repairColor(object:getItem())
    elseif instanceof(object, "IsoMannequin") then
        ---@cast object IsoMannequin
        repairMannequin(object)
        if isClient() then mannequins[#mannequins + 1] = object end
    end
end

---@param object IsoObject
local function repairNewObject(object)
    if Switches.isOn("ClothingColors") then repairObject(object) end
end

---@param square IsoGridSquare
local function repairSquare(square)
    local objects, corpses = square:getObjects(), square:getStaticMovingObjects()
    for i = 0, objects:size() - 1 do repairObject(objects:get(i)) end
    for i = 0, corpses:size() - 1 do
        local corpse = corpses:get(i)
        if instanceof(corpse, "IsoDeadBody") then
            ---@cast corpse IsoDeadBody
            repairWornClothes(corpse)
        end
    end
end

---@param chunk IsoChunk
local function repairLoadedLand(chunk)
    -- On land that nobody has seen before, nothing comes from a save.
    if chunk:isNewChunk() or not Switches.isOn("ClothingColors") then return end

    for z = chunk:getMinLevel(), chunk:getMaxLevel() do
        for x = 0, CHUNK_SIZE - 1 do
            for y = 0, CHUNK_SIZE - 1 do
                local square = chunk:getGridSquare(x, y, z)
                if square then repairSquare(square) end
            end
        end
    end
end

---On a server, the wrong color can come back on a mannequin at any time: when the server answers what the mannequins on new land look like
---(IsoMannequin.loadState()), and when another player dresses one. No event tells a mod about it.
local function repairMannequins()
    local now = getTimestampMs()
    if now < nextMannequinCheck or #mannequins == 0 then return end

    nextMannequinCheck = now + MANNEQUIN_CHECK_INTERVAL
    ---@type IsoMannequin[]
    local remainingMannequins = {}
    for i = 1, #mannequins do
        local mannequin = mannequins[i]
        -- There is no index any more when the land has gone, or when somebody has taken the mannequin away.
        if mannequin:getObjectIndex() >= 0 then
            if Switches.isOn("ClothingColors") then repairMannequin(mannequin) end
            remainingMannequins[#remainingMannequins + 1] = mannequin
        end
    end
    mannequins = remainingMannequins
end

---Whatever a player drops or puts on a mannequin has been in an inventory window before.
local function repairListedItems()
    local originalRefreshContainer = ISInventoryPane.refreshContainer

    function ISInventoryPane:refreshContainer()
        if Switches.isOn("ClothingColors") then
            local items, isAnyRepaired = self.inventory:getItems(), false
            for i = 0, items:size() - 1 do
                if repairColor(items:get(i)) then isAnyRepaired = true end
            end
            -- The player may wear it.
            if isAnyRepaired then getSpecificPlayer(self.player):resetModelNextFrame() end
        end
        originalRefreshContainer(self)
    end
end

local function removeUnneededColors()
    for i = 1, #clothesInAnyColor do
        local script = getScriptManager():FindItem(clothesInAnyColor[i])
        if script then
            script:DoParam("ColorRed = 255")
            script:DoParam("ColorGreen = 255")
            script:DoParam("ColorBlue = 255")
        end
    end
end

Events.OnInitGlobalModData.Add(function()
    if Switches.isOn("ClothingColors") then removeUnneededColors() end
    -- The game loads this class after the mod's shared files, and a server doesn't have it.
    if ISInventoryPane then repairListedItems() end
end)

if isServer() then return end

-- In every frame, because on a server, the wrong color can come back at any time, for example when clothes are washed
-- (SyncItemFieldsPacket.processClient()).
Events.OnPlayerUpdate.Add(repairCharacter)
-- On a server, a zombie that dies gets the clothes for its corpse from the server.
Events.OnZombieDead.Add(repairCharacter)
Events.OnDeadBodySpawn.Add(repairNewCorpse)
Events.OnObjectAdded.Add(repairNewObject)
Events.LoadChunk.Add(repairLoadedLand)
Events.OnTick.Add(repairMannequins)
