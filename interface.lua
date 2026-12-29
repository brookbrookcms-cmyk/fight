-- interface.lua | Roblox client | Luau
local function startMain(initialPage)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local previous = playerGui:FindFirstChild("MidnightInterface")
if previous then previous:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "MidnightInterface"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local C = {
    base = Color3.fromRGB(8, 13, 32),
    side = Color3.fromRGB(11, 19, 44),
    panel = Color3.fromRGB(16, 27, 57),
    raised = Color3.fromRGB(23, 37, 72),
    line = Color3.fromRGB(45, 66, 112),
    text = Color3.fromRGB(231, 239, 255),
    muted = Color3.fromRGB(143, 163, 203),
    accent = Color3.fromRGB(105, 145, 255),
    glow = Color3.fromRGB(151, 188, 255),
}
local motion = true
local starsEnabled = true
local glowEnabled = true
local connections = {}
local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end
local function make(class, parent, props)
    local object = Instance.new(class)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(parent, radius)
    return make("UICorner", parent, {CornerRadius = UDim.new(0, radius)})
end
local function stroke(parent, color, transparency)
    return make("UIStroke", parent, {Color = color, Transparency = transparency or 0, Thickness = 1})
end
local function frame(parent, position, size, color)
    return make("Frame", parent, {
        Position = position, Size = size, BackgroundColor3 = color,
        BorderSizePixel = 0,
    })
end
local function label(parent, value, position, size, font, textSize, color)
    return make("TextLabel", parent, {
        Position = position, Size = size, BackgroundTransparency = 1,
        Text = value, Font = font or Enum.Font.Gotham,
        TextSize = textSize or 14, TextColor3 = color or C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
end
local function button(parent, value, position, size)
    return make("TextButton", parent, {
        Position = position, Size = size, BackgroundColor3 = C.raised,
        BorderSizePixel = 0, Text = value, Font = Enum.Font.GothamMedium,
        TextSize = 14, TextColor3 = C.text, AutoButtonColor = false,
    })
end
local activeTweens = setmetatable({}, {__mode = "k"})
local function animate(object, duration, properties)
    local old = activeTweens[object]
    if old then old:Cancel() end
    if not motion or duration == 0 then
        for key, value in pairs(properties) do object[key] = value end
        return
    end
    local tween = TweenService:Create(object, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), properties)
    activeTweens[object] = tween
    tween:Play()
end

local shade = frame(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(708, 452), Color3.new(0, 0, 0))
shade.AnchorPoint = Vector2.new(0.5, 0.5)
shade.BackgroundTransparency = 0.48
round(shade, 19)
local scale = make("UIScale", shade, {Scale = 1})
local window = frame(shade, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.base)
round(window, 18)
stroke(window, C.line)
window.ClipsDescendants = true

local sidebar = frame(window, UDim2.fromOffset(0, 0), UDim2.new(0, 185, 1, 0), C.side)
local divider = frame(window, UDim2.fromOffset(184, 0), UDim2.new(0, 1, 1, 0), C.line)
local mark = frame(sidebar, UDim2.fromOffset(17, 19), UDim2.fromOffset(34, 34), C.raised)
round(mark, 10)
stroke(mark, C.accent, 0.35)
local emblem = label(mark, "✦", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), Enum.Font.GothamBold, 23, C.glow)
emblem.TextXAlignment = Enum.TextXAlignment.Center
label(sidebar, "MIDNIGHT", UDim2.fromOffset(60, 19), UDim2.fromOffset(119, 20), Enum.Font.GothamBold, 14)
label(sidebar, "Control panel", UDim2.fromOffset(60, 38), UDim2.fromOffset(119, 16), nil, 10, C.muted)
label(sidebar, "NAVIGATION", UDim2.fromOffset(20, 85), UDim2.fromOffset(150, 18), Enum.Font.GothamBold, 10, C.muted)
label(sidebar, "RightShift  •  Toggle", UDim2.new(0, 18, 1, -37), UDim2.fromOffset(160, 22), nil, 11, C.muted)

local content = frame(window, UDim2.fromOffset(185, 0), UDim2.new(1, -185, 1, 0), C.base)
local header = frame(content, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 64), C.base)
header.BackgroundTransparency = 1
local title = label(header, "Overview", UDim2.fromOffset(22, 9), UDim2.new(1, -80, 0, 28), Enum.Font.GothamBold, 21)
local subtitle = label(header, "Interface home", UDim2.fromOffset(23, 36), UDim2.new(1, -80, 0, 18), nil, 11, C.muted)
local close = button(header, "×", UDim2.new(1, -48, 0, 16), UDim2.fromOffset(32, 32))
close.TextSize = 22
round(close, 9)
stroke(close, C.line)
frame(content, UDim2.fromOffset(22, 63), UDim2.new(1, -44, 0, 1), C.line)

