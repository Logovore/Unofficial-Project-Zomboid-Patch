-- Test tool only, never part of the mod.
-- A town full of stand-ins for zombies. The game's own part is in Java, and the functions here follow it: VirtualZombieManager creates a zombie and
-- puts it on the list, ModelManager dresses it when it is drawn, PersistentOutfits makes the numbers for clothes, and a save keeps the list.

local TOWN_SIZE = 60
local LIST_NAME = "UnofficialProjectZomboidPatch.SavedZombies"
local OUTFIT_NAMES = { "Generic01", "Generic02", "Police", "Fireman" }
local OUTFIT, VARIANT_COUNT, HAT_IS_GONE, IS_FEMALE = 65536, 500, 32768, -2147483648

---The game's list, with one entry for each zombie
local gameList, zombies = {}, {}
---Zombies that have left the world. The game uses the same objects again for others.
local unusedZombies = {}
function getCell() return { getZombieList = function() return javaList(zombies) end } end

local modData = {}
ModData = {
    add = function(name, content) modData[name] = content end,
    get = function(name) return modData[name] end,
    remove = function(name) modData[name] = nil end,
}

---@param number integer
---@return integer index
---@return integer variant
local function split(number)
    if number < 0 then number = number - IS_FEMALE end
    local variant = number % OUTFIT
    local index = (number - variant) / OUTFIT
    return index, variant >= HAT_IS_GONE and variant - HAT_IS_GONE or variant
end

---@param number integer
---@return integer number 0 when the game doesn't know it (PersistentOutfits.getOutfit)
local function getOutfit(number)
    if number == 0 then return 0 end
    local index, variant = split(number)
    if not OUTFIT_NAMES[index + 1] then return 0 end
    -- The game takes another variant then, so that the number isn't the same any more.
    return variant >= 1 and variant <= VARIANT_COUNT and number or 0
end

local variants = {}
---@param name string
---@param isFemale boolean
---@return integer number a new one each time, so that zombies can be told from each other
local function pickOutfit(name, isFemale)
    for index = 1, #OUTFIT_NAMES do
        if OUTFIT_NAMES[index] == name then
            local kind = name .. tostring(isFemale)
            variants[kind] = (variants[kind] or 0) % VARIANT_COUNT + 1
            return (index - 1) * OUTFIT + variants[kind] + (isFemale and IS_FEMALE or 0)
        end
    end
    return 0
end

local timesDressedAtRandom = 0
---@return table zombie
local function newZombie()
    local zombie = {}
    function zombie:getXi() return math.floor(self.x) end
    function zombie:getYi() return math.floor(self.y) end
    function zombie:getZi() return self.z end
    function zombie:isFemale() return self.female end
    function zombie:setFemaleEtc(female) self.female = female end
    function zombie:isFakeDead() return self.isPlayingDead end
    function zombie:getPersistentOutfitID() return self.outfit end
    function zombie:setPersistentOutfitID(outfit) self.outfit, self.isInit = outfit, false end
    function zombie:setDressInRandomOutfit(isRandom) self.isRandom = isRandom end
    function zombie:dressInPersistentOutfitID(outfit)
        self.outfit, self.isInit, self.clothes = outfit, true, outfit
        if outfit ~= 0 then self.isRandom, self.female = false, outfit < 0 end
    end
    function zombie:dressInPersistentOutfit(name) self:dressInPersistentOutfitID(pickOutfit(name, self.female)) end
    ---What ModelManager does before it draws a zombie
    function zombie:putClothesOn()
        if self.isRandom then
            self.isRandom = false
            timesDressedAtRandom = timesDressedAtRandom + 1
            self:dressInPersistentOutfit(timesDressedAtRandom % 2 == 0 and "Generic01" or "Fireman")
        end
        if not self.isInit then self:dressInPersistentOutfitID(self.outfit) end
    end
    return zombie
end

local standInCount = 0
IsoZombie = { new = function()
    standInCount = standInCount + 1
    local zombie = newZombie()
    zombie.female, zombie.outfit, zombie.isRandom, zombie.isInit = ZombRand(2) == 0, 0, false, false
    return zombie
end }

