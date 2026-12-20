local ADDON_NAME = ...
local MG = _G.BayzUI_MiniGames

if not MG or MG.owner ~= ADDON_NAME then return end
local T = MG.T
local floor, max, min = math.floor, math.max, math.min

local Game = { key = "solitaire", levels = { "draw1", "draw3" }, supportsDaily = true }

local MEDIA = MG.mediaPath or ("Interface\\AddOns\\" .. tostring(MG.owner or ADDON_NAME) .. "\\Libs\\BayzUIMiniGames\\Media\\")
local TEX_FELT = MEDIA .. "FeltTable"
local TEX_FACE = MEDIA .. "PlayingCardFace"
local TEX_BACK = MEDIA .. "PlayingCardBack"
local TEX_SLOT = MEDIA .. "CardSlot"
local TEX_REFRESH = "Interface\\Buttons\\UI-RefreshButton"
local COURT_TEX = {
    [1]  = "Court_A",
    [11] = "Court_J",
    [12] = "Court_Q",
    [13] = "Court_K",
}
local SUIT_TEX = {
    [1] = MEDIA .. "Suit_1", -- Sapphire Sword (cool/blue)
    [2] = MEDIA .. "Suit_2", -- Ruby Heart Potion (warm/red)
    [3] = MEDIA .. "Suit_3", -- Flame Diamond Gem (warm/red)
    [4] = MEDIA .. "Suit_4", -- Frost Battle Axe (cool/blue)
}

local CARD_W, CARD_H, GAP = 58, 80, 7
local PAD_X, PAD_Y, ROW_GAP = 6, 10, 10
local WASTE_FAN = 16
local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }

local COL_CRIMSON     = { 0.840, 0.145, 0.210 }
local COL_NAVY        = { 0.105, 0.235, 0.480 }
local COL_SLOT_EMBLEM = { 0.920, 0.820, 0.540 }

local buttons, slots = {}, {}
local stock, waste, foundations, tableau
local drawCount, moves, selected
local undoStack = {}
local gameGen = 0
local hintInfo = nil
local undoBtn, hintBtn

local function playSfx(kit)
    if type(MG.PlaySFX) == "function" then
        pcall(MG.PlaySFX, kit)
    end
end

local function clonePileData(pile)
    local out = {}
    for i = 1, #pile do
        local c = pile[i]
        out[i] = { c.suit, c.rank, c.up and 1 or 0 }
    end
    return out
end