local body = frame(content, UDim2.fromOffset(22, 80), UDim2.new(1, -44, 1, -98), C.base)
body.BackgroundTransparency = 1
local pages = {}
local function page(name)
    local p = frame(body, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.base)
    p.BackgroundTransparency = 1
    p.Visible = false
    pages[name] = p
    return p
end
local overview = page("Overview")
local sky = frame(overview, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 182), C.side)
round(sky, 14)
sky.ClipsDescendants = true
stroke(sky, C.line)
make("UIGradient", sky, {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(5, 10, 35)),
        ColorSequenceKeypoint.new(0.58, Color3.fromRGB(21, 39, 96)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(52, 64, 126)),
    }),
})
local halo = frame(sky, UDim2.new(0.77, -48, 0.40, -48), UDim2.fromOffset(96, 96), C.glow)
round(halo, 48)
halo.BackgroundTransparency = 0.88
local moon = frame(sky, UDim2.new(0.77, -19, 0.40, -19), UDim2.fromOffset(38, 38), Color3.fromRGB(193, 211, 255))
round(moon, 19)
local starLayer = frame(sky, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.base)
starLayer.BackgroundTransparency = 1
local rng = Random.new(481)
local stars = {}
for i = 1, 48 do
    local s = frame(starLayer, UDim2.fromScale(rng:NextNumber(0.02, 0.98), rng:NextNumber(0.04, 0.75)),
        UDim2.fromOffset(i % 7 == 0 and 3 or 2, i % 7 == 0 and 3 or 2), C.text)
    s.BackgroundTransparency = rng:NextNumber(0.12, 0.65)
    round(s, 3)
    table.insert(stars, s)
end
local function ridge(y, color, seed)
    local random = Random.new(seed)
    for i = 0, 8 do
        local height = random:NextInteger(20, 55)
        local peak = frame(sky, UDim2.new(i / 8, -28, 1, y - height / 2), UDim2.fromOffset(58, height), color)
        peak.Rotation = 35
    end
    frame(sky, UDim2.new(0, 0, 1, y), UDim2.new(1, 0, 0, -y + 8), color)
end
ridge(-37, Color3.fromRGB(23, 34, 74), 13)
ridge(-17, Color3.fromRGB(12, 21, 48), 45)
label(sky, "MIDNIGHT SKY", UDim2.fromOffset(16, 13), UDim2.fromOffset(190, 18), Enum.Font.GothamBold, 10, C.glow)
label(sky, "Night console", UDim2.fromOffset(16, 32), UDim2.fromOffset(205, 26), Enum.Font.GothamBold, 19)

local card = frame(overview, UDim2.fromOffset(0, 196), UDim2.new(1, 0, 0, 105), C.panel)
round(card, 12)
stroke(card, C.line, 0.25)
label(card, "Welcome", UDim2.fromOffset(15, 11), UDim2.new(1, -30, 0, 24), Enum.Font.GothamBold, 17)
local welcome = label(card, "Use the sections on the left to customize this interface.", UDim2.fromOffset(15, 39), UDim2.new(1, -30, 0, 44), nil, 13, C.muted)
welcome.TextWrapped = true
welcome.TextYAlignment = Enum.TextYAlignment.Top

local appearance = page("Appearance")
local settings = page("Settings")
local function option(parent, index, heading, description, initial, callback)
    local row = frame(parent, UDim2.fromOffset(0, (index - 1) * 78), UDim2.new(1, 0, 0, 68), C.panel)
    round(row, 11)
    stroke(row, C.line, 0.3)
    label(row, heading, UDim2.fromOffset(13, 9), UDim2.new(1, -85, 0, 22), Enum.Font.GothamBold, 14)
    label(row, description, UDim2.fromOffset(13, 32), UDim2.new(1, -85, 0, 25), nil, 11, C.muted)
    local toggle = button(row, "", UDim2.new(1, -61, 0.5, -13), UDim2.fromOffset(46, 26))
    round(toggle, 13)
    local knob = frame(toggle, UDim2.fromOffset(3, 3), UDim2.fromOffset(20, 20), C.text)
    round(knob, 10)
    local value = initial
    local function refresh()
        animate(toggle, 0.18, {BackgroundColor3 = value and C.accent or C.raised})
        animate(knob, 0.18, {Position = UDim2.fromOffset(value and 23 or 3, 3)})
    end
    refresh()
    connect(toggle.Activated, function()
        value = not value
        refresh()
        callback(value)
    end)
