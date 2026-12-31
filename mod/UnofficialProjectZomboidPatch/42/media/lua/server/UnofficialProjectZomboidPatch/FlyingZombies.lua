-- Unofficial Project Zomboid Patch: after a save is loaded, a zombie that plays dead lies still, and attacks when a player comes close.
--
-- The game saves that such a zombie plays dead, but not that it lies on the floor. So the zombie comes back standing, and the game lets it fall
-- over as a ragdoll. In the second frame that shows the zombie, the game takes the way of each bone from zero to its place for the movement of
-- one frame, and that throws the zombie into the air. The action state for this, falldown-fakedead-ragdoll, has no way to an attack, and only a
-- ragdoll that has come to rest leads out of it.
--
-- This file ends the fall before there is a ragdoll. Then the game itself chooses fakedead, its state for zombies that lie there and wait.
-- zombie:setOnFloor(true) doesn't lead there. With it, the game makes a corpse of the zombie.
--
-- On a server, there are no ragdolls.

if isClient() or isServer() then return end

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local STANDING, FALLING = "idle", "falldown-fakedead"

---The zombies that have come since the last tick, and those that play dead and still stand
---@type IsoZombie[]
local zombiesToCheck = {}

---The game says only after this whether the zombie plays dead.
---@param zombie IsoZombie
local function onZombieCreate(zombie)
    if Switches.isOn("FlyingZombies") then zombiesToCheck[#zombiesToCheck + 1] = zombie end
end

local function layDownZombiesPlayingDead()
    if #zombiesToCheck == 0 then return end

    ---@type IsoZombie[]
    local stillStanding = {}
    for i = 1, #zombiesToCheck do
        local zombie = zombiesToCheck[i]
        -- A zombie without a square has left the world again.
        if zombie:isFakeDead() and zombie:getCurrentSquare() then
            local state = zombie:getActionStateName()
            -- The game chooses the next state in the zombie's next frame, and it looks for this event before it asks for a ragdoll.
            if state == FALLING then zombie:reportEvent("ActiveAnimFinishing") end
            if state == FALLING or state == STANDING then stillStanding[#stillStanding + 1] = zombie end
        end
    end
    zombiesToCheck = stillStanding
end

Events.OnZombieCreate.Add(onZombieCreate)
Events.OnTick.Add(layDownZombiesPlayingDead)
