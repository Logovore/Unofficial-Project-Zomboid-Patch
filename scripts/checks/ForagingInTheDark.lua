-- Test tool only, never part of the mod.
-- The game's own function and its own list of occupations.

CharacterProfession = setmetatable({}, { __index = function(professions, id)
    local profession = { getName = function() return id:lower() end }
    professions[id] = profession
    return profession
end })
CharacterTrait = setmetatable({ get = function(id) return id end }, { __index = function(_, id) return { getName = function() return id:lower() end } end })
ResourceLocation = { of = function(id) return id end }

require("Foraging/forageSystem")
require("Foraging/forageSkills")
forageSystem.populateSkillDefs()
loadFix()

local traits
local function getDarkness(profession)
    return forageSystem.getDarknessEffectReduction({
        getDescriptor = function() return { getCharacterProfession = function() return CharacterProfession[profession] end } end,
        hasTrait = function(_, trait) return traits[trait] or false end,
    })
end

traits = {}
local withBonus, withoutBonus = {}, {}
for _, definition in pairs(forageSystem.forageSkillDefinitions) do
    if definition.type == "occupation" then
        local list = (definition.darknessEffect or 0) > 0 and withBonus or withoutBonus
        list[#list + 1] = definition
    end
end
local missing, wrong = 0, 0
for i = 1, #withBonus do
    local darkness = getDarkness(withBonus[i].name:upper())
    if darkness == 1 then missing = missing + 1 end
    if darkness ~= 1 and math.abs(darkness - (1 - withBonus[i].darknessEffect / 100)) > 0.0001 then wrong = wrong + 1 end
end
checkBug("the occupations that see well in the dark don't get their bonus", missing == #withBonus and #withBonus == 10, missing .. " of " .. #withBonus)
check("a bonus that somebody gets has the right size", wrong == 0, wrong)
local others = 0
for i = 1, #withoutBonus do if getDarkness(withoutBonus[i].name:upper()) ~= 1 then others = others + 1 end end
check("the other occupations get none", others == 0 and #withoutBonus > 5, others .. " of " .. #withoutBonus)
check("an occupation that the game's list doesn't have gets none, and causes no error", getDarkness("OCCUPATION_OF_A_MOD") == 1)
local names = 0
for key in pairs(forageSystem.skillDefs.occupation) do if type(key) ~= "string" then names = names + 1 end end
check("the game's list stays as it is", names == 0, names)
