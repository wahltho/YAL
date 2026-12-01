package.path = "data/modules/Custom Module/?.lua;" .. package.path
sasl = setmetatable({
    appendMenuItem = function() return 1 end, createMenu = function() return 1 end,
    createCommand = function() return 1 end, registerCommandHandler = function() end,
    getOS = function() return "Linux" end, getProjectName = function() return "YAL" end,
    getXPVersion = function() return 12000 end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    readConfig = function() return {} end, gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
PLUGINS_MENU_ID = 1
package.preload.ffi = function()
    return { os = "OSX", load = function() return {} end, cdef = function() end }
end
function globalProperty(ref) return ref end
local refs, writes, snapshot, navdata, speechMode = {}, {}, nil, nil, "compat"
function get(ref) return refs[ref] end
function isProperty(ref) return ref ~= nil and refs[ref] ~= nil end
function set(ref, value)
    assert(ref, "must not write a missing dataref")
    writes[#writes + 1] = { ref, value }
    refs[ref] = value
end
local realHelpers = require("helpers")
helpers = {
    logInfoTS = function() end, logDebugTS = function() end,
    resolveApproachGuidanceCapabilities = realHelpers.resolveApproachGuidanceCapabilities,
    normalizeRawSelectedApproachId = realHelpers.normalizeRawSelectedApproachId,
    mmrCopyActToStby = realHelpers.mmrCopyActToStby,
    formatILSFrequency = realHelpers.formatILSFrequency,
    formatRunwayDesignator = realHelpers.formatRunwayDesignator,
    headingdiff = realHelpers.headingdiff,
    conditionalSpeakStringMode = function() return speechMode end,
    clearSpeakStringSink = function() return true end,
    tableToStringOrValue = tostring, findApproachDME = function() return nil end,
    command_once = function(command) error("IAN preparation must not issue APP or other commands: " .. command) end,
    addspaces = function(value) return tostring(value) end,
    spellNato = function(value) return value end,
    roundnumber = function(value) return math.floor(value + 0.5) end
}
package.loaded.helpers = helpers
package.loaded.refdata = {
    getApproachRefForContext = function() return snapshot, navdata, "accepted" end,
    isApproachRefCourseOnlyNonPrecision = function() return false end
}
local def = require("definitions")
local yal = require("yal")
local proceduredata = require("proceduredata")
yal.configvalues = {}
require("conditional_speech").attach(yal, def, helpers, { appSettings = yal.configvalues })
local fields = {
    mmrinstalled = "mmr", lpvinstalled = "lpv", iannotinstalled = "ianOff", fmsilsdisable = "ilsOff",
    nav1freq = "nav1", nav1stdbyfreq = "nav1Standby", nav2freq = "nav2", nav2stdbyfreq = "nav2Standby",
    mmrcptactmode = "captMode", mmrcptactvalue = "captValue", mmrcptstdbymode = "captStandbyMode",
    mmrcptstbyvalue = "captStandby", mmrcptilsstbyvalue = "captIlsStandby",
    mmrcptglsstbyvalue = "captGlsStandby", mmrcptvorstbyvalue = "captVorStandby",
    mmrfoactmode = "foMode", mmrfoactvalue = "foValue", mmrfostdbymode = "foStandbyMode",
    mmrfostbyvalue = "foStandby", mmrfoilsstbyvalue = "foIlsStandby",
    mmrfoglsstbyvalue = "foGlsStandby", mmrfovorstbyvalue = "foVorStandby",
    desicao = "arrival", desrwy = "runway", fmsselectedapp = "app",
    ianinfo = "ianInfo", faccrs = "facCourse", factrk = "facTrack",
    mcppilotcourse = "captCourse", mcpcopilotcourse = "foCourse",
    airgroundsensor = "ground", battery = "battery", totalflighttimesec = "time",
    ProcSetStatusarraydr = "status"
}
for name, ref in pairs(fields) do yal[name] = ref end
yal.procedurelooptemplate = {
    stepindex = 0, steprepeat = false, procedureabort = false, procedureskipped = false,
    procedureskipstep = false, setonabort = false, procedurenotpossible = false,
    triggeredmanually = false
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
yal.saveLoopState = function() end
yal.isArrivalBelow2500Gate = function() return false end

local function fixture(advice, mmr, api)
    yal.conditionalSpeech:clear()
    refs = {
        mmr = mmr and def.ON or def.OFF, lpv = def.ON, ianOff = def.OFF, ilsOff = def.OFF,
        nav1 = 11030, nav2 = 10990, captMode = def.MMRILS, captValue = 11030,
        foMode = def.MMRILS, foValue = 10990, ground = def.OFF, battery = def.ON, time = 0,
        arrival = "TEST", runway = "09", app = "R09", captCourse = 0, foCourse = 180,
        ianInfo = 1, facCourse = 90, facTrack = 90
    }
    writes, speechMode = {}, mmr and "managed" or "compat"
    navdata = {
        [def.DESTICAO] = "TEST", [def.DESTRWY] = "09", [def.DESTNAVTYPE] = def.NAVTYPERNAV,
        [def.DESTNAVID] = "R09", [def.DESTDMEFREQ] = 0,
        _source = api and "zibo_approach_ref_api" or "legacy"
    }
    snapshot = {
        selected = true, nav_valid = true, nav_type = def.NAVTYPERNAV, procedure_id = "R09",
        procedure_type = "RNAV", airport = "TEST", runway = "09", course_valid = true, course_deg = 90,
        procedure_class_valid = true, ian_eligible = true, rnp_ar = false
    }
    yal.commandtable, yal.navdatatable = {}, {}
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = advice and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = advice and def.ON or def.OFF
    yal.configvalues[def.CONFIGVOICEREADBACK] = def.ON
    yal.configvalues[def.CONFIGVIEWCHANGES] = def.OFF
    yal.flightstate = def.FLIGHTSTATEAPPROACH
    assert(proceduredata.fillProcedureTable())
    yal.loopStateTables = {}
    for i = 1, 3 do
        local loop = { lock = def.NOPROCEDURE }
        yal.resetLoopState(loop)
        yal.loopStateTables[i], yal["procedureloop" .. i] = loop, loop
    end
    local proc = yal.proceduretable[def.SETILSPROCEDURE]
    local loop = yal.loopStateTables[proc.loop]
    loop.lock, loop.stepindex, loop.currentStepName = def.SETILSPROCEDURE, 1, "prepare_capt_ian_source"
    if api then
        assert(proc.steps.find_navdata.branch(loop) == "announce_approach_type")
    else
        loop.ianPreparationSelectionKey = yal.getApproachPreparationSelectionKey()
        loop.apiNavdata = navdata
    end
    return loop, proc.steps, proc.loop
end

for _, api in ipairs({ false, true }) do
    for _, mmr in ipairs({ false, true }) do
        for _, advice in ipairs({ false, true }) do
            local loop, steps, index = fixture(advice, mmr, api)
            assert(steps.view_main_panel.nextStep == "prepare_capt_ian_source")
            for _, item in ipairs({ { "capt", 1 }, { "fo", 2 } }) do
                local prefix, side = item[1], item[2]
                local name = "prepare_" .. prefix .. "_ian_source"
                assert(loop.currentStepName == name and not steps[name].skipIf(loop),
                    tostring(api) .. "/" .. tostring(mmr) .. "/" .. tostring(advice)
                        .. " expected " .. name .. " got " .. tostring(loop.currentStepName))
                yal.runProcedureLoop(index)
                if advice then
                    assert(#writes == 0, "Voice Advice must never move a NAV/MMR setting")
                    local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, name, "advice")
                    local record = assert(yal.conditionalSpeech.records[key], "IAN advice must be procedure-owned")
                    assert(steps[name].advice(loop):find("108,00", 1, true))
                    refs["nav" .. side] = 10800
                    refs[prefix .. "Mode"], refs[prefix .. "Value"] = def.MMRVOR, 10800
                    yal.refreshConditionalSpeech()
                    assert(not yal.conditionalSpeech:valid(record), "manual preparation withdraws old advice")
                    yal.runProcedureLoop(index)
                elseif loop.currentStepName == name then
                    yal.runProcedureLoop(index)
                end
                assert(steps[name].check(loop) and refs["nav" .. side] == 10800)
                if not advice then
                    assert(refs["nav" .. side .. "Standby"] == (side == 1 and 11030 or 10990))
                    if mmr then
                        assert(refs[prefix .. "Mode"] == def.MMRVOR and refs[prefix .. "Value"] == 10800)
                        local oldFrequency = side == 1 and 11030 or 10990
                        assert(refs[prefix .. "StandbyMode"] == def.MMRILS)
                        for digit, value in ipairs(realHelpers.mmrBuildDigits(oldFrequency)) do
                            assert(refs[prefix .. "IlsStandby"][digit] == value)
                        end
                    else
                        assert(refs[prefix .. "Mode"] == def.MMRILS,
                            "without MMR only the actual NAV frequency must be changed")
                    end
                end
                writes = {}
            end
            assert(loop.currentStepName == "set_capt_course" and refs.foCourse == 180)
            assert(refs.ilsOff == def.OFF, "preparation must not change FMC ILS-disable")
        end
    end
end

-- Preserve real VOR monitoring, including the supporting VOR already tuned on NAV2.
for _, oldMode in ipairs({ def.MMRVOR, def.MMRGLS, def.MMRLPV }) do
    local loop, steps = fixture(false, true, true)
    refs.captMode, refs.captValue, refs.nav1 = oldMode, oldMode == def.MMRVOR and 11320 or 69404, 11320
    refs.foMode, refs.foValue, refs.nav2 = def.MMRVOR, 11480, 11480
    steps.prepare_capt_ian_source.action(loop)
    steps.prepare_fo_ian_source.action(loop)
    assert(refs.nav1 == 11320 and refs.nav2 == 11480 and refs.foValue == 11480)
    assert(refs.captMode == def.MMRVOR and refs.captValue == 11320)
    assert(refs.nav1Standby == nil and refs.nav2Standby == nil)
    if oldMode == def.MMRVOR then
        assert(#writes == 0, "already prepared sources are not written again")
    else
        assert(refs.captStandbyMode == oldMode and refs.captGlsStandby[1] == 4,
            "old GLS/LPV channel survives in MMR standby")
    end
end

-- Non-MMR radios use the same LOC/VOR channel split as upstream vor_or_ils().
for _, item in ipairs({
    { 10800, true }, { 10805, true }, { 10810, false }, { 10815, false },
    { 10930, false }, { 11180, true }, { 11195, false }, { 11200, true }, { 11795, true }
}) do
    fixture(false, false, false)
    refs.nav1 = item[1]
    local tune = yal.getIanReceiverPreparation(def.MMRCAPTAIN)
    assert(tune.ready == item[2] and tune.frequency == (item[2] and item[1] or 10800))
end

-- An explicit FMC ILS-disable selection is already a supported IAN source path.
for _, mmr in ipairs({ false, true }) do
    local loop, steps = fixture(false, mmr, true)
    refs.ilsOff = def.ON
    for _, name in ipairs({ "prepare_capt_ian_source", "prepare_fo_ian_source" }) do
        assert(steps[name].check(loop))
        steps[name].action(loop)
        assert(steps[name].advice(loop) == false)
    end
    assert(#writes == 0 and refs.nav1 == 11030 and refs.nav2 == 10990)
end

-- API course-only RNAV must reach preparation even before runtime FAC can appear.
local loop, steps = fixture(false, true, true)
snapshot.nav_valid, snapshot.course_valid = false, true
navdata = nil
refs.ianInfo, refs.facCourse, refs.facTrack = 0, 0, 0
assert(steps.find_navdata.branch(loop) == "announce_no_approach")
assert(steps.finish_approach_course_only.branch(loop) == "view_main_panel")
assert(not steps.prepare_capt_ian_source.skipIf(loop))
assert(not steps.set_capt_course.skipIf(loop))
assert(steps.set_fo_course.skipIf(loop), "RNAV still leaves Copilot Course alone")
steps.set_capt_course.action(loop)
assert(refs.captCourse == 90)

-- Other source families, RNP AR, unavailable IAN and invalid course data stay untouched.
for _, kind in ipairs({ def.NAVTYPEILS, def.NAVTYPELOC, def.NAVTYPELDA, def.NAVTYPEIGS,
    def.NAVTYPEGLS, def.NAVTYPELPV }) do
    loop, steps = fixture(false, true, true)
    snapshot.nav_type, navdata[def.DESTNAVTYPE], navdata[def.DESTFREQ] = kind, kind, 11030
    for _, name in ipairs({ "prepare_capt_ian_source", "prepare_fo_ian_source" }) do
        assert(steps[name].skipIf(loop), kind .. " must not be reconfigured as IAN")
        steps[name].action(loop)
    end
    assert(#writes == 0)
end
for _, variant in ipairs({ "rnp_ar", "ian_not_installed", "course_invalid", "lp", "no_runtime_legacy" }) do
    loop, steps = fixture(false, true, variant ~= "no_runtime_legacy")
    if variant == "rnp_ar" then snapshot.rnp_ar, snapshot.ian_eligible = true, false end
    if variant == "ian_not_installed" then refs.ianOff = def.ON end
    if variant == "course_invalid" then snapshot.course_valid = false end
    if variant == "lp" then navdata.isLateralOnly = true; navdata.lateralOnly = true; navdata._resolvedNavKind = "LP" end
    if variant == "no_runtime_legacy" then refs.ianInfo, refs.facCourse, refs.facTrack = 0, 0, 0 end
    assert(steps.prepare_capt_ian_source.skipIf(loop), variant .. " must not request source changes")
    steps.prepare_capt_ian_source.action(loop)
    steps.prepare_fo_ian_source.action(loop)
    assert(#writes == 0)
end

-- Procedure-owned advice must be cancelled on context changes and Skip/Abort.
for _, change in ipairs({ "app", "arrival", "runway", "ianOff", "abortprocedure", "skipprocedure", "skipprocedurestep" }) do
    local index
    loop, steps, index = fixture(true, true, true)
    yal.runProcedureLoop(index)
    local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, loop.currentStepName, "advice")
    local record = assert(yal.conditionalSpeech.records[key])
    if change == "app" or change == "arrival" or change == "runway" then
        refs[change] = "CHANGED"
        yal.refreshConditionalSpeech()
        steps.prepare_capt_ian_source.action(loop)
    elseif change == "ianOff" then
        refs.ianOff = def.ON
        yal.refreshConditionalSpeech()
    else
        yal[change]()
        yal.runProcedureLoop(index)
    end
    assert(not yal.conditionalSpeech:valid(record), change .. " withdraws stale IAN advice")
    for _, write in ipairs(writes) do
        assert(write[1] == "status", change .. " cannot dispatch automatic tuning in Advice mode")
    end
end

-- Missing and invalid data must not accidentally use the other receiver.
loop, steps = fixture(false, true, true)
refs.nav1 = nil
assert(steps.prepare_capt_ian_source.skipIf(loop))
steps.prepare_capt_ian_source.action(loop)
assert(#writes == 0 and refs.nav2 == 10990)
for _, invalid in ipairs({ 0, 0 / 0, math.huge, 11796 }) do
    refs.nav1 = invalid
    assert(yal.getIanReceiverPreparation(def.MMRCAPTAIN) == nil)
end
assert(yal.getIanReceiverPreparation(99) == nil)

loop, steps = fixture(false, true, true)
refs.captMode, refs.captValue = def.MMRVOR, 11320
steps.prepare_capt_ian_source.action(loop)
assert(refs.nav1 == 11320 and refs.nav1Standby == 11030 and refs.captStandby == nil,
    "repairing a stale sim NAV mirror must preserve the already selected MMR VOR")

print("test_ian_preparation: all checks passed")
