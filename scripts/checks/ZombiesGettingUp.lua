-- Test tool only, never part of the mod.
-- The game's own rules for zombies (ZOMBIE_RULES), from its folder media/actiongroups/zombie. Each one leads from a state to another.

loadFix()

---As the game decides it (zombie.core.skinnedmodel.advancedanimation): a condition with a variable that the zombie doesn't have isn't met.
---@param rule table
---@param variables table<string, boolean?>
---@return boolean
local function isMet(rule, variables)
    if rule.waitsForEvent then return false end

    for i = 1, #rule.isTrue do
        if variables[rule.isTrue[i]:lower()] ~= true then return false end
    end
    for i = 1, #rule.isFalse do
        if variables[rule.isFalse[i]:lower()] ~= false then return false end
    end
    return true
end

---Somebody pushes a zombie.
---@param state string what the zombie is doing
---@param isOnFloor boolean
---@return string newState "nothing" if the push has no effect
local function push(state, isOnFloor)
    local variables = {
        bdead = false, bonfloor = isOnFloor, bstaggerback = true, hashitreaction = false,
        useragdoll = false, useragdollvehiclecollision = false, isvehiclecollision = false,
    }
    local zombie = { setVariable = function(_, name, value) variables[name:lower()] = value end }
    fire("OnHitZombie", zombie, {}, "Torso", {})
    for i = 1, #ZOMBIE_RULES do
        local rule = ZOMBIE_RULES[i]
        if rule.from == state and isMet(rule, variables) then return rule.to end
    end
    return "nothing"
end

local gettingUp = { ["getup"] = "that gets up after eating", ["getup-fromSitting"] = "that gets up after sitting" }
for state, name in pairs(gettingUp) do
    checkBug("a push does nothing to a zombie " .. name, push(state, false) == "nothing" and push(state, true) == "nothing", push(state, false))
    if IS_FIXED then
        check("the zombie staggers", push(state, false) == "staggerback", push(state, false))
        check("on the floor, it reacts, too", push(state, true) == "hitreaction-onfloor", push(state, true))
    end
end

local states, known = {}, {}
for i = 1, #ZOMBIE_RULES do
    local state = ZOMBIE_RULES[i].from
    if not known[state] and not gettingUp[state] then states[#states + 1] = state end
    known[state] = true
end
check("the game has rules for many other states", #states > 40, #states)
for i = 1, #states do SAME("a push in the state " .. states[i], push(states[i], false) .. " " .. push(states[i], true)) end
check("no errors", #errors == 0, errors[1])
