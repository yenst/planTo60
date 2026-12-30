local _, ns = ...

-- Reusable flat UI primitives built in the style of EllesmereUI: plain frames
-- with pixel-perfect 4-strip borders, neutral dark surfaces, and automatic
-- delegation to EllesmereUI's Skinning API when loaded.
local Theme = ns.Theme
local W = {}
ns.W = W

W.FLAT = "Interface\\Buttons\\WHITE8X8"
W.TITLE_BAR_HEIGHT = 25

local CLOSE_ATLAS = "uitools-icon-close"

local trackedFonts = setmetatable({}, { __mode = "k" })
local trackedAccents = {}

-- Helpers -------------------------------------------------------------------

local function hasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function disablePixelSnap(tex)
    if tex.SetSnapToPixelGrid then
        tex:SetSnapToPixelGrid(false)
        tex:SetTexelSnappingBias(0)
    end
end

function W.PixelSize(frame)
    local _, ph = GetPhysicalScreenSize and GetPhysicalScreenSize()
    local perfect = (ph and ph > 0) and (768 / ph) or 1
    local es = (frame and frame.GetEffectiveScale and frame:GetEffectiveScale())
        or (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale())
        or 1
    if type(es) ~= "number" or es <= 0 then
        es = 1
    end
    return perfect / es
end

local function makeBorderStrip(parent, layer, sublevel, r, g, b, a)
    local tex = parent:CreateTexture(nil, layer, nil, sublevel)
    tex:SetColorTexture(r, g, b, a)
    disablePixelSnap(tex)
    return tex
end

function W.Border(frame, color, layer, sublevel)
    local c = color or Theme.border
    local r, g, b, a = c[1], c[2], c[3], c[4] or 1
    layer = layer or "BORDER"
    sublevel = sublevel or 0

    local top = makeBorderStrip(frame, layer, sublevel, r, g, b, a)
    local bottom = makeBorderStrip(frame, layer, sublevel, r, g, b, a)
    local left = makeBorderStrip(frame, layer, sublevel, r, g, b, a)
    local right = makeBorderStrip(frame, layer, sublevel, r, g, b, a)

    local lastPx
    local function snap()
        local px = W.PixelSize(frame)
        if px == lastPx then
            return
        end
        lastPx = px
        top:ClearAllPoints()
        top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        top:SetHeight(px)

        bottom:ClearAllPoints()
        bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
        bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        bottom:SetHeight(px)

        left:ClearAllPoints()
        left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -px)
        left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, px)
        left:SetWidth(px)

        right:ClearAllPoints()
        right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -px)
        right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, px)
        right:SetWidth(px)
    end

    snap()
    if frame.HookScript then
        frame:HookScript("OnShow", snap)
        frame:HookScript("OnSizeChanged", snap)
    end

    local border = { top = top, bottom = bottom, left = left, right = right }
    function border:SetColor(nr, ng, nb, na)
        if type(nr) == "table" then
            nr, ng, nb, na = nr[1], nr[2], nr[3], nr[4]
        end
        na = na or 1
        top:SetColorTexture(nr, ng, nb, na)
        bottom:SetColorTexture(nr, ng, nb, na)
        left:SetColorTexture(nr, ng, nb, na)
        right:SetColorTexture(nr, ng, nb, na)
    end
    function border:SetShown(shown)
        top:SetShown(shown)
        bottom:SetShown(shown)
        left:SetShown(shown)
        right:SetShown(shown)
    end
    return border
end

local function setBorderColor(target, r, g, b, a)
    if type(r) == "table" then
        r, g, b, a = r[1], r[2], r[3], r[4]
    end
    a = a or 1
    if Theme.daylight and not rawget(target, "border") then
        target.border = W.Border(target, { r, g, b, a }, "OVERLAY")
        return
    end
    if target.border and target.border.SetColor then
        target.border:SetColor(r, g, b, a)
        return
    end
    local eui = not Theme.daylight and _G.EllesmereUI
    local pp = eui and (eui.PanelPP or eui.PP)
    if pp and pp.SetBorderColor then
        pp.SetBorderColor(target, r, g, b, a)
    end
end