---@param listed { x: number, y: number, z: integer, outfit: integer, isFakeDead: boolean? }
---@param x number? where it sits down instead
---@param y number?
---@param changeZombie? fun(zombie: table) what the game does with some zombies right after they are on the list
---@return table zombie
local function createZombie(listed, x, y, changeZombie)
    local zombie = table.remove(unusedZombies, 1) or newZombie()
    -- It still wears what the zombie before it wore.
    zombie.female, zombie.isPlayingDead, zombie.listed = ZombRand(2) == 0, false, listed
    zombie:setPersistentOutfitID(getOutfit(listed.outfit))
    zombie.isRandom = zombie.outfit == 0
    x, y = x or listed.x, y or listed.y
    -- During the event, only the square is right.
    zombie.x, zombie.y, zombie.z = math.floor(x) + ZombRand(1000) / 1000, math.floor(y) + ZombRand(1000) / 1000, listed.z
    fire("OnZombieCreate", zombie)
    zombies[#zombies + 1] = zombie
    listed.outfit = zombie.outfit
    if changeZombie then changeZombie(zombie) end
    zombie.x, zombie.y, zombie.isPlayingDead = x, y, listed.isFakeDead or false
    return zombie
end

---The rest of a picture: the mods' turn, and then the drawing
local function draw()
    fire("OnTick")
    for i = 1, #zombies do
        local zombie = zombies[i]
        -- IsoZombie.render() only looks at this for the ones that play dead.
        if zombie.isRandom or not zombie.isPlayingDead then zombie:putClothesOn() end
    end
end

local function emptyWorld()
    for i = 1, #zombies do unusedZombies[#unusedZombies + 1] = zombies[i] end
    zombies = {}
end

local function newWorld()
    emptyWorld()
    gameList, modData = {}, {}
    fire("OnInitGlobalModData")
end

---@param x number
---@param y number
---@param z integer
---@param outfit integer?
---@param changeZombie? fun(zombie: table)
---@return table zombie
local function addZombie(x, y, z, outfit, changeZombie)
    local listed = { x = x, y = y, z = z, outfit = outfit or 0 }
    gameList[#gameList + 1] = listed
    return createZombie(listed, nil, nil, changeZombie)
end

---The zombies of the list come back, in another order.
---@param canMove boolean? each third zombie sits down up to three tiles away
local function loadZombies(canMove)
    for i = #gameList, 1, -1 do
        local listed = gameList[i]
        if canMove and ZombRand(3) == 0 then
            createZombie(listed, math.floor(listed.x) + ZombRand(-3, 4) + 0.5, math.floor(listed.y) + ZombRand(-3, 4) + 0.5)
        else
            createZombie(listed)
        end
    end
    draw()
end

---@param canMove boolean? the places on the list can be old, too
local function saveAndLoad(canMove)
    fire("OnSave")
    for i = 1, #zombies do
        local zombie = zombies[i]
        local step = canMove and 5 or 0
        zombie.listed.x, zombie.listed.y = zombie.x + ZombRand(-step, step + 1), zombie.y + ZombRand(-step, step + 1)
        zombie.listed.isFakeDead = zombie.isPlayingDead
    end
    emptyWorld()
    fire("OnInitGlobalModData")
    loadZombies(canMove)
end

---A zombie that is too far away from the player goes back to the list, with the clothes that it has then.
local function walkAwayAndComeBack()
    for i = 1, #zombies do
        local zombie = zombies[i]
        local listed = zombie.listed
        listed.x, listed.y, listed.outfit, listed.isFakeDead = zombie.x, zombie.y, zombie.outfit, zombie.isPlayingDead
    end
    emptyWorld()
    loadZombies()
end

---@return table<table, integer?> clothes by the zombie's entry on the game's list
local function getClothes()
    local clothes = {}
    for i = 1, #zombies do clothes[zombies[i].listed] = zombies[i].clothes end
    return clothes
end

---@param before table<table, integer?>
---@return integer
local function countSame(before)
    local count = 0
    for listed, clothes in pairs(getClothes()) do
        if before[listed] == clothes then count = count + 1 end
    end
    return count
end

loadFix()

-- Zombies that stand far from each other
newWorld()
for x = 0, 50, 10 do
    for y = 0, 50, 10 do addZombie(x + 0.3, y + 0.6, (x + y) % 3) end
end
draw()
local before = getClothes()
saveAndLoad()
checkBug("zombies wear other clothes after loading", countSame(before) == 0, countSame(before) .. " of 36 wear the same")

-- A crowd, in which nobody can tell by the places who is who
newWorld()
for _ = 1, 300 do addZombie(ZombRand(TOWN_SIZE) + ZombRand(100) / 100, ZombRand(TOWN_SIZE) + ZombRand(100) / 100, 0) end
draw()
before = getClothes()
if IS_FIXED then
    for round = 1, 3 do
        saveAndLoad(true)
        check("each zombie of a crowd wears its own clothes, round " .. round, countSame(before) == 300, countSame(before))
    end
end

-- More zombies than there are labels
newWorld()
for _ = 1, 1500 do addZombie(ZombRand(200) + 0.5, ZombRand(200) + 0.5, 0) end
draw()
before = getClothes()
saveAndLoad(true)
if IS_FIXED then check("nearly all of 1,500 zombies wear their own clothes", countSame(before) > 1450, countSame(before)) end

-- A zombie that nobody has seen yet, next to one that has clothes
newWorld()
local dressed = addZombie(10.5, 10.5, 0)
draw()
local unseen = addZombie(11.5, 10.5, 0)
fire("OnTick")
SAME("a zombie that nobody has seen has no clothes yet", unseen:getPersistentOutfitID())
SAME("and it gets random ones", unseen.isRandom)
local clothes, listedDressed, listedUnseen = dressed.clothes, dressed.listed, unseen.listed
local timesBefore = timesDressedAtRandom
saveAndLoad()
if IS_FIXED then
    check("the one with clothes gets them back", getClothes()[listedDressed] == clothes, getClothes()[listedDressed])
    check("the other one gets its own when it is seen", timesDressedAtRandom == timesBefore + 1 and getClothes()[listedUnseen] ~= clothes, getClothes()[listedUnseen])
end

-- The game dresses some zombies itself as soon as they are on its list: those of a story, and those with the key of a building.
newWorld()
local officer = addZombie(5.5, 5.5, 0, 0, function(zombie) zombie:dressInPersistentOutfit("Police") end)
clothes = officer.clothes
draw()
check("a zombie keeps the clothes that a story gives it", officer.clothes == clothes and officer.outfit == clothes, officer.clothes)
saveAndLoad()
checkBug("an officer turns into someone else after loading", zombies[1].clothes ~= clothes, zombies[1].clothes)

-- A zombie has lost its hat, and the game knew its clothes before.
newWorld()
local hatless = addZombie(5.5, 5.5, 0, 1)
draw()
hatless.outfit = hatless.outfit + HAT_IS_GONE
saveAndLoad()
checkBug("a zombie has its hat back after loading", zombies[1].outfit == 1, zombies[1].outfit)
if IS_FIXED then check("the zombie wears the rest", zombies[1].clothes == 1 + HAT_IS_GONE, zombies[1].clothes) end

-- Some of the zombies play dead. The game doesn't dress them when they come with a number.
newWorld()
for x = 1, 20 do addZombie(x + 0.5, 5.5, 0) end
draw()
for i = 1, 10 do zombies[i].isPlayingDead = true end
before = getClothes()
saveAndLoad()
checkBug("zombies that play dead wear other clothes after loading, too", countSame(before) == 0, countSame(before) .. " of 20 wear the same")
if IS_FIXED then check("zombies that play dead wear their own clothes after loading", countSame(before) == 20, countSame(before)) end

-- The player walks away and comes back, and then loads a save.
newWorld()
for x = 1, 20 do addZombie(x + 0.5, 5.5, 0) end
draw()
before = getClothes()
walkAwayAndComeBack()
check("zombies wear the same when the player comes back", countSame(before) == 20, countSame(before))
if IS_FIXED then
    saveAndLoad()
    check("and when the player loads a save after that", countSame(before) == 20, countSame(before))
end

-- A save from a version of the mod before 0.3.6, which had no labels
if IS_FIXED then
    newWorld()
    gameList = { { x = 5.5, y = 5.5, z = 0, outfit = 0 }, { x = 30.5, y = 5.5, z = 0, outfit = 0 }, { x = 5.5, y = 5.5, z = 1, outfit = 0 } }
    modData[LIST_NAME] = { { x = 7, y = 4, z = 0, listedOutfit = 0, outfit = 77 }, { x = 5, y = 5, z = 1, listedOutfit = 0, outfit = 78 } }
    fire("OnInitGlobalModData")
    for i = 1, #gameList do createZombie(gameList[i]) end
    draw()
    check("a zombie of an old save gets the clothes that were saved for its place", zombies[1].clothes == 77, zombies[1].clothes)
    check("the one far away gets others", zombies[2].clothes ~= 77 and zombies[2].clothes ~= 78, zombies[2].clothes)
    check("the one on the floor above gets its own", zombies[3].clothes == 78, zombies[3].clothes)
end

if HAS_MOD then
    -- Without the fix, or with the fix switched off after a while
    newWorld()
    for x = 1, 40 do addZombie(x + 0.5, 5.5, 0) end
    draw()
    before = getClothes()
    fire("OnSave")

    -- The mod is taken out of the save now.
    local ordinary, females = 0, 0
    for i = 1, #gameList do
        local number = gameList[i].outfit
        if getOutfit(number) == number and OUTFIT_NAMES[split(number) + 1] == "Generic02" then ordinary = ordinary + 1 end
        if number < 0 then females = females + 1 end
    end
    if IS_FIXED then
        check("without the mod, each zombie has ordinary clothes", ordinary == 40, ordinary)
        check("and there are men and women", females > 5 and females < 35, females)
    end

    local settings = SandboxVars.UnofficialProjectZomboidPatch
    local wasOn = settings.ZombieClothes
    settings.ZombieClothes = false
    saveAndLoad()
    if IS_FIXED then check("when the fix is switched off, the zombies get their clothes back once more", countSame(before) == 40, countSame(before)) end
    newWorld()
    addZombie(5.5, 5.5, 0)
    draw()
    fire("OnSave")
    check("with the fix off, the game's list is as it is without the mod", gameList[1].outfit == 0, gameList[1].outfit)
    check("and the save keeps no list of the mod", modData[LIST_NAME] == nil)
    settings.ZombieClothes = wasOn
end

if IS_FIXED then check("one zombie outside the world is enough to find the number of the outfit", standInCount == 1, standInCount) end
check("no errors", #errors == 0, errors[1])
