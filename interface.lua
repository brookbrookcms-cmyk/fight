-- interface.lua | Roblox client | Luau
-- Operator console: black panel, red signal, heavy motion.

local function startMain(initialPage)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local previous = playerGui:FindFirstChild("MidnightInterface")
if previous then previous:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "MidnightInterface"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 40
gui.Parent = playerGui

-- ======================================================================
-- palette
-- ======================================================================
local C = {
    void   = Color3.fromRGB(4, 4, 6),
    panel  = Color3.fromRGB(10, 10, 13),
    rail   = Color3.fromRGB(7, 7, 9),
    raised = Color3.fromRGB(20, 14, 17),
    line   = Color3.fromRGB(52, 18, 24),
    red    = Color3.fromRGB(255, 36, 52),
    ember  = Color3.fromRGB(190, 24, 38),
    blood  = Color3.fromRGB(92, 10, 18),
    text   = Color3.fromRGB(238, 238, 242),
    muted  = Color3.fromRGB(132, 128, 136),
    faint  = Color3.fromRGB(84, 80, 88),
}

local MONO = Enum.Font.Code
local W, H = 790, 476
local RAIL = 196

local motion = true
local ambient = true
local embersOn = true
local scanOn = true

-- ======================================================================
-- helpers
-- ======================================================================
local connections = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end

local function make(class, parent, props)
    local object = Instance.new(class)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end

local function round(object, radius)
    return make("UICorner", object, {CornerRadius = UDim.new(0, radius or 4)})
end

local function stroke(object, color, transparency, thickness)
    return make("UIStroke", object, {
        Color = color or C.line,
        Transparency = transparency or 0,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end

local function box(parent, pos, size, color, transparency)
    return make("Frame", parent, {
        Position = pos, Size = size,
        BackgroundColor3 = color or C.panel,
        BackgroundTransparency = transparency or 0,
        BorderSizePixel = 0,
    })
end

local function text(parent, value, pos, size, textSize, color, font)
    return make("TextLabel", parent, {
        Position = pos, Size = size, BackgroundTransparency = 1,
        Text = value, Font = font or MONO, TextSize = textSize or 13,
        TextColor3 = color or C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    })
end

local live = setmetatable({}, {__mode = "k"})
local function tween(object, duration, props, style, direction)
    local old = live[object]
    if old then old:Cancel() end
    if not motion or duration <= 0 then
        for key, value in pairs(props) do object[key] = value end
        return nil
    end
    local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out)
    local t = TweenService:Create(object, info, props)
    live[object] = t
    t:Play()
    return t
end

-- short red flash behind an element that was just hit
local function flash(object, color)
    local pulse = box(object, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), color or C.red, 0.55)
    pulse.ZIndex = (object.ZIndex or 1) + 4
    round(pulse, 4)
    local t = tween(pulse, 0.34, {BackgroundTransparency = 1})
    if t then t.Completed:Once(function() pulse:Destroy() end) else pulse:Destroy() end
end

-- expanding ring from the click point
local function ripple(object, position)
    if not motion then return end
    local holder = object:FindFirstChild("__ripple")
    if not holder then
        holder = box(object, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.void, 1)
        holder.Name = "__ripple"
        holder.ClipsDescendants = true
        holder.ZIndex = (object.ZIndex or 1) + 3
        round(holder, 4)
    end
    local origin = Vector2.new(0.5, 0.5)
    if position then
        local abs = object.AbsolutePosition
        local sz = object.AbsoluteSize
        if sz.X > 0 and sz.Y > 0 then
            origin = Vector2.new((position.X - abs.X) / sz.X, (position.Y - abs.Y) / sz.Y)
        end
    end
    local dot = box(holder, UDim2.fromScale(origin.X, origin.Y), UDim2.fromOffset(0, 0), C.red, 0.35)
    dot.AnchorPoint = Vector2.new(0.5, 0.5)
    dot.ZIndex = holder.ZIndex + 1
    round(dot, 200)
    local reach = math.max(object.AbsoluteSize.X, object.AbsoluteSize.Y) * 2.1
    tween(dot, 0.52, {Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1})
    task.delay(0.56, function() if dot.Parent then dot:Destroy() end end)
end

local function hoverLift(object, idle, over, edge, edgeIdle, edgeOver)
    on(object.MouseEnter, function()
        tween(object, 0.16, {BackgroundColor3 = over})
        if edge then tween(edge, 0.16, {Transparency = edgeOver}) end
    end)
    on(object.MouseLeave, function()
        tween(object, 0.22, {BackgroundColor3 = idle})
        if edge then tween(edge, 0.22, {Transparency = edgeIdle}) end
    end)
end

-- ======================================================================
-- shell
-- ======================================================================
local shell = box(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(W, H), C.void)
shell.AnchorPoint = Vector2.new(0.5, 0.5)
shell.ClipsDescendants = true
round(shell, 7)
local shellScale = make("UIScale", shell, {Scale = 1})
local shellEdge = stroke(shell, C.line, 0.1)

-- soft red bloom behind the whole panel
local bloom = box(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(W + 90, H + 90), C.red, 0.93)
bloom.AnchorPoint = Vector2.new(0.5, 0.5)
bloom.ZIndex = 0
round(bloom, 30)
local bloomScale = make("UIScale", bloom, {Scale = 1})
shell.ZIndex = 2

-- drifting grid
local gridHolder = box(shell, UDim2.fromOffset(-40, -40), UDim2.fromOffset(W + 80, H + 80), C.void, 1)
gridHolder.ZIndex = 2
for x = 0, math.ceil((W + 80) / 34) do
    box(gridHolder, UDim2.fromOffset(x * 34, 0), UDim2.fromOffset(1, H + 80), C.red, 0.955).ZIndex = 2
end
for y = 0, math.ceil((H + 80) / 34) do
    box(gridHolder, UDim2.fromOffset(0, y * 34), UDim2.fromOffset(W + 80, 1), C.red, 0.955).ZIndex = 2
end

-- rising embers
local rng = Random.new(90210)
local embers = {}
for i = 1, 26 do
    local size = (i % 5 == 0) and 3 or 2
    local e = box(shell, UDim2.fromOffset(rng:NextInteger(0, W), rng:NextInteger(0, H)), UDim2.fromOffset(size, size), C.red, 0.6)
    e.ZIndex = 3
    round(e, 3)
    embers[i] = {
        object = e,
        x = rng:NextNumber(0, W),
        y = rng:NextNumber(0, H),
        speed = rng:NextNumber(7, 24),
        sway = rng:NextNumber(4, 16),
        phase = rng:NextNumber(0, 6.28),
    }
end

-- scanline sweep
local scan = box(shell, UDim2.fromOffset(0, -140), UDim2.fromOffset(W, 140), C.red, 0.965)
scan.ZIndex = 60
make("UIGradient", scan, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.82, 0.45),
        NumberSequenceKeypoint.new(1, 1),
    }),
})

