package.path = "data/modules/Custom Module/?.lua;" .. package.path

sasl = {
    getOS = function() return "Linux" end,
    getProjectName = function() return "YAL" end,
    getXPlanePath = function() return "/tmp/X-Plane" end,
    getProjectPath = function() return "/tmp/YAL" end,
    getXPVersion = function() return 12000 end,
    gl = { loadFont = function() return 1 end }
}

package.preload.ffi = function()
    return {
        os = "OSX",
        load = function() return {} end,
        cdef = function() end
    }
end

NO_PLUGIN_ID = -1
function globalProperty(name) return name end

local values = {}
function get(ref) return values[ref] end
function set(ref, value) values[ref] = value end
function isProperty(ref) return ref ~= nil and values[ref] ~= nil end

local def = require("definitions")
local realRefdata = require("refdata")
local realHelpers = require("helpers")
local productionHelpers = {
    cleanstring = realHelpers.cleanstring,
    logInfoTS = function() end,
    logDebugTS = function() end
}
realRefdata.initialize({}, productionHelpers)

local function findUpvalue(fn, wanted, seen)
    seen = seen or {}
    if seen[fn] then return nil end
    seen[fn] = true
    for index = 1, 100 do
        local name, value = debug.getupvalue(fn, index)
        if not name then break end
        if name == wanted then return value end
        if type(value) == "function" then
            local nested = findUpvalue(value, wanted, seen)
            if nested then return nested end
        end
    end
    return nil
end

local function copy(source)
    local result = {}
    for key, value in pairs(source) do result[key] = value end
    return result
end

local lgskQ01 = {
    api_version = 2,
    update_seq = 2,
    selected = true,
    nav_valid = false,
    course_valid = true,
    procedure_id = "Q01",
    procedure_type = "NDB",
    resolved_nav_kind = "",
    airport = "LGSK",
    runway = "01",
    nav_ident = "",
    frequency_raw = 0,
    frequency_mhz = 0,
    channel = 0,
    course_deg = 7,
    course_reference = "MAG",
    has_dme = false,
    dme_ident = "",
    dme_frequency_raw = 0,
    support_nav_valid = true,
    support_nav_ident = "SKC",
    support_nav_kind = "NDB",
    support_nav_role = "support_nav",
    support_nav_frequency_raw = 326
}

local validate = findUpvalue(realRefdata.getApproachRefForContext, "approachRefSnapshotValid")
local toNavEntry = findUpvalue(realRefdata.getApproachRefForContext, "approachRefToNavEntry")
local readSnapshot = findUpvalue(realRefdata.getApproachRefForContext, "readApproachRefSnapshot")
assert(type(validate) == "function", "Approach-Ref validator must remain reachable for regression tests")
assert(type(toNavEntry) == "function", "Approach-Ref nav-entry adapter must remain reachable for regression tests")
assert(type(readSnapshot) == "function", "Approach-Ref atomic reader must remain reachable for regression tests")

local snapshot = copy(lgskQ01)
local valid, reason = validate(snapshot)
assert(valid == true and reason == nil, "API v2 LGSK Q01 must be accepted")
assert(snapshot.course_only_non_precision == true, "Q01 must be classified as course-only non-precision")
assert(snapshot.nav_type == nil, "course-only NDB must not fabricate a primary NAV type")
assert(toNavEntry(snapshot) == nil, "course-only NDB must not fabricate a primary NAV entry")

local v1Snapshot = copy(lgskQ01)
v1Snapshot.api_version = 1
valid, reason = validate(v1Snapshot)
assert(valid == false and reason == "procedure_type_version", "new NDB semantics require Approach-Ref API v2")

for _, procedureType in ipairs({ "VOR", "VDM" }) do
    local fixture = copy(lgskQ01)
    fixture.procedure_id = procedureType == "VOR" and "V01" or "D01"
    fixture.procedure_type = procedureType
    fixture.support_nav_kind = procedureType == "VOR" and "VOR" or "VOR/DME"
    fixture.support_nav_frequency_raw = 11320
    valid, reason = validate(fixture)
    assert(valid == true and reason == nil, procedureType .. " course-only snapshot must be accepted in API v2")
    assert(realRefdata.isApproachRefCourseOnlyNonPrecision(fixture), procedureType .. " must use course-only policy")
end

local v1Rnav = copy(lgskQ01)
v1Rnav.api_version = 1
v1Rnav.procedure_id = "R25-P"
v1Rnav.procedure_type = "RNAV"
v1Rnav.runway = "25"
v1Rnav.course_deg = 251
v1Rnav.support_nav_valid = false
v1Rnav.support_nav_ident = ""
v1Rnav.support_nav_kind = ""
v1Rnav.support_nav_role = ""
v1Rnav.support_nav_frequency_raw = 0
valid, reason = validate(v1Rnav)
assert(valid == true and reason == nil, "existing API v1 RNAV negative-primary snapshot must remain valid")
assert(v1Rnav.nav_type == def.NAVTYPERNAV, "existing API v1 RNAV mapping must remain unchanged")