end
option(appearance, 1, "Sky stars", "Show stars in the sky artwork", true, function(value)
    starsEnabled = value
    starLayer.Visible = value
end)
option(appearance, 2, "Moon glow", "Show the moon halo", true, function(value)
    glowEnabled = value
    halo.Visible = value
end)
option(settings, 1, "Animations", "Enable interface transitions", true, function(value)
    motion = value
end)

local nav = {}
local descriptions = {Overview = "Interface home", Appearance = "Sky and visual effects", Settings = "Interface preferences"}
local selected
local function selectPage(name)
    if selected == name then return end
    selected = name
    title.Text = name
    subtitle.Text = descriptions[name]
    for key, p in pairs(pages) do p.Visible = key == name end
    for key, item in pairs(nav) do
        local chosen = key == name
        item.bar.Visible = chosen
        animate(item.button, 0.18, {BackgroundColor3 = chosen and C.raised or C.side})
        item.button.TextColor3 = chosen and C.text or C.muted
    end
end
for index, name in ipairs({"Overview", "Appearance", "Settings"}) do
    local b = button(sidebar, "     " .. name, UDim2.fromOffset(12, 112 + (index - 1) * 43), UDim2.new(1, -24, 0, 37))
    b.TextXAlignment = Enum.TextXAlignment.Left
    round(b, 9)
    local bar = frame(b, UDim2.fromOffset(0, 8), UDim2.fromOffset(3, 21), C.accent)
    round(bar, 3)
    nav[name] = {button = b, bar = bar}
    connect(b.Activated, function() selectPage(name) end)
end
selectPage(initialPage or "Overview")

local launcher = button(gui, "✦", UDim2.new(0, 16, 0.5, -21), UDim2.fromOffset(42, 42))
launcher.BackgroundColor3 = C.side
launcher.TextColor3 = C.glow
launcher.TextSize = 23
round(launcher, 13)
stroke(launcher, C.accent, 0.2)
local opened = true
local transition = 0
local fit = 1
local function setOpen(value)
    if opened == value then return end
    opened = value
    transition = transition + 1
    local current = transition
    if value then
        shade.Visible = true
        scale.Scale = fit * 0.94
        animate(scale, 0.23, {Scale = fit})
    else
        animate(scale, 0.18, {Scale = fit * 0.94})
        task.delay(motion and 0.19 or 0, function()
            if transition == current and not opened and shade.Parent then shade.Visible = false end
        end)
    end
end
connect(close.Activated, function() setOpen(false) end)
connect(launcher.Activated, function() setOpen(not opened) end)
connect(UserInputService.InputBegan, function(input, processed)
    if not processed and input.KeyCode == Enum.KeyCode.RightShift then setOpen(not opened) end
end)

local cameraConnection
local function resize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local viewport = camera.ViewportSize
    fit = math.max(0.25, math.min(1, (viewport.X - 24) / 708, (viewport.Y - 24) / 452))
    scale.Scale = opened and fit or fit * 0.94
end
local function watchCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
    resize()
