local ADDON_NAME, ns = ...
local type, pairs, ipairs, tonumber, tostring, pcall, rawget, select =
    type, pairs, ipairs, tonumber, tostring, pcall, rawget, select
local floor, ceil, max, min, sin = math.floor, math.ceil, math.max, math.min, math.sin
local format, byte = string.format, string.byte
local tinsert, tconcat = table.insert, table.concat
local issecretvalue = rawget(_G, "issecretvalue")

local function isSecret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

local LIB_VERSION = 13
local WINDOW_NAME = "BayzUIMiniGamesWindow"
local previous = rawget(_G, "BayzUI_MiniGames")
if type(previous) == "table" and (tonumber(previous.version) or 0) >= LIB_VERSION then return end

local MiniGames = { version = LIB_VERSION, owner = ADDON_NAME, windowName = WINDOW_NAME }
_G.BayzUI_MiniGames = MiniGames
if type(ns) == "table" then ns.MiniGames = MiniGames end
MiniGames.games, MiniGames.order = {}, {}
MiniGames.basePath = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Libs\\BayzUIMiniGames\\"
MiniGames.mediaPath = MiniGames.basePath .. "Media\\"
MiniGames.icon = MiniGames.basePath .. "Icon"

local FLIGHT_HOST = ADDON_NAME == "BayzUI-FlightMap"

local function hostLocale()
    if type(ns) == "table" then
        if type(ns.GetActiveLocaleKey) == "function" then
            local ok, lang = pcall(ns.GetActiveLocaleKey)
            if ok and type(lang) == "string" then return lang end
        end
        local pref = ns.settings and ns.settings.language
        if type(pref) == "string" and pref ~= "auto" then return pref end
    end
    local getLocale = rawget(_G, "GetLocale")
    return (type(getLocale) == "function" and getLocale()) or "enUS"
end
MiniGames.GetLocale = hostLocale

local function hex(code)
    local function part(at) return tonumber(code:sub(at, at + 1), 16) / 255 end
    return { part(1), part(3), part(5) }
end

local COLORS = {
    ink       = hex("0B0F14"),
    night     = hex("12181F"),
    navy      = hex("1D2831"),
    slate     = hex("24323D"),
    line      = hex("344C5B"),
    deep      = hex("0C1116"),
    cyan      = hex("4BC8E8"),
    blue      = hex("4BC8E8"),
    gold      = hex("FFD83A"),
    yellow    = hex("FFD83A"),
    orange    = hex("E5B04A"),
    green     = hex("56C896"),
    red       = hex("E0635C"),
    purple    = hex("B592E6"),
    silver    = hex("D8E4F0"),
    bronze    = hex("E5985A"),
    white     = hex("FFFFFF"),
    gray      = hex("7B8C99"),
    textBody  = hex("EDF4F7"),
    textMuted = hex("A7B9C5"),
}
MiniGames.COLORS = COLORS

local TONES = {
    steel = {
        face       = hex("1D2831"),
        hover      = hex("253440"),
        pressed    = hex("151E26"),
        lip        = hex("10171E"),
        rim        = hex("344C5B"),
        hoverRim   = hex("4BC8E8"),
        activeFace = hex("193242"),
        activeRim  = hex("4BC8E8"),
        glow       = hex("4BC8E8"),
        text       = hex("EDF4F7"),
        activeText = hex("4BC8E8"),
    },
    blue = {
        face       = hex("202C36"),
        hover      = hex("283A48"),
        pressed    = hex("162028"),
        lip        = hex("111920"),
        rim        = hex("385161"),
        hoverRim   = hex("4BC8E8"),
        activeFace = hex("1A3647"),
        activeRim  = hex("4BC8E8"),
        glow       = hex("4BC8E8"),
        text       = hex("EDF4F7"),
        activeText = hex("4BC8E8"),
    },
    cyan = {
        face       = hex("1C2D38"),
        hover      = hex("243B4B"),
        pressed    = hex("14222B"),
        lip        = hex("0F1A22"),
        rim        = hex("3A6478"),
        hoverRim   = hex("4BC8E8"),
        activeFace = hex("1A3C4F"),
        activeRim  = hex("4BC8E8"),
        glow       = hex("4BC8E8"),
        text       = hex("EDF4F7"),
        activeText = hex("4BC8E8"),
    },
    teal = {
        face       = hex("193033"),
        hover      = hex("214044"),
        pressed    = hex("122426"),
        lip        = hex("0D1A1C"),
        rim        = hex("366B6E"),
        hoverRim   = hex("4FD4C2"),
        activeFace = hex("1A4246"),
        activeRim  = hex("4FD4C2"),
        glow       = hex("4FD4C2"),
        text       = hex("E8FBF8"),
        activeText = hex("4FD4C2"),
    },
    gold = {
        face       = hex("2B261A"),
        hover      = hex("3A3220"),
        pressed    = hex("1F1B12"),
        lip        = hex("17140D"),
        rim        = hex("7A6838"),
        hoverRim   = hex("FFD83A"),
        activeFace = hex("3B311B"),
        activeRim  = hex("FFD83A"),
        glow       = hex("FFD83A"),
        text       = hex("FFE68A"),
        activeText = hex("FFD83A"),
    },
    green = {
        face       = hex("1B3228"),
        hover      = hex("234235"),
        pressed    = hex("13241D"),
        lip        = hex("0E1B16"),
        rim        = hex("387059"),
        hoverRim   = hex("56C896"),
        activeFace = hex("1F4535"),
        activeRim  = hex("56C896"),
        glow       = hex("56C896"),
        text       = hex("E6FBF1"),
        activeText = hex("56C896"),
    },
    red = {
        face       = hex("381D20"),
        hover      = hex("4D2629"),
        pressed    = hex("291416"),
        lip        = hex("1E0F10"),
        rim        = hex("7D3A3E"),
        hoverRim   = hex("E0635C"),
        activeFace = hex("4F2326"),
        activeRim  = hex("E0635C"),
        glow       = hex("E0635C"),
        text       = hex("FFECEB"),
        activeText = hex("FFD1CE"),
    },
    purple = {
        face       = hex("272038"),
        hover      = hex("332A4A"),
        pressed    = hex("1B1628"),
        lip        = hex("14101E"),
        rim        = hex("614D8A"),
        hoverRim   = hex("B592E6"),
        activeFace = hex("362B52"),
        activeRim  = hex("B592E6"),
        glow       = hex("B592E6"),
        text       = hex("F2ECFF"),
        activeText = hex("B592E6"),
    },
    gray = {
        face       = hex("1B252E"),
        hover      = hex("24313D"),
        pressed    = hex("131B22"),
        lip        = hex("0E141A"),
        rim        = hex("344C5B"),
        hoverRim   = hex("7B8C99"),
        activeFace = hex("24323D"),
        activeRim  = hex("7B8C99"),
        glow       = hex("7B8C99"),
        text       = hex("D2DEE6"),
        activeText = hex("FFFFFF"),
    },
}

