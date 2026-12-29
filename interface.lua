-- hazel.lua | Roblox client | Luau
-- Hazel — a midnight launcher under the northern lights, and the console behind it.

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

    loaderText  = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/brookbrookcms-cmyk/fight/main/interface.lua"))()',
    discordUrl  = "https://discord.gg/9neVAEJkw",
}

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ======================================================================
-- palette — midnight blue, cool light, a little ice
-- ======================================================================
local T = {
    void   = Color3.fromRGB(4, 7, 18),
    pit    = Color3.fromRGB(8, 12, 28),
    panel  = Color3.fromRGB(12, 18, 40),
    raised = Color3.fromRGB(21, 30, 60),
    hair   = Color3.fromRGB(36, 47, 84),
    edge   = Color3.fromRGB(58, 72, 116),
    faint  = Color3.fromRGB(102, 114, 156),
    dim    = Color3.fromRGB(152, 164, 204),
    text   = Color3.fromRGB(232, 237, 252),
    bright = Color3.fromRGB(255, 255, 255),
    accent = Color3.fromRGB(122, 162, 255),
    accentD= Color3.fromRGB(62, 92, 204),
    glint  = Color3.fromRGB(228, 236, 255),
    aqua   = Color3.fromRGB(128, 206, 255),
    lilac  = Color3.fromRGB(170, 144, 255),
    ink    = Color3.fromRGB(8, 14, 42),
    good   = Color3.fromRGB(126, 224, 176),
    bad    = Color3.fromRGB(242, 124, 140),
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
    ui     = face("Nunito", Enum.FontWeight.Medium),
    semi   = face("Nunito", Enum.FontWeight.SemiBold),
    bold   = face("Nunito", Enum.FontWeight.Bold),
    heavy  = face("Nunito", Enum.FontWeight.ExtraBold),
    mono   = face("RobotoMono", Enum.FontWeight.Regular),
    monoMid= face("RobotoMono", Enum.FontWeight.Medium),
}
local FALLBACK = {
    ui = Enum.Font.Gotham, semi = Enum.Font.GothamMedium, bold = Enum.Font.GothamBold,
    heavy = Enum.Font.GothamBlack,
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
local art -- texture lookup; assigned once the picture loader below exists

local function softGlow(parent, x, y, size, colour, strength, steps, z)
    local tex = art("glow")
    if tex then
        local image = make("ImageLabel", parent, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1,
            Image = tex, ImageColor3 = colour, ImageTransparency = 1 - strength, ZIndex = z or 1,
        })
        return {image = image, strength = strength}
    end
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

-- level 0 = gone, 1 = full strength; above 1 pushes past it
local function glowTo(glow, level, duration)
    if glow.image then
        local alpha = math.clamp(1 - glow.strength * level, 0, 1)
        if duration and duration > 0 then
            glide(glow.image, duration, {ImageTransparency = alpha})
        else
            glow.image.ImageTransparency = alpha
        end
        return
    end
    local alpha = math.clamp(1 - glow.per * level, 0, 1)
    for _, layer in ipairs(glow.layers) do
        if duration and duration > 0 then
            glide(layer, duration, {BackgroundTransparency = alpha})
        else
            layer.BackgroundTransparency = alpha
        end
    end
end
local function glowTint(glow, colour)
    if glow.image then glow.image.ImageColor3 = colour return end
    for _, layer in ipairs(glow.layers) do layer.BackgroundColor3 = colour end
end

-- the hazel mark: a leaf turned on its point, hollowed
local function leafMark(parent, x, y, size, z)
    local holder = make("Frame", parent, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z,
    })
    local a = pane(holder, size * 0.12, size * 0.12, size * 0.76, size * 0.76, T.accent)
    a.Rotation = 45
    a.ZIndex = z
    round(a, math.floor(size * 0.34))
    local b = pane(holder, size * 0.3, size * 0.3, size * 0.4, size * 0.4, T.void)
    b.Rotation = 45
    b.ZIndex = z + 1
    round(b, math.floor(size * 0.18))
    return holder, a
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

-- Every picture Hazel uses is embedded in this file. Each is written to
-- hazel/ once and served through getcustomasset. Bump ART_VERSION whenever a
-- picture changes so old copies on disk are not reused.
local ART_VERSION = "7"
local artCache = {}
local function serveFile(name, ext, data)
    if artCache[name] ~= nil then return artCache[name] or nil end
    artCache[name] = false
    local custom = (type(getcustomasset) == "function" and getcustomasset)
        or (type(getsynasset) == "function" and getsynasset)
    if type(writefile) ~= "function" or not custom or type(data) ~= "string" then return nil end
    local ok, result = pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("hazel") then
            makefolder("hazel")
        end
        local path = "hazel/" .. name .. "-v" .. ART_VERSION .. "." .. ext
        if type(isfile) ~= "function" or not isfile(path) then
            writefile(path, decode64(data))
        end
        return custom(path)
    end)
    if ok and type(result) == "string" and result ~= "" then artCache[name] = result end
    return artCache[name] or nil
end

-- textures: HAZEL_ART is defined with the embedded data further down
function art(name)
    local entry = type(HAZEL_ART) == "table" and HAZEL_ART[name]
    if not entry then return nil end
    return serveFile(name, entry.ext, entry.data)
end

