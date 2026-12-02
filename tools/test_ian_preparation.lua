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
    vhfnavsource = "vhfSource", apcmdastat = "cmdA", apcmdbstat = "cmdB",
    apmastercaptstat = "masterCaptain", apmasterfostat = "masterFo",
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
        ianInfo = 1, facCourse = 90, facTrack = 90,
        vhfSource = 0, cmdA = def.ON, cmdB = def.OFF, masterCaptain = def.ON, masterFo = def.OFF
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
    loop.lock, loop.stepindex, loop.currentStepName = def.SETILSPROCEDURE, 1, "prepare_ian_source"
    if api then
        assert(proc.steps.find_navdata.branch(loop) == "announce_approach_type")
    else
        loop.ianPreparationSelectionKey = yal.getApproachPreparationSelectionKey()
        loop.apiNavdata = navdata
    end
    return loop, proc.steps, proc.loop
end

local routingCases = {
    { source = 0, cmdA = 1, cmdB = 0, captain = 1, fo = 0, side = 1 },
    { source = 0, cmdA = 0, cmdB = 1, captain = 0, fo = 1, side = 2 },
    { source = 0, cmdA = 0, cmdB = 0, captain = 1, fo = 0, side = 1 },
    { source = 0, cmdA = 0, cmdB = 0, captain = 0, fo = 1, side = 2 },
    { source = 0, cmdA = 0, cmdB = 0, captain = 0, fo = 0, side = 1 },
    { source = -1, cmdA = 0, cmdB = 1, captain = 0, fo = 1, side = 1 },
    { source = 1, cmdA = 1, cmdB = 0, captain = 1, fo = 0, side = 2 }
}
for _, api in ipairs({ false, true }) do
    for _, mmr in ipairs({ false, true }) do
        for _, advice in ipairs({ false, true }) do
            for _, route in ipairs(routingCases) do
                local loop, steps, index = fixture(advice, mmr, api)
                refs.vhfSource, refs.cmdA, refs.cmdB = route.source, route.cmdA, route.cmdB
                refs.masterCaptain, refs.masterFo = route.captain, route.fo
                local side = route.side
                local prefix, other = side == 1 and "capt" or "fo", side == 1 and "fo" or "capt"
                local otherSide = side == 1 and 2 or 1
                local name = "prepare_ian_source"
                assert(yal.getIanRelevantReceiver() == side, "use actual CMD/FD and VHF routing")
                assert(yal.getIanReceiverPreparation(otherSide) == nil)
                assert(steps.view_main_panel.nextStep == name)
                assert(loop.currentStepName == name and not steps[name].skipIf(loop))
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
                for _ = 1, 4 do
                    if loop.currentStepName ~= "set_capt_course" then yal.runProcedureLoop(index) end
                end
                assert(loop.currentStepName == "set_capt_course" and refs.foCourse == 180)
                assert(refs["nav" .. otherSide] == (otherSide == 1 and 11030 or 10990)
                    and refs[other .. "Mode"] == def.MMRILS
                    and refs[other .. "Value"] == (otherSide == 1 and 11030 or 10990),
                    "IAN preparation must leave the other receiver's active state unchanged")
                assert(refs[other .. "StandbyMode"] == nil and refs["nav" .. otherSide .. "Standby"] == nil,
                    "the other receiver's standby must also remain unchanged")
                assert(refs.ilsOff == def.OFF, "preparation must not change FMC ILS-disable")
            end
        end
    end
end

