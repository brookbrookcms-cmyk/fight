-- hazel.lua | Roblox client | Luau
-- Hazel — a star map around a collapsing core, and the console behind it.

-- ======================================================================
-- configuration
-- ======================================================================
local CONFIG = {
    brand    = "Hazel",
    game     = "Fight in a Town",
    headline = "Fight and do parkour",
    blurb    = "Combat, auto-weave, traversal and overlays. Built for Fight in a Town, tuned for rooftops.",

    -- Optional rbxassetid:// for the game still. Blank uses the picture
    -- embedded at the bottom of this file.
    heroAssetId = "",

    -- Key system -------------------------------------------------------
    getKeyUrl   = "",
    keyEndpoint = "",
    masterKeys  = {"HAZEL-OWNER-ACCESS"},
    keySalt     = 48271,
    rememberKey = true,
    keyFile     = "hazel/key.txt",

    loaderText  = 'loadstring(game:HttpGet("https://hazel.gg/loader"))()',
    discordUrl  = "https://discord.gg/hazel",
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ======================================================================
-- palette — black, greys, and the heat off the disc
-- ======================================================================
local T = {
    void   = Color3.fromRGB(0, 0, 0),
    pit    = Color3.fromRGB(6, 6, 7),
    panel  = Color3.fromRGB(11, 11, 13),
    raised = Color3.fromRGB(22, 22, 25),
    hair   = Color3.fromRGB(40, 40, 44),
    edge   = Color3.fromRGB(64, 64, 70),
    faint  = Color3.fromRGB(92, 92, 99),
    dim    = Color3.fromRGB(140, 140, 148),
    text   = Color3.fromRGB(236, 236, 239),
    bright = Color3.fromRGB(255, 255, 255),
    ember  = Color3.fromRGB(255, 174, 99),
    emberD = Color3.fromRGB(196, 110, 36),
    hot    = Color3.fromRGB(255, 238, 212),
    good   = Color3.fromRGB(122, 216, 164),
    bad    = Color3.fromRGB(226, 112, 112),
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
    ui     = face("BuilderSans", Enum.FontWeight.Medium),
    semi   = face("BuilderSans", Enum.FontWeight.SemiBold),
    bold   = face("BuilderSans", Enum.FontWeight.Bold),
    mono   = face("RobotoMono", Enum.FontWeight.Regular),
    monoMid= face("RobotoMono", Enum.FontWeight.Medium),
}
local FALLBACK = {
    ui = Enum.Font.Gotham, semi = Enum.Font.GothamMedium, bold = Enum.Font.GothamBold,
    mono = Enum.Font.Code, monoMid = Enum.Font.Code,
}
local function applyFont(object, key)
    local chosen = F[key]
    if chosen then object.FontFace = chosen else object.Font = FALLBACK[key] or Enum.Font.Gotham end
end

-- tracked-out capitals, the way an instrument panel labels things
local function spaced(value)
    local out = {}
    for _, code in utf8.codes(value) do
        out[#out + 1] = utf8.char(code)
    end
    return table.concat(out, " ")
end

-- ======================================================================
-- helpers
-- ======================================================================
local function make(class, parent, props)
    local object = Instance.new(class)
    for key, value in pairs(props or {}) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(object, radius)
    return make("UICorner", object, {CornerRadius = UDim.new(0, radius or 5)})
end
local function ring(object, colour, transparency, thickness)
    return make("UIStroke", object, {
        Color = colour or T.hair, Transparency = transparency or 0,
        Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    })
end
local function pane(parent, x, y, w, h, colour, transparency)
    return make("Frame", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = colour or T.panel,
        BackgroundTransparency = transparency or 0, BorderSizePixel = 0,
    })
end
local function write(parent, value, x, y, w, h, size, colour, fontKey, align)
    local object = make("TextLabel", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = value, TextSize = size or 12,
        TextColor3 = colour or T.text,
        TextXAlignment = align or Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
    })
    applyFont(object, fontKey or "ui")
    return object
end
local function press(parent, x, y, w, h)
    return make("TextButton", parent, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        AutoButtonColor = false,
    })
end
local function dot(parent, x, y, size, colour, transparency, z)
    local d = make("Frame", parent, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(size, size), BackgroundColor3 = colour,
        BackgroundTransparency = transparency, BorderSizePixel = 0, ZIndex = z or 1,
    })
    -- at one or two pixels a rounded corner changes nothing but costs an instance
    if size > 2 then make("UICorner", d, {CornerRadius = UDim.new(1, 0)}) end
    return d
end
-- a bar from a to b, used for constellation threads and ring arcs
local function segment(parent, ax, ay, bx, by, thickness, colour, transparency, z)
    local dx, dy = bx - ax, by - ay
    local length = math.sqrt(dx * dx + dy * dy)
    return make("Frame", parent, {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2),
        Size = UDim2.fromOffset(math.max(1, length), thickness),
        Rotation = math.deg(math.atan2(dy, dx)),
        BackgroundColor3 = colour, BackgroundTransparency = transparency,
        BorderSizePixel = 0, ZIndex = z or 1,
    })
end

-- Roblox has no radial gradient. Stacking many nearly clear discs gives a
-- falloff with no visible edge, which is how the glows here are built.
local function softGlow(parent, x, y, size, colour, strength, steps, z)
    steps = steps or 10
    local per = 1 - (1 - strength) ^ (1 / steps)
    local glow = {layers = {}, per = per}
    for i = 1, steps do
        glow.layers[i] = dot(parent, x, y, size * i / steps, colour, 1 - per, z)
    end
    return glow
end

local EASE = Enum.EasingStyle.Quint
local function glide(object, duration, props, style, direction)
    local t = TweenService:Create(object,
        TweenInfo.new(duration, style or EASE, direction or Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

-- level 0 = gone, 1 = full strength
local function glowTo(glow, level, duration)
    local alpha = 1 - glow.per * level
    for _, layer in ipairs(glow.layers) do
        if duration and duration > 0 then
            glide(layer, duration, {BackgroundTransparency = alpha})
        else
            layer.BackgroundTransparency = alpha
        end
    end
end
local function glowTint(glow, colour)
    for _, layer in ipairs(glow.layers) do layer.BackgroundColor3 = colour end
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

local heroAsset, heroResolved = nil, false
local function resolveHero()
    if heroResolved then return heroAsset end
    heroResolved = true
    if CONFIG.heroAssetId and CONFIG.heroAssetId ~= "" then
        heroAsset = CONFIG.heroAssetId
        return heroAsset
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
    if ok and type(result) == "string" and result ~= "" then heroAsset = result end
    return heroAsset
end

-- painted stand-in for executors that cannot serve a local file
local function paintHero(parent, width, height, z)
    z = z or 1
    local sky = pane(parent, 0, 0, width, height, Color3.fromRGB(178, 190, 216))
    sky.ZIndex = z
    make("UIGradient", sky, {
        Rotation = 90,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(198, 210, 232)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(166, 178, 210)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(126, 138, 178)),
        }),
    })
    local rng = Random.new(8812)
    for layer = 1, 4 do
        local depth = layer / 4
        local tint = Color3.fromRGB(
            math.floor(118 + 48 * (1 - depth)),
            math.floor(128 + 48 * (1 - depth)),
            math.floor(166 + 46 * (1 - depth)))
        local floorY = math.floor(height * (0.40 + 0.16 * layer))
        local x = -20
        while x < width + 20 do
            local w = rng:NextInteger(34, 92)
            local h = rng:NextInteger(24, 76) + layer * 9
            local block = pane(parent, x, floorY - h, w, h, tint)
            block.ZIndex = z + layer
            x = x + w + rng:NextInteger(4, 15)
        end
    end
    pane(parent, math.floor(width * 0.62), math.floor(height * 0.32),
        math.floor(width * 0.42), height, Color3.fromRGB(196, 206, 226)).ZIndex = z + 6
    pane(parent, math.floor(width * 0.60), math.floor(height * 0.29),
        math.floor(width * 0.44), 12, Color3.fromRGB(216, 224, 240)).ZIndex = z + 7
    local fx, fy = math.floor(width * 0.57), math.floor(height * 0.28)
    local function limb(dx, dy, w, h, colour, rot)
        local part = pane(parent, fx + dx, fy + dy, w, h, colour)
        part.Rotation = rot or 0
        part.ZIndex = z + 8
        round(part, 3)
    end
    limb(14, 2, 26, 18, Color3.fromRGB(238, 240, 246), -18)
    limb(-4, 10, 18, 16, Color3.fromRGB(236, 238, 244), -8)
    limb(6, 22, 30, 42, Color3.fromRGB(96, 102, 118), -6)
    limb(-10, 34, 18, 30, Color3.fromRGB(242, 244, 250), -14)
    limb(10, 62, 26, 44, Color3.fromRGB(24, 26, 34), -4)
    local caption = write(parent, "FIGHT AND DO PARKOUR!", 18, height - 44, width - 36, 30,
        21, T.bright, "bold")
    caption.ZIndex = z + 9
end

-- fills a clipped container with the still; returns the layer and its scale
local function mountHero(container, width, height, z)
    z = z or ((container.ZIndex or 1) + 1)
    local layer = make("Frame", container, {
        Size = UDim2.fromOffset(width, height), BackgroundTransparency = 1,
        BorderSizePixel = 0, ZIndex = z,
    })
    local scale = make("UIScale", layer, {Scale = 1})
    local asset = resolveHero()
    if asset then
        make("ImageLabel", layer, {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
            Image = asset, ScaleType = Enum.ScaleType.Crop, ZIndex = z + 1,
        })
    else
        paintHero(layer, width, height, z + 1)
    end
    return layer, scale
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
function Key.today() return keyForDay(0) end
function Key.normalise(value) return string.upper((string.gsub(value or "", "%s", ""))) end
function Key.check(value)
    local candidate = Key.normalise(value)
    if candidate == "" then return false, "no key entered" end
    for _, master in ipairs(CONFIG.masterKeys) do
        if candidate == Key.normalise(master) then return true, "owner key accepted" end
    end
    for _, offset in ipairs({0, -1}) do
        if candidate == keyForDay(offset) then return true, "key accepted" end
    end
    if CONFIG.keyEndpoint ~= "" then
        local ok, body = pcall(function()
            return game:HttpGet(CONFIG.keyEndpoint .. "?key=" .. candidate, true)
        end)
        if ok and type(body) == "string" then
            local lowered = string.lower(body)
            if string.find(lowered, "valid", 1, true) or string.find(lowered, "true", 1, true) then
                return true, "key accepted"
            end
            return false, "key rejected by server"
        end
        return false, "key server unreachable"
    end
    return false, "key not valid"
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
    if type(setclipboard) == "function" then return (pcall(setclipboard, value)) end
    return false
end

-- ======================================================================
-- the still, embedded (880x470 jpeg, base64)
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

local CW, CH = 848, 524
local RAIL = 198
local HEAD = 62

local motion = true
local grain = true

local bonds = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(bonds, c)
    return c
end

local busy = setmetatable({}, {__mode = "k"})
local function move(object, duration, props, style, direction)
    local old = busy[object]
    if old then old:Cancel() end
    if not motion or duration <= 0 then
        for key, value in pairs(props) do object[key] = value end
        return nil
    end
    local t = glide(object, duration, props, style, direction)
    busy[object] = t
    return t
end

-- ---------------------------------------------------------------- shell
local shell = pane(gui, 0, 0, CW, CH, T.void)
shell.AnchorPoint = Vector2.new(0.5, 0.5)
shell.Position = UDim2.fromScale(0.5, 0.5)
shell.ClipsDescendants = true
shell.ZIndex = 3
round(shell, 8)
local shellScale = make("UIScale", shell, {Scale = 1})
local shellRing = ring(shell, T.edge, 0.5)

-- a breath of heat bleeding in from the top left, same light as the map
local bleed = pane(shell, 0, 0, CW, CH, T.void, 1)
bleed.ZIndex = 3
local bleedGlow = softGlow(bleed, 40, 20, 520, T.ember, 0.07, 12, 3)

-- drifting grain
local rng = Random.new(60217)
local specks = {}
for i = 1, 26 do
    local s = pane(shell, 0, 0, (i % 7 == 0) and 2 or 1, (i % 7 == 0) and 2 or 1, T.dim, 0.55)
    s.ZIndex = 4
    specks[i] = {
        object = s, x = rng:NextNumber(0, CW), y = rng:NextNumber(0, CH),
        rise = rng:NextNumber(3, 11), sway = rng:NextNumber(4, 14),
        phase = rng:NextNumber(0, 6.3),
    }
