-- hazel.lua | Roblox client | Luau
-- Hazel — soft glass interface, key-gated.

-- ======================================================================
-- configuration
-- ======================================================================
local CONFIG = {
    brand      = "Hazel",
    game       = "Fight in a Town",
    headline   = "Fight and do parkour",
    blurb      = "Combat, auto-weave, traversal and overlays for Fight in a Town.",

    -- Optional: a Roblox asset id for the hero image. Leave blank to use the
    -- picture embedded at the bottom of this file.
    heroAssetId = "",

    -- Key system -------------------------------------------------------
    -- Where players go to collect a key. Leave blank and the "Get a key"
    -- button hands over today's key directly, which is handy while testing.
    getKeyUrl   = "",
    -- Optional HTTPS endpoint. Hazel appends ?key=... and accepts the key
    -- when the body contains "valid" or "true".
    keyEndpoint = "",
    -- Keys that always work, for you.
    masterKeys  = {"HAZEL-OWNER-ACCESS"},
    -- Changes the daily key sequence. Keep it private.
    keySalt     = 48271,
    -- Remembers a good key between sessions where the executor allows it.
    rememberKey = true,
    keyFile     = "hazel/key.txt",
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ======================================================================
-- palette, drawn from the rooftop photograph
-- ======================================================================
local T = {
    ink       = Color3.fromRGB(13, 15, 26),
    deep      = Color3.fromRGB(21, 25, 42),
    slate     = Color3.fromRGB(33, 38, 60),
    raised    = Color3.fromRGB(46, 53, 80),
    hair      = Color3.fromRGB(86, 96, 134),
    mist      = Color3.fromRGB(150, 162, 199),
    pale      = Color3.fromRGB(212, 221, 241),
    white     = Color3.fromRGB(249, 250, 255),
    peri      = Color3.fromRGB(140, 157, 212),
    sky       = Color3.fromRGB(178, 196, 228),
    hazel     = Color3.fromRGB(228, 173, 113),
    hazelDeep = Color3.fromRGB(190, 126, 62),
    mint      = Color3.fromRGB(124, 214, 168),
    rose      = Color3.fromRGB(234, 124, 136),
}

-- ======================================================================
-- type
-- ======================================================================
local function face(family, weight)
    local ok, result = pcall(function()
        return Font.new("rbxasset://fonts/families/" .. family .. ".json",
            weight or Enum.FontWeight.Regular, Enum.FontStyle.Normal)
    end)
    if ok and result then return result end
    return nil
end

local F = {
    display     = face("Merriweather", Enum.FontWeight.Bold),
    displaySoft = face("Merriweather", Enum.FontWeight.Regular),
    bold        = face("Montserrat", Enum.FontWeight.Bold),
    semi        = face("Montserrat", Enum.FontWeight.SemiBold),
    body        = face("Montserrat", Enum.FontWeight.Medium),
    light       = face("Montserrat", Enum.FontWeight.Regular),
}
local FALLBACK = {
    display     = Enum.Font.GothamBold,
    displaySoft = Enum.Font.Gotham,
    bold        = Enum.Font.GothamBold,
    semi        = Enum.Font.GothamMedium,
    body        = Enum.Font.GothamMedium,
    light       = Enum.Font.Gotham,
}
local function applyFont(object, key)
    local chosen = F[key]
    if chosen then
        object.FontFace = chosen
    else
        object.Font = FALLBACK[key] or Enum.Font.Gotham
    end
end

-- ======================================================================
-- shared helpers
-- ======================================================================
local function make(class, parent, props)
    local object = Instance.new(class)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(object, radius)
    return make("UICorner", object, {CornerRadius = UDim.new(0, radius or 12)})
end
local function ring(object, colour, transparency, thickness)
    return make("UIStroke", object, {
        Color = colour or T.hair, Transparency = transparency or 0.6,
        Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end
local function pane(parent, x, y, w, h, colour, transparency)
    return make("Frame", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = colour or T.slate,
        BackgroundTransparency = transparency or 0,
        BorderSizePixel = 0,
    })
end
local function write(parent, value, x, y, w, h, size, colour, fontKey, align)
    local object = make("TextLabel", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = value, TextSize = size or 13,
        TextColor3 = colour or T.pale,
        TextXAlignment = align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    })
    applyFont(object, fontKey or "body")
    return object
end
local function press(parent, x, y, w, h)
    return make("TextButton", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        AutoButtonColor = false,
    })
end

local EASE = Enum.EasingStyle.Quint
local function glide(object, duration, props, style, direction)
    local info = TweenInfo.new(duration, style or EASE, direction or Enum.EasingDirection.Out)
    local t = TweenService:Create(object, info, props)
    t:Play()
    return t
end

-- ======================================================================
-- hero picture: embedded, written to disk, served through getcustomasset
-- ======================================================================
local B64SET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function decode64(data)
    local lookup = {}
    for i = 1, 64 do lookup[string.byte(B64SET, i)] = i - 1 end
    local clean = string.gsub(data, "[^A-Za-z0-9+/]", "")
    local out = {}
    local count = #clean
    local index = 1
    while index <= count do
        local n, taken = 0, 0
        for k = 0, 3 do
            local pos = index + k
            if pos <= count then
                n = n * 64 + (lookup[string.byte(clean, pos)] or 0)
                taken = taken + 1
            else
                n = n * 64
            end
        end
        local b1 = math.floor(n / 65536) % 256
        local b2 = math.floor(n / 256) % 256
        local b3 = n % 256
        if taken == 4 then
            out[#out + 1] = string.char(b1, b2, b3)
        elseif taken == 3 then
            out[#out + 1] = string.char(b1, b2)
        elseif taken == 2 then
            out[#out + 1] = string.char(b1)
        end
        index = index + 4
    end
    return table.concat(out)
end

local heroAsset = nil
local function resolveHero()
    if CONFIG.heroAssetId and CONFIG.heroAssetId ~= "" then
        return CONFIG.heroAssetId
    end
    local custom = (type(getcustomasset) == "function" and getcustomasset)
        or (type(getsynasset) == "function" and getsynasset)
    if type(writefile) ~= "function" or not custom then return nil end
    local ok, result = pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("hazel") then
            makefolder("hazel")
        end
        local path = "hazel/hero.jpg"
        if type(isfile) ~= "function" or not isfile(path) then
            writefile(path, decode64(HERO_PICTURE))
        end
        return custom(path)
    end)
    if ok and type(result) == "string" and result ~= "" then return result end
    return nil
end

-- Painted stand-in: layered rooftops under haze, used when the executor
-- cannot serve a local file.
local function paintHero(parent, width, height)
    local sky = pane(parent, 0, 0, width, height, T.sky)
    sky.ZIndex = (parent.ZIndex or 1) + 1
    make("UIGradient", sky, {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(196, 208, 232)),
            ColorSequenceKeypoint.new(0.45, Color3.fromRGB(168, 180, 214)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(129, 140, 180)),
        }),
    })
    local rng = Random.new(8812)
    for layer = 1, 4 do
        local depth = layer / 4
        local tint = Color3.fromRGB(
            math.floor(120 + 46 * (1 - depth)),
            math.floor(130 + 46 * (1 - depth)),
            math.floor(168 + 44 * (1 - depth)))
        local floor = math.floor(height * (0.42 + 0.17 * layer))
        local x = -20
        while x < width + 20 do
            local w = rng:NextInteger(38, 96)
            local h = rng:NextInteger(26, 80) + layer * 10
            local block = pane(parent, x, floor - h, w, h, tint)
            block.ZIndex = (parent.ZIndex or 1) + 1 + layer
            x = x + w + rng:NextInteger(4, 16)
        end
    end
    local ledge = pane(parent, math.floor(width * 0.62), math.floor(height * 0.34),
        math.floor(width * 0.42), height, Color3.fromRGB(198, 208, 228))
    ledge.ZIndex = (parent.ZIndex or 1) + 7
    local cap = pane(parent, math.floor(width * 0.60), math.floor(height * 0.31),
        math.floor(width * 0.44), 14, Color3.fromRGB(216, 224, 240))
    cap.ZIndex = (parent.ZIndex or 1) + 8
    round(cap, 6)
    -- a climber hanging from the ledge
    local figure = math.floor(width * 0.57)
    local top = math.floor(height * 0.30)
    local function limb(dx, dy, w, h, colour, rot)
        local part = pane(parent, figure + dx, top + dy, w, h, colour)
        part.Rotation = rot or 0
        part.ZIndex = (parent.ZIndex or 1) + 9
        round(part, 3)
        return part
    end
    limb(14, 2, 26, 18, Color3.fromRGB(238, 240, 246), -18)
    limb(-4, 10, 18, 16, Color3.fromRGB(236, 238, 244), -8)
    limb(6, 22, 30, 42, Color3.fromRGB(96, 102, 118), -6)
    limb(-10, 34, 18, 30, Color3.fromRGB(242, 244, 250), -14)
    limb(10, 62, 26, 44, Color3.fromRGB(24, 26, 34), -4)
    local haze = pane(parent, 0, 0, width, height, Color3.fromRGB(186, 196, 222), 0.35)
    haze.ZIndex = (parent.ZIndex or 1) + 10
    make("UIGradient", haze, {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.3),
            NumberSequenceKeypoint.new(0.6, 0.72),
            NumberSequenceKeypoint.new(1, 0.95),
        }),
    })
    local caption = write(parent, "FIGHT AND DO PARKOUR!", 22, height - 52, width - 44, 34,
        26, T.white, "bold")
    caption.ZIndex = (parent.ZIndex or 1) + 11
    return sky
end

-- Fills a clipped container with the hero picture and returns the moving
-- layer, so callers can drift it.
local function mountHero(container, width, height)
    heroAsset = heroAsset or resolveHero()
    local layer = make("Frame", container, {
        Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(width, height),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        ZIndex = (container.ZIndex or 1) + 1,
    })
    local drift = make("UIScale", layer, {Scale = 1})
    if heroAsset then
        make("ImageLabel", layer, {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            Image = heroAsset, ScaleType = Enum.ScaleType.Crop,
            ZIndex = layer.ZIndex + 1,
        })
    else
        paintHero(layer, width, height)
    end
    return layer, drift
end

