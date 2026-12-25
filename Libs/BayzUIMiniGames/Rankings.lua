local ADDON_NAME, ns = ...
local MG = _G.BayzUI_MiniGames
if not MG or MG.owner ~= ADDON_NAME then return end

local type, pairs, ipairs, tonumber, tostring, pcall, select, next =
    type, pairs, ipairs, tonumber, tostring, pcall, select, next
local floor, max, random, format, sort, remove, huge =
    math.floor, math.max, math.random, string.format, table.sort, table.remove, math.huge

local Rankings = {}
MG.Rankings = Rankings

local PREFIX = "BayzUIMGRank"
local SHARED_CHANNEL_NAME = "bayzdata26"

local MAX_PLAYERS_PER_BOARD = 30
local MAX_BOARDS = 60
local MAX_PLAYER_NAME_LEN = 40
local MAX_SONG_ID_LEN = 32
local MAX_BODY_LEN = 200
local MAX_TIME_SECS = 3599
local MAX_RHYTHM_SCORE = 5000000
local MAX_BUBBLE_SCORE = 10000000
local MAX_BUBBLE_STAGE = 99
local MAX_BUBBLE_STAGE_MODE = 12

local MAX_SENDER_MSGS = 60
local SENDER_WINDOW_SEC = 60
local REQUEST_COOLDOWN = 30
local REPLY_COOLDOWN = 20
local MAX_REPLY_RECORDS = 6
local REPLY_JITTER_MIN = 0.35
local REPLY_JITTER_MAX = 1.95
local SEND_PACE_SEC = 0.25
local MAX_QUEUE_SIZE = 64

local TIME_LEVELS = {
    mines     = { easy = true, normal = true, hard = true },
    memory    = { easy = true, normal = true },
    puzzle    = { easy = true, normal = true },
    solitaire = { draw1 = true, draw3 = true },
    sudoku    = { easy = true, normal = true, hard = true },
}

local MIN_TIME_SECS = {
    ["mines:easy"]      = 3,
    ["mines:normal"]    = 8,
    ["mines:hard"]      = 15,
    ["memory:easy"]     = 4,
    ["memory:normal"]   = 8,
    ["puzzle:easy"]     = 2,
    ["puzzle:normal"]   = 5,
    ["solitaire:draw1"] = 15,
    ["solitaire:draw3"] = 15,
    ["sudoku:easy"]     = 15,
    ["sudoku:normal"]   = 25,
    ["sudoku:hard"]     = 35,
}

local BUILTIN_SONG_IDS = {
    neon_boulevard      = true,
    midnight_turntable  = true,
    starlight_overdrive = true,
    cybernetic_pulse    = true,
    astral_finale       = true,
}

local BUBBLE_LEVELS = {
    stage   = true,
    endless = true,
}

local VALID_MODES = {
    ["4K"] = true,
    ["5K"] = true,
    ["7K"] = true,
}

local VALID_DIFFS = {
    easy   = true,
    normal = true,
    hard   = true,
}

local VALID_GRADES = {
    ["S+"] = true,
    S = true,
    A = true,
    B = true,
    C = true,
    D = true,
    F = true,
}

local VALID_CLASSES = {
    WARRIOR     = true,
    PALADIN     = true,
    HUNTER      = true,
    ROGUE       = true,
    PRIEST      = true,
    DEATHKNIGHT = true,
    SHAMAN      = true,
    MAGE        = true,
    WARLOCK     = true,
    MONK        = true,
    DRUID       = true,
    DEMONHUNTER = true,
    EVOKER      = true,
    NONE        = true,
}

local CLASS_COLORS = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.25, 0.78, 0.92 },
    WARLOCK     = { 0.53, 0.53, 0.93 },
    MONK        = { 0.00, 1.00, 0.60 },
    DRUID       = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER      = { 0.20, 0.58, 0.50 },
}

local FALLBACK_COLOR = { 0.80, 0.88, 0.96 }

local function isSecret(v)
    if type(issecretvalue) == "function" then
        return issecretvalue(v) and true or false
    end
    return false
end

local function safeString(v)
    if v == nil or isSecret(v) or type(v) ~= "string" then
        return nil
    end
    return v
end

local function nowClock()
    if type(GetTime) == "function" then
        local ok, t = pcall(GetTime)
        if ok and type(t) == "number" and t == t and t ~= huge and t ~= -huge then
            return t
        end
    end
    return 0
end

local function isFiniteNumber(v)
    return type(v) == "number" and v == v and v ~= huge and v ~= -huge
end

local function parseIntIn(v, minV, maxV)
    if isSecret(v) then
        return nil
    end
    if type(v) == "string" then
        if #v == 0 or #v > 12 or not v:match("^%d+$") then
            return nil
        end
        v = tonumber(v)
    end
    if not isFiniteNumber(v) or v ~= floor(v) then
        return nil
    end
    if v < minV or v > maxV then
        return nil
    end
    return v
end

local function trimUtf8(str, maxBytes)
    if #str <= maxBytes then
        return str
    end
    local i = maxBytes
    while i > 0 do
        local nextB = str:byte(i + 1)
        if not nextB or nextB < 128 or nextB >= 192 then
            break
        end
        i = i - 1
    end
    return str:sub(1, i)
end

local function sanitizePlayerName(name)
    name = safeString(name)
    if not name then
        return nil
    end
    if name:find("[%z\1-\31\127|,;~]") then
        return nil
    end
    local trimmed = name:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" or #trimmed > MAX_PLAYER_NAME_LEN then
        return nil
    end
    return trimmed
end

local function normalizeClass(classToken)
    classToken = safeString(classToken)
    if classToken and VALID_CLASSES[classToken] then
        return classToken
    end
    return "NONE"
end

local function nowEpoch()
    if type(time) == "function" then
        local ok, ts = pcall(time)
        if ok and type(ts) == "number" and ts == ts and ts > 0 then
            return floor(ts)
        end
    end
    return max(1, floor(nowClock()))
end

local function isValidSongId(songId)
    songId = safeString(songId)
    if not songId or #songId == 0 or #songId > MAX_SONG_ID_LEN then
        return false
    end
    if not songId:match("^[%w_%-]+$") then
        return false
    end
    local songs = MG.RhythmSongs
    if type(songs) == "table" and #songs > 0 then
        for i = 1, #songs do
            local s = songs[i]
            if type(s) == "table" and s.id == songId then
                return true
            end
        end
        local standalone = rawget(_G, "BayzUI_Rhythm")
        if type(standalone) == "table" and type(standalone.customSongs) == "table" then
            for i = 1, #standalone.customSongs do
                local s = standalone.customSongs[i]
                if type(s) == "table" and s.id == songId then
                    return true
                end
            end
        end
        return false
    end
    return BUILTIN_SONG_IDS[songId] == true
end

local function minTimeForBoard(boardKey)
    return MIN_TIME_SECS[boardKey] or 1
end

local function maxRhythmScoreFor(songId, mode, diff)
    local songs = MG.RhythmSongs
    local engine = MG.RhythmEngine
    if type(songs) == "table" and type(engine) == "table" and type(engine.CountNotes) == "function" then
        for i = 1, #songs do
            local s = songs[i]
            if type(s) == "table" and s.id == songId then
                local ok, n = pcall(engine.CountNotes, s, mode, diff)
                if ok and type(n) == "number" and n > 0 then
                    local cap = n * 2200
                    if cap < 250000 then cap = 250000 end
                    if cap > MAX_RHYTHM_SCORE then cap = MAX_RHYTHM_SCORE end
                    return cap
                end
                break
            end
        end
    end
    return MAX_RHYTHM_SCORE