-- vignette
local vignette = box(shell, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.void, 0)
vignette.ZIndex = 58
make("UIGradient", vignette, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.55),
        NumberSequenceKeypoint.new(0.35, 1),
        NumberSequenceKeypoint.new(1, 0.72),
    }),
})

-- top signal bar
local signal = box(shell, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 2), C.red)
signal.ZIndex = 62
local signalGradient = make("UIGradient", signal, {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.75),
        NumberSequenceKeypoint.new(0.45, 0),
        NumberSequenceKeypoint.new(0.55, 0),
        NumberSequenceKeypoint.new(1, 0.75),
    }),
})

-- ======================================================================
-- title bar
-- ======================================================================
local bar = box(shell, UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, 38), C.void, 1)
bar.ZIndex = 20

local caret = box(bar, UDim2.fromOffset(16, 11), UDim2.fromOffset(2, 16), C.red)
caret.ZIndex = 21
local brand = text(bar, "LARP in a town", UDim2.fromOffset(26, 0), UDim2.fromOffset(300, 38), 15, C.text)
brand.ZIndex = 21

local function chip(glyph, x, hint)
    local b = make("TextButton", bar, {
        Position = UDim2.new(1, x, 0, 8), Size = UDim2.fromOffset(23, 22),
        BackgroundColor3 = C.panel, BackgroundTransparency = 1, BorderSizePixel = 0,
        Text = glyph, Font = MONO, TextSize = 14, TextColor3 = C.muted,
        AutoButtonColor = false, ZIndex = 21,
    })
    round(b, 4)
    on(b.MouseEnter, function()
        tween(b, 0.15, {BackgroundTransparency = 0.1, TextColor3 = C.red})
    end)
    on(b.MouseLeave, function()
        tween(b, 0.2, {BackgroundTransparency = 1, TextColor3 = C.muted})
    end)
    b.Name = hint or glyph
    return b
end

local searchChip = chip("⌕", -128, "search")
local tuneChip = chip("≡", -100, "tune")
local minChip = chip("—", -72, "minimise")
local closeChip = chip("✕", -44, "close")

box(shell, UDim2.fromOffset(0, 40), UDim2.new(1, 0, 0, 1), C.line).ZIndex = 20

-- ======================================================================
-- left rail
-- ======================================================================
local rail = box(shell, UDim2.fromOffset(0, 41), UDim2.new(0, RAIL, 1, -41), C.rail)
rail.ZIndex = 10
box(shell, UDim2.fromOffset(RAIL, 41), UDim2.new(0, 1, 1, -41), C.line).ZIndex = 11

local navDot = box(rail, UDim2.fromOffset(16, 17), UDim2.fromOffset(4, 4), C.red)
navDot.ZIndex = 11
round(navDot, 4)
text(rail, "NAVIGATION", UDim2.fromOffset(26, 8), UDim2.fromOffset(150, 22), 10, C.faint).ZIndex = 11

local navOrder = {
    {name = "Combat",       glyph = "✱", blurb = "Weave, counters and finishers"},
    {name = "Movement",     glyph = "▦", blurb = "Traversal and speed control"},
    {name = "Styles & Farm",glyph = "◇", blurb = "Style chains and auto farming"},
    {name = "VC Grind",     glyph = "◈", blurb = "Voice lobby automation"},
    {name = "Visuals",      glyph = "◉", blurb = "ESP, chams and overlays"},
    {name = "Settings",     glyph = "⬡", blurb = "Interface and performance"},
}

local nav = {}
local navTop = 36
local navStep = 34

-- sliding indicator behind the active nav item
local navGlide = box(rail, UDim2.fromOffset(10, navTop), UDim2.fromOffset(RAIL - 20, 30), C.blood, 0.45)
navGlide.ZIndex = 11
round(navGlide, 5)
local navGlideEdge = stroke(navGlide, C.red, 0.25)
make("UIGradient", navGlide, {
    Rotation = 0,
    Color = ColorSequence.new(C.blood, Color3.fromRGB(26, 6, 10)),
})

for index, entry in ipairs(navOrder) do
    local b = make("TextButton", rail, {
        Position = UDim2.fromOffset(10, navTop + (index - 1) * navStep),
        Size = UDim2.fromOffset(RAIL - 20, 30),
        BackgroundColor3 = C.rail, BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 12,
    })
    round(b, 5)
    local icon = text(b, entry.glyph, UDim2.fromOffset(10, 0), UDim2.fromOffset(18, 30), 13, C.faint)
    icon.TextXAlignment = Enum.TextXAlignment.Center
    icon.ZIndex = 13
    local name = text(b, entry.name, UDim2.fromOffset(32, 0), UDim2.fromOffset(RAIL - 56, 30), 13, C.muted)
    name.ZIndex = 13
    local tick = box(b, UDim2.new(1, -14, 0.5, -2), UDim2.fromOffset(4, 4), C.red, 1)
    tick.ZIndex = 13
    round(tick, 4)
    nav[entry.name] = {button = b, icon = icon, label = name, tick = tick, index = index, blurb = entry.blurb}
end

-- featured card
local cloudTop = navTop + #navOrder * navStep + 16
local cloud = make("TextButton", rail, {
    Position = UDim2.fromOffset(10, cloudTop), Size = UDim2.fromOffset(RAIL - 20, 64),
    BackgroundColor3 = Color3.fromRGB(26, 6, 10), BorderSizePixel = 0,
    Text = "", AutoButtonColor = false, ZIndex = 12,
})
round(cloud, 5)
local cloudEdge = stroke(cloud, C.red, 0.2)
cloud.ClipsDescendants = true
local cloudSheen = box(cloud, UDim2.fromOffset(-90, -20), UDim2.fromOffset(44, 120), C.red, 0.86)
cloudSheen.Rotation = 18
cloudSheen.ZIndex = 12
local cloudIcon = text(cloud, "☁", UDim2.fromOffset(12, 6), UDim2.fromOffset(28, 26), 18, C.text)
cloudIcon.ZIndex = 14
text(cloud, "CLOUD", UDim2.fromOffset(44, 6), UDim2.fromOffset(110, 15), 13, C.text).ZIndex = 14
text(cloud, "CONFIGS", UDim2.fromOffset(44, 20), UDim2.fromOffset(110, 15), 13, C.red).ZIndex = 14
local cloudBadge = box(cloud, UDim2.fromOffset(10, 40), UDim2.fromOffset(RAIL - 40, 18), C.red, 0.78)
cloudBadge.ZIndex = 13
round(cloudBadge, 3)
local cloudBadgeText = text(cloudBadge, "★ FEATURED · 80 ALL", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 10, C.text)
cloudBadgeText.TextXAlignment = Enum.TextXAlignment.Center
cloudBadgeText.ZIndex = 14
local cloudDot = box(cloud, UDim2.new(1, -12, 0, 9), UDim2.fromOffset(4, 4), C.red)
cloudDot.ZIndex = 14
round(cloudDot, 4)

