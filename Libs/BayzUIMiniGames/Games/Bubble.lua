local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames
if not MG or MG.owner ~= ADDON_NAME then return end

local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local floor, ceil, max, min, abs, sin, cos, pi =
    math.floor, math.ceil, math.max, math.min, math.abs, math.sin, math.cos, math.pi
local format = string.format

local Game = {
    key = "bubble",
    levels = { "stage", "endless" },
    scoreBased = true,
    supportsDaily = true,
}
MG.Bubble = Game

-- ===========================================================================
-- CONSTANTS, PALETTE & LOCALIZATION
-- ===========================================================================
local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local SFX_PATH = MEDIA .. "SFX\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local DEFAULT_BOARD = {
    W = 312,
    H = 404,
    WALL = 12,
    R = 18,
    DIAM = 36,
    ROW_H = 31,
    MAX_ROWS = 12,
    DEADLINE_Y = 76,
    SHOOTER_X = 156,
    SHOOTER_Y = 34,
}

local DIM = {
    AREA_W = 460,
    AREA_H = 412,
    BOARD_X = 4,
    BOARD_Y = -4,
    HUD_X = 322,
    HUD_Y = -4,
    HUD_W = 134,
    HUD_H = 404,
    GRID_POOL = 96,
    GUIDE_DOTS = 14,
    POP_POOL = 24,
    DROP_POOL = 24,
    POPUP_POOL = 3,
    CEILING_BAR_H = 18,
    CANNON_SIZE = 72,
    LOADED_SIZE = 34,
    LED_MAX = 8,
    AIM_SPEED = 1.65,
    GRAVITY = 920,
}

local BUBBLE_RGB = {
    [1] = { 0.95, 0.27, 0.31 }, -- Ruby Red
    [2] = { 0.20, 0.66, 0.98 }, -- Sapphire Blue
    [3] = { 0.22, 0.84, 0.49 }, -- Emerald Green
    [4] = { 0.99, 0.76, 0.18 }, -- Amber Gold
    [5] = { 0.73, 0.38, 0.97 }, -- Amethyst Purple
    [6] = { 0.24, 0.91, 0.88 }, -- Aqua Cyan
}

local SPECIAL_RGB = {
    rainbow   = { 1.00, 0.92, 0.62 },
    bomb      = { 1.00, 0.56, 0.22 },
    stone     = { 0.68, 0.76, 0.85 },
    lightning = { 0.42, 0.94, 1.00 },
    ice       = { 0.74, 0.95, 1.00 },
}

local PAL = {
    ink       = { 0.04, 0.06, 0.08 },
    cardBg    = { 0.08, 0.12, 0.16 },
    cardRim   = { 0.20, 0.32, 0.40 },
    deepBg    = { 0.05, 0.08, 0.11 },
    wallBase  = { 0.13, 0.18, 0.24 },
    wallEdge  = { 0.29, 0.78, 0.91 },
    cyan      = { 0.29, 0.78, 0.91 },
    gold      = { 1.00, 0.85, 0.23 },
    amber     = { 1.00, 0.70, 0.22 },
    green     = { 0.34, 0.78, 0.59 },
    red       = { 0.94, 0.32, 0.30 },
    white     = { 1.00, 1.00, 1.00 },
    body      = { 0.93, 0.96, 0.97 },
    muted     = { 0.65, 0.73, 0.78 },
    dim       = { 0.44, 0.52, 0.60 },
}

local LOCALES = {
    koKR = {
        TITLE          = "버블 슈터",
        MODE_STAGE     = "스테이지",
        MODE_ENDLESS   = "무한 모드",
        STAGE_FMT      = "STAGE %d / %d",
        ENDLESS_FMT    = "ENDLESS W%d",
        SCORE          = "SCORE",
        BEST_SHORT     = "최고 %s",
        BEST_FMT       = "최고 점수: %s",
        NO_BEST        = "최고 기록 없음",
        NO_BEST_SHORT  = "최고 기록 없음",
        COMBO_FMT      = "x%d COMBO!",
        COMBO_READY    = "COMBO x0",
        NEXT           = "NEXT",
        SWAP_BTN       = "교체 (S)",
        CEILING        = "천장 하강",
        CTRL_TIP       = "좌클릭/Space 발사\n우클릭/S 교체",
        STAGE_CLEAR    = "STAGE %d CLEAR!",
        ALL_CLEAR      = "ALL CLEAR!",
        GAME_OVER      = "GAME OVER",
        STAGE_BONUS    = "스테이지 보너스",
        MAX_COMBO      = "최대 콤보",
        SERVER_RANK    = "서버 순위",
        RANK_FMT       = "#%d / %d명",
        UNRANKED       = "미등록",
        NEW_BEST       = "NEW BEST RECORD!",
        NEXT_STAGE     = "다음 스테이지",
        RETRY          = "다시 도전",
        PLAY_AGAIN     = "처음부터 다시",
        OVERLAY_HINT   = "Enter 키 또는 버튼으로 계속",
        DROP_FMT       = "DROP +%s!",
        DROP_CNT_FMT   = "DROP x%d!",
        GIMMICK_BASIC  = "같은 색 3개 이상을 연결해 터뜨리세요.",
        GIMMICK_ENDLESS = "버블이 바닥선에 닿기 전에 연속 콤보를 노리세요!",
    },
    enUS = {
        TITLE          = "Bubble Shooter",
        MODE_STAGE     = "Stage",
        MODE_ENDLESS   = "Endless",
        STAGE_FMT      = "STAGE %d / %d",
        ENDLESS_FMT    = "ENDLESS W%d",
        SCORE          = "SCORE",
        BEST_SHORT     = "BEST %s",
        BEST_FMT       = "Best: %s",
        NO_BEST        = "No record yet",
        NO_BEST_SHORT  = "BEST --",
        COMBO_FMT      = "x%d COMBO!",
        COMBO_READY    = "COMBO x0",
        NEXT           = "NEXT",
        SWAP_BTN       = "Swap (S)",
        CEILING        = "Ceiling",
        CTRL_TIP       = "LMB/Space Shoot\nRMB/S Swap",
        STAGE_CLEAR    = "STAGE %d CLEAR!",
        ALL_CLEAR      = "ALL CLEAR!",
        GAME_OVER      = "GAME OVER",
        STAGE_BONUS    = "Stage Bonus",
        MAX_COMBO      = "Max Combo",
        SERVER_RANK    = "Server Rank",
        RANK_FMT       = "#%d / %d",
        UNRANKED       = "Unranked",
        NEW_BEST       = "NEW BEST RECORD!",
        NEXT_STAGE     = "Next Stage",
        RETRY          = "Try Again",
        PLAY_AGAIN     = "Play Again",
        OVERLAY_HINT   = "Press Enter or click to continue",
        DROP_FMT       = "DROP +%s!",
        DROP_CNT_FMT   = "DROP x%d!",
        GIMMICK_BASIC  = "Match 3+ bubbles of the same color to pop.",
        GIMMICK_ENDLESS = "Chain combos before bubbles cross the red line!",
    },
    deDE = {
        TITLE = "Bubble Shooter", MODE_STAGE = "Stufen", MODE_ENDLESS = "Endlos",
        BEST_SHORT = "BEST %s", BEST_FMT = "Rekord: %s", NO_BEST = "Noch kein Rekord",
        SWAP_BTN = "Tausch (S)", CEILING = "Decke", CTRL_TIP = "LMB/Space Schuss\nRMB/S Tausch",
        STAGE_BONUS = "Stufenbonus", MAX_COMBO = "Max Kombo", SERVER_RANK = "Rang",
        UNRANKED = "Ohne Rang", NEXT_STAGE = "Nächste Stufe", RETRY = "Nochmal", PLAY_AGAIN = "Neu starten",
    },
    frFR = {
        TITLE = "Bubble Shooter", MODE_STAGE = "Niveaux", MODE_ENDLESS = "Infini",
        BEST_SHORT = "REC. %s", BEST_FMT = "Record : %s", NO_BEST = "Pas encore de record",
        SWAP_BTN = "Échange (S)", CEILING = "Plafond", CTRL_TIP = "CLG/Espace Tir\nCLD/S Échange",
        STAGE_BONUS = "Bonus niveau", MAX_COMBO = "Combo max", SERVER_RANK = "Rang",
        UNRANKED = "Non classé", NEXT_STAGE = "Niveau suivant", RETRY = "Réessayer", PLAY_AGAIN = "Rejouer",
    },
    esES = {
        TITLE = "Bubble Shooter", MODE_STAGE = "Fases", MODE_ENDLESS = "Infinito",
        BEST_SHORT = "RÉC. %s", BEST_FMT = "Récord: %s", NO_BEST = "Aún sin récord",
        SWAP_BTN = "Cambiar (S)", CEILING = "Techo", CTRL_TIP = "Izq/Espacio Tirar\nDer/S Cambiar",
        STAGE_BONUS = "Bono de fase", MAX_COMBO = "Combo máx.", SERVER_RANK = "Rango",
        UNRANKED = "Sin rango", NEXT_STAGE = "Siguiente fase", RETRY = "Reintentar", PLAY_AGAIN = "Jugar de nuevo",
    },
    ruRU = {
        TITLE = "Пузыри", MODE_STAGE = "Этапы", MODE_ENDLESS = "Бесконечно",
        BEST_SHORT = "РЕК. %s", BEST_FMT = "Рекорд: %s", NO_BEST = "Рекорда пока нет",
        SWAP_BTN = "Смена (S)", CEILING = "Потолок", CTRL_TIP = "ЛКМ/Space Выстрел\nПКМ/S Смена",
        STAGE_BONUS = "Бонус этапа", MAX_COMBO = "Макс. комбо", SERVER_RANK = "Ранг",
        UNRANKED = "Без ранга", NEXT_STAGE = "След. этап", RETRY = "Ещё раз", PLAY_AGAIN = "Сначала",
    },
    zhCN = {
        TITLE = "泡泡龙", MODE_STAGE = "关卡", MODE_ENDLESS = "无尽模式",
        BEST_SHORT = "最高 %s", BEST_FMT = "最高分：%s", NO_BEST = "暂无纪录",
        SWAP_BTN = "切换 (S)", CEILING = "天花板", CTRL_TIP = "左键/Space 发射\n右键/S 切换",
        STAGE_BONUS = "关卡奖励", MAX_COMBO = "最大连击", SERVER_RANK = "服务器排名",
        UNRANKED = "未上榜", NEXT_STAGE = "下一关", RETRY = "再试一次", PLAY_AGAIN = "重新开始",
    },
    zhTW = {
        TITLE = "泡泡龍", MODE_STAGE = "關卡", MODE_ENDLESS = "無盡模式",
        BEST_SHORT = "最高 %s", BEST_FMT = "最高分：%s", NO_BEST = "暫無紀錄",
        SWAP_BTN = "切換 (S)", CEILING = "天花板", CTRL_TIP = "左鍵/Space 發射\n右鍵/S 切換",
        STAGE_BONUS = "關卡獎勵", MAX_COMBO = "最大連擊", SERVER_RANK = "伺服器排名",
        UNRANKED = "未上榜", NEXT_STAGE = "下一關", RETRY = "再試一次", PLAY_AGAIN = "重新開始",
    },
}

-- ===========================================================================
-- RUNTIME STATE & OBJECT POOLS
-- ===========================================================================
local fallbackBest = { stage = 0, endless = 0 }
local ui = {}
local fx = {
    pops = {},
    drops = {},
    popups = {},
    popCursor = 1,
    dropCursor = 1,
    popupCursor = 1,
    beamTimer = 0,
    beamDur = 0.34,
    beamY = 200,
    bombTimer = 0,
    bombDur = 0.38,
    bombX = 156,
    bombY = 200,
    wallFlashL = 0,
    wallFlashR = 0,
    ceilingFlash = 0,
    shakeTimer = 0,
    shakeAmp = 0,
    recoil = 0,
    comboFlash = 0,
}

local rt = {
    game = nil,
    level = "stage",
    selected = false,
    built = false,
    boardHovered = false,
    lastMouseX = -999,
    lastMouseY = -999,
    heldLeft = false,
    heldRight = false,
    padLeft = false,
    padRight = false,
    animTime = 0,
    inDanger = false,
    gridDirty = true,
    guideDirty = true,
    lastAngle = nil,
    overlayGuard = 0,
    overlayMode = nil,
    lastNewBest = false,
    submittedScore = 0,
    paused = false,
    dailySeed = nil,
    loopRunning = false,
    driver = nil,
    combatWatcher = nil,
}

local H = {}

-- ===========================================================================
-- CORE HELPERS
-- ===========================================================================
function H.engine()
    local e = MG.BubbleEngine
    return type(e) == "table" and e or nil
end

function H.boardCfg()
    local e = H.engine()
    if e and type(e.BOARD) == "table" then
        return e.BOARD
    end
    return DEFAULT_BOARD
end

function H.clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function H.normalizeLevel(lv)
    return (lv == "endless") and "endless" or "stage"
end

function H.inCombat()
    local fn = rawget(_G, "InCombatLockdown")
    if type(fn) == "function" then
        local ok, res = pcall(fn)
        return ok and res == true
    end
    return false
end

function H.setCapture(on)
    if type(MG.SetKeyboardCapture) ~= "function" then return end
    if on and H.inCombat() then return end
    pcall(MG.SetKeyboardCapture, on and true or false)
end

function H.getLang()
    if type(MG.GetLocale) == "function" then
        local ok, lang = pcall(MG.GetLocale)
        if ok and type(lang) == "string" and lang ~= "" then
            if lang == "esMX" then return "esES" end
            return lang
        end
    end
    local fn = rawget(_G, "GetLocale")
    local loc = (type(fn) == "function" and fn()) or "enUS"
    if loc == "esMX" then loc = "esES" end
    return loc
end

function H.L(key, ...)
    local lang = H.getLang()
    local tbl = LOCALES[lang] or LOCALES.enUS
    local raw = tbl[key] or LOCALES.enUS[key] or key
    if select("#", ...) > 0 then
        local ok, out = pcall(format, raw, ...)
        if ok then return out end
    end
    return raw
end

function H.pickLoc(val, fallback)
    if type(val) == "string" and val ~= "" then
        return val
    end
    if type(val) == "table" then
        local lang = H.getLang()
        local s = val[lang] or val.enUS or val.koKR
        if type(s) == "string" and s ~= "" then
            return s
        end
    end
    return fallback or ""
end

function H.formatScore(num)
    local n = floor(max(0, tonumber(num) or 0) + 0.5)
    local s = tostring(n)
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end

