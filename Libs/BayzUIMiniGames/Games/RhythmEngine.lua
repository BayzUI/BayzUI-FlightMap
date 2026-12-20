local ADDON_NAME, ns = ...
local MG = _G.BayzUI_MiniGames
if not MG or MG.owner ~= ADDON_NAME then return end

local type, tonumber, pairs, setmetatable = type, tonumber, pairs, setmetatable
local abs, floor, max, min, random = math.abs, math.floor, math.max, math.min, math.random
local sort = table.sort

local Engine = {}
MG.RhythmEngine = Engine

Engine.JUDGMENTS = {
    KOOL = 35,
    COOL = 70,
    GOOD = 115,
    MISS = 155,
}

Engine.HOLD_TICK_MS = 150
Engine.RELEASE_GRACE_MS = 130

Engine.WEIGHTS = {
    KOOL = 1.0,
    COOL = 0.8,
    GOOD = 0.5,
    MISS = 0.1,
    FAIL = 0.0,
}

Engine.BASE_SCORE = {
    KOOL = 300,
    COOL = 220,
    GOOD = 120,
    MISS = 25,
    FAIL = 0,
}

Engine.GROOVE_DELTA = {
    KOOL = 1.4,
    COOL = 0.7,
    GOOD = 0.15,
    MISS = -3.5,
    FAIL = -6.5,
}

local DEDUP_GAP_MS = 45
local FAST_SLOW_MS = 12
local HOLD_TICK_SCORE = 35
local HOLD_TICK_GROOVE = 0.2
local HOLD_RELEASE_SCORE = 100
local AUTO_TAP_HOLD_MS = 65

-- Power-of-2 LCG constants chosen so (state * A + C) < 2^52 (exact in Lua 5.1 doubles)
local LCG_A = 1664525
local LCG_C = 1013904223
local LCG_M = 2147483648

local KEY_LANES = {
    ["4K"] = { 1, 2, 3, 4 },
    ["5K"] = { 1, 2, 3, 4, 5 },
    ["7K"] = { 1, 2, 3, 4, 5, 7 },
}

local MIRROR_MAP = {
    ["4K"] = { [1] = 4, [2] = 3, [3] = 2, [4] = 1 },
    ["5K"] = { [1] = 5, [2] = 4, [3] = 3, [4] = 2, [5] = 1 },
    ["7K"] = { [1] = 7, [2] = 5, [3] = 4, [4] = 3, [5] = 2, [7] = 1 },
}

local function clamp(v, lo, hi)
    if ns and type(ns.Clamp) == "function" then
        return ns.Clamp(v, lo, hi)
    end
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function nowMsSafe()
    if ns and type(ns.NowMs) == "function" then
        return ns.NowMs()
    end
    return 0
end

local function normalizeMode(mode)
    if mode == "4K" or mode == "5K" or mode == "7K" then
        return mode
    end
    return "5K"
end

local function calcScrollLeadMs(speed)
    local spd = tonumber(speed) or 2.5
    if spd <= 0 then
        spd = 2.5
    end
    return clamp(1800 / spd, 280, 2200)
end

local function mapLaneForMode(lane, mode)
    if mode == "4K" then
        if lane == 0 or lane == 6 or lane == 7 then
            return nil
        end
        if lane == 5 then
            return 4
        end
        if lane == 1 or lane == 2 or lane == 3 or lane == 4 then
            return lane
        end
        return nil
    elseif mode == "7K" then
        if lane >= 0 and lane <= 7 and floor(lane) == lane then
            return lane
        end
        return nil
    end
    -- 5K mode: drop extra 6th key (lane 7), keep scratch (0), keys (1..5), pedal (6)
    if lane == 7 then
        return nil
    end
    if lane >= 0 and lane <= 6 and floor(lane) == lane then
        return lane
    end
    return nil
end

local function buildRandomLaneMap(mode, seed)
    local keys = KEY_LANES[mode] or KEY_LANES["5K"]
    local perm = {}
    for i = 1, #keys do
        perm[i] = keys[i]
    end
    local s = tonumber(seed)
    if s == nil then
        s = random(1, 1073741824)
    end
    local state = floor(abs(s)) % LCG_M
    for _ = 1, 3 do
        state = (state * LCG_A + LCG_C) % LCG_M
    end
    for i = #perm, 2, -1 do
        state = (state * LCG_A + LCG_C) % LCG_M
        local j = floor((state / LCG_M) * i) + 1
        perm[i], perm[j] = perm[j], perm[i]
    end
    local map = {}
    for i = 1, #keys do
        map[keys[i]] = perm[i]
    end
    return map
