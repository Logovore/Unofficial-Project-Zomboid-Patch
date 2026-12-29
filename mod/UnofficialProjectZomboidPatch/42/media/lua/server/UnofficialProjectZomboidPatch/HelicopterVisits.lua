-- Unofficial Project Zomboid Patch: the helicopter comes once on its day.
--
-- The game picks a few hours of a day for the helicopter. When it arrives, GameTime.update() should end this time, but the line that does it
-- changes nothing. So the helicopter comes again and again until the hours are over.

if isClient() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---A visit takes about three real minutes, so it can't fall between two calls.
local function endVisitingHours()
    local gameTime = getGameTime()
    -- An admin can send a helicopter on any day.
    if not isHelicopterActive() or gameTime:getNightsSurvived() ~= gameTime:getHelicopterDay() then return end

    -- For its next visit, the game picks a new day and new hours.
    if Switches.isOn("HelicopterVisits") then gameTime:setHelicopterEndHour(gameTime:getHelicopterStartHour()) end
end

Events.EveryOneMinute.Add(endVisitingHours)
