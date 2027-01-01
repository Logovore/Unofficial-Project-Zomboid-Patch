-- Unofficial Project Zomboid Patch: characters do a job that you choose while they carry something in both hands, such as a generator.
--
-- For each tool of the job, the game queues an action that puts the generator down. The first one empties the hands. So the second one isn't
-- possible, and the game drops the rest of the queue, with the job in it.

require("TimedActions/ISTimedActionQueue")
require("TimedActions/ISUnequipAction")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

---Takes every action out of the queue that would put the same thing down once more.
---@param completedAction ISUnequipAction the first one in the queue
local function removeRepetitions(completedAction)
    local queue, i = ISTimedActionQueue.getTimedActionQueue(completedAction.character).queue, 2
    while queue[i] do
        local action = queue[i]
        ---@cast action ISUnequipAction
        if action.item ~= completedAction.item then
            i = i + 1
        elseif action.Type == completedAction.Type then
            action:forceCancel()
            table.remove(queue, i)
        else
            -- This one does something else with the thing, such as taking it into the hands again.
            return
        end
    end
end

local originalPerform = ISUnequipAction.perform

---The next action in the queue already begins in here.
function ISUnequipAction:perform()
    if Switches.isOn("JobsWhileCarrying") then removeRepetitions(self) end
    originalPerform(self)
end
