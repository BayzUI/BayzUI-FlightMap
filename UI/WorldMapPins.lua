local ADDON_NAME, ns = ...

local function bzMapOn(sharedOnly)
    local share = _G.BayzUI_Share
    local fn = type(share) == "table" and share[sharedOnly and "SharedMarksOn" or "MapMarksOn"]
    if type(fn) ~= "function" then return true end
    local ok, on = pcall(fn)
    return not ok or on ~= false
end

local CreateFrame = (ns.GamePad and ns.GamePad.MakeFrame) or CreateFrame

local PANEL_LANG_INDEX = { deDE = 1, frFR = 2, esES = 3, esMX = 3, ruRU = 4, zhCN = 5, zhTW = 6, de = 1, fr = 2, es = 3, ru = 4 }
local function panelText(code, ko, en, others)
    if code == "koKR" or code == "ko" then return ko end
    local index = PANEL_LANG_INDEX[code or ""]
    return (index and others and others[index]) or en
end
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local function acquirePin(map, template, ...)
    local pad = ns.GamePad
    if pad and pad.AcquireMapPin then return pad.AcquireMapPin(map, template, ...) end
    return map:AcquirePin(template, ...)
end
local function removePins(map, template)
    local pad = ns.GamePad
    if pad and pad.RemoveMapPins then return pad.RemoveMapPins(map, template) end
    map:RemoveAllPinsByTemplate(template)
end

local WorldMapPinProvider = ns.WorldMapPinProvider or {}
ns.WorldMapPinProvider = WorldMapPinProvider
local PIN = "BayzUIFlightMapPinTemplate"

local FLIGHT_FACTION = Enum and Enum.FlightPathFaction or {}
local FACTION_NEUTRAL = FLIGHT_FACTION.Neutral or 0
local FACTION_HORDE = FLIGHT_FACTION.Horde or 1
local FACTION_ALLIANCE = FLIGHT_FACTION.Alliance or 2

local STYLE = ns.STYLE or {
    bgPrimary   = { 0.071, 0.094, 0.122, 0.96 },
    bgSecondary = { 0.114, 0.157, 0.192, 0.94 },
    border      = { 0.204, 0.298, 0.357, 1.00 },
    textBody    = { 0.929, 0.957, 0.969, 1.00 },
    textMuted   = { 0.655, 0.725, 0.773, 1.00 },
    accent      = { 0.522, 0.725, 1.000, 1.00 },
}

function WorldMapPinProvider.resolveText()
    if ns.GetWorldMapText then
        return ns.GetWorldMapText()
    end
    return {
        title = "BayzUI - Flight Map · Flight Master",
        toggle = "Flight masters",
        move = "Drag to move",
        openSettings = "Left-click: Expand/collapse filter panel\nRight-click: Reset icon position\nDrag: Move icon",
        toggleHelp = "Show or hide flight masters on world and continent maps.",
        alliance = "Alliance", horde = "Horde", neutral = "Neutral",
        unknown = "Unknown faction", undiscovered = "Flight path not discovered",
        enemy = "Opposing faction flight master",
        visit = "Speak to this flight master to fly",
        autoAlign = "Auto-align on map",
    }
end

function WorldMapPinProvider.resolveFactionInfo(factionID)
    local resolvedValue = WorldMapPinProvider.resolveText()
    if factionID == FACTION_NEUTRAL then return { resolvedValue.neutral, 1, 0.82, 0.2 } end
    if factionID == FACTION_HORDE then return { resolvedValue.horde, 1, 0.2, 0.15 } end
    if factionID == FACTION_ALLIANCE then return { resolvedValue.alliance, 0.2, 0.6, 1 } end
    return { resolvedValue.unknown, 0.7, 0.7, 0.7 }
end

local WorldMapDataProvider, mapToggle, autoAlignToggle, switchLabel
local factionToggles = {}

function WorldMapPinProvider.isFeatureEnabled()
    return BayzUI_FlightMapDB and BayzUI_FlightMapDB.worldMapFlights ~= false
end

function WorldMapPinProvider.drawsPins()
    return WorldMapPinProvider.isFeatureEnabled() and bzMapOn()
end

function WorldMapPinProvider.hasAutoAlign()
    return not BayzUI_FlightMapDB or BayzUI_FlightMapDB.worldMapAutoAlign ~= false
end

function WorldMapPinProvider.resolveFactionSettings()
    if not BayzUI_FlightMapDB then return end
    local radioOptionGroup = UnitFactionGroup("player") or "Neutral"
    if type(BayzUI_FlightMapDB.worldMapFactionFilters) ~= "table" then
        BayzUI_FlightMapDB.worldMapFactionFilters = {}
    end
    local filters = BayzUI_FlightMapDB.worldMapFactionFilters
    if type(filters[radioOptionGroup]) ~= "table" then filters[radioOptionGroup] = {} end
    local options = filters[radioOptionGroup]
    local defaults = {
        [FACTION_NEUTRAL] = true,
        [FACTION_HORDE] = radioOptionGroup == "Horde",
        [FACTION_ALLIANCE] = radioOptionGroup == "Alliance",
    }
    for entityID, defaultValue in pairs(defaults) do
        if type(options[entityID]) ~= "boolean" then options[entityID] = defaultValue end
    end
    return options