-- rail footer
local footDot = box(rail, UDim2.new(0, 16, 1, -22), UDim2.fromOffset(4, 4), C.red)
footDot.ZIndex = 11
local buildLabel = text(rail, "LARPbeta", UDim2.new(0, 26, 1, -32), UDim2.fromOffset(110, 22), 11, C.muted)
buildLabel.ZIndex = 11
local verPill = box(rail, UDim2.new(1, -66, 1, -31), UDim2.fromOffset(48, 18), C.raised)
verPill.ZIndex = 11
round(verPill, 3)
stroke(verPill, C.line, 0.2)
local verText = text(verPill, "v3.0 β", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 10, C.red)
verText.TextXAlignment = Enum.TextXAlignment.Center
verText.ZIndex = 12

-- ======================================================================
-- content columns
-- ======================================================================
local stageArea = box(shell, UDim2.fromOffset(RAIL + 1, 41), UDim2.new(1, -RAIL - 1, 1, -41), C.void, 1)
stageArea.ZIndex = 10
stageArea.ClipsDescendants = true

local colWidth = math.floor((W - RAIL - 1 - 30) / 2)

local pages = {}
local function newPage(name)
    local holder = box(stageArea, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.void, 1)
    holder.ZIndex = 11
    holder.Visible = false
    local columns = {}
    for i = 1, 2 do
        local sf = make("ScrollingFrame", holder, {
            Position = UDim2.fromOffset(10 + (i - 1) * (colWidth + 10), 10),
            Size = UDim2.new(0, colWidth, 1, -20),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = C.red,
            ScrollBarImageTransparency = 0.45,
            ZIndex = 11,
            ClipsDescendants = true,
        })
        make("UIListLayout", sf, {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
        })
        make("UIPadding", sf, {PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 14)})
        columns[i] = sf
    end
    local page = {holder = holder, columns = columns, sections = {}, order = {0, 0}}
    pages[name] = page
    return page
end

-- ---------------------------------------------------------------- section
local function newSection(page, column, title)
    page.order[column] = page.order[column] + 1
    local root = box(page.columns[column], UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 0), C.panel)
    root.AutomaticSize = Enum.AutomaticSize.Y
    root.LayoutOrder = page.order[column]
    root.ZIndex = 12
    root.ClipsDescendants = true
    round(root, 5)
    local edge = stroke(root, C.line, 0.25)

    local head = make("TextButton", root, {
        Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = C.panel, BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 14,
    })
    local headText = text(head, title, UDim2.fromOffset(12, 0), UDim2.new(1, -40, 1, 0), 13, C.text)
    headText.ZIndex = 15
    local chev = text(head, "⌃", UDim2.new(1, -26, 0, 0), UDim2.fromOffset(16, 32), 12, C.muted)
    chev.TextXAlignment = Enum.TextXAlignment.Center
    chev.ZIndex = 15
    local rule = box(root, UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 1), C.red, 0.35)
    rule.ZIndex = 14

    local body = box(root, UDim2.fromOffset(0, 33), UDim2.new(1, 0, 0, 0), C.panel, 1)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.ZIndex = 13
    body.ClipsDescendants = true
    make("UIListLayout", body, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0)})
    make("UIPadding", body, {PaddingBottom = UDim.new(0, 6), PaddingTop = UDim.new(0, 4)})

    local section = {
        root = root, body = body, edge = edge, rule = rule,
        title = title, open = true, order = 0, rows = {},
    }

    on(head.MouseEnter, function() tween(edge, 0.15, {Transparency = 0.0}) tween(headText, 0.15, {TextColor3 = C.red}) end)
    on(head.MouseLeave, function() tween(edge, 0.2, {Transparency = 0.25}) tween(headText, 0.2, {TextColor3 = C.text}) end)
    on(head.Activated, function()
        section.open = not section.open
        flash(rule, C.red)
        tween(chev, 0.25, {Rotation = section.open and 0 or 180})
        if section.open then
            body.Visible = true
            body.AutomaticSize = Enum.AutomaticSize.None
            local target = section.height or 0
            body.Size = UDim2.new(1, 0, 0, 0)
            local t = tween(body, 0.26, {Size = UDim2.new(1, 0, 0, target)})
            local function finish()
                if section.open then
                    body.AutomaticSize = Enum.AutomaticSize.Y
                    body.Size = UDim2.new(1, 0, 0, 0)
                end
            end
            if t then t.Completed:Once(finish) else finish() end
        else
            section.height = body.AbsoluteSize.Y
            body.AutomaticSize = Enum.AutomaticSize.None
            body.Size = UDim2.new(1, 0, 0, section.height)
            local t = tween(body, 0.22, {Size = UDim2.new(1, 0, 0, 0)})
            local function finish()
                if not section.open then body.Visible = false end
            end
            if t then t.Completed:Once(finish) else finish() end
        end
    end)

    table.insert(page.sections, section)
    return section
end

-- ------------------------------------------------------------------- row
local function newRow(section, height)
    section.order = section.order + 1
    local row = box(section.body, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, height or 28), C.panel, 1)
    row.LayoutOrder = section.order
    row.ZIndex = 14
    row.ClipsDescendants = true
    table.insert(section.rows, row)
    return row
end

local function hoverRow(row)
    local wash = box(row, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.red, 1)
    wash.ZIndex = 14
    on(row.MouseEnter, function() tween(wash, 0.14, {BackgroundTransparency = 0.93}) end)
    on(row.MouseLeave, function() tween(wash, 0.2, {BackgroundTransparency = 1}) end)
    return wash
end

-- toggle -------------------------------------------------------------
local function addToggle(section, name, default, callback)
    local row = newRow(section, 28)
    hoverRow(row)
    local hit = make("TextButton", row, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 16,
    })
    local label = text(row, name, UDim2.fromOffset(12, 0), UDim2.new(1, -48, 1, 0), 13, C.text)
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd

    local pad = box(row, UDim2.new(1, -32, 0.5, -9), UDim2.fromOffset(18, 18), C.raised, 0.25)
    pad.ZIndex = 15
    round(pad, 3)
    local padEdge = stroke(pad, C.faint, 0.4)
    local core = box(pad, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(10, 10), C.red, 1)
    core.AnchorPoint = Vector2.new(0.5, 0.5)
    core.ZIndex = 16
    round(core, 2)
    local coreScale = make("UIScale", core, {Scale = 0.4})

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.2
        if state then
            tween(pad, d, {BackgroundColor3 = C.ember, BackgroundTransparency = 0})
            tween(padEdge, d, {Color = C.red, Transparency = 0})
            tween(core, d, {BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 92, 100)})
            tween(coreScale, d, {Scale = 1})
        else
            tween(pad, d, {BackgroundColor3 = C.raised, BackgroundTransparency = 0.25})
            tween(padEdge, d, {Color = C.faint, Transparency = 0.4})
            tween(core, d, {BackgroundTransparency = 1})
            tween(coreScale, d, {Scale = 0.4})
        end
    end
    paint(true)

    on(hit.Activated, function()
        state = not state
        paint(false)
        if state then flash(pad, C.red) end
        ripple(row)
        if callback then task.spawn(callback, state) end
    end)
    return {get = function() return state end, set = function(v) state = v paint(false) end}