end

local function isPlausibleRhythm(songId, mode, diff, score, acc10, grade, fullCombo, allKool)
    if not score or score < 1 or score > maxRhythmScoreFor(songId, mode, diff) then
        return false
    end
    if not acc10 or acc10 < 0 or acc10 > 1000 then
        return false
    end
    if not grade or not VALID_GRADES[grade] then
        return false
    end
    if allKool then
        if not fullCombo or acc10 < 980 or grade ~= "S+" then
            return false
        end
    end
    if grade == "S+" then
        if acc10 < 980 or not fullCombo then return false end
    elseif grade == "S" then
        if acc10 < 950 then return false end
    elseif grade == "A" then
        if acc10 < 900 then return false end
    elseif grade == "B" then
        if acc10 < 800 then return false end
    elseif grade == "C" then
        if acc10 < 700 then return false end
    elseif grade == "D" then
        if acc10 < 600 then return false end
    elseif grade == "F" then
        if acc10 >= 600 or fullCombo or allKool then return false end
    end
    return true
end

local function maxBubbleStageFor(level)
    if level == "stage" then
        local eng = MG.BubbleEngine
        if type(eng) == "table" and type(eng.STAGES) == "table" and #eng.STAGES > 0 then
            return #eng.STAGES
        end
        return MAX_BUBBLE_STAGE_MODE
    end
    return MAX_BUBBLE_STAGE
end

local function isPlausibleBubble(level, score, stageNum)
    if not level or not BUBBLE_LEVELS[level] then
        return false
    end
    local maxStage = maxBubbleStageFor(level)
    if not stageNum or stageNum < 1 or stageNum > maxStage then
        return false
    end
    local scoreCap = (level == "stage") and (stageNum * 150000 + 100000) or (stageNum * 250000 + 250000)
    if scoreCap > MAX_BUBBLE_SCORE then scoreCap = MAX_BUBBLE_SCORE end
    if not score or score < 1 or score > scoreCap then
        return false
    end
    return true
end

local function parseTimeBoardKey(boardKey)
    boardKey = safeString(boardKey)
    if not boardKey then
        return nil, nil
    end
    local gameKey, level = boardKey:match("^([^:]+):([^:]+)$")
    if not gameKey or not level then
        return nil, nil
    end
    local levels = TIME_LEVELS[gameKey]
    if not levels or not levels[level] then
        return nil, nil
    end
    return gameKey, level
end

local function parseRhythmBoardKey(boardKey)
    boardKey = safeString(boardKey)
    if not boardKey then
        return nil, nil, nil
    end
    local songId, mode, diff = boardKey:match("^rhythm:([^:]+):([^:]+):([^:]+)$")
    if not songId or not mode or not diff then
        return nil, nil, nil
    end
    if not isValidSongId(songId) or not VALID_MODES[mode] or not VALID_DIFFS[diff] then
        return nil, nil, nil
    end
    return songId, mode, diff
end

local function parseBubbleBoardKey(boardKey)
    boardKey = safeString(boardKey)
    if not boardKey then
        return nil
    end
    local level = boardKey:match("^bubble:([^:]+)$")
    if not level or not BUBBLE_LEVELS[level] then
        return nil
    end
    return level
end

local function isValidBoardKey(boardKey)
    local g = parseTimeBoardKey(boardKey)
    if g then
        return true
    end
    local s = parseRhythmBoardKey(boardKey)
    if s then
        return true
    end
    return parseBubbleBoardKey(boardKey) ~= nil
end

local function getShare()
    local s = _G.BayzUI_Share or (type(ns) == "table" and ns.Share)
    if type(s) == "table" then
        return s
    end
    return nil
end

local fallbackStore = { boards = {}, own = {} }
local migratedStores = setmetatable({}, { __mode = "k" })

local function stampRecordFields(entry, fallbackTs)
    if type(entry) ~= "table" then return end
    local ts = tonumber(entry.ts) or tonumber(entry.t) or fallbackTs or nowEpoch()
    entry.t = ts
    entry.ts = ts
    if entry.own then
        entry.shared = nil
    else
        entry.shared = true
    end
end

local function migrateStoreRecords(st)
    if migratedStores[st] then return end
    migratedStores[st] = true
    local fallbackTs = nowEpoch()
    for _, board in pairs(st.boards) do
        if type(board) == "table" then
            for _, entry in pairs(board) do
                if type(entry) == "table" and (entry.t == nil or entry.ts == nil) then
                    stampRecordFields(entry, fallbackTs)
                end
            end
        end
    end
    for _, entry in pairs(st.own) do
        if type(entry) == "table" and (entry.t == nil or entry.ts == nil) then
            stampRecordFields(entry, fallbackTs)
        end
    end
end

local function getStore()
    local st = nil
    local share = getShare()
    if share and type(share.Store) == "function" then
        local ok, res = pcall(share.Store, "K")
        if ok and type(res) == "table" then
            st = res
        end
    end
    if not st and type(MG.Store) == "function" then
        local ok, g = pcall(MG.Store)
        if ok and type(g) == "table" then
            if type(g.rankings) ~= "table" then
                g.rankings = {}
            end
            st = g.rankings
        end
    end
    if not st and type(ns) == "table" then
        local db = ns.DB or ns.db
        if type(db) == "table" then
            if type(db.games) ~= "table" then
                db.games = {}
            end
            if type(db.games.rankings) ~= "table" then
                db.games.rankings = {}
            end
            st = db.games.rankings
        end
    end
    if not st then
        st = fallbackStore
    end
    if type(st.boards) ~= "table" then
        st.boards = {}
    end
    if type(st.own) ~= "table" then
        st.own = {}
    end
    migrateStoreRecords(st)
    return st
end

function Rankings.GetPlayerDisplayName()
    if type(UnitName) ~= "function" then
        return "Player"
    end
    local ok, n, s = pcall(UnitName, "player")
    n = ok and safeString(n) or nil
    s = ok and safeString(s) or nil
    if not n or n == "" then
        return "Player"
    end
    local display = n
    if s and s ~= "" then
        local realm = ""
        if type(GetRealmName) == "function" then
            local okR, r = pcall(GetRealmName)
            realm = okR and safeString(r) or ""
        end
        local normRealm = ""
        if type(GetNormalizedRealmName) == "function" then
            local okN, nr = pcall(GetNormalizedRealmName)
            normRealm = okN and safeString(nr) or ""
        end
        if s ~= realm and s ~= normRealm then
            display = n .. " " .. s
        end
    end
    display = display:gsub("[%z\1-\31\127|,;~]", "")
    display = display:match("^%s*(.-)%s*$") or ""
    if display == "" then
        return "Player"
    end
    if #display > MAX_PLAYER_NAME_LEN then
        display = trimUtf8(display, MAX_PLAYER_NAME_LEN)
        display = display:match("^%s*(.-)%s*$") or ""
        if display == "" then
            return "Player"
        end
    end
    return display
end

function Rankings.GetPlayerClass()
    if type(UnitClass) ~= "function" then
        return "NONE"
    end
    local ok, _, classToken = pcall(UnitClass, "player")
    if ok then
        return normalizeClass(classToken)
    end
    return "NONE"
end

function Rankings.ClassColor(classToken)
    classToken = safeString(classToken)
    if classToken and classToken ~= "NONE" then
        if type(RAID_CLASS_COLORS) == "table" then
            local rc = RAID_CLASS_COLORS[classToken]
            if type(rc) == "table" and isFiniteNumber(rc.r) and isFiniteNumber(rc.g) and isFiniteNumber(rc.b) then
                return rc.r, rc.g, rc.b
            end
        end
        local c = CLASS_COLORS[classToken]
        if c then
            return c[1], c[2], c[3]
        end
    end
    return FALLBACK_COLOR[1], FALLBACK_COLOR[2], FALLBACK_COLOR[3]
