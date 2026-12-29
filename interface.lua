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
-- GAME PORTAL
-- ======================================================================
-- ======================================================================

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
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

-- ---------------------------------------------------------------- palette
local P = {
    back   = Color3.fromRGB(8, 8, 10),
    sheet  = Color3.fromRGB(14, 14, 17),
    card   = Color3.fromRGB(21, 21, 25),
    raised = Color3.fromRGB(32, 32, 37),
    line   = Color3.fromRGB(44, 44, 50),
    amber  = Color3.fromRGB(255, 148, 20),
    deep   = Color3.fromRGB(176, 86, 6),
    green  = Color3.fromRGB(62, 212, 112),
    text   = Color3.fromRGB(242, 242, 246),
    muted  = Color3.fromRGB(142, 142, 150),
    faint  = Color3.fromRGB(96, 96, 104),
}
local MONO = Enum.Font.Code
local SANS = Enum.Font.GothamMedium
local BOLD = Enum.Font.GothamBold
local PW, PH = 904, 524

-- ---------------------------------------------------------------- helpers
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
local function round(object, radius)
    return make("UICorner", object, {CornerRadius = UDim.new(0, radius or 6)})
end
local function edge(object, colour, transparency, thickness)
    return make("UIStroke", object, {
        Color = colour or P.line, Transparency = transparency or 0,
        Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end
local function box(parent, x, y, w, h, colour, transparency)
    return make("Frame", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = colour or P.card, BackgroundTransparency = transparency or 0,
        BorderSizePixel = 0,
    })
end
local function label(parent, value, x, y, w, h, size, colour, font, align)
    return make("TextLabel", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = value, Font = font or SANS,
        TextSize = size or 12, TextColor3 = colour or P.text,
        TextXAlignment = align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    })
end
local function tap(parent, x, y, w, h)
    return make("TextButton", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        AutoButtonColor = false,
    })