end

local function compareMappedNotes(a, b)
    if a.timeMs ~= b.timeMs then
        return a.timeMs < b.timeMs
    end
    if a.lane ~= b.lane then
        return a.lane < b.lane
    end
    if a.durMs ~= b.durMs then
        return a.durMs > b.durMs
    end
    return a.origIdx < b.origIdx
end

function Engine.PrepareNotes(song, mode, diff, effector, seed)
    mode = normalizeMode(mode)
    diff = diff or "normal"
    effector = effector or "none"

    if type(song) ~= "table" or type(song.charts) ~= "table" then
        return {}
    end
    local raw = song.charts[diff]
    if type(raw) ~= "table" then
        return {}
    end

    local effMap = nil
    if effector == "mirror" then
        effMap = MIRROR_MAP[mode]
    elseif effector == "random" then
        effMap = buildRandomLaneMap(mode, seed)
    end

    local mapped = {}
    for i = 1, #raw do
        local entry = raw[i]
        if type(entry) == "table" then
            local t = tonumber(entry[1])
            local rawLane = tonumber(entry[2])
            local d = max(0, tonumber(entry[3]) or 0)
            if t ~= nil and rawLane ~= nil then
                local lane = mapLaneForMode(rawLane, mode)
                if lane ~= nil then
                    -- Scratch (0) and pedal (6) are never present in effMap
                    if effMap ~= nil and effMap[lane] ~= nil then
                        lane = effMap[lane]
                    end
                    mapped[#mapped + 1] = {
                        timeMs = t,
                        lane = lane,
                        durMs = d,
                        origIdx = i,
                    }
                end
            end
        end
    end

    sort(mapped, compareMappedNotes)

    local notes = {}
    local lastEndByLane = {}
    for i = 1, #mapped do
        local m = mapped[i]
        local prevEnd = lastEndByLane[m.lane]
        if prevEnd == nil or (m.timeMs - prevEnd) > DEDUP_GAP_MS then
            local idx = #notes + 1
            local endMs = m.timeMs + m.durMs
            notes[idx] = {
                id = idx,
                timeMs = m.timeMs,
                durMs = m.durMs,
                endMs = endMs,
                lane = m.lane,
                state = "pending",
                holdNextMs = m.timeMs + Engine.HOLD_TICK_MS,
                hitDeltaMs = nil,
            }
            lastEndByLane[m.lane] = endMs
        end
    end

    return notes
end

function Engine.CountNotes(song, mode, diff)
    return #Engine.PrepareNotes(song, mode, diff, "none", 1)
end

local Session = {}
Session.__index = Session

local function classifyGrade(absDelta)
    local j = Engine.JUDGMENTS
    if absDelta <= j.KOOL then
        return "KOOL"
    elseif absDelta <= j.COOL then
        return "COOL"
    elseif absDelta <= j.GOOD then
        return "GOOD"
    end
    return "MISS"
end

local function classifyTiming(deltaMs)
    if deltaMs < -FAST_SLOW_MS then
        return "FAST"
    elseif deltaMs > FAST_SLOW_MS then
        return "SLOW"
    end
    return "EXACT"
end

local function hasActiveHoldOnLane(self, lane, excludeNote)
    local h = self._activeHolds and self._activeHolds[lane]
    if h and h ~= excludeNote and h.state == "holding" then
        return true
    end
    return false
end

local function advanceActiveCursor(self)
    local notes = self.notes
    local n = #notes
    local idx = self._firstActiveIdx or 1
    while idx <= n do
        local st = notes[idx].state
        if st == "hit" or st == "missed" then
            idx = idx + 1
        else
            break
        end
    end
    self._firstActiveIdx = idx
end

