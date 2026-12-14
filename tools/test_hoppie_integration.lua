-- Offline tests of the production settings, UI, publication and speech paths.
package.path = "data/modules/Custom Module/?.lua;" .. package.path
sasl = { getOS = function() return "Linux" end, getProjectName = function() return "YAL" end,
    getXPlanePath = function() return "/fixture" end, getProjectPath = function() return "/fixture/YAL" end,
    gl = { loadFont = function() return 1 end } }
local def = require("definitions")
local function read(path)
    local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text
end
local source = read("data/modules/Custom Module/yal.lua")
local function block(first, last)
    local start = assert(source:find(first, 1, true))
    return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function install(name, env)
    local start = assert(source:find("function P." .. name .. "(", 1, true))
    local finish = assert(source:find("\nend", start, true))
    assert(load(source:sub(start, finish + 3), "yal.lua:" .. name, "t", env))()
end
local function copy(t)
    local result = {}; for k, v in pairs(t or {}) do result[k] = v end; return result
end
local function fixture(initial, faults)
    local F = { files = {}, refs = {}, logs = {}, writes = {}, draws = {}, now = 1, plugin = -1 }
    for key, value in pairs(faults or {}) do F[key] = value end
    local path = def.XPOUTPUTPATH .. "preferences" .. def.OSSEPARATOR .. "YAL.prf"
    F.path = path
    F.files[path] = initial and copy(initial)
    local env = setmetatable({ def = def, TYPE_INT = 1, TYPE_STRING = 32, NO_PLUGIN_ID = -1,
        LOG_DEBUG = 3, LOG_INFO = 1, MB_LEFT = 1, TEXT_ALIGN_LEFT = 0,
        SASL_KEY_RETURN = 13, SASL_KEY_ESCAPE = 27 }, { __index = _G })
    F.env = env
    env.os = { time = function() return F.now end,
        remove = function(p) F.files[p] = nil; return true end,
        rename = function(from, to)
            if not F.files[from] then return nil, "missing", 2 end
            if from == to then return true end
            if F.renameFail or (F.replaceFail and from == path .. ".tmp") then return nil, "failed", 13 end
            if F.windows and F.files[to] then return nil, "exists", 17 end
            F.files[to], F.files[from] = F.files[from], nil
            return true
        end }
    local function noop() end
    env.sasl = { getOS = function() return F.windows and "Windows" or "Linux" end,
        getLogLevel = function() return 1 end,
        logDebug = function(s) F.logs[#F.logs + 1] = s end,
        logWarning = function(s) F.logs[#F.logs + 1] = s end,
        readConfig = function(p)
            if F.readFail then error("fixture read failure") end
            if F.readNil then return nil end
            if F.verifyFail and p ~= path then return {} end
            local values = F.files[p] and copy(F.files[p])
            -- SASL info preferences may read the save-slot string as a number.
            if values and (values.SAVENUMBER == "1" or values.SAVENUMBER == "0") then
                values.SAVENUMBER = tonumber(values.SAVENUMBER)
            end
            return values
        end,
        writeConfig = function(p, _, values)
            if F.throwWrite then error("fixture write failure") end
            if F.writeFail then return false end
            F.files[p] = copy(values); return true
        end,
        findPluginBySignature = function(sig) assert(sig == "yal.hoppiehelper"); return F.plugin end,
        findDataRef = function(p, kind)
            F.probes = (F.probes or 0) + 1
            local ref = F.refs[p]; if ref and ref.kind == kind then return ref end
        end,
        getClipboardText = function() return F.clipboard end,
        gl = { loadFont = function() return 1 end, drawRectangle = noop, drawFrame = noop, drawLine = noop,
            drawTextI = function(_, x, y, text) F.draws[#F.draws + 1] = { x, y, text } end }
    }
    env.helpers = { forceCleanString = function(s) return (s:gsub("%z.*", "")) end,
        logInfoTS = function(s) F.logs[#F.logs + 1] = s end,
        logDebugTS = noop, isPrereleaseVersion = function() return false end,
        getLatchedZiboRelease = function() return "" end }
    env.createProperty = function(value) return { value = value } end
    env.get = function(ref) assert(type(ref) == "table"); return ref.value end
    env.set = function(ref, value)
        assert(type(ref) == "table"); ref.value = value
        F.writes[#F.writes + 1] = { ref.path, value }
        if F.observe then F.observe() end
    end
    env.isProperty = function(ref) return type(ref) == "table" and not ref.dead end
    env.globalProperty = function(p) return F.refs[p] end
    function F.ref(p, value, kind)
        local ref = { path = p, value = value, kind = kind or 32 }; F.refs[p] = ref
        if F.observe then F.observe() end
        return ref
    end
    env.createGlobalPropertys = function(p, value) return F.ref(p, value, 32) end
    env.createGlobalPropertyi = function(p, value) return F.ref(p, value, 1) end
    env.require = function(name)
        if name == "definitions" then return def end
        if name == "settings" then return env.settings end
        if name == "helpers" then return env.helpers end
        if name == "messages" then return { translation = {} } end
        error("unexpected require " .. name)
    end
    env.settings = assert(loadfile("data/modules/Custom Module/settings.lua", "t", env))()
    F.settings = env.settings
    local P = { configvalues = copy(F.settings.appSettings), commandtable = {} }
    env.P, env.yal, F.P = P, P, P
    for _, name in ipairs({ "HoppieHelperIsInstalled", "refreshHoppieHelperStatus", "publishHoppieConfiguration",
        "readconfig", "commandtableentry", "commandtableloop", "getSpeakStringPriority" }) do install(name, env) end
    P.ziboPortOwnsConfig = function() return true end
    P.initDevReloadControls = noop
    P.defaultSpeakStringKey = function(_, text) return "ordinary:" .. text end
    P.refreshConditionalSpeech = noop
    env.maybeRequestTrimAdvicePopupForSpeech = noop
    F.settings.onSaved = P.publishHoppieConfiguration
    local init = block("    local function ensureHoppieString(", "\n    if P.hoppie.debug_level then")
    function F.init() assert(load(init, "yal.lua:Hoppie init", "t", env))() end
    function F.status(version, active, configSource, state)
        F.plugin = 12
        F.ref("YAL/hoppie/helper_api_version", version, 1)
        F.ref("YAL/hoppie/active_network", active or "", 32)
        F.ref("YAL/hoppie/config_source", configSource or "YAL", 32)
        F.ref("YAL/hoppie/config_state", state or "WAIT_CONFIG", 32)
        F.now = F.now + 1; P.refreshHoppieHelperStatus()
    end
    function F.save(changes)
        local candidate = copy(F.settings.appSettings)
        for k, v in pairs(changes) do candidate[k] = v end
        return F.settings.writeSettings(candidate)
    end
    function F.setup()
        env.toboolean = function(v) return v == 1 or v == true end
        env.drawRectangle, env.drawFrame = noop, noop
        local M = assert(loadfile("data/modules/Custom Module/windows/setup.lua", "t", env))()
        return M.newComponent()
    end
    function F.hit(comp, key, value)
        for offset = 0, 60 do
            comp.scrollOffset = offset; comp:draw()
            for _, hit in ipairs(comp._layout.hits) do
                if hit.item.key == key and (not value or hit.value == value) then return hit end
            end
        end
        error("missing UI control " .. key)
    end
    return F
end

-- Migration/defaults and ordinary use do not require Helper or credentials.
do
    local F = fixture({ HOPPIEID = "old-hoppie" })
    assert(F.settings.appSettings.HOPPIENETWORK == "HOPPIE")
    assert(F.settings.appSettings.HOPPIEID == "old-hoppie")
    F.init(); assert(F.P.readconfig()); F.P.refreshHoppieHelperStatus()
    assert(not F.settings.hoppieHelperStatus.available)
    assert(F.P.hoppie.logon.value == "old-hoppie")
    assert(F.save({ AUTOFUNCTIONS = 0, VOICEADVICEONLY = 0 }))
    local empty = fixture(); empty.init(); assert(empty.P.readconfig())
    assert(empty.save({ HEADINGSYNCINTERVAL = 10 }))
    assert(empty.P.hoppie.config_seq.value > 0 and empty.P.hoppie.logon.value == "")
    for _, slot in ipairs({ "0", "1", "1-4" }) do
        assert(empty.save({ SAVENUMBER = slot }))
        assert(empty.P.readconfig() and empty.settings.appSettings.SAVENUMBER == slot)
    end
end

-- Registration is observable between calls, but never exposes an armed legacy SI key.
for _, retained in ipairs({ false, true }) do
    local F = fixture({ HOPPIENETWORK = "SAYINTENTIONS", HOPPIEID = "retained-key", HOPPIESIID = "si-key" })
    if retained then F.ref("YAL/hoppie/logon", "retained-key") end
    local observations = 0
    F.observe = function()
        observations = observations + 1
        local seq, logon = F.refs["YAL/hoppie/config_seq"], F.refs["YAL/hoppie/logon"]
        assert(seq, "sequence must exist before any Hoppie initialization publication")
        if seq.value > 0 then
            assert(logon.value == "" and F.refs["YAL/hoppie/network"].value == "SAYINTENTIONS")
            assert(F.refs["YAL/hoppie/si_logon"].value == "si-key")
        end
    end
    F.init(); assert(F.P.hoppie.config_seq.value == 0)
    assert(F.P.readconfig()); assert(observations > 8)
    assert(F.settings.appSettings.HOPPIEID == "retained-key")
    F.observe = nil
    F.status(1, "SAYINTENTIONS", "YAL", "READY")
    assert(F.save({ HOPPIENETWORK = "HOPPIE" }))
    assert(F.P.hoppie.logon.value == "retained-key")
    F.status(1, "SAYINTENTIONS", "YAL", "RESTART_REQUIRED")
    assert(F.save({ HOPPIEID = "new-key" }))
    assert(F.P.hoppie.logon.value == "new-key", "restart cannot delay desired publication")
    local ok, warning = F.save({ HOPPIEID = "" })
    assert(ok and warning and F.P.hoppie.logon.value == "")
    assert(F.P.hoppie.config_seq.value > 0)
    F.P.hoppie.config_seq.value = 2147483647
    assert(F.save({ HOPPIEID = "wrap" })); assert(F.P.hoppie.config_seq.value == 1)
    F.init(); assert(F.P.hoppie.config_seq.value == 0)
    assert(F.P.readconfig() and F.P.hoppie.config_seq.value == 1)
    local writes = #F.writes; assert(F.P.readconfig()); assert(#F.writes == writes)
end

-- Persistence/adoption boundaries include repair, readback and Windows replacement.
for _, fault in ipairs({ "writeFail", "throwWrite", "verifyFail", "renameFail", "readFail", "readNil" }) do
    local F = fixture({ HOPPIEID = "original" }); F.init(); assert(F.P.readconfig())
    F.settings.newSettingsAvailable = false
    local seq = F.P.hoppie.config_seq.value
    F[fault] = true
    local ok
    if fault == "readFail" or fault == "readNil" then
        ok = F.P.readconfig()
    else
        -- Also exercise the existing in-place edit API; failure restores accepted memory.
        F.settings.appSettings.HOPPIEID = "rejected"
        ok = F.settings.writeSettings(F.settings.appSettings)
    end
    assert(not ok and not F.settings.newSettingsAvailable, fault)
    assert(F.settings.appSettings.HOPPIEID == "original" and F.P.configvalues.HOPPIEID == "original", fault)
    assert(F.files[F.path].HOPPIEID == "original" and F.P.hoppie.config_seq.value == seq, fault)
end
do
    local F = fixture({ HOPPIEID = "original" })
    F.files[F.path].HOPPIENETWORK = nil -- Force a repair of externally modified settings.
    F.writeFail = true; local _, err = F.settings.getSettings()
    assert(err and F.settings.appSettings.HOPPIENETWORK == "HOPPIE")
    assert(F.files[F.path].HOPPIENETWORK == nil and not F.settings.newSettingsAvailable)
    F.writeFail, F.windows = nil, true
    assert(F.save({ HOPPIEID = "windows-key" }))
    F.replaceFail = true
    assert(not F.save({ HOPPIEID = "lost" }))
    assert(F.files[F.path].HOPPIEID == "windows-key" and F.settings.appSettings.HOPPIEID == "windows-key")
end
do
    local F = fixture({ HOPPIEID = "initial-key", AUTOFUNCTIONS = 0, HEADINGSYNCINTERVAL = 77 }, { writeFail = true })
    assert(F.settings.lastSaveError and not F.settings.newSettingsAvailable)
    assert(F.settings.appSettings.HOPPIEID == "initial-key" and F.settings.appSettings.AUTOFUNCTIONS == 0)
    assert(F.settings.appSettings.HEADINGSYNCINTERVAL == 77, "initial repair failure must preserve existing preferences")
    F.init(); assert(not F.P.readconfig() and F.P.hoppie.config_seq.value == 0)
end

-- Invalid explicit provider/key fails closed; empty active keys are allowed as blocked commits.
do
    local F = fixture({ HOPPIENETWORK = "INVALID", HOPPIEID = "must-not-arm" })
    F.init(); assert(not F.P.readconfig()); assert(F.P.hoppie.config_seq.value == 0)
    assert(F.settings.hoppieConfigError and F.files[F.path].HOPPIENETWORK == "INVALID")
    assert(F.settings.appSettings.HOPPIEID == "must-not-arm", "invalid provider must not lose stored Hoppie key")
    assert(not F.save({ HEADINGSYNCINTERVAL = 30 }), "invalid explicit provider must not be silently saved as Hoppie")
    assert(F.save({ HOPPIENETWORK = "HOPPIE" }))
    assert(F.P.hoppie.logon.value == "must-not-arm")
end
do
    local F = fixture(); F.init(); assert(F.P.readconfig())
    for _, key in ipairs({ "a b", "a\\b", "a'b", 'a"b', "a\0b", "a\nb", "a" .. string.char(200), string.rep("a", 257) }) do
        assert(not F.save({ HOPPIESIID = key }))
        assert(F.settings.appSettings.HOPPIESIID == "")
    end
    assert(not F.save({ HOPPIENETWORK = "sayintentions" }))
    local maximum = string.rep("A", 250) .. "!@#$%&"
    assert(#maximum == 256 and F.save({ HOPPIESIID = maximum, HOPPIENETWORK = "SAYINTENTIONS" }))
    assert(F.P.hoppie.si_logon.value == maximum and F.P.hoppie.logon.value == "")
    local ok, warning = F.save({ HOPPIESIID = "" })
    assert(ok and warning and F.P.hoppie.si_logon.value == "" and F.P.hoppie.config_seq.value > 0)
end

-- Capability is optional, type-checked and rediscovered, not a communication-ready flag.
do
    local F = fixture(); F.init(); F.P.refreshHoppieHelperStatus()
    assert(not F.settings.hoppieHelperStatus.available)
    for _, version in ipairs({ 0, 2, 1 }) do
        F.status(version, "HOPPIE", "PREFS", "DISABLED")
        assert(F.settings.hoppieHelperStatus.available == (version == 1))
    end
    assert(F.settings.hoppieHelperStatus.state == "DISABLED")
    F.refs["YAL/hoppie/config_state"].kind = 1
    F.now = F.now + 1; F.P.refreshHoppieHelperStatus()
    assert(not F.settings.hoppieHelperStatus.available)
    F.plugin = -1; F.now = F.now + 1; F.P.refreshHoppieHelperStatus()
    assert(not F.settings.hoppieHelperStatus.available)
    F.status(1, "HOPPIE", "YAL", "READY")
    assert(F.settings.hoppieHelperStatus.available)
    local probes, writes = F.probes, #F.writes
    for _ = 1, 100 do F.P.refreshHoppieHelperStatus() end
    assert(F.probes == probes and #F.writes == writes, "no repeated SDK probing/writing within one second")
    for _, name in ipairs({ "helper_api_version", "active_network", "config_source", "config_state" }) do
        for _, write in ipairs(F.writes) do assert(write[1] ~= "YAL/hoppie/" .. name) end
    end
end

-- Real UI events, including pasted keys; every secret render remains masked.
do
    local F = fixture({ HOPPIEID = "hoppie-secret", HOPPIESIID = "si-secret" })
    F.init(); assert(F.P.readconfig())
    local comp = F.setup()
    local hit = F.hit(comp, "HOPPIENETWORK", "SAYINTENTIONS")
    assert(not hit.enabled); comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
    assert(F.settings.appSettings.HOPPIENETWORK == "HOPPIE")
    F.status(1, "HOPPIE", "PREFS", "READY")
    hit = F.hit(comp, "HOPPIENETWORK", "SAYINTENTIONS")
    assert(hit.enabled and hit.x + hit.w < 750)
    comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
    assert(F.settings.appSettings.HOPPIENETWORK == "SAYINTENTIONS")
    for _, key in ipairs({ "HOPPIEID", "HOPPIESIID" }) do
        hit = F.hit(comp, key); comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
        assert(comp._focus.secret); comp:draw(); comp:onKeyDown(27)
    end
    hit = F.hit(comp, "HOPPIESIID"); comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
    F.clipboard = " pasted invalid key "
    comp:onKeyDown(22, 86, false, true); assert(comp._editText == F.clipboard)
    comp:onKeyDown(13); assert(comp._saveMessage:find("Not applied", 1, true))
    assert(F.settings.appSettings.HOPPIESIID == "si-secret")
    hit = F.hit(comp, "HOPPIESIID"); comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
    F.clipboard = string.rep("Z", 256); comp:onKeyDown(22, 86, false, true)
    comp:draw(); comp:onKeyDown(13)
    assert(F.settings.appSettings.HOPPIESIID == F.clipboard)
    hit = F.hit(comp, "HOPPIESIID"); comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
    comp._editText = ""; comp:onKeyDown(13)
    assert(comp._saveMessage:find("Saved.", 1, true) and comp._saveMessage:find("blocked", 1, true))
    for _, draw in ipairs(F.draws) do
        assert(not draw[3]:find("hoppie-secret", 1, true) and not draw[3]:find("si-secret", 1, true))
    end
    for _, line in ipairs(F.logs) do
        assert(not line:find("hoppie-secret", 1, true) and not line:find("si-secret", 1, true)
            and not line:find("ZZZZZZ", 1, true))
    end
end

-- Real voice and queue functions: only typed sequence events bypass the three old guards.
for _, advice in ipairs({ false, true }) do
    local F = fixture(); local P, env = F.P, F.env
    F.ref("YAL/hoppie/voice_seq", 42, 1)
    F.ref("YAL/hoppie/voice_text", "old text\0", 32)
    F.init(); P.configvalues.VOICEREADBACK = advice and 0 or 1
    P.configvalues.VOICEADVICEONLY = advice and 1 or 0
    env.hoppieVoiceEnabled = function() return true end
    env.tryDecodeHoppieMetar = function() return nil end
    env.buildHoppieVoiceMessage = function(_, _, packet) return packet end
    local check = assert(load(block("local function checkHoppieVoiceMessages()", "\nlocal function signalReloadDataref(")
        .. "\nreturn checkHoppieVoiceMessages", "yal.lua:Hoppie voice", "t", env))()
    P.hoppie.voice_seq.value, P.hoppie.voice_text.value = 42, "old text\0"
    check(); assert(#P.commandtable == 0, "baseline, not replay")
    P.hoppie.voice_text.value = "same weather\0"
    P.hoppie.voice_seq.value = 43; check(); check()
    P.hoppie.voice_seq.value = 44; check()
    assert(#P.commandtable == 2 and P.commandtable[1][3] ~= P.commandtable[2][3])
    P.commandtableentry(def.TEXT, "same weather", P.commandtable[1][3], nil, nil, nil, P.commandtable[1].speechEvent)
    assert(#P.commandtable == 2, "same event still merges")
    P.procedureSpeechContext = {}; P.queueProcedureContent = function() error("Hoppie is not procedure-owned") end
    P.hoppie.voice_seq.value = 45; check(); assert(#P.commandtable == 3)
    P.procedureSpeechContext = nil
    local spoken = {}
    env.helpers.speak = function(text, _, key) spoken[#spoken + 1] = { text, key } end
    env.helpers.isSpeakStringSinkActive = function() return false end
    while #P.commandtable > 0 do P.commandtableloop() end
    assert(#spoken == 3 and spoken[1][2] ~= spoken[2][2])
    -- Helper already suppresses the direct response's poll echo: no new seq, no replay.
    P.hoppie.poll_count.value = 9; check(); assert(#P.commandtable == 0)
    P.hoppie.voice_seq = F.ref("YAL/hoppie/voice_seq", 1, 1)
    check(); assert(#P.commandtable == 0, "rebind baseline")
    P.hoppie.voice_seq.value = 2; check(); assert(#P.commandtable == 1)
    P.commandtable = {}; P.hoppie.voice_seq.value = 2147483647; check()
    P.hoppie.voice_seq.value = 1; check(); assert(#P.commandtable == 2, "wrap is a distinct event")
    P.commandtable = {}; P.hoppie.voice_seq = nil
    P.hoppie.poll_message_packet.value = "legacy"; check()
    P.hoppie.poll_count.value = 10; check()
    P.hoppie.poll_count.value = 11; check(); assert(#P.commandtable == 1, "legacy 30s dedupe retained")
    P.commandtable = {}
    P.commandtableentry(def.TEXT, "ordinary", "a")
    P.commandtableentry(def.TEXT, "ordinary", "b")
    assert(#P.commandtable == 1, "ordinary same-text dedupe unchanged")
    P.commandtableentry(def.TEXT, "new", "b")
    assert(#P.commandtable == 1 and P.commandtable[1][2] == "new")
    P.commandtable = {}; P.hoppie.voice_seq = F.ref("YAL/hoppie/voice_seq", 10, 1)
    check()
    P.hoppie.voice_text.value = "ATIS EGPE TWR NOT AVAILABLE\0"
    P.hoppie.voice_seq.value = 11; check(); P.hoppie.voice_seq.value = 12; check()
    assert(#P.commandtable == 2, "sequence-backed ATIS events must not use legacy ATIS text suppression")
    P.commandtable = {}; F.init()
    -- A new event between binding and the first processing tick must not be baselined away.
    P.hoppie.voice_text.value = "after bind\0"; P.hoppie.voice_seq.value = 2
    check(); assert(#P.commandtable == 1 and P.commandtable[1][2] == "after bind")
end
print("test_hoppie_integration: settings/publication/UI/voice checks PASS (offline, no provider traffic)")
