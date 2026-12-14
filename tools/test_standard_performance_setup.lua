package.path = "data/modules/Custom Module/?.lua;" .. package.path

local migratedSettings = nil

sasl = {
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    getProjectPath = function() return "/tmp/YAL" end,
    readConfig = function()
        return migratedSettings or { CUSTOMAPPROACHCALC = 1 }
    end,
    writeConfig = function(_, _, values)
        migratedSettings = values
        return true
    end,
    logDebug = function() end,
    logWarning = function() end,
    gl = { loadFont = function() return 1 end }
}

local values = {}
function get(ref) return values[ref] end
function set(ref, value) values[ref] = value end

local def = require("definitions")
local realRename = os.rename
os.rename = function(from, to)
    local path = def.XPOUTPUTPATH .. "preferences" .. def.OSSEPARATOR .. "YAL.prf"
    if from == path .. ".tmp" and to == path then return true end
    return realRename(from, to)
end
local settings = require("settings")
os.rename = realRename

assert(settings.appSettings.CUSTOMAPPROACHCALC == nil, "retired setting must not remain in memory")
assert(migratedSettings and migratedSettings.CUSTOMAPPROACHCALC == nil, "retired setting must be removed on write")

local commanded = nil
local windCorrection = 3
local runwayHeading = 270
local departureRunwayHeading = 250
package.loaded.helpers = {
    addspaces = function(value) return tostring(value) end,
    calculateApproachWindCorrection = function(runwayHeading)
        assert(runwayHeading == 270, "wind correction should use destination runway heading")
        return windCorrection
    end,
    command_once = function(command) commanded = command end,
    convflaplevertoflappos = function(value) return value end,
    formatcgvalue = function(value)
        local number = tonumber(value)
        if number and number > 0 then return tostring(number) end
        return nil
    end,
    isvalidicao = function(value) return type(value) == "string" and #value == 4 end,
    isvalidrwy = function(value) return type(value) == "string" and #value > 0 end,
    logInfoTS = function() end,
    padNumberWithZerosStrict = function(value, length)
        return string.format("%0" .. tostring(length) .. "d", value)
    end,
    roundnumber = function(value) return math.floor(value + 0.5) end
}
package.loaded.refdata = {}

yal = {
    appflaps = "appflaps",
    appflapsset = "appflapsset",
    approachspeed = "approachspeed",
    appvrefcalc = "appvrefcalc",
    autobrakepos = "autobrakepos",
    calctakeoffcg = "calctakeoffcg",
    depicao = "depicao",
    deprwy = "deprwy",
    desicao = "desicao",
    desrwy = "desrwy",
    flapleverpos = "flapleverpos",
    fmccg = "fmccg",
    aphdgselstat = "aphdgselstat",
    mcpheading = "mcpheading",
    mcpspeed = "mcpspeed",
    tabcg = "tabcg",
    toflaps = "toflaps",
    vref = "vref",
    vref30 = "vref30",
    vrefapproachwindcorr = "vrefapproachwindcorr",
    configvalues = {
        [def.CONFIGVOICEADVICEONLY] = def.ON,
        [def.CONFIGFMCAUTOMATION] = def.ON,
    },
    getDepartureRunwayHeadingMag = function() return departureRunwayHeading end,
    getDestinationRunwayHeadingMag = function() return runwayHeading end,
    loopStateTables = {
        [1] = { lock = def.BEFORETAXIPROCEDURE },
        [2] = { lock = def.NOPROCEDURE },
        [3] = { lock = def.NOPROCEDURE },
    },
}

local proceduredata = require("proceduredata")
assert(proceduredata.fillProcedureTable())

local setVref = yal.proceduretable[def.SETVREFPROCEDURE].steps.calculate_vref
local vrefLoop = {}
values.appflaps = 40
values.vref = 141.4
values.vref30 = 138
setVref.action(vrefLoop)
assert(vrefLoop.appflapscalc == 40, "existing approach flaps should be preserved")
assert(vrefLoop.appvrefcalc == 141.4, "existing VREF should be preserved")
assert(vrefLoop.appflapscalcstring == "40", "approach flaps should use FMC formatting")
assert(vrefLoop.appvrefcalcstring == "141", "VREF should be rounded for FMC input")