local function applyJudgment(self, grade, lane, deltaMs, timing, awardScore, trackTiming)
    self.counts[grade] = (self.counts[grade] or 0) + 1
    self.judgedCount = self.judgedCount + 1

    if trackTiming then
        if timing == "FAST" then
            self.fastCount = self.fastCount + 1
        elseif timing == "SLOW" then
            self.slowCount = self.slowCount + 1
        end
    end

    if grade == "KOOL" or grade == "COOL" or grade == "GOOD" then
        self.combo = self.combo + 1
        if self.combo > self.maxCombo then
            self.maxCombo = self.combo
        end
        self.fever = self:GetFeverMultiplier()
    else
        self.combo = 0
        self.fever = 1
    end

    if awardScore then
        local base = Engine.BASE_SCORE[grade] or 0
        self.score = self.score + base * self.fever
    end

    local gDelta = Engine.GROOVE_DELTA[grade] or 0
    self.groove = clamp(self.groove + gDelta, 0, 100)

    self.lastJudgment = {
        grade = grade,
        timing = timing,
        deltaMs = deltaMs,
        lane = lane,
        timeMs = self.songTimeMs,
    }
    return nil
end

local function downgradeHoldEarlyRelease(self, note, deltaMs)
    local prevGrade = note.headGrade
    if prevGrade and prevGrade ~= "MISS" and (self.counts[prevGrade] or 0) > 0 then
        self.counts[prevGrade] = self.counts[prevGrade] - 1
        self.counts.MISS = (self.counts.MISS or 0) + 1
    elseif not prevGrade then
        self.counts.MISS = (self.counts.MISS or 0) + 1
        self.judgedCount = self.judgedCount + 1
    end
    self.combo = 0
    self.fever = 1
    local gDelta = Engine.GROOVE_DELTA.MISS or -3.5
    self.groove = clamp(self.groove + gDelta, 0, 100)
    self.lastJudgment = {
        grade = "MISS",
        timing = "FAST",
        deltaMs = deltaMs,
        lane = note.lane,
        timeMs = self.songTimeMs,
    }
end

local function checkGrooveFailImmediate(self)
    if (not self.noFail) and self.groove <= 0 then
        self.groove = 0
        self.failed = true
        self.finished = true
        self.active = false
        return true
    end
    return false
end

local function processHoldNote(self, note, events)
    while note.holdNextMs < note.endMs and self.songTimeMs >= note.holdNextMs do
        self.combo = self.combo + 1
        if self.combo > self.maxCombo then
            self.maxCombo = self.combo
        end
        self.fever = self:GetFeverMultiplier()
        self.score = self.score + HOLD_TICK_SCORE * self.fever
        self.groove = clamp(self.groove + HOLD_TICK_GROOVE, 0, 100)
        events[#events + 1] = {
            kind = "holdTick",
            lane = note.lane,
            grade = "KOOL",
            deltaMs = 0,
            timing = "EXACT",
            note = note,
        }
        note.holdNextMs = note.holdNextMs + Engine.HOLD_TICK_MS
    end

    if self.songTimeMs >= note.endMs then
        note.state = "hit"
        if self._activeHolds and self._activeHolds[note.lane] == note then
            self._activeHolds[note.lane] = nil
        end
        self.score = self.score + HOLD_RELEASE_SCORE * self.fever
        if self.autoPlay then
            local tapExpire = self._autoReleaseAt[note.lane]
            if (tapExpire == nil or self.songTimeMs >= tapExpire) and not hasActiveHoldOnLane(self, note.lane, note) then
                self.laneDown[note.lane] = false
                self._autoReleaseAt[note.lane] = nil
            end
        end
        events[#events + 1] = {
            kind = "release",
            lane = note.lane,
            grade = "KOOL",
            deltaMs = 0,
            timing = "EXACT",
            note = note,
        }
    end
    return nil
end

