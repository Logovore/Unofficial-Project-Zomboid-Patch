-- Unofficial Project Zomboid Patch: zombies near the player wear the same clothes again when a save is loaded.
--
-- In single-player, a zombie puts its clothes on when it is first drawn. By then, it is already on the game's list of zombies, with a 0 for
-- the clothes (VirtualZombieManager.createRealZombieAlways). A save keeps that list, so each of these zombies gets other clothes after
-- loading. This file keeps what the game's list is missing in the save, too. On a server, zombies have their clothes from the start.

if isClient() or isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---A zombie near the player at the time of a save. The outfits are the game's numbers for clothes. 0 is for none yet.
---@class UnofficialProjectZomboidPatch.SavedZombie
---@field x integer
---@field y integer
---@field z integer
---@field listedOutfit integer what the game's list has
---@field outfit integer what the zombie wore

---The name of the list in the save
local SAVED_ZOMBIES = "UnofficialProjectZomboidPatch.SavedZombies"
---In squares. The places on the game's list are up to five seconds old, and some zombies sit down at a wall nearby when they are loaded.
local MAX_DISTANCE = 4

---What the game's list has for the zombies in the world.
---@type table<IsoZombie, integer?>
local listedOutfits = {}
---The zombies from the save that haven't come back yet.
---@type UnofficialProjectZomboidPatch.SavedZombie[]
local savedZombies = {}

---@param zombie IsoZombie
---@return integer? index the nearest zombie from the save that this can be
local function findSavedZombie(zombie)
    -- The game sets the exact place only after this.
    local x, y, z, listedOutfit = zombie:getXi(), zombie:getYi(), zombie:getZi(), zombie:getPersistentOutfitID()
    local nearest, nearestDistance = nil, MAX_DISTANCE + 1
    for i = 1, #savedZombies do
        local saved = savedZombies[i]
        if saved.z == z and saved.listedOutfit == listedOutfit then
            local distance = math.max(math.abs(saved.x - x), math.abs(saved.y - y))
            if distance == 0 then return i end
            if distance < nearestDistance then nearest, nearestDistance = i, distance end
        end
    end
    return nearest
end

---The game puts the zombie on its list right after this.
---@param zombie IsoZombie
local function giveSavedOutfit(zombie)
    local index = findSavedZombie(zombie)
    if index then
        local outfit = savedZombies[index].outfit
        table.remove(savedZombies, index)
        if outfit ~= 0 then
            zombie:setPersistentOutfitID(outfit)
            zombie:setDressInRandomOutfit(false)
        end
    end
    listedOutfits[zombie] = zombie:getPersistentOutfitID()
end

local function saveOutfits()
    if not Switches.isOn("ZombieClothes") then
        ModData.remove(SAVED_ZOMBIES)
        return
    end

    local zombies = getCell():getZombieList()
    ---@type UnofficialProjectZomboidPatch.SavedZombie[]
    local zombiesToSave = {}
    for i = 0, zombies:size() - 1 do
        local zombie = zombies:get(i)
        local listedOutfit, outfit = listedOutfits[zombie] or 0, zombie:getPersistentOutfitID()
        -- The game doesn't dress zombies that play dead when they come with a number.
        if zombie:isFakeDead() then outfit = listedOutfit end
        -- With a 0, there is always an entry, or else such a zombie could take the entry of the one next to it.
        if (listedOutfit == 0 or outfit ~= listedOutfit) and not zombie:isReanimatedPlayer() then
            zombiesToSave[#zombiesToSave + 1] = {
                x = zombie:getXi(),
                y = zombie:getYi(),
                z = zombie:getZi(),
                listedOutfit = listedOutfit,
                outfit = outfit,
            }
        end
    end
    ModData.add(SAVED_ZOMBIES, zombiesToSave)
end

local function readSavedOutfits()
    listedOutfits = {}
    savedZombies = Switches.isOn("ZombieClothes") and ModData.get(SAVED_ZOMBIES) or {}
end

Events.OnInitGlobalModData.Add(readSavedOutfits)
Events.OnZombieCreate.Add(giveSavedOutfit)
Events.OnSave.Add(saveOutfits)
