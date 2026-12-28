-- Setup window implemented as a clone of the debug overlay component.
local M = {}

local defaultW = 750
local defaultH = 700
local lineHeight = 16
local headerH = 22
local controlAreaH = 24 -- settings save/error status

local def = require("definitions")
local settings = require("settings")
local messages = require("messages")
local helpers = require("helpers")

local function isYalBetaVersion()
    return helpers.isPrereleaseVersion(def.VERSION)
end

local fallbackStableChecked = false
local fallbackStableVersion = nil

local function getFallbackStableVersion()
    if fallbackStableChecked then
        return fallbackStableVersion
    end
    fallbackStableChecked = true
    local ok, _, version = pcall(helpers.checkForUpdate, false)
    if ok and version and version ~= "" then
        fallbackStableVersion = tostring(version)
    end
    return fallbackStableVersion
end

local function getWindowTitle()
    local title = string.format("%s v%s", def.APPNAMEPREFIXLONG, def.VERSION)
    local info = helpers.startupUpdateInfo
    local yalInfo = (type(info) == "table") and info.yal or nil
    if type(yalInfo) == "table" then
        if yalInfo.available and yalInfo.latest and yalInfo.latest ~= "" then
            if yalInfo.stableSwitchAvailable then
                title = title .. "  •  Stable v" .. tostring(yalInfo.latest) .. " available"
            else
                title = title .. "   " .. (messages.translation['UPDATEAVAILABLE'] or "Update") .. " v" .. tostring(yalInfo.latest)
            end
        end
        local checkBeta = yalInfo.checkBeta
        if checkBeta == nil then
            checkBeta = isYalBetaVersion()
        end
        if checkBeta and yalInfo.latestStable and yalInfo.latestStable ~= "" then
            title = title .. "  •  Last Stable v" .. tostring(yalInfo.latestStable)
        end
        return title
    end

    if isYalBetaVersion() then
        local stable = getFallbackStableVersion()
        if stable and stable ~= "" then
            title = title .. "  •  Last Stable v" .. tostring(stable)
        end
    end
    return title
end

local function getSafeFont()
    if def and def.wFont then
        return def.wFont
    end
    return sasl.gl.loadFont("DejaVuSansMono.ttf")
end

