-- Test tool only, never part of the mod.
-- Which model the game takes for baked, burnt and rotten food, with its own items and models.

load(TOOLS .. "/game_items.lua")
loadFix()

---@param name string
---@return ModelScript?
local function getModel(name) return getScriptManager():getModelScript(name) end

---Food in each state that has a texture of its own, by the name of the item.
---@type table<string, string[]>
local foods = {
    Mussels = { "Burnt", "Rotten" },
    Dough = { "Cooked", "Burnt" },
    BreadDough = { "Burnt" },
    Pancakes = { "Burnt" },
    PancakesCraft = { "Burnt" },
    SugarBeet = { "Rotten" },
    PastaPotForged = { "Rotten" },
    WaterPotForgedPasta = { "Rotten" },
    RicePotForged = { "Rotten" },
    WaterPotForgedRice = { "Rotten" },
    PotForgedSoupRecipe = { "Rotten" },
    PotForgedStew = { "Rotten" },
}

---@param model ModelScript
---@return string
local function describe(model)
    local parts = { model:getMeshName(), model:getTextureName(), model:getShaderName(), tostring(model:isStatic()) }
    for i = 0, model:getAttachmentCount() - 1 do
        local place = model:getAttachment(i)
        parts[#parts + 1] = string.format("%s %s %s %s", place:getId(), tostring(place:getOffset()), tostring(place:getRotate()), place:getScale())
    end
    return table.concat(parts, ", ")
end

---@param model ModelScript
---@return string
local function describeShape(model) return (describe(model):gsub(", [^,]+", "", 1)) end

---@return table<string, string> descriptions by the model's name
local function describeAll()
    local models, descriptions = getScriptManager():getAllModelScripts(), {}
    for i = 0, models:size() - 1 do
        local model = models:get(i)
        -- Two of the game's models have no name.
        if model:getName() then descriptions[model:getFullType()] = describe(model) end
    end
    return descriptions
end

local before = describeAll()
startGameWorld()

local character = newGameCharacter()
for itemName, states in pairs(foods) do
    local item = give(character, "Base." .. itemName) --[[@as Food]]
    local freshName, freshInHand = item:getWorldStaticItem(), item:getStaticModel()
    local fresh = getModel(freshName) --[[@as ModelScript]]
    for i = 1, #states do
        local state = states[i]
        item:setCooked(state == "Cooked")
        item:setBurnt(state == "Burnt")
        item:setAge(state == "Rotten" and item:getOffAgeMax() + 1 or 0)
        local name, model = itemName .. ", " .. state, getModel(freshName .. state)
        checkBug(name .. " looks fresh", not model or model:getTextureName() == fresh:getTextureName(), model and model:getTextureName())
        -- A character doesn't show mussels while eating them.
        if freshInHand then checkBug(name .. " looks fresh in a character's hands", item:getStaticModel() == freshInHand, item:getStaticModel()) end
        if model then
            check(name .. " has a texture that the game has", fileExists("media/textures/" .. model:getTextureName() .. ".png"), model:getTextureName())
            local isOpenMussel = itemName == "Mussels"
            check(name .. " has the shape of the fresh one", isOpenMussel or describeShape(model) == describeShape(fresh), describeShape(model))
        end
    end
end

-- Nothing else may change.
local changed = {}
for name, description in pairs(describeAll()) do
    if before[name] ~= description then changed[#changed + 1] = name end
end
table.sort(changed)
if IS_FIXED then
    check("only these models are new or different", #changed == 11, table.concat(changed, ", "))
else
    check("all models are the game's", #changed == 0, table.concat(changed, ", "))
end

-- A game in which these foods have their own textures already
local burntMussels = getModel("Base.MusselsBurnt") --[[@as ModelScript]]
burntMussels:Load("MusselsBurnt", "model MusselsBurnt { texture = WorldItems/ByAnUpdateOfTheGame, }")
fire("OnInitGlobalModData")
check("a texture from an update of the game stays", burntMussels:getTextureName() == "WorldItems/ByAnUpdateOfTheGame", burntMussels:getTextureName())
