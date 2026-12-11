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

local refs = {}
function get(ref) return refs[ref] end
function isProperty(ref) return refs[ref] ~= nil end
function set(ref, value) refs[ref] = value end

local commands = {}
helpers = {
    logInfoTS = function() end,
    conditionalSpeakStringMode = function() return "legacy" end,
    clearSpeakStringSink = function() return true end,
    command_once = function(command)
        commands[#commands + 1] = command
        if command == "laminar/B738/toggle_switch/eng1_heat" then refs.eng1 = 1 - refs.eng1 end
        if command == "laminar/B738/toggle_switch/eng2_heat" then refs.eng2 = 1 - refs.eng2 end
        if command == "laminar/B738/toggle_switch/wing_heat" then refs.wing = 1 - refs.wing end
    end
}
package.loaded.helpers = helpers
local def = require("definitions")
local yal = require("yal")
require("conditional_speech").attach(yal, def, helpers)
require("conditional_advice").attach(yal, def, helpers)
local antiIceCallbacks = {
    queue = yal.queueAntiIceAdvice,
    clear = yal.clearAntiIceSpeech,
    reset = yal.resetAntiIceAdviceState,
    entry = yal.commandtableentry,
    clearQueued = yal.clearYalQueuedSpeech,
    ice = yal.iceprotection
}

local names = {
    airgroundsensor = "airground", totalflighttimesec = "time",
    aircraftcloudcoverage1 = "coverage1", aircraftcloudcoverage2 = "coverage2",
    aircraftcloudcoverage3 = "coverage3", aircraftcloudbase1 = "base1",
    aircraftcloudbase2 = "base2", aircraftcloudbase3 = "base3",
    aircraftcloudtop1 = "top1", aircraftcloudtop2 = "top2",
    aircraftcloudtop3 = "top3", elevation = "elevation",
    fmsflightphase = "phase", aircraftprecipitation = "precipitation",
    aircraftsnow = "snow", aircrafthail = "hail",
    aircraftvisibilitysm = "visibility", radioaltitude = "agl",
    frameice = "iceleft", frameice2 = "iceright", icedelta = "icedelta",
    tatdegc = "tat", satdegc = "sat", verticalspeed = "vvi",
    pressurealtitudeft = "pressurealt", eng1n1percent = "n1left", eng2n1percent = "n1right",
    groundspeed = "gs",
    eng1heatpos = "eng1",
    eng2heatpos = "eng2", wingheatpos = "wing"
}
for field, ref in pairs(names) do yal[field] = ref end
refs.airground = def.OFF
refs.phase = def.FMSFLIGHTPHASE_DESCENT
refs.coverage1 = 0.8
refs.base1 = 200
refs.top1 = 1050
refs.elevation = 1600
refs.vvi = -1200
refs.tat = 5
refs.sat = -5
refs.agl = 5200
refs.pressurealt = 5200
refs.gs = 0
refs.precipitation = 0
refs.snow = 0
refs.hail = 0
refs.visibility = 10
refs.iceleft = 0
refs.iceright = 0
refs.icedelta = 0
refs.eng1 = def.OFF
refs.eng2 = def.OFF
refs.wing = def.OFF

yal.antiIceTemperatureAltitudeRefs = {}
yal.antiIceTemperatureAloftRefs = {}
for index = 1, 6 do
    local altitudeRef = "alt" .. index
    local temperatureRef = "temp" .. index
    yal.antiIceTemperatureAltitudeRefs[index] = altitudeRef
    yal.antiIceTemperatureAloftRefs[index] = temperatureRef
    refs[altitudeRef] = (index - 1) * 1000
    refs[temperatureRef] = -5
end

yal.flightstate = def.FLIGHTSTATEAPPROACH
yal.configvalues = {
    [def.CONFIGAUTOANTIICE] = def.ON,
    [def.CONFIGAUTOFUNCTIONS] = def.ON,
    [def.CONFIGVOICEADVICEONLY] = def.OFF
}
yal.commandtableentry = function() end
yal.clearYalQueuedSpeech = function() end
yal.clearAntiIceSpeech = function() end

refs.time = 0
yal.updateAntiIce()
refs.time = 15
yal.updateAntiIce()
assert(#commands == 2, "auto mode turns on both engine anti-ice switches before the layer")
refs.time = 16
yal.updateAntiIce()
assert(#commands == 2, "auto mode does not repeat commands once switches match")

yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.OFF
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.ON
yal.antiIceRuntime = nil
yal.antiIceWeatherProfileAt = nil
yal.antiIceAdviceState = { engine = {}, wing = {} }
refs.eng1 = def.OFF
refs.eng2 = def.OFF
local advice = {}
yal.queueAntiIceAdvice = function(system, stateName, text)
    advice[#advice + 1] = { system = system, state = stateName, text = text }
end
yal.resetAntiIceAdviceState = function() end
refs.time = 100
yal.updateAntiIce()
refs.time = 115
yal.updateAntiIce()
assert(#commands == 2, "voice advice mode never moves the switches")
assert(#advice == 1 and advice[1].system == "engine" and advice[1].state == "on",
    "voice advice mode announces the anticipated icing layer")

yal.antiIceRuntime = nil
yal.antiIceWeatherProfileAt = nil
refs.elevation = 600
refs.agl = 2000
refs.base1 = 0
refs.top1 = 1000
refs.time = 200
yal.updateAntiIce()
refs.time = 215
yal.updateAntiIce()
assert(#advice == 2 and advice[2].state == "on",
    "current icing below 2500 feet remains actionable in voice mode")

yal.queueAntiIceAdvice = antiIceCallbacks.queue
yal.clearAntiIceSpeech = antiIceCallbacks.clear
yal.resetAntiIceAdviceState = antiIceCallbacks.reset

local queued, history = {}, {}
yal.commandtableentry = function(_, text, key)
    queued[key] = text
    history[#history + 1] = { key = key, text = text }
end
yal.clearYalQueuedSpeech = function(key)
    yal.conditionalSpeech:cancel(key)
    queued[key] = nil
end

local function wingCommandCount()
    local count = 0
    for _, command in ipairs(commands) do
        if command == "laminar/B738/toggle_switch/wing_heat" then count = count + 1 end
    end
    return count
end

local function wingOffSpeechCount()
    local count = 0
    for _, entry in ipairs(history) do
        if (entry.key == "advice:anti_ice:wing" and entry.text == "Wing ice cleared. Set wing anti ice off.")
            or entry.key == "status:anti_ice:wing:off" then
            count = count + 1
        end
    end
    return count
end

local function tick(now)
    refs.time = now
    yal.updateAntiIce()
end

for _, adviceMode in ipairs({ false, true }) do
    yal.configvalues[def.CONFIGVOICEREADBACK] = def.ON
    commands, queued, history = {}, {}, {}
    yal.antiIceRuntime = nil
    yal.antiIceWeatherProfileAt = nil
    yal.antiIceAdviceState = { engine = {}, wing = {} }
    yal.antiIceLastEngineCommandAt = nil
    yal.antiIceLastWingCommandAt = nil
    yal.antiIceWingInhibitWarnedReason = nil
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = adviceMode and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = adviceMode and def.ON or def.OFF
    refs.elevation = 3000
    refs.vvi = -1000
    refs.agl = 9000
    refs.pressurealt = 10000
    refs.coverage1 = 0.8
    refs.base1 = 0
    refs.top1 = 5000
    refs.eng1, refs.eng2 = def.ON, def.ON
    refs.wing = def.OFF
    refs.iceleft, refs.iceright, refs.icedelta = 0.0141, 0, 0.0005336
    tick(0)
    assert(wingCommandCount() == 0 and next(queued) == nil,
        "no wing action or advice before confirmed structural ice")
    tick(6)
    assert(yal.antiIceRuntime.wing_demand == true, "adapter publishes confirmed structural Wing ON")
    if adviceMode then
        assert(wingCommandCount() == 0 and queued["advice:anti_ice:wing"] ~= nil,
            "real advice path queues Wing ON without moving the switch")
        refs.wing = def.ON
        tick(8)
        assert(queued["advice:anti_ice:wing"] == nil,
            "pilot response clears the satisfied Wing ON advice")
    else
        assert(wingCommandCount() == 1 and refs.wing == def.ON,
            "auto path sets Wing ON exactly once")
    end
    refs.iceleft, refs.icedelta = 0, 0.0001402
    tick(10)
    tick(40)
    assert(yal.antiIceRuntime.structural_active == false,
        "measured ice can clear while protection is working")
    tick(200)
    assert(yal.antiIceRuntime.wing_demand == true and wingOffSpeechCount() == 0,
        "ice removal in current icing produces no Wing OFF command or speech")

    refs.icedelta = -0.0001
    refs.elevation, refs.vvi = 1600, -1200
    refs.base1, refs.top1 = 200, 1050
    tick(201)
    tick(301)
    assert(yal.antiIceRuntime.wing_demand == true and wingOffSpeechCount() == 0,
        "actual adapter lookahead bridges the gap before another icing layer")
    refs.coverage1 = 0
    local releaseAt = math.max(302 + yal.antiIceLogic.WING_CLEAR_STABLE_SEC, yal.antiIceRuntime.wing_forecast_until)
    tick(302)
    tick(releaseAt - 1)
    assert(yal.antiIceRuntime.wing_demand == true and wingOffSpeechCount() == 0,
        "adapter holds Wing ON for the full 120-second clear interval")
    queued["advice:anti_ice:wing:on"] = "obsolete wing ON"
    tick(releaseAt)
    assert(yal.antiIceRuntime.wing_demand == false and wingOffSpeechCount() == 1,
        "adapter publishes one normal Wing OFF only after the clear interval")
    assert(queued["advice:anti_ice:wing:on"] == nil and queued["status:anti_ice:wing:on"] == nil,
        "OFF transition removes obsolete keyed Wing ON speech")
    if adviceMode then
        assert(wingCommandCount() == 0 and refs.wing == def.ON
            and queued["advice:anti_ice:wing"] == "Wing ice cleared. Set wing anti ice off.",
            "real voice mode requests Wing OFF without executing it")
    else
        assert(wingCommandCount() == 2 and refs.wing == def.OFF,
            "auto mode executes exactly one Wing ON and one final Wing OFF")
    end
    tick(releaseAt + 60)
    tick(releaseAt + 120)
    assert(wingOffSpeechCount() == 1, "routine Wing OFF is one reminder per episode")
end

for _, adviceMode in ipairs({ false, true }) do
    commands, queued, history = {}, {}, {}
    yal.antiIceRuntime = nil
    yal.antiIceWeatherProfileAt = nil
    yal.antiIceAdviceState = { engine = {}, wing = {} }
    yal.antiIceLastEngineCommandAt = nil
    yal.antiIceLastWingCommandAt = nil
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = adviceMode and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = adviceMode and def.ON or def.OFF
    yal.flightstate = def.FLIGHTSTATEPREFLIGHT
    refs.airground = def.ON
    refs.n1left, refs.n1right = 0, 0
    refs.eng1, refs.eng2, refs.wing = def.OFF, def.OFF, def.OFF
    refs.elevation, refs.agl, refs.pressurealt = 200, -1, 650
    refs.tat, refs.sat, refs.vvi = 15, 5, 0
    refs.precipitation, refs.visibility = 0.1, 10
    refs.iceleft, refs.iceright, refs.icedelta = 0, 0, 0
    refs.coverage1 = 0
    tick(0)
    tick(30)
    assert(#commands == 0 and next(queued) == nil,
        "cold/dark and APU-only preparation never requests engine anti-ice")
    refs.n1right = 20
    tick(31)
    tick(60)
    assert(#commands == 0 and next(queued) == nil,
        "one completed engine start does not replace the both-engines-running authority")

    refs.n1left = 20
    tick(61)
    tick(75)
    assert(#commands == 0 and next(queued) == nil,
        "ground icing completes the existing ON confirmation interval")
    tick(76)
    assert(yal.antiIceRuntime.engine_demand == true,
        "real adapter uses ground OAT rather than warmer TAT and needs no bleed-switch gate")
    assert(wingCommandCount() == 0 and yal.antiIceRuntime.wing_demand == nil,
        "ground engine protection never requests Wing anti-ice")
    if adviceMode then
        assert(#commands == 0 and queued["advice:anti_ice:engine"] ~= nil,
            "Advice mode requests engine anti-ice before taxi without switch movement")
        refs.eng1, refs.eng2 = def.ON, def.ON
        tick(77)
        assert(queued["advice:anti_ice:engine"] == nil,
            "actual pilot response clears the ground Engine ON advice")
    else
        assert(#commands == 2 and refs.eng1 == def.ON and refs.eng2 == def.ON,
            "Auto mode switches only both engine anti-ice systems ON before taxi")
    end
    refs.airground, refs.tat, refs.agl = def.OFF, 5, 100
    refs.phase = def.FMSFLIGHTPHASE_CLIMB
    yal.flightstate = def.FLIGHTSTATEINITIALCLIMB
    local beforeTakeoffSpeech = #history
    tick(78)
    assert(yal.antiIceRuntime.engine_demand == true and #history == beforeTakeoffSpeech,
        "takeoff keeps the established engine demand without a duplicate instruction")

    refs.airground, refs.agl = def.ON, 0
    yal.flightstate = def.FLIGHTSTATETAXITOGATE
    tick(100)
    assert(yal.antiIceRuntime.engine_demand == true,
        "actual landing does not discard required engine protection")
    refs.precipitation = 0
    tick(101)
    tick(131)
    tick(160)
    assert(yal.antiIceRuntime.engine_demand == true,
        "ground clear conditions cannot prematurely turn engine protection OFF")
    queued["advice:anti_ice:engine:on"] = "obsolete engine ON"
    tick(161)
    assert(yal.antiIceRuntime.engine_demand == false
        and queued["advice:anti_ice:engine:on"] == nil,
        "ground OFF transition clears obsolete Engine ON speech")
    if adviceMode then
        assert(#commands == 0 and queued["advice:anti_ice:engine"] ~= nil,
            "Advice mode requests OFF only after the clear latch")
    else
        assert(#commands == 4 and refs.eng1 == def.OFF and refs.eng2 == def.OFF,
            "Auto mode completes one engine ON/OFF cycle without touching Wing")
    end
    refs.n1left, refs.n1right = 0, 0
    tick(162)
    assert(yal.antiIceRuntime.engine_demand == nil and next(queued) == nil,
        "shutdown resets the shared owner and removes old ground advice")
end

for _, adviceMode in ipairs({ false, true }) do
    commands, queued, history = {}, {}, {}
    yal.antiIceRuntime = nil
    yal.antiIceWeatherProfileAt = nil
    yal.antiIceAdviceState = { engine = {}, wing = {} }
    yal.antiIceLastEngineCommandAt = nil
    yal.antiIceLastWingCommandAt = nil
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = adviceMode and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = adviceMode and def.ON or def.OFF
    yal.flightstate = def.FLIGHTSTATETAXITOGATE
    refs.airground = def.ON
    refs.n1left, refs.n1right = 20, 20
    refs.eng1, refs.eng2, refs.wing = def.OFF, def.OFF, def.OFF
    refs.tat, refs.sat, refs.vvi, refs.agl = -4.4, -4.4, 0, 0
    refs.coverage1, refs.precipitation, refs.hail = 0, 0, 0
    refs.visibility, refs.snow = 7.41, 0.0129
    refs.iceleft, refs.iceright, refs.icedelta = 0, 0, 0
    tick(0)
    tick(15)
    assert(yal.antiIceRuntime.engine_demand == true, "snow starts ground protection through the real adapter")
    if adviceMode then
        assert(queued["advice:anti_ice:engine"] ~= nil and #commands == 0,
            "snow ON advice follows the normal Voice Advice Only path")
        refs.eng1, refs.eng2 = def.ON, def.ON
        tick(16)
    end
    local initialCommands, initialSpeech = #commands, #history
    for index, ratio in ipairs({ 0.0065, 0.0101, 0.0099, 0.0107, 0.0129, 0.0054, 0.0103, 0.0118 }) do
        refs.snow = ratio
        for _, offset in ipairs({ 1, 31, 61, 90 }) do
            tick(16 + (index - 1) * 90 + offset)
            assert(yal.antiIceRuntime.engine_demand == true
                and refs.eng1 == def.ON and refs.eng2 == def.ON,
                "recorded ground snow oscillations cannot reverse the engine demand or switches")
            assert(#commands == initialCommands and #history == initialSpeech,
                "matching engine switches produce no extra commands or contradictory speech")
            assert(wingCommandCount() == 0 and yal.antiIceRuntime.wing_demand == nil,
                "ground snow never leaks into the Wing adapter")
        end
    end
    refs.snow = 0.003
    tick(737)
    tick(767)
    tick(796)
    assert(yal.antiIceRuntime.engine_demand == true, "actual adapter retains the full clear delay")
    queued["advice:anti_ice:engine:on"] = "obsolete snow ON"
    tick(797)
    assert(yal.antiIceRuntime.engine_demand == false and queued["advice:anti_ice:engine:on"] == nil,
        "one confirmed clear transition removes obsolete Engine ON speech")
    if adviceMode then
        assert(#commands == 0 and queued["advice:anti_ice:engine"] ~= nil,
            "ground snow clearing advises OFF without moving either engine switch")
    else
        assert(#commands == 4 and refs.eng1 == def.OFF and refs.eng2 == def.OFF,
            "ground snow has one ON and one final OFF command per engine")
    end
    refs.eng1, refs.eng2 = def.OFF, def.OFF
    tick(798)
    refs.snow = 0.0099
    local afterClearCommands, afterClearSpeech = #commands, #history
    tick(800)
    tick(890)
    assert(yal.antiIceRuntime.engine_demand == false
        and #commands == afterClearCommands and #history == afterClearSpeech,
        "post-clear snow inside the hysteresis band cannot re-trigger commands or speech")
end

commands, queued, history = {}, {}, {}
yal.antiIceRuntime = nil
yal.antiIceWeatherProfileAt = nil
yal.antiIceAdviceState = { engine = {}, wing = {} }
yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.OFF
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.ON
refs.airground, refs.tat, refs.sat, refs.agl = def.OFF, 5, 5, 3000
refs.iceleft, refs.iceright, refs.icedelta = 0, 0.02, 0
refs.eng1, refs.eng2, refs.wing = def.OFF, def.OFF, def.OFF
refs.n1left, refs.n1right = 20, 20
tick(200)
tick(206)
assert(queued["advice:anti_ice:wing"] ~= nil, "airborne Wing advice exists before landing")
refs.airground, refs.agl = def.ON, 0
tick(207)
assert(queued["advice:anti_ice:wing"] == nil and #commands == 0,
    "landing removes obsolete Wing speech without a combined ground switch command")
refs.wing = def.ON
yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.ON
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.OFF
tick(208)
assert(refs.wing == def.ON and wingCommandCount() == 0,
    "a manually selected ground Wing switch is outside the Engine owner's authority")
queued["advice:anti_ice:engine:on"] = "obsolete engine ON"
yal.configvalues[def.CONFIGAUTOANTIICE] = def.OFF
tick(209)
assert(next(queued) == nil and #commands == 0,
    "disabling ground protection clears stale advice without moving any switch")

-- The old rotating ground task must no longer act as a second Engine/Wing owner.
commands, queued, history = {}, {}, {}
yal.configvalues[def.CONFIGAUTOANTIICE] = def.ON
yal.ongoingcoretaskindex = 4
yal.iceprotection = function() error("obsolete combined ground anti-ice owner") end
yal.runOneCoreOngoingTask()
assert(yal.ongoingcoretaskindex == 5 and #commands == 0 and next(queued) == nil,
    "reserved ground-task slot preserves the other task cadence without anti-ice actions")

-- A dry release is one report per episode, not one per minute or switch movement.
commands, queued, history = {}, {}, {}
yal.antiIceRuntime, yal.antiIceWeatherProfileAt = nil, nil
yal.antiIceFinalQuiet = false
yal.antiIceAdviceState = { engine = {}, wing = {} }
yal.flightstate = def.FLIGHTSTATEAPPROACH
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.ON
refs.n1left, refs.n1right = 20, 20
refs.airground, refs.phase, refs.agl = def.OFF, def.FMSFLIGHTPHASE_APPROACH, 1600
refs.eng1, refs.eng2, refs.wing = def.ON, def.ON, def.OFF
refs.tat, refs.sat, refs.vvi = 5, 3, -600
refs.coverage1, refs.snow, refs.precipitation, refs.iceright = 0, 0, 0, 0
tick(0)
tick(30)
tick(210)
refs.eng1, refs.eng2 = def.OFF, def.OFF
tick(211)
refs.eng1, refs.eng2 = def.ON, def.ON
tick(271)
assert(#history == 1 and history[1].text == "Icing conditions clear. Set engine anti ice off.")
refs.precipitation = 0.2
tick(272)
tick(287)
refs.precipitation = 0
tick(288)
tick(318)
tick(498)
assert(#history == 2, "a genuine new icing episode re-arms the clear advice")
refs.tat = 15
tick(500)
tick(506)
tick(570)
assert(#history == 4 and history[4].text == "T A T above 10 degrees. Set engine anti ice off.",
    "temperature OFF advice retains its repeat cadence")

local pending = yal.conditionalSpeech.records["advice:anti_ice:engine"]
refs.agl = 1000
assert(not yal.conditionalSpeech:valid(pending), "queued advice invalid before the next weather tick")
tick(571)
assert(next(queued) == nil, "entering quiet final removes pending speech")
refs.agl = 1050
tick(631)
assert(#history == 4, "RA fluctuations cannot unmute approach")
refs.airground, refs.agl = def.ON, 0
refs.gs = 100
refs.sat = 12
tick(632)
tick(692)
assert(#history == 4, "no touchdown replay of unanswered final advice")

-- Auto also defers switch actions during final/touchdown, then uses the current rollout demand.
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.OFF
yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.ON
refs.airground, refs.agl = def.OFF, 300
refs.iceright, refs.wing = 0.02, def.ON
tick(695)
tick(701)
assert(refs.eng1 == def.ON and refs.eng2 == def.ON and refs.wing == def.ON
    and #history == 4, "final inhibits routine automatic commands as well as speech")
refs.airground, refs.agl, refs.gs = def.ON, 0, 100
tick(702)
assert(#commands == 0 and #history == 4, "touchdown/high-speed rollout remains quiet and does not move switches")
refs.gs = 44
tick(703)
assert(#commands == 0 and #history == 4, "low speed alone cannot end the landing quiet phase")
yal.flightstate = def.FLIGHTSTATETAXITOGATE
tick(704)
assert(refs.eng1 == def.OFF and refs.eng2 == def.OFF and refs.wing == def.OFF and #commands == 3,
    "After Landing state resumes automatic actions from current ground demand")
refs.airground, refs.agl = def.OFF, 300
refs.phase = def.FMSFLIGHTPHASE_GO_AROUND
tick(705)
assert(not yal.isAntiIceSpeechQuiet(), "actual go-around immediately releases final-only speech inhibition")
tick(711)
assert(queued["caution:anti_ice:wing:inhibited"], "go-around evaluates current icing instead of replaying final advice")
-- CYVR: wet climb through a transient warm TAT, without delaying switch commands.
for _, scenario in ipairs({ "recovers", "stays warm", "forecast lost", "no forecast", "descent", "auto" }) do
    commands, queued, history = {}, {}, {}
    yal.antiIceRuntime, yal.antiIceWeatherProfileAt = nil, nil
    yal.antiIceAdviceState = { engine = {}, wing = {} }
    yal.flightstate = scenario == "descent" and def.FLIGHTSTATEAPPROACH or def.FLIGHTSTATEINITIALCLIMB
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = scenario == "auto" and def.OFF or def.ON
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = scenario == "auto" and def.ON or def.OFF
    refs.airground, refs.phase = def.OFF, def.FMSFLIGHTPHASE_TAKEOFF
    refs.eng1, refs.eng2, refs.wing = def.ON, def.ON, def.OFF
    refs.snow, refs.hail, refs.iceleft, refs.iceright, refs.icedelta = 0, 0, 0, 0, 0
    refs.agl, refs.elevation, refs.vvi = 1500, 500, 3230
    refs.precipitation, refs.coverage1 = 0.0325, 0
    for i = 1, 6 do refs["temp" .. i] = 10 - (i-1) * 6 end
    if scenario == "no forecast" then refs.vvi = 0 end
    refs.sat, refs.tat = 8.8, 9.5
    tick(0)
    tick(15)
    refs.tat = 12.1
    tick(16)
    tick(22)
    assert(yal.antiIceRuntime.engine_demand == false and yal.antiIceRuntime.engine_reason == "tat-above-10")
    local key = "advice:anti_ice:engine"
    if scenario == "auto" then
        assert(#commands == 2 and refs.eng1 == def.OFF and refs.eng2 == def.OFF, "Auto switches OFF immediately")
    elseif scenario == "no forecast" or scenario == "descent" then
        assert(queued[key] == "T A T above 10 degrees. Set engine anti ice off.", "no deferral: " .. scenario)
    else
        assert(yal.antiIceRuntime.lookahead.thermal_entry_sec == 25 and not queued[key], "CYVR forecast holds advice")
        if scenario == "recovers" then
            refs.tat = 10.3
            tick(38)
            assert(yal.antiIceRuntime.engine_reason == "tat-above-10" and not queued[key],
                "wet at raw TAT 10.3 must not be called icing clear")
            refs.tat = 9.9
            tick(41)
            tick(56)
            assert(yal.antiIceRuntime.engine_demand and #history == 0, "no OFF or redundant ON during recovery")
        elseif scenario == "stays warm" then
            tick(51)
            assert(not queued[key], "wait has not expired")
            tick(52)
            assert(queued[key] == "T A T above 10 degrees. Set engine anti ice off.", "absolute 30-second limit")
        else
            refs.vvi = 0
            tick(24)
            assert(queued[key] == "T A T above 10 degrees. Set engine anti ice off.", "lost forecast releases now")
        end
        assert(#commands == 0, "advice mode never switches engines")
    end
end
-- Replay ENZV-ENHF profile revisions through the real adapter and command table.
yal.commandtableentry, yal.clearYalQueuedSpeech = antiIceCallbacks.entry, antiIceCallbacks.clearQueued
yal.iceprotection = antiIceCallbacks.ice
local sinkMode, sent, cancelled = "legacy", {}, {}
helpers.conditionalSpeakStringMode = function() return sinkMode end
helpers.speakConditional = function(text, _, key)
    sent[#sent + 1] = { text = text, key = key }
    return true
end
helpers.clearSpeakStringSink = function(key, scope)
    cancelled[#cancelled + 1] = { key = key, scope = scope }
    return true
end

local function resetReplay(adviceMode, mode)
    sinkMode, commands, sent, cancelled = mode, {}, {}, {}
    yal.commandtable = {}
    require("conditional_speech").attach(yal, def, helpers)
    yal.antiIceRuntime, yal.antiIceWeatherProfileAt, yal.antiIceMode = nil, nil, nil
    yal.antiIceFinalQuiet = false
    yal.antiIceAdviceState = { engine = {}, wing = {} }
    yal.antiIceLastEngineCommandAt, yal.antiIceLastWingCommandAt = nil, nil
    yal.antiIceWingInhibitWarnedReason = nil
    yal.flightstate = def.FLIGHTSTATEAPPROACH
    yal.configvalues[def.CONFIGAUTOANTIICE] = def.ON
    yal.configvalues[def.CONFIGAUTOFUNCTIONS] = adviceMode and def.OFF or def.ON
    yal.configvalues[def.CONFIGVOICEADVICEONLY] = adviceMode and def.ON or def.OFF
    refs.airground, refs.phase = def.OFF, def.FMSFLIGHTPHASE_DESCENT
    refs.n1left, refs.n1right, refs.eng1, refs.eng2, refs.wing = 20, 20, 0, 0, 0
    refs.precipitation, refs.snow, refs.hail, refs.iceleft, refs.iceright, refs.icedelta = 0, 0, 0, 0, 0, -0.0001
    refs.visibility, refs.agl, refs.pressurealt = 11.57, 31175, 31500
    refs.coverage1, refs.coverage2, refs.coverage3 = 0.69, 0.67, 0.06
    refs.base1, refs.base2, refs.base3 = 205, 3717, 6430
    refs.top1, refs.top2, refs.top3 = 2409, 7432, 8394
    refs.elevation, refs.vvi, refs.tat, refs.sat = 9580, -4233, -28.3, -56.3
    for i = 1, 13 do
        yal.antiIceTemperatureAltitudeRefs[i] = "alt" .. i
        yal.antiIceTemperatureAloftRefs[i] = "temp" .. i
        refs["alt" .. i], refs["temp" .. i] = (i - 1) * 1000, 15 - (i - 1) * 6.5
    end
end

local function pendingKey(key)
    for _, entry in ipairs(yal.commandtable) do
        if entry[3] == key then return entry end
    end
end

for _, mode in ipairs({ "legacy", "managed" }) do
    for _, adviceMode in ipairs({ false, true }) do
        resetReplay(adviceMode, mode)
        refs.coverage2 = 0
        tick(-30)
        refs.coverage2 = 0.67
        tick(0)
        tick(15)
        local forecast = yal.antiIceRuntime.lookahead
        assert(forecast.entry_sec == 100 and math.abs(forecast.exit_sec - 270) <= 5,
            "recorded geometry reproduces forecast-only ON: " .. tostring(forecast.entry_sec) .. "/" .. tostring(forecast.exit_sec))
        assert(yal.antiIceRuntime.engine_demand and yal.antiIceRuntime.moisture_active == false)
        local onRecord = yal.conditionalSpeech.records["advice:anti_ice:engine"]
        if adviceMode then
            assert(onRecord and pendingKey(onRecord.key), "real command table contains the ON advice")
            assert(yal.conditionalSpeech:dispatch(onRecord, pendingKey(onRecord.key)[2]))
            refs.eng1, refs.eng2 = def.ON, def.ON
            tick(16)
            assert(not pendingKey(onRecord.key) and not yal.conditionalSpeech:valid(onRecord),
                "pilot response removes local and managed external ON advice")
            if mode == "managed" then
                local found = false
                for _, item in ipairs(cancelled) do
                    if item.key == onRecord.key and item.scope == 1 then found = true end
                end
                assert(found, "managed cancellation is targeted, never source-wide")
            end
        else
            assert(#commands == 2 and refs.eng1 == def.ON and refs.eng2 == def.ON)
        end

        -- 09:40:34: valid but empty, not a missing-data case.
        refs.elevation, refs.vvi, refs.tat, refs.sat = 8400, -3145, -25.7, -53.7
        refs.coverage1, refs.coverage2, refs.coverage3 = 0.73, 0.30, 0
        refs.base1, refs.base2, refs.base3 = 227, 4130, 7315
        refs.top1, refs.top2, refs.top3 = 2497, 8012, 8534
        for t = 17, 95 do
            tick(t)
            assert(yal.antiIceRuntime.lookahead.valid and not yal.antiIceRuntime.lookahead.entry_sec)
            assert(yal.antiIceRuntime.engine_demand, "valid-empty revision cannot cause the logged premature OFF")
        end
        -- 09:40:52: current corridor returns; 09:40:58: coverage drops again.
        refs.elevation, refs.vvi, refs.coverage2 = 8080, -2307, 0.67
        refs.base2, refs.top2 = 4244, 8149
        tick(96)
        assert(yal.antiIceRuntime.lookahead.entry_sec == 0)
        refs.elevation, refs.vvi, refs.coverage2 = 8025, -1821, 0.37
        tick(102)
        refs.elevation, refs.vvi, refs.coverage2 = 7650, -3214, 0.63
        refs.base2, refs.top2 = 4193, 8081
        tick(120)
        assert(yal.antiIceRuntime.engine_demand and #commands == (adviceMode and 0 or 2),
            "returning corridor keeps one continuous episode, not ON/OFF/ON")
        for _, entry in ipairs(yal.commandtable) do
            assert(not entry[2]:find("anti ice off", 1, true) and not entry[2]:find("Anti Ice Off", 1, true))
        end

        local acceptedUntil = yal.antiIceRuntime.engine_forecast_until
        refs.coverage1, refs.coverage2, refs.coverage3, refs.vvi = 0, 0, 0, 0
        tick(121)
        tick(151)
        local releaseAt = math.max(151 + yal.antiIceLogic.ENGINE_AIRBORNE_CLEAR_STABLE_SEC, acceptedUntil)
        tick(releaseAt - 1)
        assert(yal.antiIceRuntime.engine_demand, "hold/level-off does not erase the accepted corridor")
        tick(releaseAt)
        assert(yal.antiIceRuntime.engine_demand == false, "stable dry hold eventually releases protection")
        if adviceMode then
            local off = pendingKey("advice:anti_ice:engine")
            assert(off and off[2] == "Icing conditions clear. Set engine anti ice off.")
            assert(not yal.conditionalSpeech:dispatch(onRecord, "obsolete ON"), "withdrawn generation cannot replay")
            assert(yal.conditionalSpeech:dispatch(off.conditional, off[2]))
            local sentCount = #sent
            tick(releaseAt + 60)
            assert(#sent == sentCount and not pendingKey(off[3]), "routine OFF is not repeated after dispatch")
        else
            assert(#commands == 4 and refs.eng1 == def.OFF and refs.eng2 == def.OFF)
        end
    end
end

-- Upstream: no port API or usable optional vertical profile is required for actual icing.
resetReplay(true, "legacy")
yal.antiIceTemperatureAltitudeRefs, yal.antiIceTemperatureAloftRefs = {}, {}
refs.precipitation, refs.tat, refs.sat = 0.02, 5, -5
tick(0)
tick(15)
assert(yal.antiIceRuntime.engine_demand and not yal.antiIceRuntime.lookahead.valid)
local adviceRecord = yal.conditionalSpeech.records["advice:anti_ice:engine"]
assert(adviceRecord and pendingKey(adviceRecord.key))
yal.configvalues[def.CONFIGVOICEADVICEONLY], yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.OFF, def.ON
assert(not yal.conditionalSpeech:valid(adviceRecord), "mode change invalidates advice before weather tick")
tick(16)
assert(#commands == 2 and refs.eng1 == def.ON and refs.eng2 == def.ON and not pendingKey(adviceRecord.key),
    "Advice-to-Auto transfers ownership without stale advice")
yal.configvalues[def.CONFIGVOICEADVICEONLY], yal.configvalues[def.CONFIGAUTOFUNCTIONS] = def.ON, def.OFF
refs.eng1, refs.eng2 = def.OFF, def.OFF
tick(17)
assert(not pendingKey("status:anti_ice:engine:on") and pendingKey(adviceRecord.key),
    "Auto-to-Advice clears old status and uses the same demand without moving switches")
refs.precipitation, refs.hail = 0, 0.02
tick(18)
assert(yal.conditionalSpeech:valid(yal.conditionalSpeech.records[adviceRecord.key]),
    "same ON instruction stays valid when its moisture source changes")
yal.configvalues[def.CONFIGAUTOANTIICE] = def.OFF
tick(19)
assert(not next(yal.conditionalSpeech.records) and #yal.commandtable == 0 and #commands == 2,
    "disable cancels pending advice and status without a switch action")

-- Final, touchdown and rollout stay quiet until After Landing starts, including a bounce.
for _, adviceMode in ipairs({ false, true }) do
    resetReplay(adviceMode, "managed")
    refs.tat, refs.sat, refs.precipitation, refs.iceleft = 5, -5, 0.02, 0.02
    refs.eng1, refs.eng2, refs.wing, refs.agl = def.ON, def.ON, def.ON, 2000
    tick(0)
    refs.agl, refs.tat = 800, 15
    tick(1)
    tick(7)
    assert(not yal.antiIceRuntime.engine_demand and not yal.antiIceRuntime.wing_demand)
    assert(#commands == 0 and #yal.commandtable == 0, "Short Final defers both actions and speech")
    refs.airground, refs.gs, refs.sat, refs.agl = def.ON, 140, 15, 0
    tick(8)
    refs.airground, refs.agl = def.OFF, 50
    tick(9)
    assert(yal.isAntiIceSpeechQuiet(), "a touchdown bounce cannot unmute anti-ice")
    refs.airground, refs.gs, refs.agl = def.ON, 80, 0
    tick(10)
    refs.gs = 45
    tick(11)
    assert(#commands == 0 and #yal.commandtable == 0, "high-speed rollout and the 45-knot boundary remain quiet")
    refs.gs = 44
    tick(12)
    refs.gs = 0
    tick(13)
    assert(#commands == 0 and #yal.commandtable == 0, "even stopped remains quiet before After Landing")
    yal.flightstate = def.FLIGHTSTATETAXITOGATE
    tick(14)
    if adviceMode then
        assert(#commands == 0 and pendingKey("advice:anti_ice:engine")
            and pendingKey("advice:anti_ice:wing")[2] == "Set wing anti ice off.",
            "After Landing advises the current engine/wing state without executing it")
    else
        assert(#commands == 3 and refs.eng1 == def.OFF and refs.eng2 == def.OFF and refs.wing == def.OFF,
            "After Landing completes the deferred OFF exactly once per switch")
    end
    refs.eng1, refs.eng2, refs.wing = def.OFF, def.OFF, def.OFF
    tick(15)
    assert(not pendingKey("advice:anti_ice:engine") and not pendingKey("advice:anti_ice:wing"),
        "satisfied rollout advice cannot linger; Auto readbacks retain their existing one-off semantics")
    refs.wing = def.ON
    tick(16)
    assert(yal.antiIceRuntime.wing_demand == nil and refs.wing == def.ON,
        "a later manual ground Wing selection is not a deferred landing action")
end

-- Both real shutdown steps defer to the active ground owner, never a conflicting dry METAR.
_G.yal = yal
helpers.formatcgvalue = tostring
local legacyWet = false
helpers.isGroundIcingCondition = function() return legacyWet end
assert(require("proceduredata").fillProcedureTable())
yal.desmetar = { decodedmetar = {} }
refs.airground, refs.n1left, refs.n1right, refs.sat, refs.tat = def.ON, 20, 20, 5, 5
yal.configvalues[def.CONFIGAUTOANTIICE] = def.ON
yal.antiIceRuntime = { context_active = true, airborne = false, engine_demand = true }
for _, id in ipairs({ def.TURNAROUNDENGINESHUTDOWNPROCEDURE, def.FINALENGINESHUTDOWNPROCEDURE }) do
    local step = yal.proceduretable[id].steps.ice_off
    assert(step.skipIf(), "shutdown cannot order OFF against active ground protection")
    yal.antiIceRuntime.engine_demand = nil
    assert(step.skipIf(), "pending confirmation is not proof of dry ground")
    yal.antiIceRuntime.engine_demand = false
    assert(not step.skipIf(), "confirmed clear ground allows shutdown OFF")
    yal.configvalues[def.CONFIGAUTOANTIICE] = def.OFF
    legacyWet = true
    assert(step.skipIf(), "inactive owner preserves the legacy METAR icing guard")
    legacyWet = false
    assert(not step.skipIf(), "inactive dry legacy guard allows normal shutdown")
    yal.configvalues[def.CONFIGAUTOANTIICE] = def.ON
    yal.antiIceRuntime.engine_demand = true
end

-- Real automatic/manual procedure acceptance is the authority, not speed or a trigger attempt.
yal.battery, yal.flightstatedr = "battery", "flightstate"
local savedResetLoop, savedSaveLoop = yal.resetLoopState, yal.saveLoopState
yal.resetLoopState = function(loop) loop.stepindex, loop.speechEpoch = 0, (loop.speechEpoch or 0) + 1 end
yal.saveLoopState = function() end
for _, adviceMode in ipairs({ false, true }) do
    for _, manual in ipairs({ false, true }) do
        for _, demand in ipairs({ "on", "off", "satisfied" }) do
            resetReplay(adviceMode, manual and "legacy" or "managed")
            refs.battery = def.ON
            refs.agl, refs.gs, refs.tat, refs.sat, refs.precipitation = 800, 120, 5, -5, 0.02
            refs.eng1, refs.eng2, refs.wing = def.ON, def.ON, def.ON
            if demand == "on" then refs.eng1, refs.eng2, refs.wing = def.OFF, def.OFF, def.OFF end
            tick(0)
            if demand == "off" then refs.tat = 15 end
            tick(6)
            tick(15)
            assert(#commands == 0 and #yal.commandtable == 0, "Short Final defers current ON/OFF needs")
            refs.airground, refs.agl, refs.gs, refs.sat = def.ON, 0, 44, demand == "off" and 15 or 5
            -- Satisfied ground state includes Wing OFF, the normal landed configuration.
            if demand == "satisfied" then refs.wing = def.OFF end
            tick(16)
            refs.gs = 0
            tick(60)
            assert(yal.isAntiIceSpeechQuiet() and #commands == 0 and #yal.commandtable == 0,
                "touchdown, slow rollout and a stop do not free the landing gate")
            yal.antiIceFinalQuiet = false
            assert(yal.isAntiIceSpeechQuiet(), "reload before After Landing remains quiet without a remembered latch")

            local proc = yal.proceduretable[def.AFTERLANDINGPROCEDURE]
            proc.set = false
            yal.loopStateTables = { { lock = def.NOPROCEDURE } }
            yal.procedureloop1 = yal.loopStateTables[1]
            yal.loopStateTables[1].lock = def.BEFORETAXIPROCEDURE
            assert(not yal.triggerprocedure(def.AFTERLANDINGPROCEDURE, manual), "busy loop rejects start")
            tick(61)
            assert(yal.flightstate == def.FLIGHTSTATEAPPROACH and yal.isAntiIceSpeechQuiet() and #commands == 0,
                "an unsuccessful After Landing attempt cannot release anti-ice")
            assert(not pendingKey("advice:anti_ice:engine") and not pendingKey("advice:anti_ice:wing"))
            yal.loopStateTables[1].lock = def.NOPROCEDURE
            assert(yal.triggerprocedure(def.AFTERLANDINGPROCEDURE, manual))
            assert(yal.flightstate == def.FLIGHTSTATETAXITOGATE and refs.flightstate == def.FLIGHTSTATETAXITOGATE
                and yal.loopStateTables[1].lock == def.AFTERLANDINGPROCEDURE and not yal.isAntiIceSpeechQuiet(),
                "real accepted automatic/manual start releases the gate immediately")
            tick(62)
            local target = demand == "off" and def.OFF or def.ON
            if adviceMode then
                assert(#commands == 0, "Advice mode never moves switches after procedure start")
                local entry = pendingKey("advice:anti_ice:engine")
                assert((demand == "satisfied" and entry == nil) or (entry and entry.conditional
                    and yal.conditionalSpeech:valid(entry.conditional)), "only current unsatisfied demand is advised")
            else
                assert(refs.eng1 == target and refs.eng2 == target
                    and #commands == (demand == "off" and 3 or demand == "on" and 2 or 0),
                    "Auto applies only the current demand after accepted procedure start")
            end
            -- An already accepted state stays released if the procedure is stopped or YAL is reloaded.
            yal.loopStateTables[1].lock = def.NOPROCEDURE
            yal.antiIceFinalQuiet = true
            assert(not yal.isAntiIceSpeechQuiet(), "release follows persisted flight state, not a live loop lock")
            yal.flightstate = def.FLIGHTSTATEPREFLIGHT
            assert(not yal.isAntiIceSpeechQuiet(), "a new preflight does not inherit the landing quiet latch")
        end
    end
end
yal.resetLoopState, yal.saveLoopState = savedResetLoop, savedSaveLoop
print("test_anti_ice_adapter: all checks passed")
