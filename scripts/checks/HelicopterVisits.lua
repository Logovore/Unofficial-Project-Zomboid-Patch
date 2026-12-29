-- Test tool only, never part of the mod.
-- The helicopter's day. The clock follows GameTime.update() in the game's Java code.

local day, hour = 1, 0
local helicopterDay, startHour, endHour = 7, 12, 16
local visits, isActive, ticksLeft = 0, false, 0
-- With days of one real hour, a visit of three real minutes takes 72 minutes in the game.
local VISIT = 72

local gameTime = {
    getNightsSurvived = function() return day end,
    getHelicopterDay = function() return helicopterDay end,
    getHelicopterStartHour = function() return startHour end,
    getHelicopterEndHour = function() return endHour end,
    setHelicopterEndHour = function(_, value) endHour = value end,
}
function getGameTime() return gameTime end
function isHelicopterActive() return isActive end

local function startVisit() visits, isActive, ticksLeft = visits + 1, true, VISIT end

---@param days integer
local function passDays(days)
    for _ = 1, days * 24 * 60 do
        hour = hour + 1 / 60
        if hour >= 24 then day, hour = day + 1, hour - 24 end
        if day == helicopterDay and hour > startHour and hour < endHour and not isActive then startVisit() end
        -- With the setting "Sometimes", the game picks the next day like this.
        if day > helicopterDay then helicopterDay, startHour, endHour = day + 10, 9, 13 end
        if isActive then
            ticksLeft = ticksLeft - 1
            isActive = ticksLeft > 0
        end
        fire("EveryOneMinute")
    end
end

loadFix()
startVisit()
passDays(1)
check("the hours stay as they are when an admin sends a helicopter on another day", startHour == 12 and endHour == 16)
visits = 0
passDays(7)
checkBug("the helicopter comes again and again on its day", visits == 4, visits)
if IS_FIXED then check("it comes once", visits == 1, visits) end
check("the game has picked the next day", helicopterDay > 7 and endHour == 13, helicopterDay)
visits = 0
passDays(12)
checkBug("the same happens the next time", visits > 1, visits)
if IS_FIXED then
    check("it comes once again", visits == 1, visits)
    local before = countHandlers("EveryOneMinute")
    SIDE = "client"
    load(FIX_FILE)
    check("the game of a player on a server leaves this to the server", countHandlers("EveryOneMinute") == before)
end
check("no errors", #errors == 0, errors[1])
