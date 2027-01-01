-- Test tool only, never part of the mod.
-- What every check needs of the game, and what isn't running here: events, sandbox settings, texts, chance, time and timed actions.
-- The code that the checks look at is the game's own, not a stand-in.
--
-- check_mod.py runs each check three times. RUN says which time it is: "without the mod", "with the fix", or "with the fix off".
-- FIX is the name of the fix.

HAS_MOD = RUN ~= "without the mod"
IS_FIXED = RUN == "with the fix"

---For what has to be right in all three runs.
---@param label string
---@param isRight any
---@param detail any
function check(label, isRight, detail)
    print((isRight and "PASS " or "FAIL ") .. label .. (isRight and "" or "   " .. tostring(detail)))
end

---The bug has to show without the fix, so that the check proves something. And it has to be gone with the fix.
---@param bug string
---@param isThere any
---@param detail any
function checkBug(bug, isThere, detail)
    if IS_FIXED then
        check("fixed: " .. bug, not isThere, detail)
    else
        check("the game's bug: " .. bug, isThere, detail)
    end
end

---For values that the fix must not change. check_mod.py compares them between the three runs.
---@param label string
---@param value any
function SAME(label, value) print("SAME " .. label .. ": " .. tostring(value)) end

function loadFix()
    if HAS_MOD then require("UnofficialProjectZomboidPatch/" .. FIX) end
end

-- ---------------------------------------------------------------- this game, and its settings
SIDE = "single-player"              -- or "server", or "client" for the game of a player who has joined one
function isServer() return SIDE == "server" end
function isClient() return SIDE == "client" end
function getDebug() return false end
function getCore() return { getDebug = function() return false end, getOptionTimedActionGameSpeedReset = function() return false end } end
function getText(key) return key end
function getTextOrNull(key) return key end
function log() end
function instanceof(object, name) return type(object) == "table" and object.javaType == name end
function string.contains(text, part) return text:find(part, 1, true) ~= nil end
DebugType = { Action = { warn = function() end } }
LuaEventManager = { AddEvent = function() end }
-- The queue of timed actions asks for these states of a character when it loads.
for _, name in pairs({ "ClimbThroughWindowState", "ClimbOverFenceState", "ClimbOverWallState", "ClimbState", "ClimbDownState", "CloseWindowState",
        "OpenWindowState", "ForceOpenState" }) do
    _G[name] = { instance = function() return name end }
end

SandboxVars = { UnofficialProjectZomboidPatch = { [FIX] = RUN ~= "with the fix off" } }
---The IDs of the other mods that are active.
otherMods = {}
function getActivatedMods()
    return { contains = function(_, id)
        for i = 1, #otherMods do if otherMods[i] == id then return true end end
        return false
    end }
end

