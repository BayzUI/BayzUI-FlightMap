local ADDON_NAME, ns = ...
local MG = _G.BayzUI_MiniGames
if not MG or MG.owner ~= ADDON_NAME then return end

local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local floor, max, min, sin, cos, pi, random =
    math.floor, math.max, math.min, math.sin, math.cos, math.pi, math.random
local format, concat, tremove = string.format, table.concat, table.remove

local Game = {
    key = "rhythm",
    levels = { "easy", "normal", "hard" },
    wide = true,
    customTopControls = true,
}

MG.Rhythm = Game

-- ===========================================================================
-- CONSTANTS & VISUAL PALETTES
-- ===========================================================================
local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local SFX_PATH = MEDIA .. "SFX\\"
local PLAIN = "Interface\\Buttons\\WHITE8X8"

local DIM = {
    AREA_W = 460, AREA_H = 412,
    MID_LEFT_W = 212, MID_RIGHT_W = 242, MID_H = 204,
    SONG_ROW_H = 33, SONG_ROW_GAP = 3,
    IDLE_VIS_BARS = 8, STAGE_VIS_BARS = 8, DIFF_BARS = 8,
    NOTE_POOL = 80, HOLD_POOL = 28, GRID_POOL = 24,
}

local KNOWN_COVERS = {
    neon_boulevard      = "Cover_neon_boulevard",
    midnight_turntable  = "Cover_midnight_turntable",
    starlight_overdrive = "Cover_starlight_overdrive",
    cybernetic_pulse    = "Cover_cybernetic_pulse",
    astral_finale       = "Cover_astral_finale",
}

local CFG = {
    MODES = { "4K", "5K", "7K" },
    DIFFICULTIES = { "easy", "normal", "hard" },
    AUDIO_CHANNELS = { "Master", "Music", "SFX" },
    EFFECTORS = { "none", "random", "mirror" },
    COVERS = { "none", "sudden", "hidden" },
    ALL_COLUMN_LANES = { 0, 1, 2, 3, 4, 5, 7 },
    ACCENT = { 0.294, 0.784, 0.910 },
}

local KEY_PRESETS = {
    twohand = {
        ["4K"] = { [1] = "D", [2] = "F", [3] = "J", [4] = "K" },
        ["5K"] = { [0] = "LSHIFT", [1] = "S", [2] = "D", [3] = "F", [4] = "J", [5] = "K", [6] = { "N", "V" } },
        ["7K"] = { [0] = "LSHIFT", [1] = "S", [2] = "D", [3] = "F", [4] = "J", [5] = "K", [7] = "L", [6] = { "N", "V" } },
    },
    arcade = {
        ["4K"] = { [1] = "Z", [2] = "X", [3] = "C", [4] = "V" },
        ["5K"] = { [0] = "LSHIFT", [1] = "Z", [2] = "S", [3] = "X", [4] = "D", [5] = "C", [6] = "N" },
        ["7K"] = { [0] = "LSHIFT", [1] = "Z", [2] = "S", [3] = "X", [4] = "D", [5] = "C", [7] = "V", [6] = "N" },
    },
}

local PAD_BINDS = {
    ["4K"] = { PADDLEFT = 1, PADDUP = 2, PAD3 = 3, PAD2 = 4 },
    ["5K"] = { PADLSHOULDER = 0, PADDLEFT = 1, PADDUP = 2, PAD3 = 3, PAD4 = 4, PAD2 = 5, PADRSHOULDER = 6 },
    ["7K"] = { PADLSHOULDER = 0, PADDLEFT = 1, PADDUP = 2, PAD3 = 3, PAD4 = 4, PAD2 = 5, PAD1 = 7, PADRSHOULDER = 6 },
}

local SHORT_KEY_NAMES = {
    LSHIFT = "L-SHF", RSHIFT = "R-SHF", SHIFT = "SHF",
    LCTRL = "L-CTL", RCTRL = "R-CTL", LALT = "L-ALT", RALT = "R-ALT",
    TAB = "TAB", CAPSLOCK = "CAPS",
    BACKSPACE = "BKSP", ENTER = "ENT",
    SEMICOLON = ";", QUOTE = "'", COMMA = ",", PERIOD = ".", SLASH = "/",
    LBRACKET = "[", RBRACKET = "]", MINUS = "-", EQUALS = "=",
}

local PAL = {
    DIFF = {
        easy   = { 0.34, 0.80, 0.59 },
        normal = { 0.29, 0.78, 0.91 },
        hard   = { 0.90, 0.36, 0.34 },
    },
    GRADE = {
        ["S+"] = { 1.00, 0.92, 0.44 },
        ["S"]  = { 1.00, 0.82, 0.24 },
        ["A"]  = { 0.29, 0.84, 0.98 },
        ["B"]  = { 0.34, 0.86, 0.58 },
        ["C"]  = { 0.96, 0.82, 0.28 },
        ["D"]  = { 0.96, 0.52, 0.26 },
        ["F"]  = { 0.92, 0.28, 0.30 },
    },
    JUDGE = {
        KOOL = { label = "KOOL!", r = 0.42, g = 0.96, b = 1.00 },
        COOL = { label = "COOL",  r = 0.34, g = 0.78, b = 0.98 },
        GOOD = { label = "GOOD",  r = 0.36, g = 0.90, b = 0.56 },
        MISS = { label = "MISS",  r = 0.98, g = 0.50, b = 0.28 },
        FAIL = { label = "FAIL",  r = 0.94, g = 0.24, b = 0.28 },
    },
    TONE = {
        gray  = { bg = { 0.12, 0.16, 0.21 }, rim = { 0.22, 0.32, 0.40 }, text = { 0.88, 0.93, 0.97 } },
        blue  = { bg = { 0.10, 0.28, 0.38 }, rim = { 0.32, 0.82, 0.96 }, text = { 1.00, 1.00, 1.00 } },
        red   = { bg = { 0.32, 0.11, 0.13 }, rim = { 0.84, 0.32, 0.32 }, text = { 1.00, 0.88, 0.88 } },
        green = { bg = { 0.10, 0.26, 0.20 }, rim = { 0.34, 0.80, 0.59 }, text = { 0.86, 1.00, 0.92 } },
    },
}

local JUDGE_ROWS = {
    { key = "KOOL", low = "kool", label = "KOOL", r = 0.42, g = 0.96, b = 1.00 },
    { key = "COOL", low = "cool", label = "COOL", r = 0.34, g = 0.78, b = 0.98 },
    { key = "GOOD", low = "good", label = "GOOD", r = 0.36, g = 0.90, b = 0.56 },
    { key = "MISS", low = "miss", label = "MISS", r = 0.98, g = 0.50, b = 0.28 },
    { key = "FAIL", low = "fail", label = "FAIL", r = 0.94, g = 0.24, b = 0.28 },
}

local RHYTHM_DEFAULTS = {
    songId       = "neon_boulevard",
    mode         = "5K",
    difficulty   = "normal",
    speed        = 2.5,
    offsetMs     = 0,
    audioChannel = "Master",
    keySound     = true,
    showFastSlow = true,
    noFail       = false,
    autoPlay     = false,
    effector     = "none",
    laneCover    = "none",
    keyPreset    = "twohand",
}

local LOCALES = {
    koKR = {
        KEYBIND_NO_SPACE = "%s: 와우에서 쓰는 키라 고를 수 없습니다",
        KEYBIND_NO_INTERACT = "%s: 와우 상호작용 키라 고를 수 없습니다",
        KEYBIND_NO_FISHING = "%s: 낚시 원버튼 키라 고를 수 없습니다",
        SONG_SELECT      = "곡 선택",
        SONG_COUNT_FMT   = "%d곡",
        START_STAGE      = "스테이지 시작",
        RETRY            = "다시 도전",
        BACK_TO_SONGS    = "곡 목록으로",
        STOP_STAGE       = "중단",
        RESUME_HINT      = "전투가 시작되어 안전하게 중단되었습니다.",
        COMBAT_BLOCKED   = "전투 중에는 리듬 게임을 시작할 수 없습니다.",
        KEYBIND_TITLE    = "키 배치",
        KEYBIND_HINT     = "키 클릭 변경 · 줄마다 2개까지",
        KEYBIND_PRESS    = "키 추가 (2개까지) · 있는 키는 빼기 · ESC 완료",
        NO_RECORD        = "기록 없음",
        BEST_SCORE       = "최고 점수",
        BEST_ACC         = "정확도",
        BEST_COMBO       = "최대 콤보",
        NOTE_COUNT       = "노트",
        GROOVE           = "GROOVE",
        SCORE            = "점수",
        ACCURACY         = "정확도",
        COMBO            = "COMBO",
        MAX_COMBO        = "최대 콤보",
        SPEED_SHORT      = "배속",
        OFFSET_SHORT     = "싱크",
        CH_PREFIX        = "채널",
        EFF_NONE         = "배치: 기본",
        EFF_RANDOM       = "배치: 랜덤",
        EFF_MIRROR       = "배치: 미러",
        COV_NONE         = "가림: 없음",
        COV_SUDDEN       = "가림: 서든",
        COV_HIDDEN       = "가림: 히든",
        KEYSFX_TAG       = "키음",
        NOFAIL_TAG       = "노페일",
        AUTO_TAG         = "자동",
        PRESET_TWOHAND   = "양손 (SDFJK)",
        PRESET_ARCADE    = "아케이드 (ZSXDC)",
        PRESET_SHORT_TWOHAND = "양손키",
        PRESET_SHORT_ARCADE  = "아케이드",
        MODE_4K          = "4K 캐주얼",
        MODE_5K          = "5K 아케이드",
        MODE_7K          = "7K 클럽",
        STAGE_CLEAR      = "STAGE CLEAR",
        STAGE_FAILED     = "STAGE FAILED",
        FULL_COMBO       = "FULL COMBO!",
        ALL_KOOL         = "ALL KOOL!",
        NEW_RECORD       = "NEW RECORD!",
        AUTO_NO_RANK     = "자동 연주 결과는 랭킹에 등록되지 않습니다.",
        SERVER_RANK      = "서버 순위",
        UNRANKED         = "순위 기록 없음",
        AUTO_UNRANKED    = "AUTO (랭킹 제외)",
        NOFAIL_UNRANKED  = "노페일 (랭킹 제외)",
        MOD_BTN          = "모드",
        MOD_TITLE        = "플레이 옵션 (모디파이어)",
        PREVIEW_PLAY     = "미리듣기",
        PREVIEW_STOP     = "정지",
        PACE_LABEL       = "PB 페이스",
        PACE_NEW         = "첫 기록",
        PAUSED_FISHING   = "낚시 입질로 스테이지를 안전하게 중단했습니다.",
        KEY_SCRATCH      = "SCRATCH",
        KEY_PEDAL        = "PEDAL",
        READY_HINT       = "곡 클릭·미리듣기 · 시작 버튼으로 플레이 (로비 키 가로채기 없음)",
        RESULT_HINT      = "버튼으로 다시 도전하거나 곡 목록으로 돌아가세요.",
        PLAYS_FMT        = "플레이 %d회",
        FIRST_CLEAR      = "FIRST CLEAR!",
        SCORE_UP_FMT     = "+%d UP!",
        TIMING_BALANCE   = "판정 밸런스",
    },
    enUS = {
        KEYBIND_NO_SPACE = "%s is kept for the game",
        KEYBIND_NO_INTERACT = "%s is your interact key, pick another",
        KEYBIND_NO_FISHING = "%s is your fishing key, pick another",
        SONG_SELECT      = "Song Select",
        SONG_COUNT_FMT   = "%d",
        START_STAGE      = "START STAGE",
        RETRY            = "RETRY",
        BACK_TO_SONGS    = "SONG SELECT",
        STOP_STAGE       = "Stop",
        RESUME_HINT      = "Stage stopped safely because combat started.",
        COMBAT_BLOCKED   = "Cannot start a rhythm stage while in combat.",
        KEYBIND_TITLE    = "Key Layout",
        KEYBIND_HINT     = "Click to change · up to 2 keys each",
        KEYBIND_PRESS    = "Press to add (up to 2) or remove a key · ESC: done",
        NO_RECORD        = "No Record",
        BEST_SCORE       = "Best Score",
        BEST_ACC         = "Accuracy",
        BEST_COMBO       = "Max Combo",
        NOTE_COUNT       = "Notes",
        GROOVE           = "GROOVE",
        SCORE            = "SCORE",
        ACCURACY         = "ACC",
        COMBO            = "COMBO",
        MAX_COMBO        = "MAX COMBO",
        SPEED_SHORT      = "Speed",
        OFFSET_SHORT     = "Sync",
        CH_PREFIX        = "CH",
        EFF_NONE         = "EFF: None",
        EFF_RANDOM       = "EFF: Random",
        EFF_MIRROR       = "EFF: Mirror",
        COV_NONE         = "COV: None",
        COV_SUDDEN       = "COV: Sudden",
        COV_HIDDEN       = "COV: Hidden",
        KEYSFX_TAG       = "KeySFX",
        NOFAIL_TAG       = "NoFail",
        AUTO_TAG         = "AUTO",
        PRESET_TWOHAND   = "TwoHand",
        PRESET_ARCADE    = "Arcade",
        PRESET_SHORT_TWOHAND = "TwoHand",
        PRESET_SHORT_ARCADE  = "Arcade",
        MODE_4K          = "4K Casual",
        MODE_5K          = "5K Arcade",
        MODE_7K          = "7K Club",
        STAGE_CLEAR      = "STAGE CLEAR",
        STAGE_FAILED     = "STAGE FAILED",
        FULL_COMBO       = "FULL COMBO!",
        ALL_KOOL         = "ALL KOOL!",
        NEW_RECORD       = "NEW RECORD!",
        AUTO_NO_RANK     = "AUTO-PLAY scores are not submitted to rankings.",
        SERVER_RANK      = "Server Rank",
        UNRANKED         = "Unranked",
        AUTO_UNRANKED    = "AUTO (Unranked)",
        NOFAIL_UNRANKED  = "NoFail (Unranked)",
        MOD_BTN          = "MOD",
        MOD_TITLE        = "Stage Modifiers",
        PREVIEW_PLAY     = "Preview",
        PREVIEW_STOP     = "Stop",
        PACE_LABEL       = "PB PACE",
        PACE_NEW         = "NEW PB",
        PAUSED_FISHING   = "Stage stopped safely for fishing bite.",
        KEY_SCRATCH      = "SCRATCH",
        KEY_PEDAL        = "PEDAL",
        READY_HINT       = "Select song & click Start (lobby never blocks fishing keys)",
        RESULT_HINT      = "Use Retry or Song Select to continue.",
        PLAYS_FMT        = "Plays: %d",
        FIRST_CLEAR      = "FIRST CLEAR!",
        SCORE_UP_FMT     = "+%d UP!",
        TIMING_BALANCE   = "TIMING",
    },
    deDE = {
        KEYBIND_NO_SPACE = "%s bleibt für das Spiel frei",
        KEYBIND_NO_INTERACT = "%s ist deine Interaktionstaste",
        KEYBIND_NO_FISHING = "%s ist deine Angeltaste",
        KEYBIND_TITLE = "Tasten", KEYBIND_HINT = "Klicken zum Ändern · je bis zu 2 Tasten",
        KEYBIND_PRESS = "Taste hinzufügen (max. 2) oder entfernen · ESC: fertig",
        SONG_SELECT = "Songauswahl", START_STAGE = "STARTEN", RETRY = "NOCHMAL",
        BACK_TO_SONGS = "SONGLISTE", STOP_STAGE = "Stopp", NO_RECORD = "Kein Rekord",
        BEST_SCORE = "Bestpunktzahl", SCORE = "PUNKTE", ACCURACY = "GENAU",
        SERVER_RANK = "Rang", UNRANKED = "Ohne Rang",
    },
    frFR = {
        KEYBIND_NO_SPACE = "%s est réservée au jeu",
        KEYBIND_NO_INTERACT = "%s est votre touche d'interaction",
        KEYBIND_NO_FISHING = "%s est votre touche de pêche",
        KEYBIND_TITLE = "Touches", KEYBIND_HINT = "Cliquer pour changer · 2 touches max.",
        KEYBIND_PRESS = "Ajouter (2 max.) ou retirer une touche · Échap : fini",
        SONG_SELECT = "Morceaux", START_STAGE = "DÉMARRER", RETRY = "REJOUER",
        BACK_TO_SONGS = "MORCEAUX", STOP_STAGE = "Arrêter", NO_RECORD = "Aucun record",
        BEST_SCORE = "Meilleur score", SCORE = "SCORE", ACCURACY = "PRÉC.",
        SERVER_RANK = "Rang", UNRANKED = "Non classé",
    },
    esES = {
        KEYBIND_NO_SPACE = "%s queda reservada para el juego",
        KEYBIND_NO_INTERACT = "%s es tu tecla de interacción",
        KEYBIND_NO_FISHING = "%s es tu tecla de pesca",
        KEYBIND_TITLE = "Teclas", KEYBIND_HINT = "Clic para cambiar · hasta 2 teclas",
        KEYBIND_PRESS = "Añade (máx. 2) o quita una tecla · ESC: listo",
        SONG_SELECT = "Canciones", START_STAGE = "EMPEZAR", RETRY = "REINTENTAR",
        BACK_TO_SONGS = "CANCIONES", STOP_STAGE = "Parar", NO_RECORD = "Sin récord",
        BEST_SCORE = "Mejor puntuación", SCORE = "PUNTOS", ACCURACY = "PREC.",
        SERVER_RANK = "Rango", UNRANKED = "Sin rango",
    },
    ruRU = {
        KEYBIND_NO_SPACE = "%s занята игрой",
        KEYBIND_NO_INTERACT = "%s — клавиша взаимодействия",
        KEYBIND_NO_FISHING = "%s — клавиша рыбалки",
        KEYBIND_TITLE = "Клавиши", KEYBIND_HINT = "Клик — изменить · до 2 клавиш",
        KEYBIND_PRESS = "Добавить (до 2) или убрать клавишу · ESC: готово",
        SONG_SELECT = "Выбор трека", START_STAGE = "СТАРТ", RETRY = "ЕЩЁ РАЗ",
        BACK_TO_SONGS = "К ТРЕКАМ", STOP_STAGE = "Стоп", NO_RECORD = "Нет рекорда",
        BEST_SCORE = "Рекорд", SCORE = "СЧЁТ", ACCURACY = "ТОЧН.",
        SERVER_RANK = "Ранг", UNRANKED = "Без ранга",
    },
    zhCN = {
        KEYBIND_NO_SPACE = "%s 保留给游戏使用",
        KEYBIND_NO_INTERACT = "%s 是互动键，不能选择",
        KEYBIND_NO_FISHING = "%s 是钓鱼键，不能选择",
        KEYBIND_TITLE = "按键", KEYBIND_HINT = "点击修改 · 每轨最多2个键",
        KEYBIND_PRESS = "按键添加（最多2个）或移除 · ESC 完成",
        SONG_SELECT = "选择曲目", SONG_COUNT_FMT = "%d首", START_STAGE = "开始演奏", RETRY = "重新挑战",
        BACK_TO_SONGS = "返回曲目", STOP_STAGE = "停止", NO_RECORD = "暂无记录",
        BEST_SCORE = "最高分", SCORE = "得分", ACCURACY = "精准度",
        SERVER_RANK = "服务器排名", UNRANKED = "暂无排名",
    },
    zhTW = {
        KEYBIND_NO_SPACE = "%s 保留給遊戲使用",
        KEYBIND_NO_INTERACT = "%s 是互動鍵，不能選擇",
        KEYBIND_NO_FISHING = "%s 是釣魚鍵，不能選擇",
        KEYBIND_TITLE = "按鍵", KEYBIND_HINT = "點擊修改 · 每軌最多2個鍵",
        KEYBIND_PRESS = "按鍵新增（最多2個）或移除 · ESC 完成",
        SONG_SELECT = "選擇曲目", SONG_COUNT_FMT = "%d首", START_STAGE = "開始演奏", RETRY = "重新挑戰",
        BACK_TO_SONGS = "返回曲目", STOP_STAGE = "停止", NO_RECORD = "暫無紀錄",
        BEST_SCORE = "最高分", SCORE = "分數", ACCURACY = "精準度",
        SERVER_RANK = "伺服器排名", UNRANKED = "暫無排名",
    },
}

-- ===========================================================================
-- RUNTIME MODULE STATE
-- ===========================================================================
local fallbackState = nil
local activeTrackHandle = nil
local previewHandle = nil
local previewGen = 0
local previewSongId = nil
local activeView = "lobby" -- "lobby" | "stage" | "result"
local rebindLane = nil
local rebindRefusal = nil
local lastResult = nil
local lastResultNewBest = false
local lastClickSongId = nil
local lastClickTime = 0
local idlePhase = 0
local idleSongBpm = 120
local idleSongColor = CFG.ACCENT
local modDrawerOpen = false
local toastTimer = 0

local lobbyView, stageView, resultView
local ui = {}
local pf = {
    laneGeo = {},
    laneBgTex = {},
    laneDivTex = {},
    laneCaps = {},
    laneBeams = {},
    laneSparks = {},
    laneRings = {},
    beamAlpha = {},
    sparkTimer = {},
    ringTimer = {},
    sparkColor = {},
    autoFlash = {},
    heldKeys = {},
    visEnergy = {},
    notePool = {},
    holdPool = {},
    gridPool = {},
    prevNoteCount = 0,
    prevHoldCount = 0,
    prevGridCount = 0,
    active = false,
    session = nil,
    song = nil,
    mode = "5K",
    difficulty = "normal",
    stageOpts = nil,
    keyToLane = {},
    vinylAngle = 0,
    scratchBoost = 0,
    scratchRingTimer = 0,
    pedalFlashTimer = 0,
    judgeTimer = 0,
    judgePop = 0,
    lastJudgeKey = "KOOL",
    comboPop = 0,
    lastCombo = 0,
    lastCountdownBeat = -1,
    fastCount = 0,
    slowCount = 0,
    dangerFlash = 0,
    feverPulse = 0,
    hudAccum = 0,
    finishGuard = false,
}

for i = 1, DIM.STAGE_VIS_BARS do
    pf.visEnergy[i] = 0.08
end

local H = {}

-- ===========================================================================
-- UTILITY & PERSISTENCE HELPERS
-- ===========================================================================
function H.clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function H.isCombat()
    local fn = rawget(_G, "InCombatLockdown")
    if type(fn) == "function" then
        local ok, res = pcall(fn)
        return ok and res == true
    end
    return false
end

function H.nowMs()
    local fn = rawget(_G, "GetTime")
    if type(fn) == "function" then
        return fn() * 1000
    end
    return 0
end

function H.formatTime(sec)
    sec = max(0, floor((tonumber(sec) or 0) + 0.5))
    return format("%d:%02d", floor(sec / 60), sec % 60)
end

function H.safeScoreInt(v)
    v = floor((tonumber(v) or 0) + 0.5)
    if v < 0 then v = 0 end
    if v > 999999999 then v = 999999999 end
    return v
end

function H.getCount(counts, upper, lower)
    if type(counts) ~= "table" then return 0 end
    return tonumber(counts[upper]) or tonumber(counts[lower]) or 0
end

function H.getActiveLang()
    if type(MG.GetLocale) == "function" then
        local ok, lang = pcall(MG.GetLocale)
        if ok and type(lang) == "string" and lang ~= "" then
            if lang == "esMX" then return "esES" end
            return lang
        end
    end
    if type(ns) == "table" and type(ns.GetActiveLocaleKey) == "function" then
        local ok, lang = pcall(ns.GetActiveLocaleKey)
        if ok and type(lang) == "string" and lang ~= "" then
            if lang == "esMX" then return "esES" end
            return lang
        end
    end
    local pref = type(ns) == "table" and ns.settings and ns.settings.language
    if type(pref) == "string" and pref ~= "auto" and pref ~= "" then
        if pref == "esMX" then return "esES" end
        return pref
    end
    local fn = rawget(_G, "GetLocale")
    local loc = type(fn) == "function" and fn() or "enUS"
    if loc == "esMX" then loc = "esES" end
    return loc
end

function H.L(key, ...)
    local lang = H.getActiveLang()
    local tbl = LOCALES[lang] or LOCALES.enUS
    local raw = tbl[key] or LOCALES.enUS[key] or key
    if select("#", ...) > 0 then
        local ok, out = pcall(format, raw, ...)
        if ok then return out end
    end
    return raw
end

function H.normalizeMode(mode)
    if mode == "4K" or mode == "5K" or mode == "7K" then return mode end
    return "5K"
end

function H.normalizeDiff(diff)
    if diff == "easy" or diff == "normal" or diff == "hard" then return diff end
    return "normal"
end

-- A lane holds one key (text) or a list of keys. Keys kept for the game (SPACE, interact, fishing) are skipped when the
-- keys are read, not deleted: a lane left without a key plays on a nearby free one until its own key is free again.
local MAX_LANE_KEYS = 2
local NEAR_KEYS = { S = "A", D = "E", F = "G", J = "H", K = "I", L = "O", N = "B", V = "C", LSHIFT = "A" }
local SPARE_KEYS = { "N", "B", "M", "H", "G", "V", "C", "Y", "U", "R", "T", "E" }

