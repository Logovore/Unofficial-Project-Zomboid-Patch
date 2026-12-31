-- Unofficial Project Zomboid Patch: an invitation to a faction says to which one.
--
-- The game takes the name for the text from "factionName", and nothing sets that there. So the window says "Ann is inviting you to  faction".

require("ISUI/ISModalDialog")
require("ISUI/UserPanel/ISFactionUI")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@param host string the player who invites
---@param factionName string?
---@return string
local function invitationText(host, factionName)
    -- Umbrella 42.23.0 says that getText takes two arguments. The game's Java function takes any number.
    ---@diagnostic disable-next-line: redundant-parameter
    return getText("IGUI_FactionUI_Invitation", host, factionName)
end

---The game made the window as wide as the text without the name needs.
---@param window ISModalDialog
local function widen(window)
    local yesButton, noButton = window.yes, window.no
    if not yesButton or not noButton then return end

    local width = ISModalDialog.CalcSize(window.width, window.height, window.text)
    local half = (width - window.width) / 2
    window:setX(window.x - half)
    window:setWidth(width)
    yesButton:setX(yesButton.x + half)
    noButton:setX(noButton.x + half)
end

---@param faction Faction
---@param host string
local function addFactionName(faction, host)
    local window = ISFactionUI.inviteDialogs[host]
    -- Without a window, the player is in a faction already. With another text, the game has put the name in itself.
    if not window or window.text ~= invitationText(host, nil) or not Switches.isOn("FactionInvitation") then return end

    window.text = invitationText(host, faction:getName())
    widen(window)
end

-- The game's own listener, which makes the window, comes first, because its file is loaded above.
Events.ReceiveFactionInvite.Add(addFactionName)