local function resolveHero()
    if CONFIG.heroAssetId and CONFIG.heroAssetId ~= "" then return CONFIG.heroAssetId end
    return serveFile("hero", "jpg", HERO_PICTURE)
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
    local captionSize = math.clamp(math.floor(width / 42), 8, 21)
    local caption = write(parent, "FIGHT AND DO PARKOUR!", math.floor(captionSize * 0.9),
        height - captionSize * 2.1, width, captionSize * 1.4, captionSize, T.bright, "bold")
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
-- textures, embedded (rendered for Hazel; see README)
-- ======================================================================
HAZEL_ART = {
    aurora = {ext = "png", data = [==[
iVBORw0KGgoAAAANSUhEUgAAAoAAAAFACAYAAAAszc0KAACsc0lEQVR42u297ZIjuY4s6Axln5l9/zfde+fM6a5UcH9syZrFBOAOkiEpqwmztK7OlOKTHw4H
4Ci1Vmx7eyvk7zX5+W3btm3btk2xDRJ+U/vYj+BycPZPuYZt27Zt27b3uA1INwDcg/ZJ91Q3KNy2bdu2bf8QwFV+o3t57YP8zULAZV/3kmuob3Ss1c+wLr7e
K99dXXD++mbjrC5+z9b91SeOl9l73o7a9xmP5YXXVi6eV/80ELnB4jcHgOUfcj17g5h/VvXF754t5PXNx2x9k+f8zPuvF7z7q67pnYHJyg24TH7uinFaFtzX
7Pnqk9+5cn31hdewQeNvAADLb3quFddRsJ5J+Z1BYH3hu6vf8Hn9Th5wBFZW3fvqdz8yhsuTn+XV568vnI914J7KE+7JOk994Tt/F2D0zuvUW6+h7wQAfycG
rXyjax/1lgvGq49HGLEyeD/1wolbngQ868Vj4xWgWdlkZ5im+sT3dgX4L5Pj8RWbWXnSea54hivA7bOcQI9lUxji+sT3XyfmdX2TMfRbA8JXA8DyTY/9CsCX
YSvKgvM+e/Na9dyUc68MyZYLQdSzNv1nAsCrcgDL4HNj966C71XHmdm0R0FyeaOxeGV4ti6a689c9yp85ro+Yb4yIFee/F6/AyP5ba7hVQCwfIPjvwOLxzaa
zKL8bsUAzwCBNTHhRsPqVwHA2Y0pw2g8CwC+YrGpZIxE9z7zDDObc0nMXeWeZp7L7wQA2XpZJ4+3Crgrz+BVRSAjLCMWP/Nn3fcrAdlrgNiTAeCrgF/5JvdX
nnztvxMQZACwLpiU0fh6Zuh5BfNQFhzjO4E/b5yMAkAGvmryvovolNSEE1LFjXkVuPhOALAOjJcZ0H7FPI9A1up3MbKmrGAo64vGzT8CDD5LB/CVuWzvxDaW
xASdSVgvi6+9CovqlUng2ftZtfipIboivp8yeM6aGB918P2vkpNZWak6mwNYhHGyiqG/IuqwYtyXhevAK9b52blTxM8q4+XV+00ZeFYz7L61ptTkM6pJYKy+
vxVOsHrvz3KSMfms3g4AvrqIobzg+mcW3JL8/5GFa2RRyQChVZ5NGZiUqwBgTT67Mvms64L3OztWS+J5lMnnxjaROgmI1OsviXthACNz36Pz/58GAKv4fKPP
XXlvo8+74rq95crjZPYCDziOpikwAmIUOK7CF1eAtYKLQeCVIeBXM2/lza5ndHCViwaGuqGvuqf6hGdfHCCRPXcWqLIQ8GjRydVVl6OFECskNq6eY1VwFqIQ
sPr+CmEHavIZRqkMNfkeV4WArXPXxDoyOvdGWedCNum66N5Gc7Sv0AG8OgewJp93FZ77zNhY+Uy/Qx7hJce9igEsLz5eueBaysX3n2UXysAGnXlGM3kkZeGx
ZgCgMplWMKDFAQYVnD2bfTZl4XN7JwcvM7as+VAQV1BGAJC9n3LhMxxZu2bZr5nwunq9K8JaV6Q2sPddLnhfq9a6Z0g1qesVS0nJrnPZjk0z42tlyPUZ7+Wt
AWB58bFWhsWeCVRHN5hM7ov6rF4JSmbOWYx7UhKkvXtnn7XOyxaAZztHI+zVdwKAo2NeBYCj87N0zEc27DvicGa/4zFddfJZXDVWVEc1G5ZX5/uzAWANxu0K
5zYLBL1cQMZA14lxVZN/n8nTWwUEr8jhuwRYrgaA7wT+nrlhzYabVfavLH6GJfDYZhaVlWByBgCu3lgYkFiZb1VFjzeTu5d1Lt4dAI46P2UAuLP5WRavHVcD
QDYe6sT32f2NyjG9ohiMHa9M3OvoNVwdjaqDjnERwaOyvrK86CxQRHJMr+zasnIMLAWBKwHgqxNUs57bFddUEgNilP2LJiW775pc0JCYVN7iN5NwnL2mlQBw
hEm6KuF+luVQx9foxj9zHyNjYPYYZeC9KRvyyIL/TABYoLfGU8dCEY/3zL3hKgB49T4TzZWRwiUFQGWdLA8IFnGPq4mx6l2rx0KO5ExnGMZRdnG1I7AMBK4q
Anml8PLqPJrV4HPFJsA8S5aUm9EOUyZImTivAu5GhFCjYgw1iR7IJSxHQKLCTs5W71ftIlEG3x3I4j3SxSKjfTbTCk4BWnUQANbkmCnOu6jBGMg6fd47ybCQ
ZXB+VfH9Zdfc7LtTr5E9Q+/4VQBfM4A9q4lXhfFWyVozw4LBOcfq550tKKuDn5sZjyu/+1adTFYwgOWF38+Av2dcZ1n4fQUEjnqtK7zkUeBdMQaYWZh2hs0Z
fQ4Kk8RYl9kxuYoBzISvnsHs1IvmcsH1DCAWvZPRaxh1oEYYBxWEKte1sh/vCvUEBm5L8vmuKIAZSVtYKYsVpV0oIeA6+by8iFcdHFcZp3LFu10ZXp4+zseC
AfkK8LeiynX19ZUF37OOc1URyIowycpwSEneTzWeT3E85NHwwCiYWC2GrHQgURewbFjp6g1lZE6vBIDHog15Rv9NFRX3nAlrHrBQL2Nx6uDcZ85mHQRoowAw
u7EzZrUIc2kl04OFDu5sSo4Hqti1eUUk2fzlSubCCgZ0tiVoTbyLl4PAZ3UCWbnhzrBSV2xoZcH52WKSCfeV5LO6qnCnPOHdAuO5eOq52YbVAoly4ThTAWD2
HXmb3DMrma1FegVrHSWrew5DAXBOAMCRZxfN95p4j2Vww2djQKnkLFhTBMIAKvv8yLMcAZRszcZFc/2Z6gxe/p/CzkffVdd7JvWisoGMSFgJrLKs7IqK4+Fj
fDxpID0DKGaKJ551/hUM2swmr+bNXQUAVxYVqADwGNxwskwNAiDRagBW8R5GN6cVAFAJH0b5eHXBYnQlA+ilChzO/R/guXsFMQsYAUkVRJTE+C3QJIuqAJpG
xuWKUHjm3WdyM2c2TwUAqk7UTKgwinC8g3n5tBEozDpvEfCrgTM5AsSyv1/1np8KAj9eOFie+bkrC0FWVMEVYXOJmJI66I0qunkzi/TKMaEAwIPcTzY/qgrv
1wIS6jipk89+JQAsCUB3NXt8lcNSsDYHsCDOzTocEKgAwGxOpjr+ojDyinmviNZ711DhM4/qfShjZcQxLcizf6pDNTJ2s+BplVUCTqN3DswBowj4rcgxzewN
iiMy0nP5qfYxMdnfFfyplP2r2YlR9m/mWqp4/FkW51UAcNRDLoOLgZoDeGV/0iyIZwBw5B0zcFLFz80CQOXeC/K5m+qxsvPcex8YeKcHcS6s58RyD60Efm98
l8T9Rgy72tZNdVAscDlaCDLC/q0M9VlOxzm5pimAD4TJU9aQEQmoaP+qA8+ahX9HgfkKELhi701/99kM4LPA3yrvdnZTHGFkIoZhFRhdWcE4Aw5WAsAD1+QA
qgDwwFhxUh0AS+rCy0K3cECQtVGWxPuoA06FKl3Enp8lkRTJvxzGdZ6Jcc4cjxEAWAbHAMsBzDK6au6fspas7l+uOgorcgBHwsDe3B4ND3rvWWGZV63vrAJY
ZSYVpq6IALRiPATMzvHdQODlDGB50uSd/VwWiK0IIc+IKyvs3wjDmGHNVgzCVeLEI1S8lQOYTeifAYBFBBLsWWer2wrWhH9L8vwsv+yK9SHDtLHndUDPncsC
wPb9txt0hvUvifGh3EcJgIhaTR7JeTAppAgEeSydUggSMZKrnFpWlDcixD1Sxdo7LKxADYtAcMQMFgFURewhA2ZFZABV2RgkxtB3A4Hp7z2LAVxZibsi1HI1
A7iK/YuYQDYhVVmGmRyomtigV4+PduJHTMzRbSgjEhnRZw8DfNbGO6+TwCjL/qjVdjN5cCOSF2zzm3UuysDzOoL3diZAwYFY6uRATpRb1ZScYSFZCJiFfpXc
xUJAJAbmnipozdJBVEZuBABGfXPZvUWg18s1tsbrszqUQFxHsnN/Jld0JBdQBYHZDiVvzQQ+AwA+g4FbUZq/6hpm2MdCGIaR6xgFgCP5WsqxRoWRlftQijFm
2KqoCKQHAWcCOI3mnoyC+IjBslgYVjgw2vB9BQDM3rcaAo5AICsmKcIxovkOxCF5i707EIeAWV9pBtZqgnErZPPNpIVUwbm07tUbo2p3FnZvKghUWDFl3WU5
gM9syRflAK4qUCkCA8hyAbNgMCM/NAL2ngHqUuf4eMLFvAL8rewgMLI5ZcPASm5WVNhRBq9FrR6sgse6IvyLQZDoCfvOJkmrlYYWiDqExTlawGZzv9Tx6kmh
jDJxq+aXF+pUr/FMAreIuasDx3m8/zIx51VH7IDPBCvjPWqjqIC/6Bgsr9ACh6e4fnub/qhTxIAXA3yZNWUkJGmFgA/ibKxK74nA3GxF/QwDqI7Pmlhn6qJx
MxqSfhpg/FiwUF8JEGf+vrof8IikygirkQWAiteqgodZ0KayXFeIRHubIGNhkNxsvWdoFYGw0IzCjtbBd6hWSCoVzErnDtbuqU6uJ6zbBcRnXwTmlrF/QKwn
yJg1BUhk2S7L+amEqc30HC+EgcwwgGwMWcC7iGyiGgKecbQYcwv4GngrdQAVpyyzD2V72hZx3GZZthqsO6wyfaQ13GxEZoTxG2HBXwoAr2DOVoK/FSHYmb/P
np8l6F8NAEd7ckbhl5kBnO1kEG3ELRtTB8eqUgFcOg//xK/5X5lEe5URYLlfCmNjhUGjUBm7DwZeZqsg1Y0s886yzB07ztkAMiU/q3SMXn8/lbCRR8BkMidH
YQCZPIsCTvrNug6sOyUxTooz9s7kRq0CwIwGqeIo9Z+xclZPxLmmyvNS12qlCphFqNQikErWNDVHdTQE/IycvadW/D4bAF7Ntqn/vyoPsCQWp4wnprJ/VwLA
jPxDGbz/FWMkAhxeiOTsFseR8LIKOg8RNKrPWZXeUEG39Z4OcC28KBzL7mOFI8DOq8457531DGDB1xB+JCdjOR4tkCzg6RKjoTQLGESsmMKaAX54LWLmDsE5
VxjA2jlsKkMZAZLavZuKvMRNgZa3CWFeq4UwnsOBzlk4E2uX4qS184E55SwMPmOsHV0VACMwFgJmlcuqoz7bNeQyMHoVALxSLmYk7FsuOh8wLgnAvvtKAKh6
jCAAJwsQAL33aRWeFZBLxGcyFNGifBieucUmeZuEunF4AI5tINH79xjAE3HYUAlvjehAKmyMMh6tKmzG3LYbqqLRWQIGsD0PY+UYq1sJIO0ZQBWEMQbL04Ss
oiMCh81kDOABHqaOwKw3LxRZKJX9K+Lzg3Hv2Q3cCvX344ztL6PMOwgg8t5/BjghAHmAXwCihoFZCHik93kmWrOqddxLGMAr5CtW/D4DSMoF18U8oBFtM6XC
MLNYMDZFbQM2et7s5p/VnbNAWHGAGGMWs2CF5dFZIeCRgg0P7BwB06HmAEYM4CEwRSoTx8Jh6tgCeA5gpgjEYwALtCKQwzlOa+cE+EPAXHnAgDG2fYW3l8MW
MYDFYVYV5zsCqZW8O+ZYstQIi9lFwrlUQWCWEVf62x4OsC2I841HdAD7lIgoH09xALJRl0rYuJkwsKotOMq2rdAVfApIvIIBnO3oMMv4lYXXNAr+ysDxlbBQ
Biwp+VKHsEiMVAGP6ollWCx18zw6IDaaA8gAVMsAAnYYkY3PmliI2MKraLcpDKACKCBebxRCVMaAkmcFaGGqA3ZO1WEANwVEHsb5VXFkxmRHzFV/fkUHMJo/
GQZQAUlwwGfEDB0O2CwiqIiKYk6HGfbGpgoCMwygGgL2mNbDuP/TYYBXVAGXBPgr4nxULBv+HQkDzygxrASBL2EBX5kDeAX4U4HTFQxgJg8wCm0oG4I6YYv4
mZkcwOIwCbOMcpQzVR0mzGMAFdAw0q6sOBtwxAAqgC/SfUPA4FXELagYiOmBj5Urxdiiq6uA1X7LHuvbv6v++Z0CM846ivT37V0Ly8m02L8Tvgj6QUBaD0TY
elFhp0VEDKBaBOJt0DV4VlHOoOIYedGATIFLWcQAjqx9EQPYMtYqAwvw/riY2EuKeA6lcAQJMAjkwsAqCIzuY1Wrw1UgUDrWagA4wrStDPuWhdelAM0MC6iw
fgz8ZeRKmAwC652bqZhlcgijOYBFPHfU2stKko7aYHnMl6IBGDGACjs6ykJ6uXEs78wDrwd4zlk27zBzX4wBiXLdlAiB996sY52EYfIcjwNfddoqcRgVBtDK
jfMYQCbYHVXORhXAbB4oKRbeXD4NBtADqSpTVmBr5qlO3yECP5UBPAVHKWLAewawIp8DmM1ry2ixgji8DLQoWpEgDq+6jykyRyrIUqNno/mAy1nCZzKAV1eG
zoLAFd8dkYLJ5JaU5DFHC0HUAoRVPTizOYAeIxMxgFFbtlH9Piv3sGcAo3erNIuPGIoDeTFoj206uk0Y0HLggLmOJsr77Z0WZQM5CZPjvbfisCoeKIhkYJRN
kcnyRGMSAwygqi9nbYinMP9Y5XslDGCk38giEIpzy9rzKWtpEdboyLE7kAsBRyxrAZcbGslxVlI+1DEUAbpoHagiUIu0F4GxEPAo07YCBD7NXh0CvjIfcCRs
mgGcFVzImQ22UfYvmijMG1MAIAJKXj3mDPuTZYpZHsoKZnqEAVSuZ0R7y9sAZtlDBjbY+BrpzqEs/GViDcgwgKPO0xEwwGqnHkWYu4jjvybWIwjfZ72tMzmA
EXCDsJ5mnd9se77M8ZQOLqs2e+s6zgTzuuLcHuvK0iUUvUcF+DEGUC02e0bRRhY4voQFfBYAvEoU+uoOH5n+imXwb4BePMJCIGwDixZudXEGeEKwd5+qCCjI
JhY1svcAF8vriPJLok0TBOgxMWPFM2YN2JlDwFjnkgBgyncw+O6Zk6WmV1TECfGsZ6zXG1kRfVdbhCngT107RkFAtpWXorlXBs6tgoHZPGhVXL6SdaUIjpQ6
r1XnR2UiAR7+B3hunFXQpKwL0XfVfTtTCKe078y0h7tC0PltGL8rAWDB+1t2k5wFmjN9jAvZ7DNdMkCYCGWBqsQbjO6rCpMuy3opumrZClFlQRzZ3BkrVYVn
CsIesz6uCvsXaRJGxT5FOCcSn4lAvio/E+WHIelAVOTCfxkZpmitidarmniPmRwugFfasucROa0qO82c1Sj5P9KqVFghNmfVQr0KXjiQWa+Z46EqMiikiloZ
q0qJrUgPGdUbXVGMo4DHlYDvKaDxSDz8V4C07PlnPzvaRFz1uDPXMXr8jChrdlNQdQXZgsU2pgzrppyrJI6tdO9QzqO8I2XDYZv0iMQHGxOjm3vmnEqYdXRc
smelXmdmroGwwOrakx23GUZQYXIVdqsMzKWZeZeR0RlZqyCumWyequ+eab+q85rN3ey+pwD3zNzOkA3KmMnukZm9t1zw+bcnzQ78HnZlz99MNa8CpjKhkisE
uDObmXLPykKo/FsNbyj/VjaUEd3GTLuxIr53FWSMbH5FfM+zXWYKdCCaPe6qYyhzjV2DGmrNMMMqSFOcD9VxyIIfBYCUiXlXxDFQoANDBaCr66QCBNW0AhVk
QXxuajqCWrmsOjGr9l0kjr2CmBnFFmXBfb4dLjpeeBHl6pu76F7U8M7stbJFRtmUMmBI2cyyYWp14x1dNEaYuVFAkFlgRxnAzCadyRHLsGrZkGZWg1N5Tsp7
zXrkKhujgNqM05SdP7NgeIQBVADbTF6i6iiNMoAFeQYQg2snBs6RYQDV9TLbonQFiFLm1qyjPrOmze6z2f27LHh2mwFc/BDVEFP2BY8cpyBPY48CFpXJyILM
GQCX9fRXMHvZz40wTMoCr27IGQHxEWeBLdAluZBlgZTKlGYYUZUFKQvuQQU+JTn/Rgq/MuGzZzCAWRCjhEWfxQBmAF+BHtJVAX8GRCrMotqyDtDY22x1dmYd
vQqIXsUCvgrLXH6sdwOAz9IKfMY9XF2hPMNgKmApAwJmw+SZRU8FnQrDM7K4KQxOlj1Q2kup+XrKPWY3YXXDzzoVyvPIsu6Z3Llsjl52g1fGSAQiRp9Jpo/4
CgYwG7YeAa3Z95FlALPnHpWvyYB0Za3I7C9FvIcVYXR13Vm1Jq/AGK+KKr7sej6ecBPvbrPs30qgN5ufx85bhcnEpAn6YzP5mUirKdMHtr9GZbGt4rFZ9xKV
gcpsVtH5anJMqpWjKluotHLzrk2trs+Ogey5PAkelZEryXeiMJOKCDnTHWW9oTNrjDd3lWpLldFl5/buuZLnWRHrqvbfqeAtE0HeU6Z4Q+lXOzrui7DujbT3
VPvnQhzrBWMtNke7I2WE9K+osH1buZfvwgCOgJosGMrQ+asYxxHANprDoTImI8yVAoBUr/iKIhBAC7+OVqCqsh4K+5gRD1fChzM5iBk2Ua0wZ/NtJoSIJKuU
ybVT2CK1KhbJd5dhAFVQMlrFfRUDuGoOZtmhESYM4nO7ggHMrouZc2eKQLJ7T5bNGyUz3iWk+p3Jr7cCgFcXhayqAs7kTGTYw1GZFhX0KgBRZR6VSkA192Y0
CVdpzZQBcYrSfwb4qRvX6OI8IgMzWrChJupn5B4ywHoExGXXlZmKUWXTVsHACNhQ3xUDjcpzmM0BVNbUjAyN2kYzO6dVp2gkB3A0xJvJB1+lLJFxzDP71IwG
7wrC5RlVve+Ug/gSAPit0bG4EK8ciCN6Y9mk8yzYUxaUUQZQLQKZAQ8j+nYji24mPJSVVciCvKxUiuKZjzCA6qYPwVFQN46R3q1ZweYsc6IAMnV+ZBjMUQCP
xLsZ0RIsA+Mow/YhsbaMsIEjeqElce4sqFXXG9VxH9nvysCYml3/VoG9705+DdvHG99weeLDWnmuEc9rpQensm1ss1d6KgJ+PkmkKM8WEpYrFSnSs3Or+YVV
uJZMn1K2AWS6Z2SBUhWZl+j5R/mESouoinwOmAJARvNJVSZPzTFjG2tFjulk+azRu6zCOG/flZILXIN3o649ag/Y6P2zMaekHVToXXhGhLStdQQDc6VizLlC
cm5Fc6Yk3mGmN7i6/lfnuSjXreQePrsH8G/HAL6zInZ5wvXN6AipjADbLLLPYCQPKcMajYaXsmxJ1qvOeOVqiCaTZ1OS70Qdz5kK3qsZwIwjsyoPM8s+qPIZ
KngfYUvUcanmg2XzFhUwO8IAjnQWyTCAKjBT2DmIn8toYmZE5q9iANXvZFncrNOr3vdVzN7oeJrBB89i85ac57sVgYzG/kcA3CqdopUVxCM5Y9lFT1m0RtrM
ZYo12KI1EnpA8noy4y9TGLNC4HuFrAIDqZmNg4GNDLjN5M6NFgYpC/ho/lYZnJMrBL5HpVNUwKasRcq4GgEuBXmQk723UYcs245x1Tgok2tZpjuJSnpk1vCs
AsczRJ9XY4N3Jce+JQBc8bJHdLGyHtyoFzOj96R67pkig5H+mqOLWAZojTKA6vPJbpIKq5qpskVy7Ga6eIywngpboDKAo0UzmRw61SlUwc4oozfCpo0wgBnn
cBTss3c/2pIsA3qzDGBW5HhkLmfn+momOAu2st2iMsz4yqLIGQD6TkzfWxeCfOD72MhivPrFjOZ6zWwmyuKs6CZF+Rtqvk5/TUyHzcplqcKzsb7HNNWUHMBI
g1DRKryCAYzuuX8mIwxgTQKM9lrUxVTNKWLPH857szYlpgMX6QCOdLNRwN6IULYKPuoAS1LB86syTG0dZK28+e2NkdkcQEDLkYQw5kZYtGidUnIOlRzAEszT
aHxWYW2q4hzOAqGRHPBIR1Y9djan7xV5gC/JPTwuvqFVn3tVnuGM3uCqexxtvZbVesswImpD+FkGMNtjNcNKZhjADFOb8dbfjQFUnZUyMDdGO89kwuBZzcVn
MoBAPrd3hAHM5LDNhITV56kydtkxtaKXuTLmRjuwQHwOGSdAYXDVdXBm38t0oBnN9ZxJ71ol+QaMReK+jfrJLAN4ZfHGu7CLmY1g9ruZsBpTdY+8OiV0zap7
VzKAERsWMUSjDKDS1YQxVerGOMIAQvB635kBrNAqmdnxqgDmMgygOv6vYAAtRlsJ32aq0iFcc02wRYyNVQD9CPhQGEA4LBrrclTI+MQEA6hWU88wgGyeFmG+
sPdQnXMoleUqyzXSDUXp8qEeL1MxXMT7+XbVw68IAZdFny8XnW+U8ZvJARwRB1YAmNrqDeIGDgcEKtfINhIkFqqMbEMhoDkjH5Pd4Fi+VA3uuZKNSwExSis7
D4wwEFYEUK68O0CXgWHAU5GpyAgcq6kQSmFUHWAAI4erBk6I6hxmni37f6UiuYrrrNpCzLteJcrBAAF7zwzAe7JH7DwK4B/do9QWa5mQaiZ9KHvsDBj8ToBs
1bVNH+c75QDOgLjZSsmMFzOj37cKMDPgp4SK6+R9ReBPzZmpBDixDWiUAYyuVQEQik6awnoq1zLqSTOGQGULVAcCxAG5ggFkYzlib6Peppl2ZCUYXyoDmAEp
CtvIAFwE6msAjJTrymxoVzCA3rpVyT0qe0zUB/1qBlBNPVCAZRUZXuZIFwK6I2eJOe1Z5u+Vmn9vC0Z/BwA425Jm5O+rOoJkQsCsCCQzsVYxgEgwgMA1QtCZ
/DCVAcwKnmaLQZTwEAJwqFbSKgwgE4K+ggFU0hYq/ER3lQFUn1lJjkUgr3/5DAaQzWO1CASJ8ZSZHxEw8kB2FZ0sxgAyMDLKACpzPFNgtpoBLAknGMK8nwkB
M4dWdchVRnAGrM2El78NUPydGcCy+PNXtqnJFC5k+4cqIZJZBlCtGmObE6B1MYjYMLZ5ZhjA6DqLsNAqwAnQcv2uYgC9a88wgEqVZwRmkbznLAOosLCM0YoY
wJIYFwoDyJjsiB0r0CvkS2KORcBELRirAiCuybGqvseaGLMZBhDkfEpqB3N+FLa6iM4Bm391cL2P2EEI6/cMEFJDvxHwXwG+vl1O4DF5s1eAtFUq4Su/k+2j
O3JvqyqTRp+ZqhcGYSPMdL5QPG7l8wwAZ8WMM6xsVsgZ4jVkKv6UjVgV71XfS7ancTQmsteeAV8ZBhCD715lhrPV5RDvfXQ8jXZDyWjOZTqTZCpwMz2GR8ds
5lxZ0ekrK/UVAD3Tb70k5/PIHqrOwcy+/20qdJ9xzb8bAzhDSY+yd6tALfsOK7CIGAb1mBC89QxT8ywGUE1AH2UAGZhQ2bhRBnB0AVTyGKPNqgqMUXa+PZsB
VIBghgHMgsFRBtBjH6sATNgYz8jUIGAEs4DQYvnUftMZtmVEikYtmFL3nuh5rWIAyxMZQDUEPMLeKevXSu2/d2Dn3iL/8OPCkz4VyU6cY7TzRwa8KcwPYzog
ThRWaKCA1Io4hyXKvVFzANWKSXXjRwAmgfEcQJUFKsK7GNmEvE0zkwNYRUbUunYlZ2xUgBzCs2Bi4CwHkEnoMFaIbYiqdlsmBxDggtcs522kCMRzfFh4VNXb
zCgQqIUOSIzvCi0HcIYBVItAqgi4qwD0lDGl5gAqa7VSGZ9x6tRrYPnkGRmt0WpoZc17JuCbOu4hvoh3pUNHc+xGvZGrwOhsmFA9pnoMJo+hTHpVFDWbR5UV
XFY2b4Vdm21flm0XhoHnmXk3SIwFlVXLhvBGnqVScaqElyHcCxLgBtBCbxkGUGW32ViD+LxG2iIqz0ENAUeAEom5WBLvNdt5SWmjOTpOIayFzHFVW8up4wvJ
YysO8rvhDbVaPRsBeVaq2rC9Wwh4tWZfhtKfCQNncmgy9zRTBKJ6dAoDGAGVmgBWVbzeUQaQMXFXM4BqschIheUMA6gyGiBMwwwDmKlCV5iSMsEAZrrWKAyg
AmaYhmMEwFhxEgsBF2HesvUxar2XBfhMjiVipJWWkIBWTeyNtYzgtdqq0nuO0WdAGMBsN6QsAzjiYI4wZJlKflZcgsR3r2DlvpUg9DvnAM4KX77Ld7MAVU3E
RzDoFSCYyQFUBnwUBoGwOK7IAWSL9uocwCgEPMI+Z/uRFvD+uCz8qiy+RQD66hhhG2Q0roBcL2B1bo3qAKpMJZDL0bXeqcpesjlZkOu1rc4d5XmoDiADstYa
UKGLfGfGuQJ2iwB2FZUAQO9xHYHfStZ1NQewimuE6pRmpGgi5xFkj1kJwK5k5F4OFp8JAN+5GmdlEQjzpCFsTIzZGrmGStiiVQwghIm6mgFUF/7VDCDIBq6+
a8/rVxlA79mpcjTe/yst3hQgPcsAquMkM9bVkGsVmFwl1KcwgOoYVtcHFcSp1ZrZIpBsLrPiwCpAhDmG3npXxeOCrIkKswlwIWj2bNQuNCsYQK8wLEM0ZHQI
IzY4wzBeKc3yLdu/vSsDWBb/fVU4uSw4JgiDlVlYlEVeqc56NgPIfrdCB5A952cygCqwjzxuJWxfyDPPhP4hMCWZhPxXMIDRhjwjBaMwgOq7Vj+vhICLAFqz
IWAFkI+EgDPh2EwRCMQxWi9iAK1nHGkejgpBqxGiaKyuZABX7pXRnrYSmCnvvi4+59sCxo+JB/wdGLoZjzPD9imaUNljZZhCRew3y9Rlq4BZuFVlf1YwgCpo
uIIBzCR2Z1pEKQyg4mhkNi8FGLFNhLEgVzKAEN6FNT5GGEAGGrIMIOthm+kJPRoCjpgjtRJUAf2ZEHC0iTPmL2JKRxlAJQRcCLiFAEbVZxw935UMoCKWPRKC
nmHw1Crgq8HaLOv4NKD4O7WCUzzpMnicGW9mVBuOhX2rCJZUBpC1LlI0paLNhgGEVQwgCwFlehFnGcBsVS1jz0YZQAV0jbAZCqOjbpYjDCBjO1UGk4Ev73pH
hYAzDKDKmCk5b7MhYHWTHxEyVtfObMs7NTc4ywAqTKfq0GRlYDKOwtUMYMQEevN7NAQMgZUbZQ5Xt467+vszuodvDwBXlYZnhD+vvu5Z4IhgEWIADNA1o9Tn
xHpyKovNlQxgJnFfAQUZBjAKAY+wdgqzVgbHlNqxRhEVHmEAVaeFVR6DOBFZ4KxKi7D5qTxHtpFHrKQqBA08JwQMXBcCrok5pKS3sNQMNVdV0QRkIWAPBFbo
Wo/qfM3ojapi0my8ZNaoDMiJogovY9K+q10BAFeEa98pxDwSAlQ8QoUVxJMYQMWTWskAAnFnCQwwgBCZCEAXwFUZQPXdsdy5EdA0ywAqjB/IpsAq0WuCgYgW
/GisMsCkvLfo31k5DlZ5Coy3bFMdYDYnK7RCjSgErDgYmW4fqrRJFR1lZS1Xoh2q/qECnDPyRmpOIgSnHAK7VwnDpxSZReumokowU9XL+qmzffQfBRi/awi4
vOC4mby9FSFgtkmvYAAzYDXDAKraXkicX2EAo2MpVbV1gAFcEQJmVddRHqYaFmUbdBFAy4wMzNUM4Gh/7Ix+owqkKzSZF/WcrDhpJBTIHFfVAcuwf5kuEKwI
RM1NjbQSvflfxWMo1duqo8fmSLZyf7TjUEYHUAXYJfH+RxlCEKdz5PvZTiArcwufAkZ/l17AM6xjefJ1ZSfSlQxgxKoon1dCNCqjVQSvGQGYBfREfKaRFnmy
2Xwxxs6om2O2Tyqgh+0gMGBso43GTYVevauMkWgs1ADEZvLVWBV3RpRXEWhmos6ZELC6sWU6C6lMtMIKRse6KgRcicOUbdvIGNuIVVQL86oI1pVUhoysE6tA
rsLaOwL2omtcBZpmizvU44wWr/wjGMAVrdlUgHVlEUjmeFlAmvGoZxhAlg+jMIARMGKJ6Jmm9RGYVb3yCFzU5CLHgKCyGXrsgJI3GW3cCpPA8nvUqulK3lsh
n1EcHKZROMoAZkAviDOQaVFWoIX0lflsMS3K9VXkdffU1AgGWJTCjYjRUkPAag5vFfePDLOrOEURsIhYfyDuhMPmN8R5rPRaV3Qwo+eshomz3ZJWgEa1aOVb
ho6/IwNYnvS9LKuo6L5BWPDZIhRNZLVqiwFUpfk7hA0k8vBVljDDADKgpDCAgKa2r4SGInkRBO8sm+wM5Lt4qCwUy7dkQDYCdqMMIAMwmTxAVqih9lH2HAkl
QZ+di4GHTNFDprpakS/JVFIDuk6k6rSAsO7AeGrGSO/krG4qAlDH3pPaglRl5VQlhhEGcDQEvELIWckrVCuNfyt7BgB81sNT2YAsI5nRgRo9v8rqsKINltiv
5LJ4G7TC7AA5GZho4WBVitZ9sxzHjAxMZhNgLJLCTinafypbBAEsj+QysRZTzKNXhM1VBhCEiQJynTrY+63Q8t3UAoSSOHe2z6/C2jAnyHN+MiA2kwPICiVU
dlYF1YpwOhLvW03TYVJIrNBCGedZZQbGAJakAze6/8+GgDOAMVMskmH+vpUg9DsygKskYWaA4xX3USbu+QoGUH0GLMTLwCkDVYAWplVYFkDLy6qEIVQYQATg
sxLnIBPGYL9XZG7U9+RdOwspjrZ2Ygx0NsfUc3aqcP/K+B5lgxQWFkn2mAFBReaFgdqIYZtpBZcZn1eEgFkRCAS2HGTsMP3TbP5fEd+xsvco0k4I7pEVpVVo
RWXMYVwJmlZVE191zpeAwt+lCCTjISqDMMP+qWwgu161wu0KBlABGxX5HMQoyZg9Y7VLgfL8M31UswygAggiJoFp1tXEWMsCxxHGSTl/FdhDBgIqcv1ui8Ac
qwwoCAPInl8E5lSmKnL2mKbgCDgEeKi6CuMwK43EQJoC7IC5EHAVxo8qBK9Us4/oACKx3lTBMVVlYAp4DiED2DMkDjsn6zuudAR5NtibufelYtAfgxf1CrZv
JDQLYSPIXJvaoq1MPCvVk1XaF2WvfUSqgemj1Yl3q3iJamWnB0giRiRahEEYEDUJXc29VIG+4uWrnUy8sZYJATNmVwG/ENka779MMoW1fVNY1wzTrgLGbAhY
zQHMVvEqxVEzYWCVjZwJATNnsoqMMct9VLViMzqAjFVVZbkUxj4Teo7Y2ZE9UCk+rAlntw7Mz6vatr1loch3YQDLgu+Ogs0V7eAUVm8EZKjtiyIAwUDKTBFI
ZEwGJlr4K3JALFsEwhayTCP40RBwpniGyWwomonZMRaNg5kikIzAsFIEAuRz1pQcMhVQq0UgwHwIWHE01DlQydioSSZVWQer6GACWgg4YsW8dU3NmWXOQMZJ
Hw0Bq05vNE+ZDIzHMAN6gdZsCJj1n14Nvp4h2/IWgHA1AMwyOVeyi88GmsBYCFjZDEYZwEwFoxICVhdtFj5UvV/GIkFgSlSGc0SsOFsMkA0B1+S5GauYkWlQ
2oeV5ELH2LvoPShFIJG8j8LmgGxaahswpW+s2leWhWIZ4AGuyQFUnGXGPLGCElXIOgL9Sp5nJWy20kPaA1sVWnRhJARcEWv0qTJYipxTRm5G2YOuAk5KEchM
oUhZcI2bAZwEZVlB3FHQVwavoSwa7LMMoALs2L2oRSDAmhCwAvJUNkctqBgpAplpGO950ZnwBgSmd4SxQnJTYc862mBU8Kc4WEp/auX5zbJ+jOnNdv7pN/pK
HJxspfCIWLmqKMDWoWwxTlbTdaS6e8ZBnwkBj8hwKWPXcywzTnAkqM/AaWYfZKoRLEScAWUjLecUpnKkKngDwCcxeSwHbIS9zFQNQthIAK1ZPYzJqmyKyvG9
3p/Mm1RDwKuKQJj6v6pgv6IIpAjPdcQ5UEKiSusn9boVUDATAp6RgVE6gSjzzbv3KgKFzNqjAL4sIIcAbJBgwRkDWJEPYyvgkwFypqEZAaSCsfSaKji1GTkY
xQFgleyZPUFNG1B7jyv9hlU2eCYEzPJqo7SXmfDvSiHoV3UEcY/7TgCwTH5ntMvHSjYvGwLOXqvStUNJhlcWfiZICmgl/yowAFkE1Ybnahi9iuAuIwMz2l6M
FXxEQC4TAh5hN5RxsGJBVVuFZVk9tfgpA6qzwt8MsKnHYvM907qPiV4zVo6FxUHWC4VBVnIUMx1ysrI0GZkfRdJF7QYCAgKjdUcBbipJwthLtUvJCqm1LHhS
gKRaBVwGr2n2ni5nEN+VAZwZJEoodIY5VECkqrMG0aucYQCVzTtbLatqkbEwrCLwDOhFIExyA8Gz8PquZvXfIIBTFu5hjCiEYyqMlFJxGeUbQXjPHjtRhb9n
NdhA2LrRzh4ZFjECDDW5lmTkcdRrrgl2DdAqwFVQraylrDNLBJYYIFaLQ8rEu2cMVRHfj+f0AVo+4sx+WpFPpQA0KR2VyQPigrGrC0KerTv4EnslAFwpxXLV
dWSZkww4BHJ5Q6MMoLJ5KAwMq8zKhoBHJQrU/EAW4osYCuXZKuyO4v2OiEJn2CqFWWGMi5qMrjC9mR60dfAzChjKFHCoRSTK3xRmCeA5jUziRSkCAXFiFHCu
CEAz5zVa6zIgMLPeqpWqqlwSoMkxZWVgILLUirNWE445c7KZo5vp+hL9rSJXGaz2M79CbPrb2bMB4EyxxkoAp7SxGWUQV1Q9ZfTk1IRhxZNFcFz1mqLwocI4
zhSBKBtztDBnmSaVBWKhU6UfMOtmoYR32CbNckdXhIC9a1XD1iOFHYAm4qzI5bBjKcxcJgQMcDkZJnekFGcoIWS1FRwDgKpMktLDtybHc2ZtyoR/S2JOKI5h
9r4grDUZHUDGWs44eLM9gRUg+Cqm7upCkKXX+zHJ0OHC749MmsymxwbyzPVkQFsmEZ9VYGY07ZQNH9BlDLzjqj1uZzuBZJLnWQgYwntVN262SaggGQIgyrBw
mU0N4lhkOZ4rikAyvV2Va1HenceqqECxQM8zyvZnVhwXVUMwU+HPCouiNUgtAqkJhlJ5PxDAevYdsTnhraGAVilbBWdXZeyVuQpo4X6VAVwZAlaB4AgLOFo4
ku0msqIaeRk4XMkAvlrDT9m0s/eghhtGi0xKcqHJMICKJAsDgapiPGPpMuCcsT+RuLHaoUEJCylFIKrWm8IKKYs/awGmgko1nFQEtg7g3QtUFgmCE6A6E0px
kLqxKzmd2YKSEaaKhfkyjD9TBYDIBGVa4qkOt8rgZtdONbQPYW0pieePgfeqOHuqcLgyLwG/DZwi7cWeIxLrfA32oiqyfiuYuFlR6rcPKX8nGZirBKTLws9m
N3hlI4kWr2ghA7QiEKWHJZALAQM8zKLkwLBm4wqInQkBZ5mS7DOq4MK7EN6fekyFlSzCvTJGKbMQZzcHBnLqxIaenYtsbirzOCMIPdK5JDqWKgStjoUZAKh2
5shI8Sh9ikfZcmWsVOhFVBEjxJxWBTSr8wviGplt3ae0WxwBYzOt27KyMWXy3P9oAKjm/82WjivsWh24jjJwf0oBgOoxAjy8ynJrlOMq7bUiul3xOpWiFfUz
jN2aCQErRSCZ3CeQDQiJxZqdR9nUGAOazQFUQ8CKBudoCLgMzgOlKKJM/mScQPWdKOyYKpXE2PNMdXzWKS7iO1GKVbKpNCvC9AozDhJtgMC+KnJTK0LAENaI
Ku6/I3tntM5nQ7nPBmu/bSeQdwnzZgRrFXA4WqlZxAVNZQDVe1GTqiN5EGVxzjQNV/pSKs8wEwJWgRhjnZRFWd1QsqK4EFhApfpSKSBRuxhkQo7KWEGCXQV4
CoLiTGTClRlWMQOkMiHgmRxApRgA4LqdEej3WJIsA1ih5fIyYIwEwwrioGYZ49kikFmd2Wzv6JEQsDq+MgzgKIbI9FVWdf2q+O8ycH2Zc74UQH7XVnAjx5jJ
AVQ/o0iAKDllCluDxO8y0g1A3LJLrQIG8SyvCgGr4ZGVIeBMSE8FTkoIWGEiWEXeaNUpBEcjK+mi6E/OhIDZJloxlo6hAj8F/CkbPQiQA8bCsBm5GGUMQXyW
EFm6aB2tSUbTW2cy70rNoYQDpkdzAEd6TkNYc9QIyygDmO3oAcL0AbqQ8spii9VA7WWA8FUAsDzx+Jl8kZG/q8Aw+2/1eFVYtLwJpFb/eUwfC0VVwfNfGQJW
k8dXh4CV566GjVQ2jTGo6kaSuRelxVS0AGcAJQjzGPVorsk5pYCyKgIBlWHMysCMMInq+8rk/83kyQG8tZ7SVSUbVVHmqFqlOhLqZ2yZIuSecTAy+wYLAY8y
gGpVfbReeM9jVNNPZehWY5H6rsd8NwZwFUs3+/BGN9+R68uEDFkFm7LpMe+8Qt/YFc9bbT20IgQMskBlxU2j6xzRcct4u2yhVvQGMxXTo7IjEK9VZVc9EDub
R5Z5ZyoIGREGhwDMQVhJxgYrfb9ZcYXSWQPQqp9HckBVJl91cCC+I3X9VYE+BAeZ9fFWmUclrM32O8VRVxjAShjAbF4/CwHPSLg8jXF7N1sFAEd19a5kAjN5
eSMt3ZTPz+QWqkUplbB7bMHPNibPlPpHAKEm7ikbjstsPtFGUIX3m+0OoVSKeovxiHfN8qyyuVtKPpYCBBWGQiloULp0KOHzbE9nZR4pHTIyOnoj2owZcKms
SerzhMh2KQ4GG3fK9WTY0MzaogLAmngeCrgFxnMA1T1ZJQrUXthZwkUFfRHwVKp8sywiBMC5W8EtAG+j7X4UtmIEkGakaEaTezN6YQDPp2N9eZUcQHVSK2EQ
IK9WXxAn+maLGzyGQ322GaZAqdacCQNnpYdW5QCq/ZkZ+AfGQsCMIVbebZbVU5hECJtmtgCkigx3FgAy5lcFmasBYGYNrAMsbfRe6iCrmMnvVSt1QZ4LBtcb
Zmp0RdHyUxwUlaFbBb5GQ8FMrmemEOSKHMVvBQBnAZraZSDLCmYqfdU+sFU4rrpAM3V+Je9O1Q9jtHwm2XsUKFuLFJDLnWI5gDMh4AxQ9DaJjKiywp6yML0a
cqsD80wNxytC0JkcwEwXCGUOqzIwGdCqOBBZB3EUAGacu2xagQoAK3RArTo0il7jLIsLASxBfCYzubsMXCqpJV7XkpE0g5HWeKu6dqhh49Hw8W9hv4sQdPY4
VQB16u9GpGUyRQXseGohhOrRVsQFBepmF5Xqg4BYpms4KqlRyfcBrneWYdAiAOR5tQg2A7bpqo5FdqNcmQMIcXNSHTfG0CqSQSPCztnwbkZ/cDUAVJzKLACE
wJpmAWAmdBuxzhlZF4ifz7xbEHC1oggkkzM6Mpcg7JNqb/BM4VjU/UMBgasKPdSOWCNM5j8KAJYLjzH6+xF9wFGWkqmHq43tMwsqgo2QsYqqBwtooXcPICgy
MBAYPOV+FDFob8HPVgGrG0d0v4w1ZsBKzQFcEb5cweJnhaBV1jwTAs52AlEA9YpCFIB3xwCuZQBnuqvMAkCAV/JnwCqbPzX5rkYcb4WpVp2+zDVVcR5W5NJC
MrJB7PxVAGGRTFmG5RvpAAJy/GcBvyXH/lh0IbOfLxecU81tySwOysKqMh4jDGAU0sroYDEwVwNmbjQHMGJt1D6wavI/C5/X5DsDcuG5kbBwdP/MmRnJAVRk
TFS22mMzvZC9mv+U6VerPOsMk8LGf7YadFYGZoStzbJ0o33NnwEAs+u4kq8I8E4zgJYikY28sDUYwho7qgPI2D1lvY8iQ6xyWYkWsPaRI0UdKpgaBVfZziMv
l4h55xBwedJxsmLP6mdWtJBThX4VQJAREh7xflQWARPPSRVnVkVoo4VLCf1lGRVVCy2bA6hISWQ2/1VFIBF7WAm4V96Vx46NOGwKC7yChVHBewakKT2qZ1vB
ZQH1FQyg6ixmQ+8znV5GAWBNOm+ZMcfYOZC1QpH4Ynm2XrpNHdgXZwo93i3XLxOivvyaXwkAs72BseDzo6HhzPfLwOQbUZyHw1JEnr8iZmstBtkcQGVDV5Tw
R2VgVuUArtQCVBjjiCmt4j1X8V5nhaCV8Q3kZJUiLcCMw5UBXjPdFWZDuSOspAJKMwBQZVffBQCydXmmCIStDZk5pMhNZfe5DPgb0QHMptYwaSqlhzMIQ2mB
2qjXb5Z9y4IutQPJt7ArAOAzu3xkWaSZ86lhp1kGMJtXN7IhQAB0QD4HsJBQQBWZOzUHUPFQgbn8KBZqHhESjnL3RlhRIKe4vyrkqGwiHkun5GYpY1rtmqCA
eDYuMTEGWD7jlUUgVwNAJJnksuj4gNYbnIHDqBPILNgH8p1ARhnAq3IASxCJyQLNmvxsRssPmJNWUf7OAOQ/HgA+CzBmq24z7N9MMUhGBiYrKJzVqlM+oyxa
jBnLAEplcwK0HMAZIKOCUYXlndkkvEozNQfQWpQzCfIzYWy1xyiCax1lQDLOWJZFKYlxvLoQRBlj7wYAswU1o+ytUnU7CgCRYIxV1lIdw0qe3uw4QxDhYX8r
hAHMPBeFhVQAWQTARiqGZ4Ecq15+S8HoWQC4Mjy7+vtKfoKysSrnz3Q4mP2bEgIe6Sqg5JAAWrhxpAF5Vgg1w0BA2MzVdmXZ4g+VHR3pqpHpL6wyWMr1zhaB
jMrAjBQ6lAvvfZQRAubZnCsA4NHd7/nNAGD2GFe1DlQBYNRfvU6A20xONssBZJXoComRZTpB1r6aAIFZgAjBOV9BetV3OM537AW84viZcG02BKy0VUPS41cW
lky4LBsqrsiH6RiYVRaGkX7HGTkP5dmrYHGE1YHA/qnvLxqrGSYBIjOSyctTwa6SA5gpAmGbkBKinGV7M2NULUBR2G8I4EAFV8dPMKgUBa0GgEr4dAQAQhjT
GYa8//7RAOhoDozoG6pgcAR0ZddGdW0fZQABrcp3JdOmati+vIr31QzgM4Hg7O9W5eKpTGAZPJaqOQfC2KnhMAbAsnI0jKmLCkvY4uctkKuKQCoB80pyeyaU
zzZE1j6PaQuyTS4rbYPkpuV9byYHUHHUWNeKETC3ghUC5kLvszIwmSKUCj1MPBLOzjCAVwBAtbvN7LtW2dhVEjAj8lAlua4isYaM7sOsCETJDVRCwSsA13fI
AzSv8SN5gHcBhOVJx85WHrLjK70mGVMZJeVGk1PJYYJAg480q68Bpa5oRLGuEyMbh+LlqpvUTE6OUqigbggggDqTY2qBAaWjiQIARwWkWcHQrHBzz3StLgJB
Ypw+GwAexu9bFut3BYAjMjivAIBZplntga4w9kjsN8qepYAUpQhEqeQFcrl+M2Bu9Nirupd8GwYwGyJUAVxWmV3ZcIv4XRXIZZOxo0leEwvaytyhjMaa8nyz
+Wsjm4/SD1gBzVcDQDXvZKRfb3YjGcnFqoJTNaIDOCp2vGrMKAzskWBoZ/PR+t8fCxlAJNZU5X6OhMPzDACIibG+CgAqeXqjbCTI2sBY+8jBhhhpmul5DGgF
FAoYU8PFahGKIgOjFIC8BWs4AwDLxZ8fYQeewQSO9gpWGMDMRgXEuVCjOYCsS0fExkFcLGbYLtU7x8A9qnIyWUCogGqPzWJFIOqCvIJJyGwIcFjg0e+pDkjE
YI6C30wRCJLjYFR/cDUDuBIARoDvCDbVFQAwC6KzoXHGIGeubSUDeEURiHKOkeeqrvdeHl4UUcKFLNuWgXkBSzgKGFSAOAv8Mm20gHyCuQIqmc4exEUy27pr
BFAyBo55oZnquGx4BwJrGm1YRwKAQDgfBgD8iAzMKgZQOS/EcV0xFspnTPwI2MgKFR+DDLz3cw6A0rMDXaMA8HDO742pg4zvE18LJEoHDl8dAl5R9f1KAKiw
4GrERSley1aJM/ax/3u24CMCkWoOoFoIcgWjlwkVT533SgBYLvrszLFYpWWmTzHbrLP9HRkgmRHmVFrBQWQBFXkYC6xllfGjY6sFEatzADPVm6MVe95zzt5z
BKQRsBfnxPVGrCUD8SBjRpHzUebkLHunfFZ5hplxktGgO8Bb943OkQN6hariCCkA7koAWMX3MwLArHF9LgKAh8h0InHsDDmiyliNAs8IrAF5WZes3l9GsPpK
IPgyBvDKcO0qAIfEhJlh/lQwpzKAECaqQq1nwijqIquwgJk8IBDWEKJnqISdVTCXCcVlcgCPSQAYVbmpjADIs2TXroaVgFwxS7T5Kkw7+z4Qh6ZY/+jMmFlZ
BVwGx5PKfq8GgNm5P9rW7VkAcCa/cbYXsNoJZHX3mGjvUiq/o+r6TI5llgH0QN2oAPMKRm0krPxWgtDPCgFfBShVoDYDBEcLGGYYQKVasgTMC1tomc4bRLZt
BAAyZi0CiZnQCJCXt6gCCJhhkTKFIer4Z5v77GaWLVKINpYV96rMxZH3chDmrk686xHNz5HCkCOY74fwrCIhaItltBhCFQCqbOIKAMhY2RVM7VUAcJStVlQZ
vOus4jUztjEjh6YygJnqX3a8iKBYxfq9ohBEPu475wAykDQCtDx6d6aTh8rkZRjADKPHwitRDhljSkeFVKMOLAoAzDgELAymgNzIc80UjKg5REcCbKrgz7tu
lQX0np3aY1RN9M52AmFagCxnbGYjnykKOBYdZyUDqDh17fhR8/+O4H5ZUYjKJo2ArOOi5xu978e9ermO2VZwVwDADBmSSeNQogWzDGBG/2+kJZzCEAJv2Nbt
nRlAEPZpNROosGYjn1MrMTObOAbZAQjfyYAmVUB7NkyUYVFHz5uRgcmIII8wPxlWYhYAsn7NEMfVyJhT55V6r0rvaiTHYQRQsjldzwKSswBQDeUfBOBV5EOk
jBXqP3NeyABGOo9Y8J68539Ak1TJzJ322AdyoXZP/iQbYWA5lEpRXZYBVNjBmWNlSagrq4CfAibftRVcWXSMrFBz9P+ZUHEG5GbABhCHfCNQk1F5zwJAtU9s
Vgbm6irgklywMgAgEw4rwuKiyHNAHO/vBAAzTHm2CthjvLLPoWIu9Lu6qEgZ+xF714OSQ3g3R8cKMgYezfd6lo/lL7fXjuDY1pg5nM8fSadvFgD2z2k1AIwi
DVUA3xnyZETSiq0RIwygtS94reNGcwCBWFUjA95W5ftdBgZHAeAzu4LMFGQo3gCgh4BnGcCotHzEa8okbs8wgIpki3pOj+EZ7SeZlXPwzj1SBaxuEiMAcAYU
Zd7REbBiKluSZdajuaK2v1MAIHOuDswzuW3ob1YIegUAfAAdJedNAdcsDJwtXinwZWBWhDNXFIHUgfd0RQ4gE/zOaHmqhIe6NrKwvcJCzzCA2RCu+vlR4DcK
0rIVyksB4lUM4IoOH1cA05kQcEampCSOM9p8HoSlWNkJRKnoHWEAZ2VgRnJkFAZ2pQh0FgBG8grq817FAHqhvxUM4GwV8CgAXFkAs0pLcQUAPODn3h0iADy6
cXhO3Isy5vv3bYHX6DjnIAA8BKAzMl4OXA8A1Y4zGVCKBWtFCSJRIwRSDb7D8v1K8jOjBSAZAem37Dv8TiHg0f6gEAYw21hANrCRJNqI+lbo+ZHNJAKjMwyg
uljN5ACqADDDhs0CwKx0yCEwH5l8Qwy+v1EAGFXCXpkDmJnrK4SgPeB0LAKAK6VgFBHxA/kqYFb1bLF/TGMwYpPZ2MEkUz7LAGaO5z33EQbQA7bMaV8FABWn
S90bM92VMuxbJdEp6/MZgedsOBaY0xl8G1sJAMsTvjPCUln/rsmNS5nQWMAAjjRTZ57XCIMUMTazAJDpAKoAkFXaPgsAevk/owygkjMzAgCVyuRR6ZrDYWNU
AJhx5lQAiCTwGgG/2Z+RDhNwrlMBAN48robDkikCUZ9HPxfaHMD+mDU5Txhg68fzqAzMSO4voFcBR3MietfPAIAQxrO6ZmbO5+3TcJi8rAzLaCeRZzN1l4PJ
ZzOAM4BvJBwbDS7lbyUxiNXerFVkKSAsSKxP7Ej/XBUcjQLATB7jDKO1CgAy4HWQjd5iUbzWVyoDGN33Ca3imbFOat6XwvACuV7ATAZmtBcwoIfxsnl3K0PI
hwAcRwEge1a9xt/RgJk6wEIquWkjVcAVfj7hIb6XA3a4OQP2j4Ddz94bHOAHYa7P9k7GwNqoRl+ivQtChCwr5bIi5BpJwDBgqYC4t2ANXxUCznThGGUXVYYh
m6S+mgEEcp61wtCNgLVsE/lMVep3BoAK+3cgV1CQCaeOdgLJvPcDOrAYBYAzQtCzALAk7j9z7wd8IeUjOYaifDKvIIdpTGargHu2blUOoBd+jsaIJZ9yCMyz
x8gdHSuXTa85Bt/Z4TCeynoJjDsrqwFgpj96HbwOgCtceKxx1DlEzQGEEy1TilZWYqOngcHvJAStDFqlYlgJAY/qFqkq6BmPPrNIKZN2BQCMQkX/RAA4kiyu
MMEzreAyAHBEBua4GADWwffI/p1ldgBd3HtkY1arshWQ1V9ztgiE5QC2x+xZQuV+K+IiJwXoHuK6q9zPKLgdrQJWzl8JKFarzVcBwGiNjNQ0WBVyDea9xQCO
dP+A8Hm1NzA7tsoEvlWO4NUAsLzwmFnNuVGpF6W3bPbaMkygullkcshGAeDKEPCo9MwB3s1i5B4z+T/qRtGH1iDeM/PQVQBoMVgjRSDPYADVexthAK8QcF51
DYAfrmT3agH26swtJQdQLQLxdAARMGK1+bvF0h0Y11P0rvW84H0fHfsKh/2MWFJAB/8H8mFzZT+qC8kJiNeRZQAzIeDVIeK3Y/OuBIBl0cMY+eyoUrm6wYy2
f1PBTcRuZOUT2P1lCiyeAQC9fqKZZzfKAEa5U1cBwL6N1khy/4g24goGUAGD3qY+AwBn7lUBAirzd1zICGX6EUdVwJazcBjs4yk4iR6718vAqDmAkQ5g1IcY
4IUaTAZGebYncrmAmfdtsbYtEGT71RGwhdG4VApbDugMoJorOxp9UaIbWQbQOt4q9k1tBfcM/b7RXMOXMoArwd4IEI3yqZjGm7KpjdDfitBmlt1RQlQQJ+5q
BnAmN3AGAIJsijMAMMMInsnr8zajqwAgA34H9Jye1QCwDoxViI5AFK49BgHgga8FCmrl7ogjo7JQJWDhovvNsGQKE1XhdxPJskwWMAa+CnMfA88dwvO1gPfh
MK/VmFPW+I72mWicHlgfAs4oOij7HgTwpzKAgCYrE4WMlXZ4ShHIKtbvJUUhH4MXOgPiVoC9qxjJkSKQzH8VJjKzSNUE4FohBP1dAeBqBjC7oRzJ65vpebui
CCTq/jAKAJV+slcwgMp4PIR3pQACVhQ0AgBBQLmaA3gknhUcEGNVCY+GgK18MnafB7jOacTIneT5ncL7PoT/h3EstQhE0QG8Kgcw2wXFi0hVgdyIrBIGkDFg
aoVuBmwpeYAqoBtl/t4CAL4DU5hhE9VqygiMrQB/aveMLLjKKO0rTAbz6qx8FRgbUcQiXAUAlWrWqwBgxDbAYA5GKgOvAoAK+6eKEkN8jxkx6KurgGcYodl2
cgcBlBi4ngjIRDmAUQjYygWsAYD21osIxJ4Cm9WvLQDvTdwem+W5rioCUdrqeWx19A4PzGsbjjCAM631SrAPepG56L/euFY7emRCwiM9gF8C5r4LACyJ32cK
KZRWbGqiufo3lXUrA/c5AgxHQI8C6kbBBRMKvYoBPJzN6SoAyHTbgDEdL6uh/FUA8BhY9K1QI5ujIwwgxDHNin+uzgE8EIecR5jjXu8uCicfxnsB4hzAA1oI
2NOszApBWwDHA6NMHHomb291x5YeQGfAqeJQqekKzwCAGSFor3pYiYR5IJCJP88wglksM8swvhQUXgkAr+oHPNJFYOQ61R6KmQlsUdwz/WUBLdeJTe5jABxl
WJpnAkDmIV/FAI72Ao421mhsH86GeSCu9lNZQCsvkd2HteE9EwBmGUBVMHgEEKySgWE5gFY+GgJ2GviaA8jAo9IJ5DCO4bF2agg4qnZlTlafA8gkbVh4O6MF
CAM4n8hXAXvzzpL3eRYAhLBvAbxamxWBQPg7jDEEwggWwj4ycKawjO/A9EnX8PEGF6kye6OMoleBBCE0pfxNARTKtc00hGfHzExuOODp2QDQYgCQvJfjIgCY
zQ1S2VrWmSD7vK2QR8RcWOBPeT5RFWU0nlYCwANjIWAlp+sMwI6X8+cxazOgMWI4vYIiy0mshMmGMRbasK8FEKMQsMUAWu/2hB5St54L4OdfnvCrpUfm/AEt
19MCvlEVcEEsWM0cXJaqYUUVMuu52nt+pAIY8PMRqxhpAvScvEIAp1oEMgL41DzGS0Hmu+QAlicdZ1QSZoQBzDCUGRA30hA9mtxHMEFXhBdPjAFAFSBkBXRX
AkAPPJyI8+q8HEDVgVCed6bScqSd2QG9z6/qBKxgAEeqZqO+uJn8PSsErOSlHsZ/+3FyIsdoAloI2AJwNWDN+s8dCSfMYwAjxq0SJtNinRXgplSYZyvH1RBw
JAQPaGkmkbOh7kvRvskiE5FTi4H9wwJeljwN6/mbAXxXMG2v1h58OgB8pthzpm0UA3QMQKmbmsoAKr2AZ9i1EcmMmfzC1lvNsi5XAEDFC46Yoyi0NLIZWJvs
EYA1BMAxwwCqsjeHyCBFjJEK8FYDwChUlx2Ls7lVR+J35wTojvLxjmDM9axY7Zg4D0S0RSBALuTqOQtRhS+aOcByANvrYyHpQwCzs0U/B7QQMKtEtkLhlmNy
ELYTDihEYl9UGL0aML2KDqDHujGRZ6V4kYWAZ6t/rwSRTzvPsxnATM7eylAw0wEEeMFItlcjBCA6kySe3fyuAICAn0+EbuECfA0wRdNJrQL2QiSH442tCAEf
iAsJRiRBQBbNrP4Xgk3DCgFHYeBDGIcrAWDWiZgJAY+I2x4GyMr2hlZzAPuQtJfHpwDkiHVD4AxUcV7AYRejIpADWg4gkvP0FJ2ebC/gCIC1DKAXArakcwBN
b1GtAm7X33MAAGZllQDesIDJqpQkA2gxhiozB+HYK9i/twOKzwCAZeKzqhZgGThvBM5GGUBF8sIDnysq1QAuRcDOV0kI4EAsGXMQb5ZpbY0wgMwL9hixTO5M
ZuM+oecAMk2ykRD+SAFQNgQcMZc1WNAjgALyjlk7MBUYeEK+wFwBx8gzVUKVVjcO5shZqQe903YGzyNiACMZGK8IpJB7UELdUTGLx7RHThkCdhPi+/EYRw9Q
sg4sXhpHpggkKvBTihur6EixzwD5ELAC3hQWEALrxwpCMkUgq/IAn8oQrgaA5aLvZCt1MyFgCKydygCqIeBs31+VAQH0kPIRsHYgIDAjwMoYnAwAjAp4siHg
KAl7VhPsSGxiDPwp7LGXV3gQxiYTqkQAkI/Ag17dCs5iQJRNaaSAh/WkHa0QZd9naQkRGDnwtdjCkmKJ3r/HAJ6JEDBjAK33ezpMZhQC9lqmWTl5fXhZ1U88
CLD3hKdrEAJmXWuUsXc6715ZxzxmTiUKMuBPLcT01oQMA1gXhYDZNa4SegYB4JlrTJ93FgCWF303yyKuKMbIgtGREHBmA5sJAR+Cl3iK52PXe5JNxvOAIYYX
M+c+hGOrfUEPYYM/4Cfbg4TGmBagcs/qdw6DpWE5gEfAbihjfUUI2BpHFeOMW6ZH9wG7iroPAR/GczlE4KfmAEZVvEqUQGUAPYdilgG0juWtEVeEgGecvsNx
7nrNRq+bisfQnoFTMtsJpJ/XmbQNpfe8wtQpnTVYCziveFFh+0ZYuBF27q0LQa4KAa9kAkdby2W+p1ZdRswGOx7LP8yIQV+ZA8hCdrPdSor4DLMA0BNjLWL4
cTYH8CCbzYG4wwbLuasDz1th0jzZE7XylDkG7X9P4TMg4WNFBzCTc6m0cBsNAbNNOAKBRxDiPB3AFDGAVhGIN05ZFbAFIEYYQK8IJBsCLk5kY6QIpAdthQAx
VoXr6QC2z8ILAY+yxhDWXIh73gwLqHZIgRMRYWyewoR57eSqA0brII6YZf9eAgqfWQSyokdwGTyWWn6uJLWPsHksBDyrA6iEipQwoAeszsBbjY7JFntVq8oL
/zCQl+0EMlsFfBCG1XreFXqoXwWAlgSFcg9sk7RAB6CHrL0wGwbv1WO1K7QCGQtsqWH8yAlgYy8LIK12fAhCkyoDmK0C7otA1FC3BT4jYKwwddb1Re/ohN1l
BPhaUcxC/gdxBNEBWojzq3/X1vd7BvBIztNIBzDaJ2aLQCCEgKsAFBV5myqeZ7RzB6DnFL5V6zcFAKqFF1eGeVe1flPDvqq0i3r+bAiYUe6zDKDC1intfRQZ
mIOEHdhG2J+/Iq4+VkLAh8OiAXqxBgsDR9V5EL30IoZ/Ab/yU2F1D4F5OmAXH0QMZQmesypkjg4sYAGLm2UAj0R4WBWBZhWdkaCy0sP2ENg5jwH0ZEwiBtAD
JhYDGKkCeAygV2hyCKyz15/7gJ4GAPGdHuDpHedkCBiJc/eqDJZToOS3KyHz7FxjIWClwCLay1aBMY8RZNhoRLiZCUL/NgxgloIekYpRworeYFLZqQxg88Dj
CAt4JQC0WsEpvT8rfN0ppd8tYwH74yvsEAsBR4AoSsDO9AL2QJRXBFINzx+IdQCPYPOpwbhloOOEL/hbgzETsY5KdTVbJD2APwoAWe5dxIAzBi3TC/ggoUUY
zx3dePE2e7ZGeNcPfC2u6BlAFpr01gvGADIw1W/2XgjYYl9HO40oIeCIAbTkldQQcJkEtZkWpSvCvytDwF4RSLSv1WQIGEFoWQ3ZZkDcW+UBzgDAZwkkIjFg
GcOnhpuU36uVriwEzDYwYA0AzOjIVfgJ25Gyf9QRIeoXWwKAp4QDDhLy8Bi1TM/eTO7XObCAeuHUSAdQOaZXBRyF/47Ja46cpUgCRtV6jIoZKsZYicM51+k4
OUpnBk+gOVNBDCdMDQJAVQbQS2OoBiN3JhnAqAjEc1SyAM0LAUdgyboGJrTNnIcMAxiNv+r8W7mOFVXAxXH4rHsb6WkfkTA1OEcV9t2aAGaeBAwLTY8weCvB
3tJjv0sruNWgMqs9mOlQMdIr+BVC0Ac0yRZFW220QAKIOwkA+SrgKoLACOzUAGxnNdeOBKCKmB2VgQIJi2bCsCz858lWMCfAG/+nOH6rcwzvvDDYIZV9O8Qw
sBI2jhyfUwB83obOwOPhAA5rjp3gYf9qsIh9FbDXCi4KATNZl6jQxHrGgJ1WEjGA3rw5B9bhLAOoFNV5OoBRFbCSrwqH0R3tsz7aEk4hX5SuHsqxRoCSIlFz
Ffh7ejj4WQBwJq9QCRmXJ12/6kmxyuIqHPOqELDigTJG8xDYOCsPrwoLIAhTpyxSXncSBRSpRSARwOtzD88gRO2FxTJVwFYIOJK8YTlr3nNjIeCKXA6gGhaC
8C5n85JGpDUOMvYieZTISWBFIHAA0yEwWIfBAHoh1hNxJbIHmpUQsPfulL62XsFTJMuiFphE4ssRA+w5J4fzHL1xwlhCNdfUy8c8g+jUaBGIqkagyMBUcb0H
ISUqfGFnFgJWqoJnJGVWfe+tAGC56LMjVoMXCHABx+IMokyImYWAZ38UAHg413KAK9FHkg0WW+fpoWXBaBU8TEVTzUtk9oDFAV3+huWRKf1CvfA4DAYBIuAG
dGmfCASd0KRUDidM6IVQmMaiwtJnO4F4CfeMAczmEB7Ce2fgPRL3VkPIMwygVwRyBAwgu98DfmoEHMdlhAFkQA+GMwrj+Epe8xGAQu/5neLcg+BgR6LXakcj
FtUaSWPJ/F7dWyuJ/GQZwKxOYERGse9nr+FZYeQUAByt/F39PSVxtP9d73FWEj5QkXkRr18JAY8yFioDeIgbqsXAsRzACq1CFA47xK6hOouiV+lobZyZIhBA
b1nnLb6eQr+nF1aFxdYaiwc0bcEKXzrkCEBQWRgCZqBMiRIoRSBM/oexKYDf2qsmnAA29lRAwcKj3ncBvxOIxwAesDvKwBinGQbQCgF7rMoBrY2ilfcJwgCy
Cm+mP5jpHgODie/BfA3W1BNxT+WIua/EsVNzADP5qSMFIiroY/IwRQCMM6LQZRAnvL0EzDNDwCBASGX1GAi0gF8/oSqhnDPis/15VWC7ggWEsflCvO6CuOIQ
4qRWGA2vs0XUiu0UvT22SJ0OoAF4DuBIPpC34Z5koVa6UERMXjYEzHqGRt1AWAi4OIs2BPavX8CjYobeSTiC9668t8hpKA6IOIRwbkFOxiViAFuwAsJEVYed
t0SgDxGIMAbwQNypwnPIi8PIn8ZztxhAC1BFWpXemB7p/OJVYTNRdUuuBYbTzHJWlcIhqzL8JGtr5ExldQAznUBqENIFOX5UAewBQe/4q+RfXgkI6TnfrQhE
BYGVoO7aLYCMMlaSklmVZTXYFjVsvLoV3AEuBH2IIeBMDqDXEqsSliiTA8hy4ayNswTMBtsUIDB/atspiwE8EReG9KxJGQgBYzAEytqPHeQePLa1krnAup6w
HEC1kjRicbKV3wf8VnCWUPgBva9wNi9MCQEfAQiE4yh7PW0jSaIoBOzd4wEtVaI4kQIlHB1VsR/COnwQ8OuRBEx0vBrzCcI4OuDnP3vV+B4LqDiM0fxFYv9i
e2QNyJMoLDsbAo6qgoE5MelsuHsp6Hs2AFyd7xe1h6mddxOxSDUJwhQG7DQWp2xYO8MCKq26FJHnYoR1GTBROnJY+YQ1YG5GcgCzfYgtT9erHK7iRhAxQ1G4
0QrTep0E2DhhDe6rcE0ea1oDhiUTAmah9WiOHMkQcBa4WYzMIYaQvdxXpROI11LMCudGBTlRyPpwQp7ZKmBvLnth0EwIuIgMYBlkAFlV9hEwpxHT64W/2R5j
3a/HAAKaXNNBmPoTeuODK3IAGQtYwfPyI/bRqxYG1vQFLkLYF+BC1rO5fcvyA0cB4JVFHCMCjZbnpIQRa4IBZB5UJAFzCKHwbOP6LHvoMXVHcI0jOoBMEDeq
srMYSBib0UHCYH344ggAkRfmOxMgUGmv5vUqPgXwYk1yJgQNcDkbb/MaYQC9Ti+ArhmmMAJqCPiAVn2rSPogGE9MBugYCAEf0AFt9D1rzvcs3kFCwP1cOgmA
OgIAqISAn8UAstxOBvijMQCHTa0BSGYMYCEgVOk8xELAVWCclWI+JRIR4Qo1BKwcK8vyZfL+IX5vlCW8PGz8TiFgJt4IAgqLwQRWYyFTQ8BeHlOfzwJjoNbA
U+4Xnew1jYaPI7B5OEDD6wRykM3Zk0OoZKFiIeCeuWM5Kl6LpMgzV/QKmZ7cKAMYsXhA3DWBVf9lN5EDPGfTesfegmqBSWUhhwBwlBAwBPYWwTuLwIWX+qCM
FwVQqgxgcdj7PgzrVUYfxImoxrvOhM89+ZkCu9p3lgG0HC7Fscm0alRCwGcw/o8gWlQJeGWh9yjU7XV6qo5jv5IBVAggFgJWASMQdwMB4lxBVaZupSzM04Dg
KgA4wghW4QVn4+xWSJiBvxEm0ko4hxHm8CplrbBVFggCvF2btyAxUOKF1SCEgA+HbfBCwFkZmEyOSqYgJit2HUlAjDCAJQgBZ3QA++d8Eq/eayNWCBN6JBjA
fmOOcgCjIpCZELDC6LAwuQrkapK5j8BERa7ryNGtfZkQMMsBPI0wKaty99YDBbyzLkOVMICFAFWL2a3OmGWgPQoBe2yrxwBGbCcrNvLUEeCs5UAsA7OiChhC
+JeBn5JkACNgp2CKmRzACJ+8VcHIqxhANRlT6acXhYmrwdbNXGsfojwDr60/tyePEnnK0QBUO1QU+CrqFiixxJs9tg3QZGAsUKKEgM/Aw1MAcjbpeJSNzRYT
eAzgaAhYEaCNWKyIWWDgCoETARIChnCfIEBVrQKOQDxjQqsQQraS8K35xeasV8DlMYCRDMxICLgH9ejG6hkAE+8dZVrBFcIAWnJQEQPoVXF7kjaZYqKDONxW
RCpiAPuxz+YtW2sO53wrQ8CsTeMsCxgxegxcsiIQJELAlkNbB/YSgBeoPM2eDQArCeeq8fdKaFoLfKlehxfWhTE5o2pjK7zXexARU1CN8AsDJ6qUCAvTHBMh
4CO4hyKGgCNwCQL6vRQASxfSepcZZ0GpCGUsjZXzUwdDwABvll5IuNqTIvE22GjR9kLAmRzA4oBADyR61d8gIXkvbzTqLBN1h/CqcwthlCJNv0xLMs9Z6IFc
xDqeznOxUlsiJvww1j1rzFRwuSQrBFwDNvJALGJeEefRZaRgvBzAE3qhDAQGMEpX8N5LGQgBn8inE2WKQCBEdargMDIWj+0XWRHoVeHgLOBbDhCfAQCjlize
Syoi0MuEliOgp7aBscBFNUIuEZhqQ3s38EKTUwgTZkKiUdjGYwAzIeAo7HCQCR01/y7Es348p3vz/fvPn7P5d7T51ObzZwMcvby1aIFgfWBhbLJWJXAmBAzD
6fCqgFmuVJYBVIpAPEBphYCVSu/T+fspOBsWAKvgHV0U9q4i1yItSivwJHRqACLP4NrOAPBa78fLAWQ9hS1w44kuF+d+oi5DJ2FpowIgb46wEHARxpAXAmYM
YBEZwAN+DmAEmAE/zQdOCJhFMoCxwqWoKKTC1z71nEYFWDKmzftuplXtKCM4YkuOeSUAZCXZTHAxKhMHcnkESLzEVfcKAxii88ohhsWiaz5FdhABe8RAq7VZ
wAF4FgPoeZwAz+WI9Mgex7v/PP5nt7h/Avjx8+ezA4BeeOzeAUfga85Ru0hGrGER2DpFcicKAUc5TVE3l4OEgEcYQLUIRAkBW6BYCQF7oTsgl3t3kBBwxOJV
BzSwytlIlFltB2e9A48hOgMWkuUAIngmXli0n0NwNvMIAB8OmDkJ296P66gfb9QyU2H5PUf1JAygVdwC53ORMDSc+XLCV2LwQsDP7gSCAJxWIXIQ4YqIHGKF
ISDkVDbc+xa2CgDWANwV4XNZ9u4K0Bd5Q1V8BnC8OASLwl0EgH2Isk/2zgxI1osSyOXUsapiryE4Y1ZP4xm2LF2v+/g4z60BgH81IPAUwg3nz++d+JrofuvA
0NGxhXd8zelDsGhFDGANWFiVASzCu88UsZyIJSdYEciIs+MBA4C3glOKJ7z+qoWEgKNjVWi5WYo2IWAXBlTCQCk5gAhYYGt+WmwZa2Nn5TZ7KSYA7wXshYA9
5yWSgbHu6RScJQYE4QA/Ly3hgC9vUwIWtATMJsvXZkLQSv9iDP5eic5ZESHlPCyyyBjAFTmALBycYfguLRxZyQB6L1Vh/4pwnGexel7IdKaIxPv/s2GS7oRW
rl2os6+G61nB02FclPvNAsAKvdjCCp33oa17F4JFt3mdHZt3dt+/dQzgXwZo9O7n3p3/8blbc6235vefzc9jEbaOEUngnA6AAWIhaMYAwgCijL2ypDiizV5l
AKMQcOQYKGC3Z2tYZweW+6Z06oie24m4yEYVEffy74BYlxDI5QCqVcBHEAJmAMUCnx4AVELAFX56BsvL88a1p72ndP+IGEAYbKsaAkYAbDOaluiePWMArRzR
DNOngMcI+DE5NpDfKQAvI9xckrhDZQZZh5K3ZABVBK+Gb0dAH2vrFjEJdeL4M5+v8AtJWoB3b0Kb6IDP4+83B0jfEHdd8M47kpDqAfro3s4OGLVAuAYAEN3z
aQFuC+7OBqzdf4K/B0Cr4NqOVr6gJTvx+FsLMksDAFvWsXQhY8bEVvi9kyviYo0sA+h19rA2yxNx5XHEAGZDwDVgM5QikAKeb3Ugbh/I8stYYYCnp6hUElu9
d5kuoRVuLUF42isEUQAgHGY2yietiKuAvQIer8r2CELALAfwMELb/VyLQFf0Ozih7tO5Ny8EXBJsZMQAemoOShGIUhk/UgQSYQaPlKiEpGGFoQrIY3mAEXnF
gN9bhX9nGcCRHD2lCfTqMG8hIFBhyCwa2tu8Ms/PAkh9cYXH/nl5hayyzmMJPYAI4d99cnj73B5g6rP5bw8A++IYBQDejcWqdgzgA4h94mtOH5zFjwHAWzde
f/ycRx8GAPw0vO4qsFxWX9fqhES9vrFW9wVWgeppkzEG0JL3sBjAVSFgqwjE6gRygBeBFAI2GHNn/X9FnGOpsEiH805ZEcjhgA2rCARiCLlnsLxrKAkAaI2H
ijEh6CrcD4IxzZj0qMqfyfB44ekasOlRJbdXBKJ0tenXokiD8wQvgsoAQCAu1igOEGTsoMoAjoSAowLRLKB7y0KQ2RAwq5RZDfgiRiPLzjF2BIjzFqJKJlXn
CAGoatktK//PElQ9OmbQA4A1oP9hsJFnAOirw2y2IPOzA4H9MS0AeDdYpWp8H46nXZtzfhqArjjPwAOA3js8GhCIZqH90bCORzPf7t0G58lZeIKnNWB/KrSc
QZYDeDhh4EjQmvUCPrCmCti614gBjCoWCwFyowygByxOcM2/iE3yhMMjUXIY7+sUANMJv1gpAswZAOitQUUIy1dyvCN4DlFqA6tuZvJOnv4pnBBwISHgSgCg
kgPoVSZHDOCIDqCXb5mpAu7HgZJXrDCAgKYDqAKrbCRxdf/fpzGASuXtiurcsuDvStXsaAi4wM9bYvkJKkPotbA7HcB1GuDJC91EibLVAI6nAQCtBf10mJ4e
zPVg7HTeW3/OSgCatWi1BTYWYIyEQ0/Y+YfFYVHvDeOHBrT/aM77eLafP+fc0YW7+xA28zqBWPD2TDCASh6cB6yuYACjKuAsA5jt4lEDlqeKYcASMIlq5XEh
bB4QF2BYYs1enmK0gZ8OWxblAEY6gBFgi8ad127Pk3I5CLPm6R2yfroKg+4VgbDCFC8E7LHGSKYTeCHzEuxvLA8wcs5mhKBZDmAhoDDLAKrM4AieUULC2W5n
y4DgK3sBl4u+WwTWrwibu/USi7gxewOzDlxzP2FhhBbQMWGWrIvnZQJ2iyYVAPabtJXPdzdYwH7z9gAgHAB4GotlH9JmAtBwwkkR49pufmcHAgu+Foa01/SB
X6VqTofx9LxSOOEsr7tI5JAo/WitdoWsCKQSBpCJyVayGWQYwCNgYFgRiNr/Ve0FHEl6RO+iOsxRJWH8U3y+zBlVoiRZAHgaa1UNxokHsqsQAmZVwJUwp5lK
4KgIxAujRwBQDQFHDKDF/FbCAFbE6RKzvYAzZE6UAxgxgBGz6OX5VRKSRoLoGtEEXFUIIn9/BAAqLOBMqLeIv1OOwVqIqWyiUp0IaFW0SrJr9OwtZhAdI3LH
V+kFFQCWSQB4OOFcKwSMADSezqSzRJqtjh8eoGN5q9VhZBEcu31W6NjOs2FY2+fwWIA/jZCz4lREBRwKAxi1A7RCwFFujyUUjGBTqfCFvqMikBkG0GMroorb
gzBuagj4gNYxpggb+glNUqYEa4cndF6caEP/+UpCcpFAttf1wgt1es+yl0+qDshTelwrDGD0XxUAjsjAsBAwk4axikCscWQBpFEZmNEq4GjdizoNeaQLY/Oy
YCsjA/Mt7BkMYBn8TEkMjiworEk20dMiylwXo5khTpKolN3Sp0Ow2LZ2cwBVH27tgWI1/gaH4bKKQKoBKE8HsFUHlAH5sD5jbEHelQfKATuPsH0GN/yqOfhp
gN4jCOWo/YVHGECIQOQw2CZLYiJiAAFtU8gwgEiwFSwErGr1qULQcACrUgTiaQPCceZawNaOzccc/GEw2Z+w5YNOxyHsO0yAAO1RAOi1QevnX0k6NkgwgGoV
LgOAXn9qq3gkqmJGwBh7Qs4qAwjioHhaiSzfluXJV+RawTF9WcYAImD/2Lo/y8y9uoDk5SHgrAfANoYivLAIBLJQMJPVUBlAhepWeqRai0xxFsXTYR/v8AtB
IgbQk37pQ1Sns3lEbFd1gN5MoY/VK9kaZ9Vha0vyXVjdSvpnUbrN+I5ftSAfBT3WpqeycREDqFRuWp0sos3OE5nNMIDt2PGYzp7dBvxWWJFGXAnCrYUABdY5
hLF8amcJOGxN/6z6FIQ2B7V9XhYAPH7uBbeAQakGC9iPzRtxWOCAWK9fcwQAe5Fl9n6rwC4qrQOVbjAMAB7wQ95RCNgq1ioOW2+lBWCQAVRawbGWkeo6WoV9
XUnbYqSA157WCwVb+1QWz6h5fpeEe63PPxsAjoR3S/KzinBxBtGXBANYgmuCCDpZsmu2FN0Lx/XhnR4MWaEiK0SBDuSUIORUA4CnTlpWmZ2RImBgL0pAZuE2
GADMAuZtEcndCPfd8Lf0DPA1ZK6yyEoHi0hfzuuT64FOa4xmGEBPLuRwmMaDgEUIrFsECCJ5DbWQBgRYMDalOnPoE7/qhj464Hzia5HWZwcA0TkakSN9GqDk
hq89tj+acauw11H1KAJW1MuDVlhZJa9VBX8e45gBgF4OoBICtsDegVghQNEBPAgjDsQi7UVgAuEw2hELGO37NWDcPBaQFYdEESLFlEKOq1rGhcf5EF7Eu7GC
o3RsBMQYY6cygJnwYiYEHCXNZwdiccKpFX7f3ag5vAo0o0IMBFR+VL2czU9RmNmRhObMYgUDILc5gz0AtJ5zX4VdHaB6GOyvsnFlBGZ7psBjpL0e0cVhYs8g
nLhKBkbJN/Nar1nfvwUh4Cg8GYHOE3Y6Rd8L+7MDeT86kNfm1/7owOEhOA2eA/sB4A/8WuT1R/P72oDMHrTDAJ2s+jxbBOIxgFEnEC8Megg/N4fBA/wClFkA
2M93LzR7kvlnRY8YiPPG+CmAR2WfymoBRq1nrb18lJW7Kiw7c+70NX0svvDZzz4LeGbCxQhYogzjggDYKCCDhYer8LkieCcImLkoPOS1r1MYUsCvuGYTfRYA
tr8/FwBAJJwCK9eyZWVqABxbNvCE3VO4Ii6AYNptHmiLQsBREYjXoUFhAD1wBIPpOJ2wGAvpVcTFIap4cwQkWUjNcw4egO4v2IVULRj/7EBe67z1BUogEY0j
mLcPwPPHz+v6C8B/AfjXz9/98fP/7/gqfxTNZaUIxHMsM+8EATAEcpW/XicWiwFkhTLA19xNlgPI8gN7BzJyuiGwf5GUUGY/Y+wfA3/e/qoygKwlm9eKbrbH
76uBpgsAV4KwcuFxlNAoRI8jCjNGzCgrKrCYRyWPkHk4hQDTkrw+ayFgINnLm2MTWQGpLFdSWWiyABATi5kV5lLAq7fhe9d0Nza7T2dTPJ3xwTTorI3lDL6L
gFG2GPQjYBgQMICHwAAWxO3ADmi9gKNOKEoeoBJKtti19t194td2hn8C+A++draxemV/GiCvZQCtoiOrr7hXuNM+79vPfeS/mp8/foLAf3Wg8NaNiT61wXqP
HnPtpVVkAGCkPQgR8GcAoCJNZOVXeuHeO7h0UIGfqwv4FfgnAX8VfmrESh3AKuz1swygog/IcMkz8viWg8FXF4HMCkYrorIIGDMl7IqAvUPifEqRghqOHkmS
zeSxsdY9Jfk+suFYNa+P3U8lYUAY4SeF5Y1Ce1X4TMQG9pvw6QBDL0QViTGz+8noi1nyEqzDwwwD6OkSngFbp7SCYxWnkRjxCAMIB/i1QO3evPvPBvz9aTCA
1QGPlrZkX5Hfs8UeADyCNfFRQPJnx/79qwOF/2pYwKP53oMpPJx1GSIDCGjdWYozpovjMChSPUoRiKfnyASua/AMjsBZY12CIoLC6zZUAofQ08iclYEpAkhU
GEAgbvemMHOFHJtF1n6rXsCrw7sr9P9Wg88sAzgTAkbi/zM5bCNsVsSGssKamWtRASBrRt6HTU746v5eaKsS0HeAJ+1HrBSC0J/FCFkdYWAwd5FzU50QH9MX
80KrluYXCwGvYAC9PCOP/fAqTCNGyOvhqxQAVCHEezqh7PZzj3y9FgC2xUJ9cVWfSmC1GjyN0DAc5pgBwJbJe4SB2/DvAwT+dwMAbwb4e3ynIO7CowDALAPI
QsNFfO9eEUlrqhC0EtqOwtIg8zQKAXtgOuoEckBru7i6E0gR5plX7cvCsqwaeARfsCKPUYA4DCzfUQZGCWNmXoDiJSA5SBkjBSFcioEBrVzjDAA8HJB6wE7K
VwGgyqxBOF+00HiiyMoxqsMCQvRyvTAixBBKIYuGVYwD/J383wNAS/y2Bk4IC4ud8BvfW+AVjuftdYIoznuo0ItAokpdCCHwGoTUIG7+lhA1HLBihQp7tu4R
/n383A3Q11fbe60UPWknwC4oagtbWD/sNk+xBXd/NcDQAoBt2PjWXWc1xkkGAPYV9KcIAOtE+LedEzeD1V4JAG+Iq4C9HEAlBAyRxRuJgiihVSUP0NvvvSIP
77wZ8DcqIp0Bb2Xh8V8GAFcXeijhVDVvzUvsHGEtFSaOXfPVAPBwQFnEcDEl94htyoBRS/KBdZ6owkID+JV9o0Ugaj5XlDuj9NZUZH1agenDWZyiqtMz8Pi9
f1sbowUAT+d6DvI++k3oJNdibZBwQlYQNvVsTlhUwWsxa1YLQy+M2wLAv7rwb88qWT8e2GQA8HSY26jIq61EfvS7/oG/q4Mf//7ogNkfToi4HTO3wGnvnQkI
jFwEAKMQMKv8veHXKmAL3PcO1UoGUGkFBxIChnBO5oBn18oMAFQdeav4g4E2BXQxbeBnCjsvAYfv0gt4JhdQ1cpTQ85ZBjBivyCEgIF1+X+AlnN2INY0A2y5
AsCvDPSAYQ/YTviVmV4Y9hAXAesaMqxbxstVukmwogRVX6sEG3Dbgs4L45Ruc3qIBd/hS/QUIQRsAcDqANJqbH4wnoclLO49R68K2Avhsk00UwQSVcj2IK7V
3uvDs6cTyj2bEPADAH528wbw27t5hTheS7fTAIDeemm16usZyP7nB34Vin4Uj7S5gq0Y9dF8Bh3Q8qR/ZgCgJ/ydkYG5wW7BCIdBHgWAt+BevYItBQBWQhQc
znqg6gPO9AJWC0uKEHZlItBRpFDBJEzLdiQ/8BI28F07gahgMfNSlCKQGQZQYQFZWxtV40jJ7RoFMwW+UCicsFr/tygEfAShHcAWpVaKOjwxUo9RtDZvC3RW
aDl9rNBEARs9OELg7VoVkC0ggBPGf9zPB77mixWDGQJZ0AG7vyoMUMoYWYD3AraAZ5QDqIyVA1wc29uUqgHEW8mWx89/8GvHFwu0Wfl8vfxLdUKhVlGIBUy9
ThMRy8z0QZW/fxrPuc0d/BO/CkjfmjBxD2o+jDEE8N68anvDCt42UC0CqYtDwC2IvsNPy/Cu6Qwc4uqEgFk1+5EIAR/QtWBLYj+PwqkRA8gKQ0ZBXhRivhTU
XQ0AZ7t5rAoJQxxE2fvIUtTAeBUwY/dUAIiAuVEZsygE7IXRGJBmrFvUyixD+3ueZhXDzlHuGaA1XT8IU3SIoXflnFEei9e5pZWROZow3YOduhkMVA8YisPc
oQP1US/gmSIQ1gu4CEAVZE557IEXon103QD+lm75C8C/ux9LwsXrkNNLtvSizj3DehJQdtUaG4X9+3+fxvg9unDxRwf+HvIyd+P53wzG23O2Ssci3hGLMWdD
wJGcUvsc+nNnAKCiRVgIAKzgQuwW6FSB3xE4V5YzPgIAAT1S4gGwCBRmQsAQw78Z7cCn5f+9IwNYkv+vgjdWvj3TLk6pXrVo9hVVsTMyMFGPUkvaIworV+P3
FV/V9k/hfgG/CMTr58skRg7ElWTA+hxA1kYs8rCV9+iBwGqwgNU47x/4VS/u1nznbgCVx3Fvwtw7CAM4KgNjOSkW+xxpeUYslQfy7viavtCHN/9qrukBAP/v
z59/OwxgNRjfHsj37yKjb5rJca7C95VNyWt56G3Ij/H3R8f+3box2gLmNl+QjalMFXAJQsD9XL2BdwK5GQ7SqlZwxbmOqLCFycAAcV6wsk49UwcwQ9goDOBM
CDgrEJ0VhAZxTpXPffn/dw4BM3YtyzAWcUEcSVKNjs3AXCYUPAoAe0/0AO9tesLXxopYtigE7EmyWI3vvRzASL8rCgFb+WRIMJZqK6+KuPsDC1UqoJOx3F6/
5bbLSAv+fhjs3N0IV8JhUasAINTEbhjA1euLCwegePlqxbi3NhfybjyXHw2z57FMLRh5AMD/BfA/P3/+F7/25rVYWmvtsCp6Z9dPtbqS/TdiKSpxRtp7ad/F
rXumLUPdfq6tGm6B1we+5giy3s+rqoDbQhALTEUA8NYBRxgOuCoDc8JPOQF0HcAaRCH6IpaMgzwiA5P92wwDOBsCnu0UogK50c+8lAFkHRFUzzZLE48eRw0h
ZxdNNqBHAeAoO2WJkfZ5XV4I2AIFlofSg0HGtgF6DiALlWZCwNmEZmthjJ5vJFis5CBF18sYmQgA/XAAYA9Ybg7o6j/HQiRMW6sK9xMBjp7Fa79zw6/5eY9n
e8ffmnvtT6+bV4Nxf/58lv/5CfzaY3hgzivEioo62IZYhbFcidPKNtsKLf0F+Fq4dDb32Ia8W1mZD3wtJnmE3P9lhIz/aN7vRzcWPckjDwAC+eKPvgr4EAFg
LyE0AgBZDmB1QGnPeqoVwH3BideJxIs0McHmmQhXHWAAPedSCQHXJBBUmfRRoCcDwdUAcEa7Lwu2kPh8VEmpgDGvtDwrYBwtzjMMYBEYsWzZPrqwgSUSzBb+
CPRFuW8A1wE8yD0DXHbECgEfwSJ5BM/OW5Sj7hKehw3wHEAPgFif63O1LN24tkjkHgDAvrfsYYRNrfHQHu9OmGNLlBgNSOvvxcof7Ktva8ds3xrm7t6Ajv/8
ZO0eodtWfNkq1ujnwNmAlD+b7386rN8RbJaVsIWFhMyUfGLrmIpGZZTW4l2jBdr7taaNQFg/D2elB4APQWmvX7WSK+rl0ZUE+DucEHA7XyIAWBIA8LYIAKpF
IKrUC3ANA1ihFUQyx9LbixkoHQn/Zgs/sn+bYhq/SxUwBgdMBnCyiiO1gpcxjCPgzzuvp+h+CCArKlBQw7rWwnoEDGAmBMwmeBHuuRJWTgkBA3FbN8beHcL3
VSX9owOrEBhUlvfWt5o7O7aqz1k7mt99GACwOs/wxK9SKDCerXWNwNcqcSs/tX3+D2bv0UXjr+Z5fXSM4P0ncCgiAPRYxfYZt8UbfwXgr8DWkfNkXhBsSkpa
hhpuZ86tAvZKsI56jK6lQegV3vzA13zBf3UOwuP4UZeRqJfvaBEInHBrpgr4JgDAMggAz4BEsOadx/4B+aKQmU4gmc5VHkBSgN5oCJi1kGNV95cDvisAYHni
MUri82zhY16rlxuhFJlA2JwZU6kAsBKEYVlydIHGAHo9VyMZmOIwaKcQAu4TlqPiFMDPZwQ0hXoWAlb6AB/GPTIGEIg1tiIQWR2WM+p6EgHBu8HUfRrhtxNf
860Og1m05mBf0MA8/X7zfOQt3kQA+AjBPvLv7s3zajtU/KcBCI/Q7b/xd+6eBQDvATNn3esdtrxPnz/WAsEoMV+VoMjkjRZxLVTZQjVHGo7D6I2Fiq+6gq2m
YO+8fP78/dGF1c/Aea6DoV81BHyDVgVsaRWyXtQKADwIS1sFdtpa6yLB+BUMINPHVbBFJdG4zNxC4JSxFJbs+L8kFHw1Azgr/6IUV5TEi2IMYHSuOgDuWA6g
AjYAPTeQMWJAXNkVMYCHwABGgs4RG9cXnxzgOYIKkK3wuzkoIWCLKWBtwA6BJfTajrFuIh4DeBihdg8QwmCW7sbm+omvRRFt+PSGr7lUCgC8d6FbjwG0xpZ1
Thhjty3CeIC4XgLnXz/B3iOUWBsG8AEc/9MweAoALAYIvBuskwoAI9AVtfRSmToI65mSi6WsZSxcDcIM3o0Qf/ucbj/f5Q98zRd8iEyrG3hW/+8mhICrEbJF
d4zSMb0HrskBPILxwGRgmCyMJ4av9GCvCQCohpezDKDl3FRnL2fHiCp1o1xm7/PLTQGAqzSkSvJ4I82XI1DEKN/o3zXh7TJvBcg1t0ZiUVaPd0wwgAU8B9Bi
ABUNKc8TtzYNr5AiYjyZlI11zAot78UDdhVxocfhMKtRq7HqsIhsjHidJtAAxs8GALZVmL0Onapd1gPAE7ygyAOA7UbphYjrz2v93+anBYB9F4o/mvfxiV+L
QP6Cnf9nAcADcYcOFQB6PVy93DQWkvLmqOrQZgAgkAOAzFG3hM7b8dRHH3rH5ZEC0L7nwxm/9wBUH8778uRgPPbmoV/YglcP9Hti1ay4jAlBqwCwglcbH+Di
8LNC0Ep3LQTRDoUB9PYutWUsY+ZV6SQIn1sKCN8hBzDL1mXauqkMH8CLGeoEGzmTAzgDAFlINOp8ACP0C9h6WSoDaIWArYWvX+D7ELDXK9gDSkyhHgH7qLIC
0cKo9J1lwLffsCwG8BRA32lsMJ9N+LeVP/mBr0LE1XnXnlRJMUJvkadvgT8PdFrz6WyYvBbI3bsx99H8lOY5tH13e/BntV2DAcr6+VPhF5Ad+FqMc0ArboIB
whkInGH0VjOAGZ3BnmHuixpKF3L/bEL6/2redVs13MqveEAdYhTgBrvziFcFfCPOlNfaTalM9gBgHQCAXoSjDwFH7RijMLBajKmSG0DcicNjfBmDF+EFNVev
IhZsZx14XsIAXsEGqmHf0WtimoEKA8i8B2XwZVrFzVYAK8dknlkJWDDGAHqh4YqvcjKRxEkEvmB4kQe4IKwlBB21gvNEiA/ihTNJl4MsksUBPAf8amnWTaPP
6QN+zZH6q9mM7h346wHg3Zk3Vvi3N6uK+EiEbQ7Y3UdggPiHnEtbhdu3UeuZl7NhO/uwbx+a6eVZSpIVtcK5bXeLAi4DVAwwaK2BFZpemgLmrgSAal6XVXDU
CpjfYVcLf+DXDiMP2Zgb4lzqWxAi9EKyHgC8QS8CYa3pomtYDQC9XGc1NzpiAaMQ7Givdm/PrgF4i6qJWQgYQQTDymGtV7B5r2AAy5OvV/Vi2eczDKAn/4LE
IjZa+JHxgLzEW6UC9QjCSiMMoCVBcjgg0pM/sISgWQjYWvCUHpUwwKcXAlaFoL3rsrSyPGDtMYCns7hZEihtCLct5PjA3/1X2zDYjyAMfHe86QqerGz1983K
Mx3Qkq/b7hx/deAXDmPTP7c+d88DIICdl1eMz1kbTvRc+nu/Gd+9BWveQULBFVqLxWcCQAYCPGa774fc5gD2/YUf4O/xb2t+f+BrysDd2TO99fiALyfF0ikO
gwVUIhLnQgBYEOc4R04vSzPy9vdzcP9jIeCaZABVnFMT/61CSPepYPCKEHCmc4cS2lVzB5VzjDKAKmAs4rVX6AUOUQVwJMZc4De1P8jkjhhApq91OCHgXgPL
6zQSMYVWFTDLdVSLQGCEq5WeySy0W8XPeaFqL3zSa+HBAT49m9d2A+kZsB443jsAGAGiGnjYUX6gEv5TwGIPAC3g6z3X9nt3B/xF4e4DXKDa2zwOfC2c8cBv
G+rs54v3nZsTKq6JUPEoAFRah6kAMGJ4vJZ6fYjyZrCAH7Dbqz1yRCuZ76cYxszmi5dERCvay/q1+sRXqRslBOyJ3h/grUUPxDIwVi/2DACMnlHUBQRkX2Cd
eurAf9+G/bsKAF7NGKr5fmyxqgJbuKoIxCs7tz57iMc8xOuPGMAoBOwxgKwXsBUCLgEDaLVvq+BFIF6o1GMAlYq00wlll4DVU/NiWLGI9RyiPsC9NlxtwF+b
w/aj+XfLhB0OA9bLl1iMWCGLGoLPsA4mNcH61yDc3N9HJQDQqvD1QkNeWAeJhd16jqezvh0G0/5JwuilAygHCYUBY0LQKgN4CI5vBkB5rM5pPM9+rbh1YeEe
/D3+3sv/1IDN7ud59J3TeO9H4DBFuWPZ9oBH4Hx7wNn69xkAwyqGf5F0+LIRMwb4qsgAMsZOeT9PqeolZNelALAs/q7a/UMVI2WhDxCvS1EhZ2LSSC6YSiEI
C5epDKDlrUdFG16YtQSbfx+msI7XM4A9e+H19o3CMKyart9orY1D7QACZzFUO4FEHnC7gfSs3IOt+1MEgMVghe4dCLo7rJjHQEJgABV2XWXoKwkNejIsj43+
xNc8PKu6l20GQ4sveMu8aoTFegmUqKqxLTC5gbdvZNGNQhhcteJebU83oilogaz+Xm4Ni3rD15y/FgD2eph9WsW/8LXHs9Ue8d7NxXsHWNv1pz9P3ze5z3m8
G38roqPi6blCcGRPxG0u1W5TQE4GhjkKrOjDcsAypgLzK8O6ZcVxPyYv4Nmm5tYxb0JhAKPQLQsxs3OPeDRFpKpZJ5Aihor7vL2IAbSAZy9mesLvmWvlHkYM
oMWIWAygyoD2DKBXBKK0fkMA7FgRyBGAnbZ3ahvmbRd/CwB+GiHganj+Vss3qycwC795xSjVYcAZAwjwXDA44T+rP7G10VnfiUBaZm1UZFoigFmd5+29D3Tg
9Q5bYLp3UAA/PzMTtpzJAZzta65orVkgul8XHs+rnUMt6HtoC/6r+fkLwH///PeNAMDHvC34NbfwaIBdO3fbIqFWzqY9Xn/clgm94Wsf8N7Bjhj4qA+wur8c
0ItArOPXhCMQsYBWcUcR56IKAGf6+P52IWAm7TKSc6eGgEcZQKUIRNW2UgEg05qDEfLxiiO8PByPAbRkRqyKWMDOnQLiKjgrUdkCP1aYwmMAvVDp4YRvvXAN
jHs+nXDGkfh3JMnAhKD78FAL0h6J7b1O3We3IfQbV8sYwglrnvDbb92FhdCrcGWVsBH7xeazt6j2YBbGeO412qJcRuaBK5qjI0xDL0jrjQ0Eocke8PThUE9a
p5JIRhYAFsSFLrMAkDE26KIMUY71rXOcWomgB/j7A3+3oPvvDgDCAICfzdxsi7F6Pcpej/PRzq5nhD/x/+tc/ht/6132LQ8/OgDY9+K22g/CWRNA9i7GAL4y
BFwJ68haZoI8myqMO2UtYLnQdeH68hIdwEwxB2u7xkLADNQpotEMYGbBX6Z90kFYNqUTCPPQvCKETAgYiHMAqwH6ojwUOB6aVQgSFWhU4Tn0EiIqA1hEYFfB
O4EwAW40oaEH+PsPfpU4+TTYPit8VR0G0PNkT/CK2GowbJUAqyh8uQIARlpb/TVHITKIm5V1nSp7WJK/98JLJ+wClRN+isKH4bixzTpTwGYVZllVrYfAPLFj
1QRTfCfPvQWBnx273krLPADcfzU/PeA68bWg6jH//2gAYCvH1AJA/Pz7Y67/iV9bFz4Ez390zOIfHQDsK6Wtrj7oPmvlADNAiASh0e/HI1XAQCzkjIAhRhC2
ZQAQiHMB3yLM+24A8KpwcyZPMGIAlSIQJNg/YFwEWi0WiULAHgPohSm9BdYLq2ZlYKLqMRih354B9Cp9PTbxCgYwCvGqfTsr/OKOO+z+p22nCqtP7aexYN8d
Fq90TKrHip3CQqiEPZRF0QJqytyvE+ccAXoQHMiIbUCw9nhhOM85heM09I7XAV+E+gZbY9AqTAL0am0vt9Vj8YG4FaWlGBABApZ4H+VrtfmCD2b90T7wD3yV
lvmXAQBrMDeBv9vX/atjDlsA+JizHwD+n5/n/6+GAezXgtoAwI+AAQR+lbixupGcDfDtJZWiXENvv2IyMOjW0DPBAFrzRcnzi4p01HWvJtYQBE5VHVyXhte4
qwDgSLeOkvi8mgNQkgxgEcCbOhCVKuDVOoBIHvcIgFhfQHES8BTlAFpVZUwGBvB1AK0ikMNhIRWB0hYQHYQBZGDQqog+CADsQV5ffdgyCH8aDOAJP2fP+gHi
HrzRIllENqoIxyyBNw5jQ1aAXybUAnFNYqkkRQBqFVqvXm+jUBrfw2GOvc25LRKxgB4CtoZt+ApTc8BXRQBZrxRGKHIOIta7dxZ/4G/dzBb8tUzhH01o+Nat
VW17unsXpv1X8712DewZwNvPEPO/f3624Gs6SMss3hoGsK/0P7vPfcBuSdemnFji6GiO/1h3DrKeKI0esnuqxwCOgL4zEQK+ip27nPl7FgOYDW2s9NIzFb3s
exaDB9ETURe3kSrgqKrvEBhA73NWDqB1fARh2L76t/f+oy4YFVpVLwI2zgKxFVyU1Ko0jrp9RKHdqNq3dotym8P3p8HiWQDwry6sezqsnVXdGrEhZXKRU7X9
Xh1RUFqRlUkG0GMiooKKkfQUBej012DNCytJ37pnK6yvtKNj+YDeeqaGnSNnwQvbnQYA6JUK+hZy/fNqQ7kfHePWs38tS/dfBgC0GMDbz8/9989zFPydEtIW
gDzeay9zY6VztAzgh7MPeHqaaO6h4muP5hOxoHoRHMMoZYo5hSrItwrfWOQju84wkelv1wmkXLQgZxZr1UtXGECW4ByFfplnw6qVsyygVTjgtTnL5P8dDjg5
OlbOy/WzulUcTijK63EJ+Or5xfDMI4Yuyuk7HGbxIAyjx/opQtBeqLcHfn1ot29t9Re+5v9V6LpUEBgpNewI8Obr6gJXBKCkLp6ZY82GXljbwgpfhJZJ3Cgq
BRGQUnKeWqcHhJmzukpUIwJxCpsfEwRWxZAZCLBa9/XXf3dAQHVA4M14Lo+cux4A3h0AeBgA8GZEAj4bAPhgCz8aANi3LmxzO28OG9myvi2wtfYBS0+zv+/P
zkk9nO96/ZazkkpR4QYI2PPGxCmyfyMs3kiv4ZF1Kr2WrWIA1W4dM565el6l/VoVzqWEgJWFKtsK7nAACgOLVkeOqJOEB2J6VfbTAGwMAAJ2+yHrvqxewJ6Q
MwQG0JNjURjW02ApI72+qAikEODXgr5HHs+jmu8/+FW25TTCMW01YcR2WL9nm6+3WbPqNFYBq6R5RCz9yKLniR97QE3pPeoBNG/NYLmMJXnNChPCQl8Ru3cm
ACC6+d4e6+44g5lqa499jMJ5aO6jT4sAvhYoeSkT/Xzpw6TtGnQLAKAlw/RgDdsCrRY4/egcvMfn/2z27Z5dPB0ACAOQPa69zwHsiYUeNPb7zCM0/liT2v7K
nqRURdzVRcm5O8mPBfgUIDgzRlc5lbPMoPzdj+RBVwLEktwUIGwI2QphEOZvtIgjOme2rF0BgErIxGLwojw2C2yxAoqoCtjL/2MhYMDXFoz6VQKxEHQUAvaE
phUQWGHnU55NyOZRwfdvAP/T/Pz7589/DHbP2kz6ZGyFdfFYGFVeIFLWhxNSZeFPOEzSyLmROGd0jSMMIAgIVCMUK2Sn+vcYsYGnsN48wMIZAMBWdLp/HkcH
RM4uXOgBbEursQQArxpz7h4w5QqQ8ES423u8dYxi6QDaj8Zhe6wRdyNCUrvPt4DpUQl8MxjGexdlaUEdDDayBYA3AwC27+puMKgtKP4Dfxen/IGvRUWA3T/7
CNbfcxD4WaH8cwD4QYyYZKMSo07sJWHkj4tDuyvYwFFwGTF0LLlaCQGrgKyIbAPb9DLSM5EIZ0Hc3/EwWLsIAFb4Gnw9oPKqdC0RamsTKMYm4IGy/vuZELDH
ACo/p8P6PSp4Hwv6nwD+b/PTAsA/8bX3bp9Q7uXWqN4lm3MZFr4SVs0DZAoQUxzCGoCzKjiBJQCyMwzgTMI7kOs+VKF3RPDa+PWf76tGvQ29ryq2clAPA5hV
xN1ISuAs9h1x+hBl39vZ07FkQKLvUXtznBVLc64t5mjDtDDWwBoAwLMBjJ/whZ3bvL6+ursN0baO4wG7AMSSgTqNd9Szn390YNJTjLjB78hkFa1Zwtp9B5RT
ZP2ynTxWMW9sTVSOuTRn8MoikLL4OKpINOsIEoHFbAh4pAp4xbNRc6rUKmCLxbKqeIExHcC+8KOAC0Fbm5oC6KxwcgkAoxcC9gRNDwKqa7dB3Tvv+7GQ/wng
/wD4f38CwDb8+5ezYXkJyiWxiCi9dYuwCClsG8uBY6FfNncrYQYBraI22xOUMYBeCFiRd1EiFIwVBLjeGqug7pkSa5P2RKf7n5sBAE8RAHrsu9Uyrb+mO/x2
gB4LWB0GkDHTpWEH7w5D1+cAAl/lps6AAfyErevXA7rTAN4tAPwkABDGM4wEob1qYotZ9MLph/NeqjFu7g4Q9JyPiOHz8gmzeIatkZezeSMg9UP48JXAUEkw
B7TqWuVzTIdnRQhYefBesuoZbCitV9kzVBlwyIBgMZi2QwB6xQGGlTBlPWgDeAjYYwC9Xr0zIWDWDu4wNrBe+f+z8/rvP4He//wEgQ/2r+/uYQEKFqooQfgi
AmIlOV890KYwgBGgU0O3LNwCZ3wiYCs9RlMpsIjWmmwRiJL7FwE+1sqSMcFREn1xQmglCMXdgs19FQDsWb6+A4fSAecMwoO9Lp01bk98DVHfjeus+Krg4IWN
vdBuv9a0TOWH4Rxa4WJrnS4OiI5UBPoOKn3BzIexTt8cpjCSkVHkrtQWbaNdOby5XJ/F2q20KxjAFWxXRj5GYfUY8CzC71RQ6g0uayC2g7lfIG/dpPTAgHVt
/QJcnOuAM4mtStZsEYgFAAt8oebD8cqi/sIVeoVuBgAqIWC1wOOh0N8uuI9w8L/xa9j3r85D90A1Y7hHGECmU+cBhyzDp85z1q5RrSQsAhBUALLyHK8OAav9
dAtyOZDZyEN1mLwCv5OMlwuGhQDwdNbWPlc2YptOEhKszhplhcvbnF2L0bt3LGkPAHvZmMNg6npm7tZdy80BgJXMmyiH0gNVVj/lvho5AoA34tgo4XorR9UD
fpmWa4AubzWaSzxbKfwSAFgGPpeRckHib0pSNISQUBE8cgSfQ7cQlSCE1y+MNyN00l/TCV8iBg5Ia+VZ+iotJtpZ4FfWZgDggVi2xcsBtLoTnM71eOLW3mbS
TrQe8DGAaXn6D5mW/22YvT+7DcZr6Wa1XDoIe6Toa1VwTS22IGbBWhFB2GgRiDc3QeY4YwCRZPZAHMFMCFhNX8m0YlM3NhXEK+xgNdgzGACwQtNQ9dI2WgDo
hf/uBkOGALBaQBfkXvvv3DsA+FfH7LdgrU0N6fXzPjtWsQWAMK6xrQD+6Jg363lEFfFMF88CzD0I/AgA4GEAwIOs51Vg/VSQp2AKtfAD4jpSBz/7NAA44sVf
xSAq+TGM1fOOy5KrQah+BIxadcKYMLzE0/BC7w4IhLDAW5WrVr7JaYCbtsJPYSsO49xeKzg1BMwAoFUxd8AvbOkrm71wbh/y9r5jAaZ7xwD8B/9/Tt//wd/F
HX91HrS1MXwGzoHq5ESMXlaKRGHdswwgA3Q1AIsjDCArPAFiHT01t08pFqkCy6U4yErYl0UwmAh19N5ZVwRrDTm7f9cAAFpAwmMA+6KoqI91FL5l+nH9PVif
7wsbWobyL4MBhMGEAXZemye2bwHAlnn7cNjCM9g/SxCx8ippTweItnvYDXGbUs/RbnMeATsnsRIQGDFuUS9hBT8wh/MKILcMIL6yF3BGw0pNCofIADKdsUwT
eiukUR22w2rF006kA3Yl3UHuA/AFXE/jPnuw10s9FOJdRSyCJdpsTXDA1+7rAdAzQsB9CzwLZHpg/kezOP0bfxd3/J+fTOBf+FrN1mt99RVvCgjLhPmi3DYV
qKjzWe2j/QwG0CsCyTKACjtQBta31TmASkg540RneuxGbJm1XlYBqHqFWT2jdToOtZW7xnQEoxzHKPzaO8Bt0UXL8DNVhRO+9MqBWL6pL8hg2o19+PhwAA17
bn2V8AG7Ew3TYj0MINvqGfagPkpp8qq1FXxRwfObFYDmVYtXcq1PMQYAM179yOI3AvxU1pAlfJfEoufl9J0Oc1Gdc3gJ0r3sSr9g3cgm3HqgMBYhS7T07gBX
1joIJHxYExuX1wu4wO+i0T4jQBOCVrQHYTCWXm/btrK3XQD/+gkA/+9PAPg/PxnBPgk9qlCsg2ObtUdSctQq9IpUBCFRVd4l87mIAaziQjzKABbw3MGSvC92
/Ai0MgAIMhYYq6w40BEjwXLozsBJrkK0AcZ6egZslaXndyBuCXYn1wkDXAK2/FOfp3gSR8wDoKzY0Muxs56vRTZYBTtMaorlBJ7geay9w3N0QPbxYzG/ihQW
S+ViTGEWr9QkIFRZvui7I/qDT2cA1RBUptiD/b0Q1jBTyevlGFj5JN4Ga8kL3DrgcXOATwnCED3I+zTYshYo/gG7yipqHl46L5ttzoqXpiS3Z1vBWTIwVkFH
FOa3Fvt+AWpDt58dAHzk//1lLPieRAEL61nPqIpsOFv8WP6Z2uUj2w0j0zWjEOA5wgBmxbMZgBsNASvvgDFzShEIG0uK41GEkBkCVlCR4+i1Ba1NzaraRQDs
rLCppwV4dwBef34LJPYRAk+mxFs7rR+1K04x9pHDGF+Pz7TX9QFbDsaTgPGAIBwGOMrHt5jOHgAeAZGCASAIXBcC/hb2Mcn6zQK/TA/gaEHMMoSAniDuTQJL
tqUGXmyfxKpOgtPwpBCAqsekPgwQ1rc684RRe9X+ewceq+FdHk6IpF9MvXJ9YFx8U90U2WbtVZ61z+Lx3zZ/70cDAB8t3VpB5wq7SIbdbxEcFyQ2hqgIJNu2
jOlkwjhnFRm1qxhAtp6MMoAg4B3JdU7JATwwVgSiKh4wTUHF+vcZ5WtZLOJhrHs9ALsHa4pXBGLJSp1kvfIiQB44qgGYZELnWZknOA7zQda/o3k+fcGGl2eY
ATpVIFE8Vvjoru8TX+VvquC4KU7wFSFgJNYphbG7pEr4IzmJR5O92QBWW7wpHnK08QO8CARBOOM0wFvUnqo4zJ3l1bHm1Z6O4GlQ7p4eVS8xY20AbSunPsem
zR/8MADgDV+LKvqF8NO4r8dEh7HoMh08D0R6zI7KVtzxVUOszev5E39Lt7TCrf9pflr5lyPpiTKWNMMiVWGTh8hSeaGIaJ69mgFkOXWz51RTTtQQcKYVXF+t
fmKsCISNS7bhePPsdMBWDUJY1Rk/lhahtaZ44MtyhqoA/moCuFikQf9fFThlBYktEBhFFI6OofyE3xZO0dLNOgceA9sTIHd8LWipZK5445Ix4wz8ZQEcA3Qs
/+/KYpKXFYGURZ9T+wGrINBbwDxvkE1GVXJAlReIvGlPgwvdwgbYSch9dd3jc58dCLrh156YB/x2bp4yfwuK+iq7HsC2odt+YW+fy2l81woRHQG4vHdgrpVu
OLu/9wDws2EBW1kXS2BVCedFQCIK2xVhg850p8n0umVFSisZQBCgD+jJ1UpfX9Y6jnUEUqqAZ3IAD/BcsRHn3VpPqrAuVgFsRaCA5QoznToPAAJxJxAlUsHY
TDggMQIuDEhn9kSrv3JxQGIL/j7g5w8yua7Rfd4L1wNfO8vcBEbPExZXohgrcMsM2FuFreRjfxDPmbGBQL6zwOznslIISIC/yMvzkoKVTdML+3l5fCxEogqV
1o4u95i39qfPe2sTmNEstCd8UeQTcSufHkz2xTB9yLnvaWkp6t/wa6P0ArtLwAlfSqEFcH92QK7V5vrLAH+9gv8nvnYsqeLYroTJZmFuEBZPkY3JMGGvYAA9
IBatV96Pck4FHCo9gzMAUAF/njZoEZ6J9buzY+7uxn14fVhBxuQpsGGKPqsFACMdQA9wWtcUsXaslzLbR0YjEhkQz6rte5B4dM+R6fNZov2jAvUQwLKXchU1
MjgNEJhJD8vIZ10B0GZ6BV/CAFbBm2T/n6kuVIo3lBcZbaJsQlYCANm9HcRzRMDaWZp3p3HdJwGPFvjymM12AUCz+Lce4iN8DPxaUAHEMgbFmeC37rwWW9e2
EupBaT9ZDvyaJ9JLrfRyDcBXbb4/8atAc6vT1zKAPTtodR6o4ILN2Y4ShTBXsyFgC5StyJV5NwawELAK8NyfTF5pdpPOAEDFEYj07SzW3konKQ7zdgcv8LIE
hDOMV1RQd4cfAmZ5elYo9xTZPYjAjjFlWavC3xWJqIKv8mOHEd3xhJtBgLA337w56aXxeL/zom4WY8kcLEAvhlJCttaaWoX1821kYDxAVwWvfRVqVuluhSUE
eF5Y/99eFiDK3/PCC5HQqCdBUho2rnQsoreYt5+7w26+fhKv1wOgfYgFHYOHwCuvwQZz65jHvkjmIQTatzSyACDwVfKlBYC9FEt/vZ8N6/e/DQD802ASf3T/
720mgC1GrbBzGfYOwiJXA/Cjsn51kgGMHL+rGEAIz42B7JE0kkIWfnbujJwShPdeEUs7wRi7vbix5eDd4ef0FYNtU6uAmXPPOlVE3SqidZR1BmEgLwvWZj+P
gLkCcZa8vu+euP4Ndjs6JMY3m7dMa5B1LrJ6tnsh7CyrNlIJvBrULT3eaA6gFwKuwSKmdhlRUTpLZGbMIAJmzgKAXjIwqwyMQg69B1ZgizDfEBdDtN5cex23
LmRzGiDTyntpr8PLKbQqmfvm53fEMjkPds/K/wN+rVY+m3vpQ8B9z+DHPbRs3acB4u8dSGzZv5YB/DQYD0uDqsBW5gfiHsIZVjDDkLPvKHmAClsXCatXAVSp
DGARN7VIX846ZkZMO4puFAHQM2ZPvY5ItqIGzp3H2lnsV98ysWfMLceYMZ8VeuiUMSsVsWD9mTiflz6jhGwzhR1XWhWeWRQd8DoitelCN9j53z0Ai+ZJRawe
UAV2MZIWuyPuOqIoMVwd9s2ISb+EAWSgrQrhmAz4G2EB1ZZJIIsREOcdWErnIKGlPoQLhyGyvJNWrPmGr9W1cIBoy6j90QGiPgTqddHowwNnwCB6bFrLkPXv
xgsL90C1BU8IAKCV4/X4bFuw0ffatQo+vPDvHX51YOS8PN6jtaAdDigGAT+sMIQBjeh3LATMQiLenFzFAKrOpdL9Q10vWEUvyy0ExnMA1euHA/LaeWJV4p8O
o+ad10sfGQWAWTatBKxmtJZHMiYRy5fJ13sF4Bu9Bg9oWfOhZwZP2G03rXXqJoCrSDoK5F1EIfoewN6MCBEDgQr7lwHdl0i5zADIj4EBFYWFvf6carxcefiM
NVSEnM9g4WBq8lW8do/tqWSRzai598d4MGp/dADQyr37gJ2I/ZB4eXyvrXBtwUsEAHuWwWIALeDRF6Ocxvi5d9djyat8NtfuFXT04K8v/rDAn8UqWELd7e8+
uo3y3gD7SBhaYZjUPFk1rwoOsARiOZBXMICRc6kygAzAsirKUfavYq6Ip52rj3nSj+ne4fHmprfWeRsfgrmg7B81waTVAOwyJ95z6lkUKAvgvp34L3LyO8DX
NnheH99e+eJEDlxlrp+F7Ptq5xNfpcrYeGIgUGFZoxQxCOvfMrC3AgBGoJBdvKrVNUq/su/0+lEKCIzaF7FFwGNYPADYAwePmfPO2zbP7huBWwLTf3Rg6LF5
/Au/Fl20GwY6NvOGWJbhbiwmUYJvLxPzON9n8/8tAGxz/c4G9D0mfB/W7YWbW/DX/7vfQBVv0wLy/fP4A18V9y0m8AgWCAiAhTFZirZmdFylr3ZUaRvpaKoM
YORVqwyaxXYyHb6oCEwBtkrxSLTxWW0Ifxhj+LNj++6wc3qjzbSIm68KhthnsywbY+5UUDf6t+9uVWAFrf+esHPsvD7vljzLKrFx1o6uL6aM+ilXvJCRe7Z9
DD7wQkAgBtBsEQaoKvpqCYcWI9ShgsBMLkm0wUVA0sqjsBT/o+dnNQIvhCn8V7Np/KsDgFYl4K0BMjcDZLYA7e5stJ4Idi+8bIUE2py9swOJrQzMo1vHfzoA
+FfHkvwwQGG/cTLwF4HAG/7W2Gr1tm6I82j6lncMfCkgxWPhFKmSiInxWAOPaSgBAGPgejUDyO4xKgCJmD9r/GaUEDxhYUv/8u44MF6VupXGUEU2j7FvM4zZ
aMFElk38HVm9q4CgJ8rthYirsScd8FuaQpyL0doCMoY9TKDiDiZfNeKksqhH1Dt4qO/vVQzgFZMnSvD0JFT6EIUHOFjlmMIAqjkkUeKy0oqOVfpZm1BfqdVb
zxT+0QC/f3UMVf+MH8f9o/ncYbCAvXh0n3iLDly2WlTt9/qEdODXMFevF9guQnf8Hc5tK3p/dCDP0vnzqhtrgl0rDRBtczNv3Y9VHNLK2RSyaCqFIh4Q8XLb
ogRtkA3Bex4VWms1CBsAiJOpMIBRe7zoOiJQqLwHCODWY7lawNeuZ700kRcCZkVtGXZOyZm7eq9YxSJus59HxApagOzsQGA/rtue9xnt4JIAOx4zfRiEkBIF
qbD7KUc5r1VwghWWkOUbvoQBHGUG1WP0zb8P5xxn91Kthbmne60Qyklo5BO8ibniBat5BpHXwxhALz8jYgrbnME/8GtPSOu7Hw4A7NvOWf03+/d8dECzB4At
s/d4158Gu2GBTE/Uudf0s0DfmQR/QFypeW+YQAv8eZpbpzH2vQb1SI6TSLSYhZkBLl5tnYt5y0qv7iJGBSr8XETGQLK2kqwQhAHX6H142p3VYWn6YqbeoYmi
HYrUyQirVsHlOp5JMmyQt5YVtOZLz7JZdsLuNayCQM+xUyqET/BCsIiMAbjOpgLqhtm6K+zjwoHDQjved1pgZyH2vu9lLwXCmIPMgsjyYxgDiIHPgQxIBTB6
+RaAXWTSgsE+PGkBxz+MzxZn4yrGsYCvGmNeq7hbBxItAFgNT/QRAm7z+3o9P0vLjDG9IOELa2Nvmc47/BzP/r30Eh4tu3kKrJrKUqrgJApxREAtGqcgLGQE
rir5dyX37/2tBqwh4FdfK4UgSmHDGYxP63Ofxs89CfwgrtGz4PAZzNW25wFBD/R/Gn9vCw9v4CL5jP1TQVR1nEJlr+3bkUbzWW03GbGEqi0BkB8XDBRVHzAy
1lao4KuUBsCbmTOBUAUEAuOhkBFF+JlWed5A98Q9LWaq/96tA39RMUMPAK08x/b3d4PVa4/fy8x8ws9jskK8FisSjQXlXaladH0VnfffNkTfXuPjebdODMRF
FILnq4BAOAAoAqIqA2hFDZTWcRCdP1bYoTCfRWBJs/mKEECdx0xbki9Ra7SaWK82gNs2AgRPx3lu17GKX3v7siLLqP84YwEt0FSJgwxjfWtBYPQMMgLnlwO8
VzGAnleQAYKWhl6UVxQhfg8AKgKg3t/ZIrq6qmxUMoflF1rgwwohtzmGUQ5b/5yiCrADX6Vq7g54BOwiE68DwBlsjDWxOY5sXhY4KR3Lzd6DVT3c52X236vg
uYIVucpTJpfiASMIYKoE4FnJrfNAVQ3AqnftQNwuryTup0CTx7LWlzvs3NS7Md6tjhz3gMlekbe3Qdu2KATrzce++PJBJPQC1B6BwxzQ0XU6YufgzOUinqeS
+T4zt5jTJj2TjzcYRIXczAneoxMBaLMGoqr8XoUXehXgGz2GQp97m1bUP9HKMbzBr1Su0HqXHp332GvheQ3grSpdGAuNx55kWz1lAXoECiOWrAeA7f3ejO99
iAwWnM8xTSu1pSLLrasiI1mh6X2CLNqALsFifQfB2FUkgNj3+g2vL6Dq81WjfD6VzR7dWLZty+7jZwD+HkzgaRADFXEvbo8BjNJE2DiP9vwirCMgOERtfai0
KmT7lCKg/VQAyKoLa7BARl4He+DRMTJe8StB3yzrmlFhZ4nsgC9PcyAvkcF0EuGAiR7UeWD+BA/3z4I+9j0mqWA9j1ZW4QwAYJ8H+zi+VZgDxMnMLKePhYBZ
3pzS5ox54OzzEXiNqpSj58GcJxUAotsYrQ2xD/1aDKDHXp/iZrPB3rZn7jtex402BHxDHDlgLVdnumtEbTz7/x6I9Uy99V5NJ8vWEgwxfisYwHLx4PFurhje
hQL+mGbfaK/HV4dOyuDxq7jhZ8Ai60erdllQ5H8y1YyZEG+9aFyrYNDTRmwLSKyCEes5PBZWJrnANK4yfYbZMRE4BUCslTcSAo60tFgIOGIAqzCmIw1QSyy9
z+X7dMDfKYzrZ4/xbdsUNrA6bOAdfuSpb6HqsXEQ1rLMWm1V3Z9k3nvHHOlaE+1jGUxDsc3Hmw2egjENqmySc2ZxfFfJgRmB7SpsmOpmD4y36mP0ORyGcGYy
vWpDVMFgu4D26vU963o4LFJfpKMywgqgi1pBqsdg79/ztLM6gF7eYwTWlKpeFUxbxRo90FN+z/JVV/Wv3bZt9V7utQKtwbrW6+4pDqXaolW9/uqs0YpDHGEU
EJZQJbYYJrqMAcyCjbLgZbCHNusB/87CoVV8XxHjWgUwyI6fAQAjk5ONmXd6f0pvyKijDQOA9w4IHgTgjLB1QCymrLasYyHdbK6g94xZdxGFxY6uzwN/HrP3
GYBAT/5lxsHdtu0VIBAOG9iDvz6y4bF7RzCvrc8ra62CN4rzt5Jk5UYIC9XJ+1ZFIJlBwxDxFUxP/YdMUg+U1eQ7Uvq3rgKAuBjkvxMYrA64OvG1Vd+jiOAh
1t12H+k96yPxjli4dkQC5hkh4AicRlW8lYBP1rmj7UvtiTT/wK9V6lbBUtSCcod4t32X/aU461j7u76l3IE4IlWhhYAZATHbwrCK7B+CtT0LFEf2uvpqAFgG
Bs4I+APW9KX8p0/a6P1VMtlHjrn63dVv/uwjeQVrEW3Dv610TNt+rm0xd+BrXgsIAxap/5dgcc2kAVwRAmbgklUze8C2d4ba3OQHuPur+WHyLlnR5r2Gbfsu
65rSY7hNfbkFxzocZgzCWuatr15uIWP6mAahUuWrAsDlBMfHmw4WFfxhL45vBQyzz7xefG2/26JpMVxtr+RWY8vKB3wITPf9Lb0QMQNhmRAwEOfWZUPAWTAN
EdR5Y7wEi/1pbCBtf962R69X3JHRpdzr2rbvun8UYT07ArLnhl+riyMgqLRnKwIIzO49qtOW1RfOVgZ/KwCYfVB7cXxvYMiA4gZ6uUUzAoKe1tYNv0rIPP6/
Pc4f+JqLEwElD8iBAKsoD8+73+g6IvZRDQFnrp1VrJ8dg2EBwNXdOrZt++6OrcUEtixfD6r63EE48xHOmpOdS2Xg/pAgpzIFHsv3xKsBYEk+sOj/N/D7ZwDF
bfGz8xaxE3ZIuO/cYkkyPApFbo2XHc3lSA+LVdYCmpSCwj6yZ1QCNmCkj2+//rQArv/dD9i5f17vaWzgt207tiY4svQDre5SHrBaRUBcRWy9BPw9AwCOAL8V
un3btv1TwKCXXN1KyLSFIF47sQdAfKwJhzO/rBxADxCyoo5+E2BVtpm+wdW5TiXnMXr2fWVvD+ZaQee+D7XVscParPa6tu2fDgStMG+b3tLLx5RgLkXOLEtt
urqANKNgseoclwBApT+etViPSnrsBXLbXkD95GpPTNqrGn5UDj/ASd932GPYMmHUCAiCAEYEgNF7LmoYOAKafXeaNrz7A3Yu34ie317Xtm0gaEc2+vliycf0
aSYzChWzc7C8aB6nz/nx4hfuAb8td7Bt29zi2TtcDwBohX8fP/cGBD7Cwi0IUrT9Mq3gImCXZQGjxZ1Jy1T4+Yi1A29tdW+b19fLuCi5fntN27YtXsusSvsI
AEbgTmX6I33Bd5ivywotP4QHseqFKmBuA79t264Bgl6xSB/ObEWkb90a0Cdfe+f0qoWt/4+6gQB6NbCX/K12AumP1Qtwo3lePxwAGP3s4o5t2/S1zGon56W4
HGSNOS64xggk1oufzTL7uOClsYsu0PP/9iK5bdtaINizUK1YdAsGW+mYh6f9yBOMvOGMDlckOWN9LpMDyELA3rPrQRs6MNiLO386YC8q8thr2rZtOp6w0lv6
6IbS6lFRHfAAndLJqj7hmWT+Rq/n40UvFpjrz7tt27YxIAj8yki1hSKedmAL/j46rzvKDfQW3pJckLM6gKxvZ//Z2j2DB6tXOxD3AMi9nl8k56J08Ni2bVve
mVVaOh7NOjfSLURdczKmsISZFJFh7PRx0Qub+c5eILdtu24R9ULCDyDYMoEHfu0gcoMdHvbaO3mLnyoDA4zpACqLbV/Y0Vbu/oAf1rXC5X33DkATqt+2bZvu
0CEAgp7j6XUcidadKjil6lpTMNfCbeXvLweAMyBxL5Dbtj13Ee2FWNuwZSsd0wPAvr9w62n3i2XUkcNbWJU+w9H6EUnDPO4NDQC8N8Dv0bLtk4BAi/nzAN9e
27ZtW+fIekAwKhyLOhVZFcQVfivODLapk5/JsntLO4FEKvszYG+Dv23bXruI9nPujl/DJUfzu8fPhwEAHyDw1h3z5iymHghUW7dZIC9iCHoZlx6gnR0A9ORd
KnLFHXtd27btuUDQAoNqqDirJRhdn1Ll7zGNo2vJU3sB14Uvctu2ba8Fgn0ydVv92haBtCHiWwcOb/jahs5apFu2sMJvyu5ZEbxii7E7m/Pd8Wtlr1XYYYG/
PtS7JV22bXtPINgDQhX8sXNkWEClx2+F3gt4OZb6EA+++7hu2/Z7LqKs0s4SkO6ZwQO/hodbgAgH/MFYjD3vtwQetNc03urWcRoLegsAe/FmVtixgd+2be8F
BBE4iJG0VNT2sRDn00utidY01guYrSdL1ppSq3ycMvFytm3b9t4W5ee1eX6lA369RExfQdx72X1hiVKZZ/X99ADZ6QDAO+ww8BmAxdMBlyNe+rZt256/lilr
G4R1yDsOBGDHAKC6nixfZzIAkIHAvQhu2/b7Lp7FAGOlA4QtCDyCz7WfLbCFWr1k7hKAvj5Pz2vFBuPzUdeO7EK9bdu29waCERgcBX9Igr+XAb9RALht27YN
BK2fHtwdBCgeBgAswvnaBdHLz+slW04CAC0B6F3csW3b77mWZUDdaDu5THOLlymjbAC4bdu2GSAIBwR6TGHB1wKSAh6a8fS6PBBo9ee1AKDFIm7gt23bPxcM
znznKQLOGwBu27btHYBgD9Is4Gf9jQFAIO7mEYWALcmWXgrGA4Ib+G3b9s8Gg9nPMLu0kncDwG3btr1y0YzCtQwIFnAGsD+vB94iMKh06dj5fdu27XVt5nvZ
deOl68wGgNu2bVu1aCogjomz9se1xJ/hAEAPFGa1tvaiuG3bthlg+HZgbwPAbdu2PRMIev/2gF/072hB9di9rGzLXgy3bds2Cw6/zTqyAeC2bduuXhQVQMgW
VU/oVW2ntEHftm3btm0AuG3bthd5xyOADyJ4G2m8vm3btm0bAG7btm3biwHhqF3eNmnbtm3bfif72I9g27ZtT7AagL76hPNt27Zt27YNALdt2/ZmgNAChhvo
bdu2bdsGgNu2bfsHA8Nt27Zt27bQjv0Itm3btm3btm3bNgDctm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3btm0DwG3btm3b
tm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3btm3btm3bNgDctm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3b
tm0DwG3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3btm0DwG3btm3btm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3btm3btm3bNgDc
tm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3btm0DwG3btm3btm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3b
tm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3btm3btm3bNgDctm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3b
tm0DwG3btm3btm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3btm3btm3bNgDctm3btm3btm3btgHgtm3btm3btm3bBoDbtm3btm3btm3bNgDc
tm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3btm0DwG3btm3btm3btm0bAG7btm3btm3btm3bAHDbtm3btm3btm3bBoDbtm3b
tm3btm3bNgDctm3btm3btm3btgHgtm3btm3btm3btg0At23btm3btm3btm0AuG3btm3btm3btm0DwG3btm3btm3btg0At23btm3btm3btv329v8BygkmMRYb
DIUAAAAASUVORK5CYII=
]==]},
    glow = {ext = "png", data = [==[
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
CgAAAABJRU5ErkJggg==
]==]},
    smoke = {ext = "png", data = [==[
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
TkSuQmCC
]==]},
    unavailable = {ext = "jpg", data = [==[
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
]==]},
}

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

