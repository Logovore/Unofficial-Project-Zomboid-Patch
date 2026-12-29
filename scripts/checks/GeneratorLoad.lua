-- Test tool only, never part of the mod.
-- Generators that run while the power goes out.

local hasGrid = true
function getSandboxOptions() return { doesPowerGridExist = function() return hasGrid end } end

---As IsoGenerator.setSurroundingElectricity(): a generator counts only what the grid doesn't supply.
---@param isOn boolean
local function newGenerator(isOn)
    local generator = { javaType = "IsoGenerator", isOn = isOn, load = 0, counted = 0 }
    function generator:isActivated() return self.isOn end
    function generator:setSurroundingElectricity()
        self.counted = self.counted + 1
        self.load = hasGrid and 0.002 or 0.1
    end
    if isOn then generator:setSurroundingElectricity() end
    return generator
end

local running, off = newGenerator(true), newGenerator(false)
local objects = { running, { javaType = "IsoStove" }, off }
function getCell() return { getProcessIsoObjects = function() return javaList(objects) end } end
local function passTenMinutes(times) for _ = 1, times do fire("EveryTenMinutes") end end

loadFix()
fire("OnInitGlobalModData", false)
passTenMinutes(5)
check("with power, the generator supplies next to nothing", running.load == 0.002 and running.counted == 1, running.counted)

hasGrid = false
passTenMinutes(5)
checkBug("after the power has gone out, a running generator still has nearly no load", running.load == 0.002, running.load)
if IS_FIXED then check("it counts once more, and not every ten minutes", running.counted == 2, running.counted) end
check("a generator that is off stays as it is", off.counted == 0, off.counted)

-- Another world, in which the power is out from the start
running.counted, hasGrid = 0, true
fire("OnInitGlobalModData", false)
passTenMinutes(1)
hasGrid = false
fire("OnInitGlobalModData", false)
passTenMinutes(3)
check("in a world without power, nothing has changed", running.counted == 0, running.counted)
check("no errors", #errors == 0, errors[1])
