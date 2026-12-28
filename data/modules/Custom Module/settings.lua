local P = {}
settings = P -- package name
P.HOPPIE_CREDENTIAL_MAX_LENGTH = 256

local def = require("definitions")

local settingPath = def.XPOUTPUTPATH .. "preferences" .. def.OSSEPARATOR .. def.APPNAMEPREFIX .. ".prf"
local settingFormat = 'info'


local settingsDefinition = {
    [def.CONFIGVOICEREADBACK] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOFUNCTIONS] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGFMCAUTOMATION] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGDEPARTURENAVSETUP] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGHEADINGSYNCINTERVAL] = { dvalue = 0 , type = "number", min = 0, max = 9999 },
    [def.CONFIGVOICEADVICEONLY] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGVOICEADVICEREPEATSKIP] = { dvalue = 1 , type = "number", min = 0, max = 10 },
    [def.CONFIGVOICEADVICEMAXREPEATS] = { dvalue = 0 , type = "number", min = 0, max = 99 },
    [def.CONFIGTRIMADVICEPOPUP] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOFUELING] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGHOPPIEID] = { dvalue = "" , type = "string", minLen = 0, maxLen = P.HOPPIE_CREDENTIAL_MAX_LENGTH },
    [def.CONFIGHOPPIENETWORK] = { dvalue = "HOPPIE", type = "string" },
    [def.CONFIGHOPPIESIID] = { dvalue = "", type = "string", minLen = 0, maxLen = P.HOPPIE_CREDENTIAL_MAX_LENGTH },
    [def.CONFIGBPBINTEGRATION] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGYANSHINTEGRATION] = { dvalue = 0 , type = "number", min = 0, max = 1 },

    [def.CONFIGAUTOANTIICE] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOWIPER] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOBARO] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOCENTERTANKHANDLING] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOFLAPS] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOCHOCKSPB] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGUSEGROUNDPOWER] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGUSEEXTERNALAIR] = { dvalue = 0 , type = "number", min = 0, max = 1 },

    [def.CONFIGSPDRESTR250] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGVREF30SET] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGLOWEAIRSPACEALT] = { dvalue = 10000 , type = "number", min = 1000, max = 20000 },
    [def.CONFIGBANKANGLEMAX] = { dvalue = 4 , type = "number", min = 1, max = 4 },
    [def.CONFIGPACKSRESTOREALT] = { dvalue = 3000 , type = "number", min = 0, max = 20000 },
    [def.CONFIGLOWERDU] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGTRANSPONDER] = { dvalue = 2000 , type = "number", min = 0, max = 7777 },
    [def.CONFIGGEARDOWNFLAPS] = { dvalue = 5 , type = "number", min = 5, max = 15 },
    
    [def.CONFIGVIEWCHANGES] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGVIEWMAINPANEL] = { dvalue = 1 , type = "number", min = 0, max = 20 },
    [def.CONFIGVIEWPEDESTAL] = { dvalue = 3 , type = "number", min = 0, max = 20 },
    [def.CONFIGVIEWOVERHEADPANEL] = { dvalue = 4 , type = "number", min = 0, max = 20 },
    [def.CONFIGVIEWFMS] = { dvalue = 5 , type = "number", min = 0, max = 20 },
    [def.CONFIGVIEWTHROTTLE] = { dvalue = 7 , type = "number", min = 0, max = 20 },
    [def.CONFIGVIEWUPPEROVERHEADPANEL] = { dvalue = 10 , type = "number", min = 0, max = 20 },

    [def.CONFIGBRIGHTMAINPANEL] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGBRIGHTOVERHEAD] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGBRIGHTPEDESTRAL] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGGENBRIGHTBACKGROUND] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGGENBRIGHTAFDSFLOOD] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGGENBRIGHTPEDESTRALFLOOD] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTOUTBDDU] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTINBDDU] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTUPPERDU] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTLOWDU] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTINBDDUS] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },
    [def.CONFIGINSTRBRIGHTLOWDUS] = { dvalue = 0.5 , type = "number", min = 0, max = 1 },

    [def.CONFIGWAKEOVERRIDE] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGRUNWAYFRICTIONCLAMP] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGTODPAUSEQUITTIME] = { dvalue = 1800 , type = "number", min = 0, max = 9999 },
    [def.CONFIGSAVETIME] = { dvalue = 300 , type = "number", min = 0, max = 9999 },
    [def.CONFIGSAVENUMBER] = { dvalue = "1" , type = "string", minLen = 1, maxLen = 5 },
    [def.CONFIGSAVELAST] = { dvalue = 1 , type = "number", min = 1, max = 8 },
    [def.CONFIGIGNOREALLBRIGHTHNESSSETTINGS] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGHIDEEFBS] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGSHOWBETAUPDATES] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOUPDATECHECK] = { dvalue = 1 , type = "number", min = 0, max = 1 },
    [def.CONFIGIGNOREDYALUPDATEVERSION] = { dvalue = "" , type = "string", minLen = 0, maxLen = 32 },
    [def.CONFIGIGNOREDZIBOUPDATEVERSION] = { dvalue = "" , type = "string", minLen = 0, maxLen = 32 },
    [def.CONFIGIGNOREDVNAVTABLEPACKAGE] = { dvalue = "" , type = "string", minLen = 0, maxLen = 160 },
    [def.CONFIGJITLUAON] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGZIBOISMODDED] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGDEBUGOVERLAY] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGTAXIMAPORIENT] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGTAXIMAPFONTSIZE] = { dvalue = 12 , type = "number", min = 8, max = 24 },
    [def.CONFIGTAXIMAPZOOM] = { dvalue = 1.0 , type = "number", min = 0.2, max = 5 },
    [def.CONFIGAUTOTAXIGUIDANCE] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGVISUALTAXIGUIDANCE] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTOTAXIING] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGHOPPIEVOICE] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGAUTORESTARTDEV] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGGEARPROTECTION] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGIVAOAUTOUNICOM] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGTODPAUSEGUARD] = { dvalue = 0 , type = "number", min = 0, max = 1 },
    [def.CONFIGTRIMADVICEPOPUPX] = { dvalue = -1 , type = "number", min = -10000, max = 20000 },
    [def.CONFIGTRIMADVICEPOPUPY] = { dvalue = -1 , type = "number", min = -10000, max = 20000 },

}   

