-- Explicit host-only probe. Never autoloaded, deployed or run against real preferences.
if not sasl or type(sasl.readConfig) ~= "function" or type(sasl.writeConfig) ~= "function" then
    print("probe_hoppie_sasl_roundtrip: SKIP (requires a running SASL Lua context)")
    return false
end

local source = debug.getinfo(1, "S").source
assert(source:sub(1, 1) == "@", "run this probe with dofile from the checkout")
local filename = source:sub(2):gsub("\\", "/")
local suffix = "tools/probe_hoppie_sasl_roundtrip.lua"
assert(filename:sub(-#suffix) == suffix, "unexpected probe path")
local root = filename:sub(1, #filename - #suffix)
local function loadIn(path, env)
    if setfenv then
        return setfenv(assert(loadfile(path)), env)()
    end
    return assert(loadfile(path, "t", env))()
end
local function copy(t)
    local result = {}; for k, v in pairs(t) do result[k] = v end; return result
end

-- Resolve the real setting definitions without loading fonts or touching live module state.
local defEnv = setmetatable({ sasl = { getOS = sasl.getOS, getProjectName = function() return "YAL" end,
    getXPlanePath = function() return "/unused" end, getProjectPath = function() return "/unused" end,
    gl = { loadFont = function() return 0 end } } }, { __index = _G })
local def = loadIn(root .. "data/modules/Custom Module/definitions.lua", defEnv)
local temporary = os.tmpname()
assert(type(temporary) == "string" and #temporary > 0, "temporary path unavailable")
-- A unique file prefix avoids creating or using an X-Plane preferences directory.
def.XPOUTPUTPATH, def.OSSEPARATOR = temporary .. ".", ""
local path = def.XPOUTPUTPATH .. "preferencesYAL.prf"
local env = setmetatable({ sasl = { getOS = sasl.getOS, readConfig = sasl.readConfig,
    writeConfig = sasl.writeConfig, logDebug = function() end,
    logWarning = function() end },
    require = function(name) assert(name == "definitions"); return def end }, { __index = _G })
local function check(ok, detail)
    -- Production diagnostics contain field names/types/lengths, never credentials.
    assert(ok, detail or "native configuration roundtrip failed")
end
local ok, failure = pcall(function()
    local settings = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
    check(not settings.lastSaveError, settings.lastSaveError)
    local defaults = copy(settings.appSettings)
    local function verifyAll(expected)
        local saved, err = settings.writeSettings(expected)
        check(saved, err)
        local current, readError = settings.getSettings()
        check(not readError, readError)
        local restarted = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
        check(not restarted.lastSaveError, restarted.lastSaveError)
        for key, value in pairs(expected) do
            check(current[key] == value and restarted.appSettings[key] == value, "roundtrip mismatch: " .. key)
        end
        for key in pairs(restarted.appSettings) do
            check(expected[key] ~= nil, "unexpected setting on restart")
        end
    end
    local count = 0
    for _ in pairs(defaults) do count = count + 1 end
    verifyAll(defaults)
    -- Run the production command against a fresh SASL file, without any speech or provider.
    settings.appSettings.VOICEADVICEONLY = def.OFF
    check(settings.writeSettings(settings.appSettings))
    local file = assert(io.open(root .. "data/modules/Custom Module/yal.lua", "rb"))
    local source = file:read("*a")
    file:close()
    local first = assert(source:find("function P.toggleadviceonly()", 1, true))
    local last = assert(source:find("\nend", first, true))
    local runtime = { P = { configvalues = copy(settings.appSettings), commandtableentry = function() end },
        settings = settings, def = def }
    setfenv(assert(loadstring(source:sub(first, last + 3))), runtime)()
    for _, value in ipairs({ def.ON, def.OFF }) do
        check(runtime.P.toggleadviceonly())
        check(not settings.lastSaveError, settings.lastSaveError)
        local restarted = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
        check(restarted.appSettings.VOICEADVICEONLY == value, "Voice Advice toggle failed to persist")
    end
    print("SASL Voice Advice toggle: PASS")
    check(sasl.writeConfig(path, "info", { HOPPIEID = { item = "synthetic" }, VOICEADVICEONLY = 0 }))
    local blocked = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
    check(blocked.hoppieConfigError and not blocked.lastSaveError)
    blocked.appSettings.VOICEADVICEONLY = 1
    check(blocked.writeSettings(blocked.appSettings))
    local reloaded = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
    check(reloaded.hoppieConfigError and reloaded.appSettings.HOPPIEID.item == "synthetic")
    check(reloaded.appSettings.VOICEADVICEONLY == 1)
    check(not reloaded.writeSettings({ HOPPIEID = { item = "changed" } }))
    check(os.remove(path))
    settings = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
    for _, bound in ipairs({ -1000000, 1000000 }) do
        local expected = copy(defaults)
        for key, value in pairs(defaults) do
            if type(value) == "number" then expected[key] = settings.normalizeNumberSettingValue(key, bound) end
        end
        expected.HOPPIENETWORK = "SAYINTENTIONS"
        expected.IGNOREDYALUPDATEVERSION = "yal@4.9b4"
        expected.IGNOREDZIBOUPDATEVERSION = "zibo@4.05.35"
        expected.IGNOREDVNAVTABLEPACKAGE = "levelup@1.2.3"
        expected.SAVENUMBER = "1-8"
        expected.HOPPIEID, expected.HOPPIESIID = "00012345678901234", "synthetic-si"
        verifyAll(expected)
    end
    for _, value in ipairs({ "0", "1", "8", "1-4", "5-8", "1-8" }) do
        local expected = copy(defaults)
        expected.SAVENUMBER = value
        expected.BRIGHTMAINPANEL, expected.TAXIMAPZOOM = 0.3, 1.25
        expected.VOICEADVICEONLY, expected.AUTOFUNCTIONS = 0, 0
        verifyAll(expected)
        expected.VOICEADVICEONLY = 1
        verifyAll(expected)
    end
    for _, key in ipairs({ "00123", "0", "1e10", "true", "false", ":00123", "TEST#123", "key;123" }) do
        local expected = copy(defaults)
        expected.HOPPIEID, expected.HOPPIESIID = key, key
        verifyAll(expected)
    end
    print("SASL settings roundtrip: " .. count .. " settings, defaults, bounds, slots and mixed values PASS")
    for _, network in ipairs({ "HOPPIE", "SAYINTENTIONS" }) do
        for _, length in ipairs({ 0, 16, 17, 32, 256 }) do
            for _, digitsOnly in ipairs({ false, true }) do
                local key = digitsOnly and string.rep("7", length)
                    or ("Code_-" .. string.rep("a7", length)):sub(1, length)
                local candidate = copy(settings.appSettings)
                candidate.HOPPIENETWORK, candidate.HOPPIEID, candidate.HOPPIESIID = network, key, key
                candidate.AUTOFUNCTIONS, candidate.VOICEADVICEONLY = 0, 0
                local saved, err = settings.writeSettings(candidate)
                check(saved, err)
                local reloaded, readError = settings.getSettings()
                check(not readError, readError)
                check(reloaded.HOPPIEID == key and reloaded.HOPPIESIID == key)
                check(reloaded.AUTOFUNCTIONS == 0 and reloaded.VOICEADVICEONLY == 0)
                local restarted = loadIn(root .. "data/modules/Custom Module/settings.lua", env)
                check(not restarted.lastSaveError, restarted.lastSaveError)
                check(restarted.appSettings.HOPPIEID == key and restarted.appSettings.HOPPIESIID == key)
                local before = assert(io.open(path, "rb")); local original = before:read("*a"); before:close()
                candidate.HOPPIEID = string.rep("x", 257)
                check(not settings.writeSettings(candidate), "oversized credential was accepted")
                local after = assert(io.open(path, "rb")); local unchanged = after:read("*a"); after:close()
                check(original == unchanged and settings.appSettings.HOPPIEID == key)
            end
        end
    end
end)
for _, item in ipairs({ path, path .. ".tmp", path .. ".previous", temporary }) do os.remove(item) end
if not ok then error(failure, 0) end
print("probe_hoppie_sasl_roundtrip: PASS (native SASL info I/O, synthetic settings only; no provider traffic)")
return true
