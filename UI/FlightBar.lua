local ADDON_NAME, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local InFlightTimerBar = ns.InFlightTimerBar or {}
ns.InFlightTimerBar = InFlightTimerBar

local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local STYLE = ns.STYLE
local L = ns.L
local BACKDROP = ns.BACKDROP
local ICON_FILE = ns.ICON_FILE
local ICON_FALLBACK = ns.ICON_FALLBACK
local resolveFiniteNumber = ns.IsFiniteNumber
local shortName = ns.ExtractShortStationName
local composeTime = ns.FormatFlightDurationText
local composeClock = ns.FormatSecondsAsClock
local printAddonChatMessage = ns.Print
local estimateFlightDuration = ns.EstimateRouteFlightDuration
local computeHopDistanceRatios = ns.CalculateRouteHopProgressFractions

local flightTimerBarFrame
local pending
local isKoLocale
local SOON_DEFAULT, SOON_MIN, SOON_MAX = 15, 5, 120

function ns.GetActiveFlightStatus()
    if not (pending and pending.start) then return nil end
    local now = GetTime and GetTime() or 0
    local elapsed = max(0, now - pending.start)
    local total = pending.total
    local remain = (resolveFiniteNumber(total) and total > 0) and max(0, total - elapsed) or nil
    return {
        dest = pending.dest,
        elapsed = elapsed,
        total = total,
        remain = remain,
        recorded = pending.recorded == true,
    }
end

function InFlightTimerBar.saveActiveFlight()
    if not (ns.DB and pending and pending.start) then return end
    local nowEpoch = time and time()
    if not nowEpoch then return end
    ns.DB.activeFlight = {
        key = pending.key, nodeKey = pending.nodeKey, dest = pending.dest, dist = pending.dist, hops = pending.hops,
        hopFractions = pending.hopFractions, speedKey = pending.speedKey,
        speedMultiplier = pending.speedMultiplier, total = pending.total, recorded = pending.recorded,
        earlyLanding = pending.earlyLanding, noRecord = pending.noRecord, special = pending.special,
        startEpoch = nowEpoch - (GetTime() - pending.start),
    }
end

function InFlightTimerBar.clearActiveFlight()
    if ns.DB then ns.DB.activeFlight = nil end
end

function InFlightTimerBar.soonSeconds()
    local v = ns.DB and tonumber(ns.DB.soonAlertSeconds)
    if not v then return SOON_DEFAULT end
    return max(SOON_MIN, min(SOON_MAX, floor(v)))
end

function InFlightTimerBar.persistBarPosition()
    local anchorTarget, _, relativePoint, coordX, coordY = flightTimerBarFrame:GetPoint(1)
    if anchorTarget then ns.DB.barPoint = { anchorTarget, relativePoint, coordX, coordY } end
end