local function makeSolid(parent, layer, color, sublevel)
    local tex = parent:CreateTexture(nil, layer, nil, sublevel)
    tex:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    tex:SetAllPoints()
    return tex
end

local function makeCloseGlyph(parent, size, restAlpha)
    if hasAtlas(CLOSE_ATLAS) then
        local glyph = parent:CreateTexture(nil, "OVERLAY")
        glyph:SetAtlas(CLOSE_ATLAS, false)
        glyph:SetSize(size, size)
        glyph:SetPoint("CENTER")
        glyph:SetVertexColor(1, 1, 1, restAlpha)
        return glyph, true
    end
    local label = W.Text(parent, size, Theme.muted, "CENTER")
    label:SetPoint("CENTER")
    label:SetText("x")
    return label, false
end

local function applyTextFont(fs, size, explicitFlags)
    local flags = explicitFlags ~= nil and explicitFlags or (Theme.fontFlags or "")
    local useShadow = flags == "" and Theme.fontShadow ~= false
    local eui = not Theme.daylight and _G.EllesmereUI
    if eui and type(eui.PrimeFontShadow) == "function" then
        pcall(eui.PrimeFontShadow, fs, useShadow)
    end
    fs:SetFont(Theme.font, size, flags)
    if not fs:GetFont() then
        fs:SetFont(STANDARD_TEXT_FONT, size, flags)
    end
    if fs.SetShadowOffset then
        if useShadow then
            fs:SetShadowOffset(1, -1)
            if fs.SetShadowColor then
                fs:SetShadowColor(0, 0, 0, 0.85)
            end
        else
            fs:SetShadowOffset(0, 0)
        end
    end
end

Theme.OnChange(function()
    for fs, info in pairs(trackedFonts) do
        applyTextFont(fs, info.size, info.flags)
    end
    for i = 1, #trackedAccents do
        pcall(trackedAccents[i])
    end
end)

-- Typography & lines --------------------------------------------------------

function W.SetFont(fontString, size, flags)
    trackedFonts[fontString] = { size = size, flags = flags }
    applyTextFont(fontString, size, flags)
end