function Engine.NewSession(song, opts)
    opts = type(opts) == "table" and opts or {}
    local mode = normalizeMode(opts.mode)
    local difficulty = opts.difficulty or "normal"
    local effector = opts.effector or "none"
    local speed = tonumber(opts.speed) or 2.5
    if speed <= 0 then
        speed = 2.5
    end
    local offsetMs = tonumber(opts.offsetMs) or 0
    local noFail = opts.noFail == true
    local autoPlay = opts.autoPlay == true

    local notes = Engine.PrepareNotes(song, mode, difficulty, effector, opts.seed)
    local lastNoteEndMs = 0
    for i = 1, #notes do
        if notes[i].endMs > lastNoteEndMs then
            lastNoteEndMs = notes[i].endMs
        end
    end

    local durationSec = (type(song) == "table" and tonumber(song.duration)) or 60
    local session = {
        song = song,
        mode = mode,
        difficulty = difficulty,
        effector = effector,
        speed = speed,
        offsetMs = offsetMs,
        noFail = noFail,
        autoPlay = autoPlay,
        notes = notes,
        totalNotes = #notes,
        startTimeMs = 0,
        songTimeMs = 0,
        durationMs = durationSec * 1000,
        lastNoteEndMs = lastNoteEndMs,
        active = false,
        finished = false,
        failed = false,
        score = 0,
        combo = 0,
        maxCombo = 0,
        fever = 1,
        groove = 60,
        counts = {
            KOOL = 0,
            COOL = 0,
            GOOD = 0,
            MISS = 0,
            FAIL = 0,
        },
        fastCount = 0,
        slowCount = 0,
        judgedCount = 0,
        lastJudgment = nil,
        laneDown = {},
        scrollLeadMs = calcScrollLeadMs(speed),
        _autoReleaseAt = {},
        _activeHolds = {},
        _firstActiveIdx = 1,
        _firstVisIdx = 1,
        _stageFailEmitted = false,
    }

    return setmetatable(session, Session)
end

function Session:Start(nowMs)
    local t = tonumber(nowMs)
    if t == nil then
        t = nowMsSafe()
    end
    self.startTimeMs = t
    self.songTimeMs = -(self.offsetMs or 0)
    self.active = true
    self.finished = false
    self.failed = false
    self.laneDown = {}
    self._autoReleaseAt = {}
    self._activeHolds = {}
    self._firstActiveIdx = 1
    self._firstVisIdx = 1
    self._stageFailEmitted = false
    self.scrollLeadMs = calcScrollLeadMs(self.speed)
    return self
end

function Session:Stop(asFailed)
    self.active = false
    self.laneDown = {}
    self._autoReleaseAt = {}
    self._activeHolds = {}
    if asFailed then
        self.failed = true
        self.finished = true
        self._stageFailEmitted = true
    end
    return false
end

function Session:GetFeverMultiplier()
    local c = self.combo or 0
    if c >= 100 then
        return 4
    elseif c >= 60 then
        return 3
    elseif c >= 30 then
        return 2
    end
    return 1
end

function Session:GetAccuracy()
    if self.judgedCount <= 0 then
        return 100.0
    end
    local w = Engine.WEIGHTS
    local c = self.counts
    local weighted = (c.KOOL or 0) * w.KOOL
        + (c.COOL or 0) * w.COOL
        + (c.GOOD or 0) * w.GOOD
        + (c.MISS or 0) * w.MISS
        + (c.FAIL or 0) * w.FAIL
    local pct = (weighted / self.judgedCount) * 100
    return floor(pct * 10 + 0.5) / 10
end

function Session:GetGrade()
    if self.failed then
        return "F"
    end
    local acc = self:GetAccuracy()
    local c = self.counts
    local fullCombo = (c.MISS == 0 and c.FAIL == 0 and self.judgedCount == self.totalNotes and self.totalNotes > 0)
    if acc >= 98 and fullCombo then
        return "S+"
    elseif acc >= 95 then
        return "S"
    elseif acc >= 90 then
        return "A"
    elseif acc >= 80 then
        return "B"
    elseif acc >= 70 then
        return "C"
    elseif acc >= 60 then
        return "D"
    end
    return "F"
end

