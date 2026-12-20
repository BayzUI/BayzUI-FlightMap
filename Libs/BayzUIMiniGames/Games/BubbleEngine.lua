local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames
if not MG or MG.owner ~= ADDON_NAME then return end

local type, tonumber, setmetatable =
    type, tonumber, setmetatable
local abs, floor, max, min, sin, cos, atan2 =
    math.abs, math.floor, math.max, math.min, math.sin, math.cos, math.atan2
local byte, sub = string.byte, string.sub

local Engine = {}
MG.BubbleEngine = Engine

local BOARD = {
    W = 312,
    H = 404,
    WALL = 12,
    R = 18,
    DIAM = 36,
    ROW_H = 31,
    COLS_ODD = 8,
    COLS_EVEN = 7,
    MAX_ROWS = 12,
    DEADLINE_Y = 76,
    SHOOTER_X = 156,
    SHOOTER_Y = 34,
    MIN_ANGLE = -1.32,
    MAX_ANGLE = 1.32,
    SHOT_SPEED = 700,
}
Engine.BOARD = BOARD

local TOP_Y = BOARD.H - 22
local MIN_BALL_X = BOARD.WALL + BOARD.R
local MAX_BALL_X = BOARD.W - BOARD.WALL - BOARD.R
local MAX_SUBSTEP = 0.005
local SNAP_DIST = BOARD.DIAM * 0.88
local SNAP_DIST_SQ = SNAP_DIST * SNAP_DIST
local GUIDE_DIST = SNAP_DIST
local GUIDE_DIST_SQ = SNAP_DIST_SQ
Engine.SNAP_DIST = SNAP_DIST
Engine.GUIDE_DIST = GUIDE_DIST
local GUIDE_STEP = 4
local MAX_GUIDE_BOUNCES = 2
local MAX_GUIDE_STEPS = 420

-- Power-of-2 LCG constants so (state * A + C) < 2^52 (exact in Lua 5.1 IEEE-754 double)
local LCG_A = 1664525
local LCG_C = 1013904223
local LCG_M = 2147483648

local BYTE_1 = byte("1")
local BYTE_6 = byte("6")
local BYTE_A = byte("a")
local BYTE_F = byte("f")

local VALID_KINDS = {
    color = true,
    rainbow = true,
    bomb = true,
    stone = true,
    lightning = true,
}

local VALID_STATUSES = {
    playing = true,
    stageClear = true,
    allClear = true,
    gameOver = true,
}

local VALID_SPECIALS = {
    rainbow = true,
    bomb = true,
    lightning = true,
}

local function clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function cellKey(r, c)
    return r * 16 + c
end

local function cloneBubble(b)
    if type(b) ~= "table" then return nil end
    local copy = { kind = b.kind }
    if b.kind == "color" then
        copy.color = b.color
    end
    if b.ice then
        copy.ice = true
    end
    return copy
end
Engine.CloneBubble = cloneBubble

local function cloneSpecialList(list)
    local out = {}
    if type(list) == "table" then
        local n = 0
        for i = 1, #list do
            local sp = list[i]
            if VALID_SPECIALS[sp] then
                n = n + 1
                out[n] = sp
            end
        end
    end
    return out
end

local function parseChar(ch)
    if not ch or ch == "." or ch == " " then
        return nil
    end
    if ch == "R" then
        return { kind = "rainbow" }
    elseif ch == "B" then
        return { kind = "bomb" }
    elseif ch == "S" then
        return { kind = "stone" }
    elseif ch == "L" then
        return { kind = "lightning" }
    end
    local b = byte(ch)
    if b and b >= BYTE_1 and b <= BYTE_6 then
        return { kind = "color", color = b - BYTE_1 + 1 }
    elseif b and b >= BYTE_A and b <= BYTE_F then
        return { kind = "color", color = b - BYTE_A + 1, ice = true }
    end
    return nil
end

local function normalizeSeed(seed)
    local n = tonumber(seed)
    if n then
        return (floor(abs(n)) % (LCG_M - 1)) + 1
    end
    if math.random then
        local r = math.random(1, LCG_M - 1)
        if r and r >= 1 then
            return r
        end
    end
    return 1337
end

local function makeEmptyGrid()
    local grid = {}
    for r = 1, BOARD.MAX_ROWS do
        grid[r] = {}
    end
    return grid
end

-- ---------------------------------------------------------------------------
-- Hex Geometry Helpers
-- ---------------------------------------------------------------------------

function Engine.RowCols(row, parity)
    local p = parity or 0
    return ((row + p) % 2 == 1) and BOARD.COLS_ODD or BOARD.COLS_EVEN
end

function Engine.GridToXY(row, col, ceilingOffsetPx, parity)
    local p = parity or 0
    local isEvenOffset = ((row + p) % 2 == 0)
    local x = BOARD.WALL + BOARD.R + (col - 1) * BOARD.DIAM + (isEvenOffset and BOARD.R or 0)
    local y = TOP_Y - (ceilingOffsetPx or 0) - (row - 1) * BOARD.ROW_H
    return x, y
end

function Engine.Neighbors(row, col, parity)
    local p = parity or 0
    local isWide = ((row + p) % 2 == 1)
    local out = {}
    local n = 0

    local function push(r, c)
        if r >= 1 and r <= BOARD.MAX_ROWS then
            local cols = Engine.RowCols(r, p)
            if c >= 1 and c <= cols then
                n = n + 1
                out[n] = { r = r, c = c }
            end
        end
    end

    push(row, col - 1)
    push(row, col + 1)
    if isWide then
        push(row - 1, col - 1)
        push(row - 1, col)
        push(row + 1, col - 1)
        push(row + 1, col)
    else
        push(row - 1, col)
        push(row - 1, col + 1)
        push(row + 1, col)
        push(row + 1, col + 1)
    end
    return out
end

-- ---------------------------------------------------------------------------
-- 12 Handcrafted Gimmick Stages
-- ---------------------------------------------------------------------------

