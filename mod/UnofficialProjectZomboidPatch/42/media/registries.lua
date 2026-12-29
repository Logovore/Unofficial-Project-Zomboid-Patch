-- Unofficial Project Zomboid Patch: a translation or an add-on in the main menu doesn't get you kicked from servers any more.
--
-- When you join a server, the game loads the translation mods of your main menu first, and then the server's mods. It takes a mod for a
-- translation if it has nothing but texts, or no files at all, like some add-ons. Each of them comes after the mods that it requires. So
-- one of the server's mods gets ahead of its place, or there is a mod that the server doesn't have. The checksums depend on the order of
-- the mods, so they no longer match, and the server kicks you because of a "missing" file. If the order is right, this file does nothing.
--
-- registries.lua is the only file of a mod that the game runs before it makes the checksums. The sandbox settings arrive after them, so
-- this fix has no switch.

if not isClient() then return end

---The game's own list. It loads the scripts, the animations and the Lua files in this order later.
local loadedMods = getActivatedMods()

---Lists a mod in the same way as ZomboidFileSystem.loadModAndRequired(): after the mods that it requires, and only once.
---@param modId string can be an old id of a mod that has a new one now
---@param modIds string[] gets the mods that the game has loaded
---@param isListed table<string, boolean?> gets all of them
local function listWithRequiredMods(modId, modIds, isListed)
    local mod = getModInfoByID(modId)
    if not mod or not mod:isAvailable() or isListed[mod:getId()] then return end

    isListed[mod:getId()] = true
    local requiredMods = mod:getRequire()
    if requiredMods then
        for i = 0, requiredMods:size() - 1 do listWithRequiredMods(requiredMods:get(i), modIds, isListed) end
    end
    if loadedMods:contains(mod:getId()) then modIds[#modIds + 1] = mod:getId() end
end

---@return string[] serverMods in the server's order
---@return table<string, boolean?> isServerMod
local function getServerMods()
    local serverMods, isServerMod = {}, {}
    local setting = getServerOptions():getOption("Mods"):gsub("\\", ""):split(";")
    for i = 1, #setting do listWithRequiredMods(setting[i]:trim(), serverMods, isServerMod) end
    return serverMods, isServerMod
end

---Finds the translation mods that the server doesn't have. The other mods that it doesn't have are there because one of these requires them.
---@param isServerMod table<string, boolean?>
---@return string[] translationMods
---@return table<string, boolean?> isTranslationMod
local function getTranslationMods(isServerMod)
    local translationMods, isTranslationMod, isListed = {}, {}, {}
    -- Backwards, because a mod comes after the mods that it requires.
    for i = loadedMods:size() - 1, 0, -1 do
        local modId = loadedMods:get(i)
        if not isServerMod[modId] and not isListed[modId] then
            translationMods[#translationMods + 1], isTranslationMod[modId] = modId, true
            listWithRequiredMods(modId, {}, isListed)
        end
    end
    return translationMods, isTranslationMod
end

---@param isTranslationMod table<string, boolean?>
---@return string[] otherMods
local function getOtherMods(isTranslationMod)
    local otherMods = {}
    for i = 0, loadedMods:size() - 1 do
        if not isTranslationMod[loadedMods:get(i)] then otherMods[#otherMods + 1] = loadedMods:get(i) end
    end
    return otherMods
end

---Only a mod of the main menu can be ahead of its place. If it is another one, somebody has changed the server's setting since the server
---has started, and the game's order is right.
---@param otherMods string[]
---@param serverMods string[]
---@return boolean
local function isMainMenuModAhead(otherMods, serverMods)
    local mainMenuMods, isMainMenuMod = ActiveMods.getById("default"):getMods(), {}
    for i = 0, mainMenuMods:size() - 1 do listWithRequiredMods(mainMenuMods:get(i), {}, isMainMenuMod) end
    for i = 1, #otherMods do
        if otherMods[i] ~= serverMods[i] then return isMainMenuMod[otherMods[i]] or false end
    end
    return false
end

---After this file, the game goes on with the next place in its list. So it would miss a mod that moves ahead of this one.
local function runOtherRegistries()
    for i = loadedMods:indexOf("UnofficialProjectZomboidPatch") + 1, loadedMods:size() - 1 do
        local mod = getModInfoByID(loadedMods:get(i))
        local path = mod:getVersionDir() .. "/media/registries.lua"
        if not fileExists(path) then path = mod:getCommonDir() .. "/media/registries.lua" end
        if fileExists(path) then reloadLuaFile(path) end
    end
end

local function restoreServerOrder()
    local serverMods, isServerMod = getServerMods()
    local translationMods, isTranslationMod = getTranslationMods(isServerMod)
    local otherMods = getOtherMods(isTranslationMod)
    if not isMainMenuModAhead(otherMods, serverMods) then return end

    runOtherRegistries()
    -- The game is going through the list right now, so its length has to stay the same. A translation mod takes the places of the mods that
    -- the server doesn't have. That does no harm, because it holds nothing but texts.
    local spareCount = loadedMods:size() - #serverMods
    for i = 1, spareCount do loadedMods:set(i - 1, translationMods[i] or translationMods[1]) end
    for i = 1, #serverMods do loadedMods:set(spareCount + i - 1, serverMods[i]) end
end

restoreServerOrder()
