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
    getXPVersion = function() return 12000 end,
    gl = { loadFont = function() return 1 end }
}, { __index = function() return function() end end })
PLUGINS_MENU_ID = 1

local refs, facRequired = {}, false
function get(ref) return refs[ref] end
function set(ref, value) refs[ref] = value end
function globalProperty(name) return name end
NO_PLUGIN_ID = -1
package.preload.ffi = function()
    return { os = "OSX", load = function() return {} end, cdef = function() end }
end
local def = require("definitions")
local realHelpers = require("helpers")
helpers = {
    logInfoTS = function() end,
    cleanstring = function(value) return tostring(value or "") end,
    forceCleanString = function(value) return tostring(value or "") end,
    isvalidicao = function(value) return type(value) == "string" and #value == 4 end,
    isvalidrwy = function(value) return type(value) == "string" and #value >= 2 end,
    parseSelectedApproachId = realHelpers.parseSelectedApproachId,
    spellNato = realHelpers.spellNato,
    resolveApproachGuidanceCapabilities = function()
        return { expectedLateralMode = facRequired and "FAC" or "LNAV" }
    end
}
package.loaded.helpers = helpers
local core = require("auto_unicom_core")
local yal = require("yal")
local refdata = require("refdata")
local realTime, now = os.time, 0
os.time = function() return now end
for _, name in ipairs({ "airgroundsensor", "altitude", "altitude_ft", "pressurealtitudeft",
    "verticalspeed", "groundspeed", "radioaltitude", "gearhandlepos", "fmsflightphase",
    "apgoaround", "aploccapturedstat", "apglsloccapturedstat", "aplpvloccapturedstat",
    "apfacloccapturedstat", "desicao", "desrwy", "fmsselectedapp", "fmsselectedstar",
    "depicao", "deprwy", "fmsselectedsid", "battery", "flightstatedr", "fmslegsmodactive",
    "fmsnavmode", "fmsfplnnavid", "fmsgpswptpath", "fmsholdterm" }) do yal[name] = name end