local FALLBACK_CLASS_COLORS = {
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

local GRADE_HEX = {
    ["S+"] = "ffd83a",
    ["S"]  = "4bc8e8",
    ["A"]  = "56c896",
    ["B"]  = "b592e6",
    ["C"]  = "e5b04a",
    ["D"]  = "e0635c",
    ["F"]  = "e0635c",
}

local WHITE = "Interface\\Buttons\\WHITE8X8"
local STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local PAD = 12
local HEADER_H = 58
local AREA_W, AREA_H = 468, 420
local WIDE_W, WIDE_H = 468, 420
local RANK_W, RANK_GAP = 224, 8
local MAX_RANK_ROWS = 30
local RANK_ROW_H, RANK_ROW_GAP = 28, 2
local TOP_CHROME_H = 136
local BOTTOM_CHROME_H = 94

local STR = {
    koKR = {
        title = "미니게임", sub = "잠깐 쉬는 동안 가볍게 한 판",
        mines = "지뢰 찾기", memory = "짝 맞추기", puzzle = "퍼즐 맞추기", solitaire = "솔리테어",
        sudoku = "스도쿠", rhythm = "리듬게임", bubble = "버블",
        tab_mines = "지뢰", tab_memory = "짝맞추기", tab_puzzle = "퍼즐", tab_solitaire = "솔리테어",
        tab_sudoku = "스도쿠", tab_rhythm = "리듬", tab_bubble = "버블",
        hard = "어려움", stage = "스테이지", endless = "무한",
        st_cells = "남은 칸 %d  ·  %s", erase = "지우기", sudokuPic = "영웅", sudokuNum = "123",
        new = "새 게임", easy = "쉬움", normal = "보통", draw1 = "1장 뽑기", draw3 = "3장 뽑기",
        st_mines = "숨은 오크 %d  ·  %s", st_moves = "이동 %d  ·  %s", st_tries = "시도 %d  ·  %s",
        win = "성공! %s", newBest = "새 최고 기록! %s", lose = "으악! 폭탄 오크에게 걸렸습니다! 새 게임을 눌러 보세요.",
        best = "최고 기록: %s", noBest = "최고 기록 없음",
        autoOpen = "비행을 시작하면 자동으로 열기",
        autoOff = "비행할 때 미니게임 창을 자동으로 열지 않습니다. 다시 켜려면 /미니게임 창 아래의 '비행을 시작하면 자동으로 열기'를 선택하세요.",
        h_mines = "왼쪽 클릭: 열기 · 오른쪽 클릭: 오크 표시 · 숫자 꾹 누르기/클릭: 3×3 주변 열기",
        h_memory = "같은 그림 두 장을 찾으세요.",
        h_puzzle = "빈칸 옆 조각을 클릭해 밀어서 그림을 완성하세요!",
        h_solitaire = "빨강·파랑 교대 배치 · 더블/우클릭: 자동 이동",
        h_sudoku = "칸을 클릭하고 아래에서 영웅(1~9)을 고르세요 · 우클릭: 지우기",
        h_rhythm = "곡과 모드를 고르고 시작 · R: 빠른 재시작 · 자동/노페일은 순위 제외",
        h_bubble = "마우스 조준 · 좌클릭 발사 · 우클릭 교체",
        autoFinish = "자동 완료",
        resizeTip = "오른쪽 아래 모서리를 끌거나 Ctrl + 휠로 창 크기를 바꿉니다. 우클릭: 크기 초기화",
        rankings = "순위표",
        rankEmpty = "아직 공유된 기록이 없습니다.\n플레이해 첫 1위에 올라 보세요!",
        rankSync = "동기화",
        rankSynced = "요청됨",
        rankNoTarget = "대기",
        rankWait = "%d초",
        rankMy = "내 순위: #%d / %d명",
        rankUnranked = "내 순위: 미등록",
        rankFooter = "길드·파티·공유 채널 자동 연동 (휠 스크롤)",
        rankPlayers = "%d명",
        rankShow = "순위표",
        rankHide = "순위표",
        rankNoAuto = "자동 플레이는 순위표에 등록되지 않습니다.",
        muteOn = "음소거",
        muteOff = "소리",
        muteTip = "클릭: 미니게임 소리 켜기/끄기\n우클릭: 오디오 채널 전환 (%s)",
        resetPlace = "위치 초기화",
        resetPlaceTip = "창 위치와 크기를 기본값으로 되돌립니다.",
        daily = "오늘의 판",
        dailyTip = "오늘 날짜(%s) 고정 시드로 모든 플레이어와 같은 판을 플레이합니다.",
        pausedCombat = "전투 시작 — 잠시 멈춤",
        pausedFishing = "입질 감지 — 잠시 멈춤",
        undo = "되돌리기",
        hint = "힌트",
        notes = "메모",
        peek = "원본 보기",
        generating = "퍼즐 생성 중...",
        streakFmt = "%d연속 콤보!",
        tipScore = "점수",
        tipAcc = "정확도",
        tipStage = "스테이지",
        tipTime = "기록",
        tipGrade = "등급",
        clearTitle = "클리어!",
        clearAllTitle = "전체 클리어!",
        clearFinishTitle = "런 완료!",
        clearNewBest = "★ 새 최고 기록! ★",
        clearDaily = "오늘의 판 완료!",
        clearRecordLbl = "기록",
        clearScoreLbl = "점수",
        clearBestLbl = "최고 기록",
        clearRankLbl = "순위표",
        clearRankFmt = "#%d / %d명",
        clearUnranked = "미등록",
        clearNewGame = "새 게임",
        clearNextDiff = "다음 난이도",
        clearViewBoard = "보드 보기",
        clearClose = "닫기",
        clearMovesFmt = "이동 %d",
        clearTriesFmt = "시도 %d",
        clearComboFmt = "콤보 %d",
    },
    enUS = {
        title = "Mini Games", sub = "A quick game while you wait",
        mines = "Minesweeper", memory = "Memory", puzzle = "Sliding Puzzle", solitaire = "Solitaire",
        sudoku = "Sudoku", rhythm = "Rhythm", bubble = "Bubble",
        tab_mines = "Mines", tab_memory = "Memory", tab_puzzle = "Puzzle", tab_solitaire = "Solitaire",
        tab_sudoku = "Sudoku", tab_rhythm = "Rhythm", tab_bubble = "Bubble",
        hard = "Hard", stage = "Stage", endless = "Endless",
        st_cells = "Cells left %d  ·  %s", erase = "Erase", sudokuPic = "Hero", sudokuNum = "123",
        new = "New", easy = "Easy", normal = "Normal", draw1 = "Draw 1", draw3 = "Draw 3",
        st_mines = "Orcs left %d  ·  %s", st_moves = "Moves %d  ·  %s", st_tries = "Tries %d  ·  %s",
        win = "Solved! %s", newBest = "New best! %s", lose = "Boom! A cheeky bomb orc got you! Press New to try again.",
        best = "Best: %s", noBest = "No record yet",
        autoOpen = "Open when a flight starts",
        autoOff = "The mini games window will no longer open on flights. To turn it back on, tick 'Open when a flight starts' at the bottom of /bzgames.",
        h_mines = "Left-click: reveal · Right-click: mark orc · Hold/click number: 3x3 chord",
        h_memory = "Find the pairs of matching pictures.",
        h_puzzle = "Click tiles next to the gap to slide them and complete the picture!",
        h_solitaire = "Alternate red & blue · Double/Right-click: smart move",
        h_sudoku = "Click a cell, then pick a hero (1–9) below · Right-click: erase",
        h_rhythm = "Pick a track & mode and Play · R: Quick Retry · Auto/NoFail unranked",
        h_bubble = "Mouse: aim · Left-click: shoot · Right-click: swap",
        autoFinish = "Auto finish",
        resizeTip = "Drag the bottom-right corner or Ctrl + wheel to resize. Right-click resets scale.",
        rankings = "Rankings",
        rankEmpty = "No shared scores yet.\nPlay to claim #1!",
        rankSync = "Sync",
        rankSynced = "Sent",
        rankNoTarget = "Idle",
        rankWait = "%ds",
        rankMy = "My Rank: #%d / %d",
        rankUnranked = "My Rank: Unranked",
        rankFooter = "Guild, group & channel sync (scroll)",
        rankPlayers = "%d players",
        rankShow = "Rankings",
        rankHide = "Rankings",
        rankNoAuto = "Auto-play runs are not submitted to rankings.",
        muteOn = "Muted",
        muteOff = "Sound",
        muteTip = "Click: Mute/Unmute mini-game audio\nRight-click: Switch channel (%s)",
        resetPlace = "Reset Pos",
        resetPlaceTip = "Reset window position and scale to defaults.",
        daily = "Daily",
        dailyTip = "Play today's (%s) fixed seed shared by all players.",
        pausedCombat = "Combat started — paused",
        pausedFishing = "Fishing bite — paused",
        undo = "Undo",
        hint = "Hint",
        notes = "Notes",
        peek = "Peek",
        generating = "Generating...",
        streakFmt = "%dx STREAK!",
        tipScore = "Score",
        tipAcc = "Accuracy",
        tipStage = "Stage",
        tipTime = "Time",
        tipGrade = "Grade",
        clearTitle = "Cleared!",
        clearAllTitle = "All Clear!",
        clearFinishTitle = "Run Complete!",
        clearNewBest = "★ NEW BEST! ★",
        clearDaily = "Daily Clear!",
        clearRecordLbl = "Time",
        clearScoreLbl = "Score",
        clearBestLbl = "Best",
        clearRankLbl = "Rankings",
        clearRankFmt = "#%d / %d",
        clearUnranked = "Unranked",
        clearNewGame = "New Game",
        clearNextDiff = "Next Difficulty",
        clearViewBoard = "View Board",
        clearClose = "Close",
        clearMovesFmt = "%d moves",
        clearTriesFmt = "%d tries",
        clearComboFmt = "Combo %d",
    },
    deDE = {
        title = "Minispiele", sub = "Ein schnelles Spiel zwischendurch",
        mines = "Minesweeper", memory = "Memory", puzzle = "Schiebepuzzle", solitaire = "Solitär",
        sudoku = "Sudoku", rhythm = "Rhythmus", bubble = "Blasen",
        tab_mines = "Minen", tab_memory = "Memory", tab_puzzle = "Puzzle", tab_solitaire = "Solitär",
        tab_sudoku = "Sudoku", tab_rhythm = "Rhythmus", tab_bubble = "Blasen",
        hard = "Schwer", stage = "Stufen", endless = "Endlos",
        st_cells = "Freie Felder %d  ·  %s", erase = "Löschen", sudokuPic = "Bild", sudokuNum = "123",
        new = "Neu", easy = "Leicht", normal = "Normal", draw1 = "1 ziehen", draw3 = "3 ziehen",
        st_mines = "Orks übrig %d  ·  %s", st_moves = "Züge %d  ·  %s", st_tries = "Versuche %d  ·  %s",
        win = "Geschafft! %s", newBest = "Neuer Rekord! %s", lose = "Bumm! Ein frecher Bomben-Ork hat dich erwischt! Neu für einen neuen Versuch.",
        best = "Rekord: %s", noBest = "Noch kein Rekord",
        autoOpen = "Beim Flugstart öffnen",
        h_mines = "Links: aufdecken · Rechts: Ork markieren · Zahl: 3x3 öffnen",
        h_memory = "Finde die Paare gleicher Bilder.",
        h_puzzle = "Klicke Teile neben der Lücke, um sie zu verschieben!",
        h_solitaire = "Rot & Blau wechseln · Doppel-/Rechtsklick: Auto-Zug",
        h_sudoku = "Feld anklicken, unten Held (1–9) wählen · Rechtsklick: löschen",
        h_rhythm = "Titel & Modus wählen · R: Neustart · Auto/NoFail ohne Rang",
        h_bubble = "Maus: zielen · Linksklick: schießen · Rechtsklick: tauschen",
        autoFinish = "Auto-Ende",
        resizeTip = "Untere rechte Ecke ziehen oder Strg + Mausrad.",
        rankings = "Rangliste",
        rankEmpty = "Noch keine geteilten Rekorde.\nSpiele um Platz #1!",
        rankSync = "Sync", rankSynced = "Gesendet", rankNoTarget = "Bereit", rankWait = "%ds",
        rankMy = "Mein Rang: #%d / %d", rankUnranked = "Mein Rang: Ohne",
        rankFooter = "Gilde, Gruppe & Kanal (Scroll)",
        rankPlayers = "%d Spieler", rankShow = "Rangliste", rankHide = "Rangliste",
        rankNoAuto = "Auto-Play wird nicht in die Rangliste aufgenommen.",
        muteOn = "Stumm", muteOff = "Ton", resetPlace = "Reset", daily = "Tag",
        undo = "Zurück", hint = "Tipp", notes = "Notiz", peek = "Vorschau", generating = "Erzeuge...",
        clearTitle = "Geschafft!", clearAllTitle = "Alles geschafft!", clearFinishTitle = "Lauf beendet!",
        clearNewBest = "★ NEUER REKORD! ★", clearDaily = "Tagesspiel geschafft!",
        clearRecordLbl = "Zeit", clearScoreLbl = "Punkte", clearBestLbl = "Rekord", clearRankLbl = "Rangliste",
        clearRankFmt = "#%d / %d", clearUnranked = "Ohne Rang",
        clearNewGame = "Neues Spiel", clearNextDiff = "Nächste Stufe", clearViewBoard = "Brett ansehen", clearClose = "Schließen",
        clearMovesFmt = "%d Züge", clearTriesFmt = "%d Vers.", clearComboFmt = "Kombo %d",
    },
    frFR = {
        title = "Mini-jeux", sub = "Une petite partie en attendant",
        mines = "Démineur", memory = "Mémoire", puzzle = "Taquin", solitaire = "Solitaire",
        sudoku = "Sudoku", rhythm = "Rythme", bubble = "Bulles",
        tab_mines = "Mines", tab_memory = "Mémoire", tab_puzzle = "Taquin", tab_solitaire = "Solitaire",
        tab_sudoku = "Sudoku", tab_rhythm = "Rythme", tab_bubble = "Bulles",
        hard = "Difficile", stage = "Niveaux", endless = "Infini",
        st_cells = "Cases vides %d  ·  %s", erase = "Effacer", sudokuPic = "Héros", sudokuNum = "123",
        new = "Nouveau", easy = "Facile", normal = "Normal", draw1 = "Piocher 1", draw3 = "Piocher 3",
        st_mines = "Orcs restants %d  ·  %s", st_moves = "Coups %d  ·  %s", st_tries = "Essais %d  ·  %s",
        win = "Réussi ! %s", newBest = "Nouveau record ! %s", lose = "Boum ! Un orc à bombe vous a eu !",
        best = "Record : %s", noBest = "Pas encore de record",
        autoOpen = "Ouvrir au début d'un vol",
        h_mines = "Clic gauche : révéler · Clic droit : marquer · Chiffre : ouvrir autour",
        h_memory = "Trouvez les paires d'images identiques.",
        h_puzzle = "Cliquez les pièces près du vide pour les glisser !",
        h_solitaire = "Alternez rouge et bleu · Double/Clic droit : auto",
        h_sudoku = "Cliquez une case, puis un héros (1–9) en bas · Clic droit : effacer",
        h_rhythm = "Choisissez un morceau · R : Rejouer · Auto/NoFail non classé",
        h_bubble = "Souris : viser · Clic gauche : tirer · Clic droit : échanger",
        autoFinish = "Finir auto",
        resizeTip = "Glissez le coin inférieur droit ou Ctrl + molette.",
        rankings = "Classement",
        rankEmpty = "Aucun score partagé.\nJouez pour prendre la 1re place !",
        rankSync = "Synchro", rankSynced = "Envoyé", rankNoTarget = "Veille", rankWait = "%ds",
        rankMy = "Mon rang : #%d / %d", rankUnranked = "Mon rang : Non classé",
        rankFooter = "Guilde, groupe et canal (défiler)",
        rankPlayers = "%d joueurs", rankShow = "Classement", rankHide = "Classement",
        rankNoAuto = "Les parties en mode auto ne sont pas classées.",
        muteOn = "Muet", muteOff = "Son", resetPlace = "Réinit.", daily = "Jour",
        undo = "Annuler", hint = "Indice", notes = "Notes", peek = "Aperçu", generating = "Génération...",
        clearTitle = "Réussi !", clearAllTitle = "Tout réussi !", clearFinishTitle = "Partie terminée !",
        clearNewBest = "★ NOUVEAU RECORD ! ★", clearDaily = "Défi du jour réussi !",
        clearRecordLbl = "Temps", clearScoreLbl = "Score", clearBestLbl = "Record", clearRankLbl = "Classement",
        clearRankFmt = "#%d / %d", clearUnranked = "Non classé",
        clearNewGame = "Nouvelle partie", clearNextDiff = "Niveau suivant", clearViewBoard = "Voir le plateau", clearClose = "Fermer",
        clearMovesFmt = "%d coups", clearTriesFmt = "%d essais", clearComboFmt = "Combo %d",
    },
    esES = {
        title = "Minijuegos", sub = "Una partida rápida mientras esperas",
        mines = "Buscaminas", memory = "Memoria", puzzle = "Puzle deslizante", solitaire = "Solitario",
        sudoku = "Sudoku", rhythm = "Ritmo", bubble = "Burbujas",
        tab_mines = "Minas", tab_memory = "Memoria", tab_puzzle = "Puzle", tab_solitaire = "Solitario",
        tab_sudoku = "Sudoku", tab_rhythm = "Ritmo", tab_bubble = "Burbujas",
        hard = "Difícil", stage = "Niveles", endless = "Infinito",
        st_cells = "Casillas vacías %d  ·  %s", erase = "Borrar", sudokuPic = "Héroe", sudokuNum = "123",
        new = "Nuevo", easy = "Fácil", normal = "Normal", draw1 = "Robar 1", draw3 = "Robar 3",
        st_mines = "Orcos restantes %d  ·  %s", st_moves = "Movimientos %d  ·  %s", st_tries = "Intentos %d  ·  %s",
        win = "¡Resuelto! %s", newBest = "¡Nuevo récord! %s", lose = "¡Bum! ¡Te atrapó un orco bomba!",
        best = "Récord: %s", noBest = "Aún sin récord",
        autoOpen = "Abrir al empezar un vuelo",
        h_mines = "Izq: abrir · Der: marcar orco · Número: abrir alrededor",
        h_memory = "Encuentra las parejas de imágenes iguales.",
        h_puzzle = "¡Haz clic en las piezas junto al hueco para deslizarlas!",
        h_solitaire = "Alterna rojo y azul · Doble/Clic der: mover",
        h_sudoku = "Pulsa una casilla y elige héroe (1–9) abajo · Clic der.: borrar",
        h_rhythm = "Elige pista y modo · R: Reintentar · Auto/NoFail sin rango",
        h_bubble = "Ratón: apuntar · Clic izq.: tirar · Clic der.: cambiar",
        autoFinish = "Terminar",
        resizeTip = "Arrastra la esquina inferior derecha o Ctrl + rueda.",
        rankings = "Clasificación",
        rankEmpty = "Aún no hay récords compartidos.\n¡Juega para lograr el #1!",
        rankSync = "Sinc.", rankSynced = "Enviado", rankNoTarget = "Espera", rankWait = "%ds",
        rankMy = "Mi rango: #%d / %d", rankUnranked = "Mi rango: Sin registro",
        rankFooter = "Hermandad, grupo y canal (rueda)",
        rankPlayers = "%d jugadores", rankShow = "Clasificación", rankHide = "Clasificación",
        rankNoAuto = "El modo automático no entra en la clasificación.",
        muteOn = "Mudo", muteOff = "Sonido", resetPlace = "Restab.", daily = "Diario",
        undo = "Deshacer", hint = "Pista", notes = "Notas", peek = "Ver", generating = "Generando...",
        clearTitle = "¡Completado!", clearAllTitle = "¡Todo completado!", clearFinishTitle = "¡Partida finalizada!",
        clearNewBest = "★ ¡NUEVO RÉCORD! ★", clearDaily = "¡Diario completado!",
        clearRecordLbl = "Tiempo", clearScoreLbl = "Puntos", clearBestLbl = "Récord", clearRankLbl = "Clasificación",
        clearRankFmt = "#%d / %d", clearUnranked = "Sin registro",
        clearNewGame = "Nueva partida", clearNextDiff = "Siguiente nivel", clearViewBoard = "Ver tablero", clearClose = "Cerrar",
        clearMovesFmt = "%d mov.", clearTriesFmt = "%d int.", clearComboFmt = "Combo %d",
    },
    ruRU = {
        title = "Мини-игры", sub = "Быстрая партия, пока ждёте",
        mines = "Сапёр", memory = "Пары", puzzle = "Пятнашки", solitaire = "Пасьянс",
        sudoku = "Судоку", rhythm = "Ритм", bubble = "Шарики",
        tab_mines = "Сапёр", tab_memory = "Пары", tab_puzzle = "Пятнашки", tab_solitaire = "Пасьянс",
        tab_sudoku = "Судоку", tab_rhythm = "Ритм", tab_bubble = "Шарики",
        hard = "Сложно", stage = "Этапы", endless = "Бескон.",
        st_cells = "Пустых клеток %d  ·  %s", erase = "Стереть", sudokuPic = "Герои", sudokuNum = "123",
        new = "Новая", easy = "Легко", normal = "Средне", draw1 = "По 1", draw3 = "По 3",
        st_mines = "Орков осталось %d  ·  %s", st_moves = "Ходы %d  ·  %s", st_tries = "Попытки %d  ·  %s",
        win = "Готово! %s", newBest = "Новый рекорд! %s", lose = "Бум! Вас подловил хитрый орк с бомбой!",
        best = "Рекорд: %s", noBest = "Рекорда пока нет",
        autoOpen = "Открывать при начале полёта",
        h_mines = "ЛКМ: открыть · ПКМ: пометить · Цифра: открыть вокруг",
        h_memory = "Найдите пары одинаковых картинок.",
        h_puzzle = "Кликайте плитки рядом с пустой клеткой, чтобы двигать их!",
        h_solitaire = "Красные и синие по очереди · ПКМ/Дв.клик: в базу",
        h_sudoku = "Клик по клетке, затем герой (1–9) внизу · ПКМ: стереть",
        h_rhythm = "Выберите трек · R: заново · Авто/NoFail без рейтинга",
        h_bubble = "Мышь: прицел · ЛКМ: выстрел · ПКМ: смена",
        autoFinish = "Доиграть",
        resizeTip = "Тяните правый нижний угол или Ctrl + колесо.",
        rankings = "Рейтинг",
        rankEmpty = "Пока нет общих рекордов.\nСыграйте, чтобы занять #1!",
        rankSync = "Синхр.", rankSynced = "Запрос", rankNoTarget = "Жду", rankWait = "%dс",
        rankMy = "Мой ранг: #%d / %d", rankUnranked = "Мой ранг: Нет",
        rankFooter = "Гильдия, группа и канал (колесо)",
        rankPlayers = "%d игр.", rankShow = "Рейтинг", rankHide = "Рейтинг",
        rankNoAuto = "Авто-игра не записывается в рейтинг.",
        muteOn = "Без зв.", muteOff = "Звук", resetPlace = "Сброс", daily = "День",
        undo = "Отмена", hint = "Подск.", notes = "Заметки", peek = "Обзор", generating = "Создание...",
        clearTitle = "Победа!", clearAllTitle = "Всё пройдено!", clearFinishTitle = "Забег завершён!",
        clearNewBest = "★ НОВЫЙ РЕКОРД! ★", clearDaily = "Игра дня пройдена!",
        clearRecordLbl = "Время", clearScoreLbl = "Счёт", clearBestLbl = "Рекорд", clearRankLbl = "Рейтинг",
        clearRankFmt = "#%d / %d", clearUnranked = "Без ранга",
        clearNewGame = "Новая игра", clearNextDiff = "Сложнее", clearViewBoard = "Показать поле", clearClose = "Закрыть",
        clearMovesFmt = "%d ход.", clearTriesFmt = "%d поп.", clearComboFmt = "Комбо %d",
    },
    zhCN = {
        title = "小游戏", sub = "等待时轻松玩一局",
        mines = "扫雷", memory = "翻牌配对", puzzle = "数字华容道", solitaire = "纸牌接龙",
        sudoku = "数独", rhythm = "节奏游戏", bubble = "泡泡",
        tab_mines = "扫雷", tab_memory = "配对", tab_puzzle = "拼图", tab_solitaire = "接龙",
        tab_sudoku = "数独", tab_rhythm = "节奏", tab_bubble = "泡泡",
        hard = "困难", stage = "关卡", endless = "无尽",
        st_cells = "剩余空格 %d  ·  %s", erase = "清除", sudokuPic = "英雄", sudokuNum = "123",
        new = "新游戏", easy = "简单", normal = "普通", draw1 = "每次 1 张", draw3 = "每次 3 张",
        st_mines = "剩余兽人 %d  ·  %s", st_moves = "移动 %d  ·  %s", st_tries = "尝试 %d  ·  %s",
        win = "完成！%s", newBest = "新纪录！%s", lose = "砰！被炸弹兽人抓到了！",
        best = "最佳纪录：%s", noBest = "暂无纪录",
        autoOpen = "开始飞行时自动打开",
        h_mines = "左键：翻开 · 右键：标记 · 点数字：翻开周围",
        h_memory = "找出相同图案的两张牌。",
        h_puzzle = "点击空格旁的方块滑动，拼出图画！",
        h_solitaire = "红蓝交替叠放 · 双击/右键：自动移动",
        h_sudoku = "点击格子，再选下方英雄(1–9) · 右键：清除",
        h_rhythm = "选曲开始 · R：快速重开 · 自动/不败不计排行",
        h_bubble = "鼠标瞄准 · 左键发射 · 右键交换",
        autoFinish = "自动完成",
        resizeTip = "拖动右下角或 Ctrl + 滚轮缩放。右键重置大小。",
        rankings = "排行榜",
        rankEmpty = "暂无共享记录。\n来一局争夺第 1 名吧！",
        rankSync = "同步", rankSynced = "已请求", rankNoTarget = "待机", rankWait = "%d秒",
        rankMy = "我的排名：#%d / %d人", rankUnranked = "我的排名：未上榜",
        rankFooter = "公会·队伍·共享频道自动同步（可滚轮）",
        rankPlayers = "%d人", rankShow = "排行榜", rankHide = "排行榜",
        rankNoAuto = "自动演奏成绩不会计入排行榜。",
        muteOn = "静音", muteOff = "音效", resetPlace = "重置位置", daily = "每日",
        undo = "撤销", hint = "提示", notes = "笔记", peek = "预览", generating = "生成中...",
        clearTitle = "通关！", clearAllTitle = "全部通关！", clearFinishTitle = "挑战结束！",
        clearNewBest = "★ 新纪录！ ★", clearDaily = "每日挑战完成！",
        clearRecordLbl = "用时", clearScoreLbl = "分数", clearBestLbl = "最佳纪录", clearRankLbl = "排行榜",
        clearRankFmt = "#%d / %d人", clearUnranked = "未上榜",
        clearNewGame = "新游戏", clearNextDiff = "下一难度", clearViewBoard = "查看棋盘", clearClose = "关闭",
        clearMovesFmt = "%d步", clearTriesFmt = "%d次", clearComboFmt = "连击 %d",
    },
    zhTW = {
        title = "小遊戲", sub = "等待時輕鬆玩一局",
        mines = "踩地雷", memory = "翻牌配對", puzzle = "數字推盤", solitaire = "接龍",
        sudoku = "數獨", rhythm = "節奏遊戲", bubble = "泡泡",
        tab_mines = "地雷", tab_memory = "配對", tab_puzzle = "拼圖", tab_solitaire = "接龍",
        tab_sudoku = "數獨", tab_rhythm = "節奏", tab_bubble = "泡泡",
        hard = "困難", stage = "關卡", endless = "無盡",
        st_cells = "剩餘空格 %d  ·  %s", erase = "清除", sudokuPic = "英雄", sudokuNum = "123",
        new = "新遊戲", easy = "簡單", normal = "普通", draw1 = "每次 1 張", draw3 = "每次 3 張",
        st_mines = "剩餘獸人 %d  ·  %s", st_moves = "移動 %d  ·  %s", st_tries = "嘗試 %d  ·  %s",
        win = "完成！%s", newBest = "新紀錄！%s", lose = "砰！被炸彈獸人抓到了！",
        best = "最佳紀錄：%s", noBest = "暫無紀錄",
        autoOpen = "開始飛行時自動開啟",
        h_mines = "左鍵：翻開 · 右鍵：標記 · 點數字：翻開周圍",
        h_memory = "找出相同圖案的兩張牌。",
        h_puzzle = "點擊空格旁的方塊滑動，拼出圖畫！",
        h_solitaire = "紅藍交替疊放 · 雙擊/右鍵：自動移動",
        h_sudoku = "點擊格子，再選下方英雄(1–9) · 右鍵：清除",
        h_rhythm = "選曲開始 · R：快速重開 · 自動/不敗不計排行",
        h_bubble = "滑鼠瞄準 · 左鍵發射 · 右鍵交換",
        autoFinish = "自動完成",
        resizeTip = "拖曳右下角或 Ctrl + 滾輪縮放。右鍵重設大小。",
        rankings = "排行榜",
        rankEmpty = "尚無共享紀錄。\n來一局搶下第 1 名吧！",
        rankSync = "同步", rankSynced = "已請求", rankNoTarget = "待機", rankWait = "%d秒",
        rankMy = "我的排名：#%d / %d人", rankUnranked = "我的排名：未上榜",
        rankFooter = "公會·隊伍·共享頻道自動同步（可滾輪）",
        rankPlayers = "%d人", rankShow = "排行榜", rankHide = "排行榜",
        rankNoAuto = "自動演奏成績不會計入排行榜。",
        muteOn = "靜音", muteOff = "音效", resetPlace = "重設位置", daily = "每日",
        undo = "復原", hint = "提示", notes = "筆記", peek = "預覽", generating = "產生中...",
        clearTitle = "過關！", clearAllTitle = "全部過關！", clearFinishTitle = "挑戰結束！",
        clearNewBest = "★ 新紀錄！ ★", clearDaily = "每日挑戰完成！",
        clearRecordLbl = "用時", clearScoreLbl = "分數", clearBestLbl = "最佳紀錄", clearRankLbl = "排行榜",
        clearRankFmt = "#%d / %d人", clearUnranked = "未上榜",
        clearNewGame = "新遊戲", clearNextDiff = "下一難度", clearViewBoard = "查看棋盤", clearClose = "關閉",
        clearMovesFmt = "%d步", clearTriesFmt = "%d次", clearComboFmt = "連擊 %d",
    },
}

function MiniGames.T(key)
    local lang = hostLocale()
    if lang == "esMX" then lang = "esES" end
    local tbl = STR[lang] or STR.enUS
    return tbl[key] or STR.enUS[key] or key
end
local T = MiniGames.T

function MiniGames.Clock(seconds)
    seconds = max(0, floor(seconds or 0))
    return format("%d:%02d", floor(seconds / 60), seconds % 60)
end

local function formatScore(num)
    local n = floor(tonumber(num) or 0)
    local s = tostring(n)
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then out = out:sub(2) end
    return out
end
MiniGames.FormatScore = formatScore

local function lookLib()
    local lib = rawget(_G, "BayzUILook")
    return type(lib) == "table" and lib or nil
end

local function skinLib()
    if type(ns) == "table" and type(ns.Skin) == "table" then return ns.Skin end
    local lib = rawget(_G, "BayzUI_Skin")
    if type(lib) == "table" and type(lib.ForAddon) == "function" then
        local ok, ui = pcall(lib.ForAddon, ADDON_NAME)
        if ok and type(ui) == "table" then return ui end
    end
    return nil
end

local function isFlightMapPresent()
    if FLIGHT_HOST then return true end
    if rawget(_G, "BayzUIFlightMap") ~= nil then return true end
    local ca = rawget(_G, "C_AddOns")
    if type(ca) == "table" and type(ca.IsAddOnLoaded) == "function" then
        local ok, loaded = pcall(ca.IsAddOnLoaded, "BayzUI-FlightMap")
        if ok and loaded then return true end
    end
    local isLoaded = rawget(_G, "IsAddOnLoaded")
    if type(isLoaded) == "function" then
        local ok, loaded = pcall(isLoaded, "BayzUI-FlightMap")
        if ok and loaded then return true end
    end
    return false
end

local function inCombat()
    local fn = rawget(_G, "InCombatLockdown")
    return type(fn) == "function" and fn() and true or false
end

-- Deterministic daily seed helpers (YYYYMMDD -> 31-bit Park-Miller LCG)
function MiniGames.DailyDateKey()
    local dtFn = rawget(_G, "date")
    if type(dtFn) == "function" then
        local ok, key = pcall(dtFn, "%Y%m%d")
        if ok and type(key) == "string" and #key == 8 then return key end
    end
    local cdt = rawget(_G, "C_DateAndTime")
    if type(cdt) == "table" and type(cdt.GetCurrentCalendarTime) == "function" then
        local ok, cal = pcall(cdt.GetCurrentCalendarTime)
        if ok and type(cal) == "table" and cal.year and cal.month and cal.monthDay then
            return format("%04d%02d%02d", cal.year, cal.month, cal.monthDay)
        end
    end
    return "20260101"
end

function MiniGames.DailySeed(gameKey, level)
    local tag = MiniGames.DailyDateKey() .. ":" .. tostring(gameKey or "game") .. ":" .. tostring(level or "")
    local h = 2166136261
    for i = 1, #tag do
        h = (h * 16777619 + byte(tag, i) * 131 + i * 17) % 2147483647
    end
    if h <= 0 then h = 1 end
    return h
end

function MiniGames.MakeRNG(seed)
    local s = floor(tonumber(seed) or 1) % 2147483647
    if s <= 0 then s = 1 end
    -- Warm up LCG so adjacent seeds diverge cleanly
    for _ = 1, 4 do
        s = (s * 48271) % 2147483647
    end
    return function(a, b)
        s = (s * 48271) % 2147483647
        local u = (s - 1) / 2147483646
        if a == nil then
            return u
        elseif b == nil then
            local n = floor(tonumber(a) or 1)
            if n <= 1 then return 1 end
            return floor(u * n) + 1
        else
            local lo = floor(tonumber(a) or 1)
            local hi = floor(tonumber(b) or lo)
            if hi <= lo then return lo end
            return lo + floor(u * (hi - lo + 1))
        end
    end
end

local function paintColor(tex, c, a)
    tex:SetColorTexture(c[1], c[2], c[3], a or 1)
end

local BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
MiniGames.BACKDROP = BACKDROP

function MiniGames.StyleText(fs, kind, height)
    if not fs then return end
    fs._bzMGKind = kind or "outline"
    if type(height) == "number" then fs._bzMGHeight = height end
    local look = lookLib()
    if look and type(look.Text) == "function" then
        local sizeArg = type(height) == "number" and { height = height } or nil
        if pcall(look.Text, fs, kind or "outline", sizeArg) then return end
    end
    local ok, path, size = pcall(fs.GetFont, fs)
    if ok and type(path) == "string" and path ~= "" then
        local targetSize = type(height) == "number" and max(6, min(64, floor(height + 0.5))) or (tonumber(size) or 12)
        local flags = "OUTLINE"
        if kind == "heavy" then flags = "THICKOUTLINE"
        elseif kind == "none" then flags = "" end
        pcall(fs.SetFont, fs, path, targetSize, flags)
    end
    if kind ~= "none" and fs.SetShadowOffset then
        pcall(fs.SetShadowOffset, fs, 0, 0)
    end
    if kind == "number" and fs.SetTextColor then
        fs:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    end
end

local PANEL_GROUNDS = {
    window = COLORS.night,
    card   = COLORS.navy,
    band   = COLORS.slate,
    input  = COLORS.deep,
    deep   = COLORS.deep,
}

local FallbackPanel = {}
FallbackPanel.__index = FallbackPanel

function FallbackPanel:SetEdge(name)
    local c = type(name) == "table" and name or (name ~= nil and COLORS[name]) or COLORS.line
    if self.edge then paintColor(self.edge, c, 0.96) end
end

function FallbackPanel:SetShown(on)
    on = on and true or false
    if self.ink then self.ink:SetShown(on) end
    if self.edge then self.edge:SetShown(on) end
    if self.ground then self.ground:SetShown(on) end
end

local SkinPanelShim = {}
SkinPanelShim.__index = SkinPanelShim
function SkinPanelShim:SetEdge() end
function SkinPanelShim:SetShown() end

function MiniGames.Panel(frame, kind)
    if not frame then return nil end
    local look = lookLib()
    if look and type(look.Panel) == "function" then
        local lookKind = (kind == "deep") and "input" or (kind or "window")
        local ok, panel = pcall(look.Panel, frame, lookKind)
        if ok and panel then
            if kind == "window" and type(look.WindowRim) == "function" then
                pcall(look.WindowRim, frame, COLORS.cyan)
            end
            return panel
        end
    end
    local skin = skinLib()
    if skin then
        local fn = nil
        if kind == "window" then fn = skin.Window
        elseif kind == "card" then fn = skin.Card
        elseif kind == "input" or kind == "deep" then fn = skin.Input
        elseif kind == "band" then fn = skin.Header end
        if type(fn) == "function" and pcall(fn, frame) then
            return setmetatable({ frame = frame, kind = kind }, SkinPanelShim)
        end
    end
    local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    edge:SetAllPoints(frame)
    local ink = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    ink:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    ink:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    paintColor(ink, COLORS.ink, 1)
    local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    ground:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    ground:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
    local bgColor = PANEL_GROUNDS[kind] or COLORS.night
    paintColor(ground, bgColor, kind == "window" and 0.97 or 0.96)
    local panel = setmetatable({ edge = edge, ink = ink, ground = ground }, FallbackPanel)
    if kind == "window" then
        local c = {
            COLORS.line[1] * 0.40 + COLORS.cyan[1] * 0.60,
            COLORS.line[2] * 0.40 + COLORS.cyan[2] * 0.60,
            COLORS.line[3] * 0.40 + COLORS.cyan[3] * 0.60,
        }
        panel:SetEdge(c)
    else
        panel:SetEdge("line")
    end
    return panel
end

local function fitLabel(b)
    local label = b.label
    if not label then return end
    local room = max(8, (b:GetWidth() or 0) - 8)
    local getW = label.GetUnboundedStringWidth or label.GetStringWidth
    if type(label.SetTextScale) == "function" then
        pcall(label.SetTextScale, label, 1)
        local tw = (type(getW) == "function" and tonumber(getW(label))) or 0
        if tw > room then
            local scale = max(0.70, min(1, room / tw))
            pcall(label.SetTextScale, label, scale)
            local tries = 0
            while tries < 4 and scale > 0.70 and ((type(getW) == "function" and tonumber(getW(label))) or 0) > room do
                scale = max(0.70, scale - 0.05)
                pcall(label.SetTextScale, label, scale)
                tries = tries + 1
            end
        end
        return
    end
    local look = lookLib()
    if look and type(look.Text) == "function" then
        local baseH = tonumber(label._bzMGHeight) or 12
        local kind = label._bzMGKind or "outline"
        local rev = tonumber(look.fontRev) or 0
        if b.labelShrunk or b.labelFontRev ~= rev then
            pcall(look.Text, label, kind, { height = baseH })
            b.labelShrunk = false
            b.labelFontRev = rev
        end
        local size = baseH
        if ((type(getW) == "function" and tonumber(getW(label))) or 0) > room then
            while size > 9 and ((type(getW) == "function" and tonumber(getW(label))) or 0) > room do
                size = size - 1
                pcall(look.Text, label, kind, { height = size })
            end
            b.labelShrunk = true
        end
        return
    end
    if type(label.GetFont) == "function" and type(label.SetFont) == "function" then
        local font, curSize, flags = label:GetFont()
        if not (font and curSize) then return end
        local baseH = tonumber(label._bzMGHeight) or curSize
        if b.labelShrunk then
            pcall(label.SetFont, label, font, baseH, flags or "")
            b.labelShrunk = false
        end
        local size = baseH
        if ((type(getW) == "function" and tonumber(getW(label))) or 0) > room then
            while size > 9 and ((type(getW) == "function" and tonumber(getW(label))) or 0) > room do
                size = size - 1
                pcall(label.SetFont, label, font, size, flags or "")
            end
            b.labelShrunk = true
        end
    end
end

local function mapSkinTone(tone)
    if tone == "red" or tone == "gold" or tone == "green" or tone == "blue" or tone == "steel" then
        return tone
    end
    if tone == "cyan" or tone == "teal" then return "blue" end
    return "steel"
end

function MiniGames.Button(parent, w, h, text, tone)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.tone = tone or "steel"

    local skin = (not lookLib()) and skinLib() or nil
    local useSkin = skin and type(skin.Button) == "function"

    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetWordWrap(false)
    MiniGames.StyleText(b.label, "outline", 12)

    b.tabAccent = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.tabAccent:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1)
    b.tabAccent:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    b.tabAccent:SetHeight(3)
    b.tabAccent:Hide()

    if useSkin then
        b.useSkin = true
        pcall(skin.Button, b, mapSkinTone(b.tone))
        b.rim = b.__bzSkinRim
        b.face = b.__bzSkinFace
        b.glowTop = b:CreateTexture(nil, "ARTWORK", nil, 5)
        b.glowTop:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.glowTop:SetPoint("TOPRIGHT", b, "TOPRIGHT", -1, -1)
        b.glowTop:SetHeight(2)
        b.glowTop:Hide()

        b.glowBottom = b:CreateTexture(nil, "ARTWORK", nil, 5)
        b.glowBottom:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 1, 1)
        b.glowBottom:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.glowBottom:SetHeight(2)
        b.glowBottom:Hide()

        function b:Paint()
            local t = TONES[self.tone] or TONES.steel
            local enabled = not (self.IsEnabled and self:IsEnabled() == false)
            local pressed = enabled and self.pressed and true or false
            if self.isTab and type(skin.Select) == "function" then
                pcall(skin.Select, self, self.active)
            else
                pcall(skin.Button, self, mapSkinTone(self.tone))
            end
            if self.SetAlpha then self:SetAlpha(enabled and 1 or 0.55) end
            if not enabled then
                self.glowTop:Hide()
                self.glowBottom:Hide()
                self.tabAccent:Hide()
                self.label:SetTextColor(COLORS.gray[1], COLORS.gray[2], COLORS.gray[3], 0.85)
            elseif self.active then
                paintColor(self.glowBottom, t.glow, 1)
                self.glowBottom:Show()
                if self.isTab then
                    paintColor(self.glowTop, t.glow, 0.95)
                    self.glowTop:Show()
                    paintColor(self.tabAccent, t.glow, 1)
                    self.tabAccent:Show()
                else
                    self.glowTop:Hide()
                    self.tabAccent:Hide()
                end
                self.label:SetTextColor(t.activeText[1], t.activeText[2], t.activeText[3], 1)
            elseif self.hover then
                self.glowTop:Hide()
                self.glowBottom:Hide()
                if self.isTab then
                    paintColor(self.tabAccent, t.glow, 0.38)
                    self.tabAccent:Show()
                else
                    self.tabAccent:Hide()
                end
                self.label:SetTextColor(COLORS.white[1], COLORS.white[2], COLORS.white[3], 1)
            else
                self.glowTop:Hide()
                self.glowBottom:Hide()
                self.tabAccent:Hide()
                self.label:SetTextColor(t.text[1], t.text[2], t.text[3], 1)
            end
            self.label:ClearAllPoints()
            self.label:SetPoint("CENTER", 0, pressed and -1 or 0)
        end
    else
        b.ink = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.ink:SetAllPoints(b)
        paintColor(b.ink, COLORS.ink, 1)

        b.rim = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        b.rim:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.rim:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)

        b.face = b:CreateTexture(nil, "BORDER", nil, 0)
        b.face:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.face:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)

        b.sheen = b:CreateTexture(nil, "BORDER", nil, 1)
        b.sheen:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.sheen:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        b.sheen:SetHeight(max(3, floor(max(8, (h or 24) - 4) * 0.42)))

        b.lip = b:CreateTexture(nil, "BORDER", nil, 2)
        b.lip:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
        b.lip:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.lip:SetHeight(3)

        b.glowTop = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.glowTop:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.glowTop:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        b.glowTop:SetHeight(2)
        b.glowTop:Hide()

        b.glowBottom = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.glowBottom:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
        b.glowBottom:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.glowBottom:SetHeight(2)
        b.glowBottom:Hide()

        function b:Paint()
            local t = TONES[self.tone] or TONES.steel
            local enabled = not (self.IsEnabled and self:IsEnabled() == false)
            local pressed = enabled and self.pressed and true or false

            if not enabled then
                paintColor(self.rim, COLORS.slate, 0.9)
                paintColor(self.face, COLORS.night, 0.95)
                paintColor(self.sheen, COLORS.white, 0.02)
                paintColor(self.lip, COLORS.ink, 0.9)
                self.lip:SetHeight(2)
                self.glowTop:Hide()
                self.glowBottom:Hide()
                self.tabAccent:Hide()
                self.label:SetTextColor(COLORS.gray[1], COLORS.gray[2], COLORS.gray[3], 0.72)
            elseif self.active then
                paintColor(self.rim, t.activeRim, 1)
                paintColor(self.face, pressed and t.pressed or t.activeFace, 1)
                paintColor(self.sheen, t.glow, pressed and 0.05 or 0.14)
                paintColor(self.lip, t.lip, 1)
                self.lip:SetHeight(pressed and 1 or 3)
                paintColor(self.glowBottom, t.glow, 1)
                self.glowBottom:Show()
                if self.isTab then
                    paintColor(self.glowTop, t.glow, 0.95)
                    self.glowTop:Show()
                    paintColor(self.tabAccent, t.glow, 1)
                    self.tabAccent:Show()
                else
                    self.glowTop:Hide()
                    self.tabAccent:Hide()
                end
                self.label:SetTextColor(t.activeText[1], t.activeText[2], t.activeText[3], 1)
            elseif pressed then
                paintColor(self.rim, t.hoverRim, 1)
                paintColor(self.face, t.pressed, 1)
                paintColor(self.sheen, COLORS.white, 0.03)
                paintColor(self.lip, t.lip, 1)
                self.lip:SetHeight(1)
                self.glowTop:Hide()
                self.glowBottom:Hide()
                self.tabAccent:Hide()
                self.label:SetTextColor(t.text[1], t.text[2], t.text[3], 0.92)
            elseif self.hover then
                paintColor(self.rim, t.hoverRim, 1)
                paintColor(self.face, t.hover, 1)
                paintColor(self.sheen, COLORS.white, 0.13)
                paintColor(self.lip, t.lip, 1)
                self.lip:SetHeight(3)
                self.glowTop:Hide()
                self.glowBottom:Hide()
                if self.isTab then
                    paintColor(self.tabAccent, t.glow, 0.38)
                    self.tabAccent:Show()
                else
                    self.tabAccent:Hide()
                end
                self.label:SetTextColor(COLORS.white[1], COLORS.white[2], COLORS.white[3], 1)
            else
                paintColor(self.rim, t.rim, 1)
                paintColor(self.face, t.face, 1)
                paintColor(self.sheen, COLORS.white, 0.07)
                paintColor(self.lip, t.lip, 1)
                self.lip:SetHeight(3)
                self.glowTop:Hide()
                self.glowBottom:Hide()
                self.tabAccent:Hide()
                self.label:SetTextColor(t.text[1], t.text[2], t.text[3], 1)
            end

            self.label:ClearAllPoints()
            self.label:SetPoint("CENTER", 0, pressed and -1 or 0)
        end
    end

    function b:SetActive(v)
        self.active = v and true or false
        self:Paint()
    end

    function b:SetTone(newTone)
        self.tone = newTone or "steel"
        self:Paint()
    end

    function b:SetLabel(t)
        self.label:SetText(t or "")
        fitLabel(self)
    end

    b:HookScript("OnEnter", function(self) self.hover = true self:Paint() end)
    b:HookScript("OnLeave", function(self) self.hover = false self.pressed = false self:Paint() end)
    b:HookScript("OnMouseDown", function(self)
        if self.IsEnabled and self:IsEnabled() == false then return end
        self.pressed = true
        self:Paint()
    end)
    b:HookScript("OnMouseUp", function(self)
        self.pressed = false
        self:Paint()
    end)
    b:HookScript("OnEnable", function(self) self:Paint() end)
    b:HookScript("OnDisable", function(self) self.pressed = false self:Paint() end)

    b:SetLabel(text)
    b:Paint()
    return b
