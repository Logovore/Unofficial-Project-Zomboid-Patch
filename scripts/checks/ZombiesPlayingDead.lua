-- Test tool only, never part of the mod.
-- Stand-ins for zombies that come near a player. The game's own part is in Java, and the functions here follow it: VirtualZombieManager creates a
-- zombie, ZombiePopulationManager or NetworkZombieSimulator says right after that whether it plays dead, and ModelManager dresses it.

local zombies, unusedZombies = {}, {}
local timesDressed, randomOutfit = 0, 1000

---@return table zombie
local function newZombie()
    local zombie = {}
    function zombie:isFakeDead() return self.isPlayingDead end
    function zombie:isPersistentOutfitInit() return self.isInit end
    function zombie:shouldDressInRandomOutfit() return self.isRandom end
    function zombie:getPersistentOutfitID() return self.outfit end
    function zombie:dressInPersistentOutfitID(outfit)
        timesDressed = timesDressed + 1
        self.outfit, self.isInit, self.clothes = outfit, true, outfit
        if outfit ~= 0 then self.isRandom = false end
    end
    return zombie
end

---@param outfit integer 0 for a zombie that nobody has seen yet
---@param isPlayingDead boolean
---@return table zombie
local function createZombie(outfit, isPlayingDead)
    -- The game uses the same objects again, and such a zombie still wears what the one before it wore.
    local zombie = table.remove(unusedZombies, 1) or newZombie()
    zombie.outfit, zombie.isInit, zombie.isRandom, zombie.isPlayingDead = outfit, false, outfit == 0, false
    fire("OnZombieCreate", zombie)
    zombie.isPlayingDead = isPlayingDead
    zombies[#zombies + 1] = zombie
    return zombie
end

---The rest of a picture: the mods' turn, and then the drawing
local function draw()
    fire("OnTick")
    for i = 1, #zombies do
        local zombie = zombies[i]
        if zombie.isRandom then
            randomOutfit = randomOutfit + 1
            zombie:dressInPersistentOutfitID(randomOutfit)
        elseif not zombie.isInit and not zombie.isPlayingDead then
            zombie:dressInPersistentOutfitID(zombie.outfit)
        end
    end
end

local function emptyWorld()
    for i = 1, #zombies do unusedZombies[#unusedZombies + 1] = zombies[i] end
    zombies = {}
end

---@return integer dressed how many zombies wear the clothes that they should
local function countDressed()
    local count = 0
    for i = 1, #zombies do
        if zombies[i].clothes == zombies[i].outfit then count = count + 1 end
    end
    return count
end

loadFix()

for outfit = 1, 10 do createZombie(outfit, true) end
draw()
checkBug("zombies that play dead are naked", countDressed() == 0, countDressed() .. " of 10 wear their clothes")
if IS_FIXED then check("all of them wear their clothes", countDressed() == 10, countDressed()) end

-- Zombies that stand leave the world, and others that play dead come.
emptyWorld()
for outfit = 11, 20 do createZombie(outfit, false) end
draw()
SAME("zombies that stand are dressed", countDressed())
emptyWorld()
for outfit = 21, 30 do createZombie(outfit, true) end
draw()
checkBug("they wear the clothes of other zombies", zombies[1].clothes == 11 and zombies[10].clothes == 20, zombies[1].clothes)
if IS_FIXED then check("each wears its own clothes", countDressed() == 10, countDressed()) end

timesDressed = 0
for _ = 1, 5 do draw() end
check("nobody is dressed twice", timesDressed == 0, timesDressed)

-- What the game does itself
emptyWorld()
timesDressed = 0
createZombie(0, true)
createZombie(0, false)
createZombie(31, false)
draw()
SAME("the game dresses all others itself", countDressed())
SAME("once each", timesDressed)
SAME("and those that nobody has seen get random clothes", zombies[1].clothes > 1000 and zombies[2].clothes > 1000)

-- A story puts a jacket on a zombie right after it has come.
emptyWorld()
local zombie = createZombie(32, true)
zombie:dressInPersistentOutfitID(32)
zombie.clothes = "32 with a jacket"
draw()
SAME("a zombie keeps what a story gives it", zombie.clothes)

-- A zombie that the player has seen standing begins to play dead.
emptyWorld()
zombie = createZombie(33, false)
draw()
timesDressed = 0
zombie.isPlayingDead = true
draw()
SAME("a zombie that lies down keeps its clothes", zombie.clothes)
SAME("without dressing it again", timesDressed)

check("no errors", #errors == 0, errors[1])