function H.playSfx(name)
    if type(MG.IsMuted) == "function" and MG.IsMuted() then return end
    local path = SFX_PATH .. name .. ".ogg"
    if type(MG.PlaySFX) == "function" then
        pcall(MG.PlaySFX, path)
        return
    end
    local fn = rawget(_G, "PlaySoundFile")
    if type(fn) == "function" then
        pcall(fn, path, "SFX")
    end
end

function H.safeRotate(tex, rad)
    if tex and type(tex.SetRotation) == "function" then
        pcall(tex.SetRotation, tex, rad)
    end
end

function H.safeTexCoord(tex, l, r, t, b)
    if tex and type(tex.SetTexCoord) == "function" then
        pcall(tex.SetTexCoord, tex, l, r, t, b)
    end
end

function H.setFont(fs, size, kind)
    if not fs then return end
    local h = max(11, min(22, floor((tonumber(size) or 12) + 0.5)))
    if type(MG.StyleText) == "function" then
        MG.StyleText(fs, kind or "outline", h)
    elseif type(fs.GetFont) == "function" and type(fs.SetFont) == "function" then
        local path = fs:GetFont()
        if type(path) == "string" and path ~= "" then
            local fl = (kind == "heavy") and "THICKOUTLINE" or ((kind == "none") and "" or "OUTLINE")
            pcall(fs.SetFont, fs, path, h, fl)
        end
    end
end

function H.fitText(fs, maxW, baseH, minH, kind)
    if not fs then return end
    local sz = max(11, baseH or 12)
    local lo = max(11, minH or 11)
    H.setFont(fs, sz, kind or "outline")
    if not maxW or maxW <= 0 then return end
    local measureFn = fs.GetUnboundedStringWidth or fs.GetStringWidth
    if type(measureFn) ~= "function" then return end
    while sz > lo do
        local ok, w = pcall(measureFn, fs)
        if not ok or type(w) ~= "number" or w <= maxW then break end
        sz = sz - 1
        H.setFont(fs, sz, kind or "outline")
    end
end

function H.makeCard(parent, w, h, bg, rim)
    local f = CreateFrame("Frame", nil, parent)
    if w and h then f:SetSize(w, h) end
    local r = rim or PAL.cardRim
    local b = bg or PAL.cardBg

    local rimTex = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    rimTex:SetAllPoints(f)
    rimTex:SetColorTexture(r[1], r[2], r[3], 0.94)
    f.rim = rimTex

    local inkTex = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    inkTex:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    inkTex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    inkTex:SetColorTexture(PAL.ink[1], PAL.ink[2], PAL.ink[3], 1)

    local bgTex = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bgTex:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    bgTex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    bgTex:SetColorTexture(b[1], b[2], b[3], 0.96)
    f.bg = bgTex
    return f
end

function H.extractInputArg(a, b)
    if type(a) == "string" then return a end
    if type(b) == "string" then return b end
    return nil
end

function H.clearHeld()
    rt.heldLeft = false
    rt.heldRight = false
    rt.padLeft = false
    rt.padRight = false
end

-- ===========================================================================
-- BUBBLE TEXTURE & COLOR RESOLUTION
-- ===========================================================================
function H.bubbleTex(cell)
    if type(cell) ~= "table" then
        return MEDIA .. "Bubble_1", false
    end
    local b = type(cell.bubble) == "table" and cell.bubble or cell
    local kind = b.kind
    local isIce = (b.ice == true) or (cell.ice == true) or (kind == "ice")
    if kind == "rainbow" or kind == "bomb" or kind == "stone" or kind == "lightning" then
        return MEDIA .. "Bubble_" .. kind, isIce
    end
    local c = floor(tonumber(b.color) or 1)
    if c < 1 or c > 6 then c = 1 end
    return MEDIA .. "Bubble_" .. tostring(c), isIce
end

function H.bubbleRgb(cell, t)
    if type(cell) ~= "table" then
        return PAL.cyan[1], PAL.cyan[2], PAL.cyan[3]
    end
    local b = type(cell.bubble) == "table" and cell.bubble or cell
    local kind = b.kind
    if kind == "rainbow" then
        local ph = (t or rt.animTime or 0) * 3.8
        local r = 0.60 + 0.40 * sin(ph)
        local g = 0.60 + 0.40 * sin(ph + 2.094)
        local bl = 0.60 + 0.40 * sin(ph + 4.188)
        return r, g, bl
    end
    if kind and SPECIAL_RGB[kind] then
        local sc = SPECIAL_RGB[kind]
        return sc[1], sc[2], sc[3]
    end
    local c = floor(tonumber(b.color) or 1)
    local rgb = BUBBLE_RGB[c] or BUBBLE_RGB[1]
    return rgb[1], rgb[2], rgb[3]
end

function H.gimmickTex(kind)
    if kind == "rainbow" then
        return MEDIA .. "Bubble_rainbow", false, nil
    elseif kind == "bomb" then
        return MEDIA .. "Bubble_bomb", false, nil
    elseif kind == "stone" then
        return MEDIA .. "Bubble_stone", false, nil
    elseif kind == "lightning" then
        return MEDIA .. "Bubble_lightning", false, nil
    elseif kind == "ice" then
        return MEDIA .. "Bubble_2", true, nil
    elseif kind == "piston" then
        return MEDIA .. "BubbleCeiling", false, { 0, 0.125, 0, 1 }
    elseif kind == "color" then
        return MEDIA .. "Bubble_1", false, nil
    elseif kind == "mixed" or kind == "all" or kind == "boss" then
        return MEDIA .. "Bubble_rainbow", false, nil
    end
    return MEDIA .. "Bubble_4", false, nil
end

-- ===========================================================================
-- SCORE PERSISTENCE & RANKINGS
-- ===========================================================================
function H.getBestScore(level)
    local lv = H.normalizeLevel(level or rt.level)
    local st = (type(MG.Store) == "function") and MG.Store() or nil
    if type(st) == "table" and type(st.bubbleBest) == "table" then
        return max(0, floor(tonumber(st.bubbleBest[lv]) or 0))
    end
    return max(0, floor(tonumber(fallbackBest[lv]) or 0))
end

function H.recordBestAndRank(level, score, stage, isRunEnd)
    local sc = floor(max(0, tonumber(score) or 0) + 0.5)
    if sc <= 0 then return false end
    local lv = H.normalizeLevel(level or rt.level)
    local isNew = false
    local st = (type(MG.Store) == "function") and MG.Store() or nil
    if type(st) == "table" then
        if type(st.bubbleBest) ~= "table" then st.bubbleBest = {} end
        local prev = floor(tonumber(st.bubbleBest[lv]) or 0)
        if sc > prev then
            st.bubbleBest[lv] = sc
            isNew = true
        end
    else
        local prev = floor(tonumber(fallbackBest[lv]) or 0)
        if sc > prev then
            fallbackBest[lv] = sc
            isNew = true
        end
    end
    fallbackBest[lv] = max(fallbackBest[lv] or 0, sc)

    if (isRunEnd or isNew) and MG.Rankings and type(MG.Rankings.SubmitBubble) == "function" then
        pcall(MG.Rankings.SubmitBubble, lv, sc, max(1, floor(tonumber(stage) or 1)))
    end
    local bk, sub = Game.GetRankBoard(lv)
    if type(MG.RefreshRankings) == "function" then
        pcall(MG.RefreshRankings, bk, sub)
    end
    if MG.window and MG.window.best then
        pcall(MG.window.best.SetText, MG.window.best, Game.BestText(lv))
    end
    return isNew
end

function H.getMyRank(level)
    if not (MG.Rankings and type(MG.Rankings.GetMyRank) == "function") then
        return nil, 0
    end
    local bk = Game.GetRankBoard(level)
    local ok, r, tot = pcall(MG.Rankings.GetMyRank, bk)
    if not ok then return nil, 0 end
    if type(r) == "table" then
        return tonumber(r.rank), tonumber(r.total or r.count) or 0
    end
    return tonumber(r), tonumber(tot) or 0
end

-- ===========================================================================
-- POOLED FX SPAWNERS & ANIMATION
-- ===========================================================================
function H.resetFx()
    for i = 1, DIM.POP_POOL do
        local p = fx.pops[i]
        if p then
            p.active = false
            p.ring:Hide()
            p.glow:Hide()
        end
    end
    for i = 1, DIM.DROP_POOL do
        local d = fx.drops[i]
        if d then
            d.active = false
            d.orb:Hide()
            d.ice:Hide()
        end
    end
    for i = 1, DIM.POPUP_POOL do
        local pu = fx.popups[i]
        if pu then
            pu.active = false
            pu.fs:Hide()
        end
    end
    fx.beamTimer = 0
    fx.bombTimer = 0
    fx.wallFlashL = 0
    fx.wallFlashR = 0
    fx.ceilingFlash = 0
    fx.shakeTimer = 0
    fx.shakeAmp = 0
    fx.recoil = 0
    fx.comboFlash = 0
    if ui.beamMain then ui.beamMain:Hide() end
    if ui.beamCore then ui.beamCore:Hide() end
    if ui.bombRing then ui.bombRing:Hide() end
    if ui.bombGlow then ui.bombGlow:Hide() end
    if ui.wallFlashL then ui.wallFlashL:Hide() end
    if ui.wallFlashR then ui.wallFlashR:Hide() end
    if ui.playClip then
        ui.playClip:ClearAllPoints()
        ui.playClip:SetPoint("TOPLEFT", ui.board, "TOPLEFT", 0, 0)
        ui.playClip:SetPoint("BOTTOMRIGHT", ui.board, "BOTTOMRIGHT", 0, 0)
    end
end

function H.spawnPop(x, y, r, g, b, startSize, endSize, dur)
    local slot = fx.pops[fx.popCursor]
    fx.popCursor = (fx.popCursor % DIM.POP_POOL) + 1
    if not slot then return end
    slot.active = true
    slot.t = 0
    slot.dur = dur or 0.28
    slot.x = x or 156
    slot.y = y or 200
    slot.r, slot.g, slot.b = r or 1, g or 1, b or 1
    slot.startSize = startSize or 24
    slot.endSize = endSize or 66

    slot.ring:ClearAllPoints()
    slot.ring:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", slot.x, slot.y)
    slot.ring:SetSize(slot.startSize, slot.startSize)
    slot.ring:SetVertexColor(slot.r, slot.g, slot.b, 0.95)
    slot.ring:Show()

    slot.glow:ClearAllPoints()
    slot.glow:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", slot.x, slot.y)
    slot.glow:SetSize(slot.startSize * 1.15, slot.startSize * 1.15)
    slot.glow:SetVertexColor(slot.r, slot.g, slot.b, 0.85)
    slot.glow:Show()
end

function H.spawnDrop(cell, x, y, idx)
    local slot = fx.drops[fx.dropCursor]
    fx.dropCursor = (fx.dropCursor % DIM.DROP_POOL) + 1
    if not slot then return end
    local B = H.boardCfg()
    local tex, isIce = H.bubbleTex(cell)
    local side = ((x or (B.W * 0.5)) - (B.W * 0.5)) / max(1, B.W * 0.5)
    local spread = (((idx or 1) % 5) - 2) * 18

    slot.active = true
    slot.x = x or (B.W * 0.5)
    slot.y = y or 200
    slot.vx = side * 68 + spread
    slot.vy = 95 + (((idx or 1) * 23) % 70)
    slot.rot = 0
    slot.vrot = (slot.vx >= 0 and -1 or 1) * (2.6 + ((idx or 1) % 3) * 0.8)

    slot.orb:SetTexture(tex)
    slot.orb:SetSize(B.DIAM, B.DIAM)
    slot.orb:ClearAllPoints()
    slot.orb:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", slot.x, slot.y)
    slot.orb:SetAlpha(1)
    H.safeRotate(slot.orb, 0)
    slot.orb:Show()

    slot.hasIce = isIce
    if isIce then
        slot.ice:ClearAllPoints()
        slot.ice:SetPoint("CENTER", slot.orb, "CENTER", 0, 0)
        slot.ice:SetAlpha(0.95)
        slot.ice:Show()
    else
        slot.ice:Hide()
    end
end

function H.spawnPopup(text, x, y, r, g, b, fontSize)
    local slot = fx.popups[fx.popupCursor]
    fx.popupCursor = (fx.popupCursor % DIM.POPUP_POOL) + 1
    if not slot then return end
    local B = H.boardCfg()
    local px = H.clamp(x or (B.W * 0.5), 52, B.W - 52)
    local py = H.clamp(y or 210, 86, B.H - 28)

    slot.active = true
    slot.t = 0
    slot.dur = 0.88
    slot.x = px
    slot.y = py
    slot.r, slot.g, slot.b = r or 1, g or 0.92, b or 0.30

    H.setFont(slot.fs, fontSize or 15, "heavy")
    slot.fs:SetText(text or "")
    slot.fs:SetTextColor(slot.r, slot.g, slot.b, 1)
    slot.fs:ClearAllPoints()
    slot.fs:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", px, py)
    slot.fs:SetAlpha(1)
    slot.fs:Show()
end

function H.triggerLaserBeam(y)
    local B = H.boardCfg()
    fx.beamTimer = fx.beamDur
    fx.beamY = H.clamp(y or 200, B.DEADLINE_Y, B.H - 12)
    local innerW = B.W - B.WALL * 2
    if ui.beamMain then
        ui.beamMain:ClearAllPoints()
        ui.beamMain:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", B.W * 0.5, fx.beamY)
        ui.beamMain:SetSize(innerW, 30)
        ui.beamMain:SetVertexColor(0.55, 0.96, 1.00, 1)
        ui.beamMain:Show()
    end
    if ui.beamCore then
        ui.beamCore:ClearAllPoints()
        ui.beamCore:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", B.W * 0.5, fx.beamY)
        ui.beamCore:SetSize(innerW, 8)
        ui.beamCore:SetColorTexture(1, 1, 1, 0.95)
        ui.beamCore:Show()
    end
end

function H.triggerBombBurst(x, y)
    local B = H.boardCfg()
    fx.bombTimer = fx.bombDur
    fx.bombX = H.clamp(x or (B.W * 0.5), B.WALL, B.W - B.WALL)
    fx.bombY = H.clamp(y or 200, B.DEADLINE_Y, B.H - 12)
    fx.shakeTimer = 0.22
    fx.shakeAmp = 3.5
    if ui.bombGlow then
        ui.bombGlow:ClearAllPoints()
        ui.bombGlow:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", fx.bombX, fx.bombY)
        ui.bombGlow:SetSize(44, 44)
        ui.bombGlow:SetVertexColor(1.00, 0.62, 0.16, 1)
        ui.bombGlow:Show()
    end
    if ui.bombRing then
        ui.bombRing:ClearAllPoints()
        ui.bombRing:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", fx.bombX, fx.bombY)
        ui.bombRing:SetSize(36, 36)
        ui.bombRing:SetVertexColor(1.00, 0.80, 0.28, 1)
        ui.bombRing:Show()
    end
