-- Test tool only, never part of the mod.
-- The game holds these numbers in 32 bits. toInteger() does the same here: what is too large turns negative.

local options = { ElecShutModifier = 2147483647, ElecShut = 9 }
function getSandboxOptions()
    return {
        getElecShutModifier = function() return options.ElecShutModifier end,
        set = function(_, name, value) options[name] = value end,
    }
end
SandboxVars.ElecShutModifier = 2147483647

local function toInteger(number) return (number + 2147483648) % 4294967296 - 2147483648 end
---How long the power stays on, as Food.updateAge() and IsoLightSwitch.update() calculate it.
local function getHours() return toInteger(options.ElecShutModifier * 24) end
local function getMinutes() return toInteger(options.ElecShutModifier * 1440) end

loadFix()
fire("OnInitGlobalModData", false)
checkBug("with the shutoff disabled, fridges don't cool from the start", getHours() < 0, getHours())
checkBug("with the shutoff disabled, a lamp counts its minutes wrong", getMinutes() < 0, getMinutes())
check("the settings of the Lua files and of the Java code agree", SandboxVars.ElecShutModifier == options.ElecShutModifier,
    SandboxVars.ElecShutModifier .. " " .. options.ElecShutModifier)

options.ElecShutModifier, SandboxVars.ElecShutModifier = 2147483647, 2147483647
fire("EveryHours")
checkBug("the same after an admin disables the shutoff on a running server", getHours() < 0, getHours())

local isKept = true
for _, days in pairs({ -1, 0, 14, 60, 180, 365, 1000000 }) do
    options.ElecShutModifier, SandboxVars.ElecShutModifier = days, days
    fire("EveryHours")
    isKept = isKept and options.ElecShutModifier == days and SandboxVars.ElecShutModifier == days
end
check("any other day for the shutoff stays as it is", isKept)
check("no errors", #errors == 0, errors[1])
