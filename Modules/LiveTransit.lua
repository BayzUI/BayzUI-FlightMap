local _, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local floor, abs, max, min, format, sort =
    math.floor, math.abs, math.max, math.min, string.format, table.sort

local Transit = ns.LiveTransit or {}
ns.LiveTransit = Transit
_G.BayzUI_LiveTransit = Transit

local PREFIX = "BZFL_TRN"
local CHANNEL_NAME = "bayzdata26"
local MAX_ANCHOR_AGE = 86400
local BROADCAST_COOLDOWN = 60
local DOCK_RADIUS = 0.055
local PIN_SIZE = 18

local ROUTES = {
    {
        id = "BB_RAT", kind = "boat", faction = "Neutral", cycle = 326, dock = 60,
        ko = "무법항 ↔ 톱니항", en = "Booty Bay ↔ Ratchet",
        a = { mapID = 1434, x = 0.258, y = 0.731, ko = "무법항", en = "Booty Bay" },
        b = { mapID = 1413, x = 0.637, y = 0.386, ko = "톱니항", en = "Ratchet" },
    },
    {
        id = "MEN_THE", kind = "boat", faction = "Alliance", cycle = 310, dock = 60,
        ko = "메네실 항구 ↔ 테라모어", en = "Menethil ↔ Theramore",
        a = { mapID = 1437, x = 0.050, y = 0.635, ko = "메네실 항구", en = "Menethil" },
        b = { mapID = 1445, x = 0.716, y = 0.565, ko = "테라모어", en = "Theramore" },
    },
    {
        id = "MEN_AUB", kind = "boat", faction = "Alliance", cycle = 296, dock = 60,
        ko = "메네실 항구 ↔ 아우버다인", en = "Menethil ↔ Auberdine",
        a = { mapID = 1437, x = 0.046, y = 0.571, ko = "메네실 항구", en = "Menethil" },
        b = { mapID = 1439, x = 0.324, y = 0.438, ko = "아우버다인", en = "Auberdine" },
    },
    {
        id = "AUB_RUT", kind = "boat", faction = "Alliance", cycle = 240, dock = 60,
        ko = "아우버다인 ↔ 루테란 마을", en = "Auberdine ↔ Rut'theran",
        a = { mapID = 1439, x = 0.332, y = 0.400, ko = "아우버다인", en = "Auberdine" },
        b = { mapID = 1438, x = 0.549, y = 0.968, ko = "루테란 마을", en = "Rut'theran" },
    },
    {
        id = "ORG_UC", kind = "zeppelin", faction = "Horde", cycle = 300, dock = 60,
        ko = "오그리마 ↔ 언더시티", en = "Orgrimmar ↔ Undercity",
        a = { mapID = 1411, x = 0.508, y = 0.138, ko = "오그리마", en = "Orgrimmar" },
        b = { mapID = 1420, x = 0.606, y = 0.588, ko = "언더시티", en = "Undercity" },
    },
    {
        id = "ORG_GG", kind = "zeppelin", faction = "Horde", cycle = 285, dock = 60,
        ko = "오그리마 ↔ 그롬골", en = "Orgrimmar ↔ Grom'gol",
        a = { mapID = 1411, x = 0.506, y = 0.138, ko = "오그리마", en = "Orgrimmar" },
        b = { mapID = 1434, x = 0.314, y = 0.297, ko = "그롬골", en = "Grom'gol" },
    },
    {
        id = "UC_GG", kind = "zeppelin", faction = "Horde", cycle = 292, dock = 60,
        ko = "언더시티 ↔ 그롬골", en = "Undercity ↔ Grom'gol",
        a = { mapID = 1420, x = 0.619, y = 0.591, ko = "언더시티", en = "Undercity" },
        b = { mapID = 1434, x = 0.316, y = 0.291, ko = "그롬골", en = "Grom'gol" },
    },
    {
        id = "SW_IF", kind = "tram", faction = "Alliance", cycle = 120, dock = 30,
        ko = "스톰윈드 ↔ 아이언포지 (지하철)", en = "Stormwind ↔ Ironforge (Tram)",
        a = { mapID = 1453, x = 0.639, y = 0.082, ko = "스톰윈드", en = "Stormwind" },
        b = { mapID = 1455, x = 0.762, y = 0.511, ko = "아이언포지", en = "Ironforge" },
    },
}

