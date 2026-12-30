-- Test tool only, never part of the mod.
-- Ground in frost, rain and sunshine. How wet it gets follows IsoPuddles.update() in the game's Java code.

local FRAMES_IN_SECOND = 60
---How much of the game's time a frame takes. GameTime.getThirtyFPSMultiplier() counts 30 steps in a second.
local STEP = 30 / FRAMES_IN_SECOND
---Until dry ground is soaked at -10 °C
local SECONDS_TO_SOAK = 167

---In °C, and rain and wetness from 0 to 1
local temperature, rain, wetness = 20, 0, 0

function getClimateManager()
    return { getTemperature = function() return temperature end, getRainIntensity = function() return rain end }
end

local wetGround = {}
function wetGround:getFinalValue() return wetness end
function wetGround:setFinalValue(value) wetness = math.max(0, math.min(1, value)) end
IsoPuddles = { FLOAT_WETGROUND = 1 }
function getPuddlesManager()
    return { getPuddlesFloat = function(_, number) return number == IsoPuddles.FLOAT_WETGROUND and wetGround or nil end }
end

---@param seconds number
---@param newTemperature number
---@param newRain number?
---@return number wetness
local function pass(seconds, newTemperature, newRain)
    temperature, rain = newTemperature, newRain or 0
    for _ = 1, seconds * FRAMES_IN_SECOND do
        if rain > 0 then
            wetGround:setFinalValue(wetness + rain * rain * 0.05 * STEP)
        else
            wetGround:setFinalValue(wetness - 0.00002 * STEP * temperature)
        end
        fire("OnTick", 0)
    end
    return wetness
end

loadFix()
SAME("wetness of dry ground in summer", pass(60, 25))
checkBug("frost soaks dry ground without any rain", pass(SECONDS_TO_SOAK, -10) > 0.99, wetness)
-- With the smallest trace of water, the game draws puddles in each frame.
if IS_FIXED then check("dry ground stays completely dry", wetness == 0, wetness) end

wetness = 0
local afterRain = pass(10, 5, 0.2)
SAME("wetness after rain", afterRain)
checkBug("wet ground gets wetter when it freezes after the rain", pass(60, -5) > afterRain + 0.1, wetness)
if IS_FIXED then check("it stays as wet as it was", wetness == afterRain, afterRain .. ", then " .. wetness) end
wetness = 0.5
SAME("wetness after a sunny while", pass(60, 20))
SAME("wetness after rain in frost", pass(5, -3, 0.2))

if IS_FIXED then
    wetness = 0
    SandboxVars.UnofficialProjectZomboidPatch[FIX] = false
    local soaked = pass(60, -10)
    check("while somebody has switched the fix off, the ground gets wetter", soaked > 0.3, soaked)
    SandboxVars.UnofficialProjectZomboidPatch[FIX] = true
    check("from the moment when the fix is on again, the ground stays as it is", pass(60, -10) == soaked, soaked .. ", then " .. wetness)

    local before = countHandlers("OnTick")
    SIDE = "client"
    load(FIX_FILE)
    check("the game of a player on a server leaves this to the server", countHandlers("OnTick") == before)
end
check("no errors", #errors == 0, errors[1])
