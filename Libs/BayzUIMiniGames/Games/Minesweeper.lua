local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames

if not MG or MG.owner ~= ADDON_NAME then return end
local T = MG.T

local Game = { key = "mines", levels = { "easy", "normal", "hard" }, supportsDaily = true }
local CONFIG = {
    easy   = { cols = 9,  rows = 9,  mines = 10 },
    normal = { cols = 12, rows = 12, mines = 24 },
    hard   = { cols = 14, rows = 12, mines = 36 },
}
local MAX_CELLS = 14 * 12
local BOARD_PAD = 8

local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local TEX_STAGE_BG = MEDIA .. "StageBg"
local TEX_TILE_RAISED = MEDIA .. "MineTileRaised"
local TEX_TILE_OPEN = MEDIA .. "MineTileOpen"
local TEX_ORC_BOMB = MEDIA .. "OrcBomb"
local TEX_FLAG = MEDIA .. "FlagIcon"
local TEX_HIT_GLOW = MEDIA .. "HitGlow"
local TEX_HIT_RING = MEDIA .. "HitRing"

local NUMBER_COLORS = {
    { 0.34, 0.80, 1.00 }, -- 1: electric sky blue
    { 0.32, 0.94, 0.54 }, -- 2: neon emerald
    { 1.00, 0.38, 0.36 }, -- 3: arcade crimson-coral
    { 0.76, 0.54, 1.00 }, -- 4: electric violet
    { 1.00, 0.74, 0.24 }, -- 5: radiant amber-gold
    { 0.26, 0.96, 0.92 }, -- 6: neon aqua-cyan
    { 0.95, 0.97, 1.00 }, -- 7: crisp ice-white
    { 1.00, 0.90, 0.55 }, -- 8: bright gold-cream
}

local boardFrame
local cells = {}
local cfg, mines, revealed, flagged, counts
local revealedCount, flagCount, placed, gameLost, dailySeed
local chordPreview = {}
local orcSize, flagSize = 39, 32

local function playSfx(file)
    if type(MG.IsMuted) == "function" and MG.IsMuted() then return end
    local path = MEDIA .. "SFX\\" .. file
    if type(MG.PlaySFX) == "function" then
        pcall(MG.PlaySFX, path)
        return
    end
    local fn = rawget(_G, "PlaySoundFile")
    if type(fn) == "function" then
        pcall(fn, path, "SFX")
    end
end

local function clearChordPreview()
    for i = 1, #chordPreview do
        local c = chordPreview[i]
        if c and c.chordHL then c.chordHL:Hide() end
    end
    chordPreview = {}
end

local function makeRim(parent, layer, subLevel, inset, thick)
    local edges = {}
    local top = parent:CreateTexture(nil, layer, nil, subLevel)
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
    top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -inset)
    top:SetHeight(thick)
    edges[1] = top

    local bottom = parent:CreateTexture(nil, layer, nil, subLevel)
    bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset)
    bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
    bottom:SetHeight(thick)
    edges[2] = bottom

    local left = parent:CreateTexture(nil, layer, nil, subLevel)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -(inset + thick))
    left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", inset, inset + thick)
    left:SetWidth(thick)
    edges[3] = left

    local right = parent:CreateTexture(nil, layer, nil, subLevel)
    right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -(inset + thick))
    right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset + thick)
    right:SetWidth(thick)
    edges[4] = right

    return edges
end

local function setRimColor(edges, r, g, b, a, blend)
    for k = 1, 4 do
        edges[k]:SetColorTexture(r, g, b, a)
        if blend then edges[k]:SetBlendMode(blend) end
    end
end

local function setRimShown(edges, show)
    for k = 1, 4 do
        edges[k]:SetShown(show)
    end
end

