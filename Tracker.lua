local _, ns = ...

local Theme, W, XP = ns.Theme, ns.W, ns.XP

local Tracker = {}
ns.Tracker = Tracker

local DEFAULT_POS = { point = "TOP", relPoint = "TOP", x = 0, y = -90 }
local frame
local daylight, home, lastScale

local function settings()
    return ns.db.settings
end

local function applyPosition()
    local pos = ns.char.trackerPos or DEFAULT_POS
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

-- Keep the character's position as the default. Daylight applies a saved
-- profile spot in preference to that default, including after a reload.
local function setHome(pos)
    home[1], home[2], home[3], home[4], home[5] = pos.point, UIParent, pos.relPoint, pos.x, pos.y
end

local function savePosition(point, relPoint, x, y)
    local scale = daylight and frame:GetScale() or 1
    ns.char.trackerPos = { point = point, relPoint = relPoint, x = x * scale, y = y * scale }
    if daylight then
        setHome(ns.char.trackerPos)
        if daylight.SaveMover then daylight.SaveMover("tracker") end
    end
end

local function registerDaylight()
    local plugin = Theme.plugin
    if not (plugin and plugin.RegisterMover) then return end
    home = {}
    setHome(ns.char.trackerPos or DEFAULT_POS)
    if not plugin.RegisterMover(frame, "tracker", ns.TITLE, home) then return end
    daylight = plugin
    local api = Theme.daylight
    local saved = api.GetSetting and api.GetSetting("general", "frameScales")
    lastScale = settings().trackerScale
    if lastScale ~= 1 and plugin.SetMoverScale and not (saved and saved["plugin.planTo60.tracker"]) then
        plugin.SetMoverScale("tracker", lastScale)
    end
    if api.On then api.On("UnlockChanged", Tracker.Update, ns.TITLE) end
end

-- Lets EllesmereUI's unlock mode move and snap the tracker with the rest of the UI.
local function registerWithEllesmere()
    local eui = _G.EllesmereUI
    if not (Theme.ellesmere and type(eui.RegisterUnlockElements) == "function") then
        return
    end
    pcall(eui.RegisterUnlockElements, eui, { {
        key = "pt60_Tracker",
        label = ns.TITLE,
        order = 900,
        noResize = true,
        getFrame = function() return frame end,
        getSize = function() return frame:GetWidth(), frame:GetHeight() end,
        savePosition = function(_, point, relPoint, x, y) savePosition(point, relPoint, x, y) end,
        loadPosition = function() return ns.char.trackerPos end,
        clearPosition = function()
            ns.char.trackerPos = nil
            applyPosition()
        end,
    } })
end

-- Hovering the bar only shows something when there is XP waiting: finished
-- quests to hand in and rested XP, as a share of a level.
local function levelsWorth(xp)
    local total = ns.char.total
    return XP.LevelAt(total + xp) - XP.LevelAt(total)
end

-- Returns false when there is nothing to show.
function Tracker.ShowWaitingXP(tip)
    local banked, rested = ns.Quests.banked, ns.restedXP or 0
    if banked.xp == 0 and rested == 0 then
        return false
    end
    if banked.xp > 0 then
        tip:AddDoubleLine(Theme.Icon("quest", 14) .. " Completed quests", string.format("%.2f levels", levelsWorth(banked.xp)), 1, 0.65, 0, 1, 1, 1)
    end
    if rested > 0 then
        tip:AddDoubleLine(Theme.Icon("rested", 14) .. " Rested", string.format("%.2f levels", levelsWorth(rested)), 0.35, 0.62, 1, 1, 1, 1)
    end
    return true
end

local function percent(fraction)
    return string.format("%.1f%%", fraction * 100)
end

