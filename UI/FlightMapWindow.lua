local ADDON_NAME, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local FlightMapWindow = ns.FlightMapWindow or {}
ns.FlightMapWindow = FlightMapWindow

local floor, ceil, min, max, sqrt, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs
local STYLE = ns.STYLE
local L = ns.L
local MEDIA = ns.MEDIA
local ICON_FILE = ns.ICON_FILE
local ICON_FALLBACK = ns.ICON_FALLBACK
local ICON_COLOR = ns.ICON_COLOR
local GLOW_FILE = ns.GLOW_FILE
local GEAR_FILE = ns.GEAR_FILE
local RING_FILE = ns.RING_FILE
local LIST_FILE = ns.LIST_FILE
local STAR_ON_FILE = ns.STAR_ON_FILE
local STAR_OFF_FILE = ns.STAR_OFF_FILE
local STAR_INLINE = ns.STAR_INLINE
local BACKDROP = ns.BACKDROP
local PAD, TITLE_H, FOOT_H = ns.PAD, ns.TITLE_H, ns.FOOT_H
local PIN_SIZE, PIN_SIZE_CURRENT = ns.PIN_SIZE, ns.PIN_SIZE_CURRENT
local MIN_WIDTH = ns.MIN_WIDTH
local LIST_W, LIST_GAP = ns.LIST_W, ns.LIST_GAP
local BLIZZARD_FRAMES = ns.BLIZZARD_FRAMES

local resolveFiniteNumber = ns.IsFiniteNumber
local validPoint = ns.IsNormalizedMapCoordinate
local bootstrapDB = ns.InitDB
local printAddonChatMessage = ns.Print
local shortName = ns.ExtractShortStationName
local composeTime = ns.FormatFlightDurationText
local composeClock = ns.FormatSecondsAsClock
local resolveCoinText = ns.FormatCopperAsCoinString
local assignFontSize = ns.SetFontSize
local createFlightMapButton = ns.CreateStyledButton
local resolveContinentMapID = ns.ResolvePlayerContinentMapID
local enrichFlightNodesFromAPI = ns.PopulateFlightNodesFromAPI
local queryVerifiedFlightFare = ns.QueryVerifiedFlightRouteFare
local resolveFlightPathStatus = ns.EvaluateFlightRouteReachability
local captureFlightGraphSnapshot = ns.CaptureActiveFlightGraphSnapshot
local buildSnapshotHashKey = ns.ComputeFlightSnapshotSignature
local estimateFlightDuration = ns.EstimateRouteFlightDuration
local tooExpensive = ns.IsRouteFareUnaffordable
local resolveFareText = ns.FormatRouteFareDisplayText
local hasRecent = ns.IsRecentlyVisitedDestination
local Extras = ns.FlightMapExtras

local mainWindowFrame, canvasViewport, labelOverlayLayer, titleText
local tilePool, pinPool, linePool, labelPool = {}, {}, {}, {}
local currentState = ns.cur
local hoverOverlayLayer
local syncFareLabel
local hover = ns.hover
local hidden = ns.hidden
local destinationListPanel, paintList, syncListSelection
local locationPulseFrame
local smartTripBanner, smartTripPulseFrame
local kpiBar, syncKpiStrip, syncFooterLayout
local KPI_H = 22
local BANNER_H = 28
local preAlpha = ns.preAlpha
local favOnly = false

function FlightMapWindow.sharedTimeMark(shared)
    if not shared then return "" end
    return " |cff9aa7b4" .. (L.TIME_SHARED or "(shared)") .. "|r"
end

-- ============================================================================
-- Live Capital World Buff Cooldown Readout (BayzUI_Share v38, nil-safe)
-- ============================================================================

local CAPITAL_PATTERNS = {
    stormwind = { "stormwind", "스톰윈드", "sturmwind", "hurlevent", "ventormenta", "штормград", "暴风城", "暴風城" },
    ironforge = { "ironforge", "아이언포지", "eisenschmiede", "forgefer", "forjaz", "стальгорн", "铁炉堡", "鐵爐堡" },
    orgrimmar = { "orgrimmar", "오그리마", "оргриммар", "奥格瑞玛", "奧格瑞瑪" },
    bootybay  = { "booty bay", "무법항", "beutebucht", "baie-du-butin", "bahía del botín", "пиратская бухта", "藏宝海湾", "藏寶海灣" },
}

local BUFF_META = {
    onyxia   = { order = 1, ko = "오닉시아", en = "Onyxia",   defaultCD = 21600 },
    nefarian = { order = 2, ko = "네파리안", en = "Nefarian", defaultCD = 21600 },
    rend     = { order = 3, ko = "렌드 (대족장)", en = "Rend (WCB)", defaultCD = 10800, faction = "Horde" },
    zg       = { order = 4, ko = "줄구룹 심장", en = "ZG Heart", defaultCD = 0, faction = "Neutral" },
}

local function isKoLocale()
    if type(ns.GetActiveLocaleKey) == "function" then
        local ok, loc = pcall(ns.GetActiveLocaleKey)
        if ok and type(loc) == "string" then return loc == "koKR" end
    end
    return type(GetLocale) == "function" and GetLocale() == "koKR"
end

local function safeStr(v)
    if type(v) ~= "string" then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v ~= "" and v or nil
end

local function safeNum(v)
    if not resolveFiniteNumber(v) then return nil end
    return v
end

function FlightMapWindow.IdentifyCapitalCity(nodeName)
    local name = safeStr(nodeName)
    if not name then return nil end
    local low = name:lower()
    for cityKey, patterns in pairs(CAPITAL_PATTERNS) do
        for i = 1, #patterns do
            local pat = patterns[i]
            if low:find(pat, 1, true) or name:find(pat, 1, true) then
                return cityKey
            end
        end
    end
    return nil
end

local function normalizeBuffKey(raw)
    local s = safeStr(raw)
    if not s then return nil end
    local low = s:lower()
    if low:find("ony", 1, true) or s:find("오닉", 1, true) then return "onyxia" end
    if low:find("nef", 1, true) or s:find("네파", 1, true) then return "nefarian" end
    if low:find("rend", 1, true) or low:find("wcb", 1, true) or low:find("warchief", 1, true) or s:find("렌드", 1, true) or s:find("대족장", 1, true) then return "rend" end
    if low:find("zg", 1, true) or low:find("hakkar", 1, true) or low:find("zandalar", 1, true) or low:find("heart", 1, true) or s:find("줄구룹", 1, true) or s:find("잔달라", 1, true) then return "zg" end
    return nil
end

local function normalizeFaction(raw, buffKey)
    local s = safeStr(raw)
    if s then
        local low = s:lower()
        if low:sub(1, 1) == "a" or s:find("얼라", 1, true) then return "Alliance" end
        if low:sub(1, 1) == "h" or s:find("호드", 1, true) then return "Horde" end
        if low:sub(1, 1) == "n" or s:find("중립", 1, true) then return "Neutral" end
    end
    local meta = BUFF_META[buffKey]
    return meta and meta.faction or nil
end

local function buffMatchesCapital(entry, cityKey)
    if not cityKey then return true end
    local b = entry.buff
    if cityKey == "bootybay" then
        return b == "zg"
    elseif cityKey == "orgrimmar" then
        if b == "rend" then return true end
        if b == "onyxia" or b == "nefarian" then
            return entry.faction == nil or entry.faction == "Horde"
        end
        return false
    elseif cityKey == "stormwind" or cityKey == "ironforge" then
        if b == "onyxia" or b == "nefarian" then
            return entry.faction == nil or entry.faction == "Alliance"
        end
        return false
    end
    return true
end

local function formatCooldownShort(sec, ko)
    sec = floor(max(0, sec) + 0.5)
    if sec <= 0 then return ko and "대기 완료" or "Ready" end
    local h = floor(sec / 3600)
    local m = floor((sec % 3600) / 60)
    if h > 0 and m > 0 then
        return ko and string.format("%d시간 %d분", h, m) or string.format("%dh %dm", h, m)
    elseif h > 0 then
        return ko and string.format("%d시간", h) or string.format("%dh", h)
    elseif m > 0 then
        return ko and string.format("%d분", m) or string.format("%dm", m)
    end
    return ko and string.format("%d초", sec) or string.format("%ds", sec)
end

function FlightMapWindow.CollectWorldBuffTimers(cityKey)
    local share = rawget(_G, "BayzUI_Share")
    if type(share) ~= "table" or type(share.GetWorldBuffTimers) ~= "function" then
        return {}
    end
    local ok, raw = pcall(share.GetWorldBuffTimers)
    if not ok or type(raw) ~= "table" then return {} end

    local nowSec = type(time) == "function" and (safeNum(time()) or 0) or 0
    local dedup, out = {}, {}

    local function pushRecord(rec, hintBuff, hintLayer, hintFaction)
        if type(rec) ~= "table" then return end
        local buffKey = normalizeBuffKey(rec.buff or rec.kind or rec.type or rec.id or rec.name or hintBuff)
        if not buffKey then return end
        local meta = BUFF_META[buffKey]
        if not meta then return end

        local layer = safeNum(rec.layer or rec.layerID or rec.phase or hintLayer)
        if layer then layer = floor(layer) end
        local faction = normalizeFaction(rec.faction or rec.side or hintFaction, buffKey)

        local remain
        local readyFlag = (rec.ready == true or rec.available == true or safeStr(rec.status) == "ready")
        if readyFlag then
            remain = 0
        else
            local direct = safeNum(rec.remaining or rec.rem or rec.cooldownRemaining or rec.left or rec.cdRemaining or rec.cd)
            if direct then
                remain = max(0, direct)
            else
                local readyAt = safeNum(rec.readyAt or rec.nextAt or rec.expiresAt or rec.endTime)
                if readyAt and nowSec > 0 then
                    remain = max(0, readyAt - nowSec)
                else
                    local droppedAt = safeNum(rec.droppedAt or rec.lastDrop or rec.time or rec.ts or rec.t)
                    local cdDur = safeNum(rec.cooldown or rec.duration) or meta.defaultCD
                    if droppedAt and nowSec > 0 then
                        remain = max(0, (droppedAt + cdDur) - nowSec)
                    else
                        remain = 0
                    end
                end
            end
        end

        local item = {
            buff = buffKey,
            order = meta.order,
            faction = faction,
            layer = layer,
            remaining = floor(remain + 0.5),
            ready = (remain <= 0),
        }
        if not buffMatchesCapital(item, cityKey) then return end

        local key = buffKey .. ":" .. tostring(faction or "") .. ":" .. tostring(layer or 0)
        local prev = dedup[key]
        if not prev or item.remaining > prev.remaining then
            dedup[key] = item
        end
    end

    local function walk(node, hintBuff, hintLayer, hintFaction, depth)
        if type(node) ~= "table" or depth > 4 then return end
        if node.buff or node.remaining ~= nil or node.readyAt ~= nil or node.droppedAt ~= nil or node.ready ~= nil or node.status ~= nil then
            pushRecord(node, hintBuff, hintLayer, hintFaction)
            return
        end
        for k, v in pairs(node) do
            if type(v) == "table" then
                local nextBuff = hintBuff or (type(k) == "string" and normalizeBuffKey(k) or nil)
                local nextLayer = hintLayer or (type(k) == "number" and k or nil)
                local nextFaction = hintFaction or (type(k) == "string" and normalizeFaction(k, nil) or nil)
                walk(v, nextBuff, nextLayer, nextFaction, depth + 1)
            end
        end
    end

    if #raw > 0 then
        for i = 1, #raw do walk(raw[i], nil, nil, nil, 1) end
    else
        walk(raw, nil, nil, nil, 1)
    end

    for _, item in pairs(dedup) do
        out[#out + 1] = item
    end
    table.sort(out, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        local la, lb = a.layer or 0, b.layer or 0
        if la ~= lb then return la < lb end
        return tostring(a.faction or "") < tostring(b.faction or "")
    end)
    return out
end

function FlightMapWindow.FormatWorldBuffLines(cityKey)
    local timers = FlightMapWindow.CollectWorldBuffTimers(cityKey)
    if #timers == 0 then return nil end
    local ko = isKoLocale()
    local lines = {}
    for i = 1, #timers do
        local t = timers[i]
        local meta = BUFF_META[t.buff]
        local label = (ko and meta.ko or meta.en)
        if t.layer and t.layer > 0 then
            label = label .. (ko and string.format(" (위상 %d)", t.layer) or string.format(" (L%d)", t.layer))
        end
        local status = t.ready
            and (ko and "대기 완료" or "Ready")
            or (ko and (formatCooldownShort(t.remaining, true) .. " 남음") or (formatCooldownShort(t.remaining, false) .. " CD"))
        lines[#lines + 1] = {
            buff = t.buff,
            layer = t.layer,
            left = label,
            right = status,
            ready = t.ready,
            remaining = t.remaining,
        }
    end
    return {
        header = ko and "월드 버프 현황 (실시간)" or "Live World Buff Cooldowns",
        lines = lines,
    }
end

function FlightMapWindow.FormatWorldBuffSummary()
    local timers = FlightMapWindow.CollectWorldBuffTimers(nil)
    if #timers == 0 then return nil, nil end
    local ko = isKoLocale()
    local parts = {}
    local limit = min(2, #timers)
    for i = 1, limit do
        local t = timers[i]
        local meta = BUFF_META[t.buff]
        local shortBuff = (ko and meta.ko:match("^%S+") or meta.en:match("^%S+")) or t.buff
        local layerTag = (t.layer and t.layer > 0) and ("L" .. t.layer .. " ") or ""
        local cdTxt = t.ready and ("|cff56c896" .. (ko and "준비" or "Ready") .. "|r") or ("|cffffd83a" .. formatCooldownShort(t.remaining, ko) .. "|r")
        parts[#parts + 1] = layerTag .. shortBuff .. " " .. cdTxt
    end
    if #timers > limit then
        parts[#parts + 1] = "+" .. (#timers - limit)
    end
    local label = (ko and "월드 버프: " or "WB: ") .. table.concat(parts, " · ")
    return label, timers
end

ns.IdentifyCapitalCity = FlightMapWindow.IdentifyCapitalCity
ns.GetCapitalWorldBuffTimers = FlightMapWindow.CollectWorldBuffTimers
ns.FormatCapitalWorldBuffLines = FlightMapWindow.FormatWorldBuffLines

local flightMapArtProbe
function FlightMapWindow.readDefaultFlightArtwork()
    local boxWidth, headerBar = TAXI_MAP_WIDTH or 316, TAXI_MAP_HEIGHT or 352
    local file, leftPos, resolvedValue, rowEntry, buttonWidget
    local tmVal = _G.TaxiMap
    if tmVal and tmVal.GetTexture then
        file = tmVal:GetTexture()
        if tmVal.GetSize then
            local swVal, shVal = tmVal:GetSize()
            if swVal and swVal > 0 and shVal and shVal > 0 then boxWidth, headerBar = swVal, shVal end
        end
        if file and tmVal.GetTexCoord then
            local ulx, uly, _, _, _, _, lrx, lry = tmVal:GetTexCoord()
            if ulx and lrx then leftPos, resolvedValue, rowEntry, buttonWidget = ulx, uly, lrx, lry end
        end
    end
    if not file and SetTaxiMap then
        if not flightMapArtProbe then
            local containerFrame = CreateFrame("Frame", nil, UIParent)
            containerFrame:Hide()
            flightMapArtProbe = containerFrame:CreateTexture(nil, "BACKGROUND")
        end
        SetTaxiMap(flightMapArtProbe)
        file = flightMapArtProbe:GetTexture()
        if file and flightMapArtProbe.GetTexCoord then
            local ulx, uly, _, _, _, _, lrx, lry = flightMapArtProbe:GetTexCoord()
            leftPos,resolvedValue,rowEntry,buttonWidget = ulx,uly,lrx,lry
        end
    end
    local tile = { x0 = 0, y0 = 0, x1 = boxWidth, y1 = headerBar, u0 = leftPos or 0, u1 = rowEntry or 1, v0 = resolvedValue or 0, v1 = buttonWidget or 1 }
    if file then
        tile.file = file
    else
        return
    end
    return { w = boxWidth, h = headerBar, tiles = { tile } }
end

local function readMouse(f)
    local click = f.IsMouseClickEnabled and f:IsMouseClickEnabled()
    local motion = f.IsMouseMotionEnabled and f:IsMouseMotionEnabled()
    if click == nil or motion == nil then
        local on = f.IsMouseEnabled and f:IsMouseEnabled() or false
        click, motion = on, on
    end
    return click and true or false, motion and true or false
end

function FlightMapWindow.disableMouseTree(f, store)

    if not (f.IsProtected and f:IsProtected()) then

        local click, motion = readMouse(f)
        if click or motion then
            if not store.mouse[f] then store.mouse[f] = { click, motion } end
            f:EnableMouse(false)
        end
        if f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() then
            store.wheel[f] = true
            f:EnableMouseWheel(false)
        end
    end
    if f.GetChildren then
        for _, themeColor in ipairs({ f:GetChildren() }) do
            FlightMapWindow.disableMouseTree(themeColor, store)
        end
    end
end

function FlightMapWindow.maskDefaultFlightFrame(f)
    local saved = hidden[f]
    if not saved then
        saved = { mouse = {}, wheel = {}, alpha = preAlpha[f] or f:GetAlpha() }
        preAlpha[f] = nil
        hidden[f] = saved
    end
    f:SetAlpha(0)
    FlightMapWindow.disableMouseTree(f, saved)
end

function FlightMapWindow.suppressDefaultFlightFrames()
    for _, displayName in ipairs(BLIZZARD_FRAMES) do
        local f = _G[displayName]
        if f and f:IsShown() then FlightMapWindow.maskDefaultFlightFrame(f) end
    end
end

function FlightMapWindow.restoreDefaultFlightFrames()
    for f, saved in pairs(hidden) do
        for themeColor, state in pairs(saved.mouse) do
            if not (themeColor.IsProtected and themeColor:IsProtected()) then
                if themeColor.SetMouseClickEnabled and themeColor.SetMouseMotionEnabled and type(state) == "table" then
                    themeColor:SetMouseClickEnabled(state[1])
                    themeColor:SetMouseMotionEnabled(state[2])
                else
                    themeColor:EnableMouse(true)
                end
            end
        end
        for themeColor in pairs(saved.wheel or {}) do
            if not (themeColor.IsProtected and themeColor:IsProtected()) then themeColor:EnableMouseWheel(true) end
        end
        f:SetAlpha(saved.alpha)
        hidden[f] = nil
    end
    for f, opacityVal in pairs(preAlpha) do
        f:SetAlpha(opacityVal)
        preAlpha[f] = nil
    end
end

function FlightMapWindow.preMaskDefaultFlightFrame(f)
    if ns.DB and ns.DB.enabled then FlightMapWindow.maskDefaultFlightFrame(f) end
end

local remaskQueued = false
function FlightMapWindow.remaskSoon()
    if remaskQueued or not next(hidden) then return end
    remaskQueued = true
    C_Timer.After(0, function()
        remaskQueued = false
        for f, saved in pairs(hidden) do FlightMapWindow.disableMouseTree(f, saved) end
    end)
end

function FlightMapWindow.toView(nx, ny)
    return (nx * currentState.W - currentState.cx0) * currentState.s, (ny * currentState.H - currentState.cy0) * currentState.s
end

function FlightMapWindow.isElementCurrentlyVisible(node)

    if node.type == "DISTANT" and type(node.name) == "string" and node.name:lower():match("^%s*zzold") then return false end

    if node.placeholder then return false end
    return node.x and (node.type ~= "DISTANT" or ns.DB.showUnreachable)
end

function FlightMapWindow.hasFavorite(node)
    return node and ns.DB.favorites[node.name] == true
end

function FlightMapWindow.switchFavorite(node)
    if not node then return end
    ns.DB.favorites[node.name] = (not FlightMapWindow.hasFavorite(node)) or nil
end

function FlightMapWindow.matchesFilter(node)
    local priorityQueue = currentState.query
    if not priorityQueue or priorityQueue == "" then return true end
    local displayName = node.name or ""
    return displayName:lower():find(priorityQueue, 1, true) ~= nil or displayName:find(currentState.queryRaw or priorityQueue, 1, true) ~= nil
end

function FlightMapWindow.resolvePinBaseAlpha(node)
    if not FlightMapWindow.matchesFilter(node) then return 0.22 end
    return node.type == "DISTANT" and 0.8 or 1
end

function FlightMapWindow.calculateViewportCropBounds(W, H, nodes)
    if not ns.DB.crop or not nodes then return 0, 0, W, H end
    local huge = math.huge
    local minX, minY, maxX, maxY = huge, huge, -huge, -huge
    for _, nodeEntry in ipairs(nodes) do
        if FlightMapWindow.isElementCurrentlyVisible(nodeEntry) then
            local pxVal, pyVal = nodeEntry.x * W, nodeEntry.y * H
            minX, maxX = min(minX, pxVal), max(maxX, pxVal)
            minY, maxY = min(minY, pyVal), max(maxY, pyVal)
        end
    end
    if minX == huge then return 0, 0, W, H end
    local matchRef = max(W, H) * 0.05
    local mxVal = ns.DB.labels and (matchRef + 70) or matchRef
    local function fit(a, buttonWidget, minLen, total)
        if buttonWidget - a < minLen then
            local themeColor = (a + buttonWidget) / 2
            a, buttonWidget = themeColor - minLen / 2, themeColor + minLen / 2
        end
        if a < 0 then buttonWidget, a = buttonWidget - a, 0 end
        if buttonWidget > total then a, buttonWidget = a - (buttonWidget - total), total end
        if a < 0 then a = 0 end
        return a, buttonWidget
    end
    local x0Val, x1Val = fit(minX - mxVal, maxX + mxVal, W * (ns.DB.labels and 0.5 or 0.35), W)
    local y0Val, y1Val = fit(minY - matchRef, maxY + matchRef, H * 0.45, H)
    return x0Val, y0Val, x1Val, y1Val
end

function FlightMapWindow.styleLabel(lb, selected)
    if not lb then return end
    local kind = lb.node and lb.node.type
    local dimmed = hover.pin and not selected
    local filtered = lb.node and not FlightMapWindow.matchesFilter(lb.node)
    lb.frame:SetAlpha((filtered and not selected) and 0.22 or (dimmed and 0.48 or 1))
    if lb.leader then
        lb.leader:SetThickness(selected and 3 or 1)
        lb.leader:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], selected and 1 or (dimmed and 0.08 or 0.24))
    end
    for i = 1, (lb.dotCount or 0) do
        local d = lb.dots[i]
        d:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], selected and 1 or (dimmed and 0.15 or 0.55))
        d:SetSize(selected and 3 or 2, selected and 3 or 2)
    end
    lb.info:SetTextColor(selected and 1 or STYLE.textBody[1], selected and 0.98 or STYLE.textBody[2], selected and 1 or STYLE.textBody[3])
    if lb.region then lb.region:SetTextColor(selected and 0.90 or STYLE.textMuted[1], selected and 0.94 or STYLE.textMuted[2], selected and 1 or STYLE.textMuted[3]) end
    lb.accent:SetWidth(selected and 4 or 2)

    if labelOverlayLayer then lb.frame:SetFrameLevel(labelOverlayLayer:GetFrameLevel() + (selected and 40 or 1)) end
    if selected then
        lb.frame:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.98)
        lb.frame:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        lb.accent:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        lb.name:SetTextColor(1, 0.96, 0.80)
    else
        lb.frame:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], kind == "DISTANT" and 0.72 or 0.88)
        lb.frame:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], kind == "DISTANT" and 0.35 or 0.65)
        if kind == "CURRENT" then
            lb.accent:SetColorTexture(0.35, 0.86, 0.52, 0.95)
            lb.name:SetTextColor(0.55, 1, 0.65)
        elseif kind == "DISTANT" then
            lb.accent:SetColorTexture(STYLE.disabled[1], STYLE.disabled[2], STYLE.disabled[3], 0.60)
            lb.name:SetTextColor(STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
        else
            lb.accent:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.95)
            lb.name:SetTextColor(0.65, 0.82, 1.00)
        end
    end