local ekvgR12W = copy(v1Rnav)
ekvgR12W.api_version = 3
ekvgR12W.procedure_id = "R12-W"
ekvgR12W.airport = "EKVG"
ekvgR12W.runway = "12"
ekvgR12W.course_deg = 122
ekvgR12W.procedure_class_valid = true
ekvgR12W.rnp_ar = true
ekvgR12W.ian_eligible = false
valid, reason = validate(ekvgR12W)
assert(valid == true and reason == nil, "API v3 EKVG R12-W RNP AR snapshot must be accepted")
assert(ekvgR12W.nav_type == def.NAVTYPERNAV, "RNP AR remains an RNAV navigation type")

local v3Refs = {}
for field, value in pairs(ekvgR12W) do
    if field ~= "nav_type" and field ~= "course_only_non_precision" then
        local ref = "approach_ref/" .. field
        v3Refs[field] = ref
        if type(value) == "boolean" then
            values[ref] = value and 1 or 0
        else
            values[ref] = value
        end
    end
end
local atomicV3, readReason = readSnapshot(v3Refs)
assert(readReason == nil and atomicV3 ~= nil, "API v3 snapshot must be read atomically")
assert(atomicV3.procedure_class_valid == true and atomicV3.rnp_ar == true
        and atomicV3.ian_eligible == false,
    "API v3 classification fields must be part of the atomic snapshot")
assert(atomicV3.procedure_id == "R12-W",
    "initialized production helper must not strip procedure variant punctuation")

local ensbR09Z = copy(ekvgR12W)
ensbR09Z.procedure_id = "R09-Z"
ensbR09Z.airport = "ENSB"
ensbR09Z.runway = "09"
ensbR09Z.course_deg = 95
ensbR09Z.rnp_ar = false
ensbR09Z.ian_eligible = true
valid, reason = validate(ensbR09Z)
assert(valid == true and reason == nil, "API v3 ENSB R09-Z IAN-eligible snapshot must be accepted")

local essaI01L = copy(lgskQ01)
essaI01L.api_version = 3
essaI01L.update_seq = 4
essaI01L.procedure_id = "I01L"
essaI01L.procedure_type = "ILS"
essaI01L.resolved_nav_kind = "ILS"
essaI01L.airport = "ESSA"
essaI01L.runway = "01L"
essaI01L.nav_valid = true
essaI01L.nav_ident = "SSA"
essaI01L.frequency_raw = 10990
essaI01L.frequency_mhz = 109.90
essaI01L.course_deg = 4
essaI01L.has_dme = true
essaI01L.dme_ident = "SSA"
essaI01L.dme_frequency_raw = 10990
essaI01L.support_nav_valid = false
essaI01L.support_nav_ident = ""
essaI01L.support_nav_kind = ""
essaI01L.support_nav_role = ""
essaI01L.support_nav_frequency_raw = 0
essaI01L.procedure_class_valid = false
essaI01L.rnp_ar = false
essaI01L.ian_eligible = false
valid, reason = validate(essaI01L)
assert(valid == true and reason == nil, "API v3 ESSA I01L snapshot must be accepted")

local invalidClass = copy(ekvgR12W)
invalidClass.procedure_class_valid = false
valid, reason = validate(invalidClass)
assert(valid == false and reason == "nonempty_invalid_procedure_class",
    "classification fields must be zero when their validity flag is false")

local conflictingClass = copy(ekvgR12W)
conflictingClass.ian_eligible = true
valid, reason = validate(conflictingClass)
assert(valid == false and reason == "procedure_class_conflict",
    "RNP AR must never be published as IAN-eligible")

local guidanceInput = {
    navType = def.NAVTYPERNAV,
    selectedNavType = def.NAVTYPERNAV,
    mmrInstalled = true,
    lpvInstalled = true,
    ianInfo = 1,
    facCourse = 122,
    facTrack = 122,
    isLateralOnly = false
}

local legacyGuidance = realHelpers.resolveApproachGuidanceCapabilities(copy(guidanceInput))
assert(legacyGuidance.facGpPossible == true, "API v1/v2 guidance heuristic must remain unchanged")
assert(legacyGuidance.guidanceSummary == "Expected F A C / G P guidance",
    "legacy RNAV guidance summary must remain unchanged")

local rnpArGuidanceInput = copy(guidanceInput)
rnpArGuidanceInput.procedureClassValid = true
rnpArGuidanceInput.rnpAr = true
rnpArGuidanceInput.ianEligible = false
local rnpArGuidance = realHelpers.resolveApproachGuidanceCapabilities(rnpArGuidanceInput)
assert(rnpArGuidance.facPossible == false and rnpArGuidance.gpPossible == false,
    "RNP AR classification must override runtime FAC indicators")
assert(rnpArGuidance.expectedLateralMode == "LNAV" and rnpArGuidance.expectedVerticalMode == "VNAV",
    "RNP AR must retain LNAV/VNAV")
assert(rnpArGuidance.guidanceSummary == "Expected L N A V / V N A V guidance",
    "RNP AR guidance announcement must be LNAV/VNAV")