function InFlightTimerBar.ensureFlightTimerBar()
    if flightTimerBarFrame then return end
    flightTimerBarFrame = CreateFrame("Frame", "BayzUIFlightMapBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    flightTimerBarFrame:SetSize(330, 32)
    flightTimerBarFrame:SetFrameStrata("MEDIUM")
    flightTimerBarFrame:SetClampedToScreen(true)
    flightTimerBarFrame:SetMovable(true)
    flightTimerBarFrame:EnableMouse(true)
    flightTimerBarFrame:RegisterForDrag("LeftButton")
    flightTimerBarFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    flightTimerBarFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        InFlightTimerBar.persistBarPosition()
    end)
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Panel) == "function" then
        flightTimerBarFrame.lookPanel = look.Panel(flightTimerBarFrame, "window")
        if type(look.WindowRim) == "function" then
            flightTimerBarFrame.lookRim = look.WindowRim(flightTimerBarFrame, STYLE.accent)
        end
    elseif flightTimerBarFrame.SetBackdrop then
        flightTimerBarFrame:SetBackdrop(BACKDROP)
        flightTimerBarFrame:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.94)
        flightTimerBarFrame:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
    end
    flightTimerBarFrame:SetScript("OnEnter", function(self)
        if self.lookRim and self.lookRim.SetLit then self.lookRim:SetLit(true) end
        if not GameTooltip then return end
        local ko = isKoLocale()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("BayzUI - Flight Map", STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
        if pending and pending.dest then
            local line = shortName(pending.dest)
            if pending.total and pending.total > 0 and pending.start then
                local remain = max(0, pending.total - ((GetTime and GetTime() or 0) - pending.start))
                line = line .. " · " .. composeClock(remain)
            end
            GameTooltip:AddLine(line, 1, 1, 1)
        end
        local api = rawget(_G, "BayzUI_FlightMapAPI")
        local trip = type(api) == "table" and type(api.GetActiveTrip) == "function" and select(2, pcall(api.GetActiveTrip)) or nil
        if type(trip) == "table" and (trip.label or trip.nodeName) then
            local tLabel = trip.label or shortName(trip.nodeName)
            GameTooltip:AddLine((ko and "도착 후 복원 핀: " or "Queued Waypoint: ") .. tostring(tLabel), 1.0, 0.84, 0.28, true)
        end
        local fmWin = ns.FlightMapWindow
        if fmWin and type(fmWin.FormatWorldBuffLines) == "function" then
            local okWB, wb = pcall(fmWin.FormatWorldBuffLines, nil)
            if okWB and type(wb) == "table" and type(wb.lines) == "table" and #wb.lines > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(wb.header or (ko and "월드 버프 대기시간" or "World Buff Cooldowns"), 1.0, 0.84, 0.28)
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
        GameTooltip:AddLine(ko and "드래그: 비행 바 이동" or "Drag: Move flight bar", STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
        GameTooltip:Show()
    end)
    flightTimerBarFrame:SetScript("OnLeave", function(self)
        if self.lookRim and self.lookRim.SetLit then self.lookRim:SetLit(false) end
        if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)

    local iconTex = flightTimerBarFrame:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(22, 22)
    iconTex:SetPoint("LEFT", flightTimerBarFrame, "LEFT", 6, 0)
    if iconTex:SetTexture(ICON_FILE.REACHABLE) == false then iconTex:SetTexture(ICON_FALLBACK.REACHABLE) end

    local sbVal = CreateFrame("StatusBar", nil, flightTimerBarFrame)
    sbVal:SetPoint("TOPLEFT", flightTimerBarFrame, "TOPLEFT", 32, -6)
    sbVal:SetPoint("BOTTOMRIGHT", flightTimerBarFrame, "BOTTOMRIGHT", -6, 6)
    if type(look) == "table" and type(look.Fill) == "function" then
        pcall(look.Fill, sbVal)
    elseif type(look) == "table" and type(look.FILL) == "string" then
        sbVal:SetStatusBarTexture(look.FILL)
    else
        sbVal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    end
    sbVal:SetStatusBarColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    sbVal:SetMinMaxValues(0, 1)
    local sbgRim = sbVal:CreateTexture(nil, "BACKGROUND", nil, -2)
    sbgRim:SetPoint("TOPLEFT", sbVal, "TOPLEFT", -1, 1)
    sbgRim:SetPoint("BOTTOMRIGHT", sbVal, "BOTTOMRIGHT", 1, -1)
    sbgRim:SetColorTexture(0.04, 0.06, 0.08, 0.95)
    local sbg = sbVal:CreateTexture(nil, "BACKGROUND", nil, -1)
    sbg:SetAllPoints()
    sbg:SetColorTexture(0.06, 0.09, 0.12, 0.92)
    flightTimerBarFrame.status = sbVal

    flightTimerBarFrame.dest = sbVal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    flightTimerBarFrame.dest:SetPoint("LEFT", sbVal, "LEFT", 6, 0)
    flightTimerBarFrame.dest:SetJustifyH("LEFT")
    flightTimerBarFrame.dest:SetTextColor(1, 1, 1)
    flightTimerBarFrame.time = sbVal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    flightTimerBarFrame.time:SetPoint("RIGHT", sbVal, "RIGHT", -6, 0)
    flightTimerBarFrame.time:SetJustifyH("RIGHT")
    flightTimerBarFrame.time:SetTextColor(1, 0.98, 0.90)
    flightTimerBarFrame.dest:SetPoint("RIGHT", flightTimerBarFrame.time, "LEFT", -6, 0)
    if flightTimerBarFrame.dest.SetWordWrap then flightTimerBarFrame.dest:SetWordWrap(false) end
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, flightTimerBarFrame.dest, "outline", { height = 11 })
        pcall(look.Text, flightTimerBarFrame.time, "outline", { height = 11 })
    elseif ns.SetFontSize then
        ns.SetFontSize(flightTimerBarFrame.dest, 11, "OUTLINE")
        ns.SetFontSize(flightTimerBarFrame.time, 11, "OUTLINE")
    end

    InFlightTimerBar.ensureMiniGamesPill()

    local tripBadge = CreateFrame("Frame", "BayzUIFlightMapBarTripBadge", flightTimerBarFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    tripBadge:SetHeight(16)
    tripBadge:SetPoint("BOTTOMLEFT", flightTimerBarFrame, "TOPLEFT", 0, 2)
    if tripBadge.SetBackdrop then
        tripBadge:SetBackdrop(BACKDROP)
        tripBadge:SetBackdropColor(0.18, 0.14, 0.05, 0.94)
        tripBadge:SetBackdropBorderColor(0.95, 0.78, 0.25, 0.90)
    end
    tripBadge.label = tripBadge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tripBadge.label:SetPoint("LEFT", 6, 0)
    tripBadge.label:SetPoint("RIGHT", -6, 0)
    tripBadge.label:SetJustifyH("LEFT")
    if tripBadge.label.SetWordWrap then tripBadge.label:SetWordWrap(false) end
    tripBadge.label:SetTextColor(1.0, 0.88, 0.42)
    tripBadge:Hide()
    flightTimerBarFrame.tripBadge = tripBadge

    flightTimerBarFrame:ClearAllPoints()
    local anchorPoint = ns.DB.barPoint
    if type(anchorPoint) == "table" and anchorPoint[1] then
        flightTimerBarFrame:SetPoint(anchorPoint[1], UIParent, anchorPoint[2] or anchorPoint[1], anchorPoint[3] or 0, anchorPoint[4] or 0)
    else
        flightTimerBarFrame:SetPoint("TOP", UIParent, "TOP", 0, -140)
    end
    flightTimerBarFrame:Hide()
end

isKoLocale = function()
    if type(ns.GetActiveLocaleKey) == "function" then
        local ok, loc = pcall(ns.GetActiveLocaleKey)
        if ok and type(loc) == "string" then return loc == "koKR" end
    end
    return type(GetLocale) == "function" and GetLocale() == "koKR"
end

local function isMiniGamesOpen(mg)
    if type(mg) ~= "table" then return false end
    if type(mg.IsOpen) == "function" then
        local ok, open = pcall(mg.IsOpen)
        if ok then return open and true or false end
    end
    local winName = type(mg.windowName) == "string" and mg.windowName or "BayzUIMiniGamesWindow"
    local win = mg.window or rawget(_G, winName)
    if type(win) == "table" and type(win.IsShown) == "function" then
        local ok, shown = pcall(win.IsShown, win)
        if ok then return shown and true or false end
    end
    return false
end

function InFlightTimerBar.ensureMiniGamesPill()
    if not flightTimerBarFrame then return nil end
    local mg = rawget(_G, "BayzUI_MiniGames")
    if type(mg) ~= "table" or type(mg.Toggle) ~= "function" then return nil end
    if flightTimerBarFrame.games then return flightTimerBarFrame.games end

    local games = CreateFrame("Button", "BayzUIFlightMapBarMiniGames", flightTimerBarFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
    games:SetHeight(28)
    games:SetPoint("LEFT", flightTimerBarFrame, "RIGHT", 5, 0)
    games.label = games:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    games.label:SetPoint("CENTER", 0, 0)
    games.label:SetJustifyH("CENTER")
    if games.label.SetWordWrap then games.label:SetWordWrap(false) end
    games.t = games.label
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.Text) == "function" then
        pcall(look.Text, games.label, "outline", { height = 11 })
    end
    games.label:SetTextColor(1, 0.90, 0.56)

    if ns.Skin and ns.Skin.Button then
        pcall(ns.Skin.Button, games, "gold")
    elseif type(look) == "table" and type(look.Plate) == "function" then
        games.plate = look.Plate(games, "orange")
    elseif games.SetBackdrop then
        games:SetBackdrop(BACKDROP)
        games:SetBackdropColor(0.212, 0.165, 0.094, 0.96)
        games:SetBackdropBorderColor(0.898, 0.690, 0.290, 1)
    end

    local activeBar = games:CreateTexture(nil, "OVERLAY", nil, 3)
    activeBar:SetPoint("BOTTOMLEFT", games, "BOTTOMLEFT", 1, 1)
    activeBar:SetPoint("BOTTOMRIGHT", games, "BOTTOMRIGHT", -1, 1)
    activeBar:SetHeight(2)
    activeBar:SetColorTexture(1, 0.847, 0.227, 1)
    activeBar:Hide()
    games.activeBar = activeBar

    games:HookScript("OnMouseDown", function(self)
        self.label:SetPoint("CENTER", 1, -1)
    end)
    games:HookScript("OnMouseUp", function(self)
        self.label:SetPoint("CENTER", 0, 0)
    end)
    games:HookScript("OnEnter", function(self)
        if self.plate and self.plate.SetRim then self.plate:SetRim("yellow") end
        if GameTooltip then
            local ko = isKoLocale()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(ko and "미니게임" or "Mini Games", 1, 0.847, 0.227)
            GameTooltip:AddLine(ko and "클릭: 비행 중 미니게임 열기/닫기 (/bzgames)" or "Click: Toggle Mini Games while flying (/bzgames)", STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
            GameTooltip:Show()
        end
    end)
    games:HookScript("OnLeave", function(self)
        self.label:SetPoint("CENTER", 0, 0)
        InFlightTimerBar.syncMiniGamesPill()
        if GameTooltip and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    games:SetScript("OnClick", function()
        local liveMg = rawget(_G, "BayzUI_MiniGames")
        if type(liveMg) == "table" and type(liveMg.Toggle) == "function" then
            pcall(liveMg.Toggle)
        end
        InFlightTimerBar.syncMiniGamesPill()
    end)
    flightTimerBarFrame.games = games
    return games
end

function InFlightTimerBar.syncMiniGamesPill()
    if not flightTimerBarFrame then return end
    local mg = rawget(_G, "BayzUI_MiniGames")
    local enabled = (not ns.DB or ns.DB.flightBarMiniGames ~= false)
        and type(mg) == "table" and type(mg.Toggle) == "function"
    if not enabled then
        if flightTimerBarFrame.games then flightTimerBarFrame.games:Hide() end
        return
    end
    local games = InFlightTimerBar.ensureMiniGamesPill()
    if not games then return end
    local label = (type(mg.T) == "function" and select(2, pcall(mg.T, "title")))
        or (isKoLocale() and "미니게임" or "Mini Games")
    if type(label) ~= "string" or label == "" then
        label = isKoLocale() and "미니게임" or "Mini Games"
    end
    games.label:SetText(label)
    local getW = games.label.GetUnboundedStringWidth or games.label.GetStringWidth
    local tw = (type(getW) == "function" and tonumber(getW(games.label))) or 48
    games:SetWidth(max(66, ceil(tw + 20)))
    local active = isMiniGamesOpen(mg)
    if games.activeBar then games.activeBar:SetShown(active) end
    if games.plate and games.plate.SetRim then
        games.plate:SetRim(active and "yellow" or nil)
    end
    if active then
        games.label:SetTextColor(1, 0.98, 0.84)
    else
        games.label:SetTextColor(1, 0.88, 0.54)
    end
    games:Show()
end

function InFlightTimerBar.stopsText(elapsed)
    local stops = (pending.hops or 0) - 1
    if stops < 1 then return "" end
    local passed
    if pending.hopFractions and pending.total and pending.total > 0 then
        local windowFrame = elapsed / pending.total
        passed = 0
        for index = 1, stops do if windowFrame >= pending.hopFractions[index] then passed = index end end
        return "  |cffaaaaaa" .. L.BAR_STOPS:format(min(passed + 1, stops), stops) .. "|r"
    end
    return "  |cffaaaaaa" .. L.BAR_STOPS_N:format(stops) .. "|r"
end

function InFlightTimerBar.refreshFlightTimerBar(now)
    if not (flightTimerBarFrame and pending and pending.start) then return end
    local elapsed = now - pending.start
    flightTimerBarFrame.dest:SetText(shortName(pending.dest) .. InFlightTimerBar.stopsText(elapsed))
    if flightTimerBarFrame.tripBadge then
        local api = rawget(_G, "BayzUI_FlightMapAPI")
        local trip = type(api) == "table" and type(api.GetActiveTrip) == "function" and select(2, pcall(api.GetActiveTrip)) or nil
        if type(trip) == "table" and (trip.label or trip.nodeName) then
            local ko = isKoLocale()
            local wpName = trip.label or shortName(trip.nodeName)
            flightTimerBarFrame.tripBadge.label:SetText((ko and "도착 핀: " or "Pin: ") .. tostring(wpName))
            local getW = flightTimerBarFrame.tripBadge.label.GetUnboundedStringWidth or flightTimerBarFrame.tripBadge.label.GetStringWidth
            local tw = (type(getW) == "function" and tonumber(getW(flightTimerBarFrame.tripBadge.label))) or 80
            flightTimerBarFrame.tripBadge:SetWidth(max(72, min(260, ceil(tw + 14))))
            flightTimerBarFrame.tripBadge:Show()
        else
            flightTimerBarFrame.tripBadge:Hide()
        end
    end
    if pending.total and pending.total > 0 then
        local remain = pending.total - elapsed
        flightTimerBarFrame.status:SetValue(min(1, elapsed / pending.total))
        if remain <= 0 then
            flightTimerBarFrame.time:SetText(L.BAR_SOON)
        else
            local left = pending.recorded and composeClock(remain) or L.APPROX:format(composeClock(remain))

            if date and time then
                left = left .. "  |cffbbbbbb" .. L.BAR_ETA:format(date("%H:%M", time() + floor(remain + 0.5))) .. "|r"
            end
            flightTimerBarFrame.time:SetText(left)
        end
    else
        flightTimerBarFrame.status:SetValue(1)
        flightTimerBarFrame.time:SetText(composeClock(elapsed))
    end
end

function InFlightTimerBar.displayFlightTimerBar()
    if not (ns.DB.flightBar and pending) then return end
    InFlightTimerBar.ensureFlightTimerBar()
    flightTimerBarFrame.dest:SetText(shortName(pending.dest))
    flightTimerBarFrame.status:SetValue(0)
    InFlightTimerBar.syncMiniGamesPill()
    flightTimerBarFrame:Show()
    InFlightTimerBar.refreshFlightTimerBar(pending.start or GetTime())
end

function InFlightTimerBar.concealFlightTimerBar()
    if flightTimerBarFrame then flightTimerBarFrame:Hide() end
end

function InFlightTimerBar.checkArrivingSoon(now)
    if not (ns.DB and ns.DB.soonAlert and pending and pending.start and not pending.soonFired) then return end
    local total = pending.total
    if not (resolveFiniteNumber(total) and total > 0) then return end
    local seconds = InFlightTimerBar.soonSeconds()

    if total <= seconds + 5 then pending.soonFired = true return end
    local remain = total - (now - pending.start)
    if remain > seconds then return end
    pending.soonFired = true
    if remain <= 0 then return end
    printAddonChatMessage(L.MSG_SOON:format(shortName(pending.dest), floor(remain + 0.5)))
    if PlaySound then
        local soundID = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
        pcall(PlaySound, soundID, "Master")
    end
    if FlashClientIcon then pcall(FlashClientIcon) end
end

function InFlightTimerBar.triggerArrivalNotification()
    if not ns.DB.arrivalAlert then return end
    if PlaySound then
        local entityID = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960
        pcall(PlaySound, entityID, "Master")
    end
    if FlashClientIcon then pcall(FlashClientIcon) end
end

local TAKEOFF_WINDOW = 5
local TAKEOFF_TIMEOUT = 15
local NOT_ON_TAXI_GRACE = 3
local TICK = 0.2

local watcher = CreateFrame("Frame")
watcher:Hide()
local elapsedAcc = 0

function InFlightTimerBar.endTracking()
    pending = nil
    InFlightTimerBar.clearActiveFlight()
    InFlightTimerBar.concealFlightTimerBar()
    watcher:Hide()
end

function InFlightTimerBar.startFlight(now)
    if not pending or pending.start then return end
    pending.start = now
    InFlightTimerBar.saveActiveFlight()
    InFlightTimerBar.displayFlightTimerBar()
end

function InFlightTimerBar.finishFlight(now)
    if not (pending and pending.start) then return end

    if not pending.seenOnTaxi then
        InFlightTimerBar.endTracking()
        return
    end
    local dur = now - pending.start
    if pending.special then
        InFlightTimerBar.finishSpecialFlight(dur)
        return
    end

    local arrived = not pending.earlyLanding
    if pending.noRecord then
        if arrived then InFlightTimerBar.triggerArrivalNotification() end
        arrived = false
    end
    if arrived and dur >= 5 and dur <= 3600 and ns.DB then
        local updatedVal = floor(dur + 0.5)
        local previousVal = ns.DB.times[pending.key]
        ns.DB.times[pending.key] = updatedVal

        if pending.nodeKey then
            if type(ns.DB.nodeTimes) ~= "table" then ns.DB.nodeTimes = {} end
            ns.DB.nodeTimes[pending.nodeKey] = updatedVal
        end
        if pending.dist and pending.dist > 0 then
            local measured = pending.dist / dur / (pending.speedMultiplier or 1)
            local previous = ns.DB.flightSpeeds[pending.speedKey]
            if not resolveFiniteNumber(previous) or previous < 8 or previous > 120 then previous = nil end
            if measured >= 8 and measured <= 120 and
                (not resolveFiniteNumber(previous) or (measured >= previous * .75 and measured <= previous * 1.33)) then
                ns.DB.flightSpeeds[pending.speedKey] = resolveFiniteNumber(previous) and
                    (previous * .75 + measured * .25) or measured
            end
        end
        if not previousVal or abs(previousVal - updatedVal) >= 3 then
            printAddonChatMessage(L.MSG_RECORDED:format(shortName(pending.dest), composeTime(dur)))
        end
        InFlightTimerBar.triggerArrivalNotification()
    end
    InFlightTimerBar.endTracking()
    if ns.SmartRouter and ns.SmartRouter.OnFlightLanded then
        pcall(ns.SmartRouter.OnFlightLanded)
    end
end

local function playerSpot()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okMap, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not okMap or type(mapID) ~= "number" or (issecretvalue and issecretvalue(mapID)) then return nil end
    local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not okPos or not pos then return nil end
    local x, y = pos.x, pos.y
    if type(x) ~= "number" or type(y) ~= "number" or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return nil end
    return mapID, x, y
end

local function landingName()
    local name
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
        local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
        local info = ok and type(mapID) == "number" and C_Map.GetMapInfo(mapID)
        name = info and info.name
    end
    if (type(name) ~= "string" or name == "") and GetZoneText then name = GetZoneText() end
    if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
    return name
end

local SPECIAL_GOSSIP_FLIGHTS = {
    [11798] = { destKey = "DEST_THUNDER_BLUFF", est = 70 },
    [11800] = { destKey = "DEST_RUTHERAN", est = 85 },
}

local preFlightAnchor

local function npcIdFromUnit(unit)
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
    local kind, _, _, _, _, idStr = guid:match("^([^-]+)-([^-]+)-([^-]+)-([^-]+)-([^-]+)-(%d+)")
    if kind == "Creature" or kind == "Vehicle" then
        return tonumber(idStr)
    end
    return nil
end

function InFlightTimerBar.noteGossipAnchor(npcID, mapID, x, y, now)
    local t = now or (GetTime and GetTime() or 0)
    if mapID == nil then mapID, x, y = playerSpot() end
    if npcID == nil then npcID = npcIdFromUnit("npc") end
    if npcID or mapID then
        preFlightAnchor = { npcID = npcID, mapID = mapID, x = x, y = y, time = t }
    end
end

function InFlightTimerBar.startSpecialFlight(now, midFlight)
    if pending or not (ns.DB and UnitOnTaxi and UnitOnTaxi("player")) then return end
    local anchor = (not midFlight and preFlightAnchor and (now - (preFlightAnchor.time or 0)) <= 15) and preFlightAnchor or nil
    local npcID = anchor and anchor.npcID or nil
    local mapID, x, y
    if anchor and anchor.mapID then
        mapID, x, y = anchor.mapID, anchor.x, anchor.y
    elseif not midFlight then
        mapID, x, y = playerSpot()
    end

    local npcKey = npcID and ("npc:" .. tostring(npcID)) or nil
    local spotKey = (mapID and x and y) and string.format("%d:%d:%d", mapID, floor(x * 50 + 0.5), floor(y * 50 + 0.5)) or nil
    local key = npcKey or spotKey
    if type(ns.DB.specialFlights) ~= "table" then ns.DB.specialFlights = {} end
    local known = (npcKey and ns.DB.specialFlights[npcKey]) or (spotKey and ns.DB.specialFlights[spotKey])
    local preset = npcID and SPECIAL_GOSSIP_FLIGHTS[npcID] or nil
    local presetDest = preset and preset.destKey and L[preset.destKey] or nil
    pending = {
        special = true, key = key, spotKey = spotKey, npcID = npcID, t0 = now, start = now, seenOnTaxi = true,
        noRecord = midFlight and true or nil,
        dest = (type(known) == "table" and known.dest) or presetDest or L.BAR_FLYING,
        total = (type(known) == "table" and tonumber(known.time)) or (preset and preset.est) or nil,
        recorded = type(known) == "table" and true or false,
    }
    preFlightAnchor = nil
    InFlightTimerBar.saveActiveFlight()
    elapsedAcc = 0
    watcher:Show()
    InFlightTimerBar.displayFlightTimerBar()
end

function InFlightTimerBar.finishSpecialFlight(dur)
    local key, arrived = pending.key, not pending.earlyLanding and not pending.noRecord
    if arrived and key and dur >= 5 and dur <= 3600 and ns.DB then
        if type(ns.DB.specialFlights) ~= "table" then ns.DB.specialFlights = {} end
        local preset = pending.npcID and SPECIAL_GOSSIP_FLIGHTS[pending.npcID] or nil
        local presetDest = preset and preset.destKey and L[preset.destKey] or nil
        local dest = landingName() or presetDest or pending.dest
        ns.DB.specialFlights[key] = { time = floor(dur + 0.5), dest = dest }
        if pending.spotKey and pending.spotKey ~= key then
            ns.DB.specialFlights[pending.spotKey] = { time = floor(dur + 0.5), dest = dest }
        end
        printAddonChatMessage(L.MSG_RECORDED:format(shortName(dest), composeTime(dur)))
        InFlightTimerBar.triggerArrivalNotification()
    end
    preFlightAnchor = nil
    InFlightTimerBar.endTracking()
    if ns.SmartRouter and ns.SmartRouter.OnFlightLanded then
        pcall(ns.SmartRouter.OnFlightLanded)
    end
end

watcher:SetScript("OnUpdate", function(self, elapsed)
    elapsedAcc = elapsedAcc + (elapsed or 0)
    if elapsedAcc < TICK then return end
    elapsedAcc = 0
    if not pending then
        InFlightTimerBar.concealFlightTimerBar()
        self:Hide()
        return
    end
    local now = GetTime()
    local isPlayerInFlight = UnitOnTaxi("player")
    if isPlayerInFlight then pending.seenOnTaxi = true end
    if not pending.start then

        if isPlayerInFlight then
            InFlightTimerBar.startFlight(now)
        elseif now - pending.t0 > TAKEOFF_TIMEOUT then
            pending = nil
            self:Hide()
        end
    elseif isPlayerInFlight then
        InFlightTimerBar.refreshFlightTimerBar(now)
        InFlightTimerBar.checkArrivingSoon(now)
    elseif pending.seenOnTaxi or now - pending.start > NOT_ON_TAXI_GRACE then

        InFlightTimerBar.finishFlight(now)
    else
        InFlightTimerBar.refreshFlightTimerBar(now)
    end
end)

local controlFrame = CreateFrame("Frame")
pcall(controlFrame.RegisterEvent, controlFrame, "PLAYER_CONTROL_LOST")
pcall(controlFrame.RegisterEvent, controlFrame, "PLAYER_CONTROL_GAINED")
pcall(controlFrame.RegisterEvent, controlFrame, "GOSSIP_SHOW")
controlFrame:SetScript("OnEvent", function(_, event)
    if event == "GOSSIP_SHOW" then
        InFlightTimerBar.noteGossipAnchor()
        return
    end
    if not pending then
        if event == "PLAYER_CONTROL_LOST" and C_Timer and UnitOnTaxi then
            local now = GetTime()
            if not preFlightAnchor or (now - (preFlightAnchor.time or 0)) > 15 then
                InFlightTimerBar.noteGossipAnchor(nil, nil, nil, nil, now)
            end
            local tries = 0
            local function check()
                tries = tries + 1
                if pending then return end
                if UnitOnTaxi("player") then
                    InFlightTimerBar.startSpecialFlight(GetTime())
                elseif tries < 10 then
                    C_Timer.After(0.5, check)
                end
            end
            C_Timer.After(0.3, check)
        end
        return
    end
    local now = GetTime()
    if event == "PLAYER_CONTROL_LOST" then
        if not pending.start and now - pending.t0 < TAKEOFF_WINDOW then
            InFlightTimerBar.startFlight(now)
        end
    elseif event == "PLAYER_CONTROL_GAINED" then
        if pending.start and not UnitOnTaxi("player") then
            InFlightTimerBar.finishFlight(now)
        end
    end
end)

function InFlightTimerBar.restoreActiveFlight(isReload)
    local saved = ns.DB and ns.DB.activeFlight
    if type(saved) ~= "table" then return false end
    if pending then return true end
    if not (UnitOnTaxi and UnitOnTaxi("player")) then return false end
    local startEpoch = tonumber(saved.startEpoch)
    local nowEpoch = time and time()
    local elapsed = startEpoch and nowEpoch and (nowEpoch - startEpoch)
    if not (elapsed and elapsed >= 0 and elapsed <= 3600 and type(saved.dest) == "string") then
        InFlightTimerBar.clearActiveFlight()
        return true
    end
    local now = GetTime()
    pending = {
        key = saved.key, nodeKey = type(saved.nodeKey) == "string" and saved.nodeKey or nil,
        dest = saved.dest, dist = tonumber(saved.dist), hops = tonumber(saved.hops),
        hopFractions = type(saved.hopFractions) == "table" and saved.hopFractions or nil,
        speedKey = saved.speedKey, speedMultiplier = tonumber(saved.speedMultiplier),
        total = tonumber(saved.total), recorded = saved.recorded, earlyLanding = saved.earlyLanding,
        noRecord = saved.noRecord or not isReload, special = saved.special,
        t0 = now, start = now - elapsed, restored = true, seenOnTaxi = true,
    }

    local total = pending.total
    if resolveFiniteNumber(total) and total - elapsed <= InFlightTimerBar.soonSeconds() then pending.soonFired = true end
    if not pending.key and not pending.special then pending.noRecord = true end
    InFlightTimerBar.saveActiveFlight()
    elapsedAcc = 0
    watcher:Show()
    InFlightTimerBar.displayFlightTimerBar()
    return true
end

local restoreFrame = CreateFrame("Frame")
restoreFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
restoreFrame:SetScript("OnEvent", function(_, _, isInitialLogin, isReloadingUi)
    if not (ns.DB and type(ns.DB.activeFlight) == "table") then
        if C_Timer and UnitOnTaxi then
            C_Timer.After(1, function()
                if pending or not UnitOnTaxi("player") then return end

                InFlightTimerBar.startSpecialFlight(GetTime(), true)
            end)
        end
        return
    end
    local isReload = isReloadingUi and not isInitialLogin

    local tries = 0
    local function attempt()
        tries = tries + 1
        if InFlightTimerBar.restoreActiveFlight(isReload) then return end
        if tries < 6 then
            C_Timer.After(1, attempt)
        elseif not pending then
            InFlightTimerBar.clearActiveFlight()
        end
    end
    attempt()
end)

if hooksecurefunc and TakeTaxiNode then
    hooksecurefunc("TakeTaxiNode", function(slot)
        local recordEntry = ns.snap and ns.snap.bySlot[slot]
        if not (recordEntry and recordEntry.type == "REACHABLE" and ns.snap.current and GetTime and UnitOnTaxi) then return end
        local grandTotal, recorded = estimateFlightDuration(recordEntry)
        ns.DB.recent[ns.snap.current] = recordEntry.name
        pending = {
            key = recordEntry.timeKey, nodeKey = recordEntry.nodeKey, dest = recordEntry.name, dist = recordEntry.dist,
            hops = recordEntry.hops, hopFractions = computeHopDistanceRatios(recordEntry),
            speedKey=ns.snap.speedKey, speedMultiplier=ns.snap.speedMultiplier,
            total = grandTotal, recorded = recorded, t0 = GetTime(),
        }
        InFlightTimerBar.clearActiveFlight()
        elapsedAcc = 0
        watcher:Show()
    end)
end

if hooksecurefunc and TaxiRequestEarlyLanding then
    hooksecurefunc("TaxiRequestEarlyLanding", function()
        if pending then
            pending.earlyLanding = true
            InFlightTimerBar.saveActiveFlight()
        end
    end)
end

function ns.ApplyFlightTimerBarLayout()
    if not (ns.DB and ns.DB.flightBar) then
        InFlightTimerBar.concealFlightTimerBar()
    elseif pending and pending.start then
        InFlightTimerBar.displayFlightTimerBar()
    else
        InFlightTimerBar.syncMiniGamesPill()
    end
end

ns.SyncFlightBarMiniGames = InFlightTimerBar.syncMiniGamesPill

function ns.ResetFlightTimerBarPosition()
    if flightTimerBarFrame then
        local p = ns.DB and ns.DB.barPoint
        flightTimerBarFrame:ClearAllPoints()
        if type(p) == "table" and p[1] then
            flightTimerBarFrame:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
        else
            flightTimerBarFrame:SetPoint("TOP", UIParent, "TOP", 0, -140)
        end
    end
end

ns.StartInFlightProgressTimer = InFlightTimerBar.displayFlightTimerBar
ns.StopInFlightProgressTimer = InFlightTimerBar.concealFlightTimerBar

InFlightTimerBar.ApplyFlightTimerBarLayout = ns.ApplyFlightTimerBarLayout
InFlightTimerBar.StopInFlightProgressTimer = ns.StopInFlightProgressTimer
InFlightTimerBar.ResetFlightTimerBarPosition = ns.ResetFlightTimerBarPosition
InFlightTimerBar.StartInFlightProgressTimer = ns.StartInFlightProgressTimer