local CW, CH = 780, 520
local HEAD = 128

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
local shell = pane(gui, 0, 0, CW, CH, T.pit)
shell.AnchorPoint = Vector2.new(0.5, 0.5)
shell.Position = UDim2.fromScale(0.5, 0.5)
shell.ClipsDescendants = true
shell.ZIndex = 3
round(shell, 18)
make("UIGradient", shell, {
    Rotation = 90,
    Color = ColorSequence.new(Color3.fromRGB(18, 27, 60), T.void),
})
local shellScale = make("UIScale", shell, {Scale = 1})
local shellRing = ring(shell, T.edge, 0.45)

-- moonlight pooling in the top right corner
local bleed = pane(shell, 0, 0, CW, CH, T.void, 1)
bleed.ZIndex = 3
local bleedGlow = softGlow(bleed, CW - 90, -40, 560, T.accent, 0.08, 12, 3)

-- fireflies drifting up through the window
local rng = Random.new(60217)
local specks = {}
for i = 1, 22 do
    local size = (i % 6 == 0) and 3 or 2
    local s = dot(shell, 0, 0, size, (i % 3 == 0) and T.aqua or T.accent, 0.5, 4)
    specks[i] = {
        object = s, x = rng:NextNumber(0, CW), y = rng:NextNumber(0, CH),
        rise = rng:NextNumber(4, 12), sway = rng:NextNumber(5, 16),
        phase = rng:NextNumber(0, 6.3),
    }