end

local function store()
    local db = type(ns) == "table" and (ns.DB or ns.db) or nil
    if type(db) ~= "table" then return nil end
    if type(db.games) ~= "table" then db.games = {} end
    local g = db.games
    if type(g.best) ~= "table" then g.best = {} end
    if g.autoOpen == nil then g.autoOpen = FLIGHT_HOST end
    if g.rankOpen == nil then g.rankOpen = true end
    if g.muted == nil then g.muted = false end
    if g.sfxChannel ~= "SFX" and g.sfxChannel ~= "Master" then g.sfxChannel = "SFX" end
    return g
end
MiniGames.Store = store

local memMuted, memSfxChannel = false, "SFX"

function MiniGames.IsMuted()
    local g = store()
    if g then return g.muted == true end
    return memMuted
end

function MiniGames.GetSFXChannel()
    local g = store()
    if g and (g.sfxChannel == "SFX" or g.sfxChannel == "Master") then
        return g.sfxChannel
    end
    return memSfxChannel
end

function MiniGames.PlaySFX(pathOrKit, channelOverride)
    if MiniGames.IsMuted() then return false, nil end
    if pathOrKit == nil then return false, nil end
    local ch = (channelOverride == "SFX" or channelOverride == "Master" or channelOverride == "Music" or channelOverride == "Dialog")
        and channelOverride or MiniGames.GetSFXChannel() or "SFX"
    if type(pathOrKit) == "number" then
        local ps = rawget(_G, "PlaySound")
        if type(ps) == "function" then
            local ok, willPlay, handle = pcall(ps, pathOrKit, ch)
            if ok then return willPlay and true or false, handle end
        end
        return false, nil
    end
    if type(pathOrKit) == "string" and pathOrKit ~= "" then
        local sk = rawget(_G, "SOUNDKIT")
        if type(sk) == "table" and sk[pathOrKit] then
            local ps = rawget(_G, "PlaySound")
            if type(ps) == "function" then
                local ok, willPlay, handle = pcall(ps, sk[pathOrKit], ch)
                if ok then return willPlay and true or false, handle end
            end
            return false, nil
        end
        local psf = rawget(_G, "PlaySoundFile")
        if type(psf) == "function" then
            local ok, willPlay, handle = pcall(psf, pathOrKit, ch)
            if ok then return willPlay and true or false, handle end
        end
    end
    return false, nil
end

local function recordKey(game, level) return tostring(game) .. ":" .. tostring(level) end

function MiniGames.BestText(game, level)
    local g = store()
    local value = g and g.best[recordKey(game, level)]
    return value and format(T("best"), MiniGames.Clock(value)) or T("noBest")
end

local win
local newGame, selectLevel
local state = { game = nil, level = {}, daily = {} }
local sessions = {}
local currentWinW, currentWinH = PAD * 2 + AREA_W, TOP_CHROME_H + AREA_H + BOTTOM_CHROME_H
local activeRankBoard, activeRankSubtitle = nil, nil
local rankingsBound, rankingsSeeded = false, false
local lastAutoSync = 0
local keyCaptureWanted = false
local clearPopupKeyActive = false
local inEscapeConsume = false
local combatSuspended = false
local rankScrollOffset = 0
local rankScrollMax = 0
local pauseNoticeGen = 0

local function sizeHeaderButton(btn, minW, maxW, pad)
    if not (btn and btn.label) then return minW or 60 end
    local label = btn.label
    if type(label.SetTextScale) == "function" then
        pcall(label.SetTextScale, label, 1)
    end
    local getW = label.GetUnboundedStringWidth or label.GetStringWidth
    local tw = (type(getW) == "function" and tonumber(getW(label))) or 0
    local w = max(minW or 56, min(maxW or 148, ceil(tw + (pad or 20))))
    btn:SetWidth(w)
    fitLabel(btn)
    return w
end

