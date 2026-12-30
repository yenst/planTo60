-- Exercise Daylight through the existing character migration and UI walkthrough.
local events, mover, saves, resets = {}, nil, 0, 0
local unlocked, accent, font = false, 0.3, "DaylightFace"
local shells, closes, buttons, fills = 0, 0, 0, 0
local view = {}
function view.RegisterMover(frame, key, label, default)
    assert(frame == pt60Tracker and key == "tracker" and label == "planTo60" and default[4] == 25)
    mover = { frame = frame, home = default }
    return true
end
function view.SaveMover(key) assert(key == "tracker"); saves = saves + 1 end
function view.ResetMover(key) assert(key == "tracker"); resets = resets + 1 end
function view.SetMoverScale(key, scale) assert(key == "tracker"); mover.scale = scale end

DaylightUI = { API = {
    major = 1,
    Accent = function() return accent, 0.4, 0.8 end,
    Font = function() return font end,
    Colors = function() return { TEXT = { 1, 0.9, 0.8 } } end,
    CardColors = function() return { window = { 0.1, 0.2, 0.3 } } end,
    IsUnlocked = function() return unlocked end,
    For = function(name) assert(name == "planTo60"); return view end,
    On = function(event, fn, name)
        assert(name == "planTo60" and not events[event])
        events[event] = fn
    end,
    Skin = function(f) shells = shells + 1; return f end,
    Button = function(parent) buttons = buttons + 1; return CreateFrame("Button", nil, parent) end,
    Close = function(parent, click)
        local button = CreateFrame("Button", nil, parent)
        button:SetScript("OnClick", click)
        closes = closes + 1
        return button
    end,
    PaintAccent = function(texture) assert(texture); fills = fills + 1 end,
} }

assert(loadfile("tests/smoke.lua"))(function(ns, icon)
    assert(mover and saves == 1 and resets == 1 and mover.home[5] == -90)
    assert(buttons > 0 and shells > 0 and closes > 0 and fills == 2)
    assert(ns.Theme.font == font and ns.Theme.accent[1] == accent and ns.Theme.bg[2] == 0.2)
    assert(icon.obj.label == "planTo60")
    accent, font = 0.7, "NewFont"
    events.StyleChanged()
    assert(ns.Theme.accent[1] == accent and ns.Theme.font == font and fills == 4)
    ns.char.showTracker = false
    unlocked = true
    events.UnlockChanged()
    assert(pt60Tracker.shown and not ns.char.showTracker)
    unlocked = false
    events.UnlockChanged()
    assert(not pt60Tracker.shown)
    ns.db.settings.trackerScale = 1.2
    ns.Tracker.Update()
    assert(mover.scale == 1.2)
    print("planTo60 Daylight UI palette, native controls, tracker and broker tests passed")
end)