end

-- ---------------------------------------------------------------- header
local sigil, sigilDot = leafMark(shell, 34, 34, 20, 12)
local sigilHalo = dot(shell, 34, 34, 34, T.accent, 0.88, 11)
write(shell, CONFIG.brand, 54, 21, 160, 18, 16, T.text, "heavy").ZIndex = 12
local railSub = write(shell, CONFIG.game, 54, 39, 200, 14, 10.5, T.faint, "ui")
railSub.ZIndex = 12

-- key state, top right next to the chips
local keyDot = dot(shell, CW - 196, 34, 6, T.good, 0, 12)
local keyLabel = write(shell, "key active", CW - 186, 26, 90, 16, 10.5, T.good, "semi")
keyLabel.ZIndex = 12

local function headChip(glyph, x, size)
    local b = press(shell, CW + x, 20, 28, 28)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.5
    b.ZIndex = 12
    round(b, 14)
    local r = ring(b, T.hair, 0.3)
    local g = write(b, glyph, 0, 0, 28, 28, size or 12, T.dim, "bold", Enum.TextXAlignment.Center)
    g.ZIndex = 13
    on(b.MouseEnter, function()
        move(b, 0.14, {BackgroundTransparency = 0.1})
        move(g, 0.14, {TextColor3 = T.text})
        move(r, 0.14, {Transparency = 0, Color = T.accent})
    end)
    on(b.MouseLeave, function()
        move(b, 0.18, {BackgroundTransparency = 0.5})
        move(g, 0.18, {TextColor3 = T.dim})
        move(r, 0.18, {Transparency = 0.3, Color = T.hair})
    end)
    return b, g