Engine.STAGES = {
    {
        id = 1,
        title = { koKR = "오프닝 아치", enUS = "Opening Arch" },
        gimmick = { koKR = "클래식 낙하 입문", enUS = "Classic Drop Intro" },
        gimmickKind = "color",
        colors = 4,
        dropEvery = 8,
        specials = {},
        specialChance = 0,
        rows = {
            "11223344",
            "1122334",
            "22334411",
            "22...11",
            "33....44",
        },
    },
    {
        id = 2,
        title = { koKR = "프리즘 브리지", enUS = "Prism Bridge" },
        gimmick = { koKR = "무지개 만능 구슬", enUS = "Rainbow Wildcard Orbs" },
        gimmickKind = "rainbow",
        colors = 4,
        dropEvery = 8,
        specials = { "rainbow" },
        specialChance = 0.14,
        rows = {
            "11223344",
            "12R23R4",
            "22114433",
            "21R43R3",
            "..1144..",
        },
    },
    {
        id = 3,
        title = { koKR = "화약고", enUS = "Powder Keg" },
        gimmick = { koKR = "폭탄 6방향 폭발", enUS = "6-Way Blast Bombs" },
        gimmickKind = "bomb",
        colors = 4,
        dropEvery = 7,
        specials = { "bomb" },
        specialChance = 0.14,
        rows = {
            "11223344",
            "1B223B4",
            "22114433",
            "331B422",
            ".331122.",
        },
    },
    {
        id = 4,
        title = { koKR = "철의 성벽", enUS = "Iron Rampart" },
        gimmick = { koKR = "강철 벽 — 상단 절단 낙하", enUS = "Iron Wall — Cut Top to Drop" },
        gimmickKind = "stone",
        colors = 4,
        dropEvery = 7,
        specials = { "bomb" },
        specialChance = 0.10,
        rows = {
            "11223344",
            "112.344",
            ".SS..SS.",
            ".SS.SS.",
            "..2233..",
        },
    },
    {
        id = 5,
        title = { koKR = "썬더 라인", enUS = "Thunder Line" },
        gimmick = { koKR = "번개 가로 1줄 소거", enUS = "Lightning Row Clear" },
        gimmickKind = "lightning",
        colors = 5,
        dropEvery = 7,
        specials = { "lightning" },
        specialChance = 0.14,
        rows = {
            "11223344",
            "5512355",
            "S22LL33S",
            "4412344",
            "55L11L55",
        },
    },
    {
        id = 6,
        title = { koKR = "빙결의 동굴", enUS = "Frost Cavern" },
        gimmick = { koKR = "얼음 해동 후 매칭", enUS = "Thaw Ice Before Matching" },
        gimmickKind = "ice",
        colors = 5,
        dropEvery = 7,
        specials = { "rainbow", "bomb" },
        specialChance = 0.12,
        rows = {
            "11223344",
            "5512345",
            "11abbc44",
            "2a555c3",
            ".22ee33.",
        },
    },
    {
        id = 7,
        title = { koKR = "쌍둥이 기둥", enUS = "Twin Pillars" },
        gimmick = { koKR = "강철 기둥 + 벽 반사 퍼즐", enUS = "Stone Pillars + Bank Shots" },
        gimmickKind = "stone",
        colors = 5,
        dropEvery = 7,
        specials = { "rainbow" },
        specialChance = 0.14,
        rows = {
            "11223344",
            "1R253R4",
            ".S2553S.",
            ".S253S.",
            ".S1441S.",
            "..141..",
        },
    },
    {
        id = 8,
        title = { koKR = "중앙 방벽", enUS = "Center Barrier" },
        gimmick = { koKR = "중앙 강철 방벽 + 폭탄 돌파", enUS = "Center Iron Pillar + Bombs" },
        gimmickKind = "bomb",
        colors = 5,
        dropEvery = 6,
        specials = { "bomb", "rainbow" },
        specialChance = 0.15,
        rows = {
            "11223344",
            "1255534",
            "22BSS441",
            "5BSSS35",
            "55.SS.33",
            "...S...",
        },
    },
    {
        id = 9,
        title = { koKR = "번개 사슬", enUS = "Chain Thunder" },
        gimmick = { koKR = "번개 + 얼음 연쇄 소거", enUS = "Lightning + Ice Chain" },
        gimmickKind = "lightning",
        colors = 5,
        dropEvery = 6,
        specials = { "lightning", "rainbow" },
        specialChance = 0.16,
        rows = {
            "11223344",
            "5aL5Lb5",
            "11ccdd44",
            "2L333L2",
            "22aeeb33",
            ".55.44.",
        },
    },
    {
        id = 10,
        title = { koKR = "압축 챔버", enUS = "Piston Chamber" },
        gimmick = { koKR = "고속 천장 압축 (5발)", enUS = "Fast Piston Drop (5 Shots)" },
        gimmickKind = "piston",
        colors = 5,
        dropEvery = 5,
        specials = { "bomb", "rainbow" },
        specialChance = 0.18,
        rows = {
            "11223344",
            "5R5B5R5",
            "22114433",
            "12B34B5",
            "11223344",
        },
    },
    {
        id = 11,
        title = { koKR = "얼음 요새", enUS = "Glacial Fortress" },
        gimmick = { koKR = "6색 빙결·강철·번개 요새", enUS = "6-Color Ice, Stone & Thunder" },
        gimmickKind = "ice",
        colors = 6,
        dropEvery = 6,
        specials = { "lightning", "bomb", "rainbow" },
        specialChance = 0.16,
        rows = {
            "11223344",
            "5566123",
            "SaL56LdS",
            "Sbc6efS",
            ".55LR66.",
            ".12563.",
        },
    },
    {
        id = 12,
        title = { koKR = "그랜드 피날레", enUS = "Grand Finale" },
        gimmick = { koKR = "올 기믹 총집결 (5발 압축)", enUS = "All Gimmicks Combined (5-Shot Piston)" },
        gimmickKind = "piston",
        colors = 6,
        dropEvery = 5,
        specials = { "rainbow", "bomb", "lightning" },
        specialChance = 0.18,
        rows = {
            "11223344",
            "5R6B6R5",
            "S2aLLd3S",
            "1b5B5e4",
            "11cR3f44",
            ".66.55.",
        },
    },
}

local function makeEndlessInfo(wave)
    local w = max(1, floor(tonumber(wave) or 1))
    local numColors = 4
    if w >= 4 then
        numColors = 6
    elseif w >= 2 then
        numColors = 5
    end
    local dropEvery = max(5, 8 - w)
    local specialChance = min(0.18, 0.10 + (w - 1) * 0.02)
    return {
        id = w,
        title = {
            koKR = "무한 웨이브 " .. w,
            enUS = "Endless Wave " .. w,
        },
        gimmick = {
            koKR = "끝없는 연쇄 도전",
            enUS = "Endless Chain Challenge",
        },
        gimmickKind = "piston",
        colors = numColors,
        dropEvery = dropEvery,
        specials = { "rainbow", "bomb", "lightning" },
        specialChance = specialChance,
    }
end

-- ---------------------------------------------------------------------------
-- Session Prototype
-- ---------------------------------------------------------------------------

local Session = {}
Session.__index = Session

function Session:_randFloat()
    self.rngState = (self.rngState * LCG_A + LCG_C) % LCG_M
    return self.rngState / LCG_M
end

function Session:_randInt(lo, hi)
    if hi <= lo then return lo end
    local v = lo + floor(self:_randFloat() * (hi - lo + 1))
    if v < lo then v = lo end
    if v > hi then v = hi end
    return v
end

function Session:RowCols(row)
    return Engine.RowCols(row, self.parity)