end

function H.stepFx(dt)
    -- 1. Pop shockwaves
    for i = 1, DIM.POP_POOL do
        local p = fx.pops[i]
        if p and p.active then
            p.t = p.t + dt
            local u = p.t / p.dur
            if u >= 1 then
                p.active = false
                p.ring:Hide()
                p.glow:Hide()
            else
                local ease = 1 - (1 - u) * (1 - u)
                local sz = p.startSize + (p.endSize - p.startSize) * ease
                local a = (1 - u) * (1 - u)
                p.ring:SetSize(sz, sz)
                p.ring:SetVertexColor(p.r, p.g, p.b, a * 0.95)
                p.glow:SetSize(sz * 0.92, sz * 0.92)
                p.glow:SetVertexColor(p.r, p.g, p.b, a * 0.68)
            end
        end
    end

    -- 2. Falling detached bubbles
    for i = 1, DIM.DROP_POOL do
        local d = fx.drops[i]
        if d and d.active then
            d.vy = d.vy - DIM.GRAVITY * dt
            d.x = d.x + d.vx * dt
            d.y = d.y + d.vy * dt
            d.rot = d.rot + d.vrot * dt
            if d.y < -24 then
                d.active = false
                d.orb:Hide()
                d.ice:Hide()
            else
                d.orb:ClearAllPoints()
                d.orb:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", d.x, d.y)
                H.safeRotate(d.orb, d.rot)
                local fade = (d.y < 24) and H.clamp((d.y + 24) / 48, 0.15, 1) or 1
                d.orb:SetAlpha(fade)
                if d.hasIce then
                    d.ice:SetAlpha(fade * 0.95)
                end
            end
        end
    end

    -- 3. Lightning row laser beam
    if fx.beamTimer > 0 then
        fx.beamTimer = max(0, fx.beamTimer - dt)
        local u = 1 - (fx.beamTimer / fx.beamDur)
        if fx.beamTimer <= 0 then
            if ui.beamMain then ui.beamMain:Hide() end
            if ui.beamCore then ui.beamCore:Hide() end
        else
            local a = (1 - u) * (1 - u)
            if ui.beamMain then
                ui.beamMain:SetHeight(max(4, 34 * (1 - u * 0.65)))
                ui.beamMain:SetVertexColor(0.55, 0.96, 1.00, a)
            end
            if ui.beamCore then
                ui.beamCore:SetHeight(max(2, 10 * (1 - u * 0.8)))
                ui.beamCore:SetColorTexture(1, 1, 1, a)
            end
        end
    end

    -- 4. Bomb blast burst
    if fx.bombTimer > 0 then
        fx.bombTimer = max(0, fx.bombTimer - dt)
        local u = 1 - (fx.bombTimer / fx.bombDur)
        if fx.bombTimer <= 0 then
            if ui.bombRing then ui.bombRing:Hide() end
            if ui.bombGlow then ui.bombGlow:Hide() end
        else
            local ease = 1 - (1 - u) * (1 - u)
            local a = (1 - u) * (1 - u)
            if ui.bombRing then
                local rsz = 36 + 114 * ease
                ui.bombRing:SetSize(rsz, rsz)
                ui.bombRing:SetVertexColor(1.00, 0.78, 0.24, a)
            end
            if ui.bombGlow then
                local gsz = 46 + 92 * ease
                ui.bombGlow:SetSize(gsz, gsz)
                ui.bombGlow:SetVertexColor(1.00, 0.48, 0.14, a * 0.92)
            end
        end
    end

    -- 5. Floating score/combo popups
    for i = 1, DIM.POPUP_POOL do
        local pu = fx.popups[i]
        if pu and pu.active then
            pu.t = pu.t + dt
            local u = pu.t / pu.dur
            if u >= 1 then
                pu.active = false
                pu.fs:Hide()
            else
                local rise = 34 * (1 - (1 - u) * (1 - u))
                local a = (u < 0.55) and 1 or H.clamp((1 - u) / 0.45, 0, 1)
                pu.fs:ClearAllPoints()
                pu.fs:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", pu.x, pu.y + rise)
                pu.fs:SetAlpha(a)
            end
        end
    end

    -- 6. Wall bounce flashes, ceiling flash, cannon recoil, micro-shake
    if fx.wallFlashL > 0 then
        fx.wallFlashL = max(0, fx.wallFlashL - dt * 3.6)
        if ui.wallFlashL then
            if fx.wallFlashL <= 0 then
                ui.wallFlashL:Hide()
            else
                ui.wallFlashL:SetAlpha(fx.wallFlashL * 0.85)
                ui.wallFlashL:Show()
            end
        end
    end
    if fx.wallFlashR > 0 then
        fx.wallFlashR = max(0, fx.wallFlashR - dt * 3.6)
        if ui.wallFlashR then
            if fx.wallFlashR <= 0 then
                ui.wallFlashR:Hide()
            else
                ui.wallFlashR:SetAlpha(fx.wallFlashR * 0.85)
                ui.wallFlashR:Show()
            end
        end
    end
    if fx.ceilingFlash > 0 then
        fx.ceilingFlash = max(0, fx.ceilingFlash - dt * 3.0)
    end
    if fx.recoil > 0 then
        fx.recoil = max(0, fx.recoil - dt * 8.5)
    end
    if fx.comboFlash > 0 then
        fx.comboFlash = max(0, fx.comboFlash - dt * 2.5)
    end
    if fx.shakeTimer > 0 then
        fx.shakeTimer = max(0, fx.shakeTimer - dt)
        if ui.playClip then
            ui.playClip:ClearAllPoints()
            if fx.shakeTimer <= 0 then
                ui.playClip:SetPoint("TOPLEFT", ui.board, "TOPLEFT", 0, 0)
                ui.playClip:SetPoint("BOTTOMRIGHT", ui.board, "BOTTOMRIGHT", 0, 0)
            else
                local mag = fx.shakeAmp * (fx.shakeTimer / 0.22)
                local sx = floor(sin(rt.animTime * 72) * mag + 0.5)
                local sy = floor(cos(rt.animTime * 89) * mag + 0.5)
                ui.playClip:SetPoint("TOPLEFT", ui.board, "TOPLEFT", sx, sy)
                ui.playClip:SetPoint("BOTTOMRIGHT", ui.board, "BOTTOMRIGHT", sx, sy)
            end
        end
    end
end

-- ===========================================================================
-- BOARD & HUD RENDERING
-- ===========================================================================
function H.updateCeiling()
    local g = rt.game
    if not (g and ui.ceilingBar) then return end
    local B = H.boardCfg()
    local off = max(0, tonumber(g.ceilingOffsetPx) or 0)
    local bottomY = H.clamp(B.H - 4 - off, B.DEADLINE_Y + 8, B.H)
    local availAbove = max(0, B.H - bottomY)
    local barH = min(DIM.CEILING_BAR_H, availAbove)

    if barH > 0 then
        ui.ceilingBar:ClearAllPoints()
        ui.ceilingBar:SetPoint("BOTTOMLEFT", ui.playClip, "BOTTOMLEFT", B.WALL, bottomY)
        ui.ceilingBar:SetSize(B.W - B.WALL * 2, barH)
        H.safeTexCoord(ui.ceilingBar, 0, 1, 1 - (barH / DIM.CEILING_BAR_H), 1)
        ui.ceilingBar:Show()
    else
        ui.ceilingBar:Hide()
    end

    local housingH = max(0, availAbove - barH)
    if housingH > 0 then
        ui.ceilingHousing:ClearAllPoints()
        ui.ceilingHousing:SetPoint("TOPLEFT", ui.playClip, "TOPLEFT", B.WALL, 0)
        ui.ceilingHousing:SetSize(B.W - B.WALL * 2, housingH)
        ui.ceilingHousing:Show()
        ui.pistonShaftL:SetHeight(housingH)
        ui.pistonShaftR:SetHeight(housingH)
        ui.pistonShaftL:Show()
        ui.pistonShaftR:Show()
    else
        ui.ceilingHousing:Hide()
        ui.pistonShaftL:Hide()
        ui.pistonShaftR:Hide()
    end

    local warn = (g.status == "playing") and ((tonumber(g.shotsUntilDrop) or 99) <= 1)
    if warn or fx.ceilingFlash > 0 then
        local pulse = warn and (0.32 + 0.38 * (0.5 + 0.5 * sin(rt.animTime * 9.5))) or 0
        local flash = fx.ceilingFlash * 0.55
        ui.ceilingWarn:ClearAllPoints()
        ui.ceilingWarn:SetAllPoints(ui.ceilingBar)
        if warn then
            ui.ceilingWarn:SetColorTexture(1.00, 0.30, 0.16, max(pulse, flash))
        else
            ui.ceilingWarn:SetColorTexture(1.00, 0.78, 0.24, flash)
        end
        ui.ceilingWarn:SetShown(barH > 0)
    else
        ui.ceilingWarn:Hide()
    end
end

function H.renderGrid()
    local g = rt.game
    if not (g and ui.gridPool) then return end
    local B = H.boardCfg()
    local grid = g.grid
    local maxRows = B.MAX_ROWS or 12
    local used = 0
    local lowestY = B.H

    if type(grid) == "table" then
        for r = 1, maxRows do
            local row = grid[r]
            if type(row) == "table" then
                local cols = (type(g.RowCols) == "function") and g:RowCols(r) or 8
                for c = 1, cols do
                    local cell = row[c]
                    if type(cell) == "table" and used < DIM.GRID_POOL then
                        used = used + 1
                        local slot = ui.gridPool[used]
                        local x, y = g:GridToXY(r, c)
                        local tex, isIce = H.bubbleTex(cell)
                        slot.orb:SetTexture(tex)
                        slot.orb:SetSize(B.DIAM, B.DIAM)
                        slot.orb:ClearAllPoints()
                        slot.orb:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", x, y)
                        slot.orb:Show()
                        if isIce then
                            slot.ice:ClearAllPoints()
                            slot.ice:SetPoint("CENTER", slot.orb, "CENTER", 0, 0)
                            slot.ice:Show()
                        else
                            slot.ice:Hide()
                        end
                        if y < lowestY then lowestY = y end
                    end
                end
            end
        end
    end

    for i = used + 1, DIM.GRID_POOL do
        local slot = ui.gridPool[i]
        slot.orb:Hide()
        slot.ice:Hide()
    end

    rt.inDanger = (lowestY <= (B.DEADLINE_Y + B.ROW_H + 4)) and (g.status == "playing")
    H.updateCeiling()
    rt.gridDirty = false
end

function H.renderCannonAndGuide()
    local g = rt.game
    if not (g and ui.cannonTex) then return end
    local B = H.boardCfg()
    local ang = tonumber(g.angle) or 0

    local rec = fx.recoil * 4.5
    local cx = B.SHOOTER_X - sin(ang) * rec
    local cy = B.SHOOTER_Y - cos(ang) * rec

    ui.cannonTex:ClearAllPoints()
    ui.cannonTex:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", cx, cy)
    H.safeRotate(ui.cannonTex, -ang)

    if g.current then
        local tex, isIce = H.bubbleTex(g.current)
        ui.loadedOrb:SetTexture(tex)
        ui.loadedOrb:ClearAllPoints()
        ui.loadedOrb:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", cx, cy)
        ui.loadedOrb:SetAlpha(g.flying and 0.42 or 1)
        ui.loadedOrb:Show()
        if isIce then
            ui.loadedIce:ClearAllPoints()
            ui.loadedIce:SetPoint("CENTER", ui.loadedOrb, "CENTER", 0, 0)
            ui.loadedIce:SetAlpha(g.flying and 0.40 or 0.95)
            ui.loadedIce:Show()
        else
            ui.loadedIce:Hide()
        end
    else
        ui.loadedOrb:Hide()
        ui.loadedIce:Hide()
    end

    local showGuide = (g.status == "playing") and (not g.flying) and (type(g.ComputeGuide) == "function")
    if showGuide then
        local ok, dots, hitArg1, hitArg2 = pcall(g.ComputeGuide, g, DIM.GUIDE_DOTS)
        local hitX, hitY, snapX, snapY
        if type(hitArg1) == "table" then
            hitX, hitY = tonumber(hitArg1.hitX), tonumber(hitArg1.hitY)
            snapX, snapY = tonumber(hitArg1.snapX), tonumber(hitArg1.snapY)
        else
            hitX, hitY = tonumber(hitArg1), tonumber(hitArg2)
        end
        local cr, cg, cb = H.bubbleRgb(g.current, rt.animTime)
        if ok and type(dots) == "table" then
            for i = 1, DIM.GUIDE_DOTS do
                local dotTex = ui.guideDots[i]
                local pt = dots[i]
                local dx = type(pt) == "table" and (pt.x or pt[1]) or nil
                local dy = type(pt) == "table" and (pt.y or pt[2]) or nil
                if dx and dy then
                    local frac = (i - 1) / max(1, DIM.GUIDE_DOTS - 1)
                    local sz = 10 - frac * 3.5
                    local alpha = 0.94 - frac * 0.44
                    dotTex._baseAlpha = alpha
                    dotTex:ClearAllPoints()
                    dotTex:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", dx, dy)
                    dotTex:SetSize(sz, sz)
                    dotTex:SetVertexColor(cr, cg, cb, alpha)
                    dotTex:Show()
                else
                    dotTex:Hide()
                end
            end
        else
            for i = 1, DIM.GUIDE_DOTS do ui.guideDots[i]:Hide() end
        end
        if ok and hitX and hitY then
            ui.targetReticle:ClearAllPoints()
            ui.targetReticle:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", hitX, hitY)
            ui.targetReticle:SetVertexColor(cr, cg, cb, 0.72)
            ui.targetReticle:Show()
        else
            ui.targetReticle:Hide()
        end
        if ok and snapX and snapY and ui.snapGhost and g.current then
            local gTex = H.bubbleTex(g.current)
            ui.snapGhost:SetTexture(gTex)
            ui.snapGhost:ClearAllPoints()
            ui.snapGhost:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", snapX, snapY)
            ui.snapGhost:SetAlpha(0.36)
            ui.snapGhost:Show()
            if ui.snapGhostRing then
                ui.snapGhostRing:ClearAllPoints()
                ui.snapGhostRing:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", snapX, snapY)
                ui.snapGhostRing:SetVertexColor(cr, cg, cb, 0.62)
                ui.snapGhostRing:Show()
            end
        else
            if ui.snapGhost then ui.snapGhost:Hide() end
            if ui.snapGhostRing then ui.snapGhostRing:Hide() end
        end
    else
        for i = 1, DIM.GUIDE_DOTS do ui.guideDots[i]:Hide() end
        ui.targetReticle:Hide()
        if ui.snapGhost then ui.snapGhost:Hide() end
        if ui.snapGhostRing then ui.snapGhostRing:Hide() end
    end

    rt.lastAngle = ang
    rt.guideDirty = false
