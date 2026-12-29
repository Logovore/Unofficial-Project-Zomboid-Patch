-- Test tool only, never part of the mod.
-- The game's own belt slots and tooltip. The mouse stays over a slot, and the slots are hidden for a while, like during a drive.

load(TOOLS .. "/screen.lua")
JoypadState = { players = {} }
ObjectTooltip = { new = function() return setmetatable({}, { __index = function() return function() return 0 end end }) end }
UIManager.getMoodleUI = function() end
function getPlayerContextMenu() return { isAnyVisible = function() return false end } end

require("ISUI/ISToolTipInv")
require("TimedActions/ISTimedActionQueue")
require("Hotbar/ISHotbar")
loadFix()

local player, hammer, vehicle = newCharacter(), {}, nil
function getSpecificPlayer() return player end
function player:getVehicle() return vehicle end
function player:getInventory() return { contains = function() return true end } end
function player:isEquipped() return false end
function player:getAttachedItem() return hammer end
function hammer:getAttachedSlot() return 1 end
function hammer:getAttachedToModel() return "Hammer" end
function hammer:isBroken() return false end
-- These parts need the whole screen, and the tooltip doesn't depend on them.
function ISHotbar:refresh() end
function ISHotbar:loadPosition() end
function ISHotbar:setSizeAndPosition() end
function ISHotbar:canBeAttached() return true end

local belt = ISHotbar:new(player)
belt:addToUIManager()
belt.availableSlot, belt.attachedItems = { { def = {} } }, { hammer }
local mouseSlot = 1
function belt:getSlotIndexAt() return mouseSlot end

---One frame: the game updates the slots, and then it draws all windows that it knows.
local function runFrame()
    belt:update()
    local tooltip = belt.toolRender
    if tooltip and shownWindows[tooltip.javaObject] then
        tooltip.javaObject:setReallyVisible(tooltip:isVisible())
        belt.javaObject:setReallyVisible(belt:isVisible())
        tooltip:prerender()
    end
end
local function countTooltips()
    local count = 0
    for window in pairs(shownWindows) do
        if window.luaElement ~= belt and window:isVisible() == true then count = count + 1 end
    end
    return count
end

runFrame()
check("the tooltip shows when the mouse is over a slot", isShown(belt.toolRender))
mouseSlot = -1
runFrame()
check("and it goes away with the mouse", not isShown(belt.toolRender))
mouseSlot = 1
runFrame()
check("and comes back", isShown(belt.toolRender))
belt:setVisible(false)
runFrame()
runFrame()
check("while the slots are hidden, the tooltip is hidden too", not isShown(belt.toolRender) and countTooltips() == 0, countTooltips())
belt:setVisible(true)
runFrame()
checkBug("after Esc, the tooltip never comes back", not isShown(belt.toolRender))
vehicle = { isDriver = function() return true end }
runFrame()
runFrame()
vehicle = nil
belt:setVisible(true)
runFrame()
runFrame()
checkBug("nor after a drive", not isShown(belt.toolRender))
check("there is never more than one tooltip", countTooltips() <= 1, countTooltips())
local windows = 0
for _ in pairs(shownWindows) do windows = windows + 1 end
check("and no old one stays behind", windows <= 2, windows)