local events, accepted, geometry, gate, hold = {}, true, nil, true, { active = false }
yal.getDestinationRunwayRefdata = function() return geometry end
local realRunwayRadioAltGate = yal.isArrivalRunwayRadioAltGateOpen
yal.isArrivalRunwayRadioAltGateOpen = function() return gate end
local realHoldRuntimeState = yal.getHoldRuntimeState
yal.getHoldRuntimeState = function() return hold end
yal.taxiComponent = { getAutoUnicomRunwayWidth = function() return 90 end }
yal.setRuntimeEventSink(function(id, payload)
    events[#events + 1] = { id = id, payload = payload, accepted = accepted }
    return accepted
end)
local function reset()
    events, accepted, gate, facRequired, now = {}, true, true, false, 0
    geometry = { start_lat = 78.2, start_lon = 15.4, end_lat = 78.3, end_lon = 15.5 }
    hold = { active = false }
    refs = {
        airgroundsensor = def.OFF, altitude = 12000, altitude_ft = 12000,
        pressurealtitudeft = 11900, verticalspeed = -1000, groundspeed = 160,
        radioaltitude = 1000, gearhandlepos = def.GEARDOWN,
        fmsflightphase = def.FMSFLIGHTPHASE_DESCENT, apgoaround = 0,
        aploccapturedstat = 0, apglsloccapturedstat = 0, aplpvloccapturedstat = 0,
        apfacloccapturedstat = 0, desicao = "ENSB", desrwy = "27", fmsselectedapp = "I27",
        fmsselectedstar = "BIRCO1", depicao = "ENAT", deprwy = "11", fmsselectedsid = "ATKUP1",
        battery = def.ON, fmslegsmodactive = 0
    }
    yal.flightstate = def.FLIGHTSTATEAPPROACH
    yal.autoUnicomRuntime = { sent = {}, arrivalEpoch = 0, holdInitialized = true }
    yal.loopStateTables, yal.approachRef = {}, nil
end
local function count(id)
    local total = 0
    for _, event in ipairs(events) do
        if event.id == id and event.accepted then total = total + 1 end
    end
    return total
end

reset()
refs.aploccapturedstat = def.ARMED
assert(not yal.isArrivalFinalEstablished(), "upstream selected ILS without LOC capture is not established")
refs.aploccapturedstat = def.CAPTURED
assert(yal.isArrivalFinalEstablished(), "captured ILS in accepted YAL arrival works even in FMC phase 5")
refs.fmsselectedapp, facRequired = "R27-W", true
assert(not yal.isArrivalFinalEstablished(), "FAC-capable RNAV requires actual FAC capture")
refs.apfacloccapturedstat = def.CAPTURED
assert(yal.isArrivalFinalEstablished(), "FAC capture establishes selected RNAV")
refs.fmsselectedapp, facRequired = "Q27", false
assert(yal.isArrivalFinalEstablished(), "course-only NPA retains geometric upstream final")
for id, family in pairs({ Q27 = "NDB", N27 = "NDB", V27 = "VOR", D27 = "VDM", S27 = "VDM", VORA = "VOR" }) do
    assert(realHelpers.parseSelectedApproachId(id, "27").navType == family, "real upstream parser: " .. id)
end
gate = false
assert(not yal.isArrivalFinalEstablished(), "NPA also needs established runway geometry")

reset()
-- Snapshot validation/seqlock is covered by test_approach_ref_v2; exercise its consumer contract here.
local readApproachRef = refdata.getApproachRefForContext
local acceptedSnapshot, approachStatus = nil, "context_mismatch"
refdata.getApproachRefForContext = function(context)
    assert(context.icao == refs.desicao and context.runway == refs.desrwy
        and context.selectedAppId == refs.fmsselectedapp and context.requireCommitted,
        "shared approach adapter receives the current committed selection context")
    return acceptedSnapshot, nil, approachStatus
end
refs.aplpvloccapturedstat = def.CAPTURED
assert(not yal.isArrivalFinalEstablished(), "foreign airport API must not substitute a different capture")
acceptedSnapshot, approachStatus = { selected = true, procedure_type = "ILS", resolved_nav_kind = "LOC" }, "accepted"
refs.aploccapturedstat = def.CAPTURED
assert(yal.isArrivalFinalEstablished(), "matching stable API may resolve ILS-family to LOC")
acceptedSnapshot, approachStatus, refs.aploccapturedstat = nil, "unstable_snapshot", 0
assert(not yal.isArrivalFinalEstablished(), "odd API snapshot falls back to selected FMC ILS, still requiring capture")
refs.fmsselectedapp = "R27-W"
acceptedSnapshot, approachStatus = { selected = true, procedure_type = "RNAV", resolved_nav_kind = "",
    procedure_class_valid = true, rnp_ar = true, ian_eligible = false }, "accepted"
local resolveCapabilities = helpers.resolveApproachGuidanceCapabilities
helpers.resolveApproachGuidanceCapabilities = function(context)
    assert(context.procedureClassValid and context.rnpAr and not context.ianEligible,
        "exact procedure classification is retained, not inferred from stale FAC numbers")
    return { expectedLateralMode = "LNAV" }
end
assert(yal.isArrivalFinalEstablished(), "RNP AR retains LNAV final without forced IAN capture")
helpers.resolveApproachGuidanceCapabilities = resolveCapabilities
approachStatus = "mod_pending"
assert(not yal.isArrivalFinalEstablished(), "pending MOD cannot bypass committed selection checks through legacy fallback")
refdata.getApproachRefForContext = readApproachRef

-- True-runway identity must survive the consumer context, with or without the optional API.
for _, apiAvailable in ipairs({ false, true }) do
    reset()
    refs.desicao, refs.desrwy, refs.fmsselectedapp = "BGTL", "08T", "I08TZ"
    refdata.getApproachRefForContext = function(context)
        assert(context.icao == "BGTL" and context.runway == "08T"
            and context.selectedAppId == "I08TZ" and context.requireCommitted,
            "Approach-Ref receives the full true-runway identity, not its radio label")
        if apiAvailable then
            return { selected = true, procedure_type = "ILS", resolved_nav_kind = "ILS" }, nil, "accepted"
        end
        return nil, nil, "absent"
    end
    local context = yal.getAutoUnicomApproachContext()
    assert(context.arrival_runway == "08T" and context.approach_procedure_type == "ILS"
        and context.approach_suffix == "Z", "I08TZ parses against 08T even without Approach-Ref")
    assert(core.normalizeRunway(context.arrival_runway) == "08", "radio presentation still omits T")
    assert(not yal.isArrivalFinalEstablished(), "selected true-runway ILS still requires capture")
    refs.aplpvloccapturedstat = def.CAPTURED
    assert(not yal.isArrivalFinalEstablished(), "unrelated LPV capture cannot establish I08TZ")
    refs.aploccapturedstat = def.CAPTURED
    assert(yal.isArrivalFinalEstablished(), "captured true-runway ILS establishes with API or upstream fallback")
    refs.fmslegsmodactive = 1
    assert(not yal.isArrivalFinalEstablished(), "pending MOD still blocks a true-runway final")
    refs.fmslegsmodactive = 0

    hold = { active = true, waypoint = "HUXEL", path_type = "HM", entry_complete = true, exit_armed = false }
    refs.aploccapturedstat, refs.altitude_ft, refs.verticalspeed = 0, 4000, -800
    yal.autoUnicomRuntime.sent["arrival.descent_entry"] = true
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(yal.autoUnicomRuntime.holdApproachBlocked and count("arrival.approach") == 0,
        "actual hold suppresses approach reports before capture")
    local staleHold = { hold_waypoint = "HUXEL", hold_path_type = "HM",
        hold_cycle = yal.autoUnicomRuntime.holdCycle }

    now, refs.aploccapturedstat, gate = 1, def.CAPTURED, false
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(yal.autoUnicomRuntime.holdApproachBlocked and count("enroute.hold_exit") == 0,
        "capture outside the existing final geometry gate does not release the hold prematurely")

    now, gate = 2, true
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(hold.active and not hold.exit_armed and not yal.autoUnicomRuntime.holdApproachBlocked
        and count("enroute.hold_exit") == 1 and count("arrival.approach") == 1,
        "accepted ILS capture releases the procedural hold without waiting for API active to clear")
    assert(yal.isAutoUnicomEventCurrent("enroute.hold_exit", staleHold),
        "factual hold exit remains dispatchable while the API still exposes HUXEL")
    assert(not yal.isAutoUnicomEventCurrent("enroute.hold_descending", staleHold),
        "old holding descent copies become invalid after final capture")

    now = 7
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(count("arrival.on_final") == 1 and yal.isAutoUnicomEventCurrent("arrival.on_final", {}),
        "existing five-second stability produces one established-final report")
    refs.radioaltitude, refs.altitude_ft, now = 300, 500, 8
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    now = 10
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(count("arrival.short_final") == 1 and yal.isAutoUnicomEventCurrent("arrival.short_final", {}),
        "short final also qualifies with the original hold still exposed")
    local exitIndex, finalIndex, shortIndex
    for index, event in ipairs(events) do
        if event.id == "enroute.hold_exit" then exitIndex = index end
        if event.id == "arrival.on_final" then finalIndex = index end
        if event.id == "arrival.short_final" then shortIndex = index end
    end
    assert(exitIndex < finalIndex and finalIndex < shortIndex,
        "true-runway hold exit, established final and short final retain their event order")
    assert(count("enroute.hold_descending") == 0 and count("enroute.holding") == 0,
        "no obsolete holding reports are generated after capture")
    hold = { active = false }
    now = 11
    yal.updateAutoUnicomHoldEvents()
    yal.updateAutoUnicomDescentEvents()
    assert(count("enroute.hold_exit") == 1 and count("arrival.on_final") == 1
        and count("arrival.short_final") == 1, "later API hold-clear cannot duplicate the reports")

    -- Replay BGTL flight checkpoints through real distance, alignment and cross-track helpers.
    reset()
    refs.desicao, refs.desrwy, refs.fmsselectedapp = "BGTL", "08T", "I08TZ"
    yal.autoUnicomRuntime.sent["arrival.descent_entry"] = true
    geometry = { start_lat = 76.530014, start_lon = -68.761894,
        end_lat = 76.532364, end_lon = -68.645531, course_deg_mag = 120.782364 }
    hold = { active = true, waypoint = "HUXEL", path_type = "HM", entry_complete = true, exit_armed = false }
    yal.aircraftlatpos, yal.aircraftlonpos, yal.groundtrackmag = "lat", "lon", "track"
    local stubGate, stubDistance, stubHeading, atan2 = yal.isArrivalRunwayRadioAltGateOpen,
        helpers.getdistance, helpers.headingdiff, math.atan2
    yal.isArrivalRunwayRadioAltGateOpen = realRunwayRadioAltGate
    helpers.getdistance, helpers.headingdiff = realHelpers.getdistance, realHelpers.headingdiff
    math.atan2 = math.atan2 or math.atan
    local function checkpoint(time, lat, lon, altitude, radioAltitude, track, phase)
        now = time
        refs.lat, refs.lon, refs.altitude_ft, refs.radioaltitude, refs.track = lat, lon, altitude, radioAltitude, track
        refs.aploccapturedstat, refs.verticalspeed = def.CAPTURED, -800
        refs.fmsflightphase = phase or def.FMSFLIGHTPHASE_DESCENT
        yal.updateAutoUnicomHoldEvents()
        yal.updateAutoUnicomDescentEvents()
    end
    checkpoint(9742, 76.482597, -70.161163, 4000.438965, 3634.759277, 64.142204)
    assert(yal.autoUnicomRuntime.holdApproachBlocked and count("enroute.hold_exit") == 0,
        "recorded early LOC capture outside final geometry does not qualify yet")
    checkpoint(10020, 76.520821, -69.209923, 2417.328857, 2207.655273, 120.533295)
    assert(not yal.autoUnicomRuntime.holdApproachBlocked and count("enroute.hold_exit") == 1,
        "recorded aligned BGTL final qualifies using real geometry despite stale active hold")
    checkpoint(10026, 76.520821, -69.209923, 2417.328857, 2207.655273, 120.533295)
    assert(count("arrival.on_final") == 1, "recorded final geometry survives the existing stability timer")
    checkpoint(10176, 76.528831, -68.818649, 577.559021, 498.101593, 120.492180,
        def.FMSFLIGHTPHASE_GO_AROUND_ARMED)
    checkpoint(10178, 76.528831, -68.818649, 577.559021, 498.101593, 120.492180,
        def.FMSFLIGHTPHASE_GO_AROUND_ARMED)
    assert(count("arrival.short_final") == 1 and count("enroute.hold_exit") == 1,
        "recorded sub-500ft checkpoint qualifies through the real tighter short-final geometry")
    yal.isArrivalRunwayRadioAltGateOpen, helpers.getdistance, helpers.headingdiff, math.atan2 =
        stubGate, stubDistance, stubHeading, atan2
end
refdata.getApproachRefForContext = readApproachRef

for _, selection in ipairs({ { "27", "I27" }, { "01L", "I01L" }, { "09R", "I09R" }, { "18C", "I18C" } }) do
    reset()
    refs.desrwy, refs.fmsselectedapp, refs.aploccapturedstat = selection[1], selection[2], def.CAPTURED
    assert(yal.getAutoUnicomApproachContext().arrival_runway == selection[1]
        and yal.isArrivalFinalEstablished(), "magnetic and L/R/C runway identities remain unchanged")
end

reset()
yal.autoUnicomRuntime.sent["arrival.on_final"] = true
refs.apgoaround = def.ON
assert(not yal.isArrivalFinalEstablished(), "actual AP go-around excludes final before FMC phase 8")
yal.notifyAutoUnicomGoAround()
yal.notifyAutoUnicomGoAround()
assert(count("arrival.go_around_started") == 1 and count("arrival.go_around") == 1,
    "one GA control and one factual transmission per accepted activation")
assert(not yal.autoUnicomRuntime.sent["arrival.on_final"], "GA rearms later approach qualification")
assert(yal.autoUnicomRuntime.arrivalEpoch == 1, "GA invalidates old arrival snapshots")
refs.apgoaround = 0
yal.loopStateTables = { { lock = def.GOAROUNDPROCEDURE, stepindex = 0 } }
assert(not yal.isAutoUnicomGoAroundActive(), "loop locked before prerequisites is not an accepted manual GA")
yal.loopStateTables[1].stepindex = 1
assert(yal.isAutoUnicomGoAroundActive(), "accepted manual GA uses existing post-prerequisite step state")

reset()
yal.updateAutoUnicomArrivalContext()
assert(yal.autoUnicomRuntime.arrivalRunwaySnapshot.width_m == 90, "existing taxi cache enriches retained runway width")
refs.desrwy, geometry = "09", nil
yal.updateAutoUnicomArrivalContext()
assert(not yal.autoUnicomRuntime.arrivalRunwaySnapshot, "new runway without geometry cannot reuse old runway geometry")
assert(events[1].id == "arrival.context_changed", "selection change invalidates only queued arrival intentions")
geometry = { start_lat = 78.2, start_lon = 15.4, end_lat = 78.3, end_lon = 15.5 }
yal.updateAutoUnicomArrivalContext()
refs.airgroundsensor = def.ON
yal.updateAutoUnicomArrivalContext()
refs.desicao, refs.desrwy = "ENAT", "11"
yal.updateAutoUnicomArrivalContext()
assert(yal.autoUnicomRuntime.arrivalIcao == "ENSB" and yal.autoUnicomRuntime.arrivalRunway == "09",
    "FMC reset or next-flight selection cannot replace the landed runway")
local checkedBand
yal.getAircraftRunwayGeometry = function(_, band, _, runway)
    checkedBand = band
    assert(runway == yal.autoUnicomRuntime.arrivalRunwaySnapshot, "clearance uses retained runway")
    return { valid = true, is_on_surface = true }
end
assert(not yal.isAutoUnicomArrivalRunwayClear() and checkedBand == 75,
    "wide runway requires width/2 plus conservative 737NG envelope, not fixed 40m")
yal.autoUnicomRuntime.arrivalRunwaySnapshot.width_m = nil
yal.taxiComponent = nil
assert(yal.isAutoUnicomArrivalRunwayClear() == nil, "unknown width is not proof of runway clearance")
yal.getAutoUnicomNearestParkingPayload = function() return { arrival_parking_name = "4" } end
yal.parkingbrakepos, refs.parkingbrakepos = "parkingbrakepos", def.ON
refs.groundspeed = 0
yal.baselineAutoUnicomArrivalGroundState()
assert(yal.autoUnicomRuntime.arrivalGroundBaselinePending, "unknown geometry defers ground baseline, not historical reports")
yal.autoUnicomRuntime.arrivalRunwaySnapshot.width_m = 90
yal.getAircraftRunwayGeometry = function() return { valid = true, is_on_surface = false } end
yal.baselineAutoUnicomArrivalGroundState()
assert(not yal.autoUnicomRuntime.arrivalGroundBaselinePending
    and yal.autoUnicomRuntime.sent["arrival.runway_vacated"] and yal.autoUnicomRuntime.sent["arrival.parking_position"],
    "late geometry at parked reload establishes baseline without replay")
yal.acceptPostLandingProcedureState(def.AFTERLANDINGPROCEDURE)
assert(yal.flightstate == def.FLIGHTSTATETAXITOGATE and refs.flightstatedr == def.FLIGHTSTATETAXITOGATE,
    "accepted postlanding procedure owns state even if its first checklist step is skipped")

reset()
yal.flightstate = def.FLIGHTSTATEPREFLIGHT
yal.updateAutoUnicomDepartureContext()
yal.autoUnicomRuntime.sent["departure.taxi_runway"] = true
yal.autoUnicomRuntime.sent["departure.start_push"] = true
refs.deprwy = "29"
yal.updateAutoUnicomDepartureContext()
assert(not yal.autoUnicomRuntime.sent["departure.taxi_runway"] and yal.autoUnicomRuntime.sent["departure.start_push"],
    "departure context rearms relevant runway intentions, not an old pushback")

reset()
accepted = false
yal.updateAutoUnicomDescentEvents()
assert(not yal.autoUnicomRuntime.sent["arrival.descent_entry"], "rejected descent publication is not consumed")
accepted, now = true, 1
yal.updateAutoUnicomDescentEvents()
assert(yal.autoUnicomRuntime.sent["arrival.descent_entry"], "current descent observation retries after missing inputs resolve")
assert(yal.autoUnicomRuntime.descentFromPressureAltitude == 11900, "observed pressure is not fabricated from planned FL")

for _, loss in ipairs({ 200, 201 }) do
    reset()
    yal.descentEntryReason = "descent"
    yal.autoUnicomRuntime.descentFromAltitude = 39000
    yal.autoUnicomRuntime.descentFromPressureAltitude = 39000
    refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = 38550, 38550, 38550
    accepted = false
    yal.updateAutoUnicomDescentEvents()
    refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = 38550 - loss, 38550 - loss, 38550 - loss
    accepted = true
    yal.updateAutoUnicomDescentEvents()
    assert(count("arrival.on_descent") == (loss == 200 and 1 or 0),
        "retry distance starts at confirmation, not the reported origin")
end

reset()
hold = { active = true, waypoint = "BIRCO", path_type = "HM", entry_complete = false,
    target_altitude_ft = 5100 }
accepted = false
yal.updateAutoUnicomHoldEvents()
assert(yal.autoUnicomRuntime.holdEntryPending, "rejected hold entry retains pending actual event")
accepted, now = true, 1
yal.updateAutoUnicomHoldEvents()
assert(not yal.autoUnicomRuntime.holdEntryPending, "current hold entry retries until accepted")
hold.entry_complete = true
assert(not yal.isAutoUnicomEventCurrent("enroute.hold_enter", {
    hold_waypoint = "BIRCO", hold_path_type = "HM", hold_target_altitude_ft = 5100
}), "queued entering-hold claim expires when entry is complete")

reset()
yal.updateAutoUnicomArrivalContext()
local originalKey = yal.autoUnicomRuntime.arrivalContextKey
refs.fmslegsmodactive, refs.desrwy, refs.fmsselectedapp = 1, "09", "I09"
yal.updateAutoUnicomArrivalContext()
assert(yal.autoUnicomRuntime.arrivalContextKey == originalKey and #events == 0,
    "unexecuted MOD does not advance arrival epoch or erase queued accepted messages")
refs.desrwy, refs.fmsselectedapp, refs.fmslegsmodactive = "27", "I27", 0
yal.updateAutoUnicomArrivalContext()
assert(#events == 0, "cancelled same-context MOD preserves the original arrival epoch")
refs.desrwy, refs.fmsselectedapp = "09", "I09"
yal.updateAutoUnicomArrivalContext()
assert(count("arrival.context_changed") == 1, "executed new selection invalidates the previous arrival")

reset()
hold = { active = true, waypoint = "BIRCO", path_type = "HM", entry_complete = true,
    target_altitude_ft = 5100 }
refs.altitude_ft, refs.verticalspeed = 5100, 0
yal.updateAutoUnicomHoldEvents()
now = 3
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.holding") == 1, "initial actually held level is reported once")
local firstCycle = yal.autoUnicomRuntime.holdCycle
hold.target_altitude_ft = 3100
now = 4
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_descending") == 0, "editing a hold target is not actual descent")
refs.altitude_ft, refs.verticalspeed = 4900, -900
now = 5
yal.updateAutoUnicomHoldEvents()
now = 8
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_descending") == 1, "actual descent from the first held level is reported")
assert(yal.autoUnicomRuntime.holdCycle > firstCycle, "old held-level copies have a different cycle")
assert(not yal.isAutoUnicomEventCurrent("enroute.holding", {
    hold_waypoint = "BIRCO", hold_path_type = "HM", hold_cycle = firstCycle, hold_target_altitude_ft = 3100
}), "old cycle cannot be dispatched after rearming")
refs.altitude_ft, refs.verticalspeed = 3100, 0
now = 9
yal.updateAutoUnicomHoldEvents()
now = 12
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.holding") == 2, "newly reached held level is not suppressed by the first report")
refs.altitude_ft, refs.verticalspeed = 3105, 80
now = 13
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.holding") == 2, "normal holding fluctuations do not rearm the level report")
hold.target_altitude_ft = 2100
refs.altitude_ft, refs.verticalspeed = 2900, -900
now = 14
yal.updateAutoUnicomHoldEvents()
now = 17
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_descending") == 2, "same hold supports another real altitude cycle")
refs.altitude_ft, refs.verticalspeed = 2100, 0
now = 18
yal.updateAutoUnicomHoldEvents()
now = 21
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.holding") == 3, "second new held level is reported")
hold.exit_armed = true
yal.updateAutoUnicomHoldEvents()
assert(yal.autoUnicomRuntime.holdApproachBlocked and count("enroute.hold_exit") == 0,
    "EXIT ARMED alone cannot release approach or claim a physical exit")
hold.exit_armed = false
yal.updateAutoUnicomHoldEvents()
assert(yal.autoUnicomRuntime.holdApproachBlocked and not yal.autoUnicomRuntime.sent["arrival.approach"],
    "cancelled EXIT ARMED remains blocked without consuming the future approach")
hold.exit_armed, refs.aploccapturedstat = true, def.CAPTURED
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_exit") == 1, "actual established final can release a procedural hold before API active clears")
hold = { active = false }
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_exit") == 1, "physical exit after established final is not reported twice")

reset()
hold = { active = true, waypoint = "BIRCO", path_type = "HM", entry_complete = true }
refs.altitude_ft, refs.verticalspeed = 5100, 0
yal.updateAutoUnicomHoldEvents()
accepted, hold = false, { active = false }
yal.updateAutoUnicomHoldEvents()
assert(not yal.autoUnicomRuntime.holdApproachBlocked and yal.autoUnicomRuntime.holdExitPending,
    "failed radio publication cannot keep the actual aircraft stuck in the old hold")
accepted, now = true, 1
yal.updateAutoUnicomHoldEvents()
assert(count("enroute.hold_exit") == 1 and not yal.autoUnicomRuntime.holdExitPending,
    "current factual hold exit retries without freezing the runtime owner")

reset()
refs.apgoaround, refs.verticalspeed = def.ON, 1500
yal.notifyAutoUnicomGoAround()
yal.updateAutoUnicomDescentEvents()
refs.apgoaround = def.OFF
yal.updateAutoUnicomDescentEvents()
assert(yal.autoUnicomRuntime.goAroundNotified and count("arrival.approach") == 0,
    "a transient GA flag loss during actual climb cannot restart approach reports")
refs.altitude_ft, refs.verticalspeed, now = 6000, -700, 10
yal.updateAutoUnicomDescentEvents()
refs.aploccapturedstat = def.CAPTURED
yal.updateAutoUnicomDescentEvents()
now = 15
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.go_around") == 1 and count("arrival.approach") == 1 and count("arrival.on_final") == 1,
    "same-runway second approach and final qualify again after the actual missed climb")
assert(count("arrival.on_descent") == 0 and count("arrival.top_of_descent") == 0
    and count("arrival.descent_level_10000") == 0, "second approach does not replay TOD or descent boundaries")
refs.radioaltitude, refs.altitude_ft, now = 300, 300, 16
yal.updateAutoUnicomDescentEvents()
now = 18
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.short_final") == 1, "second approach also rearms existing short-final qualification")
refs.fmsflightphase, refs.verticalspeed, now = def.FMSFLIGHTPHASE_GO_AROUND, 1500, 20
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.go_around") == 2, "another actual missed approach is a distinct episode")
refs.fmsflightphase, refs.verticalspeed = def.FMSFLIGHTPHASE_DESCENT, -700
refs.radioaltitude, refs.altitude_ft = 1000, 6000
refs.desrwy, refs.fmsselectedapp, now = "09", "I09", 30
yal.updateAutoUnicomDescentEvents()
now = 35
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.approach") == 2 and count("arrival.on_final") == 2,
    "different-runway second approach uses the same existing final authority")