end

function FlightMapWindow.dismissLines()
    for _, lnVal in ipairs(linePool) do lnVal.glow:Hide(); lnVal.core:Hide() end
    if hoverOverlayLayer and hoverOverlayLayer.sparks then
        for _, spark in ipairs(hoverOverlayLayer.sparks) do spark:Hide() end
    end
    hover.segments, hover.total = {}, 0
end

function FlightMapWindow.resetHover()
    local pinFrame = hover.pin
    hover.pin, hover.source = nil, nil
    if pinFrame then
        pinFrame.ring:Hide()
        pinFrame.glow:Hide()
        pinFrame.icon:ClearAllPoints()
        pinFrame.icon:SetPoint("CENTER")
        pinFrame.icon:SetSize(pinFrame.baseSize or PIN_SIZE, pinFrame.baseSize or PIN_SIZE)
    end
    for _,lb in ipairs(labelPool) do FlightMapWindow.styleLabel(lb,false) end
    for _,anchorTarget in ipairs(pinPool) do
        if anchorTarget.node then
            anchorTarget:SetAlpha(FlightMapWindow.resolvePinBaseAlpha(anchorTarget.node))
            if canvasViewport then anchorTarget:SetFrameLevel(canvasViewport:GetFrameLevel()+(anchorTarget.node.type=="CURRENT" and 8 or (anchorTarget.node.type=="DISTANT" and 5 or 6))) end
        end
    end
    FlightMapWindow.dismissLines()
    if syncListSelection then syncListSelection() end
    if hoverOverlayLayer then
        hoverOverlayLayer:SetScript("OnUpdate", nil)
        hoverOverlayLayer:Hide()
    end
    if GameTooltip and GameTooltip:GetOwner() == (pinFrame and pinFrame.tooltipOwner) then GameTooltip:Hide() end
end

function FlightMapWindow.acquireTrackerRowWidget(i)
    local lnVal = linePool[i]
    if not lnVal then
        if not hoverOverlayLayer.CreateLine then return end
        lnVal = { glow = hoverOverlayLayer:CreateLine(nil, "ARTWORK", nil, -1),
               core = hoverOverlayLayer:CreateLine(nil, "ARTWORK", nil, 0) }
        lnVal.glow:SetThickness(11)
        lnVal.glow:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.34)
        lnVal.core:SetThickness(3)
        lnVal.core:SetColorTexture(0.75, 0.88, 1.00, 1)
        linePool[i] = lnVal
    end
    return lnVal
end

function FlightMapWindow.renderRouteHopSegments(node)
    FlightMapWindow.dismissLines()
    if node.type ~= "REACHABLE" or not node.segs then return end
    local used = 0
    for _, seg in ipairs(node.segs) do
        local a, buttonWidget = currentState.bySlot[seg[1]], currentState.bySlot[seg[2]]
        if a and buttonWidget and a.x and buttonWidget.x then
            local x1Val, y1Val = FlightMapWindow.toView(a.x, a.y)
            local x2Val, y2Val = FlightMapWindow.toView(buttonWidget.x, buttonWidget.y)
            local length = sqrt((x2Val - x1Val)^2 + (y2Val - y1Val)^2)
            if length > 0.01 then
                used = used + 1
                hover.segments[used] = { x1=x1Val, y1=y1Val, x2=x2Val, y2=y2Val, length=length }
                hover.total = hover.total + length
                local lnVal = FlightMapWindow.acquireTrackerRowWidget(used)
                if lnVal then
                    for _, part in ipairs({lnVal.glow, lnVal.core}) do
                        part:SetStartPoint("TOPLEFT", canvasViewport, x1Val, -y1Val)
                        part:SetEndPoint("TOPLEFT", canvasViewport, x2Val, -y2Val)
                        part:Show()
                    end
                end
            end
        end
    end
end

function FlightMapWindow.resolveRoutePoint(distance)
    for _, seg in ipairs(hover.segments) do
        if distance <= seg.length then
            local unitRef = distance / seg.length
            return seg.x1 + (seg.x2-seg.x1)*unitRef, seg.y1 + (seg.y2-seg.y1)*unitRef
        end
        distance = distance - seg.length
    end
end

function FlightMapWindow.refreshHover(_, dt)
    local pinFrame = hover.pin
    if not (pinFrame and pinFrame.node and pinFrame:IsShown() and currentState.open) then FlightMapWindow.resetHover(); return end
    hover.elapsed = (hover.elapsed or 0) + min(dt or 0, 0.1)
    local resolvedValue = hover.elapsed
    local pulse = (math.sin(resolvedValue * 3.2) + 1) / 2
    local ringSize = (pinFrame.baseSize or PIN_SIZE) + 25 + pulse * 8
    pinFrame.ring:SetSize(ringSize, ringSize)
    pinFrame.ring:SetAlpha(0.88 + pulse * 0.12)
    pinFrame.glow:SetAlpha(0.25 + pulse * 0.15)
    if pinFrame.ring.SetRotation then pinFrame.ring:SetRotation(resolvedValue * 0.30) end
    local grow = 1 + 0.28 * min(1, resolvedValue / 0.14)
    pinFrame.icon:SetSize(pinFrame.baseSize * grow, pinFrame.baseSize * grow)
    for i, spark in ipairs(hoverOverlayLayer.sparks) do
        if hover.total > 0 then
            local distance = (resolvedValue * 110 + (i-1) * hover.total / 3) % hover.total
            local coordX, coordY = FlightMapWindow.resolveRoutePoint(distance)
            if coordX then
                spark:ClearAllPoints()
                spark:SetPoint("CENTER", canvasViewport, "TOPLEFT", coordX, -coordY)
                spark:SetAlpha(i == 1 and 0.95 or 0.65)
                spark:Show()
            else spark:Hide() end
        else spark:Hide() end
    end
end

function FlightMapWindow.pinOnenter(self)
    local pinFrame = self.pin or self
    local node = pinFrame.node
    if not (node and currentState.open and hoverOverlayLayer) then return end
    if TaxiNodeName and TaxiNodeName(node.slot) ~= node.name then FlightMapWindow.resetHover(); return end
    if node.type == "REACHABLE" then
        if ns.snap then enrichFlightNodesFromAPI(ns.snap) end
        node.cost = queryVerifiedFlightFare(node)
        if syncFareLabel then syncFareLabel(pinFrame) end
    end
    if hover.pin ~= pinFrame then
        FlightMapWindow.resetHover()
        hover.pin, hover.elapsed = pinFrame, 0
        for _,lb in ipairs(labelPool) do FlightMapWindow.styleLabel(lb,lb.pin==pinFrame) end
        for _,anchorTarget in ipairs(pinPool) do if anchorTarget.node then anchorTarget:SetAlpha(anchorTarget==pinFrame and 1 or min(0.5, FlightMapWindow.resolvePinBaseAlpha(anchorTarget.node))) end end
        pinFrame:SetFrameLevel(canvasViewport:GetFrameLevel()+12)
        local rowEntry, greenVal, buttonWidget = STYLE.accent[1], STYLE.accent[2], STYLE.accent[3]
        if node.type == "CURRENT" then rowEntry,greenVal,buttonWidget = 0.42,1,0.63
        elseif node.type ~= "REACHABLE" then rowEntry,greenVal,buttonWidget = 0.64,0.72,0.82 end
        pinFrame.ring:SetVertexColor(rowEntry,greenVal,buttonWidget)
        pinFrame.glow:SetVertexColor(rowEntry,greenVal,buttonWidget)
        pinFrame.ring:Show(); pinFrame.glow:Show()
        FlightMapWindow.renderRouteHopSegments(node)
        if syncListSelection then syncListSelection() end
        hoverOverlayLayer:SetScript("OnUpdate", FlightMapWindow.refreshHover)
        hoverOverlayLayer:Show()
        FlightMapWindow.refreshHover(hoverOverlayLayer, 0)
    end
    hover.source, pinFrame.tooltipOwner = self, self
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(node.name, STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    if node.type == "CURRENT" then
        GameTooltip:AddLine(L.CURRENT, 0.4, 1, 0.6)
    elseif node.type == "REACHABLE" then
        GameTooltip:AddLine(resolveFareText(node, 12), 1, 1, 1)
        if tooExpensive(node) then GameTooltip:AddLine(L.NO_MONEY, STYLE.warning[1], STYLE.warning[2], STYLE.warning[3]) end
        if hasRecent(node) then GameTooltip:AddLine(L.TT_RECENT, 0.55, 0.8, 1) end
        local sec, recorded, shared = estimateFlightDuration(node)
        if sec then
            if recorded then GameTooltip:AddLine(L.TT_TIME:format(composeTime(sec)) .. FlightMapWindow.sharedTimeMark(shared), 1, 1, 1)
            else
                GameTooltip:AddLine(L.TT_EST:format(composeTime(sec, true)), 0.86, 0.84, 0.75)
                GameTooltip:AddLine(L.TT_EST_NOTE, 0.6, 0.6, 0.6)
            end
        else
            GameTooltip:AddLine(L.TIME .. ": " .. L.TIME_UNKNOWN, 0.8, 0.8, 0.8)
            GameTooltip:AddLine(L.TT_EST_NOTE, 0.6, 0.6, 0.6)
        end
        if node.hops and node.hops > 1 then GameTooltip:AddLine(L.STOPS:format(node.hops - 1), 0.8, 0.8, 0.8) end
        GameTooltip:AddLine(L.CLICK, 0.4, 0.8, 1)
    else GameTooltip:AddLine(resolveFlightPathStatus(node), 0.6, 0.6, 0.6) end
    local cityKey = FlightMapWindow.IdentifyCapitalCity(node.name)
    if cityKey then
        local wb = FlightMapWindow.FormatWorldBuffLines(cityKey)
        if wb and #wb.lines > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(wb.header, 1.0, 0.84, 0.28)
            for i = 1, #wb.lines do
                local ln = wb.lines[i]
                if ln.ready then
                    GameTooltip:AddDoubleLine(ln.left, ln.right, 0.929, 0.957, 0.969, 0.35, 0.90, 0.45)
                else
                    GameTooltip:AddDoubleLine(ln.left, ln.right, 0.929, 0.957, 0.969, 1.0, 0.78, 0.35)
                end
            end
        end
    end
    GameTooltip:Show()
end

function FlightMapWindow.pinOnleave(self)
    if hover.source == self then FlightMapWindow.resetHover() end
end

local LABEL_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1, insets = {left=1, right=1, top=1, bottom=1},
}

local function createFlightMapButton(parent, boxWidth, headerBar, isAccent, onClick)
    local buttonWidget = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    buttonWidget:SetSize(boxWidth, headerBar)
    local formatLocalizedLabel = buttonWidget:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    formatLocalizedLabel:SetPoint("CENTER")
    if isAccent then
        formatLocalizedLabel:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    else
        formatLocalizedLabel:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
    end
    buttonWidget.label = formatLocalizedLabel
    if buttonWidget.SetBackdrop then
        buttonWidget:SetBackdrop(LABEL_BACKDROP)
        if ns.Skin then ns.Skin.Button(buttonWidget, isAccent and "green") end
    end
    local function applyNormalButtonLook()
        if ns.Skin or not buttonWidget.SetBackdropColor then return end
        if isAccent then
            buttonWidget:SetBackdropColor(STYLE.accent[1] * 0.22, STYLE.accent[2] * 0.22, STYLE.accent[3] * 0.22, 0.96)
            buttonWidget:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        else
            buttonWidget:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.96)
            buttonWidget:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
    end
    applyNormalButtonLook()
    buttonWidget.normalStyle = applyNormalButtonLook

    function buttonWidget:SetText(txt)
        formatLocalizedLabel:SetText(txt or "")
        ns.UIKit:FitFontString(formatLocalizedLabel, buttonWidget:GetWidth() - 8, 1)
    end
    function buttonWidget:GetText() return formatLocalizedLabel:GetText() end
    buttonWidget:HookScript("OnEnter", function()
        if not ns.Skin and buttonWidget.SetBackdropColor then
            buttonWidget:SetBackdropColor(0.18, 0.26, 0.34, 1)
            buttonWidget:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        end
    end)
    buttonWidget:HookScript("OnLeave", function()
        formatLocalizedLabel:SetPoint("CENTER", 0, 0)
        applyNormalButtonLook()
    end)
    buttonWidget:HookScript("OnMouseDown", function() formatLocalizedLabel:SetPoint("CENTER", 1, -1) end)
    buttonWidget:HookScript("OnMouseUp", function() formatLocalizedLabel:SetPoint("CENTER", 0, 0) end)
    if onClick then buttonWidget:SetScript("OnClick", onClick) end
    return buttonWidget
end

local flightConfirmDialog
function FlightMapWindow.canFly(node)
    return currentState.open and node and node.type == "REACHABLE" and TakeTaxiNode
        and (not TaxiNodeGetType or TaxiNodeGetType(node.slot)=="REACHABLE")
        and (not TaxiNodeName or TaxiNodeName(node.slot)==node.name)
end
function FlightMapWindow.confirmDetails(node,fare)
    local sec,recorded,shared=estimateFlightDuration(node)
    return node.name .. "\n\n" .. resolveCoinText(fare,12) .. "   " .. L.TIME .. " "
        .. (sec and (composeTime(sec,not recorded) .. FlightMapWindow.sharedTimeMark(recorded and shared)) or L.TIME_UNKNOWN)