end
local playing = setmetatable({}, {__mode = "k"})
local function tween(object, duration, props, style, direction)
    local old = playing[object]
    if old then old:Cancel() end
    local t = TweenService:Create(object,
        TweenInfo.new(duration, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
    playing[object] = t
    t:Play()
    return t
end
local function hoverTint(button, idle, over, ring, ringIdle, ringOver)
    on(button.MouseEnter, function()
        tween(button, 0.15, {BackgroundColor3 = over})
        if ring then tween(ring, 0.15, {Transparency = ringOver}) end
    end)
    on(button.MouseLeave, function()
        tween(button, 0.2, {BackgroundColor3 = idle})
        if ring then tween(ring, 0.2, {Transparency = ringIdle}) end
    end)
end

-- ---------------------------------------------------------------- shell
local dim = box(portal, 0, 0, 0, 0, Color3.new(0, 0, 0), 0.35)
dim.Size = UDim2.fromScale(1, 1)
dim.ZIndex = 1

local sheet = make("Frame", dim, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = P.back,
    BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2,
})
round(sheet, 10)
edge(sheet, P.line, 0.3)
local sheetScale = make("UIScale", sheet, {Scale = 1})

-- slow colour blooms drifting behind everything
local blobs = {}
for i = 1, 3 do
    local hue = i == 1 and P.amber or (i == 2 and Color3.fromRGB(80, 120, 255) or Color3.fromRGB(240, 60, 90))
    local b = box(sheet, 0, 0, 340, 340, hue, 0.93)
    b.ZIndex = 2
    round(b, 170)
    blobs[i] = {object = b, phase = i * 2.1, radiusX = 230 + i * 40, radiusY = 110 + i * 25}
end

-- faint grid
local grid = box(sheet, -40, -40, PW + 80, PH + 80, P.back, 1)
grid.ZIndex = 2
for x = 0, math.ceil((PW + 80) / 40) do
    box(grid, x * 40, 0, 1, PH + 80, P.text, 0.965).ZIndex = 2
end
for y = 0, math.ceil((PH + 80) / 40) do
    box(grid, 0, y * 40, PW + 80, 1, P.text, 0.965).ZIndex = 2
end

-- ---------------------------------------------------------------- top bar
local top = box(sheet, 0, 0, PW, 40, P.back, 1)
top.ZIndex = 20
box(sheet, 0, 40, PW, 1, P.line).ZIndex = 20

local wordmarkGhostA = label(top, "⌁ LARP", 17, 0, 110, 40, 17, Color3.fromRGB(255, 120, 40), BOLD)
wordmarkGhostA.TextTransparency = 0.55
wordmarkGhostA.ZIndex = 21
local wordmarkGhostB = label(top, "⌁ LARP", 19, 0, 110, 40, 17, Color3.fromRGB(60, 190, 255), BOLD)
wordmarkGhostB.TextTransparency = 0.6
wordmarkGhostB.ZIndex = 21
local wordmark = label(top, "⌁ LARP", 18, 0, 110, 40, 17, P.text, BOLD)
wordmark.ZIndex = 22

box(top, 104, 12, 1, 16, P.line).ZIndex = 21
local crumb = label(top, "Universe", 116, 0, 230, 40, 11, P.muted, SANS)
crumb.ZIndex = 21

local meterHolder = box(top, PW - 492, 14, 16, 12, P.back, 1)
meterHolder.ZIndex = 21
local meters = {}
for i = 1, 4 do
    local m = box(meterHolder, (i - 1) * 4, 0, 2, 12, P.muted, 0.3)
    m.AnchorPoint = Vector2.new(0, 1)
    m.Position = UDim2.fromOffset((i - 1) * 4, 12)
    m.ZIndex = 21
    meters[i] = m
end

local onlineDot = box(top, PW - 466, 18, 5, 5, P.green)
onlineDot.ZIndex = 21
round(onlineDot, 5)
local onlineText = label(top, "0 online", PW - 456, 0, 80, 40, 11, P.green, SANS)
onlineText.ZIndex = 21

local searchBtn = tap(top, PW - 366, 9, 104, 22)
searchBtn.BackgroundColor3 = P.raised
searchBtn.BackgroundTransparency = 0.35
searchBtn.ZIndex = 21
round(searchBtn, 5)
local searchRing = edge(searchBtn, P.line, 0.3)
label(searchBtn, "⌕  Search", 9, 0, 70, 22, 11, P.muted, SANS).ZIndex = 22
label(searchBtn, "⌘/", 0, 0, 94, 22, 10, P.faint, MONO, Enum.TextXAlignment.Right).ZIndex = 22
hoverTint(searchBtn, P.raised, P.line, searchRing, 0.3, 0)

local avatar = box(top, PW - 250, 9, 22, 22, P.raised)
avatar.ZIndex = 21
round(avatar, 5)
label(avatar, "◕", 0, 0, 22, 22, 13, P.muted, SANS, Enum.TextXAlignment.Center).ZIndex = 22
label(top, "Nov", PW - 222, 6, 44, 14, 10, P.text, BOLD).ZIndex = 21
label(top, "lv. 7", PW - 222, 20, 44, 14, 9, P.faint, SANS).ZIndex = 21
local licencePill = box(top, PW - 172, 11, 92, 18, P.green, 0.82)
licencePill.ZIndex = 21
round(licencePill, 4)
local licencePillText = label(licencePill, "Lifetime · 1231231d", 0, 0, 92, 18, 9, P.green, SANS, Enum.TextXAlignment.Center)
licencePillText.ZIndex = 22

local function topChip(glyph, x)
    local b = tap(top, PW + x, 10, 20, 20)
    b.Text = glyph
    b.Font = SANS
    b.TextSize = 13
    b.TextColor3 = P.muted
    b.ZIndex = 21
    round(b, 4)
    on(b.MouseEnter, function() tween(b, 0.14, {BackgroundTransparency = 0.6, TextColor3 = P.text}) end)
    on(b.MouseLeave, function() tween(b, 0.18, {BackgroundTransparency = 1, TextColor3 = P.muted}) end)
    b.BackgroundColor3 = P.raised
    b.BackgroundTransparency = 1
    return b
end
local menuChip = topChip("≡", -72)
local minChip = topChip("—", -48)
local closeChip = topChip("✕", -24)

-- ---------------------------------------------------------------- stage
local stage = box(sheet, 0, 41, PW, PH - 41, P.back, 1)
stage.ZIndex = 10
stage.ClipsDescendants = true

local backChip = tap(stage, 20, 10, 82, 24)
backChip.BackgroundColor3 = P.raised
backChip.BackgroundTransparency = 0.4
backChip.ZIndex = 30
round(backChip, 5)
local backRing = edge(backChip, P.line, 0.35)
label(backChip, "←  Universe", 10, 0, 70, 24, 11, P.muted, SANS).ZIndex = 31
hoverTint(backChip, P.raised, P.line, backRing, 0.35, 0)

-- ======================================================================
-- universe view: a fanned mosaic of game cards
-- ======================================================================
local universe = box(stage, 0, 0, PW, PH - 41, P.back, 1)
universe.ZIndex = 11

local catalogue = {
    {name = "LARP in a town",  tag = "FIGHT IN A TOWN", hue = Color3.fromRGB(255, 148, 20),  live = true},
    {name = "Block Siege",     tag = "SIEGE",           hue = Color3.fromRGB(90, 150, 255),  live = true},
    {name = "Rift Runners",    tag = "PARKOUR",         hue = Color3.fromRGB(120, 230, 170), live = false},
    {name = "Night Market",    tag = "TRADING",         hue = Color3.fromRGB(230, 90, 160),  live = true},
    {name = "Driftline",       tag = "RACING",          hue = Color3.fromRGB(255, 90, 60),   live = false},
    {name = "Deep Harbour",    tag = "SURVIVAL",        hue = Color3.fromRGB(70, 200, 230),  live = true},
    {name = "Paper Tower",     tag = "OBBY",            hue = Color3.fromRGB(250, 210, 80),  live = false},
    {name = "Static Field",    tag = "SHOOTER",         hue = Color3.fromRGB(160, 120, 255), live = true},
    {name = "Red Yard",        tag = "BRAWL",           hue = Color3.fromRGB(240, 60, 70),   live = true},
    {name = "Soft Reset",      tag = "PUZZLE",          hue = Color3.fromRGB(130, 230, 120), live = false},
    {name = "Chrome Alley",    tag = "ROLEPLAY",        hue = Color3.fromRGB(190, 190, 210), live = true},
    {name = "Last Carriage",   tag = "HORROR",          hue = Color3.fromRGB(150, 70, 230),  live = false},
}

local tileW, tileH, gap = 116, 78, 12
local cols, rows = 4, 3
local mosaicX = 56
local mosaicY = 70
local tiles = {}

for index, item in ipairs(catalogue) do
    local col = (index - 1) % cols
    local row = math.floor((index - 1) / cols)
    local homeX = mosaicX + col * (tileW + gap)
    local homeY = mosaicY + row * (tileH + gap)

    local tile = tap(universe, homeX, homeY, tileW, tileH)
    tile.BackgroundColor3 = P.card
    tile.BackgroundTransparency = 0
    tile.ClipsDescendants = true
    tile.ZIndex = 12
    round(tile, 7)
    local ring = edge(tile, P.line, 0.25)

    -- generated thumbnail: angled colour bands, no external assets
    local artRng = Random.new(index * 977)
    for band = 1, 5 do
        local strip = box(tile, -30 + (band - 1) * 30, -24, 26, tileH + 48, item.hue, 0.55 + artRng:NextNumber(0, 0.3))
        strip.Rotation = 22
        strip.ZIndex = 12
    end
    local wash = box(tile, 0, 0, tileW, tileH, Color3.new(0, 0, 0), 0.35)
    wash.ZIndex = 13
    make("UIGradient", wash, {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.85),
            NumberSequenceKeypoint.new(1, 0.05),
        }),
    })
    local tileTag = label(tile, item.tag, 9, 7, tileW - 18, 12, 8, item.hue, BOLD)
    tileTag.ZIndex = 14
    local tileName = label(tile, item.name, 9, tileH - 26, tileW - 18, 16, 11, P.text, BOLD)
    tileName.ZIndex = 14
    tileName.TextTruncate = Enum.TextTruncate.AtEnd
    local statusDot = box(tile, tileW - 16, 10, 5, 5, item.live and P.green or P.faint)
    statusDot.ZIndex = 14
    round(statusDot, 5)

    local lift = make("UIScale", tile, {Scale = 1})
    on(tile.MouseEnter, function()
        tween(lift, 0.16, {Scale = 1.05})
        tween(ring, 0.16, {Transparency = 0, Color = item.hue})
    end)
    on(tile.MouseLeave, function()
        tween(lift, 0.2, {Scale = 1})
        tween(ring, 0.2, {Transparency = 0.25, Color = P.line})
    end)

    tiles[index] = {
        object = tile, lift = lift, ring = ring, item = item,
        homeX = homeX, homeY = homeY,
        delay = 0.03 * ((col + row * 0.6) + artRng:NextNumber(0, 0.4)),
    }
