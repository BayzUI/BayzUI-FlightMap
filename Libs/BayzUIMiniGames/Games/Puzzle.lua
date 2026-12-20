local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames

if not MG or MG.owner ~= ADDON_NAME then return end
local T = MG.T

local Game = { key = "puzzle", levels = { "easy", "normal" }, supportsDaily = true }
local SIZES = { easy = 3, normal = 4 }
local MAX_TILES = 15
local TRAY_PAD = 10

local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local TEX_STAGE_BG = MEDIA .. "StageBg"
local TEX_TILE = MEDIA .. "PuzzleTile"
local TEX_TILE_RIGHT = MEDIA .. "PuzzleTileRight"
local TEX_PUZZLE_EASY = MEDIA .. "PuzzleEasy"
local TEX_PUZZLE_NORMAL = MEDIA .. "PuzzleNormal"
local TEX_HIT_GLOW = MEDIA .. "HitGlow"

local trayFrame, trayOuterRim, trayBezelShine, trayWinRim
local finalTile, finalPic, finalGlow, finalRim
local peekOverlay, peekPic, peekBtn, undoBtn
local tiles = {}
local n, board, blank, moves
local undoStack = {}
local won, winSeq = false, 0
local boardHovered = false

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

local function manhattanDistance(b, size)
    local dist = 0
    local total = size * size
    for pos = 1, total do
        local v = b[pos]
        if v and v > 0 then
            local r1, c1 = math.floor((pos - 1) / size), (pos - 1) % size
            local r2, c2 = math.floor((v - 1) / size), (v - 1) % size
            dist = dist + math.abs(r1 - r2) + math.abs(c1 - c2)
        end
    end
    return dist
end

local function isSolvable(b, size)
    local total = size * size
    local inv, blankPos = 0, total
    for i = 1, total do
        local vi = b[i]
        if vi == 0 then
            blankPos = i
        else
            for j = i + 1, total do
                local vj = b[j]
                if vj > 0 and vi > vj then
                    inv = inv + 1
                end
            end
        end
    end
    if size % 2 == 1 then
        return (inv % 2) == 0
    end
    local blankRowFromBottom = size - math.floor((blankPos - 1) / size)
    return ((inv + blankRowFromBottom) % 2) == 1
end

Game.ManhattanDistance = manhattanDistance
Game.IsSolvable = isSolvable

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

local function rowCol(pos) return math.floor((pos - 1) / n), (pos - 1) % n end

local function currentPic()
    return (n == 3) and TEX_PUZZLE_EASY or TEX_PUZZLE_NORMAL
end

local function isMovable(pos)
    if not (pos and blank and n) or pos == blank then return false end
    local r, c = rowCol(pos)
    local br, bc = rowCol(blank)
    return r == br or c == bc
end

local function applyHover(b)
    local showHover = b.hovered and not won and not MG.IsFinished() and isMovable(b.pos)
    if showHover then
        b.tileTex:SetVertexColor(1.0, 1.0, 1.0, 1)
        b.hoverFill:Show()
        setRimShown(b.hoverRim, true)
    else
        b.tileTex:SetVertexColor(0.95, 0.97, 1.0, 1)
        b.hoverFill:Hide()
        setRimShown(b.hoverRim, false)
    end
end

local function applyTrayWinLook(flash)
    if not trayFrame then return end
    if won then
        if flash then
            trayOuterRim:SetColorTexture(1.00, 0.94, 0.56, 1.00)
            trayBezelShine:SetColorTexture(1.00, 0.98, 0.78, 1.00)
            setRimColor(trayWinRim, 1.00, 0.92, 0.44, 0.96, "ADD")
        else
            trayOuterRim:SetColorTexture(1.00, 0.82, 0.26, 0.98)
            trayBezelShine:SetColorTexture(1.00, 0.92, 0.56, 0.88)
            setRimColor(trayWinRim, 1.00, 0.80, 0.24, 0.62, "ADD")
        end
        setRimShown(trayWinRim, true)
    else
        trayOuterRim:SetColorTexture(0.28, 0.62, 0.78, 0.84)
        trayBezelShine:SetColorTexture(0.46, 0.86, 1.00, 0.45)
        setRimShown(trayWinRim, false)
    end
end