end

-- ---------------------------------------------------------------- rail
local rail = pane(shell, 0, 0, RAIL, CH, T.pit)
rail.ZIndex = 10
pane(shell, RAIL, 0, 1, CH, T.hair).ZIndex = 11

local sigilDot = dot(rail, 30, 34, 7, T.ember, 0, 12)
local sigilHalo = dot(rail, 30, 34, 20, T.ember, 0.86, 11)
write(rail, CONFIG.brand, 46, 22, 120, 16, 14, T.text, "semi").ZIndex = 12
local railSub = write(rail, spaced("CONSOLE"), 47, 38, 140, 12, 8, T.faint, "mono")
railSub.ZIndex = 12

pane(rail, 22, 64, RAIL - 44, 1, T.hair).ZIndex = 11

local navOrder = {
    {name = "Combat",   note = "weave · counters · finishers"},
    {name = "Movement", note = "traversal · speed"},
    {name = "Parkour",  note = "rooftops · vaults"},
    {name = "Farming",  note = "loops · payouts"},
    {name = "Visuals",  note = "esp · chams · overlays"},
    {name = "Settings", note = "interface · session"},
}

local navTop, navStep = 86, 32
local tick = pane(rail, 22, navTop + 9, 2, 14, T.ember)
tick.ZIndex = 13

local nav = {}
for index, entry in ipairs(navOrder) do
    local b = press(rail, 0, navTop + (index - 1) * navStep, RAIL - 1, navStep)
    b.ZIndex = 14
    local tint = pane(b, 0, 0, RAIL - 1, navStep, T.bright, 1)
    tint.ZIndex = 14
    local num = write(b, string.format("%02d", index), 34, 0, 20, navStep, 9, T.faint, "mono")
    num.ZIndex = 15
    local name = write(b, entry.name, 58, 0, RAIL - 80, navStep, 12, T.dim, "ui")
    name.ZIndex = 15
    nav[entry.name] = {button = b, tint = tint, num = num, label = name, index = index, note = entry.note}
end

-- key state
local keyRow = pane(rail, 22, CH - 74, RAIL - 44, 1, T.hair)
keyRow.ZIndex = 11
local keyDot = dot(rail, 26, CH - 54, 5, T.good, 0, 12)
local keyLabel = write(rail, "key active", 36, CH - 62, 120, 16, 10, T.good, "mono")
keyLabel.ZIndex = 12
local hintLabel = write(rail, "RightShift  hide", 36, CH - 42, 140, 16, 9, T.faint, "mono")
hintLabel.ZIndex = 12

-- ---------------------------------------------------------------- header
local pageTitle = write(shell, "Combat", RAIL + 26, 18, 320, 24, 19, T.text, "semi")
pageTitle.ZIndex = 12
local pageNote = write(shell, "", RAIL + 27, 40, 340, 14, 9, T.faint, "mono")
pageNote.ZIndex = 12
pane(shell, RAIL + 1, HEAD, CW - RAIL - 1, 1, T.hair).ZIndex = 12

local function headChip(glyph, x, size)
    local b = press(shell, CW + x, 20, 26, 24)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 1
    b.ZIndex = 12
    round(b, 4)
    local r = ring(b, T.hair, 0.4)
    local g = write(b, glyph, 0, 0, 26, 24, size or 12, T.dim, "ui", Enum.TextXAlignment.Center)
    g.ZIndex = 13
    on(b.MouseEnter, function()
        move(b, 0.14, {BackgroundTransparency = 0.5})
        move(g, 0.14, {TextColor3 = T.text})
        move(r, 0.14, {Transparency = 0, Color = T.edge})
    end)
    on(b.MouseLeave, function()
        move(b, 0.18, {BackgroundTransparency = 1})
        move(g, 0.18, {TextColor3 = T.dim})
        move(r, 0.18, {Transparency = 0.4, Color = T.hair})
    end)
    return b, g
end
local findChip = headChip("/", -104, 11)
local tintChip = headChip("◐", -74)
local hideChip = headChip("—", -44, 11)

local findWrap = pane(shell, RAIL + 26, HEAD + 12, CW - RAIL - 70, 0, T.panel)
findWrap.ZIndex = 30
findWrap.ClipsDescendants = true
round(findWrap, 4)
local findRing = ring(findWrap, T.hair, 0.2)
local findField = make("TextBox", findWrap, {
    Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "filter", ClearTextOnFocus = false,
    TextSize = 11, TextColor3 = T.text, PlaceholderColor3 = T.faint,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31,
})
applyFont(findField, "mono")

-- ---------------------------------------------------------------- stage
local stageTop = HEAD + 1
local stage = pane(shell, RAIL + 1, stageTop, CW - RAIL - 1, CH - stageTop, T.void, 1)
stage.ZIndex = 10
stage.ClipsDescendants = true

local gutter = 14
local colWidth = math.floor((CW - RAIL - 1 - 28 - gutter) / 2)

local pages = {}
local function newPage(name)
    local holder = pane(stage, 0, 0, CW - RAIL - 1, CH - stageTop, T.void, 1)
    holder.ZIndex = 11
    holder.Visible = false
    local columns = {}
    for i = 1, 2 do
        local sf = make("ScrollingFrame", holder, {
            Position = UDim2.fromOffset(14 + (i - 1) * (colWidth + gutter), 14),
            Size = UDim2.new(0, colWidth, 1, -28),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.ember,
            ScrollBarImageTransparency = 0.5, ZIndex = 11, ClipsDescendants = true,
        })
        make("UIListLayout", sf, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12)})
        make("UIPadding", sf, {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 16)})
        columns[i] = sf
    end
    local page = {holder = holder, columns = columns, groups = {}, tally = {0, 0}}
    pages[name] = page
    return page
end

-- ---------------------------------------------------------------- group
local function newGroup(page, column, title)
    page.tally[column] = page.tally[column] + 1
    local card = pane(page.columns[column], 0, 0, colWidth, 0, T.panel)
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.LayoutOrder = page.tally[column]
    card.ZIndex = 12
    card.ClipsDescendants = true
    round(card, 6)
    local cardRing = ring(card, T.hair, 0.15)

    local head = press(card, 0, 0, colWidth, 34)
    head.Size = UDim2.new(1, 0, 0, 34)
    head.ZIndex = 14
    local accent = pane(head, 14, 15, 4, 4, T.ember, 0.3)
    accent.ZIndex = 15
    round(accent, 4)
    local headText = write(head, spaced(string.upper(title)), 26, 0, colWidth - 60, 34, 8, T.dim, "mono")
    headText.ZIndex = 15
    local chev = write(head, "−", 0, 0, colWidth - 14, 34, 11, T.faint, "mono", Enum.TextXAlignment.Right)
    chev.ZIndex = 15
    local rule = pane(card, 0, 34, colWidth, 1, T.hair)
    rule.Size = UDim2.new(1, 0, 0, 1)
    rule.ZIndex = 14

    local body = pane(card, 0, 35, colWidth, 0, T.panel, 1)
    body.Size = UDim2.new(1, 0, 0, 0)
    body.AutomaticSize = Enum.AutomaticSize.Y
    body.ZIndex = 13
    body.ClipsDescendants = true
    make("UIListLayout", body, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 0)})
    make("UIPadding", body, {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8)})

    local group = {card = card, body = body, ring = cardRing, title = title, open = true, tally = 0}

    on(head.MouseEnter, function()
        move(headText, 0.14, {TextColor3 = T.text})
        move(accent, 0.14, {BackgroundTransparency = 0})
    end)
    on(head.MouseLeave, function()
        move(headText, 0.18, {TextColor3 = T.dim})
        move(accent, 0.18, {BackgroundTransparency = 0.3})
    end)
    on(head.Activated, function()
        group.open = not group.open
        chev.Text = group.open and "−" or "+"
        if group.open then
            body.Visible = true
            body.AutomaticSize = Enum.AutomaticSize.None
            body.Size = UDim2.new(1, 0, 0, 0)
            local t = move(body, 0.26, {Size = UDim2.new(1, 0, 0, group.height or 0)})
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
            local t = move(body, 0.22, {Size = UDim2.new(1, 0, 0, 0)})
            local function settle() if not group.open then body.Visible = false end end
            if t then t.Completed:Once(settle) else settle() end
        end
    end)

    table.insert(page.groups, group)
    return group
end

local function newLine(group, height)
    group.tally = group.tally + 1
    local line = pane(group.body, 0, 0, colWidth, height or 30, T.panel, 1)
    line.Size = UDim2.new(1, 0, 0, height or 30)
    line.LayoutOrder = group.tally
    line.ZIndex = 14
    return line
end

local function hoverLine(line)
    local tintBar = pane(line, 0, 0, colWidth, 30, T.bright, 1)
    tintBar.Size = UDim2.fromScale(1, 1)
    tintBar.ZIndex = 14
    on(line.MouseEnter, function() move(tintBar, 0.13, {BackgroundTransparency = 0.965}) end)
    on(line.MouseLeave, function() move(tintBar, 0.18, {BackgroundTransparency = 1}) end)
    return tintBar
end

-- switch: a small square that fills with heat
local function addSwitch(group, name, default, callback)
    local line = newLine(group, 30)
    hoverLine(line)
    local hit = press(line, 0, 0, colWidth, 30)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 14, 0, colWidth - 60, 30, 11.5, T.dim, "ui")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd

    local pad = pane(line, 0, 8, 14, 14, T.raised, 0.35)
    pad.Position = UDim2.new(1, -28, 0, 8)
    pad.ZIndex = 15
    round(pad, 3)
    local padRing = ring(pad, T.edge, 0.3)
    local core = pane(pad, 3, 3, 8, 8, T.ember, 1)
    core.ZIndex = 16
    round(core, 2)
    local coreScale = make("UIScale", core, {Scale = 0.4})
    local halo = pane(line, 0, 5, 20, 20, T.ember, 1)
    halo.Position = UDim2.new(1, -31, 0, 5)
    halo.ZIndex = 14
    round(halo, 6)

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.2
        move(core, d, {BackgroundTransparency = state and 0 or 1})
        move(coreScale, d, {Scale = state and 1 or 0.4}, Enum.EasingStyle.Back)
        move(padRing, d, {Color = state and T.ember or T.edge, Transparency = state and 0 or 0.3})
        move(label, d, {TextColor3 = state and T.text or T.dim})
        move(halo, d, {BackgroundTransparency = state and 0.86 or 1})
    end
    paint(true)

    on(hit.Activated, function()
        state = not state
        paint(false)
        if callback then task.spawn(callback, state) end
    end)
    return {get = function() return state end}
end

-- dial
local function addDial(group, name, low, high, default, suffix, places, callback)
    local line = newLine(group, 40)
    local label = write(line, name, 14, 2, colWidth - 110, 16, 11.5, T.dim, "ui")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local readout = write(line, "", 0, 2, colWidth - 14, 16, 10, T.ember, "mono", Enum.TextXAlignment.Right)
    readout.ZIndex = 15

    local track = pane(line, 14, 26, colWidth - 28, 2, T.raised, 0)
    track.Size = UDim2.new(1, -28, 0, 2)
    track.ZIndex = 15
    local fill = pane(track, 0, 0, 0, 2, T.ember)
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.ZIndex = 16
    local knob = pane(track, -4, -3, 8, 8, T.hot)
    knob.ZIndex = 17
    round(knob, 4)
    local knobScale = make("UIScale", knob, {Scale = 1})
    local knobHalo = pane(track, -8, -7, 16, 16, T.ember, 0.84)
    knobHalo.ZIndex = 16
    round(knobHalo, 8)

    local current = default
    local function render(instant)
        local ratio = math.clamp((current - low) / math.max(0.0001, high - low), 0, 1)
        move(fill, instant and 0 or 0.1, {Size = UDim2.fromScale(ratio, 1)}, Enum.EasingStyle.Sine)
        move(knob, instant and 0 or 0.1, {Position = UDim2.new(ratio, -4, 0, -3)}, Enum.EasingStyle.Sine)
        move(knobHalo, instant and 0 or 0.1, {Position = UDim2.new(ratio, -8, 0, -7)}, Enum.EasingStyle.Sine)
        readout.Text = string.format("%." .. (places or 1) .. "f%s", current, suffix or "")
    end
    render(true)

    local dragging = false
    local function apply(x)
        local base = track.AbsolutePosition.X
        local span = math.max(1, track.AbsoluteSize.X)
        local ratio = math.clamp((x - base) / span, 0, 1)
        local raw = low + (high - low) * ratio
        local stepSize = (places == 0) and 1 or 10 ^ -(places or 1)
        current = math.floor(raw / stepSize + 0.5) * stepSize
        render(false)
        if callback then task.spawn(callback, current) end
    end

    local hit = press(line, 8, 18, colWidth - 16, 20)
    hit.Size = UDim2.new(1, -16, 0, 20)
    hit.ZIndex = 18
    on(hit.MouseEnter, function() move(knobScale, 0.15, {Scale = 1.4}) end)
    on(hit.MouseLeave, function() if not dragging then move(knobScale, 0.2, {Scale = 1}) end end)
    on(hit.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            move(knobScale, 0.12, {Scale = 1.6})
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
            if dragging then dragging = false move(knobScale, 0.2, {Scale = 1}) end
        end
    end)
    return {get = function() return current end}