-- ======================================================================
-- key system
-- ======================================================================
local KEYSET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local function keyChunk(seed, length)
    local state = seed % 2147483647
    if state <= 0 then state = state + 2147483646 end
    local out = {}
    for _ = 1, length do
        state = (state * 16807) % 2147483647
        local pick = (state % #KEYSET) + 1
        out[#out + 1] = string.sub(KEYSET, pick, pick)
    end
    return table.concat(out)
end
local function keyForDay(offset)
    local day = math.floor(os.time() / 86400) + (offset or 0)
    local seed = (day * 7919 + CONFIG.keySalt * 131) % 2147483647
    return "HAZEL-" .. keyChunk(seed, 4) .. "-" .. keyChunk(seed * 31 + 7, 4)
end

local Key = {}
function Key.today()
    return keyForDay(0)
end
function Key.normalise(value)
    return string.upper((string.gsub(value or "", "%s", "")))
end
function Key.check(value)
    local candidate = Key.normalise(value)
    if candidate == "" then return false, "Enter a key first." end
    for _, master in ipairs(CONFIG.masterKeys) do
        if candidate == Key.normalise(master) then return true, "Owner key accepted." end
    end
    -- yesterday stays valid so a key collected late at night still works
    for _, offset in ipairs({0, -1}) do
        if candidate == keyForDay(offset) then return true, "Key accepted." end
    end
    if CONFIG.keyEndpoint ~= "" then
        local ok, body = pcall(function()
            return game:HttpGet(CONFIG.keyEndpoint .. "?key=" .. candidate, true)
        end)
        if ok and type(body) == "string" then
            local lowered = string.lower(body)
            if string.find(lowered, "valid", 1, true) or string.find(lowered, "true", 1, true) then
                return true, "Key accepted."
            end
            return false, "That key was rejected."
        end
        return false, "Could not reach the key server."
    end
    return false, "That key is not valid."
end
function Key.remember(value)
    if not CONFIG.rememberKey or type(writefile) ~= "function" then return end
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("hazel") then
            makefolder("hazel")
        end
        writefile(CONFIG.keyFile, Key.normalise(value))
    end)
end
function Key.recall()
    if not CONFIG.rememberKey then return nil end
    if type(readfile) ~= "function" or type(isfile) ~= "function" then return nil end
    local ok, stored = pcall(function()
        if isfile(CONFIG.keyFile) then return readfile(CONFIG.keyFile) end
        return nil
    end)
    if ok and type(stored) == "string" and stored ~= "" then return stored end
    return nil
end
function Key.copy(value)
    if type(setclipboard) == "function" then
        local ok = pcall(setclipboard, value)
        return ok
    end
    return false
end

-- ======================================================================
-- embedded hero picture (JPEG, base64)
-- ======================================================================
HERO_PICTURE = [==[
/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/
2wBDAQcHBwoIChMKChMoGhYaKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wAARCAHWA3ADASIAAhEBAxEB/8QA
HAAAAgMBAQEBAAAAAAAAAAAAAAECAwQFBgcI/8QARBAAAgIBAwIFAgMHAgMFBwUAAAECEQMEEiEFMQYTIkFRB2EUMnEIFSMzgZGxQlIkcqEWJWLB0RcYNENT
ZPAmJ2Oy4f/EABkBAQEBAQEBAAAAAAAAAAAAAAABAgMEBf/EACQRAQEBAAIDAQACAwEBAQAAAAABEQISAyExEyJBBBRRMkJx/9oADAMBAAIRAxEAPwDz+qju
jGvkw5IfJ1tm5GXPj4dHv5/+nCfHKnGgimXTxtMjGDNSJqNElG/YthhbZqx6VumRGOEfsXRiavwr9iUdM7I0phEvhEvxaVlr0rSMVVcYWhbKZbtlAi+TOLpK
I1FkosnEdTUNoolkipP1FnFNWqiTVkEiadF6motE4x+xHerJKaGJonUUYc2r2SaNeaS2M4uo5yM1OJrU9ba4K5apsyga6mr3nkR86XyVipl6w1Z50vkPNn8l
dMdMuQ03OXyG5v3FQ6JkTSZHJ+UnRHIvSzUi6xeZOEuJM26fqGSHdmOceXwJIvWVnXf03VPlnT0+uhNctHj4qmXY8s49mZvii9nrM2SLi2mc3K3JlGhyyyva
2dCWClZJxxjlWOMZWX40ycY0+xZFFqRHfRJZV7kZwZDy5fA6rqx5UyqVMThJENrsvVOx7LJwx8EsaLKomLqmGJuXCNUMLXsW6WPPKN8YRa7GLWowrF8g0kbM
sUo8HPyN2ySa1bhTnT7hDKimVsg4S9jXVnWqeVUZ3mVlcoSK3jkWcDWmOZGjBltnNSaNeli3JC8CV1Iu+wOLLtNjtLg2LTo5VtyZKSJY2/dHRnp0JYKfYDLt
3eweXx2Nnk0PyyIx+WRljNriJx4KrnvDbLFh4NDSQ7QGWWHgxajTbjqTkjPNp2WJXn9Rp9rfBkkqZ3dXBODo4016mdIRUxFm3gWwmKrfbgjyW7A2FFVMVMu2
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
]==]

-- ======================================================================
-- ======================================================================
-- CONSOLE
-- ======================================================================
-- ======================================================================

local function startConsole(initialPage)

local previous = playerGui:FindFirstChild("HazelConsole")
if previous then previous:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "HazelConsole"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 40
gui.Parent = playerGui

local CW, CH = 836, 512
local RAIL = 214

local motion = true
local ambient = true

local bonds = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(bonds, c)
    return c
end

local running = setmetatable({}, {__mode = "k"})
local function move(object, duration, props, style, direction)
    local old = running[object]
    if old then old:Cancel() end
    if not motion or duration <= 0 then
        for key, value in pairs(props) do object[key] = value end
        return nil
    end
    local t = glide(object, duration, props, style, direction)
    running[object] = t
    return t
end

local function bloomAt(object, position)
    if not motion then return end
    local holder = object:FindFirstChild("__bloom")
    if not holder then
        holder = pane(object, 0, 0, 0, 0, T.white, 1)
        holder.Size = UDim2.fromScale(1, 1)
        holder.Name = "__bloom"
        holder.ClipsDescendants = true
        holder.ZIndex = (object.ZIndex or 1) + 3
        round(holder, 14)
    end
    local origin = Vector2.new(0.5, 0.5)
    if position then
        local abs, size = object.AbsolutePosition, object.AbsoluteSize
        if size.X > 0 and size.Y > 0 then
            origin = Vector2.new((position.X - abs.X) / size.X, (position.Y - abs.Y) / size.Y)
        end
    end
    local dot = make("Frame", holder, {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(origin.X, origin.Y),
        Size = UDim2.fromOffset(0, 0), BackgroundColor3 = T.hazel,
        BackgroundTransparency = 0.6, BorderSizePixel = 0,
        ZIndex = holder.ZIndex + 1,
    })
    round(dot, 200)
    local reach = math.max(object.AbsoluteSize.X, object.AbsoluteSize.Y) * 2.2
    glide(dot, 0.55, {Size = UDim2.fromOffset(reach, reach), BackgroundTransparency = 1})
    task.delay(0.6, function() if dot.Parent then dot:Destroy() end end)
end

-- ---------------------------------------------------------------- shell
local halo = pane(gui, 0, 0, CW + 120, CH + 120, T.peri, 0.94)
halo.AnchorPoint = Vector2.new(0.5, 0.5)
halo.Position = UDim2.fromScale(0.5, 0.5)
halo.ZIndex = 1
round(halo, 60)
local haloScale = make("UIScale", halo, {Scale = 1})

local shell = pane(gui, 0, 0, CW, CH, T.deep)
shell.AnchorPoint = Vector2.new(0.5, 0.5)
shell.Position = UDim2.fromScale(0.5, 0.5)
shell.ClipsDescendants = true
shell.ZIndex = 3
round(shell, 24)
local shellScale = make("UIScale", shell, {Scale = 1})
local shellRing = ring(shell, T.hair, 0.55)
make("UIGradient", shell, {
    Rotation = 118,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(26, 31, 52)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(19, 23, 39)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 28, 47)),
    }),
})

-- drifting light wash
local washes = {}
for i = 1, 3 do
    local hue = i == 1 and T.peri or (i == 2 and T.hazel or T.sky)
    local w = pane(shell, 0, 0, 300, 300, hue, 0.95)
    w.ZIndex = 3
    round(w, 150)
    washes[i] = {object = w, phase = i * 2.4, rx = 210 + i * 40, ry = 96 + i * 22}
end

-- dust motes
local rng = Random.new(60217)
local motes = {}
for i = 1, 22 do
    local size = (i % 6 == 0) and 3 or 2
    local m = pane(shell, 0, 0, size, size, T.pale, 0.55)
    m.ZIndex = 4
    round(m, 3)
    motes[i] = {
        object = m, x = rng:NextNumber(0, CW), y = rng:NextNumber(0, CH),
        speed = rng:NextNumber(4, 14), sway = rng:NextNumber(5, 18), phase = rng:NextNumber(0, 6.3),
    }
end

-- ---------------------------------------------------------------- rail
local rail = pane(shell, 0, 0, RAIL, CH, T.ink, 0.35)
rail.ZIndex = 10
make("UIGradient", rail, {
    Rotation = 90,
    Color = ColorSequence.new(Color3.fromRGB(20, 24, 40), Color3.fromRGB(15, 18, 31)),
})
pane(shell, RAIL, 0, 1, CH, T.hair, 0.72).ZIndex = 11

local sigil = pane(rail, 26, 26, 34, 34, T.hazel, 0.82)
sigil.ZIndex = 12
round(sigil, 12)
ring(sigil, T.hazel, 0.5)
local sigilMark = write(sigil, "✦", 0, 0, 34, 34, 17, T.hazel, "bold", Enum.TextXAlignment.Center)
sigilMark.ZIndex = 13
local railBrand = write(rail, CONFIG.brand, 70, 24, 120, 22, 20, T.white, "display")
railBrand.ZIndex = 12
write(rail, "control panel", 71, 44, 130, 16, 10, T.mist, "light").ZIndex = 12

write(rail, "SECTIONS", 28, 86, 150, 16, 9, T.hair, "semi").ZIndex = 12

local navOrder = {
    {name = "Combat",   glyph = "❖", note = "Weave, counters, finishers"},
    {name = "Movement", glyph = "➶", note = "Traversal and speed"},
    {name = "Parkour",  glyph = "⤤", note = "Rooftops and vaults"},
    {name = "Farming",  glyph = "✿", note = "Loops and payouts"},
    {name = "Visuals",  glyph = "◎", note = "ESP, chams, overlays"},
    {name = "Settings", glyph = "⚙", note = "Interface and session"},
}

local navTop, navStep = 112, 40
local capsule = pane(rail, 18, navTop, RAIL - 36, 34, T.hazel, 0.86)
capsule.ZIndex = 12
round(capsule, 12)
local capsuleRing = ring(capsule, T.hazel, 0.55)
local capsuleBar = pane(capsule, 0, 9, 3, 16, T.hazel)
capsuleBar.ZIndex = 13
round(capsuleBar, 3)

local nav = {}
for index, entry in ipairs(navOrder) do
    local b = press(rail, 18, navTop + (index - 1) * navStep, RAIL - 36, 34)
    b.ZIndex = 14
    round(b, 12)
    local glyph = write(b, entry.glyph, 14, 0, 20, 34, 14, T.hair, "body", Enum.TextXAlignment.Center)
    glyph.ZIndex = 15
    local name = write(b, entry.name, 42, 0, RAIL - 86, 34, 13, T.mist, "semi")
    name.ZIndex = 15
    nav[entry.name] = {button = b, glyph = glyph, label = name, index = index, note = entry.note}
end

-- key chip
local keyChip = pane(rail, 18, CH - 86, RAIL - 36, 36, T.mint, 0.88)
keyChip.ZIndex = 12
round(keyChip, 12)
ring(keyChip, T.mint, 0.68)
local keyDot = pane(keyChip, 14, 16, 6, 6, T.mint)
keyDot.ZIndex = 13
round(keyDot, 6)
local keyChipLabel = write(keyChip, "Key active", 28, 0, 120, 36, 11, T.mint, "semi")
keyChipLabel.ZIndex = 13

local hintText = write(rail, "RightShift  ·  hide", 28, CH - 42, 160, 20, 10, T.hair, "light")
hintText.ZIndex = 12

-- ---------------------------------------------------------------- header
local headY = 26
local pageTitle = write(shell, "Combat", RAIL + 32, headY, 320, 34, 26, T.white, "display")
pageTitle.ZIndex = 12
local pageNote = write(shell, "", RAIL + 33, headY + 32, 340, 18, 11, T.mist, "light")
pageNote.ZIndex = 12

local function headChip(glyph, x, size)
    local b = press(shell, CW + x, headY + 4, 32, 32)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.6
    b.ZIndex = 12
    round(b, 11)
    local r = ring(b, T.hair, 0.7)
    local g = write(b, glyph, 0, 0, 32, 32, size or 14, T.mist, "body", Enum.TextXAlignment.Center)
    g.ZIndex = 13
    on(b.MouseEnter, function()
        move(b, 0.16, {BackgroundTransparency = 0.3})
        move(g, 0.16, {TextColor3 = T.white})
        move(r, 0.16, {Transparency = 0.35})
    end)
    on(b.MouseLeave, function()
        move(b, 0.2, {BackgroundTransparency = 0.6})
        move(g, 0.2, {TextColor3 = T.mist})
        move(r, 0.2, {Transparency = 0.7})
    end)
    return b, g
end
local searchChip = headChip("⌕", -118, 15)
local themeChip = headChip("◐", -78)
local hideChip = headChip("—", -38, 13)

local searchWrap = pane(shell, RAIL + 32, headY + 56, CW - RAIL - 70, 0, T.raised, 0.55)
searchWrap.ZIndex = 30
searchWrap.ClipsDescendants = true
round(searchWrap, 12)
local searchRing = ring(searchWrap, T.hazel, 0.65)
local searchField = make("TextBox", searchWrap, {
    Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "Search this page…", ClearTextOnFocus = false,
    TextSize = 12, TextColor3 = T.white, PlaceholderColor3 = T.hair,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31,
})
applyFont(searchField, "body")

