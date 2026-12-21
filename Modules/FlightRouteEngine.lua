local ADDON_NAME, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local FlightRouteEngine = ns.FlightRouteEngine or {}
ns.FlightRouteEngine = FlightRouteEngine

local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local L = ns.L
local resolveFiniteNumber = ns.IsFiniteNumber
local resolveCoinText = ns.FormatCopperAsCoinString
local CONTINENT = ns.CONTINENT
local FPS_CURRENT = ns.FPS_CURRENT
local FPS_REACHABLE = ns.FPS_REACHABLE
local FPS_UNREACHABLE = ns.FPS_UNREACHABLE

function FlightRouteEngine.resolveNodeTypeOf(slot, st)
    if type(st) ~= "nil" then
        if not resolveFiniteNumber(st) then return "NONE" end
        if st == FPS_CURRENT then return "CURRENT" end
        if st == FPS_REACHABLE then return "REACHABLE" end
        if st == FPS_UNREACHABLE then return "DISTANT" end
        return "NONE"
    end
    if TaxiNodeGetType then
        local resolvedValue = TaxiNodeGetType(slot)
        if resolvedValue then return resolvedValue end
    end
    return "NONE"
end

function FlightRouteEngine.resolveContinentMapID()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then return end
    local entityID = C_Map.GetBestMapForUnit("player")
    for _ = 1, 10 do
        if not entityID then return end
        local apiInfo = C_Map.GetMapInfo(entityID)
        if not apiInfo then return end
        if apiInfo.mapType == CONTINENT then return entityID end
        if apiInfo.mapType and apiInfo.mapType < CONTINENT then return end
        entityID = apiInfo.parentMapID
    end
end