local function keyList(value)
    if type(value) == "string" then value = { value } end
    local out = {}
    if type(value) ~= "table" then return out end
    for i = 1, MAX_LANE_KEYS do
        local key = value[i]
        if type(key) == "string" and key ~= "" and key ~= out[1] then out[#out + 1] = key end
    end
    return out
end

function H.reservedKeys()
    if type(MG.ReservedKeys) == "function" then
        local ok, keys = pcall(MG.ReservedKeys)
        if ok and type(keys) == "table" then return keys end
    end
    return { SPACE = "space" }
end

-- lane -> list of the keys that play it now
function H.laneLayout(mode)
    local st = H.getState()
    local preset = KEY_PRESETS[st.keyPreset] or KEY_PRESETS.twohand
    local defaults = preset[mode] or preset["5K"]
    local custom = type(st.customKeys[mode]) == "table" and st.customKeys[mode] or {}
    local lanes, reserved = H.getModeLanes(mode), H.reservedKeys()
    local used, out = {}, {}
    local function fill(lane, wanted)
        local kept = out[lane] or {}
        out[lane] = kept
        for _, key in ipairs(wanted) do
            if #kept < MAX_LANE_KEYS and not used[key] and not reserved[key] then
                kept[#kept + 1] = key
                used[key] = true
            end
        end
    end
    for i = 1, #lanes do fill(lanes[i], keyList(custom[lanes[i]])) end
    for i = 1, #lanes do
        if #out[lanes[i]] == 0 then fill(lanes[i], keyList(defaults[lanes[i]])) end
    end
    for i = 1, #lanes do
        local lane = lanes[i]
        if #out[lane] == 0 then
            local own = keyList(custom[lane])[1]
            if not own or own == "SPACE" then own = keyList(defaults[lane])[1] end
            fill(lane, { NEAR_KEYS[own or ""] })
            for k = 1, #SPARE_KEYS do
                if #out[lane] > 0 then break end
                fill(lane, { SPARE_KEYS[k] })
            end
        end
    end
    return out
end

function H.getState()
    local storeTbl = (type(MG.Store) == "function") and MG.Store() or nil
    local st
    if type(storeTbl) == "table" then
        if type(storeTbl.rhythm) ~= "table" then
            storeTbl.rhythm = fallbackState or {}
        end
        st = storeTbl.rhythm
        fallbackState = st
    else
        if not fallbackState then fallbackState = {} end
        st = fallbackState
    end

    for k, v in pairs(RHYTHM_DEFAULTS) do
        if st[k] == nil then st[k] = v end
    end
    if type(st.customKeys) ~= "table" then st.customKeys = {} end
    if type(st.records) ~= "table" then st.records = {} end

    st.mode = H.normalizeMode(st.mode)
    st.difficulty = H.normalizeDiff(st.difficulty)
    st.speed = H.clamp(st.speed, 1.0, 6.0)
    st.offsetMs = H.clamp(st.offsetMs, -200, 200)
    if st.audioChannel ~= "Master" and st.audioChannel ~= "Music" and st.audioChannel ~= "SFX" then
        st.audioChannel = "Master"
    end
    if st.effector ~= "none" and st.effector ~= "random" and st.effector ~= "mirror" then
        st.effector = "none"
    end
    if st.laneCover ~= "none" and st.laneCover ~= "sudden" and st.laneCover ~= "hidden" then
        st.laneCover = "none"
    end
    if not KEY_PRESETS[st.keyPreset] then
        st.keyPreset = "twohand"
    end
    if not st.compactResetV1 then
        st.autoPlay = false
        st.noFail = false
        st.effector = "none"
        st.laneCover = "none"
        st.audioChannel = "Master"
        st.compactResetV1 = true
    end
    return st
end

function H.setCapture(on)
    if type(MG.SetKeyboardCapture) == "function" then
        pcall(MG.SetKeyboardCapture, on and true or false)
    end
end

-- ===========================================================================
-- SONGS, KEYS, AUDIO & RECORDS (WITH STANDALONE SYNC)
-- ===========================================================================
function H.getSongs()
    local list = {}
    local seen = {}
    local builtin = MG.RhythmSongs
    if type(builtin) == "table" then
        for i = 1, #builtin do
            local s = builtin[i]
            if type(s) == "table" and s.id then
                list[#list + 1] = s
                seen[s.id] = true
            end
        end
    end
    local standalone = rawget(_G, "BayzUI_Rhythm")
    if type(standalone) == "table" and type(standalone.customSongs) == "table" then
        for i = 1, #standalone.customSongs do
            local s = standalone.customSongs[i]
            if type(s) == "table" and s.id and not seen[s.id] then
                list[#list + 1] = s
                seen[s.id] = true
            end
        end
    end
    return list
end

function H.getSongById(id)
    local songs = H.getSongs()
    for i = 1, #songs do
        if songs[i].id == id then return songs[i], i end
    end
    return songs[1], (#songs > 0 and 1 or nil)
end

function H.getSongTitle(song)
    if type(song) ~= "table" then return "" end
    if type(song.title) == "table" then
        local lang = H.getActiveLang()
        return song.title[lang] or song.title.enUS or song.title.koKR or tostring(song.id or "")
    end
    return tostring(song.title or song.id or "")
end

function H.getSongGenre(song)
    if type(song) ~= "table" then return "" end
    if type(song.genre) == "table" then
        local lang = H.getActiveLang()
        return song.genre[lang] or song.genre.enUS or song.genre.koKR or ""
    end
    return tostring(song.genre or "")
end

local MODE_LANES = {
    ["4K"] = { 1, 2, 3, 4 },
    ["5K"] = { 0, 1, 2, 3, 4, 5, 6 },
    ["7K"] = { 0, 1, 2, 3, 4, 5, 7, 6 },
}

local KEY_COLUMNS = {
    ["4K"] = { 1, 2, 3, 4 },
    ["5K"] = { 0, 1, 2, 3, 4, 5 },
    ["7K"] = { 0, 1, 2, 3, 4, 5, 7 },
}

function H.getModeLanes(mode)
    return MODE_LANES[mode] or MODE_LANES["5K"]
end

function H.getKeyColumns(mode)
    return KEY_COLUMNS[mode] or KEY_COLUMNS["5K"]
end

function H.hasScratch(mode)
    return mode == "5K" or mode == "7K"
end

function H.hasPedal(mode)
    return mode == "5K" or mode == "7K"
end

function H.shortKeyLabel(key)
    if type(key) ~= "string" or key == "" then return "-" end
    local u = key:upper()
    if SHORT_KEY_NAMES[u] then return SHORT_KEY_NAMES[u] end
    if #u > 5 then return u:sub(1, 5) end
    return u
end

function H.getLaneKeys(mode, lane)
    return H.laneLayout(mode)[lane] or {}
end
Game.GetLaneKeys = H.getLaneKeys

function H.laneKeyLabel(mode, lane, sep)
    local keys = H.getLaneKeys(mode, lane)
    for i = 1, #keys do keys[i] = H.shortKeyLabel(keys[i]) end
    return #keys > 0 and concat(keys, sep or " ") or "-", #keys
end

-- One key press while a lane is being changed. A new key is added (the older one makes room when there are two), a key
-- the lane already has is taken off unless it is the only one. A key of another lane moves here; a lane that would
-- be left without a key gets this lane's older key instead.
function H.toggleLaneKey(mode, lane, key)
    if type(key) ~= "string" or key == "" then return false end
    local upper = key:upper()
    if upper == "ESCAPE" or H.reservedKeys()[upper] then return false end
    local st = H.getState()
    if type(st.customKeys[mode]) ~= "table" then st.customKeys[mode] = {} end
    local custom = st.customKeys[mode]
    local mine = H.getLaneKeys(mode, lane)
    for i = 1, #mine do
        if mine[i] == upper then
            if #mine == 1 then return false end
            tremove(mine, i)
            custom[lane] = mine
            return true
        end
    end

    local dropped = #mine >= MAX_LANE_KEYS and tremove(mine, 1) or nil
    local lanes = H.getModeLanes(mode)
    for i = 1, #lanes do
        local other = lanes[i]
        if other ~= lane then
            local theirs = H.getLaneKeys(mode, other)
            for k = #theirs, 1, -1 do
                if theirs[k] == upper then
                    tremove(theirs, k)
                    if #theirs == 0 then theirs[1] = dropped or tremove(mine, 1) end
                    custom[other] = theirs
                end
            end
        end
    end
    mine[#mine + 1] = upper
    custom[lane] = mine
    return true
end

function H.buildKeyToLaneMap(mode)
    local map = {}
    local lanes = H.getModeLanes(mode)
    for i = 1, #lanes do
        for _, key in ipairs(H.getLaneKeys(mode, lanes[i])) do map[key:upper()] = lanes[i] end
    end
    return map
end

function H.countSongNotes(song, mode, diff)
    if not song then return 0 end
    if MG.RhythmEngine and type(MG.RhythmEngine.CountNotes) == "function" then
        local ok, n = pcall(MG.RhythmEngine.CountNotes, song, mode, diff)
        if ok and type(n) == "number" then return n end
    end
    local chart = song.charts and song.charts[diff]
    if type(chart) ~= "table" then return 0 end
    return #chart
end

function H.recordKey(songId, mode, diff)
    return tostring(songId or "") .. ":" .. tostring(mode or "5K") .. ":" .. tostring(diff or "normal")
end

function H.mergeRecordEntry(dst, src)
    if type(src) ~= "table" then return dst end
    if type(dst) ~= "table" then
        return {
            plays = tonumber(src.plays) or 0,
            score = tonumber(src.score) or 0,
            maxCombo = tonumber(src.maxCombo) or 0,
            accuracy = tonumber(src.accuracy) or 0,
            grade = src.grade or "F",
            fullCombo = src.fullCombo == true,
            allKool = src.allKool == true,
        }
    end
    if (tonumber(src.score) or 0) > (tonumber(dst.score) or 0) then
        dst.score = tonumber(src.score) or 0
        dst.grade = src.grade or dst.grade
        dst.accuracy = tonumber(src.accuracy) or dst.accuracy
    end
    if (tonumber(src.maxCombo) or 0) > (tonumber(dst.maxCombo) or 0) then
        dst.maxCombo = tonumber(src.maxCombo) or 0
    end
    if (tonumber(src.plays) or 0) > (tonumber(dst.plays) or 0) then
        dst.plays = tonumber(src.plays) or 0
    end
    if src.fullCombo then dst.fullCombo = true end
    if src.allKool then dst.allKool = true end
    return dst
end

-- Adds the records of another saved copy; the better one of each song stays.
function Game.MergeRecords(into, from)
    for key, rec in pairs(from) do
        if type(rec) == "table" then into[key] = H.mergeRecordEntry(into[key], rec) end
    end
end

function Game.SyncWithStandalone()
    local standalone = rawget(_G, "BayzUI_Rhythm")
    if type(standalone) ~= "table" then return false end
    local sdb = standalone.db or rawget(_G, "BayzUI_RhythmDB")
    if type(sdb) ~= "table" or type(sdb.records) ~= "table" then return false end
    local st = H.getState()
    for k, srec in pairs(sdb.records) do
        st.records[k] = H.mergeRecordEntry(st.records[k], srec)
    end
    for k, mrec in pairs(st.records) do
        sdb.records[k] = H.mergeRecordEntry(sdb.records[k], mrec)
    end
    return true
end

function H.getRecord(songId, mode, diff)
    local st = H.getState()
    return st.records[H.recordKey(songId, mode, diff)]
end

function H.saveRecord(songId, mode, diff, result)
    local st = H.getState()
    local key = H.recordKey(songId, mode, diff)
    local prev = st.records[key]
    local newScore = tonumber(result.score) or 0
    local isNewBest = (not prev) or (newScore > (tonumber(prev.score) or 0))
    local rec = prev or {
        plays = 0, score = 0, maxCombo = 0, accuracy = 0,
        grade = "F", fullCombo = false, allKool = false,
    }
    rec.plays = (tonumber(rec.plays) or 0) + 1
    if newScore >= (tonumber(rec.score) or 0) then
        rec.score = newScore
        rec.grade = result.grade or rec.grade
        rec.accuracy = tonumber(result.accuracy) or rec.accuracy
    end
    if (tonumber(result.maxCombo) or 0) > (tonumber(rec.maxCombo) or 0) then
        rec.maxCombo = tonumber(result.maxCombo) or 0
    end
    if result.fullCombo then rec.fullCombo = true end
    if result.allKool then rec.allKool = true end
    st.records[key] = rec

    -- Sync best record into standalone BayzUI_Rhythm if installed
    local standalone = rawget(_G, "BayzUI_Rhythm")
    if type(standalone) == "table" then
        local sdb = standalone.db or rawget(_G, "BayzUI_RhythmDB")
        if type(sdb) == "table" then
            sdb.records = sdb.records or {}
            sdb.records[key] = H.mergeRecordEntry(sdb.records[key], rec)
        end
        if standalone.MainWindow and type(standalone.MainWindow.RefreshLobby) == "function" then
            pcall(standalone.MainWindow.RefreshLobby)
        end
    end
    return isNewBest, rec
end

function H.stopPreview()
    previewGen = previewGen + 1
    previewSongId = nil
    local stopFn = rawget(_G, "StopSound")
    if previewHandle and type(stopFn) == "function" then
        pcall(stopFn, previewHandle, 120)
    end
    previewHandle = nil
    if ui.previewBtn then
        ui.previewBtn:SetSelected(false)
        ui.previewBtn:SetLabel("♪ " .. H.L("PREVIEW_PLAY"))
    end
end

function H.startPreview(song)
    if not song or type(song.audio) ~= "string" or song.audio == "" then
        H.stopPreview()
        return false
    end
    if previewSongId == song.id and previewHandle then
        H.stopPreview()
        return false
    end
    H.stopPreview()
    if type(MG.IsMuted) == "function" and MG.IsMuted() then
        return false
    end
    local playFn = rawget(_G, "PlaySoundFile")
    if type(playFn) ~= "function" then return false end
    local st = H.getState()
    local ch = st.audioChannel or (type(MG.GetSFXChannel) == "function" and MG.GetSFXChannel()) or "Master"
    local ok, willPlay, handle = pcall(playFn, song.audio, ch)
    if (not ok or not willPlay) and ch ~= "Master" then
        ok, willPlay, handle = pcall(playFn, song.audio, "Master")
    end
    if ok and willPlay then
        previewHandle = handle
        previewSongId = song.id
        local myGen = previewGen
        if ui.previewBtn then
            ui.previewBtn:SetSelected(true, { 0.34, 0.86, 0.62 })
            ui.previewBtn:SetLabel("■ " .. H.L("PREVIEW_STOP"))
        end
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(12, function()
                if previewGen == myGen then
                    H.stopPreview()
                end
            end)
        end
        return true
    end
    return false
end

function H.stopTrackAudio()
    local stopFn = rawget(_G, "StopSound")
    if activeTrackHandle and type(stopFn) == "function" then
        pcall(stopFn, activeTrackHandle, 120)
    end
    activeTrackHandle = nil
end

function H.playTrackAudio(path, channel)
    H.stopPreview()
    H.stopTrackAudio()
    if type(MG.IsMuted) == "function" and MG.IsMuted() then return false end
    if type(path) ~= "string" or path == "" then return false end
    local playFn = rawget(_G, "PlaySoundFile")
    if type(playFn) ~= "function" then return false end
    local st = H.getState()
    local ch = channel or st.audioChannel or "Master"
    local ok, willPlay, handle = pcall(playFn, path, ch)
    if ok and willPlay then
        activeTrackHandle = handle
        return true, handle
    end
    if ch ~= "Master" then
        local ok2, willPlay2, handle2 = pcall(playFn, path, "Master")
        if ok2 and willPlay2 then
            activeTrackHandle = handle2
            return true, handle2
        end
    end
    return false
end

function H.playSfx(name)
    if type(MG.IsMuted) == "function" and MG.IsMuted() then return false end
    local st = H.getState()
    if st.keySound == false and (name == "hit_key" or name == "hit_scratch" or name == "hit_pedal") then
        return false
    end
    local path = SFX_PATH .. name .. ".ogg"
    if type(MG.PlaySFX) == "function" then
        local ok, played = pcall(MG.PlaySFX, path)
        return ok and played == true
    end
    local playFn = rawget(_G, "PlaySoundFile")
    if type(playFn) ~= "function" then return false end
    local ch = (st.audioChannel == "SFX") and "SFX" or "Master"
    local ok, willPlay = pcall(playFn, path, ch)
    return ok and willPlay == true
end

function H.getMyServerRank(boardKey)
    if not (MG.Rankings and type(MG.Rankings.GetMyRank) == "function") then
        return nil, nil
    end
    local ok, r, total = pcall(MG.Rankings.GetMyRank, boardKey)
    if not ok then return nil, nil end
    if type(r) == "table" then
        return tonumber(r.rank), tonumber(r.total or r.count)
    end
    return tonumber(r), tonumber(total)
end

-- ===========================================================================
-- SHARED UI PRIMITIVES (STANDARD WOW FONTS + ARCADE SKIN)
-- ===========================================================================
function H.setFontSize(fs, height, outline)
    if not fs then return end
    if type(MG.StyleText) == "function" then
        MG.StyleText(fs, (outline == false) and "none" or "outline", height)
    elseif type(fs.GetFont) == "function" and type(fs.SetFont) == "function" then
        local font, curSize, flags = fs:GetFont()
        if type(font) == "string" and font ~= "" then
            local f = outline and "OUTLINE" or (flags or "")
            pcall(fs.SetFont, fs, font, height or curSize or 12, f)
        end
    end
    if fs._shadowAlpha then
        H.safeShadow(fs, fs._shadowAlpha)
    end
end

H.styleText = H.setFontSize

function H.fitText(fs, maxWidth, baseH, minH, outline)
    if not fs then return end
    local sz = baseH or 12
    local floorH = minH or 11
    local useOutline = (outline ~= false)
    H.setFontSize(fs, sz, useOutline)
    if not maxWidth or maxWidth <= 0 then return end
    local hasUnbounded = type(fs.GetUnboundedStringWidth) == "function"
    local hasWidth = type(fs.GetStringWidth) == "function"
    if not hasUnbounded and not hasWidth then return end

    local fixedW = fs._fitFixedWidth
    local restoreW = false
    if not hasUnbounded and fixedW and type(fs.SetWidth) == "function" then
        pcall(fs.SetWidth, fs, 0)
        restoreW = true
    end

    local function measure()
        if hasUnbounded then
            local ok, w = pcall(fs.GetUnboundedStringWidth, fs)
            if ok and type(w) == "number" and w > 0 then return w end
        end
        if hasWidth then
            local ok, w = pcall(fs.GetStringWidth, fs)
            if ok and type(w) == "number" then return w end
        end
        return 0
    end

    while sz > floorH and measure() > maxWidth do
        sz = sz - 1
        H.setFontSize(fs, sz, useOutline)
    end

    if restoreW then
        pcall(fs.SetWidth, fs, fixedW)
    end
end

function H.fitButtonLabel(btn)
    local fs = btn and btn.label
    if not fs then return end
    local baseH = btn._baseFontH or 12
    local minH = btn._minFontH or 11
    local room = max(8, (btn:GetWidth() or 40) - 8)
    H.fitText(fs, room, baseH, minH, btn._fontOutline ~= false)
end

function H.makeBox(parent, w, h, bgR, bgG, bgB, bgA, rimR, rimG, rimB, rimA)
    local f = CreateFrame("Frame", nil, parent)
    if w and h then f:SetSize(w, h) end
    local rim = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    rim:SetAllPoints(f)
    rim:SetColorTexture(rimR or 0.18, rimG or 0.28, rimB or 0.36, rimA or 0.96)
    f.rim = rim
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    bg:SetColorTexture(bgR or 0.08, bgG or 0.12, bgB or 0.17, bgA or 0.94)
    f.bg = bg
    return f
end

function H.makeArcButton(parent, w, h, label, tone, fontSize)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h)
    btn._tone = tone or "gray"
    btn._selected = false
    btn._accent = nil
    btn._hover = false
    btn._pressed = false
    btn._baseFontH = fontSize or (h >= 32 and 15 or 12)
    btn._minFontH = 11
    btn._fontOutline = true

    local rim = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
    rim:SetAllPoints(btn)
    btn.rim = rim

    local face = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
    face:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    face:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    btn.face = face

    local gloss = btn:CreateTexture(nil, "ARTWORK", nil, 0)
    gloss:SetPoint("TOPLEFT", face, "TOPLEFT", 0, 0)
    gloss:SetPoint("TOPRIGHT", face, "TOPRIGHT", 0, 0)
    gloss:SetHeight(max(4, floor(h * 0.35)))
    gloss:SetColorTexture(1, 1, 1, 0.06)
    btn.gloss = gloss

    local fs = btn:CreateFontString(nil, "OVERLAY", h >= 32 and "GameFontHighlight" or "GameFontHighlightSmall")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
    fs:SetWordWrap(false)
    btn.label = fs

    function btn:Paint()
        local pal = PAL.TONE[self._tone] or PAL.TONE.gray
        local ac = self._accent or CFG.ACCENT
        if self._selected then
            local boost = self._hover and 0.08 or 0
            local press = self._pressed and -0.04 or 0
            self.rim:SetColorTexture(ac[1], ac[2], ac[3], 1)
            self.face:SetColorTexture(
                H.clamp(ac[1] * 0.34 + boost + press, 0.06, 0.85),
                H.clamp(ac[2] * 0.34 + boost + press, 0.08, 0.85),
                H.clamp(ac[3] * 0.34 + boost + press, 0.10, 0.85),
                0.98
            )
            self.gloss:SetColorTexture(ac[1], ac[2], ac[3], 0.20)
            self.label:SetTextColor(1, 1, 1)
        else
            local b = self._hover and 0.06 or 0
            local p = self._pressed and -0.03 or 0
            self.face:SetColorTexture(
                H.clamp(pal.bg[1] + b + p, 0.04, 0.85),
                H.clamp(pal.bg[2] + b + p, 0.06, 0.85),
                H.clamp(pal.bg[3] + b + p, 0.08, 0.85),
                0.96
            )
            if self._hover then
                self.rim:SetColorTexture(ac[1], ac[2], ac[3], 0.92)
                self.gloss:SetColorTexture(1, 1, 1, 0.11)
            else
                self.rim:SetColorTexture(pal.rim[1], pal.rim[2], pal.rim[3], 0.92)
                self.gloss:SetColorTexture(1, 1, 1, 0.06)
            end
            self.label:SetTextColor(pal.text[1], pal.text[2], pal.text[3])
        end
    end

    function btn:SetSelected(on, accentRgb)
        self._selected = on and true or false
        self._accent = accentRgb
        self:Paint()
    end

    function btn:SetLabel(text)
        self.label:SetText(text or "")
        H.fitButtonLabel(self)
    end

    btn:SetScript("OnEnter", function(self)
        self._hover = true
        self:Paint()
    end)
    btn:SetScript("OnLeave", function(self)
        self._hover = false
        self._pressed = false
        self.label:SetPoint("CENTER", self, "CENTER", 0, self._labelOffY or 0)
        self:Paint()
    end)
    btn:SetScript("OnMouseDown", function(self)
        self._pressed = true
        self.label:SetPoint("CENTER", self, "CENTER", 0, (self._labelOffY or 0) - 1)
        self:Paint()
    end)
    btn:SetScript("OnMouseUp", function(self)
        self._pressed = false
        self.label:SetPoint("CENTER", self, "CENTER", 0, self._labelOffY or 0)
        self:Paint()
    end)

    btn:SetLabel(label or "")
    btn:Paint()
    return btn
end

function H.isBlueLane(mode, lane)
    if mode == "4K" then
        return lane == 2 or lane == 3
    end
    return lane == 2 or lane == 4
end

function H.getSongCover(song)
    if type(song) == "table" then
        if type(song.cover) == "string" and song.cover ~= "" then
            return song.cover
        end
        local id = song.id
        if type(id) == "string" and KNOWN_COVERS[id] then
            return MEDIA .. KNOWN_COVERS[id]
        end
    end
    return MEDIA .. "StageBg"
end

function H.getKeyCapTexture(mode, lane)
    if lane == 0 then
        return MEDIA .. "KeyCapScratch"
    elseif lane == 6 then
        return MEDIA .. "KeyCapPedal"
    elseif lane == 7 then
        return MEDIA .. "KeyCapViolet"
    elseif H.isBlueLane(mode, lane) then
        return MEDIA .. "KeyCapBlue"
    end
    return MEDIA .. "KeyCapWhite"
end

local LANE_VIS_SCRATCH = {
    noteTex = MEDIA .. "NoteScratch",
    capTex = MEDIA .. "KeyCapScratch",
    bg = { 0.14, 0.05, 0.07 },
    beam = { 1.00, 0.38, 0.26 },
    hold = { 1.00, 0.44, 0.30 },
    capIdle = { 0.26, 0.10, 0.12 },
    capLit = { 0.96, 0.36, 0.26 },
    rim = { 1.00, 0.56, 0.38 },
}
local LANE_VIS_PEDAL = {
    noteTex = MEDIA .. "NotePedal",
    capTex = MEDIA .. "KeyCapPedal",
    bg = { 0.14, 0.11, 0.04 },
    beam = { 1.00, 0.80, 0.26 },
    hold = { 1.00, 0.82, 0.28 },
    capIdle = { 0.24, 0.19, 0.08 },
    capLit = { 0.98, 0.78, 0.22 },
    rim = { 1.00, 0.86, 0.36 },
}
local LANE_VIS_VIOLET = {
    noteTex = MEDIA .. "NoteViolet",
    capTex = MEDIA .. "KeyCapViolet",
    bg = { 0.10, 0.06, 0.16 },
    beam = { 0.76, 0.46, 1.00 },
    hold = { 0.78, 0.50, 1.00 },
    capIdle = { 0.20, 0.12, 0.30 },
    capLit = { 0.76, 0.46, 0.98 },
    rim = { 0.84, 0.62, 1.00 },
}
local LANE_VIS_BLUE = {
    noteTex = MEDIA .. "NoteBlue",
    capTex = MEDIA .. "KeyCapBlue",
    bg = { 0.04, 0.08, 0.13 },
    beam = { 0.30, 0.82, 1.00 },
    hold = { 0.32, 0.84, 1.00 },
    capIdle = { 0.10, 0.22, 0.34 },
    capLit = { 0.30, 0.82, 1.00 },
    rim = { 0.46, 0.88, 1.00 },
}
local LANE_VIS_WHITE = {
    noteTex = MEDIA .. "NoteWhite",
    capTex = MEDIA .. "KeyCapWhite",
    bg = { 0.07, 0.10, 0.15 },
    beam = { 0.86, 0.94, 1.00 },
    hold = { 0.84, 0.93, 1.00 },
    capIdle = { 0.20, 0.26, 0.33 },
    capLit = { 0.92, 0.97, 1.00 },
    rim = { 0.86, 0.94, 1.00 },
}

function H.getLaneVisual(mode, lane)
    if lane == 0 then
        return LANE_VIS_SCRATCH
    elseif lane == 6 then
        return LANE_VIS_PEDAL
    elseif lane == 7 then
        return LANE_VIS_VIOLET
    elseif H.isBlueLane(mode, lane) then
        return LANE_VIS_BLUE
    end
    return LANE_VIS_WHITE
end

function H.getKeyCapRole(mode, lane)
    if lane == 0 then
        return "SCR", { 0.96, 0.42, 0.28 }, { 0.26, 0.10, 0.12 }
    elseif lane == 6 then
        return "PDL", { 0.98, 0.78, 0.24 }, { 0.26, 0.20, 0.08 }
    elseif lane == 7 then
        return "7K", { 0.78, 0.52, 1.00 }, { 0.20, 0.12, 0.30 }
    elseif H.isBlueLane(mode, lane) then
        return tostring(lane), { 0.32, 0.84, 1.00 }, { 0.10, 0.22, 0.34 }
    end
    return tostring(lane), { 0.86, 0.94, 1.00 }, { 0.20, 0.26, 0.33 }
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

function H.safeShadow(fs, a)
    if not fs then return end
    fs._shadowAlpha = a or 0.92
    if type(fs.SetShadowColor) == "function" then
        pcall(fs.SetShadowColor, fs, 0, 0, 0, fs._shadowAlpha)
    end
    if type(fs.SetShadowOffset) == "function" then
        pcall(fs.SetShadowOffset, fs, 1, -1)
    end
end

function H.safeScale(frame, s)
    if frame and type(frame.SetScale) == "function" then
        pcall(frame.SetScale, frame, s)
    end
end

-- ===========================================================================
-- TOAST BANNER & VIEW SWITCHING
-- ===========================================================================
function H.showToast(msg, r, g, b)
    if not ui.toast or type(msg) ~= "string" or msg == "" then return end
    ui.toastFS:SetText(msg)
    H.fitText(ui.toastFS, 364, 12, 11, true)
    ui.toastFS:SetTextColor(r or 1.0, g or 0.82, b or 0.34)
    ui.toast:SetAlpha(1)
    ui.toast:Show()
    toastTimer = 3.6
    ui.toast:SetScript("OnUpdate", function(self, elapsed)
        toastTimer = toastTimer - (tonumber(elapsed) or 0)
        if toastTimer <= 0 then
            self:Hide()
            self:SetScript("OnUpdate", nil)
        elseif toastTimer < 0.7 then
            self:SetAlpha(H.clamp(toastTimer / 0.7, 0, 1))
        end
    end)
end

function H.stopIdleLoop()
    if lobbyView then lobbyView:SetScript("OnUpdate", nil) end
end

function H.updateIdleLoop()
    if not lobbyView then return end
    if activeView == "lobby" and Game.area and Game.area:IsShown() then
        lobbyView:SetScript("OnUpdate", function(_, elapsed)
            local dt = min(tonumber(elapsed) or 0.016, 0.05)
            local bpm = idleSongBpm or 120
            idlePhase = idlePhase + dt * (bpm / 60) * pi * 2
            local sc = idleSongColor or CFG.ACCENT
            if ui.idleBars then
                for i = 1, DIM.IDLE_VIS_BARS do
                    local wave = 0.5 + 0.5 * sin(idlePhase * (i <= 4 and 1.0 or 1.5) + i * 0.8)
                    local wave2 = 0.5 + 0.5 * sin(idlePhase * 0.5 + i * 1.4)
                    local h = max(3, floor((0.18 + 0.78 * wave * (0.45 + 0.55 * wave2)) * 15 + 0.5))
                    local bar = ui.idleBars[i]
                    bar:SetHeight(h)
                    local k = (i - 1) / max(1, DIM.IDLE_VIS_BARS - 1)
                    bar:SetColorTexture(
                        H.clamp(sc[1] * (1 - k * 0.35) + 0.35 * k, 0, 1),
                        H.clamp(sc[2] * (1 - k * 0.15) + 0.15 * k, 0, 1),
                        H.clamp(sc[3] * (1 - k * 0.20) + 0.25 * k, 0, 1),
                        0.92
                    )
                end
            end
            -- Breathing neon glow border on START STAGE button
            if ui.startGlowOuter and ui.startGlowInner then
                local breathe = 0.5 + 0.5 * sin(idlePhase * 0.85)
                ui.startGlowOuter:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.12 + 0.28 * breathe)
                ui.startGlowInner:SetColorTexture(0.55 + 0.45 * breathe, 0.92 + 0.08 * breathe, 1.0, 0.42 + 0.46 * breathe)
                if ui.startBtn and ui.startBtn.rim then
                    ui.startBtn.rim:SetColorTexture(
                        H.clamp(CFG.ACCENT[1] + 0.30 * breathe, 0, 1),
                        H.clamp(CFG.ACCENT[2] + 0.16 * breathe, 0, 1),
                        1.0,
                        1
                    )
                end
            end
            if rebindLane ~= nil and ui.keyButtons and ui.keyButtons[rebindLane] then
                local pulse = 0.5 + 0.5 * sin(idlePhase * 2.6)
                ui.keyButtons[rebindLane].rim:SetColorTexture(1.0, 0.78 + 0.22 * pulse, 0.20, 1)
            end
        end)
    else
        H.stopIdleLoop()
    end
end

H.switchView = function(name)
    activeView = name
    rebindLane = nil
    if name ~= "result" and type(MG.HideClearPopup) == "function" then
        pcall(MG.HideClearPopup)
    end
    if name ~= "stage" then
        H.setCapture(false)
        if type(MG.ResetSession) == "function" then
            pcall(MG.ResetSession, "rhythm")
        end
    end
    if lobbyView then lobbyView:SetShown(name == "lobby") end
    if stageView then stageView:SetShown(name == "stage") end
    if resultView then resultView:SetShown(name == "result") end
    H.updateIdleLoop()
    if type(MG.SetStatus) == "function" then
        pcall(MG.SetStatus, Game.Status())
    end
end

H.refreshRankings = function()
    if type(MG.RefreshRankings) == "function" then
        local boardKey, subtitle, mode = Game.GetRankBoard()
        pcall(MG.RefreshRankings, boardKey, subtitle, mode)
    end
end

function H.syncTopLevelChip(diff)
    if type(MG.SetLevel) == "function" then
        pcall(MG.SetLevel, "rhythm", diff)
        return
    end
    local w = MG.window
    if w and type(w.levelChips) == "table" then
        for i = 1, #w.levelChips do
            local chip = w.levelChips[i]
            if chip and type(chip.SetActive) == "function" then
                chip:SetActive(chip.level == diff)
            end
        end
    end
end

function H.updateWindowBestText()
    local w = MG.window
    if w and w.best and type(w.best.SetText) == "function" then
        w.best:SetText(Game.BestText())
    end
end

-- ===========================================================================
-- PLAYFIELD VISUAL & GAMEPLAY LOGIC (VIEW B)
-- ===========================================================================
function H.hidePools()
    for i = 1, DIM.NOTE_POOL do pf.notePool[i]:Hide() end
    for i = 1, DIM.HOLD_POOL do
        pf.holdPool[i].body:Hide()
        pf.holdPool[i].cap:Hide()
    end
    for i = 1, DIM.GRID_POOL do pf.gridPool[i]:Hide() end
    pf.prevNoteCount = 0
    pf.prevHoldCount = 0
    pf.prevGridCount = 0
end

function H.updateStageKeyLabels()
    local mode = pf.mode or "5K"
    pf.keyToLane = H.buildKeyToLaneMap(mode)
    for laneId, cap in pairs(pf.laneCaps) do
        if cap and cap.text then
            local lbl, count = H.laneKeyLabel(mode, laneId, laneId == 6 and " " or "\n")
            if laneId == 6 then
                cap.text:SetText("[" .. lbl .. "] " .. H.L("KEY_PEDAL"))
                H.fitText(cap.text, max(100, (cap:GetWidth() or 160) - 8), 11, 10, true)
            else
                cap.text:SetText(lbl)
                H.fitText(cap.text, max(20, (cap:GetWidth() or 28) - 2), count > 1 and 11 or 12, 8, true)
                if cap.labelBg then cap.labelBg:SetHeight(count > 1 and 28 or 16) end
            end
        end
    end
    if pf.scratchCapKeyFS then
        pf.scratchCapKeyFS:SetText("[" .. H.laneKeyLabel(mode, 0) .. "]")
        H.fitText(pf.scratchCapKeyFS, 74, 12, 8, true)
    end
end

function H.updateStageLaneCover()
    if not pf.coverCurtain then return end
    local st = H.getState()
    local cov = st.laneCover or "none"
    local clipH = pf.clipH or 307
    local travelH = pf.travelH or 291
    local localJudgeY = pf.localJudgeY or 16
    local hwInnerW = pf.hwInnerW or 214

    if cov == "sudden" then
        local h = floor(travelH * 0.38)
        pf.coverCurtain:ClearAllPoints()
        pf.coverCurtain:SetPoint("TOPLEFT", pf.coverLayer, "TOPLEFT", 0, 0)
        pf.coverCurtain:SetSize(hwInnerW, h)
        pf.coverCurtain:Show()

        pf.coverEdge:ClearAllPoints()
        pf.coverEdge:SetPoint("BOTTOMLEFT", pf.coverCurtain, "BOTTOMLEFT", 0, 0)
        pf.coverEdge:SetSize(hwInnerW, 2)
        pf.coverEdge:Show()
    elseif cov == "hidden" then
        local h = floor(travelH * 0.32)
        local botY = localJudgeY + 10
        if botY + h > clipH then h = max(20, clipH - botY) end
        pf.coverCurtain:ClearAllPoints()
        pf.coverCurtain:SetPoint("BOTTOMLEFT", pf.coverLayer, "BOTTOMLEFT", 0, botY)
        pf.coverCurtain:SetSize(hwInnerW, h)
        pf.coverCurtain:Show()

        pf.coverEdge:ClearAllPoints()
        pf.coverEdge:SetPoint("TOPLEFT", pf.coverCurtain, "TOPLEFT", 0, 0)
        pf.coverEdge:SetSize(hwInnerW, 2)
        pf.coverEdge:Show()
    else
        pf.coverCurtain:Hide()
        pf.coverEdge:Hide()
    end
end

function H.adjustSpeed(delta)
    local st = H.getState()
    local oldSpeed = tonumber(st.speed) or 2.5
    local newSpeed = H.clamp(floor((oldSpeed + delta) * 4 + 0.5) / 4, 1.0, 6.0)
    st.speed = newSpeed
    if pf.spdVal then
        pf.spdVal:SetText(format("%.2fx", newSpeed))
    end
    if pf.session then
        pf.session.speed = newSpeed
        pf.session.scrollLeadMs = H.clamp(1800 / newSpeed, 280, 2200)
    end
    if activeView == "lobby" and ui.optSpdVal then
        ui.optSpdVal:SetText(format("%.2fx", newSpeed))
    end
end

function H.showJudgment(grade, timing)
    local key = type(grade) == "string" and grade:upper() or "KOOL"
    local gs = PAL.JUDGE[key] or PAL.JUDGE.KOOL
    pf.lastJudgeKey = key
    pf.judgeFS:SetText(gs.label)
    pf.judgeFS:SetTextColor(gs.r, gs.g, gs.b, 1)
    pf.judgeFS:SetAlpha(1)
    pf.judgeFS:Show()
    pf.judgeTimer = 0.58
    pf.judgePop = 1.0
    if pf.judgeHolder then
        pf.judgeHolder:Show()
        H.safeScale(pf.judgeHolder, 1.18)
    end

    local st = H.getState()
    local t = type(timing) == "string" and timing:upper() or ""
    if st.showFastSlow and (t == "FAST" or t == "SLOW") then
        if t == "FAST" then
            pf.timingFS:SetText("FAST")
            pf.timingFS:SetTextColor(0.32, 0.90, 1.00, 1)
        else
            pf.timingFS:SetText("SLOW")
            pf.timingFS:SetTextColor(1.00, 0.62, 0.24, 1)
        end
        pf.timingFS:SetAlpha(1)
        pf.timingFS:Show()
    else
        pf.timingFS:Hide()
    end
end

function H.triggerSpark(lane, grade)
    if lane == nil then return end
    local key = type(grade) == "string" and grade:upper() or "KOOL"
    local gs = PAL.JUDGE[key] or PAL.JUDGE.KOOL
    pf.sparkTimer[lane] = 1.0
    pf.ringTimer[lane] = 1.0
    pf.sparkColor[lane] = gs
    local sp = pf.laneSparks[lane]
    if sp then
        sp:SetVertexColor(gs.r, gs.g, gs.b, 1)
        sp:Show()
    end
    local rg = pf.laneRings[lane]
    if rg then
        rg:SetVertexColor(gs.r, gs.g, gs.b, 1)
        rg:Show()
    end
    if lane == 0 then
        pf.scratchRingTimer = 1.0
        if pf.deckHitRing then
            pf.deckHitRing:SetVertexColor(1.0, 0.56, 0.28, 1)
            pf.deckHitRing:Show()
        end
    elseif lane == 6 then
        pf.pedalFlashTimer = 1.0
    end
end

function H.boostVisualizer(lane, power)
    local p = power or 0.72
    local nBars = DIM.STAGE_VIS_BARS
    if lane == 6 then
        for b = 1, min(3, nBars) do
            pf.visEnergy[b] = min(1.0, (pf.visEnergy[b] or 0) + p)
        end
    elseif lane == 0 then
        for b = max(1, nBars - 2), nBars do
            pf.visEnergy[b] = min(1.0, (pf.visEnergy[b] or 0) + p)
        end
    else
        local idx = H.clamp(floor(((tonumber(lane) or 3) / 7) * nBars + 0.5), 1, nBars)
        pf.visEnergy[idx] = min(1.0, (pf.visEnergy[idx] or 0) + p)
        if idx > 1 then pf.visEnergy[idx - 1] = min(1.0, (pf.visEnergy[idx - 1] or 0) + p * 0.5) end
        if idx < nBars then pf.visEnergy[idx + 1] = min(1.0, (pf.visEnergy[idx + 1] or 0) + p * 0.5) end
    end
end

function H.buildResultPayload(cleared)
    local s = pf.session
    local res = (s and type(s.GetResult) == "function") and s:GetResult() or {}
    if type(res) ~= "table" then res = {} end
    local counts = res.counts or (s and s.counts) or {}
    local kool = H.getCount(counts, "KOOL", "kool")
    local cool = H.getCount(counts, "COOL", "cool")
    local good = H.getCount(counts, "GOOD", "good")
    local miss = H.getCount(counts, "MISS", "miss")
    local fail = H.getCount(counts, "FAIL", "fail")
    local total = res.totalNotes or (kool + cool + good + miss + fail)

    if res.score == nil then res.score = s and s.score or 0 end
    if res.accuracy == nil then
        res.accuracy = (s and type(s.GetAccuracy) == "function") and s:GetAccuracy() or 0
    end
    if res.grade == nil then
        res.grade = (s and type(s.GetGrade) == "function") and s:GetGrade() or (cleared and "C" or "F")
    end
    if res.maxCombo == nil then res.maxCombo = s and s.maxCombo or 0 end
    if res.groove == nil then res.groove = s and s.groove or 0 end
    if res.cleared == nil then res.cleared = cleared and true or false end
    if res.failed == nil then res.failed = not res.cleared end
    if res.fullCombo == nil then
        res.fullCombo = res.cleared and total > 0 and miss == 0 and fail == 0
    end
    if res.allKool == nil then
        res.allKool = res.fullCombo and cool == 0 and good == 0 and kool > 0
    end
    res.counts = { KOOL = kool, COOL = cool, GOOD = good, MISS = miss, FAIL = fail }
    local fastVal = tonumber(res.fastCount) or tonumber(res.fast) or (s and tonumber(s.fastCount)) or pf.fastCount
    local slowVal = tonumber(res.slowCount) or tonumber(res.slow) or (s and tonumber(s.slowCount)) or pf.slowCount
    res.fastCount = fastVal
    res.slowCount = slowVal
    res.fast = fastVal
    res.slow = slowVal
    res.totalNotes = total
    res.song = res.song or pf.song
    res.songId = (pf.song and pf.song.id) or res.songId or ""
    res.mode = res.mode or pf.mode
    res.difficulty = res.difficulty or pf.difficulty
    res.autoPlay = (pf.stageOpts and pf.stageOpts.autoPlay) and true or false
    res.noFail = (pf.stageOpts and pf.stageOpts.noFail) and true or false
    return res
end

function H.finishStage(cleared)
    if pf.finishGuard then return end
    pf.finishGuard = true
    pf.active = false
    if stageView then stageView:SetScript("OnUpdate", nil) end
    H.stopTrackAudio()

    if cleared then
        H.playSfx("clear")
    else
        H.playSfx("fail")
    end

    local result = H.buildResultPayload(cleared)
    local isNewBest, rec = false, nil
    if pf.song then
        local prevRec = H.getRecord(pf.song.id, pf.mode, pf.difficulty)
        local prevBest = prevRec and H.safeScoreInt(prevRec.score) or 0
        result.prevBestScore = prevBest
        result.scoreDelta = H.safeScoreInt(result.score) - prevBest
        if cleared and not result.autoPlay and not result.noFail then
            isNewBest, rec = H.saveRecord(pf.song.id, pf.mode, pf.difficulty, result)
            if MG.Rankings and type(MG.Rankings.SubmitRhythm) == "function" then
                pcall(MG.Rankings.SubmitRhythm, pf.song.id, pf.mode, pf.difficulty, result)
            end
        else
            rec = prevRec
        end
    end
    if type(MG.ResetSession) == "function" then
        pcall(MG.ResetSession, "rhythm")
    end
    H.setCapture(false)
    H.refreshRankings()
    H.showResultView(result, isNewBest, rec)
    if cleared and type(MG.ShowClearPopup) == "function" then
        local T = MG.T
        local fmtScore = type(MG.FormatScore) == "function" and MG.FormatScore or function(v) return tostring(H.safeScoreInt(v)) end
        local scoreStr = fmtScore(H.safeScoreInt(result.score))
        local accVal = tonumber(result.accuracy) or 0
        local grade = tostring(result.grade or "C")
        local metricVal = format("%s · %.1f%% (%s)", scoreStr, accVal, grade)
        local bestStr = H.L("NO_RECORD")
        if rec and (tonumber(rec.score) or 0) > 0 then
            bestStr = format("%s (%s)", fmtScore(H.safeScoreInt(rec.score)), tostring(rec.grade or "C"))
        end
        local badgeText = nil
        if isNewBest then
            badgeText = T("clearNewBest")
        elseif result.allKool then
            badgeText = "★ " .. H.L("ALL_KOOL") .. " ★"
        elseif result.fullCombo then
            badgeText = "★ " .. H.L("FULL_COMBO") .. " ★"
        end
        local rankValue, rankColor = nil, nil
        if result.autoPlay then
            rankValue = H.L("AUTO_UNRANKED")
            rankColor = { 0.84, 0.64, 1.00 }
        elseif result.noFail then
            rankValue = H.L("NOFAIL_UNRANKED")
            rankColor = { 0.54, 0.92, 0.74 }
        end
        local songTitle = H.getSongTitle(pf.song)
        local diffLabel = T(pf.difficulty)
        local sub = (songTitle ~= "" and (songTitle .. " · ") or "") .. tostring(pf.mode or "5K") .. " · " .. diffLabel
        local bk = select(1, Game.GetRankBoard(pf.difficulty))
        pcall(MG.ShowClearPopup, {
            gameKey = "rhythm",
            level = pf.difficulty,
            isNewBest = isNewBest,
            isDaily = false,
            accent = (isNewBest or result.allKool or grade == "S+") and "gold" or "green",
            subtitle = sub,
            badgeText = badgeText,
            metricLabel = T("clearScoreLbl"),
            metricValue = metricVal,
            bestLabel = T("clearBestLbl"),
            bestValue = bestStr,
            rankBoard = bk,
            rankValue = rankValue,
            rankColor = rankColor,
            primaryLabel = T("clearNewGame"),
            onPrimary = function() H.startSelectedStage() end,
            afterNextDiff = function() H.startSelectedStage() end,
            dismissLabel = T("clearClose"),
        })
    elseif type(MG.HideClearPopup) == "function" then
        pcall(MG.HideClearPopup)
    end
end

function H.handleEngineEvent(ev)
    if type(ev) ~= "table" then return end
    local kind = ev.kind
    local lane = ev.lane
    if kind == "hit" then
        local gUp = type(ev.grade) == "string" and ev.grade:upper() or "KOOL"
        local tUp = type(ev.timing) == "string" and ev.timing:upper() or ""
        if gUp == "MISS" or gUp == "FAIL" then
            H.playSfx("miss")
            pf.dangerFlash = 0.35
        else
            if lane == 0 then
                H.playSfx("hit_scratch")
                pf.scratchBoost = 1.0
            elseif lane == 6 then
                H.playSfx("hit_pedal")
            else
                H.playSfx("hit_key")
            end
            if lane ~= nil then
                pf.autoFlash[lane] = 0.12
                pf.beamAlpha[lane] = max(pf.beamAlpha[lane] or 0, (lane == 6) and 0.52 or 0.78)
            end
            H.triggerSpark(lane, gUp)
            H.boostVisualizer(lane, 0.68)
            pf.comboPop = 1.0
        end
        if tUp == "FAST" then
            pf.fastCount = pf.fastCount + 1
        elseif tUp == "SLOW" then
            pf.slowCount = pf.slowCount + 1
        end
        H.showJudgment(gUp, tUp)
    elseif kind == "holdTick" then
        if lane ~= nil then
            pf.autoFlash[lane] = 0.14
            pf.beamAlpha[lane] = max(pf.beamAlpha[lane] or 0, (lane == 6) and 0.44 or 0.68)
            H.triggerSpark(lane, "KOOL")
            H.boostVisualizer(lane, 0.36)
        end
        pf.comboPop = 0.75
    elseif kind == "release" then
        if ev.grade then
            local g = ev.grade:upper()
            H.showJudgment(g, ev.timing)
            if g == "MISS" or g == "FAIL" then
                H.playSfx("miss")
                pf.dangerFlash = 0.35
            else
                H.triggerSpark(lane, g)
            end
        end
    elseif kind == "miss" or kind == "fail" then
        H.playSfx("miss")
        H.showJudgment(ev.grade or (kind == "fail" and "FAIL" or "MISS"), nil)
        pf.dangerFlash = 0.45
    elseif kind == "stageClear" then
        H.finishStage(true)
    elseif kind == "stageFail" then
        H.finishStage(false)
    end
end

-- With two keys on a lane, letting one go must not end a long note the other one still holds
function H.isLaneHeld(lane)
    local padMap = PAD_BINDS[pf.mode]
    for key, down in pairs(pf.heldKeys) do
        if down and (H.resolveKeyLane(key) == lane or (padMap and padMap[key] == lane)) then return true end
    end
    return false
end

function H.triggerManualLane(lane, isDown)
    if not pf.active or not pf.session then return end
    if pf.stageOpts and pf.stageOpts.autoPlay then return end
    local tMs = H.nowMs()
    if isDown then
        pf.beamAlpha[lane] = (lane == 6) and 0.48 or 0.74
        if lane == 0 then pf.scratchBoost = max(pf.scratchBoost, 0.72) end
        if lane == 6 then pf.pedalFlashTimer = max(pf.pedalFlashTimer, 0.55) end
        local ev = pf.session:PressLane(lane, tMs)
        if ev then H.handleEngineEvent(ev) end
    else
        local ev = pf.session:ReleaseLane(lane, tMs)
        if ev then H.handleEngineEvent(ev) end
    end
end

function H.resolveKeyLane(upper)
    local map = pf.keyToLane
    if not map then return nil end
    local lane = map[upper]
    if lane ~= nil then return lane end
    if upper == "LSHIFT" or upper == "RSHIFT" then
        return map["SHIFT"]
    elseif upper == "SHIFT" then
        return map["LSHIFT"] or map["RSHIFT"]
    elseif upper == "LCTRL" or upper == "RCTRL" then
        return map["CTRL"]
    elseif upper == "CTRL" then
        return map["LCTRL"] or map["RCTRL"]
    elseif upper == "LALT" or upper == "RALT" then
        return map["ALT"]
    elseif upper == "ALT" then
        return map["LALT"] or map["RALT"]
    end
    return nil
end

H.configurePlayfieldMode = function(mode)
    pf.mode = H.normalizeMode(mode)
    local cols = H.getKeyColumns(pf.mode)
    local showScratch = H.hasScratch(pf.mode)
    local showPedal = H.hasPedal(pf.mode)

    pf.deck:Show()
    if pf.turntableWidgets then
        for i = 1, #pf.turntableWidgets do
            pf.turntableWidgets[i]:SetShown(showScratch)
        end
    end
    if not showScratch and pf.deckHitRing then
        pf.deckHitRing:Hide()
    end
    if pf.deck4kHead then
        pf.deck4kHead:SetShown(not showScratch)
    end

    local hwHeight = 358
    local judgeY = showPedal and 64 or 50
    local capBottomY = showPedal and 25 or 8
    local capHeight = showPedal and 34 or 36
    local localJudgeY = 16
    local clipBottomY = judgeY - localJudgeY
    local clipTopInset = 3
    local clipH = hwHeight - clipBottomY - clipTopInset
    local travelH = clipH - localJudgeY

    pf.judgeY = judgeY
    pf.localJudgeY = localJudgeY
    pf.clipH = clipH
    pf.travelH = travelH

    for i = 1, #CFG.ALL_COLUMN_LANES do
        local lid = CFG.ALL_COLUMN_LANES[i]
        pf.laneBgTex[lid]:Hide()
        pf.laneDivTex[lid]:Hide()
        pf.laneCaps[lid]:Hide()
        pf.laneBeams[lid]:Hide()
        pf.laneSparks[lid]:Hide()
        if pf.laneRings[lid] then pf.laneRings[lid]:Hide() end
        pf.laneGeo[lid] = nil
    end
    pf.laneBeams[6]:Hide()
    pf.laneSparks[6]:Hide()
    if pf.laneRings[6] then pf.laneRings[6]:Hide() end
    if pf.pedalFlashBar then pf.pedalFlashBar:Hide() end
    pf.laneCaps[6]:Hide()

    local curX = 0
    local pedalLeftX, pedalRightX = nil, nil
    for idx = 1, #cols do
        local laneId = cols[idx]
        local colW
        if pf.mode == "4K" then
            colW = 50
        elseif pf.mode == "7K" then
            colW = (laneId == 0) and 30 or 32
        else
            colW = (laneId == 0) and 34 or 36
        end

        local vis = H.getLaneVisual(pf.mode, laneId)
        pf.laneGeo[laneId] = {
            x = curX,
            w = colW,
            cx = curX + colW * 0.5,
            vis = vis,
            noteTex = vis.noteTex,
        }
        if laneId ~= 0 then
            if not pedalLeftX then pedalLeftX = curX end
            pedalRightX = curX + colW
        end

        local bg = pf.laneBgTex[laneId]
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", pf.laneBgLayer, "TOPLEFT", curX, 0)
        bg:SetPoint("BOTTOMLEFT", pf.laneBgLayer, "BOTTOMLEFT", curX, 0)
        bg:SetWidth(colW)
        bg:SetColorTexture(vis.bg[1], vis.bg[2], vis.bg[3], 0.88)
        bg:Show()

        local div = pf.laneDivTex[laneId]
        if idx < #cols then
            div:ClearAllPoints()
            div:SetPoint("TOPLEFT", pf.laneBgLayer, "TOPLEFT", curX + colW - 1, 0)
            div:SetPoint("BOTTOMLEFT", pf.laneBgLayer, "BOTTOMLEFT", curX + colW - 1, 0)
            div:SetWidth(1)
            div:Show()
        else
            div:Hide()
        end

        local cap = pf.laneCaps[laneId]
        cap:ClearAllPoints()
        cap:SetPoint("BOTTOMLEFT", pf.fxLayer, "BOTTOMLEFT", 4 + curX + 2, capBottomY)
        cap:SetSize(colW - 4, capHeight)
        cap.baseX = 4 + curX + 2
        cap.baseY = capBottomY
        cap._depressed = false
        cap.vis = vis
        cap.tex:SetTexture(vis.capTex)
        cap.tex:SetVertexColor(0.76, 0.76, 0.76, 1)
        cap.litOverlay:SetColorTexture(vis.rim[1], vis.rim[2], vis.rim[3], 0)
        cap.litOverlay:Hide()
        if laneId == 0 then
            cap.text:SetTextColor(1, 0.90, 0.82)
        elseif H.isBlueLane(pf.mode, laneId) then
            cap.text:SetTextColor(0.84, 0.98, 1.00)
        elseif laneId == 7 then
            cap.text:SetTextColor(0.94, 0.86, 1.00)
        else
            cap.text:SetTextColor(0.98, 0.99, 1.00)
        end
        cap:Show()

        local beam = pf.laneBeams[laneId]
        beam:ClearAllPoints()
        beam:SetPoint("BOTTOMLEFT", pf.fxLayer, "BOTTOMLEFT", 4 + curX, judgeY)
        beam:SetSize(colW, 165)
        beam:SetVertexColor(vis.beam[1], vis.beam[2], vis.beam[3], 0)
        beam:Show()

        local spark = pf.laneSparks[laneId]
        spark:ClearAllPoints()
        spark:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + curX + colW * 0.5, judgeY)
        spark:SetSize(42, 42)
        spark:SetAlpha(0)
        spark:Hide()

        local ring = pf.laneRings[laneId]
        if ring then
            ring:ClearAllPoints()
            ring:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + curX + colW * 0.5, judgeY)
            ring:SetSize(28, 28)
            ring:SetAlpha(0)
            ring:Hide()
        end

        curX = curX + colW
    end

    local innerW = curX
    local totalHwW = innerW + 8
    pf.hwInnerW = innerW
    pf.pedalLeftX = pedalLeftX or 0
    pf.pedalSpanW = max(40, (pedalRightX or innerW) - (pedalLeftX or 0))

    -- Center highway cleanly between Left Deck (x=0..96) and Right Panel (x=356..460)
    local hwX = floor((96 + 356 - totalHwW) * 0.5)
    pf.highway:ClearAllPoints()
    pf.highway:SetPoint("BOTTOMLEFT", pf.body, "BOTTOMLEFT", hwX, 0)
    pf.highway:SetSize(totalHwW, hwHeight)

    pf.noteClip:ClearAllPoints()
    pf.noteClip:SetPoint("BOTTOMLEFT", pf.highway, "BOTTOMLEFT", 4, clipBottomY)
    pf.noteClip:SetSize(innerW, clipH)

    pf.judgeGlow:ClearAllPoints()
    pf.judgeGlow:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + innerW * 0.5, judgeY)
    pf.judgeGlow:SetSize(innerW, 13)

    pf.judgeBar:ClearAllPoints()
    pf.judgeBar:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + innerW * 0.5, judgeY)
    pf.judgeBar:SetSize(innerW + 6, 18)

    if showPedal then
        local pCap = pf.laneCaps[6]
        pCap:ClearAllPoints()
        pCap:SetPoint("BOTTOMLEFT", pf.fxLayer, "BOTTOMLEFT", 4 + pf.pedalLeftX + 2, 4)
        pCap:SetSize(pf.pedalSpanW - 4, 19)
        pCap.baseX = 4 + pf.pedalLeftX + 2
        pCap.baseY = 4
        pCap._depressed = false
        pCap.vis = H.getLaneVisual(pf.mode, 6)
        pCap.tex:SetTexture(pCap.vis.capTex)
        pCap.tex:SetVertexColor(0.76, 0.76, 0.76, 1)
        pCap.litOverlay:Hide()
        if pf.pedalLblBg then
            pf.pedalLblBg:SetSize(min(132, pf.pedalSpanW - 10), 15)
        end
        pCap:Show()

        local pBeam = pf.laneBeams[6]
        pBeam:ClearAllPoints()
        pBeam:SetPoint("BOTTOMLEFT", pf.fxLayer, "BOTTOMLEFT", 4 + pf.pedalLeftX, judgeY)
        pBeam:SetSize(pf.pedalSpanW, 100)
        pBeam:SetVertexColor(1.00, 0.80, 0.24, 0)
        pBeam:Show()

        local pSpark = pf.laneSparks[6]
        pSpark:ClearAllPoints()
        pSpark:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + pf.pedalLeftX + pf.pedalSpanW * 0.5, judgeY)
        pSpark:SetSize(pf.pedalSpanW + 20, 40)
        pSpark:SetAlpha(0)
        pSpark:Hide()

        local pRing = pf.laneRings[6]
        if pRing then
            pRing:ClearAllPoints()
            pRing:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + pf.pedalLeftX + pf.pedalSpanW * 0.5, judgeY)
            pRing:SetSize(pf.pedalSpanW, 28)
            pRing:SetAlpha(0)
            pRing:Hide()
        end

        if pf.pedalFlashBar then
            pf.pedalFlashBar:ClearAllPoints()
            pf.pedalFlashBar:SetPoint("CENTER", pf.fxLayer, "BOTTOMLEFT", 4 + pf.pedalLeftX + pf.pedalSpanW * 0.5, judgeY)
            pf.pedalFlashBar:SetSize(pf.pedalSpanW + 4, 20)
            pf.pedalFlashBar:Hide()
        end
    end

    H.updateStageKeyLabels()
    H.updateStageLaneCover()