local ROUTE_BY_ID = {}
for i = 1, #ROUTES do
    ROUTE_BY_ID[ROUTES[i].id] = ROUTES[i]
end
Transit.ROUTES = ROUTES

local anchors = {}
local lastSentAt = {}
local dockSeen = {}
local lastCastAt = nil
local BOARD_WINDOW = { boat = 240, zeppelin = 240, tram = 420 }
local pinPool = {}
local prefixReady = false
local dockHud = nil

local function isSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function safeNum(v)
    if isSecret(v) then return nil end
    local n = tonumber(v)
    if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
    return n
end

local function safeStr(v)
    if type(v) ~= "string" or isSecret(v) or v == "" then return nil end
    return v
end

local function isEnabled()
    return not ns.DB or ns.DB.liveTransit ~= false
end

local function isKo()
    if ns.GetActiveLocaleKey then return ns.GetActiveLocaleKey() == "koKR" end
    return type(GetLocale) == "function" and GetLocale() == "koKR"
end

local function nowEpoch()
    if type(GetServerTime) == "function" then
        local ok, t = pcall(GetServerTime)
        t = ok and safeNum(t) or nil
        if t and t > 0 then return floor(t) end
    end
    return (type(time) == "function" and floor(time())) or 0
end

local function realmKey()
    local r = type(GetRealmName) == "function" and safeStr(GetRealmName()) or nil
    return r or "default"
end

local function savedStore()
    if type(ns.DB) ~= "table" then return nil end
    if type(ns.DB.transitAnchors) ~= "table" then ns.DB.transitAnchors = {} end
    local rk = realmKey()
    if type(ns.DB.transitAnchors[rk]) ~= "table" then ns.DB.transitAnchors[rk] = {} end
    return ns.DB.transitAnchors[rk]
end

local function loadSaved()
    local st = savedStore()
    if not st then return end
    local now = nowEpoch()
    for id, rec in pairs(st) do
        if ROUTE_BY_ID[id] and type(rec) == "table" and safeNum(rec.epoch) then
            if abs(now - rec.epoch) <= MAX_ANCHOR_AGE then
                if not anchors[id] or rec.epoch > anchors[id].epoch then
                    anchors[id] = {
                        side = rec.side == "b" and "b" or "a",
                        epoch = floor(rec.epoch),
                        cycle = safeNum(rec.cycle) or ROUTE_BY_ID[id].cycle,
                        source = rec.source or "saved",
                    }
                end
            else
                st[id] = nil
            end
        end
    end
end

local function ensurePrefix()
    if prefixReady then return true end
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        local ok = pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        if ok then prefixReady = true end
    end
    return prefixReady
end

function Transit.Encode(routeID, side, epoch, cycle)
    local r = ROUTE_BY_ID[routeID]
    if not r then return nil end
    side = (side == "b") and "b" or "a"
    epoch = floor(safeNum(epoch) or 0)
    cycle = floor(safeNum(cycle) or r.cycle)
    if epoch <= 0 or cycle < 60 or cycle > 900 then return nil end
    return format("TR|%s|%s|%d|%d", routeID, side, epoch, cycle)
end

function Transit.Decode(msg)
    local s = safeStr(msg)
    if not s or not s:find("^TR|") then return nil end
    local id, side, ep, cyc = s:match("^TR|([%w_]+)|([ab])|(%d+)|(%d+)$")
    if not id or not ROUTE_BY_ID[id] then return nil end
    local epoch, cycle = tonumber(ep), tonumber(cyc)
    if not epoch or epoch <= 0 or not cycle or cycle < 60 or cycle > 900 then return nil end
    return { id = id, side = side, epoch = epoch, cycle = cycle }
end

