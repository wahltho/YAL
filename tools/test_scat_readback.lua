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
    return { os = "OSX", load = function() return {} end, cdef = function() end }
end
function globalProperty(ref) return ref end
local refs, messages, writes = {}, {}, 0
function get(ref) return refs[ref] end
function set() writes = writes + 1 end
local def = require("definitions")
local helpers = require("helpers")
helpers.logInfoTS = function() end
local vr = require("voicereadback")

local function fixture(api)
    refs, messages, writes = {}, {}, 0
    yal = setmetatable({
        approachRef = api and { scat_selected = "scatSelected" } or false,
        configvalues = {}, flightstate = def.FLIGHTSTATEAPPROACH,
        takeApuStartReadback = function() end,
        getlandinglightsstate = function() return def.OFF end,
        getcaptainbaroinhg = function() return 29.92 end,
        commandtableentry = function(kind, text)
            assert(kind == def.TEXT)
            messages[#messages + 1] = text
        end
    }, { __index = function(t, name)
        local ref = "test/" .. name
        rawset(t, name, ref)
        refs[ref] = 0
        return ref
    end })
    -- Initialize the same full readback path used in the simulator, with all
    -- unrelated controls unchanged and SCAT tuned before readback starts.
    refs[yal.mmrinstalled], refs[yal.lpvinstalled] = def.ON, def.OFF
    refs[yal.mmrcptactmode], refs[yal.mmrcptactvalue] = def.MMRGLS, 8870
    refs[yal.mmrfoactmode], refs[yal.mmrfoactvalue] = def.MMRVOR, 11370
    refs[yal.vhfnavsource], refs[yal.aponstat] = 0, def.ON
    refs[yal.autopilotpfdmode], refs[yal.autopilotpfdmodefo] = 6, 0
    vr.initialize(yal)
end

local function has(text)
    for _, message in ipairs(messages) do if message == text then return true end end
    return false
end

local function assertNoGlsOrAutoland()
    for _, message in ipairs(messages) do
        assert(not message:find("G L S", 1, true) and not message:find("Autoland", 1, true), message)
    end
    assert(writes == 0, "readback must never tune radios or control the autopilot")
end

fixture(true)
assert(helpers.isScatMmrSelected(1) and not helpers.isScatMmrSelected(2), "receiver identities must differ")
assert(helpers.getCurrentApproachModeLabel(1) == "S C A T One", "PFD GLS transport must be named SCAT")
refs[yal.mmrcptactvalue] = 8871
vr.run(yal)
assert(has("Captain M M R S C A T One Channel 0 8 8 7 1"), "Captain channel retains zero and SCAT name")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.mmrfoactmode], refs[yal.mmrfoactvalue] = def.MMRGLS, 8870
vr.run(yal)
assert(has("Both M M R S C A T One Channel 0 8 8 7 0"), "manually matching SCAT receivers retain correct label")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.mmrfoactmode], refs[yal.mmrfoactvalue] = def.MMRGLS, 8871
vr.run(yal)
assert(has("Copilot M M R S C A T One Channel 0 8 8 7 1"), "FO-only change uses physical FO identity")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.apglsloccapturedstat], refs[yal.apglsgscapturedstat] = def.CAPTURED, def.CAPTURED
vr.run(yal)
assert(has("S C A T One Localizer Captured") and has("S C A T One Glide Path Captured"),
    "SCAT capture does not depend on the LPV tablet option")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.apappstat] = def.ON
refs[yal.apglsloccapturedstat], refs[yal.apglsgscapturedstat] = def.ARMED, def.ARMED
vr.run(yal)
assert(has("S C A T One Approach Armed"), "APP arming must not announce GLS")
assertNoGlsOrAutoland()
refs[yal.autopilotpfdmode] = 0
assert(helpers.getCurrentApproachModeLabel(1) == "S C A T One", "capture-status label fallback remains SCAT")

fixture(true)
refs[yal.apflarestat], refs[yal.aprolloutstat] = def.ON, def.ON
vr.run(yal)
vr.run(yal)
assert(not has("Autoland Armed"), "even transient FLARE/ROLLOUT cannot imply SCAT autoland")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.mmrcptactvalue], refs[yal.mmrfoactmode], refs[yal.mmrfoactvalue] = 20591, def.MMRGLS, 8870
refs[yal.vhfnavsource] = 1
vr.initialize(yal)
refs[yal.apglsloccapturedstat], refs[yal.apglsgscapturedstat] = def.CAPTURED, def.CAPTURED
assert(helpers.isScatMmrSelected(1, true), "Captain capture follows FO when VHF source is right")
vr.run(yal)
assert(has("S C A T One Localizer Captured") and has("S C A T One Glide Path Captured"),
    "routed SCAT captures retain their own name")
assertNoGlsOrAutoland()

fixture(true)
refs[yal.mmrfoactmode], refs[yal.mmrfoactvalue], refs[yal.vhfnavsource] = def.MMRGLS, 20591, 1
refs[yal.lpvinstalled] = def.ON
refs[yal.apglsloccapturedstat], refs[yal.apglsgscapturedstat] = def.CAPTURED, def.CAPTURED
refs[yal.apflarestat], refs[yal.aprolloutstat] = def.ON, def.ON
assert(not helpers.isScatMmrSelected(1, true), "unused Captain SCAT must not relabel FO-sourced GLS")
assert(helpers.getCurrentApproachModeLabel(1) == "G L S")
vr.run(yal)
assert(has("G L S Localizer Captured") and has("G L S Glide Slope Captured") and has("Autoland Armed"),
    "genuine routed GLS retains capture and autoland readback")

fixture(true)
refs[yal.vhfnavsource], refs[yal.autopilotpfdmodefo] = -1, 6
assert(helpers.isScatMmrSelected(2, true) and helpers.getCurrentApproachModeLabel(2) == "S C A T One",
    "FO indication follows Captain when VHF source is left")
yal.mmrfoactmode = false
assert(not helpers.isScatMmrSelected(2), "missing FO ref must not silently use Captain")
for _, value in ipairs({ 999, 10000, 8870.5, 0 / 0, math.huge }) do
    refs[yal.mmrcptactvalue] = value
    assert(not helpers.isScatMmrSelected(1), "invalid channel cannot authorize SCAT identity")
end

fixture(false)
refs[yal.lpvinstalled] = def.ON
assert(not helpers.isScatMmrSelected(1) and helpers.getCurrentApproachModeLabel(1) == "G L S",
    "upstream without optional SCAT surface retains existing GLS labels")
refs[yal.apflarestat], refs[yal.aprolloutstat] = def.ON, def.ON
vr.run(yal)
assert(has("Autoland Armed"), "upstream autoland readback remains unchanged")

fixture(true)
refs[yal.mmrcptactmode], refs[yal.mmrcptactvalue] = def.MMRLPV, 97297
refs[yal.lpvinstalled], refs[yal.autopilotpfdmode] = def.ON, 8
refs[yal.aplpvloccapturedstat], refs[yal.aplpvgscapturedstat] = def.CAPTURED, def.CAPTURED
vr.run(yal)
assert(helpers.getCurrentApproachModeLabel(1) == "L P V" and has("Captain M M R L P V Channel 97297"),
    "LPV channel and mode labels unchanged")
assert(has("L P V Localizer Captured") and has("L P V Glide Slope Captured"), "LPV captures unchanged")
assert(writes == 0)
print("test_scat_readback: SCAT identity, routing, readbacks and upstream/GLS/LPV checks passed")
