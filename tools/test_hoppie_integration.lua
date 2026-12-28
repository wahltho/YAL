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
            if F.saslEmptyTables and values then
                local metadata = {}
                for key, value in pairs(values) do
                    metadata[key .. "__type__"] = type(value)
                    if value == "" then values[key] = {} end
                end
                for key, value in pairs(metadata) do values[key] = value end
            end
            if F.readback and p ~= path then return F.readback(values) end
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
        "readconfig", "toggleadviceonly", "commandtableentry", "commandtableloop", "getSpeakStringPriority" }) do install(name, env) end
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
    function F.edit(comp, key, value, method)
        local hit = F.hit(comp, key)
        comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
        if method == "paste" then
            F.clipboard = value
            assert(comp:onKeyDown(22, 86, false, true))
        else
            for _ = 1, #comp._editText do assert(comp:onKeyDown(8)) end
            for i = 1, #value do assert(comp:onKeyDown(value:byte(i))) end
        end
        assert(comp._editText == value, "input must not be truncated or sanitized")
        comp:draw()
        comp:onKeyDown(13)
    end
    function F.private(...)
        for _, secret in ipairs({ ... }) do
            for _, line in ipairs(F.logs) do assert(not line:find(secret, 1, true), "credential logged") end
            for _, draw in ipairs(F.draws) do assert(not draw[3]:find(secret, 1, true), "credential rendered") end
        end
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

-- SASL info returns an empty table for an empty string, even with __type__ string.
for _, initial in ipairs({ {}, { HOPPIEID = "", HOPPIESIID = "", VOICEADVICEONLY = 0 },
    { HOPPIEID = "synthetic-key", HOPPIESIID = "", VOICEADVICEONLY = 0 } }) do
    local F = fixture(initial, { saslEmptyTables = true, windows = true })
    F.init()
    assert(F.P.readconfig() and not F.settings.hoppieConfigError)
    assert(F.settings.appSettings.HOPPIEID__type__ == nil)
    assert(F.settings.appSettings.HOPPIEID == (initial.HOPPIEID or ""))
    assert(F.settings.appSettings.HOPPIESIID == "")
    assert(F.save({ VOICEADVICEONLY = 0 }))
    assert(F.P.readconfig())
    assert(F.P.toggleadviceonly() and F.files[F.path].VOICEADVICEONLY == 1)
    local comp = F.setup()
    assert(comp:saveValue("HEADINGSYNCINTERVAL", 30))
    local restarted = fixture(F.files[F.path], { saslEmptyTables = true })
    assert(restarted.settings.appSettings.VOICEADVICEONLY == 1)
    assert(restarted.settings.appSettings.HEADINGSYNCINTERVAL == 30)
    assert(restarted.settings.appSettings.HOPPIEID == (initial.HOPPIEID or ""))
    assert(not F.save({ HOPPIEID = {} }), "new tables are not valid credentials")
    assert(not F.save({ HOPPIEID = { value = "synthetic-key" } }))
end

-- An invalid value already on disk must not block unrelated preferences.
do
    local F = fixture({ HOPPIEID = { item = "synthetic", item__type__ = "string" },
        HOPPIESIID = "", HOPPIESIID__type__ = "nil", VOICEADVICEONLY = 0 })
    F.init()
    assert(F.settings.hoppieConfigError and F.P.hoppie.config_seq.value == 0)
    assert(F.P.toggleadviceonly() and F.files[F.path].VOICEADVICEONLY == 1)
    assert(F.files[F.path].HOPPIEID.item == "synthetic" and F.files[F.path].HOPPIESIID__type__ == nil)
    F.settings.appSettings.HOPPIEID.item = "changed"
    assert(not F.settings.writeSettings(F.settings.appSettings))
    assert(F.settings.appSettings.HOPPIEID.item == "synthetic" and F.P.hoppie.config_seq.value == 0)
    assert(F.save({ HOPPIEID = "corrected-key" }) and not F.settings.hoppieConfigError)
end

