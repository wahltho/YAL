-- Offline tests of the production QNH resolver, procedure callbacks and runtime adapters.
package.path = "data/modules/Custom Module/?.lua;" .. package.path

sasl = setmetatable({
    appendMenuItem = function() return 1 end,
    createMenu = function() return 1 end,
    createCommand = function() return 1 end,
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getProjectPath = function() return "/fixture/YAL" end,
    getXPlanePath = function() return "/fixture" end,
    getXPVersion = function() return 12000 end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
PLUGINS_MENU_ID = 1
package.preload.ffi = function()
    return { os = "Linux", load = function() return {} end, cdef = function() end }
end
function globalProperty(ref) return ref end
function isProperty(ref) return type(ref) == "string" end
local refs, writes, commands, advice, spoken = {}, {}, {}, {}, {}
function get(ref) return refs[ref] end
function set(ref, value)
    refs[ref] = value
    writes[#writes + 1] = { ref, value }
end

local def = require("definitions")
local helpers = require("helpers")
local P = require("yal")
local cfg = { [def.CONFIGAUTOBARO] = def.ON, [def.CONFIGAUTOFUNCTIONS] = def.ON,
    [def.CONFIGVOICEADVICEONLY] = def.OFF }
P.configvalues = cfg
P.readconfig = function() end
P.procedureloop1 = { lock = def.NOPROCEDURE }
P.commandtable = {}
P.commandtableentry = function(_, text)
    if not P.speechProbeActive then spoken[#spoken + 1] = text end
end
helpers.logInfoTS = function() end
helpers.logDebugTS = function() end
helpers.command_once = function(cmd)
    commands[#commands + 1] = cmd
    if cmd == "laminar/B738/EFIS_control/capt/push_button/std_press" then
        refs.barostd = 1 - refs.barostd
    elseif cmd == "laminar/B738/EFIS_control/fo/push_button/std_press" then
        refs.barostdfo = 1 - refs.barostdfo
    else error("Unexpected command " .. tostring(cmd)) end
end

for _, name in ipairs({ "baropilot", "baropilotactual", "barocopilot", "barocopilotactual",
    "barostd", "barostdfo", "baroinhpa", "baroinhpafo", "syncpilot", "airgroundsensor",
    "battery", "mainbus", "taxilight", "groundspeed", "altitude", "verticalspeed",
    "fmctransalt", "fmctranslvl", "fmccruisealt", "nearesticao", "depicao", "desicao" }) do
    P[name] = name
end
P.baroaircraftpas = "sim/weather/aircraft/qnh_pas"
local qnh = P.baroaircraftpas
-- Conflicting station reports and region weather must never supply an altimeter target.
P.depmetar = { icaocode = "LIMG", metarfound = true, decodedmetar = { pressure = { qnh_hpa = 1010 } } }
P.nearmetar = { icaocode = "LIMG", metarfound = true, decodedmetar = { pressure = { qnh_hpa = 1011 } } }
P.desmetar = { icaocode = "LGSK", metarfound = true, decodedmetar = { pressure = { qnh_hpa = 1023 } } }
refs["sim/weather/region/qnh_pas"] = 101000
refs.depicao, refs.desicao, refs.nearesticao = "LIMG", "LGSK", "LIMG"
refs[qnh] = 102101.6875
refs.baroinhpa, refs.baroinhpafo = def.ON, def.ON
refs.airgroundsensor, refs.battery, refs.mainbus, refs.taxilight = def.ON, def.ON, def.ON, def.OFF
refs.groundspeed = 0
P.flightstate = def.FLIGHTSTATEPREFLIGHT

local function eq(actual, expected, label)
    assert(actual == expected, label .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function pressure(phase, value, readOnly)
    local inches, hpa = P.getlocalqnh(phase, readOnly)
    eq(hpa, value, "QNH hPa")
    eq(inches, value and helpers.convertpressure(value) or nil, "QNH inHg")
end
local function cockpit(hpa, sync, std)
    local inches = helpers.convertpressure(hpa)
    refs.baropilot, refs.baropilotactual = inches, inches
    refs.barocopilot, refs.barocopilotactual = inches, inches
    refs.syncpilot, refs.barostd, refs.barostdfo = sync, std, std
    writes, commands, advice, spoken = {}, {}, {}, {}
end
local function groundTick()
    P.ongoingcoretaskindex = 6
    P.runOneCoreOngoingTask()
end
local function mode(auto, voice)
    cfg[def.CONFIGAUTOFUNCTIONS], cfg[def.CONFIGVOICEADVICEONLY] = auto, voice
end

require("conditional_speech").attach(P, def, helpers)
require("conditional_advice").attach(P, def, helpers)
P.queueConditionalSpeech = function(key, text, valid)
    advice[#advice + 1] = { key = key, text = text, valid = valid }
    return true
end
assert(require("proceduredata").fillProcedureTable())
local steps = P.proceduretable[def.DURINGDESCENTPROCEDURE].steps
local transition, legacy = steps.wait_for_transition, steps.set_qnh_local

pressure(def.DEPARTURE, 1021, true)
eq(P.lastQnhHpaDep, nil, "read-only probe does not latch pressure")
pressure(def.DEPARTURE, 1021)
pressure(def.ARRIVAL, 1021)
refs[qnh] = 101300
pressure(def.DEPARTURE, 1013, true)
eq(P.lastQnhHpaDep, 1021, "standard-valued local pressure is valid without changing the latch")
refs[qnh] = 102300
pressure(def.ARRIVAL, 1023, true)
eq(P.lastQnhHpaArr, 1021, "read-only pressure change leaves latch intact")
refs[qnh] = 102101.6875

-- Ground auto: simulate an unmodified Zibo with and without FO baro sync.
cockpit(1023, def.OFF, def.ON)
groundTick()
eq(#writes, 4, "auto sets both cockpit and sim references")
eq(#commands, 2, "auto exits STD on both sides")
assert(P.isbarolocalqnhset(1021))
groundTick()
eq(#writes, 4, "no repeated writes after compliance")
cockpit(1023, def.ON, def.OFF)
groundTick()
eq(#writes, 2, "Zibo sync owns FO setting")
eq(refs.barocopilot, helpers.convertpressure(1023), "FO left to sync")

-- Ground voice and live withdrawal: no stale METAR-based or obsolete advice.
mode(def.ON, def.ON)
cockpit(1023, def.OFF, def.OFF)
groundTick()
eq(#writes, 0, "voice advisory takes precedence")
eq(advice[1].text, "Set Q N H 1 0 2 1", "ground advice uses actual QNH")
assert(advice[1].valid())
refs[qnh] = 102400
assert(not advice[1].valid(), "changed pressure withdraws old advice")
refs[qnh] = 0
assert(not advice[1].valid(), "invalid pressure withdraws old advice")
groundTick()
eq(#advice, 1, "invalid pressure produces no new advice")
eq(P.lastQnhHpaDep, nil, "invalid pressure clears stale latch")
refs[qnh] = 102101.6875
refs.baroinhpa = def.OFF
mode(def.OFF, def.ON)
groundTick()
eq(advice[2].text, "Set Q N H 3 0 . 1 5", "ground inHg advice")
eq(#writes, 0, "standalone Voice Advice Only never writes")
refs.baroinhpa = def.ON

-- Actual descent transition and legacy saved-step callbacks.
P.flightstate = def.FLIGHTSTATEAPPROACH
refs.airgroundsensor, refs.nearesticao = def.OFF, "LGSK"
refs.fmctransalt, refs.fmctranslvl, refs.fmccruisealt = 6000, 7000, 39000
refs.altitude, refs.verticalspeed = 6800, -800
cockpit(1023, def.OFF, def.ON)
local loop = {}
assert(not transition.check(loop))
eq(spoken[1], "Passing Transition Level", "transition callout remains one-shot")
eq(transition.branch(loop), false, "valid pressure permits correction")
eq(transition.advice(), "Set Q N H 1 0 2 1", "descent advice uses aircraft QNH")
eq(legacy.advice(), transition.advice(), "saved legacy step uses same authority")
assert(P.probeProcedureStep(loop, transition, nil, transition.advice()))
refs[qnh] = 102600
assert(not P.probeProcedureStep(loop, transition, nil, "Set Q N H 1 0 2 1"), "descent pressure change withdraws pending text")
refs[qnh] = 102101.6875
for _, invalid in ipairs({ 0, -1, 1021, 130000, math.huge, 0/0 }) do
    refs[qnh] = invalid
    pressure(def.ARRIVAL, nil)
    assert(not transition.check(loop) and not legacy.check())
    eq(transition.branch(loop), "wait_for_transition", "wait for valid pressure")
    eq(legacy.branch(), "set_qnh_local", "legacy waits for valid pressure")
    eq(transition.advice(), nil, "no invalid transition advice")
    eq(legacy.advice(), nil, "no invalid legacy advice")
    eq(transition.confirm(), nil, "no invalid confirmation")
    eq(legacy.confirm(), nil, "no invalid legacy confirmation")
    assert(not P.probeProcedureStep(loop, transition, nil, "Set Q N H 1 0 2 1"))
    assert(not P.probeProcedureStep(loop, legacy, nil, "Set Q N H 1 0 2 1"))
    transition.action(); legacy.action()
    eq(#writes, 0, "no invalid pressure writes")
    eq(#commands, 0, "no invalid pressure STD changes")
end
P.baroaircraftpas = nil
pressure(def.ARRIVAL, nil)
P.baroaircraftpas = qnh
refs[qnh] = nil
pressure(def.ARRIVAL, nil)
refs[qnh] = 102101.6875
mode(def.ON, def.OFF)
transition.action()
assert(transition.check(loop) and legacy.check())
eq(transition.confirm(), "Q N H checked and 1 0 2 1", "valid check confirmation")
eq(#spoken, 1, "no repeat transition announcement")
cockpit(1023, def.OFF, def.ON)
legacy.action()
assert(legacy.check())

-- Inflight restore must obey the same source, and never write in advice mode.
cockpit(1023, def.OFF, def.OFF)
refs.altitude = 6500 -- between TA and TL: local restore takes precedence over STD
P.inflightrestoreactions()
assert(P.isbarolocalqnhset(1021))
eq(#commands, 0, "no unnecessary STD toggles")
cockpit(1023, def.OFF, def.OFF)
refs[qnh] = 0
P.inflightrestoreactions()
eq(#writes, 0, "invalid restore pressure leaves barometers untouched")
eq(#commands, 0, "invalid local restore does not turn on STD")
refs[qnh] = 102101.6875
mode(def.ON, def.ON)
P.inflightrestoreactions()
eq(#writes, 0, "restore respects Voice Advice Only")
eq(#commands, 0, "restore respects Voice Advice Only STD")
mode(def.OFF, def.ON)
P.inflightrestoreactions()
eq(#writes, 0, "standalone Voice Advice Only restore")
mode(def.ON, def.OFF)
refs.altitude = 39000
P.inflightrestoreactions()
assert(P.isbarostandardset(), "restore above transitions preserves STD")
cfg[def.CONFIGAUTOBARO] = def.OFF
cockpit(1023, def.OFF, def.OFF)
refs.altitude = 6500
P.inflightrestoreactions()
eq(#writes, 0, "disabled Auto Baro leaves restore untouched")

-- Spoken METAR distinguishes station pressure from the actual local setting.
local function contains(text, fragment) return text:find(fragment, 1, true) ~= nil end
local function report(metar) return helpers.formatMetarSpeechSummary(metar, "") end
local text = report(P.desmetar)
assert(contains(text, "Reported Q N H 1 0 2 3") and contains(text, "Simulated Q N H 1 0 2 1"))
assert(not contains(report(P.depmetar), "Simulated Q N H"), "remote station retains reported pressure")
refs.baroinhpa = def.OFF
text = report(P.desmetar)
assert(contains(text, "Reported Q N H 3 0 . 2 1") and contains(text, "Simulated Q N H 3 0 . 1 5"))
refs[qnh] = 0
assert(not contains(report(P.desmetar), "Simulated Q N H"), "no simulated pressure when invalid")
refs[qnh], refs.baroinhpa = 102100, def.ON
P.desmetar.decodedmetar.pressure.qnh_hpa = 1021
assert(not contains(report(P.desmetar), "Simulated Q N H"), "matching pressure announced only once")
P.desmetar.decodedmetar.pressure = nil
assert(contains(report(P.desmetar), "Simulated Q N H 1 0 2 1"), "local report without a pressure group")

print("test_simulated_qnh: all checks passed")
