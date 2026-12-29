-- interface.lua | Roblox client | Luau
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
selectPage("Overview")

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