-- ---------------------------------------------------------------- stage
local stageTop = headY + 64
local stage = pane(shell, RAIL + 1, stageTop, CW - RAIL - 1, CH - stageTop, T.deep, 1)
stage.ZIndex = 10
stage.ClipsDescendants = true

local colGap = 16
local colWidth = math.floor((CW - RAIL - 1 - 32 - colGap) / 2)

local pages = {}
local function newPage(name, note)
    local holder = pane(stage, 0, 0, CW - RAIL - 1, CH - stageTop, T.deep, 1)
    holder.ZIndex = 11
    holder.Visible = false
    local columns = {}
    for i = 1, 2 do
        local sf = make("ScrollingFrame", holder, {
            Position = UDim2.fromOffset(16 + (i - 1) * (colWidth + colGap), 0),
            Size = UDim2.new(0, colWidth, 1, -16),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3, ScrollBarImageColor3 = T.hazel,
            ScrollBarImageTransparency = 0.55, ZIndex = 11, ClipsDescendants = true,
        })
        make("UIListLayout", sf, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14)})
        make("UIPadding", sf, {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 18)})
        columns[i] = sf
    end
    local page = {holder = holder, columns = columns, groups = {}, tally = {0, 0}, note = note}
    pages[name] = page
    return page
end

-- ---------------------------------------------------------------- group
local function newGroup(page, column, title)
    page.tally[column] = page.tally[column] + 1
    local card = pane(page.columns[column], 0, 0, colWidth, 0, T.slate, 0.42)
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.LayoutOrder = page.tally[column]
    card.ZIndex = 12
    card.ClipsDescendants = true
    round(card, 16)
    local cardRing = ring(card, T.hair, 0.72)
    make("UIGradient", card, {
        Rotation = 90,
        Color = ColorSequence.new(Color3.fromRGB(42, 48, 74), Color3.fromRGB(30, 35, 56)),
    })

    local head = press(card, 0, 0, colWidth, 42)
    head.Size = UDim2.new(1, 0, 0, 42)
    head.ZIndex = 14
    local headText = write(head, title, 18, 0, colWidth - 52, 42, 13, T.white, "semi")
    headText.ZIndex = 15
    local chev = write(head, "⌃", 0, 0, colWidth - 16, 42, 12, T.hair, "body", Enum.TextXAlignment.Right)
    chev.ZIndex = 15

    local body = pane(card, 0, 42, colWidth, 0, T.slate, 1)
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.ZIndex = 13
    body.ClipsDescendants = true
    make("UIListLayout", body, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2)})
    make("UIPadding", body, {PaddingBottom = UDim.new(0, 12)})

    local group = {card = card, body = body, ring = cardRing, title = title, open = true, tally = 0}

    on(head.MouseEnter, function()
        move(cardRing, 0.16, {Transparency = 0.4, Color = T.hazel})
        move(headText, 0.16, {TextColor3 = T.hazel})
    end)
    on(head.MouseLeave, function()
        move(cardRing, 0.2, {Transparency = 0.72, Color = T.hair})
        move(headText, 0.2, {TextColor3 = T.white})
    end)
    on(head.Activated, function()
        group.open = not group.open
        move(chev, 0.28, {Rotation = group.open and 0 or 180})
        if group.open then
            body.Visible = true
            body.AutomaticSize = Enum.AutomaticSize.None
            body.Size = UDim2.new(1, 0, 0, 0)
            local t = move(body, 0.3, {Size = UDim2.new(1, 0, 0, group.height or 0)})
            local function settle()
                if group.open then
                    body.AutomaticSize = Enum.AutomaticSize.Y
                    body.Size = UDim2.new(1, 0, 0, 0)
                end
            end
            if t then t.Completed:Once(settle) else settle() end
        else
            group.height = body.AbsoluteSize.Y
            body.AutomaticSize = Enum.AutomaticSize.None
            body.Size = UDim2.new(1, 0, 0, group.height)
            local t = move(body, 0.26, {Size = UDim2.new(1, 0, 0, 0)})
            local function settle()
                if not group.open then body.Visible = false end
            end
            if t then t.Completed:Once(settle) else settle() end
        end
    end)

    table.insert(page.groups, group)
    return group
end

local function newLine(group, height)
    group.tally = group.tally + 1
    local line = pane(group.body, 0, 0, colWidth, height or 34, T.slate, 1)
    line.Size = UDim2.new(1, 0, 0, height or 34)
    line.LayoutOrder = group.tally
    line.ZIndex = 14
    return line
end

local function washOnHover(line)
    local wash = pane(line, 0, 0, colWidth, 34, T.white, 1)
    wash.Size = UDim2.fromScale(1, 1)
    wash.ZIndex = 14
    on(line.MouseEnter, function() move(wash, 0.15, {BackgroundTransparency = 0.955}) end)
    on(line.MouseLeave, function() move(wash, 0.2, {BackgroundTransparency = 1}) end)
    return wash
end

-- pill switch ---------------------------------------------------------
local function addSwitch(group, name, default, callback)
    local line = newLine(group, 34)
    washOnHover(line)
    local hit = press(line, 0, 0, colWidth, 34)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 18, 0, colWidth - 86, 34, 12, T.pale, "body")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd

    local pill = pane(line, 0, 7, 38, 20, T.raised, 0.15)
    pill.Position = UDim2.new(1, -56, 0, 7)
    pill.ZIndex = 15
    round(pill, 10)
    local pillRing = ring(pill, T.hair, 0.6)
    local knob = pane(pill, 3, 3, 14, 14, T.mist)
    knob.ZIndex = 16
    round(knob, 7)
    local sheen = pane(pill, 0, 0, 38, 20, T.hazel, 1)
    sheen.ZIndex = 15
    round(sheen, 10)

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.26
        move(knob, d, {
            Position = UDim2.fromOffset(state and 21 or 3, 3),
            BackgroundColor3 = state and T.white or T.mist,
        }, Enum.EasingStyle.Back)
        move(sheen, d, {BackgroundTransparency = state and 0.12 or 1})
        move(pillRing, d, {Color = state and T.hazel or T.hair, Transparency = state and 0.35 or 0.6})
        move(label, d, {TextColor3 = state and T.white or T.pale})
    end
    paint(true)

    on(hit.Activated, function()
        state = not state
        paint(false)
        bloomAt(line)
        if callback then task.spawn(callback, state) end
    end)
    return {get = function() return state end}
end

-- slider --------------------------------------------------------------
local function addDial(group, name, low, high, default, suffix, places, callback)
    local line = newLine(group, 46)
    local label = write(line, name, 18, 4, colWidth - 110, 18, 12, T.pale, "body")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local readout = write(line, "", 0, 4, colWidth - 18, 18, 12, T.hazel, "semi", Enum.TextXAlignment.Right)
    readout.ZIndex = 15

    local track = pane(line, 18, 30, colWidth - 36, 5, T.raised, 0.1)
    track.Size = UDim2.new(1, -36, 0, 5)
    track.ZIndex = 15
    round(track, 3)
    local fill = pane(track, 0, 0, 0, 5, T.hazel)
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.ZIndex = 16
    round(fill, 3)
    make("UIGradient", fill, {Color = ColorSequence.new(T.hazelDeep, T.hazel)})
    local knob = pane(track, -7, -5, 15, 15, T.white)
    knob.ZIndex = 17
    round(knob, 8)
    ring(knob, T.hazel, 0.4)
    local knobScale = make("UIScale", knob, {Scale = 1})

    local current = default
    local function render(instant)
        local ratio = math.clamp((current - low) / math.max(0.0001, high - low), 0, 1)
        move(fill, instant and 0 or 0.1, {Size = UDim2.fromScale(ratio, 1)}, Enum.EasingStyle.Sine)
        move(knob, instant and 0 or 0.1, {Position = UDim2.new(ratio, -7, 0, -5)}, Enum.EasingStyle.Sine)
        readout.Text = string.format("%." .. (places or 1) .. "f%s", current, suffix or "")
    end
    render(true)

    local dragging = false
    local function apply(x)
        local base = track.AbsolutePosition.X
        local span = math.max(1, track.AbsoluteSize.X)
        local ratio = math.clamp((x - base) / span, 0, 1)
        local raw = low + (high - low) * ratio
        local step = (places == 0) and 1 or 10 ^ -(places or 1)
        current = math.floor(raw / step + 0.5) * step
        render(false)
        if callback then task.spawn(callback, current) end
    end

    local hit = press(line, 10, 22, colWidth - 20, 22)
    hit.Size = UDim2.new(1, -20, 0, 22)
    hit.ZIndex = 18
    on(hit.MouseEnter, function() move(knobScale, 0.16, {Scale = 1.25}) end)
    on(hit.MouseLeave, function() if not dragging then move(knobScale, 0.2, {Scale = 1}) end end)
    on(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            move(knobScale, 0.14, {Scale = 1.35})
            apply(input.Position.X)
        end
    end)
    on(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            apply(input.Position.X)
        end
    end)
    on(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            if dragging then
                dragging = false
                move(knobScale, 0.2, {Scale = 1})
            end
        end
    end)
    return {get = function() return current end}
end

-- dropdown ------------------------------------------------------------
local openSheet, openSheetWidth, openSheetChev = nil, 0, nil
local sheetLayer = pane(shell, 0, 0, CW, CH, T.ink, 1)
sheetLayer.Size = UDim2.fromScale(1, 1)
sheetLayer.ZIndex = 80
sheetLayer.Visible = false
local sheetBlocker = press(sheetLayer, 0, 0, CW, CH)
sheetBlocker.Size = UDim2.fromScale(1, 1)
sheetBlocker.ZIndex = 80

local function closeSheet()
    if not openSheet then return end
    local sheet, width, chev = openSheet, openSheetWidth, openSheetChev
    openSheet, openSheetChev = nil, nil
    sheetLayer.Visible = false
    if chev then move(chev, 0.2, {Rotation = 0}) end
    local t = move(sheet, 0.16, {Size = UDim2.fromOffset(width, 0)})
    if t then t.Completed:Once(function() sheet:Destroy() end) else sheet:Destroy() end
end
on(sheetBlocker.Activated, closeSheet)

local function addChoice(group, name, options, startIndex, callback)
    local line = newLine(group, 34)
    washOnHover(line)
    local hit = press(line, 0, 0, colWidth, 34)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 18, 0, math.floor(colWidth * 0.5) - 18, 34, 12, T.pale, "body")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = write(line, options[startIndex or 1], 0, 0, colWidth - 40, 34, 12, T.hazel, "semi", Enum.TextXAlignment.Right)
    value.ZIndex = 15
    value.TextTruncate = Enum.TextTruncate.AtEnd
    local chev = write(line, "⌄", 0, -2, colWidth - 18, 34, 12, T.hair, "body", Enum.TextXAlignment.Right)
    chev.ZIndex = 15

    local index = startIndex or 1
    on(hit.Activated, function()
        if openSheet then closeSheet() return end
        bloomAt(line)
        move(chev, 0.22, {Rotation = 180})
        local scale = math.max(0.001, shellScale.Scale)
        local lineAbs, shellAbs = line.AbsolutePosition, shell.AbsolutePosition
        local localX = (lineAbs.X - shellAbs.X) / scale
        local localY = (lineAbs.Y - shellAbs.Y) / scale
        local width = line.AbsoluteSize.X / scale
        local full = math.min(#options, 6) * 30 + 12
        if localY + 36 + full > CH then localY = localY - full - 4 else localY = localY + 36 end

        local sheet = pane(sheetLayer, localX, localY, width, 0, T.raised)
        sheet.ZIndex = 85
        sheet.ClipsDescendants = true
        round(sheet, 14)
        ring(sheet, T.hazel, 0.55)
        local list = make("ScrollingFrame", sheet, {
            Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 1, -12),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.hazel, ZIndex = 86,
        })
        make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
        for i, option in ipairs(options) do
            local item = press(list, 0, 0, width, 30)
            item.Size = UDim2.new(1, 0, 0, 30)
            item.BackgroundColor3 = T.hazel
            item.BackgroundTransparency = (i == index) and 0.78 or 1
            item.LayoutOrder = i
            item.ZIndex = 86
            local itemText = write(item, option, 14, 0, width - 24, 30, 12,
                (i == index) and T.white or T.mist, "body")
            itemText.ZIndex = 87
            on(item.MouseEnter, function()
                if i ~= index then move(item, 0.12, {BackgroundTransparency = 0.9}) end
                move(itemText, 0.12, {TextColor3 = T.white})
            end)
            on(item.MouseLeave, function()
                if i ~= index then
                    move(item, 0.16, {BackgroundTransparency = 1})
                    move(itemText, 0.16, {TextColor3 = T.mist})
                end
            end)
            on(item.Activated, function()
                index = i
                value.Text = option
                closeSheet()
                if callback then task.spawn(callback, option, i) end
            end)
        end
        sheetLayer.Visible = true
        openSheet, openSheetWidth, openSheetChev = sheet, width, chev
        move(sheet, 0.24, {Size = UDim2.fromOffset(width, full)}, Enum.EasingStyle.Back)
    end)
    return {get = function() return options[index] end}