vrefLoop = {}
values.appflaps = 0
values.vref = 0
values.vref30 = 137.6
setVref.action(vrefLoop)
assert(vrefLoop.appflapscalc == 30, "missing approach flaps should fall back to 30")
assert(vrefLoop.appvrefcalc == 137.6, "missing VREF should fall back to FMC VREF30")
assert(vrefLoop.appvrefcalcstring == "138", "fallback VREF should be rounded for FMC input")

local windStep = yal.proceduretable[def.SETWINDCORRPROCEDURE].steps.calculate_windcorr
local windLoop = {}
windStep.action(windLoop)
assert(windLoop.appwindcorr == 5, "positive wind correction below five should use minimum five")
assert(windLoop.appwindcorrstring == "05", "wind correction should retain two-digit FMC formatting")
windCorrection = nil
windStep.action(windLoop)
assert(windLoop.appwindcorr == nil and windLoop.appwindcorrstring == nil, "missing wind data should clear the target")

local autobrakeStep = yal.proceduretable[def.SETAUTOBRAKEPROCEDURE].steps.set_autobrake
values.autobrakepos = def.AUTOBRAKEOFF
assert(autobrakeStep.check() == false, "autobrake OFF should require pilot selection")
assert(autobrakeStep.advice() == "Set Auto Brake", "autobrake advice should not invent a setting")
autobrakeStep.action()
assert(values.autobrakepos == def.AUTOBRAKEOFF, "standard autobrake path must not change the selector")
values.autobrakepos = def.AUTOBRAKE3
assert(autobrakeStep.check() == true, "any selected landing autobrake setting should pass")
assert(autobrakeStep.confirm() == "Auto Brake checked 3", "selected autobrake should be confirmed")

local takeoffCalc = yal.proceduretable[def.SETTOFLAPSPROCEDURE].steps.calculate_flaps
local takeoffLoop = {}
values.toflaps = 10
values.tabcg = 0
values.calctakeoffcg = 0
values.fmccg = 0
takeoffCalc.action(takeoffLoop)
assert(takeoffLoop.toflapscalc == 10, "existing FMC takeoff flaps should be preserved")
assert(takeoffLoop.flapsPreSet == true, "existing FMC takeoff flaps should be treated as preset")

takeoffLoop = {}
values.toflaps = 0
takeoffCalc.action(takeoffLoop)
assert(takeoffLoop.toflapscalc == 5, "missing FMC takeoff flaps should use standard flaps 5")
assert(takeoffLoop.flapsPreSet == true, "standard fallback should retain existing procedure sequencing")

local beforeTaxiFlaps = yal.proceduretable[def.BEFORETAXIPROCEDURE].steps.set_flaps_takeoff
values.toflaps = 0
values.flapleverpos = 5
commanded = nil
assert(beforeTaxiFlaps.check() == true, "Before Taxi should accept any positive takeoff flap without FMC target")
beforeTaxiFlaps.action()
assert(commanded == nil, "Before Taxi must not invent a takeoff flap target")
assert(beforeTaxiFlaps.confirm() == "Takeoff Flaps checked", "generic takeoff flaps should be confirmed generically")

values.toflaps = 10
values.flapleverpos = 5
assert(beforeTaxiFlaps.check() == false, "Before Taxi should enforce a positive FMC target")
beforeTaxiFlaps.action()
assert(commanded == "laminar/B738/push_button/flaps_10", "Before Taxi should command the FMC target")

local beforeTakeoffHeading = yal.proceduretable[def.BEFORETAKEOFFPROCEDURE].steps.check_mcp_heading
values.depicao = "EDDF"
values.deprwy = "25C"
values.mcpheading = 240
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.OFF
assert(beforeTakeoffHeading.check() == false, "Before Takeoff must detect an incorrect MCP heading in Auto mode")
beforeTakeoffHeading.action()
assert(values.mcpheading == 250, "Before Takeoff must own the Auto-mode MCP heading action")
values.mcpheading = 240
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.ON
beforeTakeoffHeading.action()
assert(values.mcpheading == 240, "Voice Advice Only must not change MCP heading")
assert(beforeTakeoffHeading.advice() == "Set M C P Heading 250", "Voice Advice Only must retain MCP heading advice")