local function applyTileSlice(b, value, picPath)
    local tr, tc = math.floor((value - 1) / n), (value - 1) % n
    b.pic:SetTexture(picPath)
    b.pic:SetTexCoord(tc / n, (tc + 1) / n, tr / n, (tr + 1) / n)
    b.pic:SetVertexColor(1, 1, 1, 1)
end

local function layout()
    local area = Game.area
    local gap = 4
    local botBarH = 30
    local availH = (area:GetHeight() or 412) - botBarH
    local margin = (TRAY_PAD + 8) * 2
    local size = math.floor((math.min(area:GetWidth() or 460, availH) - margin - gap * (n - 1)) / n)
    size = math.min(size, (n == 3) and 112 or 84)
    local total = size * n + gap * (n - 1)
    local offX = math.floor(((area:GetWidth() or 460) - total) / 2)
    local offY = math.floor((availH - total) / 2)

    trayFrame:ClearAllPoints()
    trayFrame:SetPoint("TOPLEFT", area, "TOPLEFT", offX - TRAY_PAD, -(offY - TRAY_PAD))
    trayFrame:SetSize(total + TRAY_PAD * 2, total + TRAY_PAD * 2)
    trayFrame:Show()

    local picPath = currentPic()
    if peekOverlay and peekPic then
        peekOverlay:ClearAllPoints()
        peekOverlay:SetPoint("TOPLEFT", area, "TOPLEFT", offX, -offY)
        peekOverlay:SetSize(total, total)
        peekPic:SetTexture(picPath)
    end
    if undoBtn and undoBtn.SetEnabled then
        undoBtn:SetEnabled(#undoStack > 0 and not won and not MG.IsFinished())
    end
    local glowSize = math.floor(size * 0.36)
    local glowOff = math.max(8, math.floor(size * 0.13))

    for pos = 1, n * n do
        local value = board[pos]
        if value > 0 then
            local b = tiles[value]
            local r, c = rowCol(pos)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", area, "TOPLEFT", offX + c * (size + gap), -(offY + r * (size + gap)))
            b:SetSize(size, size)
            b.pos = pos

            applyTileSlice(b, value, picPath)

            b.homeGlow:ClearAllPoints()
            b.homeGlow:SetPoint("CENTER", b, "TOPRIGHT", -glowOff, -glowOff)
            b.homeGlow:SetSize(glowSize, glowSize)

            if won then
                b.tileTex:SetTexture(TEX_TILE_RIGHT)
                setRimColor(b.homeRim, 1.00, 0.84, 0.32, 0.86)
                setRimShown(b.homeRim, true)
                b.homeGlow:Hide()
                b.badgeRim:Hide()
                b.badgeBg:Hide()
                b.text:Hide()
            else
                local home = value == pos
                b.badgeRim:Show()
                b.badgeBg:Show()
                b.text:Show()
                if home then
                    b.tileTex:SetTexture(TEX_TILE_RIGHT)
                    setRimColor(b.homeRim, 0.30, 0.96, 0.68, 0.92)
                    setRimShown(b.homeRim, true)
                    b.badgeRim:SetColorTexture(0.36, 1.00, 0.74, 0.98)
                    b.badgeBg:SetColorTexture(0.08, 0.44, 0.32, 0.90)
                    b.text:SetTextColor(0.76, 1.00, 0.90)
                    b.homeGlow:Show()
                else
                    b.tileTex:SetTexture(TEX_TILE)
                    setRimShown(b.homeRim, false)
                    b.badgeRim:SetColorTexture(0.34, 0.70, 0.88, 0.82)
                    b.badgeBg:SetColorTexture(0.05, 0.08, 0.13, 0.80)
                    b.text:SetTextColor(0.98, 0.99, 1.00)
                    b.homeGlow:Hide()
                end
            end
            applyHover(b)
        end
    end

    if finalTile then
        finalTile:ClearAllPoints()
        finalTile:SetPoint("TOPLEFT", area, "TOPLEFT", offX + (n - 1) * (size + gap), -(offY + (n - 1) * (size + gap)))
        finalTile:SetSize(size, size)
        finalPic:SetTexture(picPath)
        finalPic:SetTexCoord((n - 1) / n, 1, (n - 1) / n, 1)
        finalGlow:SetSize(math.floor(size * 1.35), math.floor(size * 1.35))
        if won then
            finalTile:Show()
        else
            finalGlow:Hide()
            finalTile:Hide()
        end
    end
    applyTrayWinLook(false)
end

local function solved()
    for pos = 1, n * n - 1 do
        if board[pos] ~= pos then return false end
    end
    return true
end

local function slide(pos, count)
    local r, c = rowCol(pos)
    local br, bc = rowCol(blank)
    if r ~= br and c ~= bc then return false end
    local step
    if r == br then step = (c < bc) and -1 or 1 else step = (r < br) and -n or n end
    while blank ~= pos do
        local from = blank + step
        board[blank], board[from] = board[from], 0
        blank = from
        if count then moves = moves + 1 end
    end
    return true
end

local function triggerWinFlash()
    winSeq = winSeq + 1
    local seq = winSeq
    applyTrayWinLook(true)
    if finalGlow then
        finalGlow:SetVertexColor(1.00, 0.90, 0.42, 0.95)
        finalGlow:Show()
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
        timer.After(0.28, function()
            if seq == winSeq and won then
                applyTrayWinLook(false)
                if finalGlow then finalGlow:Hide() end
            end
        end)
    else
        applyTrayWinLook(false)
        if finalGlow then finalGlow:Hide() end
    end
end

local function pushUndo()
    local snap = { board = {}, blank = blank, moves = moves }
    for i = 1, n * n do snap.board[i] = board[i] end
    if #undoStack >= 100 then table.remove(undoStack, 1) end
    undoStack[#undoStack + 1] = snap
end

local function doSlideAction(pos)
    if MG.IsFinished() or won or not pos then return false end
    if not isMovable(pos) then return false end
    pushUndo()
    if slide(pos, true) then
        MG.StartClock()
        playSfx("tick.ogg")
        if solved() then
            won = true
            if peekOverlay then peekOverlay:Hide() end
            if type(MG.SetKeyboardCapture) == "function" then pcall(MG.SetKeyboardCapture, false) end
            MG.Win({ detail = string.format(T("clearMovesFmt"), moves or 0) })
            layout()
            triggerWinFlash()
        else
            layout()
        end
        return true
    end
    return false
end

local function doUndo()
    if MG.IsFinished() or won or #undoStack == 0 then return false end
    local snap = table.remove(undoStack)
    if not snap then return false end
    for i = 1, n * n do board[i] = snap.board[i] end
    blank = snap.blank
    moves = snap.moves
    playSfx("tick.ogg")
    layout()
    return true
end

Game.Undo = doUndo

local function onClick(self)
    doSlideAction(self.pos)
end

function Game.OnKeyDown(key)
    local focusFn = rawget(_G, "GetCurrentKeyBoardFocus")
    if type(focusFn) == "function" and focusFn() ~= nil then return false end
    if MG.IsFinished() or won or not (board and blank and n) then return false end
    if type(key) ~= "string" then return false end
    local u = key:upper()
    if u == "Z" then
        return doUndo()
    end
    local br, bc = rowCol(blank)
    local target = nil
    if u == "UP" or u == "W" then
        if br < n - 1 then target = blank + n end
    elseif u == "DOWN" or u == "S" then
        if br > 0 then target = blank - n end
    elseif u == "LEFT" or u == "A" then
        if bc < n - 1 then target = blank + 1 end
    elseif u == "RIGHT" or u == "D" then
        if bc > 0 then target = blank - 1 end
    else
        return false
    end
    if target then
        doSlideAction(target)
    end
    return true
end

local function syncHoverCapture(on)
    boardHovered = on and true or false
    if type(MG.SetKeyboardCapture) == "function" then
        pcall(MG.SetKeyboardCapture, boardHovered and not won and not MG.IsFinished())
    end
end

local function onEnter(self)
    self.hovered = true
    applyHover(self)
    syncHoverCapture(true)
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

    trayFrame = CreateFrame("Frame", nil, area)
    trayFrame:SetFrameLevel(area:GetFrameLevel() + 1)

    trayOuterRim = trayFrame:CreateTexture(nil, "BACKGROUND", nil, 0)
    trayOuterRim:SetAllPoints(trayFrame)
    trayOuterRim:SetColorTexture(0.28, 0.62, 0.78, 0.84)

    local outerInk = trayFrame:CreateTexture(nil, "BACKGROUND", nil, 1)
    outerInk:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", 1, -1)
    outerInk:SetPoint("BOTTOMRIGHT", trayFrame, "BOTTOMRIGHT", -1, 1)
    outerInk:SetColorTexture(0.04, 0.06, 0.09, 1)

    local bezel = trayFrame:CreateTexture(nil, "BACKGROUND", nil, 2)
    bezel:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", 2, -2)
    bezel:SetPoint("BOTTOMRIGHT", trayFrame, "BOTTOMRIGHT", -2, 2)
    bezel:SetColorTexture(0.11, 0.16, 0.21, 1)

    trayBezelShine = trayFrame:CreateTexture(nil, "ARTWORK", nil, 0)
    trayBezelShine:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", 2, -2)
    trayBezelShine:SetPoint("TOPRIGHT", trayFrame, "TOPRIGHT", -2, -2)
    trayBezelShine:SetHeight(1)
    trayBezelShine:SetColorTexture(0.46, 0.86, 1.00, 0.45)

    trayWinRim = makeRim(trayFrame, "OVERLAY", 2, 0, 3)
    setRimColor(trayWinRim, 1.00, 0.84, 0.28, 0.90, "ADD")
    setRimShown(trayWinRim, false)

    local pitLip = trayFrame:CreateTexture(nil, "BORDER", nil, 0)
    pitLip:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", TRAY_PAD - 3, -(TRAY_PAD - 3))
    pitLip:SetPoint("BOTTOMRIGHT", trayFrame, "BOTTOMRIGHT", -(TRAY_PAD - 3), TRAY_PAD - 3)
    pitLip:SetColorTexture(0.24, 0.40, 0.50, 0.50)

    local pitGroove = trayFrame:CreateTexture(nil, "BORDER", nil, 1)
    pitGroove:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", TRAY_PAD - 3, -(TRAY_PAD - 3))
    pitGroove:SetPoint("BOTTOMRIGHT", trayFrame, "BOTTOMRIGHT", -(TRAY_PAD - 2), TRAY_PAD - 2)
    pitGroove:SetColorTexture(0.02, 0.03, 0.05, 1)

    local pitBg = trayFrame:CreateTexture(nil, "BORDER", nil, 2)
    pitBg:SetPoint("TOPLEFT", trayFrame, "TOPLEFT", TRAY_PAD - 2, -(TRAY_PAD - 2))
    pitBg:SetPoint("BOTTOMRIGHT", trayFrame, "BOTTOMRIGHT", -(TRAY_PAD - 2), TRAY_PAD - 2)
    pitBg:SetTexture(TEX_STAGE_BG)
    pitBg:SetVertexColor(0.36, 0.46, 0.56, 1)

    local pitTopShadow = trayFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    pitTopShadow:SetPoint("TOPLEFT", pitBg, "TOPLEFT", 0, 0)
    pitTopShadow:SetPoint("TOPRIGHT", pitBg, "TOPRIGHT", 0, 0)
    pitTopShadow:SetHeight(6)
    pitTopShadow:SetColorTexture(0.01, 0.02, 0.04, 0.58)

    local pitLeftShadow = trayFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    pitLeftShadow:SetPoint("TOPLEFT", pitBg, "TOPLEFT", 0, -6)
    pitLeftShadow:SetPoint("BOTTOMLEFT", pitBg, "BOTTOMLEFT", 0, 0)
    pitLeftShadow:SetWidth(5)
    pitLeftShadow:SetColorTexture(0.01, 0.02, 0.04, 0.44)

    for i = 1, MAX_TILES do
        local b = CreateFrame("Button", nil, area)
        b:SetFrameLevel(area:GetFrameLevel() + 2)

        b.tileTex = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.tileTex:SetAllPoints(b)
        b.tileTex:SetTexture(TEX_TILE)

        b.pic = b:CreateTexture(nil, "BORDER", nil, 0)
        b.pic:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
        b.pic:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)

        b.hoverFill = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.hoverFill:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
        b.hoverFill:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
        b.hoverFill:SetColorTexture(0.24, 0.46, 0.62, 0.24)
        b.hoverFill:SetBlendMode("ADD")
        b.hoverFill:Hide()

        b.homeRim = makeRim(b, "ARTWORK", 1, 1, 2)
        setRimColor(b.homeRim, 0.30, 0.96, 0.68, 0.92)
        setRimShown(b.homeRim, false)

        b.hoverRim = makeRim(b, "ARTWORK", 2, 1, 2)
        setRimColor(b.hoverRim, 0.56, 0.94, 1.00, 0.78, "ADD")
        setRimShown(b.hoverRim, false)

        b.homeGlow = b:CreateTexture(nil, "ARTWORK", nil, 3)
        b.homeGlow:SetTexture(TEX_HIT_GLOW)
        b.homeGlow:SetBlendMode("ADD")
        b.homeGlow:SetVertexColor(0.45, 1.00, 0.85, 0.38)
        b.homeGlow:Hide()

        b.badgeRim = b:CreateTexture(nil, "ARTWORK", nil, 4)
        b.badgeRim:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
        b.badgeRim:SetSize(22, 18)
        b.badgeRim:SetColorTexture(0.34, 0.70, 0.88, 0.82)

        b.badgeBg = b:CreateTexture(nil, "ARTWORK", nil, 5)
        b.badgeBg:SetPoint("TOPLEFT", b.badgeRim, "TOPLEFT", 1, -1)
        b.badgeBg:SetPoint("BOTTOMRIGHT", b.badgeRim, "BOTTOMRIGHT", -1, 1)
        b.badgeBg:SetColorTexture(0.05, 0.08, 0.13, 0.80)

        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.text:SetPoint("CENTER", b.badgeBg, "CENTER", 0, 0)
        b.text:SetJustifyH("CENTER")
        b.text:SetWordWrap(false)
        b.text:SetText(i)
        b.text:SetTextColor(0.98, 0.99, 1.00)
        MG.StyleText(b.text, "heavy", 12)

        b.hovered = false
        b:SetScript("OnClick", onClick)
        b:SetScript("OnEnter", onEnter)
        b:SetScript("OnLeave", onLeave)
        b:Hide()
        tiles[i] = b
    end

    finalTile = CreateFrame("Frame", nil, area)
    finalTile:SetFrameLevel(area:GetFrameLevel() + 3)

    local finalTex = finalTile:CreateTexture(nil, "BACKGROUND", nil, 0)
    finalTex:SetAllPoints(finalTile)
    finalTex:SetTexture(TEX_TILE_RIGHT)

    finalPic = finalTile:CreateTexture(nil, "BORDER", nil, 0)
    finalPic:SetPoint("TOPLEFT", finalTile, "TOPLEFT", 3, -3)
    finalPic:SetPoint("BOTTOMRIGHT", finalTile, "BOTTOMRIGHT", -3, 3)

    finalRim = makeRim(finalTile, "ARTWORK", 1, 1, 2)
    setRimColor(finalRim, 1.00, 0.84, 0.32, 0.86)

    finalGlow = finalTile:CreateTexture(nil, "OVERLAY", nil, 2)
    finalGlow:SetPoint("CENTER", finalTile, "CENTER", 0, 0)
    finalGlow:SetTexture(TEX_HIT_GLOW)
    finalGlow:SetBlendMode("ADD")
    finalGlow:SetVertexColor(1.00, 0.90, 0.42, 0.95)
    finalGlow:Hide()

    finalTile:Hide()

    peekOverlay = CreateFrame("Frame", nil, area)
    peekOverlay:SetFrameLevel(area:GetFrameLevel() + 14)
    local pRim = peekOverlay:CreateTexture(nil, "BACKGROUND", nil, 0)
    pRim:SetAllPoints(peekOverlay)
    pRim:SetColorTexture(1.00, 0.85, 0.28, 0.96)
    peekPic = peekOverlay:CreateTexture(nil, "ARTWORK", nil, 1)
    peekPic:SetPoint("TOPLEFT", peekOverlay, "TOPLEFT", 2, -2)
    peekPic:SetPoint("BOTTOMRIGHT", peekOverlay, "BOTTOMRIGHT", -2, 2)
    peekOverlay:Hide()

    peekBtn = MG.Button(area, 86, 24, T("peek"), "gold")
    peekBtn:SetPoint("BOTTOM", area, "BOTTOM", -46, 4)
    peekBtn:SetFrameLevel(area:GetFrameLevel() + 6)
    peekBtn:SetScript("OnMouseDown", function()
        if peekOverlay then peekOverlay:Show() end
    end)
    peekBtn:SetScript("OnMouseUp", function()
        if peekOverlay then peekOverlay:Hide() end
    end)
    peekBtn:HookScript("OnLeave", function()
        if peekOverlay then peekOverlay:Hide() end
    end)
    peekBtn:SetScript("OnHide", function()
        if peekOverlay then peekOverlay:Hide() end
    end)

    undoBtn = MG.Button(area, 76, 24, T("undo"), "steel")
    undoBtn:SetPoint("LEFT", peekBtn, "RIGHT", 8, 0)
    undoBtn:SetFrameLevel(area:GetFrameLevel() + 6)
    undoBtn:SetScript("OnClick", function() doUndo() end)

    area:EnableMouse(true)
    area:HookScript("OnEnter", function() syncHoverCapture(true) end)
    area:HookScript("OnLeave", function() syncHoverCapture(false) end)
end

local function generateShuffledBoard(size, seed)
    local rng = (seed and type(MG.MakeRNG) == "function") and MG.MakeRNG(seed) or math.random
    local total = size * size
    local minDist = (size == 3) and 12 or 24
    local bestB, bestDist = nil, -1

    for _ = 1, 64 do
        local cand = {}
        for i = 1, total - 1 do cand[i] = i end
        cand[total] = 0
        for i = total, 2, -1 do
            local j = rng(1, i)
            cand[i], cand[j] = cand[j], cand[i]
        end
        if not isSolvable(cand, size) then
            -- Swap the first two non-zero tiles to flip inversion parity cleanly
            local a, b
            for i = 1, total do
                if cand[i] ~= 0 then
                    if not a then a = i else b = i break end
                end
            end
            if a and b then cand[a], cand[b] = cand[b], cand[a] end
        end
        local d = manhattanDistance(cand, size)
        if d > bestDist then
            bestB, bestDist = cand, d
        end
        if d >= minDist then
            return cand
        end
    end
    return bestB
end

function Game.Start(level, seed)
    n = SIZES[level] or 3
    won = false
    winSeq = winSeq + 1
    undoStack = {}
    board = generateShuffledBoard(n, seed)
    blank = n * n
    for pos = 1, n * n do
        if board[pos] == 0 then blank = pos break end
    end
    moves = 0
    for i = 1, MAX_TILES do
        local b = tiles[i]
        b.hovered = false
        if i >= n * n then b.pos = nil end
        b:SetShown(i < n * n)
    end
    if finalTile then
        finalGlow:Hide()
        finalTile:Hide()
    end
    if peekOverlay then peekOverlay:Hide() end
    layout()
end

function Game.OnSelect()
    if peekBtn then peekBtn:SetLabel(T("peek")) end
    if undoBtn then undoBtn:SetLabel(T("undo")) end
end

function Game.OnDeselect()
    if peekOverlay then peekOverlay:Hide() end
    syncHoverCapture(false)
end

function Game.OnHide()
    if peekOverlay then peekOverlay:Hide() end
    syncHoverCapture(false)
end

function Game.Status()
    return string.format(T("st_moves"), moves or 0, MG.Clock(MG.Elapsed()))
end

function Game.Save()
    if not board then return nil end
    local t = { board = {}, moves = moves }
    for i, v in ipairs(board) do t.board[i] = v end
    return t
end

function Game.Load(t, level)
    if type(t) ~= "table" or type(t.board) ~= "table" then return false end
    local size = SIZES[level] or 3
    local total = size * size
    if #t.board ~= total then return false end
    local seen = {}
    local cand = {}
    local newBlank = nil
    for i = 1, total do
        local v = tonumber(t.board[i])
        if not v or v < 0 or v >= total or math.floor(v) ~= v or seen[v] then
            return false
        end
        seen[v] = true
        cand[i] = v
        if v == 0 then newBlank = i end
    end
    if not newBlank or not isSolvable(cand, size) then return false end

    Game.Start(level)
    board = cand
    blank = newBlank
    moves = math.max(0, math.floor(tonumber(t.moves) or 0))
    undoStack = {}
    won = solved()
    layout()
    return true
end

MG.Register(Game)
