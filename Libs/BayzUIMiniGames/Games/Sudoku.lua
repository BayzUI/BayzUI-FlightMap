local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames

if not MG or MG.owner ~= ADDON_NAME then return end
local T = MG.T
local floor, random, ipairs, tonumber, tostring = math.floor, math.random, ipairs, tonumber, tostring

local Game = { key = "sudoku", levels = { "easy", "normal", "hard" }, supportsDaily = true }

local LEVELS = {
    easy   = { givens = 40 },
    normal = { givens = 32 },
    hard   = { givens = 24, lone = true },
}

local FILL_STEPS = 300

local ROW, COL, BOX = {}, {}, {}
local UNITS, UNIT_OF, PEERS = {}, {}, {}
for u = 1, 27 do UNITS[u] = {} end
for i = 1, 81 do
    local r, c = floor((i - 1) / 9), (i - 1) % 9
    local b = floor(r / 3) * 3 + floor(c / 3)
    ROW[i], COL[i], BOX[i] = r, c, b
    UNIT_OF[i] = { r + 1, c + 10, b + 19 }
    for x = 1, 3 do
        local list = UNITS[UNIT_OF[i][x]]
        list[#list + 1] = i
    end
end
for i = 1, 81 do
    local seen, list = { [i] = true }, {}
    for x = 1, 3 do
        for _, j in ipairs(UNITS[UNIT_OF[i][x]]) do
            if not seen[j] then
                seen[j] = true
                list[#list + 1] = j
            end
        end
    end
    PEERS[i] = list
end

local activeRng = nil

local function shuffle(t)
    local rng = activeRng or random
    for i = #t, 2, -1 do
        local j = rng(1, i)
        t[i], t[j] = t[j], t[i]
    end
end

local cand = {}
local cnt = {}
local val = {}
local ucnt = {}
local trail, trailN = {}, 0
local queueCell, queueNum, qHead, qTail = {}, {}, 1, 0
local steps = 0

local function reset()
    for k = 1, 729 do cand[k] = true end
    for i = 1, 81 do
        cnt[i] = 9
        val[i] = 0
    end
    for k = 1, 243 do ucnt[k] = 9 end
    trailN, qHead, qTail = 0, 1, 0
end

local function push(i, n)
    qTail = qTail + 1
    queueCell[qTail], queueNum[qTail] = i, n
end

local function onlyPlace(u, n)
    local cells = UNITS[u]
    for y = 1, 9 do
        local j = cells[y]
        if cand[(j - 1) * 9 + n] then
            if val[j] == 0 then push(j, n) end
            return
        end
    end
end

local function eliminate(i, n)
    local k = (i - 1) * 9 + n
    if not cand[k] then return true end
    cand[k] = false
    trailN = trailN + 1
    trail[trailN] = k
    local left = cnt[i] - 1
    cnt[i] = left
    local us = UNIT_OF[i]
    local k1, k2, k3 = (us[1] - 1) * 9 + n, (us[2] - 1) * 9 + n, (us[3] - 1) * 9 + n
    local m1, m2, m3 = ucnt[k1] - 1, ucnt[k2] - 1, ucnt[k3] - 1
    ucnt[k1], ucnt[k2], ucnt[k3] = m1, m2, m3
    if left == 0 or m1 == 0 or m2 == 0 or m3 == 0 then return false end
    if left == 1 and val[i] == 0 then
        local base = (i - 1) * 9
        for e = 1, 9 do
            if cand[base + e] then
                push(i, e)
                break
            end
        end
    end
    if m1 == 1 then onlyPlace(us[1], n) end
    if m2 == 1 then onlyPlace(us[2], n) end
    if m3 == 1 then onlyPlace(us[3], n) end
    return true
end

local function assign(i, n)
    local current = val[i]
    if current ~= 0 then return current == n end
    if not cand[(i - 1) * 9 + n] then return false end
    val[i] = n
    trailN = trailN + 1
    trail[trailN] = -i
    for e = 1, 9 do
        if e ~= n and not eliminate(i, e) then return false end
    end
    local peers = PEERS[i]
    for x = 1, #peers do
        if not eliminate(peers[x], n) then return false end
    end
    return true
end

local function propagate()
    while qHead <= qTail do
        local i, n = queueCell[qHead], queueNum[qHead]
        qHead = qHead + 1
        if not assign(i, n) then
            qHead, qTail = 1, 0
            return false
        end
    end
    qHead, qTail = 1, 0
    return true
end

local function undo(mark)
    while trailN > mark do
        local k = trail[trailN]
        trailN = trailN - 1
        if k > 0 then
            cand[k] = true
            local i = floor((k - 1) / 9) + 1
            local n = k - (i - 1) * 9
            cnt[i] = cnt[i] + 1
            local us = UNIT_OF[i]
            for x = 1, 3 do
                local uk = (us[x] - 1) * 9 + n
                ucnt[uk] = ucnt[uk] + 1
            end
        else
            val[-k] = 0
        end
    end
end

local function setup(grid)
    reset()
    for i = 1, 81 do
        local n = grid[i]
        if n ~= 0 and not assign(i, n) then
            qHead, qTail = 1, 0
            return false
        end
    end
    return propagate()
end

local function search()
    local best, bestN = 0, 10
    for i = 1, 81 do
        if val[i] == 0 and cnt[i] < bestN then
            best, bestN = i, cnt[i]
            if bestN <= 2 then break end
        end
    end
    if best == 0 then return true end
    steps = steps + 1
    if steps > FILL_STEPS then return false end
    local base, numbers = (best - 1) * 9, {}
    for n = 1, 9 do
        if cand[base + n] then numbers[#numbers + 1] = n end
    end
    shuffle(numbers)
    for x = 1, #numbers do
        local mark = trailN
        if assign(best, numbers[x]) and propagate() and search() then return true end
        qHead, qTail = 1, 0
        undo(mark)
        if steps > FILL_STEPS then return false end
    end
    return false
end

local function solvedBySingles(grid)
    if not setup(grid) then return false end
    for i = 1, 81 do
        if val[i] == 0 then return false end
    end
    return true
end

local SLICE_MS = 2
local now = debugprofilestop or function() return 0 end
local job, jobLevel, jobSeed, sliceStart = nil, nil, nil, 0

local function pace()
    if job and coroutine.running() == job and now() - sliceStart > SLICE_MS then coroutine.yield() end
end

local function fullGrid()
    local blank = {}
    for i = 1, 81 do blank[i] = 0 end
    for _ = 1, 20 do
        steps = 0
        if setup(blank) and search() then
            local out = {}
            for i = 1, 81 do out[i] = val[i] end
            return out
        end
    end

    local numbers = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
    shuffle(numbers)
    local out = {}
    for i = 1, 81 do out[i] = numbers[(ROW[i] * 3 + floor(ROW[i] / 3) + COL[i]) % 9 + 1] end
    return out
end

local function makePuzzle(solution, cfg)
    local puzzle = {}
    for i = 1, 81 do puzzle[i] = solution[i] end
    local givens = 81
    local order = {}
    for i = 1, 41 do order[i] = i end
    shuffle(order)
    for _, i in ipairs(order) do
        if givens <= cfg.givens then break end
        local j = 82 - i
        puzzle[i], puzzle[j] = 0, 0
        if solvedBySingles(puzzle) then
            givens = givens - (i == j and 1 or 2)
        else
            puzzle[i], puzzle[j] = solution[i], solution[j]
        end
        pace()
    end
    if cfg.lone and givens > cfg.givens then
        order = {}
        for i = 1, 81 do
            if puzzle[i] ~= 0 then order[#order + 1] = i end
        end
        shuffle(order)
        for _, i in ipairs(order) do
            if givens <= cfg.givens then break end
            puzzle[i] = 0
            if solvedBySingles(puzzle) then
                givens = givens - 1
            else
                puzzle[i] = solution[i]
            end
            pace()
        end
    end
    return puzzle, givens
end

function Game.Generate(level, seed)
    activeRng = (seed and type(MG.MakeRNG) == "function") and MG.MakeRNG(seed) or nil
    local solution = fullGrid()
    local puzzle = makePuzzle(solution, LEVELS[level] or LEVELS.easy)
    activeRng = nil
    return puzzle, solution
end

local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local TEX_STAGE = MEDIA .. "StageBg"
local TEX_CAP_BLUE = MEDIA .. "KeyCapBlue"
local TEX_CAP_WHITE = MEDIA .. "KeyCapWhite"
local TEX_CAP_SCRATCH = MEDIA .. "KeyCapScratch"
local TEX_CHECK = "Interface\\Buttons\\UI-CheckBox-Check"

local HERO_TEX = {
    MEDIA .. "Char_01", -- 1: Bomb Orc (green)
    MEDIA .. "Char_02", -- 2: Murloc (aqua)
    MEDIA .. "Char_03", -- 3: Candle Kobold (candle/tan)
    MEDIA .. "Char_05", -- 4: Tauren (dark brown/horns)
    MEDIA .. "Char_06", -- 5: Gnome Mage (purple wizard hat)
    MEDIA .. "Char_08", -- 6: Undead Rogue (dark hood/white face)
    MEDIA .. "Char_10", -- 7: Baby Red Dragon (bright red)
    MEDIA .. "Char_11", -- 8: Human King (gold crown/blue)
    MEDIA .. "Char_12", -- 9: Elf Queen (silver-white hair)
}

local CELL, THIN, THICK, EDGE = 35, 1, 3, 3
local BOX_SIZE = CELL * 3 + THIN * 2
local BOARD = EDGE * 2 + BOX_SIZE * 3 + THICK * 2
local BOARD_TOP = 8
local PANEL_TOP, PANEL_W, PANEL_H = 352, 452, 48
local PAD_W, PAD_H, PAD_GAP = 36, 40, 2
local ERASE_GAP, ERASE_W, ERASE_H = 5, 48, 40
local MODE_GAP, MODE_W, MODE_H = 4, 45, 40
local COLORS = {
    outerRim    = { 0.294, 0.784, 0.910 },
    outerGlow   = { 0.240, 0.760, 0.920 },
    ink         = { 0.043, 0.059, 0.078 },
    innerRim    = { 0.160, 0.340, 0.450 },
    divSteel    = { 0.160, 0.430, 0.560 },
    divGlow     = { 0.420, 0.900, 1.000 },
    divCross    = { 0.650, 0.960, 1.000 },
    cellLine    = { 0.130, 0.195, 0.260 },

    cellA       = { 0.072, 0.102, 0.138 },
    cellB       = { 0.086, 0.120, 0.160 },
    givenBg     = { 0.128, 0.172, 0.226 },
    peer        = { 0.125, 0.235, 0.335 },
    peerGiven   = { 0.158, 0.268, 0.372 },
    same        = { 0.105, 0.370, 0.475 },
    sameRim     = { 0.380, 0.920, 1.000 },
    selected    = { 0.310, 0.255, 0.110 },
    selectedBad = { 0.410, 0.155, 0.135 },
    selRim      = { 1.000, 0.840, 0.220 },
    conflictBg  = { 0.355, 0.105, 0.135 },
    conflictRim = { 0.960, 0.320, 0.340 },

    given       = { 1.000, 1.000, 1.000 },
    givenBadge  = { 1.000, 0.870, 0.360 },
    entered     = { 0.420, 0.900, 1.000 },
    enteredRim  = { 0.260, 0.680, 0.860, 0.72 },
    conflict    = { 1.000, 0.340, 0.340 },

    doneFace    = { 0.080, 0.175, 0.140 },
    doneRim     = { 0.240, 0.560, 0.420 },
    doneText    = { 0.450, 0.820, 0.650 },
    doneCap     = { 0.240, 0.660, 0.480 },
    doneCheck   = { 0.340, 0.940, 0.660 },
}

local cells, pad = {}, {}
local eraseButton, modeButton, notesButton, undoButton, hintButton, genOverlay, genLabel
local given, grid, solution, notes, undoStack, selected, emptyCount
local notesMode = false

local function resetNotes()
    notes = {}
    for i = 1, 81 do notes[i] = {} end
end

local function cloneNotesTable(src)
    local out = {}
    if type(src) == "table" then
        for d = 1, 9 do
            if src[d] then out[d] = true end
        end
    end
    return out
end

local function playSfx(kit)
    if type(MG.PlaySFX) == "function" then
        pcall(MG.PlaySFX, kit)
    end
end

local function isIconMode()
    local st = type(MG.Store) == "function" and MG.Store() or nil
    if st and st.sudokuIconMode == false then return false end
    return true
end

local function syncKeyboardCapture()
    if type(MG.SetKeyboardCapture) ~= "function" then return end
    local want = (grid ~= nil and selected ~= nil and not MG.IsFinished() and Game.area and Game.area:IsShown()) and true or false
    pcall(MG.SetKeyboardCapture, want)
end

local function offset(k) return EDGE + k * CELL + (k - floor(k / 3)) * THIN + floor(k / 3) * THICK end

local function setCellRim(cell, c, thick)
    if not c then
        cell.rimT:Hide()
        cell.rimB:Hide()
        cell.rimL:Hide()
        cell.rimR:Hide()
        return
    end
    local w = thick or 1
    cell.rimT:SetHeight(w)
    cell.rimB:SetHeight(w)
    cell.rimL:SetWidth(w)
    cell.rimR:SetWidth(w)
    cell.rimT:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    cell.rimB:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    cell.rimL:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    cell.rimR:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    cell.rimT:Show()
    cell.rimB:Show()
    cell.rimL:Show()
    cell.rimR:Show()
end

local function conflicts()
    local bad, any = {}, false
    for u = 1, 27 do
        local seen = {}
        for _, i in ipairs(UNITS[u]) do
            local n = grid[i]
            if n ~= 0 then
                if seen[n] then
                    bad[i], bad[seen[n]], any = true, true, true
                else
                    seen[n] = i
                end
            end
        end
    end
    return bad, any
end

local function paint()
    local iconMode = isIconMode()
    local bad = grid and conflicts() or {}
    local sel = grid and selected
    local sr, sc, sb, sv
    if sel then sr, sc, sb, sv = ROW[sel], COL[sel], BOX[sel], grid[sel] end
    local placed, badDigit = {}, {}
    for i = 1, 81 do
        local cell, n = cells[i], grid and grid[i] or 0
        local isGiven = given and given[i] ~= 0
        if n ~= 0 then
            placed[n] = (placed[n] or 0) + 1
            if bad[i] then badDigit[n] = true end
        end
        local color = (BOX[i] % 2 == 0) and COLORS.cellA or COLORS.cellB
        local rim, rimW = nil, 1
        if isGiven then color = COLORS.givenBg end
        if sel and i == sel then
            color = bad[i] and COLORS.selectedBad or COLORS.selected
            rim, rimW = COLORS.selRim, 2
        elseif bad[i] then
            color = COLORS.conflictBg
            rim, rimW = COLORS.conflictRim, iconMode and 2 or 1
        elseif sel and sv ~= 0 and n == sv then
            color = COLORS.same
            rim, rimW = COLORS.sameRim, iconMode and 2 or 1
        elseif sel and (ROW[i] == sr or COL[i] == sc or BOX[i] == sb) then
            color = isGiven and COLORS.peerGiven or COLORS.peer
        elseif iconMode and n ~= 0 and not isGiven then
            rim, rimW = COLORS.enteredRim, 1
        end
        cell.bg:SetColorTexture(color[1], color[2], color[3], 1)
        cell.clueSheen:SetShown(isGiven and (not sel or i ~= sel) and not bad[i] and true or false)
        setCellRim(cell, rim, rimW)
        if n == 0 then
            cell.text:SetText("")
            cell.text:Hide()
            cell.hero:Hide()
            cell.badgeBg:Hide()
            cell.badge:Hide()
            local cn = notes and notes[i]
            if cell.noteFS then
                for d = 1, 9 do
                    local nfs = cell.noteFS[d]
                    if cn and cn[d] then
                        if sel and sv == d then
                            nfs:SetTextColor(1.00, 0.88, 0.34, 1)
                        else
                            nfs:SetTextColor(0.58, 0.86, 0.96, 0.92)
                        end
                        nfs:Show()
                    else
                        nfs:Hide()
                    end
                end
            end
        elseif iconMode then
            if cell.noteFS then
                for d = 1, 9 do cell.noteFS[d]:Hide() end
            end
            cell.text:Hide()
            cell.hero:SetTexture(HERO_TEX[n] or HERO_TEX[1])
            if bad[i] then
                cell.hero:SetVertexColor(1.00, 0.48, 0.48, 1)
            elseif isGiven then
                cell.hero:SetVertexColor(0.92, 0.93, 0.96, 1)
            else
                cell.hero:SetVertexColor(1.00, 1.00, 1.00, 1)
            end
            cell.hero:Show()
            local bc = bad[i] and COLORS.conflict or (isGiven and COLORS.givenBadge or COLORS.entered)
            cell.badge:SetText(n)
            cell.badge:SetTextColor(bc[1], bc[2], bc[3], 1)
            cell.badgeBg:SetColorTexture(0.03, 0.05, 0.08, isGiven and 0.88 or 0.82)
            cell.badgeBg:Show()
            cell.badge:Show()
        else
            if cell.noteFS then
                for d = 1, 9 do cell.noteFS[d]:Hide() end
            end
            cell.hero:Hide()
            cell.badgeBg:Hide()
            cell.badge:Hide()
            local tc = bad[i] and COLORS.conflict or (isGiven and COLORS.given or COLORS.entered)
            cell.text:SetText(n)
            cell.text:SetTextColor(tc[1], tc[2], tc[3])
            cell.text:Show()
        end
    end

    for n = 1, 9 do
        pad[n].done = (placed[n] or 0) == 9 and not badDigit[n]
        pad[n].matchSel = (sel ~= nil and sv == n) and true or false
        pad[n].iconMode = iconMode
        pad[n]:Paint()
    end
    if modeButton then
        modeButton:SetLabel(iconMode and T("sudokuNum") or T("sudokuPic"))
    end
    if notesButton then
        notesButton:SetActive(notesMode)
        notesButton:SetTone(notesMode and "gold" or "steel")
    end
    if undoButton and undoButton.SetEnabled then
        undoButton:SetEnabled(undoStack ~= nil and #undoStack > 0)
    end
end

local function refreshTexts()
    if eraseButton then eraseButton:SetLabel(T("erase")) end
    if modeButton then modeButton:SetLabel(isIconMode() and T("sudokuNum") or T("sudokuPic")) end
    if notesButton then notesButton:SetLabel(T("notes")) end
    if undoButton then undoButton:SetLabel(T("undo")) end
    if hintButton then hintButton:SetLabel(T("hint")) end
    if genLabel then genLabel:SetText(T("generating")) end
end

local function pushUndo(entry)
    undoStack = undoStack or {}
    if #undoStack >= 120 then
        table.remove(undoStack, 1)
    end
    undoStack[#undoStack + 1] = entry
end

local function toggleNote(n)
    local i = selected
    if MG.IsFinished() or not (grid and i) or given[i] ~= 0 or grid[i] ~= 0 then return false end
    if n < 1 or n > 9 then return false end
    MG.StartClock()
    if not notes then resetNotes() end
    local prev = cloneNotesTable(notes[i])
    notes[i][n] = not notes[i][n]
    pushUndo({ kind = "note", idx = i, prevNotes = prev })
    playSfx("IG_MAINMENU_OPTION_CHECKBOX_OFF")
    paint()
    return true
end

local function put(n, forceValue)
    local i = selected
    if MG.IsFinished() or not (grid and i) or given[i] ~= 0 then return false end
    if notesMode and not forceValue and n >= 1 and n <= 9 and grid[i] == 0 then
        return toggleNote(n)
    end
    if grid[i] == n then return false end
    MG.StartClock()
    if not notes then resetNotes() end
    local prevVal = grid[i]
    local prevNotes = cloneNotesTable(notes[i])
    local peerClears = {}

    if prevVal == 0 and n ~= 0 then emptyCount = emptyCount - 1 end
    if prevVal ~= 0 and n == 0 then emptyCount = emptyCount + 1 end
    grid[i] = n
    if n ~= 0 then
        notes[i] = {}
        local peers = PEERS[i]
        for x = 1, #peers do
            local p = peers[x]
            if notes[p] and notes[p][n] then
                notes[p][n] = nil
                peerClears[#peerClears + 1] = { idx = p, digit = n }
            end
        end
    end

    pushUndo({
        kind = "val",
        idx = i,
        prevVal = prevVal,
        newVal = n,
        prevNotes = prevNotes,
        peerClears = peerClears,
    })

    local bad, any = conflicts()
    if emptyCount == 0 and not any then
        selected = nil
        syncKeyboardCapture()
        paint()
        MG.Win()
        return true
    end
    if n ~= 0 and bad[i] then
        playSfx("IG_QUEST_LOG_ABANDON_QUEST")
    else
        playSfx("IG_MAINMENU_OPTION_CHECKBOX_ON")
    end
    paint()
    return true
end

local function doUndo()
    if MG.IsFinished() or not (grid and undoStack and #undoStack > 0) then return false end
    local entry = table.remove(undoStack)
    if not entry then return false end
    if not notes then resetNotes() end
    local i = entry.idx
    if entry.kind == "note" then
        notes[i] = entry.prevNotes or {}
    else
        local cur = grid[i]
        local prev = entry.prevVal or 0
        if cur == 0 and prev ~= 0 then emptyCount = emptyCount - 1 end
        if cur ~= 0 and prev == 0 then emptyCount = emptyCount + 1 end
        grid[i] = prev
        notes[i] = entry.prevNotes or {}
        if type(entry.peerClears) == "table" then
            for _, pc in ipairs(entry.peerClears) do
                if notes[pc.idx] then notes[pc.idx][pc.digit] = true end
            end
        end
    end
    selected = i
    syncKeyboardCapture()
    playSfx("IG_MAINMENU_OPTION_CHECKBOX_OFF")
    paint()
    return true
end

local function ensureSolution()
    if type(solution) == "table" and #solution == 81 then return true end
    if not given then return false end
    if solvedBySingles(given) then
        solution = {}
        for i = 1, 81 do solution[i] = val[i] end
        return true
    end
    return false
end

local function doHint()
    if MG.IsFinished() or not grid then return false end
    if not ensureSolution() then return false end
    local target = nil
    if selected and given[selected] == 0 and grid[selected] ~= solution[selected] then
        target = selected
    else
        for i = 1, 81 do
            if given[i] == 0 and grid[i] ~= solution[i] then
                target = i
                break
            end
        end
    end
    if not target then return false end
    selected = target
    syncKeyboardCapture()
    return put(solution[target], true)
end

Game.Undo = doUndo
Game.Hint = doHint
Game.ToggleNotes = function()
    notesMode = not notesMode
    playSfx("IG_MAINMENU_OPTION_CHECKBOX_OFF")
    paint()
    return notesMode
end

local function onCellClick(self, button)
    if not grid then return end
    selected = self.index
    syncKeyboardCapture()
    if button == "RightButton" then
        put(0, true)
    end
    paint()
end

local function onPadClick(self)
    local n = self.digit
    if n == 0 then
        put(0, true)
        return
    end
    if notesMode and selected and grid and grid[selected] == 0 then
        toggleNote(n)
        return
    end
    if selected and grid and grid[selected] == n then n = 0 end
    put(n, true)
end

local ARROW_KEYS = {
    UP    = { -1,  0 },
    DOWN  = {  1,  0 },
    LEFT  = {  0, -1 },
    RIGHT = {  0,  1 },
}

local function parseKey(key)
    if type(key) ~= "string" then return nil end
    local u = key:upper()
    local arrow = ARROW_KEYS[u]
    if arrow then return "move", arrow[1], arrow[2] end
    if u == "N" then return "notes" end
    if u == "Z" then return "undo" end
    if u == "H" then return "hint" end
    if u == "BACKSPACE" or u == "DELETE" or u == "0" or u == "NUMPAD0" then
        return "erase"
    end
    local d = u:match("^([1-9])$") or u:match("^NUMPAD([1-9])$")
    if d then return "digit", tonumber(d) end
    return nil
end

function Game.OnKeyDown(key)
    local focusFn = rawget(_G, "GetCurrentKeyBoardFocus")
    if type(focusFn) == "function" and focusFn() ~= nil then return false end
    if not grid or MG.IsFinished() then return false end
    local action, a, b = parseKey(key)
    if not action then return false end
    if action == "notes" then
        Game.ToggleNotes()
        return true
    elseif action == "undo" then
        doUndo()
        return true
    elseif action == "hint" then
        doHint()
        return true
    elseif action == "move" then
        if not selected then
            selected = 41
        else
            local r = (ROW[selected] + a + 9) % 9
            local c = (COL[selected] + b + 9) % 9
            selected = r * 9 + c + 1
        end
        syncKeyboardCapture()
        paint()
        return true
    elseif action == "erase" then
        if not selected then return false end
        put(0, true)
        return true
    elseif action == "digit" then
        if not selected then return false end
        put(a)
        return true
    end
    return false
end

function Game.Build(area)
    local width = area:GetWidth()

    local stageBg = area:CreateTexture(nil, "BACKGROUND", nil, -8)
    stageBg:SetAllPoints(area)
    stageBg:SetTexture(TEX_STAGE)

    local topAccent = area:CreateTexture(nil, "BACKGROUND", nil, -7)
    topAccent:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    topAccent:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, 0)
    topAccent:SetHeight(1)
    topAccent:SetColorTexture(COLORS.outerRim[1], COLORS.outerRim[2], COLORS.outerRim[3], 0.45)

    local boardX = floor((width - BOARD) / 2)
    local board = CreateFrame("Frame", nil, area)
    board:SetSize(BOARD, BOARD)
    board:SetPoint("TOPLEFT", area, "TOPLEFT", boardX, -BOARD_TOP)

    local boardGlow = board:CreateTexture(nil, "BACKGROUND", nil, -2)
    boardGlow:SetPoint("TOPLEFT", board, "TOPLEFT", -2, 2)
    boardGlow:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", 2, -2)
    boardGlow:SetColorTexture(COLORS.outerGlow[1], COLORS.outerGlow[2], COLORS.outerGlow[3], 0.22)

    local outerRim = board:CreateTexture(nil, "BACKGROUND", nil, -1)
    outerRim:SetAllPoints(board)
    outerRim:SetColorTexture(COLORS.outerRim[1], COLORS.outerRim[2], COLORS.outerRim[3], 0.96)

    local inkFrame = board:CreateTexture(nil, "BACKGROUND", nil, 0)
    inkFrame:SetPoint("TOPLEFT", board, "TOPLEFT", 1, -1)
    inkFrame:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", -1, 1)
    inkFrame:SetColorTexture(COLORS.ink[1], COLORS.ink[2], COLORS.ink[3], 1)

    local innerRim = board:CreateTexture(nil, "BACKGROUND", nil, 1)
    innerRim:SetPoint("TOPLEFT", board, "TOPLEFT", 2, -2)
    innerRim:SetPoint("BOTTOMRIGHT", board, "BOTTOMRIGHT", -2, 2)
    innerRim:SetColorTexture(COLORS.innerRim[1], COLORS.innerRim[2], COLORS.innerRim[3], 1)

    for b = 0, 8 do
        local t = board:CreateTexture(nil, "BACKGROUND", nil, 2)
        t:SetSize(BOX_SIZE, BOX_SIZE)
        t:SetPoint("TOPLEFT", board, "TOPLEFT", offset((b % 3) * 3), -offset(floor(b / 3) * 3))
        t:SetColorTexture(COLORS.cellLine[1], COLORS.cellLine[2], COLORS.cellLine[3], 1)
    end

    local innerSpan = BOARD - EDGE * 2
    local divCoords = { EDGE + BOX_SIZE, EDGE + BOX_SIZE * 2 + THICK }
    for _, pos in ipairs(divCoords) do
        local vBar = board:CreateTexture(nil, "ARTWORK", nil, 0)
        vBar:SetSize(THICK, innerSpan)
        vBar:SetPoint("TOPLEFT", board, "TOPLEFT", pos, -EDGE)
        vBar:SetColorTexture(COLORS.divSteel[1], COLORS.divSteel[2], COLORS.divSteel[3], 1)

        local vCore = board:CreateTexture(nil, "ARTWORK", nil, 1)
        vCore:SetSize(1, innerSpan)
        vCore:SetPoint("TOPLEFT", board, "TOPLEFT", pos + 1, -EDGE)
        vCore:SetColorTexture(COLORS.divGlow[1], COLORS.divGlow[2], COLORS.divGlow[3], 0.95)

        local hBar = board:CreateTexture(nil, "ARTWORK", nil, 0)
        hBar:SetSize(innerSpan, THICK)
        hBar:SetPoint("TOPLEFT", board, "TOPLEFT", EDGE, -pos)
        hBar:SetColorTexture(COLORS.divSteel[1], COLORS.divSteel[2], COLORS.divSteel[3], 1)

        local hCore = board:CreateTexture(nil, "ARTWORK", nil, 1)
        hCore:SetSize(innerSpan, 1)
        hCore:SetPoint("TOPLEFT", board, "TOPLEFT", EDGE, -(pos + 1))
        hCore:SetColorTexture(COLORS.divGlow[1], COLORS.divGlow[2], COLORS.divGlow[3], 0.95)
    end
    for _, vx in ipairs(divCoords) do
        for _, hy in ipairs(divCoords) do
            local pip = board:CreateTexture(nil, "ARTWORK", nil, 2)
            pip:SetSize(THICK, THICK)
            pip:SetPoint("TOPLEFT", board, "TOPLEFT", vx, -hy)
            pip:SetColorTexture(COLORS.divCross[1], COLORS.divCross[2], COLORS.divCross[3], 0.95)
        end
    end

    for i = 1, 81 do
        local cell = CreateFrame("Button", nil, board)
        cell:SetSize(CELL, CELL)
        cell:SetPoint("TOPLEFT", board, "TOPLEFT", offset(COL[i]), -offset(ROW[i]))
        cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        cell.bg = cell:CreateTexture(nil, "BACKGROUND", nil, 0)
        cell.bg:SetAllPoints(cell)
        cell.bg:SetColorTexture(COLORS.cellA[1], COLORS.cellA[2], COLORS.cellA[3], 1)

        cell.clueSheen = cell:CreateTexture(nil, "ARTWORK", nil, 0)
        cell.clueSheen:SetPoint("TOPLEFT", cell, "TOPLEFT", 1, -1)
        cell.clueSheen:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -1, -1)
        cell.clueSheen:SetHeight(1)
        cell.clueSheen:SetColorTexture(1, 1, 1, 0.08)
        cell.clueSheen:Hide()

        cell.hero = cell:CreateTexture(nil, "ARTWORK", nil, 1)
        cell.hero:SetSize(31, 31)
        cell.hero:SetPoint("CENTER", cell, "CENTER", 0, 0)
        cell.hero:SetTexCoord(0, 1, 0, 1)
        cell.hero:Hide()

        cell.badgeBg = cell:CreateTexture(nil, "ARTWORK", nil, 2)
        cell.badgeBg:SetSize(12, 12)
        cell.badgeBg:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -1, 1)
        cell.badgeBg:SetColorTexture(0.03, 0.05, 0.08, 0.85)
        cell.badgeBg:Hide()

        cell.rimT = cell:CreateTexture(nil, "ARTWORK", nil, 3)
        cell.rimT:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
        cell.rimT:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, 0)
        cell.rimT:Hide()

        cell.rimB = cell:CreateTexture(nil, "ARTWORK", nil, 3)
        cell.rimB:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 0, 0)
        cell.rimB:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 0)
        cell.rimB:Hide()

        cell.rimL = cell:CreateTexture(nil, "ARTWORK", nil, 3)
        cell.rimL:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
        cell.rimL:SetPoint("BOTTOMLEFT", cell, "BOTTOMLEFT", 0, 0)
        cell.rimL:Hide()

        cell.rimR = cell:CreateTexture(nil, "ARTWORK", nil, 3)
        cell.rimR:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, 0)
        cell.rimR:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 0)
        cell.rimR:Hide()

        cell.text = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        cell.text:SetPoint("CENTER", 0, 0)
        MG.StyleText(cell.text, "heavy", 20)

        cell.badge = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cell.badge:SetPoint("CENTER", cell.badgeBg, "CENTER", 0, 0)
        MG.StyleText(cell.badge, "heavy", 10)
        cell.badge:Hide()

        cell.noteFS = {}
        for d = 1, 9 do
            local nr = floor((d - 1) / 3)
            local nc = (d - 1) % 3
            local nfs = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nfs:SetPoint("TOPLEFT", cell, "TOPLEFT", 2 + nc * 11, -(1 + nr * 11))
            nfs:SetSize(10, 10)
            nfs:SetJustifyH("CENTER")
            MG.StyleText(nfs, "outline", 8)
            nfs:SetText(tostring(d))
            nfs:Hide()
            cell.noteFS[d] = nfs
        end

        local hl = cell:CreateTexture(nil, "HIGHLIGHT", nil, 0)
        hl:SetAllPoints(cell)
        hl:SetColorTexture(0.45, 0.88, 1.00, 0.12)

        cell.index = i
        cell:SetScript("OnClick", onCellClick)
        cells[i] = cell
    end

    local panelX = floor((width - PANEL_W) / 2)
    local panel = CreateFrame("Frame", nil, area)
    panel:SetSize(PANEL_W, PANEL_H)
    panel:SetPoint("TOPLEFT", area, "TOPLEFT", panelX, -PANEL_TOP)

    local pRim = panel:CreateTexture(nil, "BACKGROUND", nil, -1)
    pRim:SetAllPoints(panel)
    pRim:SetColorTexture(COLORS.innerRim[1], COLORS.innerRim[2], COLORS.innerRim[3], 0.92)

    local pInk = panel:CreateTexture(nil, "BACKGROUND", nil, 0)
    pInk:SetPoint("TOPLEFT", panel, "TOPLEFT", 1, -1)
    pInk:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -1, 1)
    pInk:SetColorTexture(COLORS.ink[1], COLORS.ink[2], COLORS.ink[3], 1)

    local pBg = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
    pBg:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
    pBg:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
    pBg:SetColorTexture(0.075, 0.108, 0.145, 0.94)

    local pTopGlow = panel:CreateTexture(nil, "ARTWORK", nil, 0)
    pTopGlow:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
    pTopGlow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, -2)
    pTopGlow:SetHeight(1)
    pTopGlow:SetColorTexture(COLORS.outerRim[1], COLORS.outerRim[2], COLORS.outerRim[3], 0.65)

    local rowW = PAD_W * 9 + PAD_GAP * 8 + ERASE_GAP + ERASE_W + MODE_GAP + MODE_W
    local padLeft = floor((PANEL_W - rowW) / 2)
    local padTop = floor((PANEL_H - PAD_H) / 2)
    for n = 1, 9 do
        local b = MG.Button(panel, PAD_W, PAD_H, tostring(n), "blue")
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", padLeft + (n - 1) * (PAD_W + PAD_GAP), -padTop)
        if GameFontNormalLarge then
            b.label:SetFontObject(GameFontNormalLarge)
        end
        MG.StyleText(b.label, "heavy", 18)
        b.labelFont = nil

        b.cap = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.cap:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.cap:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.cap:SetTexture(TEX_CAP_BLUE)

        b.hero = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.hero:SetSize(30, 30)
        b.hero:SetPoint("CENTER", b, "CENTER", 0, 1)
        b.hero:SetTexture(HERO_TEX[n] or HERO_TEX[1])
        b.hero:SetTexCoord(0, 1, 0, 1)

        b.miniBg = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.miniBg:SetSize(13, 13)
        b.miniBg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.miniBg:SetColorTexture(0.03, 0.05, 0.09, 0.86)

        b.miniNum = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.miniNum:SetPoint("CENTER", b.miniBg, "CENTER", 0, 0)
        MG.StyleText(b.miniNum, "heavy", 10)
        b.miniNum:SetText(tostring(n))
        b.miniNum:SetTextColor(1, 0.92, 0.56, 1)

        b.check = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.check:SetSize(13, 13)
        b.check:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        b.check:SetTexture(TEX_CHECK)
        b.check:SetVertexColor(COLORS.doneCheck[1], COLORS.doneCheck[2], COLORS.doneCheck[3], 0.95)
        b.check:Hide()

        local basePaint = b.Paint
        function b:Paint()
            basePaint(self)
            local pressed = self.pressed and true or false
            local useIcon = (self.iconMode ~= false)
            if useIcon then
                self.hero:Show()
                self.miniBg:Show()
                self.miniNum:Show()
                self.label:Hide()
            else
                self.hero:Hide()
                self.miniBg:Hide()
                self.miniNum:Hide()
                self.label:Show()
            end
            if self.done then
                if self.face then self.face:SetColorTexture(COLORS.doneFace[1], COLORS.doneFace[2], COLORS.doneFace[3], 1) end
                if self.rim then self.rim:SetColorTexture(COLORS.doneRim[1], COLORS.doneRim[2], COLORS.doneRim[3], self.hover and 1 or 0.88) end
                self.cap:SetTexture(TEX_CAP_WHITE)
                self.cap:SetVertexColor(COLORS.doneCap[1], COLORS.doneCap[2], COLORS.doneCap[3], pressed and 0.28 or (self.hover and 0.48 or 0.36))
                self.glowBottom:SetColorTexture(COLORS.doneCheck[1], COLORS.doneCheck[2], COLORS.doneCheck[3], 0.55)
                self.glowBottom:Show()
                self.label:SetTextColor(COLORS.doneText[1], COLORS.doneText[2], COLORS.doneText[3], self.hover and 0.95 or 0.78)
                self.hero:SetVertexColor(0.46, 0.58, 0.52, self.hover and 0.88 or 0.68)
                self.miniNum:SetTextColor(COLORS.doneText[1], COLORS.doneText[2], COLORS.doneText[3], 0.9)
                self.check:Show()
            elseif self.matchSel then
                if self.rim then self.rim:SetColorTexture(COLORS.selRim[1], COLORS.selRim[2], COLORS.selRim[3], 1) end
                self.cap:SetTexture(TEX_CAP_WHITE)
                self.cap:SetVertexColor(0.95, 0.86, 0.45, pressed and 0.34 or (self.hover and 0.62 or 0.46))
                self.glowBottom:SetColorTexture(COLORS.selRim[1], COLORS.selRim[2], COLORS.selRim[3], 0.95)
                self.glowBottom:Show()
                self.label:SetTextColor(1, 0.96, 0.78, 1)
                self.hero:SetVertexColor(1, 1, 1, 1)
                self.miniNum:SetTextColor(1, 0.94, 0.44, 1)
                self.check:Hide()
            else
                self.cap:SetTexture(TEX_CAP_BLUE)
                if pressed then
                    self.cap:SetVertexColor(0.60, 0.82, 0.98, 0.38)
                    self.hero:SetVertexColor(0.84, 0.88, 0.94, 1)
                elseif self.hover then
                    self.cap:SetVertexColor(0.88, 0.96, 1.00, 0.72)
                    self.hero:SetVertexColor(1.00, 1.00, 1.00, 1)
                else
                    self.cap:SetVertexColor(0.72, 0.88, 1.00, 0.52)
                    self.hero:SetVertexColor(0.96, 0.97, 1.00, 1)
                end
                self.miniNum:SetTextColor(1, 0.92, 0.56, 1)
                self.check:Hide()
            end
        end
        b.digit = n
        b.iconMode = isIconMode()
        b:SetScript("OnClick", onPadClick)
        b:Paint()
        pad[n] = b
    end

    local eraseX = padLeft + PAD_W * 9 + PAD_GAP * 8 + ERASE_GAP
    eraseButton = MG.Button(panel, ERASE_W, ERASE_H, "", "red")
    eraseButton:SetPoint("TOPLEFT", panel, "TOPLEFT", eraseX, -padTop)
    MG.StyleText(eraseButton.label, "heavy", 12)
    eraseButton.labelFont = nil
    eraseButton.cap = eraseButton:CreateTexture(nil, "ARTWORK", nil, 0)
    eraseButton.cap:SetPoint("TOPLEFT", eraseButton, "TOPLEFT", 2, -2)
    eraseButton.cap:SetPoint("BOTTOMRIGHT", eraseButton, "BOTTOMRIGHT", -2, 2)
    eraseButton.cap:SetTexture(TEX_CAP_SCRATCH)
    local eraseBasePaint = eraseButton.Paint
    function eraseButton:Paint()
        eraseBasePaint(self)
        if self.pressed then
            self.cap:SetVertexColor(0.82, 0.36, 0.34, 0.30)
        elseif self.hover then
            self.cap:SetVertexColor(1.00, 0.62, 0.56, 0.62)
        else
            self.cap:SetVertexColor(0.92, 0.48, 0.44, 0.44)
        end
    end
    eraseButton.digit = 0
    eraseButton:SetScript("OnClick", onPadClick)
    eraseButton:Paint()

    local modeX = eraseX + ERASE_W + MODE_GAP
    modeButton = MG.Button(panel, MODE_W, MODE_H, "", "gold")
    modeButton:SetPoint("TOPLEFT", panel, "TOPLEFT", modeX, -padTop)
    MG.StyleText(modeButton.label, "heavy", 12)
    modeButton.labelFont = nil
    modeButton:SetScript("OnClick", function()
        local st = type(MG.Store) == "function" and MG.Store() or nil
        if st then
            st.sudokuIconMode = not isIconMode()
        end
        paint()
    end)
    modeButton:Paint()

    -- Side Tool Rail (right of board in open 57px margin: Notes, Undo, Hint)
    local railX = boardX + BOARD + 5
    notesButton = MG.Button(area, 52, 30, T("notes"), "steel")
    notesButton:SetPoint("TOPLEFT", area, "TOPLEFT", railX, -(BOARD_TOP + 6))
    notesButton:SetScript("OnClick", function() Game.ToggleNotes() end)

    undoButton = MG.Button(area, 52, 30, T("undo"), "blue")
    undoButton:SetPoint("TOPLEFT", area, "TOPLEFT", railX, -(BOARD_TOP + 42))
    undoButton:SetScript("OnClick", function() doUndo() end)

    hintButton = MG.Button(area, 52, 30, T("hint"), "green")
    hintButton:SetPoint("TOPLEFT", area, "TOPLEFT", railX, -(BOARD_TOP + 78))
    hintButton:SetScript("OnClick", function() doHint() end)

    -- Generating overlay shown while coroutine puzzle builder yields across frames
    genOverlay = CreateFrame("Frame", nil, board)
    genOverlay:SetAllPoints(board)
    genOverlay:SetFrameLevel(board:GetFrameLevel() + 12)
    local genScrim = genOverlay:CreateTexture(nil, "BACKGROUND", nil, 0)
    genScrim:SetAllPoints(genOverlay)
    genScrim:SetColorTexture(0.03, 0.05, 0.08, 0.78)
    genLabel = genOverlay:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    genLabel:SetPoint("CENTER", genOverlay, "CENTER", 0, 0)
    MG.StyleText(genLabel, "heavy", 16)
    genLabel:SetTextColor(0.30, 0.84, 0.96)
    genOverlay:Hide()

    refreshTexts()