local defaultSettings = {}
for k, v in pairs(settingsDefinition) do
    defaultSettings[k] = settingsDefinition[k].dvalue
end

local function normalizeSaveNumber(val)
    if val == nil then
        return nil
    end
    if type(val) == "number" then
        local num = math.floor(val)
        if num == 0 then
            return "0"
        end
        if num < 1 or num > 8 then
            return nil
        end
        return tostring(num)
    end
    if type(val) ~= "string" then
        return nil
    end
    local s = val:gsub("%s+", "")
    if s == "" then
        return nil
    end
    if s == "0" then
        return "0"
    end
    local a, b = s:match("^(%d+)%-(%d+)$")
    if a and b then
        local n1 = tonumber(a)
        local n2 = tonumber(b)
        if not n1 or not n2 then
            return nil
        end
        if n1 < 1 or n1 > 8 or n2 < 1 or n2 > 8 then
            return nil
        end
        if n1 > n2 then
            n1, n2 = n2, n1
        end
        return tostring(n1) .. "-" .. tostring(n2)
    end
    local n = tonumber(s)
    if n and n >= 1 and n <= 8 then
        return tostring(math.floor(n))
    end
    return nil
end

local function normalizeNumericValue(defn, val)
    local num = val
    if type(num) == "string" then
        num = num:gsub("^%s+", ""):gsub("%s+$", "")
        if num == "" then
            return nil
        end
        num = tonumber(num)
    end
    if type(num) ~= "number" then
        return nil
    end
    if defn.min ~= nil and num < defn.min then
        num = defn.min
    end
    if defn.max ~= nil and num > defn.max then
        num = defn.max
    end
    return num
end

function P.normalizeNumberSettingValue(key, value)
    local defn = settingsDefinition[key]
    if not defn or defn.type ~= "number" then
        return value
    end
    local normalized = normalizeNumericValue(defn, value)
    if normalized == nil then
        return defn.dvalue
    end
    return normalized
end

 

