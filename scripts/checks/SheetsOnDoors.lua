-- Test tool only, never part of the mod.
-- The game's own action that takes a sheet down, on a server. What a door does in the server and in a player's game follows IsoDoor in the
-- game's Java code: removeSheet(), toggleCurtain() and setCurtainOpen().

SIDE = "client"
require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISRemoveSheetAction")
loadFix()

---The room behind the door, as the player's game shows it
local isBright
local toggles, sheets

---@param javaType string "IsoDoor", or "IsoCurtain" for a sheet at a window
---@param isOpen boolean
local function newSheet(javaType, isOpen)
    local hasCurtain = true
    isBright, toggles, sheets = isOpen, 0, 0
    local object = { javaType = javaType }
    function object:getObjectIndex() return 1 end
    function object:HasCurtains() return hasCurtain and self or nil end
    function object:isCurtainOpen() return hasCurtain and isOpen end
    function object:toggleCurtain()
        if not isServer() then error("only the server should do that") end
        toggles, isOpen = toggles + 1, not isOpen
        -- The server's message. The player's game calculates the light again.
        isBright = isOpen
    end
    function object:removeSheet(character)
        hasCurtain, sheets = false, sheets + (character and 1 or 0)
        -- The server's message about a door names no character, and the player's game stops with an error before it gets to the light.
        if not isServer() or javaType ~= "IsoDoor" then isBright = true end
    end
    return object
end

local ann = newCharacter()
function ann:faceThisObjectAlt(object) if not object then error("nothing to turn to") end end

---@param side string
---@param object table
---@return boolean isDone
local function takeDown(side, object)
    SIDE = side
    local isDone = ISRemoveSheetAction:new(ann, object):complete()
    SIDE = "client"
    return isDone
end

check("the server takes down a closed sheet", takeDown("server", newSheet("IsoDoor", false)) == true and sheets == 1, sheets)
checkBug("the room behind the door stays dark", not isBright)
check("a closed sheet is opened once at most", toggles == (IS_FIXED and 1 or 0), toggles)

check("the server takes down an open sheet", takeDown("server", newSheet("IsoDoor", true)) == true and sheets == 1, sheets)
check("the room stays bright, and the sheet isn't moved first", isBright and toggles == 0, toggles)

check("so does a sheet at a window", takeDown("server", newSheet("IsoCurtain", false)) == true and isBright and toggles == 0, toggles)

check("alone, the game does it right", takeDown("single-player", newSheet("IsoDoor", false)) == true and isBright and toggles == 0, toggles)

local bareDoor = newSheet("IsoDoor", false)
onServer(function() bareDoor:removeSheet() end)
toggles = 0
takeDown("server", bareDoor)
check("a door whose sheet is gone already isn't touched", toggles == 0, toggles)
