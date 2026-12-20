local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames

if not MG or MG.owner ~= ADDON_NAME then return end
local T = MG.T

local Game = { key = "memory", levels = { "easy", "normal" }, supportsDaily = true }
local CONFIG = { easy = { cols = 4, rows = 4 }, normal = { cols = 6, rows = 4 } }
local MAX_CARDS = 24
local BOARD_PAD = 8

local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local TEX_STAGE_BG = MEDIA .. "StageBg"
local TEX_CARD_BACK = MEDIA .. "CardBack"
local TEX_CARD_FRONT = MEDIA .. "CardFront"
local TEX_CARD_MATCHED = MEDIA .. "CardMatched"
local TEX_HIT_GLOW = MEDIA .. "HitGlow"

local PICTURES = {
    MEDIA .. "Char_01", -- 1: Bomb Orc
    MEDIA .. "Char_02", -- 2: Murloc
    MEDIA .. "Char_03", -- 3: Candle Kobold
    MEDIA .. "Char_04", -- 4: Baby Gryphon
    MEDIA .. "Char_05", -- 5: Tauren
    MEDIA .. "Char_06", -- 6: Gnome Mage
    MEDIA .. "Char_07", -- 7: Dwarf Hunter
    MEDIA .. "Char_08", -- 8: Undead Rogue
    MEDIA .. "Char_09", -- 9: Fire Imp
    MEDIA .. "Char_10", -- 10: Baby Red Dragon
    MEDIA .. "Char_11", -- 11: Human King
    MEDIA .. "Char_12", -- 12: Elf Queen
}

local boardFrame, streakBanner, streakFS
local cards = {}
local cfg, deck, matched, first, second, locked, tries, pairsLeft
local flipSeq, streak, streakSeq = 0, 0, 0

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

local function showStreakToast(count)
    if not (streakBanner and streakFS) or count < 2 then return end
    streakSeq = streakSeq + 1
    local mySeq = streakSeq
    streakFS:SetText(string.format(T("streakFmt"), count))
    if count >= 4 then
        streakFS:SetTextColor(1.00, 0.85, 0.23, 1)
    else
        streakFS:SetTextColor(0.30, 0.86, 0.96, 1)
    end
    streakBanner:Show()
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(1.25, function()
            if streakSeq == mySeq and streakBanner then
                streakBanner:Hide()
            end
        end)
    end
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

local function shuffle(t, rng)
    local r = rng or math.random
    for i = #t, 2, -1 do
        local j = r(1, i)
        t[i], t[j] = t[j], t[i]
    end
end

local function isFaceUp(i)
    return (matched and matched[i]) or first == i or second == i
end

local function applyHover(b)
    local i = b.index
    local showHover = b.hovered and not isFaceUp(i) and not locked and not MG.IsFinished()
    if showHover then
        b.cardTex:SetVertexColor(1.0, 1.0, 1.0, 1)
        b.hoverFill:Show()
        setRimShown(b.hoverRim, true)
    else
        if not isFaceUp(i) then
            b.cardTex:SetVertexColor(0.94, 0.96, 1.0, 1)
        end
        b.hoverFill:Hide()
        setRimShown(b.hoverRim, false)
    end
end

local function refreshAllHover()
    if not cfg then return end
    local count = cfg.cols * cfg.rows
    for i = 1, count do
        applyHover(cards[i])
    end
end

local function paint(i)
    local b = cards[i]
    local face = isFaceUp(i)
    if face then
        local pic = PICTURES[deck[i]] or PICTURES[1]
        b.hoverFill:Hide()
        setRimShown(b.hoverRim, false)
        b.cardTex:SetVertexColor(1, 1, 1, 1)

        if matched[i] then
            b.cardTex:SetTexture(TEX_CARD_MATCHED)
            b.matchGlowTL:Show()
            b.matchGlowBR:Show()
        else
            b.cardTex:SetTexture(TEX_CARD_FRONT)
            b.matchGlowTL:Hide()
            b.matchGlowBR:Hide()
        end

        b.icon:SetTexture(pic)
        b.icon:SetTexCoord(0, 1, 0, 1)
        b.icon:SetVertexColor(1, 1, 1, 1)
        b.icon:Show()
    else
        b.cardTex:SetTexture(TEX_CARD_BACK)
        b.icon:Hide()
        b.matchGlowTL:Hide()
        b.matchGlowBR:Hide()
        applyHover(b)
    end
end