local vappStep = yal.proceduretable[def.RADIOALTITUDEB1000PROCEDURE].steps.check_mcp_speed_vapp
values.approachspeed = 125
values.vref = 125.6
values.vrefapproachwindcorr = 5
values.mcpspeed = 130
assert(yal.getApproachMcpSpeedTarget() == 130, "VAPP should use selected APP REF speed instead of generic FMS VREF")
assert(vappStep.check() == true, "selected VREF plus wind correction should satisfy VAPP")
assert(vappStep.advice() == "Set M C P Speed 130", "VAPP advice should match the discrete FMC values")

values.approachspeed = 124.6
values.vrefapproachwindcorr = 4.6
values.mcpspeed = 129.9998
assert(yal.getApproachMcpSpeedTarget() == 130, "VREF and wind correction should use FMC whole-knot rounding")
assert(vappStep.check() == true, "MCP float noise should not create a one-knot mismatch")
assert(vappStep.confirm() == "M C P Speed checked 130", "MCP confirmation should use the normalized whole-knot value")

values.approachspeed = 0
values.vref = 124.6
values.vrefapproachwindcorr = 5
assert(yal.getApproachMcpSpeedTarget() == 130, "generic FMS VREF should remain the compatibility fallback")

values.approachspeed = 125
values.mcpspeed = 129
assert(vappStep.check() == false, "uncorrected VREF should not satisfy corrected VAPP")
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.OFF
assert(vappStep.check() == true, "automatic mode should set the resolved VAPP target")
assert(values.mcpspeed == 130, "automatic mode should write the discrete FMC-equivalent VAPP target")

local landingFlapsStep = yal.proceduretable[def.RADIOALTITUDEB1000PROCEDURE].steps.set_app_flaps
local landingFlapsLoop = {}
values.appflaps = 15
values.appflapsset = def.OFF
values.flapleverpos = 30
commanded = nil
assert(landingFlapsStep.check(landingFlapsLoop) == false, "FMC Flaps 15 must not accept actual Flaps 30")
assert(
    landingFlapsStep.advice() == "Landing flaps and V REF mismatch. F M C Flaps 15, actual Flaps 30",
    "final mismatch advice should report both targets instead of requesting retraction"
)
landingFlapsStep.action(landingFlapsLoop)
assert(commanded == nil, "B1000 must never retract landing flaps to a lower FMC target")

local goAroundFlapsStep = yal.proceduretable[def.GOAROUNDPROCEDURE].steps.set_flaps_15
values.flapleverpos = def.FLAPS30
commanded = nil
assert(goAroundFlapsStep.check() == false, "Go Around must not accept Flaps 30 as Flaps 15")
assert(goAroundFlapsStep.advice == "Set Flaps 15", "Go Around should own the Flaps 15 advice")
goAroundFlapsStep.action()
assert(commanded == "laminar/B738/push_button/flaps_15", "Go Around Auto mode should command Flaps 15")
values.flapleverpos = def.FLAPS15
assert(goAroundFlapsStep.check() == true, "Go Around Flaps 15 step should pass only at Flaps 15")

local headingStep = yal.proceduretable[def.RADIOALTITUDEB1000PROCEDURE].steps.set_mcp_heading
runwayHeading = 273
values.desicao = "ENSB"
values.desrwy = "27"
values.aphdgselstat = def.OFF
values.mcpheading = 276
yal.approachCourseMag = 276
yal.approachNavType = def.NAVTYPERNAV
assert(headingStep.check() == false, "final approach course must not satisfy the runway-heading check")
assert(headingStep.advice() == "Set M C P Heading 273", "B1000 advice must use magnetic runway heading")
headingStep.action()
assert(values.mcpheading == 273, "automatic B1000 handling must set magnetic runway heading")
assert(headingStep.confirm({}) == "M C P Heading checked 273", "B1000 confirmation must report runway heading")

print("test_standard_performance_setup: all checks passed")