end

-- slider -------------------------------------------------------------
local function addSlider(section, name, minimum, maximum, default, suffix, decimals, callback)
    local row = newRow(section, 28)
    local track = box(row, UDim2.fromOffset(6, 3), UDim2.new(1, -12, 0, 22), C.raised, 0.2)
    track.ZIndex = 15
    round(track, 3)
    stroke(track, C.line, 0.35)
    local fill = box(track, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), C.ember, 0.08)
    fill.ZIndex = 15
    round(fill, 3)
    make("UIGradient", fill, {Color = ColorSequence.new(C.blood, C.red)})

    local label = text(track, name, UDim2.fromOffset(10, 0), UDim2.new(1, -78, 1, 0), 13, C.text)
    label.ZIndex = 17
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = text(track, "", UDim2.new(1, -72, 0, 0), UDim2.fromOffset(62, 22), 13, C.text)
    value.TextXAlignment = Enum.TextXAlignment.Right
    value.ZIndex = 17

    local current = default
    local function render(instant)
        local ratio = (current - minimum) / math.max(0.0001, maximum - minimum)
        tween(fill, instant and 0 or 0.12, {Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)}, Enum.EasingStyle.Sine)
        value.Text = string.format("%." .. (decimals or 1) .. "f%s", current, suffix or "")
    end
    render(true)

    local dragging = false
    local function apply(x)
        local abs = track.AbsolutePosition.X
        local width = math.max(1, track.AbsoluteSize.X)
        local ratio = math.clamp((x - abs) / width, 0, 1)
        local raw = minimum + (maximum - minimum) * ratio
        local step = decimals == 0 and 1 or 10 ^ -(decimals or 1)
        current = math.floor(raw / step + 0.5) * step
        render(false)
        if callback then task.spawn(callback, current) end
    end

    local hit = make("TextButton", track, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 18,
    })
    on(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            apply(input.Position.X)
        end
    end)
    on(hit.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    on(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            apply(input.Position.X)
        end
    end)
    on(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    return {get = function() return current end}
end

-- dropdown -----------------------------------------------------------
local openMenu, openMenuWidth, openMenuChev = nil, 0, nil
local menuLayer = box(shell, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.void, 1)
menuLayer.ZIndex = 80
menuLayer.Visible = false
local menuBlocker = make("TextButton", menuLayer, {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
    Text = "", AutoButtonColor = false, ZIndex = 80,
})

local function closeMenu()
    if not openMenu then return end
    local panel, width, chev = openMenu, openMenuWidth, openMenuChev
    openMenu, openMenuChev = nil, nil
    menuLayer.Visible = false
    if chev then tween(chev, 0.18, {Rotation = 0}) end
    local t = tween(panel, 0.14, {Size = UDim2.fromOffset(width, 0)})
    if t then t.Completed:Once(function() panel:Destroy() end) else panel:Destroy() end
end
on(menuBlocker.Activated, closeMenu)

local function addDropdown(section, name, options, startIndex, callback)
    local row = newRow(section, 28)
    hoverRow(row)
    local hit = make("TextButton", row, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false, ZIndex = 16,
    })
    local label = text(row, name, UDim2.fromOffset(12, 0), UDim2.new(0.55, -12, 1, 0), 13, C.text)
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = text(row, options[startIndex or 1], UDim2.new(0.55, 0, 0, 0), UDim2.new(0.45, -30, 1, 0), 12, C.muted)
    value.TextXAlignment = Enum.TextXAlignment.Right
    value.TextTruncate = Enum.TextTruncate.AtEnd
    value.ZIndex = 15
    local chev = text(row, "⌄", UDim2.new(1, -24, 0, -2), UDim2.fromOffset(14, 28), 13, C.muted)
    chev.TextXAlignment = Enum.TextXAlignment.Center
    chev.ZIndex = 15

    local index = startIndex or 1

    on(hit.Activated, function()
        if openMenu then closeMenu() return end
        ripple(row)
        tween(chev, 0.2, {Rotation = 180})
        local rowAbs = row.AbsolutePosition
        local shellAbs = shell.AbsolutePosition
        local sc = math.max(0.001, shellScale.Scale)
        local localX = (rowAbs.X - shellAbs.X) / sc
        local localY = (rowAbs.Y - shellAbs.Y) / sc
        local widthPx = row.AbsoluteSize.X / sc
        local full = math.min(#options, 6) * 24 + 8
        if localY + 30 + full > H then localY = localY - full - 2 else localY = localY + 29 end

        local panel = box(menuLayer, UDim2.fromOffset(localX, localY), UDim2.fromOffset(widthPx, 0), C.panel)
        panel.ZIndex = 85
        panel.ClipsDescendants = true
        round(panel, 4)
        stroke(panel, C.red, 0.2)
        local list = make("ScrollingFrame", panel, {
            Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = C.red, ZIndex = 86,
        })
        make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
        for i, option in ipairs(options) do
            local item = make("TextButton", list, {
                Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = C.red,
                BackgroundTransparency = i == index and 0.72 or 1,
                BorderSizePixel = 0, Text = "", AutoButtonColor = false,
                LayoutOrder = i, ZIndex = 86,
            })
            local itemText = text(item, option, UDim2.fromOffset(10, 0), UDim2.new(1, -16, 1, 0), 12,
                i == index and C.text or C.muted)
            itemText.ZIndex = 87
            on(item.MouseEnter, function()
                if i ~= index then tween(item, 0.12, {BackgroundTransparency = 0.88}) end
                tween(itemText, 0.12, {TextColor3 = C.text})
            end)
            on(item.MouseLeave, function()
                if i ~= index then
                    tween(item, 0.16, {BackgroundTransparency = 1})
                    tween(itemText, 0.16, {TextColor3 = C.muted})
                end
            end)
            on(item.Activated, function()
                index = i
                value.Text = option
                flash(row, C.red)
                closeMenu()
                tween(chev, 0.2, {Rotation = 0})
                if callback then task.spawn(callback, option, i) end
            end)
        end
        menuLayer.Visible = true
        openMenu, openMenuWidth, openMenuChev = panel, widthPx, chev
        tween(panel, 0.2, {Size = UDim2.fromOffset(widthPx, full)}, Enum.EasingStyle.Back)
    end)

    return {get = function() return options[index] end}
end

-- text field ---------------------------------------------------------
local function addField(section, placeholder, callback)
    local row = newRow(section, 28)
    local shellBox = box(row, UDim2.fromOffset(6, 3), UDim2.new(1, -12, 0, 22), C.raised, 0.25)
    shellBox.ZIndex = 15
    round(shellBox, 3)
    local edge = stroke(shellBox, C.line, 0.3)
    local field = make("TextBox", shellBox, {
        Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        Text = "", PlaceholderText = placeholder, ClearTextOnFocus = false,
        Font = MONO, TextSize = 12, TextColor3 = C.text,
        PlaceholderColor3 = C.faint, TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 16,
    })
    on(field.Focused, function() tween(edge, 0.15, {Color = C.red, Transparency = 0}) end)
    on(field.FocusLost, function()
        tween(edge, 0.2, {Color = C.line, Transparency = 0.3})
        if callback then task.spawn(callback, field.Text) end
    end)
    return field
end

-- caption ------------------------------------------------------------
local function addCaption(section, value)
    local row = newRow(section, 22)
    local label = text(row, value, UDim2.fromOffset(12, 0), UDim2.new(1, -20, 1, 0), 11, C.faint)
    label.ZIndex = 15
    return label
end

-- action button -------------------------------------------------------
local function addAction(section, name, callback)
    local row = newRow(section, 32)
    local b = make("TextButton", row, {
        Position = UDim2.fromOffset(6, 3), Size = UDim2.new(1, -12, 0, 26),
        BackgroundColor3 = C.blood, BorderSizePixel = 0, Text = name,
        Font = MONO, TextSize = 12, TextColor3 = C.text,
        AutoButtonColor = false, ZIndex = 15,
    })
    round(b, 3)
    local edge = stroke(b, C.red, 0.35)
    hoverLift(b, C.blood, C.ember, edge, 0.35, 0)
    on(b.Activated, function()
        ripple(b)
        flash(b, C.red)
        if callback then task.spawn(callback) end
    end)
    return b
end

-- ======================================================================
-- pages
-- ======================================================================
local combat = newPage("Combat")
do
    local s = newSection(combat, 1, "Auto Weave & Counter")
    addToggle(s, "Auto Weave", true)
    addToggle(s, "Floating Mobile Pill", true)
    addSlider(s, "Mobile Pill Scale", 0.5, 2, 1.15, "x", 2)
    addToggle(s, "Auto-Hide Menu in Fight", true)
    addDropdown(s, "Weave Engine", {"Hyper Weave", "Classic", "Predictive", "Feint Lock"}, 1)
    addToggle(s, "Adaptive Weave Range", true)
    addToggle(s, "Ignore Gang Members", false)
    addToggle(s, "Ignore Gang Allies", false)
    addToggle(s, "Ignore Friends (Weave)", false)
    addToggle(s, "Pause When Typing", false)

    local t = newSection(combat, 2, "Auto Heavy, M1 & Grab")
    addToggle(t, "Auto Heavy", true)
    addDropdown(t, "Heavy Mode", {"Combo Hold", "Instant", "On Stun", "Counter Only"}, 1)
    addToggle(t, "Auto M1 / Combo", true)
    addDropdown(t, "Combo Pattern", {"3x M1 → Heavy", "4x M1 → Grab", "M1 Spam", "Alternating"}, 1)
    addToggle(t, "Auto Grab", true)
    addToggle(t, "Auto Finisher", true)
    addSlider(t, "Auto Finisher Range", 0, 40, 20, " st", 1)
    addCaption(t, "Underground Combat")
    addField(t, "Username / DisplayName (blank = any)")
    addSlider(t, "Underground Depth", 0, 25, 9, " st", 1)
    addAction(t, "RESET COMBAT MODULE")
end

local movement = newPage("Movement")
do
    local s = newSection(movement, 1, "Traversal")
    addToggle(s, "Hyper Hook", false)
    addToggle(s, "Open Flip Chain", true)
    addSlider(s, "Flip Window", 0, 1.5, 0.4, "s", 2)
    addToggle(s, "Auto Slide Cancel", true)
    addDropdown(s, "Slide Style", {"Short", "Carry", "Infinite", "Rhythmic"}, 2)
    addToggle(s, "Twist On Landing", false)

    local t = newSection(movement, 2, "Speed Control")
    addToggle(t, "Speed Override", false)
    addSlider(t, "Walk Speed", 8, 60, 16, "", 0)
    addSlider(t, "Jump Power", 20, 200, 50, "", 0)
    addToggle(t, "Smooth Ramp", true)
    addDropdown(t, "Anti-Flag Profile", {"Safe", "Balanced", "Aggressive"}, 2)
    addCaption(t, "Higher profiles react faster but look less human.")
    addAction(t, "RESTORE DEFAULTS")
end

local styles = newPage("Styles & Farm")
do
    local s = newSection(styles, 1, "Style Chains")
    addToggle(s, "Auto Style Swap", true)
    addDropdown(s, "Primary Style", {"Boxing", "Karate", "Judo", "Street", "Capoeira"}, 4)
    addDropdown(s, "Fallback Style", {"Boxing", "Karate", "Judo", "Street", "Capoeira"}, 1)
    addSlider(s, "Swap Cooldown", 0, 10, 2.5, "s", 1)
    addToggle(s, "Keep Streak Alive", true)

    local t = newSection(styles, 2, "Auto Farm")
    addToggle(t, "Enable Farm Loop", false)
    addDropdown(t, "Target Priority", {"Closest", "Lowest HP", "Highest Bounty", "Random"}, 1)
    addSlider(t, "Search Radius", 10, 300, 120, " st", 0)
    addToggle(t, "Return To Safe Zone", true)
    addToggle(t, "Bank On Full", true)
    addSlider(t, "Bank Threshold", 0, 100, 80, "%", 0)
    addField(t, "Blacklist usernames, comma separated")
end

local vc = newPage("VC Grind")
do
    local s = newSection(vc, 1, "How VC Grind works")
    addCaption(s, "Requires Roblox voice chat. Creates a private-style")
    addCaption(s, "lobby where the bunker is empty and you are usually")
    addCaption(s, "alone, collects all cash using 2-paper smart guessing,")
    addCaption(s, "then immediately creates a new VC server in a loop.")
    addToggle(s, "Enable VC Grind Loop", false)
    addToggle(s, "Solo Guard (Leave If Joined)", true)
    addToggle(s, "Smart Guess Last 2", true)
    addToggle(s, "Instant VC Hop (Skip Wait)", false)

    local t = newSection(vc, 2, "Loop Tuning")
    addSlider(t, "Hop Delay", 0, 30, 4, "s", 1)
    addSlider(t, "Max Attempts", 1, 50, 12, "", 0)
    addDropdown(t, "On Failure", {"Retry", "Hop", "Stop Loop"}, 1)
    addToggle(t, "Log Each Hop", true)
    addAction(t, "RUN ONE CYCLE")
end

local visuals = newPage("Visuals")
do
    local s = newSection(visuals, 1, "ESP")
    addToggle(s, "Player ESP", true)
    addToggle(s, "Box Outline", true)
    addToggle(s, "Health Bar", true)
    addToggle(s, "Distance Text", false)
    addDropdown(s, "Box Style", {"Corner", "Full", "Dotted"}, 1)
    addSlider(s, "ESP Opacity", 0, 100, 72, "%", 0)

    local t = newSection(visuals, 2, "Scene")
    addToggle(t, "Chams", false)
    addToggle(t, "Remove Fog", true)
    addToggle(t, "Fullbright", false)
    addSlider(t, "Brightness", 0, 5, 2, "", 1)
    addDropdown(t, "Tracer Origin", {"Bottom", "Centre", "Mouse"}, 1)
    addToggle(t, "Hit Markers", true)
end

local settings = newPage("Settings")
do
    local s = newSection(settings, 1, "Interface")
    addToggle(s, "Animations", true, function(v) motion = v end)
    addToggle(s, "Ambient Motion", true, function(v)
        ambient = v
        gridHolder.Visible = v
    end)
    addToggle(s, "Rising Embers", true, function(v)
        embersOn = v
        for _, e in ipairs(embers) do e.object.Visible = v end
    end)
    addToggle(s, "Scanline Sweep", true, function(v)
        scanOn = v
        scan.Visible = v
    end)
    addToggle(s, "Panel Bloom", true, function(v) bloom.Visible = v end)
    addSlider(s, "Panel Scale", 60, 120, 100, "%", 0, function(v)
        shell.Size = UDim2.fromOffset(math.floor(W * v / 100), math.floor(H * v / 100))
    end)

    local t = newSection(settings, 2, "Session")
    addDropdown(t, "Toggle Key", {"RightShift", "RightControl", "Insert", "F4"}, 1)
    addToggle(t, "Remember Last Tab", true)
    addToggle(t, "Confirm Risky Actions", true)
    addCaption(t, "RightShift  ·  toggle   |   drag the title bar to move")
    addAction(t, "UNLOAD INTERFACE", function()
        tween(shellScale, 0.2, {Scale = 0})
        task.delay(0.24, function() if gui.Parent then gui:Destroy() end end)
    end)
end

-- ======================================================================
-- page switching with a cascade reveal
-- ======================================================================
local selected
local revealToken = 0

local function reveal(page)
    revealToken = revealToken + 1
    local token = revealToken
    for i, section in ipairs(page.sections) do
        local root = section.root
        if motion then
            root.Position = UDim2.fromOffset(18, 0)
            root.BackgroundTransparency = 1
            section.edge.Transparency = 1
            task.delay(0.035 * i, function()
                if token ~= revealToken or not root.Parent then return end
                tween(root, 0.34, {Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0})
                tween(section.edge, 0.34, {Transparency = 0.25})
            end)
        else
            root.Position = UDim2.fromOffset(0, 0)
            root.BackgroundTransparency = 0
            section.edge.Transparency = 0.25
        end
    end
end

local function selectPage(name)
    if selected == name or not pages[name] then return end
    closeMenu()
    local entry = nav[name]
    selected = name
    for key, page in pairs(pages) do page.holder.Visible = key == name end
    for key, item in pairs(nav) do
        local chosen = key == name
        tween(item.label, 0.18, {TextColor3 = chosen and C.text or C.muted})
        tween(item.icon, 0.18, {TextColor3 = chosen and C.red or C.faint})
        tween(item.tick, 0.18, {BackgroundTransparency = chosen and 0 or 1})
    end
    tween(navGlide, 0.3, {Position = UDim2.fromOffset(10, navTop + (entry.index - 1) * navStep)}, Enum.EasingStyle.Back)
    flash(navGlide, C.red)
    reveal(pages[name])
end

for name, item in pairs(nav) do
    on(item.button.Activated, function()
        ripple(item.button)
        selectPage(name)
    end)
    on(item.button.MouseEnter, function()
        if selected ~= name then tween(item.label, 0.14, {TextColor3 = C.text}) end
    end)
    on(item.button.MouseLeave, function()
        if selected ~= name then tween(item.label, 0.18, {TextColor3 = C.muted}) end
    end)
end

local requested = initialPage
if not (requested and pages[requested]) then requested = "Combat" end
selectPage(requested)

-- ======================================================================
-- cloud card behaviour
-- ======================================================================
on(cloud.MouseEnter, function()
    tween(cloudEdge, 0.15, {Transparency = 0})
    tween(cloud, 0.15, {BackgroundColor3 = Color3.fromRGB(40, 9, 15)})
end)
on(cloud.MouseLeave, function()
    tween(cloudEdge, 0.2, {Transparency = 0.2})
    tween(cloud, 0.2, {BackgroundColor3 = Color3.fromRGB(26, 6, 10)})
end)
on(cloud.Activated, function()
    ripple(cloud)
    flash(cloudBadge, C.red)
    cloudBadgeText.Text = "★ SYNCING…"
    task.delay(0.9, function()
        if cloudBadgeText.Parent then cloudBadgeText.Text = "★ FEATURED · 80 ALL" end
    end)
end)

-- ======================================================================
-- window controls, drag, open / close
-- ======================================================================
local launcher = make("TextButton", gui, {
    Position = UDim2.new(0, 18, 0.5, -22), Size = UDim2.fromOffset(44, 44),
    BackgroundColor3 = C.panel, BorderSizePixel = 0, Text = "✱",
    Font = MONO, TextSize = 20, TextColor3 = C.red,
    AutoButtonColor = false, Visible = false, ZIndex = 5,
})
round(launcher, 6)
local launcherEdge = stroke(launcher, C.red, 0.3)
hoverLift(launcher, C.panel, C.raised, launcherEdge, 0.3, 0)

local opened = true
local fit = 1

local function setOpen(value)
    if opened == value then return end
    opened = value
    closeMenu()
    if value then
        shell.Visible = true
        bloom.Visible = true
        launcher.Visible = false
        shellScale.Scale = fit * 0.9
        shell.Rotation = -1.5
        tween(shellScale, 0.3, {Scale = fit}, Enum.EasingStyle.Back)
        tween(bloomScale, 0.3, {Scale = fit}, Enum.EasingStyle.Back)
        tween(shell, 0.3, {Rotation = 0})
        if pages[selected] then reveal(pages[selected]) end
    else
        tween(shellScale, 0.2, {Scale = fit * 0.9})
        tween(shell, 0.2, {Rotation = 1.5})
        task.delay(motion and 0.21 or 0, function()
            if not opened and shell.Parent then
                shell.Visible = false
                bloom.Visible = false
                launcher.Visible = true
            end
        end)
    end
end

on(closeChip.Activated, function() setOpen(false) end)
on(minChip.Activated, function() setOpen(false) end)
on(launcher.Activated, function() setOpen(true) end)
on(UserInputService.InputBegan, function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then setOpen(not opened) end
end)

-- search chip filters the active page by section title
local searching = false
local searchBar = box(shell, UDim2.fromOffset(RAIL + 11, 41), UDim2.new(1, -RAIL - 22, 0, 0), C.panel)
searchBar.ZIndex = 70
searchBar.ClipsDescendants = true
round(searchBar, 4)
stroke(searchBar, C.red, 0.25)
local searchField = make("TextBox", searchBar, {
    Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "filter sections…", ClearTextOnFocus = false,
    Font = MONO, TextSize = 12, TextColor3 = C.text, PlaceholderColor3 = C.faint,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 71,
})

local function applyFilter(query)
    local needle = string.lower(query or "")
    for _, page in pairs(pages) do
        for _, section in ipairs(page.sections) do
            local titleValue = string.lower(section.title)
            section.root.Visible = needle == "" or string.find(titleValue, needle, 1, true) ~= nil
        end
    end
end

on(searchChip.Activated, function()
    searching = not searching
    tween(searchBar, 0.22, {Size = UDim2.new(1, -RAIL - 22, 0, searching and 28 or 0)})
    if searching then
        task.delay(0.1, function() if searchBar.Parent then searchField:CaptureFocus() end end)
    else
        searchField.Text = ""
        applyFilter("")
    end
end)
on(searchField:GetPropertyChangedSignal("Text"), function() applyFilter(searchField.Text) end)

-- tune chip cycles accent temperature
local accents = {
    Color3.fromRGB(255, 36, 52),
    Color3.fromRGB(255, 94, 24),
    Color3.fromRGB(226, 32, 120),
    Color3.fromRGB(96, 224, 156),
}
local accentIndex = 1
on(tuneChip.Activated, function()
    accentIndex = accentIndex % #accents + 1
    local colour = accents[accentIndex]
    C.red = colour
    tween(signal, 0.3, {BackgroundColor3 = colour})
    tween(bloom, 0.3, {BackgroundColor3 = colour})
    tween(caret, 0.3, {BackgroundColor3 = colour})
    tween(navDot, 0.3, {BackgroundColor3 = colour})
    tween(footDot, 0.3, {BackgroundColor3 = colour})
    tween(cloudDot, 0.3, {BackgroundColor3 = colour})
    tween(navGlideEdge, 0.3, {Color = colour})
    tween(verText, 0.3, {TextColor3 = colour})
    for _, e in ipairs(embers) do tween(e.object, 0.3, {BackgroundColor3 = colour}) end
    flash(bar, colour)
end)

-- drag the title bar
local dragging, dragStart, startOffset = false, nil, nil
on(bar.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startOffset = shell.Position
    end
end)
on(UserInputService.InputChanged, function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragStart
        shell.Position = UDim2.new(
            startOffset.X.Scale, startOffset.X.Offset + delta.X,
            startOffset.Y.Scale, startOffset.Y.Offset + delta.Y
        )
        bloom.Position = shell.Position
    end
end)
on(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- ======================================================================
-- viewport fit
-- ======================================================================
local cameraConnection
local function resize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    fit = math.max(0.3, math.min(1, (v.X - 28) / W, (v.Y - 28) / H))
    shellScale.Scale = opened and fit or fit * 0.9
    bloomScale.Scale = shellScale.Scale
end
local function watchCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
    resize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()

-- ======================================================================
-- ambient render loop
-- ======================================================================
local clock = 0
local backlog = 0
on(RunService.RenderStepped, function(dt)
    if not shell.Visible then return end
    backlog = backlog + dt
    if backlog < 1 / 32 then return end
    clock = clock + backlog
    local step = backlog
    backlog = 0

    if ambient then
        local drift = clock * 7
        gridHolder.Position = UDim2.fromOffset(-40 + (drift % 34), -40 + ((drift * 0.6) % 34))
    end

    if scanOn then
        local y = ((clock * 150) % (H + 320)) - 160
        scan.Position = UDim2.fromOffset(0, y)
    end

    if embersOn then
        for _, e in ipairs(embers) do
            e.y = e.y - e.speed * step
            if e.y < -6 then
                e.y = H + 6
                e.x = rng:NextNumber(0, W)
            end
            local x = e.x + math.sin(clock * 0.8 + e.phase) * e.sway
            e.object.Position = UDim2.fromOffset(x, e.y)
            e.object.BackgroundTransparency = 0.45 + 0.35 * math.sin(clock * 1.6 + e.phase)
        end
    end

    local pulse = 0.5 + 0.5 * math.sin(clock * 2.2)
    signalGradient.Offset = Vector2.new(((clock * 0.35) % 2) - 1, 0)
    bloom.BackgroundTransparency = 0.95 - 0.035 * pulse
    shellEdge.Transparency = 0.14 - 0.1 * pulse
    navDot.BackgroundTransparency = 0.15 + 0.5 * pulse
    footDot.BackgroundTransparency = 0.15 + 0.5 * pulse
    cloudDot.BackgroundTransparency = 0.1 + 0.6 * pulse
    caret.BackgroundTransparency = clock % 1 < 0.55 and 0 or 0.8
    cloudSheen.Position = UDim2.fromOffset(-90 + ((clock * 70) % 320), -20)
end)

-- ======================================================================
-- teardown
-- ======================================================================
on(gui.Destroying, function()
    if cameraConnection then cameraConnection:Disconnect() end
    for _, c in ipairs(connections) do c:Disconnect() end
end)

-- entrance
shellScale.Scale = fit * 0.86
bloomScale.Scale = fit * 0.86
shell.Rotation = -2
tween(shellScale, 0.42, {Scale = fit}, Enum.EasingStyle.Back)
tween(bloomScale, 0.42, {Scale = fit}, Enum.EasingStyle.Back)
tween(shell, 0.42, {Rotation = 0})

end

-- ======================================================================
-- ======================================================================
-- BOOT SEQUENCE
-- ======================================================================
-- ======================================================================

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

for _, name in ipairs({"MidnightPortal", "MidnightInterface"}) do
    local old = playerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local portal = Instance.new("ScreenGui")
portal.Name = "MidnightPortal"
portal.ResetOnSpawn = false
portal.IgnoreGuiInset = true
portal.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
portal.DisplayOrder = 50
portal.Parent = playerGui

local P = {
    void  = Color3.fromRGB(3, 3, 4),
    panel = Color3.fromRGB(10, 10, 13),
    line  = Color3.fromRGB(54, 18, 24),
    red   = Color3.fromRGB(255, 36, 52),
    deep  = Color3.fromRGB(120, 12, 22),
    text  = Color3.fromRGB(240, 240, 244),
    muted = Color3.fromRGB(128, 124, 132),
}
local MONO = Enum.Font.Code

local links = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(links, c)
    return c
end
local function make(class, parent, props)
    local object = Instance.new(class)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end
local function box(parent, pos, size, color, transparency)
    return make("Frame", parent, {
        Position = pos, Size = size, BackgroundColor3 = color,
        BackgroundTransparency = transparency or 0, BorderSizePixel = 0,
    })
end
local function tween(object, duration, props, style)
    local t = TweenService:Create(object,
        TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

local backdrop = box(portal, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), P.void, 0.12)
backdrop.ZIndex = 1

-- scanned grid behind the logo
local field = box(backdrop, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), P.void, 1)
field.ZIndex = 2
field.ClipsDescendants = true
for i = 0, 40 do
    box(field, UDim2.fromScale(i / 40, 0), UDim2.new(0, 1, 1, 0), P.red, 0.96).ZIndex = 2
end
for i = 0, 22 do
    box(field, UDim2.fromScale(0, i / 22), UDim2.new(1, 0, 0, 1), P.red, 0.96).ZIndex = 2
end

local core = make("Frame", backdrop, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(430, 150), BackgroundTransparency = 1, ZIndex = 5,
})

-- RGB-split wordmark
local function word(offsetX, offsetY, colour, transparency, zindex)
    return make("TextLabel", core, {
        Position = UDim2.fromOffset(offsetX, offsetY), Size = UDim2.fromOffset(430, 64),
        BackgroundTransparency = 1, Text = "L A R P", Font = MONO, TextSize = 52,
        TextColor3 = colour, TextTransparency = transparency,
        TextXAlignment = Enum.TextXAlignment.Center, ZIndex = zindex,
    })
end
local ghostA = word(-3, 0, Color3.fromRGB(255, 40, 60), 0.5, 5)
local ghostB = word(3, 0, Color3.fromRGB(60, 190, 255), 0.6, 5)
local mark = word(0, 0, P.text, 0, 6)

local tagline = make("TextLabel", core, {
    Position = UDim2.fromOffset(0, 66), Size = UDim2.fromOffset(430, 20),
    BackgroundTransparency = 1, Text = "FIGHT IN A TOWN  ·  OPERATOR CONSOLE",
    Font = MONO, TextSize = 11, TextColor3 = P.muted,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6,
})

local track = box(core, UDim2.fromOffset(65, 100), UDim2.fromOffset(300, 2), P.line)
track.ZIndex = 6
local fill = box(track, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), P.red)
fill.ZIndex = 7
local glowTip = box(track, UDim2.fromOffset(0, -3), UDim2.fromOffset(10, 8), P.red, 0.4)
glowTip.ZIndex = 7