end

function H.tintGuideDots()
    local g = rt.game
    if not (g and g.current and g.status == "playing" and not g.flying) then return end
    local cr, cg, cb = H.bubbleRgb(g.current, rt.animTime)
    for i = 1, DIM.GUIDE_DOTS do
        local dotTex = ui.guideDots[i]
        if dotTex and dotTex:IsShown() then
            dotTex:SetVertexColor(cr, cg, cb, dotTex._baseAlpha or 0.72)
        end
    end
    if ui.targetReticle and ui.targetReticle:IsShown() then
        ui.targetReticle:SetVertexColor(cr, cg, cb, 0.72)
    end
    if ui.snapGhostRing and ui.snapGhostRing:IsShown() then
        ui.snapGhostRing:SetVertexColor(cr, cg, cb, 0.62)
    end
end

function H.renderFlying()
    local g = rt.game
    if not ui.flyingOrb then return end
    local fl = g and g.flying or nil
    if type(fl) == "table" and tonumber(fl.x) and tonumber(fl.y) then
        local b = fl.bubble or fl
        local tex, isIce = H.bubbleTex(b)
        local cr, cg, cb = H.bubbleRgb(b, rt.animTime)
        ui.flyingGlow:ClearAllPoints()
        ui.flyingGlow:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", fl.x, fl.y)
        ui.flyingGlow:SetVertexColor(cr, cg, cb, 0.42)
        ui.flyingGlow:Show()

        ui.flyingOrb:SetTexture(tex)
        ui.flyingOrb:ClearAllPoints()
        ui.flyingOrb:SetPoint("CENTER", ui.playClip, "BOTTOMLEFT", fl.x, fl.y)
        ui.flyingOrb:Show()
        if isIce then
            ui.flyingIce:ClearAllPoints()
            ui.flyingIce:SetPoint("CENTER", ui.flyingOrb, "CENTER", 0, 0)
            ui.flyingIce:Show()
        else
            ui.flyingIce:Hide()
        end
    else
        ui.flyingGlow:Hide()
        ui.flyingOrb:Hide()
        ui.flyingIce:Hide()
    end
end

function H.updatePulseVisuals()
    local g = rt.game
    -- Danger deadline laser pulse
    if ui.dangerDashes then
        local dangerAlpha
        if rt.inDanger then
            dangerAlpha = 0.55 + 0.45 * (0.5 + 0.5 * sin(rt.animTime * 11))
            ui.dangerGlow:SetColorTexture(1.00, 0.16, 0.16, dangerAlpha * 0.36)
            ui.dangerGlow:SetHeight(10)
        else
            dangerAlpha = 0.38
            ui.dangerGlow:SetColorTexture(0.95, 0.22, 0.24, 0.10)
            ui.dangerGlow:SetHeight(4)
        end
        for i = 1, #ui.dangerDashes do
            ui.dangerDashes[i]:SetColorTexture(1.00, 0.26, 0.28, dangerAlpha)
        end
    end

    -- Ceiling warning pulse + LED warning pulse
    if g then
        H.updateCeiling()
        if ui.ledCores and g.status == "playing" and (tonumber(g.shotsUntilDrop) or 99) <= 1 then
            local p = 0.55 + 0.45 * (0.5 + 0.5 * sin(rt.animTime * 10))
            if ui.ledCores[1] and ui.ledCores[1]:IsShown() then
                ui.ledCores[1]:SetColorTexture(1.00, 0.24, 0.22, p)
            end
        end
        -- Rainbow aim guide continuous hue shimmer (tint only — no raycast recompute!)
        if g.current and g.current.kind == "rainbow" and not g.flying and g.status == "playing" then
            H.tintGuideDots()
        end
    end
end

