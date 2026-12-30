-- Test tool only, never part of the mod.
-- A character runs, and the player wants to sprint. The character, the umbrellas and the moodles are the game's own. What the game does with
-- them in a frame follows IsoPlayer.updateInternal2(), because that function needs a whole world.

load(TOOLS .. "/game_items.lua")
loadFix()
startGameWorld()

---The speed of a run on a dry road, and on soaked grass with a backpack
local ROAD, WET_GRASS = 0.65, 0.39
---The game refuses a sprint to a character who is slower or limps more than this.
local SLOWEST_SPRINT, WORST_LIMP = 0.4, 0.5
---How many frames the game shows the moodle
local MOODLE_TIME = 300

---What the game would read from the keyboard, and from the character's animation
local isKeyDown, stateName = false, "idle"
local playerFunctions = __classmetatables[IsoPlayer.class].__index
check("the game has these functions", playerFunctions.isSprintButtonDown and playerFunctions.getCurrentActionContextStateName)
function playerFunctions.isSprintButtonDown() return isKeyDown end
function playerFunctions.getCurrentActionContextStateName() return stateName end

---@class Situation
---@field speed number? how fast the character can run here, ROAD without it
---@field limp number? from 0 to 1
---@field isInBush boolean?
---@field isInCar boolean?
---@field input string? "key", "toggled key", "double tap" or "nothing". Without it, the player holds the key.

---@param character IsoPlayer
---@param situation Situation
local function passFrame(character, situation)
    local input = situation.input or "key"
    isKeyDown = input == "key"
    character:setForceSprint(input == "toggled key")
    fire("OnPlayerUpdate", character)

    if situation.isInCar then
        -- The game goes no further, so the character's values stay as they were.
        stateName = "idle"
    else
        character:setSprinting(input ~= "nothing")
        character:setRunning(not character:isSprinting())
        character:setVariable("WalkSpeed", situation.speed or ROAD)
        character:setVariable("WalkInjury", situation.limp or 0)
        character:setBeenSprintingFor(character:isSprinting() and character:getBeenSprintingFor() + 1 or 0)
        local speed, limp = character:getVariableFloat("WalkSpeed", 0), character:getVariableFloat("WalkInjury", 0)
        if character:isSprinting() and (speed < SLOWEST_SPRINT or limp > WORST_LIMP or situation.isInBush) then
            if character:getRunSpeedModifier() < 1 then character:setMoodleCantSprint(true) end
            character:setSprinting(false)
            character:setRunning(true)
        end
        stateName = character:isSprinting() and "sprint" or "run"
    end
    character:getMoodles():Update()
end

---@param character IsoPlayer
---@param situation Situation
---@param frames integer
---@return boolean hasMoodle
local function pass(character, situation, frames)
    for _ = 1, frames do passFrame(character, situation) end
    return character:getMoodles():getMoodleLevel(MoodleType.CANT_SPRINT) > 0
end

---@param character IsoPlayer
---@param itemName string
---@return InventoryItem
local function giveWithName(character, itemName)
    local item = give(character, itemName)
    -- The game's texts aren't here, and the game can't tell the weight of an item without a name.
    item:setName(itemName)
    return item
end

---@param rightHand string? the name of an item
---@param leftHand string?
---@return IsoPlayer character one who stands still
local function newPlayer(rightHand, leftHand)
    local character = newGameCharacter()
    if rightHand then character:setPrimaryHandItem(giveWithName(character, rightHand)) end
    if leftHand then character:setSecondaryHandItem(giveWithName(character, leftHand)) end
    stateName = "idle"
    return character
end

---@param cause string
---@param situation Situation
---@param character IsoPlayer? a healthy one with empty hands without it
local function checkRefused(cause, situation, character)
    character = character or newPlayer()
    local hasMoodle = pass(character, situation, 10)
    checkBug("nothing shows that a character can't sprint, because of " .. cause, not hasMoodle)
    check("the character can't sprint, because of " .. cause, character:isRunning() and not character:isSprinting())
    situation.input = "nothing"
    check("later, there is no moodle any more, after " .. cause, not pass(character, situation, MOODLE_TIME))
end

---@param case string
---@param situation Situation
---@param character IsoPlayer?
local function checkNoMoodle(case, situation, character)
    character = character or newPlayer()
    check("no moodle for " .. case, not pass(character, situation, 10))
    SAME(case .. " can sprint", character:isSprinting())
end

checkRefused("wet grass", { speed = WET_GRASS })
checkRefused("wet grass and a toggled key", { speed = WET_GRASS, input = "toggled key" })
checkRefused("wet grass and a double tap", { speed = WET_GRASS, input = "double tap" })
checkRefused("a limp", { limp = 0.6 })
checkRefused("an umbrella in the right hand", {}, newPlayer("Base.UmbrellaTINTED"))
checkRefused("an umbrella in the left hand", {}, newPlayer("Base.Axe", "Base.UmbrellaBlack"))

local barefoot = newPlayer()
barefoot:updateSpeedModifiers()
check("the game shows the moodle to a character without shoes", pass(barefoot, { speed = WET_GRASS }, 10))

checkNoMoodle("a character on a road", {})
checkNoMoodle("a character who is just fast enough", { speed = SLOWEST_SPRINT, limp = WORST_LIMP })
checkNoMoodle("a character who only wants to run on wet grass", { speed = WET_GRASS, input = "nothing" })
checkNoMoodle("a character in a bush", { isInBush = true })
checkNoMoodle("a character with a closed umbrella", {}, newPlayer("Base.ClosedUmbrellaBlack", "Base.Saucepan"))

local exhausted = newPlayer()
exhausted:getStats():set(CharacterStat.ENDURANCE, 0.4)
exhausted:getMoodles():Update()
check("exhaustion has a moodle of its own", exhausted:getMoodles():getMoodleLevel(MoodleType.ENDURANCE) == 2 and not exhausted:canSprint())
checkNoMoodle("an exhausted character", { speed = WET_GRASS }, exhausted)

-- The player holds the key all the time, on wet grass and then in a car.
local driver = newPlayer()
pass(driver, { speed = WET_GRASS }, 10)
pass(driver, { isInCar = true }, MOODLE_TIME)
check("in a car, isRunning() can still have its value from before", driver:isRunning())
checkNoMoodle("a character in a car", { isInCar = true }, driver)
check("no errors", #errors == 0, errors[1])