end

H.stopStage = function(reason, silent)
    local wasActive = pf.active
    pf.active = false
    if stageView then stageView:SetScript("OnUpdate", nil) end
    H.stopTrackAudio()
    if pf.session and type(pf.session.Stop) == "function" then
        pcall(pf.session.Stop, pf.session, false)
    end
    pf.session = nil
    H.hidePools()
    if pf.judgeFS then pf.judgeFS:Hide() end
    if pf.judgeHolder then pf.judgeHolder:Hide() end
    if pf.timingFS then pf.timingFS:Hide() end
    if pf.comboHolder then pf.comboHolder:Hide() end
    if pf.countFS then pf.countFS:Hide() end
    if pf.deckHitRing then pf.deckHitRing:Hide() end
    if pf.pedalFlashBar then pf.pedalFlashBar:Hide() end
    if pf.dangerEdges then
        for i = 1, #pf.dangerEdges do pf.dangerEdges[i]:Hide() end
    end
    for k in pairs(pf.heldKeys) do pf.heldKeys[k] = nil end
    H.setCapture(false)
    if type(MG.ResetSession) == "function" then
        pcall(MG.ResetSession, "rhythm")
    end
    if wasActive and not silent then
        H.switchView("lobby")
        H.refreshLobby()
        if reason == "combat" then
            H.showToast(H.L("RESUME_HINT"), 1.0, 0.68, 0.28)
        elseif reason == "fishing" then
            H.showToast(H.L("PAUSED_FISHING"), 1.0, 0.82, 0.34)
        end
    end
end

-- ===========================================================================
-- REAL-TIME STAGE RENDER HELPERS (SPLIT CLEANLY FOR LUA 5.1 LOCAL BUDGET)
-- ===========================================================================
function H.updateStageCountdown(songMs, beatMs)
    if songMs >= 0 and songMs < beatMs * 4.35 then
        local beatIdx = floor(songMs / beatMs)
        if beatIdx >= 0 and beatIdx <= 3 then
            if beatIdx ~= pf.lastCountdownBeat then
                pf.lastCountdownBeat = beatIdx
                if beatIdx < 3 then
                    pf.countFS:SetText(tostring(3 - beatIdx))
                    pf.countFS:SetTextColor(1.0, 0.88, 0.32, 1)
                    H.playSfx("tick")
                else
                    pf.countFS:SetText("GO!")
                    pf.countFS:SetTextColor(0.36, 0.96, 1.00, 1)
                    H.playSfx("go")
                end
                pf.countFS:Show()
            end
            local frac = (songMs - beatIdx * beatMs) / beatMs
            local fade = 1.0 - max(0, (frac - 0.55) / 0.45)
            pf.countFS:SetAlpha(H.clamp(fade, 0, 1))
        else
            local over = (songMs - beatMs * 4.0) / (beatMs * 0.35)
            pf.countFS:SetAlpha(H.clamp(1.0 - over, 0, 1))
        end
    elseif pf.countFS:IsShown() then
        pf.countFS:Hide()
    end
end

function H.updateStageTurntable(dt, songMs, bpm, beatMs, beatPulse, session)
    if not pf.deck:IsShown() then return end

    local activeBeat = floor(max(0, songMs) / beatMs) % 4 + 1
    for i = 1, 4 do
        local led = pf.beatLeds[i]
        if i == activeBeat then
            if i == 1 then
                led:SetColorTexture(1.00, 0.82, 0.28, 1)
            else
                led:SetColorTexture(0.32, 0.88, 1.00, 1)
            end
        else
            led:SetColorTexture(0.18, 0.26, 0.34, 0.75)
        end
    end

    if not (pf.turntableBase and pf.turntableBase:IsShown()) then return end

    local scratchDown = (session.laneDown and session.laneDown[0]) or ((pf.autoFlash[0] or 0) > 0)
    if scratchDown then
        pf.scratchBoost = max(pf.scratchBoost, 0.85)
    else
        pf.scratchBoost = max(0, pf.scratchBoost - dt * 3.6)
    end
    local baseOmega = (bpm / 60) * 1.45
    local spinVel = baseOmega + pf.scratchBoost * 8.5
    pf.vinylAngle = (pf.vinylAngle - dt * spinVel) % (pi * 2)
    H.safeRotate(pf.vinyl, pf.vinylAngle)

    if pf.scratchRingTimer > 0 then
        pf.scratchRingTimer = max(0, pf.scratchRingTimer - dt * 4.2)
        if pf.deckHitRing then
            local prog = 1.0 - pf.scratchRingTimer
            local sz = 58 + prog * 36
            pf.deckHitRing:SetSize(sz, sz)
            pf.deckHitRing:SetVertexColor(1.0, 0.56 + 0.34 * prog, 0.28 + 0.42 * prog, pf.scratchRingTimer * pf.scratchRingTimer)
            pf.deckHitRing:Show()
        end
    elseif pf.deckHitRing and pf.deckHitRing:IsShown() then
        pf.deckHitRing:Hide()
    end

    if pf.scratchBoost > 0.05 then
        local b = pf.scratchBoost
        pf.deckGlow:SetVertexColor(1.0, 0.38 + 0.25 * (1 - b), 0.22, 0.36 + 0.55 * b)
        pf.scratchCapTex:SetVertexColor(1.0, 1.0, 1.0, 1)
        pf.scratchCapRim:SetColorTexture(1.0, 0.72, 0.36, 1)
        if pf.scratchCapLit then
            pf.scratchCapLit:SetColorTexture(1.0, 0.52, 0.28, 0.22 + 0.22 * b)
            pf.scratchCapLit:Show()
        end
        if pf.scratchCap and pf.scratchCapBaseY and not pf.scratchCap._depressed then
            pf.scratchCap._depressed = true
            pf.scratchCap:ClearAllPoints()
            pf.scratchCap:SetPoint("TOP", pf.turntableBase, "BOTTOM", 0, pf.scratchCapBaseY - 2)
        end
    else
        pf.deckGlow:SetVertexColor(0.29, 0.78, 0.91, 0.18 + 0.24 * beatPulse)
        pf.scratchCapTex:SetVertexColor(0.76, 0.76, 0.76, 1)
        pf.scratchCapRim:SetColorTexture(0.92, 0.40, 0.28, 0.80)
        if pf.scratchCapLit and pf.scratchCapLit:IsShown() then
            pf.scratchCapLit:Hide()
        end
        if pf.scratchCap and pf.scratchCapBaseY and pf.scratchCap._depressed then
            pf.scratchCap._depressed = false
            pf.scratchCap:ClearAllPoints()
            pf.scratchCap:SetPoint("TOP", pf.turntableBase, "BOTTOM", 0, pf.scratchCapBaseY)
        end
    end
end

function H.updateStageGridAndNotes(tMs, songMs, beatMs, leadMs, session)
    local clipH = pf.clipH or 307
    local travelH = pf.travelH or 291
    local localJudgeY = pf.localJudgeY or 16
    local hwInnerW = pf.hwInnerW or 214

    -- Beat & Measure Grid Lines
    local firstBeat = floor((songMs - 160) / beatMs)
    if firstBeat < 0 then firstBeat = 0 end
    local gridIdx = 0
    for b = firstBeat, firstBeat + DIM.GRID_POOL - 1 do
        local bt = b * beatMs
        local y = localJudgeY + ((bt - songMs) / leadMs) * travelH
        if y > clipH + 2 then break end
        if y >= 0 then
            gridIdx = gridIdx + 1
            local line = pf.gridPool[gridIdx]
            if not line then break end
            line:ClearAllPoints()
            line:SetPoint("BOTTOMLEFT", pf.gridLayer, "BOTTOMLEFT", 0, floor(y + 0.5))
            if b % 4 == 0 then
                line:SetSize(hwInnerW, 2)
                line:SetColorTexture(0.46, 0.82, 0.98, 0.44)
            else
                line:SetSize(hwInnerW, 1)
                line:SetColorTexture(0.32, 0.48, 0.62, 0.20)
            end
            line:Show()
        end
    end
    for i = gridIdx + 1, pf.prevGridCount do
        pf.gridPool[i]:Hide()
    end
    pf.prevGridCount = gridIdx

    -- Pooled Notes & Hold Bodies
    local visible = session:GetVisibleNotes(220, leadMs + 140)
    local noteIdx, holdIdx = 0, 0
    if type(visible) == "table" then
        for i = 1, #visible do
            local n = visible[i]
            local st = n and n.state
            if n and st ~= "hit" and st ~= "done" and st ~= "completed" and st ~= "cleared" then
                local lane = n.lane
                local durMs = tonumber(n.durMs) or 0
                local isHold = durMs > 0
                local isHolding = (st == "holding")
                local isMissed = (st == "missed" or st == "broken" or st == "failed")
                local x, w, texPath, holdRgb

                if lane == 6 then
                    x = pf.pedalLeftX + 2
                    w = pf.pedalSpanW - 4
                    texPath = MEDIA .. "NotePedal"
                    holdRgb = H.getLaneVisual(pf.mode, 6).hold
                else
                    local geo = pf.laneGeo[lane]
                    if geo then
                        x = geo.x + 2
                        w = geo.w - 4
                        texPath = geo.noteTex
                        holdRgb = geo.vis.hold
                    end
                end

                if x and w then
                    local headY = localJudgeY + ((n.timeMs - songMs) / leadMs) * travelH
                    if isHold and isHolding then headY = localJudgeY end

                    if isHold and holdIdx < DIM.HOLD_POOL then
                        local endMs = n.endMs or (n.timeMs + durMs)
                        local tailY = localJudgeY + ((endMs - songMs) / leadMs) * travelH
                        if tailY > 0 and headY < clipH + 8 then
                            local drawBot = max(0, headY)
                            local drawTop = min(clipH + 4, tailY)
                            local bodyH = drawTop - drawBot
                            if bodyH > 1 then
                                holdIdx = holdIdx + 1
                                local hp = pf.holdPool[holdIdx]
                                local bw = (lane == 6) and max(12, w - 12) or max(10, floor(w * 0.56))
                                local bx = x + floor((w - bw) * 0.5)
                                hp.body:ClearAllPoints()
                                hp.body:SetPoint("BOTTOMLEFT", pf.holdLayer, "BOTTOMLEFT", bx, drawBot)
                                hp.body:SetSize(bw, bodyH)
                                local ha = isMissed and 0.28 or (isHolding and (0.86 + 0.12 * sin(tMs * 0.025)) or 0.80)
                                hp.body:SetVertexColor(holdRgb[1], holdRgb[2], holdRgb[3], ha)
                                hp.body:Show()

                                if tailY <= clipH + 2 and tailY >= 2 then
                                    hp.cap:ClearAllPoints()
                                    hp.cap:SetPoint("BOTTOMLEFT", pf.holdLayer, "BOTTOMLEFT", bx, drawTop - 3)
                                    hp.cap:SetSize(bw, 4)
                                    hp.cap:SetColorTexture(1, 1, 1, isMissed and 0.28 or 0.92)
                                    hp.cap:Show()
                                else
                                    hp.cap:Hide()
                                end
                            end
                        end
                    end

                    if noteIdx < DIM.NOTE_POOL and not (isMissed and not isHold) then
                        local noteH = 14
                        if headY >= -noteH and headY <= clipH + noteH then
                            noteIdx = noteIdx + 1
                            local nt = pf.notePool[noteIdx]
                            if nt._texPath ~= texPath then
                                nt:SetTexture(texPath)
                                nt._texPath = texPath
                            end
                            nt:ClearAllPoints()
                            nt:SetPoint("BOTTOMLEFT", pf.noteLayer, "BOTTOMLEFT", x, floor(headY - noteH * 0.5 + 0.5))
                            nt:SetSize(w, noteH)
                            nt:SetAlpha(isMissed and 0.30 or 1.0)
                            nt:Show()
                        end
                    end
                end
            end
        end
    end

    for i = noteIdx + 1, pf.prevNoteCount do pf.notePool[i]:Hide() end
    for i = holdIdx + 1, pf.prevHoldCount do
        pf.holdPool[i].body:Hide()
        pf.holdPool[i].cap:Hide()
    end
    pf.prevNoteCount = noteIdx
    pf.prevHoldCount = holdIdx