end
function FlightMapWindow.presentFlightConfirm(node)
    if not flightConfirmDialog then
        local f=CreateFrame("Frame","BayzUIFlightMapConfirm",UIParent,BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(380,212);f:SetPoint("CENTER",UIParent,"CENTER",0,0)
        f:SetClampedToScreen(true);f:SetMovable(true);f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart",f.StartMoving);f:SetScript("OnDragStop",f.StopMovingOrSizing)
        ns.UIKit:ElevateModal(f, 250);f:EnableMouse(true)
        f:SetBackdrop(BACKDROP)
        f:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.98)
        f:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        if ns.Skin then ns.Skin.Window(f) end
        if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"BayzUIFlightMapConfirm") end

        local topAccent=f:CreateTexture(nil,"ARTWORK",nil,3)
        topAccent:SetPoint("TOPLEFT",1,-1);topAccent:SetPoint("TOPRIGHT",-1,-1);topAccent:SetHeight(2)
        topAccent:SetColorTexture(STYLE.accent[1],STYLE.accent[2],STYLE.accent[3],0.95)

        local headerBg=f:CreateTexture(nil,"BACKGROUND",nil,-4)
        headerBg:SetPoint("TOPLEFT",1,-1);headerBg:SetPoint("TOPRIGHT",-1,-1);headerBg:SetHeight(34)
        headerBg:SetColorTexture(STYLE.bgSecondary[1],STYLE.bgSecondary[2],STYLE.bgSecondary[3],0.96)

        local headerLine=f:CreateTexture(nil,"ARTWORK",nil,2)
        headerLine:SetPoint("TOPLEFT",headerBg,"BOTTOMLEFT",0,0);headerLine:SetPoint("TOPRIGHT",headerBg,"BOTTOMRIGHT",0,0)
        headerLine:SetHeight(2);headerLine:SetColorTexture(STYLE.accent[1],STYLE.accent[2],STYLE.accent[3],1)

        f.title=f:CreateFontString(nil,"OVERLAY","GameFontNormal")
        f.title:SetPoint("LEFT",headerBg,"LEFT",12,0);f.title:SetJustifyH("LEFT");f.title:SetText(L.CONFIRM_TITLE)
        f.title:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])

        if ns.Skin and ns.Skin.Header then ns.Skin.Header(f,headerLine,headerBg) end

        local closeBtn=CreateFrame("Button",nil,f,BackdropTemplateMixin and "BackdropTemplate" or nil)
        closeBtn:SetSize(22,22);closeBtn:SetPoint("RIGHT",headerBg,"RIGHT",-6,0)
        closeBtn.label=closeBtn:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        closeBtn.label:SetPoint("CENTER",0,0);closeBtn.label:SetJustifyH("CENTER")
        closeBtn.label:SetText("×");closeBtn.label:SetTextColor(1,1,1)
        if ns.Skin then ns.Skin.Button(closeBtn,"red") end
        local look=rawget(_G,"BayzUILook")
        if type(look)=="table" and type(look.ControlIcon)=="function" then
            pcall(look.ControlIcon,closeBtn,"close",12,closeBtn.label,true)
        end
        closeBtn:HookScript("OnEnter",function(self) self.label:SetTextColor(1,1,1) end)
        closeBtn:HookScript("OnLeave",function(self) self.label:SetTextColor(1,0.96,0.95) end)
        closeBtn:SetScript("OnClick",function() f:Hide() end)
        f.closeBtn=closeBtn
        f.title:SetPoint("RIGHT",closeBtn,"LEFT",-8,0)

        f.details=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        f.details:SetPoint("TOP",f,"TOP",0,-52);f.details:SetWidth(346)
        f.notice=f:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        f.notice:SetPoint("BOTTOM",f,"BOTTOM",0,52);f.notice:SetWidth(346)
        f.notice:SetTextColor(STYLE.warning[1], STYLE.warning[2], STYLE.warning[3])
        f.accept=createFlightMapButton(f, 120, 26, true)
        f.accept:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",50,16);f.accept:SetText(L.CONFIRM_FLY)
        f.cancel=createFlightMapButton(f, 120, 26, false, function() f:Hide() end)
        f.cancel:SetPoint("BOTTOMRIGHT",f,"BOTTOMRIGHT",-50,16);f.cancel:SetText(L.CONFIRM_CANCEL)
        f.accept:SetScript("OnClick",function()
            local request=f.request
            if not request then return end
            if not FlightMapWindow.canFly(request.node) or currentState.generation~=request.generation or ns.snap~=request.snapshot then f:Hide();return end
            if ns.snap then enrichFlightNodesFromAPI(ns.snap) end
            local fare=queryVerifiedFlightFare(request.node)
            if fare~=request.fare then
                request.fare=fare;f.details:SetText(FlightMapWindow.confirmDetails(request.node,fare));f.notice:SetText(L.CONFIRM_CHANGED)
                return
            end
            f:Hide();TakeTaxiNode(request.node.slot)
        end)
        f:SetScript("OnHide",function() f.request=nil end)
        if ns.GamePad and ns.GamePad.RegisterWindow then
            pcall(ns.GamePad.RegisterWindow, f, { close = function() f:Hide() end })
        end
        flightConfirmDialog=f
    end
    flightConfirmDialog.title:SetText(L.CONFIRM_TITLE)
    flightConfirmDialog.accept:SetText(L.CONFIRM_FLY)
    flightConfirmDialog.cancel:SetText(L.CONFIRM_CANCEL)
    if ns.snap then enrichFlightNodesFromAPI(ns.snap) end
    local fare=queryVerifiedFlightFare(node)
    flightConfirmDialog.request={node=node,fare=fare,generation=currentState.generation,snapshot=ns.snap}
    flightConfirmDialog.details:SetText(FlightMapWindow.confirmDetails(node,fare));flightConfirmDialog.notice:SetText("")
    ns.UIKit:ElevateModal(flightConfirmDialog, 250);flightConfirmDialog:Show();if flightConfirmDialog.Raise then flightConfirmDialog:Raise() end
end
function FlightMapWindow.pinOnclick(self)
    local node = (self.pin or self).node
    if FlightMapWindow.canFly(node) then
        if ns.DB and ns.DB.confirmFlight then FlightMapWindow.presentFlightConfirm(node) else TakeTaxiNode(node.slot) end
    end
end

function FlightMapWindow.buildPin()
    local buttonWidget = CreateFrame("Button", nil, canvasViewport)
    buttonWidget:SetSize(PIN_SIZE, PIN_SIZE)
    buttonWidget.icon = buttonWidget:CreateTexture(nil, "ARTWORK")
    buttonWidget.icon:SetPoint("CENTER")
    buttonWidget.icon:SetSize(PIN_SIZE, PIN_SIZE)
    buttonWidget.baseSize = PIN_SIZE
    buttonWidget.glow = buttonWidget:CreateTexture(nil, "BACKGROUND")
    buttonWidget.glow:SetTexture(GLOW_FILE)
    buttonWidget.glow:SetBlendMode("ADD")
    buttonWidget.glow:SetPoint("CENTER")
    buttonWidget.glow:SetSize(52, 52)
    buttonWidget.glow:Hide()
    buttonWidget.ring = buttonWidget:CreateTexture(nil, "OVERLAY")
    if buttonWidget.ring:SetTexture(RING_FILE) == false then buttonWidget.ring:SetTexture(GLOW_FILE) end
    buttonWidget.ring:SetBlendMode("ADD")
    buttonWidget.ring:SetPoint("CENTER")
    buttonWidget.ring:SetSize(43, 43)
    buttonWidget.ring:Hide()

    buttonWidget.pick = buttonWidget:CreateTexture(nil, "BACKGROUND", nil, 1)
    if buttonWidget.pick:SetTexture(RING_FILE) == false then buttonWidget.pick:SetTexture(GLOW_FILE) end
    buttonWidget.pick:SetBlendMode("ADD")
    buttonWidget.pick:SetVertexColor(0.294, 0.784, 0.910)
    buttonWidget.pick:SetPoint("CENTER")
    buttonWidget.pick:SetSize(40, 40)
    buttonWidget.pick:Hide()
    local hlVal = buttonWidget:CreateTexture(nil, "HIGHLIGHT")
    if hlVal:SetTexture(GLOW_FILE) == false then hlVal:SetTexture("Interface\\TaxiFrame\\UI-Taxi-Icon-Highlight") end
    hlVal:SetBlendMode("ADD")
    hlVal:SetPoint("CENTER")
    buttonWidget.hl = hlVal
    buttonWidget:RegisterForClicks("LeftButtonUp")
    buttonWidget:SetScript("OnClick", FlightMapWindow.pinOnclick)
    buttonWidget:SetScript("OnEnter", FlightMapWindow.pinOnenter)
    buttonWidget:SetScript("OnLeave", FlightMapWindow.pinOnleave)
    buttonWidget:SetScript("OnHide", function(self)
        if hover.pin == self then FlightMapWindow.resetHover() end
    end)
    return buttonWidget
end

function FlightMapWindow.assignPinIcon(pinFrame, kind)
    if pinFrame.icon:SetTexture(ICON_FILE[kind] or ICON_FILE.REACHABLE) ~= false then return end
    if pinFrame.icon:SetTexture(ICON_FALLBACK[kind] or ICON_FALLBACK.REACHABLE) ~= false then return end
    local themeColor = ICON_COLOR[kind] or ICON_COLOR.REACHABLE
    pinFrame.icon:SetColorTexture(themeColor[1], themeColor[2], themeColor[3], 1)
end

function FlightMapWindow.buildLabel()
    local lb = {}
    lb.frame = CreateFrame("Button", nil, labelOverlayLayer, BackdropTemplateMixin and "BackdropTemplate" or nil)
    lb.frame:SetBackdrop(LABEL_BACKDROP)
    lb.frame:RegisterForClicks("LeftButtonUp")
    lb.frame:SetScript("OnEnter", FlightMapWindow.pinOnenter)
    lb.frame:SetScript("OnLeave", FlightMapWindow.pinOnleave)
    lb.frame:SetScript("OnClick", function(self, ...)
        if Extras and Extras.editMode then return end
        return FlightMapWindow.pinOnclick(self, ...)
    end)

    lb.frame:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not (Extras and Extras.editMode and Extras.BeginDrag) then return end
        local key = lb.layoutKey or (Extras.FlightLabelKey and Extras.FlightLabelKey(lb.node, currentState.art and currentState.art.mapID))
        if not (key and lb.layoutX) then return end
        local w, h = self:GetSize()
        local function centerOf(x, y, bw, bh)
            local base = math.min(lb.baseW or bw, bw)
            if lb.pinX and x + bw / 2 < lb.pinX then return x + bw - base / 2, y + bh / 2 end
            return x + base / 2, y + bh / 2
        end
        Extras.BeginDrag(lb.layoutX, lb.layoutY, w or 0, h or 0, key, function(x, y)
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", labelOverlayLayer, "TOPLEFT", x, -y)
        end, centerOf)
    end)
    lb.frame:SetScript("OnHide", FlightMapWindow.pinOnleave)
    lb.accent = lb.frame:CreateTexture(nil, "ARTWORK")
    lb.accent:SetPoint("TOPLEFT", 1, -1)
    lb.accent:SetPoint("BOTTOMLEFT", 1, 1)
    lb.accent:SetWidth(2)
    lb.name = lb.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lb.name:SetJustifyH("LEFT")
    lb.name:SetShadowOffset(1, -1)
    lb.region = lb.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lb.region:SetJustifyH("LEFT")
    lb.region:SetTextColor(0.57, 0.62, 0.68)
    lb.region:SetShadowOffset(1, -1)
    lb.info = lb.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lb.info:SetJustifyH("LEFT")
    lb.info:SetTextColor(0.85, 0.86, 0.88)
    lb.info:SetShadowOffset(1, -1)
    if labelOverlayLayer.CreateLine then
        lb.leader = labelOverlayLayer:CreateLine(nil, "ARTWORK")
        lb.leader:SetThickness(1)
        lb.leader:Hide()
    end
    return lb
end

function FlightMapWindow.dismissLabel(lb)
    lb.frame:Hide()
    lb.info:Hide()
    lb.region:Hide()
    if lb.leader then lb.leader:Hide() end
    for i = 1, #(lb.dots or {}) do lb.dots[i]:Hide() end
    lb.dotCount = 0
    if lb.pin then lb.pin.label = nil end
    lb.pin, lb.node, lb.frame.pin = nil, nil, nil
end

function FlightMapWindow.resolveDestinationInfo(node, size)
    if node.type == "CURRENT" then return L.CURRENT end
    if node.type ~= "REACHABLE" then return resolveFlightPathStatus(node) end
    local sec, recorded = estimateFlightDuration(node)
    local time = sec and composeTime(sec, not recorded) or L.TIME_UNKNOWN
    return resolveFareText(node, size) .. "   " .. L.TIME .. " " .. time
end

syncFareLabel = function(pinFrame)
    local lb = pinFrame.label
    if not lb or not lb.node or lb.compact then return end
    lb.info:SetText(FlightMapWindow.resolveDestinationInfo(lb.node, lb.fontSize or ns.DB.labelSize or 12))
end

function FlightMapWindow.splitDestinationName(displayName)
    displayName = displayName or "?"
    local destination, region = displayName:match("^(.-)%s*%((.-)%)%s*$")
    if not destination then destination, region = displayName:match("^([^,]+),%s*(.+)$") end
    if not destination then destination, region = displayName:match("^(.-)%s*·%s*(.+)$") end
    return destination or displayName, region or ""
end

function FlightMapWindow.resolveRectOverlap(ax,ay,aw,ah,bx,by,bw,bh)
    local boxWidth,headerBar=min(ax+aw,bx+bw)-max(ax,bx),min(ay+ah,by+bh)-max(ay,by)
    return boxWidth>0 and headerBar>0 and boxWidth*headerBar or 0
end