local function updateHeaderTitleBounds()
    if not win then return end
    local rankW = (win.rankToggle and win.rankToggle:GetWidth()) or 82
    local muteW = (win.muteBtn and win.muteBtn:GetWidth()) or 60
    local rightUsed = 10 + 28 + 6 + rankW + 6 + muteW + 14
    local titleMaxW = max(120, (currentWinW or (PAD * 2 + AREA_W)) - 68 - rightUsed)
    if win.title then win.title:SetWidth(titleMaxW) end
    if win.sub then win.sub:SetWidth(titleMaxW) end
end

local function refreshMuteButton()
    if not (win and win.muteBtn) then return end
    local muted = MiniGames.IsMuted()
    win.muteBtn:SetTone(muted and "red" or "steel")
    win.muteBtn:SetLabel(T(muted and "muteOn" or "muteOff"))
    win.muteBtn:SetActive(muted)
    sizeHeaderButton(win.muteBtn, 60, 132, 20)
    updateHeaderTitleBounds()
end

function MiniGames.SetMuted(on)
    local val = on and true or false
    memMuted = val
    local g = store()
    if g then g.muted = val end
    refreshMuteButton()
    local game = state.game and MiniGames.games[state.game]
    if game and type(game.OnMuteChanged) == "function" then
        pcall(game.OnMuteChanged, val)
    end
end

function MiniGames.SetSFXChannel(ch)
    local nextCh = (ch == "Master") and "Master" or "SFX"
    memSfxChannel = nextCh
    local g = store()
    if g then g.sfxChannel = nextCh end
    refreshMuteButton()
end

function MiniGames.IsDailyMode(gameKey)
    return state.daily[gameKey or state.game or ""] == true
end

local function session(key)
    key = key or state.game
    if not key then return nil end
    sessions[key] = sessions[key] or { accum = 0 }
    return sessions[key]
end

local function pause(key)
    local s = sessions[key or state.game or ""]
    if s and s.resumeAt then
        s.accum = s.accum + (GetTime() - s.resumeAt)
        s.resumeAt = nil
    end
end

local function resume(key)
    local s = sessions[key or state.game or ""]
    if s and s.started and not s.finished and not s.resumeAt then s.resumeAt = GetTime() end
end

function MiniGames.StartClock()
    local s = session()
    if s and not s.started then
        s.started = true
        s.resumeAt = GetTime()
    elseif s and s.started and not s.finished and not s.resumeAt then
        s.resumeAt = GetTime()
    end
end

function MiniGames.ResetSession(gameKey)
    local key = gameKey or state.game
    if not key then return end
    sessions[key] = { accum = 0 }
end

function MiniGames.Elapsed()
    local s = sessions[state.game or ""]
    if not s then return 0 end
    return s.accum + (s.resumeAt and (GetTime() - s.resumeAt) or 0)
end

function MiniGames.IsPlaying()
    local s = sessions[state.game or ""]
    return s and s.started and not s.finished or false
end

function MiniGames.SetStatus(text)
    if win and win.status then win.status:SetText(text or "") end
end

-- Only a game that handles keys (the rhythm game) takes the keyboard; the others are played with the mouse, so every
-- key stays with the game. What they ask to capture then means the gamepad buttons only.
local function gameTakesKeys()
    local game = state.game and MiniGames.games[state.game]
    return keyCaptureWanted and game ~= nil and type(game.OnKeyDown) == "function"
end

local function applyKeyboardCapture(enable, propagate, pad)
    if not win then return end
    if inCombat() then
        -- Never call EnableKeyboard(true) or SetPropagateKeyboardInput during combat lockdown
        if not enable then
            if win.EnableKeyboard then pcall(win.EnableKeyboard, win, false) end
            if win.EnableGamePadButton then pcall(win.EnableGamePadButton, win, false) end
        end
        return
    end
    local on = enable and true or false
    if win.EnableKeyboard then pcall(win.EnableKeyboard, win, on) end
    if win.EnableGamePadButton then pcall(win.EnableGamePadButton, win, on or (pad and true or false)) end
    if win.SetPropagateKeyboardInput and not inEscapeConsume then
        local prop = (propagate ~= nil) and (propagate and true or false) or (not on)
        pcall(win.SetPropagateKeyboardInput, win, prop)
    end
end

local function syncKeyboardCapture()
    if not win then return end
    if combatSuspended or inCombat() then
        if not keyCaptureWanted and not clearPopupKeyActive then
            applyKeyboardCapture(false)
        end
        return
    end
    if win.IsShown and not win:IsShown() then
        applyKeyboardCapture(false)
        return
    end
    if gameTakesKeys() then
        applyKeyboardCapture(true, false)
    elseif clearPopupKeyActive then
        applyKeyboardCapture(true, true)
    elseif keyCaptureWanted then
        applyKeyboardCapture(false, false, true)
    else
        applyKeyboardCapture(false, true)
    end
end

function MiniGames.SetKeyboardCapture(enable)
    keyCaptureWanted = enable and true or false
    syncKeyboardCapture()
end

function MiniGames.GetKeyboardCaptureWanted()
    return keyCaptureWanted
end

-- The window takes keys before the game does, so the fishing key must be handed on or a fish cannot be hooked.
-- SPACE is never a mini-game key: it always goes to the game.
-- Also passed: the one-button fishing key, and an interact key while the player is channeling (line in the water).
-- A key the running game cannot do without (a lane of the song being played) stays with the mini-game.
local passedKeys = {}

local function boundAction(key)
    local getAction = rawget(_G, "GetBindingAction")
    if type(getAction) ~= "function" then return nil end
    local chordOf = rawget(_G, "CreateKeyChordStringUsingMetaKeyState")
    if type(chordOf) == "function" then
        local ok, chord = pcall(chordOf, key)
        if ok and type(chord) == "string" and chord ~= key then
            local okAction, action = pcall(getAction, chord, true)
            if okAction and type(action) == "string" and action ~= "" then return action end
        end
    end
    local ok, action = pcall(getAction, key, true)
    return ok and type(action) == "string" and action or nil
end

-- Keys no mini-game may use, with the reason: SPACE, the player's interact keys, the one-button fishing key.
-- Read each time, so a changed key binding counts at once.
function MiniGames.ReservedKeys()
    local out = {}
    local settings = type(ns) == "table" and ns.settings
    if type(settings) == "table" and settings.oneButton and type(settings.key) == "string" then
        out[settings.key:upper()] = "fishing"
    end
    local bindingKeys = rawget(_G, "GetBindingKey")
    if type(bindingKeys) == "function" then
        for _, action in ipairs({ "INTERACTTARGET", "INTERACTMOUSEOVER" }) do
            local found = { pcall(bindingKeys, action) }
            for i = 2, #found do
                if found[1] and type(found[i]) == "string" then out[found[i]:upper()] = "interact" end
            end
        end
    end
    out.SPACE = "space"
    return out
end

local function isChanneling()
    local channelInfo = rawget(_G, "UnitChannelInfo")
    if type(channelInfo) ~= "function" then return false end
    local ok, name = pcall(channelInfo, "player")
    if not ok then return false end
    return isSecret(name) or name ~= nil
end

local function isGameKey(key, game)
    if type(key) ~= "string" then return false end
    if key == "SPACE" then return true end
    local action = boundAction(key)
    if not action then return false end
    local fishing = action:find("^CLICK BayzUI_FishingCastButton") ~= nil
    if not fishing and (action == "INTERACTTARGET" or action == "INTERACTMOUSEOVER") then
        fishing = isChanneling()
    end
    if not fishing then return false end
    if game and type(game.OwnsKey) == "function" then
        local ok, owns = pcall(game.OwnsKey, key)
        if ok and owns then return false end
    end
    return true
end

local function flashHeaderPause()
    if not (win and win.pauseFlash) then return end
    local flash = win.pauseFlash
    flash.elapsed = 0
    flash:SetAlpha(0.75)
    flash:Show()
    flash:SetScript("OnUpdate", function(self, dt)
        self.elapsed = self.elapsed + (dt or 0)
        if self.elapsed >= 1.2 then
            self:Hide()
            self:SetScript("OnUpdate", nil)
            return
        end
        local phase = 1 - (self.elapsed / 1.2)
        self:SetAlpha(0.75 * phase)
    end)
end

function MiniGames.PauseForEvent(reason)
    if not (win and win:IsShown() and state.game) then return false end
    local game = MiniGames.games[state.game]
    local active = MiniGames.IsPlaying()
    if not active and game and type(game.IsActivePlay) == "function" then
        local ok, a = pcall(game.IsActivePlay)
        active = ok and a and true or false
    end
    if not active then return false end

    pause(state.game)
    if game and type(game.OnPause) == "function" then
        pcall(game.OnPause, reason or "event")
    end

    flashHeaderPause()
    if win.sub then
        local key = reason == "fishing" and "pausedFishing"
            or (reason == "combat" and "pausedCombat")
            or "pausedEvent"
        win.sub:SetText("|cffffd83a" .. T(key) .. "|r")
        pauseNoticeGen = pauseNoticeGen + 1
        local myGen = pauseNoticeGen
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(3.2, function()
                if win and win.sub and pauseNoticeGen == myGen then
                    win.sub:SetText(T("sub"))
                end
            end)
        end
    end
    return true
end

local function resolveClassColor(classToken)
    local R = MiniGames.Rankings
    if R and type(R.ClassColor) == "function" then
        local ok, a, b, c = pcall(R.ClassColor, classToken)
        if ok then
            if type(a) == "table" and tonumber(a[1]) then return a[1], a[2], a[3] end
            if tonumber(a) and tonumber(b) and tonumber(c) then return a, b, c end
        end
    end
    local rcc = rawget(_G, "RAID_CLASS_COLORS")
    if type(rcc) == "table" and classToken and type(rcc[classToken]) == "table" then
        local cc = rcc[classToken]
        if cc.r and cc.g and cc.b then return cc.r, cc.g, cc.b end
    end
    local fb = classToken and FALLBACK_CLASS_COLORS[classToken]
    if fb then return fb[1], fb[2], fb[3] end
    return COLORS.textBody[1], COLORS.textBody[2], COLORS.textBody[3]
end

local function formatRhythmValue(entry)
    local scoreStr = formatScore(entry.score or entry.value or 0)
    local parts = { "|cffffd83a" .. scoreStr .. "|r" }
    local grade = type(entry.grade) == "string" and entry.grade ~= "" and entry.grade or nil
    if grade then
        local gh = GRADE_HEX[grade] or "edf4f7"
        parts[#parts + 1] = "|cff" .. gh .. grade .. "|r"
    end
    if entry.allKool then
        parts[#parts + 1] = "|cffffd83aAK|r"
    elseif entry.fullCombo then
        parts[#parts + 1] = "|cff4bc8e8FC|r"
    end
    return table.concat(parts, " ")
end

local function formatBubbleValue(entry)
    local scoreStr = formatScore(entry.score or entry.value or 0)
    local stageNum = floor(tonumber(entry.stage) or 1)
    if stageNum < 1 then stageNum = 1 end
    return format("%s |cff4BC8E8S%d|r", scoreStr, stageNum)
end

local function updateBestLabel()
    if not (win and win.best and state.game) then return end
    local game = MiniGames.games[state.game]
    if game and type(game.BestText) == "function" then
        local ok, txt = pcall(game.BestText, state.level[state.game])
        win.best:SetText(ok and txt or "")
    else
        win.best:SetText(MiniGames.BestText(state.game, state.level[state.game]))
    end
end
MiniGames.RefreshBest = updateBestLabel

local function seedRankingsOnce()
    if rankingsSeeded then return end
    local R = MiniGames.Rankings
    if not (R and type(R.SeedFromLocal) == "function") then return end
    local g = store()
    if not (g and type(g.best) == "table") then return end
    rankingsSeeded = true
    pcall(R.SeedFromLocal, g.best)
end

local function ensureRankingsBound()
    seedRankingsOnce()
    if rankingsBound then return end
    local R = MiniGames.Rankings
    if not (R and type(R.SetOnChange) == "function") then return end
    rankingsBound = true
    pcall(R.SetOnChange, function(changedKey)
        if not (win and win:IsShown()) then return end
        if not changedKey or not activeRankBoard or changedKey == activeRankBoard then
            MiniGames.RefreshRankings()
        end
    end)
end

local function defaultBoardFor(gameKey, level)
    local game = gameKey and MiniGames.games[gameKey]
    if game and type(game.GetRankBoard) == "function" then
        local ok, bk, sub = pcall(game.GetRankBoard, level)
        if ok and type(bk) == "string" and bk ~= "" then
            return bk, sub or (level and (T(gameKey) .. " · " .. T(level)) or T(gameKey))
        end
    end
    return recordKey(gameKey, level), level and (T(gameKey) .. " · " .. T(level)) or T(gameKey)
end

local function updateRankScrollVisual()
    if not (win and win.rankScroll and win.rankContent) then return end
    rankScrollOffset = max(0, min(rankScrollMax, rankScrollOffset))
    if win.rankScroll.SetVerticalScroll then
        pcall(win.rankScroll.SetVerticalScroll, win.rankScroll, rankScrollOffset)
    else
        win.rankContent:ClearAllPoints()
        win.rankContent:SetPoint("TOPLEFT", win.rankScroll, "TOPLEFT", 0, rankScrollOffset)
    end
    if win.rankScrollTrack and win.rankScrollThumb then
        if rankScrollMax <= 1 then
            win.rankScrollTrack:Hide()
            win.rankScrollThumb:Hide()
        else
            win.rankScrollTrack:Show()
            win.rankScrollThumb:Show()
            local trackH = max(24, (win.rankScrollTrack:GetHeight() or 280))
            local viewH = max(24, (win.rankScroll:GetHeight() or 280))
            local totalH = viewH + rankScrollMax
            local thumbH = max(22, min(trackH, floor(trackH * (viewH / totalH) + 0.5)))
            local ratio = rankScrollOffset / rankScrollMax
            local thumbY = floor((trackH - thumbH) * ratio + 0.5)
            win.rankScrollThumb:SetHeight(thumbH)
            win.rankScrollThumb:ClearAllPoints()
            win.rankScrollThumb:SetPoint("TOP", win.rankScrollTrack, "TOP", 0, -thumbY)
        end
    end
end

local function showRankRowTooltip(row)
    local entry = row and row.entryData
    local tip = rawget(_G, "GameTooltip")
    if not (entry and tip) then return end
    tip:SetOwner(row, "ANCHOR_LEFT")
    local cr, cg, cb = resolveClassColor(entry.class)
    local rankStr = "#" .. tostring(row.entryRank or "?")
    tip:SetText(rankStr .. "  " .. tostring(entry.name or "?"), cr, cg, cb)
    if row.isBubbleBoard then
        tip:AddDoubleLine(T("tipScore"), formatScore(entry.score or entry.value or 0), 0.72, 0.80, 0.86, 1, 0.85, 0.23)
        tip:AddDoubleLine(T("tipStage"), "S" .. tostring(max(1, floor(tonumber(entry.stage) or 1))), 0.72, 0.80, 0.86, 0.29, 0.78, 0.91)
    elseif row.isRhythmBoard or entry.score ~= nil then
        tip:AddDoubleLine(T("tipScore"), formatScore(entry.score or entry.value or 0), 0.72, 0.80, 0.86, 1, 0.85, 0.23)
        if type(entry.grade) == "string" and entry.grade ~= "" then
            tip:AddDoubleLine(T("tipGrade"), entry.grade, 0.72, 0.80, 0.86, 1, 1, 1)
        end
        local acc = tonumber(entry.accuracy)
        if acc then
            tip:AddDoubleLine(T("tipAcc"), format("%.1f%%", acc), 0.72, 0.80, 0.86, 0.34, 0.78, 0.59)
        end
        if entry.allKool then
            tip:AddLine("All Kool (AK)", 1, 0.85, 0.23)
        elseif entry.fullCombo then
            tip:AddLine("Full Combo (FC)", 0.29, 0.78, 0.91)
        end
    else
        tip:AddDoubleLine(T("tipTime"), MiniGames.Clock(entry.value or 0), 0.72, 0.80, 0.86, 1, 0.85, 0.23)
    end
    tip:Show()
end

function MiniGames.RefreshRankings(boardKey, subtitle)
    local prevBoard = activeRankBoard
    if type(boardKey) == "string" and boardKey ~= "" then
        activeRankBoard = boardKey
    elseif not activeRankBoard and state.game then
        local bk, sub = defaultBoardFor(state.game, state.level[state.game])
        activeRankBoard = bk
        if type(subtitle) ~= "string" and not activeRankSubtitle then
            activeRankSubtitle = sub
        end
    end
    if type(subtitle) == "string" then
        activeRankSubtitle = subtitle
    elseif not activeRankSubtitle and state.game then
        local _, sub = defaultBoardFor(state.game, state.level[state.game])
        activeRankSubtitle = sub
    end
    if activeRankBoard ~= prevBoard then
        rankScrollOffset = 0
    end
    if not (win and win.rankRows) then return end

    ensureRankingsBound()
    win.rankTitle:SetText(T("rankings"))
    win.rankSub:SetText(activeRankSubtitle or "")
    win.rankHintText:SetText(T("rankFooter"))
    win.rankEmpty:SetText(T("rankEmpty"))
    if not win.rankSyncLock then
        win.rankSyncBtn:SetLabel(T("rankSync"))
    end

    local R = MiniGames.Rankings
    local entries = {}
    if R and type(R.GetEntries) == "function" and activeRankBoard then
        local ok, list = pcall(R.GetEntries, activeRankBoard)
        if ok and type(list) == "table" then entries = list end
    end

    local isBubbleBoard = (R and type(R.IsBubbleBoard) == "function" and R.IsBubbleBoard(activeRankBoard))
        or (type(activeRankBoard) == "string" and activeRankBoard:sub(1, 7) == "bubble:")
    local isRhythmBoard = (R and type(R.IsRhythmBoard) == "function" and R.IsRhythmBoard(activeRankBoard))
        or (type(activeRankBoard) == "string" and activeRankBoard:sub(1, 7) == "rhythm:")
    local count = #entries
    local shownCount = min(count, MAX_RANK_ROWS)
    win.rankEmpty:SetShown(count == 0)

    for i = 1, MAX_RANK_ROWS do
        local row = win.rankRows[i]
        local entry = entries[i]
        if entry then
            row.entryData = entry
            row.entryRank = i
            row.isBubbleBoard = isBubbleBoard
            row.isRhythmBoard = isRhythmBoard
            local isMe = entry.isMe and true or false
            row.isMe = isMe
            if isMe then
                row.baseBg = { 0.11, 0.22, 0.29, 0.90 }
                row.meBar:Show()
                row.meStar:Show()
                row.name:ClearAllPoints()
                row.name:SetPoint("LEFT", row.meStar, "RIGHT", 2, 0)
                row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
            else
                if i % 2 == 1 then
                    row.baseBg = { 0.08, 0.11, 0.15, 0.72 }
                else
                    row.baseBg = { 0.10, 0.15, 0.19, 0.56 }
                end
                row.meBar:Hide()
                row.meStar:Hide()
                row.name:ClearAllPoints()
                row.name:SetPoint("LEFT", row.rank, "RIGHT", 3, 0)
                row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
            end
            row.bg:SetColorTexture(row.baseBg[1], row.baseBg[2], row.baseBg[3], row.baseBg[4])

            row.rank:SetText("#" .. tostring(i))
            if i == 1 then
                row.rank:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
            elseif i == 2 then
                row.rank:SetTextColor(COLORS.silver[1], COLORS.silver[2], COLORS.silver[3])
            elseif i == 3 then
                row.rank:SetTextColor(COLORS.bronze[1], COLORS.bronze[2], COLORS.bronze[3])
            else
                row.rank:SetTextColor(COLORS.gray[1], COLORS.gray[2], COLORS.gray[3])
            end

            local cr, cg, cb = resolveClassColor(entry.class)
            row.name:SetText(tostring(entry.name or "?"))
            row.name:SetTextColor(cr, cg, cb)

            if isBubbleBoard then
                row.value:SetText(formatBubbleValue(entry))
                if i == 1 then
                    row.value:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
                else
                    row.value:SetTextColor(COLORS.textBody[1], COLORS.textBody[2], COLORS.textBody[3])
                end
            elseif isRhythmBoard or entry.score ~= nil then
                row.value:SetText(formatRhythmValue(entry))
                row.value:SetTextColor(COLORS.white[1], COLORS.white[2], COLORS.white[3])
            else
                row.value:SetText(MiniGames.Clock(entry.value or 0))
                if i == 1 then
                    row.value:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
                else
                    row.value:SetTextColor(COLORS.textBody[1], COLORS.textBody[2], COLORS.textBody[3])
                end
            end
            row:Show()
        else
            row.entryData = nil
            row:Hide()
        end
    end

    if win.rankScroll and win.rankContent then
        local contentH = max(1, shownCount * (RANK_ROW_H + RANK_ROW_GAP) + 4)
        win.rankContent:SetHeight(contentH)
        local viewH = max(1, (win.rankScroll:GetHeight() or 346))
        rankScrollMax = max(0, contentH - viewH)
        updateRankScrollVisual()
    end

    local myRank, total = nil, count
    if R and type(R.GetMyRank) == "function" and activeRankBoard then
        local ok, r, tot = pcall(R.GetMyRank, activeRankBoard)
        if ok then
            myRank = r
            if tonumber(tot) then total = tot end
        end
    end
    if myRank and tonumber(myRank) then
        win.rankMyText:SetText(format(T("rankMy"), myRank, max(myRank, total or myRank)))
        win.rankMyText:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])
    else
        win.rankMyText:SetText(T("rankUnranked"))
        win.rankMyText:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3])
    end
    if win.clearPopup and win.clearPopup:IsShown() and win.clearPopup.RefreshRank then
        win.clearPopup:RefreshRank(activeRankBoard)
    end
    updateBestLabel()