end

-- field ---------------------------------------------------------------
local function addEntry(group, placeholder, callback)
    local line = newLine(group, 42)
    local wrap = pane(line, 18, 5, colWidth - 36, 32, T.raised, 0.35)
    wrap.Size = UDim2.new(1, -36, 0, 32)
    wrap.ZIndex = 15
    round(wrap, 11)
    local wrapRing = ring(wrap, T.hair, 0.6)
    local field = make("TextBox", wrap, {
        Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        PlaceholderText = placeholder, ClearTextOnFocus = false,
        TextSize = 12, TextColor3 = T.white, PlaceholderColor3 = T.hair,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16,
    })
    applyFont(field, "body")
    on(field.Focused, function() move(wrapRing, 0.16, {Color = T.hazel, Transparency = 0.25}) end)
    on(field.FocusLost, function()
        move(wrapRing, 0.2, {Color = T.hair, Transparency = 0.6})
        if callback then task.spawn(callback, field.Text) end
    end)
    return field
end

-- note ----------------------------------------------------------------
local function addNote(group, value)
    local line = newLine(group, 30)
    local label = make("TextLabel", line, {
        Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -36, 1, 0),
        BackgroundTransparency = 1, Text = value, TextSize = 11,
        TextColor3 = T.hair, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 15,
    })
    applyFont(label, "light")
    return label
end

-- action --------------------------------------------------------------
local function addAction(group, name, callback)
    local line = newLine(group, 44)
    local b = press(line, 18, 5, colWidth - 36, 34)
    b.Size = UDim2.new(1, -36, 0, 34)
    b.BackgroundColor3 = T.hazel
    b.BackgroundTransparency = 0.84
    b.ZIndex = 15
    round(b, 12)
    local bRing = ring(b, T.hazel, 0.55)
    local t = write(b, name, 0, 0, colWidth - 54, 34, 12, T.hazel, "semi", Enum.TextXAlignment.Center)
    t.Size = UDim2.fromScale(1, 1)
    t.ZIndex = 16
    on(b.MouseEnter, function()
        move(b, 0.16, {BackgroundTransparency = 0.6})
        move(bRing, 0.16, {Transparency = 0.2})
        move(t, 0.16, {TextColor3 = T.white})
    end)
    on(b.MouseLeave, function()
        move(b, 0.2, {BackgroundTransparency = 0.84})
        move(bRing, 0.2, {Transparency = 0.55})
        move(t, 0.2, {TextColor3 = T.hazel})
    end)
    on(b.Activated, function()
        bloomAt(b)
        if callback then task.spawn(callback) end
    end)
    return b
end

-- ---------------------------------------------------------------- pages
local combat = newPage("Combat", "Weave, counters and finishers")
do
    local a = newGroup(combat, 1, "Auto weave & counter")
    addSwitch(a, "Auto weave", true)
    addSwitch(a, "Floating action pill", true)
    addDial(a, "Pill scale", 0.5, 2, 1.15, "x", 2)
    addChoice(a, "Weave engine", {"Hyper", "Classic", "Predictive", "Feint lock"}, 1)
    addSwitch(a, "Adaptive range", true)
    addSwitch(a, "Hide menu in a fight", true)

    local b = newGroup(combat, 1, "Who to skip")
    addSwitch(b, "Gang members", false)
    addSwitch(b, "Gang allies", false)
    addSwitch(b, "Friends", false)
    addSwitch(b, "Pause while typing", true)

    local c = newGroup(combat, 2, "Heavy, M1 & grab")
    addSwitch(c, "Auto heavy", true)
    addChoice(c, "Heavy mode", {"Combo hold", "Instant", "On stun", "Counter only"}, 1)
    addSwitch(c, "Auto M1 combo", true)
    addChoice(c, "Combo pattern", {"3× M1 → heavy", "4× M1 → grab", "M1 spam", "Alternating"}, 1)
    addSwitch(c, "Auto grab", true)
    addSwitch(c, "Auto finisher", true)
    addDial(c, "Finisher range", 0, 40, 20, " st", 1)

    local d = newGroup(combat, 2, "Target")
    addEntry(d, "Username or display name")
    addNote(d, "Leave this blank and Hazel picks whoever is closest.")
end

local movement = newPage("Movement", "Traversal and speed")
do
    local a = newGroup(movement, 1, "Speed")
    addSwitch(a, "Speed override", false)
    addDial(a, "Walk speed", 8, 60, 16, "", 0)
    addDial(a, "Jump power", 20, 200, 50, "", 0)
    addSwitch(a, "Smooth ramp", true)

    local b = newGroup(movement, 2, "Behaviour")
    addChoice(b, "Profile", {"Gentle", "Balanced", "Aggressive"}, 2)
    addSwitch(b, "Auto slide cancel", true)
    addSwitch(b, "Twist on landing", false)
    addNote(b, "Gentler profiles move more like a person and draw less attention.")
    addAction(b, "Restore defaults")
end

local parkour = newPage("Parkour", "Rooftops and vaults")
do
    local a = newGroup(parkour, 1, "Rooftops")
    addSwitch(a, "Auto vault", true)
    addSwitch(a, "Ledge grab assist", true)
    addDial(a, "Grab reach", 0, 12, 5, " st", 1)
    addSwitch(a, "Auto wall run", false)
    addChoice(a, "Landing", {"Roll", "Absorb", "Nothing"}, 1)

    local b = newGroup(parkour, 2, "Routing")
    addSwitch(b, "Show route line", true)
    addChoice(b, "Route style", {"Rooftop", "Street", "Mixed"}, 1)
    addDial(b, "Look ahead", 10, 200, 70, " st", 0)
    addSwitch(b, "Avoid crowds", true)
    addNote(b, "Hazel traces a path across the skyline and keeps you on it.")
end

local farming = newPage("Farming", "Loops and payouts")
do
    local a = newGroup(farming, 1, "Loop")
    addSwitch(a, "Enable loop", false)
    addChoice(a, "Priority", {"Closest", "Lowest health", "Highest bounty", "Random"}, 1)
    addDial(a, "Search radius", 10, 300, 120, " st", 0)
    addSwitch(a, "Return to safety", true)

    local b = newGroup(farming, 2, "Payout")
    addSwitch(b, "Bank when full", true)
    addDial(b, "Bank at", 0, 100, 80, "%", 0)
    addEntry(b, "Names to skip, comma separated")
    addAction(b, "Run one cycle")
end

local visuals = newPage("Visuals", "ESP, chams and overlays")
do
    local a = newGroup(visuals, 1, "Players")
    addSwitch(a, "Player ESP", true)
    addSwitch(a, "Outline", true)
    addSwitch(a, "Health bar", true)
    addSwitch(a, "Distance", false)
    addChoice(a, "Box style", {"Corner", "Full", "Dotted"}, 1)
    addDial(a, "Opacity", 0, 100, 72, "%", 0)

    local b = newGroup(visuals, 2, "Scene")
    addSwitch(b, "Chams", false)
    addSwitch(b, "Clear fog", true)
    addSwitch(b, "Full bright", false)
    addDial(b, "Brightness", 0, 5, 2, "", 1)
    addSwitch(b, "Hit markers", true)
end

local settings = newPage("Settings", "Interface and session")
do
    local a = newGroup(settings, 1, "Interface")
    addSwitch(a, "Animations", true, function(v) motion = v end)
    addSwitch(a, "Ambient light", true, function(v)
        ambient = v
        for _, w in ipairs(washes) do w.object.Visible = v end
    end)
    addSwitch(a, "Dust motes", true, function(v)
        for _, m in ipairs(motes) do m.object.Visible = v end
    end)
    addSwitch(a, "Outer glow", true, function(v) halo.Visible = v end)
    addDial(a, "Window size", 70, 120, 100, "%", 0, function(v)
        shell.Size = UDim2.fromOffset(math.floor(CW * v / 100), math.floor(CH * v / 100))
        halo.Size = UDim2.fromOffset(math.floor((CW + 120) * v / 100), math.floor((CH + 120) * v / 100))
    end)

    local b = newGroup(settings, 2, "Session")
    addChoice(b, "Hide key", {"RightShift", "RightControl", "Insert", "F4"}, 1)
    addSwitch(b, "Remember last section", true)
    addNote(b, "Your key is stored locally so Hazel opens straight up next time.")
    addAction(b, "Forget my key", function()
        if type(delfile) == "function" then pcall(delfile, CONFIG.keyFile) end
        move(keyChip, 0.25, {BackgroundColor3 = T.rose})
        move(keyDot, 0.25, {BackgroundColor3 = T.rose})
        move(keyChipLabel, 0.25, {TextColor3 = T.rose})
        keyChipLabel.Text = "Key forgotten"
    end)
    addAction(b, "Close Hazel", function()
        move(shellScale, 0.26, {Scale = 0})
        move(haloScale, 0.26, {Scale = 0})
        task.delay(0.3, function() if gui.Parent then gui:Destroy() end end)
    end)
end

-- ---------------------------------------------------------------- switching
local chosen
local revealToken = 0
local function reveal(page)
    revealToken = revealToken + 1
    local token = revealToken
    for i, group in ipairs(page.groups) do
        local card = group.card
        if motion then
            card.Position = UDim2.fromOffset(0, 24)
            card.BackgroundTransparency = 1
            group.ring.Transparency = 1
            task.delay(0.04 * i, function()
                if token ~= revealToken or not card.Parent then return end
                glide(card, 0.42, {Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.42})
                glide(group.ring, 0.42, {Transparency = 0.72})
            end)
        else
            card.Position = UDim2.fromOffset(0, 0)
            card.BackgroundTransparency = 0.42
            group.ring.Transparency = 0.72
        end
    end
end

local function choosePage(name)
    if chosen == name or not pages[name] then return end
    closeSheet()
    chosen = name
    local entry = nav[name]
    pageTitle.Text = name
    pageNote.Text = entry.note
    for key, page in pairs(pages) do page.holder.Visible = key == name end
    for key, item in pairs(nav) do
        local active = key == name
        move(item.label, 0.2, {TextColor3 = active and T.white or T.mist})
        move(item.glyph, 0.2, {TextColor3 = active and T.hazel or T.hair})
    end
    move(capsule, 0.34, {Position = UDim2.fromOffset(18, navTop + (entry.index - 1) * navStep)},
        Enum.EasingStyle.Back)
    -- title re-type
    if motion then
        pageTitle.Position = UDim2.fromOffset(RAIL + 22, headY)
        pageTitle.TextTransparency = 1
        pageNote.TextTransparency = 1
        glide(pageTitle, 0.36, {Position = UDim2.fromOffset(RAIL + 32, headY), TextTransparency = 0})
        glide(pageNote, 0.42, {TextTransparency = 0})
    end
    reveal(pages[name])
end

for name, item in pairs(nav) do
    on(item.button.Activated, function()
        bloomAt(item.button)
        choosePage(name)
    end)
    on(item.button.MouseEnter, function()
        if chosen ~= name then move(item.label, 0.14, {TextColor3 = T.white}) end
    end)
    on(item.button.MouseLeave, function()
        if chosen ~= name then move(item.label, 0.18, {TextColor3 = T.mist}) end
    end)
end

