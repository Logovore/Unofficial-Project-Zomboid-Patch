-- Test tool only, never part of the mod.
-- What the game's own windows and menus need, for the checks that look at them. Nothing is drawn.

UIFont = { Small = "Small", Medium = "Medium", Large = "Large" }
function getTextManager()
    return {
        getFontFromEnum = function() return { getLineHeight = function() return 20 end } end,
        getFontHeight = function() return 20 end,
        MeasureFont = function() return 20 end,
        MeasureStringX = function(_, _, text) return #text * 8 end,
        MeasureStringY = function() return 20 end,
    }
end
function getTexture() return nil end
function getISUIStackTrace() return "" end
function getMouseX() return 0 end
function getMouseY() return 0 end
local green = { getR = function() return 0 end, getG = function() return 1 end, getB = function() return 0 end }
local red = { getR = function() return 1 end, getG = function() return 0 end, getB = function() return 0 end }
function getCore()
    local known = {
        getScreenWidth = function() return 1920 end, getScreenHeight = function() return 1080 end, getOptionContextMenuFont = function() return "Medium" end,
        getGoodHighlitedColor = function() return green end, getBadHighlitedColor = function() return red end,
    }
    -- All other options are off, and so are the debug mode and the tutorial.
    return setmetatable(known, { __index = function() return function() return false end end })
end

---The part of a window that is Java code. Only its place and whether it shows matter here.
UIElement = { new = function(luaElement)
    local values = { Visible = true }
    return setmetatable({ luaElement = luaElement }, { __index = function(_, name)
        local kind, key = name:match("^(%l+)(%u%a*)$")
        if kind == "set" then return function(_, value) values[key] = value end end
        if kind == "get" then return function() return values[key] or 0 end end
        if kind == "is" then return function() return values[key] or false end end
        return function() end
    end })
end }

---Buttons fade when the mouse is over them.
UITransition = { new = function() return setmetatable({}, { __index = function() return function() return 0 end end }) end }

---All windows that the game knows, in no order.
shownWindows = {}
UIManager = {
    AddUI = function(window) shownWindows[window] = true end,
    RemoveElement = function(window) shownWindows[window] = nil end,
    getSpeedControls = function() end,
}
---Can the player see this window?
function isShown(window) return window ~= nil and window.javaObject ~= nil and shownWindows[window.javaObject] == true and window:isVisible() == true end

---The window for a new character counts on some files that the game loads earlier.
function loadCharacterCreation()
    require("ISUI/ISPanelJoypad")
    require("ISUI/ISScrollingListBox")
    -- The file that loads right before it. This one only adds functions there.
    CharacterCreationMain = CharacterCreationMain or {}
    require("OptionScreens/CharacterCreationProfession")
end
