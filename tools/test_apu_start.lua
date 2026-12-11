package.path = "data/modules/Custom Module/?.lua;" .. package.path

SASL_COMMAND_BEGIN, SASL_COMMAND_CONTINUE, SASL_COMMAND_END = 0, 1, 2
PLUGINS_MENU_ID = 1
local down = "laminar/B738/spring_toggle_switch/APU_start_pos_dn"
local hook, hookCount = nil, 0
sasl = setmetatable({
    appendMenuItem = function() return 1 end,
    createMenu = function() return 1 end,
    createCommand = function() return 1 end,
    findCommand = function(path) if path == down then return path end end,
    registerCommandHandler = function(command, before, handler)
        if command == down then
            assert(before == 1, "observe before the aircraft consumes the command")
            hook, hookCount = handler, hookCount + 1
        end
    end,
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    readConfig = function() return {} end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })

local refs, commands, messages = {}, {}, {}
function get(ref) return refs[ref] or 0 end
function set(ref, value) refs[ref] = value end
helpers = {
    logInfoTS = function() end,
    roundnumber = function(value) return value end,
    isScatMmrSelected = function() return false end
}
package.loaded.helpers = helpers
local def = require("definitions")
local P = require("yal")
local PD = require("proceduredata")
local VR = require("voicereadback")

P.apustarterpos, P.apugenoffbus = "starter", "offbus"
P.apun1percent = "apu_n1"
P.apupowerbus1, P.apupowerbus2 = "bus1", "bus2"
P.announcsourceoff1, P.announcsourceoff2 = "source1", "source2"
P.airgroundsensor, P.eng1n1percent, P.eng2n1percent = "ground", "n1a", "n1b"
P.getlandinglightsstate = function() return def.OFF end
P.getCaptainBaroInHg = function() return 29.92 end
P.saveLoopState = function() end
P.refreshConditionalSpeech = function() end
P.shouldQueueVoiceAdvice = function() return true end
P.queueProcedureAdvice = function(loop, proc, stepName, step, text)
    messages[#messages + 1] = text
end
P.commandtableentry = function(kind, text) messages[#messages + 1] = text end

-- Model the verified Zibo handler: BEGIN OFF->ON / ON->START;
-- END START->ON. Its return value consumes the command.
local function phase(phaseId)
    assert(hook(phaseId) == 1, "YAL must not consume the aircraft command")
    if phaseId == SASL_COMMAND_BEGIN then
        if refs.starter == def.STARTEROFF then refs.starter = def.STARTERON
        elseif refs.starter == def.STARTERON then refs.starter = def.STARTERPRESSED end
    elseif phaseId == SASL_COMMAND_END and refs.starter == def.STARTERPRESSED then
        refs.starter = def.STARTERON
    end
end

helpers.command_once = function(command)
    commands[#commands + 1] = command
    if command == down then
        phase(SASL_COMMAND_BEGIN)
        phase(SASL_COMMAND_END)
    end
end

local function reset(adviceOnly, position, ready)
    refs.starter, refs.offbus = position or def.STARTEROFF, ready and def.ON or def.OFF
    refs.bus1, refs.bus2, refs.source1, refs.source2 = 0, 0, 1, 1
    refs.ground, refs.n1a, refs.n1b = def.ON, 0, 0
    refs.apu_n1 = ready and 100 or 0
    commands, messages = {}, {}
    P.apuStartState = nil
    P.configvalues = {
        [def.CONFIGAUTOFUNCTIONS] = adviceOnly and def.OFF or def.ON,
        [def.CONFIGVOICEADVICEONLY] = adviceOnly and def.ON or def.OFF,
        [def.CONFIGVOICEREADBACK] = def.ON,
        [def.CONFIGVIEWCHANGES] = def.OFF,
        [def.CONFIGUSEEXTERNALAIR] = def.OFF
    }
    P.flightstate = def.FLIGHTSTATEPREFLIGHT
    P.updateApuStartState()
    P.ensureApuStartCommandHook()
    VR.initialize(P)
end

local function startLoop(id, step)
    local loop = { lock = id, stepindex = 1, currentStepName = step or "start_apu" }
    P.loopStateTables = { loop }
    return loop
end

local function occurrences(text)
    local count = 0
    for _, message in ipairs(messages) do
        assert(message ~= "A P U checked and Started", "redundant start confirmation removed")
        if message == text then count = count + 1 end
    end
    return count
end

local function observeRunup(loop)
    assert(loop.currentStepName == "wait_apu_spoolup", "wait for actual rotation before readiness")
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "wait_apu_spoolup", "START alone does not prove run-up")
    refs.apu_n1 = 0.4
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "wait_apu_spoolup" and occurrences("A P U Running Up") == 0,
        "sub-threshold RPM variation is not run-up evidence")
    refs.apu_n1 = 1
    local status, runningUp = P.apurunning()
    assert(status == def.APUSTARTED and runningUp, "central helper retains status and exposes physical run-up")
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "wait_apu_runup" and occurrences("A P U Running Up") == 1,
        "one Running Up status when actual spool-up starts")
    assert(P.takeApuRunupConfirmation() == nil, "run-up status consumed once per start cycle")
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "wait_apu_runup" and occurrences("A P U Available") == 0,
        "physical rotation does not replace generator readiness")
    refs.offbus = def.ON
    P.runProcedureLoop(1)
    assert(loop.currentStepName == "set_apu_gen" and occurrences("A P U Available") == 1,
        "Available belongs to unchanged GEN OFF BUS readiness")