end

function H.updateStageLanesAndFx(dt, tMs, beatPulse, session)
    local laneDown = session.laneDown
    local activeLanes = H.getModeLanes(pf.mode)

    if pf.pedalFlashTimer > 0 then
        pf.pedalFlashTimer = max(0, pf.pedalFlashTimer - dt * 4.4)
        if pf.pedalFlashBar then
            local pt = pf.pedalFlashTimer
            pf.pedalFlashBar:SetColorTexture(1.00, 0.86, 0.26, 0.52 * pt)
            pf.pedalFlashBar:Show()
        end
    elseif pf.pedalFlashBar and pf.pedalFlashBar:IsShown() then
        pf.pedalFlashBar:Hide()
    end

    for i = 1, #activeLanes do
        local lid = activeLanes[i]
        local af = pf.autoFlash[lid] or 0
        if af > 0 then
            af = max(0, af - dt)
            pf.autoFlash[lid] = af
        end
        local isDown = (laneDown and laneDown[lid] == true) or af > 0

        local ba = pf.beamAlpha[lid] or 0
        if isDown then
            ba = max(ba, (lid == 6) and 0.45 or 0.72)
        else
            ba = max(0, ba - dt * 4.4)
        end
        pf.beamAlpha[lid] = ba
        local beam = pf.laneBeams[lid]
        if beam then
            local vis = (pf.laneGeo[lid] and pf.laneGeo[lid].vis) or H.getLaneVisual(pf.mode, lid)
            beam:SetVertexColor(vis.beam[1], vis.beam[2], vis.beam[3], ba)
        end

        local cap = pf.laneCaps[lid]
        if cap and cap:IsShown() and cap.vis then
            local vis = cap.vis
            local pedalGlow = (lid == 6 and pf.pedalFlashTimer > 0.05)
            if isDown or pedalGlow then
                cap.tex:SetVertexColor(1.0, 1.0, 1.0, 1)
                if cap.litOverlay then
                    local la = (lid == 6) and (0.28 + 0.34 * pf.pedalFlashTimer) or 0.24
                    cap.litOverlay:SetColorTexture(vis.rim[1], vis.rim[2], vis.rim[3], la)
                    cap.litOverlay:Show()
                end
            else
                cap.tex:SetVertexColor(0.76, 0.76, 0.76, 1)
                if cap.litOverlay and cap.litOverlay:IsShown() then
                    cap.litOverlay:Hide()
                end
            end
            if cap.baseX and cap.baseY then
                local wantDown = isDown and true or false
                if cap._depressed ~= wantDown then
                    cap._depressed = wantDown
                    cap:ClearAllPoints()
                    cap:SetPoint("BOTTOMLEFT", pf.fxLayer, "BOTTOMLEFT", cap.baseX, wantDown and (cap.baseY - 2) or cap.baseY)
                end
            end
        end

        local st = pf.sparkTimer[lid] or 0
        local sp = pf.laneSparks[lid]
        if sp then
            if st > 0 then
                st = max(0, st - dt * 4.8)
                pf.sparkTimer[lid] = st
                local prog = 1.0 - st
                local sc = pf.sparkColor[lid] or PAL.JUDGE.KOOL
                if lid == 6 then
                    sp:SetSize(pf.pedalSpanW + 18 + prog * 30, 34 + prog * 24)
                else
                    local sz = 36 + prog * 38
                    sp:SetSize(sz, sz)
                end
                sp:SetVertexColor(sc.r, sc.g, sc.b, st)
                sp:Show()
            elseif sp:IsShown() then
                sp:Hide()
            end
        end

        local rt = pf.ringTimer[lid] or 0
        local rg = pf.laneRings[lid]
        if rg then
            if rt > 0 then
                rt = max(0, rt - dt * 4.2)
                pf.ringTimer[lid] = rt
                local prog = 1.0 - rt
                local sc = pf.sparkColor[lid] or PAL.JUDGE.KOOL
                if lid == 6 then
                    rg:SetSize(pf.pedalSpanW * (0.62 + 0.50 * prog) + 22, 22 + prog * 40)
                else
                    local sz = 28 + prog * 56
                    rg:SetSize(sz, sz)
                end
                rg:SetVertexColor(sc.r, sc.g, sc.b, rt * rt)
                rg:Show()
            elseif rg:IsShown() then
                rg:Hide()
            end
        end
    end

    -- FEVER Neon Highway Rails & Laser JudgeBar Pulse
    local feverMult = (type(session.GetFeverMultiplier) == "function" and session:GetFeverMultiplier())
        or (tonumber(session.fever) or 1)
    pf.feverPulse = (pf.feverPulse + dt * (2.6 + feverMult * 1.5)) % (pi * 2)
    local fWave = 0.5 + 0.5 * sin(pf.feverPulse)
    local jbR, jbG, jbB, jbA
    if feverMult >= 4 then
        local rr, gg, bb = 1.0, 0.34 + 0.50 * fWave, 0.86 - 0.56 * fWave
        pf.railL:SetColorTexture(rr, gg, bb, 1)
        pf.railR:SetColorTexture(rr, gg, bb, 1)
        if pf.railGlowL then
            pf.railGlowL:SetColorTexture(rr, gg, bb, 0.24 + 0.22 * fWave)
            pf.railGlowR:SetColorTexture(rr, gg, bb, 0.24 + 0.22 * fWave)
        end
        pf.judgeGlow:SetVertexColor(rr, gg, bb, 0.44 + 0.30 * max(fWave, beatPulse))
        jbR, jbG, jbB, jbA = 1.0, 0.72 + 0.24 * fWave, 0.92 - 0.22 * fWave, 0.88 + 0.12 * beatPulse
        pf.feverBg:SetColorTexture(0.55, 0.14, 0.42, 0.98)
        pf.feverFS:SetTextColor(1.0, 0.88, 0.40)
        pf.feverFS:SetText("x4")
    elseif feverMult >= 3 then
        local rr, gg, bb = 1.0, 0.80, 0.22
        pf.railL:SetColorTexture(rr, gg, bb, 0.98)
        pf.railR:SetColorTexture(rr, gg, bb, 0.98)
        if pf.railGlowL then
            pf.railGlowL:SetColorTexture(rr, gg, bb, 0.18 + 0.16 * fWave)
            pf.railGlowR:SetColorTexture(rr, gg, bb, 0.18 + 0.16 * fWave)
        end
        pf.judgeGlow:SetVertexColor(rr, gg, bb, 0.38 + 0.24 * max(fWave, beatPulse))
        jbR, jbG, jbB, jbA = 1.0, 0.92, 0.66 + 0.20 * beatPulse, 0.86 + 0.14 * beatPulse
        pf.feverBg:SetColorTexture(0.46, 0.32, 0.08, 0.96)
        pf.feverFS:SetTextColor(1.0, 0.90, 0.34)
        pf.feverFS:SetText("x3")
    elseif feverMult >= 2 then
        local rr, gg, bb = 0.24, 0.88, 1.00
        pf.railL:SetColorTexture(rr, gg, bb, 0.96)
        pf.railR:SetColorTexture(rr, gg, bb, 0.96)
        if pf.railGlowL then
            pf.railGlowL:SetColorTexture(rr, gg, bb, 0.14 + 0.14 * fWave)
            pf.railGlowR:SetColorTexture(rr, gg, bb, 0.14 + 0.14 * fWave)
        end
        pf.judgeGlow:SetVertexColor(rr, gg, bb, 0.34 + 0.22 * max(fWave, beatPulse))
        jbR, jbG, jbB, jbA = 0.78 + 0.22 * beatPulse, 0.96, 1.0, 0.86 + 0.14 * beatPulse
        pf.feverBg:SetColorTexture(0.10, 0.34, 0.44, 0.96)
        pf.feverFS:SetTextColor(0.46, 0.96, 1.00)
        pf.feverFS:SetText("x2")
    else
        local baseA = 0.70 + 0.24 * beatPulse
        pf.railL:SetColorTexture(0.24, 0.62, 0.78, baseA)
        pf.railR:SetColorTexture(0.24, 0.62, 0.78, baseA)
        if pf.railGlowL then
            pf.railGlowL:SetColorTexture(0.24, 0.78, 0.94, 0.06 + 0.08 * beatPulse)
            pf.railGlowR:SetColorTexture(0.24, 0.78, 0.94, 0.06 + 0.08 * beatPulse)
        end
        pf.judgeGlow:SetVertexColor(0.30, 0.84, 1.00, 0.24 + 0.22 * beatPulse)
        jbR, jbG, jbB, jbA = 0.86 + 0.14 * beatPulse, 0.94 + 0.06 * beatPulse, 1.0, 0.82 + 0.18 * beatPulse
        pf.feverBg:SetColorTexture(0.12, 0.17, 0.23, 0.90)
        pf.feverFS:SetTextColor(0.60, 0.70, 0.78)
        pf.feverFS:SetText("x1")
    end
    if pf.judgeBar then
        pf.judgeBar:SetVertexColor(jbR, jbG, jbB, jbA)
    end

    -- Judgment Fade, Pop & KOOL! Dynamic Cyan<->White<->Gold Shimmer
    if pf.judgeTimer > 0 then
        pf.judgeTimer = max(0, pf.judgeTimer - dt)
        local a = H.clamp(pf.judgeTimer / 0.22, 0, 1)
        pf.judgeFS:SetAlpha(a)
        if pf.timingFS:IsShown() then pf.timingFS:SetAlpha(a) end
        if pf.lastJudgeKey == "KOOL" then
            local sh = 0.5 + 0.5 * sin(tMs * 0.028)
            if sh < 0.5 then
                local k = sh * 2.0
                pf.judgeFS:SetTextColor(0.36 + 0.64 * k, 0.96 + 0.04 * k, 1.0, 1)
            else
                local k = (sh - 0.5) * 2.0
                pf.judgeFS:SetTextColor(1.0, 1.0 - 0.10 * k, 1.0 - 0.64 * k, 1)
            end
        end
        if pf.judgePop > 0 then
            pf.judgePop = max(0, pf.judgePop - dt * 8.5)
            if pf.judgeHolder then
                H.safeScale(pf.judgeHolder, 1.0 + pf.judgePop * 0.18)
            end
        elseif pf.judgeHolder then
            H.safeScale(pf.judgeHolder, 1.0)
        end
        if pf.judgeTimer <= 0 then
            pf.judgeFS:Hide()
            pf.timingFS:Hide()
            if pf.judgeHolder then pf.judgeHolder:Hide() end
        end
    end

    -- Combo Tier Color Evolution + Elastic Bounce
    local combo = tonumber(session.combo) or 0
    if combo >= 1 then
        if combo ~= pf.lastCombo then
            pf.lastCombo = combo
            pf.comboNum:SetText(tostring(combo))
            if combo >= 200 then
                pf.comboNum:SetTextColor(1.00, 0.92, 0.44)
            elseif combo >= 100 then
                pf.comboNum:SetTextColor(1.00, 0.56, 0.88)
            elseif combo >= 50 then
                pf.comboNum:SetTextColor(1.00, 0.86, 0.26)
            elseif combo >= 25 then
                pf.comboNum:SetTextColor(0.32, 0.92, 1.00)
            else
                pf.comboNum:SetTextColor(0.88, 0.96, 1.00)
            end
            pf.comboPop = 1.0
        elseif combo >= 200 then
            local cs = 0.5 + 0.5 * sin(tMs * 0.014)
            pf.comboNum:SetTextColor(1.0, 0.60 + 0.34 * cs, 0.88 - 0.50 * cs)
        end
        pf.comboHolder:Show()
        if pf.comboPop > 0 then
            pf.comboPop = max(0, pf.comboPop - dt * 5.6)
            local p = pf.comboPop
            local elastic = max(0.96, 1.0 + sin(p * pi * 1.35) * p * 0.28)
            H.safeScale(pf.comboHolder, elastic)
        else
            H.safeScale(pf.comboHolder, 1.0)
        end
    else
        pf.lastCombo = 0
        if pf.comboHolder:IsShown() then
            H.safeScale(pf.comboHolder, 1.0)
            pf.comboHolder:Hide()
        end
    end

    return feverMult
end

function H.updateStageBgaAndDanger(tMs, beatPulse, feverMult, session)
    if pf.bgaCoverTex then
        local feverBoost = min(3, max(0, (feverMult or 1) - 1)) * 0.02
        local bgaAlpha = H.clamp(0.18 + beatPulse * 0.06 + feverBoost, 0.18, 0.30)
        pf.bgaCoverTex:SetAlpha(bgaAlpha)
    end
    if pf.dangerEdges then
        local groove = H.clamp(tonumber(session.groove) or 50, 0, 100)
        local dangerA = 0
        if groove < 25 then
            local severity = H.clamp((25 - groove) / 25, 0.25, 1.0)
            local pulse = 0.55 + 0.45 * sin(tMs * 0.015)
            dangerA = (0.16 + 0.30 * pulse) * severity
        end
        if pf.dangerFlash > 0.02 then
            dangerA = max(dangerA, pf.dangerFlash * 0.55)
        end
        if dangerA > 0.01 then
            for i = 1, #pf.dangerEdges do
                pf.dangerEdges[i]:SetColorTexture(0.95, 0.12, 0.16, dangerA)
                pf.dangerEdges[i]:Show()
            end
        else
            for i = 1, #pf.dangerEdges do
                if pf.dangerEdges[i]:IsShown() then pf.dangerEdges[i]:Hide() end
            end
        end
    end
end

function H.updateStageVisualizerAndHud(dt, tMs, songMs, beatMs, beatPulse, feverMult, session, song)
    -- 8-Bar Beat Spectrum Visualizer (inside 88 x 116 visBox)
    local maxH = 100
    for b = 1, DIM.STAGE_VIS_BARS do
        local decay = max(0, (pf.visEnergy[b] or 0) - dt * 2.1)
        pf.visEnergy[b] = decay

        local harmonic
        if b <= 3 then
            harmonic = beatPulse * (0.42 - (b - 1) * 0.05)
        elseif b <= 6 then
            harmonic = (0.5 + 0.5 * sin((songMs / beatMs) * pi * 2 + b * 0.9)) * 0.28
        else
            harmonic = (0.5 + 0.5 * cos((songMs / beatMs) * pi * 4 + b * 1.1)) * 0.22
        end
        local level = H.clamp(0.08 + harmonic + decay * 0.76, 0.06, 1.0)
        local h = max(4, floor(level * maxH + 0.5))
        local bar = pf.visBars[b]
        bar:SetHeight(h)

        local t = (b - 1) / max(1, DIM.STAGE_VIS_BARS - 1)
        if feverMult >= 3 then
            bar:SetColorTexture(1.0, 0.78 - 0.34 * t, 0.28 + 0.56 * t, 0.94)
        else
            bar:SetColorTexture(0.24 + 0.52 * t, 0.84 - 0.22 * t, 0.94 - 0.14 * t, 0.92)
        end
    end

    if pf.dangerFlash > 0 then
        pf.dangerFlash = max(0, pf.dangerFlash - dt * 2.4)
    end

    pf.hudAccum = pf.hudAccum + dt
    if pf.hudAccum < 0.04 then return end
    pf.hudAccum = 0

    pf.scoreVal:SetText(format("%07d", H.safeScoreInt(session.score)))
    local acc = (type(session.GetAccuracy) == "function") and session:GetAccuracy() or 100
    pf.accVal:SetText(format("%.1f%%", tonumber(acc) or 0))

    local prog = H.clamp((type(session.GetProgress) == "function") and session:GetProgress() or 0, 0, 1)
    pf.progBar:SetValue(prog)
    local durSec = tonumber(song and song.duration) or 0
    pf.progLabel:SetText(H.formatTime(max(0, songMs / 1000)) .. " / " .. H.formatTime(durSec))

    local groove = H.clamp(tonumber(session.groove) or 50, 0, 100)
    pf.grooveBar:SetValue(groove)
    pf.groovePct:SetText(format("%d%%", floor(groove + 0.5)))

    if groove < 25 then
        local dp = 0.55 + 0.45 * sin(tMs * 0.018)
        pf.grooveBar:SetStatusBarColor(0.95, 0.22, 0.26, 0.72 + 0.28 * dp)
        pf.grooveRim:SetColorTexture(1.0, 0.24, 0.28, 0.85 + 0.15 * dp)
    elseif groove >= 85 then
        pf.grooveBar:SetStatusBarColor(1.00, 0.82, 0.26, 1)
        pf.grooveRim:SetColorTexture(0.95, 0.78, 0.30, 0.95)
    elseif groove >= 50 then
        pf.grooveBar:SetStatusBarColor(0.29, 0.82, 0.94, 1)
        pf.grooveRim:SetColorTexture(0.24, 0.48, 0.58, 0.95)
    else
        pf.grooveBar:SetStatusBarColor(0.95, 0.64, 0.22, 1)
        pf.grooveRim:SetColorTexture(0.68, 0.44, 0.18, 0.95)
    end
    if pf.dangerFlash > 0.05 then
        pf.grooveRim:SetColorTexture(1.0, 0.26, 0.26, 1)
    end

    local counts = session.counts
    local totalJudged = 0
    for i = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[i]
        totalJudged = totalJudged + H.getCount(counts, info.key, info.low)
    end
    local denom = max(1, totalJudged)
    for i = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[i]
        local c = H.getCount(counts, info.key, info.low)
        pf.judgeCountFS[info.key]:SetText(tostring(c))
        pf.judgeBarTex[info.key]:SetWidth(max(1, floor((c / denom) * 92 + 0.5)))
    end
    pf.maxComboVal:SetText(tostring(tonumber(session.maxCombo) or 0))
    local fc = tonumber(session.fastCount)
    local scCount = tonumber(session.slowCount)
    if fc == nil or scCount == nil then
        fc, scCount = pf.fastCount, pf.slowCount
    end
    pf.fsSplitVal:SetText(format("|cff4CE6FF%d|r / |cffFF9E3D%d|r", fc, scCount))
    if pf.paceVal then
        local pb = pf.pbScore or 0
        if pb > 0 and totalJudged > 0 then
            local expected = floor(pb * min(1, totalJudged / max(1, pf.pbTotalNotes or 1)) + 0.5)
            local delta = H.safeScoreInt(session.score) - expected
            local fmtScore = (type(MG.FormatScore) == "function") and MG.FormatScore(math.abs(delta)) or tostring(math.abs(delta))
            if delta >= 0 then
                pf.paceVal:SetText("|cff56C896+" .. fmtScore .. "|r")
            else
                pf.paceVal:SetText("|cffE0635C-" .. fmtScore .. "|r")
            end
        elseif pb == 0 then
            pf.paceVal:SetText("|cffFFD83A" .. H.L("PACE_NEW") .. "|r")
        else
            pf.paceVal:SetText("|cff7B8C99--|r")
        end
    end
end

H.applyStageUpdate = function(_, elapsed)
    if not pf.active or not pf.session then return end
    local dt = min(tonumber(elapsed) or 0.016, 0.05)
    local session = pf.session
    local song = pf.song
    local tMs = H.nowMs()

    local events = session:Update(tMs)
    if type(events) == "table" then
        for i = 1, #events do
            H.handleEngineEvent(events[i])
            if not pf.active then return end
        end
    end

    if session.finished then
        H.finishStage(not session.failed)
        return
    end

    local songMs = tonumber(session.songTimeMs) or 0
    local bpm = max(40, tonumber(song and song.bpm) or 120)
    local beatMs = 60000 / bpm
    local leadMs = max(120, tonumber(session.scrollLeadMs) or 750)
    local beatPhase = (songMs % beatMs) / beatMs
    local beatPulse = max(0, 1.0 - beatPhase * 2.8)

    H.updateStageCountdown(songMs, beatMs)
    H.updateStageTurntable(dt, songMs, bpm, beatMs, beatPulse, session)
    H.updateStageGridAndNotes(tMs, songMs, beatMs, leadMs, session)
    local feverMult = H.updateStageLanesAndFx(dt, tMs, beatPulse, session)
    H.updateStageBgaAndDanger(tMs, beatPulse, feverMult, session)
    H.updateStageVisualizerAndHud(dt, tMs, songMs, beatMs, beatPulse, feverMult, session, song)
end

H.startSelectedStage = function()
    if H.isCombat() then
        H.showToast(H.L("COMBAT_BLOCKED"), 0.96, 0.36, 0.34)
        return false
    end
    local engine = MG.RhythmEngine
    if not engine or type(engine.NewSession) ~= "function" then return false end

    local st = H.getState()
    local song = H.getSongById(st.songId)
    if not song then return false end

    local mode = H.normalizeMode(st.mode)
    local diff = H.normalizeDiff(st.difficulty)
    local speed = H.clamp(st.speed, 1.0, 6.0)
    local stageOpts = {
        mode = mode,
        difficulty = diff,
        effector = st.effector,
        seed = (st.effector == "random") and random(1, 1073741824) or nil,
        speed = speed,
        offsetMs = st.offsetMs,
        noFail = st.noFail == true,
        autoPlay = st.autoPlay == true,
    }
    H.stopPreview()
    local prevRec = H.getRecord(song.id, mode, diff)
    pf.pbScore = prevRec and H.safeScoreInt(prevRec.score) or 0

    pf.song = song
    pf.mode = mode
    pf.difficulty = diff
    pf.stageOpts = stageOpts
    pf.finishGuard = false
    pf.fastCount = 0
    pf.slowCount = 0
    pf.lastCombo = 0
    pf.comboPop = 0
    pf.judgeTimer = 0
    pf.judgePop = 0
    pf.lastJudgeKey = "KOOL"
    pf.dangerFlash = 0
    pf.scratchBoost = 0
    pf.scratchRingTimer = 0
    pf.pedalFlashTimer = 0
    pf.lastCountdownBeat = -1
    pf.hudAccum = 0
    for k in pairs(pf.heldKeys) do pf.heldKeys[k] = nil end
    for k in pairs(pf.beamAlpha) do pf.beamAlpha[k] = 0 end
    for k in pairs(pf.sparkTimer) do pf.sparkTimer[k] = 0 end
    for k in pairs(pf.ringTimer) do pf.ringTimer[k] = 0 end
    for k in pairs(pf.autoFlash) do pf.autoFlash[k] = 0 end
    for i = 1, DIM.STAGE_VIS_BARS do pf.visEnergy[i] = 0.08 end
    if pf.deckHitRing then pf.deckHitRing:Hide() end
    if pf.pedalFlashBar then pf.pedalFlashBar:Hide() end
    if pf.dangerEdges then
        for i = 1, #pf.dangerEdges do pf.dangerEdges[i]:Hide() end
    end

    H.hidePools()
    H.configurePlayfieldMode(mode)

    -- Populate Stage HUD & Beat-Reactive BGA Cover
    local coverTex = H.getSongCover(song)
    local sc = song.color or CFG.ACCENT
    if pf.hudThumbTex then
        pf.hudThumbTex:SetTexture(coverTex)
        pf.hudThumbRim:SetColorTexture(sc[1], sc[2], sc[3], 0.96)
    end
    if pf.bgaCoverTex then
        pf.bgaCoverTex:SetTexture(coverTex)
        pf.bgaCoverTex:SetAlpha(0.20)
    end
    pf.titleFS:SetText(H.getSongTitle(song))
    H.fitText(pf.titleFS, 116, 13, 10, true)
    local dc = PAL.DIFF[diff] or PAL.DIFF.normal
    local lv = song.levels and song.levels[diff] or 1
    pf.modeDiffBg:SetColorTexture(dc[1] * 0.30, dc[2] * 0.30, dc[3] * 0.30, 0.95)
    pf.modeDiffFS:SetTextColor(dc[1], dc[2], dc[3])
    pf.modeDiffFS:SetText(format("%s·Lv%d", mode, lv))
    H.fitText(pf.modeDiffFS, 50, 11, 9, true)
    pf.spdVal:SetText(format("%.2fx", speed))
    pf.stopBtn:SetLabel(H.L("STOP_STAGE"))
    pf.deckBpmFS:SetText(format("%d BPM", floor((tonumber(song.bpm) or 120) + 0.5)))

    pf.hudAccent:SetColorTexture(sc[1], sc[2], sc[3], 0.96)
    pf.progBar:SetStatusBarColor(sc[1], sc[2], sc[3], 1)

    local tags = {}
    if stageOpts.autoPlay then tags[#tags + 1] = "|cffC98CFF" .. H.L("AUTO_TAG") .. "|r" end
    if stageOpts.noFail then tags[#tags + 1] = "|cff56C896" .. H.L("NOFAIL_TAG") .. "|r" end
    if stageOpts.effector == "random" then
        tags[#tags + 1] = "|cffFFD83ARND|r"
    elseif stageOpts.effector == "mirror" then
        tags[#tags + 1] = "|cff4BC8E8MIR|r"
    end
    if st.laneCover == "sudden" then
        tags[#tags + 1] = "|cffE5B04ASUD|r"
    elseif st.laneCover == "hidden" then
        tags[#tags + 1] = "|cffE5B04AHID|r"
    end
    if #tags > 0 then
        pf.tagsFS:SetText(concat(tags, " "))
    else
        pf.tagsFS:SetText("|cff7B8C99" .. mode .. " · " .. diff:upper() .. "|r")
    end
    H.fitText(pf.tagsFS, 94, 11, 9, true)

    pf.judgeFS:Hide()
    pf.timingFS:Hide()
    pf.comboHolder:Hide()
    pf.countFS:Hide()
    pf.scoreVal:SetText("0000000")
    pf.accVal:SetText("100.0%")
    pf.feverFS:SetText("x1")
    pf.maxComboVal:SetText("0")
    pf.fsSplitVal:SetText("|cff4CE6FF0|r / |cffFF9E3D0|r")
    for i = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[i]
        pf.judgeCountFS[info.key]:SetText("0")
        pf.judgeBarTex[info.key]:SetWidth(1)
    end

    local session = engine.NewSession(song, stageOpts)
    pf.session = session
    pf.pbTotalNotes = max(1, tonumber(session.totalNotes) or 1)
    pf.active = true
    if pf.paceVal then
        pf.paceVal:SetText((pf.pbScore and pf.pbScore > 0) and "|cff7B8C99+0|r" or ("|cffFFD83A" .. H.L("PACE_NEW") .. "|r"))
    end

    local startGroove = H.clamp(tonumber(session.groove) or 60, 0, 100)
    pf.grooveBar:SetValue(startGroove)
    pf.groovePct:SetText(format("%d%%", floor(startGroove + 0.5)))

    H.switchView("stage")
    H.setCapture(true)
    if type(MG.StartClock) == "function" then
        pcall(MG.StartClock)
    end

    local startMs = H.nowMs()
    H.playTrackAudio(song.audio)
    session:Start(startMs)
    stageView:SetScript("OnUpdate", H.applyStageUpdate)
    return true
end

-- ===========================================================================
-- VIEW A: LOBBY REFRESH & INTERACTIVE KEY LAYOUT BAR
-- ===========================================================================
local REFUSAL_TEXT = { space = "KEYBIND_NO_SPACE", interact = "KEYBIND_NO_INTERACT", fishing = "KEYBIND_NO_FISHING" }

-- While a lane is being changed: true, with the reason on the key strip, when the key is kept for the game
function H.refuseReservedKey(upper)
    local reason = H.reservedKeys()[upper]
    rebindRefusal = reason and H.L(REFUSAL_TEXT[reason] or "KEYBIND_NO_SPACE", H.shortKeyLabel(upper)) or nil
    if reason then H.refreshKeyLayoutBar() end
    return reason ~= nil
end

H.refreshKeyLayoutBar = function()
    if not ui.keyStrip then return end
    if rebindLane == nil then rebindRefusal = nil end
    local st = H.getState()
    local mode = st.mode
    local lanes = H.getModeLanes(mode)

    ui.keyStripTitle:SetText(H.L("KEYBIND_TITLE") .. " (" .. mode .. ")")
    if rebindLane ~= nil then
        ui.keyStripHint:SetText(rebindRefusal or H.L("KEYBIND_PRESS"))
        if rebindRefusal then
            ui.keyStripHint:SetTextColor(1.0, 0.46, 0.38)
        else
            ui.keyStripHint:SetTextColor(1.0, 0.84, 0.26)
        end
    else
        ui.keyStripHint:SetText(H.L("KEYBIND_HINT"))
        ui.keyStripHint:SetTextColor(0.62, 0.74, 0.84)
    end
    H.fitText(ui.keyStripHint, 330, 11, 9, true)

    for _, btn in pairs(ui.keyButtons) do btn:Hide() end

    local count = #lanes
    local availW = DIM.AREA_W - 16
    local gap = 5
    local hasPedal = H.hasPedal(mode)
    local pedalW = hasPedal and (count >= 8 and 72 or 80) or 0
    local otherCount = hasPedal and (count - 1) or count
    local baseW = hasPedal
        and floor((availW - pedalW - (count - 1) * gap) / max(1, otherCount))
        or min(82, floor((availW - (count - 1) * gap) / max(1, count)))
    local totalW = otherCount * baseW + pedalW + (count - 1) * gap
    local curX = floor((DIM.AREA_W - totalW) * 0.5)

    for i = 1, count do
        local lane = lanes[i]
        local btn = ui.keyButtons[lane]
        if not btn then
            btn = CreateFrame("Button", nil, ui.keyStrip)
            local rim = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
            rim:SetAllPoints(btn)
            btn.rim = rim
            local capTex = btn:CreateTexture(nil, "ARTWORK", nil, 0)
            capTex:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
            capTex:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
            btn.capTex = capTex
            local labelBg = btn:CreateTexture(nil, "ARTWORK", nil, 1)
            labelBg:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
            labelBg:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
            labelBg:SetColorTexture(0.03, 0.05, 0.09, 0.56)
            btn.labelBg = labelBg
            local keyFS = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            keyFS:SetPoint("CENTER", btn, "CENTER", 0, 6)
            H.setFontSize(keyFS, 13, true)
            H.safeShadow(keyFS, 0.96)
            btn.keyFS = keyFS
            local roleFS = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            roleFS:SetPoint("CENTER", btn, "CENTER", 0, -9)
            H.setFontSize(roleFS, 11, true)
            H.safeShadow(roleFS, 0.96)
            btn.roleFS = roleFS

            local captured = lane
            btn:SetScript("OnClick", function()
                if rebindLane == captured then
                    rebindLane = nil
                    H.setCapture(false)
                else
                    rebindLane = captured
                    rebindRefusal = nil
                    H.playSfx("select")
                    if not H.isCombat() then H.setCapture(true) end
                end
                H.refreshKeyLayoutBar()
            end)
            btn:SetScript("OnEnter", function(self)
                if rebindLane ~= captured then
                    self.rim:SetColorTexture(0.45, 0.92, 1.00, 1)
                    self.capTex:SetVertexColor(1, 1, 1, 1)
                end
            end)
            btn:SetScript("OnLeave", function(self)
                if rebindLane ~= captured and self._rimColor then
                    local c = self._rimColor
                    self.rim:SetColorTexture(c[1], c[2], c[3], 0.85)
                    self.capTex:SetVertexColor(0.84, 0.84, 0.84, 1)
                end
            end)
            ui.keyButtons[lane] = btn
        end

        local roleText, rimCol = H.getKeyCapRole(mode, lane)
        local keyStr = H.laneKeyLabel(mode, lane)
        local w = (lane == 6 and hasPedal) and pedalW or baseW
        btn:ClearAllPoints()
        btn:SetPoint("BOTTOMLEFT", ui.keyStrip, "BOTTOMLEFT", curX, 4)
        btn:SetSize(w, 37)
        btn._rimColor = rimCol
        btn.capTex:SetTexture(H.getKeyCapTexture(mode, lane))

        if rebindLane == lane then
            btn.rim:SetColorTexture(1.0, 0.84, 0.24, 1)
            btn.capTex:SetVertexColor(1.0, 0.86, 0.36, 1)
            btn.labelBg:SetColorTexture(0.18, 0.12, 0.02, 0.72)
            btn.keyFS:SetText(keyStr)
            H.fitText(btn.keyFS, max(26, w - 4), 13, 8, true)
            btn.keyFS:SetTextColor(1.0, 0.94, 0.44)
        else
            btn.rim:SetColorTexture(rimCol[1], rimCol[2], rimCol[3], 0.85)
            btn.capTex:SetVertexColor(0.84, 0.84, 0.84, 1)
            btn.labelBg:SetColorTexture(0.03, 0.05, 0.09, 0.56)
            btn.keyFS:SetText(keyStr)
            H.fitText(btn.keyFS, max(26, w - 4), 13, 8, true)
            btn.keyFS:SetTextColor(1, 1, 1)
        end
        btn.roleFS:SetText(roleText)
        btn.roleFS:SetTextColor(rimCol[1], rimCol[2], rimCol[3])
        btn:Show()
        curX = curX + w + gap
    end
end

function H.ensureSongRow(idx)
    if ui.songRows[idx] then return ui.songRows[idx] end
    local row = CreateFrame("Button", nil, ui.songContent)
    row:SetSize(DIM.MID_LEFT_W - 8, DIM.SONG_ROW_H)
    row:SetPoint("TOPLEFT", ui.songContent, "TOPLEFT", 0, -(idx - 1) * (DIM.SONG_ROW_H + DIM.SONG_ROW_GAP))

    local rim = row:CreateTexture(nil, "BACKGROUND")
    rim:SetAllPoints(row)
    rim:SetColorTexture(0.18, 0.28, 0.36, 0.95)
    row.rim = rim

    local face = row:CreateTexture(nil, "BORDER")
    face:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
    face:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -1, 1)
    face:SetColorTexture(0.09, 0.13, 0.18, 0.95)
    row.face = face

    local accent = row:CreateTexture(nil, "ARTWORK")
    accent:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
    accent:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 1, 1)
    accent:SetWidth(3)
    row.accent = accent

    -- 38 x 25 illustrated jacket thumbnail inside crisp neon border (40 x 27)
    local thumbRim = row:CreateTexture(nil, "ARTWORK", nil, 0)
    thumbRim:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -3)
    thumbRim:SetSize(40, 27)
    thumbRim:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.90)
    row.thumbRim = thumbRim

    local thumbTex = row:CreateTexture(nil, "ARTWORK", nil, 2)
    thumbTex:SetPoint("TOPLEFT", thumbRim, "TOPLEFT", 1, -1)
    thumbTex:SetSize(38, 25)
    H.safeTexCoord(thumbTex, 0.14, 0.96, 0.04, 0.96)
    row.thumbTex = thumbTex

    local titleFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    titleFS:SetPoint("TOPLEFT", row, "TOPLEFT", 49, -3)
    titleFS:SetWidth(116)
    titleFS._fitFixedWidth = 116
    titleFS:SetJustifyH("LEFT")
    titleFS:SetWordWrap(false)
    H.setFontSize(titleFS, 12, true)
    H.safeShadow(titleFS, 0.90)
    row.titleFS = titleFS

    local metaFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    metaFS:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 49, 3)
    metaFS:SetWidth(116)
    metaFS._fitFixedWidth = 116
    metaFS:SetJustifyH("LEFT")
    metaFS:SetWordWrap(false)
    H.setFontSize(metaFS, 11, true)
    row.metaFS = metaFS

    -- Right-aligned Best Grade (14px) + Star (11px)
    local gradeFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    gradeFS:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -2)
    gradeFS:SetWidth(34)
    gradeFS:SetJustifyH("RIGHT")
    gradeFS:SetWordWrap(false)
    H.setFontSize(gradeFS, 14, true)
    H.safeShadow(gradeFS, 0.92)
    row.gradeFS = gradeFS

    local starFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    starFS:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -6, 2)
    starFS:SetWidth(34)
    starFS:SetJustifyH("RIGHT")
    starFS:SetWordWrap(false)
    H.setFontSize(starFS, 11, true)
    row.starFS = starFS

    row:SetScript("OnEnter", function(self)
        if not self._selected then
            self.rim:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.85)
            self.face:SetColorTexture(0.13, 0.19, 0.26, 0.97)
        end
    end)
    row:SetScript("OnLeave", function(self)
        if not self._selected then
            self.rim:SetColorTexture(0.18, 0.28, 0.36, 0.95)
            self.face:SetColorTexture(0.09, 0.13, 0.18, 0.95)
        end
    end)
    row:SetScript("OnClick", function(self)
        if not self._songId then return end
        local t = H.nowMs()
        local isDouble = (lastClickSongId == self._songId) and ((t - lastClickTime) < 380)
        lastClickSongId = self._songId
        lastClickTime = t

        local st = H.getState()
        if st.songId ~= self._songId then
            H.stopPreview()
        end
        st.songId = self._songId
        H.playSfx("select")
        H.refreshLobby()
        H.refreshRankings()
        if isDouble then
            H.startSelectedStage()
        end
    end)

    ui.songRows[idx] = row
    return row