local ianGuidanceInput = copy(guidanceInput)
ianGuidanceInput.procedureClassValid = true
ianGuidanceInput.rnpAr = false
ianGuidanceInput.ianEligible = true
local ianGuidance = realHelpers.resolveApproachGuidanceCapabilities(ianGuidanceInput)
assert(ianGuidance.facGpPossible == true, "statically eligible RNAV must retain valid FAC/GP evidence")

local staticallyEligibleWithoutRuntime = copy(ianGuidanceInput)
staticallyEligibleWithoutRuntime.ianInfo = 0
staticallyEligibleWithoutRuntime.facCourse = 0
staticallyEligibleWithoutRuntime.facTrack = 0
local noRuntimeGuidance = realHelpers.resolveApproachGuidanceCapabilities(staticallyEligibleWithoutRuntime)
assert(noRuntimeGuidance.facPossible == false,
    "static IAN eligibility must not fabricate runtime FAC availability")

local function addSpaces(value)
    local text = tostring(value or "")
    local chars = {}
    for index = 1, #text do chars[#chars + 1] = text:sub(index, index) end
    return table.concat(chars, " ")
end

local messages = {}
local runwayFallbackCalls = 0
local ilsFormatterCalls = 0
local activeApproachFixture = lgskQ01
local procedureRefdata = {
    getApproachRefForContext = function(context)
        assert(context.icao == activeApproachFixture.airport,
            "Set ILS must pass destination ICAO to Approach-Ref")
        assert(context.runway == activeApproachFixture.runway,
            "Set ILS must pass destination runway to Approach-Ref")
        assert(context.selectedAppId == activeApproachFixture.procedure_id,
            "Set ILS must preserve the raw selected-approach context")
        assert(context.requireCommitted == true, "Set ILS must retain the MOD/EXEC gate")
        return activeApproachFixture, toNavEntry(activeApproachFixture), "accepted"
    end,
    isApproachRefCourseOnlyNonPrecision = realRefdata.isApproachRefCourseOnlyNonPrecision
}

package.loaded.helpers = {
    addspaces = addSpaces,
    calccourse = function(value) return value end,
    formatILSFrequency = function(value)
        ilsFormatterCalls = ilsFormatterCalls + 1
        return realHelpers.formatILSFrequency(value)
    end,
    formatRunwayDesignator = addSpaces,
    headingdiff = function(a, b)
        local diff = math.abs((tonumber(a) or 0) - (tonumber(b) or 0)) % 360
        return math.min(diff, 360 - diff)
    end,
    isvalidicao = function(value) return type(value) == "string" and #value == 4 end,
    loadCIFP = function() error("accepted Q01 must not search for an RNAV alternative") end,
    logDebugTS = function() end,
    logInfoTS = function() end,
    padNumberWithZerosStrict = function(value, length)
        return string.format("%0" .. tostring(length) .. "d", tonumber(value) or 0)
    end,
    parseSelectedApproachId = realHelpers.parseSelectedApproachId,
    resolveApproachGuidanceCapabilities = realHelpers.resolveApproachGuidanceCapabilities,
    spellNato = realHelpers.spellNato,
    tuneScatMmr = realHelpers.tuneScatMmr,
    mmrCopyActToStby = realHelpers.mmrCopyActToStby
}
package.loaded.refdata = procedureRefdata