end

PD.fillProcedureTable()
local count = 0
for id, proc in pairs(P.proceduretable) do
    if proc.steps and proc.steps.start_apu then
        count = count + 1
        reset(false)
        local loop = startLoop(id)
        P.runProcedureLoop(1)
        assert(#commands == 1 and refs.starter == def.STARTERON, "auto first impulse selects ON")
        assert(not P.apuStartRequested(), "ON alone is not START evidence")
        assert(P.takeApuStartReadback() == nil, "ON alone does not say Started")
        P.runProcedureLoop(1)
        assert(#commands == 2 and refs.starter == def.STARTERON, "auto second impulse selects and releases START")
        assert(P.apuStartRequested(), "short START pulse is retained")
        assert(P.takeApuStartReadback() == "A P U Started", "one start readback after release")
        assert(P.takeApuStartReadback() == nil, "readback is consumed once")
        P.runProcedureLoop(1)
        P.runProcedureLoop(1)
        assert(loop.currentStepName == "wait_apu_spoolup" and #commands == 2,
            "both checked steps finish without an extra starter impulse")
        observeRunup(loop)

        reset(true)
        loop = startLoop(id)
        P.runProcedureLoop(1)
        assert(#commands == 0 and loop.currentStepName == "start_apu", "advice does not select ON")
        helpers.command_once(down)
        commands = {}
        P.runProcedureLoop(1)
        assert(#commands == 0 and loop.currentStepName == "start_apu", "advice waits at ON")
        assert(P.takeApuStartReadback() == nil, "pilot ON is not Started")
        phase(SASL_COMMAND_BEGIN)
        P.runProcedureLoop(1)
        assert(#commands == 0 and not P.apuStartRequested(), "held START waits for pilot release")
        assert(P.takeApuStartReadback() == nil, "held START has no start readback")
        phase(SASL_COMMAND_END)
        P.runProcedureLoop(1)
        P.runProcedureLoop(1)
        assert(#commands == 0 and loop.currentStepName == "wait_apu_spoolup", "manual START completes advice start steps")
        observeRunup(loop)

        reset(true, def.STARTERON)
        loop = startLoop(id, "start_apu_2")
        P.runProcedureLoop(1)
        assert(#commands == 0 and loop.currentStepName == "start_apu_2",
            "persisted intermediate step cannot operate the starter in advice mode")
        reset(false, def.STARTERON)
        loop = startLoop(id, "start_apu_2")
        P.runProcedureLoop(1)
        P.runProcedureLoop(1)
        assert(#commands == 1 and loop.currentStepName == "wait_apu_spoolup",
            "auto safely resumes a persisted intermediate step")

        for _, adviceOnly in ipairs({ false, true }) do
            reset(adviceOnly, def.STARTERON, true)
            loop = startLoop(id)
            P.runProcedureLoop(1)
            P.runProcedureLoop(1)
            P.runProcedureLoop(1)
            P.runProcedureLoop(1)
            assert(#commands == 0 and loop.currentStepName == "set_apu_gen",
                "already running APU survives reload without fresh START evidence")
            assert(occurrences("A P U Running Up") == 0 and P.takeApuStartReadback() == nil,
                "already ready APU does not replay startup states")
        end
    end
end
assert(count == 4, "all four production start sequences covered")

reset(true, def.STARTERON)
local engineStart = P.proceduretable[def.ENGINESTARTPROCEDURE]
assert(engineStart.steps.select_start_air_source.branch({}) == "set_apu_fuel_pump_on",
    "engine start cannot misclassify ON-only as an APU already starting")
helpers.command_once(down)
assert(engineStart.steps.select_start_air_source.branch({}) == "wait_apu_spoolup",
    "engine start reuses observed START evidence")

reset(true, def.STARTERON)
refs.apu_n1 = 45
helpers.command_once(down)
P.updateApuStartState()
refs.apu_n1 = 44
local status, runningUp = P.apurunning()
assert(status == def.APUSTARTED and not runningUp, "residual rotation without acceleration is not a new run-up")
refs.apu_n1 = 46
status, runningUp = P.apurunning()
assert(runningUp and P.takeApuRunupConfirmation() == "A P U Running Up", "new RPM increase proves restart")
refs.starter = def.STARTEROFF
status, runningUp = P.apurunning()
assert(status == def.APUOFF and not runningUp and P.takeApuRunupConfirmation() == nil,
    "OFF resets physical run-up and announcement latch")

reset(true, def.STARTERON)
P.apun1percent = nil
helpers.command_once(down)
local loop = startLoop(def.APUSTARTUPPROCEDURE)
P.runProcedureLoop(1)
P.runProcedureLoop(1)
P.runProcedureLoop(1)
assert(loop.currentStepName == "wait_apu_spoolup" and occurrences("A P U Running Up") == 0,
    "missing RPM data does not invent physical run-up")
refs.offbus = def.ON
P.runProcedureLoop(1)
P.runProcedureLoop(1)
assert(loop.currentStepName == "set_apu_gen" and occurrences("A P U Available") == 1,
    "readiness still progresses if RPM data is unavailable")
P.apun1percent = "apu_n1"

reset(true, def.STARTERON)
helpers.command_once(down)
VR.run(P)
assert(messages[#messages] == "A P U Started", "real readback adapter consumes short-pulse event")
local before = #messages
VR.run(P)
assert(#messages == before, "real readback adapter does not repeat start")
refs.starter = def.STARTEROFF
P.updateApuStartState()
VR.run(P)
assert(messages[#messages] == "A P U Shutting Down" and not P.apuStartRequested(), "OFF resets START evidence")
helpers.command_once(down)
VR.run(P)
assert(messages[#messages] == "A P U Shutting Down", "restart ON alone stays quiet")
helpers.command_once(down)
VR.run(P)
assert(messages[#messages] == "A P U Started", "a new START/release has its own readback")

reset(true, def.STARTERON)
P.configvalues[def.CONFIGVOICEREADBACK] = def.OFF
helpers.command_once(down)
assert(P.apuStartRequested() and P.takeApuStartReadback() == nil,
    "advice START tracking remains active with command readback disabled")
P.configvalues[def.CONFIGVOICEREADBACK] = def.ON
assert(P.takeApuStartReadback() == nil, "enabling readback does not replay an old start")

reset(true, def.STARTERON)
refs.starter = def.STARTERPRESSED
P.updateApuStartState()
refs.starter = def.STARTERON
assert(P.apuStartRequested(), "sampled direct-selector START/release also works")
assert(hookCount == 1, "reset and rebind do not duplicate command hooks")

reset(false, def.STARTERON)
refs.bus1, refs.bus2, refs.source1, refs.source2 = def.ON, def.ON, def.OFF, def.OFF
assert(P.apurunning() == def.APUONBUS, "existing APU-on-bus authority is unchanged")

-- Exercise the real queue's voice-enable gate, not just generated messages.
for _, adviceOnly in ipairs({ false, true }) do
    for _, readback in ipairs({ def.OFF, def.ON }) do
        reset(adviceOnly)
        P.configvalues[def.CONFIGVOICEREADBACK] = readback
        loop = startLoop(def.APUSTARTUPPROCEDURE)
        if adviceOnly then
            P.runProcedureLoop(1)
            helpers.command_once(down)
            helpers.command_once(down)
        else
            P.runProcedureLoop(1)
            P.runProcedureLoop(1)
        end
        VR.run(P)
        P.runProcedureLoop(1)
        P.runProcedureLoop(1)
        observeRunup(loop)
        local spoken = {}
        helpers.speak = function(text) spoken[#spoken + 1] = text end
        P.commandtable = {}
        for _, text in ipairs(messages) do P.commandtable[#P.commandtable + 1] = { def.TEXT, text } end
        while #P.commandtable > 0 do P.commandtableloop() end
        local voiceEnabled = adviceOnly or readback == def.ON
        local saidStarted, saidRunup, saidAvailable = false, false, false
        for _, text in ipairs(spoken) do
            if text == "A P U Started" then saidStarted = true end
            if text == "A P U Running Up" then saidRunup = true end
            if text == "A P U Available" then saidAvailable = true end
        end
        assert(saidStarted == (readback == def.ON), "Started obeys Command Readback")
        assert(saidRunup == voiceEnabled and saidAvailable == voiceEnabled,
            "Auto/Advice status speech obeys the existing voice gate")
        if not voiceEnabled then assert(#spoken == 0, "silent Auto mode stays silent") end
    end
end
print("PASS: four APU procedures, Auto/Advice, central status, physical run-up, readiness, transient START, restart and reload")