end

-- choice
local openSheet, openSheetWidth, openSheetMark = nil, 0, nil
local sheetLayer = pane(shell, 0, 0, CW, CH, T.void, 1)
sheetLayer.Size = UDim2.fromScale(1, 1)
sheetLayer.ZIndex = 80
sheetLayer.Visible = false
local sheetBlock = press(sheetLayer, 0, 0, CW, CH)
sheetBlock.Size = UDim2.fromScale(1, 1)
sheetBlock.ZIndex = 80

local function closeSheet()
    if not openSheet then return end
    local sheet, width, mark = openSheet, openSheetWidth, openSheetMark
    openSheet, openSheetMark = nil, nil
    sheetLayer.Visible = false
    if mark then mark.Text = "▾" end
    local t = move(sheet, 0.14, {Size = UDim2.fromOffset(width, 0)})
    if t then t.Completed:Once(function() sheet:Destroy() end) else sheet:Destroy() end
end
on(sheetBlock.Activated, closeSheet)

local function addChoice(group, name, options, startIndex, callback)
    local line = newLine(group, 30)
    hoverLine(line)
    local hit = press(line, 0, 0, colWidth, 30)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 14, 0, math.floor(colWidth * 0.45), 30, 11.5, T.dim, "ui")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = write(line, options[startIndex or 1], 0, 0, colWidth - 26, 30, 10, T.ember, "mono", Enum.TextXAlignment.Right)
    value.ZIndex = 15
    value.TextTruncate = Enum.TextTruncate.AtEnd
    local mark = write(line, "▾", 0, 0, colWidth - 12, 30, 8, T.faint, "mono", Enum.TextXAlignment.Right)
    mark.ZIndex = 15

    local index = startIndex or 1
    on(hit.Activated, function()
        if openSheet then closeSheet() return end
        mark.Text = "▴"
        local scale = math.max(0.001, shellScale.Scale)
        local lineAbs, shellAbs = line.AbsolutePosition, shell.AbsolutePosition
        local localX = (lineAbs.X - shellAbs.X) / scale
        local localY = (lineAbs.Y - shellAbs.Y) / scale
        local width = line.AbsoluteSize.X / scale
        local full = math.min(#options, 6) * 26 + 8
        if localY + 32 + full > CH then localY = localY - full - 2 else localY = localY + 31 end

        local sheet = pane(sheetLayer, localX, localY, width, 0, T.raised)
        sheet.ZIndex = 85
        sheet.ClipsDescendants = true
        round(sheet, 5)
        ring(sheet, T.edge, 0.1)
        local list = make("ScrollingFrame", sheet, {
            Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.ember, ZIndex = 86,
        })
        make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
        for i, option in ipairs(options) do
            local item = press(list, 0, 0, width, 26)
            item.Size = UDim2.new(1, 0, 0, 26)
            item.BackgroundColor3 = T.ember
            item.BackgroundTransparency = (i == index) and 0.84 or 1
            item.LayoutOrder = i
            item.ZIndex = 86
            local bar = pane(item, 0, 0, 2, 26, T.ember, (i == index) and 0 or 1)
            bar.ZIndex = 87
            local itemText = write(item, option, 12, 0, width - 22, 26, 10,
                (i == index) and T.text or T.dim, "mono")
            itemText.ZIndex = 87
            on(item.MouseEnter, function()
                if i ~= index then move(item, 0.1, {BackgroundTransparency = 0.93}) end
                move(itemText, 0.1, {TextColor3 = T.text})
            end)
            on(item.MouseLeave, function()
                if i ~= index then
                    move(item, 0.14, {BackgroundTransparency = 1})
                    move(itemText, 0.14, {TextColor3 = T.dim})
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
        openSheet, openSheetWidth, openSheetMark = sheet, width, mark
        move(sheet, 0.2, {Size = UDim2.fromOffset(width, full)})
    end)
    return {get = function() return options[index] end}
end

-- field
local function addEntry(group, placeholder, callback)
    local line = newLine(group, 38)
    local wrap = pane(line, 14, 4, colWidth - 28, 28, T.raised, 0.4)
    wrap.Size = UDim2.new(1, -28, 0, 28)
    wrap.ZIndex = 15
    round(wrap, 4)
    local wrapRing = ring(wrap, T.hair, 0.1)
    local field = make("TextBox", wrap, {
        Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        PlaceholderText = placeholder, ClearTextOnFocus = false,
        TextSize = 10, TextColor3 = T.text, PlaceholderColor3 = T.faint,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16,
    })
    applyFont(field, "mono")
    on(field.Focused, function() move(wrapRing, 0.14, {Color = T.ember, Transparency = 0}) end)
    on(field.FocusLost, function()
        move(wrapRing, 0.18, {Color = T.hair, Transparency = 0.1})
        if callback then task.spawn(callback, field.Text) end
    end)
    return field
end

-- note
local function addNote(group, value)
    local line = newLine(group, 28)
    local label = make("TextLabel", line, {
        Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 1, 0),
        BackgroundTransparency = 1, Text = value, TextSize = 9.5,
        TextColor3 = T.faint, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 15,
    })
    applyFont(label, "mono")
    return label
end

-- action
local function addAction(group, name, callback)
    local line = newLine(group, 38)
    local b = press(line, 14, 4, colWidth - 28, 28)
    b.Size = UDim2.new(1, -28, 0, 28)
    b.BackgroundColor3 = T.ember
    b.BackgroundTransparency = 0.9
    b.ZIndex = 15
    round(b, 4)
    local bRing = ring(b, T.ember, 0.6)
    local t = write(b, spaced(string.upper(name)), 0, 0, colWidth - 28, 28, 8.5, T.ember, "mono", Enum.TextXAlignment.Center)
    t.Size = UDim2.fromScale(1, 1)
    t.ZIndex = 16
    on(b.MouseEnter, function()
        move(b, 0.14, {BackgroundTransparency = 0.72})
        move(bRing, 0.14, {Transparency = 0.15})
        move(t, 0.14, {TextColor3 = T.hot})
    end)
    on(b.MouseLeave, function()
        move(b, 0.18, {BackgroundTransparency = 0.9})
        move(bRing, 0.18, {Transparency = 0.6})
        move(t, 0.18, {TextColor3 = T.ember})
    end)
    on(b.Activated, function() if callback then task.spawn(callback) end end)
    return b
end

-- ---------------------------------------------------------------- pages
local combat = newPage("Combat")
do
    local a = newGroup(combat, 1, "auto weave")
    addSwitch(a, "Auto weave", true)
    addSwitch(a, "Floating action pill", true)
    addDial(a, "Pill scale", 0.5, 2, 1.15, "x", 2)
    addChoice(a, "Weave engine", {"hyper", "classic", "predictive", "feint lock"}, 1)
    addSwitch(a, "Adaptive range", true)
    addSwitch(a, "Hide menu in a fight", true)

    local b = newGroup(combat, 1, "exclusions")
    addSwitch(b, "Gang members", false)
    addSwitch(b, "Gang allies", false)
    addSwitch(b, "Friends", false)
    addSwitch(b, "Pause while typing", true)

    local c = newGroup(combat, 2, "heavy · m1 · grab")
    addSwitch(c, "Auto heavy", true)
    addChoice(c, "Heavy mode", {"combo hold", "instant", "on stun", "counter only"}, 1)
    addSwitch(c, "Auto M1 combo", true)
    addChoice(c, "Combo pattern", {"3x m1 > heavy", "4x m1 > grab", "m1 spam", "alternating"}, 1)
    addSwitch(c, "Auto grab", true)
    addSwitch(c, "Auto finisher", true)
    addDial(c, "Finisher range", 0, 40, 20, " st", 1)

    local d = newGroup(combat, 2, "target")
    addEntry(d, "username / display name")
    addNote(d, "blank = nearest player")
end

local movement = newPage("Movement")
do
    local a = newGroup(movement, 1, "speed")
    addSwitch(a, "Speed override", false)
    addDial(a, "Walk speed", 8, 60, 16, "", 0)
    addDial(a, "Jump power", 20, 200, 50, "", 0)
    addSwitch(a, "Smooth ramp", true)

    local b = newGroup(movement, 2, "behaviour")
    addChoice(b, "Profile", {"gentle", "balanced", "aggressive"}, 2)
    addSwitch(b, "Auto slide cancel", true)
    addSwitch(b, "Twist on landing", false)
    addNote(b, "gentler profiles read more like a person")
    addAction(b, "restore defaults")
end

local parkour = newPage("Parkour")
do
    local a = newGroup(parkour, 1, "rooftops")
    addSwitch(a, "Auto vault", true)
    addSwitch(a, "Ledge grab assist", true)
    addDial(a, "Grab reach", 0, 12, 5, " st", 1)
    addSwitch(a, "Auto wall run", false)
    addChoice(a, "Landing", {"roll", "absorb", "none"}, 1)

    local b = newGroup(parkour, 2, "routing")
    addSwitch(b, "Show route line", true)
    addChoice(b, "Route style", {"rooftop", "street", "mixed"}, 1)
    addDial(b, "Look ahead", 10, 200, 70, " st", 0)
    addSwitch(b, "Avoid crowds", true)
    addNote(b, "traces a path across the skyline and holds it")
end

local farming = newPage("Farming")
do
    local a = newGroup(farming, 1, "loop")
    addSwitch(a, "Enable loop", false)
    addChoice(a, "Priority", {"closest", "lowest health", "highest bounty", "random"}, 1)
    addDial(a, "Search radius", 10, 300, 120, " st", 0)
    addSwitch(a, "Return to safety", true)

    local b = newGroup(farming, 2, "payout")
    addSwitch(b, "Bank when full", true)
    addDial(b, "Bank at", 0, 100, 80, "%", 0)
    addEntry(b, "names to skip, comma separated")
    addAction(b, "run one cycle")
end

local visuals = newPage("Visuals")
do
    local a = newGroup(visuals, 1, "players")
    addSwitch(a, "Player ESP", true)
    addSwitch(a, "Outline", true)
    addSwitch(a, "Health bar", true)
    addSwitch(a, "Distance", false)
    addChoice(a, "Box style", {"corner", "full", "dotted"}, 1)
    addDial(a, "Opacity", 0, 100, 72, "%", 0)

    local b = newGroup(visuals, 2, "scene")
    addSwitch(b, "Chams", false)
    addSwitch(b, "Clear fog", true)
    addSwitch(b, "Full bright", false)
    addDial(b, "Brightness", 0, 5, 2, "", 1)
    addSwitch(b, "Hit markers", true)
end

local settings = newPage("Settings")
do
    local a = newGroup(settings, 1, "interface")
    addSwitch(a, "Animations", true, function(v) motion = v end)
    addSwitch(a, "Grain", true, function(v)
        grain = v
        for _, s in ipairs(specks) do s.object.Visible = v end
    end)
    addSwitch(a, "Edge glow", true, function(v) bleed.Visible = v end)
    addDial(a, "Window size", 70, 120, 100, "%", 0, function(v)
        shell.Size = UDim2.fromOffset(math.floor(CW * v / 100), math.floor(CH * v / 100))
    end)

    local b = newGroup(settings, 2, "session")
    addChoice(b, "Hide key", {"RightShift", "RightControl", "Insert", "F4"}, 1)
    addSwitch(b, "Remember last section", true)
    addNote(b, "your key is stored locally at " .. CONFIG.keyFile)
    addAction(b, "forget my key", function()
        if type(delfile) == "function" then pcall(delfile, CONFIG.keyFile) end
        move(keyDot, 0.2, {BackgroundColor3 = T.bad})
        move(keyLabel, 0.2, {TextColor3 = T.bad})
        keyLabel.Text = "key forgotten"
    end)
    addAction(b, "close hazel", function()
        move(shellScale, 0.24, {Scale = 0})
        task.delay(0.28, function() if gui.Parent then gui:Destroy() end end)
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
            card.Position = UDim2.fromOffset(0, 16)
            card.BackgroundTransparency = 1
            group.ring.Transparency = 1
            task.delay(0.035 * i, function()
                if token ~= revealToken or not card.Parent then return end
                glide(card, 0.38, {Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0})
                glide(group.ring, 0.38, {Transparency = 0.15})
            end)
        else
            card.Position = UDim2.fromOffset(0, 0)
            card.BackgroundTransparency = 0
            group.ring.Transparency = 0.15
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
        move(item.label, 0.18, {TextColor3 = active and T.text or T.dim})
        move(item.num, 0.18, {TextColor3 = active and T.ember or T.faint})
        move(item.tint, 0.18, {BackgroundTransparency = active and 0.97 or 1})
    end
    move(tick, 0.3, {Position = UDim2.fromOffset(22, navTop + (entry.index - 1) * navStep + 9)})
    if motion then
        pageTitle.Position = UDim2.fromOffset(RAIL + 18, 18)
        pageTitle.TextTransparency = 1
        pageNote.TextTransparency = 1
        glide(pageTitle, 0.34, {Position = UDim2.fromOffset(RAIL + 26, 18), TextTransparency = 0})
        glide(pageNote, 0.4, {TextTransparency = 0})
    end
    reveal(pages[name])
end

for name, item in pairs(nav) do
    on(item.button.Activated, function() choosePage(name) end)
    on(item.button.MouseEnter, function()
        if chosen ~= name then
            move(item.label, 0.12, {TextColor3 = T.text})
            move(item.tint, 0.12, {BackgroundTransparency = 0.985})
        end
    end)
    on(item.button.MouseLeave, function()
        if chosen ~= name then
            move(item.label, 0.16, {TextColor3 = T.dim})
            move(item.tint, 0.16, {BackgroundTransparency = 1})
        end
    end)
end

local wanted = initialPage
if not (wanted and pages[wanted]) then wanted = "Combat" end
choosePage(wanted)

-- ---------------------------------------------------------------- find
local findOpen = false
local function filter(query)
    local needle = string.lower(query or "")
    for _, page in pairs(pages) do
        for _, group in ipairs(page.groups) do
            group.card.Visible = needle == ""
                or string.find(string.lower(group.title), needle, 1, true) ~= nil
        end
    end
end
on(findChip.Activated, function()
    findOpen = not findOpen
    move(findWrap, 0.24, {Size = UDim2.fromOffset(CW - RAIL - 70, findOpen and 28 or 0)})
    move(stage, 0.24, {
        Position = UDim2.fromOffset(RAIL + 1, stageTop + (findOpen and 38 or 0)),
        Size = UDim2.fromOffset(CW - RAIL - 1, CH - stageTop - (findOpen and 38 or 0)),
    })
    if findOpen then
        task.delay(0.1, function() if findWrap.Parent then findField:CaptureFocus() end end)
    else
        findField.Text = ""
        filter("")
    end
end)
on(findField:GetPropertyChangedSignal("Text"), function() filter(findField.Text) end)

-- ---------------------------------------------------------------- accent
local accents = {T.ember, Color3.fromRGB(120, 196, 255), Color3.fromRGB(226, 120, 150), T.good}
local accentIndex = 1
on(tintChip.Activated, function()
    accentIndex = accentIndex % #accents + 1
    local colour = accents[accentIndex]
    T.ember = colour
    move(tick, 0.25, {BackgroundColor3 = colour})
    move(sigilDot, 0.25, {BackgroundColor3 = colour})
    move(sigilHalo, 0.25, {BackgroundColor3 = colour})
    glowTint(bleedGlow, colour)
end)

-- ---------------------------------------------------------------- window
local launcher = press(gui, 0, 0, 44, 44)
launcher.Position = UDim2.new(0, 22, 0.5, -22)
launcher.BackgroundColor3 = T.void
launcher.ZIndex = 5
launcher.Visible = false
round(launcher, 6)
ring(launcher, T.ember, 0.35)
local launcherDot = dot(launcher, 22, 22, 8, T.ember, 0, 6)
local launcherScale = make("UIScale", launcher, {Scale = 1})
on(launcher.MouseEnter, function() move(launcherScale, 0.14, {Scale = 1.1}) end)
on(launcher.MouseLeave, function() move(launcherScale, 0.18, {Scale = 1}) end)

local shown = true
local fit = 1
local function setShown(value)
    if shown == value then return end
    shown = value
    closeSheet()
    if value then
        shell.Visible = true
        launcher.Visible = false
        shellScale.Scale = fit * 0.96
        move(shellScale, 0.3, {Scale = fit})
        if pages[chosen] then reveal(pages[chosen]) end
    else
        move(shellScale, 0.2, {Scale = fit * 0.96})
        task.delay(motion and 0.21 or 0, function()
            if not shown and shell.Parent then
                shell.Visible = false
                launcher.Visible = true
                launcherScale.Scale = 0.6
                glide(launcherScale, 0.28, {Scale = 1}, Enum.EasingStyle.Back)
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

-- drag by the rail head
local dragging, dragFrom, dragOrigin = false, nil, nil
local grip = press(shell, 0, 0, RAIL, 64)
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
    fit = math.max(0.3, math.min(1, (v.X - 28) / CW, (v.Y - 28) / CH))
    shellScale.Scale = shown and fit or fit * 0.96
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
    if backlog < 1 / 30 then return end
    clock = clock + backlog
    local step = backlog
    backlog = 0

    if grain then
        for _, s in ipairs(specks) do
            s.y = s.y - s.rise * step
            if s.y < -4 then
                s.y = CH + 4
                s.x = rng:NextNumber(0, CW)
            end
            s.object.Position = UDim2.fromOffset(s.x + math.sin(clock * 0.6 + s.phase) * s.sway, s.y)
            s.object.BackgroundTransparency = 0.55 + 0.35 * math.sin(clock * 1.2 + s.phase)
        end
    end

    local breath = 0.5 + 0.5 * math.sin(clock * 1.6)
    shellRing.Transparency = 0.5 - 0.12 * breath
    sigilHalo.BackgroundTransparency = 0.88 - 0.06 * breath
    keyDot.BackgroundTransparency = 0.1 + 0.45 * breath
    if bleed.Visible then glowTo(bleedGlow, 0.75 + 0.25 * breath) end
end)

on(gui.Destroying, function()
    if cameraBond then cameraBond:Disconnect() end
    for _, c in ipairs(bonds) do c:Disconnect() end
end)

shellScale.Scale = fit * 0.94
glide(shellScale, 0.42, {Scale = fit})

return gui

end

-- ======================================================================
-- ======================================================================
-- PORTAL — a star map around a collapsing core
-- ======================================================================
-- ======================================================================

local function startPortal()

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

local PW, PH = 968, 604
local CX, CY = 470, 296

local ties = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(ties, c)
    return c
end

-- ---------------------------------------------------------------- shell
local veil = pane(portal, 0, 0, 0, 0, T.void, 1)
veil.Size = UDim2.fromScale(1, 1)
veil.ZIndex = 1

local sheet = make("Frame", veil, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = T.void,
    BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2,
})
round(sheet, 8)
local sheetScale = make("UIScale", sheet, {Scale = 1})
ring(sheet, T.hair, 0.3)

-- everything that pans and zooms lives in here
local space = pane(sheet, 0, 0, PW, PH, T.void, 1)
space.ZIndex = 3
local spaceScale = make("UIScale", space, {Scale = 1})

local sky = Random.new(777013)

-- ---------------------------------------------------------------- nebula
-- smoke banks: clumps of soft discs, grey, barely lit
local cloudPlans = {
    {x = 110, y = 300, w = 240, h = 360}, {x = 250, y = 560, w = 340, h = 140},
    {x = 840, y = 480, w = 300, h = 220}, {x = 650, y = 70, w = 280, h = 130},
    {x = 70, y = 70, w = 200, h = 140},
}
for _, plan in ipairs(cloudPlans) do
    for _ = 1, 6 do
        softGlow(space,
            plan.x + sky:NextNumber(-0.5, 0.5) * plan.w,
            plan.y + sky:NextNumber(-0.5, 0.5) * plan.h,
            sky:NextNumber(120, 250), Color3.fromRGB(104, 104, 116), 0.075, 5, 3)
    end
end

-- a frame with no size; whatever is centred on it moves with it
local function mover(parent, z)
    return make("Frame", parent, {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1, ZIndex = z or 1,
    })
end

-- ---------------------------------------------------------------- long arcs
-- huge, almost-flat orbits sweeping across the frame, each with a comet
local arcs = {}
local arcPlans = {
    {cx = 430, cy = 300, rx = 600, ry = 470, from = 0.55, sweep = 1.5, fade = 0.80},
    {cx = 520, cy = 280, rx = 470, ry = 390, from = 3.10, sweep = 1.3, fade = 0.85},
    {cx = 470, cy = 320, rx = 740, ry = 540, from = 1.90, sweep = 1.1, fade = 0.88},
}
local function arcPoint(plan, t)
    local a = plan.from + t * plan.sweep
    return plan.cx + math.cos(a) * plan.rx, plan.cy + math.sin(a) * plan.ry
end
for _, plan in ipairs(arcPlans) do
    local pieces = 40
    for i = 0, pieces - 1 do
        local ax, ay = arcPoint(plan, i / pieces)
        local bx, by = arcPoint(plan, (i + 1) / pieces)
        local tail = math.abs((i / pieces) - 0.5) * 2
        segment(space, ax, ay, bx, by, 1, T.bright, plan.fade + (1 - plan.fade) * 0.75 * tail, 4)
    end
    local head = mover(space, 6)
    local headDot = dot(head, 0, 0, 3, T.bright, 0, 6)
    local headGlow = softGlow(head, 0, 0, 24, T.bright, 0.22, 5, 5)
    local tailDots = {}
    for k = 1, 9 do
        tailDots[k] = dot(space, 0, 0, k < 4 and 2 or 1, T.bright, 1, 5)
    end
    table.insert(arcs, {plan = plan, head = head, headDot = headDot, headGlow = headGlow, tail = tailDots,
        t = sky:NextNumber(0, 1), speed = sky:NextNumber(0.012, 0.03)})
end

-- ---------------------------------------------------------------- star field
local twinklers = {}
local function star(x, y, size, transparency, z)
    local s = dot(space, x, y, size, T.bright, transparency, z or 7)
    if #twinklers < 320 then
        table.insert(twinklers, {object = s, base = transparency, phase = sky:NextNumber(0, 6.3)})
    end
    return s
end
local function glint(x, y, length, transparency)
    segment(space, x - length / 2, y, x + length / 2, y, 1, T.bright, transparency, 8)
    segment(space, x, y - length / 2, x, y + length / 2, 1, T.bright, transparency, 8)
end

-- loose background, with a faint web between near neighbours
local loose = {}
for _ = 1, 300 do
    local x = sky:NextInteger(-20, PW + 20)
    local y = sky:NextInteger(-20, PH + 20)
    local reach = math.sqrt((x - CX) ^ 2 + ((y - CY) * 1.5) ^ 2)
    local near = math.clamp(1 - reach / 560, 0, 1)
    star(x, y, sky:NextNumber() < 0.1 and 2 or 1, 0.86 - 0.36 * near)
    loose[#loose + 1] = {x = x, y = y}
end
for _ = 1, 80 do
    local a = loose[sky:NextInteger(1, #loose)]
    local best, bestD = nil, 1e9
    for _, b in ipairs(loose) do
        if b ~= a then
            local d = (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2
            if d < bestD then best, bestD = b, d end
        end
    end
    if best and bestD < 55 * 55 then
        segment(space, a.x, a.y, best.x, best.y, 1, T.bright, 0.95, 5)
    end
end

-- ---------------------------------------------------------------- clusters
local catalogue = {
    {name = CONFIG.game, nodes = 418, x = 712, y = 318, featured = true,
     headline = CONFIG.headline, blurb = CONFIG.blurb, players = 22, build = "just now"},
    {name = "Rift Runners", nodes = 264, x = 452, y = 156,
     headline = "Run the rooftops", blurb = "Momentum, vault chains and a clean route line.", players = 9, build = "2d ago"},
    {name = "Night Market", nodes = 96, x = 236, y = 196,
     headline = "Trade after dark", blurb = "Stall watch, price history and quiet alerts.", players = 14, build = "6h ago"},
    {name = "Driftline", nodes = 148, x = 238, y = 446,
     headline = "Hold the drift", blurb = "Line assist, throttle shaping and ghost laps.", players = 31, build = "1d ago"},
    {name = "Deep Harbour", nodes = 72, x = 584, y = 500,
     headline = "Stay above water", blurb = "Tide timers, salvage routes and shelter calls.", players = 6, build = "4d ago"},
    {name = "Paper Tower", nodes = 203, x = 790, y = 150,
     headline = "Climb forever", blurb = "Checkpoint memory, jump timing and skip paths.", players = 18, build = "9h ago"},
}

local clusters = {}
for index, entry in ipairs(catalogue) do
    local pack = {entry = entry, threads = {}}
    local seed = Random.new(1200 + index * 97)
    local spread = entry.featured and 80 or 62
    local count = entry.featured and 92 or 64

    pack.glow = softGlow(space, entry.x, entry.y, spread * 2.8, T.bright, 0.11, 8, 6)
    glowTo(pack.glow, 0)

    local points = {}
    for i = 1, count do
        -- three samples pulls the scatter toward the middle, like a real clump
        local ox = (seed:NextNumber() + seed:NextNumber() + seed:NextNumber() - 1.5) * spread
        local oy = (seed:NextNumber() + seed:NextNumber() + seed:NextNumber() - 1.5) * spread * 0.8
        local px, py = entry.x + ox, entry.y + oy
        local tight = 1 - math.clamp(math.sqrt(ox * ox + oy * oy) / spread, 0, 1)
        local size = (i <= 3) and 3 or ((seed:NextNumber() < 0.28) and 2 or 1)
        star(px, py, (i <= 3) and 2 or size, 0.78 - 0.66 * tight, 8)
        if i <= 3 then
            glint(px, py, 9, 0.72)
            softGlow(space, px, py, 12, T.bright, 0.3, 4, 7)
        end
        points[i] = {x = px, y = py}
    end

    -- each star reaches for its nearest neighbour, some for a second
    local seen = {}
    local function link(i, j, d)
        local key = math.min(i, j) * 1000 + math.max(i, j)
        if seen[key] then return end
        seen[key] = true
        local a, b = points[i], points[j]
        local fade = 0.82 + 0.13 * math.clamp(d / spread, 0, 1)
        table.insert(pack.threads, {object = segment(space, a.x, a.y, b.x, b.y, 1, T.bright, fade, 7), base = fade})
    end
    for i, a in ipairs(points) do
        local first, second, d1, d2 = nil, nil, 1e9, 1e9
        for j, b in ipairs(points) do
            if j ~= i then
                local d = (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2
                if d < d1 then second, d2 = first, d1 first, d1 = j, d
                elseif d < d2 then second, d2 = j, d end
            end
        end
        if first then link(i, first, math.sqrt(d1)) end
        if second and seed:NextNumber() < 0.4 then link(i, second, math.sqrt(d2)) end
    end

    -- label, set off above the clump the way a chart labels a region
    local labelY = entry.y - spread - 26
    local title = write(space, entry.name, entry.x - 90, labelY, 180, 14, 10.5, T.text, "semi",
        Enum.TextXAlignment.Center)
    title.ZIndex = 12
    local countLabel = write(space, entry.nodes .. " nodes", entry.x - 90, labelY + 13, 180, 12, 8, T.faint, "mono",
        Enum.TextXAlignment.Center)
    countLabel.ZIndex = 12
    local leader = segment(space, entry.x, labelY + 26, entry.x, entry.y - spread * 0.55, 1, T.edge, 0.6, 11)

    local hit = press(space, entry.x - 92, labelY, 184, (entry.y + spread) - labelY)
    hit.ZIndex = 14

    pack.title, pack.count, pack.leader, pack.hit = title, countLabel, leader, hit
    clusters[index] = pack
end

-- ---------------------------------------------------------------- the core
local disc = make("Frame", space, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CX, CY),
    Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1,
    Rotation = -6, ZIndex = 18,
})
local discScale = make("UIScale", disc, {Scale = 1})

-- heat bleeding off the disc
local outerGlow = softGlow(disc, 0, 0, 480, T.ember, 0.26, 14, 18)
local innerGlow = softGlow(disc, 0, 0, 220, Color3.fromRGB(255, 198, 132), 0.42, 10, 18)

-- arcs of an ellipse; the side turning toward us burns brighter
local ringParts = {}
local function ellipse(rx, ry, thick, colour, alpha, z, pieces, frontOnly)
    for i = 0, pieces - 1 do
        local a1 = (i / pieces) * math.pi * 2
        local a2 = ((i + 1) / pieces) * math.pi * 2
        local mid = (a1 + a2) / 2
        if not frontOnly or math.sin(mid) > 0 then
            local away = 0.5 + 0.5 * math.cos(mid)
            local a = alpha + (1 - alpha) * 0.42 * away
            local piece = segment(disc,
                math.cos(a1) * rx, math.sin(a1) * ry,
                math.cos(a2) * rx, math.sin(a2) * ry,
                thick, colour, a, z)
            table.insert(ringParts, {object = piece, base = a, phase = mid * 3 + rx})
        end
    end
end

-- the lensed light, wrapped round the shadow
local photon = {T.hot, T.hot, Color3.fromRGB(255, 206, 150), T.ember, T.ember,
    T.ember, T.emberD, T.emberD, T.emberD}
for i = 0, 8 do
    local rx = 44 + i * 5.4
    ellipse(rx, rx * 0.94, i < 2 and 2 or 1, photon[i + 1], 0.04 + i * 0.095, 19, 40, false)
end

-- the disc itself, nearly edge-on
local flat = {{120, 13, 0.32}, {152, 16, 0.52}, {192, 20, 0.7}}
for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.ember, f[3], 19, 44, false) end

-- the long anamorphic smear and hair
local function streak(w, h, colour, alpha, z, keys)
    local s = pane(disc, 0, 0, w, h, colour, alpha)
    s.AnchorPoint = Vector2.new(0.5, 0.5)
    s.Position = UDim2.fromOffset(0, 0)
    s.ZIndex = z
    make("UICorner", s, {CornerRadius = UDim.new(1, 0)})
    local seq = {}
    for i, k in ipairs(keys) do seq[i] = NumberSequenceKeypoint.new(k[1], k[2]) end
    make("UIGradient", s, {Transparency = NumberSequence.new(seq)})
    return s
end
local flareWide = streak(780, 26, T.ember, 0.55, 20, {{0, 1}, {0.3, 0.8}, {0.5, 0.45}, {0.7, 0.8}, {1, 1}})
local flareHair = streak(940, 1, T.bright, 0.35, 20, {{0, 1}, {0.25, 0.8}, {0.5, 0.2}, {0.75, 0.8}, {1, 1}})

-- the shadow
dot(disc, 0, 0, 80, T.void, 0, 21)

-- near side of the disc, crossing in front of the shadow
for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.ember, f[3], 22, 44, true) end
-- a hard bright lip right at the edge of the shadow
ellipse(41, 40, 1, T.hot, 0.3, 22, 40, false)

local flareSoft = streak(540, 9, T.hot, 0.35, 23, {{0, 1}, {0.28, 0.7}, {0.45, 0.05}, {0.62, 0.55}, {1, 1}})
local flareHot = streak(420, 2, T.bright, 0, 24, {{0, 1}, {0.3, 0.5}, {0.44, 0}, {0.56, 0.25}, {0.76, 0.75}, {1, 1}})
-- where the disc swings toward us it beams
local beam = softGlow(disc, -36, 0, 52, T.hot, 0.75, 7, 24)

-- embers thrown off the disc
local embers = {}
for i = 1, 44 do
    local e = dot(disc, 0, 0, sky:NextNumber() < 0.2 and 2 or 1, T.hot, 0.4, 23)
    embers[i] = {object = e, angle = sky:NextNumber(0, math.pi * 2), spin = sky:NextNumber(0.9, 1.9),
        rx = sky:NextNumber(62, 190), squash = sky:NextNumber(0.1, 0.16)}
end

-- brand seat, directly under the core
local seat = press(sheet, CX - 34, CY + 92, 68, 22)
seat.BackgroundColor3 = T.raised
seat.BackgroundTransparency = 0.3
seat.ZIndex = 30
round(seat, 11)
local seatRing = ring(seat, T.hair, 0.35)
local seatText = write(seat, CONFIG.brand, 0, 0, 68, 22, 10, T.dim, "semi", Enum.TextXAlignment.Center)
seatText.ZIndex = 31

-- ======================================================================
-- chrome
-- ======================================================================
local identName = write(sheet, CONFIG.brand, 22, 16, 180, 14, 11, T.text, "semi")
identName.ZIndex = 30
local identSub = write(sheet, string.lower(CONFIG.game) .. "  ·  60 fps", 22, 30, 240, 12, 8, T.faint, "mono")
identSub.ZIndex = 30

local backChip = press(sheet, 20, 14, 112, 24)
backChip.BackgroundColor3 = T.raised
backChip.BackgroundTransparency = 0.35
backChip.ZIndex = 31
backChip.Visible = false
round(backChip, 5)
local backRing = ring(backChip, T.hair, 0.3)
local backText = write(backChip, "← universe", 12, 0, 94, 24, 9.5, T.dim, "mono")
backText.ZIndex = 32

local function smallPill(label, x, w)
    local b = press(sheet, x, 16, w, 22)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.35
    b.ZIndex = 30
    round(b, 11)
    local r = ring(b, T.hair, 0.35)
    local t = write(b, label, 0, 0, w, 22, 9.5, T.dim, "ui", Enum.TextXAlignment.Center)
    t.ZIndex = 31
    on(b.MouseEnter, function()
        glide(b, 0.14, {BackgroundTransparency = 0.1})
        glide(t, 0.14, {TextColor3 = T.text})
        glide(r, 0.14, {Transparency = 0, Color = T.edge})
    end)
    on(b.MouseLeave, function()
        glide(b, 0.18, {BackgroundTransparency = 0.35})
        glide(t, 0.18, {TextColor3 = T.dim})
        glide(r, 0.18, {Transparency = 0.35, Color = T.hair})
    end)
    return b, t
end
local homePill = smallPill("Home", PW / 2 - 29, 58)
local pagesPill = smallPill("Pages", PW - 82, 62)

-- bottom tools
local toolRow = pane(sheet, PW / 2 - 62, PH - 44, 124, 26, T.void, 1)
toolRow.ZIndex = 30
local function tool(glyph, slot, action)
    local b = press(toolRow, slot * 32, 0, 26, 26)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.45
    b.ZIndex = 30
    round(b, 6)
    local r = ring(b, T.hair, 0.4)
    local t = write(b, glyph, 0, 0, 26, 26, 11, T.dim, "mono", Enum.TextXAlignment.Center)
    t.ZIndex = 31
    on(b.MouseEnter, function()
        glide(b, 0.13, {BackgroundTransparency = 0.15})
        glide(t, 0.13, {TextColor3 = T.text})
        glide(r, 0.13, {Transparency = 0})
    end)
    on(b.MouseLeave, function()
        glide(b, 0.17, {BackgroundTransparency = 0.45})
        glide(t, 0.17, {TextColor3 = T.dim})
        glide(r, 0.17, {Transparency = 0.4})
    end)
    on(b.Activated, function() if action then action() end end)
    return b
end

-- ======================================================================
-- detail: the still, and the panel
-- ======================================================================
local previewW, previewH = 392, 210
local previewX, previewY = 52, 318
local preview = make("CanvasGroup", sheet, {
    Position = UDim2.fromOffset(previewX, previewY), Size = UDim2.fromOffset(previewW, previewH),
    BackgroundColor3 = T.pit, BorderSizePixel = 0, GroupTransparency = 1,
    ZIndex = 34, Visible = false,
})
round(preview, 4)
local previewLayer, previewDrift = mountHero(preview, previewW + 40, previewH + 40, 35)
previewLayer.Position = UDim2.fromOffset(-20, -20)
local previewShade = pane(preview, 0, 0, previewW, previewH, T.void, 0.2)
previewShade.ZIndex = 48
make("UIGradient", previewShade, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.85),
        NumberSequenceKeypoint.new(1, 0.35),
    }),
})