end
connect(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()

local alive = true
connect(gui.Destroying, function()
    alive = false
    if cameraConnection then cameraConnection:Disconnect() end
    for _, connection in ipairs(connections) do connection:Disconnect() end
end)
task.spawn(function()
    local index = 1
    while alive do
        task.wait(0.24)
        if alive and motion and starsEnabled and opened and selected == "Overview" then
            local s = stars[index]
            animate(s, 0.35, {BackgroundTransparency = rng:NextNumber(0.1, 0.7)})
            index = index % #stars + 1
        end
    end
end)

end

-- Portal | Roblox client | Luau
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("MidnightPortal")
if old then old:Destroy() end
local previousMain = playerGui:FindFirstChild("MidnightInterface")
if previousMain then previousMain:Destroy() end

local portal = Instance.new("ScreenGui")
portal.Name = "MidnightPortal"
portal.ResetOnSpawn = false
portal.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
portal.Parent = playerGui

local C = {
    dark = Color3.fromRGB(7, 11, 27),
    panel = Color3.fromRGB(15, 24, 48),
    raised = Color3.fromRGB(24, 37, 70),
    line = Color3.fromRGB(51, 73, 119),
    blue = Color3.fromRGB(108, 154, 255),
    light = Color3.fromRGB(226, 237, 255),
    muted = Color3.fromRGB(148, 168, 206),
    green = Color3.fromRGB(96, 218, 160),
}
local function make(class, parent, props)
    local obj = Instance.new(class)
    for key, value in pairs(props) do obj[key] = value end
    obj.Parent = parent
    return obj
end
local function box(parent, pos, size, color, transparency)
    return make("Frame", parent, {
        Position = pos, Size = size, BackgroundColor3 = color,
        BackgroundTransparency = transparency or 0, BorderSizePixel = 0,
    })
end
local function round(obj, radius)
    make("UICorner", obj, {CornerRadius = UDim.new(0, radius)})
end
local function border(obj, color, transparency)
    make("UIStroke", obj, {Color = color, Transparency = transparency or 0, Thickness = 1})
end
local function label(parent, value, x, y, w, h, size, color, bold)
    return make("TextLabel", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = value, TextSize = size,
        TextColor3 = color, Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
    })
end
local function button(parent, value, x, y, w, h)
    local b = make("TextButton", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.raised, BorderSizePixel = 0, AutoButtonColor = false,
        Text = value, TextColor3 = C.light, Font = Enum.Font.GothamMedium, TextSize = 13,
    })
    round(b, 9)
    return b
end
local function tween(obj, duration, props)
    local t = TweenService:Create(obj, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
    t:Play()
    return t
end
local connections = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(connections, c)
    return c
end
local function hover(b, normal, over)
    on(b.MouseEnter, function() tween(b, 0.15, {BackgroundColor3 = over}) end)
    on(b.MouseLeave, function() tween(b, 0.18, {BackgroundColor3 = normal}) end)
end

local root = box(portal, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.dark, 0.32)
local stage = box(root, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(860, 470), C.dark)
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.ClipsDescendants = true
round(stage, 17)
border(stage, C.line, 0.1)
local scale = make("UIScale", stage, {Scale = 1})
make("UIGradient", stage, {
    Rotation = 25,
    Color = ColorSequence.new(Color3.fromRGB(10, 16, 38), Color3.fromRGB(17, 29, 62)),
})

local rng = Random.new(771)
local dust = {}
for i = 1, 70 do
    local d = box(stage, UDim2.fromScale(rng:NextNumber(), rng:NextNumber()),
        UDim2.fromOffset(i % 6 == 0 and 3 or 2, i % 6 == 0 and 3 or 2), C.light, rng:NextNumber(0.55, 0.9))
    round(d, 3)
    dust[i] = d
end

local top = box(stage, UDim2.fromOffset(0, 0), UDim2.fromOffset(860, 52), C.panel, 0.12)
box(top, UDim2.new(0, 0, 1, -1), UDim2.new(1, 0, 0, 1), C.line)
label(top, "✦  MIDNIGHT", 20, 0, 155, 52, 17, C.light, true)
label(top, "Portal   /   Interface", 185, 0, 250, 52, 12, C.muted)
local minimize = button(top, "−", 806, 10, 34, 32)
border(minimize, C.line, 0.15)
hover(minimize, C.raised, C.line)
label(stage, "INTERFACE PORTAL", 25, 66, 410, 21, 11, C.blue, true)

local orbit = {}
for i = 1, 44 do
    local d = box(stage, UDim2.fromOffset(0, 0), UDim2.fromOffset(5, 1), C.blue, 0.48)
    orbit[i] = d
end
local hero = box(stage, UDim2.fromOffset(33, 135), UDim2.fromOffset(440, 226), C.panel)
hero.ClipsDescendants = true
round(hero, 10)
border(hero, C.blue, 0.1)
make("UIGradient", hero, {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(5, 10, 36)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(42, 63, 126)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 107, 166)),
    }),
})
local scene = box(hero, UDim2.fromOffset(-8, -6), UDim2.fromOffset(456, 238), C.dark, 1)
local halo = box(scene, UDim2.fromOffset(304, 13), UDim2.fromOffset(80, 80), C.blue, 0.86)
round(halo, 40)
local moon = box(scene, UDim2.fromOffset(326, 35), UDim2.fromOffset(36, 36), C.light)
round(moon, 18)
local skyStars = {}
for i = 1, 42 do
    local d = box(scene, UDim2.fromOffset(rng:NextInteger(5, 447), rng:NextInteger(6, 137)),
        UDim2.fromOffset(i % 8 == 0 and 3 or 2, i % 8 == 0 and 3 or 2), C.light, rng:NextNumber(0.15, 0.65))
    round(d, 3)
    skyStars[i] = d
