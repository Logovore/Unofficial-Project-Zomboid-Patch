-- Test tool only, never part of the mod.
-- A town full of stand-ins for zombies. The game's own part is in Java, and the functions here follow it: VirtualZombieManager creates a zombie and
-- puts it on the list, ModelManager dresses it when it is drawn, and a save keeps the list.

local TOWN_SIZE, HAT_IS_GONE = 60, 32768

---The game's list, with one entry for each zombie
local gameList, zombies = {}, {}
function getCell() return { getZombieList = function() return javaList(zombies) end } end

local modData = {}
ModData = {
    add = function(name, content) modData[name] = content end,
    get = function(name) return modData[name] end,
    remove = function(name) modData[name] = nil end,
}

local lastOutfit = 0
---@return integer number a new one each time, so that each zombie can be told from the others
local function pickOutfit()
    lastOutfit = lastOutfit + 1
    return 65536 * 3 + lastOutfit
end

---@param listed { x: number, y: number, z: integer, outfit: integer, isFakeDead: boolean? }
---@param x number? where it sits down instead
---@param y number?
local function createZombie(listed, x, y)
    local zombie = { outfit = listed.outfit, isDressed = false, needsClothes = listed.outfit == 0, listed = listed }
    function zombie:getXi() return math.floor(self.x) end
    function zombie:getYi() return math.floor(self.y) end
    function zombie:getZi() return listed.z end
    function zombie:getPersistentOutfitID() return self.outfit end
    function zombie:setPersistentOutfitID(outfit) self.outfit, self.isDressed = outfit, false end
    function zombie:setDressInRandomOutfit(needsClothes) self.needsClothes = needsClothes end
    function zombie:isFakeDead() return self.isPlayingDead or false end
    function zombie:isReanimatedPlayer() return false end
    x, y = x or listed.x, y or listed.y
    -- During the event, only the square is right.
    zombie.x, zombie.y = math.floor(x) + ZombRand(1000) / 1000, math.floor(y) + ZombRand(1000) / 1000
    fire("OnZombieCreate", zombie)
    listed.outfit = zombie.outfit
    zombie.x, zombie.y, zombie.isPlayingDead = x, y, listed.isFakeDead
    zombies[#zombies + 1] = zombie
    return zombie
end

local function draw()
    for i = 1, #zombies do
        local zombie = zombies[i]
        if zombie.needsClothes then zombie.outfit, zombie.isDressed, zombie.needsClothes = pickOutfit(), true, false end
        if not zombie.isDressed and not zombie.isPlayingDead then zombie.isDressed = true end
    end
end

local function newWorld()
    gameList, zombies, modData = {}, {}, {}
    fire("OnInitGlobalModData")
end

---@param x number
---@param y number
---@param z integer
---@param outfit integer?
local function addZombie(x, y, z, outfit)
    local listed = { x = x, y = y, z = z, outfit = outfit or 0 }
    gameList[#gameList + 1] = listed
    return createZombie(listed)
end

---@param canSitDown boolean each third zombie sits down up to three tiles away, as in the game
local function saveAndLoad(canSitDown)
    fire("OnSave")
    for i = 1, #zombies do
        local zombie = zombies[i]
        zombie.listed.x, zombie.listed.y, zombie.listed.isFakeDead = zombie.x, zombie.y, zombie.isPlayingDead
    end
    zombies = {}
    fire("OnInitGlobalModData")
    -- They come back in another order.
    for i = #gameList, 1, -1 do
        local listed = gameList[i]
        if canSitDown and ZombRand(3) == 0 then
            createZombie(listed, math.floor(listed.x) + ZombRand(-3, 3) + 0.5, math.floor(listed.y) + ZombRand(-3, 3) + 0.5)
        else
            createZombie(listed)
        end
    end
    draw()
end

---@return table<table, integer> outfits by the zombie's entry on the game's list
local function getOutfits()
    local outfits = {}
    for i = 1, #zombies do outfits[zombies[i].listed] = zombies[i].outfit end
    return outfits
end

---@param before table<table, integer>
---@return integer
local function countSame(before)
    local count = 0
    for listed, outfit in pairs(getOutfits()) do
        if before[listed] == outfit then count = count + 1 end
    end
    return count
end

---@param before table<table, integer>
---@return integer count how many of the outfits from before are still there, on whichever zombie
---@return integer duplicates
local function countOutfits(before)
    local wasThere, isThere, count, duplicates = {}, {}, 0, 0
    for _, outfit in pairs(before) do wasThere[outfit] = true end
    for _, outfit in pairs(getOutfits()) do
        if isThere[outfit] then duplicates = duplicates + 1 end
        if wasThere[outfit] and not isThere[outfit] then count = count + 1 end
        isThere[outfit] = true
    end
    return count, duplicates
end

loadFix()

-- Zombies that stand far from each other
newWorld()
for x = 0, 50, 10 do
    for y = 0, 50, 10 do addZombie(x + 0.3, y + 0.6, (x + y) % 3) end
end
draw()
local before = getOutfits()
saveAndLoad(true)
checkBug("zombies wear other clothes after loading", countSame(before) == 0, countSame(before) .. " of 36 wear the same")
if IS_FIXED then
    check("each of them wears the same", countSame(before) == 36, countSame(before))
    saveAndLoad(true)
    check("also when the save is loaded once more", countSame(before) == 36, countSame(before))
end

-- Neighbors who stand still
newWorld()
for x = 0, 9 do
    for y = 0, 9 do addZombie(x + ZombRand(100) / 100, y + ZombRand(100) / 100, 0) end
end
draw()
before = getOutfits()
saveAndLoad(false)
if IS_FIXED then check("nobody swaps clothes with a neighbor when all stand still", countSame(before) == 100, countSame(before)) end

-- A crowd, in which it is hard to tell who is who
newWorld()
for _ = 1, 300 do addZombie(ZombRand(TOWN_SIZE) + ZombRand(100) / 100, ZombRand(TOWN_SIZE) + ZombRand(100) / 100, 0) end
draw()
before = getOutfits()
saveAndLoad(true)
local count, duplicates = countOutfits(before)
checkBug("a crowd wears other clothes after loading", count == 0, count .. " of 300 outfits are still there")
if IS_FIXED then
    check("nearly all outfits of a crowd are still there", count >= 290, count)
    -- Neighbors can swap, because a zombie that sits down nearby may be closer to where another one stood.
    check("most zombies in a crowd wear their own", countSame(before) > 150, countSame(before))
end
check("no outfit is there twice", duplicates == 0, duplicates)

-- New zombies come while the player goes on after a save.
for _ = 1, 100 do addZombie(ZombRand(TOWN_SIZE), ZombRand(TOWN_SIZE), 0) end
draw()
count, duplicates = countOutfits(before)
check("a new zombie doesn't look like one that is there already", duplicates == 0, duplicates)

-- A zombie that nobody has seen yet, next to one that has clothes
newWorld()
local dressed = addZombie(10.5, 10.5, 0)
draw()
local unseen = addZombie(11.5, 10.5, 0)
local outfit, listedDressed, listedUnseen = dressed.outfit, dressed.listed, unseen.listed
saveAndLoad(false)
if IS_FIXED then
    check("the one with clothes gets them back", getOutfits()[listedDressed] == outfit, getOutfits()[listedDressed])
    check("the other one gets its own", getOutfits()[listedUnseen] > outfit, getOutfits()[listedUnseen])
end

-- A zombie has lost its hat, and the game knew its clothes before.
newWorld()
local hatless = addZombie(5.5, 5.5, 0, 65537)
draw()
hatless.outfit = hatless.outfit + HAT_IS_GONE
saveAndLoad(false)
checkBug("a zombie has its hat back after loading", zombies[1].outfit == 65537, zombies[1].outfit)
if IS_FIXED then check("the zombie wears the rest", zombies[1].outfit == 65537 + HAT_IS_GONE, zombies[1].outfit) end

-- The game doesn't dress a zombie that plays dead when it comes with a number.
newWorld()
addZombie(5.5, 5.5, 0)
draw()
zombies[1].isPlayingDead = true
saveAndLoad(false)
check("a zombie that plays dead isn't naked", zombies[1].isDressed, zombies[1].outfit)

if HAS_MOD and not IS_FIXED then check("without the fix, the save keeps no list", #modData == 0 and modData["UnofficialProjectZomboidPatch.SavedZombies"] == nil) end
check("no errors", #errors == 0, errors[1])