end
local findChip = headChip("/", -112, 11)
local tintChip = headChip("◐", -78)
local hideChip = headChip("—", -44, 11)

-- tabs: one pill bar, a lit pill slides under the chosen page
local navOrder = {
    {name = "Combat",   note = "Weave, counters and finishers"},
    {name = "Movement", note = "Traversal and speed"},
    {name = "Parkour",  note = "Rooftops and vaults"},
    {name = "Farming",  note = "Loops and payouts"},
    {name = "Visuals",  note = "ESP, chams and overlays"},
    {name = "Settings", note = "Interface and session"},
}
local barX, barY, barW, barH = 20, 64, CW - 40, 38
local bar = pane(shell, barX, barY, barW, barH, T.void, 0.35)
bar.ZIndex = 10
round(bar, 19)
ring(bar, T.hair, 0.2)
local tabW = (barW - 8) / #navOrder
local tick = pane(bar, 4, 4, tabW, barH - 8, T.raised)
tick.ZIndex = 11
round(tick, 15)
local tickRing = ring(tick, T.accent, 0.55)
local tickGlow = pane(tick, 0, 0, tabW, barH - 8, T.accent, 0.9)
tickGlow.Size = UDim2.fromScale(1, 1)
tickGlow.ZIndex = 11
round(tickGlow, 15)