function FlightMapWindow.layoutNonOverlappingLabels(shown)
    for _,lb in ipairs(labelPool) do FlightMapWindow.dismissLabel(lb) end
    if not ns.DB.labels then return end
    local vwVal,vhVal=canvasViewport:GetSize()
    local order={}
    for _,item in ipairs(shown) do order[#order+1]=item end
    table.sort(order,function(a,buttonWidget)
        if a.py~=buttonWidget.py then return a.py<buttonWidget.py end
        return a.node.slot<buttonWidget.node.slot
    end)
    local size=ns.DB.labelSize or 12
    while size>8 and #shown*(size*16+16)*(size*3+10)>vwVal*vhVal*.55 do size=size-1 end

    local previewSize=size
    local nPreview=(not currentState.preview) and currentState.art and Extras and Extras.PreviewLabelCount
        and Extras.PreviewLabelCount(currentState.art.mapID) or nil
    if nPreview and nPreview>#shown then
        previewSize=ns.DB.labelSize or 12
        while previewSize>8 and nPreview*(previewSize*16+16)*(previewSize*3+10)>vwVal*vhVal*.55 do previewSize=previewSize-1 end
    end

    local compact=ns.DB.labelCompact~=false
    local keepOut={}
    for i,other in ipairs(shown) do
        local radius=other.r+(compact and 5 or 14)
        keepOut[i]={other.px-radius,other.py-radius,other.px+radius,other.py+radius}
    end
    local nKeep=#keepOut
    local placed={}
    for i,item in ipairs(order) do
        local lb=labelPool[i]
        if not lb then lb=FlightMapWindow.buildLabel();labelPool[i]=lb end
        local node=item.node
        lb.pin,lb.node,lb.frame.pin=item.pin,node,item.pin
        lb.fontSize=size;item.pin.label=lb
        assignFontSize(lb.name,size);assignFontSize(lb.region,max(8,size-2));assignFontSize(lb.info,size)
        local destination,region=FlightMapWindow.splitDestinationName(node.name)
        if FlightMapWindow.hasFavorite(node) then destination=STAR_INLINE..destination end
        if compact then

            local extra=""
            if node.type=="CURRENT" then
                extra="  |cff8cffa6"..L.CURRENT.."|r"
            end

            lb.name:SetWidth(0);lb.name:SetText(destination)
            if previewSize~=size then assignFontSize(lb.name,previewSize) end
            item.baseW=lb.name:GetStringWidth()+12
            if previewSize~=size then assignFontSize(lb.name,size) end
            lb.name:SetText(destination..extra);lb.region:SetText("");lb.info:SetText("")
        else
            lb.name:SetText(destination);lb.region:SetText(region);lb.info:SetText(FlightMapWindow.resolveDestinationInfo(node,size))
        end
        lb.compact=compact
        for _,labelRegion in ipairs({lb.name,lb.region,lb.info}) do labelRegion:SetWidth(0) end
        local boxWidth=min(max(lb.name:GetStringWidth(),lb.region:GetStringWidth(),lb.info:GetStringWidth())+(compact and 12 or 16),vwVal*.42)
        local headerBar=compact and (size+8) or (size*3+10)
        local pxVal,pyVal,rowEntry=item.px,item.py,item.r+(compact and 5 or 16)
        local maxX,maxY=max(0,vwVal-boxWidth),max(0,vhVal-headerBar)
        local bestX,bestY,bestScore,bestOverlap
        local function consider(coordX,coordY)
            if coordX<0 then coordX=0 elseif coordX>maxX then coordX=maxX end
            if coordY<0 then coordY=0 elseif coordY>maxY then coordY=maxY end
            local exVal=pxVal<coordX and coordX or (pxVal>coordX+boxWidth and coordX+boxWidth or pxVal)
            local eyVal=pyVal<coordY and coordY or (pyVal>coordY+headerBar and coordY+headerBar or pyVal)
            local dxVal,dyVal=exVal-pxVal,eyVal-pyVal
            local score=dxVal*dxVal+dyVal*dyVal*1.3
            if (pxVal<vwVal/2 and coordX+boxWidth<pxVal) or (pxVal>=vwVal/2 and coordX>pxVal) then score=score+80 end
            if bestScore and score>=bestScore then return end

            local x2Val,y2Val=coordX+boxWidth,coordY+headerBar
            for entryKey=1,nKeep do
                local priorityQueue=keepOut[entryKey]
                if coordX<priorityQueue[3] and x2Val>priorityQueue[1] and coordY<priorityQueue[4] and y2Val>priorityQueue[2] then return end
            end
            local overlap=0
            for entryKey=1,#placed do
                local anchorTarget=placed[entryKey]
                overlap=overlap+FlightMapWindow.resolveRectOverlap(coordX-2,coordY-2,boxWidth+4,headerBar+4,anchorTarget[1],anchorTarget[2],anchorTarget[3],anchorTarget[4])
            end
            score=score+250*overlap
            if not bestScore or score<bestScore then bestX,bestY,bestScore,bestOverlap=coordX,coordY,score,overlap end
        end

        if compact then

            item.lb,item.w,item.h=lb,boxWidth,headerBar
            bestX=nil;bestScore=0;bestOverlap=0
        end
        for _,dyVal in ipairs(compact and {} or {0,-headerBar-4,headerBar+4,-2*(headerBar+4),2*(headerBar+4)}) do
            consider(pxVal+rowEntry,pyVal-headerBar/2+dyVal);consider(pxVal-rowEntry-boxWidth,pyVal-headerBar/2+dyVal)
        end
        if not compact then consider(pxVal-boxWidth/2,pyVal-rowEntry-headerBar);consider(pxVal-boxWidth/2,pyVal+rowEntry) end

        if not compact and (not bestX or bestOverlap>0) then
            local x0Val,x1Val=max(0,pxVal-boxWidth-200),min(maxX,pxVal+200)
            local y0Val,y1Val=max(0,pyVal-headerBar-160),min(maxY,pyVal+160)
            for coordY=y0Val,y1Val,12 do
                for coordX=x0Val,x1Val,16 do consider(coordX,coordY) end
            end
        end

        if not compact and (not bestX or bestOverlap>0) then

            local gx0,gx1,gy0,gy1=0,maxX,0,maxY
            if bestScore then
                local rxVal,ryVal=sqrt(bestScore),sqrt(bestScore/1.3)
                gx0=max(0,floor((pxVal-boxWidth-rxVal)/16)*16);gx1=min(maxX,pxVal+rxVal)
                gy0=max(0,floor((pyVal-headerBar-ryVal)/12)*12);gy1=min(maxY,pyVal+ryVal)
            end
            for coordY=gy0,gy1,12 do
                for coordX=gx0,gx1,16 do consider(coordX,coordY) end
                consider(maxX,coordY)
            end
            for coordX=gx0,gx1,16 do consider(coordX,maxY) end
        end
        if bestX then
            placed[#placed+1]={bestX,bestY,boxWidth,headerBar}
            lb.layoutX,lb.layoutY=bestX,bestY
            lb.frame:ClearAllPoints();lb.frame:SetPoint("TOPLEFT",labelOverlayLayer,"TOPLEFT",bestX,-bestY)
            lb.frame:SetSize(boxWidth,headerBar);lb.frame:SetFrameLevel(labelOverlayLayer:GetFrameLevel()+1)
            for _,labelRegion in ipairs({lb.name,lb.region,lb.info}) do
                labelRegion:SetWidth(boxWidth-16)
                if labelRegion.SetWordWrap then labelRegion:SetWordWrap(false) end
                if labelRegion.SetMaxLines then labelRegion:SetMaxLines(1) end
                labelRegion:ClearAllPoints()
            end
            if compact then
                lb.name:SetWidth(boxWidth-10)
                lb.name:SetPoint("LEFT",lb.frame,"LEFT",7,0)
            else
                lb.name:SetJustifyH("LEFT")
                lb.name:SetPoint("TOPLEFT",lb.frame,"TOPLEFT",8,-4)
                lb.region:SetPoint("TOPLEFT",lb.frame,"TOPLEFT",8,-(size+6))
                lb.info:SetPoint("TOPLEFT",lb.frame,"TOPLEFT",8,-(size*2+7))
            end
            if lb.leader then
                local exVal,eyVal=min(max(pxVal,bestX),bestX+boxWidth),min(max(pyVal,bestY),bestY+headerBar)
                local dxVal,dyVal=exVal-pxVal,eyVal-pyVal
                local distance=sqrt(dxVal*dxVal+dyVal*dyVal)

                if distance>0 and (not compact or distance>item.r+12) then
                    lb.leader:SetStartPoint("TOPLEFT",canvasViewport,pxVal+dxVal*(item.r+3)/distance,-(pyVal+dyVal*(item.r+3)/distance))
                    lb.leader:SetEndPoint("TOPLEFT",canvasViewport,exVal,-eyVal);lb.leader:Show()
                end
            end
            FlightMapWindow.styleLabel(lb,false)
            lb.region:SetShown(not compact);lb.info:SetShown(not compact);lb.frame:Show()
        elseif not compact then

            FlightMapWindow.dismissLabel(lb)
        end
    end
    if compact then FlightMapWindow.placeCallouts(order,vwVal,vhVal) end
end

local DOT_GAP = 5
local CURVE_STEPS = 12
local function dot(lb, i)
    lb.dots = lb.dots or {}
    local d = lb.dots[i]
    if not d then
        d = labelOverlayLayer:CreateTexture(nil, "ARTWORK")
        lb.dots[i] = d
    end
    return d
end

local function curvePoints(item, steps)
    local s = item.side == "left" and -1 or 1
    local x3 = item.side == "left" and (item.lx + item.w) or item.lx
    local y3 = item.ly + item.h / 2
    local dx, dy = x3 - item.px, y3 - item.py
    local dist = sqrt(dx * dx + dy * dy)
    if dist < 1 then dist = 1 end
    local x0, y0 = item.px + dx / dist * (item.r + 2), item.py + dy / dist * (item.r + 2)
    local k = abs(x3 - x0)
    local c1x, c1y = x0 + s * k * 0.55, y0 + (y3 - y0) * 0.55
    local c2x, c2y = x3 - s * k * 0.35, y3
    local pts = {}
    for i = 0, steps do
        local t = i / steps
        local u = 1 - t
        local a, b2, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
        pts[#pts + 1] = { a * x0 + b2 * c1x + c * c2x + d * x3, a * y0 + b2 * c1y + c * c2y + d * y3 }
    end
    return pts
end

local function segCross(p1, p2, p3, p4)
    local function o(a, b2, c) return (b2[1] - a[1]) * (c[2] - a[2]) - (b2[2] - a[2]) * (c[1] - a[1]) end
    return o(p1, p2, p3) * o(p1, p2, p4) < 0 and o(p3, p4, p1) * o(p3, p4, p2) < 0
end

local function curvesCross(a, c)
    local A, C = curvePoints(a, CURVE_STEPS), curvePoints(c, CURVE_STEPS)
    for i = 1, CURVE_STEPS do
        for j = 1, CURVE_STEPS do
            if segCross(A[i], A[i + 1], C[j], C[j + 1]) then return true end
        end
    end
    return false
end

local function untangle(col)
    for _ = 1, 60 do
        local changed = false
        for i = 1, #col do
            for j = i + 1, #col do
                local a, c = col[i], col[j]
                if curvesCross(a, c) then
                    a.ly, c.ly = c.ly, a.ly
                    changed = true
                end
            end
        end
        if not changed then return end
    end
end

local function drawDots(lb, item)
    local pts = curvePoints(item, 40)
    local n, carry = 0, 0
    for i = 1, #pts - 1 do
        local x1, y1, x2, y2 = pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2]
        local dx, dy = x2 - x1, y2 - y1
        local len = sqrt(dx * dx + dy * dy)
        local pos = DOT_GAP - carry
        while pos <= len do
            n = n + 1
            local d = dot(lb, n)
            d:ClearAllPoints()
            d:SetPoint("CENTER", canvasViewport, "TOPLEFT", x1 + dx * pos / len, -(y1 + dy * pos / len))
            d:Show()
            pos = pos + DOT_GAP
        end
        carry = len - (pos - DOT_GAP)
    end
    for i = n + 1, #(lb.dots or {}) do lb.dots[i]:Hide() end
    lb.dotCount = n
end

function FlightMapWindow.placeCallouts(order, vwVal, vhVal)
    if #order == 0 then return end
    local minX, maxX = math.huge, -math.huge
    for _, item in ipairs(order) do
        minX = min(minX, item.px - item.r); maxX = max(maxX, item.px + item.r)
    end
    local midX = (minX + maxX) / 2
    local GAP_X, GAP_Y, EDGE = 18, 3, 4
    local columns = { left = {}, right = {} }
    for _, item in ipairs(order) do
        if item.lb then
            item.side = item.px < midX and "left" or "right"
            local col = columns[item.side]
            col[#col + 1] = item
        end
    end
    for side, col in pairs(columns) do
        table.sort(col, function(a, c) return a.py < c.py end)

        local y = EDGE
        for _, item in ipairs(col) do
            item.ly = max(y, item.py - item.h / 2)
            y = item.ly + item.h + GAP_Y
        end

        local limit = vhVal - EDGE
        for i = #col, 1, -1 do
            local item = col[i]
            if item.ly + item.h > limit then item.ly = limit - item.h end
            limit = item.ly - GAP_Y
        end
        local function placeX()
        for _, item in ipairs(col) do
            local w = item.w

            local bandMin, bandMax = math.huge, -math.huge
            for _, other in ipairs(order) do
                if other.py + other.r + 30 >= item.ly and other.py - other.r - 30 <= item.ly + item.h then
                    bandMin = min(bandMin, other.px - other.r)
                    bandMax = max(bandMax, other.px + other.r)
                end
            end
            if bandMin == math.huge then bandMin, bandMax = minX, maxX end

            local art = currentState.art
            if Extras and Extras.LandSpan and art and art.mapID and currentState.s then
                local s, cx0, cy0 = currentState.s, currentState.cx0 or 0, currentState.cy0 or 0
                local ok, l, r = pcall(Extras.LandSpan, art.mapID, (item.ly - 4) / s + cy0, (item.ly + item.h + 4) / s + cy0)
                if ok and l then
                    bandMin = min(bandMin, (l - cx0) * s)
                    bandMax = max(bandMax, (r - cx0) * s)
                end
            end
            local x
            if side == "left" then
                x = bandMin - GAP_X - w
            else
                x = bandMax + GAP_X
            end
            item.lx = max(EDGE, min(vwVal - w - EDGE, x))
            item.ly = max(EDGE, min(vhVal - item.h - EDGE, item.ly))
        end
        end
        placeX()
        untangle(col)
        placeX()

        local art = currentState.art
        local view = art and art.mapID and Extras and Extras.SavedSpotView and {
            mapID = art.mapID, s = currentState.s, cx0 = currentState.cx0, cy0 = currentState.cy0, W = currentState.W, H = currentState.H,
        }
        for _, item in ipairs(col) do
            item.key = view and item.lb and Extras.FlightLabelKey(item.lb.node, view.mapID) or nil
            local sx, sy
            if item.key then sx, sy = Extras.SavedSpotView(view, item.key) end
            if sx then

                local bw = math.min(item.baseW or item.w, item.w)
                if sx < item.px then
                    item.lx = sx + bw / 2 - item.w
                    item.side = "left"
                else
                    item.lx = sx - bw / 2
                    item.side = "right"
                end
                item.ly = sy - item.h / 2
            end
        end
        for _, item in ipairs(col) do
            local side = item.side or side
            local lb, w, h, x, y0 = item.lb, item.w, item.h, item.lx, item.ly
            lb.layoutKey = item.key
            lb.layoutX, lb.layoutY = x, y0
            lb.pinX, lb.baseW = item.px, item.baseW
            lb.frame:ClearAllPoints(); lb.frame:SetPoint("TOPLEFT", labelOverlayLayer, "TOPLEFT", x, -y0)
            lb.frame:SetSize(w, h); lb.frame:SetFrameLevel(labelOverlayLayer:GetFrameLevel() + 1)
            for _, labelRegion in ipairs({ lb.name, lb.region, lb.info }) do
                labelRegion:ClearAllPoints()
                if labelRegion.SetWordWrap then labelRegion:SetWordWrap(false) end
            end
            lb.name:SetWidth(w - 10)
            lb.name:SetJustifyH(side == "left" and "RIGHT" or "LEFT")
            lb.name:SetPoint(side == "left" and "RIGHT" or "LEFT", lb.frame, side == "left" and "RIGHT" or "LEFT", side == "left" and -7 or 7, 0)
            if lb.leader then lb.leader:Hide() end
            drawDots(lb, item)
            FlightMapWindow.styleLabel(lb, false)
            lb.region:Hide(); lb.info:Hide(); lb.frame:Show()
        end
    end
end

local renderFlightMapCanvas
local paintQueued = false
function FlightMapWindow.scheduleRender()
    if paintQueued then return end
    paintQueued = true
    C_Timer.After(0, function()
        paintQueued = false
        if mainWindowFrame and mainWindowFrame:IsShown() and currentState.nodes then renderFlightMapCanvas() end
    end)
end

local ROW_H, LIST_HEAD_H = 34, 76
local listRows, listItems, listOffset = {}, {}, 0

local function countRecordedFlightTimes()
    local n = 0
    local db = ns.DB
    if type(db) == "table" and type(db.times) == "table" then
        for _, v in pairs(db.times) do
            if resolveFiniteNumber(v) and v > 0 then n = n + 1 end
        end
    end
    return n
end

function FlightMapWindow.countRecordedFlightTimes()
    return countRecordedFlightTimes()
end

function FlightMapWindow.sortValue(node, key)
    if key == "time" then return (estimateFlightDuration(node)) end
    if key == "fare" then return resolveFiniteNumber(node.cost) and node.cost or nil end
end

function FlightMapWindow.compileSortedDestinationList()
    local itemEntries = {}
    for _, node in ipairs(currentState.nodes or {}) do
        if node.type ~= "CURRENT" and FlightMapWindow.isElementCurrentlyVisible(node) and FlightMapWindow.matchesFilter(node)
            and (not favOnly or FlightMapWindow.hasFavorite(node)) then
            itemEntries[#itemEntries + 1] = node
        end
    end
    local key = ns.DB.listSort
    local function radioOptionGroup(nodeEntry)
        if hasRecent(nodeEntry) and nodeEntry.type == "REACHABLE" then return 0 end
        if FlightMapWindow.hasFavorite(nodeEntry) then return 1 end
        return nodeEntry.type == "REACHABLE" and 2 or 3
    end
    table.sort(itemEntries, function(a, buttonWidget)
        local gaVal, gbVal = radioOptionGroup(a), radioOptionGroup(buttonWidget)
        if gaVal ~= gbVal then return gaVal < gbVal end
        if key ~= "name" then
            local vaVal, vbVal = FlightMapWindow.sortValue(a, key), FlightMapWindow.sortValue(buttonWidget, key)
            if vaVal and vbVal and vaVal ~= vbVal then return vaVal < vbVal end
            if vaVal and not vbVal then return true end
            if vbVal and not vaVal then return false end
        end
        if a.name ~= buttonWidget.name then return a.name < buttonWidget.name end
        return a.slot < buttonWidget.slot
    end)
    return itemEntries
end

function FlightMapWindow.visibleRowCount()
    if not destinationListPanel then return 0 end
    return max(1, floor((destinationListPanel:GetHeight() - LIST_HEAD_H - 6) / ROW_H))
end

function FlightMapWindow.rowOnenter(self)
    if self.node and self.pin then FlightMapWindow.pinOnenter(self) end
end
function FlightMapWindow.rowOnleave(self) FlightMapWindow.pinOnleave(self) end
function FlightMapWindow.rowOnclick(self) if self.pin then FlightMapWindow.pinOnclick(self) end end

function FlightMapWindow.starOnclick(self)
    local rowWidget = self:GetParent()
    if not rowWidget.node then return end
    FlightMapWindow.switchFavorite(rowWidget.node)
    if renderFlightMapCanvas then renderFlightMapCanvas() end
end
function FlightMapWindow.starOnenter(self)
    local rowWidget = self:GetParent()
    if not rowWidget.node then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(FlightMapWindow.hasFavorite(rowWidget.node) and L.FAV_REMOVE or L.FAV_ADD, 1, 0.82, 0)
    GameTooltip:Show()
end
function FlightMapWindow.starOnleave(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

function FlightMapWindow.buildRow(parent)
    local rowWidget = CreateFrame("Button", nil, parent)
    rowWidget:SetHeight(ROW_H)
    rowWidget:RegisterForClicks("LeftButtonUp")
    rowWidget.bg = rowWidget:CreateTexture(nil, "BACKGROUND")
    rowWidget.bg:SetAllPoints()
    rowWidget.bg:SetColorTexture(1, 1, 1, 0.03)
    rowWidget.sel = rowWidget:CreateTexture(nil, "BORDER")
    rowWidget.sel:SetAllPoints()
    rowWidget.sel:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.20)
    rowWidget.sel:Hide()
    local hlVal = rowWidget:CreateTexture(nil, "HIGHLIGHT")
    hlVal:SetAllPoints()
    hlVal:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.12)
    rowWidget.star = CreateFrame("Button", nil, rowWidget)
    rowWidget.star:SetSize(16, 16)
    rowWidget.star:SetPoint("LEFT", rowWidget, "LEFT", 4, 0)
    rowWidget.star.icon = rowWidget.star:CreateTexture(nil, "ARTWORK")
    rowWidget.star.icon:SetAllPoints()
    rowWidget.star:SetScript("OnClick", FlightMapWindow.starOnclick)
    rowWidget.star:SetScript("OnEnter", FlightMapWindow.starOnenter)
    rowWidget.star:SetScript("OnLeave", FlightMapWindow.starOnleave)
    rowWidget.name = rowWidget:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rowWidget.name:SetPoint("TOPLEFT", rowWidget, "TOPLEFT", 24, -4)
    rowWidget.name:SetJustifyH("LEFT")
    rowWidget.time = rowWidget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rowWidget.time:SetPoint("TOPRIGHT", rowWidget, "TOPRIGHT", -6, -5)
    rowWidget.time:SetJustifyH("RIGHT")
    rowWidget.region = rowWidget:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    rowWidget.region:SetPoint("BOTTOMLEFT", rowWidget, "BOTTOMLEFT", 24, 4)
    rowWidget.region:SetJustifyH("LEFT")
    rowWidget.fare = rowWidget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rowWidget.fare:SetPoint("BOTTOMRIGHT", rowWidget, "BOTTOMRIGHT", -6, 4)
    rowWidget.fare:SetJustifyH("RIGHT")
    for _, labelRegion in ipairs({ rowWidget.name, rowWidget.time, rowWidget.region, rowWidget.fare }) do
        if labelRegion.SetWordWrap then labelRegion:SetWordWrap(false) end
    end
    rowWidget:SetScript("OnEnter", FlightMapWindow.rowOnenter)
    rowWidget:SetScript("OnLeave", FlightMapWindow.rowOnleave)
    rowWidget:SetScript("OnClick", FlightMapWindow.rowOnclick)
    rowWidget:SetScript("OnHide", FlightMapWindow.rowOnleave)
    return rowWidget
end

function FlightMapWindow.fillRow(rowWidget, node)
    rowWidget.node, rowWidget.pin = node, currentState.pinByNode and currentState.pinByNode[node]
    local destination, region = FlightMapWindow.splitDestinationName(node.name)
    rowWidget.name:SetText(destination)
    if hasRecent(node) then
        region = "|cff85B9FF" .. L.RECENT .. "|r" .. (region ~= "" and (" · " .. region) or "")
    end
    rowWidget.region:SetText(region)
    rowWidget.star.icon:SetTexture(FlightMapWindow.hasFavorite(node) and STAR_ON_FILE or STAR_OFF_FILE)
    rowWidget.star.icon:SetAlpha(FlightMapWindow.hasFavorite(node) and 1 or 0.45)
    if node.type == "REACHABLE" then
        local sec, recorded, shared = estimateFlightDuration(node)
        rowWidget.name:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
        rowWidget.time:SetText(sec and (composeTime(sec, not recorded) .. FlightMapWindow.sharedTimeMark(recorded and shared)) or L.TIME_UNKNOWN)
        rowWidget.time:SetTextColor(recorded and 1 or STYLE.textMuted[1], recorded and 0.94 or STYLE.textMuted[2], recorded and 0.72 or STYLE.textMuted[3])
        rowWidget.fare:SetText(resolveFareText(node, 11))
    else
        rowWidget.name:SetTextColor(STYLE.disabled[1], STYLE.disabled[2], STYLE.disabled[3])
        rowWidget.time:SetText("")
        rowWidget.fare:SetText(resolveFlightPathStatus(node))
        rowWidget.fare:SetTextColor(STYLE.disabled[1], STYLE.disabled[2], STYLE.disabled[3])
    end
    if node.type == "REACHABLE" then rowWidget.fare:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3]) end
    local textW = LIST_W - 24 - 8
    rowWidget.name:SetWidth(max(40, textW - (rowWidget.time:GetStringWidth() or 0) - 6))
    rowWidget.region:SetWidth(max(40, textW - (rowWidget.fare:GetStringWidth() or 0) - 6))
    rowWidget.sel:SetShown((hover.pin ~= nil and hover.pin == rowWidget.pin) or (currentState.picked ~= nil and currentState.picked == node))
end

paintList = function()
    if not destinationListPanel then return end
    if not (ns.DB.showList and currentState.nodes) then destinationListPanel:Hide(); return end
    listItems = FlightMapWindow.compileSortedDestinationList()
    local visible = FlightMapWindow.visibleRowCount()
    local maxOffset = max(0, #listItems - visible)
    listOffset = min(max(0, listOffset), maxOffset)
    for i = 1, visible do
        local rowWidget = listRows[i]
        if not rowWidget then
            rowWidget = FlightMapWindow.buildRow(destinationListPanel)
            listRows[i] = rowWidget
        end
        rowWidget:ClearAllPoints()
        rowWidget:SetPoint("TOPLEFT", destinationListPanel, "TOPLEFT", 4, -(LIST_HEAD_H + (i - 1) * ROW_H))
        rowWidget:SetPoint("TOPRIGHT", destinationListPanel, "TOPRIGHT", maxOffset > 0 and -11 or -6, -(LIST_HEAD_H + (i - 1) * ROW_H))
        local node = listItems[listOffset + i]
        if node then
            FlightMapWindow.fillRow(rowWidget, node)
            rowWidget.bg:SetAlpha((listOffset + i) % 2 == 0 and 1 or 0)
            rowWidget:Show()
        else
            rowWidget.node, rowWidget.pin = nil, nil
            rowWidget:Hide()
        end
    end
    for i = visible + 1, #listRows do listRows[i]:Hide() end
    destinationListPanel.empty:SetText(favOnly and (isKoLocale() and "즐겨찾기 지점이 없어요" or "No favorites yet") or L.LIST_EMPTY)
    destinationListPanel.empty:SetShown(#listItems == 0)
    if destinationListPanel.favOnlyBtn then
        local fb = destinationListPanel.favOnlyBtn
        fb.label:SetText(isKoLocale() and (favOnly and "★ 즐겨찾기만 (켬)" or "☆ 즐겨찾기만") or (favOnly and "★ Favorites Only" or "☆ Favorites Only"))
        if ns.Skin and ns.Skin.Select then ns.Skin.Select(fb, favOnly) end
        if fb.SetBackdropColor then
            if favOnly then
                fb:SetBackdropColor(0.24, 0.19, 0.06, 0.96)
                fb:SetBackdropBorderColor(1.0, 0.82, 0.24, 1.0)
            else
                fb:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.92)
                fb:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
            end
        end
        fb.label:SetTextColor(favOnly and 1.0 or STYLE.textMuted[1], favOnly and 0.88 or STYLE.textMuted[2], favOnly and 0.42 or STYLE.textMuted[3])
    end
    if destinationListPanel.search and destinationListPanel.search.hint then
        destinationListPanel.search.hint:SetText(L.LIST_SEARCH)
    end
    if destinationListPanel.scrollBar then destinationListPanel.scrollBar:Sync() end
    for key, tabWidget in pairs(destinationListPanel.tabs) do
        tabWidget.text:SetText(L["SORT_" .. key:upper()])
        ns.UIKit:FitFontString(tabWidget.text, tabWidget:GetWidth() - 8, 1)
        local active = (key == ns.DB.listSort)
        if ns.Skin then ns.Skin.Select(tabWidget, active) end
        if tabWidget.SetBackdropColor then
            if active then
                tabWidget:SetBackdropColor(STYLE.accent[1] * 0.25, STYLE.accent[2] * 0.25, STYLE.accent[3] * 0.25, 0.96)
                tabWidget:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
            else
                tabWidget:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.92)
                tabWidget:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
            end
        end
        tabWidget.text:SetTextColor(
            active and STYLE.accent[1] or STYLE.textMuted[1],
            active and STYLE.accent[2] or STYLE.textMuted[2],
            active and STYLE.accent[3] or STYLE.textMuted[3]
        )
    end
    destinationListPanel:Show()
end

syncListSelection = function()
    for _, rowWidget in ipairs(listRows) do
        if rowWidget:IsShown() then
            rowWidget.sel:SetShown((hover.pin ~= nil and hover.pin == rowWidget.pin)
                or (currentState.picked ~= nil and currentState.picked == rowWidget.node))
        end
    end
end

function FlightMapWindow.pickNode(node)
    if not (node and currentState.nodes) then return end
    currentState.picked = node
    for _, anchorTarget in ipairs(pinPool) do
        if anchorTarget.pick then anchorTarget.pick:SetShown(anchorTarget.node ~= nil and anchorTarget.node == node) end
    end
    if destinationListPanel and ns.DB.showList then
        for index, item in ipairs(listItems) do
            if item == node then
                local visible = FlightMapWindow.visibleRowCount()
                if index <= listOffset or index > listOffset + visible then
                    listOffset = max(0, index - floor(visible / 2))
                end
                break
            end
        end
        paintList()
    end
    syncListSelection()
    if syncKpiStrip then syncKpiStrip() end
end

function FlightMapWindow.commitFilterStyle()
    for _, anchorTarget in ipairs(pinPool) do
        if anchorTarget.node and anchorTarget:IsShown() then anchorTarget:SetAlpha(FlightMapWindow.resolvePinBaseAlpha(anchorTarget.node)) end
    end
    for _, lb in ipairs(labelPool) do
        if lb.node then FlightMapWindow.styleLabel(lb, false) end
    end
end

function FlightMapWindow.assignQuery(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    currentState.queryRaw = text ~= "" and text or nil
    currentState.query = currentState.queryRaw and currentState.queryRaw:lower() or nil
    listOffset = 0
    FlightMapWindow.resetHover()
    FlightMapWindow.commitFilterStyle()
    paintList()
end

function FlightMapWindow.flyToFirstResult()
    for _, node in ipairs(listItems) do
        if node.type == "REACHABLE" then
            local pinFrame = currentState.pinByNode and currentState.pinByNode[node]
            if pinFrame then FlightMapWindow.pinOnclick(pinFrame) end
            return
        end
    end
end

function FlightMapWindow.buildList()
    local anchorTarget = CreateFrame("Frame", "BayzUIFlightMapList", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    anchorTarget:SetWidth(LIST_W)
    if anchorTarget.SetBackdrop then
        anchorTarget:SetBackdrop(LABEL_BACKDROP)
        anchorTarget:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.94)
        anchorTarget:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.85)
        if ns.Skin then ns.Skin.Card(anchorTarget) end
    end
    anchorTarget:EnableMouseWheel(true)
    anchorTarget:SetScript("OnMouseWheel", function(_, delta)
        listOffset = listOffset - delta * 3
        paintList()
    end)

    local search = CreateFrame("EditBox", "BayzUIFlightMapSearch", anchorTarget, BackdropTemplateMixin and "BackdropTemplate" or nil)
    search:SetSize(LIST_W - 16, 20)
    search:SetPoint("TOPLEFT", anchorTarget, "TOPLEFT", 8, -6)
    search:SetFontObject(ChatFontNormal)
    search:SetTextInsets(6, 6, 0, 0)
    search:SetAutoFocus(false)
    if search.SetBackdrop then
        search:SetBackdrop(LABEL_BACKDROP)
        search:SetBackdropColor(0.047, 0.067, 0.086, 0.96)
        search:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Input(search) end
    end
    local focusParts = {}
    local function addFocusEdge(p1, p2, horiz)
        local t = search:CreateTexture(nil, "OVERLAY", nil, 2)
        t:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.95)
        t:SetPoint(p1, search, p1, 0, 0)
        t:SetPoint(p2, search, p2, 0, 0)
        if horiz then t:SetHeight(1) else t:SetWidth(1) end
        t:Hide()
        focusParts[#focusParts + 1] = t
    end
    addFocusEdge("TOPLEFT", "TOPRIGHT", true)
    addFocusEdge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    addFocusEdge("TOPLEFT", "BOTTOMLEFT", false)
    addFocusEdge("TOPRIGHT", "BOTTOMRIGHT", false)
    local focusGlow = search:CreateTexture(nil, "BORDER", nil, 2)
    focusGlow:SetPoint("TOPLEFT", search, "TOPLEFT", 1, -1)
    focusGlow:SetPoint("BOTTOMRIGHT", search, "BOTTOMRIGHT", -1, 1)
    focusGlow:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.08)
    focusGlow:Hide()
    focusParts[#focusParts + 1] = focusGlow
    search.focusBorder = focusParts
    local function setSearchFocused(on)
        for _, t in ipairs(focusParts) do t:SetShown(on) end
    end

    if search.SetMaxLetters then search:SetMaxLetters(40) end
    local hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", search, "LEFT", 6, 0)
    hint:SetText(L.LIST_SEARCH)
    search.hint = hint
    search:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        self.hint:SetShown(text == "" and not self:HasFocus())
        FlightMapWindow.assignQuery(text)
    end)
    search:SetScript("OnEditFocusGained", function(self)
        self.hint:Hide()
        setSearchFocused(true)
        if not ns.Skin and self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        end
    end)
    search:SetScript("OnEditFocusLost", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
        setSearchFocused(false)
        if not ns.Skin and self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
    end)
    search:SetScript("OnEscapePressed", function(self)
        if (self:GetText() or "") ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    search:SetScript("OnEnterPressed", function(self)
        local text = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        self:ClearFocus()

        if text == "" then return end
        if text ~= currentState.queryRaw then FlightMapWindow.assignQuery(text) end
        FlightMapWindow.flyToFirstResult()
    end)
    anchorTarget.search = search

    anchorTarget.tabs = {}
    local tabW = floor((LIST_W - 16) / 3)
    for i, key in ipairs({ "name", "time", "fare" }) do
        local tabWidget = CreateFrame("Button", nil, anchorTarget, BackdropTemplateMixin and "BackdropTemplate" or nil)
        tabWidget:SetSize(tabW - 2, 20)
        tabWidget:SetPoint("TOPLEFT", anchorTarget, "TOPLEFT", 8 + (i - 1) * tabW, -30)
        if tabWidget.SetBackdrop then
            tabWidget:SetBackdrop(LABEL_BACKDROP)
            tabWidget:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.92)
            tabWidget:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
        tabWidget.text = tabWidget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tabWidget.text:SetPoint("CENTER")
        tabWidget.text:SetText(L["SORT_" .. key:upper()])
        ns.UIKit:FitFontString(tabWidget.text, tabW - 10, 1)
        tabWidget.key = key
        tabWidget:SetScript("OnEnter", function(self)
            if self.SetBackdropBorderColor then
                self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
            end
        end)
        tabWidget:SetScript("OnLeave", function(self)
            local active = (self.key == ns.DB.listSort)
            if self.SetBackdropBorderColor then
                if active then
                    self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
                else
                    self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
                end
            end
        end)
        tabWidget:SetScript("OnClick", function(self)
            ns.DB.listSort = self.key
            listOffset = 0
            paintList()
        end)
        anchorTarget.tabs[key] = tabWidget
    end

    local favOnlyBtn = CreateFrame("Button", "BayzUIFlightMapFavOnlyBtn", anchorTarget, BackdropTemplateMixin and "BackdropTemplate" or nil)
    favOnlyBtn:SetSize(LIST_W - 16, 19)
    favOnlyBtn:SetPoint("TOPLEFT", anchorTarget, "TOPLEFT", 8, -53)
    if favOnlyBtn.SetBackdrop then
        favOnlyBtn:SetBackdrop(LABEL_BACKDROP)
        favOnlyBtn:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.92)
        favOnlyBtn:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
    end
    favOnlyBtn.label = favOnlyBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    favOnlyBtn.label:SetPoint("CENTER", 0, 0)
    favOnlyBtn.label:SetText(isKoLocale() and "☆ 즐겨찾기만" or "☆ Favorites Only")
    favOnlyBtn.label:SetTextColor(STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
    ns.UIKit:FitFontString(favOnlyBtn.label, LIST_W - 26, 1)
    favOnlyBtn:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1.0, 0.84, 0.28, 1) end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(isKoLocale() and "즐겨찾기만 보기" or "Favorites Only", 1.0, 0.84, 0.28)
            GameTooltip:AddLine(isKoLocale()
                and "즐겨찾기(★)로 등록한 비행 지점만 골라 봅니다. 목록 각 행의 ☆ 클릭으로 추가·해제합니다."
                or "Show only favorited flight points. Click ☆ on any row to toggle favorites.",
                0.92, 0.95, 0.98, true)
            GameTooltip:Show()
        end
    end)
    favOnlyBtn:SetScript("OnLeave", function(self)
        paintList()
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    favOnlyBtn:SetScript("OnClick", function()
        favOnly = not favOnly
        listOffset = 0
        paintList()
    end)
    anchorTarget.favOnlyBtn = favOnlyBtn

    anchorTarget.empty = anchorTarget:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    anchorTarget.empty:SetPoint("TOP", anchorTarget, "TOP", 0, -(LIST_HEAD_H + 20))
    anchorTarget.empty:SetText(L.LIST_EMPTY)
    anchorTarget.empty:Hide()
    if ns.GamePad and ns.GamePad.AttachRowListBar then
        anchorTarget.scrollBar = ns.GamePad.AttachRowListBar(anchorTarget, {
            topOffset = -LIST_HEAD_H, bottomOffset = 6, rightOffset = -2, color = STYLE.accent,
            getState = function() return listOffset, FlightMapWindow.visibleRowCount(), #listItems end,
            setOffset = function(v) listOffset = v; paintList() end,
        })
    end
    anchorTarget:Hide()
    destinationListPanel = anchorTarget
end

function FlightMapWindow.commitAlpha()
    if not mainWindowFrame then return end
    local a = (ns.DB and resolveFiniteNumber(ns.DB.alpha)) and max(0.3, min(1.0, ns.DB.alpha)) or 1.0
    -- Keep frame alpha at 1.0 so text, pins, labels and icons stay legible at any opacity
    mainWindowFrame:SetAlpha(1)
    local skinned = ns.Skin and type(ns.Skin.WindowAlpha) == "function" and ns.Skin.WindowAlpha(mainWindowFrame, a)
    if not skinned and mainWindowFrame.SetBackdropColor then
        mainWindowFrame:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.96 * a)
    end
    if destinationListPanel then
        destinationListPanel:SetAlpha(1)
        if destinationListPanel.__bzSkinCard and destinationListPanel.__bzSkinCard.SetAlpha then
            destinationListPanel.__bzSkinCard:SetAlpha(a)
        elseif destinationListPanel.SetBackdropColor then
            destinationListPanel:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.94 * a)
        end
    end
    if mainWindowFrame.canvasBackdropTex and mainWindowFrame.canvasBackdropTex.SetAlpha then
        mainWindowFrame.canvasBackdropTex:SetAlpha(a)
    end