function Session:PressLane(lane, nowMs)
    if not self.active then
        return nil
    end
    if nowMs ~= nil then
        self.songTimeMs = (nowMs - self.startTimeMs) - (self.offsetMs or 0)
    end
    self.laneDown[lane] = true

    local missWindow = Engine.JUDGMENTS.MISS
    local target = nil
    local notes = self.notes
    local startIdx = self._firstActiveIdx or 1
    for i = startIdx, #notes do
        local note = notes[i]
        if note.timeMs - self.songTimeMs > missWindow then
            break
        end
        if note.lane == lane and note.state == "pending" then
            if abs(self.songTimeMs - note.timeMs) <= missWindow then
                target = note
                break
            end
        end
    end

    if target == nil then
        return nil
    end

    local deltaMs = self.songTimeMs - target.timeMs
    local grade = classifyGrade(abs(deltaMs))
    local timing = classifyTiming(deltaMs)
    target.hitDeltaMs = deltaMs
    target.headGrade = grade

    applyJudgment(self, grade, lane, deltaMs, timing, true, true)

    local isHold = (target.durMs > 0 and grade ~= "MISS")
    if isHold then
        target.state = "holding"
        target.holdNextMs = target.timeMs + Engine.HOLD_TICK_MS
        self._activeHolds[lane] = target
    else
        target.state = (grade == "MISS") and "missed" or "hit"
        advanceActiveCursor(self)
    end

    checkGrooveFailImmediate(self)

    return {
        kind = "hit",
        lane = lane,
        grade = grade,
        deltaMs = deltaMs,
        timing = timing,
        note = target,
        isHold = isHold,
    }
end

function Session:ReleaseLane(lane, nowMs)
    if nowMs ~= nil and self.active then
        self.songTimeMs = (nowMs - self.startTimeMs) - (self.offsetMs or 0)
    end
    self.laneDown[lane] = false

    if not self.active then
        return nil
    end

    local target = self._activeHolds and self._activeHolds[lane]
    if target == nil or target.state ~= "holding" then
        self._activeHolds[lane] = nil
        return nil
    end

    self._activeHolds[lane] = nil
    local remainingMs = target.endMs - self.songTimeMs
    if remainingMs > Engine.RELEASE_GRACE_MS then
        local deltaMs = self.songTimeMs - target.endMs
        target.state = "missed"
        downgradeHoldEarlyRelease(self, target, deltaMs)
        advanceActiveCursor(self)
        checkGrooveFailImmediate(self)
        return {
            kind = "miss",
            lane = lane,
            grade = "MISS",
            deltaMs = deltaMs,
            timing = "FAST",
            note = target,
        }
    end

    target.state = "hit"
    advanceActiveCursor(self)
    self.score = self.score + HOLD_RELEASE_SCORE * self.fever
    return {
        kind = "release",
        lane = lane,
        grade = "KOOL",
        deltaMs = 0,
        timing = "EXACT",
        note = target,
    }
end