end

local maker = CreateFrame("Frame")
Game.maker = maker

local function stopJob()
    job, jobLevel, jobSeed = nil, nil, nil
    maker:SetScript("OnUpdate", nil)
    if genOverlay then genOverlay:Hide() end
end

local function runJob()
    if MG.retired then return stopJob() end
    if not job then return stopJob() end
    sliceStart = now()
    local ok, puzzle, sol = coroutine.resume(job, jobLevel, jobSeed)
    if ok and coroutine.status(job) == "suspended" then
        if genOverlay then genOverlay:Show() end
        maker:SetScript("OnUpdate", runJob)
        return
    end
    stopJob()
    if not ok then
        if geterrorhandler then geterrorhandler()(puzzle) end
        return
    end
    given, grid, solution, undoStack, selected, emptyCount = {}, {}, sol, {}, nil, 0
    resetNotes()
    for i = 1, 81 do
        given[i], grid[i] = puzzle[i], puzzle[i]
        if puzzle[i] == 0 then emptyCount = emptyCount + 1 end
    end
    paint()
end

function Game.Start(level, seed)
    stopJob()
    given, grid, solution, undoStack, selected, emptyCount = nil, nil, nil, {}, nil, 0
    notesMode = false
    resetNotes()
    syncKeyboardCapture()
    refreshTexts()
    paint()
    job, jobLevel, jobSeed = coroutine.create(Game.Generate), level, seed
    runJob()