end

H.refreshLobby = function()
    if not lobbyView then return end
    local st = H.getState()
    local songs = H.getSongs()
    local selectedSong, selectedIdx = H.getSongById(st.songId)
    if selectedSong then st.songId = selectedSong.id end
    local mode = st.mode
    local diff = st.difficulty
    local dc = PAL.DIFF[diff] or PAL.DIFF.normal

    ui.songListTitle:SetText(H.L("SONG_SELECT"))
    ui.songCountFS:SetText(H.L("SONG_COUNT_FMT", #songs))

    -- 1) Compact 5-Song List (204 x 33 each)
    local dcHex = format("%02X%02X%02X",
        floor(dc[1] * 255 + 0.5), floor(dc[2] * 255 + 0.5), floor(dc[3] * 255 + 0.5))
    for i = 1, #songs do
        local s = songs[i]
        local row = H.ensureSongRow(i)
        row._songId = s.id
        local isSel = (selectedSong and s.id == selectedSong.id) and true or false
        row._selected = isSel
        local sc = s.color or CFG.ACCENT
        row.accent:SetColorTexture(sc[1], sc[2], sc[3], 1)
        row.thumbTex:SetTexture(H.getSongCover(s))

        if isSel then
            row.rim:SetColorTexture(sc[1], sc[2], sc[3], 1)
            row.face:SetColorTexture(0.11 + sc[1] * 0.14, 0.14 + sc[2] * 0.14, 0.20 + sc[3] * 0.14, 0.98)
            row.thumbRim:SetColorTexture(sc[1], sc[2], sc[3], 1)
            row.titleFS:SetTextColor(1, 1, 1)
        else
            row.rim:SetColorTexture(0.18, 0.28, 0.36, 0.95)
            row.face:SetColorTexture(0.09, 0.13, 0.18, 0.95)
            row.thumbRim:SetColorTexture(sc[1] * 0.72, sc[2] * 0.72, sc[3] * 0.72, 0.92)
            row.titleFS:SetTextColor(0.90, 0.94, 0.98)
        end

        row.titleFS:SetText(H.getSongTitle(s))
        H.fitText(row.titleFS, 116, 12, 10, true)
        local lv = s.levels and s.levels[diff] or 1
        local bpmInt = floor((tonumber(s.bpm) or 120) + 0.5)
        row.metaFS:SetText(format("|cff%sLv.%d|r |cff8AA2B4· %d BPM|r", dcHex, lv, bpmInt))
        H.fitText(row.metaFS, 116, 11, 10, true)

        local rec = H.getRecord(s.id, mode, diff)
        if rec and (tonumber(rec.score) or 0) > 0 then
            local g = rec.grade or "C"
            local gc = PAL.GRADE[g] or PAL.GRADE.C
            row.gradeFS:SetText(g)
            row.gradeFS:SetTextColor(gc[1], gc[2], gc[3])
            if rec.allKool then
                row.starFS:SetText("|cff6BF5FF✦|r|cffFFD83AAK|r")
            elseif rec.fullCombo then
                row.starFS:SetText("|cffFFD83A★FC|r")
            else
                row.starFS:SetText("")
            end
        else
            row.gradeFS:SetText("-")
            row.gradeFS:SetTextColor(0.36, 0.46, 0.54)
            row.starFS:SetText("")
        end
        row:Show()
    end
    for i = #songs + 1, #ui.songRows do
        ui.songRows[i]:Hide()
    end

    local contentH = max(1, #songs * (DIM.SONG_ROW_H + DIM.SONG_ROW_GAP) - DIM.SONG_ROW_GAP)
    ui.songContent:SetHeight(contentH)
    local viewH = ui.songScroll:GetHeight() or 180
    local maxScroll = max(0, contentH - viewH)
    if selectedIdx and maxScroll > 0 then
        local rowTop = (selectedIdx - 1) * (DIM.SONG_ROW_H + DIM.SONG_ROW_GAP)
        local curScroll = ui.songScroll:GetVerticalScroll() or 0
        if rowTop < curScroll then
            ui.songScroll:SetVerticalScroll(rowTop)
        elseif rowTop + DIM.SONG_ROW_H > curScroll + viewH then
            ui.songScroll:SetVerticalScroll(min(maxScroll, rowTop + DIM.SONG_ROW_H - viewH))
        end
    else
        ui.songScroll:SetVerticalScroll(0)
    end

    -- 2) Top Hero Card (460 x 74: Cover + Scrim + 8-Bar Level Meter + 8-Bar EQ)
    if selectedSong then
        local sc = selectedSong.color or CFG.ACCENT
        idleSongBpm = max(60, tonumber(selectedSong.bpm) or 120)
        idleSongColor = sc
        if ui.previewBtn then
            local isPrev = (previewSongId == selectedSong.id and previewHandle ~= nil)
            ui.previewBtn:SetSelected(isPrev, { 0.34, 0.86, 0.62 })
            ui.previewBtn:SetLabel(isPrev and ("■ " .. H.L("PREVIEW_STOP")) or ("♪ " .. H.L("PREVIEW_PLAY")))
        end
        if ui.heroCoverTex then
            ui.heroCoverTex:SetTexture(H.getSongCover(selectedSong))
        end
        ui.heroStripe:SetColorTexture(sc[1], sc[2], sc[3], 1)
        ui.heroTitle:SetText(H.getSongTitle(selectedSong))
        H.fitText(ui.heroTitle, 322, 18, 13, true)
        ui.heroArtist:SetText((selectedSong.artist or "") .. " · " .. H.getSongGenre(selectedSong))
        H.fitText(ui.heroArtist, 322, 12, 11, true)
        local nCount = H.countSongNotes(selectedSong, mode, diff)
        local lv = tonumber(selectedSong.levels and selectedSong.levels[diff]) or 1
        ui.heroMeta:SetText(format(
            "|cffFFD83A%d BPM|r · %s · %s: |cff4BC8E8%d|r",
            floor((tonumber(selectedSong.bpm) or 120) + 0.5),
            H.formatTime(selectedSong.duration),
            H.L("NOTE_COUNT"),
            nCount
        ))
        H.fitText(ui.heroMeta, 356, 12, 11, true)
        if ui.heroLvFS then
            ui.heroLvFS:SetText(format("Lv.%d", lv))
            ui.heroLvFS:SetTextColor(dc[1], dc[2], dc[3])
        end
        if ui.heroDiffBars then
            local filled = H.clamp(floor(lv / 2 + 0.5), 1, DIM.DIFF_BARS)
            for bi = 1, DIM.DIFF_BARS do
                local seg = ui.heroDiffBars[bi]
                if bi <= filled then
                    if bi >= 7 then
                        seg:SetColorTexture(1.00, 0.34, 0.36, 0.98)
                    elseif bi >= 5 then
                        seg:SetColorTexture(1.00, 0.80, 0.24, 0.98)
                    else
                        seg:SetColorTexture(dc[1], dc[2], dc[3], 0.98)
                    end
                else
                    seg:SetColorTexture(0.14, 0.20, 0.28, 0.58)
                end
            end
        end
    end

    -- 3) Mode Selector Pills (4K / 5K / 7K)
    for i = 1, #CFG.MODES do
        local m = CFG.MODES[i]
        local b = ui.modeBtns[m]
        if b then
            b:SetLabel(m)
            b:SetSelected(mode == m, CFG.ACCENT)
        end
    end

    -- 4) Simplified Play Controls (Speed, Sync, KeySFX)
    ui.optSpdLbl:SetText(H.L("SPEED_SHORT"))
    H.fitText(ui.optSpdLbl, 42, 12, 10, true)
    ui.optSpdVal:SetText(format("%.2fx", tonumber(st.speed) or 2.5))
    ui.optOffLbl:SetText(H.L("OFFSET_SHORT"))
    H.fitText(ui.optOffLbl, 42, 12, 10, true)
    ui.optOffVal:SetText(format("%+dms", floor((tonumber(st.offsetMs) or 0) + 0.5)))

    local sfxOn = st.keySound == true
    ui.keySfxBtn:SetLabel(H.L("KEYSFX_TAG") .. (sfxOn and " ON" or " OFF"))
    ui.keySfxBtn:SetSelected(sfxOn, CFG.ACCENT)
    if ui.autoBtn then
        local autoOn = st.autoPlay == true
        ui.autoBtn:SetLabel(H.L("AUTO_TAG") .. (autoOn and " ON" or " OFF"))
        ui.autoBtn:SetSelected(autoOn, { 0.78, 0.56, 0.98 })
    end
    if ui.modToggleBtn then
        local anyMod = (st.effector ~= "none") or (st.laneCover ~= "none") or (st.noFail == true)
        ui.modToggleBtn:SetLabel(H.L("MOD_BTN") .. (anyMod and " ★" or ""))
        ui.modToggleBtn:SetSelected(modDrawerOpen or anyMod, anyMod and { 1.0, 0.82, 0.24 } or CFG.ACCENT)
    end
    if ui.modDrawer then
        ui.modDrawer:SetShown(modDrawerOpen)
        if ui.modEffBtns then
            for _, eff in ipairs(CFG.EFFECTORS) do
                local b = ui.modEffBtns[eff]
                if b then
                    b:SetLabel(eff == "none" and "STD" or (eff == "mirror" and "MIRROR" or "RANDOM"))
                    b:SetSelected(st.effector == eff, eff == "none" and CFG.ACCENT or { 1.0, 0.82, 0.24 })
                end
            end
        end
        if ui.modCovBtns then
            for _, cov in ipairs(CFG.COVERS) do
                local b = ui.modCovBtns[cov]
                if b then
                    b:SetLabel(cov == "none" and "NONE" or (cov == "sudden" and "SUDDEN" or "HIDDEN"))
                    b:SetSelected(st.laneCover == cov, cov == "none" and CFG.ACCENT or { 0.90, 0.69, 0.29 })
                end
            end
        end
        if ui.modNoFailBtn then
            local nf = st.noFail == true
            ui.modNoFailBtn:SetLabel(H.L("NOFAIL_TAG") .. (nf and " ON" or " OFF"))
            ui.modNoFailBtn:SetSelected(nf, { 0.34, 0.80, 0.59 })
        end
    end

    -- 5) Interactive Key Layout Deck (full 460px width)
    H.refreshKeyLayoutBar()

    -- 6) Spacious Personal Best Card (242 x 92, 46x46 Hexagonal GradeBadge)
    ui.recScoreLbl:SetText(H.L("BEST_SCORE"))
    local rec = selectedSong and H.getRecord(selectedSong.id, mode, diff) or nil
    if rec and (tonumber(rec.score) or 0) > 0 then
        local g = rec.grade or "C"
        local gc = PAL.GRADE[g] or PAL.GRADE.C
        ui.recGradeFS:SetText(g)
        H.setFontSize(ui.recGradeFS, (#g >= 2) and 17 or 21, true)
        ui.recGradeFS:SetTextColor(gc[1], gc[2], gc[3])
        if ui.recGradeBadge then
            ui.recGradeBadge:SetVertexColor(gc[1], gc[2], gc[3], 1)
        end
        if ui.recGradeGlow then
            ui.recGradeGlow:SetVertexColor(gc[1], gc[2], gc[3], g == "S+" and 0.50 or 0.28)
            ui.recGradeGlow:Show()
        end
        ui.recPlaysFS:SetText(H.L("PLAYS_FMT", tonumber(rec.plays) or 1))
        ui.recScoreVal:SetText(format("%07d", H.safeScoreInt(rec.score)))
        ui.recAccVal:SetText(format("|cff7890A2%s|r %.1f%%", H.L("ACCURACY"), tonumber(rec.accuracy) or 0))
        H.fitText(ui.recAccVal, 94, 13, 11, true)
        ui.recComboVal:SetText(format("|cff7890A2MAX|r %d", tonumber(rec.maxCombo) or 0))
        H.fitText(ui.recComboVal, 74, 13, 11, true)

        local tags = {}
        if rec.allKool then tags[#tags + 1] = "|cff6BF5FF✦ " .. H.L("ALL_KOOL") .. "|r" end
        if rec.fullCombo then tags[#tags + 1] = "|cffFFD83A★ " .. H.L("FULL_COMBO") .. "|r" end
        if #tags == 0 then
            local rank, tot = H.getMyServerRank(Game.GetRankBoard(diff))
            if rank and tot and tot > 0 then
                tags[#tags + 1] = format("|cff66B8D4%s|r |cffFFD83A#%d|r|cff7B8C99/%d|r", H.L("SERVER_RANK"), rank, tot)
            else
                tags[#tags + 1] = "|cff7B8C99" .. mode .. " · " .. diff:upper() .. "|r"
            end
        end
        ui.recBadgesFS:SetText(concat(tags, "  "))
        H.fitText(ui.recBadgesFS, 166, 12, 11, true)
    else
        ui.recGradeFS:SetText("-")
        H.setFontSize(ui.recGradeFS, 21, true)
        ui.recGradeFS:SetTextColor(0.42, 0.52, 0.60)
        if ui.recGradeBadge then
            ui.recGradeBadge:SetVertexColor(0.32, 0.42, 0.52, 0.72)
        end
        if ui.recGradeGlow then
            ui.recGradeGlow:Hide()
        end
        ui.recPlaysFS:SetText("")
        ui.recScoreVal:SetText("0000000")
        ui.recAccVal:SetText("|cff7890A2" .. H.L("ACCURACY") .. "|r --.-%")
        H.fitText(ui.recAccVal, 94, 13, 11, true)
        ui.recComboVal:SetText("|cff7890A2MAX|r 0")
        H.fitText(ui.recComboVal, 74, 13, 11, true)
        ui.recBadgesFS:SetText("|cff6A7C8A" .. H.L("NO_RECORD") .. "|r")
        H.fitText(ui.recBadgesFS, 166, 12, 11, true)
    end

    -- 7) Launch Deck
    ui.startBtn:SetLabel(H.L("START_STAGE"))
    ui.readyHint:SetText(H.L("READY_HINT"))
    H.fitText(ui.readyHint, 452, 11, 10, true)

    H.updateWindowBestText()
    if type(MG.SetStatus) == "function" then
        pcall(MG.SetStatus, Game.Status())
    end
end

-- ===========================================================================
-- VIEW C: RESULT POPULATION
-- ===========================================================================
function H.layoutResultPills(specs)
    if not ui.resPills or not ui.resBanner then return end
    local count = #specs
    local widths = {}
    local totalW = 0
    local gap = 5
    local maxEach = (count > 0) and max(64, floor((440 - (count - 1) * gap) / count)) or 200
    for i = 1, #ui.resPills do
        local pill = ui.resPills[i]
        local sp = specs[i]
        if sp then
            pill.fs:SetText(sp.text)
            H.fitText(pill.fs, maxEach - 12, 11, 9, true)
            pill.fs:SetTextColor(sp.fg[1], sp.fg[2], sp.fg[3])
            pill.rim:SetColorTexture(sp.rim[1], sp.rim[2], sp.rim[3], 0.96)
            pill.bg:SetColorTexture(sp.bg[1], sp.bg[2], sp.bg[3], 0.94)
            local w = H.clamp(floor((pill.fs:GetStringWidth() or 72) + 14), 68, maxEach)
            widths[i] = w
            totalW = totalW + w
            if i > 1 then totalW = totalW + gap end
            pill:SetSize(w, 18)
            pill:Show()
        else
            pill:Hide()
        end
    end
    if count == 0 then return end
    local x = -floor(totalW * 0.5)
    for i = 1, count do
        local pill = ui.resPills[i]
        local w = widths[i]
        pill:ClearAllPoints()
        pill:SetPoint("TOP", ui.resBanner, "TOP", x + floor(w * 0.5), -51)
        x = x + w + gap
    end
end

H.showResultView = function(result, isNewBest)
    lastResult = result or {}
    lastResultNewBest = isNewBest and true or false
    H.switchView("result")

    local cleared = (lastResult.cleared == true) and not (lastResult.failed == true)
    local grade = tostring(lastResult.grade or (cleared and "C" or "F"))
    local gc = PAL.GRADE[grade] or PAL.GRADE.C
    local st = H.getState()
    local song = lastResult.song or H.getSongById(st.songId)
    local mode = lastResult.mode or st.mode
    local diff = lastResult.difficulty or st.difficulty
    local lv = song and song.levels and song.levels[diff] or 1

    if ui.resCoverTex then
        ui.resCoverTex:SetTexture(H.getSongCover(song))
    end

    if cleared then
        ui.resTopStripe:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.98)
        ui.resHeaderFS:SetText(H.L("STAGE_CLEAR"))
        ui.resHeaderFS:SetTextColor(0.42, 0.96, 1.00)
    else
        ui.resTopStripe:SetColorTexture(0.92, 0.26, 0.28, 0.98)
        ui.resHeaderFS:SetText(H.L("STAGE_FAILED"))
        ui.resHeaderFS:SetTextColor(0.96, 0.34, 0.34)
    end

    local subParts = {
        H.getSongTitle(song),
        format("%s · %s · Lv.%d", mode, diff:upper(), lv),
    }
    if lastResult.autoPlay then subParts[#subParts + 1] = "[" .. H.L("AUTO_TAG") .. "]" end
    if lastResult.noFail then subParts[#subParts + 1] = "[" .. H.L("NOFAIL_TAG") .. "]" end
    ui.resSubFS:SetText(concat(subParts, " · "))
    H.fitText(ui.resSubFS, 436, 12, 10, true)

    local pillSpecs = {}
    if lastResultNewBest then
        pillSpecs[#pillSpecs + 1] = {
            text = "★ " .. H.L("NEW_RECORD"),
            fg = { 1.00, 0.92, 0.42 },
            rim = { 1.00, 0.82, 0.24 },
            bg = { 0.30, 0.22, 0.04 },
        }
    end
    if lastResult.allKool then
        pillSpecs[#pillSpecs + 1] = {
            text = "✦ " .. H.L("ALL_KOOL"),
            fg = { 0.52, 0.98, 1.00 },
            rim = { 0.36, 0.92, 1.00 },
            bg = { 0.06, 0.24, 0.32 },
        }
    elseif lastResult.fullCombo then
        pillSpecs[#pillSpecs + 1] = {
            text = "★ " .. H.L("FULL_COMBO"),
            fg = { 0.46, 0.96, 0.68 },
            rim = { 0.34, 0.88, 0.58 },
            bg = { 0.06, 0.24, 0.16 },
        }
    end
    if lastResult.autoPlay then
        pillSpecs[#pillSpecs + 1] = {
            text = H.L("AUTO_UNRANKED"),
            fg = { 0.84, 0.64, 1.00 },
            rim = { 0.66, 0.44, 0.90 },
            bg = { 0.20, 0.10, 0.30 },
        }
    elseif lastResult.noFail then
        pillSpecs[#pillSpecs + 1] = {
            text = H.L("NOFAIL_UNRANKED"),
            fg = { 0.54, 0.92, 0.74 },
            rim = { 0.34, 0.78, 0.59 },
            bg = { 0.08, 0.22, 0.16 },
        }
    end
    H.layoutResultPills(pillSpecs)

    -- Left Column: 80x80 Hexagonal GradeBadge Emblem + Final Score & Delta + Server Rank
    ui.resGradeFS:SetText(grade)
    ui.resGradeFS:SetTextColor(gc[1], gc[2], gc[3])
    H.setFontSize(ui.resGradeFS, (#grade >= 2) and 30 or 36, true)
    if ui.resGradeBadge then
        ui.resGradeBadge:SetVertexColor(gc[1], gc[2], gc[3], 1)
    end
    ui.resGradeGlow:SetVertexColor(gc[1], gc[2], gc[3], grade == "S+" and 0.68 or 0.42)

    ui.resScoreLbl:SetText(H.L("SCORE"))
    local finalScore = H.safeScoreInt(lastResult.score)
    ui.resScoreVal:SetText(format("%07d", finalScore))
    if ui.resDeltaFS then
        local prevBest = tonumber(lastResult.prevBestScore) or 0
        local delta = tonumber(lastResult.scoreDelta) or (finalScore - prevBest)
        if lastResultNewBest and delta > 0 then
            if prevBest > 0 then
                ui.resDeltaFS:SetText(H.L("SCORE_UP_FMT", delta))
                ui.resDeltaFS:SetTextColor(0.42, 0.98, 0.66)
            else
                ui.resDeltaFS:SetText(H.L("FIRST_CLEAR"))
                ui.resDeltaFS:SetTextColor(1.00, 0.88, 0.36)
            end
            ui.resDeltaFS:Show()
        else
            ui.resDeltaFS:SetText("")
            ui.resDeltaFS:Hide()
        end
    end

    ui.resAccLbl:SetText(H.L("ACCURACY"))
    ui.resAccVal:SetText(format("%.2f%%", tonumber(lastResult.accuracy) or 0))
    ui.resComboLbl:SetText(H.L("MAX_COMBO"))
    H.fitText(ui.resComboLbl, 74, 12, 10, true)

    local totalNotes = tonumber(lastResult.totalNotes) or 0
    if totalNotes > 0 then
        ui.resComboVal:SetText(format("%d / %d", tonumber(lastResult.maxCombo) or 0, totalNotes))
    else
        ui.resComboVal:SetText(tostring(tonumber(lastResult.maxCombo) or 0))
    end
    H.fitText(ui.resComboVal, 90, 13, 10, true)

    -- Live Server Rank Card (170 x 42)
    local boardKey = Game.GetRankBoard(diff)
    if ui.resRankTitle then
        ui.resRankTitle:SetText(H.L("SERVER_RANK"))
    end
    if lastResult.autoPlay then
        ui.resRankFS:SetText("|cffC98CFF" .. H.L("AUTO_UNRANKED") .. "|r")
        ui.resRankBox.rim:SetColorTexture(0.56, 0.36, 0.78, 0.92)
    elseif lastResult.noFail then
        ui.resRankFS:SetText("|cff56C896" .. H.L("NOFAIL_UNRANKED") .. "|r")
        ui.resRankBox.rim:SetColorTexture(0.34, 0.78, 0.59, 0.92)
    else
        local rank, totalPlayers = H.getMyServerRank(boardKey)
        if rank and totalPlayers and totalPlayers > 0 then
            ui.resRankFS:SetText(format("|cffFFD83A#%d|r |cff88A8BC/ %d|r", rank, totalPlayers))
            ui.resRankBox.rim:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.96)
        else
            ui.resRankFS:SetText("|cff6E8292" .. H.L("UNRANKED") .. "|r")
            ui.resRankBox.rim:SetColorTexture(0.22, 0.30, 0.38, 0.88)
        end
    end
    H.fitText(ui.resRankFS, 160, 13, 10, true)

    -- Right Column: 5 Colored Judgment Bars (124px) + Visual FAST/SLOW Timing Balance Bar (240px)
    local counts = lastResult.counts or {}
    local sumJudged = 0
    for i = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[i]
        sumJudged = sumJudged + H.getCount(counts, info.key, info.low)
    end
    local denom = max(1, sumJudged)
    for i = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[i]
        local c = H.getCount(counts, info.key, info.low)
        ui.resJudgeVal[info.key]:SetText(tostring(c))
        ui.resJudgeBar[info.key]:SetWidth(max(2, floor((c / denom) * 124 + 0.5)))
    end

    local fast = max(0, floor((tonumber(lastResult.fastCount) or tonumber(lastResult.fast) or 0) + 0.5))
    local slow = max(0, floor((tonumber(lastResult.slowCount) or tonumber(lastResult.slow) or 0) + 0.5))
    local fsTotal = fast + slow
    local halfMax = 116
    if ui.resFastFS then ui.resFastFS:SetText(format("FAST %d", fast)) end
    if ui.resSlowFS then ui.resSlowFS:SetText(format("SLOW %d", slow)) end
    if ui.resTimingLbl then ui.resTimingLbl:SetText(H.L("TIMING_BALANCE")) end
    if ui.resFastBar and ui.resSlowBar then
        if fsTotal > 0 then
            local fw = floor((fast / fsTotal) * halfMax + 0.5)
            local sw = floor((slow / fsTotal) * halfMax + 0.5)
            if fast > 0 then
                ui.resFastBar:SetWidth(max(3, fw))
                ui.resFastBar:Show()
            else
                ui.resFastBar:Hide()
            end
            if slow > 0 then
                ui.resSlowBar:SetWidth(max(3, sw))
                ui.resSlowBar:Show()
            else
                ui.resSlowBar:Hide()
            end
        else
            ui.resFastBar:Hide()
            ui.resSlowBar:Hide()
        end
    end

    local groove = floor((tonumber(lastResult.groove) or 0) + 0.5)
    local offMs = floor((tonumber(st.offsetMs) or 0) + 0.5)
    ui.resExtraFS:SetText(format("|cffB8CCD8%s|r |cff4CE6FF%d%%|r  ·  |cffB8CCD8%s|r |cffFFD83A%+dms|r",
        H.L("GROOVE"), groove, H.L("OFFSET_SHORT"), offMs))
    H.fitText(ui.resExtraFS, 244, 12, 10, true)

    ui.resRetryBtn:SetLabel(H.L("RETRY"))
    ui.resBackBtn:SetLabel(H.L("BACK_TO_SONGS"))
    ui.resFootHint:SetText(H.L("RESULT_HINT"))
    H.fitText(ui.resFootHint, 452, 11, 10, true)
    H.updateWindowBestText()
end

-- ===========================================================================
-- VIEW A BUILDERS (460 x 412 COMPACT LOBBY)
-- ===========================================================================
function H.buildLobbyHero(parent)
    -- Top Hero Card (460 x 74, y = 0) with Cover Banner + Scrim + 8-Bar Level Meter + 8-Bar EQ
    local hero = H.makeBox(parent, DIM.AREA_W, 74, 0.05, 0.08, 0.13, 0.94, 0.20, 0.30, 0.38, 0.96)
    hero:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    local heroCover = hero:CreateTexture(nil, "BACKGROUND", nil, 0)
    heroCover:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    heroCover:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -1, 1)
    heroCover:SetTexture(MEDIA .. "StageBg")
    H.safeTexCoord(heroCover, 0.01, 0.99, 0.12, 0.88)
    ui.heroCoverTex = heroCover

    local scrimAll = hero:CreateTexture(nil, "BORDER", nil, 0)
    scrimAll:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    scrimAll:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -1, 1)
    scrimAll:SetColorTexture(0.03, 0.05, 0.09, 0.26)

    local scrimL1 = hero:CreateTexture(nil, "BORDER", nil, 1)
    scrimL1:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    scrimL1:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 1, 1)
    scrimL1:SetWidth(310)
    scrimL1:SetColorTexture(0.03, 0.05, 0.09, 0.42)

    local scrimL2 = hero:CreateTexture(nil, "BORDER", nil, 2)
    scrimL2:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    scrimL2:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 1, 1)
    scrimL2:SetWidth(240)
    scrimL2:SetColorTexture(0.02, 0.04, 0.08, 0.34)

    local scrimL3 = hero:CreateTexture(nil, "BORDER", nil, 3)
    scrimL3:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    scrimL3:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 1, 1)
    scrimL3:SetWidth(150)
    scrimL3:SetColorTexture(0.02, 0.03, 0.06, 0.24)

    local scrimBot = hero:CreateTexture(nil, "BORDER", nil, 4)
    scrimBot:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 1, 1)
    scrimBot:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -1, 1)
    scrimBot:SetHeight(20)
    scrimBot:SetColorTexture(0.02, 0.04, 0.08, 0.36)

    local heroStripe = hero:CreateTexture(nil, "ARTWORK", nil, 2)
    heroStripe:SetPoint("TOPLEFT", hero, "TOPLEFT", 1, -1)
    heroStripe:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -1, -1)
    heroStripe:SetHeight(3)
    heroStripe:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 1)
    ui.heroStripe = heroStripe

    local heroTitle = hero:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heroTitle:SetPoint("TOPLEFT", hero, "TOPLEFT", 10, -7)
    heroTitle:SetWidth(322)
    heroTitle._fitFixedWidth = 322
    heroTitle:SetJustifyH("LEFT")
    heroTitle:SetWordWrap(false)
    heroTitle:SetTextColor(1, 1, 1)
    H.setFontSize(heroTitle, 18, true)
    H.safeShadow(heroTitle, 0.96)
    ui.heroTitle = heroTitle

    local heroArtist = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroArtist:SetPoint("TOPLEFT", heroTitle, "BOTTOMLEFT", 0, -3)
    heroArtist:SetWidth(322)
    heroArtist._fitFixedWidth = 322
    heroArtist:SetJustifyH("LEFT")
    heroArtist:SetWordWrap(false)
    heroArtist:SetTextColor(0.66, 0.90, 1.00)
    H.setFontSize(heroArtist, 12, true)
    H.safeShadow(heroArtist, 0.94)
    ui.heroArtist = heroArtist

    local heroMeta = hero:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroMeta:SetPoint("BOTTOMLEFT", hero, "BOTTOMLEFT", 10, 7)
    heroMeta:SetWidth(356)
    heroMeta._fitFixedWidth = 356
    heroMeta:SetJustifyH("LEFT")
    heroMeta:SetWordWrap(false)
    heroMeta:SetTextColor(0.88, 0.94, 0.98)
    H.setFontSize(heroMeta, 12, true)
    H.safeShadow(heroMeta, 0.94)
    ui.heroMeta = heroMeta

    -- Right top: 8-Segment Difficulty Level Meter (110 x 20)
    local diffMeter = H.makeBox(hero, 110, 20, 0.03, 0.06, 0.10, 0.86, 0.22, 0.34, 0.44, 0.92)
    diffMeter:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -8, -8)

    local heroLvFS = diffMeter:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    heroLvFS:SetPoint("LEFT", diffMeter, "LEFT", 5, 0)
    heroLvFS:SetWidth(36)
    heroLvFS:SetJustifyH("LEFT")
    heroLvFS:SetWordWrap(false)
    H.setFontSize(heroLvFS, 11, true)
    ui.heroLvFS = heroLvFS

    ui.heroDiffBars = {}
    for bi = 1, DIM.DIFF_BARS do
        local seg = diffMeter:CreateTexture(nil, "ARTWORK", nil, 1)
        seg:SetPoint("LEFT", diffMeter, "LEFT", 43 + (bi - 1) * 8, 0)
        seg:SetSize(6, 11)
        seg:SetColorTexture(0.14, 0.20, 0.28, 0.58)
        ui.heroDiffBars[bi] = seg
    end

    -- Right bottom: 8-Bar BPM Equalizer (76 x 24) + Song Preview Button (62 x 24)
    local eqBox = H.makeBox(hero, 76, 24, 0.03, 0.05, 0.09, 0.84, 0.18, 0.28, 0.38, 0.90)
    eqBox:SetPoint("BOTTOMRIGHT", hero, "BOTTOMRIGHT", -8, 7)

    local previewBtn = H.makeArcButton(hero, 66, 24, "♪ " .. H.L("PREVIEW_PLAY"), "gray", 11)
    previewBtn:SetPoint("RIGHT", eqBox, "LEFT", -6, 0)
    previewBtn._minFontH = 9
    previewBtn:SetScript("OnClick", function()
        local st = H.getState()
        local song = H.getSongById(st.songId)
        H.startPreview(song)
    end)
    ui.previewBtn = previewBtn
    ui.idleBars = {}
    for i = 1, DIM.IDLE_VIS_BARS do
        local bar = eqBox:CreateTexture(nil, "ARTWORK", nil, 1)
        bar:SetPoint("BOTTOMLEFT", eqBox, "BOTTOMLEFT", 7 + (i - 1) * 8, 3)
        bar:SetSize(6, 6)
        bar:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.92)
        ui.idleBars[i] = bar

        local tip = eqBox:CreateTexture(nil, "OVERLAY", nil, 1)
        tip:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 1)
        tip:SetSize(6, 2)
        tip:SetColorTexture(0.92, 0.98, 1.0, 0.92)
    end