end

local function fitPopupText(fs, maxW, baseH, minH, kind)
    if not fs then return end
    local h = baseH or 13
    local lo = minH or 10
    local k = kind or "outline"
    MiniGames.StyleText(fs, k, h)
    if type(fs.SetTextScale) == "function" then
        pcall(fs.SetTextScale, fs, 1)
    end
    if not maxW or maxW <= 0 then return end
    local getW = fs.GetUnboundedStringWidth or fs.GetStringWidth
    if type(getW) ~= "function" then return end
    local ok, tw = pcall(getW, fs)
    tw = (ok and tonumber(tw)) or 0
    if tw <= maxW then return end
    if type(fs.SetTextScale) == "function" then
        local scale = max(0.68, min(1, maxW / tw))
        pcall(fs.SetTextScale, fs, scale)
        local tries = 0
        while tries < 4 and scale > 0.68 do
            local ok2, curW = pcall(getW, fs)
            if not ok2 or (tonumber(curW) or 0) <= maxW then break end
            scale = max(0.68, scale - 0.05)
            pcall(fs.SetTextScale, fs, scale)
            tries = tries + 1
        end
        return
    end
    local sz = h
    while sz > lo do
        sz = sz - 1
        MiniGames.StyleText(fs, k, sz)
        local ok2, curW = pcall(getW, fs)
        if not ok2 or (tonumber(curW) or 0) <= maxW then break end
    end
end

local function nextDifficultyFor(gameKey, currentLevel)
    local game = gameKey and MiniGames.games[gameKey]
    if not (game and type(game.levels) == "table") then return nil end
    for i = 1, #game.levels do
        if game.levels[i] == currentLevel then
            return game.levels[i + 1]
        end
    end
    return nil
end

function MiniGames.HideClearPopup()
    local wasActive = clearPopupKeyActive
    clearPopupKeyActive = false
    if win and win.clearPopup then
        local cp = win.clearPopup
        cp.opts = nil
        cp.rankBoard = nil
        cp.staticRank = nil
        cp.nextTipText = nil
        cp:SetScript("OnUpdate", nil)
        cp:Hide()
    end
    if wasActive then
        syncKeyboardCapture()
    end
end

function MiniGames.IsClearPopupShown()
    return win ~= nil and win.clearPopup ~= nil and win.clearPopup:IsShown() and true or false
end

function MiniGames.ShowClearPopup(opts)
    if not (win and win.clearPopup) then return end
    opts = type(opts) == "table" and opts or {}
    local gameKey = opts.gameKey or state.game
    if opts.gameKey and state.game and opts.gameKey ~= state.game then return end

    local cp = win.clearPopup
    cp.opts = opts
    local level = opts.level or (gameKey and state.level[gameKey])
    local isDaily = (opts.isDaily ~= nil) and (opts.isDaily and true or false) or MiniGames.IsDailyMode(gameKey)
    local isNewBest = opts.isNewBest and true or false
    local isResult = opts.isResult and true or false

    local accent = COLORS.green
    local accentMode = opts.accent
    if accentMode == "gold" or (accentMode == nil and isNewBest) then
        accent = COLORS.gold
    elseif accentMode == "cyan" or (accentMode == nil and isResult) then
        accent = COLORS.cyan
    end

    for _, bar in ipairs(cp.rimBars) do
        paintColor(bar, accent, 0.96)
    end
    paintColor(cp.topStripe, accent, 1)
    paintColor(cp.headerDiv, accent, 0.36)
    if isNewBest or accentMode == "gold" then
        cp.headerBand:SetColorTexture(0.20, 0.16, 0.06, 0.56)
    elseif accentMode == "cyan" or isResult then
        cp.headerBand:SetColorTexture(0.08, 0.17, 0.22, 0.54)
    else
        cp.headerBand:SetColorTexture(0.08, 0.19, 0.15, 0.54)
    end
    if cp.ambientGlow and cp.ambientGlow.SetVertexColor then
        cp.ambientGlow:SetVertexColor(accent[1], accent[2], accent[3], 0.22)
    end
    if cp.iconGlow and cp.iconGlow.SetVertexColor then
        cp.iconGlow:SetVertexColor(accent[1], accent[2], accent[3], 0.48)
    end
    if cp.iconRing and cp.iconRing.SetVertexColor then
        cp.iconRing:SetVertexColor(accent[1], accent[2], accent[3], 0.58)
    end
    cp.accentColor = accent

    local titleText = opts.title or T(isResult and "clearFinishTitle" or "clearTitle")
    cp.titleFS:SetText(titleText)
    cp.titleFS:SetTextColor(accent[1], accent[2], accent[3], 1)
    fitPopupText(cp.titleFS, 326, 22, 15, "heavy")

    local subText = opts.subtitle
    if not subText or subText == "" then
        local gameLabel = gameKey and T(gameKey) or ""
        local lvLabel = level and T(level) or ""
        subText = (lvLabel ~= "" and (gameLabel .. " · " .. lvLabel)) or gameLabel
    end
    if isDaily and isNewBest and not subText:find(T("daily"), 1, true) then
        subText = subText .. " · " .. T("daily")
    end
    cp.subFS:SetText(subText)
    cp.subFS:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3], 1)
    fitPopupText(cp.subFS, 328, 12, 10, "outline")

    local badgeText = opts.badgeText
    if badgeText == nil then
        if isNewBest then
            badgeText = T("clearNewBest")
        elseif isDaily then
            badgeText = "★ " .. T("clearDaily") .. " ★"
        end
    end
    local hasBadge = type(badgeText) == "string" and badgeText ~= ""
    if hasBadge then
        local badgeColor = isNewBest and COLORS.gold or accent
        paintColor(cp.badgeRim, badgeColor, 0.96)
        if isNewBest or badgeColor == COLORS.gold then
            cp.badgeBg:SetColorTexture(0.25, 0.19, 0.05, 0.96)
            cp.badgeText:SetTextColor(1.00, 0.92, 0.48, 1)
        else
            cp.badgeBg:SetColorTexture(0.08, 0.22, 0.18, 0.96)
            cp.badgeText:SetTextColor(0.68, 0.98, 0.84, 1)
        end
        cp.badgeText:SetText(badgeText)
        fitPopupText(cp.badgeText, 294, 12, 10, "heavy")
        local getW = cp.badgeText.GetUnboundedStringWidth or cp.badgeText.GetStringWidth
        local okW, tw = pcall(getW or function() return 0 end, cp.badgeText)
        local badgeW = max(152, min(316, ceil(((okW and tonumber(tw)) or 140) + 28)))
        cp.badge:SetSize(badgeW, 22)
        cp.badge:Show()
    else
        cp.badge:Hide()
    end

    local cardH = hasBadge and 308 or 280
    local headerH = hasBadge and 116 or 88
    local statsY = hasBadge and -129 or -101
    cp.card:SetSize(356, cardH)
    cp.headerBand:SetHeight(headerH)
    cp.headerDiv:ClearAllPoints()
    cp.headerDiv:SetPoint("TOPLEFT", cp.card, "TOPLEFT", 14, -(headerH + 5))
    cp.headerDiv:SetPoint("TOPRIGHT", cp.card, "TOPRIGHT", -14, -(headerH + 5))
    cp.statsBox:ClearAllPoints()
    cp.statsBox:SetPoint("TOP", cp.card, "TOP", 0, statsY)

    cp.metricLbl:SetText(opts.metricLabel or T("clearRecordLbl"))
    fitPopupText(cp.metricLbl, 108, 12, 10, "outline")
    cp.metricVal:SetText(opts.metricValue or "")
    if isNewBest then
        cp.metricVal:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 1)
    else
        cp.metricVal:SetTextColor(COLORS.white[1], COLORS.white[2], COLORS.white[3], 1)
    end
    fitPopupText(cp.metricVal, 200, 15, 11, "heavy")

    cp.bestLbl:SetText(opts.bestLabel or T("clearBestLbl"))
    fitPopupText(cp.bestLbl, 108, 12, 10, "outline")
    cp.bestVal:SetText(opts.bestValue or T("noBest"))
    cp.bestVal:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 1)
    fitPopupText(cp.bestVal, 200, 13, 10, "heavy")

    cp.rankLbl:SetText(opts.rankLabel or T("clearRankLbl"))
    fitPopupText(cp.rankLbl, 108, 12, 10, "outline")
    cp.rankBoard = opts.rankBoard or activeRankBoard or (gameKey and select(1, defaultBoardFor(gameKey, level)))
    if type(opts.rankValue) == "string" and opts.rankValue ~= "" then
        cp.staticRank = true
        cp.rankVal:SetText(opts.rankValue)
        local rc = opts.rankColor or COLORS.textMuted
        cp.rankVal:SetTextColor(rc[1], rc[2], rc[3], 1)
        fitPopupText(cp.rankVal, 200, 13, 10, "heavy")
    else
        cp.staticRank = false
        cp:RefreshRank(cp.rankBoard)
    end

    local nextLv = (opts.showNextDiff ~= false) and nextDifficultyFor(gameKey, level) or nil
    local hasSecondary = type(opts.secondaryLabel) == "string" and opts.secondaryLabel ~= "" and type(opts.onSecondary) == "function"
    local showSecondBtn = hasSecondary or (nextLv ~= nil)

    cp.primaryBtn:SetTone(opts.primaryTone or "green")
    cp.primaryBtn:ClearAllPoints()
    if showSecondBtn then
        cp.primaryBtn:SetSize(160, 30)
        cp.primaryBtn:SetPoint("TOPLEFT", cp.statsBox, "BOTTOMLEFT", 0, -12)
        cp.nextBtn:ClearAllPoints()
        cp.nextBtn:SetSize(160, 30)
        cp.nextBtn:SetPoint("TOPRIGHT", cp.statsBox, "BOTTOMRIGHT", 0, -12)
        if hasSecondary then
            cp.nextBtn:SetTone(opts.secondaryTone or "blue")
            cp.nextBtn:SetLabel(opts.secondaryLabel)
            cp.nextTipText = opts.secondaryTip
            cp.nextLevelTarget = nil
        else
            cp.nextBtn:SetTone("gold")
            cp.nextBtn:SetLabel(T("clearNextDiff"))
            cp.nextTipText = T("clearNextDiff") .. " · " .. T(nextLv)
            cp.nextLevelTarget = nextLv
        end
        cp.nextBtn:Show()
    else
        cp.primaryBtn:SetSize(328, 30)
        cp.primaryBtn:SetPoint("TOPLEFT", cp.statsBox, "BOTTOMLEFT", 0, -12)
        cp.nextBtn:Hide()
        cp.nextTipText = nil
        cp.nextLevelTarget = nil
    end
    cp.primaryBtn:SetLabel(opts.primaryLabel or T("clearNewGame"))

    cp.dismissBtn:SetLabel(opts.dismissLabel or T("clearViewBoard"))
    cp.dismissBtn:ClearAllPoints()
    cp.dismissBtn:SetSize(328, 26)
    cp.dismissBtn:SetPoint("TOP", cp.statsBox, "BOTTOM", 0, -48)

    cp.pulseTime = 0
    cp:SetScript("OnUpdate", function(self, dt)
        self.pulseTime = (self.pulseTime or 0) + (dt or 0)
        local c = self.accentColor or COLORS.gold
        local wave = 0.5 + 0.5 * sin(self.pulseTime * 3.2)
        if self.iconGlow and self.iconGlow.SetVertexColor then
            self.iconGlow:SetVertexColor(c[1], c[2], c[3], 0.34 + 0.24 * wave)
        end
        if self.iconRing and self.iconRing.SetVertexColor then
            self.iconRing:SetVertexColor(c[1], c[2], c[3], 0.42 + 0.22 * wave)
        end
    end)

    cp:Show()
    clearPopupKeyActive = true
    syncKeyboardCapture()
end

local function finish(statusText)
    local s = session()
    pause()
    s.finished = true
    s.statusText = statusText
    MiniGames.SetStatus(statusText)
end

function MiniGames.Win(opts)
    local s = session()
    if not s or s.finished then return end
    pause()
    local game = state.game and MiniGames.games[state.game]
    local isCustom = (type(opts) == "table" and opts.custom) or (game and game.scoreBased)
    if isCustom then
        local st = (type(opts) == "table" and opts.statusText)
            or (game and type(game.Status) == "function" and select(2, pcall(game.Status)))
            or ""
        finish(st)
        updateBestLabel()
        if not (type(opts) == "table" and opts.silent) then
            MiniGames.PlaySFX("UI_QUEST_ROLLING_FORWARD_01")
        end
        if type(opts) == "table" and type(opts.clearPopup) == "table" then
            MiniGames.ShowClearPopup(opts.clearPopup)
        end
        return
    end
    local seconds = floor(MiniGames.Elapsed() + 0.5)
    local g = store()
    local key = recordKey(state.game, state.level[state.game])
    local isBest = false
    if g then
        local old = g.best[key]
        if not old or seconds < old then
            g.best[key] = seconds
            isBest = true
        end
    end
    finish("|cff56c896" .. format(T(isBest and "newBest" or "win"), MiniGames.Clock(seconds)) .. "|r")
    if win and win.best then
        win.best:SetText(MiniGames.BestText(state.game, state.level[state.game]))
    end
    local R = MiniGames.Rankings
    if R and type(R.SubmitTime) == "function" and state.game then
        pcall(R.SubmitTime, state.game, state.level[state.game], seconds)
    end
    if state.game then
        local lv = state.level[state.game]
        MiniGames.RefreshRankings(key, lv and (T(state.game) .. " · " .. T(lv)) or T(state.game))
    end
    MiniGames.PlaySFX("UI_QUEST_ROLLING_FORWARD_01")
    local bestVal = g and g.best[key]
    local timeStr = MiniGames.Clock(seconds)
    local detail = type(opts) == "table" and type(opts.detail) == "string" and opts.detail ~= "" and opts.detail or nil
    local metricVal = detail and (timeStr .. "  ·  " .. detail) or timeStr
    MiniGames.ShowClearPopup({
        gameKey = state.game,
        level = state.game and state.level[state.game] or nil,
        isNewBest = isBest,
        isDaily = MiniGames.IsDailyMode(state.game),
        metricLabel = T("clearRecordLbl"),
        metricValue = metricVal,
        bestLabel = T("clearBestLbl"),
        bestValue = bestVal and MiniGames.Clock(bestVal) or timeStr,
        rankBoard = key,
    })
end

function MiniGames.Lose(opts)
    local s = session()
    if not s or s.finished then return end
    MiniGames.HideClearPopup()
    local statusText = (type(opts) == "table" and opts.statusText) or ("|cffe0635c" .. T("lose") .. "|r")
    finish(statusText)
    if type(opts) == "table" and opts.sfx then
        MiniGames.PlaySFX(opts.sfx)
    end
end

function MiniGames.IsFinished()
    local s = sessions[state.game or ""]
    return s and s.finished or false
end

function MiniGames.Register(game)
    MiniGames.games[game.key] = game
    MiniGames.order[#MiniGames.order + 1] = game.key
end

local function tabLabel(key)
    local compactKey = "tab_" .. tostring(key)
    local val = T(compactKey)
    if val == compactKey then return T(key) end
    return val
end

local function layoutTopControls()
    if not (win and win.areaHolder) then return end
    local game = state.game and MiniGames.games[state.game]
    local nChips = 0
    if game and type(game.levels) == "table" then nChips = #game.levels end
    local chipW = (nChips >= 3) and 68 or 76
    local chipGap = 4
    if win.levelChips then
        for i, chip in ipairs(win.levelChips) do
            chip:ClearAllPoints()
            chip:SetSize(chipW, 26)
            chip:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + (i - 1) * (chipW + chipGap), -104)
            fitLabel(chip)
        end
    end
    local showNew = game and (not game.customTopControls) and true or false
    local showDaily = showNew and game and game.supportsDaily and true or false
    if win.newBtn then
        win.newBtn:SetShown(showNew)
        win.newBtn:ClearAllPoints()
        win.newBtn:SetSize(72, 26)
        win.newBtn:SetPoint("BOTTOMRIGHT", win.areaHolder, "TOPRIGHT", 0, 6)
        fitLabel(win.newBtn)
    end
    local rightAnchor = win.newBtn
    if win.dailyBtn then
        win.dailyBtn:SetShown(showDaily)
        if showDaily then
            win.dailyBtn:ClearAllPoints()
            win.dailyBtn:SetSize(54, 26)
            win.dailyBtn:SetPoint("RIGHT", rightAnchor, "LEFT", -4, 0)
            win.dailyBtn:SetActive(state.daily[state.game] == true)
            fitLabel(win.dailyBtn)
            rightAnchor = win.dailyBtn
        end
    end
    if win.extra and rightAnchor then
        win.extra:ClearAllPoints()
        win.extra:SetSize(104, 26)
        win.extra:SetPoint("RIGHT", rightAnchor, "LEFT", -4, 0)
        fitLabel(win.extra)
    end
end

local function showInfo()
    local game = MiniGames.games[state.game]
    local s = sessions[state.game]
    if not win then return end
    updateBestLabel()
    win.hint:SetText(T("h_" .. tostring(state.game)))
    if s and s.finished then
        MiniGames.SetStatus(s.statusText or "")
    elseif game and game.Status then
        local ok, st = pcall(game.Status)
        MiniGames.SetStatus(ok and st or "")
    else
        MiniGames.SetStatus("")
    end
end