function W.Text(parent, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    W.SetFont(fs, size or 12)
    fs:SetTextColor(unpack(color or Theme.text))
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function W.Line(parent, color)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(unpack(color or Theme.hairline))
    line:SetHeight(W.PixelSize(parent))
    disablePixelSnap(line)
    return line
end

function W.Tooltip(frame, build)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        build(GameTooltip)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Panels --------------------------------------------------------------------

-- Daylight owns the shell. Keep our content, click handlers and dimensions.
local function daylightShell(frame, window)
    local skin = Theme.daylight.Skin
    local options = window and { window = true } or { borderPx = 1, noBevel = true }
    local function redraw()
        if (frame:GetWidth() or 0) > 0 and (frame:GetHeight() or 0) > 0 then skin(frame, options) end
    end
    frame:HookScript("OnSizeChanged", redraw)
    Theme.OnChange(redraw)
    redraw()
end

local PANEL_STYLES = {
    inset = { bg = "inset", border = "border", eui = { inset = true } },
    raised = { bg = "bgRaised", border = "border", eui = {} },
    shade = { bg = "barBg", border = "border", eui = { shade = true } },
    popup = { bg = "popup", border = "borderControl" },
    input = { bg = "input", border = "border" },
}

function W.Panel(parent, styleOrBg, borderColor)
    local frame = CreateFrame("Frame", nil, parent)
    local bgFrame = CreateFrame("Frame", nil, frame)
    bgFrame:SetAllPoints()
    if frame.GetFrameLevel and bgFrame.SetFrameLevel then
        bgFrame:SetFrameLevel(frame:GetFrameLevel() or 0)
    end
    frame.bgFrame = bgFrame

    local spec = type(styleOrBg) == "string" and PANEL_STYLES[styleOrBg] or nil
    local S = Theme.skin
    if Theme.daylight and Theme.daylight.Skin and spec and spec.eui and not borderColor then
        daylightShell(bgFrame, false)
    elseif S and spec and spec.eui and not borderColor then
        S.Panel(bgFrame, spec.eui)
    else
        local fill = (spec and Theme[spec.bg])
            or (type(styleOrBg) == "table" and styleOrBg)
            or Theme.bgRaised
        local edge = borderColor or (spec and Theme[spec.border]) or Theme.border
        bgFrame.bg = makeSolid(bgFrame, "BACKGROUND", fill, -6)
        bgFrame.border = W.Border(bgFrame, edge, "BORDER", -7)
    end

    function frame:SetBorderColor(r, g, b, a)
        setBorderColor(bgFrame, r, g, b, a)
    end
    return frame
end

-- Buttons -------------------------------------------------------------------

local function paintButton(button)
    if button._suiteSkinned then
        button.caption:SetTextColor(unpack(button.selected and Theme.accent or Theme.text))
        if button.selBar then
            button.selBar:SetColorTexture(Theme.accent[1], Theme.accent[2], Theme.accent[3], 0.9)
            button.selBar:SetShown(button.selected)
        end
        return
    end
    local lit = button.selected or button.hover
    button.bg:SetColorTexture(unpack(button.selected and Theme.bgHover or Theme.bgRaised))
    button.border:SetColor(unpack(lit and (button.selected and Theme.accent or Theme.muted) or Theme.borderControl))
    button.caption:SetTextColor(unpack(button.selected and Theme.accent or Theme.text))
end

function W.Button(parent, label, width, height, onClick)
    local native = Theme.daylight and Theme.daylight.Button
    local button = native and native(parent, "", height or 22) or CreateFrame("Button", nil, parent)
    button.selected, button.hover = false, false
    button:SetSize(width, height or 22)

    local S = Theme.skin
    button._suiteSkinned = native ~= nil or S ~= nil
    if button._suiteSkinned then
        if S then S.Button(button) end
        local overlay = CreateFrame("Frame", nil, button)
        overlay:SetAllPoints()
        if button.GetFrameLevel and overlay.SetFrameLevel then
            overlay:SetFrameLevel((button:GetFrameLevel() or 0) + 3)
        end
        button.selBar = overlay:CreateTexture(nil, "OVERLAY")
        button.selBar:SetPoint("BOTTOMLEFT", 2, 1)
        button.selBar:SetPoint("BOTTOMRIGHT", -2, 1)
        button.selBar:SetHeight(2)
        button.selBar:Hide()
    else
        button.bg = makeSolid(button, "BACKGROUND", Theme.bgRaised)
        button.border = W.Border(button, Theme.borderControl, "BORDER")
        button.hoverTex = makeSolid(button, "HIGHLIGHT", Theme.hoverWash)
    end

    button.caption = W.Text(button, 12, Theme.text, "CENTER")
    if not native then button.text = button.caption end
    button.caption:SetPoint("CENTER")
    button.caption:SetText(label)

    button:HookScript("OnEnter", function(self)
        self.hover = true
        paintButton(self)
    end)
    button:HookScript("OnLeave", function(self)
        self.hover = false
        paintButton(self)
    end)
    button:SetScript("OnClick", onClick)
    function button:SetSelected(selected)
        self.selected = selected
        paintButton(self)
    end
    function button:SetLabel(text)
        self.caption:SetText(text)
    end
    trackedAccents[#trackedAccents + 1] = function()
        paintButton(button)
    end
    paintButton(button)
    return button
end

local controlIcons = {
    ["<"] = "Interface\\AddOns\\planTo60\\Media\\Icons\\prev.tga",
    [">"] = "Interface\\AddOns\\planTo60\\Media\\Icons\\next.tga",
    ["+"] = "Interface\\AddOns\\planTo60\\Media\\Icons\\plus.tga",
    ["-"] = "Interface\\AddOns\\planTo60\\Media\\Icons\\minus.tga",
}

function W.ControlButton(parent, symbol, width, height, onClick)
    local button = W.Button(parent, symbol, width, height, onClick)
    if not Theme.skin then
        button.caption:Hide()
        local icon = button:CreateTexture(nil, "OVERLAY")
        icon:SetTexture(controlIcons[symbol])
        icon:SetSize(11, 11)
        icon:SetPoint("CENTER")
        icon:SetAlpha(0.75)
        button:HookScript("OnEnter", function() icon:SetAlpha(1) end)
        button:HookScript("OnLeave", function() icon:SetAlpha(0.75) end)
    end
    return button
end

-- Stepper, toggle, editbox & bar --------------------------------------------

function W.Stepper(parent, width, values, format, get, set)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, 22)
    local value = W.Text(frame, 12, Theme.text, "CENTER")
    value:SetPoint("LEFT", 20, 0)
    value:SetPoint("RIGHT", -20, 0)

    local function indexOf(v)
        local best, bestDiff = 1, math.huge
        for i, candidate in ipairs(values) do
            if math.abs(candidate - v) < bestDiff then
                best, bestDiff = i, math.abs(candidate - v)
            end
        end
        return best
    end
    local function step(delta)
        local i = math.max(1, math.min(#values, indexOf(get()) + delta))
        set(values[i])
        frame:Update()
    end

    local minus = W.ControlButton(frame, "-", 18, 22, function() step(-1) end)
    minus:SetPoint("LEFT")
    local plus = W.ControlButton(frame, "+", 18, 22, function() step(1) end)
    plus:SetPoint("RIGHT")
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta) step(delta) end)

    function frame:Update()
        value:SetText(format(get()))
    end
    frame:Update()
    return frame
end

function W.Range(from, to, by)
    local list = {}
    for v = from, to, by or 1 do
        list[#list + 1] = v
    end
    return list
end

function W.Toggle(parent, label, get, set)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(220, 20)

    local box = CreateFrame("Frame", nil, button)
    box:SetSize(14, 14)
    box:SetPoint("LEFT")
    makeSolid(box, "BACKGROUND", Theme.input)
    local border = W.Border(box, Theme.borderControl, "BORDER")
    local wash = makeSolid(box, "ARTWORK", { 1, 1, 1, 0.10 })
    wash:Hide()
    local check = box:CreateTexture(nil, "OVERLAY")
    check:SetPoint("TOPLEFT", 3, -3)
    check:SetPoint("BOTTOMRIGHT", -3, 3)

    local text = W.Text(button, 12)
    text:SetPoint("LEFT", box, "RIGHT", 8, 0)
    text:SetText(label)

    function button:Update()
        check:SetColorTexture(Theme.accent[1], Theme.accent[2], Theme.accent[3], 1)
        check:SetShown(get())
    end
    button:SetScript("OnClick", function(self)
        set(not get())
        self:Update()
    end)
    button:SetScript("OnEnter", function()
        wash:Show()
        border:SetColor(Theme.accent)
    end)
    button:SetScript("OnLeave", function()
        wash:Hide()
        border:SetColor(Theme.borderControl)
    end)
    trackedAccents[#trackedAccents + 1] = function()
        button:Update()
    end
    button:Update()
    return button
end

function W.EditBox(parent, width, onCommit)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, 22)
    local S = Theme.skin
    if Theme.daylight and Theme.daylight.Skin then
        daylightShell(box, false)
    elseif S and S.EditBox then
        S.EditBox(box)
    else
        makeSolid(box, "BACKGROUND", Theme.input)
        box.border = W.Border(box, Theme.border, "BORDER")
    end
    W.SetFont(box, 12)
    box:SetTextColor(unpack(Theme.text))
    box:SetTextInsets(6, 6, 0, 0)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function(self) setBorderColor(self, Theme.accent) end)
    box:SetScript("OnEditFocusLost", function(self)
        setBorderColor(self, Theme.border)
        if onCommit then
            onCommit(self:GetText())
        end
    end)
    return box
end

function W.Bar(parent, height)
    local holder = W.Panel(parent, "input")
    holder:SetHeight(height)
    local bar = CreateFrame("StatusBar", nil, holder)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(W.FLAT)
    bar:SetMinMaxValues(0, 1)
    local extra = holder:CreateTexture(nil, "ARTWORK")
    extra:SetPoint("TOPLEFT", bar)
    extra:SetPoint("BOTTOMLEFT", bar)
    extra:Hide()
    local function clamp(f)
        return math.max(0, math.min(1, f))
    end
    function holder:SetProgress(fraction, color, extraFraction)
        color = color or Theme.accent
        bar:SetValue(clamp(fraction))
        bar:SetStatusBarColor(unpack(color))
        local total = clamp(fraction + (extraFraction or 0))
        extra:SetShown(total > clamp(fraction))
        extra:SetColorTexture(color[1], color[2], color[3], 0.35)
        extra:SetWidth(math.max(1, bar:GetWidth() * total))
    end
    return holder
end

-- Window --------------------------------------------------------------------

local function buildCloseButton(bar, frame)
    if Theme.daylight and Theme.daylight.Close then
        local button = Theme.daylight.Close(bar, function() frame:Hide() end, 22)
        button:SetPoint("RIGHT", -2, 0)
        return button
    end
    local close = CreateFrame("Button", nil, bar)
    close:SetSize(22, 22)
    close:SetPoint("RIGHT", -2, 0)
    if bar.GetFrameLevel and close.SetFrameLevel then
        close:SetFrameLevel((bar:GetFrameLevel() or 0) + 1)
    end
    local S = Theme.skin
    if S and S.CloseButton then
        S.CloseButton(close)
    else
        local glyph, isTex = makeCloseGlyph(close, 12, 0.72)
        close:SetScript("OnEnter", function()
            if isTex then
                glyph:SetVertexColor(1, 1, 1, 1)
            else
                glyph:SetTextColor(1, 1, 1, 1)
            end
        end)
        close:SetScript("OnLeave", function()
            if isTex then
                glyph:SetVertexColor(1, 1, 1, 0.72)
            else
                glyph:SetTextColor(unpack(Theme.muted))
            end
        end)
    end
    close:SetScript("OnClick", function() frame:Hide() end)
    return close
end

function W.Window(globalName, width, height, title, opts)
    local frame = CreateFrame("Frame", globalName, UIParent)
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:Hide()
    tinsert(UISpecialFrames, globalName)

    local bottomBar = opts and opts.bottomBar or nil
    local S = Theme.skin
    if Theme.daylight and Theme.daylight.Skin then
        daylightShell(frame, true)
    elseif S and S.Shell then
        S.Shell(frame, bottomBar and { bottomBar = bottomBar } or nil)
    else
        makeSolid(frame, "BACKGROUND", Theme.bg, -8)
        local topStrip = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
        topStrip:SetColorTexture(unpack(Theme.barBg))
        topStrip:SetPoint("TOPLEFT")
        topStrip:SetPoint("TOPRIGHT")
        topStrip:SetHeight(W.TITLE_BAR_HEIGHT)
        if bottomBar then
            local botStrip = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
            botStrip:SetColorTexture(unpack(Theme.barBg))
            botStrip:SetPoint("BOTTOMLEFT")
            botStrip:SetPoint("BOTTOMRIGHT")
            botStrip:SetHeight(type(bottomBar) == "number" and bottomBar or 26)
        end
        frame.border = W.Border(frame, Theme.border, "OVERLAY", 6)
    end

    local bar = CreateFrame("Frame", nil, frame)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(W.TITLE_BAR_HEIGHT)
    if frame.GetFrameLevel and bar.SetFrameLevel then
        bar:SetFrameLevel((frame:GetFrameLevel() or 0) + 10)
    end
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() frame:StartMoving() end)
    bar:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

    local topRule = W.Line(bar, Theme.hairline)
    topRule:SetPoint("BOTTOMLEFT")
    topRule:SetPoint("BOTTOMRIGHT")

    local logo = bar:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(ns.ICON)
    logo:SetSize(16, 16)
    logo:SetPoint("LEFT", 8, 0)

    frame.title = W.Text(bar, 13)
    frame.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    local function paintTitle()
        local suffix = title and (Theme.Hex(Theme.muted) .. "  ·  " .. title .. "|r") or ""
        frame.title:SetText(Theme.Hex(Theme.accent) .. ns.TITLE .. "|r" .. suffix)
    end
    paintTitle()
    trackedAccents[#trackedAccents + 1] = paintTitle

    frame.subtitle = W.Text(bar, 11, Theme.muted, "RIGHT")
    frame.subtitle:SetPoint("RIGHT", -30, 0)
    frame.close = buildCloseButton(bar, frame)
    return frame
end
