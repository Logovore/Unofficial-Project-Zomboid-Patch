-- Test tool only, never part of the mod.
-- A character fills packets with seeds and opens them, with the game's own recipes and items.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---@param seed string
---@param emptyPacket string
---@param fullPacket string
---@param count integer how many seeds the character has
---@return integer packets
---@return integer seedsLeft
local function fillPackets(seed, emptyPacket, fullPacket, count)
    local character = newGameCharacter()
    give(character, seed, count)
    give(character, emptyPacket, 10)
    while craft(character, "PutSeedsInPacket") do end
    return countItems(character, fullPacket), countItems(character, seed)
end

local kinds = {
    { "pumpkin", "Base.PumpkinSeed", "Base.PumpkinBagSeed_Empty", "Base.PumpkinBagSeed" },
    { "sunflower", "Base.SunflowerSeeds", "Base.SunflowerBagSeed_Empty", "Base.SunflowerBagSeed" },
}
for i = 1, #kinds do
    local name, seed, emptyPacket, fullPacket = kinds[i][1], kinds[i][2], kinds[i][3], kinds[i][4]
    local packets, seedsLeft = fillPackets(seed, emptyPacket, fullPacket, 27)
    checkBug("27 " .. name .. " seeds fill only one packet", packets == 1, packets)
    if IS_FIXED then check("they fill five packets, and two seeds are left", packets == 5 and seedsLeft == 2, packets .. " " .. seedsLeft) end

    local character = newGameCharacter()
    give(character, fullPacket)
    craft(character, "OpenPacketOfSeeds")
    check("a packet of " .. name .. " seeds gives five seeds", countItems(character, seed) == 5, countItems(character, seed))
end
local packets, seedsLeft = fillPackets("Base.CarrotSeed", "Base.CarrotBagSeed2_Empty", "Base.CarrotBagSeed2", 7)
check("other seeds stay as they are: five carrot seeds fill a packet", packets == 1 and seedsLeft == 2, packets .. " " .. seedsLeft)
packets = fillPackets("Base.PumpkinSeed", "Base.CarrotBagSeed2_Empty", "Base.CarrotBagSeed2", 27)
check("pumpkin seeds don't go into a packet for carrots", packets == 0, packets)
sameRecipe("PutSeedsInPacket", "Base.PumpkinSeed")