for _, bad in ipairs({ 123456789, false, "bad key", string.rep("x", 257) }) do
    for _, field in ipairs({ "HOPPIEID", "HOPPIESIID" }) do
        local other = field == "HOPPIEID" and "HOPPIESIID" or "HOPPIEID"
        local F = fixture({ [field] = bad, [other] = "retained-key", VOICEADVICEONLY = 0,
            HOPPIENETWORK = "SAYINTENTIONS", AUTOFUNCTIONS = 0 }, { windows = true })
        F.init()
        assert(F.settings.hoppieConfigError and F.P.hoppie.config_seq.value == 0)
        assert(F.P.toggleadviceonly())
        assert(F.files[F.path].VOICEADVICEONLY == 1, "invalid saved key blocked Voice Advice")
        assert(F.files[F.path][field] == bad and F.files[F.path][other] == "retained-key")
        assert(F.P.readconfig() and F.P.configvalues.VOICEADVICEONLY == 1)
        assert(F.settings.hoppieConfigError and F.P.hoppie.config_seq.value == 0)
        local comp = F.setup()
        local hit = F.hit(comp, field)
        comp:onMouseDown(hit.x + 1, hit.y + 1, 1)
        comp:onKeyDown(13)
        assert(F.files[F.path][field] == bad and F.P.hoppie.config_seq.value == 0)
        assert(not F.save({ [field] = "new invalid key" }))
        assert(not F.save({ [other] = string.rep("z", 257) }))
        assert(F.files[F.path][field] == bad and F.files[F.path][other] == "retained-key")
        local restart = fixture(F.files[F.path])
        restart.init()
        assert(restart.settings.appSettings.VOICEADVICEONLY == 1 and restart.settings.appSettings.AUTOFUNCTIONS == 0)
        assert(restart.settings.appSettings.HOPPIENETWORK == "SAYINTENTIONS")
        assert(restart.save({ [field] = "corrected-key" }))
        assert(not restart.settings.hoppieConfigError and restart.P.hoppie.config_seq.value == 1)
        assert(restart.P.hoppie.si_logon.value == restart.files[restart.path].HOPPIESIID)
        assert(not restart.save({ [field] = bad }))
    end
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