reset()
accepted, refs.apgoaround, refs.verticalspeed = false, def.ON, 1500
yal.notifyAutoUnicomGoAround()
assert(yal.autoUnicomRuntime.goAroundReportPending, "rejected GA publication is not consumed")
accepted, now = true, 1
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.go_around") == 1 and not yal.autoUnicomRuntime.goAroundReportPending,
    "actual GA retries only until local acceptance")
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.go_around") == 1, "AP/manual/FMC owners cannot duplicate the same accepted GA report")
yal.getAutoUnicomFlightPlanContext = function() return nil end
events = {}
yal.baselineAutoUnicomRuntimeEvents()
yal.updateAutoUnicomDescentEvents()
assert(count("arrival.go_around") == 0 and not yal.autoUnicomRuntime.goAroundReportPending,
    "reload during a missed approach establishes a baseline, not historical radio traffic")

reset()
refs.fmsnavmode, refs.fmsfplnnavid, refs.fmsgpswptpath, refs.fmsholdterm = 3, "BIRCO", "HM", 2
yal.holdRuntime = nil
local legacy = realHoldRuntimeState()
assert(legacy.active and legacy.source == "legacy" and legacy.exit_armed and legacy.entry_complete == nil,
    "upstream retains the existing limited hold detection without invented entry or altitude authority")
