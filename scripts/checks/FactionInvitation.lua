-- Test tool only, never part of the mod.
-- The game's own window for an invitation to a faction. Its text follows the game's English one.

load(TOOLS .. "/screen.lua")
function getText(key, host, factionName)
    if key ~= "IGUI_FactionUI_Invitation" then return key end
    return (host or "") .. " is inviting you to " .. (factionName or "") .. " faction, accept?"
end

local myFaction
Faction = { getPlayerFaction = function() return myFaction end }
function getPlayer() return "Ben's character" end
MainScreen = {}
function UIManager.setShowPausedMessage() end
local answers = {}
function acceptFactionInvite(faction, host, username, isAccepted) answers[#answers + 1] = { faction, host, username, isAccepted } end

-- The file with the window for a faction counts on these two, which the game loads earlier.
require("ISUI/ISModalDialog")
require("ISUI/ISButton")
require("ISUI/UserPanel/ISFactionUI")
loadFix()

---@param name string
local function newFaction(name) return { getName = function() return name end } end

---@return ISModalDialog? window
local function invite(faction, host)
    fire("ReceiveFactionInvite", faction, host, "Ben")
    if errors[1] then error(errors[1]) end
    local window = ISFactionUI.inviteDialogs[host]
    if window then window.javaObject:setReallyVisible(true) end
    return window
end

---@return boolean
local function isInOrder(window)
    local middle = window.width / 2
    local isTextInside = #window.text * 8 <= window.width
    local areButtonsCentered = middle - (window.yes.x + window.yes.width) == window.no.x - middle and window.yes.x > 0
    return isTextInside and areButtonsCentered and window.x + middle == 960
end

local foxes, riverside = newFaction("Red Foxes"), newFaction("The Honorable Survivors of Riverside and Brandenburg")
local window = invite(foxes, "Ann")
check("the window says who invites", window.text:contains("Ann is inviting you"), window.text)
checkBug("it doesn't say which faction it is", not window.text:contains("Red Foxes"), window.text)
check("the window is in the middle, and so are its buttons", isInOrder(window), window.x .. " " .. window.width .. " " .. window.yes.x .. " " .. window.no.x)

invite(riverside, "Ann")
check("while the window is open, another invitation from the same player changes nothing", ISFactionUI.inviteDialogs.Ann == window, window.text)
check("and the text stays as it is", window.text == getText("IGUI_FactionUI_Invitation", "Ann", IS_FIXED and "Red Foxes" or nil), window.text)

window:onClick(window.yes)
local answer = answers[1] or {}
check("with Yes, the server hears which faction it is", answer[1] == foxes and answer[2] == "Ann" and answer[3] == "Ben" and answer[4] == true)
check("the window is closed", not isShown(window))

window = invite(riverside, "Cid")
checkBug("a long name isn't there either", not window.text:contains("Brandenburg"), window.text)
check("the text has room, and the buttons stay in the middle", isInOrder(window), window.x .. " " .. window.width .. " " .. window.yes.x .. " " .. window.no.x)
window:onClick(window.no)
check("with No, the server hears that, too", #answers == 2 and answers[2][1] == riverside and answers[2][4] == false)

-- What the game does once its own code knows the name
factionName = "Blue Jays"
window = invite(newFaction("Blue Jays"), "Dan")
check("when the game has put the name in itself, the text stays as it is", window.text == "Dan is inviting you to Blue Jays faction, accept?", window.text)
SAME("and so does the window", table.concat({ window.x, window.width, window.yes.x, window.no.x }, " "))
factionName = nil

myFaction = foxes
check("a player who is in a faction gets no window", invite(riverside, "Eve") == nil)