function Session:Update(nowMs)
    if self.failed and not self._stageFailEmitted then
        self._stageFailEmitted = true
        return { { kind = "stageFail" } }
    end
    if not self.active then
        return {}
    end

    if nowMs ~= nil then
        self.songTimeMs = (nowMs - self.startTimeMs) - (self.offsetMs or 0)
    end
    self.scrollLeadMs = calcScrollLeadMs(self.speed)

    local events = {}
    local notes = self.notes
    local totalNotes = #notes

    -- 1. Process currently holding notes in O(active lanes)
    if self._activeHolds then
        for lane, note in pairs(self._activeHolds) do
            if note and note.state == "holding" then
                processHoldNote(self, note, events)
            else
                self._activeHolds[lane] = nil
            end
        end
    end

    advanceActiveCursor(self)

    -- 2. Auto-play: expire brief tap key highlights and hit due pending notes
    if self.autoPlay then
        for lane, expireMs in pairs(self._autoReleaseAt) do
            if self.songTimeMs >= expireMs and not hasActiveHoldOnLane(self, lane, nil) then
                self.laneDown[lane] = false
                self._autoReleaseAt[lane] = nil
            end
        end

        local curSongTime = self.songTimeMs
        for i = (self._firstActiveIdx or 1), totalNotes do
            local note = notes[i]
            if note.timeMs > curSongTime then
                break
            end
            if note.state == "pending" and curSongTime >= note.timeMs then
                local exactNow = self.startTimeMs + (self.offsetMs or 0) + note.timeMs
                local ev = self:PressLane(note.lane, exactNow)
                self.songTimeMs = curSongTime
                if ev ~= nil then
                    events[#events + 1] = ev
                    if ev.isHold then
                        self._autoReleaseAt[note.lane] = nil
                        processHoldNote(self, note, events)
                    else
                        self._autoReleaseAt[note.lane] = curSongTime + AUTO_TAP_HOLD_MS
                    end
                end
            end
        end
    end

    -- 3. Expire unpressed pending notes beyond MISS window as FAIL
    local missWindow = Engine.JUDGMENTS.MISS
    for i = (self._firstActiveIdx or 1), totalNotes do
        local note = notes[i]
        if note.timeMs > self.songTimeMs then
            break
        end
        if note.state == "pending" and (self.songTimeMs - note.timeMs) > missWindow then
            local deltaMs = self.songTimeMs - note.timeMs
            note.state = "missed"
            note.hitDeltaMs = deltaMs
            applyJudgment(self, "FAIL", note.lane, deltaMs, "SLOW", true, false)
            events[#events + 1] = {
                kind = "fail",
                lane = note.lane,
                grade = "FAIL",
                deltaMs = deltaMs,
                timing = "SLOW",
                note = note,
            }
        end
    end

    advanceActiveCursor(self)

    -- 4. Stage fail check
    if (not self.noFail) and self.groove <= 0 then
        self.groove = 0
        self.failed = true
        self.finished = true
        self.active = false
        self._stageFailEmitted = true
        self.laneDown = {}
        self._autoReleaseAt = {}
        self._activeHolds = {}
        events[#events + 1] = { kind = "stageFail" }
        return events
    end

    -- 5. Stage clear check in O(1) via active cursor
    local allDone = (self._firstActiveIdx or 1) > totalNotes
    local clearTimeMs = max(self.lastNoteEndMs + 1100, min(self.durationMs, self.lastNoteEndMs + 1600))
    if allDone and self.songTimeMs >= clearTimeMs then
        self.finished = true
        self.active = false
        self.laneDown = {}
        self._autoReleaseAt = {}
        self._activeHolds = {}
        events[#events + 1] = { kind = "stageClear" }
    end

    return events
end

function Session:GetVisibleNotes(windowBehindMs, windowAheadMs)
    local behind = tonumber(windowBehindMs) or 200
    local ahead = tonumber(windowAheadMs) or self.scrollLeadMs
    local now = self.songTimeMs
    local lo = now - behind
    local hi = now + ahead

    local visible = {}
    local notes = self.notes
    local n = #notes
    local idx = self._firstVisIdx or 1
    while idx <= n do
        local note = notes[idx]
        if note.endMs < lo and note.state ~= "holding" then
            idx = idx + 1
        else
            break
        end
    end
    self._firstVisIdx = idx

    for i = idx, n do
        local note = notes[i]
        if note.timeMs > hi then
            break
        end
        if note.endMs >= lo then
            local st = note.state
            if st == "pending" or st == "holding" or (st == "missed" and (now - note.endMs) < behind) then
                visible[#visible + 1] = note
            end
        end
    end
    return visible
end

function Session:GetProgress()
    return clamp(self.songTimeMs / max(1, self.durationMs), 0, 1)
end

function Session:GetResult()
    local c = self.counts
    local fullCombo = (not self.failed)
        and c.MISS == 0
        and c.FAIL == 0
        and self.judgedCount == self.totalNotes
        and self.totalNotes > 0
    local allKool = (not self.failed)
        and c.KOOL == self.totalNotes
        and c.COOL == 0
        and c.GOOD == 0
        and c.MISS == 0
        and c.FAIL == 0
        and self.totalNotes > 0
    return {
        songId = (type(self.song) == "table" and self.song.id) or "",
        mode = self.mode,
        difficulty = self.difficulty,
        score = self.score,
        accuracy = self:GetAccuracy(),
        maxCombo = self.maxCombo,
        totalNotes = self.totalNotes,
        counts = {
            KOOL = c.KOOL,
            COOL = c.COOL,
            GOOD = c.GOOD,
            MISS = c.MISS,
            FAIL = c.FAIL,
        },
        fastCount = self.fastCount,
        slowCount = self.slowCount,
        grade = self:GetGrade(),
        cleared = (not self.failed) and self.finished,
        failed = self.failed,
        fullCombo = fullCombo,
        allKool = allKool,
        autoPlay = self.autoPlay,
        noFail = self.noFail,
    }
end