local function neighbors(i)
    local out = {}
    local c = (i - 1) % cfg.cols
    local r = math.floor((i - 1) / cfg.cols)
    for dr = -1, 1 do
        for dc = -1, 1 do
            if not (dr == 0 and dc == 0) then
                local nr, nc = r + dr, c + dc
                if nr >= 0 and nr < cfg.rows and nc >= 0 and nc < cfg.cols then
                    out[#out + 1] = nr * cfg.cols + nc + 1
                end
            end
        end
    end
    return out
end

local function applyHover(b)
    if not revealed then return end
    local i = b.index
    local showHover = b.hovered and not revealed[i] and not MG.IsFinished()
    if showHover then
        b.tile:SetVertexColor(1.0, 1.0, 1.0, 1)
        b.hoverTex:Show()
        setRimShown(b.hoverRim, true)
    else
        if not revealed[i] then
            b.tile:SetVertexColor(0.92, 0.95, 1.0, 1)
        end
        b.hoverTex:Hide()
        setRimShown(b.hoverRim, false)
    end
end

local function clearAllHover()
    for i = 1, MAX_CELLS do
        local b = cells[i]
        if b then
            b.hovered = false
            if revealed and not revealed[i] then
                b.tile:SetVertexColor(0.92, 0.95, 1.0, 1)
            end
            b.hoverTex:Hide()
            setRimShown(b.hoverRim, false)
        end
    end
end

local function paint(i)
    local b = cells[i]
    local baseLevel = Game.area and (Game.area:GetFrameLevel() + 2) or 2
    b.icon:Hide()
    b.boomBg:Hide()
    b.boomGlow:Hide()
    b.boomRing:Hide()
    if b.wrongX then b.wrongX:Hide() end
    b.text:SetText("")
    b:SetFrameLevel(baseLevel)

    if revealed[i] then
        b.tile:SetTexture(TEX_TILE_OPEN)
        b.tile:SetVertexColor(1, 1, 1, 1)
        b.hoverTex:Hide()
        setRimShown(b.hoverRim, false)
        if mines[i] then
            b.icon:SetTexture(TEX_ORC_BOMB)
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetSize(orcSize, orcSize)
            b.icon:SetVertexColor(1, 1, 1, 1)
            b.icon:Show()
            if b.boom then
                b:SetFrameLevel(baseLevel + 3)
                b.boomBg:SetColorTexture(0.92, 0.16, 0.10, 0.76)
                b.boomBg:Show()
                b.boomGlow:SetVertexColor(1.00, 0.44, 0.14, 0.96)
                b.boomGlow:Show()
                b.boomRing:SetVertexColor(1.00, 0.28, 0.16, 0.92)
                b.boomRing:Show()
            else
                b.boomBg:SetColorTexture(0.46, 0.08, 0.10, 0.52)
                b.boomBg:Show()
                b.boomGlow:SetVertexColor(0.95, 0.22, 0.18, 0.45)
                b.boomGlow:Show()
            end
        else
            local n = counts[i]
            if n > 0 then
                local c = NUMBER_COLORS[n]
                b.text:SetText(n)
                b.text:SetTextColor(c[1], c[2], c[3])
            end
        end
    else
        b.tile:SetTexture(TEX_TILE_RAISED)
        if flagged[i] then
            b.icon:SetTexture(TEX_FLAG)
            b.icon:SetTexCoord(0, 1, 0, 1)
            b.icon:SetSize(flagSize, flagSize)
            b.icon:SetVertexColor(1, 1, 1, 1)
            b.icon:Show()
            if gameLost and not mines[i] then
                b.boomBg:SetColorTexture(0.55, 0.08, 0.10, 0.60)
                b.boomBg:Show()
                if b.wrongX then b.wrongX:Show() end
            end
        end
        applyHover(b)
    end
end

local function placeMines(safe)
    local forbidden = { [safe] = true }
    for _, n in ipairs(neighbors(safe)) do forbidden[n] = true end
    local total = cfg.cols * cfg.rows
    local pool = {}
    for i = 1, total do
        if not forbidden[i] then pool[#pool + 1] = i end
    end
    local rng = (dailySeed and type(MG.MakeRNG) == "function") and MG.MakeRNG(dailySeed) or math.random
    for i = #pool, 2, -1 do
        local j = rng(1, i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    local toPlace = math.min(cfg.mines, #pool)
    for k = 1, toPlace do
        mines[pool[k]] = true
    end
    for i = 1, total do
        local n = 0
        for _, j in ipairs(neighbors(i)) do if mines[j] then n = n + 1 end end
        counts[i] = n
    end
    placed = true
end

local function lose(i)
    gameLost = true
    clearChordPreview()
    local hit = cells[i]
    hit.boom = true
    for j = 1, cfg.cols * cfg.rows do
        if mines[j] and not flagged[j] then
            revealed[j] = true
            paint(j)
        elseif flagged[j] and not mines[j] then
            paint(j)
        end
    end
    playSfx("fail.ogg")
    MG.Lose()
    clearAllHover()
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        hit.boomGlow:SetVertexColor(1.00, 0.68, 0.30, 1.00)
        timer.After(0.18, function()
            if hit.boom and hit.boomGlow:IsShown() then
                hit.boomGlow:SetVertexColor(1.00, 0.40, 0.14, 0.88)
            end
        end)
    end
end

local function reveal(start, playRevealSfx)
    local stack = { start }
    local openedAny = false
    while #stack > 0 do
        local i = table.remove(stack)
        if not revealed[i] and not flagged[i] then
            revealed[i] = true
            revealedCount = revealedCount + 1
            openedAny = true
            paint(i)
            if mines[i] then
                lose(i)
                return
            end
            if counts[i] == 0 then
                for _, j in ipairs(neighbors(i)) do
                    if not revealed[j] then stack[#stack + 1] = j end
                end
            end
        end
    end
    if revealedCount == cfg.cols * cfg.rows - cfg.mines then
        clearChordPreview()
        for j = 1, cfg.cols * cfg.rows do
            if mines[j] and not flagged[j] then
                flagged[j] = true
                flagCount = flagCount + 1
                paint(j)
            end
        end
        MG.Win()
        clearAllHover()
    elseif openedAny and playRevealSfx then
        playSfx("tick.ogg")
    end
end

local function onClick(self, button)
    clearChordPreview()
    if MG.IsFinished() then return end
    local i = self.index
    if button == "RightButton" then
        if revealed[i] then return end
        flagged[i] = not flagged[i] or nil
        flagCount = flagCount + (flagged[i] and 1 or -1)
        playSfx("select.ogg")
        paint(i)
        return
    end

    if flagged[i] and not revealed[i] then return end
    MG.StartClock()
    if not placed then placeMines(i) end
    if revealed[i] then
        local n = 0
        for _, j in ipairs(neighbors(i)) do if flagged[j] then n = n + 1 end end
        if n == counts[i] and n > 0 then
            local anyOpened = false
            for _, j in ipairs(neighbors(i)) do
                if not revealed[j] and not flagged[j] then
                    reveal(j, false)
                    anyOpened = true
                    if MG.IsFinished() then return end
                end
            end
            if anyOpened then playSfx("tick.ogg") end
        end
        return
    end
    if flagged[i] then return end
    reveal(i, true)
end

local function onMouseDown(self, button)
    if button ~= "LeftButton" or MG.IsFinished() or not revealed then return end
    local i = self.index
    if revealed[i] and (counts[i] or 0) > 0 then
        clearChordPreview()
        for _, j in ipairs(neighbors(i)) do
            if not revealed[j] and not flagged[j] and cells[j] and cells[j].chordHL then
                cells[j].chordHL:Show()
                chordPreview[#chordPreview + 1] = cells[j]
            end
        end
    end
end

local function onMouseUp()
    clearChordPreview()
end

local function onEnter(self)
    self.hovered = true
    applyHover(self)
end

local function onLeave(self)
    self.hovered = false
    applyHover(self)
    clearChordPreview()
end

function Game.Build(area)
    local stageBg = area:CreateTexture(nil, "BACKGROUND", nil, -8)
    stageBg:SetAllPoints(area)
    stageBg:SetTexture(TEX_STAGE_BG)
    stageBg:SetVertexColor(0.36, 0.44, 0.54, 0.94)

    local topAccent = area:CreateTexture(nil, "BACKGROUND", nil, -7)
    topAccent:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    topAccent:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, 0)
    topAccent:SetHeight(1)
    topAccent:SetColorTexture(0.294, 0.784, 0.910, 0.45)

    boardFrame = CreateFrame("Frame", nil, area)
    boardFrame:SetFrameLevel(area:GetFrameLevel() + 1)

    local rim = boardFrame:CreateTexture(nil, "BACKGROUND", nil, 0)
    rim:SetAllPoints(boardFrame)
    rim:SetColorTexture(0.294, 0.784, 0.910, 0.78)

    local ink = boardFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    ink:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 1, -1)
    ink:SetPoint("BOTTOMRIGHT", boardFrame, "BOTTOMRIGHT", -1, 1)
    ink:SetColorTexture(0.04, 0.06, 0.09, 1)

    local bg = boardFrame:CreateTexture(nil, "BACKGROUND", nil, 2)
    bg:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", boardFrame, "BOTTOMRIGHT", -2, 2)
    bg:SetTexture(TEX_STAGE_BG)
    bg:SetVertexColor(0.54, 0.66, 0.78, 1)

    local topGlow = boardFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    topGlow:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 2, -2)
    topGlow:SetPoint("TOPRIGHT", boardFrame, "TOPRIGHT", -2, -2)
    topGlow:SetHeight(1)
    topGlow:SetColorTexture(0.46, 0.90, 1.00, 0.55)

    local well = boardFrame:CreateTexture(nil, "BORDER", nil, 0)
    well:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", BOARD_PAD - 1, -(BOARD_PAD - 1))
    well:SetPoint("BOTTOMRIGHT", boardFrame, "BOTTOMRIGHT", -(BOARD_PAD - 1), BOARD_PAD - 1)
    well:SetColorTexture(0.03, 0.05, 0.07, 0.95)

    for i = 1, MAX_CELLS do
        local b = CreateFrame("Button", nil, area)
        b:SetFrameLevel(area:GetFrameLevel() + 2)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        b.tile = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.tile:SetAllPoints(b)
        b.tile:SetTexture(TEX_TILE_RAISED)

        b.boomBg = b:CreateTexture(nil, "BORDER", nil, 0)
        b.boomBg:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.boomBg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.boomBg:Hide()

        b.hoverTex = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.hoverTex:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.hoverTex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.hoverTex:SetColorTexture(0.24, 0.44, 0.58, 0.38)
        b.hoverTex:SetBlendMode("ADD")
        b.hoverTex:Hide()

        b.chordHL = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.chordHL:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.chordHL:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.chordHL:SetColorTexture(1.00, 0.85, 0.28, 0.34)
        b.chordHL:SetBlendMode("ADD")
        b.chordHL:Hide()

        b.hoverRim = makeRim(b, "ARTWORK", 1, 1, 1)
        setRimColor(b.hoverRim, 0.52, 0.92, 1.00, 0.72, "ADD")
        setRimShown(b.hoverRim, false)

        b.boomGlow = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.boomGlow:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.boomGlow:SetTexture(TEX_HIT_GLOW)
        b.boomGlow:SetBlendMode("ADD")
        b.boomGlow:Hide()

        b.boomRing = b:CreateTexture(nil, "OVERLAY", nil, 1)
        b.boomRing:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.boomRing:SetTexture(TEX_HIT_RING)
        b.boomRing:SetBlendMode("ADD")
        b.boomRing:Hide()

        b.icon = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.icon:Hide()

        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        b.text:SetPoint("CENTER", 0, 0)
        MG.StyleText(b.text, "heavy")

        b.wrongX = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        b.wrongX:SetPoint("CENTER", 0, 0)
        b.wrongX:SetText("X")
        b.wrongX:SetTextColor(1.00, 0.24, 0.24, 1)
        MG.StyleText(b.wrongX, "heavy", 20)
        b.wrongX:Hide()

        b.index = i
        b.hovered = false
        b:SetScript("OnClick", onClick)
        b:SetScript("OnMouseDown", onMouseDown)
        b:SetScript("OnMouseUp", onMouseUp)
        b:SetScript("OnEnter", onEnter)
        b:SetScript("OnLeave", onLeave)
        b:Hide()
        cells[i] = b
    end
end

function Game.Start(level, seed)
    cfg = CONFIG[level] or CONFIG.easy
    mines, revealed, flagged, counts = {}, {}, {}, {}
    revealedCount, flagCount, placed, gameLost = 0, 0, false, false
    dailySeed = seed
    clearChordPreview()
    local area = Game.area
    local margin = (BOARD_PAD + 8) * 2
    local size = math.floor(math.min((area:GetWidth() - margin) / cfg.cols, (area:GetHeight() - margin) / cfg.rows))
    size = math.min(size, 42)
    local gridW = size * cfg.cols
    local gridH = size * cfg.rows
    local offX = math.floor((area:GetWidth() - gridW) / 2)
    local offY = math.floor((area:GetHeight() - gridH) / 2)

    boardFrame:ClearAllPoints()
    boardFrame:SetPoint("TOPLEFT", area, "TOPLEFT", offX - BOARD_PAD, -(offY - BOARD_PAD))
    boardFrame:SetSize(gridW + BOARD_PAD * 2, gridH + BOARD_PAD * 2)
    boardFrame:Show()

    flagSize = math.floor(size * 0.78)
    orcSize = math.floor(size * 0.92 + 0.5)
    local glowSize = math.floor(size * 1.44)
    local ringSize = math.floor(size * 1.18)
    local fontSize = math.max(14, math.min(23, math.floor(size * 0.56 + 0.5)))
    local total = cfg.cols * cfg.rows

    for i = 1, MAX_CELLS do
        local b = cells[i]
        b.boom = nil
        b.hovered = false
        if b.chordHL then b.chordHL:Hide() end
        if i <= total then
            local c = (i - 1) % cfg.cols
            local r = math.floor((i - 1) / cfg.cols)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", area, "TOPLEFT", offX + c * size, -(offY + r * size))
            b:SetSize(size, size)
            b.icon:SetSize(flagSize, flagSize)
            b.boomGlow:SetSize(glowSize, glowSize)
            b.boomRing:SetSize(ringSize, ringSize)
            MG.StyleText(b.text, "heavy", fontSize)
            if b.wrongX then MG.StyleText(b.wrongX, "heavy", fontSize) end
            counts[i] = 0
            paint(i)
            b:Show()
        else
            b:Hide()
        end
    end
end

function Game.OnHide()
    clearChordPreview()
end

function Game.OnDeselect()
    clearChordPreview()
end

function Game.Status()
    return string.format(T("st_mines"), (cfg and cfg.mines or 0) - (flagCount or 0), MG.Clock(MG.Elapsed()))
end

function Game.Save()
    if not (cfg and mines and revealed and flagged) then return nil end
    local t = { mines = {}, revealed = {}, flagged = {}, placed = placed, gameLost = gameLost }
    for i = 1, cfg.cols * cfg.rows do
        if mines[i] then t.mines[#t.mines + 1] = i end
        if revealed[i] then t.revealed[#t.revealed + 1] = i end
        if flagged[i] then t.flagged[#t.flagged + 1] = i end
    end
    return t
end

function Game.Load(t, level)
    if type(t) ~= "table" then return false end
    if type(t.mines) ~= "table" or type(t.revealed) ~= "table" or type(t.flagged) ~= "table" then
        return false
    end
    local targetCfg = CONFIG[level] or CONFIG.easy
    local total = targetCfg.cols * targetCfg.rows
    local newPlaced = t.placed and true or false
    local newMines, mineCount = {}, 0
    for _, rawIdx in ipairs(t.mines) do
        local idx = tonumber(rawIdx)
        if not idx or idx < 1 or idx > total or math.floor(idx) ~= idx then return false end
        if not newMines[idx] then
            newMines[idx] = true
            mineCount = mineCount + 1
        end
    end
    if newPlaced and mineCount ~= targetCfg.mines then return false end
    if not newPlaced and mineCount > 0 then return false end

    local newRevealed, newRevealedCount = {}, 0
    for _, rawIdx in ipairs(t.revealed) do
        local idx = tonumber(rawIdx)
        if not idx or idx < 1 or idx > total or math.floor(idx) ~= idx then return false end
        if not newRevealed[idx] then
            newRevealed[idx] = true
            if not newMines[idx] then newRevealedCount = newRevealedCount + 1 end
        end
    end
    if not newPlaced and newRevealedCount > 0 then return false end

    local newFlagged, newFlagCount = {}, 0
    for _, rawIdx in ipairs(t.flagged) do
        local idx = tonumber(rawIdx)
        if not idx or idx < 1 or idx > total or math.floor(idx) ~= idx then return false end
        if newRevealed[idx] then return false end
        if not newFlagged[idx] then
            newFlagged[idx] = true
            newFlagCount = newFlagCount + 1
        end
    end

    Game.Start(level)
    mines = newMines
    revealed = newRevealed
    revealedCount = newRevealedCount
    flagged = newFlagged
    flagCount = newFlagCount
    placed = newPlaced
    gameLost = t.gameLost and true or false
    for i = 1, total do
        local n = 0
        if placed then
            for _, j in ipairs(neighbors(i)) do if mines[j] then n = n + 1 end end
        end
        counts[i] = n
        paint(i)
    end
    return true
end

MG.Register(Game)