local status = make("TextLabel", core, {
    Position = UDim2.fromOffset(65, 110), Size = UDim2.fromOffset(300, 18),
    BackgroundTransparency = 1, Text = "linking…", Font = MONO, TextSize = 10,
    TextColor3 = P.muted, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6,
})
local percent = make("TextLabel", core, {
    Position = UDim2.fromOffset(65, 110), Size = UDim2.fromOffset(300, 18),
    BackgroundTransparency = 1, Text = "0%", Font = MONO, TextSize = 10,
    TextColor3 = P.red, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6,
})

-- corner brackets
local brackets = {}
local function bracket(x, y, ax, ay)
    local a = box(backdrop, UDim2.new(0.5, x, 0.5, y), UDim2.fromOffset(22, 2), P.red, 0.25)
    a.AnchorPoint = Vector2.new(ax, ay)
    a.ZIndex = 5
    local b = box(backdrop, UDim2.new(0.5, x, 0.5, y), UDim2.fromOffset(2, 22), P.red, 0.25)
    b.AnchorPoint = Vector2.new(ax, ay)
    b.ZIndex = 5
    table.insert(brackets, a)
    table.insert(brackets, b)
end
bracket(-260, -110, 0, 0)
bracket(258, -110, 1, 0)
bracket(-260, 110, 0, 1)
bracket(258, 110, 1, 1)