-- plate metadata, like a render slate
local plateMeta = pane(sheet, previewX, previewY + previewH + 14, previewW, 12, T.void, 1)
plateMeta.ZIndex = 49
plateMeta.Visible = false
local plateLeft = write(plateMeta, spaced("PLATE 01") .. "    " .. string.lower(CONFIG.game), 0, 0, previewW, 12, 7.5, T.faint, "mono")
plateLeft.ZIndex = 49
local plateRight = write(plateMeta, "880 × 470", 0, 0, previewW, 12, 7.5, T.faint, "mono", Enum.TextXAlignment.Right)
plateRight.ZIndex = 49

local brackets = {}
local function bracket(x, y, ax, ay)
    local a = pane(sheet, x, y, 20, 1, T.ember, 0.2)
    a.AnchorPoint = Vector2.new(ax, ay)
    a.Position = UDim2.fromOffset(x, y)
    a.ZIndex = 49
    a.Visible = false
    local b = pane(sheet, x, y, 1, 20, T.ember, 0.2)
    b.AnchorPoint = Vector2.new(ax, ay)
    b.Position = UDim2.fromOffset(x, y)
    b.ZIndex = 49
    b.Visible = false
    table.insert(brackets, {a = a, b = b, x = x, y = y, ax = ax, ay = ay})