local function broadcastAnchor(routeID, rec)
    if InCombatLockdown and InCombatLockdown() then return false end
    if not ensurePrefix() or not (C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function") then
        return false
    end
    local now = nowEpoch()
    if (lastSentAt[routeID] or 0) + BROADCAST_COOLDOWN > now then return false end
    local payload = Transit.Encode(routeID, rec.side, rec.epoch, rec.cycle)
    if not payload then return false end
    lastSentAt[routeID] = now
    local sent = false
    if type(GetChannelName) == "function" then
        local okC, chID = pcall(GetChannelName, CHANNEL_NAME)
        chID = okC and safeNum(chID) or nil
        if chID and chID > 0 then
            pcall(C_ChatInfo.SendAddonMessage, PREFIX, payload, "CHANNEL", chID)
            sent = true
        end
    end
    if type(IsInGuild) == "function" and select(2, pcall(IsInGuild)) == true then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, payload, "GUILD")
        sent = true
    end
    return sent
end

function Transit.RecordArrival(routeID, side, epoch, source, cycleOverride)
    local r = ROUTE_BY_ID[routeID]
    if not r then return nil end
    side = (side == "b") and "b" or "a"
    local now = nowEpoch()
    epoch = floor(safeNum(epoch) or now)
    if epoch <= 0 or abs(now - epoch) > MAX_ANCHOR_AGE then return nil end

    local prev = anchors[routeID]
    local cycle = safeNum(cycleOverride) or (prev and prev.cycle) or r.cycle
    if not cycleOverride and prev and prev.side == side then
        local diff = epoch - prev.epoch
        if diff >= max(60, floor(r.cycle * 0.75)) and diff <= floor(r.cycle * 1.25) then
            cycle = diff
        end
    end
    cycle = max(60, min(900, floor(cycle)))
    if prev and prev.epoch >= epoch then
        return prev
    end

    local rec = { side = side, epoch = epoch, cycle = cycle, source = source or "live" }
    anchors[routeID] = rec
    local st = savedStore()
    if st then
        st[routeID] = { side = side, epoch = epoch, cycle = cycle, source = rec.source }
    end
    if source == "live" then
        broadcastAnchor(routeID, rec)
    end
    Transit.RenderPins()
    Transit.UpdateDockHUD()
    return rec
end

function Transit.OnAddonMessage(prefix, msg)
    if not isEnabled() or safeStr(prefix) ~= PREFIX then return false end
    local p = Transit.Decode(msg)
    if not p then return false end
    local rec = Transit.RecordArrival(p.id, p.side, p.epoch, "shared", p.cycle)
    return rec ~= nil
end

function Transit.Predict(routeID, side, now)
    local r = ROUTE_BY_ID[routeID]
    if not r then return nil end
    side = (side == "b") and "b" or "a"
    now = floor(safeNum(now) or nowEpoch())
    local a = anchors[routeID]
    if not a or not a.epoch or abs(now - a.epoch) > MAX_ANCHOR_AGE then
        return { route = r, side = side, status = "unknown", secondsLeft = nil, cycle = r.cycle, source = nil }
    end
    local cycle = a.cycle or r.cycle
    local anchorSideEpoch = a.epoch
    if a.side ~= side then
        anchorSideEpoch = anchorSideEpoch + floor(cycle * 0.5)
    end
    local elapsed = (now - anchorSideEpoch) % cycle
    if elapsed < 0 then elapsed = elapsed + cycle end
    if elapsed < r.dock then
        return {
            route = r, side = side, status = "docked",
            secondsLeft = r.dock - elapsed, cycle = cycle, source = a.source,
        }
    end
    return {
        route = r, side = side, status = "incoming",
        secondsLeft = cycle - elapsed, cycle = cycle, source = a.source,
    }
end

function Transit.FormatClock(sec)
    sec = max(0, floor(sec or 0))
    return format("%d:%02d", floor(sec / 60), sec % 60)
end