-- Build items list (flattened) ------------------------------------------------
local items = {}
local leftColumnCount = 0
local function addCheckbox(labelKey, key)
    items[#items + 1] = {type = "checkbox", label = messages.translation[labelKey] or labelKey, key = key}
end
local function addNumber(labelKey, key, minLen, maxLen)
    items[#items + 1] = {
        type = "number",
        label = messages.translation[labelKey] or labelKey,
        key = key,
        minLen = minLen or 1,
        maxLen = maxLen or 5
    }
end
local function addText(labelKey, key, minLen, maxLen)
    items[#items + 1] = {
        type = "text",
        label = messages.translation[labelKey] or labelKey,
        key = key,
        minLen = minLen or 0,
        maxLen = maxLen or 16
    }
end
local function addSlider(labelKey, key, minVal, maxVal, step)
    items[#items + 1] = {type = "slider", label = messages.translation[labelKey] or labelKey, key = key, minVal = minVal, maxVal = maxVal, step = step}
end

-- Left column (all settings up to Gear Down Flaps)
addCheckbox('USEGROUNDPOWER','USEGROUNDPOWER')
addCheckbox('USEEXTERNALAIR','USEEXTERNALAIR')
addCheckbox('VOICEREADBACK','VOICEREADBACK')
addCheckbox('AUTOFUNCTIONS','AUTOFUNCTIONS')
addCheckbox('FMCAUTOMATION','FMCAUTOMATION')
addCheckbox('DEPARTURENAVSETUP','DEPARTURENAVSETUP')
addCheckbox('VOICEADVICEONLY','VOICEADVICEONLY')
addCheckbox('TRIMADVICEPOPUP','TRIMADVICEPOPUP')
addCheckbox('WAKEOVERRIDE','WAKEOVERRIDE')
addCheckbox('RUNWAYFRICTIONCLAMP','RUNWAYFRICTIONCLAMP')
addCheckbox('AUTOANTIICE','AUTOANTIICE')
addCheckbox('AUTOWIPER','AUTOWIPER')
addCheckbox('AUTOCENTERTANKHANDLING','AUTOCENTERTANKHANDLING')
addCheckbox('AUTOFLAPS','AUTOFLAPS')
addCheckbox('AUTOBARO','AUTOBARO')
addCheckbox('VIEWCHANGES','VIEWCHANGES')
addCheckbox('AUTOTAXIGUIDANCE','AUTOTAXIGUIDANCE')
addCheckbox('VISUALTAXIGUIDANCE','VISUALTAXIGUIDANCE')
addCheckbox('AUTOTAXIING','AUTOTAXIING')
addCheckbox('AUTOCHOCKSPB','AUTOCHOCKSPB')
addCheckbox('SPEEDRESTR250','SPEEDRESTR250')
addCheckbox('VREF30','VREF30')
addCheckbox('LOWERDU','LOWERDU')
addCheckbox('HIDEEFBS','HIDEEFBS')
addNumber('VOICEADVICEREPEATSKIP','VOICEADVICEREPEATSKIP',1,2)
addNumber('VOICEADVICEMAXREPEATS','VOICEADVICEMAXREPEATS',1,2)
addNumber('HEADINGSYNCINTERVAL','HEADINGSYNCINTERVAL',1,4)
addNumber('TODPAUSEQUITTIME','TODPAUSEQUITTIME',1,5)
addNumber('SAVETIME','SAVETIME',1,5)
addText('SAVENUMBER','SAVENUMBER',1,5)
addNumber('LOWERAIRSPACEALT','LOWERAIRSPACEALT',1,5)
addNumber('PACKSRESTOREALT','PACKSRESTOREALT',1,5)
addNumber('TRANSPONDERCODE','TRANSPONDERCODE',4,4)
addNumber('GEARDOWNFLAPS','GEARDOWNFLAPS',1,2)
addSlider('BANKANGLEMAX','BANKANGLEMAX',1,4,1)
leftColumnCount = #items

-- Right column (views, brightness, misc)
addNumber('VIEWMAINPANEL','VIEWMAINPANEL')
addNumber('VIEWPEDESTAL','VIEWPEDESTAL')
addNumber('VIEWOVERHEADPANEL','VIEWOVERHEADPANEL')
addNumber('VIEWFMS','VIEWFMS')
addNumber('VIEWTHROTTLE','VIEWTHROTTLE')
addNumber('VIEWUPPEROVERHEADPANEL','VIEWUPPEROVERHEADPANEL')
addSlider('BRIGHTMAINPANEL','BRIGHTMAINPANEL',0,1,0.1)
addSlider('BRIGHTOVERHEAD','BRIGHTOVERHEAD',0,1,0.1)
addSlider('BRIGHTPEDESTRAL','BRIGHTPEDESTRAL',0,1,0.1)
addSlider('GENBRIGHTBACKGROUND','GENBRIGHTBACKGROUND',0,1,0.1)
addSlider('GENBRIGHTAFDSFLOOD','GENBRIGHTAFDSFLOOD',0,1,0.1)
addSlider('GENBRIGHTPEDESTRALFLOOD','GENBRIGHTPEDESTRALFLOOD',0,1,0.1)
addSlider('INSTRBRIGHTOUTBDDU','INSTRBRIGHTOUTBDDU',0,1,0.1)
addSlider('INSTRBRIGHTINBDDU','INSTRBRIGHTINBDDU',0,1,0.1)
addSlider('INSTRBRIGHTUPPERDU','INSTRBRIGHTUPPERDU',0,1,0.1)
addSlider('INSTRBRIGHTLOWDU','INSTRBRIGHTLOWDU',0,1,0.1)
addSlider('INSTRBRIGHTINBDDUS','INSTRBRIGHTINBDDUS',0,1,0.1)
addCheckbox('IGNOREALLBRIGHTHNESSSETTINGS','IGNOREALLBRIGHTHNESSSETTINGS')
addCheckbox('BPBINTEGRATION','BPBINTEGRATION')
addCheckbox('YANSHINTEGRATION','YANSHINTEGRATION')
addCheckbox('AUTOFUELING','AUTOFUELING')
items[#items + 1] = { type = "network", key = def.CONFIGHOPPIENETWORK, label = "Transport provider" }
addText('HOPPIEID',def.CONFIGHOPPIEID,0,settings.HOPPIE_CREDENTIAL_MAX_LENGTH)
items[#items].secret = true
addText('SI pilot API key', def.CONFIGHOPPIESIID, 0, settings.HOPPIE_CREDENTIAL_MAX_LENGTH)
items[#items].secret = true
items[#items + 1] = { type = "note", label = "SI: pilot API key, not Hoppie/developer key" }
for _, field in ipairs({ "available", "active", "source", "state", "warning" }) do
    items[#items + 1] = { type = "hoppie_status", field = field }
end
addCheckbox('HOPPIEVOICE','HOPPIEVOICE')
addCheckbox('AUTOUPDATECHECK','AUTOUPDATECHECK')
addCheckbox('SHOWBETAUPDATES','SHOWBETAUPDATES')
addCheckbox('DEBUGMODE','DEBUGMODE')

-- Helpers --------------------------------------------------------------------
local function not_(v) return (v == 0 or v == false) and 1 or 0 end

local function drawTextLine(font, x, y, text, color)
    sasl.gl.drawTextI(font, x, y, tostring(text or ""), TEXT_ALIGN_LEFT, color)
end

local function estimateTextWidth(text)
    return string.len(tostring(text or "")) * 7
end

local function truncateTextByWidth(text, maxWidth)
    local t = tostring(text or "")
    if t == "" or maxWidth <= 0 then
        return ""
    end
    if estimateTextWidth(t) <= maxWidth then
        return t
    end
    local maxChars = math.max(3, math.floor(maxWidth / 7) - 3)
    if maxChars >= string.len(t) then
        return t
    end
    return string.sub(t, 1, maxChars) .. "..."
end

local function ziboHeaderText()
    local prefix = "Zibo "
    local raw = helpers.getLatchedZiboRelease()
    if helpers.isLevelUp and helpers.isLevelUp() then
        prefix = "LevelUp "
        raw = helpers.getLatchedLevelUpRelease()
    end
    raw = raw:gsub("^%s+", ""):gsub("%s+$", "")
    if raw == "" then
        return nil
    end
    local ver = raw:match("([Vv]%d[%w%.%-]*)")
    if not ver then
        ver = raw:match("(%d[%w%.%-]*)")
        if ver and prefix == "Zibo " then
            ver = "v" .. ver
        end
    end
    if not ver then
        return prefix .. raw
    end
    if string.sub(ver, 1, 1) == "V" then
        ver = "v" .. string.sub(ver, 2)
    end
    return prefix .. ver
end

local function drawCheckbox(font, x, y, label, checked)
    local boxSize = 12
    sasl.gl.drawRectangle(x, y, boxSize, boxSize, {0.2,0.2,0.2,0.8})
    sasl.gl.drawFrame(x, y, boxSize, boxSize, {0.8,0.8,0.8,1})
    if checked then
        sasl.gl.drawLine(x+2, y+2, x+boxSize-2, y+boxSize-2, {0.9,0.9,0.9,1})
        sasl.gl.drawLine(x+boxSize-2, y+2, x+2, y+boxSize-2, {0.9,0.9,0.9,1})
    end
    drawTextLine(font, x + boxSize + 6, y + 2, label, {0.9,0.9,0.95,1})
end

local function displayText(item, text, boxWidth)
    if not item.secret then return text end
    return truncateTextByWidth(string.rep("*", #text), boxWidth - 8)
end

local function hoppieStatusText(field)
    local status = settings.hoppieHelperStatus or { state = "Checking Helper" }
    if field == "available" then return "SayIntentions: " .. (status.available and "available" or "unavailable") end
    if field == "active" then return "Active provider: " .. ((status.active or "") ~= "" and status.active or "not pinned") end
    if field == "source" then
        return status.source == "PREFS" and "Source: Helper prefs override YAL selection"
            or "Source: " .. (status.source or "unknown")
    end
    if field == "state" then return "Transport: " .. (status.state or "unknown") end
    return settings.hoppieConfigError or settings.hoppieCredentialWarning(settings.appSettings) or "Provider/key changes require X-Plane restart"
end

-- Component ------------------------------------------------------------------
function M.newComponent(_)
    local comp = {}
    comp.name = "yal_setup_component"
    comp.components = {}
    comp.position = createProperty({0, 0, defaultW, defaultH})
    comp.size = {defaultW, defaultH}
    comp.fbo = createProperty(false)
    comp.renderTarget = -1
    comp.fpsLimit = createProperty(-1)
    comp.frames = 0
    comp.noRenderSignal = createProperty(false)
    comp.clip = createProperty(false)
    comp.clipSize = createProperty({0, 0, 0, 0})
    comp.visible = createProperty(true)
    comp._window = nil
    comp.scrollOffset = 0
    comp.scrollDrag = nil

    function comp:saveValue(key, value)
        local candidate = {}
        for k, v in pairs(settings.appSettings) do candidate[k] = v end
        candidate[key] = value
        local ok, detail = settings.writeSettings(candidate)
        self._saveMessage = ok and (detail and ("Saved. " .. detail) or "Settings saved") or detail
        return ok
    end

    function comp:setWindow(win)
        self._window = win
    end

    local function getSize()
        local p = get(comp.position)
        return p[3] or defaultW, p[4] or defaultH
    end

    function comp:draw()
        local w, h = getSize()
        local font = getSafeFont()
        local color = {0.9, 0.9, 0.95, 1}
        local leftLabelWidth = 290 -- nudge left column number boxes to the right
        local rightLabelWidth = 190
        local numberBoxWidthLeft = 50
        local numberBoxWidthRight = 30
        local textBoxWidthLeft = 90
        local colHitW = w / 2 - 20
        local textBoxWidthRight = math.max(80, colHitW - rightLabelWidth - 12)
        local layout = {
            hits = {},
            close = { x = w - 80, y = h - headerH - 4, w = 80, h = headerH + 8 },
            scroll = nil
        }

        drawRectangle(0, 0, w, h, {0, 0, 0, 0.75})
        drawFrame(0.5, 0.5, w - 1, h - 1, {0.6, 0.6, 0.6, 0.8})
        drawRectangle(0, h - headerH, w, headerH, {0.12, 0.12, 0.12, 0.95})

        -- Layout: two columns, with a fixed split (leftCount items on the left)
        local leftCount = leftColumnCount
        local half = leftCount
        local spacing = lineHeight + 6
        local leftX = 16
        local rightX = w/2 + 16
        local startY = h - headerH - 16

        local totalRows = math.max(half, #items - half)
        local scrollHeight = h - headerH - controlAreaH - 16
        local availableLines = math.max(1, math.floor(scrollHeight / spacing))
        local maxOffset = math.max(0, totalRows - availableLines)
        comp._lastMaxOffset = maxOffset
        if comp.scrollOffset > maxOffset then comp.scrollOffset = maxOffset end
        if comp.scrollOffset < 0 then comp.scrollOffset = 0 end

        local startRow = 1 + comp.scrollOffset
        local endRow = math.min(totalRows, startRow + availableLines - 1)

        drawTextLine(font, leftX, startY, "General / Procedures", color)
        drawTextLine(font, rightX, startY, "Views / Brightness / Misc", color)
        startY = startY - spacing

        for row = startRow, endRow do
            local yRow = startY - spacing * (row - startRow)
            local leftIdx = row
            local rightIdx = half + row
            if items[leftIdx] then
                local item = items[leftIdx]
                local x = leftX
                if item.type == "checkbox" then
                    local checked = toboolean(settings.appSettings[item.key])
                    if item.key == "DEBUGMODE" then
                        checked = sasl.getLogLevel() == LOG_DEBUG
                    end
                    drawCheckbox(font, x, yRow, item.label, checked)
                    layout.hits[#layout.hits + 1] = {
                        kind = "checkbox",
                        item = item,
                        x = x,
                        y = yRow,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "number" then
                    local isFocus = (comp._focus and comp._focus.key == item.key)
                    local val = isFocus and (comp._editText or "") or tostring(settings.appSettings[item.key] or "")
                    local labelText = (item.label or "") .. ":"
                    local boxX = x + leftLabelWidth
                    local boxW = numberBoxWidthLeft
                    drawTextLine(font, x, yRow, labelText, color)
                    drawRectangle(boxX, yRow - 2, boxW, lineHeight, {0.08,0.08,0.08,0.8})
                    drawFrame(boxX, yRow - 2, boxW, lineHeight, isFocus and {0.95,0.95,0.3,1} or {0.8,0.8,0.8,0.9})
                    drawTextLine(font, boxX + 4, yRow, displayText(item, val, boxW), isFocus and {0.95,0.95,0.3,1} or color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "number",
                        item = item,
                        x = x,
                        y = yRow - 2,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "text" then
                    local isFocus = (comp._focus and comp._focus.key == item.key)
                    local val = isFocus and (comp._editText or "") or tostring(settings.appSettings[item.key] or "")
                    local labelText = (item.label or "") .. ":"
                    local boxX = x + leftLabelWidth
                    local boxW = textBoxWidthLeft
                    if item.key == def.CONFIGSAVENUMBER then
                        boxW = numberBoxWidthLeft
                    end
                    drawTextLine(font, x, yRow, labelText, color)
                    drawRectangle(boxX, yRow - 2, boxW, lineHeight, {0.08,0.08,0.08,0.8})
                    drawFrame(boxX, yRow - 2, boxW, lineHeight, isFocus and {0.95,0.95,0.3,1} or {0.8,0.8,0.8,0.9})
                    drawTextLine(font, boxX + 4, yRow, displayText(item, val, boxW), isFocus and {0.95,0.95,0.3,1} or color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "text",
                        item = item,
                        x = x,
                        y = yRow - 2,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "slider" then
                    local val = tonumber(settings.appSettings[item.key]) or item.minVal or ""
                    local btnW = 12
                    drawRectangle(x, yRow, btnW, lineHeight, {0.2,0.2,0.2,0.8})
                    drawFrame(x, yRow, btnW, lineHeight, {0.8,0.8,0.8,1})
                    drawTextLine(font, x + 3, yRow + 2, "-", color)
                    drawTextLine(font, x + btnW + 4, yRow + 2, tostring(val), color)
                    drawRectangle(x + btnW + 36, yRow, btnW, lineHeight, {0.2,0.2,0.2,0.8})
                    drawFrame(x + btnW + 36, yRow, btnW, lineHeight, {0.8,0.8,0.8,1})
                    drawTextLine(font, x + btnW + 39, yRow + 2, "+", color)
                    drawTextLine(font, x + btnW*2 + 48, yRow + 2, item.label, color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "slider_minus",
                        item = item,
                        x = x,
                        y = yRow,
                        w = btnW,
                        h = lineHeight
                    }
                    layout.hits[#layout.hits + 1] = {
                        kind = "slider_plus",
                        item = item,
                        x = x + btnW + 36,
                        y = yRow,
                        w = btnW,
                        h = lineHeight
                    }
                else
                    drawTextLine(font, x, yRow, string.format("%s: %s", item.label, tostring(settings.appSettings[item.key] or "")), color)
                end
            end
            if items[rightIdx] then
                local item = items[rightIdx]
                local x = rightX
                if item.type == "checkbox" then
                    local checked = toboolean(settings.appSettings[item.key])
                    if item.key == "DEBUGMODE" then
                        checked = sasl.getLogLevel() == LOG_DEBUG
                    end
                    drawCheckbox(font, x, yRow, item.label, checked)
                    layout.hits[#layout.hits + 1] = {
                        kind = "checkbox",
                        item = item,
                        x = x,
                        y = yRow,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "number" then
                    local isFocus = (comp._focus and comp._focus.key == item.key)
                    local val = isFocus and (comp._editText or "") or tostring(settings.appSettings[item.key] or "")
                    local labelText = (item.label or "") .. ":"
                    local boxX = x + rightLabelWidth
                    local boxW = numberBoxWidthRight
                    drawTextLine(font, x, yRow, labelText, color)
                    drawRectangle(boxX, yRow - 2, boxW, lineHeight, {0.08,0.08,0.08,0.8})
                    drawFrame(boxX, yRow - 2, boxW, lineHeight, isFocus and {0.95,0.95,0.3,1} or {0.8,0.8,0.8,0.9})
                    drawTextLine(font, boxX + 4, yRow, displayText(item, val, boxW), isFocus and {0.95,0.95,0.3,1} or color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "number",
                        item = item,
                        x = x,
                        y = yRow - 2,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "text" then
                    local isFocus = (comp._focus and comp._focus.key == item.key)
                    local val = isFocus and (comp._editText or "") or tostring(settings.appSettings[item.key] or "")
                    local labelText = (item.label or "") .. ":"
                    local boxX = x + rightLabelWidth
                    local boxW = textBoxWidthRight
                    drawTextLine(font, x, yRow, labelText, color)
                    drawRectangle(boxX, yRow - 2, boxW, lineHeight, {0.08,0.08,0.08,0.8})
                    drawFrame(boxX, yRow - 2, boxW, lineHeight, isFocus and {0.95,0.95,0.3,1} or {0.8,0.8,0.8,0.9})
                    drawTextLine(font, boxX + 4, yRow, displayText(item, val, boxW), isFocus and {0.95,0.95,0.3,1} or color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "text",
                        item = item,
                        x = x,
                        y = yRow - 2,
                        w = colHitW,
                        h = lineHeight
                    }
                elseif item.type == "network" then
                    drawTextLine(font, x, yRow, "Desired", color)
                    for i, network in ipairs({ "HOPPIE", "SAYINTENTIONS" }) do
                        local boxX, boxW = x + 110 + (i - 1) * 102, 100
                        local selected = settings.appSettings[item.key] == network
                        local enabled = network == "HOPPIE" or (settings.hoppieHelperStatus or {}).available == true
                        drawRectangle(boxX, yRow - 2, boxW, lineHeight, selected and {0.2,0.3,0.3,1} or {0.08,0.08,0.08,0.8})
                        drawFrame(boxX, yRow - 2, boxW, lineHeight, color)
                        drawTextLine(font, boxX + 4, yRow, network == "HOPPIE" and "Hoppie" or "SayIntentions", enabled and color or {0.5,0.5,0.5,1})
                        layout.hits[#layout.hits + 1] = { kind = "network", item = item, value = network,
                            enabled = enabled, x = boxX, y = yRow - 2, w = boxW, h = lineHeight }
                    end
                elseif item.type == "note" or item.type == "hoppie_status" then
                    drawTextLine(font, x, yRow, truncateTextByWidth(item.type == "note" and item.label
                        or hoppieStatusText(item.field), colHitW), color)
                elseif item.type == "slider" then
                    local val = tonumber(settings.appSettings[item.key]) or item.minVal or ""
                    local btnW = 12
                    drawRectangle(x, yRow, btnW, lineHeight, {0.2,0.2,0.2,0.8})
                    drawFrame(x, yRow, btnW, lineHeight, {0.8,0.8,0.8,1})
                    drawTextLine(font, x + 3, yRow + 2, "-", color)
                    drawTextLine(font, x + btnW + 4, yRow + 2, tostring(val), color)
                    drawRectangle(x + btnW + 36, yRow, btnW, lineHeight, {0.2,0.2,0.2,0.8})
                    drawFrame(x + btnW + 36, yRow, btnW, lineHeight, {0.8,0.8,0.8,1})
                    drawTextLine(font, x + btnW + 39, yRow + 2, "+", color)
                    drawTextLine(font, x + btnW*2 + 48, yRow + 2, item.label, color)
                    layout.hits[#layout.hits + 1] = {
                        kind = "slider_minus",
                        item = item,
                        x = x,
                        y = yRow,
                        w = btnW,
                        h = lineHeight
                    }
                    layout.hits[#layout.hits + 1] = {
                        kind = "slider_plus",
                        item = item,
                        x = x + btnW + 36,
                        y = yRow,
                        w = btnW,
                        h = lineHeight
                    }
                else
                    drawTextLine(font, x, yRow, string.format("%s: %s", item.label, tostring(settings.appSettings[item.key] or "")), color)
                end
            end
        end

        -- Header with status and close
        local closeX = w - 18
        local headerY = h - headerH + 4
        local titleText = getWindowTitle()
        local ziboText = ziboHeaderText()
        if ziboText and ziboText ~= "" then
            local ziboW = estimateTextWidth(ziboText)
            local ziboX = closeX - 10 - ziboW
            if ziboX > 120 then
                local maxTitleW = ziboX - 16
                titleText = truncateTextByWidth(titleText, maxTitleW)
                drawTextLine(font, ziboX, headerY, ziboText, {0.75, 0.85, 0.95, 1})
            end
        end
        drawTextLine(font, 10, headerY, titleText, color)
        drawTextLine(font, closeX, headerY, "X", color)

        -- Draw scrollbar if needed
        if maxOffset > 0 then
            local trackHeight = scrollHeight
            local thumbHeight = math.max(12, trackHeight * (availableLines / (availableLines + maxOffset)))
            local travel = trackHeight - thumbHeight
            local rel = (maxOffset == 0) and 0 or (comp.scrollOffset / maxOffset)
            local thumbY = (h - headerH - controlAreaH - 12) - (rel * travel) - thumbHeight
            local trackX = w - 10
            local trackTop = h - headerH - controlAreaH - 12
            drawRectangle(trackX, (h - headerH - controlAreaH - 12) - trackHeight, 6, trackHeight, {0.3, 0.3, 0.3, 0.5})
            drawRectangle(trackX, thumbY, 6, thumbHeight, {0.8, 0.8, 0.8, 0.9})
            layout.scroll = {
                x = trackX,
                w = 6,
                top = trackTop,
                bottom = trackTop - trackHeight,
                trackHeight = trackHeight,
                thumbHeight = thumbHeight,
                maxOffset = maxOffset,
                availableLines = availableLines
            }
        end

        comp._layout = layout
        if self._saveMessage or settings.lastSaveError then
            drawTextLine(font, 16, 5, truncateTextByWidth(self._saveMessage or settings.lastSaveError, w - 32), color)
        end
    end

    function comp:onMouseDown(x, y, button)
        local layout = self._layout
        if not layout then return false end

        local leftClick = (button == MB_LEFT or button == 1)
        if leftClick then
            -- Close
            if layout.close and x >= layout.close.x and x <= (layout.close.x + layout.close.w) and y >= layout.close.y and y <= (layout.close.y + layout.close.h) then
                if self._window then self._window:setIsVisible(false) end
                return true
            end
            -- scrollbar drag
            if layout.scroll and layout.scroll.maxOffset > 0 then
                local scroll = layout.scroll
                if x >= scroll.x and x <= (scroll.x + scroll.w) and y >= scroll.bottom and y <= scroll.top then
                    local travel = scroll.trackHeight - scroll.thumbHeight
                    local rel = (travel == 0) and 0 or (scroll.top - y - (scroll.thumbHeight / 2)) / travel
                    rel = math.max(0, math.min(1, rel))
                    self.scrollOffset = math.floor(rel * scroll.maxOffset + 0.5)
                    self.scrollDrag = {
                        startY = y,
                        startOffset = self.scrollOffset,
                        trackHeight = scroll.trackHeight,
                        thumbHeight = scroll.thumbHeight,
                        maxOffset = scroll.maxOffset
                    }
                    return true
                end
            end
            for _, hit in ipairs(layout.hits or {}) do
                if x >= hit.x and x <= (hit.x + hit.w) and y >= hit.y and y <= (hit.y + hit.h) then
                    local item = hit.item
                    if hit.kind == "checkbox" then
                        if item.key == "DEBUGMODE" then
                            local nowDebug = sasl.getLogLevel() == LOG_DEBUG
                            if nowDebug then
                                sasl.setLogLevel(LOG_INFO)
                                helpers.logInfoTS("log mode set to INFO")
                            else
                                sasl.setLogLevel(LOG_DEBUG)
                                sasl.logDebug("log mode set to DEBUG")
                            end
                        else
                            self:saveValue(item.key, not_(settings.appSettings[item.key]))
                        end
                        return true
                    elseif hit.kind == "network" then
                        if hit.enabled then self:saveValue(item.key, hit.value)
                        else self._saveMessage = "Not applied: compatible Helper API v1 required for SayIntentions" end
                        return true
                    elseif hit.kind == "number" then
                        self._focus = { key = item.key, minLen = item.minLen or 1, maxLen = item.maxLen or 10, kind = "number" }
                        self._editText = tostring(settings.appSettings[item.key] or "")
                        return true
                    elseif hit.kind == "text" then
                        self._focus = { key = item.key, minLen = item.minLen or 0, maxLen = item.maxLen or 16, kind = "text", secret = item.secret }
                        self._editText = tostring(settings.appSettings[item.key] or "")
                        return true
                    elseif hit.kind == "slider_minus" then
                        local val = tonumber(settings.appSettings[item.key]) or item.minVal or 0
                        val = math.max(item.minVal or val, val - (item.step or 1))
                        self:saveValue(item.key, val)
                        return true
                    elseif hit.kind == "slider_plus" then
                        local val = tonumber(settings.appSettings[item.key]) or item.minVal or 0
                        val = math.min(item.maxVal or val, val + (item.step or 1))
                        self:saveValue(item.key, val)
                        return true
                    end
                end
            end
        end
        return false
    end

    function comp:onMouseWheel(_, _, _, clicks)
        if clicks == nil then return false end
        self.scrollOffset = self.scrollOffset + (-clicks)
        if self._lastMaxOffset then
            if self.scrollOffset < 0 then self.scrollOffset = 0 end
            if self.scrollOffset > self._lastMaxOffset then self.scrollOffset = self._lastMaxOffset end
        end
        return true
    end

    function comp:onMouseUp(_, _, button)
        local leftClick = (button == MB_LEFT or button == 1)
        if leftClick and self.scrollDrag then
            self.scrollDrag = nil
            return true
        end
        return false
    end

    function comp:onMouseMove(_, y)
        if self.scrollDrag then
            local drag = self.scrollDrag
            local dy = drag.startY - y
            local travel = math.max(1, drag.trackHeight - drag.thumbHeight)
            local rel = dy / travel
            self.scrollOffset = math.floor(drag.startOffset + rel * drag.maxOffset + 0.5)
            if self.scrollOffset < 0 then self.scrollOffset = 0 end
            if self.scrollOffset > drag.maxOffset then self.scrollOffset = drag.maxOffset end
            return true
        end
        return false
    end

    local function getClipboardText()
        if sasl.getClipboardText then
            return sasl.getClipboardText()
        end
        if sasl.getClipboardString then
            return sasl.getClipboardString()
        end
        if sasl.getClipboard then
            return sasl.getClipboard()
        end
        return nil
    end

    local function filterTextInput(raw, maxLen)
        if not raw or raw == "" then return "" end
        local filtered = tostring(raw):gsub("[^%w%-]", "")
        if maxLen and #filtered > maxLen then
            filtered = string.sub(filtered, 1, maxLen)
        end
        return filtered
    end

    function comp:onKeyDown(char, vkey, shift, ctrl, alt)
        if not self._focus then return false end
        local kind = self._focus.kind or "number"
        if char == SASL_KEY_ESCAPE then
            self._focus = nil
            self._editText = nil
            return true
        elseif char == SASL_KEY_RETURN then
            local txt = self._editText or ""
            local minL = self._focus.minLen or (kind == "number" and 1 or 0)
            local maxL = self._focus.maxLen or 10
            local original = settings.appSettings[self._focus.key]
            if self._focus.secret and type(original) ~= "string" and txt == tostring(original or "") then
                -- Confirming the displayed value must not turn a non-text preference into a key.
                self._saveMessage = settings.hoppieConfigError
            elseif #txt >= minL and #txt <= maxL then
                if kind == "number" then
                    self:saveValue(self._focus.key, settings.normalizeNumberSettingValue(self._focus.key, txt))
                else
                    self:saveValue(self._focus.key, txt)
                end
            else
                self._saveMessage = "Not applied: input must contain " .. minL .. " to " .. maxL .. " characters"
            end
            self._focus = nil
            self._editText = nil
            return true
        elseif char == 8 then -- backspace
            if self._editText and #self._editText > 0 then
                self._editText = string.sub(self._editText, 1, #self._editText - 1)
            end
            return true
        elseif kind == "text" and ctrl and (char == 22 or char == 86 or char == 118 or vkey == 86) then
            local clip = getClipboardText()
            if clip then
                local maxL = self._focus.maxLen or 16
                self._editText = self._focus.secret and tostring(clip) or filterTextInput(clip, maxL)
            end
            return true
        elseif kind == "number" and char and char >= 48 and char <= 57 then
            if not self._editText then self._editText = "" end
            local maxL = self._focus.maxLen or 10
            if #self._editText < maxL then
                self._editText = self._editText .. string.char(char)
            end
            return true
        elseif kind == "text" and char then
            if self._focus.secret and char >= 32 and char <= 255 then
                -- Validate the complete input on save; never silently alter a pilot key.
                self._editText = (self._editText or "") .. string.char(char)
                return true
            end
            local isAlphaNum = (char >= 48 and char <= 57) or (char >= 65 and char <= 90) or (char >= 97 and char <= 122)
            local isExtra = (char == 45 or char == 95)
            if isAlphaNum or isExtra then
                if not self._editText then self._editText = "" end
                local maxL = self._focus.maxLen or 16
                if #self._editText < maxL then
                    self._editText = self._editText .. string.char(char)
                end
                return true
            end
        end
        return false
    end
    function comp:onKeyUp(...) return false end
    function comp:update() end

    return comp
end

function M.windowSize()
    return defaultW, defaultH
end

return M
