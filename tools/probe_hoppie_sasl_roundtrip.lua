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
