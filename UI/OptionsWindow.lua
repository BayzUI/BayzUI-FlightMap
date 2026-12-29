local _, ns = ...
local ipairs, pcall, rawget, tonumber, tostring, type =
    ipairs, pcall, rawget, tonumber, tostring, type
local floor, max, min = math.floor, math.max, math.min

local PANEL_LANG_INDEX = { deDE = 1, frFR = 2, esES = 3, esMX = 3, ruRU = 4, zhCN = 5, zhTW = 6, de = 1, fr = 2, es = 3, ru = 4 }
local function panelText(code, ko, en, others)
    if code == "koKR" or code == "ko" then return ko end
    local index = PANEL_LANG_INDEX[code or ""]
    return (index and others and others[index]) or en
end

local SettingsDialog = ns.SettingsDialog or {}
ns.SettingsDialog = SettingsDialog

local STYLE = ns.STYLE
local L = ns.L
local MEDIA = ns.MEDIA
local LANG_OPTIONS = ns.LANG_OPTIONS
local FLIGHT_TIPS_KO = ns.FLIGHT_TIPS_KO
local FLIGHT_TIPS_EN = ns.FLIGHT_TIPS_EN
local currentState = ns.cur
local resolveActiveLocaleKey = ns.GetActiveLocaleKey
local printAddonChatMessage = ns.Print
local refreshActiveView = function() if ns.Refresh then ns.Refresh() end end
local assignEnabled = function(on) if ns.SetEnabled then ns.SetEnabled(on) end end
local commitBarSetting = function() if ns.ApplyFlightTimerBarLayout then ns.ApplyFlightTimerBarLayout() end end
local commitAlpha = function() if ns.ApplyAlpha then ns.ApplyAlpha() end end
local commitPosition = function() if ns.ApplyPosition then ns.ApplyPosition() end end
local renderFlightMapCanvas = function() if ns.Render then ns.Render() end end
local paintList = function() if ns.RenderList then ns.RenderList() end end
local constructMainFrame = function() if ns.Build then return ns.Build() end end
local restoreDefaultFlightFrames = function() if ns.RestoreDefaultFlightFrame then ns.RestoreDefaultFlightFrame() end end
local scheduleRender = function() if ns.ScheduleRender then ns.ScheduleRender() end end

local settingsWin, canvasHandle

local LANGUAGE_NAMES = {
    koKR = "한국어", enUS = "English", deDE = "Deutsch", frFR = "Français",
    esES = "Español", ruRU = "Русский", zhCN = "简体中文", zhTW = "繁體中文",
}

local function tr(ko, en)
    return resolveActiveLocaleKey() == "koKR" and ko or en
end

function SettingsDialog.languageName(key)
    if key == "auto" then return L.LANG_AUTO end
    return LANGUAGE_NAMES[key] or key
end

function SettingsDialog.openDonateDialog()
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.OpenDonate) == "function" then
        lib.OpenDonate({
            url = ns.DONATE_URL,
            icon = MEDIA .. "Icon",
            text = tr,
        })
    end
end
ns.ShowDonate = SettingsDialog.openDonateDialog

function SettingsDialog.resolveOpt(key)
    if key == "scale" then return floor(ns.DB.scale * 100 + 0.5) end
    if key == "alpha" then return floor((1 - ns.DB.alpha) * 100 + 0.5) end
    if key == "labelSize" then return ns.DB.labelSize end
    if key == "labelCompact" then return ns.DB.labelCompact ~= false end
    if key == "dungeonNames" then return ns.DB.dungeonNames ~= false end
    if key == "hideMapNames" then
        return not (ns.DB.labels or ns.DB.zoneNames or (ns.DB.dungeonNames ~= false))
    end
    return ns.DB[key] and true or false
end

