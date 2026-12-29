local _, ns = ...

-- One chat line when a zone is entered that has a flight point this character has not learned yet.
-- The game calls every point discovered (isUndiscovered is always false), so what a character knows is taken from the
-- flight master's own map, which shows the learned points only. Silent on a continent whose map was never opened.
local Alert = {}
ns.NewPathAlert = Alert

local FACTION = Enum and Enum.FlightPathFaction or {}
local ENEMY = { Alliance = FACTION.Horde or 1, Horde = FACTION.Alliance or 2 }
local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
local WAIT = 4            -- seconds after the zone change
local told, asked = {}, 0
-- Not learned from a flight master: the druids' flights of Nighthaven and the towers of the Eastern Plaguelands
local NEVER = { [62] = true, [63] = true, [84] = true, [85] = true, [86] = true, [87] = true }

local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok or (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return nil end
    return a, b
end

local function xy(pos)
    if type(pos) ~= "table" then return nil end
    if pos.GetXY then return read(pos.GetXY, pos) end
    return pos.x, pos.y
end

local function continentOf(map)
    for _ = 1, 10 do
        local info = map and read(C_Map.GetMapInfo, map)
        if type(info) ~= "table" then return nil end
        if info.mapType == CONTINENT then return info.mapID or map end
        map = info.parentMapID
        if not map or map == 0 then return nil end
    end
end

local function zoneAt(continent, x, y)
    local info = x and y and read(C_Map.GetMapInfoAtPosition, continent, x, y)
    return type(info) == "table" and info.mapID or nil
end

local function record(continent, create)
    local guid = ns.DB and read(UnitGUID, "player")
    if type(guid) ~= "string" or not continent then return nil end
    local all = ns.DB.learnedPaths
    if type(all) ~= "table" then
        if not create then return nil end
        all = {}
        ns.DB.learnedPaths = all
    end
    if type(all[guid]) ~= "table" then
        if not create then return nil end
        all[guid] = {}
    end
    if type(all[guid][continent]) ~= "table" and create then all[guid][continent] = { ids = {}, names = {} } end
    return all[guid][continent]
end

-- The flight master's map was opened: list holds every point the character knows on that continent.
function Alert.Opened(map, list)
    local continent = continentOf(map)
    if not continent or type(list) ~= "table" or #list == 0 then return end
    local mine = record(continent, true)
    if not mine then return end
    mine.ids, mine.names, mine.full = {}, {}, true
    for _, node in ipairs(list) do
        if type(node) == "table" then
            if node.nodeID then mine.ids[node.nodeID] = true
            elseif type(node.name) == "string" then mine.names[node.name] = true end
        end
    end
end

-- "New flight path discovered!": the point beside the player is known from now on.
function Alert.Learned()
    local map = C_Map and read(C_Map.GetBestMapForUnit, "player")
    local continent = map and continentOf(map)
    local x, y = xy(continent and read(C_Map.GetPlayerMapPosition, continent, "player"))
    if not (x and y and C_TaxiMap) then return end
    local best, near
    local enemy = ENEMY[read(UnitFactionGroup, "player") or ""]
    for _, node in ipairs(read(C_TaxiMap.GetTaxiNodesForMap, continent) or {}) do
        local nx, ny = xy(node.position)
        if nx and ny and node.nodeID and node.faction ~= enemy then
            local d = (nx - x) ^ 2 + (ny - y) ^ 2
            if not near or d < near then best, near = node.nodeID, d end
        end
    end
    local mine = best and record(continent, true)
    if mine then mine.ids[best] = true end
end

-- names (with the spot on the zone map) of the flight points of the player's zone that are not learned yet
function Alert.Missing()
    if not (C_Map and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return {} end
    local map = read(C_Map.GetBestMapForUnit, "player")
    local continent = map and continentOf(map)
    if not continent then return {} end
    local mine = zoneAt(continent, xy(read(C_Map.GetPlayerMapPosition, continent, "player")))
    if not mine then return {} end
    local known = record(continent)
    if known and not known.full then known = nil end
    local spots = {}
    for _, node in ipairs(read(C_TaxiMap.GetTaxiNodesForMap, mine) or {}) do
        local x, y = xy(node.position)
        if node.nodeID and x and y then spots[node.nodeID] = (" (%.1f, %.1f)"):format(x * 100, y * 100) end
    end
    local pins, enemy, list = ns.WorldMapPinProvider, ENEMY[read(UnitFactionGroup, "player") or ""], {}
    for _, node in ipairs(read(C_TaxiMap.GetTaxiNodesForMap, continent) or {}) do
        local new = node.isUndiscovered == true or (known and not known.ids[node.nodeID] and not known.names[node.name])
        if new and node.nodeID and not NEVER[node.nodeID] and not told[node.nodeID] and type(node.name) == "string"
            and node.faction ~= enemy and not node.name:lower():find("^zz")
            and not (pins and pins.isTransportNode and pins.isTransportNode(node))
            and zoneAt(continent, xy(node.position)) == mine then
            list[#list + 1] = { id = node.nodeID, text = ns.ExtractShortStationName(node.name) .. (spots[node.nodeID] or "") }
        end
    end
    return list
end

function Alert.Check()
    if not ns.DB or ns.DB.newPathAlert == false then return end
    if read(IsInInstance) or read(UnitOnTaxi, "player") then return end
    local names = {}
    for _, entry in ipairs(Alert.Missing()) do
        told[entry.id] = true
        names[#names + 1] = entry.text
    end
    if #names > 0 then ns.Print(ns.L.NEW_PATH_NEAR:format(table.concat(names, ", "))) end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_CONTROL_GAINED", "UI_INFO_MESSAGE" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, _, text)
    if event == "UI_INFO_MESSAGE" then
        if issecretvalue and issecretvalue(text) then return end
        if type(ERR_NEWTAXIPATH) == "string" and text == ERR_NEWTAXIPATH then Alert.Learned() end
        return
    end
    if not (C_Timer and C_Timer.After) then return end
    asked = asked + 1
    local mine = asked
    C_Timer.After(WAIT, function() if mine == asked then Alert.Check() end end)
end)