-- Re-evaluate the same step when CMD/FD or physical VHF routing changes.
for _, api in ipairs({ false, true }) do
    for _, mmr in ipairs({ false, true }) do
        for _, advice in ipairs({ false, true }) do
            for _, routing in ipairs({ "vhf", "cmd", "fd" }) do
                for _, firstSide in ipairs({ 1, 2 }) do
                    local loop, steps, index = fixture(advice, mmr, api)
                    local function selectSide(side)
                        refs.vhfSource = routing == "vhf" and (side == 1 and -1 or 1) or 0
                        refs.cmdA = routing ~= "fd" and side == 1 and def.ON or def.OFF
                        refs.cmdB = routing ~= "fd" and side == 2 and def.ON or def.OFF
                        refs.masterCaptain = side == 1 and def.ON or def.OFF
                        refs.masterFo = side == 2 and def.ON or def.OFF
                    end
                    selectSide(firstSide)
                    local name = "prepare_ian_source"
                    local secondSide = firstSide == 1 and 2 or 1
                    assert(loop.currentStepName == name)
                    local record
                    if advice then
                        yal.runProcedureLoop(index)
                        local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, name, "advice")
                        record = assert(yal.conditionalSpeech.records[key])
                    end
                    selectSide(secondSide)
                    yal.refreshConditionalSpeech()
                    if record then
                        assert(not yal.conditionalSpeech:valid(record), "routing changes cancel stale receiver advice")
                    end
                    yal.prepareIanReceiver(firstSide)
                    assert(#writes == 0, "an old receiver action must recheck relevance before writing")
                    assert(loop.currentStepName == name, "rerouting must work within the existing step")
                    yal.runProcedureLoop(index)
                    if advice then
                        local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, name, "advice")
                        local current = assert(yal.conditionalSpeech.records[key])
                        assert(yal.conditionalSpeech:valid(current), "new receiver advice must remain valid")
                        assert(steps[name].advice(loop):find(secondSide == 1 and "Captain" or "Copilot", 1, true))
                        assert(#writes == 0)
                    else
                        assert(refs["nav" .. secondSide] == 10800)
                    end
                    assert(refs["nav" .. firstSide] == (firstSide == 1 and 11030 or 10990),
                        "routing change must not alter the previous receiver")
                    assert(refs[(firstSide == 1 and "capt" or "fo") .. "Mode"] == def.MMRILS)
                    assert(refs["nav" .. firstSide .. "Standby"] == nil)
                end
            end
        end
    end
end

-- Both saved physical step IDs resume at the single current-receiver check.
for _, advice in ipairs({ false, true }) do
    for _, oldName in ipairs({ "prepare_capt_ian_source", "prepare_fo_ian_source" }) do
        local loop, steps, index = fixture(advice, true, true)
        loop.currentStepName = oldName
        refs.vhfSource = 1
        yal.runProcedureLoop(index)
        assert(loop.currentStepName == "prepare_ian_source" and #writes == 0)
        yal.runProcedureLoop(index)
        if advice then
            assert(#writes == 0)
            local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, "prepare_ian_source", "advice")
            assert(yal.conditionalSpeech.records[key])
        else
            assert(refs.nav2 == 10800)
        end
        assert(refs.nav1 == 11030 and refs.captStandbyMode == nil)
    end
end

-- Skip Step must advance, not return to a still-unprepared receiver.
for _, advice in ipairs({ false, true }) do
    for _, side in ipairs({ 1, 2 }) do
        for _, name in ipairs({ "prepare_ian_source", "prepare_capt_ian_source", "prepare_fo_ian_source" }) do
            local loop, steps, index = fixture(advice, true, true)
            refs.vhfSource = side == 1 and -1 or 1
            loop.currentStepName, loop.lastActiveTime = name, 1
            local record
            if advice and name == "prepare_ian_source" then
                yal.runProcedureLoop(index)
                local key = yal.procedureSpeechKey(def.SETILSPROCEDURE, name, "advice")
                record = assert(yal.conditionalSpeech.records[key])
            end
            yal.skipprocedurestep()
            yal.runProcedureLoop(index)
            assert(loop.currentStepName == "set_capt_course", "explicit Skip Step must be honored")
            if record then assert(not yal.conditionalSpeech:valid(record)) end
            assert(#writes == 0 and refs.nav1 == 11030 and refs.nav2 == 10990)
        end
    end
end

-- Preserve real VOR monitoring, including the supporting VOR already tuned on NAV2.
for _, oldMode in ipairs({ def.MMRVOR, def.MMRGLS, def.MMRLPV }) do
    local loop, steps = fixture(false, true, true)
    refs.captMode, refs.captValue, refs.nav1 = oldMode, oldMode == def.MMRVOR and 11320 or 69404, 11320
    refs.foMode, refs.foValue, refs.nav2 = def.MMRVOR, 11480, 11480
    steps.prepare_ian_source.action(loop)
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

-- A supporting VOR on the non-selected receiver is never moved by IAN preparation.
for _, side in ipairs({ 1, 2 }) do
    local loop, steps = fixture(false, true, true)
    refs.vhfSource = side == 1 and -1 or 1
    local otherSide = side == 1 and 2 or 1
    local other = otherSide == 1 and "capt" or "fo"
    refs["nav" .. otherSide], refs[other .. "Mode"], refs[other .. "Value"] = 11480, def.MMRVOR, 11480
    steps.prepare_ian_source.action(loop)
    assert(refs["nav" .. side] == 10800 and refs["nav" .. otherSide] == 11480)
    assert(refs[other .. "Mode"] == def.MMRVOR and refs[other .. "Value"] == 11480)
    assert(refs[other .. "StandbyMode"] == nil and refs["nav" .. otherSide .. "Standby"] == nil)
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
    assert(steps.prepare_ian_source.check(loop))
    steps.prepare_ian_source.action(loop)
    assert(steps.prepare_ian_source.advice(loop) == false)
    assert(#writes == 0 and refs.nav1 == 11030 and refs.nav2 == 10990)
end

-- API course-only RNAV must reach preparation even before runtime FAC can appear.
local loop, steps = fixture(false, true, true)
snapshot.nav_valid, snapshot.course_valid = false, true
navdata = nil
refs.ianInfo, refs.facCourse, refs.facTrack = 0, 0, 0
assert(steps.find_navdata.branch(loop) == "announce_no_approach")
assert(steps.finish_approach_course_only.branch(loop) == "view_main_panel")
assert(not steps.prepare_ian_source.skipIf(loop))
assert(not steps.set_capt_course.skipIf(loop))
assert(steps.set_fo_course.skipIf(loop), "RNAV still leaves Copilot Course alone")
steps.set_capt_course.action(loop)
assert(refs.captCourse == 90)

-- Other source families, RNP AR, unavailable IAN and invalid course data stay untouched.
for _, kind in ipairs({ def.NAVTYPEILS, def.NAVTYPELOC, def.NAVTYPELDA, def.NAVTYPEIGS,
    def.NAVTYPEGLS, def.NAVTYPELPV }) do
    loop, steps = fixture(false, true, true)
    snapshot.nav_type, navdata[def.DESTNAVTYPE], navdata[def.DESTFREQ] = kind, kind, 11030
    assert(steps.prepare_ian_source.skipIf(loop), kind .. " must not be reconfigured as IAN")
    steps.prepare_ian_source.action(loop)
    assert(#writes == 0)
end
for _, variant in ipairs({ "rnp_ar", "ian_not_installed", "course_invalid", "lp", "no_runtime_legacy" }) do
    loop, steps = fixture(false, true, variant ~= "no_runtime_legacy")
    if variant == "rnp_ar" then snapshot.rnp_ar, snapshot.ian_eligible = true, false end
    if variant == "ian_not_installed" then refs.ianOff = def.ON end
    if variant == "course_invalid" then snapshot.course_valid = false end
    if variant == "lp" then navdata.isLateralOnly = true; navdata.lateralOnly = true; navdata._resolvedNavKind = "LP" end
    if variant == "no_runtime_legacy" then refs.ianInfo, refs.facCourse, refs.facTrack = 0, 0, 0 end
    assert(steps.prepare_ian_source.skipIf(loop), variant .. " must not request source changes")
    steps.prepare_ian_source.action(loop)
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
        steps.prepare_ian_source.action(loop)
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
for _, variant in ipairs({ "source_missing", "source_invalid", "source_nan", "dual_cmd", "cmd_missing",
    "dual_master", "master_missing", "master_invalid" }) do
    loop, steps = fixture(false, true, true)
    if variant == "source_missing" then refs.vhfSource = nil end
    if variant == "source_invalid" then refs.vhfSource = 2 end
    if variant == "source_nan" then refs.vhfSource = 0 / 0 end
    if variant == "dual_cmd" then refs.cmdB = def.ON end
    if variant == "cmd_missing" then refs.cmdA = nil end
    if variant == "dual_master" or variant == "master_missing" or variant == "master_invalid" then
        refs.cmdA, refs.cmdB = def.OFF, def.OFF
        if variant == "dual_master" then refs.masterFo = def.ON end
        if variant == "master_missing" then refs.masterCaptain = nil end
        if variant == "master_invalid" then refs.masterCaptain = 2 end
    end
    assert(yal.getIanRelevantReceiver() == nil, variant .. " must not guess a receiver")
    assert(steps.prepare_ian_source.skipIf(loop))
    steps.prepare_ian_source.action(loop)
    assert(steps.prepare_ian_source.advice(loop) == false)
    assert(#writes == 0)
end
for _, side in ipairs({ 1, 2 }) do
    loop, steps = fixture(false, true, true)
    refs.vhfSource = side == 1 and -1 or 1
    refs.cmdA, refs.cmdB, refs.masterCaptain, refs.masterFo = nil, nil, nil, nil
    assert(yal.getIanRelevantReceiver() == side, "explicit shared VHF routing needs no CMD/FD fallback")
end

loop, steps = fixture(false, true, true)
refs.nav1 = nil
assert(steps.prepare_ian_source.skipIf(loop))
steps.prepare_ian_source.action(loop)
assert(#writes == 0 and refs.nav2 == 10990)
for _, invalid in ipairs({ 0, 0 / 0, math.huge, 11796 }) do
    refs.nav1 = invalid
    assert(yal.getIanReceiverPreparation(def.MMRCAPTAIN) == nil)
end
assert(yal.getIanReceiverPreparation(99) == nil)

loop, steps = fixture(false, true, true)
refs.captMode, refs.captValue = def.MMRVOR, 11320
steps.prepare_ian_source.action(loop)
assert(refs.nav1 == 11320 and refs.nav1Standby == 11030 and refs.captStandby == nil,
    "repairing a stale sim NAV mirror must preserve the already selected MMR VOR")

print("test_ian_preparation: all checks passed")
