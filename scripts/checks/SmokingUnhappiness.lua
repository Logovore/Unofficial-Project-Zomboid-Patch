-- Test tool only, never part of the mod.
-- A character smokes, with the game's own items. The game calls the same function when a player smokes.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

local levels = { [CharacterStat.UNHAPPINESS] = 50, [CharacterStat.STRESS] = 0.5, [CharacterStat.NICOTINE_WITHDRAWAL] = 0.4 }

---@param itemName string
---@param isSmoker boolean
---@param share number? how much of it, from 0 to 1
---@return number unhappiness
---@return Stats stats
local function smoke(itemName, isSmoker, share)
    local character = newGameCharacter()
    if isSmoker then character:getCharacterTraits():add(CharacterTrait.SMOKER) end
    local stats = character:getStats()
    for stat, level in pairs(levels) do stats:set(stat, level) end
    local item = give(character, itemName)
    -- A cough needs a world that hears it.
    item:setInverseCoughProbability(0)
    item:setInverseCoughProbabilitySmoker(0)
    -- The game gives no share for a pack and for chewing tobacco.
    if share then RecipeCodeOnEat.consumeNicotine(item, character, share) else RecipeCodeOnEat.consumeNicotine(item, character) end
    return stats:get(CharacterStat.UNHAPPINESS), stats
end

---@param value number
---@param expected number
---@return boolean
local function isNear(value, expected) return math.abs(value - expected) < 0.01 end

local unhappiness = smoke("Base.CigaretteSingle", true, 1)
checkBug("a cigarette takes away less than a tenth of 1% unhappiness", unhappiness > 49.9 and unhappiness < 50, unhappiness)
if IS_FIXED then
    check("a cigarette takes away 5%", isNear(unhappiness, 45), unhappiness)
    check("half a cigarette takes away 2.5%", isNear(smoke("Base.CigaretteSingle", true, 0.5), 47.5))
    check("a pipe takes away 15%", isNear(smoke("Base.SmokingPipe_Tobacco", true, 1), 35))
    check("chewing tobacco takes away 10%", isNear(smoke("Base.TobaccoChewing", true), 40))
end
for _, isSmoker in ipairs({ true, false }) do
    local _, stats = smoke("Base.CigaretteSingle", isSmoker, 1)
    local who = isSmoker and "a smoker's " or "somebody else's "
    SAME(who .. "stress", stats:get(CharacterStat.STRESS))
    SAME(who .. "need for nicotine", stats:get(CharacterStat.NICOTINE_WITHDRAWAL))
end
check("it does nothing for the mood of somebody who doesn't smoke", smoke("Base.CigaretteSingle", false, 1) == 50)

levels[CharacterStat.UNHAPPINESS] = 2
unhappiness = smoke("Base.CigaretteSingle", true, 1)
check("nobody gets happier than happy", unhappiness >= 0 and unhappiness < 2, unhappiness)