yal.holdRuntime = { api_version = "hold_version", update_seq = "hold_seq" }
refs.hold_version, refs.hold_seq = 1, 3
assert(realHoldRuntimeState().source == "legacy", "unstable optional API retains upstream fallback")
yal.holdRuntime = nil

local snapshot = { flight_epoch = 1, effective_callsign = "DLH3210", departure_icao = "ENAT",
    departure_runway = "11", navigation_context_id = "BIRCO", mcp_altitude_ft = 37000,
    planned_altitude_ft = 37000, altitude_ft = 10000 }
local event = { id = "departure.climb_level_10000", snapshot = snapshot }
local current = {}
for key, value in pairs(snapshot) do current[key] = value end
assert(core.isEventSnapshotCurrent(event, current), "unchanged live context is dispatchable")
current.mcp_altitude_ft = 12000
assert(not core.isEventSnapshotCurrent(event, current), "changed selected target invalidates frozen intention")
current.mcp_altitude_ft, current.altitude_ft = 37000, 10500
assert(not core.isEventSnapshotCurrent(event, current), "old altitude claim is not dispatched late")
event.id = "departure.airborne"
assert(not core.isEventSnapshotCurrent(event, current), "airborne passing-altitude claim is checked too")
local approach = { flight_epoch = 1, effective_callsign = "DLH3210", arrival_icao = "ENSB",
    arrival_runway = "27", altitude_ft = 6000, vertical_speed_fpm = -1000 }