local function pushUndo()
    local snap = {
        stock = clonePileData(stock),
        waste = clonePileData(waste),
        foundations = {},
        tableau = {},
        moves = moves,
    }
    for i = 1, 4 do snap.foundations[i] = clonePileData(foundations[i]) end
    for i = 1, 7 do snap.tableau[i] = clonePileData(tableau[i]) end
    if #undoStack >= 80 then table.remove(undoStack, 1) end
    undoStack[#undoStack + 1] = snap
end

local function restorePileData(list)
    local out = {}
    for i = 1, #list do
        local c = list[i]
        out[i] = { suit = c[1], rank = c[2], up = c[3] == 1 }
    end
    return out
end

local function isRed(card) return card.suit == 2 or card.suit == 3 end

local function top(pile) return pile[#pile] end

local function canFoundation(card, pile)
    local t = top(pile)
    if not t then return card.rank == 1 end
    return t.suit == card.suit and card.rank == t.rank + 1
end

local function canTableau(card, pile)
    local t = top(pile)
    if not t then return card.rank == 13 end
    return t.up and isRed(t) ~= isRed(card) and card.rank == t.rank - 1
end

local function flipTops()
    for _, pile in ipairs(tableau) do
        local t = top(pile)
        if t and not t.up then t.up = true end
    end
end

local function won()
    for _, f in ipairs(foundations) do if #f < 13 then return false end end
    return true
end

local function move(pile, index, dest, destKind, skipUndo)
    if pile == dest then return false end
    if destKind ~= "foundation" and destKind ~= "tableau" then return false end
    local card = pile[index]
    if not card or not card.up then return false end
    if destKind == "foundation" then
        if index ~= #pile or not canFoundation(card, dest) then return false end
    elseif not canTableau(card, dest) then
        return false
    end
    if not skipUndo then pushUndo() end
    hintInfo = nil
    for i = index, #pile do dest[#dest + 1] = pile[i] end
    for i = #pile, index, -1 do pile[i] = nil end
    flipTops()
    moves = moves + 1
    MG.StartClock()
    playSfx(destKind == "foundation" and "IG_QUEST_LIST_COMPLETE" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
    return true
end

local function drawFromStock()
    if #stock == 0 and #waste == 0 then return false end
    pushUndo()
    hintInfo = nil
    MG.StartClock()
    if #stock == 0 then
        for i = #waste, 1, -1 do
            local card = waste[i]
            card.up = false
            stock[#stock + 1] = card
            waste[i] = nil
        end
    else
        for _ = 1, drawCount do
            local card = table.remove(stock)
            if not card then break end
            card.up = true
            waste[#waste + 1] = card
        end
    end
    moves = moves + 1
    playSfx("IG_ABILITY_PAGE_TURN")
    return true
end

local function toAnyFoundation(pile, index, skipUndo)
    for _, f in ipairs(foundations) do
        if move(pile, index, f, "foundation", skipUndo) then return true end
    end
    return false
end

local function trySmartMove(pile, index)
    if index == #pile and toAnyFoundation(pile, index) then
        return true
    end
    local card = pile[index]
    if not card or not card.up then return false end
    -- Prefer non-empty tableau targets first
    for _, dest in ipairs(tableau) do
        if dest ~= pile and #dest > 0 and canTableau(card, dest) then
            if move(pile, index, dest, "tableau") then return true end
        end
    end
    -- Then empty tableau column (avoid bouncing a King already at base of a tableau pile)
    local alreadyBaseKing = (card.rank == 13 and index == 1 and pile ~= waste)
    if not alreadyBaseKing then
        for _, dest in ipairs(tableau) do
            if dest ~= pile and #dest == 0 and canTableau(card, dest) then
                if move(pile, index, dest, "tableau") then return true end
            end
        end
    end
    return false
end

local function findHint()
    -- 1. Any card to foundation
    if #waste > 0 then
        local c = waste[#waste]
        for _, f in ipairs(foundations) do
            if canFoundation(c, f) then return { pile = waste, index = #waste } end
        end
    end
    for _, t in ipairs(tableau) do
        if #t > 0 then
            local c = t[#t]
            for _, f in ipairs(foundations) do
                if canFoundation(c, f) then return { pile = t, index = #t } end
            end
        end
    end
    -- 2. Face-up tableau run that uncovers a hidden card (or moves a non-base King to empty slot)
    for _, t in ipairs(tableau) do
        for idx = 1, #t do
            local c = t[idx]
            if c.up then
                local uncovers = (idx > 1 and not t[idx - 1].up)
                local usefulKing = (c.rank == 13 and idx > 1)
                if uncovers or usefulKing then
                    for _, dest in ipairs(tableau) do
                        if dest ~= t and canTableau(c, dest) then
                            return { pile = t, index = idx }
                        end
                    end
                end
                break
            end
        end
    end
    -- 3. Waste top card to tableau
    if #waste > 0 then
        local c = waste[#waste]
        for _, dest in ipairs(tableau) do
            if canTableau(c, dest) then return { pile = waste, index = #waste } end
        end
    end
    -- 4. Draw from stock / recycle waste
    if #stock > 0 or #waste > 0 then
        return { pile = stock, index = #stock }
    end
    return nil
end

local function canAutoFinish()
    if #stock > 0 or #waste > 0 then return false end
    for _, pile in ipairs(tableau) do
        for _, card in ipairs(pile) do if not card.up then return false end end
    end
    return not won()
end

local render

local function paintCard(b, card, x, y, level, clickable)
    b.card = card
    b.clickable = clickable and true or false
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", Game.area, "TOPLEFT", x, -y)
    b:SetFrameLevel(Game.area:GetFrameLevel() + 2 + level)
    if card.up then
        b.art:SetTexture(TEX_FACE)
        b.art:SetVertexColor(1, 1, 1, 1)
        local c = isRed(card) and COL_CRIMSON or COL_NAVY
        local suitTex = SUIT_TEX[card.suit] or SUIT_TEX[1]
        b.corner:SetText(RANKS[card.rank])
        b.corner:SetTextColor(c[1], c[2], c[3], 1)
        b.corner:Show()
        b.suitIcon:SetTexture(suitTex)
        b.suitIcon:SetVertexColor(1, 1, 1, 1)
        b.suitIcon:Show()
        b.suitStrip:SetColorTexture(c[1], c[2], c[3], 0.42)
        b.suitStrip:Show()
        local courtName = COURT_TEX[card.rank]
        if courtName then
            b.court:SetTexture(MEDIA .. courtName)
            b.court:SetVertexColor(1, 1, 1, 1)
            b.court:Show()
            b.centerIcon:Hide()
        else
            b.court:Hide()
            b.centerIcon:SetTexture(suitTex)
            b.centerIcon:SetVertexColor(1, 1, 1, 1)
            b.centerIcon:Show()
        end
    else
        b.art:SetTexture(TEX_BACK)
        b.art:SetVertexColor(1, 1, 1, 1)
        b.corner:Hide()
        b.suitIcon:Hide()
        b.suitStrip:Hide()
        b.court:Hide()
        b.centerIcon:Hide()
    end
    local isSel = selected and selected.pile and selected.index and selected.pile[selected.index]
        and card.pileRef == selected.pile and card.indexInPile >= selected.index and true or false
    local isHint = (not isSel) and hintInfo and hintInfo.pile == card.pileRef
        and ((hintInfo.index and card.indexInPile >= hintInfo.index) or (hintInfo.pile == stock and card.indexInPile == #stock))
        and true or false
    local showGlow = isSel or isHint
    b.selBloom:SetShown(showGlow)
    b.selOuter:SetShown(showGlow)
    b.selTint:SetShown(showGlow)
    b.selRim:SetShown(showGlow)
    if isHint then
        b.selOuter:SetVertexColor(0.34, 0.88, 0.64, 0.96)
        b.selRim:SetVertexColor(0.34, 0.94, 0.68, 0.92)
    else
        b.selOuter:SetVertexColor(1.00, 0.84, 0.20, 0.96)
        b.selRim:SetVertexColor(1.00, 0.86, 0.20, 0.92)
    end
    local hovered = b.clickable and not MG.IsFinished() and b.IsMouseOver and b:IsMouseOver() and true or false
    b.hoverSheen:SetShown(hovered)
    b.hoverRim:SetShown(hovered)
    b:Show()
end

local function originX()
    if Game.area and Game.area.GetWidth then
        local w = Game.area:GetWidth()
        if w and w > 0 then
            return max(6, floor((w - (CARD_W * 7 + GAP * 6)) / 2))
        end
    end
    return PAD_X
end

local function slotPos(kind, i)
    local x0 = originX()
    if kind == "stock" then return x0, PAD_Y end
    if kind == "waste" then return x0 + (CARD_W + GAP), PAD_Y end
    if kind == "foundation" then return x0 + (CARD_W + GAP) * (2 + i), PAD_Y end
    return x0 + (CARD_W + GAP) * (i - 1), PAD_Y + CARD_H + ROW_GAP
end

render = function()
    local used = 0
    local function place(card, pile, index, x, y, level, clickable)
        used = used + 1
        card.pileRef, card.indexInPile = pile, index
        paintCard(buttons[used], card, x, y, level, clickable)
    end
    for _, s in ipairs(slots) do s:Show() end

    local sx, sy = slotPos("stock")
    if #stock > 0 then place(stock[#stock], stock, #stock, sx, sy, 1, true) end

    local wx, wy = slotPos("waste")
    local first = max(1, #waste - (drawCount == 3 and 2 or 0))
    for i = first, #waste do
        place(waste[i], waste, i, wx + (i - first) * WASTE_FAN, wy, i - first + 1, i == #waste)
    end

    for f = 1, 4 do
        local fx, fy = slotPos("foundation", f)
        local pile = foundations[f]
        if #pile > 0 then place(pile[#pile], pile, #pile, fx, fy, 1, true) end
    end

    local area = Game.area
    local maxBottom = min(378, area:GetHeight() - 34)
    for t = 1, 7 do
        local pile = tableau[t]
        local tx, ty = slotPos("tableau", t)
        local count = #pile
        local downStep, upStep = 8, 20
        if count > 1 then
            local avail = max(12, maxBottom - ty - CARD_H)
            local downCount, upCount = 0, 0
            for i = 1, count - 1 do
                if pile[i].up then upCount = upCount + 1 else downCount = downCount + 1 end
            end
            if downCount * downStep + upCount * upStep > avail then
                if downCount > 0 and downCount * downStep + upCount * 12 > avail then
                    downStep = max(5, min(8, floor((avail - upCount * 12) / downCount)))
                end
                if upCount > 0 then
                    upStep = max(8, min(20, floor((avail - downCount * downStep) / upCount)))
                else
                    downStep = max(5, min(8, floor(avail / downCount)))
                end
                local span = downCount * downStep + upCount * upStep
                if span > avail and span > 0 then
                    local ratio = avail / span
                    downStep = max(3, floor(downStep * ratio))
                    upStep = max(5, floor(upStep * ratio))
                end
            end
        end
        local y = ty
        local maxY = maxBottom - CARD_H
        for i, card in ipairs(pile) do
            place(card, pile, i, tx, min(y, maxY), i, card.up)
            y = y + (card.up and upStep or downStep)
        end
    end
    for i = used + 1, #buttons do
        local b = buttons[i]
        b:Hide()
        b.card = nil
        b.clickable = nil
        b.court:Hide()
        b.suitIcon:Hide()
        b.suitStrip:Hide()
        b.centerIcon:Hide()
        b.hoverSheen:Hide()
        b.hoverRim:Hide()
    end

    local extra = MG.ExtraButton()
    if extra and Game.area:IsShown() then extra:SetShown(canAutoFinish()) end
    if undoBtn and undoBtn.SetEnabled then
        undoBtn:SetEnabled(#undoStack > 0 and not MG.IsFinished())
    end
end

local function doUndo()
    if MG.IsFinished() or #undoStack == 0 then return false end
    local snap = table.remove(undoStack)
    if not snap then return false end
    gameGen = gameGen + 1
    stock = restorePileData(snap.stock)
    waste = restorePileData(snap.waste)
    foundations = {}
    for i = 1, 4 do foundations[i] = restorePileData(snap.foundations[i]) end
    tableau = {}
    for i = 1, 7 do tableau[i] = restorePileData(snap.tableau[i]) end
    moves = tonumber(snap.moves) or 0
    selected = nil
    hintInfo = nil
    playSfx("IG_ABILITY_PAGE_TURN")
    render()
    return true
end

local function doHint()
    if MG.IsFinished() then return false end
    selected = nil
    hintInfo = findHint()
    if hintInfo then
        playSfx("IG_MAINMENU_OPTION_CHECKBOX_ON")
        render()
        local myGen = gameGen
        local timer = rawget(_G, "C_Timer")
        if type(timer) == "table" and type(timer.After) == "function" then
            timer.After(2.0, function()
                if gameGen == myGen and hintInfo then
                    hintInfo = nil
                    render()
                end
            end)
        end
        return true
    end
    playSfx("IG_QUEST_LOG_ABANDON_QUEST")
    render()
    return false
end

Game.Undo = doUndo
Game.Hint = doHint

local function pileKind(pile)
    if pile == stock then return "stock" end
    if pile == waste then return "waste" end
    for _, f in ipairs(foundations) do if f == pile then return "foundation" end end
    return "tableau"
end

local function finishCheck()
    render()
    if won() then MG.Win({ detail = string.format(T("clearMovesFmt"), moves or 0) }) end
end

local function clickPile(pile, index)
    if MG.IsFinished() then return end
    local kind = pileKind(pile)
    if kind == "stock" then
        selected = nil
        if drawFromStock() then
            finishCheck()
        else
            render()
        end
        return
    end
    local isShift = type(rawget(_G, "IsShiftKeyDown")) == "function" and IsShiftKeyDown()
    if isShift and index and pile[index] and pile[index].up then
        selected = nil
        if trySmartMove(pile, index) then
            finishCheck()
            return
        end
    end
    if selected then
        local from, fromIndex = selected.pile, selected.index
        if from == pile and fromIndex == index then
            selected = nil
            if trySmartMove(from, fromIndex) then
                finishCheck()
                return
            end
            render()
            return
        end
        selected = nil
        if move(from, fromIndex, pile, kind) then
            finishCheck()
            return
        end
    end

    local card = index and pile[index]
    if card and card.up and (kind == "tableau" or index == #pile) then
        selected = { pile = pile, index = index }
    end
    render()
end

local function onCardClick(self, button)
    local card = self.card
    if not card then return end
    local pile, index = card.pileRef, card.indexInPile
    if button == "RightButton" then
        if MG.IsFinished() then return end
        selected = nil
        if pileKind(pile) ~= "stock" and trySmartMove(pile, index) then
            finishCheck()
        else
            render()
        end
        return
    end
    clickPile(pile, index)
end

local function autoFinish()
    if not canAutoFinish() then return end
    gameGen = gameGen + 1
    local myGen = gameGen
    local function step()
        if myGen ~= gameGen or MG.retired or MG.IsFinished() or not Game.area:IsShown() then return end
        for _, pile in ipairs(tableau) do
            if #pile > 0 and toAnyFoundation(pile, #pile, true) then
                finishCheck()
                if not won() and C_Timer and C_Timer.After then
                    C_Timer.After(0.06, step)
                end
                return
            end
        end
    end
    step()
end

local function onCardEnter(self)
    if self.clickable and not MG.IsFinished() then
        self.hoverSheen:Show()
        self.hoverRim:Show()
    end
end

local function onCardLeave(self)
    self.hoverSheen:Hide()
    self.hoverRim:Hide()
end

function Game.Build(area)
    local oak = area:CreateTexture(nil, "BACKGROUND", nil, -8)
    oak:SetAllPoints(area)
    oak:SetColorTexture(0.14, 0.085, 0.050, 1)

    local trim = area:CreateTexture(nil, "BACKGROUND", nil, -7)
    trim:SetPoint("TOPLEFT", area, "TOPLEFT", 2, -2)
    trim:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -2, 2)
    trim:SetColorTexture(0.76, 0.60, 0.26, 0.82)

    local groove = area:CreateTexture(nil, "BACKGROUND", nil, -6)
    groove:SetPoint("TOPLEFT", area, "TOPLEFT", 3, -3)
    groove:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -3, 3)
    groove:SetColorTexture(0.03, 0.08, 0.06, 1)

    local felt = area:CreateTexture(nil, "BACKGROUND", nil, -5)
    felt:SetPoint("TOPLEFT", area, "TOPLEFT", 3, -3)
    felt:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -3, 3)
    felt:SetTexture(TEX_FELT)

    local divider = area:CreateTexture(nil, "BACKGROUND", nil, -4)
    divider:SetSize(CARD_W * 7 + GAP * 6, 1)
    divider:SetPoint("TOPLEFT", area, "TOPLEFT", originX(), -(PAD_Y + CARD_H + floor(ROW_GAP / 2)))
    divider:SetColorTexture(0.88, 0.74, 0.38, 0.22)

    local function makeSlot(kind, i)
        local s = CreateFrame("Button", nil, area)
        s:SetSize(CARD_W, CARD_H)
        local x, y = slotPos(kind, i)
        s:SetPoint("TOPLEFT", area, "TOPLEFT", x, -y)
        s:SetFrameLevel(area:GetFrameLevel() + 1)
        s.kind, s.i = kind, i

        local bg = s:CreateTexture(nil, "BACKGROUND", nil, 0)
        bg:SetAllPoints(s)
        bg:SetTexture(TEX_SLOT)
        bg:SetAlpha((kind == "foundation" or kind == "stock") and 0.92 or 0.72)

        local hl = s:CreateTexture(nil, "HIGHLIGHT", nil, 0)
        hl:SetAllPoints(s)
        hl:SetTexture(TEX_SLOT)
        hl:SetVertexColor(1.00, 0.88, 0.45, 0.35)

        if kind == "foundation" then
            local emblem = s:CreateTexture(nil, "ARTWORK", nil, 1)
            emblem:SetSize(28, 28)
            emblem:SetPoint("CENTER", 0, -3)
            emblem:SetTexture(SUIT_TEX[i] or SUIT_TEX[1])
            emblem:SetVertexColor(COL_SLOT_EMBLEM[1], COL_SLOT_EMBLEM[2], COL_SLOT_EMBLEM[3], 0.42)

            local ace = s:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            ace:SetPoint("TOPLEFT", 5, -4)
            MG.StyleText(ace, "none", 13)
            if ace.SetShadowOffset then ace:SetShadowOffset(0, 0) end
            ace:SetText("A")
            ace:SetTextColor(COL_SLOT_EMBLEM[1], COL_SLOT_EMBLEM[2], COL_SLOT_EMBLEM[3], 0.42)
        elseif kind == "stock" then
            local t = s:CreateTexture(nil, "ARTWORK", nil, 1)
            t:SetSize(28, 28)
            t:SetPoint("CENTER", 0, 0)
            t:SetTexture(TEX_REFRESH)
            t:SetVertexColor(COL_SLOT_EMBLEM[1], COL_SLOT_EMBLEM[2], COL_SLOT_EMBLEM[3], 0.74)
        elseif kind == "tableau" then
            local king = s:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            king:SetPoint("CENTER", 0, 0)
            MG.StyleText(king, "none", 18)
            if king.SetShadowOffset then king:SetShadowOffset(0, 0) end
            king:SetText("K")
            king:SetTextColor(COL_SLOT_EMBLEM[1], COL_SLOT_EMBLEM[2], COL_SLOT_EMBLEM[3], 0.24)
        end

        s:SetScript("OnClick", function(self)
            local pile
            if self.kind == "stock" then pile = stock
            elseif self.kind == "waste" then pile = waste
            elseif self.kind == "foundation" then pile = foundations[self.i]
            else pile = tableau[self.i] end
            clickPile(pile, nil)
        end)
        slots[#slots + 1] = s
    end
    makeSlot("stock")
    makeSlot("waste")
    for f = 1, 4 do makeSlot("foundation", f) end
    for t = 1, 7 do makeSlot("tableau", t) end

    for i = 1, 52 do
        local b = CreateFrame("Button", nil, area)
        b:SetSize(CARD_W, CARD_H)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        b.shadow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
        b.shadow:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -2)
        b.shadow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
        b.shadow:SetTexture(TEX_FACE)
        b.shadow:SetVertexColor(0, 0, 0, 0.38)

        b.selBloom = b:CreateTexture(nil, "BACKGROUND", nil, -1)
        b.selBloom:SetPoint("TOPLEFT", b, "TOPLEFT", -3, 3)
        b.selBloom:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 3, -3)
        b.selBloom:SetTexture(TEX_FACE)
        b.selBloom:SetVertexColor(1.00, 0.78, 0.14, 0.45)
        if b.selBloom.SetBlendMode then b.selBloom:SetBlendMode("ADD") end
        b.selBloom:Hide()

        b.selOuter = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.selOuter:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
        b.selOuter:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
        b.selOuter:SetTexture(TEX_FACE)
        b.selOuter:SetVertexColor(1.00, 0.84, 0.20, 0.96)
        b.selOuter:Hide()

        b.art = b:CreateTexture(nil, "ARTWORK", nil, 0)
        b.art:SetAllPoints(b)
        b.art:SetTexture(TEX_BACK)

        b.selTint = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.selTint:SetAllPoints(b)
        b.selTint:SetTexture(TEX_FACE)
        b.selTint:SetVertexColor(1.00, 0.88, 0.32, 0.14)
        b.selTint:Hide()

        b.suitStrip = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.suitStrip:SetPoint("TOPLEFT", b, "TOPLEFT", 5, -2)
        b.suitStrip:SetPoint("TOPRIGHT", b, "TOPRIGHT", -5, -2)
        b.suitStrip:SetHeight(2)
        b.suitStrip:Hide()

        b.court = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.court:SetSize(42, 42)
        b.court:SetPoint("BOTTOM", b, "BOTTOM", 0, 7)
        b.court:Hide()

        b.centerIcon = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.centerIcon:SetSize(34, 34)
        b.centerIcon:SetPoint("CENTER", b, "CENTER", 0, -8)
        b.centerIcon:Hide()

        b.suitIcon = b:CreateTexture(nil, "ARTWORK", nil, 3)
        b.suitIcon:SetSize(14, 14)
        b.suitIcon:SetPoint("TOPRIGHT", b, "TOPRIGHT", -4, -4)
        b.suitIcon:Hide()

        b.selRim = b:CreateTexture(nil, "ARTWORK", nil, 4)
        b.selRim:SetAllPoints(b)
        b.selRim:SetTexture(TEX_SLOT)
        b.selRim:SetVertexColor(1.00, 0.86, 0.20, 0.92)
        if b.selRim.SetBlendMode then b.selRim:SetBlendMode("ADD") end
        b.selRim:Hide()

        b.hoverSheen = b:CreateTexture(nil, "ARTWORK", nil, 5)
        b.hoverSheen:SetAllPoints(b)
        b.hoverSheen:SetTexture(TEX_FACE)
        b.hoverSheen:SetVertexColor(1.00, 0.96, 0.82, 0.14)
        if b.hoverSheen.SetBlendMode then b.hoverSheen:SetBlendMode("ADD") end
        b.hoverSheen:Hide()

        b.hoverRim = b:CreateTexture(nil, "ARTWORK", nil, 6)
        b.hoverRim:SetAllPoints(b)
        b.hoverRim:SetTexture(TEX_SLOT)
        b.hoverRim:SetVertexColor(1.00, 0.92, 0.52, 0.55)
        if b.hoverRim.SetBlendMode then b.hoverRim:SetBlendMode("ADD") end
        b.hoverRim:Hide()

        b.corner = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.corner:SetPoint("TOPLEFT", 5, -4)
        MG.StyleText(b.corner, "none", 13)
        if b.corner.SetShadowOffset then b.corner:SetShadowOffset(0, 0) end

        b:SetScript("OnEnter", onCardEnter)
        b:SetScript("OnLeave", onCardLeave)
        b:SetScript("OnClick", onCardClick)
        b:Hide()
        buttons[i] = b
    end

    undoBtn = MG.Button(area, 64, 22, T("undo"), "steel")
    undoBtn:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", 6, 4)
    undoBtn:SetFrameLevel(area:GetFrameLevel() + 4)
    undoBtn:SetScript("OnClick", function() doUndo() end)

    hintBtn = MG.Button(area, 64, 22, T("hint"), "green")
    hintBtn:SetPoint("LEFT", undoBtn, "RIGHT", 6, 0)
    hintBtn:SetFrameLevel(area:GetFrameLevel() + 4)
    hintBtn:SetScript("OnClick", function() doHint() end)
end

function Game.Start(level, seed)
    gameGen = gameGen + 1
    drawCount = (level == "draw3") and 3 or 1
    local rng = (seed and type(MG.MakeRNG) == "function") and MG.MakeRNG(seed) or math.random
    local deck = {}
    for suit = 1, 4 do
        for rank = 1, 13 do deck[#deck + 1] = { suit = suit, rank = rank, up = false } end
    end
    for i = #deck, 2, -1 do
        local j = rng(1, i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    stock, waste = {}, {}
    foundations = { {}, {}, {}, {} }
    tableau = {}
    for t = 1, 7 do
        tableau[t] = {}
        for _ = 1, t do tableau[t][#tableau[t] + 1] = table.remove(deck) end
        tableau[t][#tableau[t]].up = true
    end
    for i = #deck, 1, -1 do stock[#stock + 1] = deck[i] end
    moves, selected, hintInfo = 0, nil, nil
    undoStack = {}
    playSfx("IG_MAINMENU_OPTION_CHECKBOX_ON")
    render()
end

function Game.OnSelect()
    local extra = MG.ExtraButton()
    if extra then
        extra:SetLabel(T("autoFinish"))
        extra:SetScript("OnClick", autoFinish)
    end
    if undoBtn then undoBtn:SetLabel(T("undo")) end
    if hintBtn then hintBtn:SetLabel(T("hint")) end
end

function Game.OnRetire()
    gameGen = gameGen + 1
end

function Game.Status()
    local extra = MG.ExtraButton()
    if extra and Game.area and Game.area:IsShown() then extra:SetShown(canAutoFinish()) end
    return string.format(T("st_moves"), moves or 0, MG.Clock(MG.Elapsed()))
end

local function packPile(pile)
    local out = {}
    for i, card in ipairs(pile) do out[i] = { card.suit, card.rank, card.up and 1 or 0 } end
    return out
end

local function unpackPileValidated(list, seen, countRef)
    if type(list) ~= "table" then return nil end
    local pile = {}
    for i = 1, #list do
        local c = list[i]
        if type(c) ~= "table" then return nil end
        local suit, rank = tonumber(c[1]), tonumber(c[2])
        if not suit or not rank or suit < 1 or suit > 4 or suit ~= floor(suit)
            or rank < 1 or rank > 13 or rank ~= floor(rank) then
            return nil
        end
        local key = suit * 16 + rank
        if seen[key] then return nil end
        seen[key] = true
        countRef.n = countRef.n + 1
        pile[i] = { suit = suit, rank = rank, up = c[3] == 1 }
    end
    return pile
end

function Game.Save()
    if not (stock and waste and foundations and tableau) then return nil end
    local t = { stock = packPile(stock), waste = packPile(waste), foundations = {}, tableau = {}, moves = moves }
    for i = 1, 4 do t.foundations[i] = packPile(foundations[i]) end
    for i = 1, 7 do t.tableau[i] = packPile(tableau[i]) end
    return t
end

function Game.Load(t, level)
    if type(t) ~= "table" then return false end
    if type(t.foundations) ~= "table" or type(t.tableau) ~= "table" then return false end
    local seen, countRef = {}, { n = 0 }
    local newStock = unpackPileValidated(t.stock, seen, countRef)
    local newWaste = unpackPileValidated(t.waste, seen, countRef)
    if not (newStock and newWaste) then return false end
    local newFound, newTab = {}, {}
    for i = 1, 4 do
        newFound[i] = unpackPileValidated(t.foundations[i], seen, countRef)
        if not newFound[i] then return false end
    end
    for i = 1, 7 do
        newTab[i] = unpackPileValidated(t.tableau[i], seen, countRef)
        if not newTab[i] then return false end
    end
    if countRef.n ~= 52 then return false end

    gameGen = gameGen + 1
    drawCount = (level == "draw3") and 3 or 1
    stock, waste, foundations, tableau = newStock, newWaste, newFound, newTab
    moves = max(0, floor(tonumber(t.moves) or 0))
    selected, hintInfo, undoStack = nil, nil, {}
    render()
    return true
end

MG.Register(Game)