end

-- ======================================================================
-- detail view: hero preview + game card
-- ======================================================================
local detail = box(stage, 0, 0, PW, PH - 41, P.back, 1)
detail.ZIndex = 11
detail.Visible = false

local heroW, heroH = 500, 300
local heroX, heroY = 42, 78
local hero = box(detail, heroX, heroY, heroW, heroH, P.card)
hero.ZIndex = 12
hero.ClipsDescendants = true
round(hero, 6)

local heroArt = box(hero, -14, -14, heroW + 28, heroH + 28, Color3.fromRGB(96, 170, 220))
heroArt.ZIndex = 12
local artRng = Random.new(31337)
-- generated "gameplay" art: tumbling blocks over a horizon
make("UIGradient", heroArt, {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(126, 196, 236)),
        ColorSequenceKeypoint.new(0.52, Color3.fromRGB(196, 222, 236)),
        ColorSequenceKeypoint.new(0.53, Color3.fromRGB(118, 158, 106)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 118, 70)),
    }),
})
local blocks = {}
local blockHues = {
    Color3.fromRGB(246, 196, 56), Color3.fromRGB(58, 86, 212),
    Color3.fromRGB(94, 196, 84), Color3.fromRGB(236, 128, 56),
}
for i = 1, 14 do
    local size = artRng:NextInteger(26, 62)
    local homeX = artRng:NextInteger(40, heroW - 60)
    local homeY = artRng:NextInteger(90, heroH - 40)
    local b = box(heroArt, homeX, homeY,
        size, math.floor(size * artRng:NextNumber(0.5, 1.1)), blockHues[artRng:NextInteger(1, #blockHues)])
    b.Rotation = artRng:NextInteger(-45, 45)
    b.ZIndex = 13
    round(b, 3)
    blocks[i] = {
        object = b, homeX = homeX, homeY = homeY,
        spin = artRng:NextNumber(-18, 18),
        bob = artRng:NextNumber(2, 7),
        phase = artRng:NextNumber(0, 6.3),
    }
end
local heroShade = box(hero, 0, 0, heroW, heroH, Color3.new(0, 0, 0), 0)
heroShade.ZIndex = 14
make("UIGradient", heroShade, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.9),
        NumberSequenceKeypoint.new(0.6, 0.85),
        NumberSequenceKeypoint.new(1, 0.25),
    }),
})
local heroCaption = label(hero, "DROP KICK SOMEONE!", 16, heroH - 34, heroW - 32, 22, 15, P.text, BOLD)
heroCaption.ZIndex = 15