local function layoutWindow()
    if not win then return end
    local game = state.game and MiniGames.games[state.game]
    local isWide = game and game.wide and true or false
    local areaW = isWide and WIDE_W or AREA_W
    local areaH = isWide and WIDE_H or AREA_H
    local g = store()
    local rankOpen = (g and g.rankOpen ~= false) or (not g and true)

    local winW = PAD + areaW + (rankOpen and (RANK_GAP + RANK_W) or 0) + PAD
    local winH = TOP_CHROME_H + areaH + BOTTOM_CHROME_H
    currentWinW, currentWinH = winW, winH

    if win:IsShown() then
        local left, top = win:GetLeft(), win:GetTop()
        if left and top then
            win:ClearAllPoints()
            win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
    end
    win:SetSize(winW, winH)

    win.areaHolder:SetSize(areaW, areaH)
    win.hint:SetWidth(areaW - 4)

    local tabCount = max(1, #win.tabs)
    local gap = 3
    local availW = areaW - gap * (tabCount - 1)
    local baseTabW = floor(availW / tabCount)
    local extraPx = availW - baseTabW * tabCount
    local usedW = 0
    for i, tab in ipairs(win.tabs) do
        local tw = baseTabW + (i <= extraPx and 1 or 0)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + usedW + (i - 1) * gap, -68)
        tab:SetSize(tw, 30)
        usedW = usedW + tw
        fitLabel(tab)
    end

    layoutTopControls()

    if win.rankToggle then
        win.rankToggle:SetLabel(T(rankOpen and "rankHide" or "rankShow"))
        win.rankToggle:SetActive(rankOpen)
        sizeHeaderButton(win.rankToggle, 76, 144, 22)
    end
    if win.muteBtn then
        sizeHeaderButton(win.muteBtn, 60, 132, 20)
    end
    updateHeaderTitleBounds()

    if win.rankSidebar then
        win.rankSidebar:SetShown(rankOpen)
        if rankOpen then
            win.rankSidebar:ClearAllPoints()
            win.rankSidebar:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + areaW + RANK_GAP, -68)
            win.rankSidebar:SetSize(RANK_W, (TOP_CHROME_H - 68) + areaH)

            if win.rankScroll and win.rankContent then
                local viewW = RANK_W - 18
                local viewH = max(120, areaH - 64)
                win.rankScroll:SetSize(viewW, viewH)
                win.rankContent:SetWidth(viewW)
                for i = 1, MAX_RANK_ROWS do
                    local row = win.rankRows[i]
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", win.rankContent, "TOPLEFT", 0, -((i - 1) * (RANK_ROW_H + RANK_ROW_GAP)))
                    row:SetPoint("TOPRIGHT", win.rankContent, "TOPRIGHT", 0, -((i - 1) * (RANK_ROW_H + RANK_ROW_GAP)))
                    row:SetHeight(RANK_ROW_H)
                end
                local contentH = max(1, (win.rankContent:GetHeight() or viewH))
                rankScrollMax = max(0, contentH - viewH)
                updateRankScrollVisual()
            end
        end
    end

    local showAuto = isFlightMapPresent()
    if win.auto then win.auto:SetShown(showAuto) end
    if win.autoText then win.autoText:SetShown(showAuto) end
end

newGame = function(useDaily)
    local game = MiniGames.games[state.game]
    if not game then return end
    MiniGames.HideClearPopup()
    local level = state.level[state.game] or (game.levels and game.levels[1])
    local isDaily = (useDaily == true) and game.supportsDaily and true or false
    state.daily[state.game] = isDaily
    sessions[state.game] = { accum = 0 }
    if win and win.dailyBtn then
        win.dailyBtn:SetActive(isDaily)
    end
    if type(game.Start) == "function" then
        if isDaily then
            game.Start(level, MiniGames.DailySeed(game.key, level), true)
        else
            game.Start(level, nil, false)
        end
    end
    showInfo()
end
MiniGames.NewGame = newGame

selectLevel = function(level)
    if not (state.game and level) then return end
    local game = MiniGames.games[state.game]
    if not game then return end
    MiniGames.HideClearPopup()
    state.level[state.game] = level
    local g = store()
    if g then g["level:" .. state.game] = level end
    if win and win.levelChips then
        for _, c in ipairs(win.levelChips) do c:SetActive(c.level == level) end
    end
    if game.customTopControls and type(game.OnLevelChanged) == "function" then
        pcall(game.OnLevelChanged, level)
        showInfo()
        local bk, sub = defaultBoardFor(state.game, level)
        MiniGames.RefreshRankings(bk, sub)
    else
        newGame(false)
        local bk, sub = defaultBoardFor(state.game, level)
        MiniGames.RefreshRankings(bk, sub)
    end
end
MiniGames.SelectLevel = selectLevel

function MiniGames.SetLevel(gameKey, level)
    if level == nil and state.game and not MiniGames.games[gameKey] then
        level = gameKey
        gameKey = state.game
    end
    if not (gameKey and level) then return end
    state.level[gameKey] = level
    local g = store()
    if g then g["level:" .. gameKey] = level end
    if state.game == gameKey and win and win.levelChips then
        for _, c in ipairs(win.levelChips) do c:SetActive(c.level == level) end
    end
end

local function selectGame(key)
    MiniGames.HideClearPopup()
    local prevKey = state.game
    if prevKey and prevKey ~= key then
        pause(prevKey)
        local prevGame = MiniGames.games[prevKey]
        if prevGame and type(prevGame.OnDeselect) == "function" then
            pcall(prevGame.OnDeselect, win)
        end
        MiniGames.SetKeyboardCapture(false)
    elseif prevKey then
        pause(prevKey)
    end

    state.game = key
    local g = store()
    if g then g.lastGame = key end
    for k, game in pairs(MiniGames.games) do
        if game.area then game.area:SetShown(k == key) end
    end
    for _, tab in ipairs(win.tabs) do tab:SetActive(tab.key == key) end

    local game = MiniGames.games[key]
    if not game then return end
    if not state.level[key] then
        state.level[key] = (g and g["level:" .. key]) or (game.levels and game.levels[1])
    end

    for i, chip in ipairs(win.levelChips) do
        local level = game.levels and game.levels[i] or nil
        chip:SetShown(level ~= nil)
        if level then
            chip.level = level
            chip:SetLabel(T(level))
            chip:SetActive(level == state.level[key])
        end
    end

    if win.extra then win.extra:Hide() end

    layoutWindow()

    local lv = state.level[key]
    activeRankBoard, activeRankSubtitle = defaultBoardFor(key, lv)

    if type(game.OnSelect) == "function" then
        pcall(game.OnSelect, win, lv)
    end
    if sessions[key] then
        resume(key)
        showInfo()
    else
        newGame(false)
    end
    MiniGames.RefreshRankings()
end

local function saveAll()
    if not state.game then return end
    local g = store()
    if not g then return end
    pause()
    g.saved = {}
    for key, game in pairs(MiniGames.games) do
        local s = sessions[key]
        if s and type(game.Save) == "function" then
            local ok, data = pcall(game.Save)
            if ok and type(data) == "table" then
                g.saved[key] = {
                    data = data,
                    level = state.level[key],
                    started = s.started,
                    finished = s.finished,
                    accum = s.accum,
                    status = s.statusText,
                }
            end
        end
    end
end

local function loadAll()
    local g = store()
    if not g or type(g.saved) ~= "table" then return end
    for key, saved in pairs(g.saved) do
        local game = MiniGames.games[key]
        if game and type(game.Load) == "function" and type(saved) == "table" and type(saved.data) == "table" then
            local level = saved.level or (game.levels and game.levels[1])
            local ok, loaded = pcall(game.Load, saved.data, level)
            if ok and loaded ~= false then
                state.level[key] = level
                sessions[key] = {
                    accum = tonumber(saved.accum) or 0,
                    started = saved.started,
                    finished = saved.finished,
                    statusText = saved.status,
                }
            end
        end
    end
end

-- The games run in one addon at a time, and which one can change (an addon is installed, removed or updated). So the
-- records are kept the same in the saved data of every addon that ships the games, with a copy of the rankings.
local RECORD_DBS = { "BayzUI_FishingDB", "BayzUI_FlightMapDB" }

local function mergeBest(into, from, field, lowerWins)
    if type(from[field]) ~= "table" then return end
    if type(into[field]) ~= "table" then into[field] = {} end
    local best = into[field]
    for key, value in pairs(from[field]) do
        if type(value) == "number" then
            local cur = best[key]
            if type(cur) ~= "number" or (lowerWins and value < cur) or (not lowerWins and value > cur) then
                best[key] = value
            end
        end
    end
end

local function mergeRecords(into, from)
    mergeBest(into, from, "best", true)
    mergeBest(into, from, "bubbleBest", false)
    local theirs = type(from.rhythm) == "table" and from.rhythm.records
    local rhythm = MiniGames.games.rhythm
    if type(theirs) == "table" and rhythm and rhythm.MergeRecords then
        if type(into.rhythm) ~= "table" then into.rhythm = {} end
        if type(into.rhythm.records) ~= "table" then into.rhythm.records = {} end
        rhythm.MergeRecords(into.rhythm.records, theirs)
    end
end

local function eachOtherStore(fn)
    local g = store()
    if not g then return end
    for _, name in ipairs(RECORD_DBS) do
        local db = rawget(_G, name)
        if type(db) == "table" and db.games ~= g then
            if type(db.games) ~= "table" then db.games = {} end
            pcall(fn, g, db.games)
        end
    end
end

-- At login, when all saved data is there.
local function gatherRecords()
    local g, R = store(), MiniGames.Rankings
    if not g then return end
    for key, value in pairs(g.best) do
        if type(value) ~= "number" then g.best[key] = nil end
    end
    if R and R.Restore then pcall(R.Restore, g.rankings) end
    eachOtherStore(function(mine, other)
        mergeRecords(mine, other)
        if R and R.Restore then R.Restore(other.rankings) end
    end)
end

local function spreadRecords()
    local g, R = store(), MiniGames.Rankings
    if not g then return end
    local ok, copy = false, nil
    if R and R.Snapshot then ok, copy = pcall(R.Snapshot) end
    if ok and copy then g.rankings = copy end
    eachOtherStore(function(mine, other)
        mergeRecords(other, mine)
        if ok and copy then other.rankings = copy end
    end)
end

local saver = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGOUT", "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    pcall(saver.RegisterEvent, saver, event)
end
saver:SetScript("OnEvent", function(_, event)
    if MiniGames.retired then return end
    if event == "PLAYER_LOGOUT" then
        if win then saveAll() end
        spreadRecords()
    elseif event == "PLAYER_LOGIN" then
        -- not earlier: the shared rankings load with a later addon, and until then every record looks missing
        gatherRecords()
        ensureRankingsBound()
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatSuspended = true
        MiniGames.PauseForEvent("combat")
        local game = state.game and MiniGames.games[state.game]
        if game and type(game.OnCombatStart) == "function" then
            pcall(game.OnCombatStart)
        end
        -- Suspend keyboard without clobbering keyCaptureWanted (unless game explicitly released it)
        applyKeyboardCapture(false)
    elseif event == "PLAYER_REGEN_ENABLED" then
        combatSuspended = false
        local game = state.game and MiniGames.games[state.game]
        if game and type(game.OnCombatEnd) == "function" then
            pcall(game.OnCombatEnd)
        end
        if win and win:IsShown() then
            syncKeyboardCapture()
        else
            applyKeyboardCapture(false)
        end
    end
end)
MiniGames.saver = saver

-- Fishing bite / loot auto-pause watcher
local FISHING_SPELLS = {
    [7620] = true, [7731] = true, [7732] = true, [18248] = true,
    [33095] = true, [51294] = true, [88868] = true, [110410] = true,
    [131474] = true, [131476] = true, [131490] = true, [158743] = true,
    [271990] = true, [377895] = true,
}
local fishingCastActive = false
local fishingStopAt = 0
local fishingWatcher = CreateFrame("Frame")
for _, event in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "LOOT_READY" }) do
    pcall(fishingWatcher.RegisterEvent, fishingWatcher, event)
end
fishingWatcher:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if MiniGames.retired then return end
    if event == "UNIT_SPELLCAST_CHANNEL_START" then
        if isSecret(unit) or unit ~= "player" then return end
        if not isSecret(spellID) and FISHING_SPELLS[spellID] then
            fishingCastActive = true
        end
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if isSecret(unit) or unit ~= "player" then return end
        local isFish = (not isSecret(spellID) and FISHING_SPELLS[spellID]) or fishingCastActive
        if isFish then
            fishingCastActive = false
            fishingStopAt = GetTime()
            MiniGames.PauseForEvent("fishing")
        end
    elseif event == "LOOT_READY" then
        local now = GetTime()
        if fishingCastActive or (fishingStopAt > 0 and (now - fishingStopAt) <= 3.5) then
            fishingCastActive = false
            MiniGames.PauseForEvent("fishing")
        end
    end
end)
MiniGames.fishingWatcher = fishingWatcher

local MIN_SCALE, MAX_SCALE = 0.6, 1.6

function MiniGames.SetScale(scale)
    if not win then return end
    scale = max(MIN_SCALE, min(MAX_SCALE, scale or 1))
    local old = win:GetScale()
    local left, top = win:GetLeft(), win:GetTop()
    win:SetScale(scale)
    if left and top then
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / scale, top * old / scale)
    end
end

function MiniGames.SavePlace()
    local g = store()
    if not (g and win) then return end
    local scale = win:GetScale()
    local left, top = win:GetLeft(), win:GetTop()
    g.scale = scale
    if left and top then g.place = { left * scale, top * scale } end
end

function MiniGames.RestorePlace()
    local g = store()
    if not (g and win) then return end
    local scale = max(MIN_SCALE, min(MAX_SCALE, tonumber(g.scale) or 1))
    win:SetScale(scale)
    if type(g.place) == "table" and tonumber(g.place[1]) and tonumber(g.place[2]) then
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", g.place[1] / scale, g.place[2] / scale)
    end
end

function MiniGames.ResetPlace()
    if not win then return end
    win:SetScale(1)
    win:ClearAllPoints()
    win:SetPoint("CENTER", UIParent, "CENTER", 140, 20)
    local g = store()
    if g then
        g.scale = 1
        g.place = nil
    end
end

local function buildCheckbox(parent)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(20, 20)

    cb.ink = cb:CreateTexture(nil, "BACKGROUND", nil, 0)
    cb.ink:SetAllPoints(cb)
    paintColor(cb.ink, COLORS.ink, 1)

    cb.rim = cb:CreateTexture(nil, "BACKGROUND", nil, 1)
    cb.rim:SetPoint("TOPLEFT", cb, "TOPLEFT", 1, -1)
    cb.rim:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -1, 1)

    cb.bg = cb:CreateTexture(nil, "BORDER", nil, 0)
    cb.bg:SetPoint("TOPLEFT", cb, "TOPLEFT", 2, -2)
    cb.bg:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -2, 2)

    cb.tick = cb:CreateTexture(nil, "OVERLAY", nil, 2)
    local look = lookLib()
    local customTick = look and type(look.ControlTexture) == "function" and look.ControlTexture("check") or nil
    cb.customTick = customTick
    if customTick then
        cb.tick:SetTexture(customTick)
        cb.tick:SetPoint("TOPLEFT", cb, "TOPLEFT", 2, -2)
        cb.tick:SetPoint("BOTTOMRIGHT", cb, "BOTTOMRIGHT", -2, 2)
    else
        cb.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        cb.tick:SetPoint("CENTER", cb, "CENTER", 0, 1)
        cb.tick:SetSize(22, 22)
        cb.tick:SetVertexColor(COLORS.ink[1], COLORS.ink[2], COLORS.ink[3], 1)
    end

    local function paintCheck(self)
        local on = self:GetChecked() and true or false
        if on then
            paintColor(self.rim, COLORS.cyan, 1)
            self.bg:SetColorTexture(COLORS.cyan[1] * 0.85, COLORS.cyan[2] * 0.85, COLORS.cyan[3] * 0.85, 1)
            self.tick:Show()
        else
            paintColor(self.rim, self.hover and COLORS.cyan or COLORS.line, 1)
            paintColor(self.bg, COLORS.deep, 1)
            self.tick:Hide()
        end
    end

    local origSetChecked = cb.SetChecked
    function cb:SetChecked(v)
        origSetChecked(self, v and true or false)
        paintCheck(self)
    end

    cb:SetScript("OnEnter", function(self) self.hover = true paintCheck(self) end)
    cb:SetScript("OnLeave", function(self) self.hover = false paintCheck(self) end)
    cb.PaintCheck = paintCheck
    paintCheck(cb)
    return cb
end