local wanted = initialPage
if not (wanted and pages[wanted]) then wanted = "Combat" end
choosePage(wanted)

-- ---------------------------------------------------------------- search
local searchOpen = false
local function filter(query)
    local needle = string.lower(query or "")
    for _, page in pairs(pages) do
        for _, group in ipairs(page.groups) do
            group.card.Visible = needle == ""
                or string.find(string.lower(group.title), needle, 1, true) ~= nil
        end
    end
end
on(searchChip.Activated, function()
    searchOpen = not searchOpen
    move(searchWrap, 0.28, {Size = UDim2.fromOffset(CW - RAIL - 70, searchOpen and 34 or 0)})
    move(stage, 0.28, {
        Position = UDim2.fromOffset(RAIL + 1, stageTop + (searchOpen and 42 or 0)),
        Size = UDim2.fromOffset(CW - RAIL - 1, CH - stageTop - (searchOpen and 42 or 0)),
    })
    if searchOpen then
        task.delay(0.12, function() if searchWrap.Parent then searchField:CaptureFocus() end end)
    else
        searchField.Text = ""
        filter("")
    end
end)
on(searchField:GetPropertyChangedSignal("Text"), function() filter(searchField.Text) end)

-- ---------------------------------------------------------------- theme
local accents = {T.hazel, Color3.fromRGB(150, 170, 235), Color3.fromRGB(226, 136, 168), T.mint}
local accentIndex = 1
on(themeChip.Activated, function()
    accentIndex = accentIndex % #accents + 1
    local colour = accents[accentIndex]
    T.hazel = colour
    move(capsule, 0.3, {BackgroundColor3 = colour})
    move(capsuleRing, 0.3, {Color = colour})
    move(capsuleBar, 0.3, {BackgroundColor3 = colour})
    move(sigil, 0.3, {BackgroundColor3 = colour})
    move(sigilMark, 0.3, {TextColor3 = colour})
    move(halo, 0.3, {BackgroundColor3 = colour})
    for _, item in ipairs({searchRing}) do move(item, 0.3, {Color = colour}) end
end)

-- ---------------------------------------------------------------- window
local launcher = press(gui, 0, 0, 52, 52)
launcher.Position = UDim2.new(0, 22, 0.5, -26)
launcher.BackgroundColor3 = T.deep
launcher.ZIndex = 5
launcher.Visible = false
round(launcher, 18)
ring(launcher, T.hazel, 0.4)
local launcherMark = write(launcher, "✦", 0, 0, 52, 52, 20, T.hazel, "bold", Enum.TextXAlignment.Center)
launcherMark.ZIndex = 6
local launcherScale = make("UIScale", launcher, {Scale = 1})
on(launcher.MouseEnter, function() move(launcherScale, 0.16, {Scale = 1.1}) end)
on(launcher.MouseLeave, function() move(launcherScale, 0.2, {Scale = 1}) end)

local shown = true
local fit = 1
local function setShown(value)
    if shown == value then return end
    shown = value
    closeSheet()
    if value then
        shell.Visible = true
        halo.Visible = true
        launcher.Visible = false
        shellScale.Scale = fit * 0.92
        haloScale.Scale = fit * 0.92
        shell.Rotation = -1.2
        move(shellScale, 0.36, {Scale = fit}, Enum.EasingStyle.Back)
        move(haloScale, 0.36, {Scale = fit}, Enum.EasingStyle.Back)
        move(shell, 0.36, {Rotation = 0})
        if pages[chosen] then reveal(pages[chosen]) end
    else
        move(shellScale, 0.24, {Scale = fit * 0.92})
        move(haloScale, 0.24, {Scale = fit * 0.92})
        move(shell, 0.24, {Rotation = 1.2})
        task.delay(motion and 0.25 or 0, function()
            if not shown and shell.Parent then
                shell.Visible = false
                halo.Visible = false
                launcher.Visible = true
                launcherScale.Scale = 0.6
                glide(launcherScale, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
            end
        end)
    end
end
on(hideChip.Activated, function() setShown(false) end)
on(launcher.Activated, function() setShown(true) end)
on(UserInputService.InputBegan, function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then setShown(not shown) end
end)

-- drag by the rail header
local dragging, dragFrom, dragOrigin = false, nil, nil
local grip = press(shell, 0, 0, RAIL, 72)
grip.ZIndex = 11
on(grip.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragFrom = input.Position
        dragOrigin = shell.Position
    end
end)
on(UserInputService.InputChanged, function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragFrom
        shell.Position = UDim2.new(
            dragOrigin.X.Scale, dragOrigin.X.Offset + delta.X,
            dragOrigin.Y.Scale, dragOrigin.Y.Offset + delta.Y)
        halo.Position = shell.Position
    end
end)
on(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- ---------------------------------------------------------------- fit
local cameraBond
local function resize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    fit = math.max(0.3, math.min(1, (v.X - 30) / CW, (v.Y - 30) / CH))
    shellScale.Scale = shown and fit or fit * 0.92
    haloScale.Scale = shellScale.Scale
end
local function watchCamera()
    if cameraBond then cameraBond:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraBond = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
    resize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()

-- ---------------------------------------------------------------- ambient
local clock, backlog = 0, 0
on(RunService.RenderStepped, function(dt)
    if not shell.Visible then return end
    backlog = backlog + dt
    if backlog < 1 / 32 then return end
    clock = clock + backlog
    local step = backlog
    backlog = 0

    if ambient then
        for _, w in ipairs(washes) do
            w.object.Position = UDim2.fromOffset(
                CW / 2 - 150 + math.cos(clock * 0.16 + w.phase) * w.rx,
                CH / 2 - 150 + math.sin(clock * 0.13 + w.phase) * w.ry)
        end
    end

    for _, m in ipairs(motes) do
        if m.object.Visible then
            m.y = m.y - m.speed * step
            if m.y < -6 then
                m.y = CH + 6
                m.x = rng:NextNumber(0, CW)
            end
            m.object.Position = UDim2.fromOffset(m.x + math.sin(clock * 0.7 + m.phase) * m.sway, m.y)
            m.object.BackgroundTransparency = 0.5 + 0.35 * math.sin(clock * 1.4 + m.phase)
        end
    end

    local breath = 0.5 + 0.5 * math.sin(clock * 1.7)
    halo.BackgroundTransparency = 0.95 - 0.035 * breath
    shellRing.Transparency = 0.6 - 0.18 * breath
    keyDot.BackgroundTransparency = 0.1 + 0.5 * breath
    sigilMark.Rotation = math.sin(clock * 0.6) * 6
end)

on(gui.Destroying, function()
    if cameraBond then cameraBond:Disconnect() end
    for _, c in ipairs(bonds) do c:Disconnect() end
end)

-- entrance
shellScale.Scale = fit * 0.9
haloScale.Scale = fit * 0.9
shell.Rotation = -1.6
glide(shellScale, 0.48, {Scale = fit}, Enum.EasingStyle.Back)
glide(haloScale, 0.48, {Scale = fit}, Enum.EasingStyle.Back)
glide(shell, 0.48, {Rotation = 0})

return gui

end

-- ======================================================================
-- ======================================================================
-- PORTAL — key gate, then the launch screen
-- ======================================================================
-- ======================================================================

for _, name in ipairs({"HazelPortal", "HazelConsole"}) do
    local old = playerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local portal = Instance.new("ScreenGui")
portal.Name = "HazelPortal"
portal.ResetOnSpawn = false
portal.IgnoreGuiInset = true
portal.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
portal.DisplayOrder = 50
portal.Parent = playerGui

local PW, PH = 940, 576

local ties = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(ties, c)
    return c
end

-- ---------------------------------------------------------------- shell
local veil = pane(portal, 0, 0, 0, 0, Color3.new(0, 0, 0), 1)
veil.Size = UDim2.fromScale(1, 1)
veil.ZIndex = 1

local sheet = make("Frame", veil, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = T.ink,
    BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2,
})
round(sheet, 26)
local sheetScale = make("UIScale", sheet, {Scale = 1})
ring(sheet, T.hair, 0.6)

-- the photograph, full bleed, slowly drifting
local heroLayer, heroDrift = mountHero(sheet, PW + 80, PH + 80)
heroLayer.Position = UDim2.fromOffset(-40, -40)
heroLayer.ZIndex = 3

-- scrims
local scrimBottom = pane(sheet, 0, 0, PW, PH, T.ink, 0)
scrimBottom.ZIndex = 5
make("UIGradient", scrimBottom, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.86),
        NumberSequenceKeypoint.new(0.45, 0.66),
        NumberSequenceKeypoint.new(1, 0.12),
    }),
})
local scrimLeft = pane(sheet, 0, 0, PW, PH, T.ink, 0)
scrimLeft.ZIndex = 5
make("UIGradient", scrimLeft, {
    Rotation = 0,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.3),
        NumberSequenceKeypoint.new(0.55, 0.78),
        NumberSequenceKeypoint.new(1, 0.94),
    }),
})

-- floating light orbs
local orbRng = Random.new(1904)
local orbs = {}
for i = 1, 16 do
    local size = orbRng:NextInteger(3, 8)
    local o = pane(sheet, 0, 0, size, size, T.white, 0.6)
    o.ZIndex = 6
    round(o, 10)
    orbs[i] = {
        object = o, x = orbRng:NextNumber(0, PW), y = orbRng:NextNumber(0, PH),
        rise = orbRng:NextNumber(5, 16), sway = orbRng:NextNumber(8, 26),
        phase = orbRng:NextNumber(0, 6.3),
    }
end

-- ======================================================================
-- main screen (built first, revealed after the key check)
-- ======================================================================
local main = pane(sheet, 0, 0, PW, PH, T.ink, 1)
main.ZIndex = 10
main.Visible = false

-- --- floating header
local brandMark = write(main, "✦", 36, 18, 22, 30, 17, T.hazel, "bold")
brandMark.ZIndex = 12
local brandName = write(main, CONFIG.brand, 58, 18, 150, 30, 21, T.white, "display")
brandName.ZIndex = 12

local function glassPill(x, y, w, h, radius)
    local p = pane(main, x, y, w, h, T.ink, 0.42)
    p.ZIndex = 12
    round(p, radius or math.floor(h / 2))
    ring(p, T.pale, 0.82)
    return p
end

local onlinePill = glassPill(PW - 356, 20, 96, 28)
local onlineDot = pane(onlinePill, 13, 11, 6, 6, T.mint)
onlineDot.ZIndex = 13
round(onlineDot, 6)
local onlineText = write(onlinePill, "0 online", 26, 0, 70, 28, 11, T.pale, "semi")
onlineText.ZIndex = 13

local keyPill = glassPill(PW - 250, 20, 108, 28)
local keyPillDot = pane(keyPill, 13, 11, 6, 6, T.hazel)
keyPillDot.ZIndex = 13
round(keyPillDot, 6)
write(keyPill, "key active", 26, 0, 84, 28, 11, T.hazel, "semi").ZIndex = 13

local function headerChip(glyph, x, size)
    local b = press(main, x, 20, 28, 28)
    b.BackgroundColor3 = T.ink
    b.BackgroundTransparency = 0.42
    b.ZIndex = 12
    round(b, 14)
    local r = ring(b, T.pale, 0.82)
    local g = write(b, glyph, 0, 0, 28, 28, size or 13, T.pale, "body", Enum.TextXAlignment.Center)
    g.ZIndex = 13
    on(b.MouseEnter, function()
        glide(b, 0.15, {BackgroundTransparency = 0.15})
        glide(g, 0.15, {TextColor3 = T.white})
        glide(r, 0.15, {Transparency = 0.45})
    end)
    on(b.MouseLeave, function()
        glide(b, 0.2, {BackgroundTransparency = 0.42})
        glide(g, 0.2, {TextColor3 = T.pale})
        glide(r, 0.2, {Transparency = 0.82})
    end)
    return b, g
end
local ambientChip = headerChip("◐", PW - 130)
local tuckChip = headerChip("—", PW - 96, 12)
local shutChip = headerChip("✕", PW - 62, 12)

-- --- left content block
local eyebrow = write(main, string.upper(CONFIG.game), 52, 164, 300, 16, 10, T.hazel, "bold")
eyebrow.ZIndex = 12

