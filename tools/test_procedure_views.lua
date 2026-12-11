package.path = "data/modules/Custom Module/?.lua;" .. package.path
sasl = setmetatable({
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
local def = require("definitions")
local file = assert(io.open("data/modules/Custom Module/yal.lua", "rb"))
local source = file:read("*a")
file:close()

local function install(P, name, env)
    local first = assert(source:find("function P." .. name .. "(", 1, true))
    local last = assert(source:find("\nend", first, true))
    assert(load(source:sub(first, last + 3), "yal.lua:" .. name, "t", env))()
end

local function fixture(advice, xcamera)
    local P = { configvalues = {
        [def.CONFIGVIEWCHANGES] = def.ON,
        [def.CONFIGVOICEADVICEONLY] = advice and def.ON or def.OFF,
        [def.CONFIGFMCAUTOMATION] = def.ON
    }, previousview = -1, airgroundsensor = "ground", tirespeed = "tires", tobiiEyetracker = "tobii",
        xcamerastatus = xcamera and "xcamera" or nil,
        loopStateTables = {}, proceduretable = {}, commandtable = {}, loopenginekeys = {} }
    local F = { P = P, refs = { ground = def.OFF, tires = 0, tobii = 0 } }
    local env = setmetatable({ P = P, yal = P, def = def,
        get = function(ref) return F.refs[ref] end,
        set = function() end,
        isProperty = function(ref) return F.refs[ref] ~= nil end,
        helpers = { logInfoTS = function() end, tableToStringOrValue = tostring },
        sasl = { logDebug = function() end, logWarning = function() end }
    }, { __index = _G })
    local first = assert(source:find("P.procedurelooptemplate = {", 1, true)) + #"P.procedurelooptemplate = "
    local last = assert(source:find("\n    }", first, true)) + #"\n    }"
    P.procedurelooptemplate = assert(load("return " .. source:sub(first, last), "loop template", "t", env))()
    for key in pairs(P.procedurelooptemplate) do P.loopenginekeys[key] = true end
    for _, name in ipairs({ "setview", "runProcedureLoop", "resetLoopState", "deleteCustomData", "serializeCustomData" }) do
        install(P, name, env)
    end
    if source:find("function P.setProcedureStepView(", 1, true) then install(P, "setProcedureStepView", env) end
    P.commandtableentry = function(kind, text) P.commandtable[#P.commandtable + 1] = { kind, text } end
    P.procedureSpeechKey = function() return "test" end
    P.refreshConditionalSpeech, P.clearProcedureQueuedSpeech = function() end, function() end
    P.stopChildProceduresForParent = function() end
    P.shouldQueueVoiceAdvice = function() return true end
    P.queueProcedureAdvice = function() F.adviceCount = (F.adviceCount or 0) + 1 end
    P.saveLoopState = function(loop) F.saved = P.serializeCustomData(loop) end
    function F.start(index, steps)
        local loop = P.loopStateTables[index] or {}
        P.resetLoopState(loop)
        loop.lock, loop.stepindex, loop.currentStepName = index, 1, "view"
        P.loopStateTables[index] = loop
        P.proceduretable[index] = { name = "View test " .. index, allowedState = def.AIRONLY, steps = steps }
        return loop
    end
    function F.view(target, normalize)
        return { view = function() return target end, normalize = normalize, nextStep = "wait" }
    end
    function F.commands()
        local commands = {}
        for _, entry in ipairs(P.commandtable) do
            if entry[1] == def.COMMAND then commands[#commands + 1] = entry[2] end
        end
        return commands
    end
    return F
end

for _, advice in ipairs({ false, true }) do
    for _, xcamera in ipairs({ false, true }) do
        local F = fixture(advice, xcamera)
        local P = F.P
        local overhead = F.start(1, { view = F.view(10, true), wait = { check = function() return false end } })
        local main = F.start(3, { view = F.view(1), wait = { check = function() return false end } })
        P.runProcedureLoop(1)
        P.runProcedureLoop(3)
        assert(overhead.currentStepName == "view" and main.currentStepName == "view",
            "existing one-cycle separation between camera request and core step is preserved")
        P.runProcedureLoop(1)
        P.runProcedureLoop(3)
        assert(overhead.currentStepName == "wait" and main.currentStepName == "wait",
            "parallel overhead/main view steps must both advance instead of switching forever")
        local commands = F.commands()
        local prefix = xcamera and "SRS/X-Camera/Select_View_ID_" or "sim/view/quick_look_"
        assert(#commands == 3 and commands[1] == "sim/view/default_view"
            and commands[2] == prefix .. (xcamera and "10" or "9")
            and commands[3] == prefix .. (xcamera and "1" or "0"),
            "each step requests its existing camera command once; normalization also runs once")
        for _ = 1, 4 do P.runProcedureLoop(1); P.runProcedureLoop(3) end
        assert(#F.commands() == 3, "waiting checks cannot restart the view contest")
    end

    -- Mixed view/action and view/check steps retain their first core execution.
    local F = fixture(advice)
    local P, actions, checks = F.P, 0, 0
    local step = F.view(1)
    step.action = function() actions = actions + 1 end
    local loop = F.start(1, { view = step, wait = { check = function() return false end } })
    P.runProcedureLoop(1)
    assert(actions == 0, "action must not run before the existing post-view yield")
    P.setview(10)
    P.runProcedureLoop(1)
    assert(actions == 1 and loop.currentStepName == "wait", "first action after a view must not be lost as a repeat")
    P.runProcedureLoop(1)
    assert(actions == 1)

    step = F.view(1)
    step.check = function() checks = checks + 1; return false end
    step.action = function() actions = actions + 1 end
    step.advice = "Set test switch"
    loop = F.start(1, { view = step, wait = { check = function() return false end } })
    P.previousview = -1
    P.runProcedureLoop(1)
    P.setview(10)
    P.runProcedureLoop(1)
    P.runProcedureLoop(1)
    assert(checks == 2 and loop.currentStepName == "view", "unmet checks keep running without re-requesting a camera")
    assert((advice and F.adviceCount == 2 and actions == 1) or (not advice and actions == 3),
        "Auto actions and Voice Advice keep their respective behavior after the camera request")

    -- Shared view already selected: no later reclaim while the same check waits.
    P.resetLoopState(loop)
    loop = F.start(1, { view = step })
    P.previousview = 1
    P.commandtable = {}
    P.runProcedureLoop(1)
    P.setview(10)
    P.runProcedureLoop(1)
    assert(#F.commands() == 1, "a step whose view was already selected cannot reclaim it from another loop")

    -- Leaving and re-entering a step is a new visit; reset/reload starts clean.
    step = F.view(1)
    step.branch = function() return "wait" end
    loop = F.start(1, { view = step, wait = { branch = function() return "view" end } })
    P.previousview, P.commandtable = -1, {}
    P.runProcedureLoop(1)
    P.runProcedureLoop(1)
    P.setview(10)
    P.runProcedureLoop(1)
    P.runProcedureLoop(1)
    assert(#F.commands() == 3 and loop.currentStepName == "view", "a real step revisit can request its view again")
    assert(not P.serializeCustomData(loop):find("viewAppliedStep", 1, true), "camera progress must not survive a Lua reload")
    P.resetLoopState(loop)
    assert(loop.viewAppliedStep == nil, "reset, abort and completion cleanup clear camera progress")
end

for _, condition in ipairs({ "disabled", "tobii", "moving", "skip" }) do
    local F = fixture(false)
    local P = F.P
    local step = F.view(10, true)
    if condition == "disabled" then P.configvalues[def.CONFIGVIEWCHANGES] = def.OFF end
    if condition == "tobii" then F.refs.tobii = 1 end
    if condition == "moving" then F.refs.ground, F.refs.tires = def.ON, 5 end
    if condition == "skip" then step.skipIf = function() return true end end
    local loop = F.start(1, { view = step, wait = { check = function() return false end } })
    P.proceduretable[1].allowedState = nil
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "wait" and #F.commands() == 0, condition .. " retains suppression without blocking progress")
end

for _, stop in ipairs({ "abort", "skip_step", "transition", "completion" }) do
    local F = fixture(false)
    local P = F.P
    local loop = F.start(1, { view = F.view(10), wait = { check = function() return false end } })
    P.runProcedureLoop(1)
    if stop == "abort" then loop.procedureabort = true end
    if stop == "skip_step" then loop.procedureskipstep = true end
    if stop == "transition" then P.proceduretable[1].transitionConditions = { { condition = function() return true end, silent = true } } end
    if stop == "completion" then loop.currentStepName = nil end
    P.runProcedureLoop(1)
    assert(loop.viewAppliedStep == nil and #F.commands() == 1, stop .. " cannot leave a view request latched or reissue it")
end

print("test_procedure_views: concurrent views, lifecycle, Auto/Advice and camera compatibility PASS")
