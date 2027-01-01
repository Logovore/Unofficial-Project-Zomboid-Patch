-- Unofficial Project Zomboid Patch: a server notes down all changes of a radio's presets.
--
-- The game sends the whole list of presets to the server (DeviceData.transmitPresets()). But the server ignores it when the radio isn't in a
-- hand, for example on the belt. And it only overwrites or adds entries. So a deleted preset turns into a copy of the last one, and a second
-- preset called "Unnamed" gets lost. When the player joins again, the radio has the server's presets.

local Switches = require("UnofficialProjectZomboidPatch/Switches")

local MODULE, COMMAND = "UnofficialProjectZomboidPatch", "radioPresets"

---@class UnofficialProjectZomboidPatch.RadioPreset
---@field name string
---@field frequency integer

---@class UnofficialProjectZomboidPatch.RadioInVehicle
---@field vehicleId integer
---@field partIndex integer

---A radio or a TV that stands somewhere.
---@class UnofficialProjectZomboidPatch.RadioOnSquare
---@field x integer
---@field y integer
---@field z integer
---@field objectIndex integer

---Where a radio is, and its presets. Only one of the three places is there.
---@class UnofficialProjectZomboidPatch.RadioMessage
---@field presets UnofficialProjectZomboidPatch.RadioPreset[]
---@field itemId? integer a radio that the player carries
---@field inVehicle? UnofficialProjectZomboidPatch.RadioInVehicle
---@field onSquare? UnofficialProjectZomboidPatch.RadioOnSquare

---@param deviceData DeviceData
---@return UnofficialProjectZomboidPatch.RadioMessage
local function describeRadio(deviceData)
    ---@type UnofficialProjectZomboidPatch.RadioMessage
    local message = { presets = {} }
    local presets = deviceData:getDevicePresets():getPresets()
    for i = 0, presets:size() - 1 do
        local preset = presets:get(i)
        message.presets[i + 1] = { name = preset:getName(), frequency = preset:getFrequency() }
    end

    local radio = deviceData:getParent()
    if instanceof(radio, "Radio") then
        ---@cast radio Radio
        message.itemId = radio:getID()
    elseif instanceof(radio, "VehiclePart") then
        ---@cast radio VehiclePart
        message.inVehicle = { vehicleId = radio:getVehicle():getId(), partIndex = radio:getIndex() }
    else
        ---@cast radio IsoWaveSignal
        local square = radio:getSquare()
        message.onSquare = { x = square:getX(), y = square:getY(), z = square:getZ(), objectIndex = radio:getObjectIndex() }
    end
    return message
end

---@param message UnofficialProjectZomboidPatch.RadioMessage
---@param carrier? IsoPlayer whoever carries the radio, if it's an item
---@return DeviceData? deviceData nil when the radio isn't here, or not any more
local function findRadio(message, carrier)
    if message.itemId then
        local item = carrier and carrier:getInventory():getItemWithIDRecursiv(message.itemId)
        if not instanceof(item, "Radio") then return nil end
        ---@cast item Radio
        return item:getDeviceData()
    end

    local inVehicle, onSquare = message.inVehicle, message.onSquare
    if inVehicle then
        local vehicle = getVehicleById(inVehicle.vehicleId)
        local part = vehicle and vehicle:getPartByIndex(inVehicle.partIndex)
        return part and part:getDeviceData()
    end

    local square = onSquare and getCell():getGridSquare(onSquare.x, onSquare.y, onSquare.z)
    if not onSquare or not square or onSquare.objectIndex >= square:getObjects():size() then return nil end
    local object = square:getObjects():get(onSquare.objectIndex)
    if not instanceof(object, "IsoWaveSignal") then return nil end
    ---@cast object IsoWaveSignal
    return object:getDeviceData()
end

---@param message UnofficialProjectZomboidPatch.RadioMessage
---@param carrier? IsoPlayer
local function notePresets(message, carrier)
    local deviceData = findRadio(message, carrier)
    if not deviceData then return end

    local devicePresets = deviceData:getDevicePresets()
    local entries = devicePresets:getPresets()
    while entries:size() > #message.presets do devicePresets:removePreset(entries:size() - 1) end
    for i = 1, #message.presets do
        local preset = message.presets[i]
        if i <= entries:size() then
            -- Like the game, this keeps the entry. Another player can have it open to edit it.
            devicePresets:setPreset(i - 1, preset.name, preset.frequency)
        else
            -- addPreset() refuses a preset when another one has the same name or the same frequency.
            entries:add(PresetEntry.new(preset.name, preset.frequency))
        end
    end
end

---@param module string
---@param command string
---@param player IsoPlayer
---@param message table?
local function onClientCommand(module, command, player, message)
    if module ~= MODULE or command ~= COMMAND or not Switches.isOn("RadioPresets") then return end

    ---@cast message UnofficialProjectZomboidPatch.RadioMessage
    notePresets(message, player)
    -- Everybody can use a radio in a car or on a table.
    if not message.itemId then sendServerCommand(MODULE, COMMAND, message) end
end

---@param module string
---@param command string
---@param message table?
local function onServerCommand(module, command, message)
    if module ~= MODULE or command ~= COMMAND or not Switches.isOn("RadioPresets") then return end

    ---@cast message UnofficialProjectZomboidPatch.RadioMessage
    notePresets(message)
end

---@param presetWindow RWMChannel
local function sendPresets(presetWindow)
    local player, deviceData = presetWindow.player, presetWindow.deviceData
    if isClient() and player and deviceData and Switches.isOn("RadioPresets") then
        sendClientCommand(player, MODULE, COMMAND, describeRadio(deviceData))
    end
end

local function sendPresetsAfterChanges()
    local originalOnChildSave = RWMChannel.onChildSave
    local originalDoDeletePresetButton = RWMChannel.doDeletePresetButton

    ---@param frequency number
    ---@param name string
    function RWMChannel:onChildSave(frequency, name)
        originalOnChildSave(self, frequency, name)
        sendPresets(self)
    end

    function RWMChannel:doDeletePresetButton()
        originalDoDeletePresetButton(self)
        sendPresets(self)
    end
end

if isServer() then
    Events.OnClientCommand.Add(onClientCommand)
else
    Events.OnServerCommand.Add(onServerCommand)
    -- The game loads this window after the mod's shared files.
    Events.OnInitGlobalModData.Add(sendPresetsAfterChanges)
end