---A Java list, which counts from 0.
function javaList(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end

---Chance, but the same in each run.
local seed = 20261229
function ZombRand(low, high)
    if not high then low, high = 0, low end
    seed = (seed * 1103515245 + 12345) % 2147483648
    return low + math.floor(seed / 65536) % math.max(1, high - low)
end

---In milliseconds.
now = 0
function getTimestampMs() return now end

-- ---------------------------------------------------------------- events
local handlers = {}
---The errors in functions that an event called.
errors = {}
Events = setmetatable({}, { __index = function(_, name)
    handlers[name] = handlers[name] or {}
    return { Add = function(handler) handlers[name][#handlers[name] + 1] = handler end, Remove = function() end }
end })

---As in the game, an error in one function doesn't keep the others from running.
function fire(name, ...)
    local list = handlers[name] or {}
    for i = 1, #list do
        local isDone, message = pcall(list[i], ...)
        if not isDone then errors[#errors + 1] = name .. ": " .. tostring(message) end
    end
end
triggerEvent = fire
function countHandlers(name) return #(handlers[name] or {}) end
---For handlers in the game's own files that a check doesn't need.
function removeHandlers(name) handlers[name] = nil end
function countAllHandlers()
    local count = 0
    for _, list in pairs(handlers) do count = count + #list end
    return count
end

-- ---------------------------------------------------------------- timed actions. This follows IsoGameCharacter.update, BaseAction and LuaTimedActionNew.
LuaTimedActionNew = {}
function LuaTimedActionNew.new(luaAction, character)
    local action = { maxTime = luaAction.maxTime, currentTime = -2, delta = 0, isLooped = luaAction.loopedAction }
    ---As in the game, an error in one of the functions doesn't end the action.
    local function call(name)
        if not luaAction[name] then return nil end

        local isDone, result = pcall(luaAction[name], luaAction)
        if not isDone then errors[#errors + 1] = name .. ": " .. tostring(result) end
        return isDone and result
    end
    function action:isStarted() return self.started or false end
    function action:forceStop() self.isStopForced = true end
    function action:forceComplete() self.isCompleteForced = true end
    function action:getJobDelta() return self.delta end
    function action:setJobDelta(delta) self.delta, self.currentTime = delta, self.maxTime * delta end
    function action:resetJobDelta() self.delta, self.currentTime = 0, 0 end
    function action:hasStalled() return false end
    function action:isFinished() return not self.waitsForServer and self.currentTime >= self.maxTime and self.maxTime ~= -1 end
    function action:isOver() return self:isFinished() or self.isCompleteForced end

    function action:start()
        self.started, self.currentTime, self.isStopForced, self.isCompleteForced = true, 0, false, false
        call("start")
        -- Only the player's game does an action without complete(), such as walking.
        self.waitsForServer = isClient() and luaAction.complete ~= nil
        if self.waitsForServer then sendToServer(luaAction) end
    end
    function action:update()
        self.currentTime = self.currentTime + 1
        if self.maxTime > 0 then self.delta = math.min(self.currentTime / self.maxTime, 1) end
        call("update")
        -- The server's word: "done" or "rejected".
        if self.answer == "done" then self.isCompleteForced = true elseif self.answer == "rejected" then self.isStopForced = true end
    end
    ---The game accepts only true or false here, and takes anything else for false.
    function action:isValid() return call("isValid") == true end
    function action:startUnlessWaiting()
        if call("waitToStart") == false then self:start() end
    end
    ---One frame of the character's update.
    function action:run()
        local isValid = self:isValid()
        if isValid and not self.started then
            self:startUnlessWaiting()
        elseif isValid and not self:isOver() and not self.isStopForced then
            self:update()
        end
        if isValid and not self:isOver() and not self.isStopForced then return end

        if self:isOver() then
            call("perform")
            if not isClient() then call("complete") end
            -- An action that moves several things one after the other has a new time now, and goes on.
            local goesOn = self.isLooped or not self:isOver()
            self.isCompleteForced = false
            if goesOn then return end
        elseif self.started then
            self.isStopped = true
            call("stop")
        end
        character:removeAction(self)
    end
    for _, name in pairs({ "setActionAnim", "setAnimVariable", "setOverrideHandModelsObject", "setPathfinding", "setAllowedWhileDraggingCorpses",
            "setCurrentTime", "setOverrideAnimation", "stopTimedActionAnim", "setWaitForFinished" }) do
        action[name] = function() end
    end
    function action:setLoopedAction(isLooped) self.isLooped = isLooped end
    function action:setTime(time) self.maxTime = time end
    return action
end

---@class Character a stand-in for the player, with what timed actions ask for
function newCharacter()
    local character = { javaType = "IsoPlayer", actions = {}, says = {} }
    ---An action can already start here, while the one before it is in perform(). In single player, that is before its complete().
    function character:StartAction(action)
        self.actions = { action }
        if action:isValid() then action:startUnlessWaiting() end
    end
    function character:removeAction(action) if self.actions[1] == action then self.actions = {} end end
    function character:getCharacterActions() return { contains = function(_, action) return self.actions[1] == action end } end
    function character:getMoodles() return { getMoodleLevel = function() return 0 end } end
    function character:getBodyDamage() return { getBodyPart = function() return { getPain = function() return 0 end } end } end
    function character:getTimedActionTimeModifier() return 1 end
    function character:isTimedActionInstant() return false end
    function character:isLocalPlayer() return true end
    function character:getPlayerNum() return 0 end
    function character:getOnlineID() return 0 end
    function character:getPerkLevel() return 5 end
    function character:getEmitter() return { stopOrTriggerSound = function() end } end
    function character:playSound() return 0 end
    for _, name in pairs({ "isAsleep", "isDraggingCorpse", "isFarming", "isTurning", "shouldBeTurning" }) do
        character[name] = function() return false end
    end
    ---As in the game, turning to an object that is gone is an error.
    function character:faceThisObject(object) if not object then error("faceThisObject: expected 1 argument, got 0") end end
    for _, name in pairs({ "setTimedActionToRetrigger", "getTimedActionToRetrigger", "setIsFarming", "faceLocation", "setMetabolicTarget",
            "reportEvent", "SetVariable", "addBackMuscleStrain", "addArmMuscleStrain", "addCombatMuscleStrain" }) do
        character[name] = function() end
    end
    return character
end
MoodleType, BodyPartType, Metabolics, CharacterActionAnims, Perks = {}, { ToIndex = function() return 1 end, FromIndex = function() end }, {}, {}, {}
ISLogSystem = { logAction = function() end }
HaloTextHelper = { addBadText = function(character, text) character.says[#character.says + 1] = text end }

-- ---------------------------------------------------------------- the server that a player has joined
---How many frames the server's answer comes after its results, such as a new furrow. With 0, both come in the same frame.
answerDelay = 3
---A check puts a function here that brings the results into the player's game.
function receiveResults() end
---A check puts a function here if things can be gone. The server looks for a thing by its number, and without it, the job has none.
---@param value any what an action has in one of its fields
function isKnownToServer(value) return value ~= nil end
---@type { job: table, action: table, framesLeft: integer, answer: string? }[]
local serverJobs = {}

---The server makes its own object for a job, so the one in the player's game stays as it is. The game sends no functions.
function sendToServer(luaAction)
    local job = {}
    for key, value in pairs(luaAction) do
        if type(value) ~= "function" and isKnownToServer(value) then job[key] = value end
    end
    serverJobs[#serverJobs + 1] = { job = setmetatable(job, getmetatable(luaAction)), action = luaAction.action, framesLeft = math.max(luaAction.maxTime, 1) }
end

---Runs a function as the server does it.
function onServer(work)
    SIDE = "server"
    local result = work()
    SIDE = "client"
    return result
end

local function runServer()
    for i = 1, #serverJobs do
        local job = serverJobs[i]
        job.framesLeft = job.framesLeft - 1
        if job.framesLeft == 0 and not job.action.isStopped then
            -- The server's word after an error is the same as after false.
            local isDone = onServer(function()
                local hasRun, result = pcall(job.job.complete, job.job)
                return hasRun and result
            end)
            job.answer = isDone and "done" or "rejected"
            receiveResults()
        end
        if job.answer and job.framesLeft <= -answerDelay then job.action.answer = job.answer end
    end
end

---Lets a character work until the queue is empty.
---@return integer frames
function workUntilDone(character)
    local frames = 0
    while character.actions[1] and frames < 10000 do
        frames, now = frames + 1, now + 16
        if isClient() then runServer() end
        character.actions[1]:run()
        fire("OnTick")
    end
    return frames
end
