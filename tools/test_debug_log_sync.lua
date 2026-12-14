-- Mocked regression suite; run only after separate test approval.
local file = assert(io.open("data/modules/Custom Module/yal.lua", "rb"))
local source = file:read("*a")
file:close()

local function block(firstMarker, lastMarker)
    local first = assert(source:find(firstMarker, 1, true))
    local last = assert(source:find(lastMarker, first + #firstMarker, true))
    return source:sub(first, last - 1)
end

local function fixture(auto, advice, xlua)
    local level, levelReads, propertyReads, writes, logs = 1, 0, 0, {}, {}
    local values = { yal_debug = 1, xlua_debug = 0, hoppie_debug = 1 }
    local P = {
        configvalues = { AUTOFUNCTIONS = auto, VOICEADVICEONLY = advice },
        debugLevelDataref = "yal_debug", xluaLoggingEnabled = xlua and "xlua_debug" or nil,
        hoppie = { debug_level = "hoppie_debug" }, lastPolledDebugLevel = level
    }
    P.refreshHoppieHelperStatus = function() end
    local env = {
        P = P, LOG_DEBUG = 3,
        settings = { newSettingsAvailable = false },
        sasl = {
            getLogLevel = function() levelReads = levelReads + 1; return level end,
            logDebug = function(text) logs[#logs + 1] = text end
        },
        isProperty = function(ref) return values[ref] ~= nil end,
        get = function(ref) propertyReads = propertyReads + 1; return assert(values[ref]) end,
        set = function(ref, value) writes[#writes + 1] = { ref, value }; values[ref] = value end
    }
    assert(load(block("function P.syncDebugLogLevel()", "\nfunction P.initDataref()"),
        "yal.lua:syncDebugLogLevel", "t", env))()
    -- Exercise the real unconditionally executed prefix without other flight work.
    assert(load(block("function P.do_yal()", "\n    if P.needstempinit then") .. "\nend",
        "yal.lua:do_yal prefix", "t", env))()
    local F = { P = P, values = values, writes = writes, logs = logs }
    function F.level(value) level = value end
    function F.reads() return levelReads, propertyReads end
    return F
end

for auto = 0, 1 do
    for advice = 0, 1 do
        for _, xlua in ipairs({ false, true }) do
            local F = fixture(auto, advice, xlua)
            local P = F.P
            F.level(3)
            P.do_yal()
            assert(F.values.yal_debug == 3 and F.values.hoppie_debug == 3)
            assert(F.values.xlua_debug == (xlua and 1 or 0))
            assert(#F.writes == (xlua and 3 or 2), "one write per changed target")

            local writes, logs = #F.writes, #F.logs
            local levelBefore, readsBefore = F.reads()
            for _ = 1, 100 do P.do_yal() end
            local levelAfter, readsAfter = F.reads()
            assert(levelAfter - levelBefore == 100, "one loglevel read per existing cycle")
            assert(readsAfter == readsBefore and #F.writes == writes and #F.logs == logs,
                "unchanged cycles perform no target reads, writes or logging")

            F.level(1)
            P.do_yal()
            assert(F.values.yal_debug == 1 and F.values.hoppie_debug == 1 and F.values.xlua_debug == 0)
            assert(#F.writes == 2 * writes)
        end
    end
end

do
    local F = fixture(0, 0, true)
    -- Targets already correct: observing a source-level change must not rewrite them.
    F.values.yal_debug, F.values.xlua_debug, F.values.hoppie_debug = 3, 1, 3
    F.level(3)
    F.P.do_yal()
    assert(#F.writes == 0 and F.P.lastPolledDebugLevel == 3)
    F.P.hoppie, F.P.xluaLoggingEnabled = nil, nil
    F.level(1)
    F.P.do_yal()
    assert(F.values.yal_debug == 1 and #F.writes == 1, "absent optional targets are safe")
end

local ongoing = block("function P.ongoingtasks()", "\nfunction P.commandtableloop()")
assert(not ongoing:find("P.lastPolledDebugLevel", 1, true), "no second mode-gated sync owner remains")
print("test_debug_log_sync: all checks passed")