-- breathing corner brackets around the hero
local brackets = {}
local function bracketPair(x, y, ax, ay)
    local a = box(detail, x, y, 26, 2, P.amber, 0.15)
    a.AnchorPoint = Vector2.new(ax, ay)
    a.Position = UDim2.fromOffset(x, y)
    a.ZIndex = 16
    local b = box(detail, x, y, 2, 26, P.amber, 0.15)
    b.AnchorPoint = Vector2.new(ax, ay)
    b.Position = UDim2.fromOffset(x, y)
    b.ZIndex = 16
    table.insert(brackets, {a = a, b = b, x = x, y = y, ax = ax, ay = ay})
end
bracketPair(heroX - 10, heroY - 10, 0, 0)
bracketPair(heroX + heroW + 10, heroY - 10, 1, 0)
bracketPair(heroX - 10, heroY + heroH + 10, 0, 1)
bracketPair(heroX + heroW + 10, heroY + heroH + 10, 1, 1)

local heroRule = box(detail, heroX + 24, heroY + heroH + 22, 240, 2, P.amber, 0.25)
heroRule.ZIndex = 16
make("UIGradient", heroRule, {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(1, 1),
    }),
})

-- ---------------------------------------------------------------- card
local cardW, cardH = 286, 404
local cardX = PW - cardW - 34
local card = box(detail, cardX, 56, cardW, cardH, P.sheet)
card.ZIndex = 20
round(card, 9)
edge(card, P.line, 0.2)
local cardLift = make("UIScale", card, {Scale = 1})

local pad = 16
local inner = cardW - pad * 2

label(card, "FIGHT IN A TOWN", pad, 12, 150, 14, 9, P.faint, BOLD).ZIndex = 21
local thisGame = box(card, cardW - pad - 82, 11, 82, 17, P.green, 0.85)
thisGame.ZIndex = 21
round(thisGame, 4)
local thisGameText = label(thisGame, "◆ THIS GAME", 0, 0, 82, 17, 9, P.green, BOLD, Enum.TextXAlignment.Center)
thisGameText.ZIndex = 22

local cardTitle = label(card, "LARP in a town", pad, 30, inner, 28, 21, P.text, BOLD)
cardTitle.ZIndex = 21
local cardBlurb = make("TextLabel", card, {
    Position = UDim2.fromOffset(pad, 58), Size = UDim2.fromOffset(inner, 30),
    BackgroundTransparency = 1, Font = SANS, TextSize = 11, TextColor3 = P.muted,
    Text = "Fight in a Town combat, auto-weave & ESP suite powered by LARPWare.",
    TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 21,
})

box(card, pad, 96, inner, 1, P.line).ZIndex = 21

local statW = math.floor(inner / 3)
local function stat(index, heading)
    local x = pad + (index - 1) * statW
    if index > 1 then box(card, x - 6, 103, 1, 26, P.line).ZIndex = 21 end
    label(card, heading, x, 102, statW, 12, 8, P.faint, BOLD).ZIndex = 21
    return x
end
local onlineX = stat(1, "ONLINE")
local statusX = stat(2, "STATUS")
local updatedX = stat(3, "UPDATED")

local liveDot = box(card, onlineX, 120, 5, 5, P.green)
liveDot.ZIndex = 21
round(liveDot, 5)
local liveCount = label(card, "0", onlineX + 10, 114, 40, 16, 12, P.text, BOLD)
liveCount.ZIndex = 21
local liveSuffix = label(card, "live", onlineX + 34, 115, 30, 15, 9, P.faint, SANS)
liveSuffix.ZIndex = 21

