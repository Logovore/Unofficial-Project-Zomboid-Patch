-- Test tool only, never part of the mod.
-- A right-click in the inventory, with the game's own menu and items.

load(TOOLS .. "/screen.lua")
load(TOOLS .. "/game_items.lua")
require("luautils")
require("ISUI/ISContextMenu")
require("ISUI/ISInventoryPane")
require("ISUI/ISInventoryPaneContextMenu")

local originalCreateMenu = ISInventoryPaneContextMenu.createMenu
---What the game's menu has got.
---@type (InventoryItem|table)[]
local menuItems
function ISInventoryPaneContextMenu.createMenu(player, isInPlayerInventory, items, ...)
    menuItems = items
    return originalCreateMenu(player, isInPlayerInventory, items, ...)
end

loadFix()
startGameWorld()

local player, ground = newGameCharacter(), newGameCharacter():getInventory()
---@type ISContextMenu
local menu

-- What isn't running here: the players, the world, the other windows and the speed of the game
function getSpecificPlayer() return player end
function getPlayerContextMenu() return menu end
function getPlayerLoot() return { inventory = ground } end
function getCell() return { setDrag = function() end } end
function getTexture() return { splitIcon = function() end } end
function UIManager.getSpeedControls() return { getCurrentGameSpeed = function() return 1 end } end
ISHotbar = { doMenuFromInventory = function() end }
ISEntityUI = { OpenHandcraftWindow = function() end }
function ISInventoryPaneContextMenu.addToolTip() return {} end
function ISInventoryPaneContextMenu.getContainers()
    local containers = ArrayList.new()
    containers:add(player:getInventory())
    return containers
end

---@param ... string the names of the items
---@return table stack as the inventory has it, with the first item twice
local function newStack(...)
    local items = {}
    for _, itemName in ipairs({ ... }) do
        local item = give(player, itemName)
        item:setName("Something")
        if #items == 0 then items[1] = item end
        items[#items + 1] = item
    end
    return { items = items, name = "Something", cat = items[1]:getCategory() }
end

---@param selection (InventoryItem|table)[]
---@return string lines what the menu offers, or "" if there is no menu
local function openMenu(selection)
    menu = ISContextMenu:new(0, 0, 1, 1)
    menu.instanceMap, menu.subMenuPool = {}, {}
    menu:initialise()
    menu:instantiate()
    local isDone = pcall(ISInventoryPaneContextMenu.createMenu, 0, true, selection, 100, 100)
    if not isDone then
        takeGameErrors()
        return ""
    end
    local lines = {}
    for i = 1, menu.numOptions - 1 do lines[i] = menu.options[i].name:gsub("ContextMenu_", "") end
    return table.concat(lines, ", ")
end

local lines = openMenu({ newStack("Base.Apple", "Base.Apple") })
check("a stack of apples has a menu with Eat", lines:contains("Eat") and lines:contains("Drop"), lines)
SAME("menu of the apples", lines)
SAME("menu of a stack with a hammer first", openMenu({ newStack("Base.Hammer", "Base.Apple") }))
SAME("menu of a single apple", openMenu({ give(player, "Base.Apple") }))
SAME("menu of a single hammer", openMenu({ give(player, "Base.Hammer") }))

for _, names in ipairs({ { "Base.Apple", "Base.Hammer" }, { "Base.Apple", "Base.Apple", "Base.Hammer" } }) do
    local stack = newStack(unpack(names))
    lines = openMenu({ stack })
    local label = #names .. " things with the same name, and food comes first: "
    checkBug(label .. "there is no menu", lines == "", lines)
    if IS_FIXED then check(label .. "the menu has everything but Eat", lines:contains("Drop") and lines:contains("Equip") and not lines:contains("Eat"), lines) end
    check(label .. "the inventory's own stack stays as it is", stack.items[1]:getType() == "Apple" and stack.items[2]:getType() == "Apple" and #stack.items == #names + 1)
end

-- CleanUI leaves out the title of a closed stack with 200 things or more, and its own menu knows that.
local stackWithoutTitle = newStack("Base.Apple", "Base.Hammer")
table.remove(stackWithoutTitle.items, 1)
openMenu({ stackWithoutTitle })
check("a stack without a title goes to the menu as it is", menuItems[1] == stackWithoutTitle)