end

function Rankings.IsRhythmBoard(boardKey)
    return type(boardKey) == "string" and boardKey:sub(1, 7) == "rhythm:"
end

function Rankings.IsBubbleBoard(boardKey)
    return type(boardKey) == "string" and boardKey:sub(1, 7) == "bubble:"
end

local function boardKindOf(boardKey)
    if Rankings.IsRhythmBoard(boardKey) then
        return "rhythm"
    end
    if Rankings.IsBubbleBoard(boardKey) then
        return "bubble"
    end
    return "time"
end

function Rankings.TimeBoardKey(gameKey, level)
    gameKey = safeString(gameKey)
    level = safeString(level)
    if not gameKey or not level then
        return nil
    end
    local levels = TIME_LEVELS[gameKey]
    if not levels or not levels[level] then
        return nil
    end
    return gameKey .. ":" .. level
end

function Rankings.RhythmBoardKey(songId, mode, diff)
    songId = safeString(songId)
    mode = safeString(mode)
    diff = safeString(diff)
    if not isValidSongId(songId) or not VALID_MODES[mode] or not VALID_DIFFS[diff] then
        return nil
    end
    return "rhythm:" .. songId .. ":" .. mode .. ":" .. diff
end

function Rankings.BubbleBoardKey(level)
    if level == nil or level == false then
        return "bubble:stage"
    end
    level = safeString(level)
    if not level or not BUBBLE_LEVELS[level] then
        return nil
    end
    return "bubble:" .. level
end

local function isValidStoredEntry(kind, entry)
    if type(entry) ~= "table" then
        return false
    end
    if not sanitizePlayerName(entry.name) then
        return false
    end
    if kind == "rhythm" then
        if not parseIntIn(entry.score, 1, MAX_RHYTHM_SCORE) then
            return false
        end
        if not isFiniteNumber(entry.accuracy) or entry.accuracy < 0 or entry.accuracy > 100 then
            return false
        end
        local grade = safeString(entry.grade)
        if not grade or not VALID_GRADES[grade] then
            return false
        end
        return true
    elseif kind == "bubble" then
        if not parseIntIn(entry.score, 1, MAX_BUBBLE_SCORE) then
            return false
        end
        if not parseIntIn(entry.stage, 1, MAX_BUBBLE_STAGE) then
            return false
        end
        return true
    end
    return parseIntIn(entry.value, 1, MAX_TIME_SECS) ~= nil
end

local function copyEntry(kind, entry, isMeFlag)
    local ts = tonumber(entry.ts) or tonumber(entry.t) or nowEpoch()
    local isOwn = entry.own and true or false
    if kind == "rhythm" then
        local out = {
            name      = entry.name,
            class     = normalizeClass(entry.class),
            score     = entry.score,
            accuracy  = entry.accuracy,
            grade     = entry.grade,
            fullCombo = entry.fullCombo and true or false,
            allKool   = entry.allKool and true or false,
            own       = isOwn,
            t         = ts,
            ts        = ts,
            shared    = (not isOwn) and true or nil,
        }
        if isMeFlag ~= nil then
            out.isMe = isMeFlag and true or false
        end
        return out
    elseif kind == "bubble" then
        local out = {
            name   = entry.name,
            class  = normalizeClass(entry.class),
            score  = entry.score,
            stage  = entry.stage,
            own    = isOwn,
            t      = ts,
            ts     = ts,
            shared = (not isOwn) and true or nil,
        }
        if isMeFlag ~= nil then
            out.isMe = isMeFlag and true or false
        end
        return out
    end
    local out = {
        name   = entry.name,
        class  = normalizeClass(entry.class),
        value  = entry.value,
        own    = isOwn,
        t      = ts,
        ts     = ts,
        shared = (not isOwn) and true or nil,
    }
    if isMeFlag ~= nil then
        out.isMe = isMeFlag and true or false
    end
    return out
end

local function isBetterEntry(kind, candidate, existing)
    if not existing then
        return true
    end
    if kind == "rhythm" then
        if candidate.score ~= existing.score then
            return candidate.score > existing.score
        end
        local candAcc = candidate.accuracy or 0
        local existAcc = existing.accuracy or 0
        if candAcc ~= existAcc then
            return candAcc > existAcc
        end
        local candAK = candidate.allKool and true or false
        local existAK = existing.allKool and true or false
        if candAK ~= existAK then
            return candAK
        end
        local candFC = candidate.fullCombo and true or false
        local existFC = existing.fullCombo and true or false
        if candFC ~= existFC then
            return candFC
        end
        return false
    elseif kind == "bubble" then
        if candidate.score ~= existing.score then
            return candidate.score > existing.score
        end
        local candStage = candidate.stage or 1
        local existStage = existing.stage or 1
        if candStage ~= existStage then
            return candStage > existStage
        end
        return false
    end
    return candidate.value < existing.value
end

local function compareTimeEntries(a, b)
    if a.value ~= b.value then
        return a.value < b.value
    end
    return (a.name or "") < (b.name or "")
end

local function compareRhythmEntries(a, b)
    if a.score ~= b.score then
        return a.score > b.score
    end
    local accA = a.accuracy or 0
    local accB = b.accuracy or 0
    if accA ~= accB then
        return accA > accB
    end
    return (a.name or "") < (b.name or "")
end

local function compareBubbleEntries(a, b)
    if a.score ~= b.score then
        return a.score > b.score
    end
    local stageA = a.stage or 1
    local stageB = b.stage or 1
    if stageA ~= stageB then
        return stageA > stageB
    end
    return (a.name or "") < (b.name or "")
end

local function comparatorForKind(kind)
    if kind == "rhythm" then
        return compareRhythmEntries
    elseif kind == "bubble" then
        return compareBubbleEntries
    end
    return compareTimeEntries
end

local function countValidEntries(kind, board)
    if type(board) ~= "table" then
        return 0
    end
    local n = 0
    for _, entry in pairs(board) do
        if isValidStoredEntry(kind, entry) then
            n = n + 1
        end
    end
    return n
end

