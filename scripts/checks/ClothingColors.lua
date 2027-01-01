-- Test tool only, never part of the mod.
-- The garments are the game's own, and they go through the game's own functions for saving and loading. The land, the corpses, the mannequins
-- and the inventory window are stand-ins.

load(TOOLS .. "/game_items.lua")
loadClothingItems()
loadFix()
-- The game loads this class after the mod's shared files.
local refreshes = 0
ISInventoryPane = { refreshContainer = function() refreshes = refreshes + 1 end }
ISInventoryPane.__index = ISInventoryPane
startGameWorld()

local function toText(red, green, blue) return string.format("%d %d %d", math.floor(red * 255 + 0.5), math.floor(green * 255 + 0.5), math.floor(blue * 255 + 0.5)) end
---What the game paints a garment with on a character, a corpse or a mannequin
local function getPaint(item)
    local visual = item:getVisual()
    -- The game's WornItems.getItemVisuals() does this each time.
    visual:setInventoryItem(item)
    local tint = visual:getTint(item:getClothingItem())
    return toText(tint:getRedFloat(), tint:getGreenFloat(), tint:getBlueFloat())
end
---The same on the ground, as in WorldItemAtlas
local function getPaintOnGround(item)
    return item:isCustomColor() and toText(item:getColorRed(), item:getColorGreen(), item:getColorBlue()) or getPaint(item)
end
local function getIconColor(item)
    item:synchWithVisual()
    return toText(item:getR(), item:getG(), item:getB())
end

local playerFunctions = __classmetatables[IsoPlayer.class].__index
local redraws = 0
function playerFunctions.resetModelNextFrame() redraws = redraws + 1 end

---@return IsoPlayer
local function newWearer(...)
    local character = newGameCharacter()
    -- A bag is worn somewhere, too, but the game asks another function for it.
    for _, item in ipairs({ ... }) do character:getWornItems():setItem(item:getBodyLocation() or item:canBeEquipped(), item) end
    return character
end