end

function Game.OnSelect()
    refreshTexts()
    syncKeyboardCapture()
end

function Game.OnShow()
    refreshTexts()
    syncKeyboardCapture()
end

function Game.OnDeselect()
    if type(MG.SetKeyboardCapture) == "function" then pcall(MG.SetKeyboardCapture, false) end
end

function Game.OnHide()
    if type(MG.SetKeyboardCapture) == "function" then pcall(MG.SetKeyboardCapture, false) end
end

function Game.OnCombatStart()
    -- Do not clear MiniGames' keyCaptureWanted; MiniGames suspends & restores capture on combat end!
end

function Game.OnRetire()
    stopJob()
end

function Game.Status()
    if not grid then return T("generating") end
    return string.format(T("st_cells"), emptyCount or 0, MG.Clock(MG.Elapsed()))
end

local function pack(list)
    local out = {}
    for i = 1, 81 do out[i] = tostring(list[i]) end
    return table.concat(out)
end

local function packNotes()
    if not notes then return nil end
    local out = {}
    for i = 1, 81 do
        local mask = 0
        local bit = 1
        local cn = notes[i]
        for d = 1, 9 do
            if cn and cn[d] then mask = mask + bit end
            bit = bit * 2
        end
        out[i] = mask
    end
    return out
end

