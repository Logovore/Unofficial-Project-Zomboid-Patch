-- Unofficial Project Zomboid Patch: the menu of a campfire, a fireplace or a barbecue burns the item that the player has clicked.
--
-- The menu shows one line per name, such as "Baseball Bat" and "Broken Baseball Bat". But each line keeps only the type of its item, and
-- both bats have the same type. So the game burns the first bat that it finds, even if that is the good one.

require("Camping/ISCampingMenu")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---The name on the line that the player has clicked, while the game looks for the items to burn.
---@type string?
local clickedName

---@param isValid fun(item: InventoryItem?): boolean?
---@return fun(item: InventoryItem?): boolean?
local function onlyWithClickedName(isValid)
    return function(item)
        if clickedName and item and item:getName() ~= clickedName then return false end

        return isValid(item)
    end
end

---@param queueActions function the game's function for the line
---@param name string
---@return function
local function forItemsNamed(queueActions, name)
    return function(...)
        clickedName = name
        -- pcall, because an error must not leave the name behind. Otherwise, the next menu would show only items with this name.
        pcall(queueActions, ...)
        clickedName = nil
    end
end

---@class UnofficialProjectZomboidPatch.FuelLine : umbrella.ISContextMenu.Option
---@field itemForTexture InventoryItem?

---The functions that look for an item by its type.
---@return table<function, boolean?>
local function getFunctionsThatSearch()
    return {
        [ISCampingMenu.onAddFuel] = true,
        [ISCampingMenu.onAddMultipleFuel] = true,
        [ISCampingMenu.onLightFromLiterature] = true,
    }
end

---@param menu ISContextMenu
---@param item InventoryItem? the item of the line that opens this menu
local function bindLinesToItems(menu, item)
    local isSearching = getFunctionsThatSearch()
    for i = 1, #menu.options do
        ---@type UnofficialProjectZomboidPatch.FuelLine
        local option = menu.options[i]
        local optionItem = option.itemForTexture or item
        -- ISContextMenu:addActionsOption() keeps the function here.
        if optionItem and isSearching[option.param1] then option.param1 = forItemsNamed(option.param1, optionItem:getName()) end
        local subMenu = option.subOption and menu:getSubMenu(option.subOption)
        if subMenu then bindLinesToItems(subMenu, optionItem) end
    end
end

---The game adds its submenu as the last line.
---@param menu ISContextMenu
---@param previousLineCount integer
local function bindNewLines(menu, previousLineCount)
    if #menu.options == previousLineCount or not Switches.isOn("ClickedFuel") then return end

    local option = menu.options[#menu.options]
    local subMenu = option.subOption and menu:getSubMenu(option.subOption)
    if subMenu then bindLinesToItems(subMenu, nil) end
end

ISCampingMenu.isValidFuel = onlyWithClickedName(ISCampingMenu.isValidFuel)
ISCampingMenu.isValidTinder = onlyWithClickedName(ISCampingMenu.isValidTinder)

local originalDoAddFuelOption = ISCampingMenu.doAddFuelOption
local originalDoLightFireOption = ISCampingMenu.doLightFireOption

---@param menu ISContextMenu
---@param ... any
---@return boolean hasFuelLines
function ISCampingMenu.doAddFuelOption(menu, ...)
    local lineCount = #menu.options
    local hasFuelLines = originalDoAddFuelOption(menu, ...)
    bindNewLines(menu, lineCount)
    return hasFuelLines
end

---@param playerObj IsoPlayer
---@param menu ISContextMenu
---@param ... any
function ISCampingMenu.doLightFireOption(playerObj, menu, ...)
    local lineCount = #menu.options
    originalDoLightFireOption(playerObj, menu, ...)
    bindNewLines(menu, lineCount)
end
