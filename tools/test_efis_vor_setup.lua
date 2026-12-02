package.path = "data/modules/Custom Module/?.lua;" .. package.path
sasl = setmetatable({
    appendMenuItem = function() return 1 end, createMenu = function() return 1 end,
    createCommand = function() return 1 end, registerCommandHandler = function() end,
    getOS = function() return "Linux" end, getProjectName = function() return "YAL" end,
    getXPVersion = function() return 12000 end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    readConfig = function() return {} end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
PLUGINS_MENU_ID = 1
package.preload.ffi = function()
    return { os = "OSX", load = function() return {} end, cdef = function() end }
end
function globalProperty(ref) return ref end
local refs, commands, writes, dme, mode = {}, {}, {}, nil, "compat"
function get(ref) return refs[ref] end
function isProperty(ref) return ref ~= nil and refs[ref] ~= nil end
function set(ref, value, index)
    assert(ref, "must not write a missing dataref")
    writes[#writes + 1] = { ref, value, index }
    if index then
        refs[ref] = refs[ref] or {}
        refs[ref][index] = value
    else refs[ref] = value end
end
local realHelpers = require("helpers")
local commandRefs = {
    ["laminar/B738/EFIS_control/capt/vor1_off_up"] = "capt1",
    ["laminar/B738/EFIS_control/capt/vor2_off_up"] = "capt2",
    ["laminar/B738/EFIS_control/fo/vor1_off_up"] = "fo1",
    ["laminar/B738/EFIS_control/fo/vor2_off_up"] = "fo2"
}
helpers = {
    logInfoTS = function() end, logDebugTS = function() end,
    resolveApproachGuidanceCapabilities = realHelpers.resolveApproachGuidanceCapabilities,
    conditionalSpeakStringMode = function() return mode end,
    clearSpeakStringSink = function() return true end,
    tableToStringOrValue = tostring,
    findApproachDME = function() return dme end,
    command_once = function(command)
        commands[#commands + 1] = command
        local ref = assert(commandRefs[command], "unexpected switch command: " .. command)
        refs[ref] = math.min(1, refs[ref] + 1)
    end,
    mmrCopyActToStby = function(side)
        assert(side == 2, "support tuning must not change the Captain MMR")
        refs.foStandbyMode, refs.foStandbyValue = refs.foMode, refs.foValue
    end,
    addspaces = function(value) return tostring(value) end,
    formatILSFrequency = realHelpers.formatILSFrequency,
    formatRunwayDesignator = realHelpers.formatRunwayDesignator,
    spellNato = function(value) return value end,
    roundnumber = function(value) return math.floor(value + 0.5) end
}
package.loaded.helpers = helpers
local def = require("definitions")
local yal = require("yal")
local proceduredata = require("proceduredata")
yal.configvalues = {}
require("conditional_speech").attach(yal, def, helpers, { appSettings = yal.configvalues })
local fields = {
    efisvor1pilotpos = "capt1", efisvor2pilotpos = "capt2",
    efisvor1fopos = "fo1", efisvor2fopos = "fo2",
    nav1freq = "nav1", nav1stdbyfreq = "nav1Standby",
    nav2freq = "nav2", nav2stdbyfreq = "nav2Standby",
    mmrinstalled = "mmr", lpvinstalled = "lpv",
    mmrcptactmode = "captMode", mmrcptactvalue = "captValue",
    mmrfoactmode = "foMode", mmrfoactvalue = "foValue",
    airgroundsensor = "ground", battery = "battery", totalflighttimesec = "time",
    desicao = "arrival", desrwy = "runway", fmsselectedapp = "app",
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

local function fixture(advice, mmr)
    yal.conditionalSpeech:clear()
    refs = {
        capt1 = -1, capt2 = -1, fo1 = -1, fo2 = -1,
        nav1 = 11320, nav2 = 11320, mmr = mmr and def.ON or def.OFF, lpv = def.ON,
        captMode = def.MMRVOR, captValue = 11320, foMode = def.MMRVOR, foValue = 11320,
        ground = def.OFF, battery = def.ON, time = 0,
        arrival = "TEST", runway = "09", app = "I09"
    }
    commands, writes, dme = {}, {}, nil
    mode = mmr and "managed" or "compat"
    yal.commandtable, yal.navdatatable = {}, {}
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = advice and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = advice and def.ON or def.OFF
    yal.configvalues[def.CONFIGVOICEREADBACK] = def.ON
    yal.configvalues[def.CONFIGVIEWCHANGES] = def.OFF
    yal.configvalues[def.CONFIGDEPARTURENAVSETUP] = def.ON
    yal.flightstate = def.FLIGHTSTATEAPPROACH
    assert(proceduredata.fillProcedureTable())
    yal.loopStateTables = {}
    for i = 1, 3 do
        local loop = { lock = def.NOPROCEDURE }
        yal.resetLoopState(loop)
        yal.loopStateTables[i], yal["procedureloop" .. i] = loop, loop
    end
end

local function start(id, step)
    local proc = yal.proceduretable[id]
    local loop = yal.loopStateTables[proc.loop]
    loop.lock, loop.stepindex, loop.currentStepName = id, 1, step
    return loop, proc.steps[step], proc.loop
end

local function support(loop, kind, legacy, primaryHasDme, frequency, ident)
    frequency, ident = frequency or 11320, ident or "TST"
    local nav = {
        [def.DESTICAO] = "TEST", [def.DESTRWY] = "09", [def.DESTNAVTYPE] = def.NAVTYPEILS,
        [def.DESTNAVID] = "ITST", [def.DESTFREQ] = 11030,
        [def.DESTNAVDME] = primaryHasDme == true, [def.DESTDMEFREQ] = 0
    }
    if legacy then
        dme = {
            [def.DESTNAVTYPE] = kind, [def.DESTNAVID] = ident, [def.DESTFREQ] = frequency,
            [def.DESTDMEIDENT] = ident, [def.DESTDMEFREQ] = frequency
        }
    else
        nav._source, nav._hasSupportNav = "zibo_api", true
        nav._supportNavKind, nav._supportNavIdent, nav._supportNavFrequency = kind, ident, frequency
    end
    loop.apiNavdata = nav
end

local departureId, approachId = def.DEPARTURENAVPROCEDURE, def.SETILSPROCEDURE
for _, mmr in ipairs({ false, true }) do
    for _, advice in ipairs({ false, true }) do
        for _, initial in ipairs({ -1, 0, 1 }) do
            fixture(advice, mmr)
            refs.ground, refs.capt1 = def.ON, initial
            yal.flightstate = def.FLIGHTSTATEPREFLIGHT
            local loop, step, index = start(departureId, "set_captain_efis_vor1")
            yal.setDepartureNavLoopPlan(loop, {
                signature = "departure", captain = { ident = "TST", frequency = 11320, course = 90 }
            })
            assert(not step.skipIf(loop), "confirmed Departure VOR opens its EFIS check")
            assert(yal.proceduretable[departureId].steps.view_main_panel.nextStep == loop.currentStepName)
            for _ = 1, 3 do
                if loop.currentStepName == "set_captain_efis_vor1" then yal.runProcedureLoop(index) end
            end
            if advice and initial ~= 1 then
                assert(#commands == 0 and refs.capt1 == initial, "Advice never moves the selector")
                local key = yal.procedureSpeechKey(departureId, loop.currentStepName, "advice")
                local record = assert(yal.conditionalSpeech.records[key], "unmet selector produces keyed advice")
                refs.capt1 = 1
                yal.refreshConditionalSpeech()
                assert(not yal.conditionalSpeech:valid(record), "manual selection withdraws pending advice")
                yal.runProcedureLoop(index)
            else
                assert(refs.capt1 == 1 and #commands == (advice and 0 or 1 - initial),
                    "Auto moves one detent per cycle and stops at VOR")
            end
            assert(refs.capt2 == -1 and refs.fo1 == -1 and refs.fo2 == -1,
                "Departure leaves all other selectors alone")
            assert(loop.currentStepName == "record_departure_nav_completion",
                "selector check precedes the existing Departure completion")
        end
    end

    for _, legacy in ipairs({ false, true }) do
        for _, kind in ipairs({ "VOR", "VORDME", "VOR/DME", "DME", "TACAN", "UNKNOWN" }) do
            if not legacy or (kind ~= "VORDME" and kind ~= "VOR/DME") then
                fixture(false, mmr)
                local loop = start(approachId, "set_capt_efis_vor2")
                support(loop, kind, legacy)
                local steps = yal.proceduretable[approachId].steps
                local usesVorMode = kind == "VOR" or kind == "VORDME" or kind == "VOR/DME" or kind == "DME"
                assert(steps.set_capt_efis_vor2.skipIf(loop) == not usesVorMode,
                    kind .. " retains station kind through the actual API/legacy tune plan")
                assert(steps.set_fo_efis_vor2.skipIf(loop) == not usesVorMode)
                if not usesVorMode then
                    steps.set_capt_efis_vor2.action(loop)
                    steps.set_fo_efis_vor2.action(loop)
                    assert(#commands == 0, "TACAN and unknown support do not gain EFIS actions")
                end
            end
        end
    end

    for _, advice in ipairs({ false, true }) do
        for _, initial in ipairs({ -1, 0, 1 }) do
            fixture(advice, mmr)
            refs.capt2, refs.fo2 = initial, initial
            local loop, _, index = start(approachId, "set_capt_efis_vor2")
            support(loop, "VOR/DME")
            assert(yal.proceduretable[approachId].steps.set_fo_freq.nextStep == loop.currentStepName)
            for _, name in ipairs({ "set_capt_efis_vor2", "set_fo_efis_vor2" }) do
                local step = yal.proceduretable[approachId].steps[name]
                for _ = 1, 3 do
                    if loop.currentStepName == name then yal.runProcedureLoop(index) end
                end
                if advice and initial ~= 1 then
                    assert(#commands == 0, "Approach Advice cannot issue EFIS commands")
                    local key = yal.procedureSpeechKey(approachId, name, "advice")
                    local record = assert(yal.conditionalSpeech.records[key])
                    refs[name == "set_capt_efis_vor2" and "capt2" or "fo2"] = 1
                    yal.refreshConditionalSpeech()
                    assert(not yal.conditionalSpeech:valid(record), "satisfied Approach advice is withdrawn")
                    yal.runProcedureLoop(index)
                end
                assert(step.check(loop), "both panels display the shared NAV2 support")
            end
            assert(loop.currentStepName == "view_main_panel", "existing course flow remains connected")
            assert(refs.capt1 == -1 and refs.fo1 == -1, "shared NAV2 never changes either VOR1 selector")
            assert(#commands == (advice and 0 or 2 * (1 - initial)), "no excess EFIS commands")
        end
    end
end

-- NAV2 must actually be tuned to the VOR, including MMR mode when installed.
for _, mmr in ipairs({ false, true }) do
    fixture(false, mmr)
    local loop = start(approachId, "set_fo_freq")
    support(loop, "VOR")
    refs.nav2, refs.foMode, refs.foValue = 11200, def.MMRILS, 11030
    local steps = yal.proceduretable[approachId].steps
    assert(not steps.set_fo_freq.check(loop) and steps.set_capt_efis_vor2.skipIf(loop))
    steps.set_fo_freq.action(loop)
    assert(steps.set_fo_freq.check(loop) and not steps.set_capt_efis_vor2.skipIf(loop))
    assert(refs.nav2 == 11320 and refs.nav2Standby == 11200)
    if mmr then
        assert(refs.foMode == def.MMRVOR and refs.foValue == 11320
            and refs.foStandbyMode == def.MMRILS and refs.foStandbyValue == 11030,
            "MMR support tuning preserves standby and selects real VOR reception")
    end
    assert(refs.captMode == def.MMRVOR and refs.captValue == 11320)

    if mmr then
        refs.foMode = def.MMRILS
        assert(not steps.set_fo_freq.check(loop) and steps.set_capt_efis_vor2.skipIf(loop),
            "matching NAV2 frequency alone is insufficient while MMR is still in ILS mode")
    end

    fixture(false, mmr)
    loop = start(approachId, "set_fo_freq")
    support(loop, "TACAN")
    refs.foMode, refs.foValue = def.MMRILS, 11030
    yal.proceduretable[approachId].steps.set_fo_freq.action(loop)
    assert(refs.foMode == def.MMRILS and refs.foValue == 11030,
        "TACAN retains its old MMR behavior")
end

-- CYWG ILS31 / standalone YWI DME: run real tuning and both EFIS steps.
for _, legacy in ipairs({ false, true }) do
    for _, mmr in ipairs({ false, true }) do
        for _, advice in ipairs({ false, true }) do
            for _, oldMode in ipairs({ def.MMRILS, def.MMRGLS, def.MMRLPV }) do
                for _, mirrorMatches in ipairs({ false, true }) do
                    for _, initial in ipairs({ -1, 0, 1 }) do
                        fixture(advice, mmr)
                        local loop, step, index = start(approachId, "set_fo_freq")
                        support(loop, "DME", legacy, false, 11670, "YWI")
                        local steps = yal.proceduretable[approachId].steps
                        refs.captMode, refs.captValue, refs.nav1 = def.MMRILS, 11030, 11030
                        refs.foMode, refs.foValue = oldMode, oldMode == def.MMRILS and 11030 or 69404
                        refs.nav2 = mirrorMatches and 11670 or 11200
                        refs.capt2, refs.fo2 = initial, initial
                        local originalValue = refs.foValue
                        assert(not step.skipIf(loop))
                        assert(step.check(loop) == (not mmr and mirrorMatches))
                        assert(steps.set_capt_efis_vor2.skipIf(loop) == (mmr or not mirrorMatches),
                            "EFIS must wait for actual supporting frequency and MMR readiness")
                        steps.announce_support_navaid.action(loop)
                        assert(yal.commandtable[1][2]:find("Supporting D M E", 1, true)
                            and yal.commandtable[1][2]:find("YWI", 1, true),
                            "the VOR reception mode must not relabel a standalone DME as a VOR")
                        yal.runProcedureLoop(index)
                        if advice and (mmr or not mirrorMatches) then
                            local key = yal.procedureSpeechKey(approachId, "set_fo_freq", "advice")
                            local record = assert(yal.conditionalSpeech.records[key])
                            assert(#writes == 0 and #commands == 0)
                            assert(refs.nav2 == (mirrorMatches and 11670 or 11200)
                                and refs.foMode == oldMode and refs.foValue == originalValue)
                            assert(step.advice(loop):find("D M E Frequency 116,70", 1, true))
                            assert((step.advice(loop):find("M M R to V O R mode", 1, true) ~= nil) == mmr,
                                "Advice must name the required MMR mode, but not request an absent MMR")
                            refs.nav2 = 11670
                            if mmr then refs.foMode, refs.foValue = def.MMRVOR, 11670 end
                            yal.refreshConditionalSpeech()
                            assert(not yal.conditionalSpeech:valid(record))
                            yal.runProcedureLoop(index)
                        elseif loop.currentStepName == "set_fo_freq" then
                            yal.runProcedureLoop(index)
                        end
                        assert(step.check(loop) and loop.currentStepName == "set_capt_efis_vor2")
                        if not advice then
                            assert(refs.nav2Standby == (not mirrorMatches and 11200 or nil),
                                "mode-only correction must not overwrite NAV2 standby")
                            if mmr then
                                assert(refs.foMode == def.MMRVOR and refs.foValue == 11670)
                                assert(refs.foStandbyMode == oldMode and refs.foStandbyValue == originalValue)
                            else
                                assert(refs.foMode == oldMode and refs.foValue == originalValue
                                    and refs.foStandbyMode == nil, "upstream without MMR changes NAV2 only")
                            end
                        end
                        for _, name in ipairs({ "set_capt_efis_vor2", "set_fo_efis_vor2" }) do
                            local selector = steps[name]
                            assert(not selector.skipIf(loop), "standalone DME must reach both EFIS checks")
                            for _ = 1, 3 do
                                if loop.currentStepName == name then yal.runProcedureLoop(index) end
                            end
                            if advice and initial ~= 1 then
                                local key = yal.procedureSpeechKey(approachId, name, "advice")
                                local record = assert(yal.conditionalSpeech.records[key])
                                assert(#writes == 0 and #commands == 0)
                                refs[name == "set_capt_efis_vor2" and "capt2" or "fo2"] = 1
                                yal.refreshConditionalSpeech()
                                assert(not yal.conditionalSpeech:valid(record))
                                yal.runProcedureLoop(index)
                            end
                            assert(selector.check(loop))
                        end
                        assert(loop.currentStepName == "view_main_panel")
                        assert(refs.captMode == def.MMRILS and refs.captValue == 11030 and refs.nav1 == 11030,
                            "primary Captain ILS stays unchanged")
                        assert(refs.capt1 == -1 and refs.fo1 == -1)
                        assert(#commands == (advice and 0 or 2 * (1 - initial)))
                        if advice then assert(#writes == 0 and refs.foStandbyMode == nil) end
                    end
                end
            end
        end
    end
end

-- Repairing only the sim NAV2 mirror must not overwrite an already valid MMR standby.
fixture(false, true)
local loop, step = start(approachId, "set_fo_freq")
support(loop, "DME", false, false, 11670, "YWI")
refs.foMode, refs.foValue, refs.foStandbyMode, refs.foStandbyValue = def.MMRVOR, 11670, def.MMRILS, 11030
refs.nav2 = 11200
step.action(loop)
assert(step.check(loop) and refs.nav2Standby == 11200)
assert(refs.foStandbyMode == def.MMRILS and refs.foStandbyValue == 11030)
local written = #writes
step.action(loop)
assert(#writes == written, "already prepared DME tuning is not written again")

-- Manual mode selection and frequency entry can happen in separate pilot actions.
fixture(true, true)
do
    local loop, step, index = start(approachId, "set_fo_freq")
    support(loop, "DME", false, false, 11670, "YWI")
    refs.foMode, refs.foValue, refs.nav2 = def.MMRILS, 11030, 11670
    yal.runProcedureLoop(index)
    local key = yal.procedureSpeechKey(approachId, "set_fo_freq", "advice")
    local old = assert(yal.conditionalSpeech.records[key])
    refs.foMode, refs.foValue, refs.nav2 = def.MMRVOR, 11320, 11320
    yal.refreshConditionalSpeech()
    assert(not yal.conditionalSpeech:valid(old), "mode advice is obsolete once VOR mode is selected")
    yal.runProcedureLoop(index)
    local current = assert(yal.conditionalSpeech.records[key])
    assert(yal.conditionalSpeech:valid(current) and step.advice(loop) == "Set Copilot D M E Frequency 116,70 (YWI)")
    assert(#writes == 0 and #commands == 0)
end

for _, advice in ipairs({ false, true }) do
    fixture(advice, false)
    local index
    loop, step, index = start(approachId, "set_fo_freq")
    support(loop, "DME", true)
    refs.foMode, refs.foValue, refs.nav2 = nil, nil, 11200
    yal.runProcedureLoop(index)
    assert((#writes == 0) == advice, "upstream without MMR must not depend on MMR properties")
    if not advice then assert(refs.nav2 == 11320 and step.check(loop)) end
end

for _, kind in ipairs({ "VOR", "DME" }) do
    for _, name in ipairs({ "set_capt_efis_vor2", "set_fo_efis_vor2" }) do
        for _, change in ipairs({ "retune", "mmr_mode", "abortprocedure", "skipprocedure", "skipprocedurestep" }) do
            fixture(true, true)
            local index
            loop, step, index = start(approachId, name)
            support(loop, kind)
            yal.runProcedureLoop(index)
            local key = yal.procedureSpeechKey(approachId, name, "advice")
            local record = assert(yal.conditionalSpeech.records[key])
            if change == "retune" or change == "mmr_mode" then
                if change == "retune" then refs.nav2 = 11200 else refs.foMode = def.MMRILS end
                yal.refreshConditionalSpeech()
                assert(step.skipIf(loop))
                step.action(loop)
            else
                yal[change]()
                yal.runProcedureLoop(index)
            end
            assert(not yal.conditionalSpeech:valid(record) and #commands == 0,
                kind .. " " .. change .. " withdraws stale selector advice without moving a switch")
            for _, write in ipairs(writes) do
                assert(write[1] == "status", "Skip may mark completion, but Advice cannot change NAV/MMR settings")
            end
        end
    end
end

fixture(false, false)
loop, step = start(approachId, "set_capt_efis_vor2")
support(loop, "VOR", false, true)
assert(step.skipIf(loop), "ILS with its own DME never forces a supporting VOR selector")
support(loop, "DME", false, true)
assert(step.skipIf(loop), "ILS with its own DME does not force a separate DME selector either")
loop.apiNavdata = nil
loop.approachRefAccepted, loop.approachRefSnapshot = true, {
    selected = true, nav_valid = false, course_valid = true,
    procedure_type = "VOR", support_nav_valid = true, support_nav_kind = "VOR"
}
assert(step.skipIf(loop), "an informational course-only VOR is not an actual tuned receiver")
for _, navType in ipairs({ def.NAVTYPEGLS, def.NAVTYPELPV, def.NAVTYPERNAV }) do
    fixture(false, false)
    loop, step = start(approachId, "set_capt_efis_vor2")
    support(loop, "DME")
    loop.apiNavdata[def.DESTNAVTYPE] = navType
    assert(step.skipIf(loop) == (navType == def.NAVTYPEGLS),
        navType .. " only selects VOR2 for an actual separate supporting DME, not a primary channel")
end

-- Missing or animated selectors are neither another receiver nor a reached VOR endpoint.
fixture(false, false)
refs.capt1 = nil
assert(yal.getEfisVorSelectorPosition("capt", 1) == nil,
    "a missing VOR1 ref must not fall through to the VOR2 ref")
loop, step = start(departureId, "set_captain_efis_vor1")
yal.setDepartureNavLoopPlan(loop, {
    signature = "departure", captain = { ident = "TST", frequency = 11320, course = 90 }
})
assert(step.skipIf(loop), "a missing selector must not stall Departure NAV Setup")
refs.capt2, refs.fo2 = nil, nil
loop = start(approachId, "set_capt_efis_vor2")
support(loop, "VOR")
assert(yal.proceduretable[approachId].steps.set_capt_efis_vor2.skipIf(loop)
    and yal.proceduretable[approachId].steps.set_fo_efis_vor2.skipIf(loop),
    "missing selectors must not stall approach preparation")
for _, position in ipairs({ -0.5, 0.5, 0 / 0, 2 }) do
    refs.capt2 = position
    assert(not yal.isEfisVorSelected("capt", 2))
    yal.selectEfisVor("capt", 2)
    assert(#commands == 0, "do not drive a switch while between detents or invalid")
end
assert(yal.getEfisVorSelectorPosition("invalid", 1) == nil)
assert(yal.getEfisVorSelectorPosition("capt", 3) == nil)

print("test_efis_vor_setup: all checks passed")