local headline = write(main, CONFIG.headline, 52, 182, 510, 50, 34, T.white, "display")
headline.ZIndex = 12
headline.TextTruncate = Enum.TextTruncate.AtEnd

local blurb = make("TextLabel", main, {
    Position = UDim2.fromOffset(52, 246), Size = UDim2.fromOffset(410, 38),
    BackgroundTransparency = 1, Text = CONFIG.blurb, TextSize = 13,
    TextColor3 = T.pale, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    ZIndex = 12,
})
applyFont(blurb, "light")

local statPills = {}
local function statPill(x, w, body, dotColour, textColour)
    local p = pane(main, x, 296, w, 30, T.ink, 0.42)
    p.ZIndex = 12
    round(p, 15)
    ring(p, T.pale, 0.82)
    local textX = 14
    local dot
    if dotColour then
        dot = pane(p, 14, 12, 6, 6, dotColour)
        dot.ZIndex = 13
        round(dot, 6)
        textX = 27
    end
    local t = write(p, body, textX, 0, w - textX - 8, 30, 11, textColour or T.pale, "semi")
    t.ZIndex = 13
    table.insert(statPills, p)
    return p, t, dot
end
local _, liveText, liveDot = statPill(52, 112, "0 playing", T.mint)
local _, statusText = statPill(172, 74, "LIVE", T.mint, T.mint)
statPill(254, 160, "Updated just now", nil, T.pale)

-- --- buttons
local runW, runH = 212, 54
local run = press(main, 52, 346, runW, runH)
run.BackgroundColor3 = T.hazel
run.ZIndex = 12
run.ClipsDescendants = true
round(run, 27)
make("UIGradient", run, {Color = ColorSequence.new(T.hazel, T.hazelDeep), Rotation = 12})
local runScale = make("UIScale", run, {Scale = 1})
local runGlow = pane(main, 44, 340, runW + 16, runH + 12, T.hazel, 0.82)
runGlow.ZIndex = 11
round(runGlow, 33)
local runSheen = pane(run, -80, -14, 42, runH + 28, T.white, 0.78)
runSheen.Rotation = 16
runSheen.ZIndex = 12
local runText = write(run, "Run " .. CONFIG.brand, 0, 0, runW, runH, 15,
    Color3.fromRGB(38, 24, 10), "bold", Enum.TextXAlignment.Center)
runText.ZIndex = 14
local runArrow = write(run, "→", runW - 44, 0, 24, runH, 16, Color3.fromRGB(38, 24, 10), "bold", Enum.TextXAlignment.Center)
runArrow.ZIndex = 14

on(run.MouseEnter, function()
    glide(runScale, 0.16, {Scale = 1.03})
    glide(runGlow, 0.16, {BackgroundTransparency = 0.66})
    glide(runArrow, 0.16, {Position = UDim2.fromOffset(runW - 38, 0)})
end)
on(run.MouseLeave, function()
    glide(runScale, 0.2, {Scale = 1})
    glide(runGlow, 0.2, {BackgroundTransparency = 0.82})
    glide(runArrow, 0.2, {Position = UDim2.fromOffset(runW - 44, 0)})
end)

local function ghostButton(x, w, body)
    local b = press(main, x, 346, w, runH)
    b.BackgroundColor3 = T.ink
    b.BackgroundTransparency = 0.42
    b.ZIndex = 12
    round(b, 27)
    local r = ring(b, T.pale, 0.72)
    local t = write(b, body, 0, 0, w, runH, 12, T.pale, "semi", Enum.TextXAlignment.Center)
    t.ZIndex = 13
    on(b.MouseEnter, function()
        glide(b, 0.16, {BackgroundTransparency = 0.18})
        glide(r, 0.16, {Transparency = 0.35})
        glide(t, 0.16, {TextColor3 = T.white})
    end)
    on(b.MouseLeave, function()
        glide(b, 0.2, {BackgroundTransparency = 0.42})
        glide(r, 0.2, {Transparency = 0.72})
        glide(t, 0.2, {TextColor3 = T.pale})
    end)
    return b, t
end
local copyButton, copyLabel = ghostButton(276, 152, "Copy loader")
local discordButton, discordLabel = ghostButton(440, 54, "✈")
discordLabel.TextSize = 16

on(copyButton.Activated, function()
    Key.copy('loadstring(game:HttpGet("https://hazel.gg/loader"))()')
    copyLabel.Text = "Copied"
    task.delay(1.2, function() if copyLabel.Parent then copyLabel.Text = "Copy loader" end end)
end)
on(discordButton.Activated, function()
    Key.copy("https://discord.gg/hazel")
    discordLabel.Text = "✓"
    task.delay(1.2, function() if discordLabel.Parent then discordLabel.Text = "✈" end end)
end)

-- --- progress pill, replaces the run row while loading
local loadPill = pane(main, 52, 346, 442, runH, T.ink, 0.25)
loadPill.ZIndex = 16
loadPill.Visible = false
loadPill.ClipsDescendants = true
round(loadPill, 27)
ring(loadPill, T.hazel, 0.5)
local loadTitle = write(loadPill, "Checking cache", 26, 8, 300, 18, 12, T.white, "semi")
loadTitle.ZIndex = 17
local loadPercent = write(loadPill, "0%", 0, 8, 416, 18, 12, T.hazel, "bold", Enum.TextXAlignment.Right)
loadPercent.ZIndex = 17
local loadTrack = pane(loadPill, 26, 32, 390, 5, T.raised, 0.2)
loadTrack.ZIndex = 17
round(loadTrack, 3)
local loadFill = pane(loadTrack, 0, 0, 0, 5, T.hazel)
loadFill.Size = UDim2.new(0, 0, 1, 0)
loadFill.ZIndex = 18
round(loadFill, 3)
make("UIGradient", loadFill, {Color = ColorSequence.new(T.hazelDeep, T.hazel)})
local loadBead = pane(loadTrack, -6, -3, 11, 11, T.white)
loadBead.ZIndex = 19
round(loadBead, 6)

-- --- configs panel, deliberately empty
local panelX, panelY, panelW, panelH = 604, 120, 288, 274
local configPanel = pane(main, panelX, panelY, panelW, panelH, T.ink, 0.34)
configPanel.ZIndex = 12
round(configPanel, 20)
ring(configPanel, T.pale, 0.84)
make("UIGradient", configPanel, {
    Rotation = 120,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.28),
        NumberSequenceKeypoint.new(1, 0.44),
    }),
})
write(configPanel, "Configs", 22, 18, 160, 26, 17, T.white, "display").ZIndex = 13
write(configPanel, "shared presets", 23, 40, 180, 16, 10, T.mist, "light").ZIndex = 13
pane(configPanel, 22, 66, panelW - 44, 1, T.pale, 0.86).ZIndex = 13

local emptyRing = pane(configPanel, panelW / 2 - 27, 104, 54, 54, T.hazel, 0.9)
emptyRing.ZIndex = 13
round(emptyRing, 27)
ring(emptyRing, T.hazel, 0.6)
local emptyMark = write(emptyRing, "✧", 0, 0, 54, 54, 20, T.hazel, "body", Enum.TextXAlignment.Center)
emptyMark.ZIndex = 14
local emptyScale = make("UIScale", emptyRing, {Scale = 1})
write(configPanel, "No configs yet", 0, 170, panelW, 20, 13, T.pale, "semi", Enum.TextXAlignment.Center).ZIndex = 13
local emptyNote = make("TextLabel", configPanel, {
    Position = UDim2.fromOffset(34, 192), Size = UDim2.fromOffset(panelW - 68, 34),
    BackgroundTransparency = 1, Text = "Anything you save will show up here.",
    TextSize = 11, TextColor3 = T.mist, TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top,
    ZIndex = 13,
})
applyFont(emptyNote, "light")

-- --- carousel
write(main, "More in the universe", 52, 412, 300, 20, 12, T.pale, "semi").ZIndex = 12
local shelf = make("ScrollingFrame", main, {
    Position = UDim2.fromOffset(44, 438), Size = UDim2.fromOffset(PW - 88, 118),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X,
    ScrollingDirection = Enum.ScrollingDirection.X,
    ScrollBarThickness = 3, ScrollBarImageColor3 = T.pale,
    ScrollBarImageTransparency = 0.7, ZIndex = 12, ClipsDescendants = true,
})
make("UIListLayout", shelf, {
    FillDirection = Enum.FillDirection.Horizontal,
    SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 14),
})
make("UIPadding", shelf, {PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 4)})

local shelfGames = {
    {name = "Rift Runners", kind = "Parkour", a = Color3.fromRGB(126, 196, 236), b = Color3.fromRGB(78, 118, 170)},
    {name = "Night Market", kind = "Trading", a = Color3.fromRGB(226, 142, 186), b = Color3.fromRGB(104, 70, 150)},
    {name = "Driftline",    kind = "Racing",  a = Color3.fromRGB(246, 168, 110), b = Color3.fromRGB(160, 74, 70)},
    {name = "Deep Harbour", kind = "Survival",a = Color3.fromRGB(120, 212, 206), b = Color3.fromRGB(44, 96, 126)},
    {name = "Paper Tower",  kind = "Obby",    a = Color3.fromRGB(240, 214, 140), b = Color3.fromRGB(152, 126, 78)},
    {name = "Soft Reset",   kind = "Puzzle",  a = Color3.fromRGB(162, 206, 150), b = Color3.fromRGB(70, 110, 96)},
    {name = "Chrome Alley", kind = "Roleplay",a = Color3.fromRGB(190, 196, 220), b = Color3.fromRGB(86, 92, 124)},
}
local shelfCards = {}
for index, entry in ipairs(shelfGames) do
    local cardWidth, cardHeight = 164, 104
    local holder = press(shelf, 0, 0, cardWidth, cardHeight)
    holder.Size = UDim2.fromOffset(cardWidth, cardHeight)
    holder.LayoutOrder = index
    holder.ClipsDescendants = true
    holder.BackgroundColor3 = T.slate
    holder.ZIndex = 12
    round(holder, 16)
    local holderRing = ring(holder, T.pale, 0.84)
    local art = pane(holder, 0, 0, cardWidth, cardHeight, entry.a)
    art.ZIndex = 12
    make("UIGradient", art, {Rotation = 118, Color = ColorSequence.new(entry.a, entry.b)})
    local artRng = Random.new(index * 4211)
    for shard = 1, 5 do
        local s = pane(art, artRng:NextInteger(-20, cardWidth), artRng:NextInteger(20, cardHeight),
            artRng:NextInteger(26, 58), artRng:NextInteger(20, 48), T.white, 0.82)
        s.Rotation = artRng:NextInteger(-28, 28)
        s.ZIndex = 12
        round(s, 5)
    end
    local veilCard = pane(holder, 0, 0, cardWidth, cardHeight, T.ink, 0)
    veilCard.ZIndex = 13
    make("UIGradient", veilCard, {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.95),
            NumberSequenceKeypoint.new(0.55, 0.6),
            NumberSequenceKeypoint.new(1, 0.12),
        }),
    })
    write(holder, string.upper(entry.kind), 14, 12, 130, 14, 8, T.pale, "bold").ZIndex = 14
    local nameLabel = write(holder, entry.name, 14, cardHeight - 32, cardWidth - 28, 18, 13, T.white, "semi")
    nameLabel.ZIndex = 14
    local lift = make("UIScale", holder, {Scale = 1})
    on(holder.MouseEnter, function()
        glide(lift, 0.18, {Scale = 1.06})
        glide(holderRing, 0.18, {Transparency = 0.3, Color = T.hazel})
    end)
    on(holder.MouseLeave, function()
        glide(lift, 0.22, {Scale = 1})
        glide(holderRing, 0.22, {Transparency = 0.84, Color = T.pale})
    end)
    shelfCards[index] = {object = holder, lift = lift}
end

-- ======================================================================
-- key gate
-- ======================================================================
local gate = pane(sheet, 0, 0, PW, PH, T.ink, 0.42)
gate.ZIndex = 40

