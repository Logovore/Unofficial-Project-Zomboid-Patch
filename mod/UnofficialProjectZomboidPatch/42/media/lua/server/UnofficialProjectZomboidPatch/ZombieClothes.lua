-- Unofficial Project Zomboid Patch: zombies near the player wear the same clothes again when a save is loaded.
--
-- In single-player, a zombie puts its clothes on when it is first drawn. By then, it is already on the game's list of zombies, with a 0 for
-- the clothes (VirtualZombieManager.createRealZombieAlways). A save keeps that list, so each of these zombies gets other clothes after
-- loading. This file gives such a zombie a label on the list instead of the 0, and the save also keeps which clothes belong to which label.
--
-- On a server, zombies have their clothes from the start.

if isClient() or isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---A zombie near the player at the time of a save. The outfits are the game's numbers for clothes. 0 is for none yet.
---@class UnofficialProjectZomboidPatch.SavedZombie
---@field x integer
---@field y integer
---@field z integer
---@field listedOutfit integer what the game's list has: a label, or the clothes that the zombie came with
---@field outfit integer what the zombie wore

---The name of the list in the save
local SAVED_ZOMBIES = "UnofficialProjectZomboidPatch.SavedZombies"
---The game drops a label that isn't the number of real clothes, so labels are numbers of this ordinary outfit. When the mod is taken out of a
---save, the zombies that were near the player wear it.
local LABEL_OUTFIT = "Generic02"
---As many as the game has variants of each outfit
local LABEL_COUNT = 500
---The game adds these to the number of an outfit. A label says that a hat is gone, because hardly any zombie has such a number of its own.
local HAT_IS_GONE, IS_FEMALE = 32768, -2147483648
---In squares. Saves from before version 0.3.6 have no labels, but only places. The places on the game's list are up to five seconds old, and
---some zombies sit down at a wall nearby when they are loaded.
local MAX_DISTANCE_WITHOUT_LABEL = 4
---In squares, and more than any two loaded zombies are apart
local FAR_AWAY = 10000

---What the game's list has for the zombies in the world.
---@type table<IsoZombie, integer?>
local listedOutfits = {}
---The zombies from the save that haven't come back yet.
---@type UnofficialProjectZomboidPatch.SavedZombie[]
local savedZombies = {}
---The zombies that have come since the last tick, and have a label.
---@type IsoZombie[]
local labeledZombies = {}
---The number before the first label. nil until the first zombie comes.
---@type integer?
local labelBase
local lastLabel = 0

---@return integer
local function findLabelBase()
    -- Lua can't ask for the number of an outfit, but only for what a zombie wears. This zombie never gets into the world.
    local standIn = IsoZombie.new(getCell())
    standIn:setFemaleEtc(false)
    standIn:dressInPersistentOutfit(LABEL_OUTFIT)
    local outfit = standIn:getPersistentOutfitID()
    return outfit - outfit % 65536 + HAT_IS_GONE
end

---@param zombie IsoZombie
local function giveLabel(zombie)
    labelBase = labelBase or findLabelBase()
    lastLabel = lastLabel % LABEL_COUNT + 1
    zombie:setPersistentOutfitID(labelBase + lastLabel + (zombie:isFemale() and IS_FEMALE or 0))
    labeledZombies[#labeledZombies + 1] = zombie
end

---The label is only for the game's list. With the 0 again, the game goes on as it does without this mod.
local function takeLabelsBack()
    if #labeledZombies == 0 then return end

    for i = 1, #labeledZombies do
        local zombie = labeledZombies[i]
        -- The game can have dressed the zombie by now.
        if zombie:getPersistentOutfitID() == listedOutfits[zombie] then zombie:setPersistentOutfitID(0) end
    end
    labeledZombies = {}
end

---@param zombie IsoZombie
---@return integer? index the zombie from the save that this is. Without a label, the nearest one that it can be.
local function findSavedZombie(zombie)
    -- The game sets the exact place only after this.
    local x, y, z, listedOutfit = zombie:getXi(), zombie:getYi(), zombie:getZi(), zombie:getPersistentOutfitID()
    local nearest, nearestDistance = nil, listedOutfit == 0 and MAX_DISTANCE_WITHOUT_LABEL + 1 or FAR_AWAY + 1
    for i = 1, #savedZombies do
        local saved = savedZombies[i]
        if saved.listedOutfit == listedOutfit then
            local distance = saved.z == z and math.max(math.abs(saved.x - x), math.abs(saved.y - y)) or FAR_AWAY
            if distance == 0 then return i end
            if distance < nearestDistance then nearest, nearestDistance = i, distance end
        end
    end
    return nearest
end

---@param zombie IsoZombie
local function giveSavedOutfit(zombie)
    local index = findSavedZombie(zombie)
    if not index then return end

    local outfit = savedZombies[index].outfit
    table.remove(savedZombies, index)
    -- The game would dress it later, but not when it plays dead.
    zombie:dressInPersistentOutfitID(outfit)
    zombie:setDressInRandomOutfit(outfit == 0)
end

---The game puts the zombie on its list right after this.
---@param zombie IsoZombie
local function onZombieCreate(zombie)
    giveSavedOutfit(zombie)
    -- The game uses the same objects again for other zombies.
    listedOutfits[zombie] = nil
    if not Switches.isOn("ZombieClothes") then return end

    if zombie:getPersistentOutfitID() == 0 then giveLabel(zombie) end
    listedOutfits[zombie] = zombie:getPersistentOutfitID()
end

local function saveOutfits()
    takeLabelsBack()
    local zombies = getCell():getZombieList()
    ---@type UnofficialProjectZomboidPatch.SavedZombie[]
    local zombiesToSave = {}
    for i = 0, zombies:size() - 1 do
        local zombie = zombies:get(i)
        local listedOutfit, outfit = listedOutfits[zombie], zombie:getPersistentOutfitID()
        if listedOutfit and outfit ~= listedOutfit then
            zombiesToSave[#zombiesToSave + 1] = {
                x = zombie:getXi(),
                y = zombie:getYi(),
                z = zombie:getZi(),
                listedOutfit = listedOutfit,
                outfit = outfit,
            }
        end
    end

    if #zombiesToSave == 0 then
        ModData.remove(SAVED_ZOMBIES)
    else
        ModData.add(SAVED_ZOMBIES, zombiesToSave)
    end
end

--- Also with the fix switched off. Then the zombies with a label get their clothes back once more.
local function readSavedOutfits()
    listedOutfits, labeledZombies = {}, {}
    savedZombies = ModData.get(SAVED_ZOMBIES) or {}
end

Events.OnInitGlobalModData.Add(readSavedOutfits)
Events.OnZombieCreate.Add(onZombieCreate)
Events.OnTick.Add(takeLabelsBack)
Events.OnSave.Add(saveOutfits)