local nav = {}
for index, entry in ipairs(navOrder) do
    local b = press(bar, 4 + (index - 1) * tabW, 4, tabW, barH - 8)
    b.ZIndex = 14
    local tint = pane(b, 0, 0, tabW, barH - 8, T.bright, 1)
    tint.ZIndex = 12
    round(tint, 15)
    local num = dot(b, 16, (barH - 8) / 2, 5, T.accent, 1, 15)
    local name = write(b, entry.name, 0, 0, tabW, barH - 8, 12, T.dim, "bold", Enum.TextXAlignment.Center)
    name.ZIndex = 15
    nav[entry.name] = {button = b, tint = tint, num = num, label = name, index = index, note = entry.note}
end

local pageTitle = write(shell, "Combat", 24, HEAD - 18, 300, 16, 12.5, T.text, "bold")
pageTitle.ZIndex = 12
local pageNote = write(shell, "", 24, HEAD - 18, CW - 48, 16, 10.5, T.faint, "ui", Enum.TextXAlignment.Right)
pageNote.ZIndex = 12
local hintLabel = write(shell, "RightShift hides · drag the top to move", 0, CH - 24, CW, 14, 9.5, T.faint, "ui",
    Enum.TextXAlignment.Center)
hintLabel.ZIndex = 12

local findWrap = pane(shell, 20, HEAD + 2, CW - 40, 0, T.panel)
findWrap.ZIndex = 30
findWrap.ClipsDescendants = true
round(findWrap, 14)
local findRing = ring(findWrap, T.hair, 0.2)
local findField = make("TextBox", findWrap, {
    Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -32, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "Search sections", ClearTextOnFocus = false,
    TextSize = 12, TextColor3 = T.text, PlaceholderColor3 = T.faint,
    TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31,
})
applyFont(findField, "ui")

-- ---------------------------------------------------------------- stage
local stageTop = HEAD + 4
local stageH = CH - stageTop - 30
local stage = pane(shell, 0, stageTop, CW, stageH, T.void, 1)
stage.ZIndex = 10
stage.ClipsDescendants = true

local gutter = 14
local colWidth = math.floor((CW - 40 - gutter) / 2)

local pages = {}
local function newPage(name)
    local holder = pane(stage, 0, 0, CW, stageH, T.void, 1)
    holder.ZIndex = 11
    holder.Visible = false
    local columns = {}
    for i = 1, 2 do
        local sf = make("ScrollingFrame", holder, {
            Position = UDim2.fromOffset(20 + (i - 1) * (colWidth + gutter), 6),
            Size = UDim2.new(0, colWidth + 6, 1, -6),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.accent,
            ScrollBarImageTransparency = 0.5, ZIndex = 11, ClipsDescendants = true,
        })
        make("UIListLayout", sf, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12)})
        make("UIPadding", sf, {PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 16)})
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
    round(card, 14)
    card.BackgroundTransparency = 0.15
    local cardRing = ring(card, T.hair, 0.15)

    local head = press(card, 0, 0, colWidth, 38)
    head.Size = UDim2.new(1, 0, 0, 38)
    head.ZIndex = 14
    local accent = pane(head, 16, 16, 6, 6, T.accent, 0.3)
    accent.ZIndex = 15
    round(accent, 3)
    local headText = write(head, (string.gsub(title, "^%l", string.upper)), 30, 0, colWidth - 64, 38, 12.5,
        T.dim, "bold")
    headText.ZIndex = 15
    local chev = write(head, "−", 0, 0, colWidth - 16, 38, 13, T.faint, "bold", Enum.TextXAlignment.Right)
    chev.ZIndex = 15
    local rule = pane(card, 0, 38, colWidth, 1, T.hair)
    rule.Size = UDim2.new(1, 0, 0, 1)
    rule.ZIndex = 14

    local body = pane(card, 0, 39, colWidth, 0, T.panel, 1)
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