end
bracket(previewX - 8, previewY - 8, 0, 0)
bracket(previewX + previewW + 8, previewY - 8, 1, 0)
bracket(previewX - 8, previewY + previewH + 8, 0, 1)
bracket(previewX + previewW + 8, previewY + previewH + 8, 1, 1)

local panelW, panelH = 330, 440
local panelX, panelY = PW - panelW - 20, 82
local panel = pane(sheet, panelX, panelY, panelW, panelH, T.pit, 0.08)
panel.ZIndex = 40
panel.Visible = false
round(panel, 6)
local panelRing = ring(panel, T.hair, 0.12)
local PAD = 18
local inner = panelW - PAD * 2

local function panelRule(y)
    local r = pane(panel, PAD, y, inner, 1, T.hair)
    r.ZIndex = 41
    return r
end

write(panel, spaced("GAME"), PAD, 14, 120, 12, 8, T.faint, "mono").ZIndex = 41
local panelClose = press(panel, panelW - PAD - 18, 10, 18, 18)
panelClose.ZIndex = 42
local panelCloseMark = write(panelClose, "×", 0, 0, 18, 18, 12, T.faint, "mono", Enum.TextXAlignment.Center)
panelCloseMark.ZIndex = 43
on(panelClose.MouseEnter, function() glide(panelCloseMark, 0.12, {TextColor3 = T.text}) end)
on(panelClose.MouseLeave, function() glide(panelCloseMark, 0.16, {TextColor3 = T.faint}) end)
panelRule(34)