-- Tooltip for the current level: XP through it and the rested XP on top.
local function showLevelTip(tip)
    local cur, max = UnitXP("player"), UnitXPMax("player")
    tip:AddLine("Level " .. ns.char.level, 1, 1, 1)
    if max > 0 then
        tip:AddDoubleLine("XP", string.format("%d / %d (%s)", cur, max, percent(cur / max)), 0.8, 0.8, 0.8, 1, 1, 1)
        tip:AddDoubleLine("To next level", tostring(max - cur), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    local banked, rested = ns.Quests.banked.xp, ns.restedXP or 0
    if banked > 0 then
        tip:AddDoubleLine(Theme.Icon("quest", 14) .. " Completed quests", tostring(banked), 1, 0.65, 0, 1, 1, 1)
    end
    if rested > 0 then
        tip:AddDoubleLine(Theme.Icon("rested", 14) .. " Rested", tostring(rested), 0.35, 0.62, 1, 1, 1, 1)
    end
end

-- Tooltip for today's target.
local function showTodayTip(tip)
    local s = ns.status
    tip:AddLine("Today", 1, 1, 1)
    if not s then
        tip:AddLine("No goal yet - click to plan your leveling", 0.8, 0.8, 0.8)
    elseif s.state == "done" then
        tip:AddLine("Goal reached", 0.8, 0.8, 0.8)
    elseif s.offToday then
        tip:AddDoubleLine("Rest day", s.gained .. " XP", 0.8, 0.8, 0.8, 1, 1, 1)
    else
        tip:AddDoubleLine("XP", string.format("%d / %d (%s)", s.gained, s.target, percent(s.gained / s.target)), 0.8, 0.8, 0.8, 1, 1, 1)
        if s.banked > 0 then
            tip:AddDoubleLine(Theme.Icon("quest", 14) .. " With quests", percent((s.gained + s.banked) / s.target), 1, 0.65, 0, 1, 1, 1)
        end
        if s.left > 0 then
            tip:AddDoubleLine("Left", tostring(s.left), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        if s.leftSeconds and s.left > 0 then
            tip:AddDoubleLine("Time left", ns.FormatDuration(s.leftSeconds), 0.8, 0.8, 0.8, 1, 1, 1)
        end
    end
end

-- The thin bar shows the level normally, today's target when swapped.
function Tracker.ShowThinBar(tip)
    if settings().levelMainBar then
        showTodayTip(tip)
    else
        showLevelTip(tip)
    end
end

-- Colours from the classic XP-bar look: blue-to-purple fill, orange for
-- finished quests, blue for rested XP.
local FILL_FROM, FILL_TO = { 0.39, 0.39, 1 }, { 0.78, 0.39, 1 }
local QUEST_COLOR = { 1, 0.65, 0 }
local RESTED_COLOR = { 0.35, 0.62, 1 }
-- The thin bar on top shows progress through the current level (or today's
-- target when the bars are swapped).
local BAR_W, BAR_H, LEVEL_H, LEVEL_GAP = 540, 24, 8, 2

local function setGradient(texture, from, to)
    texture:SetTexture(W.FLAT)
    if Theme.daylight and Theme.daylight.PaintAccent then
        local function paint() Theme.daylight.PaintAccent(texture) end
        Theme.OnChange(paint)
        paint()
        return
    end
    if CreateColor and pcall(texture.SetGradient, texture, "HORIZONTAL", CreateColor(from[1], from[2], from[3], 1), CreateColor(to[1], to[2], to[3], 1)) then
        return
    end
    if texture.SetGradientAlpha then
        texture:SetGradientAlpha("HORIZONTAL", from[1], from[2], from[3], 1, to[1], to[2], to[3], 1)
    else
        texture:SetVertexColor(to[1], to[2], to[3], 1)
    end
end

local function segment(parent, layer)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetPoint("TOP")
    texture:SetPoint("BOTTOM")
    return texture
end

local function outlined(parent, size, color, justify)
    local fs = W.Text(parent, size, color, justify)
    W.SetFont(fs, size, "OUTLINE")
    return fs
end

function Tracker.Build()
    frame = CreateFrame("Button", "pt60Tracker", UIParent)
    frame:SetSize(BAR_W, LEVEL_H + LEVEL_GAP + BAR_H + 22)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:RegisterForDrag("LeftButton")

    local levelBar = W.Panel(frame, "input", Theme.borderDark)
    levelBar:SetPoint("TOPLEFT")
    levelBar:SetSize(BAR_W, LEVEL_H)
    local levelInner = CreateFrame("Frame", nil, levelBar)
    levelInner:SetPoint("TOPLEFT", 1, -1)
    levelInner:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.levelFill = segment(levelInner, "BORDER")
    frame.levelFill:SetPoint("LEFT")
    setGradient(frame.levelFill, FILL_FROM, FILL_TO)
    frame.levelInner = levelInner
    frame.levelBar = levelBar

    local bar = W.Panel(frame, "input", Theme.borderDark)
    bar:SetPoint("TOPLEFT", levelBar, "BOTTOMLEFT", 0, -LEVEL_GAP)
    bar:SetSize(BAR_W, BAR_H)
    local inner = CreateFrame("Frame", nil, bar)
    inner:SetPoint("TOPLEFT", 1, -1)
    inner:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.fill = segment(inner, "BORDER")
    frame.fill:SetPoint("LEFT")
    setGradient(frame.fill, FILL_FROM, FILL_TO)
    frame.quests = segment(inner, "BORDER")
    frame.quests:SetPoint("LEFT", frame.fill, "RIGHT")
    frame.quests:SetColorTexture(unpack(QUEST_COLOR))
    frame.rested = segment(inner, "BORDER")
    frame.rested:SetPoint("LEFT", frame.quests, "RIGHT")
    frame.rested:SetColorTexture(unpack(RESTED_COLOR))
    frame.inner = inner

    frame.levelText = outlined(inner, 14)
    frame.levelText:SetPoint("LEFT", 8, 0)
    frame.xpText = outlined(inner, 14, Theme.text, "CENTER")
    frame.xpText:SetPoint("CENTER")
    frame.pctText = outlined(inner, 14, Theme.text, "RIGHT")
    frame.pctText:SetPoint("RIGHT", -8, 0)

    frame.sub = outlined(frame, 12, Theme.text, "CENTER")
    frame.sub:SetPoint("TOP", bar, "BOTTOM", 0, -5)

    local function dragStart()
        if not settings().lockTracker then
            frame:StartMoving()
        end
    end
    local function dragStop()
        frame:StopMovingOrSizing()
        local point, _, relPoint, x, y = frame:GetPoint()
        savePosition(point, relPoint, x, y)
    end
    local function click(button)
        if button == "RightButton" then
            Tracker.ToggleLock()
        else
            ns.OpenMain()
        end
    end
    frame:SetScript("OnDragStart", dragStart)
    frame:SetScript("OnDragStop", dragStop)
    frame:SetScript("OnClick", function(_, button) click(button) end)

    -- The thin bar takes the mouse for its own tooltip, so it passes clicks
    -- and drags on to the tracker. Its hit area reaches a bit above the bar.
    levelBar:EnableMouse(true)
    levelBar:SetHitRectInsets(0, 0, -4, 0)
    levelBar:RegisterForDrag("LeftButton")
    local dragged
    levelBar:SetScript("OnDragStart", function()
        dragged = true
        dragStart()
    end)
    levelBar:SetScript("OnDragStop", dragStop)
    levelBar:SetScript("OnMouseDown", function() dragged = false end)
    levelBar:SetScript("OnMouseUp", function(self, button)
        if not dragged and self:IsMouseOver() then
            click(button)
        end
    end)
    levelBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        Tracker.ShowThinBar(GameTooltip)
        GameTooltip:Show()
    end)
    levelBar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if Tracker.ShowWaitingXP(GameTooltip) then
            GameTooltip:Show()
        else
            GameTooltip:Hide()
        end
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

    applyPosition()
    registerWithEllesmere()
    registerDaylight()
    ns.OnRefresh(Tracker.Update)
    Theme.OnChange(Tracker.Update)
    Tracker.Update()
end

function Tracker.ToggleLock()
    settings().lockTracker = not settings().lockTracker
    ns.Print(settings().lockTracker and "Tracker locked." or "Tracker unlocked. Drag it to move.")
end

function Tracker.ResetPosition()
    ns.char.trackerPos = nil
    if daylight and daylight.ResetMover then
        setHome(DEFAULT_POS)
        daylight.ResetMover("tracker")
    else
        applyPosition()
    end
end

-- Width of the bar's segments: progress, then finished quests, then rested
-- XP, together capped at the full bar.
local function setSegments(gained, banked, rested)
    local width = frame.inner:GetWidth()
    local used = 0
    for _, entry in ipairs({ { frame.fill, gained }, { frame.quests, banked }, { frame.rested, rested } }) do
        local part = math.max(0, math.min(1 - used, entry[2]))
        entry[1]:SetWidth(math.max(0.01, width * part))
        entry[1]:SetShown(part > 0)
        used = used + part
    end
end

-- "[clock] 45m left", "Done today" or "Hand in to finish".
local function timeText(s)
    if s.target > 0 and s.left == 0 then
        return "Done today"
    elseif s.target > 0 and s.leftAfterBanked == 0 then
        return "Hand in to finish"
    elseif s.leftSeconds then
        return Theme.Icon("clock", 13) .. " " .. ns.FormatDuration(s.leftSeconds) .. " left"
    end
end

-- Line under the bar: "[quest] 4.8%   [rested] 6.4%   [clock] 45m left   [ok] On track"
local function subText(s, rested)
    local parts = {}
    local banked = ns.Quests.banked
    if banked.xp > 0 then
        parts[#parts + 1] = Theme.Icon("quest", 13) .. " " .. Theme.Hex(QUEST_COLOR) .. percent(banked.xp / s.target) .. "|r"
    elseif banked.count > 0 then
        parts[#parts + 1] = Theme.Icon("quest", 13) .. " " .. Theme.Hex(QUEST_COLOR) .. banked.count .. "|r"
    end
    if rested > 0 then
        parts[#parts + 1] = Theme.Icon("rested", 13) .. " " .. Theme.Hex(RESTED_COLOR) .. percent(rested / s.target) .. "|r"
    end
    parts[#parts + 1] = timeText(s)
    parts[#parts + 1] = Theme.StateText(s, 13)
    return table.concat(parts, "     ")
end

local function clamp01(v)
    return math.max(0, math.min(1, v))
end

-- Fill a bar's single texture to a fraction of its width.
local function setFill(texture, inner, part)
    texture:SetWidth(math.max(0.01, inner:GetWidth() * part))
    texture:SetShown(part > 0)
end

-- XP through the current level as a fraction (0 at max level).
local function levelProgress()
    local cur, max = UnitXP("player"), UnitXPMax("player")
    return cur, max, max > 0 and clamp01(cur / max) or 0
end

local function showEmpty(level, center, right, sub)
    frame.levelText:SetText("Level " .. level)
    frame.xpText:SetText(center)
    frame.pctText:SetText(right)
    frame.sub:SetText(sub)
    setSegments(0, 0, 0)
end

-- Swapped layout: the main bar shows the current level (with finished quests
-- and rested XP on top), the thin bar shows today's target.
local function showLevelMain(level, daily, s)
    local cur, max, part = levelProgress()
    setFill(frame.levelFill, frame.levelInner, clamp01(daily))
    frame.levelText:SetText("Level " .. level)
    if max > 0 then
        frame.xpText:SetText(cur .. " / " .. max)
        frame.pctText:SetText(percent(part))
        setSegments(part, ns.Quests.banked.xp / max, (ns.restedXP or 0) / max)
    else
        frame.xpText:SetText("")
        frame.pctText:SetText("")
        setSegments(0, 0, 0)
    end
    if s then
        frame.sub:SetText("Today " .. frame.pctTodayText .. "     " .. frame.sub:GetText())
    end
end

function Tracker.Update()
    if not frame then
        return
    end
    local api = Theme.daylight
    frame:SetShown(ns.char.showTracker or (daylight and api.IsUnlocked and api.IsUnlocked()) or false)
    local scale = settings().trackerScale
    if not daylight or not daylight.SetMoverScale then
        frame:SetScale(scale)
    elseif scale ~= lastScale then
        lastScale = scale
        daylight.SetMoverScale("tracker", scale)
    end
    local s = ns.status
    local level = ns.char.level
    local daily, active = 0, false
    if not s then
        showEmpty(level, "No goal yet", "Set up", "Click to plan your leveling")
    elseif s.state == "done" then
        showEmpty(level, "Goal reached", "100%", Theme.Hex(Theme.accent) .. "Level " .. s.goalLevel .. " reached. Congratulations!|r")
        setSegments(1, 0, 0)
        daily = 1
    elseif s.offToday then
        showEmpty(level, s.gained .. " XP", "Rest day", Theme.Hex(Theme.muted) .. "Rest day - no target today|r")
    else
        local rested = math.min(ns.restedXP or 0, s.leftAfterBanked)
        frame.levelText:SetText("Level " .. level)
        frame.xpText:SetText(s.gained .. " / " .. s.target)
        local withQuests = s.banked > 0 and string.format(" (%s)", percent((s.gained + s.banked) / s.target)) or ""
        frame.pctTodayText = percent(s.gained / s.target) .. withQuests
        frame.pctText:SetText(frame.pctTodayText)
        setSegments(s.gained / s.target, s.banked / s.target, rested / s.target)
        frame.sub:SetText(subText(s, rested))
        daily, active = s.gained / s.target, true
    end

    if settings().levelMainBar then
        showLevelMain(level, daily, active and s)
    else
        local _, _, part = levelProgress()
        setFill(frame.levelFill, frame.levelInner, part)
    end
end