local function buildRankSidebar()
    local sidebar = CreateFrame("Frame", nil, win)
    win.rankSidebar = sidebar

    local header = CreateFrame("Frame", nil, sidebar)
    header:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
    header:SetHeight(62)
    MiniGames.Panel(header, "card")
    win.rankHeader = header

    local accentTop = header:CreateTexture(nil, "ARTWORK", nil, 1)
    accentTop:SetPoint("TOPLEFT", header, "TOPLEFT", 2, -2)
    accentTop:SetPoint("TOPRIGHT", header, "TOPRIGHT", -2, -2)
    accentTop:SetHeight(2)
    paintColor(accentTop, COLORS.gold, 0.95)

    local star = header:CreateTexture(nil, "ARTWORK", nil, 2)
    star:SetSize(16, 16)
    star:SetPoint("TOPLEFT", header, "TOPLEFT", 8, -11)
    star:SetTexture(STAR_TEX)

    win.rankSyncBtn = MiniGames.Button(header, 64, 24, T("rankSync"), "blue")
    win.rankSyncBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -6, -7)

    win.rankTitle = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.rankTitle:SetPoint("LEFT", star, "RIGHT", 5, 0)
    win.rankTitle:SetPoint("RIGHT", win.rankSyncBtn, "LEFT", -5, 0)
    win.rankTitle:SetJustifyH("LEFT")
    win.rankTitle:SetWordWrap(false)
    MiniGames.StyleText(win.rankTitle, "heavy", 15)
    win.rankTitle:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    win.rankSyncBtn:SetScript("OnClick", function(self)
        local R = MiniGames.Rankings
        local label = T("rankNoTarget")
        if R and type(R.RequestSync) == "function" then
            local ok, sent, waitSec = pcall(R.RequestSync)
            if ok and sent == true then
                label = T("rankSynced")
            elseif ok and tonumber(waitSec) and waitSec > 0 then
                label = format(T("rankWait"), ceil(waitSec))
            end
        end
        win.rankSyncLock = true
        self:SetLabel(label)
        MiniGames.RefreshRankings()
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(1.6, function()
                if win and win.rankSyncBtn then
                    win.rankSyncLock = false
                    win.rankSyncBtn:SetLabel(T("rankSync"))
                end
            end)
        else
            win.rankSyncLock = false
        end
    end)

    win.rankSub = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.rankSub:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 8, 8)
    win.rankSub:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -8, 8)
    win.rankSub:SetJustifyH("LEFT")
    win.rankSub:SetWordWrap(false)
    MiniGames.StyleText(win.rankSub, "outline", 12)
    win.rankSub:SetTextColor(COLORS.cyan[1], COLORS.cyan[2], COLORS.cyan[3])

    local list = CreateFrame("Frame", nil, sidebar)
    list:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 0, -68)
    list:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
    MiniGames.Panel(list, "card")
    win.rankList = list

    local scroll = CreateFrame("ScrollFrame", nil, list)
    scroll:SetPoint("TOPLEFT", list, "TOPLEFT", 5, -6)
    scroll:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -13, 58)
    win.rankScroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
    content:SetSize(RANK_W - 18, 300)
    if scroll.SetScrollChild then
        pcall(scroll.SetScrollChild, scroll, content)
    end
    win.rankContent = content

    local track = list:CreateTexture(nil, "BACKGROUND", nil, 1)
    track:SetPoint("TOPRIGHT", list, "TOPRIGHT", -4, -6)
    track:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -4, 58)
    track:SetWidth(6)
    paintColor(track, COLORS.deep, 0.85)
    track:Hide()
    win.rankScrollTrack = track

    local thumb = list:CreateTexture(nil, "ARTWORK", nil, 2)
    thumb:SetPoint("TOP", track, "TOP", 0, 0)
    thumb:SetSize(4, 36)
    paintColor(thumb, COLORS.cyan, 0.78)
    thumb:Hide()
    win.rankScrollThumb = thumb

    local skin = skinLib()
    if skin and type(skin.Scroll) == "function" then
        pcall(skin.Scroll, track, thumb)
    end

    local function onRankWheel(_, delta)
        if rankScrollMax <= 0 then return end
        local step = (RANK_ROW_H + RANK_ROW_GAP) * 3
        rankScrollOffset = max(0, min(rankScrollMax, rankScrollOffset - (delta or 0) * step))
        updateRankScrollVisual()
    end
    if list.EnableMouseWheel then pcall(list.EnableMouseWheel, list, true) end
    if scroll.EnableMouseWheel then pcall(scroll.EnableMouseWheel, scroll, true) end
    list:SetScript("OnMouseWheel", onRankWheel)
    scroll:SetScript("OnMouseWheel", onRankWheel)

    win.rankRows = {}
    for i = 1, MAX_RANK_ROWS do
        local row = CreateFrame("Frame", nil, content)
        row:SetHeight(RANK_ROW_H)
        row:EnableMouse(true)

        row.bg = row:CreateTexture(nil, "BACKGROUND", nil, 0)
        row.bg:SetAllPoints(row)
        row.bg:SetColorTexture(0.08, 0.11, 0.15, 0.7)

        row.meBar = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row.meBar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.meBar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.meBar:SetWidth(2)
        paintColor(row.meBar, COLORS.gold, 1)
        row.meBar:Hide()

        row.rank = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.rank:SetPoint("LEFT", row, "LEFT", 4, 0)
        row.rank:SetWidth(28)
        row.rank:SetJustifyH("LEFT")
        MiniGames.StyleText(row.rank, "heavy", 11)

        row.meStar = row:CreateTexture(nil, "ARTWORK", nil, 2)
        row.meStar:SetSize(10, 10)
        row.meStar:SetPoint("LEFT", row.rank, "RIGHT", 1, 0)
        row.meStar:SetTexture(STAR_TEX)
        row.meStar:Hide()

        row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.value:SetPoint("RIGHT", row, "RIGHT", -4, 0)
        row.value:SetJustifyH("RIGHT")
        row.value:SetWordWrap(false)
        MiniGames.StyleText(row.value, "heavy", 11)

        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("LEFT", row.rank, "RIGHT", 3, 0)
        row.name:SetPoint("RIGHT", row.value, "LEFT", -4, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        MiniGames.StyleText(row.name, "outline", 11)

        row:SetScript("OnEnter", function(self)
            if self.entryData then
                self.bg:SetColorTexture(0.16, 0.28, 0.36, 0.92)
                showRankRowTooltip(self)
            end
        end)
        row:SetScript("OnLeave", function(self)
            if self.baseBg then
                self.bg:SetColorTexture(self.baseBg[1], self.baseBg[2], self.baseBg[3], self.baseBg[4])
            end
            local tip = rawget(_G, "GameTooltip")
            if tip then tip:Hide() end
        end)

        row:Hide()
        win.rankRows[i] = row
    end

    win.rankEmpty = list:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.rankEmpty:SetPoint("CENTER", list, "CENTER", 0, 24)
    win.rankEmpty:SetWidth(RANK_W - 24)
    win.rankEmpty:SetJustifyH("CENTER")
    MiniGames.StyleText(win.rankEmpty, "outline", 12)
    win.rankEmpty:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3])
    win.rankEmpty:Hide()

    local footer = CreateFrame("Frame", nil, list)
    footer:SetPoint("BOTTOMLEFT", list, "BOTTOMLEFT", 3, 3)
    footer:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -3, 3)
    footer:SetHeight(52)
    local footerBg = footer:CreateTexture(nil, "BACKGROUND", nil, 0)
    footerBg:SetAllPoints(footer)
    paintColor(footerBg, COLORS.night, 0.92)
    local footerDiv = footer:CreateTexture(nil, "ARTWORK", nil, 1)
    footerDiv:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
    footerDiv:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
    footerDiv:SetHeight(1)
    paintColor(footerDiv, COLORS.line, 0.9)

    win.rankMyText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.rankMyText:SetPoint("TOPLEFT", footer, "TOPLEFT", 6, -9)
    win.rankMyText:SetPoint("TOPRIGHT", footer, "TOPRIGHT", -6, -9)
    win.rankMyText:SetJustifyH("LEFT")
    win.rankMyText:SetWordWrap(false)
    MiniGames.StyleText(win.rankMyText, "outline", 12)

    win.rankHintText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.rankHintText:SetPoint("BOTTOMLEFT", footer, "BOTTOMLEFT", 6, 8)
    win.rankHintText:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", -6, 8)
    win.rankHintText:SetJustifyH("LEFT")
    win.rankHintText:SetWordWrap(false)
    MiniGames.StyleText(win.rankHintText, "outline", 11)
    win.rankHintText:SetTextColor(COLORS.gray[1], COLORS.gray[2], COLORS.gray[3])
end

local function buildClearPopup()
    local holder = win.areaHolder
    local cp = CreateFrame("Frame", nil, holder)
    cp:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, -2)
    cp:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -2, 2)
    cp:SetFrameLevel(holder:GetFrameLevel() + 60)
    cp:EnableMouse(true)
    cp:Hide()
    win.clearPopup = cp

    local scrim = cp:CreateTexture(nil, "BACKGROUND", nil, -2)
    scrim:SetAllPoints(cp)
    scrim:SetColorTexture(0.03, 0.05, 0.08, 0.72)

    local ambientGlow = cp:CreateTexture(nil, "BACKGROUND", nil, -1)
    ambientGlow:SetSize(384, 326)
    ambientGlow:SetPoint("CENTER", cp, "CENTER", 0, 2)
    ambientGlow:SetTexture(MiniGames.mediaPath .. "HitGlow")
    if ambientGlow.SetBlendMode then ambientGlow:SetBlendMode("ADD") end
    if ambientGlow.SetVertexColor then ambientGlow:SetVertexColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.22) end
    cp.ambientGlow = ambientGlow

    local card = CreateFrame("Frame", nil, cp)
    card:SetSize(356, 308)
    card:SetPoint("CENTER", cp, "CENTER", 0, 2)
    card:SetFrameLevel(cp:GetFrameLevel() + 2)
    MiniGames.Panel(card, "card")
    cp.card = card

    local cardBg = card:CreateTexture(nil, "BACKGROUND", nil, -4)
    cardBg:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2)
    cardBg:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -2, 2)
    paintColor(cardBg, COLORS.night, 0.96)

    local rimT = card:CreateTexture(nil, "ARTWORK", nil, 4)
    rimT:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
    rimT:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
    rimT:SetHeight(1)
    local rimB = card:CreateTexture(nil, "ARTWORK", nil, 4)
    rimB:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 0)
    rimB:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 0)
    rimB:SetHeight(1)
    local rimL = card:CreateTexture(nil, "ARTWORK", nil, 4)
    rimL:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -1)
    rimL:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 0, 1)
    rimL:SetWidth(1)
    local rimR = card:CreateTexture(nil, "ARTWORK", nil, 4)
    rimR:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -1)
    rimR:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, 1)
    rimR:SetWidth(1)
    cp.rimBars = { rimT, rimB, rimL, rimR }

    local topStripe = card:CreateTexture(nil, "ARTWORK", nil, 5)
    topStripe:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2)
    topStripe:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -2)
    topStripe:SetHeight(3)
    paintColor(topStripe, COLORS.gold, 1)
    cp.topStripe = topStripe

    local headerBand = card:CreateTexture(nil, "BORDER", nil, 0)
    headerBand:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -5)
    headerBand:SetPoint("TOPRIGHT", card, "TOPRIGHT", -2, -5)
    headerBand:SetHeight(116)
    headerBand:SetColorTexture(0.08, 0.19, 0.15, 0.54)
    cp.headerBand = headerBand

    local headerDiv = card:CreateTexture(nil, "ARTWORK", nil, 2)
    headerDiv:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -121)
    headerDiv:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -121)
    headerDiv:SetHeight(1)
    paintColor(headerDiv, COLORS.gold, 0.36)
    cp.headerDiv = headerDiv

    local iconGlow = card:CreateTexture(nil, "ARTWORK", nil, 1)
    iconGlow:SetSize(54, 54)
    iconGlow:SetPoint("TOP", card, "TOP", 0, 3)
    iconGlow:SetTexture(MiniGames.mediaPath .. "HitGlow")
    if iconGlow.SetBlendMode then iconGlow:SetBlendMode("ADD") end
    if iconGlow.SetVertexColor then iconGlow:SetVertexColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.48) end
    cp.iconGlow = iconGlow

    local iconRing = card:CreateTexture(nil, "ARTWORK", nil, 2)
    iconRing:SetSize(36, 36)
    iconRing:SetPoint("CENTER", iconGlow, "CENTER", 0, 0)
    iconRing:SetTexture(MiniGames.mediaPath .. "HitRing")
    if iconRing.SetBlendMode then iconRing:SetBlendMode("ADD") end
    if iconRing.SetVertexColor then iconRing:SetVertexColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3], 0.58) end
    cp.iconRing = iconRing

    local icon = card:CreateTexture(nil, "OVERLAY", nil, 2)
    icon:SetSize(24, 24)
    icon:SetPoint("CENTER", iconGlow, "CENTER", 0, 0)
    icon:SetTexture(STAR_TEX)
    cp.icon = icon

    local titleFS = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleFS:SetPoint("TOP", card, "TOP", 0, -42)
    titleFS:SetWidth(332)
    titleFS:SetJustifyH("CENTER")
    titleFS:SetWordWrap(false)
    MiniGames.StyleText(titleFS, "heavy", 22)
    cp.titleFS = titleFS

    local subFS = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    subFS:SetPoint("TOP", titleFS, "BOTTOM", 0, -4)
    subFS:SetWidth(332)
    subFS:SetJustifyH("CENTER")
    subFS:SetWordWrap(false)
    MiniGames.StyleText(subFS, "outline", 12)
    cp.subFS = subFS

    local badge = CreateFrame("Frame", nil, card)
    badge:SetSize(184, 22)
    badge:SetPoint("TOP", subFS, "BOTTOM", 0, -7)
    local badgeRim = badge:CreateTexture(nil, "BACKGROUND", nil, 0)
    badgeRim:SetAllPoints(badge)
    paintColor(badgeRim, COLORS.gold, 0.96)
    local badgeBg = badge:CreateTexture(nil, "BORDER", nil, 0)
    badgeBg:SetPoint("TOPLEFT", badge, "TOPLEFT", 1, -1)
    badgeBg:SetPoint("BOTTOMRIGHT", badge, "BOTTOMRIGHT", -1, 1)
    badgeBg:SetColorTexture(0.25, 0.19, 0.05, 0.96)
    local badgeSheen = badge:CreateTexture(nil, "BORDER", nil, 1)
    badgeSheen:SetPoint("TOPLEFT", badge, "TOPLEFT", 1, -1)
    badgeSheen:SetPoint("TOPRIGHT", badge, "TOPRIGHT", -1, -1)
    badgeSheen:SetHeight(10)
    badgeSheen:SetColorTexture(1.00, 0.92, 0.55, 0.16)
    local badgeText = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    badgeText:SetPoint("CENTER", badge, "CENTER", 0, 0)
    badgeText:SetWordWrap(false)
    MiniGames.StyleText(badgeText, "heavy", 12)
    badge:Hide()
    cp.badge = badge
    cp.badgeRim = badgeRim
    cp.badgeBg = badgeBg
    cp.badgeText = badgeText

    local statsBox = CreateFrame("Frame", nil, card)
    statsBox:SetSize(328, 90)
    statsBox:SetPoint("TOP", card, "TOP", 0, -129)
    local sbRim = statsBox:CreateTexture(nil, "BACKGROUND", nil, 0)
    sbRim:SetAllPoints(statsBox)
    paintColor(sbRim, COLORS.line, 0.85)
    local sbInk = statsBox:CreateTexture(nil, "BACKGROUND", nil, 1)
    sbInk:SetPoint("TOPLEFT", statsBox, "TOPLEFT", 1, -1)
    sbInk:SetPoint("BOTTOMRIGHT", statsBox, "BOTTOMRIGHT", -1, 1)
    paintColor(sbInk, COLORS.ink, 1)
    local sbBg = statsBox:CreateTexture(nil, "BORDER", nil, 0)
    sbBg:SetPoint("TOPLEFT", statsBox, "TOPLEFT", 2, -2)
    sbBg:SetPoint("BOTTOMRIGHT", statsBox, "BOTTOMRIGHT", -2, 2)
    paintColor(sbBg, COLORS.deep, 0.94)
    cp.statsBox = statsBox

    local function makeStatRow(yOff, valSize)
        local lbl = statsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", statsBox, "TOPLEFT", 12, yOff)
        lbl:SetWidth(110)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        lbl:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3], 1)
        MiniGames.StyleText(lbl, "outline", 12)

        local val = statsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        val:SetPoint("TOPRIGHT", statsBox, "TOPRIGHT", -12, yOff + 1)
        val:SetWidth(202)
        val:SetJustifyH("RIGHT")
        val:SetWordWrap(false)
        MiniGames.StyleText(val, "heavy", valSize or 13)
        return lbl, val
    end

    cp.metricLbl, cp.metricVal = makeStatRow(-9, 15)
    local div1 = statsBox:CreateTexture(nil, "ARTWORK", nil, 1)
    div1:SetPoint("TOPLEFT", statsBox, "TOPLEFT", 10, -32)
    div1:SetPoint("TOPRIGHT", statsBox, "TOPRIGHT", -10, -32)
    div1:SetHeight(1)
    paintColor(div1, COLORS.line, 0.32)

    cp.bestLbl, cp.bestVal = makeStatRow(-38, 13)
    local div2 = statsBox:CreateTexture(nil, "ARTWORK", nil, 1)
    div2:SetPoint("TOPLEFT", statsBox, "TOPLEFT", 10, -60)
    div2:SetPoint("TOPRIGHT", statsBox, "TOPRIGHT", -10, -60)
    div2:SetHeight(1)
    paintColor(div2, COLORS.line, 0.32)

    cp.rankLbl, cp.rankVal = makeStatRow(-66, 13)

    function cp:RefreshRank(boardKey)
        if self.staticRank then return end
        local bk = boardKey or self.rankBoard
        if boardKey and self.rankBoard and boardKey ~= self.rankBoard then return end
        local R = MiniGames.Rankings
        local myRank, total = nil, 0
        if R and type(R.GetMyRank) == "function" and bk then
            local ok, r, tot = pcall(R.GetMyRank, bk)
            if ok then
                if type(r) == "table" then
                    myRank = tonumber(r.rank)
                    total = tonumber(r.total or r.count) or 0
                else
                    myRank = tonumber(r)
                    total = tonumber(tot) or 0
                end
            end
        end
        if myRank and myRank >= 1 then
            self.rankVal:SetText(format(T("clearRankFmt"), myRank, max(myRank, total)))
            local rc = (myRank == 1) and COLORS.gold or COLORS.cyan
            self.rankVal:SetTextColor(rc[1], rc[2], rc[3], 1)
        else
            self.rankVal:SetText(T("clearUnranked"))
            self.rankVal:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3], 1)
        end
        fitPopupText(self.rankVal, 200, 13, 10, "heavy")
    end

    local primaryBtn = MiniGames.Button(card, 160, 30, T("clearNewGame"), "green")
    MiniGames.StyleText(primaryBtn.label, "heavy", 13)
    primaryBtn:SetPoint("TOPLEFT", statsBox, "BOTTOMLEFT", 0, -12)
    primaryBtn:SetScript("OnClick", function()
        local opts = cp.opts
        local fn = opts and opts.onPrimary
        MiniGames.HideClearPopup()
        if type(fn) == "function" then
            pcall(fn)
        else
            newGame(false)
        end
    end)
    cp.primaryBtn = primaryBtn

    local nextBtn = MiniGames.Button(card, 160, 30, T("clearNextDiff"), "gold")
    MiniGames.StyleText(nextBtn.label, "heavy", 13)
    nextBtn:SetPoint("TOPRIGHT", statsBox, "BOTTOMRIGHT", 0, -12)
    nextBtn:SetScript("OnClick", function()
        local opts = cp.opts
        local secFn = opts and opts.onSecondary
        local nextLv = cp.nextLevelTarget
        local afterNext = opts and opts.afterNextDiff
        MiniGames.HideClearPopup()
        if type(secFn) == "function" then
            pcall(secFn)
        elseif nextLv then
            selectLevel(nextLv)
            if type(afterNext) == "function" then
                pcall(afterNext, nextLv)
            end
        end
    end)
    nextBtn:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip and cp.nextTipText and cp.nextTipText ~= "" then
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(cp.nextTipText, 1, 0.85, 0.23)
            tip:Show()
        end
    end)
    nextBtn:HookScript("OnLeave", function()
        local tip = rawget(_G, "GameTooltip")
        if tip then tip:Hide() end
    end)
    cp.nextBtn = nextBtn

    local dismissBtn = MiniGames.Button(card, 328, 26, T("clearViewBoard"), "steel")
    MiniGames.StyleText(dismissBtn.label, "outline", 12)
    dismissBtn:SetPoint("TOP", statsBox, "BOTTOM", 0, -48)
    dismissBtn:SetScript("OnClick", function()
        local opts = cp.opts
        local fn = opts and opts.onDismiss
        MiniGames.HideClearPopup()
        if type(fn) == "function" then
            pcall(fn)
        end
    end)
    cp.dismissBtn = dismissBtn

    cp:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
        if clearPopupKeyActive then
            clearPopupKeyActive = false
            syncKeyboardCapture()
        end
    end)
end