local panelEyebrow = write(panel, "", PAD, 44, inner - 70, 14, 8.5, T.ember, "mono")
panelEyebrow.ZIndex = 41
local livePip = dot(panel, panelW - PAD - 44, 51, 5, T.good, 0, 41)
local liveWord = write(panel, "LIVE", panelW - PAD - 36, 44, 40, 14, 8.5, T.good, "mono")
liveWord.ZIndex = 41

local panelTitle = write(panel, "", PAD, 62, inner, 26, 18, T.text, "semi")
panelTitle.ZIndex = 41
panelTitle.TextTruncate = Enum.TextTruncate.AtEnd
local panelStamp = write(panel, "", PAD, 86, inner, 14, 8.5, T.faint, "mono")
panelStamp.ZIndex = 41

panelRule(108)
local statY = 118
local statW = math.floor(inner / 3)
local function statBlock(slot, caption)
    local x = PAD + slot * statW
    write(panel, spaced(caption), x, statY, statW, 12, 7.5, T.faint, "mono").ZIndex = 41
    local v = write(panel, "—", x, statY + 14, statW, 16, 12, T.text, "mono")
    v.ZIndex = 41
    if slot > 0 then
        local d = pane(panel, x - 8, statY + 1, 1, 28, T.hair)
        d.ZIndex = 41
    end
    return v
end
local statPlayers = statBlock(0, "ONLINE")
local statNodes = statBlock(1, "NODES")
local statBuild = statBlock(2, "BUILD")

panelRule(162)
local panelBlurb = make("TextLabel", panel, {
    Position = UDim2.fromOffset(PAD, 172), Size = UDim2.fromOffset(inner, 46),
    BackgroundTransparency = 1, Text = "", TextSize = 10.5, TextColor3 = T.dim,
    TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 41,
})
applyFont(panelBlurb, "ui")

panelRule(226)
write(panel, spaced("CONFIGS"), PAD, 236, 140, 12, 8, T.faint, "mono").ZIndex = 41
local configCount = write(panel, "0", 0, 236, panelW - PAD, 12, 8, T.faint, "mono", Enum.TextXAlignment.Right)
configCount.ZIndex = 41
local emptyBox = pane(panel, PAD, 256, inner, 52, T.raised, 0.6)
emptyBox.ZIndex = 41
round(emptyBox, 5)
ring(emptyBox, T.hair, 0.4)
local emptyWord = write(emptyBox, "none saved", 0, 0, inner, 52, 9.5, T.faint, "mono", Enum.TextXAlignment.Center)
emptyWord.ZIndex = 42

panelRule(326)

-- run
local runY = 340
local run = press(panel, PAD, runY, inner, 40)
run.BackgroundColor3 = T.ember
run.ZIndex = 41
run.ClipsDescendants = true
round(run, 5)
local runScale = make("UIScale", run, {Scale = 1})
local runSheen = pane(run, -70, -12, 34, 64, T.bright, 0.76)
runSheen.Rotation = 14
runSheen.ZIndex = 41
local runText = write(run, spaced("RUN HAZEL"), 0, 0, inner, 40, 9.5,
    Color3.fromRGB(30, 18, 6), "monoMid", Enum.TextXAlignment.Center)
runText.ZIndex = 43
local runGlow = pane(panel, PAD - 8, runY - 6, inner + 16, 52, T.ember, 0.86)
runGlow.ZIndex = 40
round(runGlow, 10)
on(run.MouseEnter, function()
    glide(runScale, 0.14, {Scale = 1.015})
    glide(runGlow, 0.14, {BackgroundTransparency = 0.7})
end)
on(run.MouseLeave, function()
    glide(runScale, 0.18, {Scale = 1})
    glide(runGlow, 0.18, {BackgroundTransparency = 0.86})
end)

local function ghost(x, w, label, action)
    local b = press(panel, x, runY + 48, w, 32)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.45
    b.ZIndex = 41
    round(b, 5)
    local r = ring(b, T.hair, 0.3)
    local t = write(b, spaced(label), 0, 0, w, 32, 8, T.dim, "mono", Enum.TextXAlignment.Center)
    t.ZIndex = 42
    on(b.MouseEnter, function()
        glide(b, 0.14, {BackgroundTransparency = 0.2})
        glide(r, 0.14, {Transparency = 0, Color = T.edge})
        glide(t, 0.14, {TextColor3 = T.text})
    end)
    on(b.MouseLeave, function()
        glide(b, 0.18, {BackgroundTransparency = 0.45})
        glide(r, 0.18, {Transparency = 0.3, Color = T.hair})
        glide(t, 0.18, {TextColor3 = T.dim})
    end)
    on(b.Activated, function() if action then action(t) end end)
    return b, t
end
local halfW = math.floor((inner - 8) / 2)
ghost(PAD, halfW, "COPY LOADER", function(t)
    Key.copy(CONFIG.loaderText)
    t.Text = spaced("COPIED")
    task.delay(1.2, function() if t.Parent then t.Text = spaced("COPY LOADER") end end)
end)
ghost(PAD + halfW + 8, halfW, "DISCORD", function(t)
    Key.copy(CONFIG.discordUrl)
    t.Text = spaced("COPIED")
    task.delay(1.2, function() if t.Parent then t.Text = spaced("DISCORD") end end)
end)

-- loading strip, takes the run button's place
local strip = pane(panel, PAD, runY, inner, 40, T.raised, 0.25)
strip.ZIndex = 45
strip.Visible = false
strip.ClipsDescendants = true
round(strip, 5)
ring(strip, T.ember, 0.4)
local stripWord = write(strip, "checking cache", 14, 6, inner - 70, 14, 9.5, T.text, "mono")
stripWord.ZIndex = 46
local stripPct = write(strip, "0%", 0, 6, inner - 14, 14, 9.5, T.ember, "monoMid", Enum.TextXAlignment.Right)
stripPct.ZIndex = 46
local stripTrack = pane(strip, 14, 27, inner - 28, 2, T.hair)
stripTrack.ZIndex = 46
local stripFill = pane(stripTrack, 0, 0, 0, 2, T.ember)
stripFill.Size = UDim2.new(0, 0, 1, 0)
stripFill.ZIndex = 47
local stripBead = dot(stripTrack, 0, 1, 7, T.hot, 0.05, 48)

-- ======================================================================
-- selection
-- ======================================================================
local selected = nil
local zoom = 1
local labelsOn = true
local launching = false
local leaving = false

local function spaceTo(scale, px, py, tx, ty, duration)
    glide(spaceScale, duration or 0.8, {Scale = scale})
    glide(space, duration or 0.8, {
        Position = UDim2.fromOffset(tx - px * scale, ty - py * scale),
    })
end

local function closeDetail()
    if not selected then return end
    local pack = clusters[selected]
    selected = nil
    glide(panel, 0.3, {Position = UDim2.fromOffset(panelX + 26, panelY), BackgroundTransparency = 1})
    glide(panelRing, 0.3, {Transparency = 1})
    glide(preview, 0.3, {GroupTransparency = 1})
    glide(plateLeft, 0.25, {TextTransparency = 1})
    glide(plateRight, 0.25, {TextTransparency = 1})
    for _, b in ipairs(brackets) do
        glide(b.a, 0.25, {BackgroundTransparency = 1})
        glide(b.b, 0.25, {BackgroundTransparency = 1})
    end
    glowTo(pack.glow, 0, 0.4)
    glide(pack.title, 0.3, {TextColor3 = T.text})
    for _, other in ipairs(clusters) do
        glide(other.title, 0.4, {TextTransparency = labelsOn and 0 or 1})
        glide(other.count, 0.4, {TextTransparency = labelsOn and 0 or 1})
    end
    seat.Visible = true
    glide(seat, 0.4, {BackgroundTransparency = 0.3})
    glide(seatText, 0.4, {TextTransparency = 0})
    glide(seatRing, 0.4, {Transparency = 0.35})
    glide(backChip, 0.25, {BackgroundTransparency = 1})
    glide(backText, 0.25, {TextTransparency = 1})
    glide(identName, 0.35, {TextTransparency = 0})
    glide(identSub, 0.35, {TextTransparency = 0})
    spaceTo(1, 0, 0, 0, 0, 0.9)
    task.delay(0.32, function()
        if selected then return end
        panel.Visible = false
        preview.Visible = false
        plateMeta.Visible = false
        backChip.Visible = false
        for _, b in ipairs(brackets) do b.a.Visible = false b.b.Visible = false end
    end)
end