function SettingsDialog.assignOpt(key, value)
    if key == "enabled" then
        assignEnabled(value)
    elseif key == "hideMapNames" then
        local show = not (value and true or false)
        ns.DB.labels = show
        ns.DB.zoneNames = show
        ns.DB.dungeonNames = show
        refreshActiveView()
        if settingsWin then settingsWin:Refresh() end
    elseif key == "worldMapFlights" then
        ns.DB.worldMapFlights = value and true or false
        if ns.RefreshWorldMap then ns.RefreshWorldMap() end
        local mf = rawget(_G, "BayzUI_MapFinder")
        if type(mf) == "table" and type(mf.RefreshServiceNpcPins) == "function" then
            pcall(mf.RefreshServiceNpcPins)
        end
    elseif key == "worldMapAutoAlign" then
        ns.DB.worldMapAutoAlign = value and true or false
        if _G.BayzUIWorldMapDock and _G.BayzUIWorldMapDock.Layout then
            _G.BayzUIWorldMapDock:Layout()
        end
        if ns.RefreshWorldMap then ns.RefreshWorldMap() end
    elseif key == "showList" then
        ns.DB.showList = value and true or false
        if ns.GetMainFrame() and ns.GetMainFrame():IsShown() and currentState.nodes then renderFlightMapCanvas() end
    elseif key == "pulse" then
        ns.DB.pulse = value and true or false
        if ns.PulseAnimationDriver then ns.PulseAnimationDriver:Place() end
    elseif key == "scale" then
        ns.DB.scale = value / 100
        scheduleRender()
    elseif key == "alpha" then
        ns.DB.alpha = 1 - value / 100
        commitAlpha()
    elseif key == "labelSize" then
        ns.DB.labelSize = value
        scheduleRender()
    elseif key == "flightBar" then
        ns.DB.flightBar = value and true or false
        commitBarSetting()
    else
        ns.DB[key] = value and true or false
        refreshActiveView()
    end
end

function SettingsDialog.syncAllLocaleUI()
    if settingsWin then settingsWin:Refresh() end
    if canvasHandle and canvasHandle.Refresh then canvasHandle.Refresh() end
    if ns.GetMainFrame() and ns.GetMainFrame():IsShown() and currentState.open then
        constructMainFrame()
    elseif paintList then
        paintList()
    end
    if ns.RefreshWorldMap then
        ns.RefreshWorldMap()
    end
    if ns.SyncFlightBarMiniGames then
        ns.SyncFlightBarMiniGames()
    end
end
ns.RefreshAllLocaleUI = SettingsDialog.syncAllLocaleUI

ns.WorldMapSettingControls = {
    { SetChecked = function() if settingsWin then settingsWin:Refresh() end end },
}

local function tipOf(key, subKey)
    return function()
        local loc = resolveActiveLocaleKey()
        local hasKo = (loc == "koKR")
        local otherTips = ns.FLIGHT_TIPS_OTHER and ns.FLIGHT_TIPS_OTHER[loc]
        return (hasKo and FLIGHT_TIPS_KO and FLIGHT_TIPS_KO[key])
            or (otherTips and otherTips[key])
            or (FLIGHT_TIPS_EN and FLIGHT_TIPS_EN[key])
            or (subKey and L[subKey])
            or nil
    end
end