end

function FlightMapWindow.renderMapExtras(art, shown, vwVal, vhVal)
    if not Extras then return end
    if not (art and art.kind == "world" and art.mapID) then Extras.Clear(); return end
    local pins, labels = {}, {}
    for _, item in ipairs(shown) do pins[#pins + 1] = { px = item.px, py = item.py, r = item.r } end
    for _, lb in ipairs(labelPool) do
        if lb.node and lb.frame:IsShown() and lb.layoutX then
            local w, h = lb.frame:GetSize()
            labels[#labels + 1] = { lb.layoutX, lb.layoutY, w or 0, h or 0 }
        end
    end
    local isCallOk, errorText = pcall(Extras.Render, {
        canvas = canvasViewport, mapID = art.mapID,
        s = currentState.s, cx0 = currentState.cx0, cy0 = currentState.cy0, W = currentState.W, H = currentState.H,
        vw = vwVal, vh = vhVal, nodes = currentState.nodes, pins = pins, labels = labels,
        fontSize = ns.DB.labelSize or 12,
        isVisible = FlightMapWindow.isElementCurrentlyVisible,
        isBusy = function() return hover.pin ~= nil end,
        onPick = FlightMapWindow.pickNode,
    })

    if not isCallOk then
        Extras.Clear()
        printAddonChatMessage(tostring(errorText))
    end
end

renderFlightMapCanvas = function()
    local art, nodes = currentState.art, currentState.nodes
    if not art or not nodes then return end
    FlightMapWindow.resetHover()
    local W, H = art.w, art.h
    local x0Val, y0Val, x1Val, y1Val = FlightMapWindow.calculateViewportCropBounds(W, H, nodes)

    local wc = art.kind == "world" and not ns.DB.crop and type(ns.WORLD_CROP) == "table" and ns.WORLD_CROP[art.mapID]
    if type(wc) == "table" and type(wc[1]) == "number" and type(wc[2]) == "number" and wc[2] > wc[1] then
        x0Val, x1Val = max(0, wc[1]), min(W, wc[2])
    end
    local cwVal, chVal = x1Val - x0Val, y1Val - y0Val
    local uwVal, uhVal = UIParent:GetWidth(), UIParent:GetHeight()
    local listW = (ns.DB.showList and destinationListPanel) and (LIST_W + LIST_GAP) or 0
    local activeTrip = ns.SmartRouter and ns.SmartRouter.GetActiveTrip and ns.SmartRouter.GetActiveTrip() or nil
    local topOffset = TITLE_H + KPI_H + (activeTrip and BANNER_H or 0)
    local maxHeight=uhVal*.95-topOffset-FOOT_H
    local stateFlag=(uhVal*.78*ns.DB.scale)/chVal
    stateFlag=min(stateFlag,(uwVal*.92-2*PAD-listW)/cwVal,maxHeight/chVal)
    currentState.s,currentState.cx0,currentState.cy0,currentState.W,currentState.H=stateFlag,x0Val,y0Val,W,H
    local vwVal,vhVal=cwVal*stateFlag,chVal*stateFlag
    local mainW=max(vwVal+2*PAD+listW,MIN_WIDTH)
    local mapX=PAD+((mainW-2*PAD-listW)-vwVal)/2
    canvasViewport:ClearAllPoints();canvasViewport:SetPoint("TOPLEFT",mainWindowFrame,"TOPLEFT",mapX,-topOffset)
    canvasViewport:SetSize(vwVal,vhVal)
    labelOverlayLayer:ClearAllPoints();labelOverlayLayer:SetPoint("TOPLEFT",canvasViewport,"TOPLEFT",0,0)
    labelOverlayLayer:SetSize(vwVal,vhVal)
    if mainWindowFrame:IsShown() and (mainWindowFrame:GetWidth() ~= mainW or mainWindowFrame:GetHeight() ~= (vhVal + topOffset + FOOT_H)) then
        if ns.GamePad and ns.GamePad.AnchorTopLeft then ns.GamePad.AnchorTopLeft(mainWindowFrame) end
    end
    mainWindowFrame:SetSize(mainW,vhVal+topOffset+FOOT_H);mainWindowFrame:SetScale(1)
    if mainWindowFrame:IsShown() and FlightMapWindow.persistPosition then FlightMapWindow.persistPosition() end
    if mainWindowFrame.hintText then mainWindowFrame.hintText:SetText(L.HINT) end
    if mainWindowFrame.SyncWorldBuffBadge then mainWindowFrame.SyncWorldBuffBadge() end
    if syncFooterLayout then syncFooterLayout() end
    if syncKpiStrip then syncKpiStrip() end
    if destinationListPanel then
        destinationListPanel:ClearAllPoints()
        destinationListPanel:SetPoint("TOPRIGHT",mainWindowFrame,"TOPRIGHT",-PAD,-topOffset)
        destinationListPanel:SetHeight(vhVal)
    end
    FlightMapWindow.commitAlpha()

    for _, resolvedValue in ipairs(tilePool) do resolvedValue:Hide() end
    local used = 0
    for _, tile in ipairs(art.tiles) do
        local ix0, iy0 = max(tile.x0, x0Val), max(tile.y0, y0Val)
        local ix1, iy1 = min(tile.x1, x1Val, W), min(tile.y1, y1Val, H)
        if ix1 > ix0 and iy1 > iy0 then
            used = used + 1
            local textureRegion = tilePool[used]
            if not textureRegion then
                textureRegion = canvasViewport:CreateTexture(nil, "BACKGROUND", nil, 1)
                tilePool[used] = textureRegion
            end
            if tile.taxi then SetTaxiMap(textureRegion) else textureRegion:SetTexture(tile.file) end
            local twVal, thVal = tile.x1 - tile.x0, tile.y1 - tile.y0
            local duVal, dvVal = tile.u1 - tile.u0, tile.v1 - tile.v0
            textureRegion:SetTexCoord(
                tile.u0 + duVal * (ix0 - tile.x0) / twVal, tile.u0 + duVal * (ix1 - tile.x0) / twVal,
                tile.v0 + dvVal * (iy0 - tile.y0) / thVal, tile.v0 + dvVal * (iy1 - tile.y0) / thVal)
            textureRegion:ClearAllPoints()
            textureRegion:SetPoint("TOPLEFT", canvasViewport, "TOPLEFT", (ix0 - x0Val) * stateFlag, -(iy0 - y0Val) * stateFlag)
            textureRegion:SetSize((ix1 - ix0) * stateFlag, (iy1 - iy0) * stateFlag)
            textureRegion:Show()
        end
    end

    for _, anchorTarget in ipairs(pinPool) do anchorTarget:Hide(); anchorTarget.node = nil end
    currentState.pinByNode, currentState.currentPin = {}, nil
    local shown = {}
    local entryKey = 0
    local baseLevel = canvasViewport:GetFrameLevel()
    labelOverlayLayer:SetFrameLevel(baseLevel + 3)
    hoverOverlayLayer:SetFrameLevel(baseLevel + 2)
    for _, node in ipairs(nodes) do
        if FlightMapWindow.isElementCurrentlyVisible(node) then
            entryKey = entryKey + 1
            local pinFrame = pinPool[entryKey]
            if not pinFrame then
                pinFrame = FlightMapWindow.buildPin()
                pinPool[entryKey] = pinFrame
            end
            pinFrame.node = node
            local size = (node.type == "CURRENT") and PIN_SIZE_CURRENT or PIN_SIZE
            pinFrame:SetSize(size, size)
            pinFrame.baseSize = size
            pinFrame.icon:SetSize(size, size)
            pinFrame.hl:SetSize(size * 1.9, size * 1.9)
            FlightMapWindow.assignPinIcon(pinFrame, node.type)
            local distant = (node.type == "DISTANT")
            pinFrame:SetAlpha(FlightMapWindow.resolvePinBaseAlpha(node))
            pinFrame:SetFrameLevel(baseLevel + ((node.type == "CURRENT") and 8 or (distant and 5 or 6)))
            local pxVal, pyVal = FlightMapWindow.toView(node.x, node.y)
            pinFrame:ClearAllPoints()
            pinFrame:SetPoint("CENTER", canvasViewport, "TOPLEFT", pxVal, -pyVal)
            pinFrame:Show()
            if pinFrame.pick then pinFrame.pick:SetShown(currentState.picked == node) end
            currentState.pinByNode[node] = pinFrame
            if node.type == "CURRENT" then currentState.currentPin = pinFrame end
            shown[#shown + 1] = { pin = pinFrame, node = node, px = pxVal, py = pyVal, r = size / 2 }
        end
    end
    FlightMapWindow.layoutNonOverlappingLabels(shown)
    FlightMapWindow.renderMapExtras(art, shown, vwVal, vhVal)
    FlightMapWindow.dismissLines()
    paintList()
    if locationPulseFrame then locationPulseFrame:Place() end
    FlightMapWindow.syncSmartTripHighlight()
end

function FlightMapWindow.persistPosition()
    local anchorTarget, _, relativePoint, coordX, coordY = mainWindowFrame:GetPoint(1)
    if anchorTarget then ns.DB.point = { anchorTarget, relativePoint, coordX, coordY } end
end

function FlightMapWindow.commitPosition()
    mainWindowFrame:ClearAllPoints()
    local anchorPoint = ns.DB.point
    if type(anchorPoint) == "table" and anchorPoint[1] then
        mainWindowFrame:SetPoint(anchorPoint[1], UIParent, anchorPoint[2] or anchorPoint[1], anchorPoint[3] or 0, anchorPoint[4] or 0)
    else
        mainWindowFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local PREVIEW_MAPS = { ek = 1415, eastern = 1415, ["동부"] = 1415, kal = 1414, kalimdor = 1414, ["칼림도어"] = 1414 }

local PREVIEW_ESC_NAME = "BayzUIFlightMapFrame"
local function setPreviewEscape(on)
    if type(UISpecialFrames) ~= "table" then return end
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == PREVIEW_ESC_NAME then table.remove(UISpecialFrames, i) end
    end
    if on then tinsert(UISpecialFrames, PREVIEW_ESC_NAME) end
end

function FlightMapWindow.openPreview(which)
    local mapID = PREVIEW_MAPS[(which or ""):lower()] or tonumber(which) or 1414
    if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return false end
    if currentState.open and not currentState.preview then return false end
    local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
    if not ok or type(list) ~= "table" then return false end
    local s = { bySlot = {}, list = {}, mapID = mapID, flightMapID = mapID, preview = true }
    for _, info in ipairs(list) do
        local pos = type(info) == "table" and info.position
        local x, y
        if type(pos) == "table" then
            if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
        end
        if type(info.name) == "string" and x and y then
            local slot = #s.list + 1
            local rec = { slot = slot, type = "DISTANT", tx = x, ty = y, name = info.name,
                nodeID = (type(info.nodeID) == "number" and info.nodeID > 0) and info.nodeID or nil }
            s.bySlot[slot] = rec
            s.list[slot] = rec
        end
    end
    if #s.list == 0 then return false end
    ns.snap = s
    currentState.open, currentState.preview = true, true
    FlightMapWindow.openMainWindow()
    setPreviewEscape(true)
    return mainWindowFrame ~= nil and mainWindowFrame:IsShown()
end

function FlightMapWindow.dismissAll()
    if currentState.preview then
        currentState.open, currentState.preview = false, nil
        FlightMapWindow.closeActiveWindow()
        return
    end
    if CloseTaxiMap then CloseTaxiMap() end
    local tfVal = _G.TaxiFrame

    -- 전투 중에는 HideUIPanel이 막힌다. 게임 창은 위의 CloseTaxiMap으로 닫힌다.
    if tfVal and tfVal:IsShown() and HideUIPanel and not (InCombatLockdown and InCombatLockdown())
        and not (ns.GamePad and ns.GamePad.IsActive()) then HideUIPanel(tfVal) end
    if mainWindowFrame then mainWindowFrame:Hide() end
    FlightMapWindow.restoreDefaultFlightFrames()
end

function FlightMapWindow.createLocationPulseRing()
    local PulseAnimationDriver = CreateFrame("Frame", nil, canvasViewport)
    PulseAnimationDriver:SetAllPoints(canvasViewport)
    PulseAnimationDriver:EnableMouse(false)
    PulseAnimationDriver.rings, PulseAnimationDriver.t = {}, 0
    for i = 1, 2 do
        local ring = canvasViewport:CreateTexture(nil, "ARTWORK", nil, 2)
        if ring:SetTexture(RING_FILE) == false then ring:SetTexture(GLOW_FILE) end
        ring:SetBlendMode("ADD")
        ring:SetVertexColor(0.42, 1, 0.63)
        ring:Hide()
        PulseAnimationDriver.rings[i] = ring
    end
    function PulseAnimationDriver:Place()
        local pinFrame = currentState.currentPin
        local coordX, coordY
        if pinFrame and pinFrame:IsShown() then
            local _, _, _, pxVal, pyVal = pinFrame:GetPoint(1)
            coordX, coordY = pxVal, pyVal
        end
        if not (ns.DB.pulse and coordX) then
            for _, ring in ipairs(self.rings) do ring:Hide() end
            self:Hide()
            return
        end
        for _, ring in ipairs(self.rings) do
            ring:ClearAllPoints()
            ring:SetPoint("CENTER", canvasViewport, "TOPLEFT", coordX, coordY)
            ring:Show()
        end
        self:Show()
    end
    PulseAnimationDriver:SetScript("OnUpdate", function(self, dt)
        self.t = (self.t + min(dt or 0, 0.1)) % 2.4
        local base = (currentState.currentPin and currentState.currentPin.baseSize) or PIN_SIZE_CURRENT
        for i, ring in ipairs(self.rings) do
            local phase = (self.t / 2.4 + (i - 1) * 0.5) % 1
            local size = base * (1.15 + 1.85 * phase)
            ring:SetSize(size, size)
            ring:SetAlpha(0.8 * (1 - phase) ^ 1.6)
        end
    end)
    PulseAnimationDriver:Hide()
    ns.PulseAnimationDriver = PulseAnimationDriver
    return PulseAnimationDriver
end

local function smartTripPulseTick(self, dt)
    if not (mainWindowFrame and mainWindowFrame:IsShown() and self.targetPin and self.targetPin:IsShown()) then
        FlightMapWindow.stopSmartTripPulse()
        return
    end
    local trip = ns.SmartRouter and ns.SmartRouter.GetActiveTrip and ns.SmartRouter.GetActiveTrip()
    if not trip then
        FlightMapWindow.stopSmartTripPulse()
        return
    end
    self.t = (self.t + min(dt or 0, 0.1)) % 1.8
    local base = self.targetPin.baseSize or PIN_SIZE
    for i, ring in ipairs(self.rings) do
        local phase = (self.t / 1.8 + (i - 1) * 0.5) % 1
        local size = base * (1.25 + 1.95 * phase)
        ring:SetSize(size, size)
        ring:SetAlpha(0.95 * (1 - phase) ^ 1.4)
    end
    if self.halo then
        local glow = 0.55 + 0.35 * math.sin(self.t * 3.49)
        self.halo:SetAlpha(glow)
    end
end

function FlightMapWindow.stopSmartTripPulse()
    if not smartTripPulseFrame then return end
    smartTripPulseFrame:SetScript("OnUpdate", nil)
    smartTripPulseFrame.targetPin = nil
    for _, ring in ipairs(smartTripPulseFrame.rings or {}) do ring:Hide() end
    if smartTripPulseFrame.halo then smartTripPulseFrame.halo:Hide() end
    smartTripPulseFrame:Hide()
end

function FlightMapWindow.createSmartTripControls()
    local pulse = CreateFrame("Frame", nil, canvasViewport)
    pulse:SetAllPoints(canvasViewport)
    pulse:EnableMouse(false)
    pulse.rings, pulse.t = {}, 0
    local halo = canvasViewport:CreateTexture(nil, "ARTWORK", nil, 3)
    halo:SetTexture(GLOW_FILE)
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(1.0, 0.84, 0.20)
    halo:SetSize(46, 46)
    halo:Hide()
    pulse.halo = halo
    for i = 1, 2 do
        local ring = canvasViewport:CreateTexture(nil, "OVERLAY", nil, 2)
        if ring:SetTexture(RING_FILE) == false then ring:SetTexture(GLOW_FILE) end
        ring:SetBlendMode("ADD")
        ring:SetVertexColor(1.0, 0.84, 0.20)
        ring:Hide()
        pulse.rings[i] = ring
    end
    pulse:Hide()
    smartTripPulseFrame = pulse

    local banner = CreateFrame("Button", "BayzUIFlightMapSmartBanner", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    banner:SetHeight(24)
    banner:SetPoint("TOPLEFT", mainWindowFrame, "TOPLEFT", PAD, -(TITLE_H + KPI_H))
    banner:SetPoint("TOPRIGHT", mainWindowFrame, "TOPRIGHT", -PAD, -(TITLE_H + KPI_H))
    banner:RegisterForClicks("LeftButtonUp")
    if banner.SetBackdrop then
        banner:SetBackdrop(LABEL_BACKDROP)
        banner:SetBackdropColor(0.18, 0.14, 0.05, 0.96)
        banner:SetBackdropBorderColor(1.0, 0.82, 0.25, 1.0)
    end
    local cancelBtn = createFlightMapButton(banner, 50, 18, false, function()
        if _G.BayzUI_FlightMapAPI and _G.BayzUI_FlightMapAPI.ClearActiveTrip then
            _G.BayzUI_FlightMapAPI.ClearActiveTrip()
        end
    end)
    cancelBtn:SetPoint("RIGHT", banner, "RIGHT", -4, 0)
    cancelBtn:SetText(L.SMART_CANCEL or "취소")
    banner.cancelBtn = cancelBtn

    local text = banner:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("LEFT", banner, "LEFT", 8, 0)
    text:SetPoint("RIGHT", cancelBtn, "LEFT", -6, 0)
    text:SetJustifyH("LEFT")
    if text.SetWordWrap then text:SetWordWrap(false) end
    text:SetTextColor(1.0, 0.88, 0.42)
    banner.text = text

    banner:SetScript("OnClick", function(self)
        if self.matchedPin and self.matchedNode and FlightMapWindow.canFly(self.matchedNode) then
            FlightMapWindow.pinOnclick(self.matchedPin)
        end
    end)
    banner:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1.0, 0.94, 0.55, 1.0) end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(isKoLocale() and "추천 비행 경로" or "Smart Flight Route", 1.0, 0.86, 0.36)
            GameTooltip:AddLine(isKoLocale()
                and "클릭: 추천 비행 지점으로 바로 출발합니다. 오른쪽 [취소] 버튼으로 경로를 해제합니다."
                or "Click: Fly immediately to the recommended flight point. Click Cancel on the right to clear.",
                0.92, 0.95, 0.98, true)
            GameTooltip:Show()
        end
    end)
    banner:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1.0, 0.82, 0.25, 1.0) end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    banner:Hide()
    smartTripBanner = banner
end

function FlightMapWindow.syncSmartTripHighlight()
    local trip = ns.SmartRouter and ns.SmartRouter.GetActiveTrip and ns.SmartRouter.GetActiveTrip() or nil
    if not (trip and mainWindowFrame) then
        FlightMapWindow.stopSmartTripPulse()
        if smartTripBanner then
            smartTripBanner.matchedNode, smartTripBanner.matchedPin = nil, nil
            smartTripBanner:Hide()
        end
        return
    end

    local matchedNode = currentState.nodes and ns.SmartRouter.MatchNodeInSnapshot(currentState.nodes, trip) or nil
    local matchedPin = matchedNode and currentState.pinByNode and currentState.pinByNode[matchedNode] or nil

    local etaSec = trip.etaSec
    if matchedNode and matchedNode.type == "REACHABLE" then
        local liveSec = estimateFlightDuration(matchedNode)
        if resolveFiniteNumber(liveSec) and liveSec > 0 then
            etaSec = liveSec
            trip.etaSec = liveSec
        end
    end

    if smartTripBanner then
        local displayName = shortName((matchedNode and matchedNode.name) or trip.nodeName or trip.label)
        local msg
        if matchedNode then
            if resolveFiniteNumber(etaSec) and etaSec > 0 then
                msg = (L.SMART_BANNER_ETA or "✈ 추천 비행: %s (약 %s) — 클릭하여 출발"):format(displayName, composeTime(etaSec))
            else
                msg = (L.SMART_BANNER_NO_ETA or "✈ 추천 비행: %s — 클릭하여 출발"):format(displayName)
            end
        elseif trip.crossContinent and trip.transitHint then
            msg = (L.SMART_BANNER_CROSS or "✈ 추천 비행: %s (%s)"):format(displayName, trip.transitHint)
        else
            msg = (L.SMART_BANNER_NO_ETA or "✈ 추천 비행: %s — 클릭하여 출발"):format(displayName)
        end
        smartTripBanner.text:SetText(msg)
        smartTripBanner.cancelBtn:SetText(L.SMART_CANCEL or "취소")
        smartTripBanner.matchedNode = matchedNode
        smartTripBanner.matchedPin = matchedPin
        smartTripBanner:Show()
    end
    if syncKpiStrip then syncKpiStrip() end

    if matchedNode then
        FlightMapWindow.pickNode(matchedNode)
    end

    if smartTripPulseFrame and matchedPin and matchedPin:IsShown() and mainWindowFrame:IsShown() then
        local _, _, _, pxVal, pyVal = matchedPin:GetPoint(1)
        if pxVal and pyVal then
            smartTripPulseFrame.targetPin = matchedPin
            smartTripPulseFrame.t = 0
            if smartTripPulseFrame.halo then
                smartTripPulseFrame.halo:ClearAllPoints()
                smartTripPulseFrame.halo:SetPoint("CENTER", canvasViewport, "TOPLEFT", pxVal, pyVal)
                smartTripPulseFrame.halo:Show()
            end
            for _, ring in ipairs(smartTripPulseFrame.rings) do
                ring:ClearAllPoints()
                ring:SetPoint("CENTER", canvasViewport, "TOPLEFT", pxVal, pyVal)
                ring:Show()
            end
            smartTripPulseFrame:Show()
            smartTripPulseFrame:SetScript("OnUpdate", smartTripPulseTick)
            smartTripPulseTick(smartTripPulseFrame, 0)
            return
        end
    end
    FlightMapWindow.stopSmartTripPulse()
end

function FlightMapWindow.buildUI()
    if mainWindowFrame then return end

    mainWindowFrame = CreateFrame("Frame", "BayzUIFlightMapFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    mainWindowFrame.__bzHasResizeGrip = true
    mainWindowFrame:Hide()
    if ns.GamePad and ns.GamePad.AttachResize then
        ns.GamePad.AttachResize(mainWindowFrame, mainWindowFrame, {
            min = 0.5, max = 1.2, step = 0.02, default = 0.9, wheel = false, fitScreen = false, lockTopLeft = false,
            get = function() return ns.DB and tonumber(ns.DB.scale) or 0.9 end,
            set = function(v)
                if ns.DB then
                    if ns.GamePad and ns.GamePad.AnchorTopLeft then ns.GamePad.AnchorTopLeft(mainWindowFrame) end
                    ns.DB.scale = v
                    FlightMapWindow.scheduleRender()
                end
            end,
            onSave = function()
                if FlightMapWindow.persistPosition then FlightMapWindow.persistPosition() end
            end,
        })
    end
    mainWindowFrame:SetFrameStrata("HIGH")
    mainWindowFrame:SetToplevel(true)
    mainWindowFrame:SetClampedToScreen(true)
    mainWindowFrame:SetMovable(true)
    mainWindowFrame:EnableMouse(true)
    mainWindowFrame:RegisterForDrag("LeftButton")
    mainWindowFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    mainWindowFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        FlightMapWindow.persistPosition()
    end)
    mainWindowFrame:SetScript("OnHide", function()
        setPreviewEscape(false)

        if currentState.preview then
            currentState.open, currentState.preview = false, nil
            C_Timer.After(0, function()
                if not currentState.preview and not currentState.open then FlightMapWindow.closeActiveWindow() end
            end)
        end
        if ns.CloseSettingsPopup then ns.CloseSettingsPopup() end
        FlightMapWindow.resetHover()
        FlightMapWindow.stopSmartTripPulse()
        if flightConfirmDialog then flightConfirmDialog:Hide() end
        if GameTooltip:IsShown() then GameTooltip:Hide() end
    end)
    mainWindowFrame:SetScript("OnShow", function()
        FlightMapWindow.syncSmartTripHighlight()
    end)
    if mainWindowFrame.SetBackdrop then
        mainWindowFrame:SetBackdrop(BACKDROP)
        mainWindowFrame:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.96)
        mainWindowFrame:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Window(mainWindowFrame) end
    end

    titleText = mainWindowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetJustifyH("CENTER")
    if titleText.SetWordWrap then titleText:SetWordWrap(false) end
    titleText:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    titleText:SetText(L.TITLE)

    if ns.GamePad and ns.GamePad.RegisterWindow then
        ns.GamePad.RegisterWindow(mainWindowFrame, { close = function() FlightMapWindow.dismissAll() end })
    end
    local close = createFlightMapButton(mainWindowFrame, 22, 22, false, FlightMapWindow.dismissAll)
    close:SetPoint("TOPRIGHT", mainWindowFrame, "TOPRIGHT", -8, -5)
    close.label:SetText("X")
    if ns.Skin and ns.Skin.Button then
        pcall(ns.Skin.Button, close, "red")
    elseif close.SetBackdropColor then
        close:SetBackdropColor(0.227, 0.110, 0.118, 0.96)
        close:SetBackdropBorderColor(0.878, 0.388, 0.361, 1)
    end

    local gear = CreateFrame("Button", "BayzUIFlightMapGearButton", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    gear:SetSize(22, 22)
    gear:SetPoint("TOPLEFT", mainWindowFrame, "TOPLEFT", 8, -5)
    if gear.SetBackdrop then
        gear:SetBackdrop(LABEL_BACKDROP)
        gear:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.96)
        gear:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Button(gear) end
    end
    local gearIcon = gear:CreateTexture(nil, "ARTWORK")
    gearIcon:SetPoint("TOPLEFT", 3, -3)
    gearIcon:SetPoint("BOTTOMRIGHT", -3, 3)
    gearIcon:SetTexture(GEAR_FILE)
    gear:SetScript("OnClick", function() if ns.ToggleSettingsPopup then ns.ToggleSettingsPopup() end end)
    gear:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("BayzUI - Flight Map", STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
        GameTooltip:AddLine((L.SETTINGS or "설정") .. " (/bzfl)", STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    local listBtn = CreateFrame("Button", "BayzUIFlightMapListButton", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    listBtn:SetSize(22, 22)
    listBtn:SetPoint("LEFT", gear, "RIGHT", 6, 0)
    if listBtn.SetBackdrop then
        listBtn:SetBackdrop(LABEL_BACKDROP)
        listBtn:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.96)
        listBtn:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Button(listBtn) end
    end
    local listIcon = listBtn:CreateTexture(nil, "ARTWORK")
    listIcon:SetPoint("TOPLEFT", 3, -3)
    listIcon:SetPoint("BOTTOMRIGHT", -3, 3)
    listIcon:SetTexture(LIST_FILE)
    listBtn:SetScript("OnClick", function()
        ns.DB.showList = not ns.DB.showList
        if renderFlightMapCanvas then renderFlightMapCanvas() end
    end)
    listBtn:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L.LIST_TOGGLE, STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
        GameTooltip:Show()
    end)
    listBtn:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
        if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    local namesBtn = createFlightMapButton(mainWindowFrame, 46, 22, false, function()
        if not ns.DB then return end
        if IsShiftKeyDown and IsShiftKeyDown() then
            local anyShown = (ns.DB.labels or ns.DB.zoneNames or (ns.DB.dungeonNames ~= false))
            local nextShow = not anyShown
            ns.DB.labels = nextShow
            ns.DB.zoneNames = nextShow
            ns.DB.dungeonNames = nextShow
        else
            ns.DB.labels = not ns.DB.labels
        end
        if ns.SettingsDialog and ns.RefreshAllLocaleUI then
            ns.RefreshAllLocaleUI()
        elseif renderFlightMapCanvas then
            renderFlightMapCanvas()
        end
    end)
    namesBtn:SetPoint("LEFT", listBtn, "RIGHT", 6, 0)
    namesBtn.label:SetFontObject("GameFontHighlightSmall")
    mainWindowFrame.namesBtn = namesBtn
    titleText:SetPoint("LEFT", namesBtn, "RIGHT", 6, 0)
    titleText:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local function syncNamesBtn()
        if not namesBtn then return end
        local labelsOn = ns.DB and ns.DB.labels == true
        local anyOn = ns.DB and (ns.DB.labels or ns.DB.zoneNames or (ns.DB.dungeonNames ~= false))
        namesBtn:SetText(L.NAMES_BTN or (isKoLocale() and "이름" or "Names"))
        if ns.UIKit and ns.UIKit.FitFontString then ns.UIKit:FitFontString(namesBtn.label, 38, 1) end
        if labelsOn then
            namesBtn.label:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
            if namesBtn.SetBackdropBorderColor then namesBtn:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 0.9) end
        elseif anyOn then
            namesBtn.label:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
            if namesBtn.SetBackdropBorderColor then namesBtn:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.9) end
        else
            namesBtn.label:SetTextColor(STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
            if namesBtn.SetBackdropBorderColor then namesBtn:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.55) end
        end
    end
    mainWindowFrame.syncNamesBtn = syncNamesBtn
    namesBtn:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.OPT_HIDE_NAMES or (isKoLocale() and "지도 위 모든 이름 숨기기" or "Hide all names on the map"), STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
            GameTooltip:AddLine(L.NAMES_BTN_TIP or (isKoLocale()
                and "좌클릭: 비행 지점 이름표 켜기/끄기\nShift+클릭: 지도 위 모든 이름 숨기기/보이기"
                or "Left-click: Toggle flight point names\nShift+click: Hide or show all names on the map"),
                STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3], true)
            local onStr, offStr = (L.ON or "ON"), (L.OFF or "OFF")
            local st = ("%s: %s  ·  %s: %s  ·  %s: %s"):format(
                L.OPT_LABELS or "Labels", (ns.DB and ns.DB.labels) and onStr or offStr,
                L.OPT_ZONENAMES or "Zones", (ns.DB and ns.DB.zoneNames) and onStr or offStr,
                L.OPT_DUNGEONNAMES or "Dungeons", (not ns.DB or ns.DB.dungeonNames ~= false) and onStr or offStr)
            GameTooltip:AddLine(st, STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3], true)
            GameTooltip:Show()
        end
    end)
    namesBtn:HookScript("OnLeave", function(self)
        syncNamesBtn()
        if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    syncNamesBtn()

    canvasViewport = CreateFrame("Frame", nil, mainWindowFrame)
    canvasViewport:SetPoint("TOP", mainWindowFrame, "TOP", 0, -(TITLE_H + KPI_H))
    if canvasViewport.SetClipsChildren then canvasViewport:SetClipsChildren(true) end
    local backdropTex = canvasViewport:CreateTexture(nil, "BACKGROUND", nil, -8)
    backdropTex:SetAllPoints()
    backdropTex:SetColorTexture(0, 0, 0, 1)
    mainWindowFrame.canvasBackdropTex = backdropTex
    canvasViewport:EnableMouseWheel(true)
    canvasViewport:SetScript("OnMouseWheel", function(_, delta)
        if not IsControlKeyDown() then return end
        ns.DB.scale = max(0.5, min(1.2, floor((ns.DB.scale + delta * 0.05) * 20 + 0.5) / 20))
        FlightMapWindow.scheduleRender()
    end)

    labelOverlayLayer = CreateFrame("Frame", nil, mainWindowFrame)
    labelOverlayLayer:EnableMouse(false)
    hoverOverlayLayer = CreateFrame("Frame", nil, canvasViewport)
    hoverOverlayLayer:SetAllPoints(canvasViewport)
    hoverOverlayLayer:EnableMouse(false)
    hoverOverlayLayer.sparks = {}
    for i = 1, 3 do
        local spark = hoverOverlayLayer:CreateTexture(nil, "OVERLAY")
        spark:SetTexture(GLOW_FILE)
        spark:SetBlendMode("ADD")
        spark:SetSize(i == 1 and 16 or 11, i == 1 and 16 or 11)
        spark:Hide()
        hoverOverlayLayer.sparks[i] = spark
    end
    hoverOverlayLayer:Hide()
    locationPulseFrame = FlightMapWindow.createLocationPulseRing()
    FlightMapWindow.createSmartTripControls()
    FlightMapWindow.buildList()

    -- Persistent Live KPI Status Strip + 1-Click Actions
    kpiBar = CreateFrame("Frame", "BayzUIFlightMapKpiBar", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    kpiBar:SetHeight(20)
    kpiBar:SetPoint("TOPLEFT", mainWindowFrame, "TOPLEFT", PAD, -TITLE_H)
    kpiBar:SetPoint("TOPRIGHT", mainWindowFrame, "TOPRIGHT", -PAD, -TITLE_H)
    if kpiBar.SetBackdrop then
        kpiBar:SetBackdrop(LABEL_BACKDROP)
        kpiBar:SetBackdropColor(0.055, 0.080, 0.105, 0.94)
        kpiBar:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.85)
    end

    local defaultBtn = createFlightMapButton(kpiBar, 68, 16, false, function()
        if mainWindowFrame then mainWindowFrame:Hide() end
        FlightMapWindow.restoreDefaultFlightFrames()
    end)
    defaultBtn:SetPoint("RIGHT", kpiBar, "RIGHT", -3, 0)
    defaultBtn.label:SetFontObject("GameFontHighlightSmall")
    defaultBtn:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L.BTN_DEFAULT or (isKoLocale() and "기본 비행 지도" or "Default Map"), 1, 1, 1)
            GameTooltip:AddLine(isKoLocale() and "이번 창만 기본 비행 지도로 전환합니다." or "Switch to the default Blizzard flight map.", STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3], true)
            GameTooltip:Show()
        end
    end)
    defaultBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local clearRouteBtn = createFlightMapButton(kpiBar, 68, 16, false, function()
        if currentState.picked then
            currentState.picked = nil
            for _, p in ipairs(pinPool) do
                if p.pick then p.pick:Hide() end
            end
            syncListSelection()
        end
        if _G.BayzUI_FlightMapAPI and _G.BayzUI_FlightMapAPI.ClearActiveTrip then
            pcall(_G.BayzUI_FlightMapAPI.ClearActiveTrip)
        end
        if syncKpiStrip then syncKpiStrip() end
    end)
    clearRouteBtn:SetPoint("RIGHT", defaultBtn, "LEFT", -4, 0)
    clearRouteBtn.label:SetFontObject("GameFontHighlightSmall")
    if clearRouteBtn.SetMotionScriptsWhileDisabled then pcall(clearRouteBtn.SetMotionScriptsWhileDisabled, clearRouteBtn, true) end
    clearRouteBtn:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(isKoLocale() and "경로 지우기" or "Clear Route", STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
            GameTooltip:AddLine(isKoLocale()
                and "현재 선택된 목적지나 진행 중인 스마트 경로 안내를 해제합니다."
                or "Clears the selected destination or active smart trip guide.",
                STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3], true)
            GameTooltip:Show()
        end
    end)
    clearRouteBtn:HookScript("OnLeave", function(self) if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end end)

    local gamesBtn = createFlightMapButton(kpiBar, 66, 16, false, function()
        local mg = rawget(_G, "BayzUI_MiniGames")
        if type(mg) == "table" and type(mg.Toggle) == "function" then
            pcall(mg.Toggle)
        end
    end)
    gamesBtn:SetPoint("RIGHT", clearRouteBtn, "LEFT", -4, 0)
    gamesBtn.label:SetFontObject("GameFontHighlightSmall")
    if ns.Skin and ns.Skin.Button then pcall(ns.Skin.Button, gamesBtn, "gold") end
    gamesBtn.label:SetTextColor(1.0, 0.88, 0.50)
    gamesBtn:HookScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(isKoLocale() and "미니게임 (/bzgames)" or "Mini Games (/bzgames)", 1.0, 0.84, 0.25)
            GameTooltip:AddLine(isKoLocale() and "비행 중 즐길 수 있는 미니게임 창을 엽니다." or "Open Mini Games to play while waiting or flying.", STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3], true)
            GameTooltip:Show()
        end
    end)
    gamesBtn:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local tripChip = CreateFrame("Button", nil, kpiBar, BackdropTemplateMixin and "BackdropTemplate" or nil)
    tripChip:SetHeight(16)
    if tripChip.SetBackdrop then
        tripChip:SetBackdrop(LABEL_BACKDROP)
        tripChip:SetBackdropColor(0.20, 0.15, 0.05, 0.94)
        tripChip:SetBackdropBorderColor(0.96, 0.78, 0.24, 0.90)
    end
    tripChip.xBtn = CreateFrame("Button", nil, tripChip)
    tripChip.xBtn:SetSize(14, 14)
    tripChip.xBtn:SetPoint("RIGHT", -1, 0)
    tripChip.xBtn.t = tripChip.xBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tripChip.xBtn.t:SetPoint("CENTER")
    tripChip.xBtn.t:SetText("×")
    tripChip.xBtn.t:SetTextColor(1.0, 0.65, 0.60)
    tripChip.xBtn:SetScript("OnClick", function()
        if _G.BayzUI_FlightMapAPI and _G.BayzUI_FlightMapAPI.ClearActiveTrip then
            pcall(_G.BayzUI_FlightMapAPI.ClearActiveTrip)
        end
    end)
    tripChip.label = tripChip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tripChip.label:SetPoint("LEFT", 5, 0)
    tripChip.label:SetPoint("RIGHT", tripChip.xBtn, "LEFT", -2, 0)
    if tripChip.label.SetWordWrap then tripChip.label:SetWordWrap(false) end
    tripChip.label:SetTextColor(1.0, 0.90, 0.45)
    tripChip:SetScript("OnClick", function()
        if smartTripBanner and smartTripBanner.matchedPin and smartTripBanner.matchedNode and FlightMapWindow.canFly(smartTripBanner.matchedNode) then
            FlightMapWindow.pinOnclick(smartTripBanner.matchedPin)
        end
    end)
    tripChip:Hide()

    local kpiText = kpiBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    kpiText:SetPoint("LEFT", kpiBar, "LEFT", 6, 0)
    kpiText:SetJustifyH("LEFT")
    if kpiText.SetWordWrap then kpiText:SetWordWrap(false) end
    kpiText:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])

    syncKpiStrip = function()
        if not kpiBar then return end
        if mainWindowFrame and mainWindowFrame.syncNamesBtn then mainWindowFrame.syncNamesBtn() end
        local ko = isKoLocale()
        local mg = rawget(_G, "BayzUI_MiniGames")
        local hasMg = type(mg) == "table" and type(mg.Toggle) == "function"
        gamesBtn:SetShown(hasMg)
        if hasMg then
            local gLabel = (type(mg.T) == "function" and select(2, pcall(mg.T, "title"))) or (ko and "미니게임" or "Mini Games")
            gamesBtn:SetText(type(gLabel) == "string" and gLabel ~= "" and gLabel or (ko and "미니게임" or "Mini Games"))
            ns.UIKit:FitFontString(gamesBtn.label, 58, 1)
        end
        defaultBtn:SetText(ko and "기본 지도" or "Default")
        ns.UIKit:FitFontString(defaultBtn.label, 60, 1)

        local trip = ns.SmartRouter and ns.SmartRouter.GetActiveTrip and ns.SmartRouter.GetActiveTrip() or nil
        local hasClearable = (trip ~= nil) or (currentState.picked ~= nil)
        clearRouteBtn:SetText(ko and "경로 지우기" or "Clear")
        ns.UIKit:FitFontString(clearRouteBtn.label, 60, 1)
        clearRouteBtn:SetEnabled(hasClearable)
        clearRouteBtn:SetAlpha(hasClearable and 1 or 0.45)

        local rightAnchor = hasMg and gamesBtn or clearRouteBtn
        if not hasMg then
            clearRouteBtn:ClearAllPoints()
            clearRouteBtn:SetPoint("RIGHT", defaultBtn, "LEFT", -4, 0)
        else
            clearRouteBtn:ClearAllPoints()
            clearRouteBtn:SetPoint("RIGHT", defaultBtn, "LEFT", -4, 0)
            gamesBtn:ClearAllPoints()
            gamesBtn:SetPoint("RIGHT", clearRouteBtn, "LEFT", -4, 0)
        end

        local nodes = currentState.nodes or {}
        local totalNodes, reachNodes, originName = 0, 0, nil
        for _, nd in ipairs(nodes) do
            if not nd.placeholder then
                totalNodes = totalNodes + 1
                if nd.type == "REACHABLE" then reachNodes = reachNodes + 1 end
                if nd.type == "CURRENT" then originName = shortName(nd.name) end
            end
        end
        if not originName and ns.snap and ns.snap.mapID and C_Map and C_Map.GetMapInfo then
            local info = C_Map.GetMapInfo(ns.snap.mapID)
            originName = info and info.name or nil
        end
        local recCount = countRecordedFlightTimes()
        local kpiParts = {}
        if originName and originName ~= "" then
            kpiParts[#kpiParts + 1] = "|cff45c7e0" .. originName .. "|r"
        end
        kpiParts[#kpiParts + 1] = string.format(ko and "도달 |cffeeeff2%d/%d|r" or "Nodes |cffeeeff2%d/%d|r", reachNodes, totalNodes)
        kpiParts[#kpiParts + 1] = string.format(ko and "기록 |cffeeeff2%d개|r" or "|cffeeeff2%d|r rec", recCount)
        kpiText:SetText(table.concat(kpiParts, "  |cff556677·|r  "))

        if trip and (trip.nodeName or trip.label) then
            local dest = shortName(trip.nodeName or trip.label)
            local eta = (resolveFiniteNumber(trip.etaSec) and trip.etaSec > 0) and (" " .. composeTime(trip.etaSec)) or ""
            tripChip.label:SetText("✈ " .. dest .. eta)
            local getW = tripChip.label.GetUnboundedStringWidth or tripChip.label.GetStringWidth
            local tw = (type(getW) == "function" and tonumber(getW(tripChip.label))) or 90
            tripChip:SetWidth(max(76, min(190, ceil(tw + 26))))
            tripChip:ClearAllPoints()
            tripChip:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
            tripChip:Show()
            kpiText:ClearAllPoints()
            kpiText:SetPoint("LEFT", kpiBar, "LEFT", 6, 0)
            kpiText:SetPoint("RIGHT", tripChip, "LEFT", -6, 0)
        else
            tripChip:Hide()
            kpiText:ClearAllPoints()
            kpiText:SetPoint("LEFT", kpiBar, "LEFT", 6, 0)
            kpiText:SetPoint("RIGHT", rightAnchor, "LEFT", -6, 0)
        end
    end

    -- Bottom Footer: Collision-free Sea button + Help (?) chip + adaptive hint + World Buff badge
    local SEA_ORDER = { "plain", "auto", "spring", "summer", "autumn", "winter", "parchment" }
    local SEA_NAME = { spring = "SEA_SPRING", summer = "SEA_SUMMER", autumn = "SEA_AUTUMN", winter = "SEA_WINTER",
        parchment = "SEA_PARCHMENT", plain = "SEA_PLAIN" }
    local seaButton
    local function seaText()
        local mode = ns.DB.season or "plain"
        local name
        if mode == "auto" then
            local season = Extras and Extras.Season and Extras.Season()
            name = L.SEA_AUTO:format(season and L[SEA_NAME[season:lower()]] or "-")
        else
            name = L[SEA_NAME[mode]] or mode
        end
        return L.SEA_BUTTON:format(name)
    end
    seaButton = ns.CreateStyledButton(mainWindowFrame, 126, 18, false, function()
        local mode = ns.DB.season or "plain"
        local nextMode = "plain"
        for i, m in ipairs(SEA_ORDER) do
            if m == mode then nextMode = SEA_ORDER[i % #SEA_ORDER + 1]; break end
        end
        ns.DB.season = nextMode ~= "plain" and nextMode or nil
        seaButton:SetText(seaText())
        if ns.UIKit and ns.UIKit.FitFontString then ns.UIKit:FitFontString(seaButton.label, 118, 1) end
        if mainWindowFrame:IsShown() and currentState.open then FlightMapWindow.constructMainFrame() end
    end)
    seaButton:SetPoint("BOTTOMLEFT", mainWindowFrame, "BOTTOMLEFT", PAD, 2)
    seaButton:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L.SEA_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    seaButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    seaButton:SetScript("OnShow", function(self)
        self:SetText(seaText())
        if ns.UIKit and ns.UIKit.FitFontString then ns.UIKit:FitFontString(self.label, 118, 1) end
    end)
    seaButton:SetText(seaText())
    if ns.UIKit and ns.UIKit.FitFontString then ns.UIKit:FitFontString(seaButton.label, 118, 1) end
    mainWindowFrame.seaButton = seaButton

    local helpChip = CreateFrame("Button", nil, mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    helpChip:SetSize(20, 18)
    helpChip:SetPoint("LEFT", seaButton, "RIGHT", 4, 0)
    if helpChip.SetBackdrop then
        helpChip:SetBackdrop(LABEL_BACKDROP)
        helpChip:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.90)
        helpChip:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.90)
    end
    helpChip.label = helpChip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    helpChip.label:SetPoint("CENTER", 0, 0)
    helpChip.label:SetText("?")
    helpChip.label:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    helpChip:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1) end
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine("BayzUI - Flight Map", STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
            GameTooltip:AddLine(L.HINT or "", STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3], true)
            GameTooltip:Show()
        end
    end)
    helpChip:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 0.90) end
        if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    local hint = mainWindowFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetJustifyH("LEFT")
    if hint.SetWordWrap then hint:SetWordWrap(false) end
    hint:SetTextColor(STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
    hint:SetText(L.HINT)
    mainWindowFrame.hintText = hint

    local wbBadge = CreateFrame("Button", "BayzUIFlightMapWorldBuffBadge", mainWindowFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    wbBadge:SetHeight(18)
    wbBadge:SetPoint("BOTTOMRIGHT", mainWindowFrame, "BOTTOMRIGHT", -PAD, 2)
    if wbBadge.SetBackdrop then
        wbBadge:SetBackdrop(LABEL_BACKDROP)
        wbBadge:SetBackdropColor(0.18, 0.14, 0.05, 0.94)
        wbBadge:SetBackdropBorderColor(0.898, 0.690, 0.290, 0.90)
    end
    wbBadge.label = wbBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wbBadge.label:SetPoint("CENTER", 0, 0)
    wbBadge.label:SetTextColor(1.0, 0.88, 0.50)
    wbBadge:SetScript("OnEnter", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(1.0, 0.86, 0.38, 1) end
        local wb = FlightMapWindow.FormatWorldBuffLines(nil)
        if not (wb and #wb.lines > 0 and GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(wb.header, 1.0, 0.84, 0.28)
        for i = 1, #wb.lines do
            local ln = wb.lines[i]
            if ln.ready then
                GameTooltip:AddDoubleLine(ln.left, ln.right, 0.929, 0.957, 0.969, 0.35, 0.90, 0.45)
            else
                GameTooltip:AddDoubleLine(ln.left, ln.right, 0.929, 0.957, 0.969, 1.0, 0.78, 0.35)
            end
        end
        GameTooltip:Show()
    end)
    wbBadge:SetScript("OnLeave", function(self)
        if self.SetBackdropBorderColor then self.SetBackdropBorderColor(0.898, 0.690, 0.290, 0.90) end
        if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    wbBadge:Hide()
    mainWindowFrame.wbBadge = wbBadge

    syncFooterLayout = function()
        if not mainWindowFrame then return end
        local totalW = mainWindowFrame:GetWidth() or MIN_WIDTH
        local seaW = (seaButton:GetWidth() or 126) + 20 + 8
        local wbW = (wbBadge:IsShown() and ((wbBadge:GetWidth() or 100) + 10)) or 0
        local gapW = totalW - 2 * PAD - seaW - wbW
        hint:ClearAllPoints()
        hint:SetPoint("LEFT", helpChip, "RIGHT", 6, 0)
        if wbBadge:IsShown() then
            hint:SetPoint("RIGHT", wbBadge, "LEFT", -8, 0)
        else
            hint:SetPoint("RIGHT", mainWindowFrame, "BOTTOMRIGHT", -PAD, 11)
        end
        hint:SetShown(gapW >= 120)
    end

    function mainWindowFrame.SyncWorldBuffBadge()
        local summary = FlightMapWindow.FormatWorldBuffSummary()
        if summary and summary ~= "" then
            wbBadge.label:SetText(summary)
            local getW = wbBadge.label.GetUnboundedStringWidth or wbBadge.label.GetStringWidth
            local rawW = (type(getW) == "function" and tonumber(getW(wbBadge.label))) or 100
            local w = max(96, min(220, ceil(rawW + 16)))
            wbBadge:SetWidth(w)
            wbBadge:Show()
        else
            wbBadge:Hide()
        end
        if syncFooterLayout then syncFooterLayout() end
    end

    FlightMapWindow.commitPosition()
end

function FlightMapWindow.constructMainFrame()
    if not ns.snap or #ns.snap.list == 0 then return false end
    local mapID = ns.snap.mapID or resolveContinentMapID()
    for _, recordEntry in ipairs(ns.snap.list) do
        recordEntry.placeholder = Extras and Extras.IsPlaceholderNode(recordEntry) or nil
    end

    local art, kind
    if ns.DB.worldArt ~= false and Extras and mapID then
        local isCallOk, worldArt = pcall(Extras.BuildWorldArt, mapID)
        if isCallOk and worldArt then
            local isValid, placed = pcall(Extras.ProjectNodes, ns.snap, mapID)
            local missing = not isValid
            if isValid then
                for _, recordEntry in ipairs(ns.snap.list) do
                    local retired = type(recordEntry.name) == "string" and recordEntry.name:lower():match("^%s*zzold")
                    if not recordEntry.placeholder and not retired and not recordEntry.wx then missing = true; break end
                end
            end
            if not missing and (placed or 0) > 0 then art, kind = worldArt, "world" end
        end
    end
    if not art then
        art, kind = FlightMapWindow.readDefaultFlightArtwork(), "taxi"
    end
    if not art then return false end

    local nodes = {}
    for _, recordEntry in ipairs(ns.snap.list) do
        if kind == "world" then
            recordEntry.x, recordEntry.y = recordEntry.wx, recordEntry.wy
        elseif resolveFiniteNumber(recordEntry.plotX) and resolveFiniteNumber(recordEntry.plotY) then
            recordEntry.x, recordEntry.y = recordEntry.plotX, recordEntry.plotY
        elseif resolveFiniteNumber(recordEntry.tx) and resolveFiniteNumber(recordEntry.ty) and recordEntry.tx >= 0 and recordEntry.tx <= 1 and recordEntry.ty >= 0 and recordEntry.ty <= 1 then
            recordEntry.x, recordEntry.y = recordEntry.tx, ns.snap.invertFlightAxisY and (1 - recordEntry.ty) or recordEntry.ty
        else
            recordEntry.x, recordEntry.y = nil, nil
        end
        if recordEntry.x then nodes[#nodes + 1] = recordEntry end
    end
    if #nodes == 0 then return false end

    currentState.nodes, currentState.art, currentState.artKind, currentState.bySlot = nodes, art, kind, ns.snap.bySlot

    local titleStr = L.TITLE
    if mapID and C_Map and C_Map.GetMapInfo then
        local apiInfo = C_Map.GetMapInfo(mapID)
        if apiInfo and apiInfo.name and apiInfo.name ~= "" then titleStr = titleStr .. " - " .. apiInfo.name end
    end
    titleText:SetText(titleStr)
    if ns.SmartRouter and ns.SmartRouter.CacheKnownNodes and mapID and ns.snap then
        ns.SmartRouter.CacheKnownNodes(mapID, ns.snap.list)
        if ns.NewPathAlert then ns.NewPathAlert.Opened(mapID, ns.snap.list) end
    end
    renderFlightMapCanvas()
    return true
end

local function gamePadOn()
    return ns.GamePad and ns.GamePad.IsActive() or false
end

function FlightMapWindow.openMainWindow()
    if not (ns.DB and ns.DB.enabled and currentState.open) then
        FlightMapWindow.restoreDefaultFlightFrames()
        return
    end
    local isCallOk, evalResult = pcall(function()
        FlightMapWindow.buildUI()
        return FlightMapWindow.constructMainFrame()
    end)
    if isCallOk and evalResult then
        FlightMapWindow.suppressDefaultFlightFrames()
        mainWindowFrame:Show()
        FlightMapWindow.syncSmartTripHighlight()
        if ns.DB.autoSearch and ns.DB.showList and destinationListPanel and destinationListPanel:IsShown() and destinationListPanel.search then
            destinationListPanel.search:SetFocus()
        end
    else
        if mainWindowFrame then mainWindowFrame:Hide() end
        FlightMapWindow.restoreDefaultFlightFrames()
        if not isCallOk then printAddonChatMessage(L.MSG_ERROR:format(tostring(evalResult))) end
    end
end

function FlightMapWindow.closeActiveWindow()
    FlightMapWindow.stopSmartTripPulse()
    if smartTripBanner then smartTripBanner:Hide() end
    if mainWindowFrame then mainWindowFrame:Hide() end
    FlightMapWindow.restoreDefaultFlightFrames()
    currentState.nodes, currentState.art, currentState.bySlot, currentState.pinByNode, currentState.currentPin = nil, nil, nil, nil, nil
    currentState.picked = nil
    if Extras then Extras.Clear() end
    if destinationListPanel and destinationListPanel.search then
        destinationListPanel.search:ClearFocus()
        if (destinationListPanel.search:GetText() or "") ~= "" then destinationListPanel.search:SetText("") end
    end
    currentState.query, currentState.queryRaw = nil, nil
end

function FlightMapWindow.refreshActiveView()
    if mainWindowFrame and mainWindowFrame:IsShown() and currentState.open then FlightMapWindow.constructMainFrame() end
end

function FlightMapWindow.assignEnabled(on)
    ns.DB.enabled = on and true or false
    if not ns.DB.enabled then
        if mainWindowFrame then mainWindowFrame:Hide() end
        FlightMapWindow.restoreDefaultFlightFrames()
    elseif currentState.open then
        FlightMapWindow.openMainWindow()
    end
end

local TAXI_GOSSIP_ICON = 132057

function FlightMapWindow.hasFlightMasterGossipOption(o)
    if type(o) ~= "table" then return false end
    if o.type == "taxi" then return true end
    for _, icVal in ipairs({ o.icon or false, o.overrideIconID or false }) do
        if icVal == TAXI_GOSSIP_ICON then return true end
        if type(icVal) == "string" and icVal:lower():find("taxigossipicon", 1, true) then return true end
    end
    return false
end

function FlightMapWindow.onGossipShow()
    if not (ns.DB and ns.DB.enabled and ns.DB.skipGossip) or gamePadOn() then return end
    if IsShiftKeyDown and IsShiftKeyDown() then return end
    local groupLayoutData = C_GossipInfo
    if not (groupLayoutData and groupLayoutData.GetOptions and groupLayoutData.SelectOption) then return end

    local avail = groupLayoutData.GetNumAvailableQuests and groupLayoutData.GetNumAvailableQuests() or 0
    local active = groupLayoutData.GetNumActiveQuests and groupLayoutData.GetNumActiveQuests() or 0
    if avail > 0 or active > 0 then return end
    local opts = groupLayoutData.GetOptions()
    if type(opts) ~= "table" then return end
    for i, o in ipairs(opts) do
        if FlightMapWindow.hasFlightMasterGossipOption(o) then
            groupLayoutData.SelectOption(o.gossipOptionID or i)
            return
        end
    end
end

local preMaskHooked = {}
local function hookPreMask(frameName)
    local f = _G[frameName]
    if f and not preMaskHooked[f] and f.HookScript then
        preMaskHooked[f] = true
        f:HookScript("OnShow", FlightMapWindow.preMaskDefaultFlightFrame)

        if type(f.AcquirePin) == "function" and hooksecurefunc then
            hooksecurefunc(f, "AcquirePin", FlightMapWindow.remaskSoon)
        end
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("TAXIMAP_OPENED")
eventFrame:RegisterEvent("TAXIMAP_CLOSED")
eventFrame:RegisterEvent("GOSSIP_SHOW")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            bootstrapDB()
            if ns.RegisterOptionsPanel then ns.OptionsPanel = ns.RegisterOptionsPanel() end
            for _, frameName in ipairs(BLIZZARD_FRAMES) do hookPreMask(frameName) end
        elseif arg1 == "Blizzard_FlightMap" then
            hookPreMask("FlightMapFrame")
        end
    elseif event == "TAXIMAP_OPENED" then
        setPreviewEscape(false)
        if currentState.preview then
            currentState.preview = nil
            FlightMapWindow.closeActiveWindow()
        end
        currentState.open = true
        currentState.generation = (currentState.generation or 0) + 1
        local generation = currentState.generation
        local function capture()
            if not currentState.open or currentState.generation ~= generation then return end
            local isCallOk, payloadData = pcall(captureFlightGraphSnapshot)
            if isCallOk and payloadData and ns.snap and mainWindowFrame and mainWindowFrame:IsShown() and currentState.nodes
                and buildSnapshotHashKey(payloadData) == buildSnapshotHashKey(ns.snap) then
                return
            end
            ns.snap = isCallOk and payloadData or nil
            if not isCallOk then printAddonChatMessage(L.MSG_ERROR:format(tostring(payloadData))) end
            if ns.DB and ns.DB.enabled then FlightMapWindow.openMainWindow() end
        end
        C_Timer.After(0, capture)
        C_Timer.After(0.10, capture)
    elseif event == "TAXIMAP_CLOSED" then
        currentState.open = false
        currentState.generation = (currentState.generation or 0) + 1
        FlightMapWindow.closeActiveWindow()
    elseif event == "GOSSIP_SHOW" then
        FlightMapWindow.onGossipShow()
    end
end)

ns.OpenPreview = FlightMapWindow.openPreview
ns.Refresh = FlightMapWindow.refreshActiveView
ns.Build = FlightMapWindow.constructMainFrame
ns.RestoreDefaultFlightFrame = FlightMapWindow.restoreDefaultFlightFrames
ns.ScheduleRender = FlightMapWindow.scheduleRender
ns.SetEnabled = FlightMapWindow.assignEnabled
ns.ApplyAlpha = FlightMapWindow.commitAlpha
ns.ApplyPosition = FlightMapWindow.commitPosition
ns.Render = renderFlightMapCanvas
ns.RenderList = function() if paintList then paintList() end end
ns.GetMainFrame = function() return mainWindowFrame end
ns.GetListPanel = function() return destinationListPanel end
ns.GetSmartTripBanner = function() return smartTripBanner end
ns.GetSmartTripPulse = function() return smartTripPulseFrame end

if ns.SmartRouter and ns.SmartRouter.OnTripChanged then
    ns.SmartRouter.OnTripChanged(function()
        FlightMapWindow.syncSmartTripHighlight()
        if mainWindowFrame and mainWindowFrame:IsShown() and currentState.open then
            FlightMapWindow.scheduleRender()
        end
    end)
end

ns.RestoreBlizzard = ns.RestoreDefaultFlightFrame
FlightMapWindow.RestoreDefaultFlightFrame = ns.RestoreDefaultFlightFrame