local function settingsForDisk(candidate)
    local disk = {}
    for key, value in pairs(candidate) do
        local defn = settingsDefinition[key]
        -- SASL infers numbers even for Lua strings. Keep the original spelling
        -- (including leading zeros) and mark only values we actually encoded.
        if defn and defn.type == "string" and key ~= def.CONFIGSAVENUMBER
            and type(value) == "string" and tonumber(value) ~= nil then
            disk[key] = ":" .. value
            disk[key .. "__yal_text"] = 1
        else
            disk[key] = value
        end
    end
    return disk
end

local function stripTypeAnnotations(values)
    -- SASL info writes metadata alongside values, including in nested blocks.
    local remove = {}
    for key, value in pairs(values) do
        if type(key) == "string" and key:sub(-8) == "__type__" and values[key:sub(1, -9)] ~= nil
            and (value == "string" or value == "number" or value == "boolean" or value == "table" or value == "nil") then
            remove[#remove + 1] = key
        elseif type(value) == "table" then
            stripTypeAnnotations(value)
        end
    end
    for _, key in ipairs(remove) do values[key] = nil end
end

local function readSettingsFile(path)
    local values = sasl.readConfig(path, settingFormat)
    if type(values) == "table" then
        stripTypeAnnotations(values)
        -- SASL info reads "" as an empty table even with a string type marker.
        -- Decode only optional text fields, never new input or nonempty tables.
        for key, defn in pairs(settingsDefinition) do
            local value = values[key]
            if defn.type == "string" and values[key .. "__yal_text"] == 1
                and type(value) == "string" and value:sub(1, 1) == ":" and tonumber(value:sub(2)) ~= nil then
                values[key] = value:sub(2)
                values[key .. "__yal_text"] = nil
            elseif defn.type == "string" and defn.dvalue == "" and type(value) == "table" and next(value) == nil then
                values[key] = ""
            end
        end
    end
    return values
end

local function copySettings(values)
    local copy = {}
    for key, value in pairs(values or {}) do
        copy[key] = type(value) == "table" and copySettings(value) or value
    end
    return copy
end

local function sameValue(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for key, value in pairs(a) do
        if not sameValue(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

local function validateHoppieSettings(values, previous)
    local network = values[def.CONFIGHOPPIENETWORK]
    if network ~= nil and network ~= "HOPPIE" and network ~= "SAYINTENTIONS" then
        return false, "Not applied: invalid transport provider"
    end
    local blocked
    for _, name in ipairs({ def.CONFIGHOPPIEID, def.CONFIGHOPPIESIID }) do
        local key = values[name]
        local label = name == def.CONFIGHOPPIEID and "Hoppie code" or "SI pilot API key"
        if key ~= nil then
            local reason
            if type(key) ~= "string" then
                reason = " must be text"
            elseif #key > P.HOPPIE_CREDENTIAL_MAX_LENGTH then
                reason = " must be at most 256 ASCII characters"
            else
                for i = 1, #key do
                    local byte = key:byte(i)
                    if byte < 33 or byte > 126 or byte == 34 or byte == 39 or byte == 92 then
                        reason = " contains whitespace or unsupported characters"
                        break
                    end
                end
            end
            if reason then
                -- Only carry an unchanged, already persisted value through unrelated saves.
                -- Never coerce credentials or send them to the helper.
                if not previous or not sameValue(previous[name], key) then
                    return false, "Not applied: " .. label .. reason
                end
                blocked = blocked or ("Helper configuration blocked: " .. label .. reason)
            end
        end
    end
    return true, nil, blocked
end

function P.validateHoppieSettings(values)
    return validateHoppieSettings(values)
end

local function settingValueShape(value)
    return type(value) .. (type(value) == "string" and ("(" .. #value .. " bytes)") or "")
end

local function settingsReadbackError(candidate, readOK, stored)
    local detail
    if not readOK then
        detail = "read failed"
    elseif type(stored) ~= "table" then
        detail = "expected table, read " .. settingValueShape(stored)
    else
        local keys = {}
        for key in pairs(settingsDefinition) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            if not sameValue(candidate[key], stored[key]) then
                detail = key .. " expected " .. settingValueShape(candidate[key]) .. ", read " .. settingValueShape(stored[key])
                break
            end
        end
        if not detail then detail = "unrecognized setting differs" end
    end
    return "Not applied: unable to verify saved settings (" .. detail .. ")"
end

function P.hoppieCredentialWarning(values)
    local network = values[def.CONFIGHOPPIENETWORK] or "HOPPIE"
    local key = network == "SAYINTENTIONS" and def.CONFIGHOPPIESIID or def.CONFIGHOPPIEID
    if (values[key] or "") == "" then
        return "YAL key is empty; desired configuration is blocked"
    end
end

local function checkSettings(tableTocheck)

    if tableTocheck == nil then
        sasl.logDebug("No settings found, returning default")
        return copySettings(defaultSettings), true
    end
    local result = false
    -- Remove the retired custom performance-calculation option from existing preferences.
    if tableTocheck.CUSTOMAPPROACHCALC ~= nil then
        tableTocheck.CUSTOMAPPROACHCALC = nil
        result = true
    end
    for k, v in pairs(settingsDefinition) do
        local defn = settingsDefinition[k]
        if k == def.CONFIGSAVENUMBER then
            local cur = tableTocheck[k]
            if type(cur) == "number" then
                local num = math.floor(cur + 0.00001)
                if num < 0 or num > 8 or math.abs(cur - num) > 0.0001 then
                    sasl.logDebug("key: " .. k .. " missing or incorrect, setting value to default: " .. tostring(defn.dvalue))
                    tableTocheck[k] = defn.dvalue
                    result = true
                else
                    tableTocheck[k] = tostring(num)
                end
            else
                local normalized = normalizeSaveNumber(cur)
                if not normalized then
                    sasl.logDebug("key: " .. k .. " missing or incorrect, setting value to default: " .. tostring(defn.dvalue))
                    tableTocheck[k] = defn.dvalue
                    result = true
                elseif cur ~= normalized then
                    tableTocheck[k] = normalized
                    result = true
                end
            end
        elseif (k == def.CONFIGHOPPIEID or k == def.CONFIGHOPPIESIID) and tableTocheck[k] ~= nil then
            -- Already checked above; preserve even a blocked stored value for explicit correction.
        elseif defn.type == "string" then
            local val = tableTocheck[k]
            if type(val) == "number" and k == def.CONFIGIGNOREDYALUPDATEVERSION then
                tableTocheck[k] = "yal@" .. tostring(val)
                result = true
            elseif type(val) == "number" and k == def.CONFIGIGNOREDZIBOUPDATEVERSION then
                tableTocheck[k] = "zibo@" .. tostring(val)
                result = true
            elseif type(val) ~= "string" then
                sasl.logDebug("key: " .. k .. " missing or incorrect, setting value to default: " .. tostring(defn.dvalue))
                tableTocheck[k] = defn.dvalue
                result = true
            else
                local len = #val
                if (defn.minLen and len < defn.minLen) or (defn.maxLen and len > defn.maxLen) then
                    sasl.logDebug("key: " .. k .. " missing or incorrect, setting value to default: " .. tostring(defn.dvalue))
                    tableTocheck[k] = defn.dvalue
                    result = true
                end
            end
        else
            local current = tableTocheck[k]
            local normalized = normalizeNumericValue(defn, current)
            if normalized == nil then
                sasl.logDebug("key: " .. k .. " missing or incorrect, setting value to default: " .. tostring(defn.dvalue))
                tableTocheck[k] = defn.dvalue
                result = true
            elseif type(current) ~= "number" or current ~= normalized then
                tableTocheck[k] = normalized
                result = true
            end
        end
    end
    return tableTocheck, result
end

function P.writeSettings(currentSetting, suppressReload)
    local candidate = copySettings(currentSetting)
    local valid, err, blocked = validateHoppieSettings(candidate, P.acceptedSettings)
    local function failed(message)
        -- Some legacy callers edit appSettings in place. Restore the last accepted copy.
        P.appSettings = copySettings(P.acceptedSettings or defaultSettings)
        P.lastSaveError = message
        sasl.logWarning(message)
        return false, message
    end
    if not valid then return failed(err) end
    candidate = checkSettings(candidate)
    local staging = settingPath .. ".tmp"
    local ok, written = pcall(sasl.writeConfig, staging, settingFormat, settingsForDisk(candidate))
    if not ok or written ~= true then
        os.remove(staging)
        return failed("Not applied: unable to write settings to disk")
    end
    local readOK, stored = pcall(readSettingsFile, staging)
    local matches = readOK and type(stored) == "table"
    if matches then
        local slot = stored[def.CONFIGSAVENUMBER]
        if type(slot) == "number" and slot >= 0 and slot <= 8 and slot == math.floor(slot) then
            stored[def.CONFIGSAVENUMBER] = tostring(slot)
        end
        matches = sameValue(candidate, stored)
    end
    if not matches then
        os.remove(staging)
        return failed(settingsReadbackError(candidate, readOK, stored))
    end
    local replaced = os.rename(staging, settingPath)
    if not replaced and sasl.getOS() == "Windows" then
        -- Windows rename cannot replace an existing file. Keep the original until
        -- the staged replacement succeeds, and restore it on replacement failure.
        local previous = settingPath .. ".previous"
        if os.rename(settingPath, previous) then
            replaced = os.rename(staging, settingPath)
            if replaced then
                os.remove(previous)
            elseif not os.rename(previous, settingPath) then
                return failed("Not applied: restore settings from the .previous file before restarting")
            end
        end
    end
    if not replaced then
        os.remove(staging)
        return failed("Not applied: unable to replace settings file")
    end
    P.appSettings = candidate
    P.acceptedSettings = copySettings(candidate)
    P.lastSaveError, P.hoppieConfigError = nil, blocked
    if suppressReload ~= true then
        P.newSettingsAvailable = true
    end
    if not blocked and P.onSaved then P.onSaved(candidate) end
    return true, blocked or P.hoppieCredentialWarning(candidate)
end

function P.getSettings()
    P.newSettingsAvailable = false
    local ok, lSettings = pcall(readSettingsFile, settingPath)
    if ok and lSettings == nil then
        local exists, _, code = os.rename(settingPath, settingPath)
        if exists or code ~= 2 then ok = false end
    end
    if not ok or (lSettings ~= nil and type(lSettings) ~= "table") then
        P.lastSaveError = "Settings read failed; keeping previous settings"
        P.appSettings = copySettings(P.acceptedSettings or defaultSettings)
        return P.appSettings, P.lastSaveError
    end
    local valid, err, blocked = validateHoppieSettings(lSettings or {}, P.acceptedSettings or lSettings)
    if not valid then
        P.hoppieConfigError, P.lastSaveError = err, err
        if not P.acceptedSettings then
            -- Keep persisted input available for explicit correction, never publish it.
            -- In particular, do not erase a valid legacy key when the provider is invalid.
            local preserved = checkSettings(copySettings(lSettings))
            preserved[def.CONFIGHOPPIENETWORK] = lSettings[def.CONFIGHOPPIENETWORK]
            preserved[def.CONFIGHOPPIEID] = lSettings[def.CONFIGHOPPIEID]
            preserved[def.CONFIGHOPPIESIID] = lSettings[def.CONFIGHOPPIESIID]
            P.acceptedSettings = copySettings(preserved)
        end
        P.appSettings = copySettings(P.acceptedSettings)
        return P.appSettings, err
    end
    lSettings = lSettings and copySettings(lSettings) or nil
    if not P.acceptedSettings and lSettings then
        -- Establish the original startup baseline before attempting any migration.
        -- A failed repair must not turn saved OFF switches into default ON switches.
        P.acceptedSettings = copySettings(defaultSettings)
        for key, value in pairs(lSettings) do P.acceptedSettings[key] = value end
    end
    local currentSetting, result = checkSettings(lSettings)
    if result == true and not blocked then
        local saved, saveError = P.writeSettings(currentSetting, true)
        if not saved then return P.appSettings, saveError end
    end

    P.appSettings = currentSetting
    P.acceptedSettings = copySettings(currentSetting)
    P.hoppieConfigError, P.lastSaveError = blocked, nil
    return currentSetting
end


function P.getSettingNumber(key, default)
    local tbl = P.appSettings
    if not tbl then
        return default
    end
    local val = tbl[key]
    if val == nil then
        return default
    end
    val = tonumber(val)
    if val == nil then
        return default
    end
    return val
end


P.appSettings = P.getSettings()
P.newSettingsAvailable = P.lastSaveError == nil
return settings