local statusDot2 = box(card, statusX, 120, 5, 5, P.green)
statusDot2.ZIndex = 21
round(statusDot2, 5)
label(card, "LIVE", statusX + 10, 114, 60, 16, 11, P.green, BOLD).ZIndex = 21
local updatedText = label(card, "Just now", updatedX, 114, statW, 16, 11, P.text, BOLD)
updatedText.ZIndex = 21

box(card, pad, 138, inner, 1, P.line).ZIndex = 21

label(card, "TOP CONFIGS", pad, 144, 120, 14, 8, P.faint, BOLD).ZIndex = 21
label(card, "400 shared · click to copy", pad, 144, inner, 14, 8, P.faint, SANS, Enum.TextXAlignment.Right).ZIndex = 21

local configs = {
    {name = "main",   uses = "251 uses"},
    {name = "goated", uses = "212 uses"},
    {name = "ba",     uses = "123 uses"},
}
for index, config in ipairs(configs) do
    local y = 162 + (index - 1) * 32
    local row = tap(card, pad, y, inner, 30)
    row.BackgroundColor3 = P.card
    row.BackgroundTransparency = 0.25
    row.ZIndex = 21
    round(row, 5)
    local rowRing = edge(row, P.line, 0.55)
    label(row, config.name, 10, 4, 110, 13, 11, P.amber, BOLD).ZIndex = 22
    label(row, "by Anonymous", 10, 16, 110, 11, 9, P.faint, SANS).ZIndex = 22
    local uses = label(row, config.uses, 0, 0, inner - 52, 30, 9, P.faint, SANS, Enum.TextXAlignment.Right)
    uses.ZIndex = 22
    local copy = tap(row, inner - 44, 7, 36, 16)
    copy.BackgroundColor3 = P.amber
    copy.BackgroundTransparency = 0.78
    copy.ZIndex = 22
    round(copy, 3)
    local copyText = label(copy, "COPY", 0, 0, 36, 16, 8, P.amber, BOLD, Enum.TextXAlignment.Center)
    copyText.ZIndex = 23
    hoverTint(row, P.card, P.raised, rowRing, 0.55, 0.15)
    local busy = false
    local function doCopy()
        if busy then return end
        busy = true
        copy.BackgroundTransparency = 0.25
        copyText.Text = "COPIED"
        copyText.TextColor3 = P.text
        if setclipboard then pcall(setclipboard, "larp::config::" .. config.name) end
        task.delay(1.1, function()
            if not copy.Parent then return end
            busy = false
            tween(copy, 0.3, {BackgroundTransparency = 0.78})
            copyText.Text = "COPY"
            copyText.TextColor3 = P.amber
        end)
    end
    on(copy.Activated, doCopy)
    on(row.Activated, doCopy)
end

label(card, "LICENSE", pad, 262, 100, 12, 8, P.faint, BOLD).ZIndex = 21
local licenceText = label(card, "Lifetime (1231231d 12h left)", pad, 275, inner - 60, 16, 11, P.amber, BOLD)
licenceText.ZIndex = 21
local authBadge = box(card, cardW - pad - 56, 274, 56, 17, P.green, 0.85)
authBadge.ZIndex = 21
round(authBadge, 4)
label(authBadge, "◆ GAUTH", 0, 0, 56, 17, 8, P.green, BOLD, Enum.TextXAlignment.Center).ZIndex = 22

local licenceRule = box(card, pad, 297, inner, 2, P.amber)
licenceRule.ZIndex = 21
local licenceRuleGradient = make("UIGradient", licenceRule, {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.1),
        NumberSequenceKeypoint.new(0.5, 0.6),
        NumberSequenceKeypoint.new(1, 0.1),
    }),
})

-- run button
local run = tap(card, pad, 308, inner, 38)
run.BackgroundColor3 = P.amber
run.ZIndex = 21
round(run, 5)
make("UIGradient", run, {Color = ColorSequence.new(Color3.fromRGB(255, 170, 40), Color3.fromRGB(226, 112, 10))})
local runScale = make("UIScale", run, {Scale = 1})
local runSheen = box(run, -70, -10, 36, 58, Color3.new(1, 1, 1), 0.82)
runSheen.Rotation = 18
runSheen.ZIndex = 21
run.ClipsDescendants = true
local runSpinner = label(run, "◐", 12, 0, 20, 38, 14, Color3.fromRGB(60, 26, 0), BOLD, Enum.TextXAlignment.Center)
runSpinner.ZIndex = 22
local runText = label(run, "Run", 0, 0, inner, 38, 14, Color3.fromRGB(42, 18, 0), BOLD, Enum.TextXAlignment.Center)
runText.ZIndex = 22
local runArrow = label(run, "›", inner - 26, 0, 16, 38, 20, Color3.fromRGB(60, 26, 0), BOLD, Enum.TextXAlignment.Center)
runArrow.ZIndex = 22

on(run.MouseEnter, function() tween(runScale, 0.14, {Scale = 1.02}) end)
on(run.MouseLeave, function() tween(runScale, 0.18, {Scale = 1}) end)