end

function WorldMapPinProvider.presentFaction(entityID)
    local options = WorldMapPinProvider.resolveFactionSettings()
    return options and options[entityID] == true
end

function WorldMapPinProvider.formatCountWithCommas(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

function WorldMapPinProvider.normalizePointCoordinates(pos)
    if not pos then return end
    local coordX, coordY
    if pos.GetXY then coordX, coordY = pos:GetXY() else coordX, coordY = pos.x, pos.y end
    if WorldMapPinProvider.formatCountWithCommas(coordX) and WorldMapPinProvider.formatCountWithCommas(coordY) then return coordX, coordY end
end

function WorldMapPinProvider.isTransportNode(n)
    local atlas = n.atlasName or n.textureKit
    return type(atlas) == "string" and atlas:find("Continent", 1, true) ~= nil
end

function WorldMapPinProvider.collectMapFlightNodes(mapID)
    if not (C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return {} end
    local isCallOk, nodeList2 = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
    return isCallOk and type(nodeList2) == "table" and nodeList2 or {}
end

function WorldMapPinProvider.computeLabelBoundingRect(child, parent)
    if not (C_Map and C_Map.GetMapRectOnMap) then return end
    local isCallOk, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, child, parent)
    if isCallOk and WorldMapPinProvider.formatCountWithCommas(left) and WorldMapPinProvider.formatCountWithCommas(right) and WorldMapPinProvider.formatCountWithCommas(top) and WorldMapPinProvider.formatCountWithCommas(bottom)
        and right > left and bottom > top then
        return left, right, top, bottom
    end
end

function WorldMapPinProvider.collectMatchingEntries(mapID)
    local result, visitedMap = {}, {}
    local function appendEntry(nodeList2, left, right, top, bottom)
        for _, n in ipairs(nodeList2) do
            if type(n) == "table" and type(n.name) == "string"
                and not n.name:lower():find("^zz")
                and not WorldMapPinProvider.isTransportNode(n) then
                local coordX, coordY = WorldMapPinProvider.normalizePointCoordinates(n.position)
                if coordX and coordX >= 0 and coordX <= 1 and coordY >= 0 and coordY <= 1 then
                    coordX, coordY = left + coordX * (right - left), top + coordY * (bottom - top)
                    local lookupKey = n.nodeID or (n.name .. ":" .. tostring(n.faction))
                    if not visitedMap[lookupKey] and coordX >= 0 and coordX <= 1 and coordY >= 0 and coordY <= 1 then
                        visitedMap[lookupKey] = true
                        result[#result + 1] = {node = n, x = coordX, y = coordY}
                    end
                end
            end
        end
    end
    appendEntry(WorldMapPinProvider.collectMapFlightNodes(mapID), 0, 1, 0, 1)
    local apiInfo = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    if not apiInfo then return result end
    local continentType = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    if apiInfo.mapType and apiInfo.mapType < continentType and C_Map.GetMapChildrenInfo then
        for _, child in ipairs(C_Map.GetMapChildrenInfo(mapID, continentType, true) or {}) do
            local leftPos, rowEntry, resolvedValue, buttonWidget = WorldMapPinProvider.computeLabelBoundingRect(child.mapID, mapID)
            if leftPos then appendEntry(WorldMapPinProvider.collectMapFlightNodes(child.mapID), leftPos, rowEntry, resolvedValue, buttonWidget) end
        end
    elseif apiInfo.mapType and apiInfo.mapType > continentType then
        local parent = apiInfo
        for _ = 1, 10 do
            if not parent or parent.mapType == continentType or not parent.parentMapID or parent.parentMapID == 0 then break end
            parent = C_Map.GetMapInfo(parent.parentMapID)
        end
        if parent and parent.mapType == continentType then
            local leftPos, rowEntry, resolvedValue, buttonWidget = WorldMapPinProvider.computeLabelBoundingRect(mapID, parent.mapID)
            if leftPos then appendEntry(WorldMapPinProvider.collectMapFlightNodes(parent.mapID), -leftPos / (rowEntry-leftPos), (1-leftPos) / (rowEntry-leftPos), -resolvedValue / (buttonWidget-resolvedValue), (1-resolvedValue) / (buttonWidget-resolvedValue)) end
        end
    end
    return result
end

BayzUIFlightMapPinMixin = {}

function BayzUIFlightMapPinMixin:SetPassThroughButtons(...)
    if InCombatLockdown() then return end
    getmetatable(self).__index.SetPassThroughButtons(self, ...)
end

function BayzUIFlightMapPinMixin:SetPropagateMouseClicks(...)
    if InCombatLockdown() then return end
    getmetatable(self).__index.SetPropagateMouseClicks(self, ...)
end

function BayzUIFlightMapPinMixin:SetPropagateMouseMotion(...)
    if InCombatLockdown() then return end
    getmetatable(self).__index.SetPropagateMouseMotion(self, ...)
end

function BayzUIFlightMapPinMixin:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_FLIGHT_POINT")
    self:SetScalingLimits(1, 1, 1)
    self:SetMouseClickEnabled(false)
    self:SetMouseMotionEnabled(true)
    self.Ring = self:CreateTexture(nil, "BACKGROUND")
    self.Ring:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Pin-Glow")
    self.Ring:SetPoint("CENTER")
    self.Ring:SetSize(20, 20)
    self.Icon = self:CreateTexture(nil, "ARTWORK")
    self.Icon:SetAllPoints()
end
function BayzUIFlightMapPinMixin:OnAcquired(entry)

    if not (self.Ring and self.Icon) then self:OnLoad() end
    self.node = entry.node
    local windowFrame = WorldMapPinProvider.resolveFactionInfo(self.node.faction)
    self.Ring:SetVertexColor(windowFrame[2], windowFrame[3], windowFrame[4])
    local atlas = self.node.atlasName
    if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
        self.Icon:SetAtlas(atlas)
    else
        self.Icon:SetTexture("Interface\\Minimap\\Tracking\\FlightMaster")
    end
    self:SetPosition(entry.x, entry.y)
end

local function mapPinFront()
    local f = _G.BayzUIMapPinFront
    if type(f) == "table" and (tonumber(f.v) or 0) >= 2 then return f end
    f = { v = 2 }
    local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
        FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
    function f.Restore(pin)
        if not pin then return end
        if pin.bzBaseLevel ~= nil then
            if pin.bzBaseStrata then pcall(pin.SetFrameStrata, pin, pin.bzBaseStrata) end

            if pin:GetFrameLevel() == pin.bzFrontLevel then pcall(pin.SetFrameLevel, pin, pin.bzBaseLevel) end
        end
        pin.bzBaseLevel, pin.bzBaseStrata, pin.bzFrontLevel = nil, nil, nil
        if f.pin == pin then f.pin = nil end
    end
    function f.Raise(pin)
        if not pin then return end
        if f.pin == pin then
            if pin:GetFrameLevel() == pin.bzFrontLevel then return end

            pin.bzBaseLevel = pin:GetFrameLevel()
        else
            if f.pin then f.Restore(f.pin) end
            pin.bzBaseLevel, pin.bzBaseStrata = pin:GetFrameLevel(), pin:GetFrameStrata()
            f.pin = pin
        end

        if (STRATA[pin.bzBaseStrata] or 0) < STRATA.HIGH then pcall(pin.SetFrameStrata, pin, "HIGH") end
        local parent = pin:GetParent()
        pcall(pin.SetFrameLevel, pin, ((parent and parent:GetFrameLevel()) or 0) + 1200)
        pin.bzFrontLevel = pin:GetFrameLevel()
    end
    _G.BayzUIMapPinFront = f
    return f
end

function BayzUIFlightMapPinMixin:OnMouseEnter()
    local n = self.node
    if not n then return end

    mapPinFront().Raise(self)
    local resolvedValue = WorldMapPinProvider.resolveText()
    local windowFrame = WorldMapPinProvider.resolveFactionInfo(n.faction)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(n.name, 1, 0.82, 0)
    GameTooltip:AddLine(windowFrame[1], windowFrame[2], windowFrame[3], windowFrame[4])
    local player = UnitFactionGroup("player")
    local enemy = (n.faction == FACTION_HORDE and player == "Alliance") or (n.faction == FACTION_ALLIANCE and player == "Horde")
    if enemy then
        GameTooltip:AddLine(resolvedValue.enemy, 1, 0.3, 0.25)
    elseif n.isUndiscovered == true then
        GameTooltip:AddLine(resolvedValue.undiscovered, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(resolvedValue.visit, 0.8, 0.8, 0.8, true)
    GameTooltip:AddDoubleLine(" ", "BayzUI - Flight Map", 0, 0, 0, 0.5, 0.5, 0.5)
    GameTooltip:Show()
    if _G.BayzUITooltipTagSizer and _G.BayzUITooltipTagSizer.Refit then pcall(_G.BayzUITooltipTagSizer.Refit, GameTooltip) end
end
function BayzUIFlightMapPinMixin:OnMouseLeave()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end
function BayzUIFlightMapPinMixin:OnReleased()
    self:OnMouseLeave()
    mapPinFront().Restore(self)
    self.node = nil
    MapCanvasPinMixin.OnReleased(self)
end

ns.GetWorldMapFactionSettings = WorldMapPinProvider.resolveFactionSettings

local WorldMapFilterPopover

function WorldMapPinProvider.syncToggle()
    for _, checkbox in ipairs(ns.WorldMapSettingControls or {}) do
        checkbox:SetChecked(WorldMapPinProvider.isFeatureEnabled() and true or false)
    end
    if WorldMapFilterPopover and WorldMapFilterPopover.RefreshPopover then
        WorldMapFilterPopover:RefreshPopover()
    end
end

function WorldMapPinProvider.constructSmallBtn(parent, width, height, text, onClick, tone)
    local buttonWidget = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    buttonWidget:SetSize(width, height)
    local labelRegion = buttonWidget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    labelRegion:SetPoint("CENTER")
    labelRegion:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
    labelRegion:SetText(text or "")
    buttonWidget.label = labelRegion
    if buttonWidget.SetBackdrop then
        ns.UIKit:ApplyBackdrop(buttonWidget, 1, 1)
        buttonWidget:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.96)
        buttonWidget:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Button(buttonWidget, tone) end
    end

    function buttonWidget:SetText(txt)
        labelRegion:SetText(txt or "")
        local curW = (self.GetWidth and self:GetWidth()) or width
        ns.UIKit:FitFontString(labelRegion, math.max(12, curW - 8), 1)
    end
    buttonWidget:HookScript("OnEnter", function(self)
        if not ns.Skin and self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
        end
    end)
    buttonWidget:HookScript("OnLeave", function(self)
        labelRegion:SetPoint("CENTER", 0, 0)
        if self.UpdateActiveStyle then
            self:UpdateActiveStyle()
        elseif not ns.Skin and self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        end
    end)
    buttonWidget:HookScript("OnMouseDown", function() labelRegion:SetPoint("CENTER", 1, -1) end)
    buttonWidget:HookScript("OnMouseUp", function() labelRegion:SetPoint("CENTER", 0, 0) end)
    buttonWidget:SetScript("OnClick", onClick)
    return buttonWidget
end

function WorldMapPinProvider.buildMapToggle()
    local parent = WorldMapFrame.GetCanvasContainer and WorldMapFrame:GetCanvasContainer() or WorldMapFrame

    local panelFrameEntry = CreateFrame("Frame", nil, WorldMapFrame)
    panelFrameEntry:SetSize(28, 28)
    panelFrameEntry:SetMovable(true)
    panelFrameEntry:EnableMouse(true)
    panelFrameEntry:RegisterForDrag("LeftButton")
    panelFrameEntry:SetClampedToScreen(true)
    panelFrameEntry:SetFrameLevel(parent:GetFrameLevel() + 500)

    local function restoreFreePosition()
        local width, height = parent:GetWidth(), parent:GetHeight()
        if not WorldMapPinProvider.formatCountWithCommas(width) or not WorldMapPinProvider.formatCountWithCommas(height) or width <= 0 or height <= 0 then return end
        local point = BayzUI_FlightMapDB and BayzUI_FlightMapDB.worldMapControlPoint
        local coordX, coordY = 12, 35 + 33 + 28
        if type(point) == "table" and WorldMapPinProvider.formatCountWithCommas(point.x) and WorldMapPinProvider.formatCountWithCommas(point.y) then
            coordX, coordY = point.x * width, point.y * height
        end
        coordX = math.max(0, math.min(math.max(0, width - panelFrameEntry:GetWidth()), coordX))
        coordY = math.max(math.min(panelFrameEntry:GetHeight(), height), math.min(height, coordY))
        panelFrameEntry:ClearAllPoints()
        panelFrameEntry:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", coordX, coordY)
    end

    local function commitPositionLayout()
        if _G.BayzUIWorldMapDock and _G.BayzUIWorldMapDock.Layout then
            _G.BayzUIWorldMapDock:Layout()
        else
            restoreFreePosition()
        end
    end

    local function persistPosition()
        if not BayzUI_FlightMapDB then return end
        local calculateCanvasScale, parentScale = panelFrameEntry:GetEffectiveScale(), parent:GetEffectiveScale()
        local left, top = panelFrameEntry:GetLeft(), panelFrameEntry:GetTop()
        local plVal, pbVal, boxWidth, headerBar = parent:GetLeft(), parent:GetBottom(), parent:GetWidth(), parent:GetHeight()
        if not (left and top and plVal and pbVal and boxWidth > 0 and headerBar > 0) then return end
        BayzUI_FlightMapDB.worldMapControlPoint = {
            x = (left * calculateCanvasScale / parentScale - plVal) / boxWidth,
            y = (top * calculateCanvasScale / parentScale - pbVal) / headerBar,
        }
        BayzUI_FlightMapDB.worldMapAutoAlign = false
        commitPositionLayout()
        if ns.RefreshAllLocaleUI then ns.RefreshAllLocaleUI() end
    end

    local iconTex = CreateFrame("Button", nil, panelFrameEntry)
    iconTex:SetSize(28, 28)
    iconTex:SetPoint("CENTER", panelFrameEntry, "CENTER")
    local texPath = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Icon"
    local artwork = iconTex:CreateTexture(nil, "ARTWORK")
    artwork:SetTexture(texPath)
    if not artwork:GetTexture() then
        artwork:SetTexture("Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\WorldMapIcon")
    end
    artwork:SetAllPoints()
    local hlVal = iconTex:CreateTexture(nil, "HIGHLIGHT")
    hlVal:SetTexture(artwork:GetTexture())
    hlVal:SetAllPoints()
    hlVal:SetBlendMode("ADD")
    hlVal:SetAlpha(0.35)
    iconTex:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    iconTex:RegisterForDrag("LeftButton")
    iconTex:SetScript("OnEnter", function(self)
        local ltVal = WorldMapPinProvider.resolveText()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("BayzUI - Flight Map", STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
        local lineList = {}
        for line in tostring(ltVal.openSettings or ""):gmatch("[^\n]+") do
            lineList[#lineList + 1] = line
        end
        if lineList[1] then GameTooltip:AddLine(lineList[1], STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3]) end
        for index = 2, #lineList do
            GameTooltip:AddLine(lineList[index], STYLE.textMuted[1], STYLE.textMuted[2], STYLE.textMuted[3])
        end
        GameTooltip:Show()
    end)
    iconTex:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)

    WorldMapFilterPopover = CreateFrame("Frame", "BayzUIFlightMapWorldPopover", WorldMapFrame,BackdropTemplateMixin and "BackdropTemplate" or nil)
    WorldMapFilterPopover:SetSize(256, 92)
    WorldMapFilterPopover:SetFrameStrata("HIGH")
    WorldMapFilterPopover:SetFrameLevel(panelFrameEntry:GetFrameLevel() + 20)
    WorldMapFilterPopover:SetClampedToScreen(true)
    WorldMapFilterPopover:EnableMouse(true)
    WorldMapFilterPopover:SetPoint("BOTTOMLEFT", panelFrameEntry, "BOTTOMRIGHT", 6, 0)
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BayzUIFlightMapWorldPopover") end
    if WorldMapFilterPopover.SetBackdrop then
        ns.UIKit:ApplyBackdrop(WorldMapFilterPopover)
        WorldMapFilterPopover:SetBackdropColor(STYLE.bgPrimary[1], STYLE.bgPrimary[2], STYLE.bgPrimary[3], 0.96)
        WorldMapFilterPopover:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
        if ns.Skin then ns.Skin.Window(WorldMapFilterPopover) end
    end

    local headerBg = WorldMapFilterPopover:CreateTexture(nil, "BACKGROUND")
    headerBg:SetPoint("TOPLEFT", 1, -1)
    headerBg:SetPoint("TOPRIGHT", -1, -1)
    headerBg:SetHeight(29)
    headerBg:SetColorTexture(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.96)

    local headerLine = WorldMapFilterPopover:CreateTexture(nil, "ARTWORK")
    headerLine:SetPoint("TOPLEFT", headerBg, "BOTTOMLEFT", 0, 0)
    headerLine:SetPoint("TOPRIGHT", headerBg, "BOTTOMRIGHT", 0, 0)
    headerLine:SetHeight(1)
    headerLine:SetColorTexture(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
    if ns.Skin then ns.Skin.Header(WorldMapFilterPopover, headerLine, headerBg) end

    local dismissBtn = WorldMapPinProvider.constructSmallBtn(WorldMapFilterPopover, 20, 20, "×", function() WorldMapFilterPopover:Hide() end, "red")
    dismissBtn:SetPoint("TOPRIGHT", -5, -5)
    dismissBtn.label:SetTextColor(1, 1, 1)
    local look = rawget(_G, "BayzUILook")
    if type(look) == "table" and type(look.ControlIcon) == "function" then
        pcall(look.ControlIcon, dismissBtn, "close", 11, dismissBtn.label, true)
    end
    dismissBtn:HookScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
    dismissBtn:HookScript("OnLeave", function(self) self.label:SetTextColor(1, 0.96, 0.95) end)

    local function localizedConfigText(ltVal)
        local hasKo = ltVal and (ltVal.alliance == "얼라이언스")
        local code = hasKo and "koKR" or (ns.GetActiveLocaleKey and ns.GetActiveLocaleKey()) or (GetLocale and GetLocale())
        return panelText(code, "설정", "Config", { "Optionen", "Options", "Opciones", "Настройки", "设置", "設定" })
    end

    local cfgBtn = WorldMapPinProvider.constructSmallBtn(WorldMapFilterPopover, 44, 20, localizedConfigText(WorldMapPinProvider.resolveText()), function()
        if ns.ToggleSettingsPopup then ns.ToggleSettingsPopup() end
    end)
    cfgBtn:SetPoint("RIGHT", dismissBtn, "LEFT", -3, 0)
    if ns.UIKit and ns.UIKit.SizeButtonToText then
        ns.UIKit:SizeButtonToText(cfgBtn, cfgBtn.label, 44, 118, 14)
    end

    local popTitle = WorldMapFilterPopover:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    popTitle:SetPoint("TOPLEFT", 10, -9)
    popTitle:SetPoint("RIGHT", cfgBtn, "LEFT", -6, 0)
    popTitle:SetJustifyH("LEFT")
    if popTitle.SetWordWrap then popTitle:SetWordWrap(false) end
    popTitle:SetTextColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3])
    popTitle:SetText("BayzUI - Flight Map")

    local presentCheck = CreateFrame("CheckButton", nil, WorldMapFilterPopover, "UICheckButtonTemplate")
    if ns.Skin then ns.Skin.Check(presentCheck) end
    presentCheck:SetSize(22, 22)
    presentCheck:SetPoint("TOPLEFT", 8, -34)
    local presentLabel = presentCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    presentLabel:SetPoint("LEFT", presentCheck, "RIGHT", 2, 0)
    presentLabel:SetTextColor(STYLE.textBody[1], STYLE.textBody[2], STYLE.textBody[3])
    presentCheck:SetScript("OnClick", function(self)
        if not BayzUI_FlightMapDB then return end
        BayzUI_FlightMapDB.worldMapFlights = self:GetChecked() and true or false
        ns.RefreshWorldMap()
    end)

    local factionBtns = {}
    local factionOrder = { FACTION_ALLIANCE, FACTION_HORDE, FACTION_NEUTRAL }
    local btnW = 76
    for entryIndex, fid in ipairs(factionOrder) do
        local WorldMapFilterButton = WorldMapPinProvider.constructSmallBtn(WorldMapFilterPopover, btnW, 20, "", function()
            local opts = WorldMapPinProvider.resolveFactionSettings()
            if not opts then return end
            opts[fid] = not opts[fid]
            ns.RefreshWorldMap()
        end)
        WorldMapFilterButton:SetPoint("TOPLEFT", 8 + (entryIndex - 1) * (btnW + 6), -62)
        WorldMapFilterButton.fid = fid
        function WorldMapFilterButton:UpdateActiveStyle()
            local active = WorldMapPinProvider.presentFaction(self.fid) and WorldMapPinProvider.isFeatureEnabled()
            if ns.Skin and ns.Skin.Select then
                ns.Skin.Select(self, active)
            elseif self.SetBackdropColor then
                if active then
                    self:SetBackdropColor(STYLE.accent[1] * 0.24, STYLE.accent[2] * 0.24, STYLE.accent[3] * 0.24, 0.96)
                    self:SetBackdropBorderColor(STYLE.accent[1], STYLE.accent[2], STYLE.accent[3], 1)
                else
                    self:SetBackdropColor(STYLE.bgSecondary[1], STYLE.bgSecondary[2], STYLE.bgSecondary[3], 0.85)
                    self:SetBackdropBorderColor(STYLE.border[1], STYLE.border[2], STYLE.border[3], 1)
                end
            end
            self.label:SetTextColor(
                active and STYLE.accent[1] or STYLE.textMuted[1],
                active and STYLE.accent[2] or STYLE.textMuted[2],
                active and STYLE.accent[3] or STYLE.textMuted[3]
            )
        end
        factionBtns[entryIndex] = WorldMapFilterButton
    end

    function WorldMapFilterPopover:RefreshPopover()
        local ltVal = WorldMapPinProvider.resolveText()
        cfgBtn.label:SetText(localizedConfigText(ltVal))
        if ns.UIKit and ns.UIKit.SizeButtonToText then
            ns.UIKit:SizeButtonToText(cfgBtn, cfgBtn.label, 44, 118, 14)
        else
            local getW = cfgBtn.label.GetUnboundedStringWidth or cfgBtn.label.GetStringWidth
            local tw = (type(getW) == "function" and tonumber(getW(cfgBtn.label))) or 36
            cfgBtn:SetWidth(math.max(44, math.min(118, math.ceil(tw + 14))))
        end
        local popW = math.max(256, (cfgBtn:GetWidth() or 44) + 184)
        WorldMapFilterPopover:SetWidth(popW)
        presentLabel:SetText(ltVal.toggle or "Flight masters")
        ns.UIKit:FitFontString(presentLabel, popW - 42, 1)
        presentCheck:SetChecked(WorldMapPinProvider.isFeatureEnabled())
        local labels = { [2] = ltVal.alliance, [1] = ltVal.horde, [0] = ltVal.neutral }
        local fBtnW = math.floor((popW - 28) / 3)
        for entryIndex, WorldMapFilterButton in ipairs(factionBtns) do
            WorldMapFilterButton:SetWidth(fBtnW)
            WorldMapFilterButton:ClearAllPoints()
            WorldMapFilterButton:SetPoint("TOPLEFT", 8 + (entryIndex - 1) * (fBtnW + 6), -62)
            WorldMapFilterButton:SetText(labels[WorldMapFilterButton.fid] or "")
            WorldMapFilterButton:UpdateActiveStyle()
        end
    end
    WorldMapFilterPopover:SetScript("OnShow", function(self) self:RefreshPopover() end)
    WorldMapFilterPopover:Hide()

    iconTex:SetScript("OnClick", function(_, button)
        if not BayzUI_FlightMapDB or panelFrameEntry.dragging then return end
        if button == "RightButton" then
            BayzUI_FlightMapDB.worldMapAutoAlign = true
            BayzUI_FlightMapDB.worldMapControlPoint = nil
            commitPositionLayout()
            WorldMapPinProvider.syncToggle()
            if ns.RefreshAllLocaleUI then ns.RefreshAllLocaleUI() end
            return
        end
        GameTooltip:Hide()
        if WorldMapFilterPopover:IsShown() then
            WorldMapFilterPopover:Hide()
        else
            if _G.BayzUIWorldMapDock and _G.BayzUIWorldMapDock.CloseOthers then
                _G.BayzUIWorldMapDock:CloseOthers("BayzUI_FlightMap")
            end
            WorldMapFilterPopover:Show()
        end
    end)

    local function refreshDrag()
        if not panelFrameEntry.dragging then return end
        local dock = _G.BayzUIWorldMapDock
        if dock and dock.GetCursorCanvasXY then
            local curX, curY, maxW, maxH = dock:GetCursorCanvasXY(panelFrameEntry)
            if not (curX and curY and maxW and maxH) then return end
            local w, h = panelFrameEntry:GetWidth() or 28, panelFrameEntry:GetHeight() or 28
            local leftX = math.max(0, math.min(math.max(0, maxW - w), curX + (panelFrameEntry.grabLeftDX or -14)))
            local topY = math.max(h, math.min(maxH, curY + (panelFrameEntry.grabTopDY or 14)))
            panelFrameEntry:ClearAllPoints()
            panelFrameEntry:SetPoint("TOPLEFT", dock:GetCanvas(), "BOTTOMLEFT", leftX, topY)
            return
        end
        local cxVal, cyVal = GetCursorPosition()
        local bScale = panelFrameEntry:GetEffectiveScale()
        local pScale = parent:GetEffectiveScale()
        local coordX = (cxVal - panelFrameEntry.dragOffsetX) / bScale - (parent:GetLeft() * pScale / bScale)
        local coordY = (cyVal - panelFrameEntry.dragOffsetY) / bScale - (parent:GetBottom() * pScale / bScale)
        coordX = math.max(0, math.min(math.max(0, parent:GetWidth() - panelFrameEntry:GetWidth()), coordX))
        coordY = math.max(math.min(panelFrameEntry:GetHeight(), parent:GetHeight()), math.min(parent:GetHeight(), coordY))
        panelFrameEntry:ClearAllPoints()
        panelFrameEntry:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", coordX, coordY)
    end

    local function startDrag()
        local dock = _G.BayzUIWorldMapDock
        if dock and dock.GetCursorCanvasXY then
            local curX, curY, maxW, maxH = dock:GetCursorCanvasXY(panelFrameEntry)
            local btnCX, btnCY = dock:GetButtonCanvasCenter(panelFrameEntry)
            if curX and curY and btnCX and btnCY and maxW and maxH and maxW > 0 and maxH > 0 then
                local leftX = btnCX - 14
                local topY = btnCY + 14
                panelFrameEntry.grabLeftDX = leftX - curX
                panelFrameEntry.grabTopDY = topY - curY
                if BayzUI_FlightMapDB then
                    BayzUI_FlightMapDB.worldMapControlPoint = { x = leftX / maxW, y = topY / maxH }
                    BayzUI_FlightMapDB.worldMapAutoAlign = false
                end
                dock:Layout()
            end
        end
        local cxVal, cyVal = GetCursorPosition()
        local left, top = panelFrameEntry:GetLeft(), panelFrameEntry:GetTop()
        if not left or not top then return end
        local calculateCanvasScale = panelFrameEntry:GetEffectiveScale()
        panelFrameEntry.dragOffsetX, panelFrameEntry.dragOffsetY = cxVal - left * calculateCanvasScale, cyVal - top * calculateCanvasScale
        panelFrameEntry.dragging = true
        WorldMapFilterPopover:Hide()
        panelFrameEntry:SetScript("OnUpdate", refreshDrag)
    end
    iconTex:SetScript("OnDragStart", startDrag)

    local function stopDrag()
        if not panelFrameEntry.dragging then return end
        refreshDrag()
        panelFrameEntry.dragging = false
        panelFrameEntry:SetScript("OnUpdate", nil)
        persistPosition()
    end
    iconTex:SetScript("OnDragStop", stopDrag)
    panelFrameEntry:SetScript("OnHide", function() stopDrag(); WorldMapFilterPopover:Hide() end)
    panelFrameEntry:SetScript("OnShow", function() commitPositionLayout(); WorldMapPinProvider.syncToggle() end)
    parent:HookScript("OnSizeChanged", function() if not panelFrameEntry.dragging then commitPositionLayout() end end)

    if _G.BayzUIWorldMapDock then
        _G.BayzUIWorldMapDock:Register("BayzUI_FlightMap", {
            order = 2,
            button = panelFrameEntry,
            isAuto = WorldMapPinProvider.hasAutoAlign,
            closePanel = function()
                if WorldMapFilterPopover then WorldMapFilterPopover:Hide() end
            end,
            onDockedLayout = function() end,
            onFreeLayout = function()
                restoreFreePosition()
            end,
        })
    end

    commitPositionLayout()
    ns.WorldMapControlPanel = panelFrameEntry
    ns.WorldMapSettingsIcon = iconTex
    WorldMapPinProvider.syncToggle()
end

local function attachMapLayer(map, layer)
    layer.owningMap = map
    layer.GetMap = function() return map end
    local function run(method, ...)
        local fn = layer[method]
        if type(fn) == "function" then fn(layer, ...) end
    end
    hooksecurefunc(map, "OnMapChanged", function() run("OnMapChanged") end)
    for _, method in ipairs({ "OnCanvasScaleChanged", "OnCanvasSizeChanged", "SetGlobalAlpha" }) do
        if type(map[method]) == "function" then
            local target = method == "SetGlobalAlpha" and "OnGlobalAlphaChanged" or method
            hooksecurefunc(map, method, function() run(target) end)
        end
    end
    map:HookScript("OnShow", function() run("OnShow"); run("RefreshAllData", true) end)
    map:HookScript("OnHide", function() run("OnHide") end)
end

local STOCK_PIN = "FlightPointPinTemplate"
local stockMouse = setmetatable({}, { __mode = "k" })
function WorldMapPinProvider.applyStockPins()
    if not (WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate) then return end
    local hide = WorldMapPinProvider.drawsPins()
    local mouseOk = not InCombatLockdown()
    WorldMapPinProvider.stockMousePending = not mouseOk
    for pin in WorldMapFrame:EnumeratePinsByTemplate(STOCK_PIN) do
        if mouseOk or (stockMouse[pin] ~= nil) == hide then pin:SetAlpha(hide and 0 or 1) end
        if mouseOk then
            if hide then
                if not stockMouse[pin] then
                    stockMouse[pin] = { pin:IsMouseClickEnabled(), pin:IsMouseMotionEnabled() }
                end
                pin:SetMouseClickEnabled(false)
                pin:SetMouseMotionEnabled(false)
            elseif stockMouse[pin] then
                pin:SetMouseClickEnabled(stockMouse[pin][1])
                pin:SetMouseMotionEnabled(stockMouse[pin][2])
                stockMouse[pin] = nil
            end
        end
    end
end

function WorldMapPinProvider.installWorldMapPinProvider()
    if WorldMapDataProvider or not (WorldMapFrame and WorldMapFrame.OnMapChanged
        and MapCanvasDataProviderMixin and MapCanvasPinMixin
        and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end
    for lookupKey, value in pairs(MapCanvasPinMixin) do
        if BayzUIFlightMapPinMixin[lookupKey] == nil then BayzUIFlightMapPinMixin[lookupKey] = value end
    end
    WorldMapDataProvider = CreateFromMixins(MapCanvasDataProviderMixin)
    WorldMapDataProvider.Collect = WorldMapPinProvider.collectMatchingEntries
    function WorldMapDataProvider:RemoveAllData()
        removePins(self:GetMap(), PIN)
    end
    function WorldMapDataProvider:RefreshAllData()
        self:RemoveAllData()
        if not WorldMapPinProvider.drawsPins() then return end
        for _, entry in ipairs(WorldMapPinProvider.collectMatchingEntries(self:GetMap():GetMapID())) do
            if WorldMapPinProvider.presentFaction(entry.node.faction) then
                acquirePin(self:GetMap(), PIN, entry)
            end
        end
    end
    local taxiEvents = CreateFrame("Frame")
    taxiEvents:SetScript("OnEvent", function() WorldMapDataProvider:RefreshAllData() end)
    function WorldMapDataProvider:OnShow()
        pcall(taxiEvents.RegisterEvent, taxiEvents, "TAXI_NODE_STATUS_CHANGED")
        WorldMapPinProvider.syncToggle()
    end
    function WorldMapDataProvider:OnHide() taxiEvents:UnregisterAllEvents() end
    attachMapLayer(WorldMapFrame, WorldMapDataProvider)
    local function bindStock(_, stock)
        if not (FlightPointDataProviderMixin and stock ~= WorldMapDataProvider
            and stock.ShouldShowTaxiNode == FlightPointDataProviderMixin.ShouldShowTaxiNode)
            or stock.bzWoWFlightMapHooked then return end
        stock.bzWoWFlightMapHooked = true
        hooksecurefunc(stock, "RefreshAllData", function(p)
            if p:GetMap() == WorldMapFrame then WorldMapPinProvider.applyStockPins() end
        end)
    end
    for p in pairs(WorldMapFrame.dataProviders or {}) do bindStock(WorldMapFrame, p) end
    hooksecurefunc(WorldMapFrame, "AddDataProvider", bindStock)
    ns.WorldMapProvider = WorldMapDataProvider
    WorldMapPinProvider.buildMapToggle()
    if WorldMapFrame:IsShown() then
        WorldMapDataProvider:OnShow()
        ns.RefreshWorldMap()
    end
end

function ns.RefreshWorldMap()
    WorldMapPinProvider.installWorldMapPinProvider()
    WorldMapPinProvider.syncToggle()
    if _G.BayzUIWorldMapDock and _G.BayzUIWorldMapDock.Layout then
        _G.BayzUIWorldMapDock:Layout()
    end
    if not (WorldMapDataProvider and WorldMapFrame:IsShown()) then return end

    WorldMapPinProvider.applyStockPins()
    WorldMapDataProvider:RefreshAllData()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
if type(events.RegisterUnitEvent) == "function" then
    pcall(events.RegisterUnitEvent, events, "UNIT_FACTION", "player")
else
    events:RegisterEvent("UNIT_FACTION")
end
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_ENABLED" then

        if WorldMapPinProvider.stockMousePending then WorldMapPinProvider.applyStockPins() end
    elseif event == "UNIT_FACTION" then
        if name == "player" then ns.RefreshWorldMap() end
    elseif event == "PLAYER_LOGIN" or name == ADDON_NAME or name == "Blizzard_WorldMap" then
        WorldMapPinProvider.installWorldMapPinProvider()
        WorldMapPinProvider.syncToggle()
    end
end)

_G.BayzUIFlightMapPinMixin = BayzUIFlightMapPinMixin

do
    local share = _G.BayzUI_Share
    if type(share) == "table" and type(share.RegisterCallback) == "function" then
        share.RegisterCallback("BayzUI-FlightMap-Marks", function(kinds)
            if type(kinds) ~= "table" or not kinds.mapMarks then return end
            if ns.RefreshWorldMap then pcall(ns.RefreshWorldMap) end
        end)
    end
end
