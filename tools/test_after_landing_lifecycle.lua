package.path = "data/modules/Custom Module/?.lua;" .. package.path

sasl = setmetatable({
    appendMenuItem = function() return 1 end,
    createMenu = function() return 1 end,
    createCommand = function() return 1 end,
    registerCommandHandler = function() end,
    appendMenuSeparator = function() end,
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    readConfig = function() return {} end,
    writeConfig = function() return true end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
PLUGINS_MENU_ID = 1

local refs, messages = {}, {}
function get(ref) return refs[ref] end
function set(ref, value, index)
    if index then
        refs[ref] = refs[ref] or {}
        refs[ref][index] = value
    else
        refs[ref] = value
    end
end
helpers = {
    logInfoTS = function() end,
    isParkingBrakeSet = function() return false end,
    roundnumber = function(value) return math.floor(value + 0.5) end,
    tableToStringOrValue = function(value) return tostring(value) end
}
package.loaded.helpers = helpers
local def = require("definitions")
local yal = require("yal")
local proceduredata = require("proceduredata")

yal.airgroundsensor, yal.battery, yal.flightstatedr = "ground", "battery", "state"
yal.groundspeed, yal.positionlights, yal.taxilight = "speed", "position", "taxi"
yal.fmsflightphase, yal.vnavtoddist = "phase", "tod"
yal.ProcSetStatusarraydr = "status"
yal.procedurelooptemplate = {
    stepindex = 0, steprepeat = false, procedureabort = false,
    procedureskipped = false, procedureskipstep = false, setonabort = false,
    procedurenotpossible = false, triggeredmanually = false
}
yal.loopenginekeys = {}
for _, key in ipairs({
    "lock", "speechEpoch", "stepindex", "steprepeat", "procedureabort", "procedureskipped",
    "procedureskipstep", "setonabort", "procedurenotpossible", "triggeredmanually",
    "lastActiveTime", "currentStepName", "lastStepName", "triggeredat", "skipConfirmForStep",
    "adviceQueuedForStep", "adviceRepeatKey", "adviceRepeatCount", "adviceRepeatSpoken",
    "stepOnceRequested", "stepOnceTargetStep", "parentLoopIndex", "parentProcId",
    "debugPaused", "debugStepOnce", "debugBreakpoints", "debugHistory"
}) do yal.loopenginekeys[key] = true end
-- Stub simulator persistence/speech only; keep the procedure control functions real.
yal.saveLoopState = function() end
yal.updateAutoUnicomArrivalContext = function() end
yal.getProcedureSpeechOwner = function() end
yal.clearProcedureQueuedSpeech = function() end
yal.refreshConditionalSpeech = function() end
yal.procedureSpeechKey = function(id, step, kind) return id .. ":" .. step .. ":" .. kind end
yal.commandtableentry = function(_, text) messages[#messages + 1] = text end
yal.enginesrunning = function() return true end
yal.isAutoUnicomGoAroundActive = function() return false end
local offRunway = false
yal.aircraftonrwy = function() return offRunway end -- Existing helper is inverted for arrival.

local function reset(advice)
    assert(proceduredata.fillProcedureTable())
    refs = {
        ground = def.ON, battery = def.ON, speed = 25,
        position = def.POSLIGHTSSTEADY, taxi = def.OFF,
        phase = def.FMSFLIGHTPHASE_APPROACH, tod = -1,
        state = def.FLIGHTSTATEAPPROACH
    }
    messages, offRunway = {}, false
    yal.configvalues = {
        [def.CONFIGAUTOFUNCTIONS] = advice and def.OFF or def.ON,
        [def.CONFIGVOICEADVICEONLY] = advice and def.ON or def.OFF,
        [def.CONFIGVIEWCHANGES] = def.OFF
    }
    yal.flightstate, yal.isReloadWithinSession = def.FLIGHTSTATEAPPROACH, false
    yal.staleDescentRestorePending, yal.forceImmediateCycle = false, false
    yal.loopStateTables = { { lock = def.NOPROCEDURE } }
    yal.resetLoopState(yal.loopStateTables[1])
    return yal.loopStateTables[1], yal.proceduretable[def.AFTERLANDINGPROCEDURE]
end

local function running()
    return yal.loopStateTables[1].lock == def.AFTERLANDINGPROCEDURE
end

local function stop(command)
    yal.runProcedureLoop(1)
    yal[command]()
    assert(yal.forceImmediateCycle, "Abort/Skip must retain immediate-cycle handling")
    yal.runProcedureLoop(1)
    assert(not running(), "Abort/Skip releases the real procedure loop")
    assert(yal.flightstate == def.FLIGHTSTATETAXITOGATE,
        "stopping After Landing must not roll back Anti-Ice/Auto-Unicom flight state")
end

for _, advice in ipairs({ false, true }) do
    -- A Steady selection cannot start After Landing in a fast rollout.
    for _, speed in ipairs({ 45, 80, 130 }) do
        local loop = reset(advice)
        refs.speed = speed
        yal.autofunctions()
        assert(not running() and loop.stepindex == 0 and yal.flightstate == def.FLIGHTSTATEAPPROACH,
            "Steady must not bypass the strict 45-knot boundary")
        assert(yal.isAntiIceSpeechQuiet(), "rejected early starts retain landing quiet")
    end

    -- Retain all existing low-speed trigger alternatives, including runway-vacate geometry.
    for _, trigger in ipairs({ "steady", "vacated", "stopped" }) do
        reset(advice)
        refs.speed, refs.position = 44.9, def.POSLIGHTSSTROBE
        if trigger == "steady" then refs.position = def.POSLIGHTSSTEADY end
        if trigger == "vacated" then offRunway = true end
        if trigger == "stopped" then refs.speed = 0 end
        yal.autofunctions()
        assert(running() and yal.flightstate == def.FLIGHTSTATETAXITOGATE,
            "existing low-speed " .. trigger .. " trigger remains available")
        assert(not yal.isAntiIceSpeechQuiet(), "accepted start releases existing landing quiet")
    end
    reset(advice)
    refs.position = def.POSLIGHTSSTROBE
    yal.autofunctions()
    assert(not running(), "moving on runway without Steady still waits")

    -- Run the real Abort and loop cleanup before retrying automatically or manually.
    for _, manual in ipairs({ false, true }) do
        local loop, proc = reset(advice)
        yal.autofunctions()
        assert(running())
        stop("abortprocedure")
        assert(not proc.set and not loop.setonabort, "Abort remains repeatable, unlike Skip")
        local epoch = loop.speechEpoch
        refs.speed = 80
        yal.autofunctions()
        assert(not running(), "a fast rollout cannot immediately auto-restart an aborted run")
        refs.speed = 25
        if manual then
            assert(yal.afterlanding(), "manual After Landing accepts TAXITOGATE after Abort")
        else
            yal.autofunctions()
        end
        assert(running() and loop.speechEpoch > epoch,
            "a fresh real procedure run starts after Abort in TAXITOGATE")
        yal.runProcedureLoop(1)
        assert(loop.currentStepName == "view_overhead" and not proc.set,
            "retry executes the actual first step, not stale aborted state")
    end

    for _, outcome in ipairs({ "skip", "complete" }) do
        local loop, proc = reset(advice)
        yal.autofunctions()
        if outcome == "skip" then
            stop("skipprocedure")
        else
            yal.runProcedureLoop(1)
            -- Enter the real completion branch after the last step.
            loop.currentStepName = nil
            yal.runProcedureLoop(1)
        end
        assert(proc.set and not running(), outcome .. " keeps the completed status")
        local epoch = loop.speechEpoch
        yal.autofunctions()
        assert(not running() and loop.speechEpoch == epoch,
            outcome .. " must never auto-restart on the still-active trigger")
    end

    for _, state in ipairs({ def.FLIGHTSTATEPREFLIGHT, def.FLIGHTSTATECRUISE, def.FLIGHTSTATESHUTDOWN }) do
        reset(advice)
        yal.flightstate = state
        assert(not yal.afterlanding() and not running(), "unrelated flight states remain rejected")
    end
    reset(advice)
    refs.ground = def.OFF
    assert(not yal.afterlanding() and not running(), "manual retry remains ground-only")
    local loop = reset(advice)
    loop.lock = def.RADIOALTITUDEB1000PROCEDURE
    yal.autofunctions()
    assert(loop.lock == def.RADIOALTITUDEB1000PROCEDURE
        and yal.flightstate == def.FLIGHTSTATEAPPROACH, "busy loop retains ownership and flight state")
end

print("test_after_landing_lifecycle: all checks passed")