local function onClick(self)
    if MG.IsFinished() or locked then return end
    local i = self.index
    if matched[i] or i == first then return end
    MG.StartClock()
    if not first then
        playSfx("select.ogg")
        first = i
        paint(i)
        return
    end
    second = i
    tries = tries + 1
    paint(i)
    if deck[first] == deck[second] then
        matched[first], matched[second] = true, true
        local a, b = first, second
        first, second = nil, nil
        paint(a)
        paint(b)
        streak = streak + 1
        playSfx("bubble_pop.ogg")
        if streak >= 2 then showStreakToast(streak) end
        pairsLeft = pairsLeft - 1
        if pairsLeft == 0 then
            if streakBanner then streakBanner:Hide() end
            MG.Win({ detail = string.format(T("clearTriesFmt"), tries or 0) })
        end
    else
        streak = 0
        playSfx("miss.ogg")
        locked = true
        refreshAllHover()
        flipSeq = flipSeq + 1
        local seq = flipSeq
        local a, b = first, second
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(0.8, function()
                if seq == flipSeq and not MG.retired and first == a and second == b then
                    first, second, locked = nil, nil, false
                    paint(a)
                    paint(b)
                    refreshAllHover()
                end
            end)
        else
            first, second, locked = nil, nil, false
            paint(a)
            paint(b)
            refreshAllHover()
        end
    end
end

local function onEnter(self)
    self.hovered = true
    applyHover(self)
end

local function onLeave(self)
    self.hovered = false
    applyHover(self)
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
    rim:SetColorTexture(0.26, 0.64, 0.80, 0.75)

    local ink = boardFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    ink:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 1, -1)
    ink:SetPoint("BOTTOMRIGHT", boardFrame, "BOTTOMRIGHT", -1, 1)
    ink:SetColorTexture(0.04, 0.06, 0.09, 1)

    local bg = boardFrame:CreateTexture(nil, "BACKGROUND", nil, 2)
    bg:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", boardFrame, "BOTTOMRIGHT", -2, 2)
    bg:SetTexture(TEX_STAGE_BG)
    bg:SetVertexColor(0.56, 0.68, 0.82, 0.96)

    local topGlow = boardFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    topGlow:SetPoint("TOPLEFT", boardFrame, "TOPLEFT", 2, -2)
    topGlow:SetPoint("TOPRIGHT", boardFrame, "TOPRIGHT", -2, -2)
    topGlow:SetHeight(1)
    topGlow:SetColorTexture(0.45, 0.88, 1.00, 0.50)

    for i = 1, MAX_CARDS do
        local b = CreateFrame("Button", nil, area)
        b:SetFrameLevel(area:GetFrameLevel() + 2)

        b.cardTex = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.cardTex:SetAllPoints(b)
        b.cardTex:SetTexture(TEX_CARD_BACK)

        b.icon = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.icon:Hide()

        b.hoverFill = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.hoverFill:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
        b.hoverFill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
        b.hoverFill:SetColorTexture(0.22, 0.44, 0.62, 0.28)
        b.hoverFill:SetBlendMode("ADD")
        b.hoverFill:Hide()

        b.hoverRim = makeRim(b, "ARTWORK", 2, 2, 2)
        setRimColor(b.hoverRim, 0.46, 0.92, 1.00, 0.72, "ADD")
        setRimShown(b.hoverRim, false)

        b.matchGlowTL = b:CreateTexture(nil, "OVERLAY", nil, 1)
        b.matchGlowTL:SetTexture(TEX_HIT_GLOW)
        b.matchGlowTL:SetBlendMode("ADD")
        b.matchGlowTL:SetVertexColor(1.00, 0.86, 0.36, 0.72)
        b.matchGlowTL:Hide()

        b.matchGlowBR = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.matchGlowBR:SetTexture(TEX_HIT_GLOW)
        b.matchGlowBR:SetBlendMode("ADD")
        b.matchGlowBR:SetVertexColor(1.00, 0.84, 0.34, 0.54)
        b.matchGlowBR:Hide()

        b.index = i
        b.hovered = false
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", onEnter)
        b:SetScript("OnLeave", onLeave)
        b:Hide()
        cards[i] = b
    end

    streakBanner = CreateFrame("Frame", nil, area)
    streakBanner:SetSize(168, 28)
    streakBanner:SetPoint("TOP", area, "TOP", 0, -6)
    streakBanner:SetFrameLevel(area:GetFrameLevel() + 12)
    local sbRim = streakBanner:CreateTexture(nil, "BACKGROUND", nil, 0)
    sbRim:SetAllPoints(streakBanner)
    sbRim:SetColorTexture(1.00, 0.85, 0.23, 0.92)
    local sbBg = streakBanner:CreateTexture(nil, "BACKGROUND", nil, 1)
    sbBg:SetPoint("TOPLEFT", streakBanner, "TOPLEFT", 1, -1)
    sbBg:SetPoint("BOTTOMRIGHT", streakBanner, "BOTTOMRIGHT", -1, 1)
    sbBg:SetColorTexture(0.05, 0.08, 0.12, 0.94)
    streakFS = streakBanner:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    streakFS:SetPoint("CENTER", streakBanner, "CENTER", 0, 0)
    MG.StyleText(streakFS, "heavy", 14)
    streakBanner:Hide()
end

