-- Unofficial Project Zomboid Patch: a packet for pumpkin seeds or sunflower seeds takes as many seeds as it gives back.
--
-- The recipe that fills a packet takes 25 of these seeds, and 5 of every other kind. But whoever opens a packet gets 5 seeds of any kind,
-- also from the packets that lie around in the world.

local RecipeInputs = require("UnofficialProjectZomboidPatch/RecipeInputs")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local function takeFiveSeeds()
    local recipe = getScriptManager():getCraftRecipe("PutSeedsInPacket")
    if not recipe or not Switches.isOn("SeedPackets") then return end

    -- "25:" in front of an item is an amount of its own. Without it, the amount at the start of the line counts.
    local seeds = RecipeInputs.find(recipe, "25:Base.PumpkinSeed")
    if seeds then RecipeInputs.replace(recipe, seeds, (seeds:getOriginalLine():gsub("25:", ""))) end
end

Events.OnInitGlobalModData.Add(takeFiveSeeds)