local gateCardW, gateCardH = 404, 352
local gateCard = make("Frame", gate, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(gateCardW, gateCardH),
    BackgroundColor3 = T.deep, BackgroundTransparency = 0.12,
    BorderSizePixel = 0, ZIndex = 42,
})
round(gateCard, 26)
local gateRing = ring(gateCard, T.pale, 0.74)
local gateScale = make("UIScale", gateCard, {Scale = 1})
make("UIGradient", gateCard, {
    Rotation = 120,
    Color = ColorSequence.new(Color3.fromRGB(32, 37, 60), Color3.fromRGB(19, 22, 38)),
})

local gateHalo = make("Frame", gate, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(gateCardW + 70, gateCardH + 70),
    BackgroundColor3 = T.hazel, BackgroundTransparency = 0.93,
    BorderSizePixel = 0, ZIndex = 41,
})
round(gateHalo, 44)

local gateSigil = pane(gateCard, gateCardW / 2 - 23, 30, 46, 46, T.hazel, 0.86)
gateSigil.ZIndex = 43
round(gateSigil, 16)
ring(gateSigil, T.hazel, 0.5)
local gateSigilMark = write(gateSigil, "✦", 0, 0, 46, 46, 22, T.hazel, "bold", Enum.TextXAlignment.Center)
gateSigilMark.ZIndex = 44

-- wordmark, one letter at a time
local letterRow = make("Frame", gateCard, {
    AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(gateCardW / 2, 88),
    Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X,
    BackgroundTransparency = 1, ZIndex = 43,
})
make("UIListLayout", letterRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    HorizontalAlignment = Enum.HorizontalAlignment.Center,
    VerticalAlignment = Enum.VerticalAlignment.Center,
    SortOrder = Enum.SortOrder.LayoutOrder,
})
local letters = {}
for i = 1, #CONFIG.brand do
    local glyph = make("TextLabel", letterRow, {
        Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1, Text = string.sub(CONFIG.brand, i, i),
        TextSize = 40, TextColor3 = T.white, TextTransparency = 1,
        LayoutOrder = i, ZIndex = 44,
    })
    applyFont(glyph, "display")
    letters[i] = glyph
end

local gateLine = write(gateCard, "Enter your key to continue", 0, 136, gateCardW, 20, 12, T.mist, "light", Enum.TextXAlignment.Center)
gateLine.ZIndex = 43

-- key field
local fieldWrap = pane(gateCard, 36, 172, gateCardW - 72, 48, T.ink, 0.3)
fieldWrap.ZIndex = 43
round(fieldWrap, 24)
local fieldRing = ring(fieldWrap, T.pale, 0.72)
local fieldGlow = pane(gateCard, 30, 166, gateCardW - 60, 60, T.hazel, 1)
fieldGlow.ZIndex = 42
round(fieldGlow, 30)
local keyField = make("TextBox", fieldWrap, {
    Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -44, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "HAZEL-XXXX-XXXX", ClearTextOnFocus = false,
    TextSize = 14, TextColor3 = T.white, PlaceholderColor3 = T.hair,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 44,
})
applyFont(keyField, "semi")

-- buttons
local getKeyBtn = press(gateCard, 36, 236, 156, 46)
getKeyBtn.BackgroundColor3 = T.ink
getKeyBtn.BackgroundTransparency = 0.35
getKeyBtn.ZIndex = 43
round(getKeyBtn, 23)
local getKeyRing = ring(getKeyBtn, T.pale, 0.7)
local getKeyLabel = write(getKeyBtn, "Get a key", 0, 0, 156, 46, 13, T.pale, "semi", Enum.TextXAlignment.Center)
getKeyLabel.ZIndex = 44
on(getKeyBtn.MouseEnter, function()
    glide(getKeyBtn, 0.16, {BackgroundTransparency = 0.1})
    glide(getKeyRing, 0.16, {Transparency = 0.35})
    glide(getKeyLabel, 0.16, {TextColor3 = T.white})
end)
on(getKeyBtn.MouseLeave, function()
    glide(getKeyBtn, 0.2, {BackgroundTransparency = 0.35})
    glide(getKeyRing, 0.2, {Transparency = 0.7})
    glide(getKeyLabel, 0.2, {TextColor3 = T.pale})
end)

local unlockBtn = press(gateCard, 212, 236, 156, 46)
unlockBtn.BackgroundColor3 = T.hazel
unlockBtn.ZIndex = 43
unlockBtn.ClipsDescendants = true
round(unlockBtn, 23)
make("UIGradient", unlockBtn, {Color = ColorSequence.new(T.hazel, T.hazelDeep), Rotation = 12})
local unlockScale = make("UIScale", unlockBtn, {Scale = 1})
local unlockSheen = pane(unlockBtn, -70, -12, 34, 70, T.white, 0.78)
unlockSheen.Rotation = 16
unlockSheen.ZIndex = 43
local unlockLabel = write(unlockBtn, "Unlock", 0, 0, 156, 46, 14, Color3.fromRGB(38, 24, 10), "bold", Enum.TextXAlignment.Center)
unlockLabel.ZIndex = 45
on(unlockBtn.MouseEnter, function() glide(unlockScale, 0.16, {Scale = 1.04}) end)
on(unlockBtn.MouseLeave, function() glide(unlockScale, 0.2, {Scale = 1}) end)

-- spinner, eight fading dots
local spinner = make("Frame", gateCard, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(gateCardW / 2, 259),
    Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, ZIndex = 46, Visible = false,
})
local spinnerDots = {}
for i = 1, 8 do
    local angle = (i - 1) / 8 * math.pi * 2
    local d = make("Frame", spinner, {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset(14 + math.cos(angle) * 11, 14 + math.sin(angle) * 11),
        Size = UDim2.fromOffset(4, 4), BackgroundColor3 = T.white,
        BackgroundTransparency = 0.5, BorderSizePixel = 0, ZIndex = 47,
    })
    round(d, 4)
    spinnerDots[i] = d
end

local gateStatus = write(gateCard, "", 0, 294, gateCardW, 20, 11, T.mist, "body", Enum.TextXAlignment.Center)
gateStatus.ZIndex = 43
local gateFoot = write(gateCard, "Keys rotate every day", 0, 316, gateCardW, 18, 10, T.hair, "light", Enum.TextXAlignment.Center)
gateFoot.ZIndex = 43

-- ======================================================================
-- gate behaviour
-- ======================================================================
local unlocked = false
local checking = false

local function setStatus(body, colour)
    gateStatus.Text = body
    gateStatus.TextColor3 = colour or T.mist
    gateStatus.TextTransparency = 1
    glide(gateStatus, 0.25, {TextTransparency = 0})
end

local function shake()
    local home = UDim2.fromScale(0.5, 0.5)
    for i, offset in ipairs({-12, 10, -7, 4, 0}) do
        task.delay(0.055 * (i - 1), function()
            if not gateCard.Parent then return end
            glide(gateCard, 0.055, {Position = home + UDim2.fromOffset(offset, 0)}, Enum.EasingStyle.Sine)
        end)
    end
end

local function revealMain()
    main.Visible = true
    -- header
    for _, item in ipairs({brandMark, brandName}) do
        item.TextTransparency = 1
        glide(item, 0.5, {TextTransparency = 0})
    end
    for i, item in ipairs({onlinePill, keyPill, ambientChip, tuckChip, shutChip}) do
        item.BackgroundTransparency = 1
        item.Position = item.Position + UDim2.fromOffset(0, -14)
        local home = item.Position - UDim2.fromOffset(0, -14)
        task.delay(0.04 * i, function()
            if not item.Parent then return end
            glide(item, 0.45, {BackgroundTransparency = 0.42, Position = home})
        end)
    end
    -- content block
    local risers = {eyebrow, headline, blurb}
    for i, item in ipairs(risers) do
        item.TextTransparency = 1
        local home = item.Position
        item.Position = home + UDim2.fromOffset(0, 22)
        task.delay(0.06 * i, function()
            if not item.Parent then return end
            glide(item, 0.55, {TextTransparency = 0, Position = home})
        end)
    end
    for i, p in ipairs(statPills) do
        p.BackgroundTransparency = 1
        local home = p.Position
        p.Position = home + UDim2.fromOffset(0, 16)
        local scale = make("UIScale", p, {Scale = 0.9})
        task.delay(0.2 + 0.06 * i, function()
            if not p.Parent then return end
            glide(p, 0.45, {BackgroundTransparency = 0.42, Position = home})
            glide(scale, 0.45, {Scale = 1}, Enum.EasingStyle.Back)
        end)
    end
    for i, item in ipairs({run, copyButton, discordButton}) do
        local home = item.Position
        item.Position = home + UDim2.fromOffset(0, 20)
        local scale = make("UIScale", item, {Scale = 0.94})
        task.delay(0.32 + 0.06 * i, function()
            if not item.Parent then return end
            glide(item, 0.5, {Position = home})
            glide(scale, 0.5, {Scale = 1}, Enum.EasingStyle.Back)
        end)
    end
    runGlow.BackgroundTransparency = 1
    task.delay(0.46, function() glide(runGlow, 0.5, {BackgroundTransparency = 0.82}) end)
    -- configs panel
    configPanel.Position = UDim2.fromOffset(panelX + 28, panelY)
    configPanel.BackgroundTransparency = 1
    task.delay(0.22, function()
        glide(configPanel, 0.55, {Position = UDim2.fromOffset(panelX, panelY), BackgroundTransparency = 0.34})
    end)
    -- shelf
    for i, entry in ipairs(shelfCards) do
        entry.object.BackgroundTransparency = 1
        entry.lift.Scale = 0.86
        task.delay(0.42 + 0.05 * i, function()
            if not entry.object.Parent then return end
            glide(entry.object, 0.5, {BackgroundTransparency = 0})
            glide(entry.lift, 0.5, {Scale = 1}, Enum.EasingStyle.Back)
        end)
    end
end

local function unlock(message)
    if unlocked then return end
    unlocked = true
    spinner.Visible = false
    setStatus(message or "Key accepted.", T.mint)
    glide(gateRing, 0.3, {Color = T.mint, Transparency = 0.2})
    glide(unlockLabel, 0.2, {TextTransparency = 1})

    -- a ring sweeps out from the card
    local pulse = make("Frame", gate, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(gateCardW, gateCardH), BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = 45,
    })
    round(pulse, 26)
    local pulseRing = ring(pulse, T.mint, 0.1, 2)
    glide(pulse, 0.7, {Size = UDim2.fromOffset(gateCardW + 260, gateCardH + 260)})
    glide(pulseRing, 0.7, {Transparency = 1})
    task.delay(0.75, function() if pulse.Parent then pulse:Destroy() end end)

    task.delay(0.42, function()
        if not gate.Parent then return end
        revealMain()
        glide(gateScale, 0.5, {Scale = 1.06})
        glide(gateCard, 0.45, {
            Position = UDim2.new(0.5, 0, 0.5, -40), BackgroundTransparency = 1,
        })
        glide(gateHalo, 0.4, {BackgroundTransparency = 1})
        glide(gateRing, 0.4, {Transparency = 1})
        for _, item in ipairs({gateLine, gateStatus, gateFoot, getKeyLabel, unlockLabel, gateSigilMark}) do
            glide(item, 0.35, {TextTransparency = 1})
        end
        for _, item in ipairs(letters) do glide(item, 0.35, {TextTransparency = 1}) end
        glide(fieldWrap, 0.35, {BackgroundTransparency = 1})
        glide(keyField, 0.35, {TextTransparency = 1})
        glide(getKeyBtn, 0.35, {BackgroundTransparency = 1})
        glide(unlockBtn, 0.35, {BackgroundTransparency = 1})
        glide(gateSigil, 0.35, {BackgroundTransparency = 1})
        glide(gate, 0.55, {BackgroundTransparency = 1})
        task.delay(0.6, function() if gate.Parent then gate:Destroy() end end)
    end)
end

local function attempt(value, quiet)
    if checking or unlocked then return end
    checking = true
    spinner.Visible = true
    glide(unlockLabel, 0.15, {TextTransparency = 1})
    setStatus("Checking…", T.mist)

    task.spawn(function()
        task.wait(0.55)
        local ok, message = Key.check(value)
        checking = false
        spinner.Visible = false
        if ok then
            Key.remember(value)
            unlock(message)
        else
            glide(unlockLabel, 0.2, {TextTransparency = 0})
            glide(gateRing, 0.2, {Color = T.rose, Transparency = 0.3})
            glide(fieldRing, 0.2, {Color = T.rose, Transparency = 0.3})
            setStatus(message, T.rose)
            if not quiet then shake() end
            task.delay(1.4, function()
                if unlocked or not gateCard.Parent then return end
                glide(gateRing, 0.4, {Color = T.pale, Transparency = 0.74})
                glide(fieldRing, 0.4, {Color = T.pale, Transparency = 0.72})
            end)
        end
    end)