end

function H.buildLobbySongList(parent)
    -- Middle Left: 5-Song List (212 x 204, x = 0, y = -78)
    local leftCard = H.makeBox(parent, DIM.MID_LEFT_W, DIM.MID_H, 0.06, 0.09, 0.13, 0.94, 0.18, 0.28, 0.36, 0.96)
    leftCard:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -78)

    local listHead = CreateFrame("Frame", nil, leftCard)
    listHead:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 1, -1)
    listHead:SetPoint("TOPRIGHT", leftCard, "TOPRIGHT", -1, -1)
    listHead:SetHeight(22)
    local lhBg = listHead:CreateTexture(nil, "BACKGROUND")
    lhBg:SetAllPoints(listHead)
    lhBg:SetColorTexture(0.10, 0.16, 0.22, 0.96)
    local lhLine = listHead:CreateTexture(nil, "ARTWORK")
    lhLine:SetPoint("BOTTOMLEFT", listHead, "BOTTOMLEFT", 0, 0)
    lhLine:SetPoint("BOTTOMRIGHT", listHead, "BOTTOMRIGHT", 0, 0)
    lhLine:SetHeight(1)
    lhLine:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.72)

    local songListTitle = listHead:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    songListTitle:SetPoint("LEFT", listHead, "LEFT", 8, 0)
    songListTitle:SetTextColor(0.88, 0.95, 1.00)
    H.setFontSize(songListTitle, 13, true)
    ui.songListTitle = songListTitle

    local songCountFS = listHead:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    songCountFS:SetPoint("RIGHT", listHead, "RIGHT", -8, 0)
    songCountFS:SetTextColor(1.0, 0.85, 0.30)
    H.setFontSize(songCountFS, 12, true)
    ui.songCountFS = songCountFS

    -- Viewport: 204 x 180 (fits 5 rows x 33px + 4 x 3px = 177px with zero scroll)
    local songScroll = CreateFrame("ScrollFrame", nil, leftCard)
    songScroll:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 4, -23)
    songScroll:SetPoint("BOTTOMRIGHT", leftCard, "BOTTOMRIGHT", -4, 1)
    songScroll:EnableMouseWheel(true)

    local songContent = CreateFrame("Frame", nil, songScroll)
    songContent:SetSize(DIM.MID_LEFT_W - 8, 177)
    songScroll:SetScrollChild(songContent)
    songScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxS = max(0, songContent:GetHeight() - self:GetHeight())
        local nextS = H.clamp((self:GetVerticalScroll() or 0) - delta * 36, 0, maxS)
        self:SetVerticalScroll(nextS)
    end)

    ui.songScroll = songScroll
    ui.songContent = songContent
    ui.songRows = {}
end

function H.buildLobbyMidRight(parent)
    -- Middle Right: Mode + Clean 2-Row Play Card + Spacious Personal Best (242 x 204, x = 218, y = -78)
    local midRight = CreateFrame("Frame", nil, parent)
    midRight:SetSize(DIM.MID_RIGHT_W, DIM.MID_H)
    midRight:SetPoint("TOPLEFT", parent, "TOPLEFT", 218, -78)

    -- 1) Mode Selector Pills (4K / 5K / 7K, 58 x 28 each) + Compact Modifiers Drawer Toggle (56 x 28) -> 242px
    ui.modeBtns = {}
    for i = 1, #CFG.MODES do
        local m = CFG.MODES[i]
        local btn = H.makeArcButton(midRight, 58, 28, m, "gray", 13)
        btn:SetPoint("TOPLEFT", midRight, "TOPLEFT", (i - 1) * 62, 0)
        local capturedMode = m
        btn:SetScript("OnClick", function()
            local st = H.getState()
            st.mode = capturedMode
            rebindLane = nil
            H.setCapture(false)
            H.playSfx("select")
            H.refreshLobby()
            H.refreshRankings()
        end)
        ui.modeBtns[m] = btn
    end

    local modToggleBtn = H.makeArcButton(midRight, 56, 28, H.L("MOD_BTN"), "gray", 12)
    modToggleBtn:SetPoint("TOPLEFT", midRight, "TOPLEFT", 186, 0)
    modToggleBtn._minFontH = 10
    modToggleBtn:SetScript("OnClick", function()
        modDrawerOpen = not modDrawerOpen
        H.playSfx("select")
        H.refreshLobby()
    end)
    ui.modToggleBtn = modToggleBtn

    -- 2) Compact 2-Row Play Card (242 x 74, y = -33): Speed -/+, Sync -/+, KeySFX ON/OFF
    local optCard = H.makeBox(midRight, DIM.MID_RIGHT_W, 74, 0.07, 0.10, 0.15, 0.92, 0.18, 0.28, 0.36, 0.95)
    optCard:SetPoint("TOPLEFT", midRight, "TOPLEFT", 0, -33)

    -- Row 1 (y = -8..-34): Speed
    local optSpdLbl = optCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    optSpdLbl:SetPoint("TOPLEFT", optCard, "TOPLEFT", 8, -14)
    optSpdLbl:SetWidth(42)
    optSpdLbl._fitFixedWidth = 42
    optSpdLbl:SetJustifyH("LEFT")
    optSpdLbl:SetWordWrap(false)
    optSpdLbl:SetTextColor(0.76, 0.84, 0.92)
    H.setFontSize(optSpdLbl, 12, true)
    ui.optSpdLbl = optSpdLbl

    local optSpdMinus = H.makeArcButton(optCard, 24, 26, "-", "gray", 14)
    optSpdMinus:SetPoint("TOPLEFT", optCard, "TOPLEFT", 52, -8)
    optSpdMinus:SetScript("OnClick", function()
        H.adjustSpeed(-0.25)
        H.playSfx("select")
    end)

    local optSpdVal = optCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    optSpdVal:SetPoint("LEFT", optSpdMinus, "RIGHT", 2, 0)
    optSpdVal:SetWidth(54)
    optSpdVal:SetJustifyH("CENTER")
    optSpdVal:SetTextColor(1.0, 0.88, 0.34)
    H.setFontSize(optSpdVal, 13, true)
    ui.optSpdVal = optSpdVal

    local optSpdPlus = H.makeArcButton(optCard, 24, 26, "+", "gray", 14)
    optSpdPlus:SetPoint("LEFT", optSpdVal, "RIGHT", 2, 0)
    optSpdPlus:SetScript("OnClick", function()
        H.adjustSpeed(0.25)
        H.playSfx("select")
    end)

    -- Row 2 (y = -40..-66): Sync
    local optOffLbl = optCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    optOffLbl:SetPoint("TOPLEFT", optCard, "TOPLEFT", 8, -46)
    optOffLbl:SetWidth(42)
    optOffLbl._fitFixedWidth = 42
    optOffLbl:SetJustifyH("LEFT")
    optOffLbl:SetWordWrap(false)
    optOffLbl:SetTextColor(0.76, 0.84, 0.92)
    H.setFontSize(optOffLbl, 12, true)
    ui.optOffLbl = optOffLbl

    local optOffMinus = H.makeArcButton(optCard, 24, 26, "-", "gray", 14)
    optOffMinus:SetPoint("TOPLEFT", optCard, "TOPLEFT", 52, -40)
    optOffMinus:SetScript("OnClick", function()
        local st = H.getState()
        st.offsetMs = H.clamp((tonumber(st.offsetMs) or 0) - 5, -200, 200)
        H.playSfx("select")
        H.refreshLobby()
    end)

    local optOffVal = optCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    optOffVal:SetPoint("LEFT", optOffMinus, "RIGHT", 2, 0)
    optOffVal:SetWidth(54)
    optOffVal:SetJustifyH("CENTER")
    optOffVal:SetTextColor(1.0, 0.88, 0.34)
    H.setFontSize(optOffVal, 13, true)
    ui.optOffVal = optOffVal

    local optOffPlus = H.makeArcButton(optCard, 24, 26, "+", "gray", 14)
    optOffPlus:SetPoint("LEFT", optOffVal, "RIGHT", 2, 0)
    optOffPlus:SetScript("OnClick", function()
        local st = H.getState()
        st.offsetMs = H.clamp((tonumber(st.offsetMs) or 0) + 5, -200, 200)
        H.playSfx("select")
        H.refreshLobby()
    end)

    -- Right KeySFX & Auto Toggle Stack (68 x 27 each, gap 4, x = 166..234, y = -8..-66)
    local keySfxBtn = H.makeArcButton(optCard, 68, 27, "", "gray", 12)
    keySfxBtn:SetPoint("TOPLEFT", optCard, "TOPLEFT", 166, -8)
    keySfxBtn._minFontH = 10
    keySfxBtn:SetScript("OnClick", function()
        local st = H.getState()
        st.keySound = not (st.keySound == true)
        H.playSfx("select")
        H.refreshLobby()
    end)
    ui.keySfxBtn = keySfxBtn

    local autoBtn = H.makeArcButton(optCard, 68, 27, "", "gray", 12)
    autoBtn:SetPoint("TOPLEFT", optCard, "TOPLEFT", 166, -39)
    autoBtn._minFontH = 10
    autoBtn:SetScript("OnClick", function()
        local st = H.getState()
        st.autoPlay = not (st.autoPlay == true)
        H.playSfx("select")
        H.refreshLobby()
    end)
    ui.autoBtn = autoBtn

    -- 3) Spacious Personal Best Card (242 x 92, y = -112..-204) with 46x46 GradeBadge
    local recCard = H.makeBox(midRight, DIM.MID_RIGHT_W, 92, 0.06, 0.09, 0.14, 0.92, 0.18, 0.28, 0.36, 0.95)
    recCard:SetPoint("TOPLEFT", midRight, "TOPLEFT", 0, -112)

    local recGradeBox = CreateFrame("Frame", nil, recCard)
    recGradeBox:SetSize(52, 52)
    recGradeBox:SetPoint("LEFT", recCard, "LEFT", 8, 0)

    local recGradeGlow = recGradeBox:CreateTexture(nil, "BACKGROUND", nil, 0)
    recGradeGlow:SetSize(58, 58)
    recGradeGlow:SetPoint("CENTER", recGradeBox, "CENTER", 0, 0)
    recGradeGlow:SetTexture(MEDIA .. "HitGlow")
    recGradeGlow:SetBlendMode("ADD")
    recGradeGlow:Hide()
    ui.recGradeGlow = recGradeGlow

    local recGradeBadge = recGradeBox:CreateTexture(nil, "ARTWORK", nil, 1)
    recGradeBadge:SetSize(46, 46)
    recGradeBadge:SetPoint("CENTER", recGradeBox, "CENTER", 0, 0)
    recGradeBadge:SetTexture(MEDIA .. "GradeBadge")
    recGradeBadge:SetVertexColor(0.32, 0.42, 0.52, 0.72)
    ui.recGradeBadge = recGradeBadge

    local recGradeFS = recGradeBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    recGradeFS:SetPoint("CENTER", recGradeBox, "CENTER", 0, 0)
    H.setFontSize(recGradeFS, 21, true)
    H.safeShadow(recGradeFS, 0.94)
    ui.recGradeFS = recGradeFS

    local recScoreLbl = recCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    recScoreLbl:SetPoint("TOPLEFT", recCard, "TOPLEFT", 66, -8)
    recScoreLbl:SetTextColor(0.64, 0.76, 0.84)
    H.setFontSize(recScoreLbl, 11, true)
    ui.recScoreLbl = recScoreLbl

    local recPlaysFS = recCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    recPlaysFS:SetPoint("TOPRIGHT", recCard, "TOPRIGHT", -8, -8)
    recPlaysFS:SetJustifyH("RIGHT")
    recPlaysFS:SetTextColor(0.56, 0.68, 0.78)
    H.setFontSize(recPlaysFS, 11, true)
    ui.recPlaysFS = recPlaysFS

    local recScoreVal = recCard:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    recScoreVal:SetPoint("TOPLEFT", recCard, "TOPLEFT", 66, -23)
    recScoreVal:SetTextColor(1.0, 0.88, 0.30)
    H.setFontSize(recScoreVal, 16, true)
    H.safeShadow(recScoreVal, 0.92)
    ui.recScoreVal = recScoreVal

    local recAccVal = recCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    recAccVal:SetPoint("TOPLEFT", recCard, "TOPLEFT", 66, -47)
    recAccVal:SetWidth(94)
    recAccVal._fitFixedWidth = 94
    recAccVal:SetJustifyH("LEFT")
    recAccVal:SetWordWrap(false)
    recAccVal:SetTextColor(0.42, 0.92, 1.00)
    H.setFontSize(recAccVal, 13, true)
    ui.recAccVal = recAccVal

    local recComboVal = recCard:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    recComboVal:SetPoint("TOPRIGHT", recCard, "TOPRIGHT", -8, -47)
    recComboVal:SetWidth(74)
    recComboVal._fitFixedWidth = 74
    recComboVal:SetJustifyH("RIGHT")
    recComboVal:SetWordWrap(false)
    recComboVal:SetTextColor(1.0, 0.90, 0.44)
    H.setFontSize(recComboVal, 13, true)
    ui.recComboVal = recComboVal

    local recBadgesFS = recCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    recBadgesFS:SetPoint("BOTTOMLEFT", recCard, "BOTTOMLEFT", 66, 8)
    recBadgesFS:SetWidth(166)
    recBadgesFS._fitFixedWidth = 166
    recBadgesFS:SetJustifyH("LEFT")
    recBadgesFS:SetWordWrap(false)
    H.setFontSize(recBadgesFS, 12, true)
    ui.recBadgesFS = recBadgesFS

    -- 4) Compact Modifiers Drawer (242 x 92, pops cleanly over recCard when MOD is active)
    local modDrawer = H.makeBox(midRight, DIM.MID_RIGHT_W, 92, 0.05, 0.08, 0.13, 0.98, 1.00, 0.82, 0.26, 0.96)
    modDrawer:SetPoint("TOPLEFT", midRight, "TOPLEFT", 0, -112)
    modDrawer:SetFrameLevel(recCard:GetFrameLevel() + 10)
    modDrawer:Hide()
    ui.modDrawer = modDrawer

    ui.modEffBtns = {}
    for i, eff in ipairs(CFG.EFFECTORS) do
        local b = H.makeArcButton(modDrawer, 74, 24, eff, "gray", 11)
        b:SetPoint("TOPLEFT", modDrawer, "TOPLEFT", 6 + (i - 1) * 78, -6)
        b._minFontH = 9
        local capturedEff = eff
        b:SetScript("OnClick", function()
            local st = H.getState()
            st.effector = capturedEff
            H.playSfx("select")
            H.refreshLobby()
        end)
        ui.modEffBtns[eff] = b
    end

    ui.modCovBtns = {}
    for i, cov in ipairs(CFG.COVERS) do
        local b = H.makeArcButton(modDrawer, 74, 24, cov, "gray", 11)
        b:SetPoint("TOPLEFT", modDrawer, "TOPLEFT", 6 + (i - 1) * 78, -34)
        b._minFontH = 9
        local capturedCov = cov
        b:SetScript("OnClick", function()
            local st = H.getState()
            st.laneCover = capturedCov
            H.playSfx("select")
            H.refreshLobby()
        end)
        ui.modCovBtns[cov] = b
    end

    local modNoFailBtn = H.makeArcButton(modDrawer, 124, 24, H.L("NOFAIL_TAG"), "gray", 11)
    modNoFailBtn:SetPoint("BOTTOMLEFT", modDrawer, "BOTTOMLEFT", 6, 6)
    modNoFailBtn._minFontH = 9
    modNoFailBtn:SetScript("OnClick", function()
        local st = H.getState()
        st.noFail = not (st.noFail == true)
        H.playSfx("select")
        H.refreshLobby()
    end)
    ui.modNoFailBtn = modNoFailBtn

    local modNoteFS = modDrawer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    modNoteFS:SetPoint("LEFT", modNoFailBtn, "RIGHT", 6, 0)
    modNoteFS:SetPoint("RIGHT", modDrawer, "RIGHT", -6, 0)
    modNoteFS:SetJustifyH("LEFT")
    modNoteFS:SetWordWrap(false)
    modNoteFS:SetTextColor(0.76, 0.84, 0.90)
    H.setFontSize(modNoteFS, 10, true)
    modNoteFS:SetText(H.L("NOFAIL_UNRANKED"))
    H.fitText(modNoteFS, 100, 10, 8, true)
end

function H.buildLobbyBottomDeck(parent)
    -- Bottom Interactive Key Layout Deck (460 x 62, x = 0, y = -286..-348)
    local keyStrip = H.makeBox(parent, DIM.AREA_W, 62, 0.06, 0.09, 0.14, 0.92, 0.18, 0.28, 0.36, 0.95)
    keyStrip:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -286)
    ui.keyStrip = keyStrip
    ui.keyButtons = {}

    local keyStripTitle = keyStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    keyStripTitle:SetPoint("TOPLEFT", keyStrip, "TOPLEFT", 9, -3)
    keyStripTitle:SetTextColor(0.84, 0.92, 0.98)
    H.setFontSize(keyStripTitle, 12, true)
    ui.keyStripTitle = keyStripTitle

    local keyStripHint = keyStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    keyStripHint:SetPoint("TOPRIGHT", keyStrip, "TOPRIGHT", -9, -4)
    keyStripHint:SetJustifyH("RIGHT")
    H.setFontSize(keyStripHint, 11, true)
    ui.keyStripHint = keyStripHint

    -- Footer Launch Bar: START STAGE Button (224 x 34, y = -356..-390) + Key Hint (-397..-410)
    local startGlowOuter = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
    startGlowOuter:SetSize(234, 40)
    startGlowOuter:SetPoint("TOP", parent, "TOP", 0, -353)
    startGlowOuter:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.24)
    ui.startGlowOuter = startGlowOuter

    local startGlowInner = parent:CreateTexture(nil, "BACKGROUND", nil, 0)
    startGlowInner:SetSize(228, 36)
    startGlowInner:SetPoint("TOP", parent, "TOP", 0, -355)
    startGlowInner:SetColorTexture(0.60, 0.94, 1.00, 0.65)
    ui.startGlowInner = startGlowInner

    local startBtn = H.makeArcButton(parent, 224, 34, H.L("START_STAGE"), "blue", 15)
    startBtn:SetPoint("TOP", parent, "TOP", 0, -356)
    startBtn:SetSelected(true, CFG.ACCENT)
    local startShine = startBtn:CreateTexture(nil, "ARTWORK", nil, 1)
    startShine:SetPoint("TOPLEFT", startBtn, "TOPLEFT", 2, -2)
    startShine:SetPoint("TOPRIGHT", startBtn, "TOPRIGHT", -2, -2)
    startShine:SetHeight(11)
    startShine:SetColorTexture(0.58, 0.94, 1.00, 0.26)
    startBtn:SetScript("OnClick", function() H.startSelectedStage() end)
    ui.startBtn = startBtn

    local readyHint = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    readyHint:SetPoint("BOTTOM", parent, "BOTTOM", 0, 2)
    readyHint:SetWidth(452)
    readyHint._fitFixedWidth = 452
    readyHint:SetJustifyH("CENTER")
    readyHint:SetWordWrap(false)
    readyHint:SetTextColor(0.62, 0.72, 0.80)
    H.setFontSize(readyHint, 11, true)
    ui.readyHint = readyHint
end

function H.buildLobbyView(area)
    lobbyView = CreateFrame("Frame", nil, area)
    lobbyView:SetAllPoints(area)

    local lobbyBg = lobbyView:CreateTexture(nil, "BACKGROUND", nil, -8)
    lobbyBg:SetAllPoints(lobbyView)
    lobbyBg:SetTexture(MEDIA .. "StageBg")
    lobbyBg:SetVertexColor(0.86, 0.92, 1.0, 0.58)

    H.buildLobbyHero(lobbyView)
    H.buildLobbySongList(lobbyView)
    H.buildLobbyMidRight(lobbyView)
    H.buildLobbyBottomDeck(lobbyView)

    -- Non-intrusive toast overlay centered cleanly inside 460px
    local toast = H.makeBox(lobbyView, 380, 26, 0.26, 0.12, 0.08, 0.96, 0.96, 0.44, 0.28, 0.96)
    toast:SetPoint("TOP", lobbyView, "TOP", 0, -6)
    toast:SetFrameLevel(lobbyView:GetFrameLevel() + 25)
    local toastFS = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toastFS:SetPoint("CENTER", toast, "CENTER", 0, 0)
    toastFS:SetWidth(364)
    toastFS._fitFixedWidth = 364
    toastFS:SetWordWrap(false)
    H.setFontSize(toastFS, 12, true)
    toast:Hide()
    ui.toast = toast
    ui.toastFS = toastFS
end

-- ===========================================================================
-- VIEW B BUILDERS (460 x 412 COMPACT STAGE PLAYFIELD)
-- ===========================================================================
function H.buildStageHud(parent)
    local hud = H.makeBox(parent, DIM.AREA_W, 50, 0.06, 0.10, 0.14, 0.96, 0.18, 0.28, 0.36, 0.96)
    hud:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    pf.hud = hud

    local hudAccent = hud:CreateTexture(nil, "ARTWORK")
    hudAccent:SetPoint("TOPLEFT", hud, "TOPLEFT", 1, -1)
    hudAccent:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -1, -1)
    hudAccent:SetHeight(2)
    hudAccent:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.96)
    pf.hudAccent = hudAccent

    -- Row 1 (y = -4): 28x18 Thumb (5..35) + Title (39..155) + Mode/Lv (159..215) | SCORE (220..308) + ACC (313..365) + FEVER (370..404) + STOP (409..455)
    local hudThumbRim = hud:CreateTexture(nil, "ARTWORK", nil, 0)
    hudThumbRim:SetPoint("TOPLEFT", hud, "TOPLEFT", 5, -4)
    hudThumbRim:SetSize(30, 20)
    hudThumbRim:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.95)
    pf.hudThumbRim = hudThumbRim

    local hudThumbTex = hud:CreateTexture(nil, "ARTWORK", nil, 2)
    hudThumbTex:SetPoint("TOPLEFT", hudThumbRim, "TOPLEFT", 1, -1)
    hudThumbTex:SetSize(28, 18)
    hudThumbTex:SetTexture(MEDIA .. "StageBg")
    H.safeTexCoord(hudThumbTex, 0.14, 0.96, 0.04, 0.96)
    pf.hudThumbTex = hudThumbTex

    local titleFS = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    titleFS:SetPoint("LEFT", hudThumbRim, "RIGHT", 4, 0)
    titleFS:SetWidth(116)
    titleFS._fitFixedWidth = 116
    titleFS:SetJustifyH("LEFT")
    titleFS:SetWordWrap(false)
    titleFS:SetTextColor(1, 1, 1)
    H.setFontSize(titleFS, 13, true)
    H.safeShadow(titleFS, 0.90)
    pf.titleFS = titleFS

    local modeDiffPill = CreateFrame("Frame", nil, hud)
    modeDiffPill:SetSize(56, 18)
    modeDiffPill:SetPoint("LEFT", titleFS, "RIGHT", 4, 0)
    local mdBg = modeDiffPill:CreateTexture(nil, "BACKGROUND")
    mdBg:SetAllPoints(modeDiffPill)
    mdBg:SetColorTexture(0.10, 0.24, 0.30, 0.94)
    pf.modeDiffBg = mdBg
    local mdFS = modeDiffPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mdFS:SetPoint("CENTER", modeDiffPill, "CENTER", 0, 0)
    mdFS:SetWordWrap(false)
    H.setFontSize(mdFS, 11, true)
    pf.modeDiffFS = mdFS

    local stopBtn = H.makeArcButton(hud, 46, 20, H.L("STOP_STAGE"), "red", 12)
    stopBtn:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -5, -4)
    stopBtn:SetScript("OnClick", function() H.stopStage("abort", false) end)
    pf.stopBtn = stopBtn

    local feverBox = CreateFrame("Frame", nil, hud)
    feverBox:SetSize(34, 18)
    feverBox:SetPoint("RIGHT", stopBtn, "LEFT", -5, 0)
    local feverBg = feverBox:CreateTexture(nil, "BACKGROUND")
    feverBg:SetAllPoints(feverBox)
    feverBg:SetColorTexture(0.12, 0.17, 0.23, 0.92)
    pf.feverBg = feverBg
    local feverFS = feverBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    feverFS:SetPoint("CENTER", feverBox, "CENTER", 0, 0)
    H.setFontSize(feverFS, 12, true)
    feverFS:SetText("x1")
    pf.feverFS = feverFS

    local accVal = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    accVal:SetPoint("RIGHT", feverBox, "LEFT", -5, 0)
    accVal:SetWidth(52)
    accVal:SetJustifyH("RIGHT")
    accVal:SetWordWrap(false)
    accVal:SetTextColor(0.55, 0.92, 1.00)
    H.setFontSize(accVal, 13, true)
    accVal:SetText("100.0%")
    pf.accVal = accVal

    local scoreVal = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    scoreVal:SetPoint("RIGHT", accVal, "LEFT", -5, 0)
    scoreVal:SetWidth(88)
    scoreVal:SetJustifyH("RIGHT")
    scoreVal:SetWordWrap(false)
    scoreVal:SetTextColor(1.0, 0.88, 0.24)
    H.setFontSize(scoreVal, 16, true)
    scoreVal:SetText("0000000")
    pf.scoreVal = scoreVal

    -- Row 2 (y = -29): Progress (5..113) + Timer (117..181) + GROOVE (186..230) + HP Bar (234..340) + % (344..378) + Speed -/val/+ (383..455)
    local progBg = H.makeBox(hud, 108, 10, 0.04, 0.07, 0.11, 0.96, 0.16, 0.24, 0.32, 0.95)
    progBg:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", 5, 7)
    local progBar = CreateFrame("StatusBar", nil, progBg)
    progBar:SetPoint("TOPLEFT", progBg, "TOPLEFT", 1, -1)
    progBar:SetPoint("BOTTOMRIGHT", progBg, "BOTTOMRIGHT", -1, 1)
    progBar:SetStatusBarTexture(PLAIN)
    progBar:SetMinMaxValues(0, 1)
    progBar:SetValue(0)
    progBar:SetStatusBarColor(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 1)
    pf.progBar = progBar

    local progLabel = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progLabel:SetPoint("LEFT", progBg, "RIGHT", 4, 0)
    progLabel:SetWidth(64)
    progLabel:SetJustifyH("LEFT")
    progLabel:SetWordWrap(false)
    progLabel:SetTextColor(0.76, 0.84, 0.90)
    H.setFontSize(progLabel, 11, true)
    progLabel:SetText("0:00 / 0:00")
    pf.progLabel = progLabel

    local spdPlus = H.makeArcButton(hud, 16, 17, "+", "gray", 12)
    spdPlus:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", -5, 4)
    spdPlus:SetScript("OnClick", function() H.adjustSpeed(0.25) end)

    local spdVal = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    spdVal:SetPoint("RIGHT", spdPlus, "LEFT", -1, 0)
    spdVal:SetWidth(38)
    spdVal:SetJustifyH("CENTER")
    spdVal:SetWordWrap(false)
    spdVal:SetTextColor(1.0, 0.88, 0.36)
    H.setFontSize(spdVal, 12, true)
    pf.spdVal = spdVal

    local spdMinus = H.makeArcButton(hud, 16, 17, "-", "gray", 12)
    spdMinus:SetPoint("RIGHT", spdVal, "LEFT", -1, 0)
    spdMinus:SetScript("OnClick", function() H.adjustSpeed(-0.25) end)

    local groovePct = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    groovePct:SetPoint("RIGHT", spdMinus, "LEFT", -5, 0)
    groovePct:SetWidth(34)
    groovePct:SetJustifyH("RIGHT")
    groovePct:SetWordWrap(false)
    groovePct:SetTextColor(1.0, 0.90, 0.42)
    H.setFontSize(groovePct, 12, true)
    groovePct:SetText("60%")
    pf.groovePct = groovePct

    local grooveFrame = H.makeBox(hud, 106, 12, 0.04, 0.07, 0.11, 0.96, 0.20, 0.36, 0.44, 1)
    grooveFrame:SetPoint("RIGHT", groovePct, "LEFT", -4, 0)
    pf.grooveRim = grooveFrame.rim

    local grooveBar = CreateFrame("StatusBar", nil, grooveFrame)
    grooveBar:SetPoint("TOPLEFT", grooveFrame, "TOPLEFT", 1, -1)
    grooveBar:SetPoint("BOTTOMRIGHT", grooveFrame, "BOTTOMRIGHT", -1, 1)
    grooveBar:SetStatusBarTexture(PLAIN)
    grooveBar:SetMinMaxValues(0, 100)
    grooveBar:SetValue(60)
    grooveBar:SetStatusBarColor(0.29, 0.82, 0.94, 1)
    pf.grooveBar = grooveBar

    -- Subtle 10-segment notches over Groove bar
    for seg = 1, 9 do
        local cut = grooveBar:CreateTexture(nil, "OVERLAY")
        cut:SetPoint("TOPLEFT", grooveBar, "TOPLEFT", floor(seg * 10.4), 0)
        cut:SetSize(1, 10)
        cut:SetColorTexture(0.03, 0.05, 0.08, 0.65)
    end

    local grooveLabel = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    grooveLabel:SetPoint("RIGHT", grooveFrame, "LEFT", -4, 0)
    grooveLabel:SetWidth(44)
    grooveLabel:SetJustifyH("RIGHT")
    grooveLabel:SetWordWrap(false)
    grooveLabel:SetTextColor(0.72, 0.90, 0.98)
    H.setFontSize(grooveLabel, 11, true)
    grooveLabel:SetText(H.L("GROOVE"))