function Game.Start(level, seed)
    flipSeq = flipSeq + 1
    streakSeq = streakSeq + 1
    streak = 0
    if streakBanner then streakBanner:Hide() end
    cfg = CONFIG[level] or CONFIG.easy
    local count = cfg.cols * cfg.rows
    local rng = (seed and type(MG.MakeRNG) == "function") and MG.MakeRNG(seed) or math.random
    local kinds = {}
    for i = 1, #PICTURES do kinds[i] = i end
    shuffle(kinds, rng)
    deck = {}
    for p = 1, count / 2 do
        deck[#deck + 1] = kinds[p]
        deck[#deck + 1] = kinds[p]
    end
    shuffle(deck, rng)
    matched, first, second, locked, tries, pairsLeft = {}, nil, nil, false, 0, count / 2

    local area = Game.area
    local gap = (cfg.cols > 4) and 6 or 8
    local marginX = (BOARD_PAD + 3) * 2
    local marginY = (BOARD_PAD + 6) * 2
    local size = math.floor(math.min(
        (area:GetWidth() - marginX - gap * (cfg.cols - 1)) / cfg.cols,
        (area:GetHeight() - marginY - gap * (cfg.rows - 1)) / cfg.rows
    ))
    size = math.min(size, 90)
    local totalW = size * cfg.cols + gap * (cfg.cols - 1)
    local totalH = size * cfg.rows + gap * (cfg.rows - 1)
    local offX = math.floor((area:GetWidth() - totalW) / 2)
    local offY = math.floor((area:GetHeight() - totalH) / 2)

    boardFrame:ClearAllPoints()
    boardFrame:SetPoint("TOPLEFT", area, "TOPLEFT", offX - BOARD_PAD, -(offY - BOARD_PAD))
    boardFrame:SetSize(totalW + BOARD_PAD * 2, totalH + BOARD_PAD * 2)
    boardFrame:Show()

    local inset = math.max(4, math.floor(size * 0.07 + 0.5))
    local cornerOff = math.max(7, math.floor(size * 0.12))
    local glowTL = math.floor(size * 0.44)
    local glowBR = math.floor(size * 0.36)

    for i = 1, MAX_CARDS do
        local b = cards[i]
        b.hovered = false
        if i <= count then
            local c, r = (i - 1) % cfg.cols, math.floor((i - 1) / cfg.cols)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", area, "TOPLEFT", offX + c * (size + gap), -(offY + r * (size + gap)))
            b:SetSize(size, size)

            b.icon:ClearAllPoints()
            b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
            b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)

            b.matchGlowTL:ClearAllPoints()
            b.matchGlowTL:SetPoint("CENTER", b, "TOPLEFT", cornerOff, -cornerOff)
            b.matchGlowTL:SetSize(glowTL, glowTL)

            b.matchGlowBR:ClearAllPoints()
            b.matchGlowBR:SetPoint("CENTER", b, "BOTTOMRIGHT", -cornerOff, cornerOff)
            b.matchGlowBR:SetSize(glowBR, glowBR)

            paint(i)
            b:Show()
        else
            b:Hide()
        end
    end
end

function Game.OnRetire()
    flipSeq = flipSeq + 1
    streakSeq = streakSeq + 1
end

function Game.Status()
    return string.format(T("st_tries"), tries or 0, MG.Clock(MG.Elapsed()))
end

function Game.Save()
    if not (deck and matched) then return nil end
    local t = { deck = {}, matched = {}, tries = tries or 0 }
    for i, v in ipairs(deck) do t.deck[i] = v end
    for i in pairs(matched) do t.matched[#t.matched + 1] = i end
    return t
end

function Game.Load(t, level)
    if type(t) ~= "table" or type(t.deck) ~= "table" then return false end
    local targetCfg = CONFIG[level] or CONFIG.easy
    local count = targetCfg.cols * targetCfg.rows
    if #t.deck ~= count then return false end

    local newDeck = {}
    local kindCounts = {}
    for i = 1, count do
        local v = tonumber(t.deck[i])
        if not v or v < 1 or v > #PICTURES or math.floor(v) ~= v then return false end
        newDeck[i] = v
        kindCounts[v] = (kindCounts[v] or 0) + 1
    end
    for _, c in pairs(kindCounts) do
        if c ~= 2 then return false end
    end

    local newMatched = {}
    local matchedByKind = {}
    local matchedCount = 0
    if type(t.matched) == "table" then
        for _, rawIdx in ipairs(t.matched) do
            local idx = tonumber(rawIdx)
            if not idx or idx < 1 or idx > count or math.floor(idx) ~= idx then return false end
            if not newMatched[idx] then
                newMatched[idx] = true
                matchedCount = matchedCount + 1
                local k = newDeck[idx]
                matchedByKind[k] = (matchedByKind[k] or 0) + 1
            end
        end
    end
    for _, c in pairs(matchedByKind) do
        if c ~= 2 then return false end
    end

    Game.Start(level)
    deck = newDeck
    matched = newMatched
    tries = math.max(0, math.floor(tonumber(t.tries) or 0))
    pairsLeft = math.max(0, math.floor((count - matchedCount) / 2))
    for i = 1, count do paint(i) end
    return true
end

MG.Register(Game)
