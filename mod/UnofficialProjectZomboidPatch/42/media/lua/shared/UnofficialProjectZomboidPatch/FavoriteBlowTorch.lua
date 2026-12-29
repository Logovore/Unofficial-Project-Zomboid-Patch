-- Unofficial Project Zomboid Patch: a propane torch that is marked as a favorite can be refilled, and it stays a favorite.
--
-- A recipe doesn't take favorites for what it uses up, unless the line has the flag "AllowFavorite". The recipe that refills a propane torch
-- swaps the old torch for a full one, so for the game, it uses the old one up.

local RecipeInputs = require("UnofficialProjectZomboidPatch/RecipeInputs")
local Switches = require("UnofficialProjectZomboidPatch/Switches")

local function allowFavorites()
    local recipe = getScriptManager():getCraftRecipe("RefillBlowTorch")
    if not recipe or not Switches.isOn("FavoriteBlowTorch") then return end

    local torch = RecipeInputs.find(recipe, "Base.BlowTorch")
    if not torch or torch:allowFavorites() then return end

    local line = torch:getOriginalLine():gsub("flags%[", "flags[AllowFavorite;InheritFavorite;")
    RecipeInputs.replace(recipe, torch, line)
end

Events.OnInitGlobalModData.Add(allowFavorites)