---All garments of the game that have a color in their script, or had one before the fix.
local garments = {}
do
    local scripts, colors = getScriptManager():getAllItems(), 0
    for i = 0, scripts:size() - 1 do
        local script = scripts:get(i)
        local item = script:getClothingItemAsset() and not script:getObsolete() and instanceItem(script:getFullName())
        if item and item:getVisual() and (script:getR() < 1 or script:getG() < 1 or script:getB() < 1 or item:allowRandomTint()) then
            garments[#garments + 1] = item
            if not item:allowRandomTint() then colors = colors + 1 end
        end
    end
    SAME("garments that only have a color for their icon", colors)
end

---A player wears a garment that has just been loaded.
---@return InventoryItem
local function wearLoaded(item)
    local loaded = saveAndLoad(item)
    fire("OnPlayerUpdate", newWearer(loaded))
    return loaded
end

local changed, changedIcons, changedOnGround, examples = 0, 0, 0, {}
for i = 1, #garments do
    local item = garments[i]
    local paint, icon = getPaint(item), getIconColor(item)
    local loaded = wearLoaded(item)
    if getPaint(loaded) ~= paint then
        changed = changed + 1
        if #examples < 5 then examples[#examples + 1] = item:getType() .. " from " .. paint .. " to " .. getPaint(loaded) end
    end
    if getPaintOnGround(loaded) ~= paint then changedOnGround = changedOnGround + 1 end
    if getIconColor(loaded) ~= icon then changedIcons = changedIcons + 1 end
end
print("     " .. changed .. " of " .. #garments .. " kinds change their color, and " .. changedOnGround .. " on the ground: " .. table.concat(examples, ", "))
checkBug("clothes change their color when they are loaded", changed > 0 and changedOnGround > 0, changed .. " and " .. changedOnGround)
if IS_FIXED then
    check("no garment changes its color", changed == 0 and changedOnGround == 0, changed)
    check("no icon changes its color", changedIcons == 0, changedIcons)
end

local GREEN_SHIRT = "Base.Tshirt_Profession_VeterenGreen"
local function newShirt() return instanceItem(GREEN_SHIRT) end
local function loadShirt() return saveAndLoad(newShirt()) end
SAME("the veteran's new T-shirt", getPaint(newShirt()))
SAME("its icon after loading", getIconColor(wearLoaded(newShirt())))

local shirt = wearLoaded(wearLoaded(wearLoaded(newShirt())))
if IS_FIXED then check("it stays like that after three loads", getPaint(shirt) == "255 255 255", getPaint(shirt)) end

-- ---------------------------------------------------------------- how often the character is drawn anew
redraws = 0
local wearer = newWearer(loadShirt())
for _ = 1, 10 do fire("OnPlayerUpdate", wearer) end
if IS_FIXED then check("the character is drawn anew once", redraws == 1, redraws) end

-- ---------------------------------------------------------------- colors that somebody has given to a garment
local function paintRed(item)
    item:setColorRed(1)
    item:setColorGreen(0)
    item:setColorBlue(0)
    item:setColor(Color.new(1, 0, 0, 1))
    item:setCustomColor(true)
    return item
end
SAME("a green T-shirt that an admin has painted red", getPaint(wearLoaded(paintRed(newShirt()))))
SAME("a white shirt that an admin has painted red", getPaint(wearLoaded(paintRed(instanceItem("Base.Shirt_FormalWhite")))))
local suit = paintRed(instanceItem("Base.Boilersuit"))
SAME("a boilersuit that an admin has painted red", getPaint(wearLoaded(suit)))

-- ---------------------------------------------------------------- the other places
local function newThing(javaType, values)
    values.javaType = javaType
    return values
end
local function onGround(item) return newThing("IsoWorldInventoryObject", { getItem = function() return item end }) end
local function wornBy(javaType, item)
    local wornItems = item and newWearer(item):getWornItems()
    return newThing(javaType, { getWornItems = function() return wornItems end })
end
FBORenderChunk = { DIRTY_OBJECT_MODIFY = 256 }
local function newMannequin(item)
    local mannequin = wornBy("IsoMannequin", item)
    mannequin.index, mannequin.redraws, mannequin.looks = 0, 0, 0
    function mannequin.getObjectIndex()
        mannequin.looks = mannequin.looks + 1
        return mannequin.index
    end
    function mannequin.invalidateRenderChunkLevel(_, flags) if flags == 256 then mannequin.redraws = mannequin.redraws + 1 end end
    return mannequin
end
local function isRight(item) return getPaint(item) == "255 255 255" and getPaintOnGround(item) == "255 255 255" end

local lying, dead, standing = loadShirt(), loadShirt(), loadShirt()
local square = {
    getObjects = function() return javaList({ newThing("IsoObject", {}), onGround(lying), onGround(nil), newMannequin(standing) }) end,
    getStaticMovingObjects = function() return javaList({ wornBy("IsoDeadBody", nil), wornBy("IsoDeadBody", dead), newThing("IsoFallingClothing", {}) }) end,
}
local isNewLand = true
local chunk = {
    isNewChunk = function() return isNewLand end,
    getMinLevel = function() return -1 end,
    getMaxLevel = function() return 2 end,
    getGridSquare = function(_, x, y, z) return x == 7 and y == 7 and z == 2 and square or nil end,
}
fire("LoadChunk", chunk)
check("the fix doesn't look at land that nobody has seen before", not isRight(lying) and not isRight(dead) and not isRight(standing))
isNewLand = false
fire("LoadChunk", chunk)
checkBug("a T-shirt on the ground is dark after loading", not isRight(lying), getPaintOnGround(lying))
checkBug("so is one on a corpse", not isRight(dead), getPaint(dead))
checkBug("so is one on a mannequin", not isRight(standing), getPaint(standing))

lying, dead = loadShirt(), loadShirt()
fire("OnObjectAdded", onGround(lying))
fire("OnObjectAdded", newThing("IsoObject", {}))
fire("OnDeadBodySpawn", wornBy("IsoDeadBody", dead))
checkBug("on a server, a T-shirt is dark when a player drops it", not isRight(lying), getPaintOnGround(lying))
checkBug("on a server, a T-shirt is dark when somebody in it has died", not isRight(dead), getPaint(dead))
dead, redraws = loadShirt(), 0
fire("OnZombieDead", newWearer(dead))
if IS_FIXED then check("also while the zombie is falling", isRight(dead) and redraws == 1, getPaint(dead) .. ", " .. redraws) end

-- ---------------------------------------------------------------- mannequins on a server
local function runFor(milliseconds)
    now = now + milliseconds
    fire("OnTick")
end

local alone = newMannequin(newShirt())
fire("OnObjectAdded", alone)
runFor(1000)
check("in single player, nobody looks at the mannequins again", alone.looks == 0, alone.looks)

SIDE = "client"
local mannequin = newMannequin(newShirt())
fire("OnObjectAdded", mannequin)
runFor(1000)
if IS_FIXED then check("a mannequin in the right colors isn't drawn anew", mannequin.redraws == 0 and mannequin.looks == 1, mannequin.redraws .. ", " .. mannequin.looks) end
-- The server's answer replaces the clothes when the land is there already.
standing = loadShirt()
mannequin.getWornItems = wornBy("IsoMannequin", standing).getWornItems
runFor(1000)
checkBug("on a server, a T-shirt on a mannequin is dark after the server's answer", not isRight(standing), getPaint(standing))
for _ = 1, 20 do runFor(50) end
if IS_FIXED then
    check("the mannequin is drawn anew once", mannequin.redraws == 1, mannequin.redraws)
    check("the fix looks at it every half second", mannequin.looks == 4, mannequin.looks)
end
mannequin.index = -1
runFor(1000)
local looks = mannequin.looks
runFor(1000)
check("the fix forgets a mannequin whose land has gone", mannequin.looks == looks, mannequin.looks - looks)
SIDE = "single-player"

-- ---------------------------------------------------------------- the inventory window
local listed, sprayCan = loadShirt(), saveAndLoad(paintRed(instanceItem("Base.SprayPaint")))
setFirstPlayer(newGameCharacter())
redraws = 0
local pane = setmetatable({ player = 0, inventory = { getItems = function() return javaList({ sprayCan, listed }) end } }, ISInventoryPane)
pane:refreshContainer()
pane:refreshContainer()
checkBug("a T-shirt is dark when it comes out of a container in a save", not isRight(listed), getPaint(listed))
if IS_FIXED then check("the player is drawn anew, because the T-shirt may be a worn one", redraws == 1, redraws) end
check("the window shows its list as before", refreshes == 2, refreshes)
check("something that isn't a garment keeps its own color", sprayCan:isCustomColor())
check("no function has failed", #errors == 0, errors[1])
