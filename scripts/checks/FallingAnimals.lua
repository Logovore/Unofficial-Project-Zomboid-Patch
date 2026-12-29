-- Test tool only, never part of the mod.
-- Stand-ins for a cow and a player. The game's error itself is in Java: fallenOnKnees() tears a hole into clothes, and an animal has none.

Perks = { Nimble = "Nimble" }
---The largest number that Java's Rand.NextBool() can take.
local LARGEST_NUMBER = 2147483647

local function newCharacter(javaType)
    local character = { javaType = javaType, levels = {} }
    function character:setPerkLevelDebug(perk, level) self.levels[perk] = level end
    fire("OnCreateLivingCharacter", character)
    return character
end
---Follows IsoGameCharacter.fallenOnKnees(): one in so many hard falls tears a hole.
local function fallsPerHole(character) return 4 + (character.levels[Perks.Nimble] or 0) end

loadFix()

local cow, player = newCharacter("IsoAnimal"), newCharacter("IsoPlayer")
checkBug("a hard fall of an animal soon stops the game", fallsPerHole(cow) < 1000000, fallsPerHole(cow))
if IS_FIXED then check("the game can count that far", fallsPerHole(cow) <= LARGEST_NUMBER, fallsPerHole(cow)) end
check("players fall as before", fallsPerHole(player) == 4, fallsPerHole(player))
check("no errors", #errors == 0, errors[1])

if IS_FIXED then
    SIDE = "client"
    local count = countAllHandlers()
    load(FIX_FILE)
    check("a joined player's game leaves the animals to the server", countAllHandlers() == count)
end