-- download strip (hidden until Run)
local strip = box(card, pad, 308, inner, 38, P.card)
strip.ZIndex = 23
strip.Visible = false
round(strip, 5)
edge(strip, P.line, 0.4)
local stripTitle = label(strip, "Checking cache…", 10, 4, inner - 50, 14, 10, P.text, BOLD)
stripTitle.ZIndex = 24
local stripPercent = label(strip, "0%", 0, 4, inner - 10, 14, 10, P.amber, BOLD, Enum.TextXAlignment.Right)
stripPercent.ZIndex = 24
local stripSize = label(strip, "0.00 MB / 2.60 MB", 10, 22, inner - 20, 12, 8, P.faint, SANS)
stripSize.ZIndex = 24
local stripTrack = box(strip, 10, 20, inner - 20, 3, P.raised)
stripTrack.ZIndex = 24
round(stripTrack, 3)
local stripFill = box(stripTrack, 0, 0, 0, 3, P.amber)
stripFill.Size = UDim2.new(0, 0, 1, 0)
stripFill.ZIndex = 25
round(stripFill, 3)
local stripKnob = box(stripTrack, -5, -4, 11, 11, P.amber)
stripKnob.ZIndex = 26
round(stripKnob, 6)
edge(stripKnob, Color3.fromRGB(70, 32, 0), 0.4)

-- secondary buttons
local function secondary(x, w, value, action)
    local b = tap(card, x, 354, w, 30)
    b.BackgroundColor3 = P.card
    b.ZIndex = 21
    round(b, 5)
    local ring = edge(b, P.line, 0.35)
    local t = label(b, value, 0, 0, w, 30, 10, P.muted, BOLD, Enum.TextXAlignment.Center)
    t.ZIndex = 22
    hoverTint(b, P.card, P.raised, ring, 0.35, 0)
    on(b.MouseEnter, function() tween(t, 0.14, {TextColor3 = P.text}) end)
    on(b.MouseLeave, function() tween(t, 0.18, {TextColor3 = P.muted}) end)
    on(b.Activated, function() if action then action(t) end end)
    return b, t
end
local halfW = math.floor((inner - 8) / 2)
secondary(pad, halfW, "COPY LOADER", function(t)
    if setclipboard then pcall(setclipboard, 'loadstring(game:HttpGet("https://example.invalid/loader"))()') end
    local old = t.Text
    t.Text = "COPIED"
    task.delay(1.1, function() if t.Parent then t.Text = old end end)
end)
secondary(pad + halfW + 8, halfW, "DISCORD", function(t)
    local old = t.Text
    t.Text = "LINK COPIED"
    task.delay(1.1, function() if t.Parent then t.Text = old end end)
end)

-- ======================================================================
-- view switching
-- ======================================================================
local view = "universe"
local busy = false

local function showUniverse()
    if view == "universe" or busy then return end
    view = "universe"
    crumb.Text = "Universe"
    detail.Visible = false
    universe.Visible = true
    for _, tile in ipairs(tiles) do
        local object = tile.object
        object.Position = UDim2.fromOffset(tile.homeX, tile.homeY + 26)
        object.Rotation = -4
        tile.lift.Scale = 0.9
        object.BackgroundTransparency = 1
        task.delay(tile.delay, function()
            if not object.Parent then return end
            tween(object, 0.42, {Position = UDim2.fromOffset(tile.homeX, tile.homeY), Rotation = 0, BackgroundTransparency = 0})
            tween(tile.lift, 0.42, {Scale = 1}, Enum.EasingStyle.Back)
        end)
    end
end

local function showDetail(item)
    if view == "detail" then return end
    view = "detail"
    crumb.Text = "Universe  ›  " .. item.name
    cardTitle.Text = item.name
    universe.Visible = false
    detail.Visible = true

    hero.Position = UDim2.fromOffset(heroX - 24, heroY)
    hero.BackgroundTransparency = 1
    heroShade.BackgroundTransparency = 1
    tween(hero, 0.45, {Position = UDim2.fromOffset(heroX, heroY), BackgroundTransparency = 0})
    tween(heroShade, 0.45, {BackgroundTransparency = 0})

    card.Position = UDim2.fromOffset(cardX + 30, 56)
    cardLift.Scale = 0.96
    tween(card, 0.42, {Position = UDim2.fromOffset(cardX, 56)})
    tween(cardLift, 0.42, {Scale = 1}, Enum.EasingStyle.Back)

    for _, bracket in ipairs(brackets) do
        local ox = bracket.ax == 0 and -18 or 18
        local oy = bracket.ay == 0 and -18 or 18
        bracket.a.Position = UDim2.fromOffset(bracket.x + ox, bracket.y + oy)
        bracket.b.Position = UDim2.fromOffset(bracket.x + ox, bracket.y + oy)
        tween(bracket.a, 0.5, {Position = UDim2.fromOffset(bracket.x, bracket.y)})
        tween(bracket.b, 0.5, {Position = UDim2.fromOffset(bracket.x, bracket.y)})
    end

    heroRule.Size = UDim2.fromOffset(0, 2)
    tween(heroRule, 0.6, {Size = UDim2.fromOffset(240, 2)})