local function openDetail(index)
    if selected == index then return end
    local pack = clusters[index]
    local entry = pack.entry
    if selected then
        local old = clusters[selected]
        glowTo(old.glow, 0, 0.4)
        glide(old.title, 0.3, {TextColor3 = T.text})
    end
    selected = index
    zoom = 1.26

    panelEyebrow.Text = string.lower(entry.name)
    panelTitle.Text = entry.headline
    panelStamp.Text = "updated " .. entry.build
    panelBlurb.Text = entry.blurb
    statPlayers.Text = tostring(entry.players)
    statNodes.Text = tostring(entry.nodes)
    statBuild.Text = entry.build
    runText.Text = spaced(entry.featured and "RUN HAZEL" or "NOT INSTALLED")
    run.BackgroundTransparency = entry.featured and 0 or 0.72
    runGlow.Visible = entry.featured

    -- fly the clump up to the left
    spaceTo(1.26, entry.x, entry.y, 320, 178, 0.9)
    glowTo(pack.glow, 1, 0.6)
    glide(pack.title, 0.3, {TextColor3 = T.ember, TextTransparency = 0})
    glide(pack.count, 0.3, {TextTransparency = 0})
    for i, other in ipairs(clusters) do
        if i ~= index then
            glide(other.title, 0.4, {TextTransparency = labelsOn and 0.72 or 1, TextColor3 = T.text})
            glide(other.count, 0.4, {TextTransparency = labelsOn and 0.8 or 1})
        end
    end
    glide(seat, 0.25, {BackgroundTransparency = 1})
    glide(seatText, 0.25, {TextTransparency = 1})
    glide(seatRing, 0.25, {Transparency = 1})
    task.delay(0.26, function() if selected then seat.Visible = false end end)

    identName.TextTransparency = 0
    glide(identName, 0.25, {TextTransparency = 1})
    glide(identSub, 0.25, {TextTransparency = 1})
    backChip.Visible = true
    backChip.BackgroundTransparency = 1
    backText.TextTransparency = 1
    glide(backChip, 0.35, {BackgroundTransparency = 0.35})
    glide(backText, 0.35, {TextTransparency = 0})

    -- panel in from the right
    panel.Visible = true
    panel.Position = UDim2.fromOffset(panelX + 26, panelY)
    panel.BackgroundTransparency = 1
    panelRing.Transparency = 1
    glide(panel, 0.5, {Position = UDim2.fromOffset(panelX, panelY), BackgroundTransparency = 0.08})
    glide(panelRing, 0.5, {Transparency = 0.12})

    -- the still, with its brackets opening outward
    preview.Visible = true
    preview.Position = UDim2.fromOffset(previewX, previewY + 14)
    glide(preview, 0.7, {GroupTransparency = 0, Position = UDim2.fromOffset(previewX, previewY)})
    plateMeta.Visible = true
    plateLeft.TextTransparency = 1
    plateRight.TextTransparency = 1
    task.delay(0.3, function()
        glide(plateLeft, 0.5, {TextTransparency = 0})
        glide(plateRight, 0.5, {TextTransparency = 0})
    end)
    for i, b in ipairs(brackets) do
        b.a.Visible = true
        b.b.Visible = true
        local ox = (b.ax == 0) and -16 or 16
        local oy = (b.ay == 0) and -16 or 16
        b.a.Position = UDim2.fromOffset(b.x + ox, b.y + oy)
        b.b.Position = UDim2.fromOffset(b.x + ox, b.y + oy)
        b.a.BackgroundTransparency = 1
        b.b.BackgroundTransparency = 1
        task.delay(0.05 * i, function()
            glide(b.a, 0.5, {Position = UDim2.fromOffset(b.x, b.y), BackgroundTransparency = 0.2})
            glide(b.b, 0.5, {Position = UDim2.fromOffset(b.x, b.y), BackgroundTransparency = 0.2})
        end)
    end
end

for index, pack in ipairs(clusters) do
    on(pack.hit.Activated, function() openDetail(index) end)
    on(pack.hit.MouseEnter, function()
        if selected == index then return end
        glide(pack.title, 0.14, {TextColor3 = T.ember})
        glowTo(pack.glow, 0.5, 0.25)
        glide(pack.leader, 0.14, {BackgroundTransparency = 0.25})
        for _, thread in ipairs(pack.threads) do
            glide(thread.object, 0.2, {BackgroundTransparency = thread.base - 0.22})
        end
    end)
    on(pack.hit.MouseLeave, function()
        if selected == index then return end
        glide(pack.title, 0.18, {TextColor3 = T.text})
        glowTo(pack.glow, 0, 0.3)
        glide(pack.leader, 0.18, {BackgroundTransparency = 0.6})
        for _, thread in ipairs(pack.threads) do
            glide(thread.object, 0.25, {BackgroundTransparency = thread.base})
        end
    end)
end
on(panelClose.Activated, closeDetail)
on(backChip.Activated, closeDetail)
on(homePill.Activated, closeDetail)
on(pagesPill.Activated, function() openDetail(1) end)
on(seat.Activated, function() openDetail(1) end)
on(seat.MouseEnter, function()
    glide(seat, 0.14, {BackgroundTransparency = 0.05})
    glide(seatText, 0.14, {TextColor3 = T.text})
    glide(seatRing, 0.14, {Transparency = 0, Color = T.ember})
end)
on(seat.MouseLeave, function()
    glide(seat, 0.18, {BackgroundTransparency = 0.3})
    glide(seatText, 0.18, {TextColor3 = T.dim})
    glide(seatRing, 0.18, {Transparency = 0.35, Color = T.hair})
end)

-- tools
local function applyZoom(value)
    zoom = math.clamp(value, 0.7, 2.2)
    if selected then
        local entry = clusters[selected].entry
        spaceTo(zoom, entry.x, entry.y, 320, 178, 0.4)
    else
        spaceTo(zoom, CX, CY, CX, CY, 0.4)
    end
end
tool("−", 0, function() applyZoom(zoom - 0.2) end)
tool("+", 1, function() applyZoom(zoom + 0.2) end)
tool("↺", 2, function() zoom = 1 closeDetail() spaceTo(1, 0, 0, 0, 0, 0.7) end)
tool("Aa", 3, function()
    labelsOn = not labelsOn
    for _, pack in ipairs(clusters) do
        glide(pack.title, 0.25, {TextTransparency = labelsOn and 0 or 1})
        glide(pack.count, 0.25, {TextTransparency = labelsOn and 0 or 1})
        glide(pack.leader, 0.25, {BackgroundTransparency = labelsOn and 0.6 or 1})
    end
end)

-- ======================================================================
-- key gate
-- ======================================================================
local gate = pane(sheet, 0, 0, PW, PH, T.void, 0.42)
gate.ZIndex = 60
make("UIGradient", gate, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.6),
        NumberSequenceKeypoint.new(0.45, 0.45),
        NumberSequenceKeypoint.new(1, 0.1),
    }),
})

local gateBlock = press(gate, 0, 0, PW, PH)
gateBlock.ZIndex = 60
local FY = 444

local gateWord = write(gate, spaced(string.upper(CONFIG.brand)), 0, 382, PW, 24, 16, T.text, "monoMid",
    Enum.TextXAlignment.Center)
gateWord.ZIndex = 61
local gateRule = pane(gate, PW / 2 - 60, 412, 120, 1, T.hair)
gateRule.ZIndex = 61
local gateLabel = write(gate, spaced("ACCESS KEY"), 0, 424, PW, 14, 8, T.faint, "mono",
    Enum.TextXAlignment.Center)
gateLabel.ZIndex = 61

local fieldW = 360
local fieldWrap = pane(gate, PW / 2 - fieldW / 2, FY, fieldW, 40, T.pit, 0.2)
fieldWrap.ZIndex = 61
round(fieldWrap, 5)
local fieldRing = ring(fieldWrap, T.hair, 0.1)
local fieldGlow = pane(gate, PW / 2 - fieldW / 2 - 6, FY - 6, fieldW + 12, 52, T.ember, 1)
fieldGlow.ZIndex = 60
round(fieldGlow, 9)
local keyField = make("TextBox", fieldWrap, {
    Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "HAZEL-XXXX-XXXX", ClearTextOnFocus = false,
    TextSize = 13, TextColor3 = T.text, PlaceholderColor3 = T.faint,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 62,
})
applyFont(keyField, "monoMid")

local btnW = 175
local getKeyBtn = press(gate, PW / 2 - fieldW / 2, FY + 50, btnW, 34)
getKeyBtn.BackgroundColor3 = T.raised
getKeyBtn.BackgroundTransparency = 0.4
getKeyBtn.ZIndex = 61
round(getKeyBtn, 5)
local getKeyRing = ring(getKeyBtn, T.hair, 0.25)
local getKeyText = write(getKeyBtn, spaced("GET KEY"), 0, 0, btnW, 34, 8.5, T.dim, "mono", Enum.TextXAlignment.Center)
getKeyText.ZIndex = 62
on(getKeyBtn.MouseEnter, function()
    glide(getKeyBtn, 0.14, {BackgroundTransparency = 0.15})
    glide(getKeyRing, 0.14, {Transparency = 0, Color = T.edge})
    glide(getKeyText, 0.14, {TextColor3 = T.text})
end)
on(getKeyBtn.MouseLeave, function()
    glide(getKeyBtn, 0.18, {BackgroundTransparency = 0.4})
    glide(getKeyRing, 0.18, {Transparency = 0.25, Color = T.hair})
    glide(getKeyText, 0.18, {TextColor3 = T.dim})
end)

local unlockBtn = press(gate, PW / 2 + fieldW / 2 - btnW, FY + 50, btnW, 34)
unlockBtn.BackgroundColor3 = T.ember
unlockBtn.ZIndex = 61
unlockBtn.ClipsDescendants = true
round(unlockBtn, 5)
local unlockScale = make("UIScale", unlockBtn, {Scale = 1})
local unlockSheen = pane(unlockBtn, -60, -10, 28, 54, T.bright, 0.78)
unlockSheen.Rotation = 14
unlockSheen.ZIndex = 61
local unlockText = write(unlockBtn, spaced("UNLOCK"), 0, 0, btnW, 34, 8.5,
    Color3.fromRGB(30, 18, 6), "monoMid", Enum.TextXAlignment.Center)
unlockText.ZIndex = 63
on(unlockBtn.MouseEnter, function() glide(unlockScale, 0.14, {Scale = 1.025}) end)
on(unlockBtn.MouseLeave, function() glide(unlockScale, 0.18, {Scale = 1}) end)

-- eight dots, turning while the key is checked
local spinner = make("Frame", unlockBtn, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(btnW / 2, 17),
    Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, ZIndex = 62, Visible = false,
})
local spinnerDots = {}
for i = 1, 8 do
    local angle = (i - 1) / 8 * math.pi * 2
    spinnerDots[i] = dot(spinner, 12 + math.cos(angle) * 8, 12 + math.sin(angle) * 8, 3,
        Color3.fromRGB(30, 18, 6), 0.5, 64)
end

local gateStatus = write(gate, "", 0, FY + 96, PW, 16, 9, T.faint, "mono", Enum.TextXAlignment.Center)
gateStatus.ZIndex = 61
local gateFoot = write(gate, "keys rotate daily", 0, FY + 126, PW, 14, 8, T.faint, "mono", Enum.TextXAlignment.Center)
gateFoot.ZIndex = 61

-- ======================================================================
-- gate behaviour
-- ======================================================================
local unlocked = false
local checking = false

local function setStatus(body, colour)
    gateStatus.Text = body
    gateStatus.TextColor3 = colour or T.faint
    gateStatus.TextTransparency = 1
    glide(gateStatus, 0.22, {TextTransparency = 0})
end

local function nudge()
    for i, offset in ipairs({-9, 7, -5, 3, 0}) do
        task.delay(0.05 * (i - 1), function()
            if not fieldWrap.Parent then return end
            glide(fieldWrap, 0.05,
                {Position = UDim2.fromOffset(PW / 2 - fieldW / 2 + offset, FY)}, Enum.EasingStyle.Sine)
        end)
    end
end

local function unlock(message)
    if unlocked then return end
    unlocked = true
    spinner.Visible = false
    setStatus(message or "key accepted", T.good)
    glide(fieldRing, 0.25, {Color = T.good, Transparency = 0})

    -- a shock ring pushes out from the core
    local shock = dot(sheet, CX, CY, 180, T.void, 1, 59)
    local shockRing = ring(shock, T.good, 0.2, 1)
    glide(shock, 0.9, {Size = UDim2.fromOffset(900, 900)})
    glide(shockRing, 0.9, {Transparency = 1})
    task.delay(0.95, function() if shock.Parent then shock:Destroy() end end)

    glide(discScale, 0.5, {Scale = 1.1})
    task.delay(0.5, function() glide(discScale, 1.2, {Scale = 1}) end)

    task.delay(0.3, function()
        if not gate.Parent then return end
        for _, item in ipairs({gateWord, gateLabel, gateStatus, gateFoot, getKeyText, unlockText, keyField}) do
            glide(item, 0.35, {TextTransparency = 1})
        end
        for _, item in ipairs({fieldWrap, getKeyBtn, unlockBtn, gateRule, fieldGlow}) do
            glide(item, 0.35, {BackgroundTransparency = 1})
        end
        glide(fieldRing, 0.3, {Transparency = 1})
        glide(getKeyRing, 0.3, {Transparency = 1})
        glide(gate, 0.6, {BackgroundTransparency = 1})
        task.delay(0.65, function() if gate.Parent then gate:Destroy() end end)

        -- the map comes online, from the core outward
        for _, pack in ipairs(clusters) do
            local entry = pack.entry
            local reach = math.sqrt((entry.x - CX) ^ 2 + (entry.y - CY) ^ 2)
            task.delay(reach / 1100, function()
                if not pack.title.Parent then return end
                glide(pack.title, 0.6, {TextTransparency = 0})
                glide(pack.count, 0.7, {TextTransparency = 0})
                glide(pack.leader, 0.7, {BackgroundTransparency = 0.6})
                glowTo(pack.glow, 0.6, 0.25)
                task.delay(0.3, function() if clusters[selected] ~= pack then glowTo(pack.glow, 0, 0.8) end end)
            end)
        end

        -- chrome arrives
        for i, item in ipairs({identName, identSub}) do
            item.TextTransparency = 1
            task.delay(0.05 * i, function() glide(item, 0.5, {TextTransparency = 0}) end)
        end
        toolRow.Position = UDim2.fromOffset(PW / 2 - 62, PH - 30)
        glide(toolRow, 0.6, {Position = UDim2.fromOffset(PW / 2 - 62, PH - 44)})
        for i, item in ipairs({homePill, pagesPill, seat, toolRow}) do
            item.Visible = true
            if item ~= toolRow then
                item.BackgroundTransparency = 1
                task.delay(0.06 * i, function()
                    glide(item, 0.45, {BackgroundTransparency = item == seat and 0.3 or 0.35})
                end)
            end
        end
    end)