function H.refreshHud()
    local g = rt.game
    if not (g and ui.hud) then return end
    local e = H.engine()
    local totalStages = (e and type(e.STAGES) == "table" and #e.STAGES > 0) and #e.STAGES or 12
    local stageIdx = max(1, floor(tonumber(g.stage) or 1))
    local info = g.stageInfo or (e and type(e.STAGES) == "table" and e.STAGES[stageIdx]) or nil

    -- Card 1: Stage & Gimmick
    local gKind, gDesc
    if g.mode == "endless" then
        ui.stageBadge:SetText(H.L("ENDLESS_FMT", stageIdx))
        ui.stageBadge:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
        local title = info and H.pickLoc(info.title, H.L("MODE_ENDLESS")) or H.L("MODE_ENDLESS")
        ui.stageTitle:SetText(title)
        H.fitText(ui.stageTitle, 120, 12, 11, "outline")
        gKind = info and info.gimmickKind or "piston"
        gDesc = info and H.pickLoc(info.gimmick, H.L("GIMMICK_ENDLESS")) or H.L("GIMMICK_ENDLESS")
    else
        ui.stageBadge:SetText(H.L("STAGE_FMT", stageIdx, totalStages))
        ui.stageBadge:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
        local title = info and H.pickLoc(info.title, "Stage " .. stageIdx) or ("Stage " .. stageIdx)
        ui.stageTitle:SetText(title)
        H.fitText(ui.stageTitle, 120, 12, 11, "outline")
        gKind = info and info.gimmickKind or "color"
        gDesc = info and H.pickLoc(info.gimmick, H.L("GIMMICK_BASIC")) or H.L("GIMMICK_BASIC")
    end
    local gTex, gIce, gCrop = H.gimmickTex(gKind)
    ui.gimmickIcon:SetTexture(gTex)
    if gCrop then
        H.safeTexCoord(ui.gimmickIcon, gCrop[1], gCrop[2], gCrop[3], gCrop[4])
    else
        H.safeTexCoord(ui.gimmickIcon, 0, 1, 0, 1)
    end
    ui.gimmickIce:SetShown(gIce)
    ui.gimmickDesc:SetText(gDesc)

    -- Card 2: Score & Combo
    ui.scoreLabel:SetText(H.L("SCORE"))
    ui.scoreValue:SetText(H.formatScore(g.score or 0))
    H.fitText(ui.scoreValue, 122, 18, 13, "heavy")

    local combo = floor(tonumber(g.combo) or 0)
    if combo >= 2 then
        ui.comboBadge:SetText(H.L("COMBO_FMT", combo))
        if combo >= 5 then
            ui.comboBadge:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
            ui.comboBg:SetColorTexture(0.32, 0.24, 0.08, 0.92)
        else
            ui.comboBadge:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
            ui.comboBg:SetColorTexture(0.08, 0.24, 0.34, 0.90)
        end
    else
        ui.comboBadge:SetText(H.L("COMBO_READY"))
        ui.comboBadge:SetTextColor(PAL.dim[1], PAL.dim[2], PAL.dim[3])
        ui.comboBg:SetColorTexture(0.07, 0.10, 0.14, 0.72)
    end

    local best = max(H.getBestScore(rt.level), floor(tonumber(g.score) or 0))
    if best > 0 then
        ui.bestHudText:SetText(H.L("BEST_SHORT", H.formatScore(best)))
        ui.bestHudText:SetTextColor(PAL.muted[1], PAL.muted[2], PAL.muted[3])
    else
        ui.bestHudText:SetText(H.L("NO_BEST_SHORT"))
        ui.bestHudText:SetTextColor(PAL.dim[1], PAL.dim[2], PAL.dim[3])
    end
    H.fitText(ui.bestHudText, 122, 12, 11, "outline")

    -- Card 3: NEXT & SWAP
    ui.nextLabel:SetText(H.L("NEXT"))
    ui.swapBtn:SetLabel(H.L("SWAP_BTN"))
    if g.next then
        local nTex, nIce = H.bubbleTex(g.next)
        local nr, ng, nb = H.bubbleRgb(g.next, rt.animTime)
        ui.nextOrb:SetTexture(nTex)
        ui.nextOrb:Show()
        ui.nextIce:SetShown(nIce)
        ui.nextGlow:SetVertexColor(nr, ng, nb, 0.52)
        ui.nextGlow:Show()
    else
        ui.nextOrb:Hide()
        ui.nextIce:Hide()
        ui.nextGlow:Hide()
    end

    -- Card 4: Ceiling Drop Counter
    local dropEvery = max(1, floor(tonumber(g.dropEvery) or 6))
    local left = max(0, floor(tonumber(g.shotsUntilDrop) or 0))
    local pipCount = min(DIM.LED_MAX, dropEvery)
    local litCount = min(pipCount, left)
    ui.dropLabel:SetText(H.L("CEILING"))
    ui.dropCount:SetText(tostring(left))
    if left <= 1 then
        ui.dropCount:SetTextColor(PAL.red[1], PAL.red[2], PAL.red[3])
    elseif left == 2 then
        ui.dropCount:SetTextColor(PAL.amber[1], PAL.amber[2], PAL.amber[3])
    else
        ui.dropCount:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
    end

    local pipW, pipH, pipGap = 12, 14, 3
    local rowW = pipCount * pipW + (pipCount - 1) * pipGap
    local startX = floor((DIM.HUD_W - rowW) * 0.5)
    for i = 1, DIM.LED_MAX do
        local sock = ui.ledSockets[i]
        local core = ui.ledCores[i]
        if i <= pipCount then
            sock:ClearAllPoints()
            sock:SetPoint("TOPLEFT", ui.dropCard, "TOPLEFT", startX + (i - 1) * (pipW + pipGap), -28)
            sock:SetSize(pipW, pipH)
            sock:Show()
            core:Show()
            if i <= litCount then
                if left <= 1 then
                    core:SetColorTexture(PAL.red[1], PAL.red[2], PAL.red[3], 1)
                elseif left == 2 then
                    core:SetColorTexture(PAL.amber[1], PAL.amber[2], PAL.amber[3], 1)
                else
                    core:SetColorTexture(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.96)
                end
            else
                core:SetColorTexture(0.14, 0.19, 0.25, 0.55)
            end
        else
            sock:Hide()
            core:Hide()
        end
    end

    -- Card 5: Controls Tip
    ui.tipText:SetText(H.L("CTRL_TIP"))

    -- Update bottom window status immediately
    if type(MG.SetStatus) == "function" then
        MG.SetStatus(Game.Status())
    end
end

-- ===========================================================================
-- RESULT OVERLAY (STAGE CLEAR / ALL CLEAR / GAME OVER)
-- ===========================================================================
function H.isOverlayShown()
    if ui.overlay and ui.overlay:IsShown() then return true end
    if rt.overlayMode ~= nil and type(MG.IsClearPopupShown) == "function" and MG.IsClearPopupShown() then
        return true
    end
    return false
end

function H.hideOverlay()
    rt.overlayMode = nil
    rt.overlayGuard = 0
    if ui.overlay then ui.overlay:Hide() end
    if type(MG.HideClearPopup) == "function" then
        pcall(MG.HideClearPopup)
    end
end

function H.showOverlay(mode, stageBonus, isNewBest, fromLoad)
    local g = rt.game
    if not (g and ui.overlay) then return end
    local e = H.engine()
    local stageIdx = max(1, floor(tonumber(g.stage) or 1))
    local maxStages = (e and type(e.STAGES) == "table" and #e.STAGES > 0) and #e.STAGES or 12
    local info = g.stageInfo or (e and type(e.STAGES) == "table" and e.STAGES[stageIdx]) or nil
    local titleStr = info and H.pickLoc(info.title, "") or ""

    rt.overlayMode = mode
    rt.overlayGuard = 0.30
    rt.lastNewBest = isNewBest and true or false

    local useShared = (not fromLoad)
        and type(MG.ShowClearPopup) == "function"
        and (mode == "stageClear" or mode == "allClear" or (mode == "gameOver" and g.mode == "endless"))

    if useShared then
        ui.overlay:Hide()
        local T = MG.T
        local bonus = floor(tonumber(stageBonus or g.stageBonus) or 0)
        local maxCombo = floor(tonumber(g.maxCombo) or 0)
        local scoreNum = floor(max(0, tonumber(g.score) or 0) + 0.5)
        local bestNum = max(H.getBestScore(rt.level), scoreNum)
        local bk = select(1, Game.GetRankBoard(rt.level))
        local isDaily = type(MG.IsDailyMode) == "function" and MG.IsDailyMode("bubble") or false
        local popupOpts

        if mode == "stageClear" then
            local stageSub = (titleStr ~= "")
                and format("%s · %d/%d · %s", T("bubble"), stageIdx, maxStages, titleStr)
                or format("%s · %s %d/%d", T("bubble"), T("stage"), stageIdx, maxStages)
            popupOpts = {
                gameKey = "bubble",
                level = rt.level,
                title = H.L("STAGE_CLEAR", stageIdx),
                subtitle = stageSub,
                isNewBest = isNewBest and true or false,
                isDaily = isDaily,
                accent = isNewBest and "gold" or "green",
                metricLabel = T("clearScoreLbl"),
                metricValue = H.formatScore(scoreNum) .. (bonus > 0 and (" (+" .. H.formatScore(bonus) .. ")") or ""),
                bestLabel = T("clearBestLbl"),
                bestValue = H.formatScore(bestNum),
                rankBoard = bk,
                primaryLabel = H.L("NEXT_STAGE"),
                primaryTone = "green",
                onPrimary = H.onOverlayConfirm,
                secondaryLabel = T("clearNewGame"),
                secondaryTone = "blue",
                onSecondary = function()
                    if type(MG.NewGame) == "function" then
                        MG.NewGame(false)
                    else
                        Game.Start(rt.level, nil)
                    end
                end,
                showNextDiff = false,
                dismissLabel = T("clearViewBoard"),
                onDismiss = function() rt.overlayMode = nil end,
            }
        elseif mode == "allClear" then
            local metric = H.formatScore(scoreNum)
            if maxCombo >= 2 then
                metric = metric .. " · " .. format(T("clearComboFmt"), maxCombo)
            end
            popupOpts = {
                gameKey = "bubble",
                level = rt.level,
                title = T("clearAllTitle"),
                subtitle = format("%s · %s %d/%d", T("bubble"), T("stage"), stageIdx, maxStages),
                isNewBest = isNewBest and true or false,
                isDaily = isDaily,
                accent = "gold",
                metricLabel = T("clearScoreLbl"),
                metricValue = metric,
                bestLabel = T("clearBestLbl"),
                bestValue = H.formatScore(bestNum),
                rankBoard = bk,
                primaryLabel = T("clearNewGame"),
                primaryTone = "green",
                showNextDiff = true,
                dismissLabel = T("clearViewBoard"),
                onDismiss = function() rt.overlayMode = nil end,
            }
        else
            local metric = H.formatScore(scoreNum)
            if maxCombo >= 2 then
                metric = metric .. " · " .. format(T("clearComboFmt"), maxCombo)
            end
            popupOpts = {
                gameKey = "bubble",
                level = rt.level,
                title = T("clearFinishTitle"),
                subtitle = T("bubble") .. " · " .. H.L("ENDLESS_FMT", stageIdx),
                isResult = true,
                isNewBest = isNewBest and true or false,
                isDaily = isDaily,
                accent = isNewBest and "gold" or "cyan",
                metricLabel = T("clearScoreLbl"),
                metricValue = metric,
                bestLabel = T("clearBestLbl"),
                bestValue = bestNum > 0 and H.formatScore(bestNum) or T("noBest"),
                rankBoard = bk,
                primaryLabel = T("clearNewGame"),
                primaryTone = "green",
                showNextDiff = false,
                dismissLabel = T("clearViewBoard"),
                onDismiss = function() rt.overlayMode = nil end,
            }
        end
        pcall(MG.ShowClearPopup, popupOpts)
        return
    end

    if (not fromLoad) and type(MG.HideClearPopup) == "function" then
        pcall(MG.HideClearPopup)
    end

    local accent = PAL.cyan
    if mode == "allClear" then
        accent = PAL.gold
        ui.ovTitle:SetText(H.L("ALL_CLEAR"))
        ui.ovBtn:SetTone("gold")
        ui.ovBtn:SetLabel(H.L("PLAY_AGAIN"))
    elseif mode == "stageClear" then
        accent = PAL.green
        ui.ovTitle:SetText(H.L("STAGE_CLEAR", stageIdx))
        ui.ovBtn:SetTone("green")
        ui.ovBtn:SetLabel(H.L("NEXT_STAGE"))
    else
        accent = PAL.red
        ui.ovTitle:SetText(H.L("GAME_OVER"))
        ui.ovBtn:SetTone("cyan")
        ui.ovBtn:SetLabel(H.L("RETRY"))
    end

    ui.ovCard.rim:SetColorTexture(accent[1], accent[2], accent[3], 0.98)
    ui.ovStripe:SetColorTexture(accent[1], accent[2], accent[3], 1)
    ui.ovTitle:SetTextColor(accent[1], accent[2], accent[3])
    H.fitText(ui.ovTitle, 252, 20, 14, "heavy")

    if g.mode == "endless" then
        ui.ovSub:SetText(H.L("ENDLESS_FMT", stageIdx) .. (titleStr ~= "" and (" · " .. titleStr) or ""))
    else
        ui.ovSub:SetText(titleStr ~= "" and titleStr or ("Stage " .. stageIdx))
    end
    H.fitText(ui.ovSub, 252, 13, 11, "outline")

    ui.ovScoreLbl:SetText(H.L("SCORE"))
    ui.ovScoreVal:SetText(H.formatScore(g.score or 0))
    H.fitText(ui.ovScoreVal, 150, 16, 12, "heavy")

    local bonus = floor(tonumber(stageBonus or g.stageBonus) or 0)
    if mode == "stageClear" or mode == "allClear" then
        ui.ovExtraLbl:SetText(H.L("STAGE_BONUS"))
        ui.ovExtraVal:SetText("+" .. H.formatScore(bonus))
        ui.ovExtraVal:SetTextColor(PAL.green[1], PAL.green[2], PAL.green[3])
    else
        ui.ovExtraLbl:SetText(H.L("MAX_COMBO"))
        ui.ovExtraVal:SetText("x" .. tostring(floor(tonumber(g.maxCombo) or 0)))
        ui.ovExtraVal:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
    end

    ui.ovRankLbl:SetText(H.L("SERVER_RANK"))
    local rank, total = H.getMyRank(rt.level)
    if rank and rank > 0 then
        ui.ovRankVal:SetText(H.L("RANK_FMT", rank, max(rank, total or rank)))
        ui.ovRankVal:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
    else
        ui.ovRankVal:SetText(H.L("UNRANKED"))
        ui.ovRankVal:SetTextColor(PAL.muted[1], PAL.muted[2], PAL.muted[3])
    end

    if isNewBest then
        ui.ovBestTag:SetText(H.L("NEW_BEST"))
        ui.ovBestTag:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
    else
        local best = H.getBestScore(rt.level)
        ui.ovBestTag:SetText(best > 0 and H.L("BEST_FMT", H.formatScore(best)) or H.L("NO_BEST"))
        ui.ovBestTag:SetTextColor(PAL.muted[1], PAL.muted[2], PAL.muted[3])
    end
    H.fitText(ui.ovBestTag, 248, 12, 11, "heavy")
    ui.ovHint:SetText(H.L("OVERLAY_HINT"))

    ui.overlay:Show()
end

function H.onOverlayConfirm()
    local g = rt.game
    if not g then return end
    H.playSfx("select")
    rt.paused = false
    if rt.overlayMode == "stageClear" and type(g.NextStage) == "function" then
        g:NextStage()
        H.hideOverlay()
        H.resetFx()
        rt.gridDirty = true
        rt.guideDirty = true
        H.renderGrid()
        H.renderCannonAndGuide()
        H.renderFlying()
        H.refreshHud()
        H.wakeLoop()
    else
        if type(MG.NewGame) == "function" then
            MG.NewGame(false)
        else
            Game.Start(rt.level, rt.dailySeed)
        end
    end
end

-- ===========================================================================
-- GAMEPLAY ACTIONS & ENGINE EVENT PROCESSING
-- ===========================================================================
function H.doShoot()
    local g = rt.game
    if not g or g.status ~= "playing" or g.flying then return false end
    if H.isOverlayShown() then return false end
    if type(g.Shoot) ~= "function" then return false end
    rt.paused = false
    local ok, fired = pcall(g.Shoot, g)
    if ok and (fired or g.flying) then
        if type(MG.StartClock) == "function" then
            pcall(MG.StartClock)
        end
        fx.recoil = 1.0
        H.playSfx("bubble_shoot")
        rt.guideDirty = true
        H.renderCannonAndGuide()
        H.renderFlying()
        H.refreshHud()
        H.wakeLoop()
        return true
    end
    return false
end

function H.doSwap()
    local g = rt.game
    if not g or g.status ~= "playing" then return false end
    if H.isOverlayShown() then return false end
    if type(g.Swap) ~= "function" then return false end
    rt.paused = false
    local ok, swapped = pcall(g.Swap, g)
    if ok and swapped ~= false then
        H.playSfx("select")
        rt.guideDirty = true
        H.renderCannonAndGuide()
        H.refreshHud()
        H.wakeLoop()
        return true
    end
    return false
end

function H.resolveCellXY(g, item)
    if type(item) ~= "table" then return 156, 200 end
    if tonumber(item.x) and tonumber(item.y) then
        return item.x, item.y
    end
    if g and tonumber(item.r) and tonumber(item.c) and type(g.GridToXY) == "function" then
        return g:GridToXY(item.r, item.c)
    end
    return 156, 200
end

function H.processEvents(events)
    if type(events) ~= "table" or #events == 0 then return end
    local g = rt.game
    local B = H.boardCfg()
    local sfxPriority = 0 -- 1=bounce/snap, 2=pop, 3=bomb/lightning, 4=clear/fail
    local sfxName = nil
    local function wantSfx(prio, name)
        if prio > sfxPriority then
            sfxPriority = prio
            sfxName = name
        end
    end

    local popSumX, popSumY, popCnt = 0, 0, 0
    local dropSumX, dropSumY, dropCnt = 0, 0, 0

    for i = 1, #events do
        local ev = events[i]
        if type(ev) == "table" then
            local et = ev.type or ev.kind
            if et == "bounce" then
                wantSfx(1, "bubble_bounce")
                local side = ev.side
                local bx = tonumber(ev.x) or (g and g.flying and tonumber(g.flying.x))
                if side == "left" or (side == nil and bx and bx < B.W * 0.5) then
                    fx.wallFlashL = 1.0
                elseif side == "right" or (side == nil and bx and bx >= B.W * 0.5) then
                    fx.wallFlashR = 1.0
                else
                    fx.wallFlashL = 0.85
                    fx.wallFlashR = 0.85
                end
            elseif et == "snap" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(1, "select")
            elseif et == "bomb" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(3, "bubble_bomb")
                local bx, by = H.resolveCellXY(g, ev)
                H.triggerBombBurst(bx, by)
                popSumX, popSumY, popCnt = popSumX + bx, popSumY + by, popCnt + 1
                if type(ev.cells) == "table" then
                    for j = 1, #ev.cells do
                        local c = ev.cells[j]
                        local cx, cy = H.resolveCellXY(g, c)
                        H.spawnPop(cx, cy, 1.00, 0.58, 0.20, 26, 72, 0.30)
                    end
                end
            elseif et == "lightning" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(3, "bubble_bomb")
                local ly = tonumber(ev.y)
                if not ly and tonumber(ev.row) and g and type(g.GridToXY) == "function" then
                    local _, gy = g:GridToXY(ev.row, 1)
                    ly = gy
                end
                H.triggerLaserBeam(ly or 200)
                popSumX, popSumY, popCnt = popSumX + B.W * 0.5, popSumY + (ly or 200), popCnt + 1
                if type(ev.cells) == "table" then
                    for j = 1, #ev.cells do
                        local c = ev.cells[j]
                        local cx, cy = H.resolveCellXY(g, c)
                        H.spawnPop(cx, cy, 0.45, 0.94, 1.00, 24, 68, 0.28)
                    end
                end
            elseif et == "pop" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(2, "bubble_pop")
                if type(ev.cells) == "table" then
                    for j = 1, #ev.cells do
                        local c = ev.cells[j]
                        local cx, cy = H.resolveCellXY(g, c)
                        local cr, cg, cb = H.bubbleRgb(c, rt.animTime)
                        H.spawnPop(cx, cy, cr, cg, cb, 24, 66, 0.28)
                        popSumX, popSumY, popCnt = popSumX + cx, popSumY + cy, popCnt + 1
                    end
                end
            elseif et == "thaw" then
                rt.gridDirty = true
                wantSfx(1, "bubble_bounce")
                local tx, ty = H.resolveCellXY(g, ev)
                H.spawnPop(tx, ty, 0.74, 0.96, 1.00, 26, 60, 0.25)
            elseif et == "drop" then
                rt.gridDirty = true
                if type(ev.cells) == "table" then
                    for j = 1, #ev.cells do
                        local c = ev.cells[j]
                        local dx, dy = H.resolveCellXY(g, c)
                        H.spawnDrop(c, dx, dy, j)
                        dropSumX, dropSumY, dropCnt = dropSumX + dx, dropSumY + dy, dropCnt + 1
                    end
                end
            elseif et == "score" then
                local pts = floor(tonumber(ev.points) or 0)
                local combo = floor(tonumber(ev.combo) or 0)
                local popped = floor(tonumber(ev.popped) or 0)
                local dropped = floor(tonumber(ev.dropped) or 0)
                local px = (popCnt > 0) and (popSumX / popCnt) or (B.W * 0.5)
                local py = (popCnt > 0) and (popSumY / popCnt) or 220

                if pts > 0 then
                    H.spawnPopup("+" .. H.formatScore(pts), px, py + 4, 1.00, 0.92, 0.34, 16)
                end
                if combo >= 2 then
                    fx.comboFlash = 1.0
                    H.spawnPopup(H.L("COMBO_FMT", combo), px, py + 26, 0.34, 0.94, 1.00, 15)
                end
                if dropped > 0 then
                    local dx = (dropCnt > 0) and (dropSumX / dropCnt) or px
                    local dy = (dropCnt > 0) and (dropSumY / dropCnt) or (py - 20)
                    local dropPts = floor(tonumber(ev.dropPoints) or (dropped * 200 * max(1, combo)))
                    local label = (dropPts > 0)
                        and H.L("DROP_FMT", H.formatScore(dropPts))
                        or H.L("DROP_CNT_FMT", dropped)
                    H.spawnPopup(label, dx, dy - 6, 0.38, 0.95, 0.64, 14)
                end
            elseif et == "ceilingDrop" then
                rt.gridDirty = true
                rt.guideDirty = true
                fx.ceilingFlash = 1.0
                fx.shakeTimer = 0.14
                fx.shakeAmp = 2.0
                wantSfx(1, "bubble_bounce")
                if tonumber(ev.wave) then
                    H.spawnPopup(H.L("ENDLESS_FMT", floor(ev.wave)), B.W * 0.5, B.H * 0.52, 0.38, 0.94, 1.00, 16)
                end
            elseif et == "clear" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(4, "clear")
                local isAllClear = (ev.allClear or (g and g.status == "allClear")) and true or false
                local isNew = H.recordBestAndRank(rt.level, g and g.score or 0, ev.stage or (g and g.stage), isAllClear)
                local mode = isAllClear and "allClear" or "stageClear"
                if isAllClear and type(MG.Win) == "function" then
                    pcall(MG.Win, { custom = true, statusText = Game.Status(), silent = true })
                end
                H.setCapture(false)
                H.showOverlay(mode, ev.bonus, isNew)
            elseif et == "gameOver" then
                rt.gridDirty = true
                rt.guideDirty = true
                wantSfx(4, "fail")
                local isNew = false
                if g and (tonumber(g.score) or 0) > 0 then
                    isNew = H.recordBestAndRank(rt.level, g.score, g.stage, true)
                end
                if type(MG.Lose) == "function" then
                    pcall(MG.Lose, { statusText = Game.Status() })
                end
                H.setCapture(false)
                H.showOverlay("gameOver", 0, isNew)
            end
        end
    end

    if sfxName then
        H.playSfx(sfxName)
    end
    H.refreshHud()
end

-- ===========================================================================
-- FRAME UPDATE LOOP
-- ===========================================================================
function H.updateMouseAim()
    local g = rt.game
    if not (rt.boardHovered and g and g.status == "playing" and ui.board) then return end
    if H.isOverlayShown() then return end
    local getCursor = rawget(_G, "GetCursorPosition")
    if type(getCursor) ~= "function" then return end
    local eff = ui.board:GetEffectiveScale()
    local left, bottom = ui.board:GetLeft(), ui.board:GetBottom()
    if not (eff and eff > 0 and left and bottom) then return end
    local cx, cy = getCursor()
    local B = H.boardCfg()
    local lx = (cx / eff) - left
    local ly = (cy / eff) - bottom
    if lx >= 0 and lx <= B.W and ly >= 0 and ly <= B.H then
        if abs(lx - rt.lastMouseX) > 0.5 or abs(ly - rt.lastMouseY) > 0.5 then
            rt.lastMouseX, rt.lastMouseY = lx, ly
            if type(g.AimAt) == "function" then
                g:AimAt(lx, ly)
                rt.guideDirty = true
            end
        end
    end
end

function H.hasActiveMotion()
    if rt.paused then return false end
    if not (rt.selected and Game.area and Game.area:IsShown()) then return false end
    local g = rt.game
    if not g then return false end
    if g.flying ~= nil then return true end
    if rt.boardHovered or rt.heldLeft or rt.heldRight or rt.padLeft or rt.padRight then return true end
    if rt.gridDirty or rt.guideDirty or rt.overlayGuard > 0 then return true end
    if rt.inDanger then return true end
    if g.status == "playing" then
        if (tonumber(g.shotsUntilDrop) or 99) <= 1 then return true end
        if g.current and g.current.kind == "rainbow" and not H.isOverlayShown() then return true end
    end
    if fx.beamTimer > 0 or fx.bombTimer > 0 or fx.wallFlashL > 0 or fx.wallFlashR > 0
        or fx.ceilingFlash > 0 or fx.shakeTimer > 0 or fx.recoil > 0 or fx.comboFlash > 0 then
        return true
    end
    for i = 1, DIM.POP_POOL do
        if fx.pops[i] and fx.pops[i].active then return true end
    end
    for i = 1, DIM.DROP_POOL do
        if fx.drops[i] and fx.drops[i].active then return true end
    end
    for i = 1, DIM.POPUP_POOL do
        if fx.popups[i] and fx.popups[i].active then return true end
    end
    return false
end

function H.wakeLoop()
    if rt.paused then return end
    if rt.selected and Game.area and Game.area:IsShown() then
        H.setLoopRunning(true)
    end
end

function H.onUpdate(_, elapsed)
    if rt.paused or not (rt.selected and Game.area and Game.area:IsShown()) then
        H.setLoopRunning(false)
        return
    end
    local dt = H.clamp(elapsed or 0, 0, 0.05)
    if dt <= 0 then return end
    rt.animTime = rt.animTime + dt
    if rt.overlayGuard > 0 then
        rt.overlayGuard = max(0, rt.overlayGuard - dt)
    end

    local g = rt.game
    if g and g.status == "playing" and not H.isOverlayShown() then
        -- Smooth keyboard/gamepad aiming
        local dir = 0
        if rt.heldLeft or rt.padLeft then dir = dir - 1 end
        if rt.heldRight or rt.padRight then dir = dir + 1 end
        if dir ~= 0 and type(g.SetAngle) == "function" then
            g:SetAngle((tonumber(g.angle) or 0) + dir * DIM.AIM_SPEED * dt)
            rt.guideDirty = true
        end

        -- Smooth mouse hover aiming (only when cursor moved)
        H.updateMouseAim()

        -- Step flying bubble physics
        local wasFlying = (g.flying ~= nil)
        if wasFlying and type(g.Step) == "function" then
            local ok, events = pcall(g.Step, g, dt)
            if ok and type(events) == "table" and #events > 0 then
                H.processEvents(events)
            end
            if wasFlying and not g.flying then
                rt.gridDirty = true
                rt.guideDirty = true
                H.refreshHud()
                if not rt.boardHovered then
                    H.setCapture(false)
                end
            end
        end
    end

    H.stepFx(dt)
    H.updatePulseVisuals()

    if rt.gridDirty then
        H.renderGrid()
    end
    if rt.guideDirty or fx.recoil > 0 or (g and g.angle ~= rt.lastAngle) then
        H.renderCannonAndGuide()
    end
    H.renderFlying()

    if not H.hasActiveMotion() then
        H.setLoopRunning(false)
    end
end

function H.setLoopRunning(on)
    if not rt.driver then return end
    local want = on and true or false
    if rt.loopRunning == want then return end
    rt.loopRunning = want
    if want then
        rt.driver:SetScript("OnUpdate", H.onUpdate)
    else
        rt.driver:SetScript("OnUpdate", nil)
    end
end

-- ===========================================================================
-- UI BUILDERS (MODULARIZED FOR CLARITY & LUA 5.1 LOCAL SAFETY)
-- ===========================================================================
function H.buildWallRail(board, isRight, wallW, boardH)
    local rail = CreateFrame("Frame", nil, board)
    rail:SetSize(wallW, boardH)
    rail:SetFrameLevel(board:GetFrameLevel() + 4)
    if isRight then
        rail:SetPoint("TOPRIGHT", board, "TOPRIGHT", 0, 0)
    else
        rail:SetPoint("TOPLEFT", board, "TOPLEFT", 0, 0)
    end

    local base = rail:CreateTexture(nil, "ARTWORK", nil, 0)
    base:SetAllPoints(rail)
    base:SetColorTexture(PAL.wallBase[1], PAL.wallBase[2], PAL.wallBase[3], 0.98)

    local shine = rail:CreateTexture(nil, "ARTWORK", nil, 1)
    shine:SetWidth(2)
    shine:SetPoint("TOP", rail, "TOP", isRight and -2 or 2, 0)
    shine:SetPoint("BOTTOM", rail, "BOTTOM", isRight and -2 or 2, 0)
    shine:SetColorTexture(0.32, 0.44, 0.56, 0.48)

    local neon = rail:CreateTexture(nil, "ARTWORK", nil, 2)
    neon:SetWidth(2)
    if isRight then
        neon:SetPoint("TOPLEFT", rail, "TOPLEFT", 0, 0)
        neon:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 0, 0)
    else
        neon:SetPoint("TOPRIGHT", rail, "TOPRIGHT", 0, 0)
        neon:SetPoint("BOTTOMRIGHT", rail, "BOTTOMRIGHT", 0, 0)
    end
    neon:SetColorTexture(PAL.wallEdge[1], PAL.wallEdge[2], PAL.wallEdge[3], 0.85)

    for k = 1, 7 do
        local rivet = rail:CreateTexture(nil, "ARTWORK", nil, 2)
        rivet:SetSize(4, 2)
        rivet:SetPoint("TOP", rail, "TOP", 0, -(k * 50))
        rivet:SetColorTexture(0.06, 0.09, 0.13, 0.85)
    end

    local flash = rail:CreateTexture(nil, "OVERLAY", nil, 2)
    flash:SetAllPoints(rail)
    flash:SetBlendMode("ADD")
    flash:SetColorTexture(0.30, 0.94, 1.00, 0.9)
    flash:Hide()
    return flash
end

function H.buildBoardPools(playClip)
    local B = H.boardCfg()

    -- 96 pre-allocated grid bubble slots
    ui.gridPool = {}
    for i = 1, DIM.GRID_POOL do
        local orb = playClip:CreateTexture(nil, "ARTWORK", nil, 2)
        orb:SetSize(B.DIAM, B.DIAM)
        orb:Hide()

        local ice = playClip:CreateTexture(nil, "ARTWORK", nil, 4)
        ice:SetSize(B.DIAM + 2, B.DIAM + 2)
        ice:SetTexture(MEDIA .. "Bubble_ice")
        ice:Hide()

        ui.gridPool[i] = { orb = orb, ice = ice }
    end

    -- 14 aim guide dots + target reticle
    ui.guideDots = {}
    for i = 1, DIM.GUIDE_DOTS do
        local dot = playClip:CreateTexture(nil, "ARTWORK", nil, 5)
        dot:SetTexture(MEDIA .. "HitGlow")
        dot:SetBlendMode("ADD")
        dot:SetSize(9, 9)
        dot:Hide()
        ui.guideDots[i] = dot
    end

    local reticle = playClip:CreateTexture(nil, "ARTWORK", nil, 5)
    reticle:SetTexture(MEDIA .. "HitRing")
    reticle:SetBlendMode("ADD")
    reticle:SetSize(20, 20)
    reticle:Hide()
    ui.targetReticle = reticle

    -- Snap-slot hex ghost preview
    local snapGhost = playClip:CreateTexture(nil, "ARTWORK", nil, 3)
    snapGhost:SetSize(B.DIAM, B.DIAM)
    snapGhost:SetAlpha(0.36)
    snapGhost:Hide()
    ui.snapGhost = snapGhost

    local snapGhostRing = playClip:CreateTexture(nil, "ARTWORK", nil, 4)
    snapGhostRing:SetTexture(MEDIA .. "HitRing")
    snapGhostRing:SetBlendMode("ADD")
    snapGhostRing:SetSize(B.DIAM + 4, B.DIAM + 4)
    snapGhostRing:Hide()
    ui.snapGhostRing = snapGhostRing

    -- Cannon + loaded bubble
    local baseGlow = playClip:CreateTexture(nil, "ARTWORK", nil, 4)
    baseGlow:SetTexture(MEDIA .. "HitGlow")
    baseGlow:SetBlendMode("ADD")
    baseGlow:SetSize(68, 68)
    baseGlow:SetPoint("CENTER", playClip, "BOTTOMLEFT", B.SHOOTER_X, B.SHOOTER_Y)
    baseGlow:SetVertexColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.30)

    local cannon = playClip:CreateTexture(nil, "ARTWORK", nil, 6)
    cannon:SetTexture(MEDIA .. "BubbleCannon")
    cannon:SetSize(DIM.CANNON_SIZE, DIM.CANNON_SIZE)
    cannon:SetPoint("CENTER", playClip, "BOTTOMLEFT", B.SHOOTER_X, B.SHOOTER_Y)
    ui.cannonTex = cannon

    local loadedOrb = playClip:CreateTexture(nil, "ARTWORK", nil, 7)
    loadedOrb:SetSize(DIM.LOADED_SIZE, DIM.LOADED_SIZE)
    loadedOrb:SetPoint("CENTER", playClip, "BOTTOMLEFT", B.SHOOTER_X, B.SHOOTER_Y)
    loadedOrb:Hide()
    ui.loadedOrb = loadedOrb

    local loadedIce = playClip:CreateTexture(nil, "OVERLAY", nil, 0)
    loadedIce:SetTexture(MEDIA .. "Bubble_ice")
    loadedIce:SetSize(DIM.LOADED_SIZE + 2, DIM.LOADED_SIZE + 2)
    loadedIce:Hide()
    ui.loadedIce = loadedIce

    -- Flying bubble + aura
    local flyGlow = playClip:CreateTexture(nil, "OVERLAY", nil, 0)
    flyGlow:SetTexture(MEDIA .. "HitGlow")
    flyGlow:SetBlendMode("ADD")
    flyGlow:SetSize(46, 46)
    flyGlow:Hide()
    ui.flyingGlow = flyGlow

    local flyOrb = playClip:CreateTexture(nil, "OVERLAY", nil, 1)
    flyOrb:SetSize(B.DIAM, B.DIAM)
    flyOrb:Hide()
    ui.flyingOrb = flyOrb

    local flyIce = playClip:CreateTexture(nil, "OVERLAY", nil, 2)
    flyIce:SetTexture(MEDIA .. "Bubble_ice")
    flyIce:SetSize(B.DIAM + 2, B.DIAM + 2)
    flyIce:Hide()
    ui.flyingIce = flyIce

    -- 24 Pop shockwaves
    for i = 1, DIM.POP_POOL do
        local ring = playClip:CreateTexture(nil, "OVERLAY", nil, 3)
        ring:SetTexture(MEDIA .. "HitRing")
        ring:SetBlendMode("ADD")
        ring:Hide()

        local glow = playClip:CreateTexture(nil, "OVERLAY", nil, 2)
        glow:SetTexture(MEDIA .. "HitGlow")
        glow:SetBlendMode("ADD")
        glow:Hide()

        fx.pops[i] = { ring = ring, glow = glow, active = false }
    end

    -- 24 Falling drop bubbles
    for i = 1, DIM.DROP_POOL do
        local orb = playClip:CreateTexture(nil, "OVERLAY", nil, 2)
        orb:SetSize(B.DIAM, B.DIAM)
        orb:Hide()

        local ice = playClip:CreateTexture(nil, "OVERLAY", nil, 3)
        ice:SetTexture(MEDIA .. "Bubble_ice")
        ice:SetSize(B.DIAM + 2, B.DIAM + 2)
        ice:Hide()

        fx.drops[i] = { orb = orb, ice = ice, active = false }
    end

    -- Lightning row beam & Bomb blast burst
    local beamMain = playClip:CreateTexture(nil, "OVERLAY", nil, 4)
    beamMain:SetTexture(MEDIA .. "JudgeBar")
    beamMain:SetBlendMode("ADD")
    beamMain:Hide()
    ui.beamMain = beamMain

    local beamCore = playClip:CreateTexture(nil, "OVERLAY", nil, 5)
    beamCore:SetBlendMode("ADD")
    beamCore:Hide()
    ui.beamCore = beamCore

    local bombGlow = playClip:CreateTexture(nil, "OVERLAY", nil, 4)
    bombGlow:SetTexture(MEDIA .. "HitGlow")
    bombGlow:SetBlendMode("ADD")
    bombGlow:Hide()
    ui.bombGlow = bombGlow

    local bombRing = playClip:CreateTexture(nil, "OVERLAY", nil, 5)
    bombRing:SetTexture(MEDIA .. "HitRing")
    bombRing:SetBlendMode("ADD")
    bombRing:Hide()
    ui.bombRing = bombRing

    -- 3 Floating score/combo popups
    for i = 1, DIM.POPUP_POOL do
        local fs = playClip:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        fs:SetJustifyH("CENTER")
        fs:SetWordWrap(false)
        H.setFont(fs, 15, "heavy")
        fs:Hide()
        fx.popups[i] = { fs = fs, active = false }
    end
