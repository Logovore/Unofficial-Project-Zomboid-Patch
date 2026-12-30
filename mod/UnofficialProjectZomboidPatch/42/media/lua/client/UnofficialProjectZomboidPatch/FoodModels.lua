-- Unofficial Project Zomboid Patch: baked, burnt and rotten food looks like that on the ground and in a character's hands.
--
-- For food that is cooked, burnt or rotten, the game takes the model with this word at the end of its name, such as "MusselsBurnt". Without
-- such a model, the food looks fresh, and rotten food is only darker (ItemModelRenderer, WorldItemAtlas). Some of these models are missing,
-- and the one for burnt mussels has the texture of fresh ones. This file adds them in memory, with textures that the game has already.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

---@class UnofficialProjectZomboidPatch.FoodModel
---@field name string the model that the game looks for
---@field sameShapeAs string
---@field texture string

---@type UnofficialProjectZomboidPatch.FoodModel[]
local foodModels = {
    { name = "MusselsBurnt", sameShapeAs = "MusselsCooked", texture = "WorldItems/MusselsBurnt" },
    -- The raw ones are closed, and nobody would see that they are rotten.
    { name = "MusselsRotten", sameShapeAs = "MusselsCooked", texture = "WorldItems/Mussels_rotten" },
    { name = "DoughCooked", sameShapeAs = "Dough", texture = "WorldItems/Bread_HomeMade_Baked" },
    -- The game has no texture for burnt dough. This one is dark brown all over, like the crust in the game's icon.
    { name = "DoughBurnt", sameShapeAs = "Dough", texture = "WorldItems/SmallAnimalMeatBurnt" },
    { name = "BreadDoughBurnt", sameShapeAs = "BreadDough", texture = "WorldItems/SmallAnimalMeatBurnt" },
    { name = "PancakesBurnt", sameShapeAs = "Pancakes", texture = "WorldItems/Pancakes_Burnt" },
    { name = "SugarBeet_GroundRotten", sameShapeAs = "SugarBeet_Ground", texture = "WorldItems/SugarBeet_Rotten" },
    {
        name = "CookingPotForged_PastaGroundRotten",
        sameShapeAs = "CookingPotForged_PastaGround",
        texture = "WorldItems/CookingPot_Forged_PastaRotten",
    },
    {
        name = "CookingPotForged_RiceGroundRotten",
        sameShapeAs = "CookingPotForged_RiceGround",
        texture = "WorldItems/CookingPot_Forged_RiceRotten",
    },
    {
        name = "CookingPotForged_SoupGroundRotten",
        sameShapeAs = "CookingPotForged_SoupGround",
        texture = "WorldItems/CookingPot_Forged_SoupRotten",
    },
    {
        name = "CookingPotForged_StewGroundRotten",
        sameShapeAs = "CookingPotForged_StewGround",
        texture = "WorldItems/CookingPot_Forged_StewRotten",
    },
}

---@param name string
---@return ModelScript?
local function getModel(name) return getScriptManager():getModelScript("Base." .. name) end

---@param model ModelScript
---@param newName string
---@return ModelScript copy
local function addCopy(model, newName)
    local copy = ModelScript.new()
    copy:setModule(model:getModule())
    copy:InitLoadPP(newName)
    -- What the script files of the game and of mods say about the model. In this list, each text comes after the ID of its mod.
    local texts = model:getLoadedScriptBodies()
    for i = 1, texts:size() - 1, 2 do copy:Load(newName, texts:get(i)) end
    getScriptManager():addModelScript(copy)
    return copy
end

local function addFoodModels()
    if not Switches.isOn("FoodModels") then return end

    for i = 1, #foodModels do
        local foodModel = foodModels[i]
        local name, original = foodModel.name, getModel(foodModel.sameShapeAs)
        if original then
            local model = getModel(name) or addCopy(original, name)
            -- When the model has a texture of its own, an update of the game or another mod has repaired it.
            if model:getTextureName() == original:getTextureName() then
                model:Load(name, string.format("model %s { texture = %s, }", name, foodModel.texture))
            end
        end
    end
end

Events.OnInitGlobalModData.Add(addFoodModels)
