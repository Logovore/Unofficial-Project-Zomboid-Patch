-- Unofficial Project Zomboid Patch: a zombie that plays dead wears its clothes when a player comes near it.
--
-- The game dresses a zombie when it draws it for the first time. For one that plays dead, IsoZombie.render() does so only while the zombie still
-- needs random clothes. One that has had clothes before, or that comes from a server, has the number of its clothes instead. So it is naked, or
-- it wears the clothes of another zombie, because the game uses the same objects again.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The zombies that have come since the last tick
---@type IsoZombie[]
local newZombies = {}

---The game says only after this whether the zombie plays dead.
---@param zombie IsoZombie
local function onZombieCreate(zombie)
    if Switches.isOn("ZombiesPlayingDead") then newZombies[#newZombies + 1] = zombie end
end

local function dressZombiesPlayingDead()
    if #newZombies == 0 then return end

    for i = 1, #newZombies do
        local zombie = newZombies[i]
        local needsClothes = not zombie:isPersistentOutfitInit() and not zombie:shouldDressInRandomOutfit()
        if zombie:isFakeDead() and needsClothes then zombie:dressInPersistentOutfitID(zombie:getPersistentOutfitID()) end
    end
    newZombies = {}
end

Events.OnZombieCreate.Add(onZombieCreate)
Events.OnTick.Add(dressZombiesPlayingDead)
