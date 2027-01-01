-- Test tool only, never part of the mod.
-- The game's own window for a radio's presets, on a server with two players. What the server and the players' games do with a list follows
-- DeviceData.receiveDeviceDataStatePacket() and GameServer.receiveRadioDeviceDataState() in the game's Java code.

load(TOOLS .. "/screen.lua")
---A text field keeps its text in Java.
UITextBox2 = { new = function(_, _, _, _, _, text)
    local element = UIElement.new()
    function element:SetText(newText) text = newText end
    function element:getText() return text end
    return element
end }
require("ISUI/ISPanel")
require("ISUI/ISPanelJoypad")
require("ISUI/ISButton")
require("ISUI/ISScrollBar")
require("ISUI/ISComboBox")
require("ISUI/ISTextEntryBox")
require("RadioCom/ISUIRadio/ISSliderPanel")
require("RadioCom/RadioWindowModules/RWMSubEditPreset")
require("RadioCom/RadioWindowModules/RWMChannel")

-- ---------------------------------------------------------------- three computers, each with its own copy of every radio
local BELT, HAND, CAR, TABLE = "belt", "hand", "car", "table"
local SERVER, ANN, BEN = "server", "Ann", "Ben"
---The computer whose Lua is running
local here = ANN

local function at(computer, work)
    local before, sideBefore = here, SIDE
    here, SIDE = computer, computer == SERVER and "server" or "client"
    work()
    here, SIDE = before, sideBefore
end