end

function H.buildStageDeck(body)
    -- Left Turntable & Visualizer Deck (96 x 358, x = 0)
    local deck = H.makeBox(body, 96, 358, 0.05, 0.08, 0.13, 0.86, 0.18, 0.28, 0.36, 0.95)
    deck:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    pf.deck = deck

    local deckHead = deck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    deckHead:SetPoint("TOP", deck, "TOP", 0, -8)
    deckHead:SetTextColor(1.0, 0.56, 0.36)
    H.setFontSize(deckHead, 11, true)
    deckHead:SetText(H.L("KEY_SCRATCH"))

    local deck4kHead = deck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    deck4kHead:SetPoint("TOP", deck, "TOP", 0, -92)
    deck4kHead:SetTextColor(0.42, 0.92, 1.00)
    H.setFontSize(deck4kHead, 13, true)
    deck4kHead:SetText("4K MODE")
    deck4kHead:Hide()
    pf.deck4kHead = deck4kHead

    local deckGlow = deck:CreateTexture(nil, "ARTWORK", nil, 0)
    deckGlow:SetSize(96, 96)
    deckGlow:SetPoint("TOP", deck, "TOP", 0, -21)
    deckGlow:SetTexture(MEDIA .. "HitGlow")
    deckGlow:SetBlendMode("ADD")
    deckGlow:SetVertexColor(0.29, 0.78, 0.91, 0.26)
    pf.deckGlow = deckGlow

    -- Brushed metal DJ hardware deck housing (90 x 90) + rotating vinyl (68 x 68, offset -3, 0)
    local turntableBase = deck:CreateTexture(nil, "ARTWORK", nil, 1)
    turntableBase:SetSize(90, 90)
    turntableBase:SetPoint("TOP", deck, "TOP", 0, -24)
    turntableBase:SetTexture(MEDIA .. "TurntableBase")
    pf.turntableBase = turntableBase

    local vinyl = deck:CreateTexture(nil, "ARTWORK", nil, 3)
    vinyl:SetSize(68, 68)
    vinyl:SetPoint("CENTER", turntableBase, "CENTER", -3, 0)
    vinyl:SetTexture(MEDIA .. "Turntable")
    pf.vinyl = vinyl

    local deckHitRing = deck:CreateTexture(nil, "OVERLAY", nil, 2)
    deckHitRing:SetSize(68, 68)
    deckHitRing:SetPoint("CENTER", vinyl, "CENTER", 0, 0)
    deckHitRing:SetTexture(MEDIA .. "HitRing")
    deckHitRing:SetBlendMode("ADD")
    deckHitRing:Hide()
    pf.deckHitRing = deckHitRing

    local vinylBtn = CreateFrame("Button", nil, deck)
    vinylBtn:SetSize(90, 90)
    vinylBtn:SetPoint("CENTER", turntableBase, "CENTER", 0, 0)
    vinylBtn:SetScript("OnMouseDown", function() H.triggerManualLane(0, true) end)
    vinylBtn:SetScript("OnMouseUp", function() H.triggerManualLane(0, false) end)

    -- Sculpted KeyCapScratch arcade button (88 x 34)
    local scratchCap = CreateFrame("Button", nil, deck)
    scratchCap:SetSize(88, 34)
    scratchCap:SetPoint("TOP", turntableBase, "BOTTOM", 0, -10)
    pf.scratchCap = scratchCap
    pf.scratchCapBaseY = -10

    local scRim = scratchCap:CreateTexture(nil, "BACKGROUND", nil, -1)
    scRim:SetAllPoints(scratchCap)
    scRim:SetColorTexture(0.92, 0.40, 0.28, 0.80)
    pf.scratchCapRim = scRim

    local scTex = scratchCap:CreateTexture(nil, "ARTWORK", nil, 0)
    scTex:SetPoint("TOPLEFT", scratchCap, "TOPLEFT", 1, -1)
    scTex:SetPoint("BOTTOMRIGHT", scratchCap, "BOTTOMRIGHT", -1, 1)
    scTex:SetTexture(MEDIA .. "KeyCapScratch")
    scTex:SetVertexColor(0.76, 0.76, 0.76, 1)
    pf.scratchCapTex = scTex

    local scLit = scratchCap:CreateTexture(nil, "ARTWORK", nil, 1)
    scLit:SetPoint("TOPLEFT", scratchCap, "TOPLEFT", 1, -1)
    scLit:SetPoint("BOTTOMRIGHT", scratchCap, "BOTTOMRIGHT", -1, 1)
    scLit:SetBlendMode("ADD")
    scLit:SetColorTexture(1.0, 0.52, 0.28, 0)
    scLit:Hide()
    pf.scratchCapLit = scLit

    local scLblBg = scratchCap:CreateTexture(nil, "ARTWORK", nil, 2)
    scLblBg:SetPoint("TOPLEFT", scratchCap, "TOPLEFT", 5, -2)
    scLblBg:SetPoint("BOTTOMRIGHT", scratchCap, "BOTTOMRIGHT", -5, 2)
    scLblBg:SetColorTexture(0.03, 0.04, 0.07, 0.58)

    local scKeyFS = scratchCap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scKeyFS:SetPoint("CENTER", scratchCap, "CENTER", 0, 6)
    H.setFontSize(scKeyFS, 12, true)
    H.safeShadow(scKeyFS, 0.96)
    scKeyFS:SetTextColor(1, 0.94, 0.88)
    pf.scratchCapKeyFS = scKeyFS

    local scSubFS = scratchCap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scSubFS:SetPoint("CENTER", scratchCap, "CENTER", 0, -8)
    H.setFontSize(scSubFS, 10, true)
    H.safeShadow(scSubFS, 0.96)
    scSubFS:SetTextColor(1.0, 0.66, 0.48)
    scSubFS:SetText(H.L("KEY_SCRATCH"))

    scratchCap:SetScript("OnMouseDown", function() H.triggerManualLane(0, true) end)
    scratchCap:SetScript("OnMouseUp", function() H.triggerManualLane(0, false) end)

    pf.turntableWidgets = { deckHead, deckGlow, turntableBase, vinyl, vinylBtn, scratchCap }

    -- 4 BPM LEDs + BPM readout
    pf.beatLeds = {}
    for i = 1, 4 do
        local led = deck:CreateTexture(nil, "ARTWORK")
        led:SetSize(14, 5)
        led:SetPoint("TOPLEFT", deck, "TOPLEFT", 11 + (i - 1) * 20, -170)
        led:SetColorTexture(0.20, 0.30, 0.38, 0.85)
        pf.beatLeds[i] = led
    end

    local deckBpmFS = deck:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    deckBpmFS:SetPoint("TOP", deck, "TOP", 0, -184)
    deckBpmFS:SetTextColor(0.62, 0.78, 0.88)
    H.setFontSize(deckBpmFS, 12, true)
    pf.deckBpmFS = deckBpmFS

    -- Compact 8-Bar BPM + Hit-Reactive Spectrum Visualizer (88 x 116)
    local visBox = H.makeBox(deck, 88, 116, 0.04, 0.06, 0.10, 0.94, 0.16, 0.24, 0.32, 0.92)
    visBox:SetPoint("BOTTOM", deck, "BOTTOM", 0, 14)
    pf.visBars = {}
    for i = 1, DIM.STAGE_VIS_BARS do
        local bx = 5 + (i - 1) * 10
        local bar = visBox:CreateTexture(nil, "ARTWORK")
        bar:SetPoint("BOTTOMLEFT", visBox, "BOTTOMLEFT", bx, 5)
        bar:SetSize(8, 8)
        bar:SetColorTexture(0.29, 0.78, 0.91, 0.92)
        pf.visBars[i] = bar

        local cap = visBox:CreateTexture(nil, "OVERLAY")
        cap:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 1)
        cap:SetSize(8, 2)
        cap:SetColorTexture(0.92, 0.98, 1.00, 0.95)
    end
end

function H.buildStageHighway(body)
    local highway = CreateFrame("Frame", nil, body)
    highway:SetSize(222, 358)
    highway:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 115, 0)
    pf.highway = highway

    -- Dark highway backdrop scrim so notes stay ultra-clear over live BGA
    local hwBack = highway:CreateTexture(nil, "BACKGROUND", nil, -6)
    hwBack:SetAllPoints(highway)
    hwBack:SetColorTexture(0.02, 0.04, 0.07, 0.92)

    local railGlowL = highway:CreateTexture(nil, "OVERLAY", nil, 1)
    railGlowL:SetPoint("TOPRIGHT", highway, "TOPLEFT", 2, 0)
    railGlowL:SetPoint("BOTTOMRIGHT", highway, "BOTTOMLEFT", 2, 0)
    railGlowL:SetWidth(6)
    railGlowL:SetBlendMode("ADD")
    railGlowL:SetColorTexture(0.24, 0.78, 0.94, 0.10)
    pf.railGlowL = railGlowL

    local railGlowR = highway:CreateTexture(nil, "OVERLAY", nil, 1)
    railGlowR:SetPoint("TOPLEFT", highway, "TOPRIGHT", -2, 0)
    railGlowR:SetPoint("BOTTOMLEFT", highway, "BOTTOMRIGHT", -2, 0)
    railGlowR:SetWidth(6)
    railGlowR:SetBlendMode("ADD")
    railGlowR:SetColorTexture(0.24, 0.78, 0.94, 0.10)
    pf.railGlowR = railGlowR

    local railL = highway:CreateTexture(nil, "OVERLAY", nil, 2)
    railL:SetPoint("TOPLEFT", highway, "TOPLEFT", 0, 0)
    railL:SetPoint("BOTTOMLEFT", highway, "BOTTOMLEFT", 0, 0)
    railL:SetWidth(4)
    railL:SetColorTexture(0.29, 0.78, 0.91, 0.90)
    pf.railL = railL

    local railR = highway:CreateTexture(nil, "OVERLAY", nil, 2)
    railR:SetPoint("TOPRIGHT", highway, "TOPRIGHT", 0, 0)
    railR:SetPoint("BOTTOMRIGHT", highway, "BOTTOMRIGHT", 0, 0)
    railR:SetWidth(4)
    railR:SetColorTexture(0.29, 0.78, 0.91, 0.90)
    pf.railR = railR

    local laneBgLayer = CreateFrame("Frame", nil, highway)
    laneBgLayer:SetPoint("TOPLEFT", highway, "TOPLEFT", 4, -2)
    laneBgLayer:SetPoint("BOTTOMRIGHT", highway, "BOTTOMRIGHT", -4, 4)
    pf.laneBgLayer = laneBgLayer

    local noteClip = CreateFrame("Frame", nil, highway)
    noteClip:SetClipsChildren(true)
    pf.noteClip = noteClip

    local gridLayer = CreateFrame("Frame", nil, noteClip)
    gridLayer:SetAllPoints(noteClip)
    gridLayer:SetFrameLevel(noteClip:GetFrameLevel() + 1)
    pf.gridLayer = gridLayer

    local holdLayer = CreateFrame("Frame", nil, noteClip)
    holdLayer:SetAllPoints(noteClip)
    holdLayer:SetFrameLevel(noteClip:GetFrameLevel() + 2)
    pf.holdLayer = holdLayer

    local noteLayer = CreateFrame("Frame", nil, noteClip)
    noteLayer:SetAllPoints(noteClip)
    noteLayer:SetFrameLevel(noteClip:GetFrameLevel() + 3)
    pf.noteLayer = noteLayer

    local coverLayer = CreateFrame("Frame", nil, noteClip)
    coverLayer:SetAllPoints(noteClip)
    coverLayer:SetFrameLevel(noteClip:GetFrameLevel() + 5)
    pf.coverLayer = coverLayer

    local coverCurtain = coverLayer:CreateTexture(nil, "ARTWORK", nil, 1)
    coverCurtain:SetColorTexture(0.05, 0.08, 0.12, 0.96)
    coverCurtain:Hide()
    pf.coverCurtain = coverCurtain

    local coverEdge = coverLayer:CreateTexture(nil, "OVERLAY", nil, 2)
    coverEdge:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.95)
    coverEdge:Hide()
    pf.coverEdge = coverEdge

    local fxLayer = CreateFrame("Frame", nil, highway)
    fxLayer:SetAllPoints(highway)
    fxLayer:SetFrameLevel(noteClip:GetFrameLevel() + 6)
    pf.fxLayer = fxLayer

    local judgeGlow = fxLayer:CreateTexture(nil, "ARTWORK", nil, 2)
    judgeGlow:SetTexture(PLAIN)
    judgeGlow:SetBlendMode("ADD")
    judgeGlow:SetVertexColor(0.32, 0.88, 1.00, 0.34)
    pf.judgeGlow = judgeGlow

    -- Luminous Laser JudgeBar TGA (spans innerW + 6)
    local judgeBar = fxLayer:CreateTexture(nil, "ARTWORK", nil, 4)
    judgeBar:SetTexture(MEDIA .. "JudgeBar")
    judgeBar:SetVertexColor(0.92, 0.96, 1.0, 0.92)
    pf.judgeBar = judgeBar

    local pedalFlashBar = fxLayer:CreateTexture(nil, "ARTWORK", nil, 5)
    pedalFlashBar:SetBlendMode("ADD")
    pedalFlashBar:SetColorTexture(1.0, 0.86, 0.26, 0)
    pedalFlashBar:Hide()
    pf.pedalFlashBar = pedalFlashBar

    for i = 1, DIM.GRID_POOL do
        local line = gridLayer:CreateTexture(nil, "BACKGROUND")
        line:SetColorTexture(0.42, 0.72, 0.88, 0.30)
        line:Hide()
        pf.gridPool[i] = line
    end

    for i = 1, DIM.HOLD_POOL do
        local bodyTex = holdLayer:CreateTexture(nil, "ARTWORK", nil, 1)
        bodyTex:SetTexture(MEDIA .. "HoldBody")
        bodyTex:Hide()
        local capTex = holdLayer:CreateTexture(nil, "ARTWORK", nil, 2)
        capTex:SetColorTexture(1, 1, 1, 0.9)
        capTex:Hide()
        pf.holdPool[i] = { body = bodyTex, cap = capTex }
    end

    for i = 1, DIM.NOTE_POOL do
        local nt = noteLayer:CreateTexture(nil, "ARTWORK", nil, 3)
        nt:Hide()
        pf.notePool[i] = nt
    end

    for idx = 1, #CFG.ALL_COLUMN_LANES do
        local laneId = CFG.ALL_COLUMN_LANES[idx]
        local bg = laneBgLayer:CreateTexture(nil, "BACKGROUND", nil, -2)
        bg:Hide()
        pf.laneBgTex[laneId] = bg

        local div = laneBgLayer:CreateTexture(nil, "BORDER")
        div:SetColorTexture(0.24, 0.36, 0.46, 0.55)
        div:Hide()
        pf.laneDivTex[laneId] = div

        local beam = fxLayer:CreateTexture(nil, "ARTWORK", nil, 1)
        beam:SetTexture(MEDIA .. "Beam")
        beam:SetBlendMode("ADD")
        beam:SetAlpha(0)
        beam:Hide()
        pf.laneBeams[laneId] = beam

        local ring = fxLayer:CreateTexture(nil, "OVERLAY", nil, 2)
        ring:SetTexture(MEDIA .. "HitRing")
        ring:SetBlendMode("ADD")
        ring:SetAlpha(0)
        ring:Hide()
        pf.laneRings[laneId] = ring

        local spark = fxLayer:CreateTexture(nil, "OVERLAY", nil, 3)
        spark:SetTexture(MEDIA .. "HitGlow")
        spark:SetBlendMode("ADD")
        spark:SetAlpha(0)
        spark:Hide()
        pf.laneSparks[laneId] = spark

        local cap = CreateFrame("Button", nil, fxLayer)
        local cTex = cap:CreateTexture(nil, "ARTWORK", nil, 0)
        cTex:SetAllPoints(cap)
        cap.tex = cTex
        local cLit = cap:CreateTexture(nil, "ARTWORK", nil, 1)
        cLit:SetAllPoints(cap)
        cLit:SetBlendMode("ADD")
        cLit:Hide()
        cap.litOverlay = cLit
        local cLblBg = cap:CreateTexture(nil, "ARTWORK", nil, 2)
        cLblBg:SetPoint("LEFT", cap, "LEFT", 2, 1)
        cLblBg:SetPoint("RIGHT", cap, "RIGHT", -2, 1)
        cLblBg:SetHeight(16)
        cLblBg:SetColorTexture(0.02, 0.04, 0.08, 0.64)
        cap.labelBg = cLblBg
        local cText = cap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cText:SetPoint("CENTER", cap, "CENTER", 0, 1)
        H.setFontSize(cText, 12, true)
        H.safeShadow(cText, 0.96)
        cap.text = cText
        cap:Hide()
        local captured = laneId
        cap:SetScript("OnMouseDown", function() H.triggerManualLane(captured, true) end)
        cap:SetScript("OnMouseUp", function() H.triggerManualLane(captured, false) end)
        pf.laneCaps[laneId] = cap

        pf.beamAlpha[laneId] = 0
        pf.sparkTimer[laneId] = 0
        pf.ringTimer[laneId] = 0
        pf.autoFlash[laneId] = 0
    end

    -- Pedal lane (6)
    local pedalBeam = fxLayer:CreateTexture(nil, "ARTWORK", nil, 0)
    pedalBeam:SetTexture(MEDIA .. "Beam")
    pedalBeam:SetBlendMode("ADD")
    pedalBeam:SetVertexColor(1.00, 0.80, 0.24, 0)
    pedalBeam:Hide()
    pf.laneBeams[6] = pedalBeam

    local pedalRing = fxLayer:CreateTexture(nil, "OVERLAY", nil, 2)
    pedalRing:SetTexture(MEDIA .. "HitRing")
    pedalRing:SetBlendMode("ADD")
    pedalRing:SetVertexColor(1.00, 0.86, 0.34, 0)
    pedalRing:Hide()
    pf.laneRings[6] = pedalRing

    local pedalSpark = fxLayer:CreateTexture(nil, "OVERLAY", nil, 4)
    pedalSpark:SetTexture(MEDIA .. "HitGlow")
    pedalSpark:SetBlendMode("ADD")
    pedalSpark:SetVertexColor(1.00, 0.86, 0.34, 0)
    pedalSpark:Hide()
    pf.laneSparks[6] = pedalSpark

    local pedalCap = CreateFrame("Button", nil, fxLayer)
    local pTex = pedalCap:CreateTexture(nil, "ARTWORK", nil, 0)
    pTex:SetAllPoints(pedalCap)
    pTex:SetTexture(MEDIA .. "KeyCapPedal")
    pTex:SetVertexColor(0.76, 0.76, 0.76, 1)
    pedalCap.tex = pTex
    local pLit = pedalCap:CreateTexture(nil, "ARTWORK", nil, 1)
    pLit:SetAllPoints(pedalCap)
    pLit:SetBlendMode("ADD")
    pLit:Hide()
    pedalCap.litOverlay = pLit
    local pLblBg = pedalCap:CreateTexture(nil, "ARTWORK", nil, 2)
    pLblBg:SetPoint("CENTER", pedalCap, "CENTER", 0, 0)
    pLblBg:SetSize(132, 15)
    pLblBg:SetColorTexture(0.03, 0.04, 0.06, 0.64)
    pf.pedalLblBg = pLblBg
    local pText = pedalCap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pText:SetPoint("CENTER", pedalCap, "CENTER", 0, 0)
    H.setFontSize(pText, 11, true)
    H.safeShadow(pText, 0.96)
    pText:SetTextColor(1.0, 0.94, 0.68)
    pedalCap.text = pText
    pedalCap:SetScript("OnMouseDown", function() H.triggerManualLane(6, true) end)
    pedalCap:SetScript("OnMouseUp", function() H.triggerManualLane(6, false) end)
    pedalCap:Hide()
    pf.laneCaps[6] = pedalCap
    pf.beamAlpha[6] = 0
    pf.sparkTimer[6] = 0
    pf.ringTimer[6] = 0
    pf.autoFlash[6] = 0

    -- Center Overlay (Countdown 42px + Combo 34px + Judgment 26px + FAST/SLOW 12px)
    local overlay = CreateFrame("Frame", nil, highway)
    overlay:SetAllPoints(highway)
    overlay:SetFrameLevel(fxLayer:GetFrameLevel() + 6)

    local countFS = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    countFS:SetPoint("CENTER", overlay, "CENTER", 0, 42)
    H.setFontSize(countFS, 42, true)
    H.safeShadow(countFS, 0.96)
    countFS:SetTextColor(1.0, 0.88, 0.30)
    countFS:Hide()
    pf.countFS = countFS

    local comboHolder = CreateFrame("Frame", nil, overlay)
    comboHolder:SetSize(170, 58)
    comboHolder:SetPoint("CENTER", overlay, "BOTTOM", 0, 232)
    comboHolder:Hide()
    pf.comboHolder = comboHolder

    local comboTitle = comboHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    comboTitle:SetPoint("TOP", comboHolder, "TOP", 0, -1)
    H.setFontSize(comboTitle, 11, true)
    comboTitle:SetTextColor(0.68, 0.92, 1.00)
    comboTitle:SetText(H.L("COMBO"))

    local comboNum = comboHolder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    comboNum:SetPoint("TOP", comboTitle, "BOTTOM", 0, 1)
    H.setFontSize(comboNum, 34, true)
    H.safeShadow(comboNum, 0.96)
    comboNum:SetText("0")
    pf.comboNum = comboNum

    local judgeHolder = CreateFrame("Frame", nil, overlay)
    judgeHolder:SetSize(184, 48)
    judgeHolder:SetPoint("CENTER", overlay, "BOTTOM", 0, 152)
    judgeHolder:Hide()
    pf.judgeHolder = judgeHolder

    local judgeFS = judgeHolder:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    judgeFS:SetPoint("TOP", judgeHolder, "TOP", 0, -2)
    H.setFontSize(judgeFS, 26, true)
    H.safeShadow(judgeFS, 0.96)
    judgeFS:Hide()
    pf.judgeFS = judgeFS

    local timingFS = judgeHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    timingFS:SetPoint("TOP", judgeFS, "BOTTOM", 0, -2)
    H.setFontSize(timingFS, 12, true)
    H.safeShadow(timingFS, 0.94)
    timingFS:Hide()
    pf.timingFS = timingFS
end

function H.buildStageRightPanel(body)
    -- Right Live Stats Panel (104 x 358, x = 356..460)
    local right = H.makeBox(body, 104, 358, 0.05, 0.08, 0.13, 0.86, 0.18, 0.28, 0.36, 0.95)
    right:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
    pf.right = right

    local tagsFS = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tagsFS:SetPoint("TOPLEFT", right, "TOPLEFT", 4, -8)
    tagsFS:SetPoint("TOPRIGHT", right, "TOPRIGHT", -4, -8)
    tagsFS:SetHeight(16)
    tagsFS:SetJustifyH("CENTER")
    tagsFS:SetWordWrap(false)
    H.setFontSize(tagsFS, 11, true)
    pf.tagsFS = tagsFS

    local sep1 = right:CreateTexture(nil, "ARTWORK")
    sep1:SetPoint("TOPLEFT", right, "TOPLEFT", 6, -30)
    sep1:SetPoint("TOPRIGHT", right, "TOPRIGHT", -6, -30)
    sep1:SetHeight(1)
    sep1:SetColorTexture(0.22, 0.34, 0.44, 0.80)

    -- 5 Judgment Breakdown Rows (12px labels & counts + 92px mini bars)
    pf.judgeCountFS = {}
    pf.judgeBarTex = {}
    for idx = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[idx]
        local ry = -40 - (idx - 1) * 34
        local lbl = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", right, "TOPLEFT", 6, ry)
        lbl:SetTextColor(info.r, info.g, info.b)
        H.setFontSize(lbl, 12, true)
        lbl:SetText(info.label)

        local val = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        val:SetPoint("TOPRIGHT", right, "TOPRIGHT", -6, ry)
        val:SetJustifyH("RIGHT")
        val:SetTextColor(1.0, 0.92, 0.56)
        H.setFontSize(val, 12, true)
        val:SetText("0")
        pf.judgeCountFS[info.key] = val

        local track = right:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("TOPLEFT", right, "TOPLEFT", 6, ry - 17)
        track:SetSize(92, 6)
        track:SetColorTexture(0.05, 0.08, 0.12, 0.94)

        local fill = right:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        fill:SetSize(1, 6)
        fill:SetColorTexture(info.r, info.g, info.b, 0.92)
        pf.judgeBarTex[info.key] = fill
    end

    local sep2 = right:CreateTexture(nil, "ARTWORK")
    sep2:SetPoint("TOPLEFT", right, "TOPLEFT", 6, -214)
    sep2:SetPoint("TOPRIGHT", right, "TOPRIGHT", -6, -214)
    sep2:SetHeight(1)
    sep2:SetColorTexture(0.22, 0.34, 0.44, 0.80)

    local maxComboLbl = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    maxComboLbl:SetPoint("TOP", right, "TOP", 0, -224)
    maxComboLbl:SetWidth(94)
    maxComboLbl._fitFixedWidth = 94
    maxComboLbl:SetJustifyH("CENTER")
    maxComboLbl:SetWordWrap(false)
    maxComboLbl:SetTextColor(0.76, 0.84, 0.90)
    H.setFontSize(maxComboLbl, 12, true)
    maxComboLbl:SetText(H.L("MAX_COMBO"))
    H.fitText(maxComboLbl, 94, 12, 10, true)

    local maxComboVal = right:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    maxComboVal:SetPoint("TOP", right, "TOP", 0, -242)
    maxComboVal:SetWidth(94)
    maxComboVal:SetJustifyH("CENTER")
    maxComboVal:SetTextColor(1.0, 0.88, 0.34)
    H.setFontSize(maxComboVal, 13, true)
    maxComboVal:SetText("0")
    pf.maxComboVal = maxComboVal

    local sep3 = right:CreateTexture(nil, "ARTWORK")
    sep3:SetPoint("TOPLEFT", right, "TOPLEFT", 12, -266)
    sep3:SetPoint("TOPRIGHT", right, "TOPRIGHT", -12, -266)
    sep3:SetHeight(1)
    sep3:SetColorTexture(0.22, 0.34, 0.44, 0.55)

    local fsSplitLbl = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fsSplitLbl:SetPoint("TOP", right, "TOP", 0, -274)
    fsSplitLbl:SetWidth(94)
    fsSplitLbl:SetJustifyH("CENTER")
    fsSplitLbl:SetTextColor(0.65, 0.76, 0.84)
    H.setFontSize(fsSplitLbl, 11, true)
    fsSplitLbl:SetText("FAST / SLOW")

    local fsSplitVal = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fsSplitVal:SetPoint("TOP", right, "TOP", 0, -291)
    fsSplitVal:SetWidth(94)
    fsSplitVal:SetJustifyH("CENTER")
    H.setFontSize(fsSplitVal, 12, true)
    fsSplitVal:SetText("|cff4CE6FF0|r / |cffFF9E3D0|r")
    pf.fsSplitVal = fsSplitVal

    local paceLbl = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    paceLbl:SetPoint("TOP", right, "TOP", 0, -310)
    paceLbl:SetWidth(94)
    paceLbl:SetJustifyH("CENTER")
    paceLbl:SetTextColor(0.65, 0.76, 0.84)
    H.setFontSize(paceLbl, 10, true)
    paceLbl:SetText(H.L("PACE_LABEL"))

    local paceVal = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    paceVal:SetPoint("TOP", right, "TOP", 0, -323)
    paceVal:SetWidth(94)
    paceVal:SetJustifyH("CENTER")
    H.setFontSize(paceVal, 12, true)
    paceVal:SetText("|cff7B8C99--|r")
    pf.paceVal = paceVal

    local sideHint = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sideHint:SetPoint("BOTTOM", right, "BOTTOM", 0, 5)
    sideHint:SetWidth(96)
    sideHint._fitFixedWidth = 96
    sideHint:SetJustifyH("CENTER")
    sideHint:SetWordWrap(false)
    sideHint:SetTextColor(0.56, 0.66, 0.74)
    H.setFontSize(sideHint, 10, true)
    sideHint:SetText("R · PgUp/Dn · ESC")
    H.fitText(sideHint, 96, 10, 9, true)
end