end

function Session:GridToXY(row, col)
    return Engine.GridToXY(row, col, self.ceilingOffsetPx, self.parity)
end

function Session:Neighbors(row, col)
    return Engine.Neighbors(row, col, self.parity)
end

function Session:_collectPresentColors()
    local seen = {}
    local list = {}
    local n = 0
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        for c = 1, cols do
            local cell = rowData[c]
            if cell and cell.kind == "color" and cell.color then
                if not seen[cell.color] then
                    seen[cell.color] = true
                    n = n + 1
                    list[n] = cell.color
                end
            end
        end
    end
    return list, seen
end

function Session:_rollBubble(allowSpecial)
    local useSpecial = (allowSpecial ~= false)
    if useSpecial and self.specialChance > 0 and #self.specials > 0 then
        if self:_randFloat() < self.specialChance then
            local idx = self:_randInt(1, #self.specials)
            return { kind = self.specials[idx] }
        end
    end
    local present = self:_collectPresentColors()
    if #present > 0 then
        local idx = self:_randInt(1, #present)
        return { kind = "color", color = present[idx] }
    end
    local c = self:_randInt(1, max(1, self.numColors))
    return { kind = "color", color = c }
end

function Session:_sanitizeDeadHand()
    local present, seen = self:_collectPresentColors()
    if #present == 0 then return end
    if self.current and self.current.kind == "color" and not seen[self.current.color] then
        self.current.color = present[self:_randInt(1, #present)]
    end
    if self.next and self.next.kind == "color" and not seen[self.next.color] then
        self.next.color = present[self:_randInt(1, #present)]
    end
end

function Session:_generateEndlessRow(r)
    local cols = self:RowCols(r)
    local rowData = {}
    local prevColor = self:_randInt(1, self.numColors)
    local wave = self.stage
    local specialBudget = 1
    local stoneBudget = (wave >= 3) and 1 or 0
    local iceBudget = (wave >= 2) and 2 or 0

    for c = 1, cols do
        local roll = self:_randFloat()
        if specialBudget > 0 and roll < 0.06 then
            specialBudget = specialBudget - 1
            local sp = self.specials[self:_randInt(1, #self.specials)]
            rowData[c] = { kind = sp }
        elseif stoneBudget > 0 and roll < 0.11 then
            stoneBudget = stoneBudget - 1
            rowData[c] = { kind = "stone" }
        else
            local colId
            if c > 1 and self:_randFloat() < 0.55 then
                colId = prevColor
            else
                colId = self:_randInt(1, self.numColors)
            end
            prevColor = colId
            local cell = { kind = "color", color = colId }
            if iceBudget > 0 and self:_randFloat() < 0.12 then
                iceBudget = iceBudget - 1
                cell.ice = true
            end
            rowData[c] = cell
        end
    end
    return rowData
end

function Session:_pushEndlessRow()
    local overflow = false
    local bottomRow = self.grid[BOARD.MAX_ROWS]
    local bottomCols = self:RowCols(BOARD.MAX_ROWS)
    for c = 1, bottomCols do
        if bottomRow[c] ~= nil then
            overflow = true
            break
        end
    end

    for r = BOARD.MAX_ROWS, 2, -1 do
        self.grid[r] = self.grid[r - 1]
    end
    self.parity = 1 - self.parity
    self.grid[1] = self:_generateEndlessRow(1)
    self.ceilingSteps = self.ceilingSteps + 1
    return overflow
end

function Session:_loadStage(stageIdx)
    self.grid = makeEmptyGrid()
    self.ceilingSteps = 0
    self.ceilingOffsetPx = 0
    self.parity = 0
    self.angle = 0
    self.flying = nil
    self.status = "playing"
    self.stageBonus = 0
    self.combo = 0
    self.shots = 0

    if self.mode == "stage" then
        local idx = clamp(floor(tonumber(stageIdx) or 1), 1, #Engine.STAGES)
        local def = Engine.STAGES[idx]
        self.stage = idx
        self.stageInfo = def
        self.numColors = def.colors
        self.dropEvery = def.dropEvery
        self.shotsUntilDrop = def.dropEvery
        self.specials = cloneSpecialList(def.specials)
        self.specialChance = def.specialChance or 0

        for r = 1, min(#def.rows, BOARD.MAX_ROWS) do
            local line = def.rows[r]
            local cols = self:RowCols(r)
            local limit = min(#line, cols)
            for c = 1, limit do
                local cell = parseChar(sub(line, c, c))
                if cell then
                    self.grid[r][c] = cell
                end
            end
        end
    else
        local wave = max(1, floor(tonumber(stageIdx) or 1))
        local info = makeEndlessInfo(wave)
        self.stage = wave
        self.stageInfo = info
        self.numColors = info.colors
        self.dropEvery = info.dropEvery
        self.shotsUntilDrop = info.dropEvery
        self.specials = cloneSpecialList(info.specials)
        self.specialChance = info.specialChance

        for r = 1, 5 do
            self.grid[r] = self:_generateEndlessRow(r)
        end
    end

    self.current = self:_rollBubble(false)
    self.next = self:_rollBubble(true)
end

-- ---------------------------------------------------------------------------
-- Public Session Methods
-- ---------------------------------------------------------------------------

function Session:SetAngle(rad)
    self.angle = clamp(rad, BOARD.MIN_ANGLE, BOARD.MAX_ANGLE)
    return self.angle
end

function Session:AimAt(x, y)
    local dx = (tonumber(x) or BOARD.SHOOTER_X) - BOARD.SHOOTER_X
    local dy = max(16, (tonumber(y) or (BOARD.SHOOTER_Y + 16)) - BOARD.SHOOTER_Y)
    self.angle = clamp(atan2(dx, dy), BOARD.MIN_ANGLE, BOARD.MAX_ANGLE)
    return self.angle
end

function Session:Swap()
    if self.status ~= "playing" or self.flying ~= nil then
        return false
    end
    if not self.current or not self.next then
        return false
    end
    self.current, self.next = self.next, self.current
    return true
end

function Session:GetRemainingCount()
    local total = 0
    local nonStone = 0
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        for c = 1, cols do
            local cell = rowData[c]
            if cell then
                total = total + 1
                if cell.kind ~= "stone" then
                    nonStone = nonStone + 1
                end
            end
        end
    end
    return total, nonStone
end

function Session:_collectOccupiedXY()
    local list = {}
    local n = 0
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        for c = 1, cols do
            if rowData[c] ~= nil then
                local bx, by = self:GridToXY(r, c)
                n = n + 1
                list[n] = { x = bx, y = by, r = r, c = c }
            end
        end
    end
    return list, n
end

function Session:ComputeGuide(maxDots)
    local limitDots = max(1, floor(tonumber(maxDots) or 14))
    local ceilingY = TOP_Y - self.ceilingOffsetPx
    local occupied, occCount = self:_collectOccupiedXY()

    local x = BOARD.SHOOTER_X
    local y = BOARD.SHOOTER_Y
    local dx = sin(self.angle)
    local dy = cos(self.angle)

    local verts = { { x = x, y = y, dist = 0 } }
    local vCount = 1
    local totalDist = 0
    local bounces = 0

    local hitR, hitC, hitCeiling = nil, nil, false

    local function hitsBubble(px, py)
        local bestR, bestC
        local bestSq = GUIDE_DIST_SQ + 1
        for i = 1, occCount do
            local o = occupied[i]
            local rx = px - o.x
            local ry = py - o.y
            local dSq = rx * rx + ry * ry
            if dSq <= GUIDE_DIST_SQ and dSq < bestSq then
                bestSq = dSq
                bestR = o.r
                bestC = o.c
            end
        end
        if bestR then
            hitR, hitC = bestR, bestC
            return true
        end
        return false
    end

    local function pushVert(px, py, segLen)
        totalDist = totalDist + segLen
        vCount = vCount + 1
        verts[vCount] = { x = px, y = py, dist = totalDist }
    end

    local stopped = false
    for _ = 1, MAX_GUIDE_STEPS do
        local stepRem = GUIDE_STEP
        while stepRem > 1e-6 do
            local nx = x + dx * stepRem
            local ny = y + dy * stepRem
            local wallHit = nil
            local wallT = 1

            if nx < MIN_BALL_X and dx < 0 then
                wallHit = MIN_BALL_X
                wallT = (MIN_BALL_X - x) / (nx - x)
            elseif nx > MAX_BALL_X and dx > 0 then
                wallHit = MAX_BALL_X
                wallT = (MAX_BALL_X - x) / (nx - x)
            end

            local ceilT = nil
            if ny >= ceilingY and dy > 0 then
                ceilT = (ceilingY - y) / (ny - y)
            end

            if ceilT and (not wallHit or ceilT <= wallT) then
                local cx = x + (nx - x) * ceilT
                local cy = ceilingY
                local seg = stepRem * ceilT
                x, y = cx, cy
                pushVert(x, y, seg)
                hitCeiling = true
                stopped = true
                break
            elseif wallHit then
                local wx = wallHit
                local wy = y + (ny - y) * wallT
                local seg = stepRem * wallT
                x, y = wx, wy
                pushVert(x, y, seg)
                if hitsBubble(x, y) or bounces >= MAX_GUIDE_BOUNCES then
                    stopped = true
                    break
                end
                bounces = bounces + 1
                dx = -dx
                stepRem = stepRem * (1 - wallT)
            else
                x, y = nx, ny
                totalDist = totalDist + stepRem
                stepRem = 0
                if hitsBubble(x, y) then
                    vCount = vCount + 1
                    verts[vCount] = { x = x, y = y, dist = totalDist }
                    stopped = true
                    break
                end
            end
        end
        if stopped then break end
    end

    if not stopped then
        vCount = vCount + 1
        verts[vCount] = { x = x, y = y, dist = totalDist }
    end

    local hitX, hitY = x, y
    local snapR, snapC, snapX, snapY
    if hitR ~= nil or hitCeiling then
        snapR, snapC = self:_findSnapSlot(hitX, hitY, hitR, hitC, hitCeiling)
        if snapR and snapC then
            snapX, snapY = self:GridToXY(snapR, snapC)
        end
    end
    local hitInfo = {
        hitX = hitX,
        hitY = hitY,
        snapR = snapR,
        snapC = snapC,
        snapX = snapX,
        snapY = snapY,
    }

    local dots = {}
    if totalDist <= 4 then
        dots[1] = { x = hitX, y = hitY }
        return dots, hitInfo
    end

    local startOffset = min(22, totalDist * 0.25)
    local span = max(0, totalDist - startOffset)
    local count = min(limitDots, max(1, floor(span / 20) + 1))

    local segIdx = 1
    for i = 1, count do
        local targetDist
        if count == 1 then
            targetDist = totalDist
        else
            targetDist = startOffset + (i - 1) * span / (count - 1)
        end
        while segIdx < vCount - 1 and verts[segIdx + 1].dist < targetDist do
            segIdx = segIdx + 1
        end
        local a = verts[segIdx]
        local b = verts[segIdx + 1] or a
        local segLen = b.dist - a.dist
        local t = (segLen > 1e-6) and clamp((targetDist - a.dist) / segLen, 0, 1) or 0
        dots[i] = {
            x = a.x + (b.x - a.x) * t,
            y = a.y + (b.y - a.y) * t,
        }
    end

    return dots, hitInfo
end

function Session:Shoot()
    if self.status ~= "playing" or self.flying ~= nil or not self.current then
        return nil
    end
    local launched = cloneBubble(self.current)
    local speed = BOARD.SHOT_SPEED
    self.flying = {
        x = BOARD.SHOOTER_X,
        y = BOARD.SHOOTER_Y,
        vx = sin(self.angle) * speed,
        vy = cos(self.angle) * speed,
        bubble = launched,
    }
    self.shots = self.shots + 1
    self.current = self.next
    self.next = self:_rollBubble(true)
    return { kind = "shoot", bubble = cloneBubble(launched) }
end

function Session:_hasOccupiedNeighbor(r, c)
    local nbs = self:Neighbors(r, c)
    for i = 1, #nbs do
        local nb = nbs[i]
        if self.grid[nb.r][nb.c] ~= nil then
            return true
        end
    end
    return false
end

function Session:_findSnapSlot(fx, fy, hitR, hitC, hitCeiling)
    local bestR, bestC
    local bestDistSq = 1e18

    local function consider(r, c)
        if r < 1 or r > BOARD.MAX_ROWS then return end
        local cols = self:RowCols(r)
        if c < 1 or c > cols then return end
        if self.grid[r][c] ~= nil then return end
        local sx, sy = self:GridToXY(r, c)
        local dx = fx - sx
        local dy = fy - sy
        local dSq = dx * dx + dy * dy
        if dSq < bestDistSq then
            bestDistSq = dSq
            bestR = r
            bestC = c
        end
    end

    if hitR and hitC then
        local nbs = self:Neighbors(hitR, hitC)
        for i = 1, #nbs do
            consider(nbs[i].r, nbs[i].c)
        end
        if hitCeiling then
            local cols1 = self:RowCols(1)
            for c = 1, cols1 do
                consider(1, c)
            end
        end
    elseif hitCeiling then
        local cols1 = self:RowCols(1)
        for c = 1, cols1 do
            consider(1, c)
        end
    end

    if bestR then
        return bestR, bestC
    end

    -- Fallback: nearest empty slot connected to ceiling or any occupied bubble
    for r = 1, BOARD.MAX_ROWS do
        local cols = self:RowCols(r)
        for c = 1, cols do
            if self.grid[r][c] == nil then
                if r == 1 or self:_hasOccupiedNeighbor(r, c) then
                    consider(r, c)
                end
            end
        end
    end
    if bestR then
        return bestR, bestC
    end

    -- Last resort: any empty slot on the grid
    for r = 1, BOARD.MAX_ROWS do
        local cols = self:RowCols(r)
        for c = 1, cols do
            consider(r, c)
        end
    end
    return bestR, bestC
end

function Session:_collectColorCluster(startR, startC, targetColor)
    local visited = {}
    local queue = { { r = startR, c = startC } }
    visited[cellKey(startR, startC)] = true
    local head = 1
    local tail = 1

    while head <= tail do
        local cur = queue[head]
        head = head + 1
        local nbs = self:Neighbors(cur.r, cur.c)
        for i = 1, #nbs do
            local nb = nbs[i]
            local k = cellKey(nb.r, nb.c)
            if not visited[k] then
                local cell = self.grid[nb.r][nb.c]
                if cell then
                    local ok = (cell.kind == "rainbow")
                        or (cell.kind == "color" and cell.color == targetColor and not cell.ice)
                    if ok then
                        visited[k] = true
                        tail = tail + 1
                        queue[tail] = { r = nb.r, c = nb.c }
                    end
                end
            end
        end
    end
    return queue
end

function Session:_collectRainbowAdjacentColors(startR, startC)
    local visited = {}
    local queue = { { r = startR, c = startC } }
    visited[cellKey(startR, startC)] = true
    local head = 1
    local tail = 1
    local colorSeen = {}
    local colors = {}
    local cCount = 0

    while head <= tail do
        local cur = queue[head]
        head = head + 1
        local nbs = self:Neighbors(cur.r, cur.c)
        for i = 1, #nbs do
            local nb = nbs[i]
            local cell = self.grid[nb.r][nb.c]
            if cell then
                if cell.kind == "rainbow" then
                    local k = cellKey(nb.r, nb.c)
                    if not visited[k] then
                        visited[k] = true
                        tail = tail + 1
                        queue[tail] = { r = nb.r, c = nb.c }
                    end
                elseif cell.kind == "color" and not cell.ice and cell.color then
                    if not colorSeen[cell.color] then
                        colorSeen[cell.color] = true
                        cCount = cCount + 1
                        colors[cCount] = cell.color
                    end
                end
            end
        end
    end
    return colors, queue
end

function Session:_resolveSpecialQueue(specialQueue, triggered, removedSet, removedList, events)
    local head = 1
    local specialBonus = 0
    local poppedExtra = 0

    local function enqueueSpecial(r, c, kind)
        local k = cellKey(r, c)
        if not triggered[k] then
            triggered[k] = true
            specialQueue[#specialQueue + 1] = { r = r, c = c, kind = kind }
        end
    end

    local function removeCell(r, c, bucket)
        local k = cellKey(r, c)
        if removedSet[k] then return nil end
        local cell = self.grid[r][c]
        if not cell then return nil end
        removedSet[k] = true
        self.grid[r][c] = nil
        local x, y = self:GridToXY(r, c)
        local entry = { r = r, c = c, x = x, y = y, bubble = cloneBubble(cell) }
        bucket[#bucket + 1] = entry
        removedList[#removedList + 1] = entry
        poppedExtra = poppedExtra + 1
        return cell
    end

    while head <= #specialQueue do
        local sp = specialQueue[head]
        head = head + 1

        if sp.kind == "bomb" then
            local bx, by = self:GridToXY(sp.r, sp.c)
            local blastCells = {}
            removeCell(sp.r, sp.c, blastCells)
            local nbs = self:Neighbors(sp.r, sp.c)
            for i = 1, #nbs do
                local nb = nbs[i]
                local cell = self.grid[nb.r][nb.c]
                if cell then
                    if cell.kind == "bomb" or cell.kind == "lightning" then
                        enqueueSpecial(nb.r, nb.c, cell.kind)
                    end
                    removeCell(nb.r, nb.c, blastCells)
                end
            end
            specialBonus = specialBonus + 150
            events[#events + 1] = {
                kind = "bomb",
                r = sp.r,
                c = sp.c,
                x = bx,
                y = by,
                cells = blastCells,
            }
        elseif sp.kind == "lightning" then
            local lr = sp.r
            local _, rowY = self:GridToXY(lr, 1)
            local rowCells = {}
            local cols = self:RowCols(lr)
            for c = 1, cols do
                local cell = self.grid[lr][c]
                if cell then
                    if cell.kind == "bomb" then
                        enqueueSpecial(lr, c, "bomb")
                    elseif cell.kind == "lightning" then
                        local lk = cellKey(lr, c)
                        if not triggered[lk] then
                            triggered[lk] = true
                            specialBonus = specialBonus + 150
                        end
                    end
                    removeCell(lr, c, rowCells)
                end
            end
            specialBonus = specialBonus + 150
            events[#events + 1] = {
                kind = "lightning",
                row = lr,
                y = rowY,
                cells = rowCells,
            }
        end
    end

    return poppedExtra, specialBonus
end

function Session:_dropFloating(events)
    local anchored = {}
    local queue = {}
    local head = 1
    local tail = 0

    local cols1 = self:RowCols(1)
    for c = 1, cols1 do
        if self.grid[1][c] ~= nil then
            local k = cellKey(1, c)
            anchored[k] = true
            tail = tail + 1
            queue[tail] = { r = 1, c = c }
        end
    end

    while head <= tail do
        local cur = queue[head]
        head = head + 1
        local nbs = self:Neighbors(cur.r, cur.c)
        for i = 1, #nbs do
            local nb = nbs[i]
            local k = cellKey(nb.r, nb.c)
            if not anchored[k] and self.grid[nb.r][nb.c] ~= nil then
                anchored[k] = true
                tail = tail + 1
                queue[tail] = { r = nb.r, c = nb.c }
            end
        end
    end

    local dropped = {}
    local dCount = 0
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        for c = 1, cols do
            local cell = rowData[c]
            if cell ~= nil and not anchored[cellKey(r, c)] then
                rowData[c] = nil
                local x, y = self:GridToXY(r, c)
                dCount = dCount + 1
                dropped[dCount] = { r = r, c = c, x = x, y = y, bubble = cloneBubble(cell) }
            end
        end
    end

    if dCount > 0 then
        events[#events + 1] = { kind = "drop", cells = dropped }
    end
    return dCount
end

function Session:_checkDeadlineBreach()
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        local _, y = self:GridToXY(r, 1)
        if y <= BOARD.DEADLINE_Y then
            for c = 1, cols do
                if rowData[c] ~= nil then
                    return true
                end
            end
        end
    end
    return false
end

function Session:_resolveSnap(snapR, snapC, events)
    local landed = self.grid[snapR][snapC]
    if not landed then return end

    local removedSet = {}
    local removedList = {}
    local triggered = {}
    local specialQueue = {}
    local poppedCount = 0
    local specialBonus = 0

    local function enqueueSpecial(r, c, kind)
        local k = cellKey(r, c)
        if not triggered[k] then
            triggered[k] = true
            specialQueue[#specialQueue + 1] = { r = r, c = c, kind = kind }
        end
    end

    if landed.kind == "bomb" then
        enqueueSpecial(snapR, snapC, "bomb")
    elseif landed.kind == "lightning" then
        enqueueSpecial(snapR, snapC, "lightning")
    elseif landed.kind == "rainbow" then
        local adjColors, rainbowGroup = self:_collectRainbowAdjacentColors(snapR, snapC)
        local toPop = {}
        local popKeys = {}
        local pCount = 0

        for i = 1, #adjColors do
            local cluster = self:_collectColorCluster(snapR, snapC, adjColors[i])
            if #cluster >= 3 then
                for j = 1, #cluster do
                    local pos = cluster[j]
                    local k = cellKey(pos.r, pos.c)
                    if not popKeys[k] then
                        popKeys[k] = true
                        pCount = pCount + 1
                        toPop[pCount] = pos
                    end
                end
            end
        end

        -- Trigger any bomb/lightning adjacent to the rainbow cluster or popped clusters
        local touchSources = (pCount > 0) and toPop or rainbowGroup
        local triggeredAnySpecial = false
        for i = 1, #touchSources do
            local nbs = self:Neighbors(touchSources[i].r, touchSources[i].c)
            for j = 1, #nbs do
                local nb = nbs[j]
                local nc = self.grid[nb.r][nb.c]
                if nc and (nc.kind == "bomb" or nc.kind == "lightning") then
                    enqueueSpecial(nb.r, nb.c, nc.kind)
                    triggeredAnySpecial = true
                end
            end
        end

        if pCount > 0 then
            local popCells = {}
            for i = 1, pCount do
                local pos = toPop[i]
                local k = cellKey(pos.r, pos.c)
                local cell = self.grid[pos.r][pos.c]
                if cell and not removedSet[k] then
                    removedSet[k] = true
                    self.grid[pos.r][pos.c] = nil
                    local x, y = self:GridToXY(pos.r, pos.c)
                    local entry = { r = pos.r, c = pos.c, x = x, y = y, bubble = cloneBubble(cell) }
                    popCells[#popCells + 1] = entry
                    removedList[#removedList + 1] = entry
                    poppedCount = poppedCount + 1
                end
            end
            specialBonus = specialBonus + 100
            events[#events + 1] = { kind = "pop", cells = popCells }
        elseif triggeredAnySpecial then
            -- Consume the landed rainbow if it activated a lightning orb on another row
            local k = cellKey(snapR, snapC)
            if not removedSet[k] then
                local hasAdjBomb = false
                local nbs = self:Neighbors(snapR, snapC)
                for i = 1, #nbs do
                    local nc = self.grid[nbs[i].r][nbs[i].c]
                    if nc and nc.kind == "bomb" then
                        hasAdjBomb = true
                        break
                    end
                end
                if not hasAdjBomb and self.grid[snapR][snapC] then
                    removedSet[k] = true
                    local cell = self.grid[snapR][snapC]
                    self.grid[snapR][snapC] = nil
                    local x, y = self:GridToXY(snapR, snapC)
                    local entry = { r = snapR, c = snapC, x = x, y = y, bubble = cloneBubble(cell) }
                    removedList[#removedList + 1] = entry
                    poppedCount = poppedCount + 1
                    events[#events + 1] = { kind = "pop", cells = { entry } }
                end
            end
        end
    elseif landed.kind == "color" then
        local cluster = self:_collectColorCluster(snapR, snapC, landed.color)
        if #cluster >= 3 then
            local popCells = {}
            local hadRainbow = false
            -- First inspect neighbors for bombs/lightning before removing cells
            for i = 1, #cluster do
                local pos = cluster[i]
                local nbs = self:Neighbors(pos.r, pos.c)
                for j = 1, #nbs do
                    local nb = nbs[j]
                    local nc = self.grid[nb.r][nb.c]
                    if nc and (nc.kind == "bomb" or nc.kind == "lightning") then
                        enqueueSpecial(nb.r, nb.c, nc.kind)
                    end
                end
            end
            for i = 1, #cluster do
                local pos = cluster[i]
                local k = cellKey(pos.r, pos.c)
                local cell = self.grid[pos.r][pos.c]
                if cell and not removedSet[k] then
                    if cell.kind == "rainbow" then
                        hadRainbow = true
                    end
                    removedSet[k] = true
                    self.grid[pos.r][pos.c] = nil
                    local x, y = self:GridToXY(pos.r, pos.c)
                    local entry = { r = pos.r, c = pos.c, x = x, y = y, bubble = cloneBubble(cell) }
                    popCells[#popCells + 1] = entry
                    removedList[#removedList + 1] = entry
                    poppedCount = poppedCount + 1
                end
            end
            if hadRainbow then
                specialBonus = specialBonus + 100
            end
            events[#events + 1] = { kind = "pop", color = landed.color, cells = popCells }
        end
    end

    -- Resolve any triggered bombs / lightnings (and chain reactions)
    if #specialQueue > 0 then
        local extraPopped, extraBonus = self:_resolveSpecialQueue(
            specialQueue, triggered, removedSet, removedList, events
        )
        poppedCount = poppedCount + extraPopped
        specialBonus = specialBonus + extraBonus
    end

    -- Ice Thaw: adjacent to ANY popped/blasted bubble OR direct same-color / rainbow hit
    local thawedSet = {}
    local function tryThaw(r, c)
        local k = cellKey(r, c)
        if thawedSet[k] then return end
        local cell = self.grid[r][c]
        if cell and cell.ice then
            thawedSet[k] = true
            cell.ice = nil
            local x, y = self:GridToXY(r, c)
            events[#events + 1] = { kind = "thaw", r = r, c = c, x = x, y = y }
        end
    end

    for i = 1, #removedList do
        local nbs = self:Neighbors(removedList[i].r, removedList[i].c)
        for j = 1, #nbs do
            tryThaw(nbs[j].r, nbs[j].c)
        end
    end

    if self.grid[snapR][snapC] ~= nil and (landed.kind == "color" or landed.kind == "rainbow") then
        local nbs = self:Neighbors(snapR, snapC)
        for i = 1, #nbs do
            local nb = nbs[i]
            local nc = self.grid[nb.r][nb.c]
            if nc and nc.ice then
                if landed.kind == "rainbow" or nc.color == landed.color then
                    tryThaw(nb.r, nb.c)
                end
            end
        end
    end

    -- Gravity Drop BFS
    local droppedCount = self:_dropFloating(events)

    -- Score & Combo
    if poppedCount > 0 or droppedCount > 0 then
        self.combo = self.combo + 1
        if self.combo > self.maxCombo then
            self.maxCombo = self.combo
        end
        local pts = poppedCount * 100 * self.combo + droppedCount * 200 * self.combo + specialBonus
        self.score = self.score + pts
        events[#events + 1] = {
            kind = "score",
            points = pts,
            combo = self.combo,
            popped = poppedCount,
            dropped = droppedCount,
        }
    else
        self.combo = 0
    end

    -- Stage Clear / Endless Wave Check
    local remainingTotal, remainingNonStone = self:GetRemainingCount()
    if self.mode == "stage" then
        if remainingNonStone == 0 or remainingTotal == 0 then
            -- Drop any leftover stones as bonus
            local leftoverStones = {}
            local sCount = 0
            for r = 1, BOARD.MAX_ROWS do
                local rowData = self.grid[r]
                local cols = self:RowCols(r)
                for c = 1, cols do
                    local cell = rowData[c]
                    if cell then
                        rowData[c] = nil
                        local x, y = self:GridToXY(r, c)
                        sCount = sCount + 1
                        leftoverStones[sCount] = { r = r, c = c, x = x, y = y, bubble = cloneBubble(cell) }
                    end
                end
            end
            if sCount > 0 then
                self.score = self.score + sCount * 200
                events[#events + 1] = { kind = "drop", cells = leftoverStones }
            end

            local bonus = 1000 + self.stage * 250
            self.stageBonus = bonus
            self.score = self.score + bonus
            local allClear = (self.stage >= #Engine.STAGES)
            self.status = allClear and "allClear" or "stageClear"
            events[#events + 1] = {
                kind = "clear",
                stage = self.stage,
                bonus = bonus,
                allClear = allClear,
            }
            return
        end
    else
        -- Endless mode: keep board stocked when <= 4 bubbles or no non-stone bubbles left
        if remainingTotal <= 4 or remainingNonStone == 0 then
            self.stage = self.stage + 1
            local info = makeEndlessInfo(self.stage)
            self.stageInfo = info
            self.numColors = info.colors
            self.dropEvery = info.dropEvery
            self.shotsUntilDrop = info.dropEvery
            self.specials = cloneSpecialList(info.specials)
            self.specialChance = info.specialChance

            local overflow = false
            for _ = 1, 2 do
                if self:_pushEndlessRow() then
                    overflow = true
                end
                events[#events + 1] = {
                    kind = "ceilingDrop",
                    steps = self.ceilingSteps,
                    newRow = true,
                    wave = self.stage,
                }
            end
            if overflow or self:_checkDeadlineBreach() then
                self.status = "gameOver"
                events[#events + 1] = { kind = "gameOver" }
                return
            end
            if poppedCount > 0 or droppedCount > 0 then
                self:_sanitizeDeadHand()
            end
            return
        end
    end

    -- Ceiling Drop / New Row Check
    local overflow = false
    self.shotsUntilDrop = self.shotsUntilDrop - 1
    if self.shotsUntilDrop <= 0 then
        self.shotsUntilDrop = self.dropEvery
        if self.mode == "stage" then
            self.ceilingSteps = self.ceilingSteps + 1
            self.ceilingOffsetPx = self.ceilingSteps * BOARD.ROW_H
            events[#events + 1] = {
                kind = "ceilingDrop",
                steps = self.ceilingSteps,
            }
        else
            overflow = self:_pushEndlessRow()
            events[#events + 1] = {
                kind = "ceilingDrop",
                steps = self.ceilingSteps,
                newRow = true,
            }
        end
    end

    -- Game Over Check
    if overflow or self:_checkDeadlineBreach() then
        self.status = "gameOver"
        events[#events + 1] = { kind = "gameOver" }
        return
    end

    -- Prevent dead colors in player hand after a clear
    if poppedCount > 0 or droppedCount > 0 then
        self:_sanitizeDeadHand()
    end
end

function Session:Step(dt)
    local events = {}
    dt = tonumber(dt) or 0
    if dt <= 0 or self.status ~= "playing" or not self.flying then
        return events
    end
    if dt > 5.0 then
        dt = 5.0
    end

    local remaining = dt
    local ceilingY = TOP_Y - self.ceilingOffsetPx
    local occupied, occCount = self:_collectOccupiedXY()

    while remaining > 1e-7 and self.flying do
        local subDt = (remaining > MAX_SUBSTEP) and MAX_SUBSTEP or remaining
        remaining = remaining - subDt

        local f = self.flying
        f.x = f.x + f.vx * subDt
        f.y = f.y + f.vy * subDt

        -- Wall bounces
        if f.x <= MIN_BALL_X and f.vx < 0 then
            f.x = MIN_BALL_X + (MIN_BALL_X - f.x)
            f.vx = -f.vx
            events[#events + 1] = { kind = "bounce", x = MIN_BALL_X, y = f.y }
        elseif f.x >= MAX_BALL_X and f.vx > 0 then
            f.x = MAX_BALL_X - (f.x - MAX_BALL_X)
            f.vx = -f.vx
            events[#events + 1] = { kind = "bounce", x = MAX_BALL_X, y = f.y }
        end

        -- Collision with ceiling or occupied bubbles
        local hitCeiling = (f.y >= ceilingY)
        local hitR, hitC
        local hitDistSq = SNAP_DIST_SQ + 1
        for i = 1, occCount do
            local o = occupied[i]
            local dx = f.x - o.x
            local dy = f.y - o.y
            local dSq = dx * dx + dy * dy
            if dSq <= SNAP_DIST_SQ and dSq < hitDistSq then
                hitDistSq = dSq
                hitR = o.r
                hitC = o.c
            end
        end

        if hitR ~= nil or hitCeiling then
            if hitCeiling and f.y > ceilingY then
                f.y = ceilingY
            end
            local snapR, snapC = self:_findSnapSlot(f.x, f.y, hitR, hitC, hitCeiling)
            local bubble = f.bubble
            self.flying = nil

            if not snapR or not snapC then
                self.status = "gameOver"
                events[#events + 1] = { kind = "gameOver" }
                break
            end

            self.grid[snapR][snapC] = bubble
            local snapX, snapY = self:GridToXY(snapR, snapC)
            events[#events + 1] = {
                kind = "snap",
                r = snapR,
                c = snapC,
                x = snapX,
                y = snapY,
                bubble = cloneBubble(bubble),
            }
            self:_resolveSnap(snapR, snapC, events)
            break
        end
    end

    return events
end

function Session:NextStage()
    if self.mode == "stage" then
        if self.stage >= #Engine.STAGES then
            return false
        end
        self:_loadStage(self.stage + 1)
        return true
    end
    self:_loadStage(self.stage + 1)
    return true
end

function Session:Serialize()
    local cells = {}
    local n = 0
    for r = 1, BOARD.MAX_ROWS do
        local rowData = self.grid[r]
        local cols = self:RowCols(r)
        for c = 1, cols do
            local cell = rowData[c]
            if cell then
                n = n + 1
                local entry = { r = r, c = c, kind = cell.kind }
                if cell.kind == "color" then
                    entry.color = cell.color
                end
                if cell.ice then
                    entry.ice = true
                end
                cells[n] = entry
            end
        end
    end

    local flyingData
    if self.flying then
        flyingData = {
            x = self.flying.x,
            y = self.flying.y,
            vx = self.flying.vx,
            vy = self.flying.vy,
            bubble = cloneBubble(self.flying.bubble),
        }
    end

    return {
        v = 1,
        mode = self.mode,
        stage = self.stage,
        score = self.score,
        combo = self.combo,
        maxCombo = self.maxCombo,
        shots = self.shots,
        dropEvery = self.dropEvery,
        shotsUntilDrop = self.shotsUntilDrop,
        ceilingSteps = self.ceilingSteps,
        ceilingOffsetPx = self.ceilingOffsetPx,
        parity = self.parity,
        angle = self.angle,
        status = self.status,
        stageBonus = self.stageBonus,
        rngState = self.rngState,
        numColors = self.numColors,
        specialChance = self.specialChance,
        specials = cloneSpecialList(self.specials),
        current = cloneBubble(self.current),
        next = cloneBubble(self.next),
        flying = flyingData,
        cells = cells,
    }
end

-- ---------------------------------------------------------------------------
-- Constructors
-- ---------------------------------------------------------------------------

function Engine.NewGame(mode, stageIdx, carryScore, seed)
    local m = (mode == "endless") and "endless" or "stage"
    local game = setmetatable({
        mode = m,
        stage = 1,
        score = max(0, floor(tonumber(carryScore) or 0)),
        combo = 0,
        maxCombo = 0,
        shots = 0,
        dropEvery = 8,
        shotsUntilDrop = 8,
        ceilingSteps = 0,
        ceilingOffsetPx = 0,
        parity = 0,
        grid = makeEmptyGrid(),
        current = nil,
        next = nil,
        angle = 0,
        flying = nil,
        status = "playing",
        stageBonus = 0,
        stageInfo = nil,
        numColors = 4,
        specials = {},
        specialChance = 0,
        rngState = normalizeSeed(seed),
    }, Session)

    game:_loadStage(stageIdx or 1)
    return game
end

local function deserializeBubble(raw)
    if type(raw) ~= "table" then return nil end
    if not VALID_KINDS[raw.kind] then return nil end
    local out = { kind = raw.kind }
    if raw.kind == "color" then
        local c = floor(tonumber(raw.color) or 0)
        if c < 1 or c > 6 then return nil end
        out.color = c
    end
    if raw.ice == true then
        out.ice = true
    end
    return out
end

function Engine.Deserialize(data)
    if type(data) ~= "table" or data.v ~= 1 then
        return nil
    end
    if data.mode ~= "stage" and data.mode ~= "endless" then
        return nil
    end

    local mode = data.mode
    local stage = floor(tonumber(data.stage) or 1)
    local stageInfo
    if mode == "stage" then
        stage = clamp(stage, 1, #Engine.STAGES)
        stageInfo = Engine.STAGES[stage]
    else
        stage = max(1, stage)
        stageInfo = makeEndlessInfo(stage)
    end

    local parity = (tonumber(data.parity) == 1) and 1 or 0
    local dropEvery = max(1, floor(tonumber(data.dropEvery) or stageInfo.dropEvery))
    local ceilingSteps = max(0, floor(tonumber(data.ceilingSteps) or 0))
    local ceilingOffsetPx = (mode == "stage")
        and max(0, tonumber(data.ceilingOffsetPx) or (ceilingSteps * BOARD.ROW_H))
        or 0
    local status = VALID_STATUSES[data.status] and data.status or "playing"

    local rawRng = tonumber(data.rngState)
    local rngState
    if rawRng and rawRng >= 0 and rawRng < LCG_M then
        rngState = floor(rawRng)
    else
        rngState = normalizeSeed(rawRng or 1337)
    end

    local game = setmetatable({
        mode = mode,
        stage = stage,
        score = max(0, floor(tonumber(data.score) or 0)),
        combo = max(0, floor(tonumber(data.combo) or 0)),
        maxCombo = max(0, floor(tonumber(data.maxCombo) or 0)),
        shots = max(0, floor(tonumber(data.shots) or 0)),
        dropEvery = dropEvery,
        shotsUntilDrop = clamp(floor(tonumber(data.shotsUntilDrop) or dropEvery), 1, dropEvery),
        ceilingSteps = ceilingSteps,
        ceilingOffsetPx = ceilingOffsetPx,
        parity = parity,
        grid = makeEmptyGrid(),
        current = nil,
        next = nil,
        angle = clamp(data.angle or 0, BOARD.MIN_ANGLE, BOARD.MAX_ANGLE),
        flying = nil,
        status = status,
        stageBonus = max(0, floor(tonumber(data.stageBonus) or 0)),
        stageInfo = stageInfo,
        numColors = clamp(floor(tonumber(data.numColors) or stageInfo.colors), 1, 6),
        specials = cloneSpecialList(data.specials or stageInfo.specials),
        specialChance = clamp(tonumber(data.specialChance) or stageInfo.specialChance or 0, 0, 1),
        rngState = rngState,
    }, Session)

    if type(data.cells) == "table" then
        for i = 1, #data.cells do
            local entry = data.cells[i]
            if type(entry) == "table" then
                local r = floor(tonumber(entry.r) or 0)
                local c = floor(tonumber(entry.c) or 0)
                if r >= 1 and r <= BOARD.MAX_ROWS and c >= 1 and c <= game:RowCols(r) then
                    local b = deserializeBubble(entry)
                    if b then
                        game.grid[r][c] = b
                    end
                end
            end
        end
    end

    game.current = deserializeBubble(data.current) or game:_rollBubble(false)
    game.next = deserializeBubble(data.next) or game:_rollBubble(true)

    if type(data.flying) == "table" then
        local fb = deserializeBubble(data.flying.bubble)
        local fx = tonumber(data.flying.x)
        local fy = tonumber(data.flying.y)
        local fvx = tonumber(data.flying.vx)
        local fvy = tonumber(data.flying.vy)
        if fb and fx and fy and fvx and fvy and fvy > 0 then
            game.flying = { x = fx, y = fy, vx = fvx, vy = fvy, bubble = fb }
        end
    end

    return game
end