end

local function attempt(value, quiet)
    if checking or unlocked then return end
    checking = true
    spinner.Visible = true
    glide(unlockText, 0.15, {TextTransparency = 1})
    setStatus("checking", T.dim)
    task.spawn(function()
        task.wait(0.5)
        local ok, message = Key.check(value)
        checking = false
        spinner.Visible = false
        if ok then
            Key.remember(value)
            unlock(message)
        else
            glide(unlockText, 0.2, {TextTransparency = 0})
            glide(fieldRing, 0.18, {Color = T.bad, Transparency = 0})
            setStatus(message, T.bad)
            if not quiet then nudge() end
            task.delay(1.5, function()
                if unlocked or not fieldWrap.Parent then return end
                glide(fieldRing, 0.4, {Color = T.hair, Transparency = 0.1})
            end)
        end
    end)
end

on(unlockBtn.Activated, function() attempt(keyField.Text) end)
on(keyField.Focused, function()
    glide(fieldRing, 0.14, {Color = T.ember, Transparency = 0})
    glide(fieldGlow, 0.25, {BackgroundTransparency = 0.9})
end)
on(keyField.FocusLost, function(enterPressed)
    glide(fieldRing, 0.18, {Color = T.hair, Transparency = 0.1})
    glide(fieldGlow, 0.25, {BackgroundTransparency = 1})
    if enterPressed then attempt(keyField.Text) end
end)
on(getKeyBtn.Activated, function()
    if CONFIG.getKeyUrl ~= "" then
        local copied = Key.copy(CONFIG.getKeyUrl)
        setStatus(copied and "link copied — paste your key below" or CONFIG.getKeyUrl, T.ember)
    else
        local today = Key.today()
        keyField.Text = today
        Key.copy(today)
        setStatus("today's key filled in — press unlock", T.ember)
    end
    getKeyText.Text = spaced("DONE")
    task.delay(1.4, function() if getKeyText.Parent then getKeyText.Text = spaced("GET KEY") end end)
end)

-- ======================================================================
-- run and handoff
-- ======================================================================
local function handOff()
    if leaving then return end
    leaving = true
    glide(spaceScale, 0.9, {Scale = 2.6})
    glide(space, 0.9, {Position = UDim2.fromOffset(CX - CX * 2.6, CY - CY * 2.6)})
    glide(discScale, 0.9, {Scale = 2.6})
    glide(panel, 0.4, {Position = UDim2.fromOffset(panelX + 40, panelY)})
    glide(preview, 0.4, {GroupTransparency = 1})
    local blackout = pane(sheet, 0, 0, PW, PH, T.void, 1)
    blackout.ZIndex = 200
    glide(blackout, 0.5, {BackgroundTransparency = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    task.delay(0.5, function()
        glide(sheet, 0.25, {BackgroundTransparency = 1})
        glide(blackout, 0.25, {BackgroundTransparency = 1})
        glide(veil, 0.25, {BackgroundTransparency = 1})
    end)
    task.delay(0.55, function()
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
    {0.14, "checking cache"},
    {0.40, "fetching modules"},
    {0.68, "fetching modules"},
    {0.89, "verifying"},
    {1.00, "starting"},
}

on(run.Activated, function()
    if launching or not unlocked or not selected then return end
    if not clusters[selected].entry.featured then
        glide(runText, 0.1, {TextTransparency = 0.4})
        task.delay(0.12, function() glide(runText, 0.2, {TextTransparency = 0}) end)
        return
    end
    launching = true
    strip.Visible = true
    strip.BackgroundTransparency = 1
    glide(strip, 0.25, {BackgroundTransparency = 0.25})
    glide(run, 0.25, {BackgroundTransparency = 1})
    glide(runText, 0.2, {TextTransparency = 1})
    glide(runGlow, 0.25, {BackgroundTransparency = 1})
    stripFill.Size = UDim2.new(0, 0, 1, 0)
    stripPct.Text = "0%"

    task.spawn(function()
        local shown = 0
        for _, step in ipairs(loadSteps) do
            if not portal.Parent then return end
            stripWord.Text = step[2]
            glide(stripFill, 0.4, {Size = UDim2.new(step[1], 0, 1, 0)})
            local target = math.floor(step[1] * 100)
            while shown < target do
                shown = math.min(target, shown + math.max(1, math.floor((target - shown) / 6)))
                stripPct.Text = shown .. "%"
                task.wait(0.028)
            end
            task.wait(0.15)
        end
        task.wait(0.2)
        handOff()
    end)
end)

-- ======================================================================
-- drag and fit
-- ======================================================================
local dragging, dragFrom, dragOrigin = false, nil, nil
local dragStrip = press(sheet, 140, 0, PW - 400, 52)
dragStrip.ZIndex = 20
on(dragStrip.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragFrom = input.Position
        dragOrigin = sheet.Position
    end
end)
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

local portalFit = 1
local portalCamera
local function portalResize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    portalFit = math.max(0.3, math.min(1, (v.X - 24) / PW, (v.Y - 24) / PH))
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
-- the sky turns
-- ======================================================================
local beat, spare = 0, 0
local twinkleHead = 1
local shimmerHead = 1

on(RunService.RenderStepped, function(dt)
    if leaving or not sheet.Parent then return end
    spare = spare + dt
    if spare < 1 / 32 then return end
    beat = beat + spare
    spare = 0

    -- the heat breathes; the hot line flickers like it is being fed
    local pulse = 0.5 + 0.5 * math.sin(beat * 1.5)
    local flicker = 0.5 + 0.5 * math.sin(beat * 7.3 + math.sin(beat * 2.1) * 2)
    flareHot.BackgroundTransparency = 0.12 * flicker
    flareSoft.BackgroundTransparency = 0.3 + 0.12 * pulse
    flareWide.BackgroundTransparency = 0.52 + 0.08 * pulse
    flareHair.BackgroundTransparency = 0.3 + 0.15 * flicker
    flareHot.Size = UDim2.fromOffset(410 + 30 * pulse, 2)
    glowTo(innerGlow, 0.86 + 0.14 * pulse)
    glowTo(outerGlow, 0.9 + 0.1 * pulse)
    glowTo(beam, 0.75 + 0.25 * flicker)

    -- turbulence: a slice of the rings flares each tick
    for _ = 1, 28 do
        local part = ringParts[shimmerHead]
        if part then
            part.object.BackgroundTransparency =
                math.clamp(part.base - 0.14 * math.sin(beat * 2.6 + part.phase * 0.7), 0, 1)
        end
        shimmerHead = shimmerHead % math.max(1, #ringParts) + 1
    end

    -- embers ride the disc
    for _, e in ipairs(embers) do
        e.angle = e.angle + e.spin * 0.016
        e.object.Position = UDim2.fromOffset(
            math.cos(e.angle) * e.rx,
            math.sin(e.angle) * e.rx * e.squash)
        e.object.BackgroundTransparency = 0.25 + 0.55 * math.abs(math.sin(e.angle))
    end

    -- comets travelling the long arcs, tails dragging behind
    for _, arc in ipairs(arcs) do
        arc.t = (arc.t + arc.speed * 0.5) % 1
        local x, y = arcPoint(arc.plan, arc.t)
        arc.head.Position = UDim2.fromOffset(x, y)
        local edgeFade = math.sin(arc.t * math.pi)
        arc.headDot.BackgroundTransparency = 1 - edgeFade
        glowTo(arc.headGlow, edgeFade)
        for k, d in ipairs(arc.tail) do
            local back = arc.t - k * 0.0045
            local tx, ty = arcPoint(arc.plan, back)
            d.Position = UDim2.fromOffset(tx, ty)
            d.BackgroundTransparency = 1 - edgeFade * (0.75 - k * 0.075)
        end
    end

    -- a slice of the sky twinkles each tick
    for _ = 1, 22 do
        local s = twinklers[twinkleHead]
        if s then
            s.object.BackgroundTransparency =
                math.clamp(s.base + 0.22 * math.sin(beat * 1.8 + s.phase), 0, 1)
        end
        twinkleHead = twinkleHead % math.max(1, #twinklers) + 1
    end

    if not unlocked then
        unlockSheen.Position = UDim2.fromOffset(-60 + ((beat * 150) % (btnW + 130)), -10)
        gateWord.TextTransparency = 0.04 * pulse
        if spinner.Visible then
            for i, d in ipairs(spinnerDots) do
                d.BackgroundTransparency = 0.12 + 0.76 * ((beat * 3 + i / 8) % 1)
            end
        end
    else
        livePip.BackgroundTransparency = 0.1 + 0.45 * pulse
        if selected and not launching then
            runSheen.Position = UDim2.fromOffset(-70 + ((beat * 150) % (inner + 160)), -12)
            previewDrift.Scale = 1.04 + 0.015 * math.sin(beat * 0.3)
            previewLayer.Position = UDim2.fromOffset(
                -20 + math.sin(beat * 0.22) * 6, -20 + math.cos(beat * 0.18) * 4)
        end
        if launching then
            stripBead.Position = UDim2.fromOffset(stripFill.AbsoluteSize.X, 1)
            stripBead.BackgroundTransparency = 0.05 + 0.25 * pulse
        end
    end
end)

-- ======================================================================
-- entrance
-- ======================================================================
veil.BackgroundTransparency = 1
sheet.BackgroundTransparency = 1
sheetScale.Scale = 0.96
discScale.Scale = 0.2
for _, pack in ipairs(clusters) do
    pack.title.TextTransparency = 1
    pack.count.TextTransparency = 1
    pack.leader.BackgroundTransparency = 1
end
for _, item in ipairs({homePill, pagesPill, seat}) do item.Visible = false end
toolRow.Visible = false
identName.TextTransparency = 1
identSub.TextTransparency = 1
for _, item in ipairs({gateWord, gateLabel, gateFoot, getKeyText, unlockText, keyField}) do
    item.TextTransparency = 1
end
for _, item in ipairs({fieldWrap, getKeyBtn, unlockBtn, gateRule}) do item.BackgroundTransparency = 1 end
gate.BackgroundTransparency = 1

glide(veil, 0.5, {BackgroundTransparency = 0.5})
glide(sheet, 0.5, {BackgroundTransparency = 0})
glide(sheetScale, 0.7, {Scale = 1})

-- the core collapses into being
task.delay(0.25, function()
    glide(discScale, 1.5, {Scale = 1}, Enum.EasingStyle.Exponential)
end)
glide(gate, 0.9, {BackgroundTransparency = 0.42})


task.delay(0.95, function()
    glide(gateWord, 0.6, {TextTransparency = 0})
    glide(gateRule, 0.6, {BackgroundTransparency = 0})
end)
task.delay(1.15, function()
    glide(gateLabel, 0.5, {TextTransparency = 0})
    glide(fieldWrap, 0.5, {BackgroundTransparency = 0.2})
    glide(keyField, 0.5, {TextTransparency = 0})
end)
task.delay(1.3, function()
    glide(getKeyBtn, 0.5, {BackgroundTransparency = 0.4})
    glide(getKeyText, 0.5, {TextTransparency = 0})
    glide(unlockBtn, 0.5, {BackgroundTransparency = 0})
    glide(unlockText, 0.5, {TextTransparency = 0})
    glide(gateFoot, 0.6, {TextTransparency = 0})
end)

-- a remembered key walks straight in
task.delay(1.6, function()
    if not portal.Parent or unlocked then return end
    local stored = Key.recall()
    if stored then
        keyField.Text = stored
        setStatus("welcome back", T.dim)
        task.delay(0.35, function() attempt(stored, true) end)
    end
end)

end

startPortal()