end

function H.buildOverlay(board)
    local ov = CreateFrame("Frame", nil, board)
    ov:SetAllPoints(board)
    ov:SetFrameLevel(board:GetFrameLevel() + 18)
    ov:EnableMouse(true)
    ov:Hide()
    ui.overlay = ov

    local scrim = ov:CreateTexture(nil, "BACKGROUND", nil, 0)
    scrim:SetAllPoints(ov)
    scrim:SetColorTexture(0.02, 0.04, 0.07, 0.78)

    local card = H.makeCard(ov, 276, 244, { 0.07, 0.10, 0.15 }, PAL.cyan)
    card:SetPoint("CENTER", ov, "CENTER", 0, 6)
    ui.ovCard = card

    local stripe = card:CreateTexture(nil, "ARTWORK", nil, 1)
    stripe:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2)
    stripe:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -2)
    stripe:SetHeight(3)
    ui.ovStripe = stripe

    local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", card, "TOP", 0, -14)
    title:SetWidth(256)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(false)
    H.setFont(title, 20, "heavy")
    ui.ovTitle = title

    local sub = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("TOP", card, "TOP", 0, -42)
    sub:SetWidth(256)
    sub:SetJustifyH("CENTER")
    sub:SetWordWrap(false)
    sub:SetTextColor(PAL.body[1], PAL.body[2], PAL.body[3])
    H.setFont(sub, 13, "outline")
    ui.ovSub = sub

    local div = card:CreateTexture(nil, "ARTWORK", nil, 1)
    div:SetPoint("TOP", card, "TOP", 0, -64)
    div:SetSize(240, 1)
    div:SetColorTexture(PAL.cardRim[1], PAL.cardRim[2], PAL.cardRim[3], 0.85)

    local function makeStatRow(yOff)
        local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", card, "TOPLEFT", 18, yOff)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetTextColor(PAL.muted[1], PAL.muted[2], PAL.muted[3])
        H.setFont(lbl, 12, "outline")

        local val = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        val:SetPoint("TOPRIGHT", card, "TOPRIGHT", -18, yOff + 1)
        val:SetJustifyH("RIGHT")
        val:SetWordWrap(false)
        H.setFont(val, 14, "heavy")
        return lbl, val
    end

    ui.ovScoreLbl, ui.ovScoreVal = makeStatRow(-76)
    ui.ovScoreVal:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
    H.setFont(ui.ovScoreVal, 16, "heavy")

    ui.ovExtraLbl, ui.ovExtraVal = makeStatRow(-104)
    ui.ovRankLbl, ui.ovRankVal = makeStatRow(-130)

    local bestTag = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bestTag:SetPoint("TOP", card, "TOP", 0, -154)
    bestTag:SetWidth(248)
    bestTag:SetJustifyH("CENTER")
    bestTag:SetWordWrap(false)
    H.setFont(bestTag, 12, "heavy")
    ui.ovBestTag = bestTag

    local btn = MG.Button(card, 224, 34, H.L("NEXT_STAGE"), "green")
    btn:SetPoint("TOP", card, "TOP", 0, -178)
    H.setFont(btn.label, 14, "heavy")
    btn.labelFont = nil
    btn:SetScript("OnClick", H.onOverlayConfirm)
    ui.ovBtn = btn

    local hint = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOM", card, "BOTTOM", 0, 10)
    hint:SetWidth(252)
    hint:SetJustifyH("CENTER")
    hint:SetWordWrap(false)
    hint:SetTextColor(PAL.dim[1], PAL.dim[2], PAL.dim[3])
    H.setFont(hint, 11, "outline")
    ui.ovHint = hint