-- switch: a pill with a knob that slides across
local function addSwitch(group, name, default, callback)
    local line = newLine(group, 32)
    hoverLine(line)
    local hit = press(line, 0, 0, colWidth, 32)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 16, 0, colWidth - 70, 32, 12, T.dim, "semi")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd

    local pad = pane(line, 0, 8, 32, 16, T.raised)
    pad.Position = UDim2.new(1, -46, 0, 8)
    pad.ZIndex = 15
    round(pad, 8)
    local padRing = ring(pad, T.edge, 0.4)
    local core = pane(pad, 2, 2, 12, 12, T.dim)
    core.ZIndex = 16
    round(core, 6)
    local coreScale = make("UIScale", core, {Scale = 1})
    local halo = pane(line, 0, 4, 40, 24, T.accent, 1)
    halo.Position = UDim2.new(1, -50, 0, 4)
    halo.ZIndex = 14
    round(halo, 12)

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.24
        move(pad, d, {BackgroundColor3 = state and T.accent or T.raised})
        move(core, d, {Position = UDim2.fromOffset(state and 18 or 2, 2),
            BackgroundColor3 = state and T.ink or T.dim}, Enum.EasingStyle.Back)
        move(padRing, d, {Color = state and T.accent or T.edge, Transparency = state and 0 or 0.4})
        move(label, d, {TextColor3 = state and T.text or T.dim})
        move(halo, d, {BackgroundTransparency = state and 0.9 or 1})
    end
    paint(true)

    on(hit.Activated, function()
        state = not state
        paint(false)
        if motion then
            coreScale.Scale = 1.25
            move(coreScale, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
        end
        if callback then task.spawn(callback, state) end
    end)
    return {get = function() return state end}
end

-- dial
local function addDial(group, name, low, high, default, suffix, places, callback)
    local line = newLine(group, 40)
    local label = write(line, name, 16, 2, colWidth - 110, 16, 12, T.dim, "semi")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local readout = write(line, "", 0, 2, colWidth - 16, 16, 12, T.accent, "bold", Enum.TextXAlignment.Right)
    readout.ZIndex = 15

    local track = pane(line, 14, 26, colWidth - 28, 2, T.raised, 0)
    track.Size = UDim2.new(1, -28, 0, 2)
    track.ZIndex = 15
    local fill = pane(track, 0, 0, 0, 2, T.accent)
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.ZIndex = 16
    local knob = pane(track, -4, -3, 8, 8, T.glint)
    knob.ZIndex = 17
    round(knob, 4)
    local knobScale = make("UIScale", knob, {Scale = 1})
    local knobHalo = pane(track, -8, -7, 16, 16, T.accent, 0.84)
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
    local label = write(line, name, 16, 0, math.floor(colWidth * 0.45), 30, 12, T.dim, "semi")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = write(line, options[startIndex or 1], 0, 0, colWidth - 30, 30, 12, T.accent, "bold", Enum.TextXAlignment.Right)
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
        round(sheet, 12)
        ring(sheet, T.edge, 0.1)
        local list = make("ScrollingFrame", sheet, {
            Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 1, -8),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.accent, ZIndex = 86,
        })
        make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
        for i, option in ipairs(options) do
            local item = press(list, 0, 0, width, 26)
            item.Size = UDim2.new(1, 0, 0, 26)
            item.BackgroundColor3 = T.accent
            item.BackgroundTransparency = (i == index) and 0.84 or 1
            item.LayoutOrder = i
            item.ZIndex = 86
            local bar = pane(item, 0, 0, 2, 26, T.accent, (i == index) and 0 or 1)
            bar.ZIndex = 87
            local itemText = write(item, option, 12, 0, width - 22, 26, 10,
                (i == index) and T.text or T.dim, "semi")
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
    round(wrap, 14)
    local wrapRing = ring(wrap, T.hair, 0.1)
    local field = make("TextBox", wrap, {
        Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0),
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
        PlaceholderText = placeholder, ClearTextOnFocus = false,
        TextSize = 10, TextColor3 = T.text, PlaceholderColor3 = T.faint,
        TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 16,
    })
    applyFont(field, "ui")
    on(field.Focused, function() move(wrapRing, 0.14, {Color = T.accent, Transparency = 0}) end)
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
    applyFont(label, "ui")
    return label
end

-- action
local function addAction(group, name, callback)
    local line = newLine(group, 38)
    local b = press(line, 14, 4, colWidth - 28, 28)
    b.Size = UDim2.new(1, -28, 0, 28)
    b.BackgroundColor3 = T.accent
    b.BackgroundTransparency = 0.9
    b.ZIndex = 15
    round(b, 14)
    local bRing = ring(b, T.accent, 0.6)
    local t = write(b, (string.gsub(name, "^%l", string.upper)), 0, 0, colWidth - 28, 28, 11.5, T.accent, "bold",
        Enum.TextXAlignment.Center)
    t.Size = UDim2.fromScale(1, 1)
    t.ZIndex = 16
    on(b.MouseEnter, function()
        move(b, 0.14, {BackgroundTransparency = 0.72})
        move(bRing, 0.14, {Transparency = 0.15})
        move(t, 0.14, {TextColor3 = T.glint})
    end)
    on(b.MouseLeave, function()
        move(b, 0.18, {BackgroundTransparency = 0.9})
        move(bRing, 0.18, {Transparency = 0.6})
        move(t, 0.18, {TextColor3 = T.accent})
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
        move(item.num, 0.18, {BackgroundTransparency = active and 0 or 1})
        move(item.tint, 0.18, {BackgroundTransparency = 1})
    end
    move(tick, 0.42, {Position = UDim2.fromOffset(4 + (entry.index - 1) * tabW, 4)}, Enum.EasingStyle.Back)
    if motion then
        pageTitle.Position = UDim2.fromOffset(16, HEAD - 18)
        pageTitle.TextTransparency = 1
        pageNote.TextTransparency = 1
        glide(pageTitle, 0.34, {Position = UDim2.fromOffset(24, HEAD - 18), TextTransparency = 0})
        glide(pageNote, 0.4, {TextTransparency = 0})
    end
    reveal(pages[name])
end

for name, item in pairs(nav) do
    on(item.button.Activated, function() choosePage(name) end)
    on(item.button.MouseEnter, function()
        if chosen ~= name then
            move(item.label, 0.12, {TextColor3 = T.text})
            move(item.tint, 0.12, {BackgroundTransparency = 0.96})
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
    move(findWrap, 0.24, {Size = UDim2.fromOffset(CW - 40, findOpen and 30 or 0)})
    move(stage, 0.24, {
        Position = UDim2.fromOffset(0, stageTop + (findOpen and 40 or 0)),
        Size = UDim2.fromOffset(CW, stageH - (findOpen and 40 or 0)),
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
local accents = {T.accent, T.aqua, T.lilac, Color3.fromRGB(255, 170, 200)}
local accentIndex = 1
on(tintChip.Activated, function()
    accentIndex = accentIndex % #accents + 1
    local colour = accents[accentIndex]
    T.accent = colour
    move(tickRing, 0.25, {Color = colour})
    move(tickGlow, 0.25, {BackgroundColor3 = colour})
    for _, item in pairs(nav) do item.num.BackgroundColor3 = colour end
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
launcher.BackgroundColor3 = T.pit
round(launcher, 22)
ring(launcher, T.accent, 0.35)
local launcherDot = leafMark(launcher, 22, 22, 18, 6)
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
local grip = press(shell, 0, 0, CW - 210, 58)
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
local clock = 0
on(RunService.RenderStepped, function(dt)
    if not shell.Visible then return end
    local step = math.min(dt, 0.1)
    clock = clock + step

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
    shellRing.Transparency = 0.45 - 0.12 * breath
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
-- PORTAL — a full-screen launcher under the northern lights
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

local ties = {}
local function on(signal, fn)
    local c = signal:Connect(fn)
    table.insert(ties, c)
    return c
end

-- the world behind goes soft while the launcher is up
local worldBlur
pcall(function()
    local lighting = game:GetService("Lighting")
    local old = lighting:FindFirstChild("HazelBlur")
    if old then old:Destroy() end
    worldBlur = Instance.new("BlurEffect")
    worldBlur.Name = "HazelBlur"
    worldBlur.Size = 0
    worldBlur.Parent = lighting
end)

-- ======================================================================
-- canvas: a 1280 x 720 design scaled to cover any screen, edge to edge
-- ======================================================================
local root = make("Frame", portal, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.void,
    BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
})
make("UIGradient", root, {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 22, 54)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(7, 11, 30)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 5, 14)),
    }),
})
-- swallows clicks so nothing reaches the game underneath
local sink = press(root, 0, 0, 0, 0)
sink.Size = UDim2.fromScale(1, 1)
sink.ZIndex = 1

local stage = make("Frame", root, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2,
})
local stageScale = make("UIScale", stage, {Scale = 1})
local view = {W = 1280, H = 720, S = 1, inset = 0}

local function layer(z)
    return make("Frame", stage, {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = z})
end
local starLayer, auroraLayer, mistLayer, flyLayer = layer(2), layer(3), layer(5), layer(7)
local depth = {{starLayer, 6}, {auroraLayer, 14}, {mistLayer, 24}, {flyLayer, 36}}
local ui = layer(20)

-- ======================================================================
-- scene
-- ======================================================================
local sky = Random.new(51607)

-- stars, thinning towards the horizon
local twinklers = {}
for i = 1, 150 do
    local size = sky:NextNumber() < 0.08 and 2 or 1
    local star = make("Frame", starLayer, {
        Position = UDim2.fromScale(sky:NextNumber(), sky:NextNumber() ^ 1.7 * 0.72),
        Size = UDim2.fromOffset(size, size), BackgroundColor3 = (i % 9 == 0) and T.aqua or T.glint,
        BackgroundTransparency = sky:NextNumber(0.2, 0.8), BorderSizePixel = 0, ZIndex = 2,
    })
    twinklers[i] = {object = star, base = star.BackgroundTransparency,
        rate = sky:NextNumber(0.6, 2.2), phase = sky:NextNumber(0, 6.3)}
end

-- a low moon, mostly glow
local moon = make("Frame", starLayer, {
    Position = UDim2.fromScale(0.83, 0.17), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 2,
})
local moonGlow = softGlow(moon, 0, 0, 420, T.aqua, 0.12, 12, 2)
dot(moon, 0, 0, 30, Color3.fromRGB(226, 234, 255), 0.08, 3)
softGlow(moon, 0, 0, 70, Color3.fromRGB(226, 234, 255), 0.35, 6, 3)

-- aurora: three tinted curtains, each breathing on its own clock
local curtains = {}
local auroraTex = art("aurora")
for i, plan in ipairs({
    {0.42, 0.00, 1.35, 0.64, T.accent, 0.28, 0.0},
    {0.66, 0.05, 1.10, 0.52, T.aqua,   0.55, 2.1},
    {0.24, 0.08, 0.95, 0.46, T.lilac,  0.68, 4.2},
}) do
    local object
    if auroraTex then
        object = make("ImageLabel", auroraLayer, {
            AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(plan[1], plan[2]),
            Size = UDim2.fromScale(plan[3], plan[4]), BackgroundTransparency = 1, Image = auroraTex,
            ImageColor3 = plan[5], ImageTransparency = plan[6], ZIndex = 3,
        })
    else
        object = make("Frame", auroraLayer, {
            AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(plan[1], plan[2]),
            Size = UDim2.fromScale(plan[3], 0), BackgroundTransparency = 1, ZIndex = 3,
        })
        for k = -2, 2 do
            softGlow(object, 640 * plan[3] / 1.35 * (1 + k * 0.32), 150 + k * k * 8, 360, plan[5],
                (1 - plan[6]) * 0.22, 8, 3)
        end
    end
    curtains[i] = {object = object, x = plan[1], y = plan[2], h = plan[4], alpha = plan[6], phase = plan[7]}
end

-- mist rolling along the floor
local mists = {}
local smokeTex = art("smoke")
for i = 1, 6 do
    local object
    if smokeTex then
        object = make("ImageLabel", mistLayer, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((i - 0.5) / 6, 0.9),
            Size = UDim2.fromOffset(sky:NextInteger(520, 760), sky:NextInteger(260, 340)),
            BackgroundTransparency = 1, Image = smokeTex, ImageColor3 = Color3.fromRGB(66, 86, 150),
            ImageTransparency = 0.78, Rotation = sky:NextNumber(0, 360), ZIndex = 5,
        })
    end
    if object then
        mists[#mists + 1] = {object = object, x = (i - 0.5) / 6, spin = sky:NextNumber(-3, 3),
            base = object.Rotation, phase = sky:NextNumber(0, 6.3), drift = sky:NextNumber(0.6, 1.4)}
    end
end
-- the floor falls into dark so the cards sit on something
local floor = make("Frame", mistLayer, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.void, BorderSizePixel = 0, ZIndex = 6,
})
make("UIGradient", floor, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 1),
        NumberSequenceKeypoint.new(1, 0.25),
    }),
})

-- fireflies
local flies = {}
for i = 1, 34 do
    local colour = (i % 4 == 0) and T.aqua or T.accent
    local holder = make("Frame", flyLayer, {
        Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 7,
    })
    local core = dot(holder, 0, 0, (i % 5 == 0) and 4 or 3, T.glint, 0.1, 8)
    local halo = art("glow") and softGlow(holder, 0, 0, 26, colour, 0.5, 1, 7) or nil
    flies[i] = {holder = holder, core = core, halo = halo,
        x = sky:NextNumber(), y = sky:NextNumber(0.25, 1.05), rise = sky:NextNumber(0.006, 0.018),
        sway = sky:NextNumber(10, 34), phase = sky:NextNumber(0, 6.3), rate = sky:NextNumber(0.6, 1.6)}
end

-- ======================================================================
-- catalogue
-- ======================================================================
local catalogue = {
    {name = CONFIG.game, headline = CONFIG.headline, blurb = CONFIG.blurb,
        featured = true, players = 22},
    {name = "Paper Tower", headline = "Climb, fold, survive",
        blurb = "Floor timers, safe routes and a lift tracker for every storey. Not out yet."},
    {name = "Rift Runners", headline = "Outrun the collapse",
        blurb = "Route planning, rift warnings and sprint pacing. Not out yet."},
    {name = "Night Market", headline = "Trade after dark",
        blurb = "Price watch, stall alerts and a haggle helper. Not out yet."},
    {name = "Driftline", headline = "Hold the slide",
        blurb = "Drift assist, racing lines and lap ghosts. Not out yet."},
    {name = "Deep Harbour", headline = "Stay above water",
        blurb = "Tide timers, salvage routes and shelter calls. Not out yet."},
}

local shade = make("Frame", ui, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.void, BorderSizePixel = 0,
    BackgroundTransparency = 0, ZIndex = 20,
})
make("UIGradient", shade, {
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.8),
        NumberSequenceKeypoint.new(1, 1),
    }),
})

-- ======================================================================
-- top bar
-- ======================================================================
local topBar = make("CanvasGroup", ui, {
    Position = UDim2.fromOffset(40, 26), Size = UDim2.new(1, -80, 0, 44),
    BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 21,
})
local _, brandLeaf = leafMark(topBar, 20, 22, 22, 22)
write(topBar, CONFIG.brand, 42, 6, 120, 32, 21, T.text, "heavy").ZIndex = 22

local function glassPill(parent, x, y, w, h, z)
    local b = press(parent, x, y, w, h)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.45
    b.ZIndex = z
    round(b, math.floor(h / 2))
    local r = ring(b, T.edge, 0.55)
    return b, r
end

local keyChip = make("Frame", topBar, {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -54, 0, 4), Size = UDim2.fromOffset(118, 36),
    BackgroundColor3 = T.raised, BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 22,
})
round(keyChip, 18)
ring(keyChip, T.edge, 0.55)
local keyPip = dot(keyChip, 20, 18, 7, T.good, 0, 23)
write(keyChip, "Key active", 32, 0, 80, 36, 12.5, T.text, "bold").ZIndex = 23

local closeBtn = glassPill(topBar, 0, 4, 36, 36, 22)
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, -4, 0, 4)
write(closeBtn, "×", 0, -1, 36, 36, 20, T.dim, "bold", Enum.TextXAlignment.Center).ZIndex = 23

-- ======================================================================
-- hero: the chosen game, large, with its actions
-- ======================================================================
local hero = make("CanvasGroup", ui, {
    Position = UDim2.fromOffset(72, 160), Size = UDim2.fromOffset(600, 400),
    BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 21,
})
local heroText = make("Frame", hero, {Size = UDim2.fromOffset(560, 190), BackgroundTransparency = 1, ZIndex = 21})

local tag = make("Frame", heroText, {
    Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(150, 28),
    BackgroundColor3 = T.accent, BackgroundTransparency = 0.86, BorderSizePixel = 0, ZIndex = 22,
})
round(tag, 14)
local tagRing = ring(tag, T.accent, 0.6)
local tagPip = dot(tag, 16, 14, 7, T.accent, 0, 23)
local tagText = write(tag, "", 28, 0, 200, 28, 12, T.accent, "bold")
tagText.ZIndex = 23

local heroTitle = write(heroText, "", -2, 36, 600, 66, 54, T.text, "heavy")
heroTitle.ZIndex = 22
local heroLine = write(heroText, "", 0, 100, 560, 26, 19, T.dim, "semi")
heroLine.ZIndex = 22
local heroBlurb = write(heroText, "", 0, 132, 470, 56, 14.5, T.dim, "ui")
heroBlurb.TextWrapped = true
heroBlurb.TextYAlignment = Enum.TextYAlignment.Top
heroBlurb.ZIndex = 22

-- play: the one loud thing on screen
local playW, playH = 206, 52
local play = press(hero, 0, 206, playW, playH)
play.BackgroundColor3 = T.accent
play.BackgroundTransparency = 0
play.ClipsDescendants = true
play.ZIndex = 23
round(play, playH / 2)
local playScale = make("UIScale", play, {Scale = 1})
local playFill = pane(play, 0, 0, 0, playH, T.glint, 0.35)
playFill.ZIndex = 23
local playSheen = pane(play, -70, -14, 34, playH + 28, T.bright, 0.72)
playSheen.Rotation = 16
playSheen.ZIndex = 24
local playText = write(play, "Play with Hazel", 0, 0, playW, playH, 15.5, T.ink, "heavy", Enum.TextXAlignment.Center)
playText.ZIndex = 25
local playGlow = softGlow(hero, playW / 2, 206 + playH / 2, 200, T.accent, 0.3, 10, 21)

local discordBtn = glassPill(hero, playW + 14, 206, 160, playH, 23)
write(discordBtn, "Join Discord", 0, 0, 160, playH, 14.5, T.text, "bold", Enum.TextXAlignment.Center).ZIndex = 24
local loaderBtn = glassPill(hero, playW + 188, 206, 140, playH, 23)
write(loaderBtn, "Copy loader", 0, 0, 140, playH, 14.5, T.text, "bold", Enum.TextXAlignment.Center).ZIndex = 24

local heroNote = write(hero, "", 2, 270, 520, 20, 12.5, T.faint, "semi")
heroNote.ZIndex = 22

-- ======================================================================
-- showcase: the game's picture, framed, floating
-- ======================================================================
local showW, showH = 560, 315
local showFit = make("Frame", ui, {
    AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -72, 0, 140),
    Size = UDim2.fromOffset(showW, showH), BackgroundTransparency = 1, ZIndex = 21,
})
local fitScale = make("UIScale", showFit, {Scale = 1})
local showcase = make("Frame", showFit, {
    Size = UDim2.fromOffset(showW, showH), BackgroundTransparency = 1, ZIndex = 21,
})
local showScale = make("UIScale", showcase, {Scale = 1})
local showGlow = softGlow(showcase, showW / 2, showH / 2 + 20, 900, T.accent, 0.16, 12, 20)
local showFrame = make("CanvasGroup", showcase, {
    Size = UDim2.fromOffset(showW, showH), BackgroundColor3 = T.pit,
    BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 21,
})
round(showFrame, 24)
local showLive, showDrift = mountHero(showFrame, showW + 40, showH + 40, 22)
showLive.Position = UDim2.fromOffset(-20, -20)
local showNone = make("Frame", showFrame, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.pit, BorderSizePixel = 0, ZIndex = 30, Visible = false,
})
do
    local tex = art("unavailable")
    if tex then
        make("ImageLabel", showNone, {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = tex,
            ScaleType = Enum.ScaleType.Crop, ZIndex = 31,
        })
    else
        write(showNone, "Not available", 0, 0, showW, showH, 26, T.dim, "heavy", Enum.TextXAlignment.Center).ZIndex = 31
    end
end
-- a cold sheen down the glass and a dark foot for the caption
local showShade = make("Frame", showFrame, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.void, BorderSizePixel = 0, ZIndex = 33,
})
make("UIGradient", showShade, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 1),
        NumberSequenceKeypoint.new(1, 0.25),
    }),
})
local showEdge = make("Frame", showcase, {
    Size = UDim2.fromOffset(showW, showH), BackgroundTransparency = 1, ZIndex = 34,
})
round(showEdge, 24)
local showRing = ring(showEdge, T.accent, 0.55, 1.5)
local showCaption = write(showFrame, "", 24, showH - 46, showW - 48, 26, 15, T.text, "bold")
showCaption.ZIndex = 35

-- ======================================================================
-- the row: every game on one line
-- ======================================================================
local cardW, cardH, gap = 176, 99, 20
local rowW = #catalogue * cardW + (#catalogue - 1) * gap
local row = make("Frame", ui, {
    AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -36),
    Size = UDim2.fromOffset(rowW, 186), BackgroundTransparency = 1, ZIndex = 21,
})
local rowLabel = write(row, "Games", 0, 0, 200, 20, 15, T.text, "heavy")
rowLabel.ZIndex = 22
local rowCount = write(row, "6 titles · 1 live", 0, 0, rowW, 20, 12, T.faint, "semi", Enum.TextXAlignment.Right)
rowCount.ZIndex = 22

-- the line runs under every card and ties them together
local lineY = 30 + cardH + 48
local thread = pane(row, cardW / 2, lineY, rowW - cardW, 2, T.edge, 0.3)
thread.ZIndex = 21
round(thread, 1)
local threadLit = pane(thread, 0, 0, 0, 2, T.accent, 0.2)
threadLit.ZIndex = 22
local spark = make("Frame", row, {
    Position = UDim2.fromOffset(cardW / 2, lineY + 1), Size = UDim2.fromOffset(0, 0),
    BackgroundTransparency = 1, ZIndex = 23,
})
local sparkCore = dot(spark, 0, 0, 5, T.glint, 0, 24)
local sparkGlow = softGlow(spark, 0, 0, 48, T.accent, 0.7, 8, 23)

local cards = {}
for index, entry in ipairs(catalogue) do
    local x = (index - 1) * (cardW + gap)
    local holder = make("Frame", row, {
        Position = UDim2.fromOffset(x, 30), Size = UDim2.fromOffset(cardW, cardH),
        BackgroundTransparency = 1, ZIndex = 22,
    })
    local scale = make("UIScale", holder, {Scale = 1})
    local glow = softGlow(holder, cardW / 2, cardH / 2 + 8, 300, T.accent, 0.3, 10, 21)
    glowTo(glow, 0)
    local pic = make("CanvasGroup", holder, {
        Size = UDim2.fromOffset(cardW, cardH), BackgroundColor3 = T.pit,
        BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 22,
    })
    round(pic, 14)
    if entry.featured then
        mountHero(pic, cardW, cardH, 23)
    else
        local tex = art("unavailable")
        if tex then
            make("ImageLabel", pic, {
                Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = tex,
                ScaleType = Enum.ScaleType.Crop, ZIndex = 23,
            })
        else
            write(pic, "Not available", 0, 0, cardW, cardH, 12, T.dim, "bold", Enum.TextXAlignment.Center).ZIndex = 23
        end
    end
    local edge = make("Frame", holder, {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 26})
    round(edge, 14)
    local edgeRing = ring(edge, T.edge, 1, 1.5)
    local title = write(row, entry.name, x, 30 + cardH + 10, cardW, 18, 13.5, T.text, "bold",
        Enum.TextXAlignment.Center)
    title.ZIndex = 22
    title.TextTransparency = 1
    local status = write(row, entry.featured and "● live" or "not available", x, 30 + cardH + 27, cardW, 14,
        11, entry.featured and T.good or T.faint, "semi", Enum.TextXAlignment.Center)
    status.ZIndex = 22
    status.TextTransparency = 1
    local node = dot(row, x + cardW / 2, lineY + 1, 9, entry.featured and T.accent or T.edge, 1, 23)
    local hit = press(holder, 0, 0, cardW, cardH + 46)
    hit.ZIndex = 27
    cards[index] = {entry = entry, holder = holder, scale = scale, glow = glow, pic = pic, ring = edgeRing,
        title = title, status = status, node = node, hit = hit, x = x, phase = index * 0.9}
end

-- ======================================================================
-- key gate
-- ======================================================================
local gateW, gateH = 420, 340
local gate = make("CanvasGroup", ui, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(gateW, gateH), BackgroundColor3 = T.panel,
    BackgroundTransparency = 0.12, BorderSizePixel = 0, GroupTransparency = 1, ZIndex = 60,
})
round(gate, 28)
local gateScale = make("UIScale", gate, {Scale = 0.94})
local gateEdge = make("Frame", ui, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(gateW, gateH), BackgroundTransparency = 1, ZIndex = 61,
})
round(gateEdge, 28)
local gateRing = ring(gateEdge, T.edge, 1, 1)
local gateEdgeScale = make("UIScale", gateEdge, {Scale = 0.94})
local gateGlow = softGlow(ui, 0, 0, 760, T.accent, 0.14, 12, 59)
local gateGlowAt = make("Frame", ui, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 59,
})
if gateGlow.image then gateGlow.image.Parent = gateGlowAt else
    for _, l in ipairs(gateGlow.layers) do l.Parent = gateGlowAt end
end
glowTo(gateGlow, 0)