local function pruneBoard(boardKey, board)
    if type(board) ~= "table" then
        return
    end
    local kind = boardKindOf(boardKey)
    local list = {}
    for k, entry in pairs(board) do
        if isValidStoredEntry(kind, entry) and k == entry.name then
            list[#list + 1] = entry
        else
            board[k] = nil
        end
    end
    if #list <= MAX_PLAYERS_PER_BOARD then
        return
    end
    sort(list, comparatorForKind(kind))
    -- the player's own characters always stay; the best of the others fill the remaining places
    local myName = Rankings.GetPlayerDisplayName()
    local keep, kept = {}, 0
    for i = 1, #list do
        local e = list[i]
        if e.own or e.name == myName then
            keep[e.name] = true
            kept = kept + 1
        end
    end
    for i = 1, #list do
        if kept >= MAX_PLAYERS_PER_BOARD then break end
        local e = list[i]
        if not keep[e.name] then
            keep[e.name] = true
            kept = kept + 1
        end
    end
    for k in pairs(board) do
        if not keep[k] then
            board[k] = nil
        end
    end
end

local function countBoards(boards)
    local n = 0
    for _ in pairs(boards) do
        n = n + 1
    end
    return n
end

local boardCache = {}
local boardCacheGen = nil
local boardCacheName = nil

local function invalidateBoardCache(boardKey)
    if boardKey then
        boardCache[boardKey] = nil
    else
        boardCache = {}
    end
end

local function hasOwnRecord(st, key, board, myName)
    if st.own[key] ~= nil then return true end
    if type(board) ~= "table" then return false end
    if board[myName] ~= nil then return true end
    for _, entry in pairs(board) do
        if type(entry) == "table" and entry.own then return true end
    end
    return false
end

-- Makes room by dropping the emptiest board. A board with a record of the player is never dropped: false when only
-- such boards are left, and the list then grows past MAX_BOARDS.
local function evictOneBoard(st, protectedKey)
    local myName = Rankings.GetPlayerDisplayName()
    local victimKey = nil
    local victimPlayers = huge
    for key, board in pairs(st.boards) do
        if key ~= protectedKey and not hasOwnRecord(st, key, board, myName) then
            local players = countValidEntries(boardKindOf(key), board)
            if not victimKey or players < victimPlayers or (players == victimPlayers and key > victimKey) then
                victimKey = key
                victimPlayers = players
            end
        end
    end
    if victimKey then
        st.boards[victimKey] = nil
        invalidateBoardCache(victimKey)
        return true
    end
    return false
end

local function ensureBoard(st, boardKey, isLocal)
    local board = st.boards[boardKey]
    if type(board) == "table" then
        return board
    end
    local total = countBoards(st.boards)
    if total >= MAX_BOARDS then
        if not isLocal then
            return nil
        end
        while countBoards(st.boards) >= MAX_BOARDS do
            if not evictOneBoard(st, boardKey) then
                break
            end
        end
    end
    board = {}
    st.boards[boardKey] = board
    return board
end

function Rankings.EncodeRecord(boardKey, entry)
    if type(boardKey) ~= "string" or type(entry) ~= "table" then
        return nil
    end
    local playerName = sanitizePlayerName(entry.name)
    if not playerName then
        return nil
    end
    local classToken = normalizeClass(entry.class)
    local gameKey, level = parseTimeBoardKey(boardKey)
    if gameKey and level then
        local secs = parseIntIn(entry.value, 1, MAX_TIME_SECS)
        if not secs then
            return nil
        end
        local body = format("t,%s,%s,%d,%s,%s", gameKey, level, secs, classToken, playerName)
        if #body > MAX_BODY_LEN or body:find("[;|]") then
            return nil
        end
        return body
    end
    local songId, mode, diff = parseRhythmBoardKey(boardKey)
    if songId and mode and diff then
        local score = parseIntIn(entry.score, 1, MAX_RHYTHM_SCORE)
        if not score then
            return nil
        end
        if not isFiniteNumber(entry.accuracy) or entry.accuracy < 0 or entry.accuracy > 100 then
            return nil
        end
        local acc10 = floor(entry.accuracy * 10 + 0.5)
        if acc10 < 0 or acc10 > 1000 then
            return nil
        end
        local grade = safeString(entry.grade)
        if not grade or not VALID_GRADES[grade] then
            return nil
        end
        local flags = (entry.allKool and 2 or 0) + (entry.fullCombo and 1 or 0)
        local body = format("r,%s,%s,%s,%d,%d,%s,%d,%s,%s",
            songId, mode, diff, score, acc10, grade, flags, classToken, playerName)
        if #body > MAX_BODY_LEN or body:find("[;|]") then
            return nil
        end
        return body
    end
    local bubbleLevel = parseBubbleBoardKey(boardKey)
    if bubbleLevel then
        local score = parseIntIn(entry.score, 1, MAX_BUBBLE_SCORE)
        local stageNum = parseIntIn(entry.stage, 1, MAX_BUBBLE_STAGE)
        if not score or not stageNum then
            return nil
        end
        local body = format("b,%s,%d,%d,%s,%s",
            bubbleLevel, score, stageNum, classToken, playerName)
        if #body > MAX_BODY_LEN or body:find("[;|]") then
            return nil
        end
        return body
    end
    return nil
end

local function decodeRecord(body)
    body = safeString(body)
    if not body or #body == 0 or #body > MAX_BODY_LEN then
        return nil, nil
    end
    if body:find("[%z\1-\31\127|;~]") then
        return nil, nil
    end
    local head = body:sub(1, 2)
    if head == "t," then
        local gameKey, level, secsStr, classToken, rawName =
            body:match("^t,([^,]+),([^,]+),(%d+),([A-Z]+),(.+)$")
        if not gameKey then
            return nil, nil
        end
        local boardKey = Rankings.TimeBoardKey(gameKey, level)
        if not boardKey then
            return nil, nil
        end
        local secs = parseIntIn(secsStr, minTimeForBoard(boardKey), MAX_TIME_SECS)
        if not secs then
            return nil, nil
        end
        if not VALID_CLASSES[classToken] then
            return nil, nil
        end
        local playerName = sanitizePlayerName(rawName)
        if not playerName then
            return nil, nil
        end
        local ts = nowEpoch()
        return boardKey, {
            name   = playerName,
            class  = classToken,
            value  = secs,
            own    = false,
            t      = ts,
            ts     = ts,
            shared = true,
        }
    elseif head == "r," then
        local songId, mode, diff, scoreStr, acc10Str, grade, flagsStr, classToken, rawName =
            body:match("^r,([^,]+),([^,]+),([^,]+),(%d+),(%d+),([^,]+),(%d+),([A-Z]+),(.+)$")
        if not songId then
            return nil, nil
        end
        local boardKey = Rankings.RhythmBoardKey(songId, mode, diff)
        if not boardKey then
            return nil, nil
        end
        local score = parseIntIn(scoreStr, 1, MAX_RHYTHM_SCORE)
        local acc10 = parseIntIn(acc10Str, 0, 1000)
        local flags = parseIntIn(flagsStr, 0, 3)
        if not score or not acc10 or not flags then
            return nil, nil
        end
        if not VALID_GRADES[grade] or not VALID_CLASSES[classToken] then
            return nil, nil
        end
        local fullCombo = (flags % 2) == 1
        local allKool = floor(flags / 2) == 1
        if not isPlausibleRhythm(songId, mode, diff, score, acc10, grade, fullCombo, allKool) then
            return nil, nil
        end
        local playerName = sanitizePlayerName(rawName)
        if not playerName then
            return nil, nil
        end
        local ts = nowEpoch()
        return boardKey, {
            name      = playerName,
            class     = classToken,
            score     = score,
            accuracy  = acc10 / 10,
            grade     = grade,
            fullCombo = fullCombo,
            allKool   = allKool,
            own       = false,
            t         = ts,
            ts        = ts,
            shared    = true,
        }
    elseif head == "b," then
        local level, scoreStr, stageStr, classToken, rawName =
            body:match("^b,([^,]+),(%d+),(%d+),([A-Z]+),(.+)$")
        if not level or not BUBBLE_LEVELS[level] then
            return nil, nil
        end
        local boardKey = Rankings.BubbleBoardKey(level)
        if not boardKey then
            return nil, nil
        end
        local score = parseIntIn(scoreStr, 1, MAX_BUBBLE_SCORE)
        local stageNum = parseIntIn(stageStr, 1, MAX_BUBBLE_STAGE)
        if not score or not stageNum then
            return nil, nil
        end
        if not isPlausibleBubble(level, score, stageNum) then
            return nil, nil
        end
        if not VALID_CLASSES[classToken] then
            return nil, nil
        end
        local playerName = sanitizePlayerName(rawName)
        if not playerName then
            return nil, nil
        end
        local ts = nowEpoch()
        return boardKey, {
            name   = playerName,
            class  = classToken,
            score  = score,
            stage  = stageNum,
            own    = false,
            t      = ts,
            ts     = ts,
            shared = true,
        }
    end
    return nil, nil
end

local onChangeCallback = nil

function Rankings.SetOnChange(fn)
    onChangeCallback = (type(fn) == "function") and fn or nil
end

local function notifyChange(boardKey)
    if onChangeCallback then
        pcall(onChangeCallback, boardKey)
    end
end

local function isShareEnabled()
    local share = getShare()
    if share and type(share.IsEnabled) == "function" then
        local ok, enabled = pcall(share.IsEnabled)
        if ok then
            return enabled and true or false
        end
    end
    return true
end

local function isShareBusy()
    if type(InCombatLockdown) == "function" then
        local ok, inCombat = pcall(InCombatLockdown)
        if ok and inCombat then
            return true
        end
    end
    return false
end

local function channelAllowed()
    local share = getShare()
    if share and type(share.UsesChannel) == "function" then
        local ok, uses = pcall(share.UsesChannel)
        if ok and not uses then
            return false
        end
    end
    return true
end

local function getSharedChannelId()
    if not channelAllowed() then
        return nil
    end
    if type(GetChannelName) ~= "function" then
        return nil
    end
    local ok, chId = pcall(GetChannelName, SHARED_CHANNEL_NAME)
    if ok and not isSecret(chId) and type(chId) == "number" and chId > 0 then
        return chId
    end
    return nil
end

local function resolveTargets()
    local targets = {}
    if type(IsInGuild) == "function" then
        local ok, inGuild = pcall(IsInGuild)
        if ok and inGuild then
            targets[#targets + 1] = { "GUILD", nil }
        end
    end
    local inRaid = false
    if type(IsInRaid) == "function" then
        local ok, res = pcall(IsInRaid)
        inRaid = ok and res and true or false
    end
    if inRaid then
        targets[#targets + 1] = { "RAID", nil }
    elseif type(IsInGroup) == "function" then
        local ok, inGroup = pcall(IsInGroup)
        if ok and inGroup then
            targets[#targets + 1] = { "PARTY", nil }
        end
    end
    return targets
end

local function targetKeyOf(targets)
    if not targets then return "*" end
    local parts = {}
    for i = 1, #targets do
        parts[i] = tostring(targets[i][1]) .. ":" .. tostring(targets[i][2] or "")
    end
    return table.concat(parts, ",")
end

local function sendRaw(msg, targets)
    if not (C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function") then
        return false
    end
    targets = targets or resolveTargets()
    if #targets == 0 then
        return false
    end
    local anySent = false
    for i = 1, #targets do
        local t = targets[i]
        if t[1] ~= "CHANNEL" then
            local ok, res
            if t[2] ~= nil then
                ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, t[1], t[2])
            else
                ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, t[1])
            end
            if ok and (res == nil or res == true or res == 0) then
                anySent = true
            end
        end
    end
    return anySent
end

local outQueue = {}
local outQueuedSet = {}
local queueSending = false

local function clearQueue()
    outQueue = {}
    outQueuedSet = {}
    queueSending = false
end

local function drainQueue()
    if not isShareEnabled() then
        clearQueue()
        return
    end
    if isShareBusy() then
        queueSending = false
        return
    end
    if C_Timer and type(C_Timer.After) == "function" then
        local item = remove(outQueue, 1)
        if not item then
            queueSending = false
            return
        end
        outQueuedSet[item.key] = nil
        sendRaw(item.msg, item.targets)
        C_Timer.After(SEND_PACE_SEC, drainQueue)
        return
    end
    while #outQueue > 0 do
        if not isShareEnabled() then
            clearQueue()
            return
        end
        if isShareBusy() then
            queueSending = false
            return
        end
        local item = remove(outQueue, 1)
        outQueuedSet[item.key] = nil
        sendRaw(item.msg, item.targets)
    end
    queueSending = false
end

local function flushQueue()
    if queueSending or #outQueue == 0 then
        return
    end
    if not isShareEnabled() then
        clearQueue()
        return
    end
    if isShareBusy() then
        return
    end
    queueSending = true
    drainQueue()
end

local function pushQueue(msg, targets)
    if type(msg) ~= "string" or msg == "" or not isShareEnabled() then
        return false
    end
    local key = msg .. "\0" .. targetKeyOf(targets)
    if outQueuedSet[key] then
        return true
    end
    if #outQueue >= MAX_QUEUE_SIZE then
        local dropped = remove(outQueue, 1)
        if dropped then
            outQueuedSet[dropped.key] = nil
        end
    end
    outQueue[#outQueue + 1] = { msg = msg, targets = targets, key = key }
    outQueuedSet[key] = true
    return true
end

local function enqueueBroadcast(msg, targets)
    if not pushQueue(msg, targets) then
        return false
    end
    if not isShareBusy() and not queueSending then
        queueSending = true
        drainQueue()
    end
    return true
end

local function broadcastRecord(boardKey, entry)
    local body = Rankings.EncodeRecord(boardKey, entry)
    if not body then
        return false
    end
    return enqueueBroadcast("R1|" .. body)
end

local function currentStoreGeneration()
    local share = getShare()
    if share and share.savedGeneration ~= nil then
        return share.savedGeneration
    end
    return 0
end

local function getBoardCacheEntry(boardKey)
    if not isValidBoardKey(boardKey) then
        return nil
    end
    local gen = currentStoreGeneration()
    local myName = Rankings.GetPlayerDisplayName()
    if boardCacheGen ~= gen or boardCacheName ~= myName then
        boardCache = {}
        boardCacheGen = gen
        boardCacheName = myName
    end
    local cached = boardCache[boardKey]
    if cached then
        return cached
    end
    local st = getStore()
    local board = st.boards[boardKey]
    local list = {}
    if type(board) == "table" then
        local kind = boardKindOf(boardKey)
        for _, entry in pairs(board) do
            if isValidStoredEntry(kind, entry) then
                list[#list + 1] = copyEntry(kind, entry, entry.name == myName)
            end
        end
        sort(list, comparatorForKind(kind))
    end
    local myRank, myEntry = nil, nil
    local total = #list
    for i = 1, total do
        if list[i].isMe then
            myRank = i
            myEntry = list[i]
            break
        end
    end
    cached = {
        list    = list,
        total   = total,
        myRank  = myRank,
        myEntry = myEntry,
    }
    boardCache[boardKey] = cached
    return cached
end

function Rankings.GetEntries(boardKey)
    local cached = getBoardCacheEntry(boardKey)
    if not cached then
        return {}
    end
    local src = cached.list
    local out = {}
    for i = 1, #src do
        out[i] = src[i]
    end
    return out
end

function Rankings.GetMyRank(boardKey)
    local cached = getBoardCacheEntry(boardKey)
    if not cached then
        return nil, 0, nil
    end
    return cached.myRank, cached.total, cached.myEntry
end

function Rankings.GetTotalPlayers(boardKey)
    local cached = getBoardCacheEntry(boardKey)
    if not cached then
        return 0
    end
    return cached.total
end

function Rankings.SubmitTime(gameKey, level, seconds)
    local boardKey = Rankings.TimeBoardKey(gameKey, level)
    if not boardKey then
        return false, nil, 0
    end
    if not isFiniteNumber(seconds) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local secs = floor(seconds + 0.5)
    if secs < minTimeForBoard(boardKey) or secs > MAX_TIME_SECS then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local st = getStore()
    local myName = Rankings.GetPlayerDisplayName()
    local myClass = Rankings.GetPlayerClass()
    local existingBoard = st.boards[boardKey]
    local existing = type(existingBoard) == "table" and existingBoard[myName] or nil
    if existing and not isValidStoredEntry("time", existing) then
        existing = nil
    end
    local ts = nowEpoch()
    if existing and (tonumber(existing.ts) or tonumber(existing.t) or 0) >= ts then
        ts = floor(tonumber(existing.ts) or tonumber(existing.t)) + 1
    end
    local entry = {
        name  = myName,
        class = myClass,
        value = secs,
        own   = true,
        t     = ts,
        ts    = ts,
    }
    if existing and not isBetterEntry("time", entry, existing) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local board = ensureBoard(st, boardKey, true)
    if not board then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    board[myName] = copyEntry("time", entry)
    st.own[boardKey] = copyEntry("time", entry)
    pruneBoard(boardKey, board)
    invalidateBoardCache(boardKey)
    broadcastRecord(boardKey, entry)
    notifyChange(boardKey)
    local rank, total = Rankings.GetMyRank(boardKey)
    return true, rank, total
end

function Rankings.SubmitRhythm(songId, mode, diff, result)
    local boardKey = Rankings.RhythmBoardKey(songId, mode, diff)
    if not boardKey then
        return false, nil, 0
    end
    if type(result) ~= "table" or result.autoPlay or result.failed or result.noFail then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    if not isFiniteNumber(result.score) or result.score <= 0 then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local score = floor(result.score + 0.5)
    if not isFiniteNumber(result.accuracy) or result.accuracy < 0 or result.accuracy > 100 then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local acc10 = floor(result.accuracy * 10 + 0.5)
    local grade = safeString(result.grade)
    local fullCombo = result.fullCombo and true or false
    local allKool = result.allKool and true or false
    if not isPlausibleRhythm(songId, mode, diff, score, acc10, grade, fullCombo, allKool) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local st = getStore()
    local myName = Rankings.GetPlayerDisplayName()
    local myClass = Rankings.GetPlayerClass()
    local existingBoard = st.boards[boardKey]
    local existing = type(existingBoard) == "table" and existingBoard[myName] or nil
    if existing and not isValidStoredEntry("rhythm", existing) then
        existing = nil
    end
    local ts = nowEpoch()
    if existing and (tonumber(existing.ts) or tonumber(existing.t) or 0) >= ts then
        ts = floor(tonumber(existing.ts) or tonumber(existing.t)) + 1
    end
    local entry = {
        name      = myName,
        class     = myClass,
        score     = score,
        accuracy  = acc10 / 10,
        grade     = grade,
        fullCombo = fullCombo,
        allKool   = allKool,
        own       = true,
        t         = ts,
        ts        = ts,
    }
    if existing and not isBetterEntry("rhythm", entry, existing) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local board = ensureBoard(st, boardKey, true)
    if not board then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    board[myName] = copyEntry("rhythm", entry)
    st.own[boardKey] = copyEntry("rhythm", entry)
    pruneBoard(boardKey, board)
    invalidateBoardCache(boardKey)
    broadcastRecord(boardKey, entry)
    notifyChange(boardKey)
    local rank, total = Rankings.GetMyRank(boardKey)
    return true, rank, total
end

function Rankings.SubmitBubble(level, score, stageNum)
    level = safeString(level)
    if not level or not BUBBLE_LEVELS[level] then
        return false, nil, 0
    end
    local boardKey = Rankings.BubbleBoardKey(level)
    if not boardKey then
        return false, nil, 0
    end
    if not isFiniteNumber(score) or score <= 0 then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local cleanScore = floor(score + 0.5)
    local rawStage = (stageNum == nil) and 1 or stageNum
    if not isFiniteNumber(rawStage) or rawStage < 1 then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local cleanStage = floor(rawStage + 0.5)
    if not isPlausibleBubble(level, cleanScore, cleanStage) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local st = getStore()
    local myName = Rankings.GetPlayerDisplayName()
    local myClass = Rankings.GetPlayerClass()
    local existingBoard = st.boards[boardKey]
    local existing = type(existingBoard) == "table" and existingBoard[myName] or nil
    if existing and not isValidStoredEntry("bubble", existing) then
        existing = nil
    end
    local ts = nowEpoch()
    if existing and (tonumber(existing.ts) or tonumber(existing.t) or 0) >= ts then
        ts = floor(tonumber(existing.ts) or tonumber(existing.t)) + 1
    end
    local entry = {
        name  = myName,
        class = myClass,
        score = cleanScore,
        stage = cleanStage,
        own   = true,
        t     = ts,
        ts    = ts,
    }
    if existing and not isBetterEntry("bubble", entry, existing) then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    local board = ensureBoard(st, boardKey, true)
    if not board then
        local rank, total = Rankings.GetMyRank(boardKey)
        return false, rank, total
    end
    board[myName] = copyEntry("bubble", entry)
    st.own[boardKey] = copyEntry("bubble", entry)
    pruneBoard(boardKey, board)
    invalidateBoardCache(boardKey)
    broadcastRecord(boardKey, entry)
    notifyChange(boardKey)
    local rank, total = Rankings.GetMyRank(boardKey)
    return true, rank, total
end

-- A copy of all rankings, kept in the addon's own saved data next to the shared store.
function Rankings.Snapshot()
    local st = getStore()
    local out = { boards = {}, own = {} }
    for boardKey, board in pairs(st.boards) do
        if isValidBoardKey(boardKey) and type(board) == "table" then
            local kind, copy = boardKindOf(boardKey), {}
            for name, entry in pairs(board) do
                if isValidStoredEntry(kind, entry) and name == entry.name then
                    copy[name] = copyEntry(kind, entry)
                end
            end
            if next(copy) ~= nil then out.boards[boardKey] = copy end
        end
    end
    for boardKey, entry in pairs(st.own) do
        if isValidBoardKey(boardKey) and isValidStoredEntry(boardKindOf(boardKey), entry) then
            out.own[boardKey] = copyEntry(boardKindOf(boardKey), entry)
        end
    end
    return out
end

-- Puts a saved copy back. Only adds what is missing or better, so it never takes a record away.
function Rankings.Restore(saved)
    local st = getStore()
    if type(saved) ~= "table" or saved == st then return end
    for boardKey, from in pairs(type(saved.boards) == "table" and saved.boards or {}) do
        if isValidBoardKey(boardKey) and type(from) == "table" then
            local kind = boardKindOf(boardKey)
            for name, entry in pairs(from) do
                if isValidStoredEntry(kind, entry) and name == entry.name then
                    local board = ensureBoard(st, boardKey, entry.own)
                    if not board then break end
                    local cur = board[name]
                    if not isValidStoredEntry(kind, cur) or isBetterEntry(kind, entry, cur) then
                        board[name] = copyEntry(kind, entry)
                    end
                end
            end
            if st.boards[boardKey] then pruneBoard(boardKey, st.boards[boardKey]) end
        end
    end
    for boardKey, entry in pairs(type(saved.own) == "table" and saved.own or {}) do
        if isValidBoardKey(boardKey) and isValidStoredEntry(boardKindOf(boardKey), entry)
            and not isValidStoredEntry(boardKindOf(boardKey), st.own[boardKey]) then
            st.own[boardKey] = copyEntry(boardKindOf(boardKey), entry)
        end
    end
    invalidateBoardCache()
end

function Rankings.SeedFromLocal(bestTable)
    if type(bestTable) ~= "table" then
        return 0
    end
    local st = getStore()
    local myName = Rankings.GetPlayerDisplayName()
    local myClass = Rankings.GetPlayerClass()
    local imported = 0
    local ts = nowEpoch()
    for key, rawSecs in pairs(bestTable) do
        local gameKey, level = parseTimeBoardKey(key)
        if gameKey and level and isFiniteNumber(rawSecs) then
            local boardKey = gameKey .. ":" .. level
            local secs = floor(rawSecs + 0.5)
            if secs >= minTimeForBoard(boardKey) and secs <= MAX_TIME_SECS then
                local existingOwn = st.own[boardKey]
                if existingOwn == nil or not isValidStoredEntry("time", existingOwn) then
                    local board = ensureBoard(st, boardKey, true)
                    if board then
                        local entry = {
                            name  = myName,
                            class = myClass,
                            value = secs,
                            own   = true,
                            t     = ts,
                            ts    = ts,
                        }
                        st.own[boardKey] = copyEntry("time", entry)
                        local cur = board[myName]
                        if not cur or not isValidStoredEntry("time", cur) or not cur.own or secs < cur.value then
                            board[myName] = copyEntry("time", entry)
                        end
                        pruneBoard(boardKey, board)
                        invalidateBoardCache(boardKey)
                        imported = imported + 1
                    end
                end
            end
        end
    end
    return imported
end

local function normalizeRealmToken(r)
    r = safeString(r)
    if not r or r == "" then return "" end
    return r:gsub("[%s%-']", ""):lower()
end

local function splitSenderNameRealm(sender)
    sender = safeString(sender)
    if not sender or sender == "" then
        return nil, nil
    end
    local base, realm = sender:match("^([^%-]+)%-(.+)$")
    if base then
        return base, realm
    end
    return sender, nil
end

local function baseFirstName(raw)
    raw = safeString(raw)
    if not raw then return nil end
    local stripped = raw:match("^([^%-]+)") or raw
    local first = stripped:match("^%s*([^%s%-]+)")
    return first and first:lower() or nil
end

local function senderMatchesEntryName(sender, entryName)
    sender = safeString(sender)
    entryName = safeString(entryName)
    if not sender or not entryName then
        return false
    end
    local senderBase = splitSenderNameRealm(sender)
    if not senderBase then return false end
    local sTrim = senderBase:match("^%s*(.-)%s*$") or ""
    local eTrim = entryName:match("^%s*(.-)%s*$") or ""
    if sTrim == "" or eTrim == "" then return false end
    if sTrim:lower() == eTrim:lower() then
        return true
    end
    local sHasSpace = sTrim:find("%s") ~= nil
    local eHasSpace = eTrim:find("%s") ~= nil
    if sHasSpace and eHasSpace then
        return false
    end
    local sFirst = baseFirstName(sTrim)
    local eFirst = baseFirstName(eTrim)
    return sFirst ~= nil and sFirst == eFirst
end

function Rankings.ReceiveBody(body, hash, needed, sender)
    if isSecret(body) or isSecret(sender) then
        return false
    end
    local boardKey, entry = decodeRecord(body)
    if not boardKey or not entry then
        return false
    end
    if sender ~= nil then
        local safeSender = safeString(sender)
        if not safeSender or not senderMatchesEntryName(safeSender, entry.name) then
            return false
        end
    end
    local st = getStore()
    local kind = boardKindOf(boardKey)
    local myName = Rankings.GetPlayerDisplayName()
    local existingBoard = st.boards[boardKey]
    if entry.name == myName then
        local existingSelf = type(existingBoard) == "table" and existingBoard[myName] or nil
        if existingSelf and isValidStoredEntry(kind, existingSelf) then
            return false
        end
        local existingOwn = st.own[boardKey]
        if existingOwn and isValidStoredEntry(kind, existingOwn) and existingOwn.name == myName then
            return false
        end
    end
    local isNewBoard = (type(existingBoard) ~= "table")
    local board = ensureBoard(st, boardKey, false)
    if not board then
        return false
    end
    local existing = board[entry.name]
    if existing and isValidStoredEntry(kind, existing) then
        if not isBetterEntry(kind, entry, existing) then
            return false
        end
    end
    local stored = copyEntry(kind, entry)
    board[entry.name] = stored
    pruneBoard(boardKey, board)
    invalidateBoardCache(boardKey)
    if board[entry.name] ~= stored then
        if isNewBoard and next(board) == nil then
            st.boards[boardKey] = nil
        end
        return false
    end
    notifyChange(boardKey)
    return true
end

local lastRequestAt = -1000

function Rankings.RequestSync()
    if not isShareEnabled() or isShareBusy() then
        return false
    end
    local now = nowClock()
    local elapsed = now - lastRequestAt
    if elapsed < REQUEST_COOLDOWN then
        return false, REQUEST_COOLDOWN - elapsed
    end
    local targets = resolveTargets()
    if #targets == 0 then
        return false
    end
    if not sendRaw("Q1", targets) then
        return false
    end
    lastRequestAt = now
    return true
end

local function isOwnSender(sender)
    sender = safeString(sender)
    if not sender or sender == "" then
        return false
    end
    if type(UnitName) ~= "function" then
        return false
    end
    local ok, n = pcall(UnitName, "player")
    n = ok and safeString(n) or nil
    if not n or n == "" then
        return false
    end
    local senderBase, senderRealm = splitSenderNameRealm(sender)
    local myNormRealm = ""
    if type(GetNormalizedRealmName) == "function" then
        local okR, r = pcall(GetNormalizedRealmName)
        myNormRealm = okR and normalizeRealmToken(r) or ""
    end
    local myRawRealm = ""
    if type(GetRealmName) == "function" then
        local okR, r = pcall(GetRealmName)
        myRawRealm = okR and normalizeRealmToken(r) or ""
    end
    if senderRealm and senderRealm ~= "" then
        local sRealmNorm = normalizeRealmToken(senderRealm)
        if (myNormRealm ~= "" or myRawRealm ~= "") then
            if sRealmNorm ~= myNormRealm and sRealmNorm ~= myRawRealm then
                return false
            end
        end
    end
    local display = Rankings.GetPlayerDisplayName()
    local short = senderBase or sender
    if type(Ambiguate) == "function" then
        local okA, amb = pcall(Ambiguate, sender, "none")
        if okA and safeString(amb) then
            local ambBase = splitSenderNameRealm(amb)
            if ambBase then short = ambBase end
        end
    end
    if senderBase == n or short == n or sender == n then
        return true
    end
    if senderBase == display or short == display or sender == display then
        return true
    end
    return false
end

local senderCache = nil
local function newSenderCounter()
    return { n = 0 }
end

local fallbackBuckets = {}
local fallbackBucketCount = 0

local function allowSender(sender)
    local share = getShare()
    if share and type(share.NewRecentCache) == "function" then
        if not senderCache then
            local ok, cache = pcall(share.NewRecentCache, SENDER_WINDOW_SEC, 2048, true)
            if ok and type(cache) == "function" then
                senderCache = cache
            end
        end
        if senderCache then
            local row = senderCache(sender, newSenderCounter)
            if not row then
                return false
            end
            row.n = row.n + 1
            return row.n <= MAX_SENDER_MSGS
        end
    end
    local now = nowClock()
    local row = fallbackBuckets[sender]
    if not row or now >= row.exp then
        if not row then
            if fallbackBucketCount >= 512 then
                fallbackBucketCount = 0
                for k, v in pairs(fallbackBuckets) do
                    if now >= v.exp then
                        fallbackBuckets[k] = nil
                    else
                        fallbackBucketCount = fallbackBucketCount + 1
                    end
                end
                if fallbackBucketCount >= 512 then
                    return false
                end
            end
            fallbackBucketCount = fallbackBucketCount + 1
        end
        row = { n = 0, exp = now + SENDER_WINDOW_SEC }
        fallbackBuckets[sender] = row
    end
    row.n = row.n + 1
    return row.n <= MAX_SENDER_MSGS
end

local lastReplyAt = -1000
local replyCursor = 0

local function collectOwnBodies()
    local st = getStore()
    local keys = {}
    for boardKey, entry in pairs(st.own) do
        if isValidBoardKey(boardKey) and isValidStoredEntry(boardKindOf(boardKey), entry) then
            keys[#keys + 1] = boardKey
        end
    end
    sort(keys)
    local bodies = {}
    for i = 1, #keys do
        local boardKey = keys[i]
        local body = Rankings.EncodeRecord(boardKey, st.own[boardKey])
        if body then
            bodies[#bodies + 1] = body
        end
    end
    return bodies
end

local ALLOWED_REPLY_CHANNELS = {
    GUILD         = true,
    RAID          = true,
    PARTY         = true,
    INSTANCE_CHAT = true,
}

local function handleSyncRequest(originChannel)
    if not ALLOWED_REPLY_CHANNELS[originChannel] then
        return
    end
    if isShareBusy() or not isShareEnabled() then
        return
    end
    local now = nowClock()
    if (now - lastReplyAt) < REPLY_COOLDOWN then
        return
    end
    local bodies = collectOwnBodies()
    local count = #bodies
    if count == 0 then
        return
    end
    lastReplyAt = now
    local replyTargets = { { originChannel, nil } }
    local toSend = count < MAX_REPLY_RECORDS and count or MAX_REPLY_RECORDS
    local batch = {}
    for i = 1, toSend do
        local idx = ((replyCursor + i - 1) % count) + 1
        batch[i] = "R1|" .. bodies[idx]
    end
    replyCursor = (replyCursor + toSend) % count

    local function dispatchBatch()
        if MG.retired or isShareBusy() or not isShareEnabled() then
            return
        end
        for i = 1, #batch do
            pushQueue(batch[i], replyTargets)
        end
        flushQueue()
    end

    if C_Timer and type(C_Timer.After) == "function" then
        local jitter = REPLY_JITTER_MIN + random() * (REPLY_JITTER_MAX - REPLY_JITTER_MIN)
        C_Timer.After(jitter, dispatchBatch)
    else
        dispatchBatch()
    end
end

local ALLOWED_INCOMING_CHANNELS = {
    GUILD         = true,
    RAID          = true,
    PARTY         = true,
    INSTANCE_CHAT = true,
    CHANNEL       = true,
}

local function onAddonMessage(prefix, text, channel, sender, _, _, localID, channelName)
    prefix = safeString(prefix)
    text = safeString(text)
    channel = safeString(channel)
    sender = safeString(sender)
    if prefix ~= PREFIX or not text or text == "" or not channel or not sender or sender == "" then
        return
    end
    if not ALLOWED_INCOMING_CHANNELS[channel] or not isShareEnabled() then
        return
    end
    if channel == "CHANNEL" then
        if isSecret(localID) or isSecret(channelName) or not channelAllowed() then
            return
        end
        local chName = safeString(channelName)
        local hasName = (chName ~= nil and chName ~= "")
        local hasId = (type(localID) == "number" and localID > 0)
        if not hasName and not hasId then
            return
        end
        if hasName and chName:lower() ~= SHARED_CHANNEL_NAME then
            return
        end
        if hasId then
            local expectedId = getSharedChannelId()
            if not expectedId or localID ~= expectedId then
                return
            end
        end
    end
    if isOwnSender(sender) or not allowSender(sender) then
        return
    end
    if text == "Q1" then
        if channel ~= "CHANNEL" then
            handleSyncRequest(channel)
        end
    elseif text:sub(1, 3) == "R1|" then
        Rankings.ReceiveBody(text:sub(4), nil, nil, sender)
    end
end

local function registerPrefix()
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    elseif type(RegisterAddonMessagePrefix) == "function" then
        pcall(RegisterAddonMessagePrefix, PREFIX)
    end
end

registerPrefix()

if type(CreateFrame) == "function" then
    local frame = CreateFrame("Frame")
    MG.rankingsFrame = frame
    local events = { "CHAT_MSG_ADDON", "PLAYER_REGEN_ENABLED", "GROUP_LEFT", "PLAYER_ENTERING_WORLD" }
    for i = 1, #events do
        pcall(frame.RegisterEvent, frame, events[i])
    end
    frame:SetScript("OnEvent", function(self, event, ...)
        if MG.retired then
            self:UnregisterAllEvents()
            self:SetScript("OnEvent", nil)
            return
        end
        if event == "CHAT_MSG_ADDON" then
            onAddonMessage(...)
        elseif event == "PLAYER_REGEN_ENABLED" then
            flushQueue()
        elseif event == "GROUP_LEFT" then
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(SEND_PACE_SEC, flushQueue)
            else
                flushQueue()
            end
        elseif event == "PLAYER_ENTERING_WORLD" then
            registerPrefix()
            flushQueue()
        end
    end)
end

local function findSongTitle(songId)
    local songs = MG.RhythmSongs
    if type(songs) ~= "table" then
        return songId
    end
    for i = 1, #songs do
        local song = songs[i]
        if type(song) == "table" and song.id == songId then
            if type(song.title) == "string" and song.title ~= "" then
                return song.title
            elseif type(song.title) == "table" then
                local loc = "enUS"
                if type(GetLocale) == "function" then
                    local okLoc, l = pcall(GetLocale)
                    if okLoc and safeString(l) then
                        loc = l
                    end
                end
                local title = song.title[loc] or song.title.enUS or song.title.koKR
                if type(title) == "string" and title ~= "" then
                    return title
                end
            end
            break
        end
    end
    return songId
end

local function localizeLabel(key)
    if type(MG.T) == "function" then
        local ok, text = pcall(MG.T, key)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return key
end

local shareLib = getShare()
if shareLib and type(shareLib.RegisterKind) == "function" then
    shareLib.RegisterKind("K", {
        own = function()
            return collectOwnBodies()
        end,
        receive = function(body, hash, needed, sender)
            return Rankings.ReceiveBody(body, hash, needed, sender) and true or false
        end,
        describe = function(body)
            local boardKey, entry = decodeRecord(body)
            if not boardKey or not entry then
                return nil
            end
            local gameKey, level = parseTimeBoardKey(boardKey)
            if gameKey and level then
                local secs = entry.value
                return format("%s (%s) · %d:%02d · %s",
                    localizeLabel(gameKey), localizeLabel(level),
                    floor(secs / 60), secs % 60, entry.name)
            end
            local songId, mode, diff = parseRhythmBoardKey(boardKey)
            if songId and mode and diff then
                return format("%s (%s %s) · %d (%s) · %s",
                    findSongTitle(songId), mode, localizeLabel(diff),
                    entry.score, entry.grade, entry.name)
            end
            local bubbleLevel = parseBubbleBoardKey(boardKey)
            if bubbleLevel then
                return format("%s (%s) · %d (S%d) · %s",
                    localizeLabel("bubble"), localizeLabel(bubbleLevel),
                    entry.score, entry.stage or 1, entry.name)
            end
            return nil
        end,
        used = function()
            local st = getStore()
            local n = 0
            for boardKey, board in pairs(st.boards) do
                if type(board) == "table" and isValidBoardKey(boardKey) then
                    local kind = boardKindOf(boardKey)
                    for _, entry in pairs(board) do
                        if isValidStoredEntry(kind, entry) and not entry.own then
                            n = n + 1
                        end
                    end
                end
            end
            return n
        end,
    })
end