-- Both credential fields use the production typing/paste, persistence and publication paths.
for _, network in ipairs({ "HOPPIE", "SAYINTENTIONS" }) do
    local field = network == "HOPPIE" and "HOPPIEID" or "HOPPIESIID"
    local other = network == "HOPPIE" and "HOPPIESIID" or "HOPPIEID"
    local ref = network == "HOPPIE" and "logon" or "si_logon"
    for _, length in ipairs({ 16, 17, 32, 256 }) do
        for _, method in ipairs({ "type", "paste" }) do
            local key = "Code_-" .. string.rep("7a", math.ceil((length - 6) / 2))
            key = key:sub(1, length)
            local F = fixture({ HOPPIENETWORK = network, [field] = "previous-key", [other] = "retained-key",
                AUTOFUNCTIONS = 0, VOICEADVICEONLY = 0 })
            F.init(); assert(F.P.readconfig())
            if method == "paste" then F.status(1, network, "YAL", "READY") end
            local comp = F.setup()
            F.edit(comp, field, key, method)
            assert(comp._saveMessage == "Settings saved" or comp._saveMessage:find("Saved.", 1, true))
            assert(F.settings.appSettings[field] == key and F.files[F.path][field] == key)
            assert(F.P.hoppie[ref].value == key and F.settings.appSettings[other] == "retained-key")
            assert(F.settings.appSettings.AUTOFUNCTIONS == 0 and F.settings.appSettings.VOICEADVICEONLY == 0)
            assert(F.P.readconfig() and F.settings.appSettings[field] == key)
            F.init(); assert(F.P.readconfig() and F.P.hoppie[ref].value == key)
            local migrated = fixture({ HOPPIENETWORK = network, [field] = key, [other] = "retained-key",
                AUTOFUNCTIONS = 0 })
            assert(not migrated.settings.lastSaveError and migrated.files[migrated.path][field] == key)
            migrated.init(); assert(migrated.P.readconfig() and migrated.P.hoppie[ref].value == key)
            assert(migrated.settings.appSettings[other] == "retained-key" and migrated.settings.appSettings.AUTOFUNCTIONS == 0)
            F.private(key, "previous-key", "retained-key")
            migrated.private(key, "retained-key")
        end
    end
    -- Overflow and invalid input never damage the last accepted snapshot or mailbox.
    for _, method in ipairs({ "type", "paste", "save" }) do
        local F = fixture({ HOPPIENETWORK = network, [field] = "original-key", [other] = "inactive-key" })
        F.init(); assert(F.P.readconfig())
        F.settings.newSettingsAvailable = false
        local writes, seq = #F.writes, F.P.hoppie.config_seq.value
        local oversized = string.rep("x", 257)
        if method == "save" then
            local ok, err = F.save({ [field] = oversized })
            assert(not ok and err:find("256", 1, true))
        else
            local comp = F.setup()
            F.edit(comp, field, oversized, method)
            assert(comp._saveMessage:find("Not applied", 1, true) and comp._saveMessage:find("256", 1, true))
        end
        assert(F.settings.appSettings[field] == "original-key" and F.files[F.path][field] == "original-key")
        assert(F.settings.appSettings[other] == "inactive-key" and not F.settings.newSettingsAvailable)
        assert(#F.writes == writes and F.P.hoppie.config_seq.value == seq and not F.files[F.path .. ".tmp"])
        F.private(oversized, "original-key", "inactive-key")
    end
    local F = fixture({ HOPPIENETWORK = network, [field] = string.rep("y", 257), AUTOFUNCTIONS = 0 })
    assert(F.settings.hoppieConfigError and #F.settings.appSettings[field] == 257 and #F.files[F.path][field] == 257)
    F.init(); assert(F.P.readconfig() and F.P.hoppie.config_seq.value == 0)
    assert(F.save({ [field] = "corrected-key" }))
    assert(F.P.hoppie[ref].value == "corrected-key" and F.settings.appSettings.AUTOFUNCTIONS == 0)
    F.files[F.path][field] = string.rep("z", 257)
    local _, err = F.settings.getSettings()
    assert(err and F.settings.appSettings[field] == "corrected-key" and #F.files[F.path][field] == 257)
    for _, invalid in ipairs({ " leading", "a b", "a\\b", "a'b", 'a"b', "a\0b", "a\nb", "a" .. string.char(200) }) do
        assert(not F.save({ [field] = invalid }))
        assert(F.settings.appSettings[field] == "corrected-key")
    end
    assert(F.save({ [field] = "Opaque_-!@#$%&123" }))
    assert(F.P.hoppie[ref].value == "Opaque_-!@#$%&123", "publication preserves the full accepted credential")
    local comp = F.setup()
    for _, invalid in ipairs({ " pasted key ", "pasted\0key", "pasted\nkey", "pasted\\key" }) do
        F.edit(comp, field, invalid, "paste")
        assert(comp._saveMessage:find("Not applied", 1, true))
        assert(F.settings.appSettings[field] == "Opaque_-!@#$%&123" and F.P.hoppie[ref].value == "Opaque_-!@#$%&123")
    end
    F.edit(comp, field, "", "type")
    assert(F.settings.appSettings[field] == "" and F.files[F.path][field] == "" and F.P.hoppie[ref].value == "")
    assert(comp._saveMessage:find("blocked", 1, true))
end

-- Strict save verification diagnoses field/type/length, never secret values or raw exceptions.
for _, case in ipairs({
    { detail = "HOPPIEID expected string(17 bytes), read string(16 bytes)", mutate = function(t) t.HOPPIEID = t.HOPPIEID:sub(1, 16); return t end },
    { detail = "HOPPIEID expected string(17 bytes), read string(17 bytes)", mutate = function(t) t.HOPPIEID = string.rep("X", 17); return t end },
    { detail = "HOPPIEID expected string(17 bytes), read number", mutate = function(t) t.HOPPIEID = 123456789; return t end },
    { detail = "HOPPIESIID expected string(18 bytes), read nil", mutate = function(t) t.HOPPIESIID = nil; return t end },
    { detail = "AUTOFUNCTIONS expected number, read string(1 bytes)", mutate = function(t) t.AUTOFUNCTIONS = tostring(t.AUTOFUNCTIONS); return t end },
    { detail = "unrecognized setting differs", mutate = function(t) t["SECRET-UNKNOWN-KEY"] = "secret-value"; return t end },
    { detail = "expected table, read string(12 bytes)", mutate = function() return "secret-value" end },
    { detail = "read failed", mutate = function() error("SECRET-EXCEPTION-CONTENT") end },
}) do
    local F = fixture({ HOPPIEID = "original-key", HOPPIESIID = "retained-key" })
    F.init(); assert(F.P.readconfig())
    F.settings.newSettingsAvailable = false
    local writes = #F.writes
    F.readback = case.mutate
    local ok, err = F.save({ HOPPIEID = "synthetic-key-123", HOPPIESIID = "synthetic-si-12345" })
    assert(not ok and err:find("unable to verify saved settings", 1, true) and err:find(case.detail, 1, true), case.detail)
    assert(F.settings.appSettings.HOPPIEID == "original-key" and F.files[F.path].HOPPIEID == "original-key")
    assert(F.settings.appSettings.HOPPIESIID == "retained-key" and not F.settings.newSettingsAvailable)
    assert(#F.writes == writes and not F.files[F.path .. ".tmp"])
    F.private("original-key", "retained-key", "synthetic-key-123", "synthetic-si-12345", "secret-value",
        "SECRET-UNKNOWN-KEY", "SECRET-EXCEPTION-CONTENT", "123456789")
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