local function unpackNotes(raw)
    resetNotes()
    if type(raw) ~= "table" then return end
    for i = 1, 81 do
        local mask = floor(tonumber(raw[i]) or 0)
        if mask > 0 and mask < 512 then
            local rem = mask
            for d = 1, 9 do
                if rem % 2 == 1 then notes[i][d] = true end
                rem = floor(rem / 2)
            end
        end
    end
end

local function unpackBoard(text)
    if type(text) ~= "string" or #text ~= 81 or text:find("[^0-9]") then return nil end
    local out = {}
    for i = 1, 81 do out[i] = text:byte(i) - 48 end
    return out
end

function Game.Save()
    if not grid then return nil end
    return {
        given = pack(given),
        grid = pack(grid),
        solution = (type(solution) == "table" and #solution == 81) and pack(solution) or nil,
        notes = packNotes(),
        selected = selected,
    }
end

function Game.Load(t, level)
    if type(t) ~= "table" then return false end
    local g, c = unpackBoard(t.given), unpackBoard(t.grid)
    if not (g and c) then return false end
    local empty = 0
    for i = 1, 81 do
        if g[i] ~= 0 and c[i] ~= g[i] then return false end
        if c[i] == 0 then empty = empty + 1 end
    end
    stopJob()
    given, grid, undoStack, emptyCount = g, c, {}, empty
    solution = t.solution and unpackBoard(t.solution) or nil
    unpackNotes(t.notes)
    local sel = tonumber(t.selected)
    selected = (sel and sel >= 1 and sel <= 81 and sel == floor(sel)) and sel or nil
    refreshTexts()
    paint()
    return true
end

MG.Register(Game)