function H.buildStageView(area)
    stageView = CreateFrame("Frame", nil, area)
    stageView:SetAllPoints(area)
    stageView:Hide()

    H.buildStageHud(stageView)

    local body = CreateFrame("Frame", nil, stageView)
    body:SetPoint("TOPLEFT", stageView, "TOPLEFT", 0, -54)
    body:SetSize(DIM.AREA_W, 358)
    pf.body = body

    -- Live Beat-Reactive BGA: StageBg + full-stage Cover_<songId> artwork + dark contrast wash
    local stageBg = body:CreateTexture(nil, "BACKGROUND", nil, -8)
    stageBg:SetAllPoints(body)
    stageBg:SetTexture(MEDIA .. "StageBg")
    stageBg:SetVertexColor(0.84, 0.90, 0.98, 0.96)

    local bgaCover = body:CreateTexture(nil, "BACKGROUND", nil, -6)
    bgaCover:SetAllPoints(body)
    bgaCover:SetTexture(MEDIA .. "StageBg")
    H.safeTexCoord(bgaCover, 0.02, 0.98, 0.02, 0.98)
    bgaCover:SetAlpha(0.20)
    pf.bgaCoverTex = bgaCover

    local bgaScrim = body:CreateTexture(nil, "BACKGROUND", nil, -4)
    bgaScrim:SetAllPoints(body)
    bgaScrim:SetColorTexture(0.02, 0.04, 0.07, 0.36)

    H.buildStageDeck(body)
    H.buildStageHighway(body)
    H.buildStageRightPanel(body)

    -- Low-Groove (<25% HP) crimson danger vignette edges across stage perimeter
    local dangerLayer = CreateFrame("Frame", nil, body)
    dangerLayer:SetAllPoints(body)
    dangerLayer:SetFrameLevel(body:GetFrameLevel() + 20)
    local dTop = dangerLayer:CreateTexture(nil, "OVERLAY", nil, 5)
    dTop:SetPoint("TOPLEFT", dangerLayer, "TOPLEFT", 0, 0)
    dTop:SetPoint("TOPRIGHT", dangerLayer, "TOPRIGHT", 0, 0)
    dTop:SetHeight(12)
    dTop:Hide()
    local dBot = dangerLayer:CreateTexture(nil, "OVERLAY", nil, 5)
    dBot:SetPoint("BOTTOMLEFT", dangerLayer, "BOTTOMLEFT", 0, 0)
    dBot:SetPoint("BOTTOMRIGHT", dangerLayer, "BOTTOMRIGHT", 0, 0)
    dBot:SetHeight(12)
    dBot:Hide()
    local dLeft = dangerLayer:CreateTexture(nil, "OVERLAY", nil, 5)
    dLeft:SetPoint("TOPLEFT", dangerLayer, "TOPLEFT", 0, -12)
    dLeft:SetPoint("BOTTOMLEFT", dangerLayer, "BOTTOMLEFT", 0, 12)
    dLeft:SetWidth(12)
    dLeft:Hide()
    local dRight = dangerLayer:CreateTexture(nil, "OVERLAY", nil, 5)
    dRight:SetPoint("TOPRIGHT", dangerLayer, "TOPRIGHT", 0, -12)
    dRight:SetPoint("BOTTOMRIGHT", dangerLayer, "BOTTOMRIGHT", 0, 12)
    dRight:SetWidth(12)
    dRight:Hide()
    pf.dangerEdges = { dTop, dBot, dLeft, dRight }
end

-- ===========================================================================
-- VIEW C BUILDER (460 x 412 COMPACT STAGE RESULT)
-- ===========================================================================
function H.buildResultLeftCol(parent)
    -- Middle Left Showcase (184 x 272, x = 4, y = -82)
    local resLeft = H.makeBox(parent, 184, 272, 0.04, 0.07, 0.11, 0.95, 0.18, 0.28, 0.36, 0.95)
    resLeft:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -82)

    local gradeBox = CreateFrame("Frame", nil, resLeft)
    gradeBox:SetSize(84, 82)
    gradeBox:SetPoint("TOP", resLeft, "TOP", 0, -6)

    local gradeGlow = gradeBox:CreateTexture(nil, "BACKGROUND", nil, 0)
    gradeGlow:SetSize(96, 96)
    gradeGlow:SetPoint("CENTER", gradeBox, "CENTER", 0, 0)
    gradeGlow:SetTexture(MEDIA .. "HitGlow")
    gradeGlow:SetBlendMode("ADD")
    ui.resGradeGlow = gradeGlow

    local gradeBadge = gradeBox:CreateTexture(nil, "ARTWORK", nil, 1)
    gradeBadge:SetSize(80, 80)
    gradeBadge:SetPoint("CENTER", gradeBox, "CENTER", 0, 0)
    gradeBadge:SetTexture(MEDIA .. "GradeBadge")
    ui.resGradeBadge = gradeBadge

    local gradeFS = gradeBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    gradeFS:SetPoint("CENTER", gradeBox, "CENTER", 0, 0)
    H.setFontSize(gradeFS, 36, true)
    H.safeShadow(gradeFS, 0.96)
    ui.resGradeFS = gradeFS

    local resScoreLbl = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resScoreLbl:SetPoint("TOP", gradeBox, "BOTTOM", 0, -3)
    resScoreLbl:SetTextColor(0.66, 0.78, 0.86)
    H.setFontSize(resScoreLbl, 11, true)
    ui.resScoreLbl = resScoreLbl

    local resScoreVal = resLeft:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    resScoreVal:SetPoint("TOP", resScoreLbl, "BOTTOM", 0, -1)
    resScoreVal:SetTextColor(1.0, 0.88, 0.28)
    H.setFontSize(resScoreVal, 22, true)
    H.safeShadow(resScoreVal, 0.94)
    ui.resScoreVal = resScoreVal

    local resDeltaFS = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resDeltaFS:SetPoint("TOP", resScoreVal, "BOTTOM", 0, -2)
    resDeltaFS:SetTextColor(0.42, 0.98, 0.66)
    H.setFontSize(resDeltaFS, 12, true)
    resDeltaFS:Hide()
    ui.resDeltaFS = resDeltaFS

    local div = resLeft:CreateTexture(nil, "ARTWORK")
    div:SetPoint("TOPLEFT", resLeft, "TOPLEFT", 12, -152)
    div:SetPoint("TOPRIGHT", resLeft, "TOPRIGHT", -12, -152)
    div:SetHeight(1)
    div:SetColorTexture(0.20, 0.32, 0.42, 0.70)

    local resAccLbl = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resAccLbl:SetPoint("TOPLEFT", resLeft, "TOPLEFT", 12, -160)
    resAccLbl:SetTextColor(0.66, 0.78, 0.86)
    H.setFontSize(resAccLbl, 12, true)
    ui.resAccLbl = resAccLbl

    local resAccVal = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    resAccVal:SetPoint("TOPRIGHT", resLeft, "TOPRIGHT", -12, -160)
    resAccVal:SetTextColor(0.42, 0.92, 1.00)
    H.setFontSize(resAccVal, 13, true)
    ui.resAccVal = resAccVal

    local resComboLbl = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resComboLbl:SetPoint("TOPLEFT", resLeft, "TOPLEFT", 12, -184)
    resComboLbl:SetWidth(74)
    resComboLbl._fitFixedWidth = 74
    resComboLbl:SetJustifyH("LEFT")
    resComboLbl:SetWordWrap(false)
    resComboLbl:SetTextColor(0.66, 0.78, 0.86)
    H.setFontSize(resComboLbl, 12, true)
    ui.resComboLbl = resComboLbl

    local resComboVal = resLeft:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    resComboVal:SetPoint("TOPRIGHT", resLeft, "TOPRIGHT", -12, -184)
    resComboVal:SetWidth(90)
    resComboVal._fitFixedWidth = 90
    resComboVal:SetJustifyH("RIGHT")
    resComboVal:SetWordWrap(false)
    resComboVal:SetTextColor(1.0, 0.90, 0.44)
    H.setFontSize(resComboVal, 13, true)
    ui.resComboVal = resComboVal

    -- Live Server Rank Box (170 x 42)
    local rankBox = H.makeBox(resLeft, 170, 42, 0.08, 0.13, 0.19, 0.96, CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 0.92)
    rankBox:SetPoint("BOTTOM", resLeft, "BOTTOM", 0, 10)
    ui.resRankBox = rankBox

    local resRankTitle = rankBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resRankTitle:SetPoint("TOP", rankBox, "TOP", 0, -4)
    resRankTitle:SetTextColor(0.64, 0.84, 0.94)
    H.setFontSize(resRankTitle, 11, true)
    ui.resRankTitle = resRankTitle

    local resRankFS = rankBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    resRankFS:SetPoint("BOTTOM", rankBox, "BOTTOM", 0, 5)
    resRankFS:SetWidth(160)
    resRankFS._fitFixedWidth = 160
    resRankFS:SetJustifyH("CENTER")
    resRankFS:SetWordWrap(false)
    H.setFontSize(resRankFS, 13, true)
    ui.resRankFS = resRankFS
end

function H.buildResultRightCol(parent)
    -- Middle Right Analytics (260 x 272, x = 196, y = -82)
    local resRight = H.makeBox(parent, 260, 272, 0.04, 0.07, 0.11, 0.95, 0.18, 0.28, 0.36, 0.95)
    resRight:SetPoint("TOPLEFT", parent, "TOPLEFT", 196, -82)

    ui.resJudgeVal = {}
    ui.resJudgeBar = {}
    for idx = 1, #JUDGE_ROWS do
        local info = JUDGE_ROWS[idx]
        local ry = -14 - (idx - 1) * 30
        local lbl = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", resRight, "TOPLEFT", 10, ry)
        lbl:SetWidth(48)
        lbl:SetJustifyH("LEFT")
        lbl:SetTextColor(info.r, info.g, info.b)
        H.setFontSize(lbl, 13, true)
        lbl:SetText(info.label)

        local track = resRight:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT", lbl, "RIGHT", 6, 0)
        track:SetSize(124, 12)
        track:SetColorTexture(0.08, 0.11, 0.16, 0.96)

        local fill = resRight:CreateTexture(nil, "ARTWORK", nil, 1)
        fill:SetPoint("LEFT", track, "LEFT", 0, 0)
        fill:SetSize(2, 12)
        fill:SetColorTexture(info.r, info.g, info.b, 0.94)
        ui.resJudgeBar[info.key] = fill

        local val = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        val:SetPoint("TOPRIGHT", resRight, "TOPRIGHT", -10, ry)
        val:SetWidth(54)
        val:SetJustifyH("RIGHT")
        val:SetTextColor(1.0, 0.92, 0.56)
        H.setFontSize(val, 13, true)
        val:SetText("0")
        ui.resJudgeVal[info.key] = val
    end

    local resSep = resRight:CreateTexture(nil, "ARTWORK")
    resSep:SetPoint("TOPLEFT", resRight, "TOPLEFT", 10, -164)
    resSep:SetPoint("TOPRIGHT", resRight, "TOPRIGHT", -10, -164)
    resSep:SetHeight(1)
    resSep:SetColorTexture(0.22, 0.34, 0.44, 0.85)

    -- Visual FAST / SLOW Timing Balance Bar (240px track, 12px labels, 0ms tick)
    local resFastFS = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resFastFS:SetPoint("TOPLEFT", resRight, "TOPLEFT", 10, -174)
    resFastFS:SetTextColor(0.32, 0.90, 1.00)
    H.setFontSize(resFastFS, 12, true)
    ui.resFastFS = resFastFS

    local resTimingLbl = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resTimingLbl:SetPoint("TOP", resRight, "TOP", 0, -174)
    resTimingLbl:SetTextColor(0.68, 0.78, 0.86)
    H.setFontSize(resTimingLbl, 12, true)
    ui.resTimingLbl = resTimingLbl

    local resSlowFS = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resSlowFS:SetPoint("TOPRIGHT", resRight, "TOPRIGHT", -10, -174)
    resSlowFS:SetTextColor(1.00, 0.62, 0.24)
    H.setFontSize(resSlowFS, 12, true)
    ui.resSlowFS = resSlowFS

    local fsTrack = H.makeBox(resRight, 240, 14, 0.06, 0.09, 0.13, 0.98, 0.20, 0.30, 0.40, 0.95)
    fsTrack:SetPoint("TOP", resRight, "TOP", 0, -196)

    local resFastBar = fsTrack:CreateTexture(nil, "ARTWORK", nil, 1)
    resFastBar:SetPoint("RIGHT", fsTrack, "CENTER", -1, 0)
    resFastBar:SetSize(2, 10)
    resFastBar:SetColorTexture(0.26, 0.88, 1.00, 0.94)
    resFastBar:Hide()
    ui.resFastBar = resFastBar

    local resSlowBar = fsTrack:CreateTexture(nil, "ARTWORK", nil, 1)
    resSlowBar:SetPoint("LEFT", fsTrack, "CENTER", 1, 0)
    resSlowBar:SetSize(2, 10)
    resSlowBar:SetColorTexture(1.00, 0.56, 0.22, 0.94)
    resSlowBar:Hide()
    ui.resSlowBar = resSlowBar

    local centerTick = fsTrack:CreateTexture(nil, "OVERLAY", nil, 3)
    centerTick:SetPoint("CENTER", fsTrack, "CENTER", 0, 0)
    centerTick:SetSize(2, 18)
    centerTick:SetColorTexture(1, 1, 1, 0.96)

    local zeroFS = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zeroFS:SetPoint("TOP", fsTrack, "BOTTOM", 0, -4)
    zeroFS:SetTextColor(0.76, 0.86, 0.94)
    H.setFontSize(zeroFS, 11, true)
    zeroFS:SetText("0ms")

    local resExtraFS = resRight:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resExtraFS:SetPoint("BOTTOM", resRight, "BOTTOM", 0, 10)
    resExtraFS:SetWidth(244)
    resExtraFS._fitFixedWidth = 244
    resExtraFS:SetJustifyH("CENTER")
    resExtraFS:SetWordWrap(false)
    H.setFontSize(resExtraFS, 12, true)
    ui.resExtraFS = resExtraFS
end

function H.buildResultView(area)
    resultView = CreateFrame("Frame", nil, area)
    resultView:SetAllPoints(area)
    resultView:Hide()

    local resBg = resultView:CreateTexture(nil, "BACKGROUND", nil, -8)
    resBg:SetAllPoints(resultView)
    resBg:SetTexture(MEDIA .. "StageBg")
    resBg:SetVertexColor(0.84, 0.90, 1.0, 0.58)

    -- Top Cover Banner (452 x 74, x = 4, y = -4)
    local resBanner = H.makeBox(resultView, 452, 74, 0.05, 0.08, 0.13, 0.96, 0.20, 0.30, 0.38, 0.98)
    resBanner:SetPoint("TOPLEFT", resultView, "TOPLEFT", 4, -4)
    ui.resBanner = resBanner

    local resCover = resBanner:CreateTexture(nil, "BACKGROUND", nil, 0)
    resCover:SetPoint("TOPLEFT", resBanner, "TOPLEFT", 1, -1)
    resCover:SetPoint("BOTTOMRIGHT", resBanner, "BOTTOMRIGHT", -1, 1)
    resCover:SetTexture(MEDIA .. "StageBg")
    H.safeTexCoord(resCover, 0.01, 0.99, 0.14, 0.86)
    resCover:SetAlpha(0.40)
    ui.resCoverTex = resCover

    local bannerScrim = resBanner:CreateTexture(nil, "BORDER", nil, 1)
    bannerScrim:SetPoint("TOPLEFT", resBanner, "TOPLEFT", 1, -1)
    bannerScrim:SetPoint("BOTTOMRIGHT", resBanner, "BOTTOMRIGHT", -1, 1)
    bannerScrim:SetColorTexture(0.03, 0.05, 0.09, 0.56)

    local resTopStripe = resBanner:CreateTexture(nil, "ARTWORK", nil, 2)
    resTopStripe:SetPoint("TOPLEFT", resBanner, "TOPLEFT", 1, -1)
    resTopStripe:SetPoint("TOPRIGHT", resBanner, "TOPRIGHT", -1, -1)
    resTopStripe:SetHeight(3)
    resTopStripe:SetColorTexture(CFG.ACCENT[1], CFG.ACCENT[2], CFG.ACCENT[3], 1)
    ui.resTopStripe = resTopStripe

    local resHeaderFS = resBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    resHeaderFS:SetPoint("TOP", resBanner, "TOP", 0, -6)
    H.setFontSize(resHeaderFS, 24, true)
    H.safeShadow(resHeaderFS, 0.96)
    ui.resHeaderFS = resHeaderFS

    local resSubFS = resBanner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resSubFS:SetPoint("TOP", resHeaderFS, "BOTTOM", 0, -1)
    resSubFS:SetWidth(436)
    resSubFS._fitFixedWidth = 436
    resSubFS:SetJustifyH("CENTER")
    resSubFS:SetWordWrap(false)
    resSubFS:SetTextColor(0.84, 0.92, 0.98)
    H.setFontSize(resSubFS, 12, true)
    H.safeShadow(resSubFS, 0.94)
    ui.resSubFS = resSubFS

    ui.resPills = {}
    for i = 1, 4 do
        local pill = CreateFrame("Frame", nil, resBanner)
        pill:SetSize(80, 18)
        local pRim = pill:CreateTexture(nil, "BACKGROUND", nil, -1)
        pRim:SetAllPoints(pill)
        pill.rim = pRim
        local pBg = pill:CreateTexture(nil, "BORDER", nil, 0)
        pBg:SetPoint("TOPLEFT", pill, "TOPLEFT", 1, -1)
        pBg:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", -1, 1)
        pill.bg = pBg
        local pFS = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pFS:SetPoint("CENTER", pill, "CENTER", 0, 0)
        pFS:SetWordWrap(false)
        H.setFontSize(pFS, 11, true)
        pill.fs = pFS
        pill:Hide()
        ui.resPills[i] = pill
    end

    H.buildResultLeftCol(resultView)
    H.buildResultRightCol(resultView)

    -- Bottom Action Row (452 x 44, y = -360..-404, hint at BOTTOM +3)
    local resRetryBtn = H.makeArcButton(resultView, 184, 34, H.L("RETRY"), "blue", 14)
    resRetryBtn:SetPoint("TOP", resultView, "TOP", -98, -360)
    resRetryBtn:SetSelected(true, CFG.ACCENT)
    resRetryBtn:SetScript("OnClick", function() H.startSelectedStage() end)
    ui.resRetryBtn = resRetryBtn

    local resBackBtn = H.makeArcButton(resultView, 184, 34, H.L("BACK_TO_SONGS"), "gray", 14)
    resBackBtn:SetPoint("TOP", resultView, "TOP", 98, -360)
    resBackBtn:SetScript("OnClick", function()
        H.playSfx("select")
        H.switchView("lobby")
        H.refreshLobby()
        H.refreshRankings()
    end)
    ui.resBackBtn = resBackBtn

    local resFootHint = resultView:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resFootHint:SetPoint("BOTTOM", resultView, "BOTTOM", 0, 3)
    resFootHint:SetWidth(452)
    resFootHint._fitFixedWidth = 452
    resFootHint:SetJustifyH("CENTER")
    resFootHint:SetWordWrap(false)
    resFootHint:SetTextColor(0.58, 0.68, 0.78)
    H.setFontSize(resFootHint, 11, true)
    ui.resFootHint = resFootHint
end

-- ===========================================================================
-- NAVIGATION & INPUT ROUTING (KEYBOARD + GAMEPAD)
-- ===========================================================================
function H.stepSong(delta)
    local st = H.getState()
    local songs = H.getSongs()
    if #songs == 0 then return end
    local _, idx = H.getSongById(st.songId)
    idx = (((idx or 1) - 1 + delta) % #songs) + 1
    st.songId = songs[idx].id
    H.playSfx("select")
    H.refreshLobby()
    H.refreshRankings()
end

function H.stepDifficulty(delta)
    local st = H.getState()
    local cur = 2
    for i = 1, #CFG.DIFFICULTIES do
        if CFG.DIFFICULTIES[i] == st.difficulty then cur = i break end
    end
    cur = ((cur - 1 + delta) % #CFG.DIFFICULTIES) + 1
    st.difficulty = CFG.DIFFICULTIES[cur]
    H.playSfx("select")
    H.syncTopLevelChip(st.difficulty)
    H.refreshLobby()
    H.refreshRankings()
end

function H.cycleMode()
    local st = H.getState()
    local cur = 2
    for i = 1, #CFG.MODES do
        if CFG.MODES[i] == st.mode then cur = i break end
    end
    cur = (cur % #CFG.MODES) + 1
    st.mode = CFG.MODES[cur]
    rebindLane = nil
    H.playSfx("select")
    H.refreshLobby()
    H.refreshRankings()
end

function H.extractInputArg(a, b)
    if type(a) == "string" then return a end
    if type(b) == "string" then return b end
    return nil
end

function Game.OnKeyDown(a, b)
    local key = H.extractInputArg(a, b)
    if type(key) ~= "string" then return false end

    local focusFn = rawget(_G, "GetCurrentKeyBoardFocus")
    if activeView ~= "stage" and rebindLane == nil and type(focusFn) == "function" and focusFn() ~= nil then
        return false
    end

    local upper = key:upper()

    if activeView == "stage" then
        if not pf.active then return false end
        if upper == "ESCAPE" then
            H.stopStage("abort", false)
            return true
        elseif upper == "PAGEUP" then
            H.adjustSpeed(0.25)
            return true
        elseif upper == "PAGEDOWN" then
            H.adjustSpeed(-0.25)
            return true
        elseif upper == "R" and H.resolveKeyLane("R") == nil then
            H.stopStage("retry", true)
            H.startSelectedStage()
            return true
        end
        if pf.stageOpts and pf.stageOpts.autoPlay then
            return upper ~= "PRINTSCREEN"
        end
        local lane = H.resolveKeyLane(upper)
        if lane ~= nil then
            if not pf.heldKeys[upper] then
                pf.heldKeys[upper] = true
                H.triggerManualLane(lane, true)
            end
            return true
        end
        -- Consume stray keystrokes during active play so WoW menus do not pop over the stage
        return upper ~= "PRINTSCREEN"
    end

    if activeView == "result" then
        if upper == "ENTER" then
            if type(MG.HideClearPopup) == "function" then pcall(MG.HideClearPopup) end
            H.startSelectedStage()
            return true
        elseif upper == "ESCAPE" then
            if type(MG.IsClearPopupShown) == "function" and MG.IsClearPopupShown() then
                pcall(MG.HideClearPopup)
                return true
            end
            H.playSfx("select")
            H.switchView("lobby")
            H.refreshLobby()
            H.refreshRankings()
            return true
        end
        return false
    end

    -- Lobby: Rebind Capture
    if rebindLane ~= nil then
        if upper == "ESCAPE" then
            rebindLane = nil
            H.setCapture(false)
            H.refreshKeyLayoutBar()
            return true
        end
        if H.refuseReservedKey(upper) then return true end
        if upper ~= "UNKNOWN" and upper ~= "PRINTSCREEN" then
            local st = H.getState()
            -- stays open for the next key; ESC or a click on the key ends it
            if H.toggleLaneKey(st.mode, rebindLane, upper) then
                H.playSfx("select")
            end
            H.refreshKeyLayoutBar()
            H.updateStageKeyLabels()
        end
        return true
    end

    -- Lobby Navigation
    if upper == "UP" then
        H.stepSong(-1)
        return true
    elseif upper == "DOWN" then
        H.stepSong(1)
        return true
    elseif upper == "LEFT" then
        H.stepDifficulty(-1)
        return true
    elseif upper == "RIGHT" then
        H.stepDifficulty(1)
        return true
    elseif upper == "TAB" then
        H.cycleMode()
        return true
    elseif upper == "PAGEUP" then
        H.adjustSpeed(0.25)
        H.playSfx("select")
        return true
    elseif upper == "PAGEDOWN" then
        H.adjustSpeed(-0.25)
        H.playSfx("select")
        return true
    elseif upper == "ENTER" then
        H.startSelectedStage()
        return true
    end
    return false
end

-- A key that went to the game instead: say why it cannot be chosen
function Game.OnPassedKey(key)
    if rebindLane ~= nil and type(key) == "string" then H.refuseReservedKey(key:upper()) end
end

-- Keys the song being played (or a key being chosen) needs, even when the same key is the fishing key
function Game.OwnsKey(key)
    if rebindLane ~= nil then return type(key) == "string" and not H.reservedKeys()[key:upper()] end
    if activeView ~= "stage" or not pf.active or type(key) ~= "string" then return false end
    if pf.stageOpts and pf.stageOpts.autoPlay then return false end
    return H.resolveKeyLane(key:upper()) ~= nil
end

function Game.OnKeyUp(a, b)
    local key = H.extractInputArg(a, b)
    if activeView ~= "stage" or not pf.active or type(key) ~= "string" then return false end
    local upper = key:upper()
    pf.heldKeys[upper] = nil
    if pf.stageOpts and pf.stageOpts.autoPlay then
        return true
    end
    local lane = H.resolveKeyLane(upper)
    if lane == nil then return false end
    if not H.isLaneHeld(lane) then H.triggerManualLane(lane, false) end
    return true
end

function Game.OnGamePadDown(a, b)
    local btn = H.extractInputArg(a, b)
    if type(btn) ~= "string" then return false end
    local upper = btn:upper()

    if activeView == "stage" then
        if not pf.active then return false end
        if upper == "PADBACK" or upper == "PADFORWARD" then
            H.stopStage("abort", false)
            return true
        end
        if pf.stageOpts and pf.stageOpts.autoPlay then return true end
        local padMap = PAD_BINDS[pf.mode]
        local lane = padMap and padMap[upper]
        if lane == nil then return false end
        if not pf.heldKeys[upper] then
            pf.heldKeys[upper] = true
            H.triggerManualLane(lane, true)
        end
        return true
    end

    if activeView == "result" then
        if upper == "PAD1" then
            if type(MG.HideClearPopup) == "function" then pcall(MG.HideClearPopup) end
            H.startSelectedStage()
            return true
        elseif upper == "PAD2" then
            if type(MG.IsClearPopupShown) == "function" and MG.IsClearPopupShown() then
                pcall(MG.HideClearPopup)
                return true
            end
            H.playSfx("select")
            H.switchView("lobby")
            H.refreshLobby()
            H.refreshRankings()
            return true
        end
        return false
    end

    if rebindLane ~= nil then
        if upper == "PAD2" then
            rebindLane = nil
            H.setCapture(false)
            H.refreshKeyLayoutBar()
            return true
        end
        return false
    end

    if upper == "PADDUP" then
        H.stepSong(-1)
        return true
    elseif upper == "PADDDOWN" then
        H.stepSong(1)
        return true
    elseif upper == "PADDLEFT" or upper == "PADLSHOULDER" then
        H.stepDifficulty(-1)
        return true
    elseif upper == "PADDRIGHT" or upper == "PADRSHOULDER" then
        H.stepDifficulty(1)
        return true
    elseif upper == "PAD4" then
        H.cycleMode()
        return true
    elseif upper == "PAD1" then
        H.startSelectedStage()
        return true
    end
    return false
end

function Game.OnGamePadUp(a, b)
    local btn = H.extractInputArg(a, b)
    if activeView ~= "stage" or not pf.active or type(btn) ~= "string" then return false end
    local upper = btn:upper()
    pf.heldKeys[upper] = nil
    if pf.stageOpts and pf.stageOpts.autoPlay then return true end
    local padMap = PAD_BINDS[pf.mode]
    local lane = padMap and padMap[upper]
    if lane == nil then return false end
    if not H.isLaneHeld(lane) then H.triggerManualLane(lane, false) end
    return true
end

Game.OnGamePadButtonDown = Game.OnGamePadDown
Game.OnGamePadButtonUp = Game.OnGamePadUp

-- ===========================================================================
-- MINIGAMES LIFECYCLE CONTRACT
-- ===========================================================================
local combatWatcher

function Game.Build(area)
    area:SetSize(DIM.AREA_W, DIM.AREA_H)
    H.buildLobbyView(area)
    H.buildStageView(area)
    H.buildResultView(area)

    local st = H.getState()
    H.configurePlayfieldMode(st.mode)
    H.switchView("lobby")
    H.refreshLobby()

    if not combatWatcher then
        combatWatcher = CreateFrame("Frame")
        Game.combatWatcher = combatWatcher
        pcall(combatWatcher.RegisterEvent, combatWatcher, "PLAYER_REGEN_DISABLED")
        pcall(combatWatcher.RegisterEvent, combatWatcher, "UPDATE_BINDINGS")
        combatWatcher:SetScript("OnEvent", function(_, event)
            if MG.retired then return end
            if event == "PLAYER_REGEN_DISABLED" then
                if pf.active or rebindLane ~= nil then
                    Game.OnCombatStart()
                end
            elseif event == "UPDATE_BINDINGS" and activeView == "lobby" and Game.area and Game.area:IsVisible() then
                H.refreshKeyLayoutBar()
            end
        end)
    end
end

function Game.OnRetire()
    H.stopPreview()
    H.stopTrackAudio()
    if combatWatcher and combatWatcher.UnregisterAllEvents then
        pcall(combatWatcher.UnregisterAllEvents, combatWatcher)
        pcall(combatWatcher.SetScript, combatWatcher, "OnEvent", nil)
    end
end

function Game.OnMuteChanged(muted)
    if muted then
        H.stopPreview()
        H.stopTrackAudio()
    end
end

function Game.OnPause(reason)
    if pf.active then
        H.stopStage(reason or "event", false)
    end
end

function Game.IsActivePlay()
    return pf.active == true
end

function Game.GetRankBoard(level)
    local st = H.getState()
    local diff = H.normalizeDiff(level or st.difficulty)
    local song = H.getSongById(st.songId)
    local songId = (song and song.id) or st.songId or "neon_boulevard"
    local boardKey = "rhythm:" .. songId .. ":" .. st.mode .. ":" .. diff
    local subtitle = H.getSongTitle(song) .. " · " .. st.mode .. " · " .. diff:upper()
    return boardKey, subtitle, "score"
end

function Game.OnLevelChanged(level)
    local st = H.getState()
    st.difficulty = H.normalizeDiff(level)
    if pf.active then
        H.stopStage("level", true)
        H.switchView("lobby")
    elseif activeView == "result" then
        H.switchView("lobby")
    end
    H.refreshLobby()
    H.refreshRankings()
end

function Game.Start(level)
    local st = H.getState()
    if level then
        st.difficulty = H.normalizeDiff(level)
    end
    if pf.active then
        H.stopStage("reset", true)
    end
    rebindLane = nil
    H.switchView("lobby")
    H.refreshLobby()
    H.refreshRankings()
end

function Game.BestText(level)
    local st = H.getState()
    local diff = H.normalizeDiff(level or st.difficulty)
    local song = H.getSongById(st.songId)
    local rec = song and H.getRecord(song.id, st.mode, diff) or nil
    if rec and (tonumber(rec.score) or 0) > 0 then
        return format("%s: %07d (%s · %.1f%%)",
            H.L("BEST_SCORE"), H.safeScoreInt(rec.score), tostring(rec.grade or "C"), tonumber(rec.accuracy) or 0)
    end
    return H.L("NO_RECORD")
end

function Game.OnSelect(_, level)
    local st = H.getState()
    if level then
        st.difficulty = H.normalizeDiff(level)
    end
    Game.SyncWithStandalone()
    H.setCapture(pf.active or rebindLane ~= nil)
    H.refreshLobby()
    H.refreshRankings()
    H.updateIdleLoop()
end

function Game.OnShow()
    Game.SyncWithStandalone()
    H.setCapture(pf.active or rebindLane ~= nil)
    H.refreshLobby()
    H.refreshRankings()
    H.updateIdleLoop()
end

function Game.OnDeselect()
    rebindLane = nil
    modDrawerOpen = false
    H.stopPreview()
    if pf.active then
        H.stopStage("deselect", true)
        H.switchView("lobby")
    end
    H.stopTrackAudio()
    H.setCapture(false)
    H.stopIdleLoop()
end

function Game.OnHide()
    rebindLane = nil
    modDrawerOpen = false
    H.stopPreview()
    if pf.active then
        H.stopStage("hide", true)
        H.switchView("lobby")
    end
    H.stopTrackAudio()
    H.setCapture(false)
    H.stopIdleLoop()
end

function Game.OnCombatStart()
    rebindLane = nil
    H.stopPreview()
    local wasActive = pf.active
    if wasActive then
        H.stopStage("combat", true)
        H.switchView("lobby")
        H.refreshLobby()
        H.showToast(H.L("RESUME_HINT"), 1.0, 0.68, 0.28)
    end
    H.stopTrackAudio()
    H.setCapture(false)
    if ui.keyStrip and activeView == "lobby" then
        H.refreshKeyLayoutBar()
    end
end

function Game.Status()
    if activeView == "stage" and pf.active and pf.session then
        local sc = H.safeScoreInt(pf.session.score)
        local acc = (type(pf.session.GetAccuracy) == "function") and pf.session:GetAccuracy() or 100
        local combo = tonumber(pf.session.combo) or 0
        return format("SCORE %07d · %.1f%% · %d COMBO", sc, tonumber(acc) or 0, combo)
    elseif activeView == "result" and lastResult then
        local sc = H.safeScoreInt(lastResult.score)
        local acc = tonumber(lastResult.accuracy) or 0
        local grade = tostring(lastResult.grade or "-")
        return format("%s · SCORE %07d · %.1f%%", grade, sc, acc)
    end
    local st = H.getState()
    local song = H.getSongById(st.songId)
    local bpm = floor((tonumber(song and song.bpm) or 120) + 0.5)
    return format("%s · %s · %d BPM", st.mode, st.difficulty:upper(), bpm)
end

MG.Register(Game)