end

on(unlockBtn.Activated, function() attempt(keyField.Text) end)
on(keyField.FocusLost, function(enterPressed)
    glide(fieldRing, 0.2, {Color = T.pale, Transparency = 0.72})
    glide(fieldGlow, 0.25, {BackgroundTransparency = 1})
    if enterPressed then attempt(keyField.Text) end
end)
on(keyField.Focused, function()
    glide(fieldRing, 0.16, {Color = T.hazel, Transparency = 0.25})
    glide(fieldGlow, 0.25, {BackgroundTransparency = 0.88})
end)

on(getKeyBtn.Activated, function()
    if CONFIG.getKeyUrl ~= "" then
        local copied = Key.copy(CONFIG.getKeyUrl)
        setStatus(copied and "Link copied — collect your key, then paste it." or CONFIG.getKeyUrl, T.hazel)
    else
        local today = Key.today()
        keyField.Text = today
        Key.copy(today)
        setStatus("Today's key is ready — press Unlock.", T.hazel)
    end
    getKeyLabel.Text = "Done"
    task.delay(1.4, function() if getKeyLabel.Parent then getKeyLabel.Text = "Get a key" end end)
end)

-- ======================================================================
-- run and handoff
-- ======================================================================
local leaving = false
local launching = false

local function handOff()
    if leaving then return end
    leaving = true
    glide(sheetScale, 0.4, {Scale = 1.05})
    glide(sheet, 0.36, {BackgroundTransparency = 1})
    glide(veil, 0.4, {BackgroundTransparency = 1})
    for _, child in ipairs(sheet:GetDescendants()) do
        if child:IsA("GuiObject") then
            pcall(function() glide(child, 0.3, {BackgroundTransparency = 1}) end)
        end
        if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
            pcall(function() glide(child, 0.3, {TextTransparency = 1}) end)
        end
        if child:IsA("ImageLabel") then
            pcall(function() glide(child, 0.3, {ImageTransparency = 1}) end)
        end
    end
    task.delay(0.4, function()
        local ok, err = pcall(startConsole, "Combat")
        if not ok then
            warn("[hazel] console failed to start:", err)
            leaving = false
            launching = false
            return
        end
        for _, c in ipairs(ties) do c:Disconnect() end
        portal:Destroy()
    end)
end

local loadSteps = {
    {0.12, "Checking cache"},
    {0.38, "Downloading " .. CONFIG.brand},
    {0.66, "Downloading " .. CONFIG.brand},
    {0.88, "Verifying"},
    {1.00, "Starting"},
}

on(run.Activated, function()
    if launching or not unlocked then return end
    launching = true
    loadPill.Visible = true
    loadPill.BackgroundTransparency = 1
    loadPill.Size = UDim2.fromOffset(runW, runH)
    glide(loadPill, 0.3, {BackgroundTransparency = 0.25, Size = UDim2.fromOffset(442, runH)})
    glide(run, 0.25, {BackgroundTransparency = 1})
    glide(runText, 0.2, {TextTransparency = 1})
    glide(runArrow, 0.2, {TextTransparency = 1})
    glide(copyButton, 0.25, {BackgroundTransparency = 1})
    glide(copyLabel, 0.2, {TextTransparency = 1})
    glide(discordButton, 0.25, {BackgroundTransparency = 1})
    glide(discordLabel, 0.2, {TextTransparency = 1})
    glide(runGlow, 0.25, {BackgroundTransparency = 1})

    task.spawn(function()
        local shownPct = 0
        for _, step in ipairs(loadSteps) do
            if not portal.Parent then return end
            loadTitle.Text = step[2]
            glide(loadFill, 0.42, {Size = UDim2.new(step[1], 0, 1, 0)})
            local target = math.floor(step[1] * 100)
            while shownPct < target do
                shownPct = math.min(target, shownPct + math.max(1, math.floor((target - shownPct) / 6)))
                loadPercent.Text = shownPct .. "%"
                task.wait(0.03)
            end
            task.wait(0.16)
        end
        task.wait(0.25)
        handOff()
    end)
end)

on(shutChip.Activated, function()
    glide(sheetScale, 0.26, {Scale = 0.94})
    glide(veil, 0.28, {BackgroundTransparency = 1})
    glide(sheet, 0.28, {BackgroundTransparency = 1})
    task.delay(0.3, function()
        for _, c in ipairs(ties) do c:Disconnect() end
        if portal.Parent then portal:Destroy() end
    end)
end)
on(tuckChip.Activated, function() handOff() end)

local ambientOn = true
on(ambientChip.Activated, function()
    ambientOn = not ambientOn
    for _, o in ipairs(orbs) do o.object.Visible = ambientOn end
end)

-- drag
local dragging, dragFrom, dragOrigin = false, nil, nil
local function beginDrag(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragFrom = input.Position
        dragOrigin = sheet.Position
    end
end
local dragStrip = press(sheet, 0, 0, PW - 200, 60)
dragStrip.ZIndex = 11
on(dragStrip.InputBegan, beginDrag)
on(UserInputService.InputChanged, function(input)
    if not dragging then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragFrom
        sheet.Position = UDim2.new(
            dragOrigin.X.Scale, dragOrigin.X.Offset + delta.X,
            dragOrigin.Y.Scale, dragOrigin.Y.Offset + delta.Y)
    end
end)
on(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

-- ---------------------------------------------------------------- fit
local portalFit = 1
local portalCamera
local function portalResize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    portalFit = math.max(0.3, math.min(1, (v.X - 28) / PW, (v.Y - 28) / PH))
    if not leaving then sheetScale.Scale = portalFit end
end
local function portalWatch()
    if portalCamera then portalCamera:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then portalCamera = camera:GetPropertyChangedSignal("ViewportSize"):Connect(portalResize) end
    portalResize()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), portalWatch)
portalWatch()

on(portal.Destroying, function()
    if portalCamera then portalCamera:Disconnect() end
    for _, c in ipairs(ties) do c:Disconnect() end
end)

-- ======================================================================
-- ambient loop
-- ======================================================================
local beat, spare = 0, 0
local onlineShown, onlineGoal = 0, 40
local liveShown, liveGoal = 0, 22
-- the entrance tween owns the picture until it settles
local heroSettled = false

on(RunService.RenderStepped, function(dt)
    if leaving or not sheet.Parent then return end
    spare = spare + dt
    if spare < 1 / 32 then return end
    beat = beat + spare
    local step = spare
    spare = 0

    -- slow push in and pan across the photograph
    if heroSettled then
        heroDrift.Scale = 1.06 + 0.035 * math.sin(beat * 0.11)
    end
    heroLayer.Position = UDim2.fromOffset(
        -40 + math.sin(beat * 0.09) * 14,
        -40 + math.cos(beat * 0.07) * 9)

    for _, o in ipairs(orbs) do
        if o.object.Visible then
            o.y = o.y - o.rise * step
            if o.y < -10 then
                o.y = PH + 10
                o.x = orbRng:NextNumber(0, PW)
            end
            o.object.Position = UDim2.fromOffset(o.x + math.sin(beat * 0.5 + o.phase) * o.sway, o.y)
            o.object.BackgroundTransparency = 0.55 + 0.35 * math.sin(beat * 1.1 + o.phase)
        end
    end

    local breath = 0.5 + 0.5 * math.sin(beat * 1.9)

    if not unlocked then
        gateHalo.BackgroundTransparency = 0.94 - 0.03 * breath
        gateSigilMark.Rotation = math.sin(beat * 0.7) * 8
        gateScale.Scale = 1 + 0.004 * math.sin(beat * 1.1)
        unlockSheen.Position = UDim2.fromOffset(-70 + ((beat * 130) % 300), -12)
        if spinner.Visible then
            for i, d in ipairs(spinnerDots) do
                local lead = (beat * 3 + i / 8) % 1
                d.BackgroundTransparency = 0.15 + 0.75 * lead
            end
        end
    else
        onlineDot.BackgroundTransparency = 0.1 + 0.5 * breath
        liveDot.BackgroundTransparency = 0.1 + 0.5 * breath
        keyPillDot.BackgroundTransparency = 0.1 + 0.5 * breath
        statusText.TextTransparency = 0.1 * breath
        emptyScale.Scale = 1 + 0.03 * math.sin(beat * 1.4)
        emptyMark.Rotation = math.sin(beat * 0.8) * 10

        if onlineShown < onlineGoal then
            onlineShown = math.min(onlineGoal, onlineShown + 1)
            onlineText.Text = onlineShown .. " online"
        end
        if liveShown < liveGoal then
            liveShown = math.min(liveGoal, liveShown + 1)
            liveText.Text = liveShown .. " playing"
        end

        if launching then
            loadBead.Position = UDim2.fromOffset(loadFill.AbsoluteSize.X - 6, -3)
            loadBead.BackgroundTransparency = 0.1 * breath
        else
            runSheen.Position = UDim2.fromOffset(-80 + ((beat * 150) % (runW + 190)), -14)
            runGlow.BackgroundTransparency = 0.84 - 0.05 * breath
        end
    end
end)

-- ======================================================================
-- entrance
-- ======================================================================
veil.BackgroundTransparency = 1
sheet.BackgroundTransparency = 1
sheetScale.Scale = 0.92
heroDrift.Scale = 1.16
gate.BackgroundTransparency = 1
gateCard.BackgroundTransparency = 1
gateHalo.BackgroundTransparency = 1
gateSigil.BackgroundTransparency = 1
gateSigilMark.TextTransparency = 1
gateLine.TextTransparency = 1
gateFoot.TextTransparency = 1
fieldWrap.BackgroundTransparency = 1
keyField.TextTransparency = 1
getKeyBtn.BackgroundTransparency = 1
getKeyLabel.TextTransparency = 1
unlockBtn.BackgroundTransparency = 1
unlockLabel.TextTransparency = 1
gateScale.Scale = 0.94

glide(veil, 0.45, {BackgroundTransparency = 0.45})
glide(sheet, 0.45, {BackgroundTransparency = 0})
glide(sheetScale, 0.6, {Scale = 1}, Enum.EasingStyle.Back)
glide(heroDrift, 1.6, {Scale = 1.06})
glide(gate, 0.6, {BackgroundTransparency = 0.42})
task.delay(1.65, function() heroSettled = true end)

task.delay(0.22, function()
    glide(gateCard, 0.55, {BackgroundTransparency = 0.12})
    glide(gateHalo, 0.6, {BackgroundTransparency = 0.93})
    glide(gateScale, 0.6, {Scale = 1}, Enum.EasingStyle.Back)
    glide(gateSigil, 0.5, {BackgroundTransparency = 0.86})
    glide(gateSigilMark, 0.5, {TextTransparency = 0})
end)

for i, glyph in ipairs(letters) do
    task.delay(0.36 + 0.055 * i, function()
        if glyph.Parent then glide(glyph, 0.45, {TextTransparency = 0}) end
    end)
end

task.delay(0.7, function()
    glide(gateLine, 0.5, {TextTransparency = 0})
    glide(fieldWrap, 0.5, {BackgroundTransparency = 0.3})
    glide(keyField, 0.5, {TextTransparency = 0})
end)
task.delay(0.82, function()
    glide(getKeyBtn, 0.5, {BackgroundTransparency = 0.35})
    glide(getKeyLabel, 0.5, {TextTransparency = 0})
    glide(unlockBtn, 0.5, {BackgroundTransparency = 0})
    glide(unlockLabel, 0.5, {TextTransparency = 0})
    glide(gateFoot, 0.6, {TextTransparency = 0})
end)

-- a remembered key opens Hazel without asking again
task.delay(1.0, function()
    if not portal.Parent or unlocked then return end
    local stored = Key.recall()
    if stored then
        keyField.Text = stored
        setStatus("Welcome back…", T.mist)
        task.delay(0.4, function() attempt(stored, true) end)
    end
end)