local function flightLiveSummary()
    local line1, line2 = {}, {}
    local totalNodes, reachNodes = 0, 0
    if ns.snap and type(ns.snap.list) == "table" then
        for _, nd in ipairs(ns.snap.list) do
            if not nd.placeholder then
                totalNodes = totalNodes + 1
                if nd.type == "REACHABLE" then reachNodes = reachNodes + 1 end
            end
        end
    end
    line1[#line1 + 1] = string.format(tr("지점: %d/%d", "Nodes: %d/%d"), reachNodes, totalNodes)
    local flight = ns.GetActiveFlightStatus and ns.GetActiveFlightStatus()
    if flight and flight.dest then
        local shortDest = (ns.ExtractShortStationName and ns.ExtractShortStationName(flight.dest)) or flight.dest
        local eta = (flight.remain and ns.FormatSecondsAsClock and ns.FormatSecondsAsClock(flight.remain)) or "-"
        line1[#line1 + 1] = string.format(tr("비행 중: %s (%s)", "Flying: %s (%s)"), tostring(shortDest), eta)
    else
        line1[#line1 + 1] = tr("비행 중: 대기", "Flying: idle")
    end
    local rec = 0
    if ns.FlightMapWindow and ns.FlightMapWindow.countRecordedFlightTimes then
        rec = ns.FlightMapWindow.countRecordedFlightTimes()
    elseif ns.DB and type(ns.DB.times) == "table" then
        for _, v in pairs(ns.DB.times) do
            if type(v) == "number" and v > 0 then rec = rec + 1 end
        end
    end
    line2[#line2 + 1] = string.format(tr("기록: %d개", "Recorded: %d"), rec)
    local trip = ns.SmartRouter and ns.SmartRouter.GetActiveTrip and ns.SmartRouter.GetActiveTrip() or nil
    if trip and (trip.nodeName or trip.label) then
        local dest = (ns.ExtractShortStationName and ns.ExtractShortStationName(trip.nodeName or trip.label)) or (trip.nodeName or trip.label)
        line2[#line2 + 1] = tr("추천 경로: ", "Smart Trip: ") .. tostring(dest)
    else
        line2[#line2 + 1] = tr("추천 경로: 없음", "Smart Trip: none")
    end
    return table.concat(line1, "  ·  ") .. "\n" .. table.concat(line2, "  ·  ")
end

local function ensureWindow()
    if settingsWin then return settingsWin end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) ~= "table" or type(lib.New) ~= "function" then return nil end

    local langOptions = function()
        local out = {}
        for i, item in ipairs(LANG_OPTIONS or {}) do
            out[i] = { value = item.key, text = SettingsDialog.languageName(item.key) }
        end
        return out
    end

    local function toggleRow(key, labelKey, subKey, needFn, needNote)
        return {
            kind = "toggle",
            key = key,
            text = function() return L[labelKey] end,
            tip = function()
                local base = tipOf(key, subKey)()
                if needFn and type(ns[needFn]) == "function" then
                    local ok, has = pcall(ns[needFn])
                    if not (ok and has == true) and needNote and L[needNote] then
                        return (base and (base .. "\n") or "") .. L[needNote]
                    end
                end
                return base
            end,
            enabled = needFn and function()
                local fn = ns[needFn]
                if type(fn) ~= "function" then return true end
                local ok, has = pcall(fn)
                return ok and has == true
            end or nil,
            get = function() return SettingsDialog.resolveOpt(key) and true or false end,
            set = function(v) SettingsDialog.assignOpt(key, v and true or false) end,
        }
    end

    settingsWin = lib.New({
        name = "BayzUIFlightMapSettings",
        title = "BayzUI - Flight Map",
        subtitle = function() return L.SETTINGS end,
        icon = MEDIA .. "Icon",
        accent = STYLE.accent,
        text = tr,
        place = function() return ns.DB and ns.DB.settingsPoint end,
        onMove = function(p, rp, x, y)
            if ns.DB then ns.DB.settingsPoint = { p, rp, x, y } end
        end,
        tabs = {
            {
                key = "basic",
                text = { "기본·비행", "Basic & Flight" },
                sections = {
                    {
                        column = 1,
                        text = function() return L.HEAD_BASIC end,
                        rows = {
                            { kind = "note", key = "liveSummary", lines = 2,
                                text = flightLiveSummary },
                            { kind = "choice", key = "lang", list = true,
                                text = function() return L.OPT_LANG end,
                                options = langOptions,
                                get = function() return (ns.DB and ns.DB.lang) or "auto" end,
                                set = function(key)
                                    if not ns.DB then return end
                                    ns.DB.lang = key
                                    SettingsDialog.syncAllLocaleUI()
                                end },
                            toggleRow("enabled", "OPT_ENABLED"),
                            toggleRow("skipGossip", "OPT_SKIP", "OPT_SKIP_SUB"),
                            toggleRow("confirmFlight", "OPT_CONFIRM"),
                            { kind = "number", key = "scale",
                                text = function() return L.OPT_SCALE end,
                                min = 50, max = 120, step = 5, bigStep = 10,
                                get = function() return SettingsDialog.resolveOpt("scale") end,
                                format = function(v) return tostring(v) .. "%" end,
                                set = function(v) SettingsDialog.assignOpt("scale", v) end },
                            { kind = "number", key = "alpha",
                                text = function() return L.OPT_ALPHA end,
                                min = 0, max = 70, step = 5, bigStep = 10,
                                get = function() return SettingsDialog.resolveOpt("alpha") end,
                                format = function(v) return tostring(v) .. "%" end,
                                set = function(v) SettingsDialog.assignOpt("alpha", v) end },
                            { kind = "number", key = "labelSize",
                                text = function() return L.OPT_FONT end,
                                min = 8, max = 14, step = 1, bigStep = 2,
                                get = function() return SettingsDialog.resolveOpt("labelSize") end,
                                set = function(v) SettingsDialog.assignOpt("labelSize", v) end },
                        },
                    },
                    {
                        column = 2,
                        text = function() return L.HEAD_FLIGHT end,
                        rows = {
                            toggleRow("flightBar", "OPT_BAR", "OPT_BAR_SUB"),
                            { kind = "toggle", key = "flightBarMiniGames",
                                text = { "비행 바에 미니게임 바로가기 표시", "Show Mini Games button on Flight Bar" },
                                tip = { "비행 중 진행 바 옆에 1클릭 미니게임 실행 버튼을 표시합니다.", "Shows a 1-click Mini Games quick-launch pill beside the active flight bar." },
                                hidden = function() return type(rawget(_G, "BayzUI_MiniGames")) ~= "table" end,
                                get = function() return not ns.DB or ns.DB.flightBarMiniGames ~= false end,
                                set = function(v)
                                    if ns.DB then ns.DB.flightBarMiniGames = v and true or false end
                                    commitBarSetting()
                                end },
                            toggleRow("arrivalAlert", "OPT_ALERT"),
                            toggleRow("soonAlert", "OPT_SOON"),
                            toggleRow("newPathAlert", "OPT_NEWPATH"),
                            { kind = "toggle", key = "liveTransit",
                                text = function() return L.OPT_LIVE_TRANSIT or tr("배·비행선·지하철 실시간 시간표", "Live boat, zeppelin & tram timetable") end,
                                tip = function() return L.OPT_LIVE_TRANSIT_TIP or tr("부두 근처와 세계지도에 배·비행선·깊은굴 지하철 도착 카운트다운을 P2P 공유로 표시합니다.", "Shows P2P-synced arrival countdowns for boats, zeppelins, and the Deeprun Tram near docks and on the World Map.") end,
                                get = function() return not ns.DB or ns.DB.liveTransit ~= false end,
                                set = function(v)
                                    if ns.DB then ns.DB.liveTransit = v and true or false end
                                    if ns.LiveTransit then
                                        pcall(ns.LiveTransit.RenderPins)
                                        pcall(ns.LiveTransit.UpdateDockHUD)
                                    end
                                end },
                            { kind = "action", key = "preview",
                                text = { "비행 지도 미리보기 (/bzfl preview)", "Open Flight Map Preview" },
                                hidden = function() return type(ns.OpenPreview) ~= "function" end,
                                run = function() if ns.OpenPreview then ns.OpenPreview("kal") end end },
                            { kind = "action", key = "minigames", tone = "gold",
                                text = { "미니게임 (/bzgames)", "Mini Games (/bzgames)" },
                                hidden = function() return type(rawget(_G, "BayzUI_MiniGames")) ~= "table" end,
                                run = function()
                                    local mg = rawget(_G, "BayzUI_MiniGames")
                                    if type(mg) == "table" and type(mg.Toggle) == "function" then pcall(mg.Toggle) end
                                end },
                            { kind = "action", key = "restoreDefault",
                                text = function() return L.BTN_DEFAULT or tr("기본 비행 지도로 열기", "Use Default Flight Frame") end,
                                hidden = function() return not currentState.open end,
                                run = function(w)
                                    if w then w:Close() end
                                    if ns.GetMainFrame() then ns.GetMainFrame():Hide() end
                                    restoreDefaultFlightFrames()
                                end },
                            { kind = "action", key = "resetPos", tone = "steel",
                                text = { "창·버튼 위치 초기화", "Reset Window Position" },
                                run = function(w)
                                    if ns.DB then
                                        ns.DB.point, ns.DB.barPoint, ns.DB.scale = nil, nil, 1.0
                                        if ns.DB.firstLayout then ns.FirstLayout(ns.DB) end
                                        ns.DB.worldMapControlPoint = nil
                                        ns.DB.worldMapAutoAlign = true
                                        ns.DB.settingsPoint = nil
                                    end
                                    if ns.ResetFlightTimerBarPosition then ns.ResetFlightTimerBarPosition() end
                                    if ns.GetMainFrame() then commitPosition() end
                                    if _G.BayzUIWorldMapDock and _G.BayzUIWorldMapDock.Layout then
                                        _G.BayzUIWorldMapDock:Layout()
                                    end
                                    if ns.RefreshWorldMap then ns.RefreshWorldMap() end
                                    if w then w:ResetPlace() end
                                    printAddonChatMessage(L.MSG_RESET)
                                end },
                            { kind = "donate", key = "donate", run = function() SettingsDialog.openDonateDialog() end },
                        },
                    },
                },
            },
            {
                key = "map",
                text = function() return L.HEAD_MAP end,
                sections = {
                    {
                        column = 1,
                        text = { "비행 지도 표시", "Flight Map Display" },
                        rows = {
                            toggleRow("hideMapNames", "OPT_HIDE_NAMES"),
                            toggleRow("labels", "OPT_LABELS"),
                            toggleRow("labelCompact", "OPT_LABEL_COMPACT"),
                            toggleRow("zoneNames", "OPT_ZONENAMES"),
                            toggleRow("dungeonNames", "OPT_DUNGEONNAMES"),
                            toggleRow("crop", "OPT_CROP"),
                            toggleRow("showUnreachable", "OPT_ALL"),
                            toggleRow("showList", "OPT_LIST", "OPT_LIST_SUB"),
                            toggleRow("pulse", "OPT_PULSE"),
                            toggleRow("worldArt", "OPT_WORLDART"),
                        },
                    },
                    {
                        column = 2,
                        text = { "세계지도·부가 표식", "World Map & Markers" },
                        rows = {
                            toggleRow("worldMapFlights", "OPT_WORLDMAP"),
                            { kind = "multi", key = "factions", columns = 3,
                                options = function()
                                    local wm = L.WM or {}
                                    return {
                                        { value = 2, text = wm.alliance or "Alliance", color = { 0.35, 0.72, 1.00 } },
                                        { value = 1, text = wm.horde or "Horde",       color = { 1.00, 0.35, 0.30 } },
                                        { value = 0, text = wm.neutral or "Neutral",   color = { 1.00, 0.84, 0.28 } },
                                    }
                                end,
                                get = function(fid)
                                    local fOpts = ns.GetWorldMapFactionSettings and ns.GetWorldMapFactionSettings()
                                    return fOpts and fOpts[fid] == true or false
                                end,
                                set = function(fid, on)
                                    local fOpts = ns.GetWorldMapFactionSettings and ns.GetWorldMapFactionSettings()
                                    if fOpts then fOpts[fid] = on and true or false end
                                    if ns.RefreshWorldMap then ns.RefreshWorldMap() end
                                end },
                            toggleRow("worldMapAutoAlign", "OPT_AUTOALIGN"),
                            toggleRow("questMarks", "OPT_QUESTMARKS", nil, "HasQuestTurnInData", "OPT_QUESTMARKS_NEED"),
                            toggleRow("dungeonMarks", "OPT_DUNGEONMARKS"),
                            toggleRow("autoSearch", "OPT_AUTOSEARCH", "OPT_AUTOSEARCH_SUB"),
                        },
                    },
                },
            },
        },
    })
    return settingsWin
end

local function toggleSettingsPopup()
    local w = ensureWindow()
    if w then w:Toggle() end
end

local function closeSettingsPopup()
    if settingsWin then settingsWin:Close() end
end

ns.ToggleSettingsPopup = toggleSettingsPopup
ns.CloseSettingsPopup = closeSettingsPopup
SettingsDialog.launchOptionsPanel = toggleSettingsPopup

function SettingsDialog.registerOptionsPanel()
    if canvasHandle then return canvasHandle.Frame and canvasHandle.Frame() or nil end
    local lib = rawget(_G, "BayzUISettings")
    if type(lib) == "table" and type(lib.RegisterCanvas) == "function" then
        canvasHandle = lib.RegisterCanvas({
            name = "BayzUI - Flight Map",
            frameName = "BayzUIFlightMapOptionsPanel",
            icon = MEDIA .. "Icon",
            accent = STYLE.accent,
            command = "/bzfl",
            text = tr,
            desc = function()
                return panelText(resolveActiveLocaleKey(),
                    "비행 조련사의 비행 지점 이름·요금·소요 시간과 세계지도 비행 조련사 위치를 표시합니다.",
                    "Displays flight point names, fares, flight times, and world map flight master locations.",
                    {
                        "Zeigt Namen, Kosten und Flugzeiten der Flugpunkte sowie die Flugmeister auf der Weltkarte.",
                        "Affiche le nom, le prix et la durée des vols, ainsi que les maîtres de vol sur la carte du monde.",
                        "Muestra nombres, tarifas y duración de los vuelos, y los maestros de vuelo en el mapa del mundo.",
                        "Показывает названия точек полёта, стоимость, время в пути и распорядителей полётов на карте мира.",
                        "显示飞行点名称、费用、飞行时间以及世界地图上的飞行管理员位置。",
                        "顯示飛行點名稱、費用、飛行時間以及世界地圖上的飛行管理員位置。",
                    })
            end,
            openText = function() return (L.SETTINGS or "설정") .. " (/bzfl)" end,
            onOpen = function() toggleSettingsPopup() end,
            hint = function()
                return panelText(resolveActiveLocaleKey(),
                    "채팅창에 /bzfl 또는 /bzfl config를 입력해도 열립니다.",
                    "Type /bzfl or /bzfl config in chat to open settings.",
                    {
                        "Du kannst die Einstellungen auch mit /bzfl oder /bzfl config im Chat öffnen.",
                        "Vous pouvez aussi ouvrir les options en tapant /bzfl ou /bzfl config dans le chat.",
                        "También puedes abrir las opciones escribiendo /bzfl o /bzfl config en el chat.",
                        "Настройки также открываются командой /bzfl или /bzfl config в чате.",
                        "也可以在聊天框输入 /bzfl 或 /bzfl config 打开设置。",
                        "也可以在聊天框輸入 /bzfl 或 /bzfl config 開啟設定。",
                    })
            end,
        })
        return canvasHandle and canvasHandle.Frame and canvasHandle.Frame() or nil
    end
end
ns.RegisterOptionsPanel = SettingsDialog.registerOptionsPanel

function SettingsDialog.formatBooleanStateLabel(v) return v and L.ON or L.OFF end

function SettingsDialog.toggleBooleanOption(key, msg)
    SettingsDialog.assignOpt(key, not ns.DB[key])
    printAddonChatMessage(msg:format(SettingsDialog.formatBooleanStateLabel(ns.DB[key])))
end

local LANG_ALIASES = {
    auto = "auto",
    ko = "koKR", kokr = "koKR", kr = "koKR",
    en = "enUS", enus = "enUS", engb = "enUS",
    de = "deDE", dede = "deDE",
    fr = "frFR", frfr = "frFR",
    es = "esES", eses = "esES", esmx = "esMX",
    ru = "ruRU", ruru = "ruRU",
    zhcn = "zhCN", cn = "zhCN", zh = "zhCN",
    zhtw = "zhTW", tw = "zhTW",
}

SLASH_BAYZUIFLIGHTMAP1 = "/bzfl"
SLASH_BAYZUIFLIGHTMAP2 = "/efm"
SLASH_BAYZUIFLIGHTMAP3 = "/bayzuiflightmap"
SLASH_BAYZUIFLIGHTMAP4 = "/비행지도"
SlashCmdList.BAYZUIFLIGHTMAP = function(msg)
    msg = ((msg or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    local numericVal = tonumber(rest)
    if cmd == "on" or cmd == "off" then
        assignEnabled(cmd == "on")
        printAddonChatMessage(L.MSG_ENABLED:format(SettingsDialog.formatBooleanStateLabel(ns.DB.enabled)))
    elseif cmd == "lang" or cmd == "language" or cmd == "언어" then
        local targetKey = LANG_ALIASES[(rest or ""):lower()]
        if targetKey then
            ns.DB.lang = targetKey
            SettingsDialog.syncAllLocaleUI()
            printAddonChatMessage(L.MSG_LANG:format(targetKey == "auto" and (L.LANG_AUTO .. " (" .. resolveActiveLocaleKey() .. ")") or targetKey))
        else
            printAddonChatMessage("Usage: /bzfl lang [auto|ko|en|de|fr|es|ru|zhcn|zhtw]")
        end
    elseif cmd == "" or cmd == "config" or cmd == "options" or cmd == "settings" or cmd == "설정" then
        SettingsDialog.launchOptionsPanel()
    elseif cmd == "skip" then
        SettingsDialog.toggleBooleanOption("skipGossip", L.MSG_SKIP)
    elseif cmd == "labels" then
        SettingsDialog.toggleBooleanOption("labels", L.MSG_LABELS)
    elseif cmd == "names" or cmd == "이름" then
        local nextHide = not SettingsDialog.resolveOpt("hideMapNames")
        SettingsDialog.assignOpt("hideMapNames", nextHide)
        printAddonChatMessage((L.MSG_HIDE_NAMES or "Hide all map names: %s"):format(SettingsDialog.formatBooleanStateLabel(nextHide)))
    elseif cmd == "crop" then
        SettingsDialog.toggleBooleanOption("crop", L.MSG_CROP)
    elseif cmd == "all" then
        SettingsDialog.toggleBooleanOption("showUnreachable", L.MSG_ALL)
    elseif cmd == "bar" then
        SettingsDialog.toggleBooleanOption("flightBar", L.MSG_BAR)
    elseif cmd == "alert" then
        SettingsDialog.toggleBooleanOption("arrivalAlert", L.MSG_ALERT)
    elseif cmd == "soon" then
        if numericVal then
            ns.DB.soonAlertSeconds = max(5, min(120, floor(numericVal)))
            ns.DB.soonAlert = true
        else
            ns.DB.soonAlert = not ns.DB.soonAlert
        end
        if settingsWin then settingsWin:Refresh() end
        printAddonChatMessage(L.MSG_SOON_SET:format(SettingsDialog.formatBooleanStateLabel(ns.DB.soonAlert),
            tonumber(ns.DB.soonAlertSeconds) or 15))
    elseif cmd == "list" then
        SettingsDialog.toggleBooleanOption("showList", L.MSG_LIST)
    elseif cmd == "scale" then
        if numericVal then
            if numericVal <= 2 then numericVal = numericVal * 100 end
            SettingsDialog.assignOpt("scale", max(50, min(120, numericVal)))
        end
        printAddonChatMessage(L.MSG_SCALE:format(SettingsDialog.resolveOpt("scale")))
    elseif cmd == "alpha" then
        if numericVal then SettingsDialog.assignOpt("alpha", max(0, min(70, numericVal))) end
        printAddonChatMessage(L.MSG_ALPHA:format(SettingsDialog.resolveOpt("alpha")))
    elseif cmd == "reset" then
        ns.DB.point, ns.DB.barPoint, ns.DB.scale = nil, nil, 1.0
        if ns.DB.firstLayout then ns.FirstLayout(ns.DB) end
        if ns.ResetFlightTimerBarPosition then ns.ResetFlightTimerBarPosition() end
        if ns.GetMainFrame() then commitPosition() end
        printAddonChatMessage(L.MSG_RESET)
        refreshActiveView()
    elseif cmd == "fx" or cmd == "효과" then
        ns.DB.seasonFx = ns.DB.seasonFx == false and true or false
        printAddonChatMessage("season fx: " .. (ns.DB.seasonFx and "ON" or "OFF"))
        if ns.ScheduleRender then ns.ScheduleRender() end
    elseif cmd == "season" or cmd == "계절" then
        local pick = (rest or ""):lower()
        local ok = { auto = true, spring = true, summer = true, autumn = true, winter = true, parchment = true, plain = true }
        if ok[pick] then
            ns.DB.season = pick ~= "plain" and pick or nil
            printAddonChatMessage("season: " .. pick)
            if ns.Refresh then ns.Refresh() end
        else
            printAddonChatMessage("/bzfl season [plain|auto|spring|summer|autumn|winter|parchment]  (" .. tostring(ns.DB.season or "plain") .. ")")
        end
    elseif cmd == "edit" or cmd == "편집" then
        local Extras = ns.FlightMapExtras
        if Extras then
            if (rest or ""):lower() == "reset" then
                Extras.ResetSpots()
                printAddonChatMessage("label positions: reset")
            else
                Extras.editMode = not Extras.editMode
                printAddonChatMessage("label edit: " .. (Extras.editMode and "ON (drag the names)" or "OFF"))
            end
            if ns.ScheduleRender then ns.ScheduleRender() end
        end
    elseif cmd == "preview" or cmd == "미리보기" then
        if not (ns.OpenPreview and ns.OpenPreview(rest)) then
            printAddonChatMessage("/bzfl preview [kal|ek]")
        end
    elseif cmd == "donate" or cmd == "후원" then
        SettingsDialog.openDonateDialog()
    else
        printAddonChatMessage(L.MSG_ENABLED:format(SettingsDialog.formatBooleanStateLabel(ns.DB.enabled)))
        for _, line in ipairs(L.HELP) do
            ns.PrintRaw("  " .. line)
        end
    end
end