-- falling glyph rain
local rng = Random.new(5150)
local glyphs = {"0", "1", "/", "\\", "·", "#", "x", "+"}
local rain = {}
for i = 1, 34 do
    local l = make("TextLabel", backdrop, {
        Position = UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
        Size = UDim2.fromOffset(10, 14), BackgroundTransparency = 1,
        Text = glyphs[rng:NextInteger(1, #glyphs)], Font = MONO, TextSize = 11,
        TextColor3 = P.red, TextTransparency = rng:NextNumber(0.5, 0.9), ZIndex = 3,
    })
    rain[i] = {object = l, x = rng:NextNumber(0, 1), y = rng:NextNumber(0, 1), speed = rng:NextNumber(0.05, 0.3)}
end

local clock = 0
local backlog = 0
local scrambleUntil = 0
local finished = false
on(RunService.RenderStepped, function(dt)
    if finished then return end
    backlog = backlog + dt
    if backlog < 1 / 30 then return end
    clock = clock + backlog
    local step = backlog
    backlog = 0

    for _, r in ipairs(rain) do
        r.y = r.y + r.speed * step
        if r.y > 1.05 then
            r.y = -0.05
            r.x = rng:NextNumber(0, 1)
            r.object.Text = glyphs[rng:NextInteger(1, #glyphs)]
        end
        r.object.Position = UDim2.fromScale(r.x, r.y)
    end

    local jitter = clock < scrambleUntil and 4 or 1.6
    ghostA.Position = UDim2.fromOffset(-jitter + math.sin(clock * 23) * jitter, math.sin(clock * 17) * 0.8)
    ghostB.Position = UDim2.fromOffset(jitter + math.cos(clock * 19) * jitter, math.cos(clock * 13) * 0.8)
    field.Rotation = math.sin(clock * 0.25) * 0.6
    glowTip.Position = UDim2.fromOffset(fill.AbsoluteSize.X - 5, -3)
    glowTip.BackgroundTransparency = 0.25 + 0.3 * math.abs(math.sin(clock * 4))
end)

local function setStatus(value)
    status.Text = value
    scrambleUntil = clock + 0.22
end

local steps = {
    {0.22, "handshake"},
    {0.45, "pulling modules"},
    {0.68, "mapping remotes"},
    {0.88, "building interface"},
    {1.00, "ready"},
}

local function launch()
    if finished then return end
    finished = true
    tween(core, 0.25, {Size = UDim2.fromOffset(470, 150)})
    for _, label in ipairs({mark, ghostA, ghostB, tagline, status, percent}) do
        tween(label, 0.3, {TextTransparency = 1})
    end
    tween(backdrop, 0.42, {BackgroundTransparency = 1})
    tween(track, 0.3, {BackgroundTransparency = 1})
    tween(fill, 0.3, {BackgroundTransparency = 1})
    tween(glowTip, 0.3, {BackgroundTransparency = 1})
    for _, r in ipairs(rain) do tween(r.object, 0.3, {TextTransparency = 1}) end
    for _, b in ipairs(brackets) do tween(b, 0.3, {BackgroundTransparency = 1}) end

    task.delay(0.34, function()
        local ok, err = pcall(startMain, "Combat")
        if not ok then
            warn("[interface] failed to start:", err)
            finished = false
            backdrop.BackgroundTransparency = 0.12
            for _, label in ipairs({mark, tagline, status}) do label.TextTransparency = 0 end
            setStatus("start failed — retrying")
            task.delay(1, launch)
            return
        end
        for _, c in ipairs(links) do c:Disconnect() end
        portal:Destroy()
    end)
end

task.spawn(function()
    for _, entry in ipairs(steps) do
        if not portal.Parent then return end
        local target, caption = entry[1], entry[2]
        setStatus(caption)
        tween(fill, 0.34, {Size = UDim2.fromScale(target, 1)})
        local from = tonumber(string.match(percent.Text, "%d+")) or 0
        local to = math.floor(target * 100)
        for v = from, to, math.max(1, math.floor((to - from) / 12)) do
            percent.Text = v .. "%"
            task.wait(0.022)
        end
        percent.Text = to .. "%"
        task.wait(0.16)
    end
    task.wait(0.18)
    launch()
end)