function Transit.StatusText(pred)
    local L = ns.L or {}
    if not pred or pred.status == "unknown" then
        return L.TRANSIT_WAIT or (isKo() and "첫 탑승·공유 대기" or "Waiting for live sync"), 0.65, 0.72, 0.78
    end
    local clk = Transit.FormatClock(pred.secondsLeft)
    if pred.status == "docked" then
        local fmt = L.TRANSIT_DOCKED_FMT or (isKo() and "정박 중 · %s 뒤 출발" or "Docked · departs %s")
        return format(fmt, clk), 0.28, 0.92, 0.48
    end
    local fmt = L.TRANSIT_INCOMING_FMT or (isKo() and "%s 뒤 도착" or "Arrives in %s")
    return format(fmt, clk), 1.00, 0.84, 0.30
end

local function playerMapPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = okM and safeNum(mapID) or nil
    if not mapID then return nil end
    local okP, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if not okP or type(pos) ~= "table" or type(pos.GetXY) ~= "function" then return floor(mapID), nil, nil end
    local okXY, x, y = pcall(pos.GetXY, pos)
    return floor(mapID), okXY and safeNum(x) or nil, okXY and safeNum(y) or nil
end

function Transit.NearbyDocks(mapID, x, y)
    if not (mapID and x and y) then return {} end
    local out = {}
    for i = 1, #ROUTES do
        local r = ROUTES[i]
        for _, side in ipairs({ "a", "b" }) do
            local pt = r[side]
            if pt.mapID == mapID then
                local dx, dy = x - pt.x, y - pt.y
                local d2 = dx * dx + dy * dy
                if d2 <= DOCK_RADIUS * DOCK_RADIUS then
                    out[#out + 1] = { route = r, side = side, dist2 = d2 }
                end
            end
        end
    end
    sort(out, function(a, b)
        if a.dist2 ~= b.dist2 then return a.dist2 < b.dist2 end
        return a.route.id < b.route.id
    end)
    return out
end

local DOCK_MAPS = {}
for i = 1, #ROUTES do
    DOCK_MAPS[ROUTES[i].a.mapID], DOCK_MAPS[ROUTES[i].b.mapID] = true, true
end

local function onTaxi()
    if type(UnitOnTaxi) ~= "function" then return false end
    local ok, on = pcall(UnitOnTaxi, "player")
    return ok and not isSecret(on) and on == true
end

local function forgetDocks()
    for id in pairs(dockSeen) do dockSeen[id] = nil end
end

-- An arrival counts only for someone who stood at the other dock a moment ago. A flight
-- path, a hearthstone or a portal between the same two zones is not a boat.
function Transit.TrackDock()
    if not isEnabled() or not (C_Map and C_Map.GetBestMapForUnit) then return end
    if onTaxi() then return forgetDocks() end
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    mapID = ok and safeNum(mapID) or nil
    if not mapID or not DOCK_MAPS[floor(mapID)] then return end
    local now = nowEpoch()
    local near = Transit.NearbyDocks(playerMapPos())
    for i = 1, #near do
        dockSeen[near[i].route.id] = { side = near[i].side, at = now }
    end
end

function Transit.OnZoneChanged()
    if not isEnabled() then return end
    local mapID, x, y = playerMapPos()
    if not mapID then return end
    if onTaxi() then
        forgetDocks()
    else
        local now = nowEpoch()
        for i = 1, #ROUTES do
            local r = ROUTES[i]
            local seen = dockSeen[r.id]
            local other = seen and (seen.side == "a" and "b" or "a")
            if other and r[other].mapID == mapID then
                dockSeen[r.id] = nil
                if now - seen.at <= BOARD_WINDOW[r.kind] then
                    Transit.RecordArrival(r.id, other, now, "live")
                end
            end
        end
        Transit.TrackDock()
    end
    Transit.UpdateDockHUD(mapID, x, y)
end

local function kindIcon(kind)
    if kind == "zeppelin" then return "Interface\\Icons\\INV_Misc_Airship_01"
    elseif kind == "tram" then return "Interface\\Icons\\INV_Misc_Gear_01" end
    return "Interface\\Icons\\INV_Helmet_66"
end

local function acquirePin(idx, parent)
    local pin = pinPool[idx]
    if pin then
        if pin:GetParent() ~= parent then pin:SetParent(parent) end
        return pin
    end
    if type(CreateFrame) ~= "function" then return nil end
    local ok, btn = pcall(CreateFrame, "Button", nil, parent)
    if not ok or not btn then return nil end
    btn:SetSize(PIN_SIZE, PIN_SIZE)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel(920)
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = tex
    btn:SetScript("OnEnter", function(self)
        local d = self.dockData
        if not d or not GameTooltip then return end
        local pred = Transit.Predict(d.route.id, d.side)
        local txt, r, g, b = Transit.StatusText(pred)
        local L = ns.L or {}
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(isKo() and d.route.ko or d.route.en, 0.52, 0.78, 1.0)
        GameTooltip:AddLine(txt, r, g, b)
        if pred and pred.source then
            local srcLabel = pred.source == "shared"
                and (L.TRANSIT_SRC_SHARED or (isKo() and "실시간 P2P 공유" or "Live P2P shared"))
                or (L.TRANSIT_SRC_LOCAL or (isKo() and "로컬 기록" or "Local record"))
            GameTooltip:AddLine(srcLabel, 0.65, 0.72, 0.78)
        end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
    pinPool[idx] = btn
    return btn
end

function Transit.FindForStop(mapID, x, y, kind)
    mapID = floor(safeNum(mapID) or 0)
    x = safeNum(x)
    y = safeNum(y)
    if mapID <= 0 or not x or not y then return nil end
    if x > 1 or y > 1 then x, y = x / 100, y / 100 end
    local wantKind = kind == "zepp" and "zeppelin" or kind
    local bestRoute, bestSide, bestDist2 = nil, nil, 0.06 * 0.06
    for i = 1, #ROUTES do
        local r = ROUTES[i]
        if not wantKind or r.kind == wantKind then
            for _, side in ipairs({ "a", "b" }) do
                local pt = r[side]
                if pt.mapID == mapID then
                    local dx, dy = x - pt.x, y - pt.y
                    local d2 = dx * dx + dy * dy
                    if d2 <= bestDist2 then
                        bestDist2 = d2
                        bestRoute, bestSide = r, side
                    end
                end
            end
        end
    end
    if not bestRoute then return nil end
    return bestRoute, bestSide
end

local function mapFinderOwnsTransitPins()
    local mfDB = rawget(_G, "BayzUI_MapFinderDB")
    if type(mfDB) ~= "table" or mfDB.showTransit == false then return false end
    local share = rawget(_G, "BayzUI_Share")
    if type(share) == "table" and type(share.MapMarksOn) == "function" then
        local ok, on = pcall(share.MapMarksOn)
        if ok and on == false then return false end
    end
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or rawget(_G, "IsAddOnLoaded")
    if type(isLoaded) == "function" then
        local ok, loaded = pcall(isLoaded, "BayzUI-MapFinder")
        return ok and loaded == true
    end
    return rawget(_G, "BayzUI_MapFinder") ~= nil
end

function Transit.RenderPins()
    for i = 1, #pinPool do pinPool[i]:Hide() end
    if not isEnabled() or mapFinderOwnsTransitPins() then return 0 end
    local wm = rawget(_G, "WorldMapFrame")
    if not (wm and type(wm.IsShown) == "function" and wm:IsShown() and type(wm.GetCanvas) == "function") then
        return 0
    end
    local mapID = type(wm.GetMapID) == "function" and safeNum(wm:GetMapID()) or nil
    if not mapID then return 0 end
    local canvas = wm:GetCanvas()
    if not canvas or type(canvas.GetWidth) ~= "function" then return 0 end
    local w, h = safeNum(canvas:GetWidth()), safeNum(canvas:GetHeight())
    if not w or not h or w <= 0 or h <= 0 then return 0 end

    local count = 0
    for i = 1, #ROUTES do
        local r = ROUTES[i]
        for _, side in ipairs({ "a", "b" }) do
            local pt = r[side]
            if pt.mapID == floor(mapID) then
                count = count + 1
                local pin = acquirePin(count, canvas)
                if pin then
                    pin.dockData = { route = r, side = side }
                    pin.icon:SetTexture(kindIcon(r.kind))
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", canvas, "TOPLEFT", pt.x * w, -pt.y * h)
                    pin:Show()
                end
            end
        end
    end
    return count
end

local function ensureDockHud()
    if dockHud then return dockHud end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local ok, f = pcall(CreateFrame, "Frame", "BayzUILiveTransitHUD", UIParent, "BackdropTemplate")
    if not ok or not f then ok, f = pcall(CreateFrame, "Frame", "BayzUILiveTransitHUD", UIParent) end
    if not ok or not f then return nil end
    f:SetSize(250, 38)
    f:SetPoint("TOP", UIParent, "TOP", 0, -96)
    if f.EnableMouse then f:EnableMouse(false) end
    if f.SetBackdrop then
        pcall(f.SetBackdrop, f, ns.BACKDROP or { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pcall(f.SetBackdropColor, f, 0.07, 0.09, 0.12, 0.92)
        pcall(f.SetBackdropBorderColor, f, 0.25, 0.36, 0.46, 0.92)
    end
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT", 8, -5)
    title:SetPoint("TOPRIGHT", -8, -5)
    if title.SetJustifyH then title:SetJustifyH("CENTER") end
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sub:SetPoint("BOTTOMLEFT", 8, 5)
    sub:SetPoint("BOTTOMRIGHT", -8, 5)
    if sub.SetJustifyH then sub:SetJustifyH("CENTER") end
    f.title, f.sub = title, sub
    f:Hide()
    dockHud = f
    return f
end

function Transit.UpdateDockHUD(mapID, x, y)
    if not isEnabled() then
        if dockHud then dockHud:Hide() end
        return false
    end
    if not mapID then mapID, x, y = playerMapPos() end
    local nearby = Transit.NearbyDocks(mapID, x, y)
    if #nearby == 0 then
        if dockHud then dockHud:Hide() end
        return false
    end
    local hud = ensureDockHud()
    if not hud then return false end
    local top = nearby[1]
    local pred = Transit.Predict(top.route.id, top.side)
    local txt, r, g, b = Transit.StatusText(pred)
    hud.title:SetText(isKo() and top.route.ko or top.route.en)
    hud.title:SetTextColor(0.86, 0.92, 0.98)
    hud.sub:SetText(txt)
    hud.sub:SetTextColor(r, g, b)
    hud:Show()
    return true
end

local evFrame = type(CreateFrame) == "function" and CreateFrame("Frame") or nil
if evFrame then
    for _, ev in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CHAT_MSG_ADDON",
        "PLAYER_LEAVING_WORLD" }) do
        pcall(evFrame.RegisterEvent, evFrame, ev)
    end
    if type(evFrame.RegisterUnitEvent) == "function" then
        pcall(evFrame.RegisterUnitEvent, evFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
    end
    evFrame:SetScript("OnEvent", function(_, ev, ...)
        if ev == "PLAYER_LOGIN" then
            ensurePrefix()
            loadSaved()
        elseif ev == "CHAT_MSG_ADDON" then
            Transit.OnAddonMessage(...)
        elseif ev == "UNIT_SPELLCAST_SUCCEEDED" then
            lastCastAt = nowEpoch()
        elseif ev == "PLAYER_LEAVING_WORLD" then
            if lastCastAt and nowEpoch() - lastCastAt <= 3 then forgetDocks() end
        else
            Transit.OnZoneChanged()
        end
    end)
    if C_Timer and type(C_Timer.NewTicker) == "function" then
        pcall(C_Timer.NewTicker, 1.0, function()
            Transit.TrackDock()
            if dockHud and dockHud:IsShown() then Transit.UpdateDockHUD() end
        end)
    end
end

local wm = rawget(_G, "WorldMapFrame")
if wm and type(wm.HookScript) == "function" then
    pcall(wm.HookScript, wm, "OnShow", Transit.RenderPins)
    if type(hooksecurefunc) == "function" and type(wm.OnMapChanged) == "function" then
        pcall(hooksecurefunc, wm, "OnMapChanged", Transit.RenderPins)
    end
end