local function build()
    win = CreateFrame("Frame", WINDOW_NAME, UIParent)
    MiniGames.window = win
    local initW = PAD + AREA_W + RANK_GAP + RANK_W + PAD
    local initH = TOP_CHROME_H + AREA_H + BOTTOM_CHROME_H
    currentWinW, currentWinH = initW, initH
    win:SetSize(initW, initH)
    win:SetPoint("CENTER", UIParent, "CENTER", 140, 20)
    MiniGames.RestorePlace()
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    MiniGames.Panel(win, "window")

    local specialFrames = rawget(_G, "UISpecialFrames")
    if type(specialFrames) == "table" then tinsert(specialFrames, WINDOW_NAME) end

    local top = CreateFrame("Frame", nil, win)
    top:SetPoint("TOPLEFT", win, "TOPLEFT", 2, -2)
    top:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)
    top:SetHeight(HEADER_H)
    MiniGames.Panel(top, "band")
    top:EnableMouse(true)
    top:RegisterForDrag("LeftButton")
    top:SetScript("OnDragStart", function() win:StartMoving() end)
    top:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        MiniGames.SavePlace()
    end)

    local accentLeft = top:CreateTexture(nil, "ARTWORK", nil, 1)
    accentLeft:SetPoint("TOPLEFT", top, "TOPLEFT", 1, -1)
    accentLeft:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", 1, 1)
    accentLeft:SetWidth(3)
    paintColor(accentLeft, COLORS.cyan, 1)

    local line = top:CreateTexture(nil, "ARTWORK", nil, 2)
    paintColor(line, COLORS.cyan, 1)
    line:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", 0, 0)
    line:SetHeight(2)

    local pauseFlash = CreateFrame("Frame", nil, top)
    pauseFlash:SetAllPoints(top)
    local pfTex = pauseFlash:CreateTexture(nil, "OVERLAY", nil, 4)
    pfTex:SetAllPoints(pauseFlash)
    paintColor(pfTex, COLORS.gold, 0.26)
    pauseFlash:Hide()
    win.pauseFlash = pauseFlash

    local iconFrame = top:CreateTexture(nil, "ARTWORK", nil, 0)
    iconFrame:SetSize(36, 36)
    iconFrame:SetPoint("LEFT", top, "LEFT", 13, 0)
    paintColor(iconFrame, COLORS.ink, 1)

    local icon = top:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetSize(34, 34)
    icon:SetPoint("CENTER", iconFrame, "CENTER", 0, 0)
    icon:SetTexture(MiniGames.icon)

    win.title = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    win.title:SetPoint("TOPLEFT", iconFrame, "TOPRIGHT", 10, 3)
    win.title:SetJustifyH("LEFT")
    win.title:SetWordWrap(false)
    MiniGames.StyleText(win.title, "heavy", 18)
    win.title:SetTextColor(COLORS.cyan[1], COLORS.cyan[2], COLORS.cyan[3])

    win.sub = top:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -4)
    win.sub:SetJustifyH("LEFT")
    win.sub:SetWordWrap(false)
    MiniGames.StyleText(win.sub, "outline", 12)
    win.sub:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3])

    local close = MiniGames.Button(top, 28, 26, "X", "red")
    close:SetPoint("RIGHT", top, "RIGHT", -10, 0)
    close:SetScript("OnClick", function() win:Hide() end)

    win.rankToggle = MiniGames.Button(top, 82, 26, T("rankings"), "blue")
    win.rankToggle:SetPoint("RIGHT", close, "LEFT", -6, 0)
    win.rankToggle:SetScript("OnClick", function()
        local g = store()
        local nextOpen = not ((g and g.rankOpen ~= false) or (not g and true))
        if g then g.rankOpen = nextOpen end
        layoutWindow()
        if nextOpen then MiniGames.RefreshRankings() end
    end)

    win.muteBtn = MiniGames.Button(top, 60, 26, T("muteOff"), "steel")
    win.muteBtn:SetPoint("RIGHT", win.rankToggle, "LEFT", -6, 0)
    win.muteBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    win.muteBtn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            MiniGames.SetSFXChannel(MiniGames.GetSFXChannel() == "SFX" and "Master" or "SFX")
        else
            MiniGames.SetMuted(not MiniGames.IsMuted())
        end
        local tip = rawget(_G, "GameTooltip")
        if tip and tip.IsOwned and tip:IsOwned(win.muteBtn) then
            tip:SetText(T(MiniGames.IsMuted() and "muteOn" or "muteOff") .. " (" .. MiniGames.GetSFXChannel() .. ")", 1, 0.85, 0.23)
            tip:AddLine(format(T("muteTip"), MiniGames.GetSFXChannel()), 0.85, 0.90, 0.94, true)
            tip:Show()
        end
    end)
    win.muteBtn:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip then
            tip:SetOwner(self, "ANCHOR_BOTTOM")
            tip:SetText(T(MiniGames.IsMuted() and "muteOn" or "muteOff") .. " (" .. MiniGames.GetSFXChannel() .. ")", 1, 0.85, 0.23)
            tip:AddLine(format(T("muteTip"), MiniGames.GetSFXChannel()), 0.85, 0.90, 0.94, true)
            tip:Show()
        end
    end)
    win.muteBtn:HookScript("OnLeave", function()
        local tip = rawget(_G, "GameTooltip")
        if tip then tip:Hide() end
    end)
    refreshMuteButton()

    win.tabs = {}
    for i, key in ipairs(MiniGames.order) do
        local tabTone = (key == "rhythm") and "gold" or ((key == "bubble") and "teal" or "cyan")
        local tab = MiniGames.Button(win, 64, 30, "", tabTone)
        tab.isTab = true
        tab.key = key
        tab:SetScript("OnClick", function(self) selectGame(self.key) end)
        tab:HookScript("OnEnter", function(self)
            local tip = rawget(_G, "GameTooltip")
            if tip then
                tip:SetOwner(self, "ANCHOR_TOP")
                tip:SetText(T(self.key), 1, 1, 1)
                tip:Show()
            end
        end)
        tab:HookScript("OnLeave", function()
            local tip = rawget(_G, "GameTooltip")
            if tip then tip:Hide() end
        end)
        win.tabs[i] = tab
    end

    win.levelChips = {}
    local chipCount = 3
    for _, key in ipairs(MiniGames.order) do
        local gdef = MiniGames.games[key]
        if gdef and type(gdef.levels) == "table" then
            chipCount = max(chipCount, #gdef.levels)
        end
    end
    for i = 1, chipCount do
        local chip = MiniGames.Button(win, 68, 26, "", "blue")
        chip:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + (i - 1) * 72, -104)
        chip:SetScript("OnClick", function(self)
            selectLevel(self.level)
        end)
        win.levelChips[i] = chip
    end

    local areaHolder = CreateFrame("Frame", nil, win)
    areaHolder:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -TOP_CHROME_H)
    areaHolder:SetSize(AREA_W, AREA_H)
    MiniGames.Panel(areaHolder, "input")
    win.areaHolder = areaHolder

    win.newBtn = MiniGames.Button(win, 72, 26, "", "blue")
    win.newBtn:SetPoint("BOTTOMRIGHT", areaHolder, "TOPRIGHT", 0, 6)
    win.newBtn:SetScript("OnClick", function() newGame(false) end)

    win.dailyBtn = MiniGames.Button(win, 54, 26, T("daily"), "gold")
    win.dailyBtn:SetPoint("RIGHT", win.newBtn, "LEFT", -4, 0)
    win.dailyBtn:SetScript("OnClick", function() newGame(true) end)
    win.dailyBtn:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip then
            tip:SetOwner(self, "ANCHOR_TOP")
            tip:SetText(T("daily") .. " (" .. MiniGames.DailyDateKey() .. ")", 1, 0.85, 0.23)
            tip:AddLine(format(T("dailyTip"), MiniGames.DailyDateKey()), 0.85, 0.90, 0.94, true)
            tip:Show()
        end
    end)
    win.dailyBtn:HookScript("OnLeave", function()
        local tip = rawget(_G, "GameTooltip")
        if tip then tip:Hide() end
    end)
    win.dailyBtn:Hide()

    win.extra = MiniGames.Button(win, 104, 26, "", "green")
    win.extra:SetPoint("RIGHT", win.dailyBtn, "LEFT", -4, 0)
    win.extra:HookScript("OnShow", layoutTopControls)
    win.extra:HookScript("OnHide", layoutTopControls)
    win.extra:Hide()

    for _, key in ipairs(MiniGames.order) do
        local game = MiniGames.games[key]
        local gw = game.wide and WIDE_W or AREA_W
        local gh = game.wide and WIDE_H or AREA_H
        local area = CreateFrame("Frame", nil, areaHolder)
        area:SetPoint("TOPLEFT", areaHolder, "TOPLEFT", 4, -4)
        area:SetSize(gw - 8, gh - 8)
        area:Hide()
        game.area = area
        if type(game.Build) == "function" then
            game.Build(area)
        end
    end

    buildClearPopup()
    buildRankSidebar()

    win.best = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.best:SetPoint("TOPRIGHT", areaHolder, "BOTTOMRIGHT", -2, -8)
    win.best:SetWidth(178)
    win.best:SetJustifyH("RIGHT")
    win.best:SetWordWrap(false)
    MiniGames.StyleText(win.best, "heavy", 12)
    win.best:SetTextColor(COLORS.gold[1], COLORS.gold[2], COLORS.gold[3])

    win.status = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.status:SetPoint("TOPLEFT", areaHolder, "BOTTOMLEFT", 2, -8)
    win.status:SetPoint("TOPRIGHT", win.best, "TOPLEFT", -8, 0)
    win.status:SetJustifyH("LEFT")
    win.status:SetWordWrap(false)
    MiniGames.StyleText(win.status, "heavy", 13)

    win.hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.hint:SetPoint("TOPLEFT", areaHolder, "BOTTOMLEFT", 2, -28)
    win.hint:SetWidth(AREA_W - 4)
    win.hint:SetJustifyH("LEFT")
    if win.hint.SetJustifyV then pcall(win.hint.SetJustifyV, win.hint, "TOP") end
    if win.hint.SetMaxLines then pcall(win.hint.SetMaxLines, win.hint, 2) end
    MiniGames.StyleText(win.hint, "outline", 11)
    win.hint:SetTextColor(COLORS.textMuted[1], COLORS.textMuted[2], COLORS.textMuted[3])

    win.auto = buildCheckbox(win)
    win.auto:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PAD, 10)
    if win.auto.SetHitRectInsets then win.auto:SetHitRectInsets(0, -210, -3, -3) end
    win.autoText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.autoText:SetPoint("LEFT", win.auto, "RIGHT", 7, 0)
    win.autoText:SetJustifyH("LEFT")
    win.autoText:SetWordWrap(false)
    MiniGames.StyleText(win.autoText, "outline", 12)
    win.autoText:SetTextColor(COLORS.textBody[1], COLORS.textBody[2], COLORS.textBody[3])
    win.auto:SetScript("OnClick", function(self)
        local g = store()
        if g then g.autoOpen = self:GetChecked() and true or false end
        if self.PaintCheck then self:PaintCheck() end
    end)

    win.resetPlaceBtn = MiniGames.Button(win, 88, 22, T("resetPlace"), "steel")
    win.resetPlaceBtn:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -24, 9)
    win.resetPlaceBtn:SetScript("OnClick", function()
        MiniGames.ResetPlace()
    end)

    pcall(win.SetScript, win, "OnKeyDown", function(_, key)
        if inCombat() then return end
        if key == "ESCAPE" and MiniGames.IsClearPopupShown() then
            if win.SetPropagateKeyboardInput then
                pcall(win.SetPropagateKeyboardInput, win, false)
            end
            inEscapeConsume = true
            pcall(MiniGames.HideClearPopup)
            inEscapeConsume = false
            return
        end
        local game = state.game and MiniGames.games[state.game]
        if isGameKey(key, game) then
            passedKeys[key] = true
            if game and type(game.OnPassedKey) == "function" then pcall(game.OnPassedKey, key) end
            if win.SetPropagateKeyboardInput then
                pcall(win.SetPropagateKeyboardInput, win, true)
            end
            return
        end
        passedKeys[key] = nil
        if game and type(game.OnKeyDown) == "function" then
            local ok, handled = pcall(game.OnKeyDown, key)
            if ok and handled then
                if win.SetPropagateKeyboardInput and not inCombat() then
                    pcall(win.SetPropagateKeyboardInput, win, false)
                end
                return
            end
        end
        if key == "ESCAPE" and not inCombat() then
            if win.SetPropagateKeyboardInput then
                pcall(win.SetPropagateKeyboardInput, win, false)
            end
            inEscapeConsume = true
            pcall(win.Hide, win)
            inEscapeConsume = false
            return
        end
        if win.SetPropagateKeyboardInput and not inCombat() then
            pcall(win.SetPropagateKeyboardInput, win, not gameTakesKeys())
        end
    end)
    pcall(win.SetScript, win, "OnKeyUp", function(_, key)
        if key ~= nil and passedKeys[key] then
            passedKeys[key] = nil
            if win.SetPropagateKeyboardInput and not inCombat() then
                pcall(win.SetPropagateKeyboardInput, win, true)
            end
            return
        end
        local game = state.game and MiniGames.games[state.game]
        if game and type(game.OnKeyUp) == "function" then
            pcall(game.OnKeyUp, key)
        end
    end)
    pcall(win.SetScript, win, "OnGamePadButtonDown", function(_, btn)
        if inCombat() then return end
        if MiniGames.IsClearPopupShown() and type(btn) == "string" then
            local u = btn:upper()
            if u == "PAD1" and win.clearPopup and win.clearPopup.primaryBtn then
                local click = win.clearPopup.primaryBtn:GetScript("OnClick")
                if type(click) == "function" then pcall(click, win.clearPopup.primaryBtn, "LeftButton") end
                return
            elseif u == "PAD2" then
                MiniGames.HideClearPopup()
                return
            end
        end
        local game = state.game and MiniGames.games[state.game]
        local fn = game and (game.OnGamePadButtonDown or game.OnGamePadDown)
        if type(fn) == "function" then
            local ok, handled = pcall(fn, btn)
            if ok and handled then return end
        end
    end)
    pcall(win.SetScript, win, "OnGamePadButtonUp", function(_, btn)
        local game = state.game and MiniGames.games[state.game]
        local fn = game and (game.OnGamePadButtonUp or game.OnGamePadUp)
        if type(fn) == "function" then
            pcall(fn, btn)
        end
    end)

    local tick = 0
    win:SetScript("OnUpdate", function(_, elapsed)
        tick = tick + (elapsed or 0)
        if tick < 0.25 then return end
        tick = 0
        local game = MiniGames.games[state.game]
        if game and type(game.Status) == "function" and not MiniGames.IsFinished() then
            local ok, st = pcall(game.Status)
            if ok then MiniGames.SetStatus(st) end
        end
    end)

    win:SetScript("OnShow", function()
        win.title:SetText(T("title"))
        win.sub:SetText(T("sub"))
        win.newBtn:SetLabel(T("new"))
        win.dailyBtn:SetLabel(T("daily"))
        win.autoText:SetText(T("autoOpen"))
        win.resetPlaceBtn:SetLabel(T("resetPlace"))
        refreshMuteButton()
        local g = store()
        win.auto:SetChecked(not g or g.autoOpen ~= false)
        for _, tab in ipairs(win.tabs) do tab:SetLabel(tabLabel(tab.key)) end

        ensureRankingsBound()
        if not state.game then
            loadAll()
            selectGame((g and g.lastGame and MiniGames.games[g.lastGame] and g.lastGame) or MiniGames.order[1])
        else
            resume()
            layoutWindow()
            local activeGame = MiniGames.games[state.game]
            if activeGame and type(activeGame.OnShow) == "function" then
                pcall(activeGame.OnShow, win)
            end
            showInfo()
            MiniGames.RefreshRankings()
        end

        local R = MiniGames.Rankings
        local now = GetTime()
        if R and type(R.RequestSync) == "function" and (now - lastAutoSync) >= 30 then
            lastAutoSync = now
            pcall(R.RequestSync)
        end
    end)

    win.__bzHasResizeGrip = true
    local grip = CreateFrame("Button", nil, win)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(win:GetFrameLevel() + 20)
    grip:RegisterForClicks("RightButtonUp")
    if type(ns) == "table" and ns.GamePad and ns.GamePad.StyleResizeGrip then
        ns.GamePad.StyleResizeGrip(grip, win, -2, 2)
    else
        for idx = 1, 3 do
            local bar = grip:CreateTexture(nil, "ARTWORK")
            bar:SetSize(idx * 3 + 1, 2)
            bar:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -2, 2 + (3 - idx) * 4)
            paintColor(bar, COLORS.line, 0.9)
        end
    end
    grip:HookScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if tip then
            tip:SetOwner(self, "ANCHOR_RIGHT")
            tip:SetText(T("resizeTip"), 1, 1, 1, 1, true)
            tip:Show()
        end
    end)
    grip:HookScript("OnLeave", function()
        local tip = rawget(_G, "GameTooltip")
        if tip then tip:Hide() end
    end)
    grip:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            MiniGames.SetScale(1)
            MiniGames.SavePlace()
        end
    end)
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local oldScale = win:GetScale()
        local left = (win:GetLeft() or 0) * oldScale
        local top = (win:GetTop() or 0) * oldScale
        local uiScale = UIParent:GetEffectiveScale()
        local baseW, baseH = currentWinW, currentWinH
        local denom = baseW * baseW + baseH * baseH
        self:SetScript("OnUpdate", function()
            local getCursor = rawget(_G, "GetCursorPosition")
            if type(getCursor) ~= "function" then return end
            local cx, cy = getCursor()
            cx, cy = cx / uiScale, cy / uiScale
            local dx, dy = cx - left, top - cy
            local nextScale = (dx * baseW + dy * baseH) / denom
            MiniGames.SetScale(nextScale)
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        MiniGames.SavePlace()
    end)
    grip:SetScript("OnHide", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(_, delta)
        local isCtrl = rawget(_G, "IsControlKeyDown")
        if not (type(isCtrl) == "function" and isCtrl()) then return end
        MiniGames.SetScale(win:GetScale() + delta * 0.05)
        MiniGames.SavePlace()
    end)

    win:SetScript("OnHide", function()
        MiniGames.HideClearPopup()
        MiniGames.SetKeyboardCapture(false)
        if win.pauseFlash then
            win.pauseFlash:Hide()
            win.pauseFlash:SetScript("OnUpdate", nil)
        end
        local activeGame = state.game and MiniGames.games[state.game]
        if activeGame and type(activeGame.OnHide) == "function" then
            pcall(activeGame.OnHide)
        end
        saveAll()
        MiniGames.autoOpened = false
    end)

    layoutWindow()
    win:Hide()
end

function MiniGames.Open()
    if not win then build() end
    win:Show()
    win:Raise()
end

function MiniGames.Toggle()
    if win and win:IsShown() then win:Hide() else MiniGames.Open() end
end

local function addonHide()
    if not (win and win:IsShown()) then return end
    MiniGames.addonHiding = true
    pcall(win.Hide, win)
    MiniGames.addonHiding = false
end

function MiniGames.Close()
    addonHide()
end

function MiniGames.ExtraButton() return win and win.extra end

local watcher = CreateFrame("Frame")
MiniGames.watcher = watcher
local wasOnTaxi, elapsedWatch, watchLeft = false, 0, 0
local WATCH_STEP, WATCH_TIME = 0.25, 6

local function checkTaxi()
    local onTaxiFn = rawget(_G, "UnitOnTaxi")
    local onTaxi = type(onTaxiFn) == "function" and onTaxiFn("player") and true or false
    if onTaxi == wasOnTaxi then return false end
    if onTaxi then
        local g = store()
        if g and g.autoOpen ~= false and not (win and win:IsShown()) then
            MiniGames.Open()
            MiniGames.autoOpened = true
        end
    else
        MiniGames.autoOpened = false
        if win and win:IsShown() and not MiniGames.IsPlaying() then addonHide() end
    end
    wasOnTaxi = onTaxi
    return true
end

local function watchUpdate(self, elapsed)
    elapsedWatch = elapsedWatch + (elapsed or 0)
    if elapsedWatch < WATCH_STEP then return end
    watchLeft = watchLeft - elapsedWatch
    elapsedWatch = 0
    if checkTaxi() or watchLeft <= 0 then self:SetScript("OnUpdate", nil) end
end

local function startWatch()
    if checkTaxi() then return end
    elapsedWatch, watchLeft = 0, WATCH_TIME
    watcher:SetScript("OnUpdate", watchUpdate)
end

for _, event in ipairs({ "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "TAXIMAP_CLOSED",
    "PLAYER_ENTERING_WORLD" }) do
    pcall(watcher.RegisterEvent, watcher, event)
end
watcher:SetScript("OnEvent", startWatch)

local function stopFrame(frame)
    if type(frame) == "table" then
        if frame.UnregisterAllEvents then pcall(frame.UnregisterAllEvents, frame) end
        if frame.SetScript then
            pcall(frame.SetScript, frame, "OnEvent", nil)
            pcall(frame.SetScript, frame, "OnUpdate", nil)
        end
    end
end

local function retire(old)
    if type(old) ~= "table" or old == MiniGames then return end
    for _, key in ipairs({ "watcher", "saver", "rankingsFrame", "fishingWatcher" }) do
        stopFrame(old[key])
    end
    if type(old.games) == "table" then
        for _, g in pairs(old.games) do
            if type(g) == "table" then
                stopFrame(g.combatWatcher)
                stopFrame(g.maker)
                if type(g.OnRetire) == "function" then
                    pcall(g.OnRetire)
                end
            end
        end
    end

    local oldWin = old.window or rawget(_G, "BayzUIFlightMapGames")
    if type(oldWin) == "table" and oldWin ~= win and oldWin.Hide then pcall(oldWin.Hide, oldWin) end

    old.Open = function() return MiniGames.Open() end
    old.Toggle = function() return MiniGames.Toggle() end
    old.Close = function() return MiniGames.Close() end
    old.retired = true
end
retire(previous)

SLASH_BAYZUIFLIGHTGAMES1 = "/bzgames"
SLASH_BAYZUIFLIGHTGAMES2 = "/미니게임"
local slashList = rawget(_G, "SlashCmdList")
if type(slashList) == "table" then
    slashList.BAYZUIFLIGHTGAMES = function() MiniGames.Toggle() end
end