yal = {
    approachRef = {},
    configvalues = {},
    desicao = "desicao",
    desrwy = "desrwy",
    fmsselectedapp = "fmsselectedapp",
    mcppilotcourse = "mcppilotcourse",
    mcpcopilotcourse = "mcpcopilotcourse",
    navdatatable = {},
    commandtableentry = function(_, message) messages[#messages + 1] = message end,
    getApproachPreparationSelectionKey = function()
        return values.desicao .. "|" .. values.desrwy .. "|" .. values.fmsselectedapp
    end,
    shouldPrepareRnavIan = function() return false end,
    getDestinationRunwayHeadingMag = function()
        runwayFallbackCalls = runwayFallbackCalls + 1
        return 14
    end
}
values.desicao = "LGSK"
values.desrwy = "01"
values.fmsselectedapp = "Q01"
values.mcppilotcourse = 14
values.mcpcopilotcourse = 14

package.loaded.proceduredata = nil
local proceduredata = require("proceduredata")
assert(proceduredata.fillProcedureTable())

local setIls = yal.proceduretable[def.SETILSPROCEDURE]
local loop = {}
assert(setIls.steps.find_navdata.branch(loop) == "announce_no_approach", "Q01 must use the accepted course-only flow")
assert(loop.approachRefAccepted == true, "Q01 Approach-Ref snapshot must remain accepted")
assert(loop.apiNavdata == nil, "Q01 must not create primary NAV data")

setIls.steps.announce_no_approach.action(loop)
setIls.steps.announce_heading_only.action(loop)
setIls.steps.announce_support_navaid_only.action(loop)
assert(messages[1] == "Runway 0 1 has N D B Approach", "Q01 procedure announcement")
assert(messages[2] == "Final approach course 0 0 7", "Q01 must announce the authoritative CIFP course")
assert(messages[3] == "Supporting N D B for Runway 0 1 is Sierra Kilo Charlie with frequency 3 2 6 kilohertz",
    "Q01 supporting NDB announcement")
assert(ilsFormatterCalls == 0, "NDB support frequency must not use the ILS formatter")
assert(runwayFallbackCalls == 0, "accepted Q01 must never consult runway heading fallback")

assert(setIls.steps.finish_approach_course_only.branch(loop) == "view_main_panel",
    "course-only Q01 must continue to Captain Course")
assert(setIls.steps.set_capt_course.advice(loop) == "Set Captain Course 0 0 7", "Captain Course advice must use 007")
setIls.steps.set_capt_course.action(loop)
assert(values.mcppilotcourse == 7, "Captain Course must be set from the authoritative Q01 course")
assert(setIls.steps.set_fo_course.skipIf(loop) == true, "course-only Q01 must not manage the Copilot Course")
assert(values.mcpcopilotcourse == 14, "Copilot Course must remain untouched")
assert(runwayFallbackCalls == 0, "Q01 course lifecycle must remain independent of runway heading")

activeApproachFixture = ekvgR12W
values.desicao = "EKVG"
values.desrwy = "12"
values.fmsselectedapp = "R12-W"
values.mcppilotcourse = 122
values.mcpcopilotcourse = 122
messages = {}
loop = {}

assert(setIls.steps.find_navdata.branch(loop) == "announce_no_approach",
    "RNP AR without a primary target must use the accepted non-tunable flow")
setIls.steps.announce_no_approach.action(loop)
setIls.steps.announce_heading_only.action(loop)
assert(messages[1] == "R N P Authorization Required Whiskey Approach Runway 1 2. F M C guidance, no frequency or channel tuning required. Expected L N A V / V N A V guidance",
    "RNP AR announcement must identify the class and retain LNAV/VNAV")
assert(messages[2] == "Final approach course 1 2 2",
    "RNP AR may retain the authoritative final-course information")
assert(setIls.steps.finish_approach_course_only.branch(loop) == false,
    "RNP AR must not continue into Captain Course management")
assert(values.mcppilotcourse == 122 and values.mcpcopilotcourse == 122,
    "RNP AR must leave both Course selectors untouched")

activeApproachFixture = essaI01L
values.desicao = "ESSA"
values.desrwy = "01L"
values.fmsselectedapp = "I01L"
values.mcppilotcourse = 4
values.mcpcopilotcourse = 3
loop = {}

setIls.steps.find_navdata.branch(loop)
assert(loop.approachRefAccepted == true, "ESSA I01L must use the accepted Approach-Ref snapshot")
assert(setIls.steps.set_capt_course.check(loop) == true,
    "Captain Course 004 must match the authoritative Approach-Ref target")
assert(setIls.steps.set_capt_course.confirm(loop) == "Captain Course checked and 0 0 4",
    "Captain confirmation must retain the authoritative target")
assert(setIls.steps.set_fo_course.skipIf(loop) == false,
    "ILS with DME must manage the Copilot Course")

values.mcppilotcourse = 3
assert(setIls.steps.set_fo_course.check(loop) == false,
    "a changed live Captain selector must not replace the cached Copilot target")
assert(setIls.steps.set_fo_course.advice(loop) == "Set Copilot Course 0 0 4",
    "Copilot advice must use the cached Approach-Ref target")
setIls.steps.set_fo_course.action(loop)
assert(values.mcpcopilotcourse == 4,
    "Copilot Course must be set to the cached Approach-Ref target")
assert(setIls.steps.set_fo_course.confirm(loop) == "Copilot Course checked and 0 0 4",
    "Copilot confirmation must use the cached Approach-Ref target")

local scat = copy(ekvgR12W)
scat.airport, scat.runway, scat.procedure_id, scat.procedure_type = "ENHF", "22", "J22-Z", "SCAT-I"
scat.course_valid, scat.course_deg, scat.course_reference = false, 0, ""
scat.rnp_ar, scat.ian_eligible = false, false
scat.scat_fields_available, scat.scat_selected, scat.scat_available = true, true, true
scat.scat_ident, scat.scat_channel, scat.scat_course_mag = "G22A", 8870, 222
assert(validate(scat), "SCAT available snapshot must be valid without primary Landing NAV or generic course")
local scatEntry = toNavEntry(scat)
assert(scatEntry.isScatI and scatEntry[def.DESTFREQ] == 8870 and scatEntry[def.DESTCOURSE] == 222,
    "SCAT adapter uses dedicated target, not zero generic primary fields")
assert(scat.nav_valid == false and scat.course_valid == false, "SCAT must not change primary NAV semantics")
for _, channel in ipairs({ 999, 10000, 8870.5 }) do
    local invalid = copy(scat)
    invalid.scat_channel = channel
    assert(not validate(invalid), "invalid SCAT channel rejected")
end
local invalid = copy(scat)
invalid.scat_selected = false
assert(not validate(invalid), "availability cannot bypass exact SCAT selection")
invalid = copy(scat)
invalid.scat_fields_available = false
assert(not validate(invalid), "partial API cannot authorize SCAT")

local scatRefs = {}
for field, value in pairs(scat) do
    local ref = "scat/" .. field
    scatRefs[field] = ref
    values[ref] = type(value) == "boolean" and (value and 1 or 0) or value
end
local atomicScat = assert(readSnapshot(scatRefs))
assert(atomicScat.scat_available and atomicScat.scat_channel == 8870 and validate(atomicScat),
    "dedicated SCAT fields included in same atomic snapshot")
assert(atomicScat.procedure_type == "SCAT-I" and atomicScat.procedure_id == "J22-Z",
    "production normalization preserves exact SCAT type and procedure identifiers")
realRefdata.initialize({ approachRef = scatRefs }, productionHelpers)
local context = { icao = "ENHF", runway = "22", selectedAppId = "J22-Z", requireCommitted = true }
local liveScat, liveEntry, liveStatus = realRefdata.getApproachRefForContext(context)
assert(liveStatus == "accepted" and liveScat.procedure_type == "SCAT-I"
    and liveEntry.isScatI and liveEntry[def.DESTFREQ] == 8870,
    "real initialized consumer accepts ENHF SCAT, never alternative LPV channel 97297")
values[scatRefs.scat_channel] = 97297
local rejectedScat, rejectedEntry, rejectedStatus = realRefdata.getApproachRefForContext(context)
assert(rejectedStatus == "scat_invalid" and rejectedScat == nil and rejectedEntry == nil,
    "invalid recognized SCAT blocks alternative LPV/GLS matching")
values[scatRefs.scat_channel] = 8870
local wrongContext = copy(context)
wrongContext.selectedAppId = "J22-Y"
assert(select(3, realRefdata.getApproachRefForContext(wrongContext)) ~= "accepted",
    "same-runway SCAT variants cannot share an accepted target")
local locRefs = copy(v3Refs)
values[locRefs.procedure_id] = "L12-W"
values[locRefs.procedure_type] = "LOC"
values[locRefs.resolved_nav_kind] = "LOC_GS"
values[locRefs.nav_valid] = 1
values[locRefs.nav_ident] = "I-VG"
values[locRefs.frequency_raw], values[locRefs.frequency_mhz] = 10990, 109.9
values[locRefs.rnp_ar], values[locRefs.ian_eligible] = 0, 0
local loc = assert(readSnapshot(locRefs))
assert(loc.resolved_nav_kind == "LOC_GS" and loc.nav_ident == "I-VG" and validate(loc),
    "protocol normalization also preserves LOC_GS and published NAV identifiers")
realRefdata.initialize({}, productionHelpers)
assert(select(3, realRefdata.getApproachRefForContext(context)) == "absent",
    "upstream without Approach Ref keeps its legacy fallback")
values[scatRefs.update_seq] = 3
assert(readSnapshot(scatRefs) == nil, "odd SCAT snapshot cannot authorize an action")
values[scatRefs.update_seq] = 2
scatRefs.scat_ident = nil
local incomplete = assert(readSnapshot(scatRefs))
assert(not incomplete.scat_available and toNavEntry(incomplete) == nil,
    "missing extension field fails closed without breaking old Approach Ref API")

activeApproachFixture = scat
values.desicao, values.desrwy, values.fmsselectedapp = "ENHF", "22", "J22-Z"
yal.mmrinstalled, yal.lpvinstalled = "mmr", "lpv"
yal.mmrcptactmode, yal.mmrcptactvalue, yal.mmrcptstdbymode = "captMode", "captValue", "captStbyMode"
yal.mmrfoactmode, yal.mmrfoactvalue, yal.mmrfostdbymode = "foMode", "foValue", "foStbyMode"
values.mmr, values.lpv = 1, 0
values.captMode, values.captValue, values.captStbyMode = def.MMRGLS, 8870, 0
values.foMode, values.foValue, values.foStbyMode = def.MMRGLS, 8870, 1
messages, loop = {}, {}
assert(setIls.steps.find_navdata.branch(loop) == "announce_approach_type", "available SCAT uses existing tuning flow")
setIls.steps.announce_approach_type.action(loop)
assert(messages[1]:find("S C A T One Approach", 1, true)
    and messages[1]:find("Channel 0 8 8 7 0", 1, true), "SCAT announcement keeps leading zero")
assert(setIls.steps.set_capt_freq.advice(loop) == "Set Captain Channel 0 8 8 7 0", "Captain advice pads to five digits")
assert(setIls.steps.set_fo_freq.skipIf(loop), "SCAT without supporting NAV must leave the FO receiver alone")
assert(not setIls.steps.set_capt_freq.skipIf(loop), "SCAT requires MMR but not unrelated LPV option")
assert(not setIls.steps.set_capt_freq.check(loop), "Auto mode must establish receiver authority even if raw channel already matches")

local commands, drafts, cursors = {}, { capt = "", fo = "" }, { capt = 5, fo = 5 }
sasl.findCommand = function(name) return name end
sasl.commandOnce = function(name)
    commands[#commands + 1] = name
    local receiver, suffix = name:match("mmr([12])_(.+)$")
    local side = receiver == "1" and "capt" or "fo"
    if suffix == "mode_up" then
        values[side .. "StbyMode"] = values[side .. "StbyMode"] + 1
    elseif suffix == "clr" then
        cursors[side] = math.min(5, cursors[side] + 1)
        drafts[side] = ""
    elseif suffix == "act_stby" then
        assert(drafts[side] == "08870" and cursors[side] == 0, "transfer requires all five typed digits")
        values[side .. "Mode"], values[side .. "Value"] = def.MMRGLS, tonumber(drafts[side])
    else
        assert(#suffix == 1 and suffix:match("%d"), "only real MMR keypad commands")
        drafts[side] = drafts[side] .. suffix
        cursors[side] = cursors[side] - 1
    end
end
local writes, originalSet = 0, set
set = function(ref, value)
    if ref == "captMode" or ref == "captValue" or ref == "foMode" or ref == "foValue" then writes = writes + 1 end
    originalSet(ref, value)
end
setIls.steps.set_capt_freq.action(loop)
setIls.steps.set_fo_freq.action(loop)
assert(setIls.steps.set_capt_freq.check(loop), "Auto command-path tuning completes on the Captain side")
assert(writes == 0 and drafts.capt == "08870" and drafts.fo == "", "SCAT uses only the Captain keypad, never active-field writes")
assert(setIls.steps.set_capt_freq.confirm(loop) == "Captain Channel checked and 0 8 8 7 0", "Captain confirmation retains zero")
assert(not setIls.steps.set_capt_course.skipIf(loop) and setIls.steps.set_fo_course.skipIf(loop), "SCAT manages Captain Course only")
setIls.steps.set_capt_course.action(loop)
assert(values.mcppilotcourse == 222 and values.mcpcopilotcourse == 4, "SCAT course is authoritative and FO Course remains untouched")

local prior = #commands
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.ON
loop = {}
setIls.steps.find_navdata.branch(loop)
assert(setIls.steps.set_capt_freq.check(loop), "Advice can accept a manually set matching receiver")
assert(setIls.steps.set_fo_freq.skipIf(loop) and setIls.steps.set_fo_course.skipIf(loop),
    "Advice does not request a second SCAT channel or course")
assert(not setIls.steps.set_capt_freq.runActionInAdviceMode and #commands == prior, "Advice does not run MMR actions")

local changed = copy(scat)
changed.procedure_id = "J22-Y"
activeApproachFixture, values.fmsselectedapp = changed, changed.procedure_id
assert(setIls.steps.set_capt_freq.skipIf(loop) and setIls.steps.set_capt_course.skipIf(loop),
    "changed procedure cannot reuse old SCAT plan, even with the same channel")
setIls.steps.set_capt_freq.action(loop)
assert(#commands == prior, "changed selection emits no stale MMR command")
activeApproachFixture, values.fmsselectedapp = scat, scat.procedure_id
values.mmr = 0
assert(not realHelpers.tuneScatMmr(def.MMRCAPTAIN, 8870) and #commands == prior,
    "missing MMR prevents keypad entry")
values.mmr = 1
local findCommand = sasl.findCommand
sasl.findCommand = function(name)
    if name:find("act_stby", 1, true) then return nil end
    return name
end
assert(not realHelpers.tuneScatMmr(def.MMRCAPTAIN, 8870) and #commands == prior,
    "incomplete command surface cannot partially edit a receiver")
sasl.findCommand = findCommand
assert(not realHelpers.tuneScatMmr(def.MMRCAPTAIN, 20000) and #commands == prior,
    "native GLS never enters the special SCAT command path")

local disabled = copy(scat)
disabled.scat_available, disabled.scat_ident, disabled.scat_channel, disabled.scat_course_mag = false, "", 0, 0
assert(validate(disabled) and toNavEntry(disabled) == nil, "tablet OFF recognizes selection but offers no target")
activeApproachFixture = disabled
assert(setIls.steps.set_capt_freq.skipIf(loop) and setIls.steps.set_fo_freq.skipIf(loop), "tablet OFF during procedure removes both tuning plans")
assert(setIls.steps.set_capt_course.skipIf(loop) and setIls.steps.set_fo_course.skipIf(loop), "tablet OFF removes both course plans")
setIls.steps.set_capt_freq.action(loop)
setIls.steps.set_fo_freq.action(loop)
assert(#commands == prior, "no stale action after tablet OFF")
loop, messages = {}, {}
assert(setIls.steps.find_navdata.branch(loop) == "announce_scat_unavailable", "disabled SCAT never enters legacy GLS fallback")
setIls.steps.announce_scat_unavailable.action(loop)
assert(messages[1]:find("tablet option", 1, true) and setIls.steps.announce_scat_unavailable.nextStep == nil,
    "disabled SCAT explains unavailability and ends without fake frequency/course")

local getFixture = procedureRefdata.getApproachRefForContext
procedureRefdata.getApproachRefForContext = function() return nil, nil, "scat_invalid" end
loop, messages = { apiNavdata = scatEntry, approachRefAccepted = true, _scatCaptainSequence = 2 }, {}
assert(setIls.steps.find_navdata.branch(loop) == "announce_scat_unavailable",
    "invalid SCAT API target must not enter legacy matching in SETILS")
assert(loop.apiNavdata == nil and loop.approachRefAccepted == nil and loop._scatCaptainSequence == nil,
    "invalid SCAT discards cached tuning actions before reporting unavailability")
setIls.steps.announce_scat_unavailable.action(loop)
assert(#messages == 1 and messages[1]:find("S C A T One", 1, true),
    "invalid SCAT reports its own unavailable state, not a different approach")
procedureRefdata.getApproachRefForContext = getFixture

activeApproachFixture = scat
values.lpv, values.captMode, values.captValue = 1, def.MMRVOR, 0
yal.configvalues[def.CONFIGVOICEADVICEONLY] = def.OFF
local nativeGls = copy(scat)
nativeGls.procedure_type, nativeGls.nav_valid = "GLS", true
nativeGls.resolved_nav_kind, nativeGls.nav_ident, nativeGls.channel = "GLS", "TEST", 20591
nativeGls.scat_selected, nativeGls.scat_available = false, false
nativeGls.scat_ident, nativeGls.scat_channel, nativeGls.scat_course_mag = "", 0, 0
nativeGls.course_valid, nativeGls.course_deg, nativeGls.course_reference = true, 222, "MAG"
assert(validate(nativeGls))
activeApproachFixture = nativeGls
loop = {}
assert(setIls.steps.find_navdata.branch(loop) == "announce_approach_type", "native GLS keeps old flow")
setIls.steps.set_capt_freq.action(loop)
assert(values.captMode == def.MMRGLS and values.captValue == 20591 and #commands == prior,
    "native GLS retains existing direct tuning, never SCAT keypad commands")
assert(not setIls.steps.set_fo_freq.skipIf(loop) and not setIls.steps.set_fo_course.skipIf(loop),
    "native GLS still requires both receiver channels and courses")
setIls.steps.set_fo_freq.action(loop)
assert(values.foMode == def.MMRGLS and values.foValue == 20591, "native GLS FO tuning unchanged")

local lpv = copy(nativeGls)
lpv.procedure_type, lpv.procedure_id, lpv.resolved_nav_kind, lpv.channel = "RNAV", "R22-L", "LPV", 97297
assert(validate(lpv))
activeApproachFixture, values.fmsselectedapp = lpv, lpv.procedure_id
loop = {}
setIls.steps.find_navdata.branch(loop)
setIls.steps.set_capt_freq.action(loop)
assert(values.captMode == def.MMRLPV and values.captValue == 97297,
    "LPV retains its own MMR mode and channel")
assert(setIls.steps.set_fo_freq.skipIf(loop) and setIls.steps.set_fo_course.skipIf(loop),
    "LPV remains Captain-only without supporting NAV")

local supportedScat = copy(scat)
supportedScat.support_nav_valid, supportedScat.support_nav_role = true, "support_nav"
supportedScat.support_nav_kind, supportedScat.support_nav_ident = "VOR/DME", "HMF"
supportedScat.support_nav_frequency_raw = 11370
assert(validate(supportedScat))
activeApproachFixture, values.fmsselectedapp = supportedScat, supportedScat.procedure_id
yal.nav2freq, yal.nav2stdbyfreq = "nav2", "nav2Standby"
values.nav2, values.captMode, values.captValue = 11030, def.MMRGLS, 8870
values.foMode, values.foValue = def.MMRGLS, 20591
loop = {}
setIls.steps.find_navdata.branch(loop)
assert(not setIls.steps.set_fo_freq.skipIf(loop), "SCAT may use FO for a real supporting VOR/DME")
assert(not setIls.steps.set_fo_freq.runActionInAdviceMode, "support tuning remains manual in Advice")
assert(setIls.steps.set_fo_freq.advice(loop):find("D M E Frequency 1 1 3 , 7 0", 1, true),
    "support advice uses existing spaced frequency formatting")
setIls.steps.set_fo_freq.action(loop)
assert(values.nav2 == 11370 and values.nav2Standby == 11030
    and values.foMode == def.MMRVOR and values.foValue == 11370,
    "support tuning uses existing NAV2/MMR VOR action, not SCAT FO tuning")
assert(values.captMode == def.MMRGLS and values.captValue == 8870 and setIls.steps.set_fo_course.skipIf(loop),
    "support tuning preserves Captain SCAT and never manages FO Course")

supportedScat.support_nav_kind, supportedScat.support_nav_ident = "NDB", "HF"
supportedScat.support_nav_frequency_raw = 326
assert(validate(supportedScat))
assert(setIls.steps.set_fo_freq.skipIf(loop), "NDB support must not be tuned into NAV2")
supportedScat.support_nav_kind, supportedScat.support_nav_ident = "VOR/DME", "HMF"
supportedScat.support_nav_frequency_raw = 11370
yal.getEfisVorSelectorPosition = function() return 0 end
assert(not setIls.steps.set_capt_efis_vor2.skipIf(loop) and not setIls.steps.set_fo_efis_vor2.skipIf(loop),
    "confirmed SCAT supporting VOR uses existing Captain/FO EFIS VOR2 checks")

do
    local generated = copy(v1Rnav)
    generated.api_version, generated.procedure_id, generated.runway = 4, "RW08", "08"
    generated.airport, generated.course_valid, generated.course_deg = "LGML", false, 0
    generated.course_reference = ""
    generated.selection_origin = "FMC_RUNWAY_EXTENSION"
    generated.generated_final_id = "Final:aB|route2|opaque"
    generated.generated_final_valid, generated.generated_ian_capable = true, true
    generated.generated_final_course_true_deg = 82.4
    generated.generated_mcp_course_valid, generated.generated_mcp_course_mag_deg = true, 78
    generated.generated_fac_display_mask, generated.generated_gp_display_mask = 1, 1
    generated.procedure_class_valid, generated.rnp_ar, generated.ian_eligible = false, false, false

    local function readGenerated(changes, missing)
        local input, bindings = copy(generated), {}
        for field, value in pairs(changes or {}) do input[field] = value end
        for field, value in pairs(input) do
            if field ~= missing then
                local ref = "generated-test/" .. field
                bindings[field] = ref
                values[ref] = type(value) == "boolean" and (value and 1 or 0) or value
            end
        end
        return readSnapshot(bindings), bindings
    end

    local current = assert(readGenerated())
    assert(validate(current) and realRefdata.isApproachRefGeneratedFinal(current))
    assert(current.generated_final_id == generated.generated_final_id, "opaque final identity must not be normalized")
    assert(not current.course_valid and not current.nav_valid and not current.procedure_class_valid)
    assert(toNavEntry(current) == nil, "generated final must not fabricate a primary NAV/FAS record")
    for _, mcp in ipairs({ 0, 359 }) do
        current = assert(readGenerated({ generated_mcp_course_mag_deg = mcp }))
        assert(validate(current) and realRefdata.isApproachRefGeneratedFinal(current))
        assert(current.generated_mcp_course_valid and current.generated_mcp_course_mag_deg == mcp)
    end
    current = assert(readGenerated({ generated_mcp_course_valid = false, generated_mcp_course_mag_deg = 0,
        generated_fac_display_mask = 0, generated_gp_display_mask = 0 }))
    assert(validate(current) and realRefdata.isApproachRefGeneratedFinal(current), "plan may precede MCP/display proof")
    current = assert(readGenerated({ generated_gp_display_mask = 0 }))
    assert(validate(current) and current.generated_mcp_course_valid, "GP offer loss does not invalidate independent MCP proof")

    for _, change in ipairs({
        { generated_final_valid = false }, { generated_final_id = "" },
        { selection_origin = "CIFP_PROCEDURE" }, { selection_origin = "UNKNOWN" },
        { generated_mcp_course_valid = false }, { generated_ian_capable = false },
        { generated_mcp_course_mag_deg = 360 }, { generated_mcp_course_mag_deg = -1 },
        { generated_mcp_course_mag_deg = 78.1 }, { generated_final_course_true_deg = 360 },
        { generated_final_course_true_deg = 0 / 0 }, { generated_final_course_true_deg = math.huge },
        { generated_fac_display_mask = 4 }, { generated_gp_display_mask = 0.5 },
        { generated_final_valid = 2 }, { generated_ian_capable = -1 }, { generated_mcp_course_valid = 2 }
    }) do
        current = assert(readGenerated(change))
        assert(validate(current), "optional group failure must preserve independently valid legacy payload")
        assert(not current.generated_group_valid and not realRefdata.isApproachRefGeneratedFinal(current))
    end
    for _, missing in ipairs({ "selection_origin", "generated_final_id", "generated_final_valid",
        "generated_final_course_true_deg", "generated_ian_capable", "generated_mcp_course_valid",
        "generated_mcp_course_mag_deg", "generated_fac_display_mask", "generated_gp_display_mask" }) do
        current = assert(readGenerated(nil, missing))
        assert(validate(current) and not realRefdata.isApproachRefGeneratedFinal(current), missing .. " is required")
    end
    current = assert(readGenerated({ api_version = 3 }))
    assert(validate(current) and not realRefdata.isApproachRefGeneratedFinal(current), "older APIs never authorize generated work")
    assert(readGenerated({ update_seq = 3 }) == nil, "odd snapshot must not be accepted")

    local _, bindings = readGenerated()
    local originalGet, reads = get, 0
    get = function(ref)
        if ref == bindings.update_seq then reads = reads + 1; return reads * 2 end
        return originalGet(ref)
    end
    local unstable = readSnapshot(bindings)
    get = originalGet
    assert(unstable == nil, "changing snapshot must not be accepted")

    local published = { selection_origin = "CIFP_PROCEDURE", generated_final_id = "",
        generated_final_valid = false, generated_final_course_true_deg = 0, generated_ian_capable = false,
        generated_mcp_course_valid = false, generated_mcp_course_mag_deg = 0,
        generated_fac_display_mask = 0, generated_gp_display_mask = 0 }
    current = assert(readGenerated(published))
    assert(validate(current) and current.generated_group_valid and not realRefdata.isApproachRefGeneratedFinal(current))
end

print("test_approach_ref_v2: API v2/v3/v4 and optional SCAT checks passed")