end

for _, tile in ipairs(tiles) do
    on(tile.object.Activated, function()
        if busy then return end
        showDetail(tile.item)
    end)
end
on(backChip.Activated, showUniverse)

-- ======================================================================
-- run / download / handoff
-- ======================================================================
local handing = false
local function handOff()
    if handing then return end
    handing = true
    tween(sheetScale, 0.3, {Scale = 1.06})
    tween(sheet, 0.3, {BackgroundTransparency = 1})
    tween(dim, 0.34, {BackgroundTransparency = 1})
    for _, child in ipairs(sheet:GetDescendants()) do
        if child:IsA("GuiObject") then
            pcall(function() tween(child, 0.26, {BackgroundTransparency = 1}) end)
        end
        if child:IsA("TextLabel") or child:IsA("TextButton") then
            pcall(function() tween(child, 0.26, {TextTransparency = 1}) end)
        end
    end
    task.delay(0.34, function()
        local ok, err = pcall(startMain, "Combat")
        if not ok then
            warn("[portal] interface failed to start:", err)
            handing = false
            busy = false
            dim.BackgroundTransparency = 0.35
            sheet.BackgroundTransparency = 0
            sheetScale.Scale = 1
            stripTitle.Text = "Start failed — tap Run to retry"
            return
        end
        for _, c in ipairs(links) do c:Disconnect() end
        portal:Destroy()
    end)
end

local downloadSteps = {
    {0.10, "Checking cache…"},
    {0.34, "Downloading LARP in a town…"},
    {0.62, "Downloading LARP in a town…"},
    {0.85, "Verifying signature…"},
    {1.00, "Injecting…"},
}

on(run.Activated, function()
    if busy then return end
    busy = true
    runText.Text = "Starting"
    tween(run, 0.2, {BackgroundTransparency = 0.4})
    strip.Visible = true
    strip.BackgroundTransparency = 1
    tween(strip, 0.25, {BackgroundTransparency = 0})
    stripFill.Size = UDim2.new(0, 0, 1, 0)
    stripPercent.Text = "0%"

    task.spawn(function()
        local shown = 0
        for _, step in ipairs(downloadSteps) do
            if not portal.Parent then return end
            local target, caption = step[1], step[2]
            stripTitle.Text = caption
            tween(stripFill, 0.4, {Size = UDim2.new(target, 0, 1, 0)})
            local to = math.floor(target * 100)
            while shown < to do
                shown = math.min(to, shown + math.max(1, math.floor((to - shown) / 6)))
                stripPercent.Text = shown .. "%"
                stripSize.Text = string.format("%.2f MB / 2.60 MB", 2.6 * shown / 100)
                task.wait(0.03)
            end
            task.wait(0.14)
        end
        task.wait(0.2)
        handOff()
    end)
end)

on(closeChip.Activated, function()
    tween(sheetScale, 0.22, {Scale = 0.94})
    tween(dim, 0.24, {BackgroundTransparency = 1})
    tween(sheet, 0.24, {BackgroundTransparency = 1})
    task.delay(0.26, function()
        for _, c in ipairs(links) do c:Disconnect() end
        if portal.Parent then portal:Destroy() end
    end)
end)
on(minChip.Activated, function() handOff() end)
local ambientOn = true
on(menuChip.Activated, function()
    ambientOn = not ambientOn
    grid.Visible = ambientOn
    for _, blob in ipairs(blobs) do blob.object.Visible = ambientOn end
    tween(menuChip, 0.2, {TextColor3 = ambientOn and P.muted or P.amber})
end)

