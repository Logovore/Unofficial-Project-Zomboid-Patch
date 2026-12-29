-- Test tool only, never part of the mod.
-- This fix has no switch, so it also works in the run "with the fix off".

IS_FIXED = HAS_MOD
require("Definitions/ClothingSelectionDefinitions")

local function count(definitions)
    local occupations, choices = 0, 0
    for _, definition in pairs(definitions) do
        occupations = occupations + 1
        for _, clothing in pairs(definition) do for _ in pairs(clothing) do choices = choices + 1 end end
    end
    return occupations, choices
end
local occupations, choices = count(ClothingSelectionDefinitions)
loadFix()

local wrong, right = {}, 0
for occupation, definition in pairs(ClothingSelectionDefinitions) do
    for _, clothing in pairs(definition) do
        for location, choice in pairs(clothing) do
            for i = 1, #choice.items do
                local isMask = choice.items[i]:lower():find("mask", 1, true)
                if isMask and location == "Hat" then wrong[#wrong + 1] = occupation end
                if isMask and location == "Mask" then right = right + 1 end
            end
        end
    end
end
table.sort(wrong)
checkBug("doctors and engineers find their mask under the hats", table.concat(wrong, " ") == "doctor engineer", table.concat(wrong, " "))
check("the other masks are in their place", right >= 1, right)
local occupationsNow, choicesNow = count(ClothingSelectionDefinitions)
check("no occupation and no choice is lost", occupationsNow == occupations and choicesNow == choices, occupationsNow .. " " .. choicesNow)