function FlightRouteEngine.enrichFlightNodesFromAPI(s)
    if not (s and s.list and s.bySlot) then return end
    for _, recordEntry in ipairs(s.list) do recordEntry.nodeID, recordEntry.apiCost, recordEntry.undiscovered = nil, nil, nil end
    if not (s.flightMapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return end
    local isCallOk, collectMapFlightNodes = pcall(C_TaxiMap.GetAllTaxiNodes, s.flightMapID)
    if not isCallOk or type(collectMapFlightNodes) ~= "table" then return end
    local visitedMap = {}
    for _, nodeEntry in ipairs(collectMapFlightNodes) do
        local recordEntry = type(nodeEntry) == "table" and s.bySlot[nodeEntry.slotIndex]
        if recordEntry and nodeEntry.name == recordEntry.name and FlightRouteEngine.resolveNodeTypeOf(recordEntry.slot, nodeEntry.state) == recordEntry.type then
            if visitedMap[recordEntry.slot] then
                recordEntry.nodeID, recordEntry.apiCost = nil, nil
            else
                if resolveFiniteNumber(nodeEntry.nodeID) and nodeEntry.nodeID > 0 then recordEntry.nodeID = nodeEntry.nodeID end
                if resolveFiniteNumber(nodeEntry.cost) and nodeEntry.cost >= 0 then recordEntry.apiCost = floor(nodeEntry.cost) end
            end
            visitedMap[recordEntry.slot] = true
        end
    end

    if C_TaxiMap.GetTaxiNodesForMap then
        local isValid, pointList = pcall(C_TaxiMap.GetTaxiNodesForMap, s.mapID or s.flightMapID)
        if isValid and type(pointList) == "table" then
            local byID, duplicates = {}, {}
            for _, nodeEntry in ipairs(pointList) do
                if type(nodeEntry) == "table" and resolveFiniteNumber(nodeEntry.nodeID) then
                    if byID[nodeEntry.nodeID] then duplicates[nodeEntry.nodeID] = true end
                    byID[nodeEntry.nodeID] = nodeEntry
                end
            end
            for _, recordEntry in ipairs(s.list) do
                local nodeEntry = recordEntry.nodeID and byID[recordEntry.nodeID]
                if nodeEntry and not duplicates[recordEntry.nodeID] and nodeEntry.name == recordEntry.name and type(nodeEntry.isUndiscovered) == "boolean" then
                    recordEntry.undiscovered = nodeEntry.isUndiscovered
                end
            end
        end
    end
end

function FlightRouteEngine.resolveFlightPathStatus(node)
    return node and node.undiscovered == true and L.UNDISCOVERED or L.UNREACHABLE
end

function FlightRouteEngine.resolveFlightSpeedMultiplier()
    if not (C_Traits and C_Traits.GetConfigIDByTreeID and C_Traits.GetNodeInfo) then return 1 end
    local isCallOk, config = pcall(C_Traits.GetConfigIDByTreeID, 1188)
    if not isCallOk or not config then return 1 end
    local isValid, node = pcall(C_Traits.GetNodeInfo, config, 110300)
    if isValid and type(node) == "table" and (tonumber(node.activeRank) or 0) > 0 then return 1.2 end
    return 1
end

function FlightRouteEngine.sumDirectedRouteYards(recordEntry, s)
    if not (recordEntry.segs and #recordEntry.segs > 0 and #recordEntry.segs == recordEntry.hops) then return end
    local grandTotal = 0
    local paths = BayzUIFlightMapRouteDistances or {}
    for _, seg in ipairs(recordEntry.segs) do
        local first, last = s.bySlot[seg[1]], s.bySlot[seg[2]]
        if not first or not last then return end
        local alphaVal, buttonWidget = first.nodeID, last.nodeID
        local yards = alphaVal and buttonWidget and paths[alphaVal] and paths[alphaVal][buttonWidget]
        if not resolveFiniteNumber(yards) or yards <= 0 then return end
        grandTotal = grandTotal + yards
    end
    return grandTotal
end

function FlightRouteEngine.queryVerifiedFlightFare(recordEntry)
    if not (recordEntry and recordEntry.type == "REACHABLE") then return end
    if TaxiNodeName and TaxiNodeName(recordEntry.slot) ~= recordEntry.name then return end
    if TaxiNodeGetType and TaxiNodeGetType(recordEntry.slot) ~= "REACHABLE" then return end
    local routes
    if GetNumRoutes then
        local isCallOk, value = pcall(GetNumRoutes, recordEntry.slot)
        if not isCallOk or not resolveFiniteNumber(value) or value < 1 then return end
        routes = value
    end
    local value = recordEntry.apiCost
    local isCallOk = resolveFiniteNumber(value)
    if not isCallOk and TaxiNodeCost then isCallOk, value = pcall(TaxiNodeCost, recordEntry.slot) end
    if isCallOk and resolveFiniteNumber(value) and value >= 0 then

        if value > 0 or (routes and recordEntry.segs and #recordEntry.segs == routes) then return floor(value) end
    end
end

function FlightRouteEngine.resolveNearestFlightNode(list, tx, ty)
    if not (resolveFiniteNumber(tx) and resolveFiniteNumber(ty)) then return end
    local best, bestD = nil, 0.0005 * 0.0005
    local ambiguous = false
    for _, nodeEntry in ipairs(list) do
        if resolveFiniteNumber(nodeEntry.tx) and resolveFiniteNumber(nodeEntry.ty) then
            local dxVal, dyVal = nodeEntry.tx - tx, nodeEntry.ty - ty
            local dataEntry = dxVal * dxVal + dyVal * dyVal
            if best and abs(dataEntry-bestD) < 1e-10 then ambiguous = true
            elseif dataEntry < bestD then best, bestD, ambiguous = nodeEntry, dataEntry, false end
        end
    end
    if not ambiguous then return best end
end

function FlightRouteEngine.traceConnectedHopSlots(slot, s)
    if s and s._hopSlotCache and s._hopSlotCache[slot] then return s._hopSlotCache[slot] end
    local outputList = {}
    local nodeEntry = GetNumRoutes and GetNumRoutes(slot) or 0
    if not resolveFiniteNumber(nodeEntry) or nodeEntry < 1 or nodeEntry > 64 then return outputList end
    local sxf, syf = TaxiGetSrcX, TaxiGetSrcY
    local dxf, dyf = TaxiGetDestX or TaxiGetDstX, TaxiGetDestY or TaxiGetDstY
    for hop = 1, nodeEntry do
        local alphaVal, buttonWidget
        if TaxiGetNodeSlot then
            alphaVal = TaxiGetNodeSlot(slot, hop, true)
            buttonWidget = TaxiGetNodeSlot(slot, hop, false)
        end
        if not (alphaVal and s.bySlot[alphaVal] and buttonWidget and s.bySlot[buttonWidget]) then
            alphaVal, buttonWidget = nil, nil
            if sxf and syf and dxf and dyf then
                local naVal = FlightRouteEngine.resolveNearestFlightNode(s.list, sxf(slot, hop), syf(slot, hop))
                local nbVal = FlightRouteEngine.resolveNearestFlightNode(s.list, dxf(slot, hop), dyf(slot, hop))
                alphaVal, buttonWidget = naVal and naVal.slot, nbVal and nbVal.slot
            end
        end
        if alphaVal and buttonWidget and alphaVal ~= buttonWidget then outputList[#outputList + 1] = { alphaVal, buttonWidget } end
    end

    if #outputList ~= nodeEntry or not s.currentSlot or outputList[1][1] ~= s.currentSlot or outputList[#outputList][2] ~= slot then return {} end
    for index=2,#outputList do if outputList[index-1][2] ~= outputList[index][1] then return {} end end
    if s then s._hopSlotCache = s._hopSlotCache or {}; s._hopSlotCache[slot] = outputList end
    return outputList
end

function FlightRouteEngine.resolveRegionScale(region)
    if region.GetEffectiveScale then return region:GetEffectiveScale() end
    local parentFrame = region.GetParent and region:GetParent()
    if parentFrame and parentFrame.GetEffectiveScale then return parentFrame:GetEffectiveScale() end
    return 1
end

local DEFAULT_FLIGHT_MAP_REGIONS = { "TaxiMap", "TaxiFrameInsetBg" }
function FlightRouteEngine.resolveDefaultFlightMapRect()
    for _, displayName in ipairs(DEFAULT_FLIGHT_MAP_REGIONS) do
        local region = _G[displayName]
        if region and region.GetLeft and region.GetTop and region.GetWidth and region.GetHeight then
            local left, top = region:GetLeft(), region:GetTop()
            local frameWidth, frameHeight = region:GetWidth(), region:GetHeight()
            local calculateCanvasScale = FlightRouteEngine.resolveRegionScale(region)
            if resolveFiniteNumber(left) and resolveFiniteNumber(top) and resolveFiniteNumber(frameWidth) and resolveFiniteNumber(frameHeight)
                and frameWidth > 1 and frameHeight > 1 and resolveFiniteNumber(calculateCanvasScale) and calculateCanvasScale > 0 then
                return left * calculateCanvasScale, top * calculateCanvasScale, frameWidth * calculateCanvasScale, frameHeight * calculateCanvasScale
            end
        end
    end
end

function FlightRouteEngine.calibrateFlightAxisLayout(s)
    local left, top, frameWidth, frameHeight = FlightRouteEngine.resolveDefaultFlightMapRect()
    local topVotes, bottomVotes = 0, 0
    for _, recordEntry in ipairs(s.list) do
        recordEntry.plotX, recordEntry.plotY = nil, nil
        if left and resolveFiniteNumber(recordEntry.tx) and resolveFiniteNumber(recordEntry.ty) then
            local button = _G["TaxiButton" .. recordEntry.slot]
            if button and button.GetCenter and (not button.IsShown or button:IsShown())
                and (not button.GetID or button:GetID() == recordEntry.slot) then
                local bxVal, byVal = button:GetCenter()
                local calculateCanvasScale = FlightRouteEngine.resolveRegionScale(button)
                if resolveFiniteNumber(bxVal) and resolveFiniteNumber(byVal) and resolveFiniteNumber(calculateCanvasScale) and calculateCanvasScale > 0 then
                    local coordX, coordY = (bxVal * calculateCanvasScale - left) / frameWidth, (top - byVal * calculateCanvasScale) / frameHeight
                    local direct, inverted = abs(coordY - recordEntry.ty), abs(coordY - (1 - recordEntry.ty))
                    if coordX >= 0 and coordX <= 1 and coordY >= 0 and coordY <= 1
                        and abs(coordX - recordEntry.tx) + min(direct, inverted) < 0.04 then
                        recordEntry.plotX, recordEntry.plotY = coordX, coordY
                        if direct + 0.05 < inverted then topVotes = topVotes + 1
                        elseif inverted + 0.05 < direct then bottomVotes = bottomVotes + 1 end
                    end
                end
            end
        end
    end
    s.invertFlightAxisY = bottomVotes > topVotes
    s.layoutSource = (topVotes + bottomVotes > 0) and "stock-buttons" or "taxi-api-top"
    for _, recordEntry in ipairs(s.list) do
        if not recordEntry.plotX and resolveFiniteNumber(recordEntry.tx) and resolveFiniteNumber(recordEntry.ty)
            and recordEntry.tx >= 0 and recordEntry.tx <= 1 and recordEntry.ty >= 0 and recordEntry.ty <= 1 then
            recordEntry.plotX = recordEntry.tx

            recordEntry.plotY = s.invertFlightAxisY and (1 - recordEntry.ty) or recordEntry.ty
        end
    end
end

function FlightRouteEngine.captureFlightGraphSnapshot()
    local s = { bySlot = {}, list = {} }
    local totalCount = NumTaxiNodes and NumTaxiNodes() or 0
    for index = 1, totalCount do
        local resolvedValue = FlightRouteEngine.resolveNodeTypeOf(index)
        if resolvedValue ~= "NONE" then
            local tx, ty
            if TaxiNodePosition then tx, ty = TaxiNodePosition(index) end
            local recordEntry = {
                slot = index, type = resolvedValue, tx = tx, ty = ty,
                name = (TaxiNodeName and TaxiNodeName(index)) or "?",

                cost = nil,
            }
            s.bySlot[index] = recordEntry
            s.list[#s.list + 1] = recordEntry
            if resolvedValue == "CURRENT" then s.current, s.currentSlot = recordEntry.name, recordEntry.slot end
        end
    end

    s.mapID = FlightRouteEngine.resolveContinentMapID()
    if GetTaxiMapID then
        local isCallOk,entityID = pcall(GetTaxiMapID)
        if isCallOk then s.flightMapID = entityID end
    end
    FlightRouteEngine.calibrateFlightAxisLayout(s)
    for _, recordEntry in ipairs(s.list) do
        if recordEntry.type == "REACHABLE" then recordEntry.hops = GetNumRoutes and GetNumRoutes(recordEntry.slot) or 0 end
    end
    FlightRouteEngine.enrichFlightNodesFromAPI(s)
    s.speedMultiplier = FlightRouteEngine.resolveFlightSpeedMultiplier()
    s.speedKey = tostring(s.flightMapID or s.mapID or "taxi") .. ":" .. (UnitFactionGroup and UnitFactionGroup("player") or "?")

    for _, recordEntry in ipairs(s.list) do
        if recordEntry.type == "REACHABLE" then
            recordEntry.segs = FlightRouteEngine.traceConnectedHopSlots(recordEntry.slot, s)
            recordEntry.dist = FlightRouteEngine.sumDirectedRouteYards(recordEntry, s)
            recordEntry.cost = FlightRouteEngine.queryVerifiedFlightFare(recordEntry)
            local route={"native-taxi-v2", tostring(s.flightMapID or s.mapID or "taxi"), UnitFactionGroup and UnitFactionGroup("player") or "?", s.current or "?"}
            for _,seg in ipairs(recordEntry.segs) do route[#route+1]=s.bySlot[seg[1]].name..">"..s.bySlot[seg[2]].name end
            if #recordEntry.segs == 0 then route[#route+1]="unresolved-hops:"..tostring(recordEntry.hops) end
            route[#route+1]=recordEntry.name
            route[#route+1]="speed:" .. tostring(s.speedMultiplier)
            recordEntry.timeKey=table.concat(route," | ")
            recordEntry.nodeKey = FlightRouteEngine.composeNodeKey(recordEntry, s)
        end
    end
    FlightRouteEngine.adoptNamedTimes(s)
    return s
end

function FlightRouteEngine.buildSnapshotHashKey(s)
    if not s then return "" end
    local parts = {}
    for _, recordEntry in ipairs(s.list) do
        parts[#parts + 1] = ("%d|%s|%s|%.4f|%.4f|%s|%s|%s|%s|%d"):format(recordEntry.slot, recordEntry.type, recordEntry.name,
            recordEntry.plotX or -1, recordEntry.plotY or -1, tostring(recordEntry.cost), tostring(recordEntry.hops), tostring(recordEntry.dist),
            tostring(recordEntry.undiscovered), recordEntry.segs and #recordEntry.segs or -1)
    end
    return table.concat(parts, ";")
end

function FlightRouteEngine.isNodeKey(key)
    if type(key) ~= "string" then return false end
    local ids = key:match("^%d+~%a+~%d+%.?%d*~(%d+~[%d~]*%d)$")
    if not ids or ids:find("~~", 1, true) then return false end
    local n = 0
    for id in ids:gmatch("%d+") do
        id = tonumber(id)
        if not id or id < 1 or id > 100000 then return false end
        n = n + 1
    end
    return n >= 2 and n <= 30
end

function FlightRouteEngine.composeNodeKey(recordEntry, s)
    local segs = recordEntry and recordEntry.segs
    if not (s and type(segs) == "table" and #segs > 0) then return nil end
    local first = s.bySlot[segs[1][1]]
    local ids = { first and first.nodeID }
    if not ids[1] then return nil end
    for _, seg in ipairs(segs) do
        local to = s.bySlot[seg[2]]
        if not (to and to.nodeID) then return nil end
        ids[#ids + 1] = to.nodeID
    end
    local key = table.concat({ tostring(s.flightMapID or s.mapID or ""),
        UnitFactionGroup and UnitFactionGroup("player") or "", tostring(s.speedMultiplier),
        table.concat(ids, "~") }, "~")
    return FlightRouteEngine.isNodeKey(key) and key or nil
end

function FlightRouteEngine.nodeKeyFromNames(key, idByName)
    local parts = {}
    for part in (key .. " | "):gmatch("(.-) | ") do parts[#parts + 1] = part end
    local n = #parts
    if n < 7 or parts[1] ~= "native-taxi-v2" then return nil end
    local speed = parts[n]:match("^speed:(.+)$")
    local ids = { idByName[parts[4]] }
    if not (speed and ids[1]) then return nil end
    local last = parts[4]
    for i = 5, n - 2 do
        local from, to = parts[i]:match("^(.-)>(.+)$")
        if from ~= last or not idByName[to] then return nil end
        ids[#ids + 1] = idByName[to]
        last = to
    end
    if last ~= parts[n - 1] then return nil end
    local nodeKey = table.concat({ parts[2], parts[3], speed, table.concat(ids, "~") }, "~")
    return FlightRouteEngine.isNodeKey(nodeKey) and nodeKey or nil
end

function FlightRouteEngine.adoptNamedTimes(s)
    local db = ns.DB
    if not (s and db and type(db.times) == "table") then return end
    if type(db.nodeTimes) ~= "table" then db.nodeTimes = {} end
    if type(db.nodeNames) ~= "table" then db.nodeNames = {} end
    local idByName = {}
    for _, e in ipairs(s.list) do
        if e.nodeID and type(e.name) == "string" and e.name ~= "" then
            if db.nodeNames[e.nodeID] ~= e.name then
                db.nodeNames[e.nodeID] = e.name
                FlightRouteEngine.nameIndex = nil
            end
            local had = idByName[e.name]

            idByName[e.name] = (had == nil or had == e.nodeID) and e.nodeID or false
        end
    end
    local mapKey = tostring(s.flightMapID or s.mapID or "taxi")
    FlightRouteEngine.adoptedMaps = FlightRouteEngine.adoptedMaps or {}
    if FlightRouteEngine.adoptedMaps[mapKey] then return end
    FlightRouteEngine.adoptedMaps[mapKey] = true
    local prefix = "native-taxi-v2 | " .. mapKey .. " | "
    for key, secs in pairs(db.times) do
        if type(key) == "string" and type(secs) == "number" and key:sub(1, #prefix) == prefix then
            local nodeKey = FlightRouteEngine.nodeKeyFromNames(key, idByName)
            if nodeKey and db.nodeTimes[nodeKey] == nil then db.nodeTimes[nodeKey] = secs end
        end
    end
end

function FlightRouteEngine.idByNodeName()
    if FlightRouteEngine.nameIndex then return FlightRouteEngine.nameIndex end
    local index = {}
    local names = ns.DB and type(ns.DB.nodeNames) == "table" and ns.DB.nodeNames or {}
    for id, name in pairs(names) do
        if type(id) == "number" and type(name) == "string" then
            local had = index[name]
            index[name] = (had == nil or had == id) and id or false
        end
    end
    FlightRouteEngine.nameIndex = index
    return index
end

function FlightRouteEngine.clientLocale()
    local loc = (GetLocale and GetLocale()) or "enUS"
    if loc == "esMX" then loc = "esES" elseif loc == "enGB" then loc = "enUS" end
    return loc
end

local MIN_SHARED_FLIGHT_SECS = 5
local MAX_SHARED_FLIGHT_SECS = 1200
local MAX_BLEND_DRIFT = 0.35
local CORROBORATE_TOLERANCE = 0.20
local pendingTimeReports = {}

local function medianNumber(list)
    local copy = {}
    for i = 1, #list do copy[i] = list[i] end
    table.sort(copy)
    local n = #copy
    if n == 0 then return nil end
    local mid = floor((n + 1) / 2)
    if n % 2 == 1 then return copy[mid] end
    return floor((copy[mid] + copy[mid + 1]) / 2 + 0.5)
end

function FlightRouteEngine.countUsedSharedTimes()
    local store = ns.Share and type(ns.Share.Store) == "function" and ns.Share.Store("T")
    if type(store) ~= "table" then return 0 end
    local db = type(ns.DB) == "table" and ns.DB or {}
    local times = type(db.times) == "table" and db.times or {}
    local nodeTimes = type(db.nodeTimes) == "table" and db.nodeTimes or {}
    local idByName
    local n = 0
    for key, secs in pairs(store) do
        secs = tonumber(secs)
        if type(key) == "string" and secs and secs >= MIN_SHARED_FLIGHT_SECS and secs <= MAX_SHARED_FLIGHT_SECS then
            local inUse
            if FlightRouteEngine.isNodeKey(key) then
                inUse = not nodeTimes[key]
            elseif not times[key] then
                idByName = idByName or FlightRouteEngine.idByNodeName()
                local nodeKey = FlightRouteEngine.nodeKeyFromNames(key, idByName)

                inUse = not (nodeKey and (nodeTimes[nodeKey] or store[nodeKey]))
            end
            if inUse then n = n + 1 end
        end
    end
    return n
end

if ns.Share and ns.Share.RegisterKind then
    ns.Share.RegisterKind("T", {
        budgetOwn = true,
        own = function(pause)
            local out = {}
            local db = ns.DB
            if type(db) ~= "table" then return out end
            for key, secs in pairs(type(db.nodeTimes) == "table" and db.nodeTimes or {}) do
                if type(secs) == "number" and secs >= MIN_SHARED_FLIGHT_SECS and secs <= MAX_SHARED_FLIGHT_SECS and FlightRouteEngine.isNodeKey(key) then
                    out[#out + 1] = "n" .. math.floor(secs + 0.5) .. "," .. key
                end
                if pause then pause() end
            end

            local lang = FlightRouteEngine.clientLocale()
            for key, secs in pairs(type(db.times) == "table" and db.times or {}) do
                if type(key) == "string" and type(secs) == "number" and secs >= MIN_SHARED_FLIGHT_SECS and secs <= MAX_SHARED_FLIGHT_SECS
                    and not key:find("[;~]") then
                    local route = key:gsub(" | ", "~")
                    local body = lang .. "," .. math.floor(secs + 0.5) .. "," .. route
                    if not route:find("|", 1, true) and #body < 200 then out[#out + 1] = body end
                end
                if pause then pause() end
            end
            return out
        end,
        receive = function(body, hash)
            if type(body) ~= "string" or (issecretvalue and issecretvalue(body)) then return false end
            local secs, key = body:match("^n(%d+),(.+)$")
            if secs then
                if not FlightRouteEngine.isNodeKey(key) then return false end
                if ns.DB and type(ns.DB.nodeTimes) == "table" and ns.DB.nodeTimes[key] then return false end
            else
                local lang, route
                lang, secs, route = body:match("^(%a%a%u%u),(%d+),(.+)$")
                if not lang or lang ~= FlightRouteEngine.clientLocale() or route:find("[\1-\31\127|]") then return false end
                key = route:gsub("~", " | ")
                if ns.DB and type(ns.DB.times) == "table" and ns.DB.times[key] then return false end
                local nodeKey = FlightRouteEngine.nodeKeyFromNames(key, FlightRouteEngine.idByNodeName())
                if nodeKey then
                    if ns.DB and type(ns.DB.nodeTimes) == "table" and ns.DB.nodeTimes[nodeKey] then return false end
                    key = nodeKey
                end
            end
            secs = tonumber(secs)
            if not secs or secs ~= floor(secs) or secs < MIN_SHARED_FLIGHT_SECS or secs > MAX_SHARED_FLIGHT_SECS then
                return false
            end
            local store = ns.Share.Store("T")
            local old = tonumber(store[key])
            if not old or old < MIN_SHARED_FLIGHT_SECS or old > MAX_SHARED_FLIGHT_SECS then
                local seed = type(ns.Share.Seed) == "function" and ns.Share.Seed("flightTimes")
                local sv = seed and tonumber(seed[key])
                if sv and sv >= MIN_SHARED_FLIGHT_SECS and sv <= MAX_SHARED_FLIGHT_SECS then
                    old = sv
                else
                    old = nil
                end
            end

            if not old then
                store[key] = secs
                pendingTimeReports[key] = nil
                return true
            end

            if abs(old - secs) <= 2 then return false end

            local relDiff = abs(secs - old) / old
            if relDiff <= MAX_BLEND_DRIFT then
                -- Within 35% of known route duration: weighted median/blend (existing weighted 2:1)
                local blended = floor((old * 2 + secs) / 3 + 0.5)
                if abs(blended - old) < 1 then return false end
                store[key] = blended
                pendingTimeReports[key] = nil
                return true
            end

            -- Diverges >35% from known duration: require >=2 distinct corroborating reports within 20%
            local bucket = pendingTimeReports[key]
            if not bucket then
                bucket = {}
                pendingTimeReports[key] = bucket
            end
            local tag = (type(hash) == "string" and hash ~= "") and hash or nil
            if tag then
                for i = 1, #bucket do
                    if bucket[i].tag == tag then return false end
                end
            end
            local agreeing = { secs }
            for i = 1, #bucket do
                local prev = bucket[i].secs
                if abs(prev - secs) / max(prev, secs) <= CORROBORATE_TOLERANCE then
                    agreeing[#agreeing + 1] = prev
                end
            end
            if #agreeing >= 2 then
                local med = medianNumber(agreeing)
                store[key] = med or secs
                pendingTimeReports[key] = nil
                return true
            end
            if #bucket >= 6 then table.remove(bucket, 1) end
            bucket[#bucket + 1] = { secs = secs, tag = tag }
            return false
        end,

        describe = function(body)
            local secs, key = body:match("^n(%d+),(.+)$")
            if not (secs and FlightRouteEngine.isNodeKey(key)) then return nil end
            local names = ns.DB and type(ns.DB.nodeNames) == "table" and ns.DB.nodeNames or {}
            local stops = {}
            for id in key:match("^%d+~%a+~[%d%.]+~(.+)$"):gmatch("%d+") do
                stops[#stops + 1] = names[tonumber(id)] or ("#" .. id)
            end
            secs = tonumber(secs) or 0
            return string.format("%s · %d:%02d", table.concat(stops, " > "), math.floor(secs / 60), secs % 60)
        end,

        used = function()
            return FlightRouteEngine.countUsedSharedTimes()
        end,
    })
end

function FlightRouteEngine.estimateFlightDuration(recordEntry)
    if not (ns.snap and ns.snap.current and recordEntry) then return end
    local nodeKey = recordEntry.nodeKey
    local function usable(v) return resolveFiniteNumber(v) and v >= 5 and v <= 3600 end
    local own = ns.DB.times[recordEntry.timeKey]
    if not usable(own) then own = nodeKey and type(ns.DB.nodeTimes) == "table" and ns.DB.nodeTimes[nodeKey] end
    if usable(own) then return own, true end

    local store = ns.Share and ns.Share.Store("T")
    local shared = store and nodeKey and store[nodeKey]
    if not usable(shared) then shared = store and recordEntry.timeKey and store[recordEntry.timeKey] end

    if not usable(shared) then
        local seed = ns.Share and type(ns.Share.Seed) == "function" and ns.Share.Seed("flightTimes")
        shared = seed and ((nodeKey and seed[nodeKey]) or (recordEntry.timeKey and seed[recordEntry.timeKey]))
    end
    if usable(shared) then return shared, true, true end
    if resolveFiniteNumber(recordEntry.dist) and recordEntry.dist > 0 then
        local speed = ns.DB.flightSpeeds[ns.snap.speedKey]
        if not resolveFiniteNumber(speed) or speed < 8 or speed > 120 then speed = 30.4 end
        local duration = recordEntry.dist / (speed * (ns.snap.speedMultiplier or 1))
        if resolveFiniteNumber(duration) and duration > 0 and duration <= 3600 then
            return max(1, floor(duration + 0.5)), false
        end
    end
end

function FlightRouteEngine.tooExpensive(node)
    if not (node and node.type == "REACHABLE" and resolveFiniteNumber(node.cost) and GetMoney) then return false end
    local money = GetMoney()
    return resolveFiniteNumber(money) and node.cost > money
end

function FlightRouteEngine.resolveFareText(node, size)
    local extractSafeTooltipText = resolveCoinText(node.cost, size)
    if FlightRouteEngine.tooExpensive(node) then return "|cffff4d4d" .. extractSafeTooltipText .. "|r" end
    return extractSafeTooltipText
end

function FlightRouteEngine.hasRecent(node)
    return node and ns.snap and ns.snap.current and ns.DB.recent[ns.snap.current] == node.name
end

function FlightRouteEngine.computeHopDistanceRatios(recordEntry)
    if not (ns.snap and recordEntry.segs and #recordEntry.segs > 1 and recordEntry.dist and recordEntry.dist > 0) then return end
    local paths, elapsedAcc, outputList = BayzUIFlightMapRouteDistances or {}, 0, {}
    for index, seg in ipairs(recordEntry.segs) do
        local alphaVal, buttonWidget = ns.snap.bySlot[seg[1]].nodeID, ns.snap.bySlot[seg[2]].nodeID
        local yards = alphaVal and buttonWidget and paths[alphaVal] and paths[alphaVal][buttonWidget]
        if not resolveFiniteNumber(yards) then return end
        elapsedAcc = elapsedAcc + yards
        outputList[index] = elapsedAcc / recordEntry.dist
    end
    return outputList
end

ns.ResolveFlightNodeStateType = FlightRouteEngine.resolveNodeTypeOf
ns.ResolvePlayerContinentMapID = FlightRouteEngine.resolveContinentMapID
ns.PopulateFlightNodesFromAPI = FlightRouteEngine.enrichFlightNodesFromAPI
ns.EvaluateFlightRouteReachability = FlightRouteEngine.resolveFlightPathStatus
ns.ResolveMountSpeedMultiplier = FlightRouteEngine.resolveFlightSpeedMultiplier
ns.CalculateDirectedRouteYards = FlightRouteEngine.sumDirectedRouteYards
ns.QueryVerifiedFlightRouteFare = FlightRouteEngine.queryVerifiedFlightFare
ns.FindNearestStationByFlightCoords = FlightRouteEngine.resolveNearestFlightNode
ns.TraceConnectedRouteHopSlots = FlightRouteEngine.traceConnectedHopSlots
ns.CalibrateFlightCanvasProjection = FlightRouteEngine.calibrateFlightAxisLayout
ns.CaptureActiveFlightGraphSnapshot = FlightRouteEngine.captureFlightGraphSnapshot
ns.ComputeFlightSnapshotSignature = FlightRouteEngine.buildSnapshotHashKey
ns.EstimateRouteFlightDuration = FlightRouteEngine.estimateFlightDuration
ns.IsRouteFareUnaffordable = FlightRouteEngine.tooExpensive
ns.FormatRouteFareDisplayText = FlightRouteEngine.resolveFareText
ns.IsRecentlyVisitedDestination = FlightRouteEngine.hasRecent
ns.CalculateRouteHopProgressFractions = FlightRouteEngine.computeHopDistanceRatios

ns.ContinentMapID = ns.ResolvePlayerContinentMapID
FlightRouteEngine.ResolvePlayerContinentMapID = ns.ResolvePlayerContinentMapID
ns.FareText = ns.FormatRouteFareDisplayText
FlightRouteEngine.FormatRouteFareDisplayText = ns.FormatRouteFareDisplayText
ns.FlightPathStatus = ns.EvaluateFlightRouteReachability
FlightRouteEngine.EvaluateFlightRouteReachability = ns.EvaluateFlightRouteReachability
ns.FlightSpeedMultiplier = ns.ResolveMountSpeedMultiplier
FlightRouteEngine.ResolveMountSpeedMultiplier = ns.ResolveMountSpeedMultiplier
ns.FlightTime = ns.EstimateRouteFlightDuration
FlightRouteEngine.EstimateRouteFlightDuration = ns.EstimateRouteFlightDuration
ns.HopFractions = ns.CalculateRouteHopProgressFractions
FlightRouteEngine.CalculateRouteHopProgressFractions = ns.CalculateRouteHopProgressFractions
ns.IsRecent = ns.IsRecentlyVisitedDestination
FlightRouteEngine.IsRecentlyVisitedDestination = ns.IsRecentlyVisitedDestination
ns.NativeFare = ns.QueryVerifiedFlightRouteFare
FlightRouteEngine.QueryVerifiedFlightRouteFare = ns.QueryVerifiedFlightRouteFare
ns.FindNearestStationByFlightCoords = ns.FindNearestStationByFlightCoords
FlightRouteEngine.FindNearestStationByFlightCoords = ns.FindNearestStationByFlightCoords
ns.NodeTypeOf = ns.ResolveFlightNodeStateType
FlightRouteEngine.ResolveFlightNodeStateType = ns.ResolveFlightNodeStateType
ns.CalibrateFlightCanvasProjection = ns.CalibrateFlightCanvasProjection
FlightRouteEngine.CalibrateFlightCanvasProjection = ns.CalibrateFlightCanvasProjection
ns.RouteDistance = ns.CalculateDirectedRouteYards
FlightRouteEngine.CalculateDirectedRouteYards = ns.CalculateDirectedRouteYards
ns.RouteSlots = ns.TraceConnectedRouteHopSlots
FlightRouteEngine.TraceConnectedRouteHopSlots = ns.TraceConnectedRouteHopSlots
ns.SnapSignature = ns.ComputeFlightSnapshotSignature
FlightRouteEngine.ComputeFlightSnapshotSignature = ns.ComputeFlightSnapshotSignature
ns.TakeSnapshot = ns.CaptureActiveFlightGraphSnapshot
FlightRouteEngine.CaptureActiveFlightGraphSnapshot = ns.CaptureActiveFlightGraphSnapshot
ns.TooExpensive = ns.IsRouteFareUnaffordable
FlightRouteEngine.IsRouteFareUnaffordable = ns.IsRouteFareUnaffordable
ns.PopulateFlightNodesFromAPI = ns.PopulateFlightNodesFromAPI
FlightRouteEngine.PopulateFlightNodesFromAPI = ns.PopulateFlightNodesFromAPI

local SmartRouter = ns.SmartRouter or {}
ns.SmartRouter = SmartRouter

local activeTrip = nil
local tripListeners = {}

local FACTION_NEUTRAL = (Enum and Enum.FlightPathFaction and Enum.FlightPathFaction.Neutral) or 0
local FACTION_HORDE = (Enum and Enum.FlightPathFaction and Enum.FlightPathFaction.Horde) or 1
local FACTION_ALLIANCE = (Enum and Enum.FlightPathFaction and Enum.FlightPathFaction.Alliance) or 2

local CITY_CONTINENTS = {
    [1453] = 1415, [1455] = 1415, [1458] = 1415,
    [1454] = 1414, [1456] = 1414, [1457] = 1414,
}
local INSTANCE_CONTINENTS = { [0] = 1415, [1] = 1414 }

local function isSecret(v)
    return issecretvalue and issecretvalue(v) or false
end

local function makeVec2(x, y)
    if type(CreateVector2D) == "function" then
        local ok, v = pcall(CreateVector2D, x, y)
        if ok and v then return v end
    end
    return { x = x, y = y, GetXY = function(self) return self.x, self.y end }
end

local function unpackVec2(v)
    if type(v) ~= "table" or isSecret(v) then return nil, nil end
    local x, y
    if type(v.GetXY) == "function" then
        local ok, a, b = pcall(v.GetXY, v)
        if ok then x, y = a, b end
    end
    if x == nil or y == nil then x, y = v.x, v.y end
    if resolveFiniteNumber(x) and resolveFiniteNumber(y) then
        return x, y
    end
    return nil, nil
end

local function resolveMapContinent(mapID)
    if not resolveFiniteNumber(mapID) then return nil end
    if mapID == 1415 or mapID == 1414 then return mapID end
    if CITY_CONTINENTS[mapID] then return CITY_CONTINENTS[mapID] end
    if type(ns.ZONE_LABELS) == "table" then
        if ns.ZONE_LABELS[1415] and ns.ZONE_LABELS[1415][mapID] then return 1415 end
        if ns.ZONE_LABELS[1414] and ns.ZONE_LABELS[1414][mapID] then return 1414 end
    end
    if C_Map and type(C_Map.GetMapInfo) == "function" then
        local cur = mapID
        for _ = 1, 10 do
            if not resolveFiniteNumber(cur) or cur == 0 then break end
            local ok, info = pcall(C_Map.GetMapInfo, cur)
            if not ok or type(info) ~= "table" then break end
            if info.mapType == CONTINENT then return cur end
            if resolveFiniteNumber(info.mapType) and info.mapType < CONTINENT then break end
            cur = info.parentMapID
        end
    end
    return nil
end

local function mapToWorld(mapID, x, y)
    if not (resolveFiniteNumber(mapID) and resolveFiniteNumber(x) and resolveFiniteNumber(y)) then return nil end
    if not (C_Map and type(C_Map.GetWorldPosFromMapPos) == "function") then return nil end
    local ok, instID, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, makeVec2(x, y))
    if not ok or not resolveFiniteNumber(instID) then return nil end
    local wx, wy = unpackVec2(pos)
    if wx and wy then return instID, wx, wy end
    return nil
end

local function projectToContinent(destMapID, destX, destY, targetCont, dInst, dwx, dwy)
    if destMapID == targetCont then return destX, destY end
    if dInst and dwx and dwy and C_Map and type(C_Map.GetMapPosFromWorldPos) == "function" then
        local ok, onMap, pos = pcall(C_Map.GetMapPosFromWorldPos, dInst, makeVec2(dwx, dwy), targetCont)
        if ok and (onMap == nil or onMap == targetCont) then
            local cx, cy = unpackVec2(pos)
            if cx and cy and cx >= -0.01 and cx <= 1.01 and cy >= -0.01 and cy <= 1.01 then
                return cx, cy
            end
        end
    end
    if C_Map and type(C_Map.GetMapRectOnMap) == "function" then
        local ok, x0, x1, y0, y1 = pcall(C_Map.GetMapRectOnMap, destMapID, targetCont)
        if ok and resolveFiniteNumber(x0) and resolveFiniteNumber(x1) and resolveFiniteNumber(y0) and resolveFiniteNumber(y1)
            and x1 > x0 and y1 > y0 then
            return x0 + destX * (x1 - x0), y0 + destY * (y1 - y0)
        end
    end
    return nil, nil
end

local function getPlayerPos()
    if not (C_Map and type(C_Map.GetBestMapForUnit) == "function") then return nil end
    local okM, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if not okM or not resolveFiniteNumber(mapID) then return nil end
    local px, py
    if type(C_Map.GetPlayerMapPosition) == "function" then
        local okP, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
        if okP then px, py = unpackVec2(pos) end
    end
    if px == 0 and py == 0 then px, py = nil, nil end
    return mapID, px, py
end

local function isFactionAllowed(nodeFaction, playerFac)
    if nodeFaction == nil or nodeFaction == FACTION_NEUTRAL then return true end
    if playerFac == "Alliance" then return nodeFaction ~= FACTION_HORDE end
    if playerFac == "Horde" then return nodeFaction ~= FACTION_ALLIANCE end
    return true
end

local function isTransportNode(info)
    local atlas = info.atlasName or info.textureKit
    return type(atlas) == "string" and atlas:find("Continent", 1, true) ~= nil
end

local function collectNodesForContinent(contMapID, fallbackMapID, opts)
    local raw = type(opts) == "table" and type(opts.nodes) == "table" and opts.nodes or nil
    local usedMap = contMapID or fallbackMapID
    if not raw and C_TaxiMap and type(C_TaxiMap.GetTaxiNodesForMap) == "function" then
        if contMapID then
            local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, contMapID)
            if ok and type(list) == "table" and #list > 0 then
                raw = list
                usedMap = contMapID
            end
        end
        if (not raw or #raw == 0) and fallbackMapID and fallbackMapID ~= contMapID then
            local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, fallbackMapID)
            if ok and type(list) == "table" and #list > 0 then
                raw = list
                usedMap = fallbackMapID
            end
        end
    end
    if (not raw or #raw == 0) and ns.DB and type(ns.DB.knownNodes) == "table" and usedMap then
        raw = ns.DB.knownNodes[usedMap]
    end
    if type(raw) ~= "table" then return {}, usedMap end

    local playerFac = type(UnitFactionGroup) == "function" and select(2, pcall(UnitFactionGroup, "player")) or nil
    if isSecret(playerFac) then playerFac = nil end
    local includeUndiscovered = type(opts) == "table" and opts.includeUndiscovered == true
    local out = {}
    local seen = {}
    for _, info in ipairs(raw) do
        if type(info) == "table" then
            local name = info.name
            if type(name) == "string" and not isSecret(name) and name ~= ""
                and not name:lower():find("^zz")
                and not isTransportNode(info)
                and not (ns.IsPlaceholderFlightNode and ns.IsPlaceholderFlightNode(info))
                and isFactionAllowed(info.faction, playerFac)
                and (includeUndiscovered or info.isUndiscovered ~= true) then
                local nx, ny = unpackVec2(info.position)
                if not nx and resolveFiniteNumber(info.x) and resolveFiniteNumber(info.y) then
                    nx, ny = info.x, info.y
                end
                if nx and ny and nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
                    local key = (resolveFiniteNumber(info.nodeID) and info.nodeID > 0) and info.nodeID or name
                    if not seen[key] then
                        seen[key] = true
                        out[#out + 1] = {
                            nodeID = resolveFiniteNumber(info.nodeID) and info.nodeID > 0 and info.nodeID or nil,
                            name = name,
                            x = nx,
                            y = ny,
                            faction = info.faction,
                        }
                    end
                end
            end
        end
    end
    return out, usedMap
end

function SmartRouter.ShortestRouteYards(fromID, toID)
    if not (resolveFiniteNumber(fromID) and resolveFiniteNumber(toID)) then return nil end
    if fromID == toID then return 0 end
    local paths = BayzUIFlightMapRouteDistances
    if type(paths) ~= "table" or type(paths[fromID]) ~= "table" then return nil end

    local dist = { [fromID] = 0 }
    local visited = {}
    for _ = 1, 200 do
        local u, best = nil, math.huge
        for nodeID, d in pairs(dist) do
            if not visited[nodeID] and d < best then
                u, best = nodeID, d
            end
        end
        if not u then break end
        if u == toID then return best end
        visited[u] = true
        local edges = paths[u]
        if type(edges) == "table" then
            for v, yards in pairs(edges) do
                if not visited[v] and resolveFiniteNumber(yards) and yards > 0 then
                    local alt = best + yards
                    if alt < (dist[v] or math.huge) then
                        dist[v] = alt
                    end
                end
            end
        end
    end
    return nil
end

local function estimateTripETA(originNode, destNode, contMapID, nodeMapID)
    if not (originNode and destNode) then return nil end
    if originNode.nodeID and destNode.nodeID and originNode.nodeID == destNode.nodeID then return nil end
    local playerFac = type(UnitFactionGroup) == "function" and select(2, pcall(UnitFactionGroup, "player")) or "?"
    if isSecret(playerFac) then playerFac = "?" end
    local speedKey = tostring(contMapID or nodeMapID or "taxi") .. ":" .. tostring(playerFac or "?")
    local speed = ns.DB and type(ns.DB.flightSpeeds) == "table" and ns.DB.flightSpeeds[speedKey]
    if not resolveFiniteNumber(speed) or speed < 8 or speed > 120 then speed = 30.4 end
    local mult = FlightRouteEngine.resolveFlightSpeedMultiplier()

    local yards
    if originNode.nodeID and destNode.nodeID then
        yards = SmartRouter.ShortestRouteYards(originNode.nodeID, destNode.nodeID)
    end
    if resolveFiniteNumber(yards) and yards > 0 then
        local dur = yards / (speed * mult)
        if resolveFiniteNumber(dur) and dur > 0 and dur <= 3600 then
            return max(1, floor(dur + 0.5))
        end
    end

    local oInst, owx, owy = mapToWorld(nodeMapID, originNode.x, originNode.y)
    local dInst, dwx, dwy = mapToWorld(nodeMapID, destNode.x, destNode.y)
    if oInst and dInst and oInst == dInst and owx and dwx then
        local dx, dy = dwx - owx, dwy - owy
        local euclid = math.sqrt(dx * dx + dy * dy)
        if euclid > 10 then
            local dur = (euclid * 1.15) / (speed * mult)
            if resolveFiniteNumber(dur) and dur > 0 and dur <= 3600 then
                return max(1, floor(dur + 0.5))
            end
        end
    end
    return nil
end

local function resolveCrossContinentHint(pCont, dCont)
    local fac = type(UnitFactionGroup) == "function" and select(2, pcall(UnitFactionGroup, "player")) or nil
    if isSecret(fac) then fac = nil end
    local suffix = (fac == "Alliance" and "_A") or (fac == "Horde" and "_H") or "_N"
    if pCont == 1415 and dCont == 1414 then
        return L["SMART_TRANSIT_EK_TO_KAL" .. suffix]
    elseif pCont == 1414 and dCont == 1415 then
        return L["SMART_TRANSIT_KAL_TO_EK" .. suffix]
    end
    return nil
end

function SmartRouter.NotifyChanged()
    for _, fn in ipairs(tripListeners) do
        pcall(fn, activeTrip)
    end
end

function SmartRouter.OnTripChanged(fn)
    if type(fn) == "function" then
        tripListeners[#tripListeners + 1] = fn
    end
end

function SmartRouter.MatchNodeInSnapshot(nodes, trip)
    if type(nodes) ~= "table" or type(trip) ~= "table" then return nil end
    if resolveFiniteNumber(trip.nodeID) then
        for _, node in ipairs(nodes) do
            if node.nodeID == trip.nodeID then return node end
        end
    end
    if type(trip.nodeName) == "string" and trip.nodeName ~= "" then
        for _, node in ipairs(nodes) do
            if node.name == trip.nodeName then return node end
        end
        local wantShort = ns.ExtractShortStationName(trip.nodeName)
        for _, node in ipairs(nodes) do
            if ns.ExtractShortStationName(node.name) == wantShort then return node end
        end
    end
    return nil
end

function SmartRouter.CacheKnownNodes(contMapID, list)
    if not (ns.DB and resolveFiniteNumber(contMapID) and type(list) == "table" and #list > 0) then return end
    if type(ns.DB.knownNodes) ~= "table" then ns.DB.knownNodes = {} end
    local saved = {}
    for _, rec in ipairs(list) do
        if type(rec) == "table" and type(rec.name) == "string" and rec.name ~= "" then
            local nx = rec.wx or rec.plotX or rec.tx
            local ny = rec.wy or rec.plotY or rec.ty
            if resolveFiniteNumber(nx) and resolveFiniteNumber(ny) then
                saved[#saved + 1] = {
                    nodeID = rec.nodeID,
                    name = rec.name,
                    x = nx,
                    y = ny,
                    isUndiscovered = rec.undiscovered == true or nil,
                }
            end
        end
    end
    if #saved > 0 then ns.DB.knownNodes[contMapID] = saved end
end

function SmartRouter.PlanTrip(destMapID, destX, destY, label, opts)
    if not (resolveFiniteNumber(destMapID) and resolveFiniteNumber(destX) and resolveFiniteNumber(destY)) then
        return nil, "invalid_args"
    end
    if destX > 1 or destY > 1 then
        destX, destY = destX / 100, destY / 100
    end
    if destX < 0 or destX > 1 or destY < 0 or destY > 1 then
        return nil, "invalid_coords"
    end
    if type(label) ~= "string" or isSecret(label) or label == "" then
        local info = C_Map and type(C_Map.GetMapInfo) == "function" and select(2, pcall(C_Map.GetMapInfo, destMapID))
        label = (type(info) == "table" and type(info.name) == "string" and info.name ~= "" and info.name) or ("#" .. tostring(destMapID))
    end

    local pMapID, px, py = getPlayerPos()
    local pInst, pwx, pwy = nil, nil, nil
    if pMapID and px and py then
        pInst, pwx, pwy = mapToWorld(pMapID, px, py)
    end
    local dInst, dwx, dwy = mapToWorld(destMapID, destX, destY)

    local pCont = resolveMapContinent(pMapID) or (pInst and INSTANCE_CONTINENTS[pInst]) or nil
    local dCont = resolveMapContinent(destMapID) or (dInst and INSTANCE_CONTINENTS[dInst]) or nil
    local crossContinent = ((pCont and dCont and pCont ~= dCont) or (pInst and dInst and pInst ~= dInst)) and true or false

    local force = type(opts) == "table" and opts.force == true
    local minYards = (type(opts) == "table" and resolveFiniteNumber(opts.minYards)) and opts.minYards or 1500
    if not force and not crossContinent then
        local directYards
        if pInst and dInst and pInst == dInst and pwx and dwx then
            local dx, dy = dwx - pwx, dwy - pwy
            directYards = math.sqrt(dx * dx + dy * dy)
        elseif pMapID and pMapID == destMapID and px and py then
            local mw, mh = 3000, 2000
            if C_Map and type(C_Map.GetMapWorldSize) == "function" then
                local okS, w, h = pcall(C_Map.GetMapWorldSize, pMapID)
                if okS and resolveFiniteNumber(w) and resolveFiniteNumber(h) and w > 0 and h > 0 then
                    mw, mh = w, h
                end
            elseif pMapID == 1414 or pMapID == 1415 then
                mw, mh = 22000, 15000
            end
            local dx, dy = (destX - px) * mw, (destY - py) * mh
            directYards = math.sqrt(dx * dx + dy * dy)
        end
        if directYards and directYards <= minYards then
            return nil, "nearby"
        end
    end

    local nodes, nodeMapID = collectNodesForContinent(dCont, destMapID, opts)
    if #nodes == 0 then
        return nil, "no_node"
    end

    local destProjX, destProjY = projectToContinent(destMapID, destX, destY, nodeMapID, dInst, dwx, dwy)
    if not (destProjX and destProjY) then
        destProjX, destProjY = destX, destY
    end

    local bestNode, bestDist = nil, math.huge
    for _, node in ipairs(nodes) do
        local d
        if dInst and dwx and dwy then
            local nInst, nwx, nwy = mapToWorld(nodeMapID, node.x, node.y)
            if nInst and nInst == dInst and nwx and nwy then
                local dx, dy = nwx - dwx, nwy - dwy
                d = math.sqrt(dx * dx + dy * dy)
            end
        end
        if not d then
            local dx = (node.x - destProjX) * 1002
            local dy = (node.y - destProjY) * 668
            d = math.sqrt(dx * dx + dy * dy)
        end
        if d < bestDist then
            bestNode, bestDist = node, d
        end
    end
    if not bestNode then
        return nil, "no_node"
    end

    local etaSec
    if not crossContinent and pMapID and px and py then
        local pProjX, pProjY = projectToContinent(pMapID, px, py, nodeMapID, pInst, pwx, pwy)
        local originNode, originBest = nil, math.huge
        for _, node in ipairs(nodes) do
            local d
            if pInst and pwx and pwy then
                local nInst, nwx, nwy = mapToWorld(nodeMapID, node.x, node.y)
                if nInst and nInst == pInst and nwx and nwy then
                    local dx, dy = nwx - pwx, nwy - pwy
                    d = math.sqrt(dx * dx + dy * dy)
                end
            end
            if not d and pProjX and pProjY then
                local dx = (node.x - pProjX) * 1002
                local dy = (node.y - pProjY) * 668
                d = math.sqrt(dx * dx + dy * dy)
            end
            if d and d < originBest then
                originNode, originBest = node, d
            end
        end
        if originNode then
            etaSec = estimateTripETA(originNode, bestNode, dCont, nodeMapID)
        end
    end

    local nodeKey = bestNode.nodeID and ("n" .. tostring(bestNode.nodeID)) or bestNode.name
    activeTrip = {
        destMapID = destMapID,
        destX = destX,
        destY = destY,
        label = label,
        nodeKey = nodeKey,
        nodeID = bestNode.nodeID,
        nodeName = bestNode.name,
        nodeMapID = nodeMapID,
        nodeX = bestNode.x,
        nodeY = bestNode.y,
        etaSec = etaSec,
        crossContinent = crossContinent,
        transitHint = crossContinent and resolveCrossContinentHint(pCont, dCont) or nil,
        inFlight = false,
    }
    SmartRouter.NotifyChanged()
    return activeTrip
end

function SmartRouter.GetActiveTrip()
    return activeTrip
end

function SmartRouter.ClearActiveTrip()
    if not activeTrip and not (ns.DB and ns.DB.activeTrip) then return end
    activeTrip = nil
    if ns.DB then ns.DB.activeTrip = nil end
    SmartRouter.NotifyChanged()
end

function SmartRouter.MarkInFlight()
    if not activeTrip then return end
    activeTrip.inFlight = true
    if ns.DB then
        ns.DB.activeTrip = {
            destMapID = activeTrip.destMapID,
            destX = activeTrip.destX,
            destY = activeTrip.destY,
            label = activeTrip.label,
            nodeKey = activeTrip.nodeKey,
            nodeID = activeTrip.nodeID,
            nodeName = activeTrip.nodeName,
            nodeMapID = activeTrip.nodeMapID,
            nodeX = activeTrip.nodeX,
            nodeY = activeTrip.nodeY,
            etaSec = activeTrip.etaSec,
            crossContinent = activeTrip.crossContinent,
            transitHint = activeTrip.transitHint,
            inFlight = true,
        }
    end
end

function SmartRouter.RestoreFinalWaypoint()
    local trip = activeTrip
    if not (trip and trip.inFlight) then return false end
    if type(UnitOnTaxi) == "function" then
        local okT, onTaxi = pcall(UnitOnTaxi, "player")
        if okT and not isSecret(onTaxi) and onTaxi then return false end
    end
    activeTrip = nil
    if ns.DB then ns.DB.activeTrip = nil end

    if C_Map and type(C_Map.SetUserWaypoint) == "function" and UiMapPoint and type(UiMapPoint.CreateFromCoordinates) == "function" then
        local canSet = true
        if type(C_Map.CanSetUserWaypointOnMap) == "function" then
            local okCan, allowed = pcall(C_Map.CanSetUserWaypointOnMap, trip.destMapID)
            if okCan and allowed == false then canSet = false end
        end
        if canSet then
            local okPt, pt = pcall(UiMapPoint.CreateFromCoordinates, trip.destMapID, trip.destX, trip.destY)
            if okPt and pt then
                pcall(C_Map.SetUserWaypoint, pt)
                if C_SuperTrack and type(C_SuperTrack.SetSuperTrackedUserWaypoint) == "function" then
                    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
                end
            end
        end
    end

    local arrow = _G.BayzUI_WaypointArrow
    if type(arrow) == "table" then
        if type(arrow.SetLabel) == "function" then
            pcall(arrow.SetLabel, trip.label, "BayzUI - FlightMap")
        end
        if type(arrow.Refresh) == "function" then
            pcall(arrow.Refresh)
        end
    end

    if ns.Print and L and L.SMART_RESTORED then
        ns.Print(L.SMART_RESTORED:format(tostring(trip.label or "")))
    end
    SmartRouter.NotifyChanged()
    return true
end

function SmartRouter.OnFlightLanded()
    return SmartRouter.RestoreFinalWaypoint()
end

if hooksecurefunc and TakeTaxiNode then
    hooksecurefunc("TakeTaxiNode", function()
        if activeTrip then
            SmartRouter.MarkInFlight()
        end
    end)
end

local tripEventFrame = CreateFrame("Frame")
pcall(tripEventFrame.RegisterEvent, tripEventFrame, "PLAYER_CONTROL_LOST")
pcall(tripEventFrame.RegisterEvent, tripEventFrame, "PLAYER_CONTROL_GAINED")
pcall(tripEventFrame.RegisterEvent, tripEventFrame, "PLAYER_ENTERING_WORLD")
tripEventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_CONTROL_LOST" then
        if not activeTrip then return end
        if type(UnitOnTaxi) == "function" then
            local okT, onTaxi = pcall(UnitOnTaxi, "player")
            if okT and not isSecret(onTaxi) and onTaxi then
                SmartRouter.MarkInFlight()
                return
            end
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0.3, function()
                    if activeTrip and not activeTrip.inFlight then
                        local ok2, on2 = pcall(UnitOnTaxi, "player")
                        if ok2 and not isSecret(on2) and on2 then
                            SmartRouter.MarkInFlight()
                        end
                    end
                end)
            end
        end
    elseif event == "PLAYER_CONTROL_GAINED" then
        if activeTrip and activeTrip.inFlight then
            SmartRouter.RestoreFinalWaypoint()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not activeTrip and ns.DB and type(ns.DB.activeTrip) == "table" then
            local onTaxi = type(UnitOnTaxi) == "function" and select(2, pcall(UnitOnTaxi, "player"))
            if not isSecret(onTaxi) and onTaxi then
                activeTrip = ns.DB.activeTrip
                activeTrip.inFlight = true
            else
                ns.DB.activeTrip = nil
            end
        end
    end
end)

_G.BayzUI_FlightMapAPI = {
    version = 1,
    PlanTrip = SmartRouter.PlanTrip,
    GetActiveTrip = SmartRouter.GetActiveTrip,
    ClearActiveTrip = SmartRouter.ClearActiveTrip,
}