end

function H.buildBoard(area)
    local B = H.boardCfg()
    local board = CreateFrame("Frame", nil, area)
    board:SetSize(B.W, B.H)
    board:SetPoint("TOPLEFT", area, "TOPLEFT", DIM.BOARD_X, DIM.BOARD_Y)
    if board.SetClipsChildren then board:SetClipsChildren(true) end
    ui.board = board

    -- Dark arcade backdrop
    local bg = board:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetAllPoints(board)
    bg:SetTexture(MEDIA .. "StageBg")
    bg:SetVertexColor(0.68, 0.78, 0.94, 0.96)

    local scrim = board:CreateTexture(nil, "BACKGROUND", nil, -5)
    scrim:SetAllPoints(board)
    scrim:SetColorTexture(0.03, 0.05, 0.09, 0.56)

    -- Playfield clip child frame (ensures WoW clips child textures cleanly inside board)
    local playClip = CreateFrame("Frame", nil, board)
    playClip:SetPoint("TOPLEFT", board, "TOPLEFT", 0, 0)
    playClip:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", 0, 0)
    if playClip.SetClipsChildren then playClip:SetClipsChildren(true) end
    ui.playClip = playClip

    -- Moving metallic piston ceiling & hydraulic housing
    local housing = playClip:CreateTexture(nil, "ARTWORK", nil, 1)
    housing:SetColorTexture(0.09, 0.13, 0.18, 0.98)
    housing:Hide()
    ui.ceilingHousing = housing

    local shaftL = playClip:CreateTexture(nil, "ARTWORK", nil, 2)
    shaftL:SetWidth(12)
    shaftL:SetPoint("TOP", playClip, "TOPLEFT", 64, 0)
    shaftL:SetColorTexture(0.24, 0.34, 0.44, 0.95)
    shaftL:Hide()
    ui.pistonShaftL = shaftL

    local shaftR = playClip:CreateTexture(nil, "ARTWORK", nil, 2)
    shaftR:SetWidth(12)
    shaftR:SetPoint("TOP", playClip, "TOPRIGHT", -64, 0)
    shaftR:SetColorTexture(0.24, 0.34, 0.44, 0.95)
    shaftR:Hide()
    ui.pistonShaftR = shaftR

    local ceilingBar = playClip:CreateTexture(nil, "ARTWORK", nil, 3)
    ceilingBar:SetTexture(MEDIA .. "BubbleCeiling")
    ceilingBar:Hide()
    ui.ceilingBar = ceilingBar

    local ceilingWarn = playClip:CreateTexture(nil, "ARTWORK", nil, 4)
    ceilingWarn:SetBlendMode("ADD")
    ceilingWarn:Hide()
    ui.ceilingWarn = ceilingWarn

    -- Danger deadline laser at y = DEADLINE_Y
    local innerW = B.W - B.WALL * 2
    local dangerGlow = playClip:CreateTexture(nil, "ARTWORK", nil, 1)
    dangerGlow:SetSize(innerW, 4)
    dangerGlow:SetPoint("CENTER", playClip, "BOTTOMLEFT", B.W * 0.5, B.DEADLINE_Y)
    dangerGlow:SetBlendMode("ADD")
    dangerGlow:SetColorTexture(0.95, 0.22, 0.24, 0.12)
    ui.dangerGlow = dangerGlow

    ui.dangerDashes = {}
    local dashCount = 16
    local dashStep = innerW / dashCount
    for i = 1, dashCount do
        local d = playClip:CreateTexture(nil, "ARTWORK", nil, 2)
        d:SetSize(max(6, floor(dashStep * 0.58)), 2)
        d:SetPoint("CENTER", playClip, "BOTTOMLEFT", B.WALL + (i - 0.5) * dashStep, B.DEADLINE_Y)
        d:SetColorTexture(1.00, 0.26, 0.28, 0.40)
        ui.dangerDashes[i] = d
    end

    -- Pooled bubbles, guide dots, cannon, flying orb & FX
    H.buildBoardPools(playClip)

    -- Left & right brushed-steel neon wall rails
    ui.wallFlashL = H.buildWallRail(board, false, B.WALL, B.H)
    ui.wallFlashR = H.buildWallRail(board, true, B.WALL, B.H)

    -- Interactive mouse overlay for aim / shoot / swap
    local catcher = CreateFrame("Button", nil, board)
    catcher:SetAllPoints(board)
    catcher:SetFrameLevel(board:GetFrameLevel() + 8)
    catcher:EnableMouse(true)
    catcher:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- Crisp outer 1px inset border around board (rendered above playClip & rails)
    local topRim = catcher:CreateTexture(nil, "OVERLAY", nil, 6)
    topRim:SetPoint("TOPLEFT", catcher, "TOPLEFT", 0, 0)
    topRim:SetPoint("TOPRIGHT", catcher, "TOPRIGHT", 0, 0)
    topRim:SetHeight(1)
    topRim:SetColorTexture(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.85)

    local botRim = catcher:CreateTexture(nil, "OVERLAY", nil, 6)
    botRim:SetPoint("BOTTOMLEFT", catcher, "BOTTOMLEFT", 0, 0)
    botRim:SetPoint("BOTTOMRIGHT", catcher, "BOTTOMRIGHT", 0, 0)
    botRim:SetHeight(1)
    botRim:SetColorTexture(PAL.cardRim[1], PAL.cardRim[2], PAL.cardRim[3], 0.90)
    catcher:SetScript("OnEnter", function()
        rt.boardHovered = true
        rt.lastMouseX, rt.lastMouseY = -999, -999
        local g = rt.game
        if g and g.status == "playing" and not H.isOverlayShown() then
            if not H.inCombat() then H.setCapture(true) end
            if not rt.paused then H.wakeLoop() end
        end
    end)
    catcher:SetScript("OnLeave", function()
        rt.boardHovered = false
        H.clearHeld()
        local g = rt.game
        if not (g and g.flying) then
            H.setCapture(false)
        end
    end)
    catcher:SetScript("OnClick", function(_, button)
        rt.paused = false
        if button == "RightButton" then
            H.doSwap()
        elseif button == "LeftButton" then
            local g = rt.game
            if g and g.status == "playing" and not g.flying then
                if not H.inCombat() then H.setCapture(true) end
                local getCursor = rawget(_G, "GetCursorPosition")
                if type(getCursor) == "function" then
                    local eff = board:GetEffectiveScale()
                    local left, bottom = board:GetLeft(), board:GetBottom()
                    if eff and eff > 0 and left and bottom then
                        local cx, cy = getCursor()
                        local lx = (cx / eff) - left
                        local ly = (cy / eff) - bottom
                        if type(g.AimAt) == "function" then
                            g:AimAt(lx, ly)
                            rt.guideDirty = true
                        end
                    end
                end
            end
            H.doShoot()
        end
    end)
    ui.mouseCatcher = catcher

    -- Modal Stage Clear / All Clear / Game Over overlay
    H.buildOverlay(board)
end

function H.buildStageCard(hud)
    local card = H.makeCard(hud, DIM.HUD_W, 114)
    card:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, 0)

    local bar = card:CreateTexture(nil, "ARTWORK", nil, 1)
    bar:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2)
    bar:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -2)
    bar:SetHeight(2)
    bar:SetColorTexture(PAL.gold[1], PAL.gold[2], PAL.gold[3], 0.92)

    local badge = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    badge:SetPoint("TOP", card, "TOP", 0, -7)
    badge:SetWidth(122)
    badge:SetJustifyH("CENTER")
    badge:SetWordWrap(false)
    H.setFont(badge, 13, "heavy")
    ui.stageBadge = badge

    local title = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOP", card, "TOP", 0, -25)
    title:SetWidth(122)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(false)
    title:SetTextColor(PAL.white[1], PAL.white[2], PAL.white[3])
    H.setFont(title, 12, "outline")
    ui.stageTitle = title

    local sep = card:CreateTexture(nil, "ARTWORK", nil, 1)
    sep:SetPoint("TOP", card, "TOP", 0, -44)
    sep:SetSize(118, 1)
    sep:SetColorTexture(PAL.cardRim[1], PAL.cardRim[2], PAL.cardRim[3], 0.78)

    local sock = H.makeCard(card, 32, 32, PAL.deepBg, PAL.cardRim)
    sock:SetPoint("TOPLEFT", card, "TOPLEFT", 6, -56)

    local icon = sock:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(28, 28)
    icon:SetPoint("CENTER", sock, "CENTER", 0, 0)
    ui.gimmickIcon = icon

    local gIce = sock:CreateTexture(nil, "ARTWORK", nil, 3)
    gIce:SetSize(28, 28)
    gIce:SetPoint("CENTER", icon, "CENTER", 0, 0)
    gIce:SetTexture(MEDIA .. "Bubble_ice")
    gIce:Hide()
    ui.gimmickIce = gIce

    local desc = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", card, "TOPLEFT", 42, -50)
    desc:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -6, 6)
    desc:SetJustifyH("LEFT")
    desc:SetJustifyV("MIDDLE")
    desc:SetWordWrap(true)
    if desc.SetMaxLines then pcall(desc.SetMaxLines, desc, 4) end
    desc:SetTextColor(PAL.body[1], PAL.body[2], PAL.body[3])
    H.setFont(desc, 11, "outline")
    ui.gimmickDesc = desc
end

function H.buildScoreCard(hud)
    local card = H.makeCard(hud, DIM.HUD_W, 86)
    card:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, -120)

    local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("TOP", card, "TOP", 0, -6)
    lbl:SetWidth(122)
    lbl:SetJustifyH("CENTER")
    lbl:SetWordWrap(false)
    lbl:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
    H.setFont(lbl, 11, "heavy")
    ui.scoreLabel = lbl

    local val = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    val:SetPoint("TOP", card, "TOP", 0, -20)
    val:SetWidth(124)
    val:SetJustifyH("CENTER")
    val:SetWordWrap(false)
    val:SetTextColor(PAL.gold[1], PAL.gold[2], PAL.gold[3])
    H.setFont(val, 18, "heavy")
    ui.scoreValue = val

    local comboBg = card:CreateTexture(nil, "ARTWORK", nil, 1)
    comboBg:SetPoint("TOP", card, "TOP", 0, -44)
    comboBg:SetSize(116, 18)
    comboBg:SetColorTexture(0.07, 0.10, 0.14, 0.72)
    ui.comboBg = comboBg

    local combo = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    combo:SetPoint("CENTER", comboBg, "CENTER", 0, 0)
    combo:SetWidth(114)
    combo:SetJustifyH("CENTER")
    combo:SetWordWrap(false)
    H.setFont(combo, 13, "heavy")
    ui.comboBadge = combo

    local best = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    best:SetPoint("BOTTOM", card, "BOTTOM", 0, 6)
    best:SetWidth(124)
    best:SetJustifyH("CENTER")
    best:SetWordWrap(false)
    best:SetTextColor(PAL.muted[1], PAL.muted[2], PAL.muted[3])
    H.setFont(best, 12, "outline")
    ui.bestHudText = best
end