local _, gateLeaf = leafMark(gate, gateW / 2, 52, 30, 62)
local gateWord = write(gate, "Welcome to " .. CONFIG.brand, 0, 82, gateW, 32, 25, T.text, "heavy",
    Enum.TextXAlignment.Center)
gateWord.ZIndex = 62
write(gate, "Enter today's key to open the launcher.", 0, 114, gateW, 20, 13.5, T.dim, "ui",
    Enum.TextXAlignment.Center).ZIndex = 62

local fieldW = gateW - 64
local FY = 152
local fieldWrap = pane(gate, 32, FY, fieldW, 48, T.void, 0.35)
fieldWrap.ZIndex = 62
round(fieldWrap, 24)
local fieldRing = ring(fieldWrap, T.hair, 0)
local keyField = make("TextBox", fieldWrap, {
    Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -40, 1, 0),
    BackgroundTransparency = 1, BorderSizePixel = 0, Text = "",
    PlaceholderText = "HAZEL-XXXX-XXXX", ClearTextOnFocus = false,
    TextSize = 16, TextColor3 = T.text, PlaceholderColor3 = T.faint,
    TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 63,
})
applyFont(keyField, "bold")

local btnW = (fieldW - 12) / 2
local getKeyBtn, getKeyRing = glassPill(gate, 32, FY + 60, btnW, 46, 62)
local getKeyText = write(getKeyBtn, "Get key", 0, 0, btnW, 46, 14.5, T.text, "bold", Enum.TextXAlignment.Center)
getKeyText.ZIndex = 63
local unlockBtn = press(gate, 32 + btnW + 12, FY + 60, btnW, 46)
unlockBtn.BackgroundColor3 = T.accent
unlockBtn.BackgroundTransparency = 0
unlockBtn.ClipsDescendants = true
unlockBtn.ZIndex = 62
round(unlockBtn, 23)
local unlockScale = make("UIScale", unlockBtn, {Scale = 1})
local unlockSheen = pane(unlockBtn, -60, -12, 30, 70, T.bright, 0.72)
unlockSheen.Rotation = 16
unlockSheen.ZIndex = 63
local unlockText = write(unlockBtn, "Unlock", 0, 0, btnW, 46, 14.5, T.ink, "heavy", Enum.TextXAlignment.Center)
unlockText.ZIndex = 64

-- three dots that bounce while the key is checked
local spinner = make("Frame", unlockBtn, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(btnW / 2, 23),
    Size = UDim2.fromOffset(40, 12), BackgroundTransparency = 1, ZIndex = 64, Visible = false,
})
local spinnerDots = {}
for i = 1, 3 do spinnerDots[i] = dot(spinner, 8 + (i - 1) * 12, 6, 7, T.ink, 0, 65) end

local gateStatus = write(gate, "", 0, FY + 118, gateW, 18, 12.5, T.faint, "semi", Enum.TextXAlignment.Center)
gateStatus.ZIndex = 62
local gateFoot = press(gate, 0, gateH - 46, gateW, 30)
gateFoot.ZIndex = 62
local gateFootText = write(gateFoot, "Keys change every day · get one in our Discord", 0, 0, gateW, 30, 11.5,
    T.faint, "semi", Enum.TextXAlignment.Center)
gateFootText.ZIndex = 63

-- ======================================================================
-- screen fit: the canvas covers the whole viewport, phone to monitor
-- ======================================================================
local function relayout()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    if v.X < 2 or v.Y < 2 then return end
    local S = math.max(0.35, math.min(v.X / 1280, v.Y / 720))
    view.S, view.W, view.H = S, v.X / S, v.Y / S
    local inset = 0
    pcall(function() inset = game:GetService("GuiService"):GetGuiInset().Y end)
    view.inset = inset / S
    stageScale.Scale = S
    stage.Size = UDim2.fromScale(1 / S, 1 / S)
    local top = 22 + view.inset
    topBar.Position = UDim2.fromOffset(40, top)
    local heroTop = math.max(top + 84, view.H * 0.22)
    hero.Position = UDim2.fromOffset(72, heroTop)
    -- the picture takes whatever room the words leave, and steps out if there is none
    local room = view.W - 72 - 560 - 36 - 72
    local fit = math.min(1.15, room / showW, (view.H - 260 - heroTop) / showH)
    fitScale.Scale = math.max(0.1, fit)
    showFit.Position = UDim2.new(1, -72, 0, heroTop - 10)
    showFit.Visible = fit >= 0.55
end
local cameraTie
local function watchCamera()
    if cameraTie then cameraTie:Disconnect() end
    local camera = workspace.CurrentCamera
    if camera then cameraTie = camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout) end
    relayout()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()

-- ======================================================================
-- choosing a game
-- ======================================================================
local selected = nil
local unlocked, checking, launching, leaving = false, false, false, false

local function flash(body, colour)
    heroNote.Text = body
    heroNote.TextColor3 = colour or T.faint
    heroNote.TextTransparency = 1
    glide(heroNote, 0.25, {TextTransparency = 0})
end

local function paintCard(card, hot)
    local chosen = selected and cards[selected] == card
    glide(card.ring, 0.25, {
        Color = chosen and T.accent or T.edge,
        Transparency = chosen and 0 or (hot and 0.2 or 0.7),
    })
    glide(card.scale, hot and 0.45 or 0.35, {Scale = hot and 1.06 or (chosen and 1.03 or 1)},
        hot and Enum.EasingStyle.Back or EASE)
    glowTo(card.glow, chosen and 1 or (hot and 0.45 or 0), 0.3)
    glide(card.title, 0.25, {TextColor3 = chosen and T.accent or T.text})
    glide(card.node, 0.25, {
        BackgroundColor3 = chosen and T.accent or T.edge,
        BackgroundTransparency = 0, Size = UDim2.fromOffset(chosen and 11 or 7, chosen and 11 or 7),
    })
end

local function choose(index, instant)
    if launching then return end
    local first = selected == nil
    if selected == index and not first then return end
    selected = index
    local entry = catalogue[index]
    for _, card in ipairs(cards) do paintCard(card, false) end

    local live = entry.featured == true
    local function fill()
        tagText.Text = live and string.format("Live now · %d online", entry.players or 0) or "Coming soon"
        local tint = live and T.accent or T.dim
        tag.BackgroundColor3, tagRing.Color, tagPip.BackgroundColor3, tagText.TextColor3 = tint, tint, tint, tint
        tag.Size = UDim2.fromOffset(42 + math.floor(utf8.len(tagText.Text) * 6.7), 28)
        heroTitle.Text = entry.name
        heroLine.Text = entry.headline
        heroBlurb.Text = entry.blurb
        playText.Text = live and "Play with Hazel" or "Not available"
        play.BackgroundColor3 = live and T.accent or T.raised
        playText.TextColor3 = live and T.ink or T.faint
        playSheen.Visible = live
        glowTo(playGlow, live and 1 or 0, 0.3)
        showCaption.Text = live and (entry.name .. "  ·  live") or (entry.name .. "  ·  coming soon")
        showNone.Visible = not live
        showLive.Visible = live
        heroNote.Text = ""
    end
    if instant then
        fill()
        return
    end
    -- words slide out and back in; the picture dips and returns
    glide(heroText, 0.16, {Position = UDim2.fromOffset(-18, 0)}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    for _, item in ipairs({heroTitle, heroLine, heroBlurb, tagText}) do
        glide(item, 0.16, {TextTransparency = 1})
    end
    glide(showFrame, 0.18, {GroupTransparency = 0.6})
    glide(showScale, 0.18, {Scale = 0.97})
    task.delay(0.17, function()
        if not portal.Parent or selected ~= index then return end
        fill()
        heroText.Position = UDim2.fromOffset(24, 0)
        glide(heroText, 0.5, {Position = UDim2.fromOffset(0, 0)})
        for i, item in ipairs({tagText, heroTitle, heroLine, heroBlurb}) do
            task.delay(0.04 * i, function() glide(item, 0.4, {TextTransparency = 0}) end)
        end
        glide(showFrame, 0.45, {GroupTransparency = 0})
        glide(showScale, 0.6, {Scale = 1}, Enum.EasingStyle.Back)
    end)
end

for index, card in ipairs(cards) do
    on(card.hit.MouseEnter, function() if unlocked then paintCard(card, true) end end)
    on(card.hit.MouseLeave, function() if unlocked then paintCard(card, false) end end)
    on(card.hit.Activated, function() if unlocked then choose(index) end end)
end

-- button feel: a little lift on hover, a dip on press
local function feel(button, scaleObj, ringObj)
    scaleObj = scaleObj or make("UIScale", button, {Scale = 1})
    on(button.MouseEnter, function()
        glide(scaleObj, 0.3, {Scale = 1.04}, Enum.EasingStyle.Back)
        if ringObj then glide(ringObj, 0.2, {Transparency = 0.1, Color = T.accent}) end
    end)
    on(button.MouseLeave, function()
        glide(scaleObj, 0.3, {Scale = 1})
        if ringObj then glide(ringObj, 0.2, {Transparency = 0.55, Color = T.edge}) end
    end)
    on(button.MouseButton1Down or button.Activated, function()
        scaleObj.Scale = 0.96
        glide(scaleObj, 0.35, {Scale = 1}, Enum.EasingStyle.Back)
    end)
end
feel(play, playScale)
feel(unlockBtn, unlockScale)
for _, b in ipairs({discordBtn, loaderBtn, closeBtn, getKeyBtn}) do
    local r = b:FindFirstChildOfClass("UIStroke")
    feel(b, nil, r)
end

on(discordBtn.Activated, function()
    local copied = Key.copy(CONFIG.discordUrl)
    flash(copied and "Discord invite copied — paste it in your browser" or CONFIG.discordUrl, T.accent)
end)
on(loaderBtn.Activated, function()
    local copied = Key.copy(CONFIG.loaderText)
    flash(copied and "Loader copied to your clipboard" or CONFIG.loaderText, T.accent)
end)

-- ======================================================================
-- gate behaviour
-- ======================================================================
local function setStatus(body, colour)
    gateStatus.Text = body
    gateStatus.TextColor3 = colour or T.faint
    gateStatus.TextTransparency = 1
    glide(gateStatus, 0.22, {TextTransparency = 0})
end

local function nudge()
    for i, offset in ipairs({-10, 8, -6, 3, 0}) do
        task.delay(0.05 * (i - 1), function()
            if not fieldWrap.Parent then return end
            glide(fieldWrap, 0.05, {Position = UDim2.fromOffset(32 + offset, FY)}, Enum.EasingStyle.Sine)
        end)
    end
end

local function reveal()
    -- top bar drops in
    topBar.Position = topBar.Position + UDim2.fromOffset(0, -16)
    glide(topBar, 0.7, {GroupTransparency = 0, Position = topBar.Position + UDim2.fromOffset(0, 16)})
    -- words from the left
    hero.Position = hero.Position + UDim2.fromOffset(-30, 0)
    task.delay(0.1, function()
        glide(hero, 0.8, {GroupTransparency = 0, Position = hero.Position + UDim2.fromOffset(30, 0)})
    end)
    -- the picture settles
    showScale.Scale = 0.92
    task.delay(0.2, function()
        glide(showFrame, 0.8, {GroupTransparency = 0})
        glide(showScale, 0.9, {Scale = 1}, Enum.EasingStyle.Back)
        glide(showRing, 0.8, {Transparency = 0.55})
        glowTo(showGlow, 1, 0.9)
    end)
    -- the line draws itself, cards land on it one by one
    threadLit.Size = UDim2.fromOffset(0, 2)
    glide(thread, 0.8, {BackgroundTransparency = 0.3})
    glide(threadLit, 1.2, {Size = UDim2.new(1, 0, 0, 2)})
    glide(rowLabel, 0.5, {TextTransparency = 0})
    glide(rowCount, 0.5, {TextTransparency = 0})
    for i, card in ipairs(cards) do
        task.delay(0.3 + 0.08 * i, function()
            if not card.holder.Parent then return end
            card.holder.Visible = true
            card.scale.Scale = 0.8
            glide(card.pic, 0.5, {GroupTransparency = 0})
            glide(card.title, 0.5, {TextTransparency = 0})
            glide(card.status, 0.5, {TextTransparency = 0})
            paintCard(card, false)
        end)
    end
end

local function unlock(message)
    if unlocked then return end
    unlocked = true
    spinner.Visible = false
    setStatus(message or "Key accepted", T.good)
    glide(fieldRing, 0.25, {Color = T.good, Transparency = 0})
    choose(1, true)
    task.delay(0.45, function()
        if not gate.Parent then return end
        glide(gate, 0.5, {GroupTransparency = 1})
        glide(gateScale, 0.5, {Scale = 1.04})
        glide(gateEdgeScale, 0.5, {Scale = 1.04})
        glide(gateRing, 0.4, {Transparency = 1})
        glowTo(gateGlow, 0, 0.5)
        task.delay(0.55, function()
            if gate.Parent then gate:Destroy() end
            if gateEdge.Parent then gateEdge:Destroy() end
            gateGlowAt:Destroy()
        end)
        reveal()
    end)
end

local function attempt(value, quiet)
    if checking or unlocked then return end
    checking = true
    spinner.Visible = true
    glide(unlockText, 0.15, {TextTransparency = 1})
    setStatus("Checking…", T.dim)
    task.spawn(function()
        task.wait(0.5)
        local ok, message = Key.check(value)
        checking = false
        spinner.Visible = false
        if ok then
            Key.remember(value)
            unlock(message and (string.gsub(message, "^%l", string.upper)))
        else
            glide(unlockText, 0.2, {TextTransparency = 0})
            glide(fieldRing, 0.18, {Color = T.bad, Transparency = 0})
            setStatus((string.gsub(message or "key not valid", "^%l", string.upper)), T.bad)
            if not quiet then nudge() end
            task.delay(1.5, function()
                if unlocked or not fieldWrap.Parent then return end
                glide(fieldRing, 0.4, {Color = T.hair, Transparency = 0})
            end)
        end
    end)
end

on(unlockBtn.Activated, function() attempt(keyField.Text) end)
on(keyField.Focused, function() glide(fieldRing, 0.14, {Color = T.accent, Transparency = 0}) end)
on(keyField.FocusLost, function(enterPressed)
    glide(fieldRing, 0.18, {Color = T.hair, Transparency = 0})
    if enterPressed then attempt(keyField.Text) end
end)
on(getKeyBtn.Activated, function()
    if CONFIG.getKeyUrl ~= "" then
        local copied = Key.copy(CONFIG.getKeyUrl)
        setStatus(copied and "Link copied — paste your key above" or CONFIG.getKeyUrl, T.accent)
    else
        local today = Key.today()
        keyField.Text = today
        Key.copy(today)
        setStatus("Today's key is filled in — press Unlock", T.accent)
    end
    getKeyText.Text = "Done"
    task.delay(1.4, function() if getKeyText.Parent then getKeyText.Text = "Get key" end end)
end)
on(gateFoot.Activated, function()
    local copied = Key.copy(CONFIG.discordUrl)
    setStatus(copied and "Discord invite copied" or CONFIG.discordUrl, T.accent)
end)
on(gateFoot.MouseEnter, function() glide(gateFootText, 0.15, {TextColor3 = T.accent}) end)
on(gateFoot.MouseLeave, function() glide(gateFootText, 0.2, {TextColor3 = T.faint}) end)

-- ======================================================================
-- leaving: play into the console, or close
-- ======================================================================
local function fadeAway(after)
    if leaving then return end
    leaving = true
    if worldBlur then glide(worldBlur, 0.6, {Size = 0}) end
    glide(hero, 0.45, {GroupTransparency = 1, Position = hero.Position + UDim2.fromOffset(-30, 0)})
    glide(topBar, 0.45, {GroupTransparency = 1})
    glide(showFrame, 0.45, {GroupTransparency = 1})
    glide(showScale, 0.6, {Scale = 1.08})
    glide(showRing, 0.3, {Transparency = 1})
    glowTo(showGlow, 0, 0.4)
    for i, card in ipairs(cards) do
        task.delay(0.03 * i, function()
            glide(card.pic, 0.35, {GroupTransparency = 1})
            glide(card.ring, 0.3, {Transparency = 1})
            glide(card.title, 0.3, {TextTransparency = 1})
            glide(card.status, 0.3, {TextTransparency = 1})
            glide(card.node, 0.3, {BackgroundTransparency = 1})
            glowTo(card.glow, 0, 0.3)
        end)
    end
    glide(thread, 0.4, {BackgroundTransparency = 1})
    glide(threadLit, 0.4, {BackgroundTransparency = 1})
    glide(rowLabel, 0.3, {TextTransparency = 1})
    glide(rowCount, 0.3, {TextTransparency = 1})
    -- the sky lifts away last
    task.delay(0.35, function()
        glide(root, 0.5, {BackgroundTransparency = 1})
        for _, c in ipairs(curtains) do
            if c.object:IsA("ImageLabel") then glide(c.object, 0.6, {ImageTransparency = 1}) end
        end
        for _, l in ipairs({starLayer, mistLayer, flyLayer}) do
            glide(l, 0.5, {Position = UDim2.fromOffset(0, 40)})
        end
    end)
    task.delay(0.6, function()
        for _, d in ipairs(stage:GetDescendants()) do
            if d:IsA("GuiObject") then d.Visible = false end
        end
    end)
    task.delay(0.65, function()
        if after then
            local ok, err = pcall(after)
            if not ok then warn("[hazel] console failed to start:", err) end
        end
        for _, c in ipairs(ties) do c:Disconnect() end
        if cameraTie then cameraTie:Disconnect() end
        if worldBlur then worldBlur:Destroy() end
        portal:Destroy()
    end)
end

on(closeBtn.Activated, function() if not launching then fadeAway(nil) end end)

local loadSteps = {
    {0.14, "Checking cache"},
    {0.40, "Fetching modules"},
    {0.68, "Fetching modules"},
    {0.89, "Verifying"},
    {1.00, "Starting"},
}
on(play.Activated, function()
    if launching or not unlocked or not selected then return end
    if not catalogue[selected].featured then
        flash(catalogue[selected].name .. " isn't out yet — pick a live game", T.dim)
        return
    end
    launching = true
    playSheen.Visible = false
    playFill.Size = UDim2.fromOffset(0, playH)
    task.spawn(function()
        local shown = 0
        for _, step in ipairs(loadSteps) do
            if not portal.Parent then return end
            glide(playFill, 0.4, {Size = UDim2.fromOffset(playW * step[1], playH)})
            local target = math.floor(step[1] * 100)
            while shown < target do
                shown = math.min(target, shown + math.max(1, math.floor((target - shown) / 6)))
                playText.Text = step[2] .. "  " .. shown .. "%"
                task.wait(0.028)
            end
            task.wait(0.15)
        end
        task.wait(0.15)
        fadeAway(function() startConsole("Combat") end)
    end)
end)

on(portal.Destroying, function()
    if cameraTie then cameraTie:Disconnect() end
    if worldBlur and worldBlur.Parent then worldBlur:Destroy() end
end)

-- ======================================================================
-- motion, every frame
-- ======================================================================
local beat = 0
local lookX, lookY = 0, 0
on(RunService.RenderStepped, function(dt)
    if leaving or not root.Parent then return end
    dt = math.min(dt, 0.1)
    beat = beat + dt

    -- parallax: deeper layers lean further after the pointer
    local mouse = UserInputService:GetMouseLocation()
    local size = root.AbsoluteSize
    if size.X > 0 and size.Y > 0 then
        local tx = math.clamp(mouse.X / size.X * 2 - 1, -1, 1)
        local ty = math.clamp(mouse.Y / size.Y * 2 - 1, -1, 1)
        local ease = math.min(1, dt * 2.2)
        lookX = lookX + (tx - lookX) * ease
        lookY = lookY + (ty - lookY) * ease
        for _, d in ipairs(depth) do
            d[1].Position = UDim2.fromOffset(-lookX * d[2], -lookY * d[2] * 0.6)
        end
    end

    -- aurora curtains sway and breathe
    for _, c in ipairs(curtains) do
        local sway = math.sin(beat * 0.11 + c.phase)
        c.object.Position = UDim2.fromScale(c.x + sway * 0.035, c.y + math.sin(beat * 0.17 + c.phase) * 0.012)
        if c.object:IsA("ImageLabel") then
            c.object.ImageTransparency = math.clamp(c.alpha + 0.1 * math.sin(beat * 0.45 + c.phase * 1.7), 0, 1)
            c.object.Size = UDim2.fromScale(c.object.Size.X.Scale, c.h * (1 + 0.06 * math.sin(beat * 0.3 + c.phase)))
        end
    end

    for _, s in ipairs(twinklers) do
        s.object.BackgroundTransparency = math.clamp(s.base + 0.25 * math.sin(beat * s.rate + s.phase), 0, 1)
    end

    for _, m in ipairs(mists) do
        m.object.Rotation = m.base + beat * m.spin
        m.object.Position = UDim2.fromScale(m.x + math.sin(beat * 0.05 * m.drift + m.phase) * 0.05, 0.9)
    end

    -- fireflies rise, sway and pulse
    for _, f in ipairs(flies) do
        f.y = f.y - f.rise * dt
        if f.y < 0.2 then f.y = 1.05 f.x = sky:NextNumber() end
        f.holder.Position = UDim2.new(f.x, math.sin(beat * 0.5 * f.rate + f.phase) * f.sway, f.y, 0)
        local pulse = 0.5 + 0.5 * math.sin(beat * f.rate * 1.7 + f.phase)
        local fade = math.clamp((f.y - 0.2) / 0.25, 0, 1)
        f.core.BackgroundTransparency = 1 - (0.25 + 0.75 * pulse) * fade
        if f.halo then glowTo(f.halo, pulse * fade) end
    end

    glowTo(moonGlow, 0.85 + 0.15 * math.sin(beat * 0.4))

    if not unlocked then
        unlockSheen.Position = UDim2.fromOffset(-60 + ((beat * 140) % (btnW + 130)), -12)
        glowTo(gateGlow, 0.85 + 0.15 * math.sin(beat * 1.2))
        gateLeaf.Rotation = 45 + math.sin(beat * 0.8) * 4
        if spinner.Visible then
            for i, d in ipairs(spinnerDots) do
                d.Position = UDim2.fromOffset(8 + (i - 1) * 12, 6 - math.abs(math.sin(beat * 6 - i * 0.6)) * 4)
            end
        end
    else
        keyPip.BackgroundTransparency = 0.1 + 0.4 * (0.5 + 0.5 * math.sin(beat * 2))
        brandLeaf.Rotation = 45 + math.sin(beat * 0.6) * 3
        tagPip.BackgroundTransparency = 0.1 + 0.5 * (0.5 + 0.5 * math.sin(beat * 2.4))
        if not launching then
            playSheen.Position = UDim2.fromOffset(-70 + ((beat * 150) % (playW + 160)), -14)
        end
        -- the picture floats and drifts inside its frame
        showDrift.Scale = 1.04 + 0.02 * math.sin(beat * 0.25)
        showLive.Position = UDim2.fromOffset(-20 + math.sin(beat * 0.2) * 8 - lookX * 6,
            -20 + math.cos(beat * 0.16) * 5 - lookY * 4)
        -- cards bob, each on its own breath
        for _, card in ipairs(cards) do
            local lift = (selected and cards[selected] == card) and -8 or 0
            card.holder.Position = UDim2.fromOffset(card.x, 30 + lift + math.sin(beat * 0.9 + card.phase) * 2.5)
        end
        -- a spark runs the line, card to card
        local t = (beat / 6) % 1
        local run = rowW - cardW
        spark.Position = UDim2.fromOffset(cardW / 2 + run * t, lineY + 1)
        local fade = math.sin(t * math.pi)
        sparkCore.BackgroundTransparency = 1 - fade
        glowTo(sparkGlow, fade)
    end
end)

-- ======================================================================
-- entrance
-- ======================================================================
for _, card in ipairs(cards) do card.holder.Visible = false end
rowLabel.TextTransparency = 1
rowCount.TextTransparency = 1
showRing.Transparency = 1
glowTo(showGlow, 0)
glowTo(playGlow, 0)
thread.BackgroundTransparency = 1
sparkCore.BackgroundTransparency = 1
glowTo(sparkGlow, 0)
for _, c in ipairs(curtains) do
    if c.object:IsA("ImageLabel") then
        c.object.ImageTransparency = 1
        task.delay(0.2, function() glide(c.object, 1.6, {ImageTransparency = c.alpha}) end)
    end
end

glide(root, 0.6, {BackgroundTransparency = 0})
if worldBlur then glide(worldBlur, 0.9, {Size = 24}) end
task.delay(0.45, function()
    glide(gate, 0.7, {GroupTransparency = 0})
    glide(gateScale, 0.8, {Scale = 1}, Enum.EasingStyle.Back)
    glide(gateEdgeScale, 0.8, {Scale = 1}, Enum.EasingStyle.Back)
    glide(gateRing, 0.7, {Transparency = 0.45})
    glowTo(gateGlow, 1, 0.9)
end)

-- a remembered key walks straight in
task.delay(1.3, function()
    if not portal.Parent or unlocked then return end
    local stored = Key.recall()
    if stored then
        keyField.Text = stored
        setStatus("Welcome back", T.dim)
        task.delay(0.35, function() attempt(stored, true) end)
    end
end)

end

startPortal()