---Messages arrive later, in the order in which they were sent.
---@type { computer: string, read: function }[]
local messages = {}
local function send(computer, read) messages[#messages + 1] = { computer = computer, read = read } end
local function deliver()
    while messages[1] do
        local message = table.remove(messages, 1)
        at(message.computer, message.read)
    end
end

---A Java list of entries.
local function newEntries()
    local items = {}
    local list = { items = items }
    function list:size() return #items end
    function list:get(i)
        if i < 0 or i >= #items then error("IndexOutOfBoundsException: " .. i) end
        return items[i + 1]
    end
    function list:add(entry) items[#items + 1] = entry end
    function list:remove(entry)
        for i = 1, #items do if items[i] == entry then table.remove(items, i) return end end
    end
    return list
end

PresetEntry = { new = function(name, frequency)
    if type(name) ~= "string" or type(frequency) ~= "number" then error("PresetEntry: wrong arguments") end
    local entry = {}
    function entry:getName() return name end
    function entry:setName(newName) name = newName end
    function entry:getFrequency() return frequency end
    function entry:setFrequency(newFrequency) frequency = newFrequency end
    return entry
end }

local ITEM_ID, VEHICLE_ID, PART_INDEX = { [BELT] = 7, [HAND] = 8 }, 3, 1
local OBJECT_INDEX = 2

---@type table<string, table<string, table>> the radios of each computer, by their place
local radios = { [SERVER] = {}, [ANN] = {}, [BEN] = {} }

local function newDeviceData(radio, place)
    local entries, devicePresets, deviceData = newEntries(), {}, {}
    function devicePresets:getPresets() return entries end
    function devicePresets:getMaxPresets() return 20 end
    function devicePresets:removePreset(id) if id >= 0 and id < entries:size() then table.remove(entries.items, id + 1) end end
    function devicePresets:setPreset(id, name, frequency)
        if id < 0 or id >= entries:size() then return end
        entries:get(id):setName(name)
        entries:get(id):setFrequency(frequency)
    end
    function devicePresets:addPreset(name, frequency)
        for i = 0, entries:size() - 1 do
            if entries:get(i):getName() == name or entries:get(i):getFrequency() == frequency then return end
        end
        if entries:size() < 20 then entries:add(PresetEntry.new(name, frequency)) end
    end

    function deviceData:getDevicePresets() return devicePresets end
    function deviceData:getParent() return radio end
    function deviceData:getIsTelevision() return false end
    function deviceData:isNoTransmit() return false end
    function deviceData:getIsTurnedOn() return true end
    function deviceData:getChannel() return 0 end
    function deviceData:getMinChannelRange() return 88000 end
    function deviceData:getMaxChannelRange() return 108000 end
    ---The game's own message. The server looks for a radio that the player carries only in the hands.
    function deviceData:transmitPresets()
        if isClient() and place ~= BELT then deviceData:sendPresets(SERVER) end
    end
    function deviceData:sendPresets(computer)
        local list = {}
        for i = 1, #entries.items do list[i] = { entries.items[i]:getName(), entries.items[i]:getFrequency() } end
        send(computer, function()
            local copy = radios[here][place]
            if copy and copy.getDeviceData then copy:getDeviceData():receivePresets(list) end
        end)
    end
    ---It only overwrites and adds entries. When others can use the radio, too, the server sends its list to everybody, also to the one whose
    ---message it was.
    function deviceData:receivePresets(list)
        for i = 1, #list do
            if i <= entries:size() then
                devicePresets:setPreset(i - 1, list[i][1], list[i][2])
            else
                devicePresets:addPreset(list[i][1], list[i][2])
            end
        end
        if isServer() and not ITEM_ID[place] then
            deviceData:sendPresets(ANN)
            deviceData:sendPresets(BEN)
        end
    end
    return deviceData
end

local vehicleIsHere, squareIsLoaded = true, true

---@param computer string
---@param place string
local function putRadio(computer, place)
    local radio = {}
    if ITEM_ID[place] then
        radio.javaType = "Radio"
        function radio:getID() return ITEM_ID[place] end
    elseif place == CAR then
        radio.javaType = "VehiclePart"
        function radio:getVehicle() return { getId = function() return VEHICLE_ID end } end
        function radio:getIndex() return PART_INDEX end
    else
        radio.javaType = "IsoWaveSignal"
        function radio:getSquare()
            return { getX = function() return 100 end, getY = function() return 200 end, getZ = function() return 1 end }
        end
        function radio:getObjectIndex() return OBJECT_INDEX end
    end
    local deviceData = newDeviceData(radio, place)
    function radio:getDeviceData() return deviceData end
    radios[computer][place] = radio
    for _, preset in pairs({ { "Home", 90000 }, { "Farm", 95000 }, { "Boat", 99000 } }) do
        deviceData:getDevicePresets():addPreset(preset[1], preset[2])
    end
end

---What the player carries, as this computer knows it
local inventory = { getItemWithIDRecursiv = function(_, id)
    for place, itemId in pairs(ITEM_ID) do if itemId == id then return radios[here][place] end end
    return nil
end }
local character = { getInventory = function() return inventory end }

function getVehicleById(id)
    if id ~= VEHICLE_ID or not vehicleIsHere then return nil end
    return { getPartByIndex = function(_, index) return index == PART_INDEX and radios[here][CAR] or nil end }
end
function getCell()
    return { getGridSquare = function(_, x, y, z)
        if not squareIsLoaded or x ~= 100 or y ~= 200 or z ~= 1 then return nil end
        return { getObjects = function() return javaList({ { javaType = "IsoObject" }, { javaType = "IsoObject" }, radios[here][TABLE] }) end }
    end }
end

-- ---------------------------------------------------------------- the mod's own messages
---The game sends only texts, numbers, yes or no, and tables with these.
local function copyForNetwork(value)
    if type(value) == "table" and not value.javaType then
        local copy = {}
        for key, part in pairs(value) do copy[key] = copyForNetwork(part) end
        return copy
    end
    if type(value) ~= "string" and type(value) ~= "number" and type(value) ~= "boolean" then error("the game can't send a " .. type(value)) end
    return value
end

local clientMessages, serverMessages = 0, 0
function sendClientCommand(player, module, command, message)
    if player ~= character then error("sendClientCommand: no player") end
    clientMessages = clientMessages + 1
    local copy = copyForNetwork(message)
    send(SERVER, function() fire("OnClientCommand", module, command, character, copy) end)
end
function sendServerCommand(module, command, message)
    serverMessages = serverMessages + 1
    local copy = copyForNetwork(message)
    for _, computer in pairs({ ANN, BEN }) do send(computer, function() fire("OnServerCommand", module, command, copy) end) end
end

-- The server and the players' games each load the file.
if HAS_MOD then
    for _, computer in pairs({ SERVER, ANN }) do
        at(computer, function() load(MOD_LUA .. "/shared/UnofficialProjectZomboidPatch/RadioPresets.lua") end)
    end
end
SIDE = "client"
fire("OnInitGlobalModData")

-- ---------------------------------------------------------------- what Ann and Ben do
local function newWindow()
    local window = RWMChannel:new(0, 0, 300, 100)
    window:initialise()
    window:instantiate()
    return window
end
local windows = { [ANN] = newWindow(), [BEN] = newWindow() }

local function open(computer, place)
    local radio = radios[computer][place]
    windows[computer]:readFromObject(character, radio, radio:getDeviceData(), place)
    return windows[computer]
end

local function click(button) button.onclick(button.target, button) end

---@param number integer which preset of the list, counted from 1
---@param isQuick? boolean the next change follows before any message arrives
local function delete(window, number, isQuick)
    window.comboBox.selected = number
    click(window.deletePresetButton)
    if not isQuick then deliver() end
end

local function save(window, name, frequency)
    window.editPresetPanel.entryName:setText(name)
    window.editPresetPanel.frequencySlider:setCurrentValue(frequency)
    click(window.editPresetPanel.saveButton)
    deliver()
end

local function add(window, name, frequency)
    click(window.addPresetButton)
    save(window, name, frequency)
end

local function startAgain()
    for _, computer in pairs({ SERVER, ANN, BEN }) do
        for _, place in pairs({ BELT, HAND, CAR, TABLE }) do
            if computer ~= BEN or not ITEM_ID[place] then putRadio(computer, place) end
        end
    end
end

---@return string
local function read(computer, place)
    local entries, texts = radios[computer][place]:getDeviceData():getDevicePresets():getPresets(), {}
    for i = 0, entries:size() - 1 do texts[i + 1] = entries:get(i):getName() .. " " .. entries:get(i):getFrequency() end
    return table.concat(texts, ", ")
end

startAgain()
local window = open(ANN, BELT)
add(window, "Town", 101)
local wanted = "Home 90000, Farm 95000, Boat 99000, Town 101000"
check("Ann's radio has the new preset", read(ANN, BELT) == wanted, read(ANN, BELT))
checkBug("the server doesn't know a new preset when the radio is on the belt", read(SERVER, BELT) ~= wanted, read(SERVER, BELT))
delete(window, 2)
wanted = "Home 90000, Boat 99000, Town 101000"
check("Ann has deleted one", read(ANN, BELT) == wanted, read(ANN, BELT))
checkBug("the server doesn't know that she has deleted one either", read(SERVER, BELT) ~= wanted, read(SERVER, BELT))
window.comboBox.selected = 1
click(window.editPresetButton)
save(window, "Base", 91)
wanted = "Base 91000, Boat 99000, Town 101000"
check("Ann has changed one", read(ANN, BELT) == wanted, read(ANN, BELT))
checkBug("nor that she has changed one", read(SERVER, BELT) ~= wanted, read(SERVER, BELT))

startAgain()
window = open(ANN, HAND)
delete(window, 1)
check("the radio in Ann's hand has two presets left", read(ANN, HAND) == "Farm 95000, Boat 99000", read(ANN, HAND))
checkBug("on the server, the last one is there twice", read(SERVER, HAND) ~= read(ANN, HAND), read(SERVER, HAND))
startAgain()
window = open(ANN, HAND)
add(window, "", 101)
add(window, "", 102)
check("Ann can add two presets without a name", read(ANN, HAND):contains("Unnamed 101000, Unnamed 102000"), read(ANN, HAND))
checkBug("the server takes only the first of them", read(SERVER, HAND) ~= read(ANN, HAND), read(SERVER, HAND))

for _, place in pairs({ CAR, TABLE }) do
    startAgain()
    window = open(ANN, place)
    delete(window, 1)
    wanted = "Farm 95000, Boat 99000"
    check(place .. ": Ann has deleted a preset", read(ANN, place) == wanted, read(ANN, place))
    checkBug(place .. ": now the server has the last one twice", read(SERVER, place) ~= wanted, read(SERVER, place))
    checkBug(place .. ": and so has Ben", read(BEN, place) ~= wanted, read(BEN, place))

    startAgain()
    window = open(ANN, place)
    delete(window, 3, true)
    delete(window, 1, true)
    add(window, "Farm", 103)
    wanted = "Farm 95000, Farm 103000"
    for _, computer in pairs({ SERVER, ANN, BEN }) do
        checkBug(place .. ": three quick changes go wrong for " .. computer, read(computer, place) ~= wanted, read(computer, place))
    end
end

-- Both have the window of the same radio open.
startAgain()
local bensWindow
at(BEN, function()
    bensWindow = open(BEN, CAR)
    bensWindow.comboBox.selected = 1
    click(bensWindow.editPresetButton)
end)
window = open(ANN, CAR)
add(window, "Town", 101)
at(BEN, function() save(bensWindow, "Shed", 92) end)
wanted = "Shed 92000, Farm 95000, Boat 99000, Town 101000"
check("what Ben is editing isn't lost when Ann saves something else", read(SERVER, CAR) == wanted and read(ANN, CAR) == wanted, read(SERVER, CAR))

-- Ann can lay the radio down, leave or drive away before the message arrives.
startAgain()
window = open(ANN, BELT)
radios[SERVER][BELT] = nil
delete(window, 1)
window = open(ANN, TABLE)
squareIsLoaded = false
delete(window, 1)
squareIsLoaded = true
radios[SERVER][TABLE] = { javaType = "IsoObject" }
click(window.addPresetButton)
pcall(save, window, "Town", 101)
radios[SERVER][TABLE] = nil
delete(window, 1)
window = open(ANN, CAR)
vehicleIsHere = false
delete(window, 1)
vehicleIsHere = true
check("a radio that is gone by then is no error", not errors[1], errors[1])

startAgain()
fire("OnClientCommand", "AnotherMod", "radioPresets", character, {})
fire("OnClientCommand", "UnofficialProjectZomboidPatch", "anotherCommand", character, {})
fire("OnServerCommand", "AnotherMod", "radioPresets", {})
fire("OnServerCommand", "UnofficialProjectZomboidPatch", "anotherCommand")
check("messages of others change nothing", not errors[1] and read(SERVER, CAR) == "Home 90000, Farm 95000, Boat 99000", errors[1])

local sentBefore = clientMessages
SIDE = "single-player"
window = open(ANN, BELT)
delete(window, 1)
check("alone, nothing is sent", clientMessages == sentBefore and read(ANN, BELT) == "Farm 95000, Boat 99000", clientMessages - sentBefore)
SIDE = "client"
check("with the fix, one message goes out for each change", (clientMessages > 0) == IS_FIXED and (serverMessages > 0) == IS_FIXED, clientMessages)