end
-- Distant and near buildings form an original night skyline.
for layer = 1, 2 do
    local x = -4
    while x < 460 do
        local width = rng:NextInteger(15, 36)
        local height = rng:NextInteger(layer == 1 and 27 or 18, layer == 1 and 66 or 44)
        local floor = layer == 1 and 181 or 205
        local color = layer == 1 and Color3.fromRGB(28, 42, 83) or Color3.fromRGB(12, 23, 49)
        local building = box(scene, UDim2.fromOffset(x, floor - height), UDim2.fromOffset(width, height), color)
        for wy = 5, height - 5, 8 do
            for wx = 4, width - 4, 7 do
                if rng:NextNumber() < 0.46 then
                    box(building, UDim2.fromOffset(wx, wy), UDim2.fromOffset(2, 3), C.blue, 0.3)
                end
            end
        end
        x = x + width + rng:NextInteger(1, 4)
    end
end
box(scene, UDim2.fromOffset(0, 203), UDim2.fromOffset(456, 40), Color3.fromRGB(9, 17, 38))
local tiles = {}
for y = 0, 5 do
    for x = 0, 7 do
        local tile = box(hero, UDim2.fromOffset(x * 55, y * 38), UDim2.fromOffset(56, 39),
            Color3.fromRGB(28 + rng:NextInteger(0, 12), 43, 82), 0)
        table.insert(tiles, {object = tile, delay = math.sqrt((x - 3.5)^2 + (y - 2.5)^2) * 0.055})
    end
end
local sweep = box(hero, UDim2.fromOffset(-70, -30), UDim2.fromOffset(26, 310), C.light, 0.94)
sweep.Rotation = 22
label(hero, "MIDNIGHT SKY", 13, 194, 220, 25, 12, C.light, true)

local function corner(x, y, dx, dy)
    box(stage, UDim2.fromOffset(x, y), UDim2.fromOffset(18, 2), C.blue, 0.1)
    box(stage, UDim2.fromOffset(dx, dy), UDim2.fromOffset(2, 18), C.blue, 0.1)
end
corner(24, 126, 24, 126)
corner(465, 126, 481, 126)
corner(24, 368, 24, 352)
corner(465, 368, 481, 352)

label(stage, "Night console", 26, 387, 450, 27, 19, C.light, true)
label(stage, "Animated interface preview", 26, 415, 450, 20, 12, C.muted)

local card = box(stage, UDim2.fromOffset(509, 78), UDim2.fromOffset(328, 367), C.panel, 0.03)
round(card, 13)
border(card, C.line)
box(card, UDim2.fromOffset(14, 0), UDim2.fromOffset(300, 2), C.blue)
label(card, "CONTROL PANEL", 17, 13, 190, 18, 10, C.muted, true)
local ready = box(card, UDim2.fromOffset(245, 13), UDim2.fromOffset(67, 21), C.green, 0.84)
round(ready, 7)
label(ready, "● READY", 6, 0, 60, 21, 10, C.green, true)
label(card, "Midnight", 17, 35, 285, 31, 24, C.light, true)
label(card, "Open the main interface.", 17, 68, 285, 21, 13, C.muted)
box(card, UDim2.fromOffset(17, 99), UDim2.fromOffset(294, 1), C.line)
label(card, "SECTIONS", 17, 107, 220, 18, 10, C.muted, true)
local selected = "Overview"
local rows = {}
for i, name in ipairs({"Overview", "Appearance", "Settings"}) do
    local b = button(card, name, 17, 130 + (i - 1) * 43, 294, 36)
    b.TextXAlignment = Enum.TextXAlignment.Left
    b.Text = "    " .. name
    border(b, C.line, 0.35)
    rows[name] = b
    on(b.Activated, function()
        selected = name
        for key, row in pairs(rows) do
            tween(row, 0.16, {BackgroundColor3 = key == selected and C.line or C.raised})
        end
    end)