local level = {}
for key, value in pairs(approach) do level[key] = value end
level.vertical_speed_fpm = 0
assert(not core.isEventSnapshotCurrent({ id = "arrival.approach", snapshot = approach }, level),
    "level-off invalidates frozen on-descent wording within the same altitude band")

local writes, allow = {}, false
local mailbox = core.newMailbox({
    validate = function() return allow, "changed" end,
    writeText = function() writes[#writes + 1] = "text"; return true end,
    writeVoiceText = function() writes[#writes + 1] = "voice"; return true end,
    writeChannels = function() writes[#writes + 1] = "channels"; return true end,
    writeSeq = function() writes[#writes + 1] = "seq"; return true end
})
local api = { api_version = 3, ready = 1, mode = 2, transport_state = 5, request_seq = 10, result_seq = 10 }
assert(mailbox:enqueue({ id = "stale", text = "Old intention", created_at = 0, expires_at = 60 }))
mailbox:tick(api, 1)
assert(#writes == 0 and #mailbox.queue == 0, "stale event is removed before any payload write")
allow = true
assert(mailbox:enqueue({ id = "current", text = "Current intention", voice_text = "Current intention",
    created_at = 0, expires_at = 60 }))
mailbox:tick(api, 2)
assert(table.concat(writes, ",") == "text,voice,channels,seq", "existing API-v3 sequence commit remains last")
local outstanding, nextSeq = mailbox.outstanding, mailbox.nextSeq
mailbox.blocked = true
mailbox:clearQueued()
assert(mailbox.outstanding == outstanding and mailbox.nextSeq == nextSeq and mailbox.blocked,
    "local reset cannot erase committed request, sequence or uncertain-delivery block")

-- Reload baseline -> actual crossing -> text/voice, without optional aircraft APIs.
do
    local function render(observed, transitionLevel)
        return assert(core.newEvent(observed.id, {
            effective_callsign = "DLH3210", aircraft_type = "B738",
            arrival_icao = refs.desicao, arrival_runway = refs.desrwy, approach_type = "ILS",
            altitude_ft = refs.altitude_ft, pressure_altitude_ft = refs.pressurealtitudeft,
            vertical_speed_fpm = refs.verticalspeed, transition_level_ft = transitionLevel or 7000,
            progress_boundary_ft = observed.payload.progress_boundary_ft
        }, now, realHelpers.spellNato))
    end

    for _, case in ipairs({
        { 10000, 9963.365234375, 9943.8427734375, "FL100", "flight level one zero zero" },
        { 20000, 19951.26171875, 19935.08984375, "FL200", "flight level two zero zero" },
        { 30000, 29931.4765625, 29885.9375, "FL300", "flight level tree zero zero" },
        { 40000, 39931, 39885, "FL400", "flight level fower zero zero" },
        { 10000, 9963.365234375, 9943.8427734375, "10000ft", "one zero zero zero zero feet", 18000 }
    }) do
        reset()
        local boundary = case[1]
        local key = "arrival.descent_level_" .. tostring(boundary)
        refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = boundary + 300, boundary + 300, boundary + 280
        yal.baselineAutoUnicomRuntimeEvents()
        assert(not yal.autoUnicomRuntime.sent[key], "reload cannot consume a still-future descent boundary: " .. key)
        yal.updateAutoUnicomDescentEvents()
        assert(#events == 0, "reload above a boundary cannot replay descent entry or report the crossing early")

        refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = case[2], case[2], case[3]
        yal.updateAutoUnicomDescentEvents()
        yal.updateAutoUnicomDescentEvents()
        local id = boundary == 10000 and "arrival.approach" or key
        assert(#events == 1 and count(id) == 1, "forthcoming crossing is reported exactly once after reload: " .. key)
        local observed = events[1]
        assert(observed.payload.progress_boundary_ft == boundary, "real crossing retains its boundary payload: " .. key)
        local message = render(observed, case[6])
        assert(message.text:find("passing " .. case[4], 1, true), "reload crossing text: " .. message.text)
        assert(message.voice_text:find("passing " .. case[5], 1, true), "reload crossing voice: " .. message.voice_text)
        assert(message.snapshot.altitude_ft == case[2] and message.snapshot.pressure_altitude_ft == case[3],
            "boundary wording must not overwrite measured indicated or pressure altitude")
        if boundary == 10000 and not case[6] then
            observed.payload.progress_boundary_ft = nil
            local ordinary = render(observed)
            assert(ordinary.text:find("passing FL99", 1, true)
                and ordinary.voice_text:find("passing flight level niner niner", 1, true),
                "ordinary non-boundary approach still reports actual pressure altitude, not an invented FL100")
        end
    end

    for _, boundary in ipairs({ 10000, 20000, 30000, 40000 }) do
        for _, offset in ipairs({ 0, -300 }) do
            reset()
            refs.altitude, refs.altitude_ft = boundary + offset, boundary + offset
            refs.pressurealtitudeft = boundary + offset - 20
            yal.baselineAutoUnicomRuntimeEvents()
            assert(yal.autoUnicomRuntime.sent["arrival.descent_level_" .. tostring(boundary)],
                "reload at or below an already-passed boundary must baseline it")
            if boundary > 10000 then
                assert(not yal.autoUnicomRuntime.sent["arrival.descent_level_" .. tostring(boundary - 10000)],
                    "baselining a passed boundary must leave the next lower boundary open")
            end
            yal.updateAutoUnicomDescentEvents()
            assert(#events == 0, "reload at or below a boundary cannot replay historical descent or approach reports")
        end
    end

    reset()
    refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = 10300, 10300, 10280
    yal.updateAutoUnicomDescentEvents()
    assert(count("arrival.on_descent") == 1 and yal.autoUnicomRuntime.sent["arrival.descent_level_10000"],
        "actual descent entry near a boundary retains its existing proximity suppression")
end

-- Real producer -> adapter -> mailbox -> invalidation -> producer, without network I/O.
do
    local adapter = require("auto_unicom")
    local writes, apiRefs = {}, {}
    for _, field in ipairs({ "api_version", "ready", "mode", "transport_state", "effective_callsign",
        "request_seq", "result_seq", "result_code", "request_text", "request_voice_text",
        "request_channels", "voice_result_seq", "voice_result_code" }) do
        apiRefs[field] = "test_api_" .. field
    end
    local function setup(altitude, entryPending, beforeDescent)
        reset()
        writes = {}
        refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = altitude, altitude, altitude
        refs.fmsfplnnavid, refs.fmsnavmode, refs.fmsgpswptpath = "BIRCO", 0, "TF"
        refs[apiRefs.api_version], refs[apiRefs.ready], refs[apiRefs.mode] = 3, 1, 2
        refs[apiRefs.transport_state], refs[apiRefs.effective_callsign] = 4, "DLH3210"
        refs[apiRefs.request_seq], refs[apiRefs.result_seq], refs[apiRefs.result_code] = 100, 100, 21
        refs[apiRefs.voice_result_seq], refs[apiRefs.voice_result_code] = 100, 20
        if not entryPending then yal.autoUnicomRuntime.sent["arrival.descent_entry"] = true end
        adapter.configure({
            yal = yal, def = def, helpers = helpers, refs = apiRefs,
            sources = { pressure_altitude = "pressurealtitudeft" },
            read = function(prop) return refs[prop] end,
            writeText = function(prop, text) refs[prop] = text; return true end,
            writeChannels = function(prop, value) refs[prop] = value; return true end,
            writeSeq = function(prop, value)
                refs[prop] = value
                writes[#writes + 1] = refs[apiRefs.request_text]
                return true
            end
        })
        yal.setRuntimeEventSink(function(id, payload) return adapter.handleYalEvent(id, payload, now) end)
        adapter.tick(true, now)
        if beforeDescent then beforeDescent() end
        yal.updateAutoUnicomDescentEvents()
        assert(adapter.getDebugState().queue_depth == 1, "real producer queued exactly one current arrival")
    end

    local function checkDescentOrigin(level, observed, pressure, expected, spoken, reload, delayed)
        setup(observed, true, function()
            yal.fmctranslvl, yal.fmccruisealt = "tl", "cruise"
            refs.tl, refs.cruise = 6000, 41000
            yal.descentEntryReason = "descent"
            yal.flightstate, refs.fmsflightphase = def.FLIGHTSTATECRUISE, def.FMSFLIGHTPHASE_CRUISE
            yal.autoUnicomRuntime.cruiseInitialized = true
            yal.autoUnicomRuntime.cruiseWaypoint = "BIRCO"
            yal.autoUnicomRuntime.cruiseLastReportAt = now
            refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = level, level, level + 2
            refs.verticalspeed = 0
            yal.updateAutoUnicomCruiseEvent()
            refs.fmsflightphase, refs.verticalspeed = def.FMSFLIGHTPHASE_DESCENT, -1103
            refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = observed, observed, pressure
            if reload then yal.baselineAutoUnicomRuntimeEvents() end
            yal.updateAutoUnicomCruiseEvent()
            if delayed then
                now = 12
                refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = 38550, 38550, 38550
                yal.updateAutoUnicomCruiseEvent()
            end
            yal.flightstate = def.FLIGHTSTATEAPPROACH
        end)
        refs[apiRefs.transport_state] = 5
        adapter.tick(true, now + 1)
        assert(#writes == 1 and writes[1]:find("descent started from " .. expected, 1, true), tostring(writes[1]))
        local voice = refs[apiRefs.request_voice_text]
        assert(refs[apiRefs.request_channels] == 3 and voice:find("descent started from " .. spoken, 1, true), tostring(voice))
    end
    checkDescentOrigin(39000, 38956, 38933, "FL390", "flight level tree niner zero")
    checkDescentOrigin(39000, 38956, 38933, "FL390", "flight level tree niner zero", false, true)
    checkDescentOrigin(40500, 40430, 40428, "FL405", "flight level fower zero fife")
    checkDescentOrigin(39000, 38956, 38933, "FL389", "flight level tree eight niner", true)
    checkDescentOrigin(39000, 37000, 37000, "FL370", "flight level tree seven zero")

    setup(6000)
    refs.fmsfplnnavid, refs[apiRefs.transport_state], now = "NESDI", 5, 1
    adapter.tick(true, now)
    assert(#writes == 0 and not yal.autoUnicomRuntime.sent["arrival.approach"],
        "real adapter rearms uncommitted approach after raw fix change")
    yal.updateAutoUnicomDescentEvents()
    adapter.tick(true, now)
    assert(#writes == 1 and writes[1]:find("NESDI next", 1, true),
        "real producer regenerates and commits current next waypoint")
    local seq = adapter.getDebugState().outstanding_seq
    refs[apiRefs.result_seq], refs[apiRefs.voice_result_seq] = seq, seq
    adapter.tick(true, 2)
    refs.fmsfplnnavid = "HUXEL"
    yal.updateAutoUnicomDescentEvents()
    adapter.tick(true, 3)
    assert(#writes == 1, "later leg change cannot duplicate already committed approach")

    for _, staleBoundary in ipairs({ false, true }) do
        setup(20000)
        refs.fmsselectedstar = "NELSA2"
        yal.updateAutoUnicomArrivalContext()
        assert(adapter.getDebugState().queue_depth == 0
            and not yal.autoUnicomRuntime.sent["arrival.descent_level_20000"],
            "EXEC cleanup releases the actual producer's uncommitted progress flag")
        if staleBoundary then refs.altitude, refs.altitude_ft, refs.pressurealtitudeft = 19500, 19500, 19500 end
        yal.updateAutoUnicomDescentEvents()
        refs[apiRefs.transport_state] = 5
        adapter.tick(true, 1)
        assert(#writes == (staleBoundary and 0 or 1), "only a still-current crossing is regenerated after EXEC")
    end

    setup(39000, true)
    refs.fmsselectedstar = "NELSA2"
    yal.updateAutoUnicomArrivalContext()
    assert(not yal.autoUnicomRuntime.sent["arrival.descent_entry"], "EXEC releases only uncommitted descent entry")
    yal.updateAutoUnicomDescentEvents()
    refs[apiRefs.transport_state] = 5
    adapter.tick(true, 1)
    assert(#writes == 1 and writes[1]:find("NELSA2", 1, true), "descent entry is rebuilt against current committed STAR")

    setup(10000)
    refs.fmsfplnnavid, refs[apiRefs.transport_state] = "NESDI", 5
    adapter.tick(true, 1)
    assert(not yal.autoUnicomRuntime.sent["arrival.approach"]
        and not yal.autoUnicomRuntime.sent["arrival.descent_level_10000"],
        "converted 10k approach releases both aliases of its pending event")
    yal.updateAutoUnicomDescentEvents()
    adapter.tick(true, 2)
    assert(#writes == 1 and writes[1]:find("NESDI next", 1, true), "10k rearm produces one report, not two aliases")
end

os.time = realTime
print("test_auto_unicom_lifecycle: all checks passed")