function H.buildNextCard(hud)
    local card = H.makeCard(hud, DIM.HUD_W, 96)
    card:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, -212)

    local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("TOP", card, "TOP", 0, -5)
    lbl:SetWidth(122)
    lbl:SetJustifyH("CENTER")
    lbl:SetWordWrap(false)
    lbl:SetTextColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3])
    H.setFont(lbl, 12, "heavy")
    ui.nextLabel = lbl

    local capBtn = CreateFrame("Button", nil, card)
    capBtn:SetSize(42, 42)
    capBtn:SetPoint("TOP", card, "TOP", 0, -20)
    capBtn:SetScript("OnClick", function() H.doSwap() end)

    local capBg = capBtn:CreateTexture(nil, "BACKGROUND", nil, 0)
    capBg:SetAllPoints(capBtn)
    capBg:SetColorTexture(0.05, 0.08, 0.12, 0.90)

    local capGlow = capBtn:CreateTexture(nil, "ARTWORK", nil, 0)
    capGlow:SetTexture(MEDIA .. "HitRing")
    capGlow:SetBlendMode("ADD")
    capGlow:SetSize(44, 44)
    capGlow:SetPoint("CENTER", capBtn, "CENTER", 0, 0)
    ui.nextGlow = capGlow

    local nextOrb = capBtn:CreateTexture(nil, "ARTWORK", nil, 2)
    nextOrb:SetSize(38, 38)
    nextOrb:SetPoint("CENTER", capBtn, "CENTER", 0, 0)
    ui.nextOrb = nextOrb

    local nextIce = capBtn:CreateTexture(nil, "ARTWORK", nil, 3)
    nextIce:SetTexture(MEDIA .. "Bubble_ice")
    nextIce:SetSize(38, 38)
    nextIce:SetPoint("CENTER", nextOrb, "CENTER", 0, 0)
    nextIce:Hide()
    ui.nextIce = nextIce

    local swapBtn = MG.Button(card, 114, 26, H.L("SWAP_BTN"), "cyan")
    swapBtn:SetPoint("BOTTOM", card, "BOTTOM", 0, 5)
    H.setFont(swapBtn.label, 12, "heavy")
    swapBtn.labelFont = nil
    swapBtn:SetScript("OnClick", function() H.doSwap() end)
    ui.swapBtn = swapBtn
end

function H.buildDropCard(hud)
    local card = H.makeCard(hud, DIM.HUD_W, 54)
    card:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, -314)
    ui.dropCard = card

    local lbl = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -7)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    lbl:SetTextColor(PAL.body[1], PAL.body[2], PAL.body[3])
    H.setFont(lbl, 12, "outline")
    ui.dropLabel = lbl

    local cnt = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cnt:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -7)
    cnt:SetJustifyH("RIGHT")
    cnt:SetWordWrap(false)
    H.setFont(cnt, 12, "heavy")
    ui.dropCount = cnt

    ui.ledSockets = {}
    ui.ledCores = {}
    for i = 1, DIM.LED_MAX do
        local sock = card:CreateTexture(nil, "ARTWORK", nil, 0)
        sock:SetSize(12, 14)
        sock:SetColorTexture(0.04, 0.06, 0.09, 0.96)
        sock:Hide()
        ui.ledSockets[i] = sock

        local core = card:CreateTexture(nil, "ARTWORK", nil, 1)
        core:SetPoint("TOPLEFT", sock, "TOPLEFT", 1, -1)
        core:SetPoint("BOTTOMRIGHT", sock, "BOTTOMRIGHT", -1, 1)
        core:SetColorTexture(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.95)
        core:Hide()
        ui.ledCores[i] = core
    end
end

function H.buildTipCard(hud)
    local card = H.makeCard(hud, DIM.HUD_W, 30, PAL.deepBg, { 0.16, 0.25, 0.33 })
    card:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, -374)

    local tip = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip:SetPoint("CENTER", card, "CENTER", 0, 0)
    tip:SetWidth(126)
    tip:SetJustifyH("CENTER")
    tip:SetJustifyV("MIDDLE")
    tip:SetWordWrap(true)
    tip:SetTextColor(0.76, 0.85, 0.93)
    H.setFont(tip, 11, "outline")
    ui.tipText = tip
end

function H.buildHud(area)
    local hud = CreateFrame("Frame", nil, area)
    hud:SetSize(DIM.HUD_W, DIM.HUD_H)
    hud:SetPoint("TOPLEFT", area, "TOPLEFT", DIM.HUD_X, DIM.HUD_Y)
    ui.hud = hud

    H.buildStageCard(hud)
    H.buildScoreCard(hud)
    H.buildNextCard(hud)
    H.buildDropCard(hud)
    H.buildTipCard(hud)
end

-- ===========================================================================
-- INPUT HANDLERS (KEYBOARD & GAMEPAD)
-- ===========================================================================
function Game.OnKeyDown(a, b)
    local key = H.extractInputArg(a, b)
    if type(key) ~= "string" then return false end
    local focusFn = rawget(_G, "GetCurrentKeyBoardFocus")
    if type(focusFn) == "function" and focusFn() ~= nil then return false end
    local g = rt.game
    if not g then return false end

    local upper = key:upper()

    if H.isOverlayShown() then
        if upper == "ENTER" then
            if rt.overlayGuard <= 0 then
                H.onOverlayConfirm()
            end
            return true
        end
        return false
    end

    if upper == "R" then
        if type(MG.NewGame) == "function" then
            MG.NewGame(false)
        else
            Game.Start(rt.level, rt.dailySeed)
        end
        return true
    elseif upper == "LEFT" or upper == "A" then
        rt.paused = false
        rt.heldLeft = true
        H.wakeLoop()
        return true
    elseif upper == "RIGHT" or upper == "D" then
        rt.paused = false
        rt.heldRight = true
        H.wakeLoop()
        return true
    elseif upper == "SPACE" or upper == "UP" or upper == "W" then
        H.doShoot()
        return true
    elseif upper == "S" or upper == "C" or upper == "LSHIFT" or upper == "RSHIFT" then
        H.doSwap()
        return true
    end
    return false
end

function Game.OnKeyUp(a, b)
    local key = H.extractInputArg(a, b)
    if type(key) ~= "string" then return false end
    local upper = key:upper()
    if upper == "LEFT" or upper == "A" then
        rt.heldLeft = false
        return true
    elseif upper == "RIGHT" or upper == "D" then
        rt.heldRight = false
        return true
    end
    return false
end

function Game.OnGamePadDown(a, b)
    local btn = H.extractInputArg(a, b)
    if type(btn) ~= "string" then return false end
    local upper = btn:upper()

    if H.isOverlayShown() then
        if upper == "PAD1" then
            if rt.overlayGuard <= 0 then
                H.onOverlayConfirm()
            end
            return true
        end
        return false
    end

    if upper == "PADDLEFT" then
        rt.paused = false
        rt.padLeft = true
        H.wakeLoop()
        return true
    elseif upper == "PADDRIGHT" then
        rt.paused = false
        rt.padRight = true
        H.wakeLoop()
        return true
    elseif upper == "PAD1" then
        H.doShoot()
        return true
    elseif upper == "PAD4" then
        H.doSwap()
        return true
    end
    return false
end

function Game.OnGamePadUp(a, b)
    local btn = H.extractInputArg(a, b)
    if type(btn) ~= "string" then return false end
    local upper = btn:upper()
    if upper == "PADDLEFT" then
        rt.padLeft = false
        return true
    elseif upper == "PADDRIGHT" then
        rt.padRight = false
        return true
    end
    return false
end

Game.OnGamePadButtonDown = Game.OnGamePadDown
Game.OnGamePadButtonUp = Game.OnGamePadUp

-- ===========================================================================
-- MINIGAMES LIFECYCLE CONTRACT
-- ===========================================================================
function Game.Build(area)
    if rt.built then return end
    rt.built = true
    area:SetSize(DIM.AREA_W, DIM.AREA_H)

    local areaBg = area:CreateTexture(nil, "BACKGROUND", nil, -8)
    areaBg:SetAllPoints(area)
    areaBg:SetTexture(MEDIA .. "StageBg")
    areaBg:SetVertexColor(0.50, 0.62, 0.78, 0.90)

    local topLine = area:CreateTexture(nil, "BACKGROUND", nil, -7)
    topLine:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    topLine:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, 0)
    topLine:SetHeight(1)
    topLine:SetColorTexture(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.50)

    H.buildBoard(area)
    H.buildHud(area)

    rt.driver = CreateFrame("Frame", nil, area)

    if not rt.combatWatcher then
        local w = CreateFrame("Frame")
        Game.combatWatcher = w
        pcall(w.RegisterEvent, w, "PLAYER_REGEN_ENABLED")
        w:SetScript("OnEvent", function(_, event)
            if MG.retired then return end
            if event == "PLAYER_REGEN_ENABLED" then
                Game.OnCombatEnd()
            end
        end)
        rt.combatWatcher = w
    end
end

function Game.Start(level, seed)
    local lv = H.normalizeLevel(level or rt.level)
    rt.level = lv
    rt.dailySeed = seed
    rt.paused = false
    H.clearHeld()
    H.hideOverlay()
    H.resetFx()
    if type(MG.ResetSession) == "function" then
        pcall(MG.ResetSession, "bubble")
    end

    local e = H.engine()
    if e and type(e.NewGame) == "function" then
        rt.game = e.NewGame(lv, 1, 0, seed)
    else
        rt.game = nil
    end

    rt.gridDirty = true
    rt.guideDirty = true
    rt.lastAngle = nil
    H.renderGrid()
    H.renderCannonAndGuide()
    H.renderFlying()
    H.refreshHud()
    if H.hasActiveMotion() then H.wakeLoop() end

    if MG.window and MG.window.best then
        pcall(MG.window.best.SetText, MG.window.best, Game.BestText(lv))
    end
    local bk, sub = Game.GetRankBoard(lv)
    if type(MG.RefreshRankings) == "function" then
        pcall(MG.RefreshRankings, bk, sub)
    end
end

function Game.Status()
    local g = rt.game
    if not g then return "" end
    local e = H.engine()
    local total = (e and type(e.STAGES) == "table" and #e.STAGES > 0) and #e.STAGES or 12
    local stageIdx = max(1, floor(tonumber(g.stage) or 1))
    local sc = H.formatScore(g.score or 0)
    if g.status == "allClear" then
        return "ALL CLEAR! · " .. sc
    elseif g.status == "stageClear" then
        return format("STAGE %d/%d CLEAR · %s", stageIdx, total, sc)
    elseif g.status == "gameOver" then
        return "GAME OVER · " .. sc
    elseif g.mode == "endless" then
        return format("ENDLESS W%d · %s", stageIdx, sc)
    end
    return format("STAGE %d/%d · %s", stageIdx, total, sc)
end

function Game.BestText(level)
    local best = H.getBestScore(level or rt.level)
    if best > 0 then
        return H.L("BEST_FMT", H.formatScore(best))
    end
    return H.L("NO_BEST")
end

function Game.GetRankBoard(level)
    local lv = H.normalizeLevel(level or rt.level)
    local subtitle = H.L("TITLE") .. " · " .. H.L(lv == "endless" and "MODE_ENDLESS" or "MODE_STAGE")
    return "bubble:" .. lv, subtitle, "score"
end

function Game.OnSelect(_, level)
    rt.selected = true
    rt.paused = false
    if level then
        rt.level = H.normalizeLevel(level)
    end
    H.clearHeld()
    H.setCapture(rt.boardHovered and not H.inCombat())
    if rt.game then
        rt.gridDirty = true
        rt.guideDirty = true
        H.renderGrid()
        H.renderCannonAndGuide()
        H.renderFlying()
        H.refreshHud()
    end
    if H.hasActiveMotion() then H.wakeLoop() end
end

function Game.OnShow()
    if not rt.selected then return end
    rt.paused = false
    H.clearHeld()
    H.setCapture(rt.boardHovered and not H.inCombat())
    if rt.game then
        H.refreshHud()
    end
    if H.hasActiveMotion() then H.wakeLoop() end
end

function Game.OnDeselect()
    rt.selected = false
    rt.boardHovered = false
    rt.paused = false
    H.clearHeld()
    H.setCapture(false)
    H.setLoopRunning(false)
end

function Game.OnHide()
    rt.boardHovered = false
    rt.paused = true
    H.clearHeld()
    H.setCapture(false)
    H.setLoopRunning(false)
end

function Game.OnCombatStart()
    rt.paused = true
    H.clearHeld()
    H.setCapture(false)
    H.setLoopRunning(false)
end

function Game.OnCombatEnd()
    if not (rt.selected and not H.inCombat() and Game.area and Game.area:IsShown() and MG.window and MG.window:IsShown()) then
        return
    end
    rt.paused = false
    if rt.boardHovered and rt.game and rt.game.status == "playing" and not H.isOverlayShown() then
        H.setCapture(true)
    end
    if H.hasActiveMotion() then H.wakeLoop() end
end

function Game.OnPause()
    rt.paused = true
    H.clearHeld()
    H.setLoopRunning(false)
end

function Game.IsActivePlay()
    local g = rt.game
    return (g ~= nil and g.status == "playing" and (g.flying ~= nil or (tonumber(g.shots) or 0) > 0)) and true or false
end

function Game.OnRetire()
    H.setLoopRunning(false)
    if rt.combatWatcher and rt.combatWatcher.UnregisterAllEvents then
        pcall(rt.combatWatcher.UnregisterAllEvents, rt.combatWatcher)
        pcall(rt.combatWatcher.SetScript, rt.combatWatcher, "OnEvent", nil)
    end
end

function Game.Save()
    local g = rt.game
    if g and type(g.Serialize) == "function" then
        local ok, data = pcall(g.Serialize, g)
        if ok and type(data) == "table" then
            return data
        end
    end
    return nil
end

function Game.Load(data, level)
    if type(data) ~= "table" then return false end
    local e = H.engine()
    if not (e and type(e.Deserialize) == "function") then return false end
    local payload = (type(data.state) == "table") and data.state or data
    local ok, loaded = pcall(e.Deserialize, payload)
    if not (ok and type(loaded) == "table") then return false end

    rt.game = loaded
    rt.level = H.normalizeLevel(level or loaded.mode)
    H.clearHeld()
    H.resetFx()
    if loaded.status == "stageClear" or loaded.status == "allClear" or loaded.status == "gameOver" then
        H.showOverlay(loaded.status, loaded.stageBonus, false, true)
    else
        H.hideOverlay()
    end
    rt.gridDirty = true
    rt.guideDirty = true
    rt.lastAngle = nil
    H.renderGrid()
    H.renderCannonAndGuide()
    H.renderFlying()
    H.refreshHud()
    return true
end

MG.Register(Game)