end
rows.Overview.BackgroundColor3 = C.line
local run = button(card, "Open interface   →", 17, 270, 294, 43)
run.BackgroundColor3 = C.blue
run.TextColor3 = C.dark
run.Font = Enum.Font.GothamBold
hover(run, C.blue, Color3.fromRGB(153, 185, 255))
local status = label(card, "Select a section to open it directly.", 17, 320, 294, 30, 11, C.muted)
local progress = box(card, UDim2.fromOffset(17, 351), UDim2.fromOffset(294, 3), C.raised)
round(progress, 3)
local fill = box(progress, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), C.blue)
round(fill, 3)

local launcher = make("TextButton", portal, {
    Position = UDim2.new(0, 16, 0.5, -21), Size = UDim2.fromOffset(42, 42),
    BackgroundColor3 = C.panel, BorderSizePixel = 0, Text = "✦",
    TextSize = 23, TextColor3 = C.blue, Font = Enum.Font.GothamBold, Visible = false,
})
round(launcher, 12)
border(launcher, C.line)
on(minimize.Activated, function() root.Visible = false launcher.Visible = true end)
on(launcher.Activated, function() root.Visible = true launcher.Visible = false end)

local splash = box(root, UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), C.dark)
local splashGroup = make("CanvasGroup", splash, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(300, 90), BackgroundTransparency = 1,
})
local logo = label(splashGroup, "✦  MIDNIGHT", 0, 0, 300, 56, 32, C.light, true)
logo.TextXAlignment = Enum.TextXAlignment.Center
local line = box(splashGroup, UDim2.fromOffset(48, 65), UDim2.fromOffset(204, 2), C.line)
local lineFill = box(line, UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), C.blue)
local function resize()
    local camera = workspace.CurrentCamera
    if camera then
        local v = camera.ViewportSize
        scale.Scale = math.max(0.2, math.min(1, (v.X - 20) / 860, (v.Y - 20) / 470))
    end
end
local cameraConnection
local function watchCamera()
    if cameraConnection then cameraConnection:Disconnect() end
    if workspace.CurrentCamera then
        cameraConnection = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
    end
    resize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()
local elapsed = 0
local pending = 0
on(RunService.RenderStepped, function(dt)
    if not root.Visible then return end
    pending = pending + dt
    if pending < 1 / 30 then return end
    elapsed = elapsed + pending
    pending = 0
    for i, d in ipairs(orbit) do
        local angle = i / #orbit * math.pi * 2 + elapsed * 0.24
        d.Position = UDim2.fromOffset(253 + math.cos(angle) * 248, 248 + math.sin(angle) * 139)
        d.Rotation = math.deg(math.atan2(139 * math.cos(angle), -248 * math.sin(angle)))
    end
    scene.Position = UDim2.fromOffset(-8 + math.sin(elapsed * 0.65) * 3, -6 + math.cos(elapsed * 0.7) * 2)
    sweep.Position = UDim2.fromOffset(-70 + (elapsed * 65) % 570, -30)
    for i = 1, #skyStars do
        skyStars[i].BackgroundTransparency = 0.38 + 0.23 * math.sin(elapsed * 1.8 + i * 1.7)
    end
    for i = 1, #dust do
        dust[i].BackgroundTransparency = 0.72 + 0.17 * math.sin(elapsed + i)
    end
end)
on(portal.Destroying, function()
    if cameraConnection then cameraConnection:Disconnect() end
    for _, c in ipairs(connections) do c:Disconnect() end
end)

tween(lineFill, 1.25, {Size = UDim2.fromScale(1, 1)})
task.delay(1.35, function()
    if not portal.Parent then return end
    for _, tile in ipairs(tiles) do
        task.delay(tile.delay, function()
            if tile.object.Parent then
                local t = tween(tile.object, 0.36, {BackgroundTransparency = 1})
                t.Completed:Once(function() tile.object:Destroy() end)
            end
        end)
    end
    tween(splashGroup, 0.25, {GroupTransparency = 1})
    tween(splash, 0.35, {BackgroundTransparency = 1})
    task.delay(0.36, function() if splash.Parent then splash:Destroy() end end)
end)

local opening = false
on(run.Activated, function()
    if opening then return end
    opening = true
    run.Text = "Opening…"
    status.Text = "Starting the interface."
    tween(fill, 0.45, {Size = UDim2.fromScale(1, 1)})
    task.delay(0.48, function()
        if not portal.Parent then return end
        local ok, err = pcall(startMain, selected)
        if ok then
            portal:Destroy()
        else
            opening = false
            run.Text = "Open interface   →"
            status.Text = "Could not open. Try again."
            fill.Size = UDim2.fromScale(0, 1)
            warn(err)
        end
    end)
end)