-- drag the sheet by its top bar
local dragging, dragStart, dragOrigin = false, nil, nil
on(top.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        dragOrigin = sheet.Position
    end
end)
on(UserInputService.InputChanged, function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragStart
        sheet.Position = UDim2.new(
            dragOrigin.X.Scale, dragOrigin.X.Offset + delta.X,
            dragOrigin.Y.Scale, dragOrigin.Y.Offset + delta.Y)
    end
end)
on(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- ---------------------------------------------------------------- fit
local fit = 1
local cameraConnection
local function resize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    fit = math.max(0.3, math.min(1, (v.X - 26) / PW, (v.Y - 26) / PH))
    if not handing then sheetScale.Scale = fit end
end
local function watchCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
    resize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()

on(portal.Destroying, function()
    if cameraConnection then cameraConnection:Disconnect() end
    for _, c in ipairs(links) do c:Disconnect() end
end)

-- ======================================================================
-- ambient loop
-- ======================================================================
local clock = 0
local backlog = 0
local onlineShown = 0
local onlineTarget = 40
local liveShown = 0
local liveTarget = 22

on(RunService.RenderStepped, function(dt)
    if handing or not sheet.Parent then return end
    backlog = backlog + dt
    if backlog < 1 / 32 then return end
    clock = clock + backlog
    backlog = 0

    for _, blob in ipairs(blobs) do
        blob.object.Position = UDim2.fromOffset(
            PW / 2 - 170 + math.cos(clock * 0.14 + blob.phase) * blob.radiusX,
            PH / 2 - 170 + math.sin(clock * 0.11 + blob.phase) * blob.radiusY)
    end
    grid.Position = UDim2.fromOffset(-40 + ((clock * 5) % 40), -40 + ((clock * 3) % 40))

    local jitter = (math.sin(clock * 0.8) > 0.93) and 3 or 1.2
    wordmarkGhostA.Position = UDim2.fromOffset(18 - jitter + math.sin(clock * 21) * jitter, math.sin(clock * 15) * 0.7)
    wordmarkGhostB.Position = UDim2.fromOffset(18 + jitter + math.cos(clock * 17) * jitter, math.cos(clock * 13) * 0.7)

    for i, m in ipairs(meters) do
        local height = 4 + 8 * math.abs(math.sin(clock * 2.1 + i * 0.9))
        m.Size = UDim2.fromOffset(2, height)
    end

    if onlineShown < onlineTarget then
        onlineShown = math.min(onlineTarget, onlineShown + 1)
        onlineText.Text = onlineShown .. " online"
    end
    local breathe = 0.5 + 0.5 * math.sin(clock * 2.4)
    onlineDot.BackgroundTransparency = 0.1 + 0.5 * breathe

    if view == "detail" then
        if liveShown < liveTarget then
            liveShown = math.min(liveTarget, liveShown + 1)
            liveCount.Text = tostring(liveShown)
        end
        liveDot.BackgroundTransparency = 0.1 + 0.5 * breathe
        statusDot2.BackgroundTransparency = 0.1 + 0.5 * breathe

        heroArt.Position = UDim2.fromOffset(-14 + math.sin(clock * 0.5) * 6, -14 + math.cos(clock * 0.42) * 4)
        for _, blk in ipairs(blocks) do
            blk.object.Rotation = blk.object.Rotation + blk.spin * (1 / 32)
            blk.object.Position = UDim2.fromOffset(
                blk.homeX + math.cos(clock * 0.9 + blk.phase) * blk.bob * 0.5,
                blk.homeY + math.sin(clock * 1.4 + blk.phase) * blk.bob)
        end
        heroCaption.TextTransparency = (math.sin(clock * 9) > 0.985) and 0.6 or 0

        local reach = 1 + 0.06 * breathe
        for _, bracket in ipairs(brackets) do
            bracket.a.Size = UDim2.fromOffset(26 * reach, 2)
            bracket.b.Size = UDim2.fromOffset(2, 26 * reach)
        end

        licenceRuleGradient.Offset = Vector2.new(((clock * 0.3) % 2) - 1, 0)
        runSheen.Position = UDim2.fromOffset(-70 + ((clock * 150) % (inner + 160)), -10)
        thisGameText.TextTransparency = 0.15 * breathe

        if busy then
            runSpinner.Text = ({"◐", "◓", "◑", "◒"})[math.floor(clock * 8) % 4 + 1]
            stripKnob.Position = UDim2.fromOffset(stripFill.AbsoluteSize.X - 5, -4)
        else
            runSpinner.Text = "◆"
        end
    end
end)

-- ======================================================================
-- entrance
-- ======================================================================
sheetScale.Scale = 0.9
sheet.BackgroundTransparency = 1
dim.BackgroundTransparency = 1
tween(dim, 0.3, {BackgroundTransparency = 0.35})
tween(sheet, 0.3, {BackgroundTransparency = 0})
tween(sheetScale, 0.5, {Scale = 1}, Enum.EasingStyle.Back)

for _, tile in ipairs(tiles) do
    local object = tile.object
    object.Position = UDim2.fromOffset(tile.homeX + 40, tile.homeY + 46)
    object.Rotation = -8
    object.BackgroundTransparency = 1
    tile.lift.Scale = 0.82
    task.delay(0.18 + tile.delay * 2.2, function()
        if not object.Parent then return end
        tween(object, 0.55, {Position = UDim2.fromOffset(tile.homeX, tile.homeY), Rotation = 0, BackgroundTransparency = 0})
        tween(tile.lift, 0.55, {Scale = 1}, Enum.EasingStyle.Back)
    end)
end

-- open straight onto the featured game, the way the capture does
task.delay(1.15, function()
    if portal.Parent and view == "universe" then
        showDetail(catalogue[1])
    end
end)
