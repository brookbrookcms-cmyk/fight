-- hazel.lua | Roblox client | Luau
-- Hazel — a midnight star map around a collapsing core, and the console behind it.

-- ======================================================================
-- configuration
-- ======================================================================
local CONFIG = {
    brand    = "Hazel",
    game     = "Fight in a Town",
    headline = "Fight and do parkour",
    blurb    = "One thing, done properly: auto dodge. Reads incoming swings and takes you out of the way.",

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
local ART_VERSION = "8"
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
BtJiKXFsW1lziPYMVRtYtpo2C2gZ9obTRtE4gZ1EHEuUQ2jBRtDaX7Q2DBRsFtNGwW0Gs7jwYs0bkdOUeDDmjyWJWXbZs0OaWKaV8FDjbJ4lU4mrElew0U1k
xpsslEy9M/lI2S7HHqus01yQcS6RD3LhqMYknEcaAmGqpIrrkukypsYaLpEZMUmyDkXqaciqS5JtiodU1U0KkOXcRcNRcVRVNFrTE48cjqayT4KZtm14rITx
JFHYwx3biGTGXYON36Cm1Q5z+RPjn5cSsgsSRfldNkI8lxDxxSZshSRTBItVUSwi6O1lsIJ9jMpF2LKovkz1a1rhBIsaVFCzqvYPPJ1NLLjsolhaNazJoblF
+6Llgw+W17EowfwbYwUvguxYE/YnscqcJV2Koxalyd2WmVdjLk01PhGp8SsdcEGm+xtWnb9izHpX8D0Y5vlSfYawz+Dt49MuLRd+GjQ2GPOZYSUTlZ4+s9dq
tKtj4PM6zHWR0b4oxqI1EsURqJ0xVaiPaWKBJRJgq2gol21BSGIq2j2Fu0aiQU7SOSPpNDiQnH0mormzjyxbS+cHufAljfwzcZxTtJbSzZXsG0uI2dLe3Ij0
KTlFcHE6Rj3Zkeuw6VbFwcOdyrJrmLBfsTWnOrHTp+xPyEvY53kvVyHgBab7HYWBfA/Iodl6uK9G5dkSh01v2O1DEk+TVjUV2RL5KTg88+nST7AtBK+x6ZY4
y9glhjXYz+jX5xw8ej2xuiGSEo9jsuKXFGfJhUmJy0zHHlufcUcG46WTAl2QY8VNcG9Zxg/Bp+xbDRRo6OwKonZcc56ON9jLqNNGK4OxKNmPVY3ZuVK4707f
Y1aXTuLVo1YMSvlHT0+ni64LakijTYn8G+MGX48KiuxNpI5X22yPG7F5bNbqhcEwY5QIKPBpyNJGdzRZE1BxISi/Yt3J/Am417GpE1jljkyLhJG3dD7Cbiy4
mufOLoocXbOpKCl7Fa06+AOTqMf8NnHyQqTPT6vCo4mcDNH1s1FjLt4FtL9nAbC4qjaLaaHAWxDBRtBRL9iBIYKNgtpft57BsJgp2iov2icBgp2g4lu0HEYK
NoOJdtDaMFO3gjtNDjwLbwRVG0Npo2icQM0omDPH1M6048HOzx9RrjErLXJOEakmS2kscTeMu3oJ1BGx5LRzNPLbBFnm/cnRNbXJNEXJGXzfuReT7k6GtW8g
5OzPGfJapL3ZOhqTtir5FvRGWRF6mpSRBxISylcs46mrmhPgzvP9yKzX7joaukyIlKy2MLROpqt8Cb4LXjBYyDOQnbZsWL7E44F8BV0eLIy7E4JXyWuMWjXK
fyJfTnZFbDGl7mrJiXsUvG/YsROKTLo4rKMcGmaotpEwReOiuUWi1zIW2MNKKZbtdBBFlcjDUYxZbHHJjhXwbdPtdWZq6oxRkqs24bLFGH2L8aj7GaKeX3Jx
xqRbNJIollUCZpq+OCL9ixYYpGJapr3M+o6i48cjpauurJRSKpzijhz6nJ/JTLXTfua/MdjUZIuDPM61bsro0S1M5FMvU+Tc44jJGBJQNCiiSija+mby2Pyz
TQcAZ/LGsZfa+ATQwVLHyNYy20CYxFXl/YflWuxZuGpDBnemi+SX4aNF12DY9jn6nEo9jPtNmq7mVHSRmt/SJKGZNnrsGeDiqZ4XHJxfBsxa3JD3Zz5ePtdJ
XuITjXBLueT0/VZJq2zp6fqkZUmzjy8VjXZ24jtGPHq8c13LoyUuzM9F05umPHPkrycIWKXJehrpYk2WTTK9PkSLp5InPq3Kw5FJNlZpyzT4KF3LOKIuNkoY
6JxSJtJIuIioleSNE5N3wVy3SYkNQSuyvLi3HQw4fTbFLGrGowYtPyuDo6fHXsOMEi2OSMS+6qUlUTNklyTzZuHRjlKTZJEXp2SsphfuWO6KKczRgyyaujXl
TZneO3yaiM7yNFWXLP2N0dPbL/wcdt0a9I4+J5ZPmzdhxzdWa4YIRfsXwUEvYWpFEMXBYsZepQruhPLjXFozWnO18axPg81mj62en6hlg8To85la3s1BncQ2
lncLRpdVuItn6FjaFaBqG0NpO0BDVbiLaWN8isLqG0NpOxMJqO0TiStg2wajtE4khMYdipUKkh8iohpUhOh0w2g1CXbjuYsuK5djfQtnIiOd5LvsSWGjdsDY
y7RmSklQ6ZfKAOPA2pjPyMu2BsHamKW2iueVo0yhwZsmM6cPaKnqGvclDPfdlUsLb4JY8Ts6Xii63IjLG2asWLg0Y8KbMX0uOV+Hm+w46XJ9zv4tPE1YtLB/
Bi8sXHnI6fIu5pxQl7noPwkGuxGWjj7Iz3McfZSGoWdOemogsFexNlXGOOP7F0cfHYvlj2xs52o1ex0Zoryz2JP5YRzqirW3shXyZlZ35T2y6CzL3J+bGvY5
yTHbJg3rJG/Ycs0a9jn+pj5Jg1+YrJrIjErGrTNYN8MqRZHLGXujmu6M0s04S7lkHosdP3NONfDPPYNa41bOlg18WuWZ5cE11lfyWwk0zHj1MZLhlsclmbwa
lbW90TPPA5PhksTbNG6vYxmDL+Gaic3XYXFN0dt5LdGHqcfRZvjB59vkCTXqY6OnVNRtg7JqIbS9RBJjpk0h0TGldMaRYohQwQUR7SyhqJcFW0NpbtDb9iYK
to9pbt/UEhgroe0s2j2kkGDVRMbidDVIxtHXjGKrSJUySQ0i4hKycG17i2joYNGPUzh2kzudI1EsndnnEju9FdGLxiyu1mkQg+SORiizF4mtUcjRJ5klyzK5
qMW2c7V6zikzP5r2dnz4/wC5ElnhXc8x+IyX7h+IyezJ0NeqjqIfKJ/iIP3R5P8AE5L9yS1eRe7HRderxzjJ8tGpPEvdHjI67IuzZP8AeOX/AHMz0Nexlmxp
UmjO8sL7o8q9flfuL8fk+R+a9nrfOjXcpllV9zzX4/L9xfjp33ZfzTs9Jvi/ckpQ+TzX46fyw/H5PuOh2ekeWK7NEXmVd0eceum/kX4yfyy9Ds7mTMm+6CM7
OPp88smRJnoNNp90EyWYFil2J6nNsx2vguWnoz6/HWImq4mXXzU+GV/jsvyyGSHrI7Psa6srPxuV+7IPV5X3bFsQbLGKhPNOS5ZTTbNPlr4DYhisyixbXZq2
r4DYXBl2sNjs1bfsLb9hgzbGG1/BpcRbSYM+xhsZo2htGDNsYbDTtE4jBnUPsPZwXbQ2jBR5bH5ZdQqGGKfLF5Ze0FcDFUeWgcEXUG0YYo2INq+C6goYYocQ
2lzjYtoxcUuCE4Iu2htIKNiDai7aFDBUsaZTlxUbI1EjOUWdeEYrnrE37FkMH2NUUkWY6bNWsqceJl0MbNeOCaLFBI5VqMyuJKOdouljv2KJYnZmxWiOp4JP
VxS5McotIxalvmizhqa6ktZB+6EtRF+6OA9992WwlNLmzf5M9nYz5k8b7HB1S3ZLNXmSrkpkrZi8HSJ6peiP6lEUac69Mf1KkjtfrMVpEtpKiSRMVBRHtJUO
hgjGI9vJJIdDBBx4ZgzxqR02uDBqF6jfFmqKJwbj2BIdG8YbtBlk5JWem0WDfFNnmOnr+Kj1+jntjE5c4sdDBo0ki2WmiUx1dIqzdQST5OHXa3qc8UItnO6n
t8rgpz6633MefUucas6zjiawyj6mG0lwM2IJD2kkSGCCiG0soBgjTGokkOhgiogkTChgjQ6JDSII0G0nQA1DaPaTodcCDBqkYmuTo6pGFxZ04s1BIdElFktp
pEKHRJJkknQEEjr9JdHM2nT6YqZmyLHWkrZFNJjm6RS3yZkKhrMjUeDl/mlyb9UY4LkWLDUR7SxRHtMY1ivaLYW0FAxVsDYW0FAxVsDYi2goGKtiDYi2goLk
VbQ2ltCoJkV7bDYWUFFwxPRx/io9PpZVBcnnNIv4iPQ4mo402Y5TUa1Iz9Qf8IitRBe5m1upjKLVnOcWtcfIvWRa5JykmxWjobEaYUO0LcgbAkJoe4NyBsKu
BpBuQt6BptCoHMN6GJo2htE5i3oYae1BtRFz5DegaltQtpFzE5kw1PahOJDzA8wGpqJHaLzGJzC6ltFtIvIyLmwasoVEHJkXNg1Y1QrRW5MW5g1ZaoXHyVti
sGrW0K0V2xckNWbkJyRWIJ2T7lOVNdiaYpcm+PLErOpSsuxTaabDZ9hbaNd4mN+LUJIt/ERZzKdB6jnbquxHPATnGXY5O6S+S3HkdciTS1qyP4MeWNss3WU5
Wzrx44xqWHCpPsa46WLXY58c+xl8Ncl7lvGi7NpYxRz5wps1T1imqKXzyceUsdeKOZcL9StfoW5OyIo7VmVFWNJkqJUTF1XX2HT+CaRKhhquh0TSGMNRrhnP
1C9R0/8ASzDng3I1wSsyHXYsjjZLy3fY6bGF2gX8VHqtLH0RPL6SLhkX6npdHlTgk2Y5TVjbOC2NnB102ptWd6Uk4Pk4OvSc2c5xVjcmxWyVBRpEUSQ0h0ME
eR2yVBQwJMbCh0MCTHY6ChgAsdBQwCY0woKGBtggaBImB2wthQUMEJx3EHhRdQ6NGKPJQeSvgvSBoezFPkr4H5KLqCiezFPkouwvy+wwHsxo89slvMyROMZM
3xCzyuyiCL8sGlyVwQsWLFddg5JpcBRzxtDn4D+hOhtDBCvsFEqChgjQEgkhgiFfYdcAQIKJUOiiFBROgoCelVTR0s+RrDwznYeJGzJzjoljNYJZp7n3ISlK
Xc0eWLy0ZwxladhTNXloflgxjqQUzW8YeWgYyU/uFM17EPYgYx0xKL+5t2L4FtXwDGPax7Wa9q+A2r4GGMbi/uGx/c1uKCl8DDqybGHlmvb9hV9hi9WTy39w
8t/c1UFDDqy+WHlmqhUMOrN5f2B42aa+wmrIdWbY/gHjNKQgdWfyw8s0CoGM/lj8ovoEhhjP5YnjNDQqGKo8sPKZcxjDGfyuQ8ovYmiYYo8tA8ZdQmi4Yp8s
Txl1BXBKYpcBbC+hbUBS8YqSZdJcMwanLskzp4+O1jk1pxK8m2u5geofsyuWoddz0zxucqeokuTJKbXYWTLZU5HTjxStelm5SVnSS4Ry9DzI7EV6UeXz+q78
PiqfZEUSl7AkGSGh0CQAA6GkMMJDHQUMMAnBP2JJDSGGIbFXYFBX2LKCuS1MR2qKtEY6uWOXctl2MGf8xZNSunDqEpKrZGc/M5ZzYvng24fymrMJU6HQ6GkZ
aQ2jSJVyMCNBRJIaQEUh0SBoCNBRKh0BGh0Oh0BECSQwI0CQySAiFEqCgI0MdBQwRD3JUFECQEqCgajQUSoC4ace5pxtJcmUHlrizXDjqWrtRJMzxVsHPcOH
cc5i8VyXAcjXYf8AQ5tI0BIAI8hySAGo0MYAL+giQEAIYgHQUABUoOmaN9qjHJ0rQ8M22bz0xfrSJoYHLGyQwAgVBQwAQhoAFQEhAIRJBQERckgoBCZKhARp
BSJUAEa+wUSoGBGhNEgYwQoVE6CgIUFfYlQUQQZGuSygoCugom0FAV7QonQUUQoTROhUBChNFiQNEFW0KLGhNAV0FE6Chgqn+VnG1z9TO5kXDONqsTlkZ38P
1z5ue2yLTZt8gfkHsco57TINHQnhSKJ4eAJ9OVyO2o+lHL6fjqR164PF5/rvwZGrGkCJUVCHQ6GkFRodDSJUBBIdfJJIdARodDSHQEaGkSoEgIy7MwZ16jot
cMwaheo3xjNVR7m7B2Rij3N+BcIvJmLKJVwA/Yw2QxIYwADGhgVAMCIEAwAKCg5GAqHQAAUADAAAAAAQAAAAAOwQ6AiBLaG3kCMnSZz8+WpHRnHhnPzaeUpH
XxWRnklp8jkbIc0ZdNhce5ujDsPLymtcamhhQHCtaAAAafIWFhYNFhYr+wA07F7gCBpiHYmDToKCwC6hlT28EcEWpFn6lkErNy+mL9WAMDlfrf8ARAAEUrAY
AIQ6CigAbQgAAAgQDFYAFjEAAIYBwDoQDACYAwAAHQCFXJKhECYuCTI0XAcAADAmgaAGxgVBQWMmCIPuNAwIiJUAEGgokxUBDJxFs5OoyJTdnVz8Y5Hl9fma
zM9P+Px2ufNr89fJF5lXc5ayv5JeY37nt/NzjdPNz3RCWZfJinJkLZehrt9PlukdeuDi9I5aO5Vo+f8A5E9u3D4wxJkYck6GIKGgoEhgKAaQwaSQxoYCoaQA
MAMALhol2Zz9R+Y6MqowZ16i8WaoXc36f8piSd9jdp+Im+ViRb7jADDWgAodA0qGgoEgadDFQyYaAsAQw0WOwAZDQAAFA+CLYWDTAVgQ1ICIWQ1IGJAwaaLY
9ipE0yUntMLFYrIuJCcU/gVhbB1PakNCAHVKwsiDYwxKwIWOxh1SAjYDDErCxCBiVgR/qAMSCyIf1BiVjTIAiZDEizGymyzGwYusLI2g3IjWxILIX9w3BNSt
BdELQOSoabE0wshuQbkTTYnYWiG9BuQ0TtBZByQlL7gWWvgLXwV7vuG4Cy0ForUkPcgJByR3i3/oU7J8hTI7w3MlNMP1LcGDLldY4N/0OvpPD2pzwctyS+GT
Yrh3wD7m3W9M1Olk08baXujA3TaZdgkIi5C3BnUw/oQ3BuGrqQcEWw3DU1Lj4F/QjbC2DToCO5hbY9LqQmxchTZNhoAFF/DJLFN9kxsNQAtWnyvtCX9hfhc3
/wBOf9hsNZdU35Uv0PGdRk/xDPfT0GecGtkufsYJ+Gs2WTlsPT4PNx4fWOU14mMr9mScml2Paw8JZnfEf6hPwhmcaWz+56f9vhrHWvDvKvdg8qPXPwPqG23k
hFfqTj4IlXqzmr/lePNJwcvoct1HeS4NPTvDUdJX8Vv+h1odKxPvN/2Pnefy8ed9O3GY8jjdNltmdug3M6xz3Gix2jNuf3HuZTs0Wh2jPuY9zB2aEx2ZtzHu
YOzRYr+ClN2TTZE1Ox2QsdkxU+CEoJ9x2FsuFR8pE4RSQkxj2kSBEbBMipXyMhY7GUTAhYWMFgFe4LGCwCuw3DBYJEbEpckwWWFkHIW4YLAIbg3ATsLI2Kxi
rBELDcBOx2V7g3D2ixMdle4W4ntVu4dlW4NwyntbYrK9wbhlPazcx7incPcMp7WqRIoUuS6PYNQx2KwCgYgsBhYR5HRGSHYwAViJDJYIgSChgiTiIaBlKTdh
bBgwYVg2NITXJDBYWMBhhWAwGGEHNk0iPuTDCYufYmxwW58lxcVuxpP4O1h6PKcIyclyrLY9HhdSmYtTHBqXwG35PQrpGGPebF+7dPurcx2Mef2v4YVJqj0n
7t0657k1odLFW4Idh5na7XDPRdF6XjlgWTOnb7JgtNp96jHGuWd3DBQxxio1Ri1rBiw48fphBR+51IR8vSJf6nyYcEHPJBXzZu1D/iUuy4OdrUZ8qjJNSW5P
ucHqPS9LmbUGscjuZpUmcCeWtXNCWwri6jpWbHJbFvXyRXS9Q/8A5Z3ZZKjy239wWf09zpOVc3Fj0jO/9NE49GzP3R1Y6h3Vk45qVNk2jlfuWdeqaROPRfTb
yL+x0ZZ/axSzccMbRhXRoVzlX9iyPRsD7uT/AEZo87jh8hHN9x7NUPpWli/9T/qWw6dpV3i/7jnkt2hxy0u49mlHQaZO1EvWl06SrHH+qKPNfySWao1fIyi2
GHA215cP7DcMUfy44/2KoZPuRyZPZMZTWiO2/wAqRCLW5poojk55F5ndtjKa0buaoanRnhNu7Yb/ALkxdaHJU+Su79ymWTgjHJXcuJq+bqFFMXwLLluHczxy
E6mrt9Pkj5nq4KZzTYoyQkw14+Ktktgsfdkz3xMLYNQQ6AGQtg9qHQUDISiG0a7jfAwyEog+B2KgmGAgKJICIASHZALIJ2CfBEAJWFkbGUMBBYDAQWAwQgIJ
iQrCwGxCABjI2OwHYWKwZGtNh7CsLBpoBWDfADsBWFgMZGwsKYEbC2BMCN0FgSXcvj2KI8s0R/KZpC9x2ICKdiGJgiUCVkIslYQ7CxWADsdiCwG2KwsCYGNE
bJR7BSfcfsJh7AHuDEDYDGRQ0wGArAgkmK+RIBiHfJPE+UVsI8VQsV6TFqKxQ57KhvU3LucLHqZRpPsSeqV9zHTWLcdieqvuyqOq9Xc5v4hSXD5Knkp8MnRn
Xd/FcdyqeoSXc5kNQqqTJOakuGx1WV1+jPz9Tz+WB6Dt/Q5fQsChpXOvVI6j/wD8OVdI2dPhUpTfZIk3bbJY4+VpIr3l3IdjDUU5l6WeR12by+qSi3Sqz2GV
XE8r4h0LyXlx2skV7e5qfU5Mss/a33Gs6S7nHjqvVsycNF3mqS4Z3mONdPzUndiefnuc+OaPFssdPlMYa2PUK+4POkr3GG01ywTS97GGtcc/qfI/PV0mY7j7
MTkoy+RhretQuaYo6jh2+TEpKXKYr/uMNdHzU1di85e7MmOXPJY6XdcDBojmS7MHkUvcytr2IuSfYYNvmccMi5c8GVS+SSdrhsYNXmUiPnd+ShPnuEkl/UYL
POba5HPIZtrTtOyX5kTBdLInHuVb/gi6quSiTUZUME3k9fclHJy+TM/zWhU02/kYOHj9ydohj7ssSPVGz4AKAoYWIBhhpjfIkhgHCE2BF9wiVhZEaKHYWIEE
DYABKACSHRNTsQWAE00AADTRY0xCGmpARGNNNCsAGmiwsAHY0WACHY0wsQyaaGHsAhq6aCxUPknY7CwsKFQ7HZKxWhUZ8+VwLLq9mlugtfJz3qmJ6lmsOzo2
vka57GDHncpGyL9INWRNEexmg+S9SVGKqYkR3L5DchGtTEyO5WDkvkiSpxJFcZL5JbvuMEgFuQWE0x2RtBaAdjI2gTQVIkuxCxpqgHJiTE2gTQNMbIWOwGAk
wCpWDFYMgaASAIbEgYBQYsu/czayucLEc+fwun28j3M2SUU2YsCyRy1CDk37I9X0jw3m1SWXUNwj8E52RnjLfTzyjbNWlx+ZkjBe7o9RqvDmnx4fRJqRyOl6
OUOpyi09sOU2cu8rc4V6PT41jxQgvhGjBHzMsUvkrXsbOnw5nN+3Y5Wyuki7O7ybV2SoqYW23fcDMaKXMTn67FvT/Q6Jm1arHJ9qVl+0r5Z4mcYdVxYsXD53
UT0sJONNnK1eq/Gdf1Oa/TupL9DuaaklSPTx4vPahPHKL7luKMmvzEpO7bVE8VJWXE1W4zruQrI+zNL5/QUaUhhqmEclcvkhJzs2yrbdUVuKcb9wbGWLyqRc
5zkqHXJZHgZT0zKWVOyyGbK+5dGCZNQVdiKpeWdcIrllyLsmaXBEXFJoJqlZZ1yhR1MoumjS9pF4037A1U9VNv8AKWR1UlScSyOJUHlJKwuq56lrlCjrNy7N
CnjbY/KW3gGovV8lWfUw7uyzyt8qa5QsmC6tEGZatWXLUxcbZVl08VLhElii+yA5eLuy0qxd2WHqjcMBDABiHZU0AICGmiL7kiMggAQkyiQAmADBCsEQSRJC
SBMhgY+CLDkmHVKgoVsE/kYdToEFgMOp0Kh2FjF6lQUO0FoYdSDgbYiYdRSCkMBh1Kh0FhbJh1Kh0CYWMOooKHYmxh1FBQWP2JYdSo52tOl7HN15rjEvFhtj
i+SNko9zvnpnGrAk2jcnSMWHujo443FHHksiHI9zLfLH5fBhcqnew3st8sNgMqrewc2W7A8sGVWpsfmMn5YtgMqPmMPMZPYGwGVHzWLzGT2B5YMqHmMayNDc
AWMGUvNY1ldA8YbCGUPKwWVj2CeMGUeaw81h5YbASVOGRtlyfBnhGmXorcSBsVgyYppjI2FgSAQDAN0rL+l4/wB4Zdumamk6bTuhabA9VmjiX+rg9z4X6Jo+
labZp4JSfMpfLMeTn1mEWdD8P48FTnFOfvZ6aOGMI9qI4pwgkGTLv4XY8nLleTpMjB1B3Br3ODhhWeUvdne1S4brk5EI3kdPmxxS6uS9NfB0kvK00EuHLkwY
alljGTS5N+eSlOk1UeLLZZUxVYxi/QEoOT4m1K0vSNRO6lt4Osz5z9WeqSw4tPo8Ulvk90v0N+ObU53I8rp8UIZJS+XZ2MOaCSW48dh1OpUfk6elyaidHtyS
PL7r0e9U/UOOaMVycyEdR2qxyhqE78tszbDK6i1MflBHLFvho403mr1Ypf0KvPlB9pIvo9vRPLFpK0Dkq4POrWP/AHF2PX/MidTXc3Dvng5UdYpR/MiePVv9
S9TXUi9q5JKbOatX/uRatVAmGtzlwQcraRn8+EuzF5yZOq61Nqhp0jJ+Ih27EvOhJVuGGtkJ8Eva7MkMqXFomsqp8jDUskhRk9vchKW5cMItEw1JTuTruWy5
imyh9rDzrXYYaMj96FCk0RnNcFe7amxi65WHuywpxd2WneOpgKhlAMQBMAxADDIsZGTBgYhWwse0SQyFhYExxIN8BGQwW2CashuDchiphyR3D3ED5GR3BYMS
AjY7IGmBEdhTChWMmg7ByADVAWADQWMQEwMBDIgsCLFyNTsmOyp2FMmnZbZztdybKZVlxbu5qcktcna/gnCLs6H4dfBKOCvY3+kZZ8aao3aeXBX5X2HGLiYv
KNStakPcZU2PdIzq9mhsEzNcguX3GnZqtCsyym1yymeqr3LPZ2dG/uRv4OXLWP5JYdS2+5cOzqBZTDKnEfmIY1q2wsq8xfIeYiGrbCyrzEPzF8g2LLFZDzF8
hvXyQ2J2OyvzF8i8xfINWWFkPMQnkRDVi7liZQsi+SSyL5KatGVrJEfmL5BqYFe9fI96+QqyxMjvQKaA29MzLBq4Tfaz3Gj6gpQjUu3sfOnJVx3Ol0bXvFkU
Mkjnz46m4+iYszn3fBsxyuJ5/RahSSpnVw5eO55uXHGpdas8d0avn2PmXinq3W+lZcmzSXg3emcHuZ9F1Oqx4cLnlmlCKtyPnPifxpppqWHQJZpdt3t/UcOX
WrZrxObxlr55rlmlCS9ju9D+oebC1DU1kj7ts831Lp2LV5FqZRSlPvt4RgfTMUb2po9P68eU9xz/ADuvufSfFPTuowi4ZVCb9nwd6M4zW6LTX2PzZHHm08lL
T5Gmvk9D0bxn1Lp84wyuUo/DZi8ON+LLZ9fcpOk2+ElbPhfjTXfvHxHqJJ3HG/LX6I9nP6haXP0rNHbWdxcV+rR80g5ZM0sk+8nbN+LhjPPlsbNPi3NUux3u
n6dNJ0czRRTPRdPh6Tpyc+LTiwK1wXywpR7FmOPBZy/Y4V0Znp47PuVx0sJcuK/sdCS7KiMY+l8DaY5eXQYpN+lX+hnn0nBJfk5OzVsk4KhtMjz37oxr8raI
S6RL/TlaPQ+Un2Dy64ovepeMebl0zOl6Zt/qUS02tx/6Yv8Aqes8ul2Kp4016ka/Sp0jyylqYLnH/Yf4rIuHCaf6HpfIS7JFc9KmraLPLU/OOA9XCSqSaf6E
FlSlamdmWixt8xX9UQydMxd/LSNTyJ+bmR1S7biz8Tx+Y0S6Tinwk0/sQfRoJemU0/uy94nSiGre2rHHUyRml0vPF+jJ/cg9BrI/6k0WconWt61Tfd8k/wAQ
17cHHni1cXxC/uCy6rG/VikybDK60s6l9qI+cnxfucyWr95xaf6Fb1kX7tf0L6MrTB7Wye9FF0NM6Ru3Kv3oW9FI+Snard4b0VDB2qe9BvK6HRDtVm8ryT54
BIHEanaobnQrkW7eBbUXsbVdy+RWy3ag2l7G1U5NDUmWbQ2onY2ob2G9k9qDahptRU2S8wW0dE1e1NTGshDaFDTst3jUymh0RdXKY95RTHTFOy7cPcUcjsh2
XbgUkU2FjV7L9wWUWO2E7LtyHaM9sdsL2X2OPJm3M06f7mav1Og2/YtpBRjF6qdrDaXUgdDE6qa+wUXpKhUhh1U0Oi2kOkTDop2iUUX7Q2lw6qNq+A2/ZFzS
Chh1U7QouoKQw6MGr4gzjTbcnyd7XR/hs4U+JHXxxm8SX6l2DllDfBPTSqZ05T0mOok1EKZbiW6CJ7DjdMrPTHUi7YHlkMqin8i5+TQ8YvKKvtTz8hUvku8s
TgQ9qfUFyLvLDYxp7UXIdyLtgbGTT2puQNy+S3a/gNrGntWpMN7+5ZtFtY09ob5fcanIlsYbRptR8yQLJNLmzRpdPLUZ4Yofmm6R65eCM/lqXmp2rr4Jecn1
ZK8U8skhPNKD3W00ewyeEZ4vzy/sjy3irR5OlpRUZT3rul2M/pxXpa7/AIZ63i1UdsZrdF7WrPY4NRFRttHwHpmrn07UPJgbtu2meoj4uzrBtS9Ri2cmpxsd
v6k9bm1j0enytJ8zSfdHgHfu7LNXqcmr1Es2Z3Kf/QqXajnlblrq4n5mghf+lsqavv2JdMe/Dlh7vsJ/HwG9QcbRVLCn3XYvsH2J/wDqfXIeNQ1Uo+z7I34Y
WZ+oR25sU/nuatLLse3hbY8vOZXS0UKo9HoYVHk4vT43yeh0a9FMxzpxbcSuJZiVyIYuEXYorccHRDNxJELrgtypORHYuAE0l27g05L4LNqHkjUOAKk17EVz
L7DjHgmsdLkCNqhX7USlAjVMaIyg+5XKNovu0QlH4GipQrkhJXKl2LpLjkUIrcBCMKqhxhcuxdXwNRaYFM8SbISxemjVKPPJCSXYuowz06SXA44I7uyo0ZI3
LglGNRd9xtMc3Np4TbuK/sUy0GNxdwX9jpuI4LhjauPKQVktqIQ7sluPZGLNOlY0kKwsuJ1OkOiNhZcOqdITpEbCyYdUrDuRsExi4nXAcfAJ8AMXBx8Bx8AB
TBx8AAAwAAAwALkZDCAYBcAuAoKImDgK5ChgwUFBYWDBQV9xiBgoNo+wWDCUfkGgAYuBIvwrgosuwszVkaRBfArMtJWJiBhTXYdkV2CwJAmJiAlYWKwsBgKw
sgY2Rsb7AZdd/KZwZ/mZ3dc/4bOBP87O3j+OfIpdiGKVT7jm+ClOpHX6y9FoclxRsTON0/L2R1oO0cObcWCCyNmVTFQkOyBrsKhvsJAFDpfAAwEl9h0qAT7A
G1BtQ0wAW1BtXwPgXuDBtXwLYqJWCf8A0IY6/hXTrL1nBxajK2fU43E8F4DwOWty5Gu0T3dnm8v1uRN8qnRmz6HTamDjnwwlfyi/hknyuDjVfPPG3hDpWHp2
bVYYLFlSv0nyGP5n8L/qfa/qlq/I6G43TlwfEsVtK+WdePw+r0HsCGaGzpM9mqin+Vpl2ROE5J97MGCW3NBr5Onrv5rku0uTNVRYinJmhB1KcU/uyt6rH38y
H9yVYOpq9PuXdNC0mZNIrz58c8E4749m+5z9Fq8e2Kc42vuejxcvXtw8nF7jpck0j0GlVrg8l0fVQnSUk/6nrOnyTpWXl7Znpvxpvgug6fI4Y17Mbx0+Dg0q
nzMTi0+GWPh8oEk2FRom4uUBqroHadLsEQhDjkeRNrhk5XXBCT4Ar/UTV9yUo07BK0yiNcCrsT59hNNhVWXuChXKJyjZLbSCIwdPsXQVxbKopsvgqXIFTj8s
qkqZfJlTTsCvaxc9i37e5CTpfcCFfKEo1bHO2gxu+GB46JIgmStHviHYWK0FooaB9xWADGKwtAMLFaFYVYuwyKaHaIhgILGIYCsLAY7I2FgOwsVhYUwFYA00
MiBkSAiFgSFYrACVgIAabYCsLAPcdkQAkXYTOi/CyVqNCECFRhTQ2RBhTAQJgME+RMF3AlYIixoAAEPgBe5Jsiw4Aza5/wANnByP1M7mu/lnCyfmZ28fxz5K
59ii+S3I+ChPk7Rmt+ik96O9hdwPP6LmaO/g/IjjzjUW3wAkDOTRgIQE2CI2NfcKdgRY74Ab7gxMH2AaBsSBkDTFfIkAEnIFwRJR5JR9C8B4HDQZMr7ylR6n
2OX4Zw+T0bCqrcrOoePyXa3CGna4Eu41wrMLXyv6x6v0YsKfY+Z4FxZ676parz+ryjdpOjyWFVBHafEi0YAaC7VR1s736PFOuyo5S7nS0reTp0o3zF2Y5NR8
v8ZZ8/798vzGoJKv7HAy6nPDJJRySpM9R47wqPUsGSvzp8/oeQyu8khJ6RctdqKrzX/chHU5YzclN7vmykGanpPrv+Hut63T9S08VmbjKaTV+x9/6NncowbZ
+bujq+p6euGpp/8AU/QPQs38OBvj7jHL09tjmnD7jbe0y4JNxT9qNMPUuDnWRaaRJqPuuSGLmTv2JZZersFRStO/YlJ+nkipcOLJKPqS9gE5N1RHKmkqLdtf
2IfmVsCMo+kSpIbRFR4YE0lVkWuCKbTomroBVwJLklLhEY/mAlGK5HJ0ia7EGuGBDvyOS4F2QP8AKBTLiVoKtWTpcirgCO308kKiizlodWB4PI6qiO5llbh7
D3yyOdqu5BcizYGwvaJqvcw3Ms2BsHaGoJsLZNRJbB2hqq2Fui3YDgO0OyEW6HuZLaGxjsdi3MdsNjDYxp2o3MNzDaGwmnampDUuCO1htY07J2FkNrY9r+Sa
vZKwsjt+4bX8jTUtwWiO1htY2GpWLcqK58K2ZM2em0ans10IysknycvDqueWbseRS7C8VlXMLIj7mWhYCoAhg2IGFFl+BmcuwdxRqC+BewI540Yg5E+4U7EA
BDBdxDQU2AmCAbATfI0AAgADLr/5bOBN+pne138tnAn+Znbx/HPl9V5WZ75Lsj4KPc7Rit2hfrR6DA/See0P50d/C/Sjlzb4rkMjYHJpIBBZADEwXYBgRHYD
QMQWFNAxAwGmAuwIgbLtFBz1WKC5uSX/AFKTq+GcH4jq+KPsnu/sZ5XIPqWkx+VpMWP/AGxotGJniv1uD2Iaiahp8kvZRbJnP8QZvI6RqJ+7i0v7DjPZfj4N
4yzPUdWyy73NnMxKoov623PWKTfdlWP8p3sypEhMAJVNdzf0lu8sH2cTB3Ro0GTZq8f60yWDy/j7TNxwZK/l7r/qfOZ/mZ9r8RaFarSajFVyatHyXJ0bXRlJ
fh8jSfdRZIVzRe5ul0zVx/PhlH9VRmy4ZYpVNIo29BX/AHng/U+49ByVGCPiPh2O7qmL47n2ToUm8kUdeE9OXN7zSZLgkzdB1Hg5ulh6Iv7HRx80c+X0izEu
eRZo3LgnHh8lc3cu5FRplkrSTvkg21SHK3JfADhK2+S1r0pIpiqsnGTsCuffuVqTjL7Fsqt2VSi7sCUncibVJEK9KZJu6+QJtJ9xKPqdA+eBwjcrsCPKokLI
Rt0BGaXyK1tobVSE4gJLlkbpkW6JR5jyBFt2Txv5IxTb+xakvjkDwePuydlN0hbj3SOdi60StFG4e5lwyLrQWincCkOpkX2hWVKQbhhkXJobaKNwbhhkaFQu
CneG5MYZF3AWircG4L1W2h8FO79A3Ew6ruA4KdwbkMOq2gdFTl8BuJhkWcD4KkwsYYttDtFG4N46ph6mthxs79TOpnk3A5c8blJnThiWYz7qfBu0eZppNlK0
7fsXY8Di+xu2JK6cZpoE+TNG0h7mcq12aL5CzPuaHuZDsvTHZnUn7FnNC07G3yX6eSsz0xptGTXQ3qh70c/e/ke9ka7N+5AmjDvYvMkmF7R0LXyK18mLzWJZ
WDtG+1XcSaMfmsFmYJyja2gtGPzmNZmF7NTGuxkWYazEO0amx2ZfOJecDshr/wCWzgZH6mdzUT8yNHOemuR048pGOVYHFy9iUNK3zR0seCK9izal7F/Rhl0+
n2OzfCW1IiuPYDN5a1q5ZCyM0zKR3uLIvZ0L4IruU4cqkvuWpjG4l7DRGwsLiQWRsVkMTsViTGA7CxWAQ7BMQBUj1XgDBu6lLLXEUeUs939Pnhx4c8p5IxnJ
qk2c/J8HtGuyENcxtO7F/wDnJ4v7bgR5rx5qPL6TsT5kz0yR4T6h5/4mPCn2R04Tazz+PlXVoepy+GZI8JG/qjiotzkkl3OLm1+DDFb8sP7nXn9ODY2DaXdn
ndZ4n0uG1je+X2ONrPEes1CawLbH7Eate01GrwYI3lyRivmzh63xXptO7wvfJdjwWp1mozzfmzk3+pmdt8uxTHts3jfWamcnCEIUq7HF1HibqWZv/iJQv/az
l6VcZH9ir2JBry9S1uX+bqss195GWUpTl6pWxAyK6/heO/quO/ZM+x+HlzFnyHwjz1WKa/0s+u9CbW1Hfh8cOf17jSTVROhj+TlaJ9jqY22ceX1YnK+4Ku7G
vV3INe9kVJ8vjuEk1XyKMqdjbt2ANqxwfqIuPNsEvdAQbubouXKooj/MNCQC9qI1TscnRBtsC3vyg7SK4ukXKpO/cCua5K7osyOrspgrsCxtNguSEl7hF8cA
QnSGq2kJrvY12QEuUyV8fci7ojymnQHgpCTCb4RGz3Rys9pDRCxplxMSsZCx2MMqQ2QUh3wMMqQe5FMYwypCFuCxhlS5BMVhYwymArCwZTAVjTBlDQA2KyYZ
UkgaFYWMXKKCgsLGGUNWqI+WvgkFjKnWlsSGoBYWMqdKHFC2DsVkxeo2oaigYkwdashFMsUSGNlpmtTijtDYTAmGIbEGxExDDqW0HFAMYvVHYg2EgsYnVFwQ
KJKwGHVHahqKGgGHWo7B7UOxDDrRtQbEMBlXKW1eweWSAmVMR2IHjVjC2XKdScEGxDsLGUwthVnglGy6yrUv+GxIWMENRsnR0cGZSjycDNays1abLJI656Jy
x23JBaMCyOhrK6ML2buAMazMazML2bEBjWdkvPB2awMqz8j88L2abAzecl7klmRF7ReTx5smKW7HklF/Z0ZvNQ1kXyKbHe0PiTqOkfpy718T5PQ6DxzHiOsw
O/8AcjwXmIFKPyZvilNfX9H1/p2rS2Z4qXfa/Y+feNdfjzdTyyU04x4tHC3K+G1+hRq2vw2Vt36WYnj6luvE+PdfjXS8scGb1t1wfMJ6jLP82Sb/AKnofFOS
oVb5mzzPwjnz9104zI0Yce+GSVtV8ko5J4m9s2kTw+nTSfyU5PymUt9qZNyk23y2N8WiK7jDTVpv5WV/ZFBdg/8Ah8v9Cl9gk+gXYEHyFr0Xg2LfUW/hH13o
ML22fKPA8VLWzZ9a6HFpxO/H44c/r1ekjymdLDwzHol6Ubaqjjy+rE72xYkrhfuKXsN9iKjK0rGn2E233Jpr4ATfIfLQor1cjlx+gEIv1WXqVxKIfmL0wIth
Ff2IybcqJtVHkA22Tvb2IKfFEn+XhAQlzdhjpoaVxdkMb5oBS4srT/oTm3yVOW0BtppoSa4RXd3RKC202BZJ8cBTrvyKDvuiU+HwB89yukiFksz4RWme+fGc
SskmVjTKYnY7IWFgxOwshY7KJpg2QQ2BKwsSfAWESsLI2CYErJJkLBMKnYEbHYA2FisRVSsdkQIJWFiCyB2FisAHYgABhbAAABDAsxsuRRi7l5mqdoLIe5Ii
4LYWwAIOR0IAp0IAGAAQWA+R2JAUMX9gsLALY7FYWAAFgQDbCwYgHYf0EOygsp1L/hstKdV/KkJ9SuHN7s1HR02L02cv/wCf/U7WmXoRrn6jjiXlhsLqA5bU
ys+x2Gxl9fYK+w2mVnUWDTL9obRp7Z0mD4L1AjKBNFNjst8vgXljTVW77j3P5JvGR8saaN7BTfyN42R2MabUlkaKtVlf4bJ/ysntZn1qf4bJ/wArFvpZbr5H
4lybtU4/DbOKqOh1+W7qEznLvR5r9eqfG1qtLjXvZTkXDo0ZuFjj9kylojLMN9icoEXjfyNb3WjC/wDh8v3ooZ1OldK1evwP8PBONmt+Eupp/wAuJZxt+M7J
XAQ13O5/2V6iu+OIl4X6jvpY42XrVvKOp9P4btRmddmj670rGo7Twng7oeTp0XLN/Mn3SPo3TcfpVnSeo48rtd7SL0o1Mo0yqCRe3Ryv1Sm6XJLd6EQUrfKG
n7exFEG5Nkk64IflY0/cAb9QbvSQk+eQb44AtiuBrmRGD7E2vcBpeojkskmKcqTAUIp82Wb6pexTicu4nN1yBpnNVRnfplwRTd8hKVy5AU5cW2QvfEjllxRH
E6QEWtsrss4aXJCdNgpU6Athu20WS7U+5DHLkc3yQfPc/ZFSLcybUa+QxwVco98+M6r5GrLnGIbUU1TYWLK9rK9/2CdltjbKt4b/ALFOy1MdlW8FMGxdYWVb
w3A2LbAq3j3F02LLGVbh7mNNixMZTudj3DTYtsP6lW4N401bYWyveSjbY01NOwsuxY01yWPCiarLYWafJRTnio9hq/EFyBUpD3OyanZaK2VyyUEMqfuUlWWN
MjfIWFX4u5dZnxdy8ysHuP2IIkRTAQWAwsQWA7AVhYDAVjsAAVhYDAVjsAALAAAfAAIAEAwFwMAKdT/LZcUan+Wyz6lcVL+PZ2dL+RHGX847Gm/IjpzZjQw9
hPuFnJcgHQrHYMgFQJlkYOTRm4s46roKLJwaRVurgn0vA6FXJKxWMZ6k0KiTYxYl4IUKibCiYnRCjLr0lpM7/wDCzZXJj6v6enal/GNk5RZw9vhvVJb9dlf/
AImZ8S3Tj9+CWqlu1E38yYaWN54/CZwr0f0053c/0VFb7DzO8kv1I2GAKuUMBg+i+BIbelJ1Tbf+T10U3E4PhbF5PScUWuWrO9il6VZ6/HJI4cr7Z8kaYYsW
6SdcluT1M0aTGmLjPto02CpJruzv6LHtijDpsatHX08aRx5104xtw8RRbKlEqw8k5ccHFtJNMU2vYhCSTFF22AXbHyQumg33MBL1PknH/oQfEyaoBp8l8HcX
ZSlzwT3JIgm+z5KZWw3W2EfgBxdcBkXCDIklZXLKq7lBF+rkjO3k4Kt/qdFqd9yaIS+5CLJN3ZDckyaHfJZjW7llaV0WRlTpDVScq7Dcr9yE65/UJL3Gjxul
xxnKSm+y4JZcUYr0s5+qySxrG4urZdDI5Y+We6MIZOOw4ydCsTbrg0irNJWW4MPmNFThcvUaY54Yo0u4pItyaSMI2Ypxp8Dy6uU3V8Bhxyyy4HwvFGK4Gkjo
Q6dNq6I5dE4LkzOXtnpWHagoeRbWR3Gvp1S2j2kN4KRMOqdIaSK9w1Ohh1qe1D2or3j3jDrUtqG4quO4o3LhI36TSOXMkSp1qvS6N5pLg6i6PJRuiemnDDlj
E3dY1MsWm3Q44M210kxgj0ySXcUunz22c7F1fM5VZ3umZ5ZsDcuS3Ys9uS8Ek2mZdVjpcnbmk8kjmdQ/I2ZnLa69Zjn4cXmSpHQx9KnONo42LUSxZXR3em9W
caUkdMuOHX2qzdEytcJmaPRdRGXZnp8fV8TSVI1Y9ZinBukc+1nperyGTQzwxuRmZ2es6uMuInHwwllbo7Tl69m+08T5Lwx6TKq4LJ4ZQXKM61isbZBumDfA
VKx2Vod8BE7CyuwsKssLIJgBMK+5CwsImFkbCwJWFkQAkFkbCwJJjshYWFTFZGwsCVhZEdiILKdS/wCGy4z6r+Wy/wBl+OOn/GOzpn6EcVfzjr6aXpR05X0z
K0XyOyDfIzkvpKwsiDKuJwXqOrpcMZRTZycb9SOxo36EcfI6cENThUU6ORk4yNHc1T9LOFl/msnBeVTvgSF7EsauR1chQ0a1jio8kJbCGs7sEy17CLSfYbTV
bZzfEWXyukapv/6bX/Q6EuGeb8d53i6DmafdqP8AcnL4s+vj0nuk2X6Fep/pZn9zTpOITfxwee/XW/Dly2xUgsLI5glijvyRivdkLNnSILL1PTw+ZpF4/Ur6
r02GzSYFX+hf4Oljbrn2M2GO3EkvZJF90j1cfjz8vqUVumdTSYlFdjFpocKVHY00LSMc61I2abHxbOjCCUTLgjtirN3G3g89rpEoOlSHOVMq3bUSk7jZlTlJ
EYPuQ3c0SgyhvkXZ8CuphkdcgDdsbb4EmqCT5RBfjFN+6EnTE2miAi+SLnTbRFv1fYi5JNpdhosnk3w5Znk6aB9+CqU3uLosUqkvuXwMrd0WxlwlZBZJVdGd
3yycpV/QSkk+ezAabpEk/gpt+/yG5Iir1Ku/ISla78FLlfKIudxafcDxWpSahfsyUJNxpE541kSvhLkjLLiwxpVZ79YxOGKlcgy5YQXD5MObWOXZ8GaWRvux
K1OLTkz2yqU7Ktw1bLqyLFJWbtHnWOStGLBDdNWdvSaKEknaJyvpXS02rUsfY53V9Y1Hg3SjDT4n2PPdT1Eck2k0Y4/WrZinzHPlj3FeJWi6MOeTpuOF5FbB
NmmOONcjWOBdXWawT+TRKEUjPKromp2G74LcUHNpLklptNLLLtwdbFhx6aFyqydiVHS6RQipZOCeo1ahHbAzarWOXEeEYt7lIT3V1t02Vzzxcvk63WZrJo0k
+aPPQyU+O5pnqJThTYs9rrDhhKM+Uen6RNLB8HC3JPsW49RKEai6HL2nF2J5YrLK2c3XzUotIp81ybbfJVkm2+TnOOV33Yyxw3K2DyxxSpdyWpnKMfSS6doc
mpyqU06O0uRyxu0OOeVKT7GvJmeNbUyeXJDT4tkKujnue5tsz6YtU6yTats19DzYk/VRz9ZzAh0/DPctrNWevRxvt7WE8MlwjmdVzwSajRbosM1HlnJ6zJY5
u2ceNu472RTuTDd7GbHni/dE3lVnVhcmDKVkXyS8xP3CLscXIeSLijRokpLklrYJQdHPt7dM9MEZck7M8H6mXLk6RipWFk44rVhsQiIWFk9nwVy4AdhZCwv7
hUmwTElbLFibAVg2S8pi8sCNhZGTp0KwJ2Jyoi2RbIlT3leZ7o0ICa5W1ieJqVl0JOKouaRHai9qktSxT3TS+Tu6fp3mYlL5OFjSU0z1fTMu/SNXyjnbXThZ
vtj/AHb7C/d3sGo108WWUX7Mr/eUiTXo/ith06jTjx+VGjEupNsM2rbg2Z5cbVlkPVZ43tOdm2+Z37g5+ZPuZdZCW9NWb4cU5WOrp9H50E0y+PT3F2YNBq54
YJM3R6lbSdDlsSZjTPS7sVLuZ/3Vmku3B0NLl30zX1XUPT6Bzh3oz2rnXE/dWZrj2Ix6dlT7HNfX9RGTR0eidTy6nUpS7M62WTWYWXQTXL4PJ+PekZdR0TKo
Otr3P+h7br+r/D5I12OR1nU49T0LUy43bH/g522zW4/POXFPE2pqvuX4PTppv5kew0mjwayWLHnxpqTq/c9Dr/posivp+pUItXWTmjz77bvx8s//ADsJs93n
+m/U4W4Z8U/skzl5/A/WsbdaZzS90isenmO/2Ox4Ux+Z1nDxzF2V5+gdVwNrLocqr3O54L6ZqMGsln1GKUFtpWa4T2csx7yMkmiSdvgrh6rslhTcuD0/Hn/t
2NIlsVnW0cbOXo48KztaRUlRw5VuRenzRqTpIo2+5Ob9Ko5VsOXLHvuNIpUvU7CMyWi6uwNpe5W5dgjJS47saqxu0qHNcEYNLh8BN8dxoV0vuOE7dMp3psd1
JMC+UuaIyy1GkJT9fIskY7WyCUJ/PJXOSsjCa9irK2wLdyvgryv1EYulZF8yCrovhDKrJOVRAnLlEXJbSEZtscq+AIOfCJxldWUz78Ek+ALZTSVIqlz+pTKd
SLE932A8hr8rxY47XVujnPJKTts0dZlWLF/zP/Bgg79z2wk9ascuR2QaSQXwa+Kshy0joYcFxs5uKXrR3tM15Rz58sakc/NePlGnp+sndcmbXvv8FvTpY4wt
96EnaJ8rf1HNJ4e5wY3PL3Nev1in6YnPwz/jL9TfH1Et139L09yxqRoXT3Xcuw59mgtfByZ9WyRk1ZPtc7G96GVcGXPB4nyb+k6t509xn6m15rsTldw9Me5y
RPRaXz8qtlE8iiuDb0NTlqE32NcrkZza7uLQ+ViW3uZs+hy5X3PQYoJwVk/Liea+XK6zg8r+6si7i/dk7PVTxxcTPtiWeY6vPLpeRuyT6XlPTYYRaLFjiP2O
ryq6XlD92ZbPWLHEPKiP2JxeU/duX4IS6Zmb7HrvKiN4oj9Vx5TH0uba3rg0Z8kNJi2Qqzr9RTx47jweV1k3LM7fY6cOXZiwsmRzlb9yCZC/kVnRhHUyqNmT
T66WLKv1NWRKS5fBR5OJvlo1PiyO9o+qOWH70cPqmaefK+TbpcUI421I5WrypZXTM8ZldLfRYMM2+GdHF03NkimrMGHUtNbTu9P6i4Jbka5ViM37o1HwyUOl
Z0+UzuY+rYq5RJ9WxeyRy7cmpGPTaWeKNNC1uOWx8GmfUYS5Rm1OvjKLVHP3rpvpxVBqbTNWPG64VmXU5fXaR2ehOOX8yO/9OW+2Osq7RYpRy+6Z2NVqtPgn
TiuDI+p6aeRRUTMtRiqa7por/Mzt61Y1pN8Y+x5aes25HRvh7HUjpZzj6URnpZwfqQtB1eMWlLsdOWrx6mtpz5bG+GVznjcUiieaUGdbJGO043UJKMl8GePK
1vlItjlk1fJNSk/ZmSGsgopUdLTZ8UsDfvR2yuG+2SScpcFsdNOS4TMU9YoZnXazq6DqmLhSonLZGt9qPwmX/ayM9JlX+k9Ji1emlFPgm9RpX8HPs16eWeny
RXMWUPh0z1mXyckXsS7HmeoR2ZnXYs5az1UWrCytsFI1idVidNHd6NmpbX7nAjyzraV+WoyMcm+PFb1rA1k3RXc5u18cM9Is2HPGMZrkl+H09flH6Yt4cnmt
r+BSlLhcnpvwunb/AClWbT6eLXA/SVOlec9Skmk7JybkuVyd14dO5L0lv4TT12HeQ6cnnEmvYFaZ6P8ACYPgX4PA/Yv6Sn58mDpeoayKMjsdZkpdPr7GfHps
EJXFcmjP5eXFsfY53lNXpXhZ4rm+Ds+G47dRE6r6fp+5ZptNhwTThwdL5ZZjM8d1yvFsZTlGjzHUp5MXScyb4ao9/q8GLUO5+x5zxdosOPoudw7nPvnHGutl
fPOiJvWadfdH2TFH+HH9EfHegc9R0q+59kg/Ql9kcN9nJCUWZ9SvT3NcncWY80ltaZuVzxx9UkrTSkn8nJyJRlUUkjq6t/Y5edVzR34udKMuTVpEnLkyadOU
uToaaFTsWkjq6WPCOrpznaZVXJ0cMlZw5V0ka0+AbpfYimqIZJWkrOetIyqyMXyGSqTRXu5AtT+SyDS5KJv08Di3sAvc0KTtc9ipduRylwAu0huXqRTKXNko
TV2BoTXDY8k1KPBmc/awb9NX2CiP5Szhoy7q4JqfHAEm/YhJ8lcpOwvnkaJ7nZPc2ihunwSUhoti6fA7+SvG1fcMvfgmiMpVYt4muO5WyCRKMn2KXImpraB4
3rnOLD/zP/BzrqJ0et/ysX/M/wDBy4py4XJ7pV/+VkJNxJRbZKOF1yi2MYwNVncPDjpps6kM0Ywqzjyz06iSjkcjHKa1xrTq577owrLKFpPg0ctGfLjvsXj6
XkgpW7bJwnFSRXHC2WwwU+Texyd7DqFLR7Tj5ISeR/qXYpOEdq7El8sz8HS6NLZ34F1KW7J6eTJglO/SbIRSW6fczq4oxabc059jpaDJDHlUY0c/PqPaI+mz
/wCITv3Fuwn17jFL0Ln2LVIx4J/w1+hRq+oYtKl5kqPJna467kdGcuDKnwzHg6rg1DaxyTZdGfpY659JdbtNL5LtxhxZFCNyK/3lhUq3KxmjpxkPdyZceVTW
5PgnuMjRf3ByOdqOo4NPKsk0mS02vx6i/Lkma63NNizqTTxHkNa/4zPT9Sn/AATyetl/GZ28F9axzQ3DTKt3A921Wz0SuSvV5NsO5y/xMr4Y+o55StRMeJTa
7M3Go6MNdkUdtsrV5JW7srx4Zt9jbp8Gzlj4LdPiUVyjUnxwVLj2HbvgzumLFJoe5ld/YW6vcgvU+O4nJ3ZnllUe7ILUwcqUkM1dapNSq0droMqtI4EZ7laN
uh1f4dkvsg65P/iWjn6bGnqIv7mvWTWfI5MrxbYTTLLJMS/Xoda66alfseLzY5vI3z3PQ59YpYYw5Odl2t8IcLhWPDp3ds7XT/TwYVwasWSo8E53Y1wjq5JX
DucXqNStGh6lqNNmHUZlNnPxy66cvjIsfyzbhbjhaT9jmZMrWRpM06fJJwaZ6dcMY8jk8jNGnxytPkuhhV2XwSQvKGLsc5KK5ZdFzku7MtluPK4xaOXKtx1e
mZXbUnZj6y9mSw6dkrOVeJvTFSM6Vz/NT9xrKvk4j1LvuNap/J1xicnexZE5rk7Lf8GNHkdLqbyLk9Vo8iy44o4+R08d9tWj/mo6adI5OOVZaRvTbZ5uX/Hs
4/NXObKszbaHJujPlb9zMuL6TT9SNKlwc5Sdrk1wbS5LdPUW7h39yiUnZCWR/chMarFvKFNtcEnJxXKB6W3YrKNz7kVkaYXI1bqXJwPGuRroWb7ujrqcm79j
geN5X0LKv/EiS1jlmPDeHeeqaT9T7Jip40/sfGvDr/710v6n1/BL+Cv0K8t+pTlwYtS67GiUjJm5bNxiubqXdo5+ZXwdDUJORllD1HaXGLFeHH8HQwR7FOGN
G3DHlGeXJZGzDSNuFqmYoWqNOOW1o5Wttm5KJB/zLfYrnL3K3k557GVTm/uVSlyRnkt8Ed3PI0XX6e5NS9Jli7T5JRlQ0aFIn/pM24tUk40QEmiuUtvKIzbU
q9iM5AWwknzRPeqZmi+BuXsA3LkW71cMg2QbAunKiG4qlJ0G74At3Et1FClQ22+QL4vktlJOJlWSkNSsGHklT7lblaI53S4K22kFTUldMJv2TK7t2LcrVgee
6pjeWGKMVfqf+BafQ7IpyXJfqcmyWL7yZ0cUd8Ezvy5YSONmjJWkjJPHkfsz0UsUXOKpbm6R6rS/TTr+s0mPPg00XjyLcnuRm+bIddfMIaeS5aLI45Lsj6a/
pT4k7PSp/D3IowfTrrmXWZNNj08fNgt0vUif7HFZwfPVGfwHly+D6Tqvpp13SabLnzaaMceOLlJ7l2R4/Hhc8qxwjum+FFK2yzz8TrXHUJVwhbZ/B9H6X9OO
udQwrNHSeXjlynJou130w69pcbnDTLKkrdND9+KdHzaCmu6LIQnOXbg7uPpOo/eePQZMLjqJy2qMlXJq8WeHdd4axQevxLH5nblMs80vwvFxE44Y89zHm1Tm
+9Io0izdS6jh0mnW/LmmoQV1bZ6bXfT7ruk6jotHmwpZtXflrcvZWavlnFnK808ho6flSzx59z1r+knipr/4RV7epE9J9JPFePLctKq7/nRnl5+FizhT0+T+
EuTzXjGbeNOJ7XrXhbqvh/QQ1HUsWzE3tvcu55nU/htXFea0/wCpjx8+O63ynp5rwvll+JalZ7eOSoHEwabS6ZuWNqLPZ9N8G9b6h0uOuwafdglFyXKXCL5f
JLU4RxsuT/h5P7HlJ5Z/i/fudyedYcuXBme3JCTjJP5Ot4c8JarxF5uTp2JZFjdN2jPecZ7XPaHTMt6eN/BreSkZ+udO1fhzVx02vxvHNq074NfhvpGu8Q+a
+nQWTy+JPd2Md59XMeC8YZpR1HpkzR4Nzybe+T/qdmfh3N1nrf7thFS1am47b90el0H0r69orlj0y+63I7c/PJxxnrtcnqGVPDweX1k7yyPZeIvDHW+maaUt
Top7V7x5/wAHz3PqHLUSjLhrumPDzl9JzmNCyJNW+Dp6PBDUQ55PPZ8q28L9eex6XwNpdR1nWfgtAlPO47krO3kvWdmOM2pPo2F+xKPRsK9ke5zfT/xJGLcN
Im1/4keT8SdP8Q9ChPJq+l5I41zui93+Dz8f8js30Zv3ZhiuKFPRYYLlo8bq/FerlNxgljfama+gdP8AEHinN5XTMOXK0+WuF/c7S8pN5VLxdvO9Hh/PlS/q
c/P1PQY+FJSf2PQ5Po14rlgcpY92Tu4OaPn3iXwz1Tw/rFh6ppZ4Zt8N9n/UcfJx5fKnVvz9Wxu/KizBl6jlk+ODn4Pu+V3Bv+Ioxfd0dvk1lfk1WWa5nQtE
5ZdRW92/c9t0/wCkfijqOhx6vTaVSw5Y7oPcuwP6XeKejz87U9PbxLu1JM5/7HH411ZNDo5qeOMp3uO0umRONo4T03UIrLJ8f6X3Povh/wAOdS67pnm0GDfj
j/qbo5c/NI1x4vKPpa+Q/di+Ts9V0+bpetnpdXHbkg+S/onTdR1vWLTaGG/JV/Bn916vOvpq+SL6ZfufQsn0+8QRi2tMn9tyOD1no3UejOuoaZ44+zXK/uSf
5B0eV1Oi8rG5WYFlStI9Noem6nr2qWj0Ud2afZXRzOueGtX0TWvTa1bMy5auzrx80v1OtczzLTM7knI9F4f8KdR67mlj6fic9qty9jP1/wAN6romqWDVtea/
9MXbRZ5eJlcGWOG+y6LjFHrei/TrrvVsSy4NO443zulx/wBDV1H6WeINHhlkjg8yMeXTRP34J0rxcZr2Deq7l0+nZsGWWLLFwyp01JHf1Xgbq2m6LDqc8S/C
yVxdrsW+binWvO4qlJI05lHElfuU49LkTTT5PRazwX1iHRI9VyYv+F2blK/YvLyyXCSvP6fMo6hU+LL/ABC1PSKX2On4a8EdX6/jefp+JTjHvyjt9V+mniV6
Jxjot9Lspoxy83Hca62x8YnP1MW80+IOk6/o2ulg6jp54Mqf+rsaPCXh/XeJuoS0nTIeZlUb23XB6Z5eOa49cZtLk9aPY9FnuSPOeIPD+u8M9VWi6lDy8y9r
s7PSsqxY4t+5y58tmx18cyu3B3qaLddq/wALpZTS7GLFlTzJol1aMsuhnGCts4T/ANe3pv8A59OVp/EmTJqYwrhs9Dmy+ZjhL5R4XR6DPHVxk4ukz2E5OOGC
fdI6eTJ8c/Hu+10HUkLWdS8hqKRTDJ61yVa/TTzSuKs5y+3TnrfoNb+ITtFkpcsw9NwTwxe5GiWTuY5X2vBZkz+Vj3NHOfWV5lUi7WScsDSPOyw5fOvbxZ04
5Z7Y57r1kNQs0E6SJJ8mHRNwwrd3L/NOd+uvH4Wq6hHTxo8v4t6os/SZQj/uR0OquWTiKs8v1+GSOhm5RaVo6ZOrhyt1h8Ou+q6b9T65hdY0fI/DPPV9L+p9
WhP0HJjksdOzNllQ5zavngzZsiS7moxijIt0yMo0xp3k4Lat8mtTEYQNeBVIoj37FsHU0S1canLknF3RS5IlinwzNVfOfp4KN3cJzM88vdkF0XyxTlRVGdpM
JysC7HL/AKk7pGWMifmWDGmM1RKMqZmb4sFK/cGNDlbsoyTqQ93FFOR8hVjm0lQSyeoqvgrlNgXvJTIufJSmCbAtcuOSMZEW/kUZE0WOXJZGfHJQpJsN4FzY
4z4KFIlGQXFk5JlWSVIHIqytsGCx7kypydEfM9rBjk9RdPB/zP8AwdXTz/hI43VXX4f/AJn/AIOhp5/wkzfkIu86tRiT/wBy/wAn3rxd1XqPSPpnoNT0hyWo
8tcx79j87ZM6WpxW69a/yfpTqfiTT+Gvpz07XajSQ1ePyktk/wBDyeR0j4h/7RfG3d59UW+FPG/XdT4w0bz63NGWWahkV9z0s/rX0nJjnFeHMCtV7f8AofOf
D2rjrvqBp9XjxrHDNqt8Yf7U/YivtP156/1Dpel6di0epnix58T8xJ/m7HK+hvQcGpwZ+u6+EZ+U2sal7Ne5X+0pKsPROUrxP/yO59I5fifpXrIafjInJcfo
SfFeN8bfVTqmp6pmw9Hzy0ujxS2xcOG6+TndD+q3Xun6iM9TqJarFfMcj9jxnSMenyeJYYepusHntZW+ON3J9y6T4M+n/VdXHTaLJLJml2isjsekeIyeKcXi
P6idM1mHG8aeWMZRa97PU/tEaXVaiHT1pNPky1f5FfseT690TR+HPqr0rQ9Ni44vOi3bv3R9T+q3j/D4NhpI5Omw1jy/l3NccF3LMV+evBvSuqR8W9Jnk0Oe
MFqI23HsfWf2h+s6voWTw/rNDkeLUY9+2S9uDF0D646XqXXtBol4exYpZ8qx71JPbfv2Kv2qpb9P0OVUm50v6G+15X2zkeQ8I/VbxPrfE/TdLqOo5ZYsueMJ
Jvuj6b9f/GXV/DGm6RLpOpnhlni3Np9z86eAMbfjTo0v/uIn2z9qLE8mk6BX+2X/AJFvCd8TfT5Z1n6geIvEGijp+o6yeXEndX7nFhq9RSW+Vr7kMOBwwr0i
b28ns8c4/HO2ut4dwavq/XdHoYW5ZsijwfrfF1vQdB1/SPDuRxU8+B8fDSXB8Q/Zz6E+oeIc3Us0LxaePol7brPY+M/AfibrH1C0/W9LkjDBgyRcI71+W1f+
DyeflOXLI6cY+V/W/pmp8P8AjXO8CccOo/jL45Pof7Musn+6utZsrclGUZc/ZHS/aP6FLV+E9P1SUKz6X1ZmueDz37M2pjn6B4h2KlFr/wDqZ7bwXPb131c6
dj8YeDMvVOjvdqtHJ3t7trho8x+zFqsuVdWhl7wlVfejm/RjxvHH42634b6jNfhtTnnHGpdlJvk+h/T3wpPwt4t67HHGtHqJ78T+1GJes6rj5X9Ptfkn9dcu
Fy9L1WVV/c9B9efqD1vwx4o0+l6Xq54sMsbbUX9zxX01b/8AeCzK7/4zN/5ln7Uq/wD1ppfb+C/8nSScr7SvQ/Tb636vXdUw9L8S4seTTZ3s87vL+ph+v3hf
F0DqGDqnTI7NJqWtyX+5/B8V8O4MubreihgUpZHmhVfqj9M/tHzx4vAfScWVrzlmg2n3/Kbn8OXpm+4/OktTPIvVJn0f9nrJKX1BjFXSx+/6ny3JlhtVdvsf
Tv2d8in4/g6r+H/5nfzW3hsY4/XrfrX9QvEHh7xvm0PTdZkxadKLUE/safph9Xs/Wup4ejeJsWLJj1T8uGTu7+/2PC/tJ5FH6k6jc6WyP+DwvgrNPUeLOmYN
LbySzLbSvk884Tprpb7fS/rX4Dw9H8W6GXToKOl6jNKMV2i26PqHW9fpfpR9NdK9Fhj+PzQUU2vzTrlswfXTWYdNqfB+LO15rzYrT78SVnH/AGr1mn4e6Nlw
JvC8vFf8pjty55KY+ZQ+r3iz8X+J/eedx3W8bfpf2PueDPo/qv8ATDLqM2LH+OwxaTr8s13aPx2o5Mjad8e1n6o/Zf0+XT+BeqZMrbwyeRK/k6+XjOOXikuv
zfqNT+H1WXE+HGTi/wCjIY9VKWpw7F3mv8mrruPHLrWslBJxeSX+TBgX/EY64W9c/wBT1zlvH2557frTxf17X9A+i/T9f0vM8OpW2O6L9qZ4r6F/U/r/AIg8
V4uk9Yn+LwZ0/VPlxpH07909J6z9Kum6Xr2VYtG4Rbk5VzyeX6FP6dfTuWTV9O1Ecus2+lxlvPm/9dp6eS+sPRsfTvHMJ6NuL1Edzxx7XZ9i6Hq9L4L8H9P/
ABbSyZ3Hh93ur/1PjPh/qGf6hfVLDqJwb0+Oe/b/ALY2fUvqt4P614jzaDH0pxhptNyk5JWZ5W31Vkef+u3T1g1Gk6pp0vKyxUZNe772c36GanzfFSTbfpl3
/Q+heKvD+p130z/Ca9KWt0uG1XNyR8p/Z+yOPjeWF94qSd/KQ7fxL9dv6l+Put9G8VZtLotVKGKD4jfHc9r07qL8VfTHLreq4oLL5c2391fJk8QdP8C9T8ZP
TdTyP97TlWxyaRyvrR1XVeG+hYek9I0nlaDIq82PajPxa8p9Hc6n4zwRXKb4PQfUHouq6/8AUH8HpMcnHjfJLhI8X9DMm7xzp0+3FM/Q+o6n0bT9floHmhj6
nqItptc8fcvLlZfSY8N4h63076edBXTen+XLqU4+qvZ/LPDfTbQS8V+MfxGvk8qjeSblzbXZHJ+rfh7qXSPEGXU6qc8+nzScoZX7fY9R+znli+qa2EqU2riv
eqNS5NHS+qP1B1PSuorpHQ5+RHHFbpx4a+xwfBv1M6rg6vgxdS1EtTpcs1GXmO3G/c8j9SI5MfjXXxzXbyNq/izi6RSnrdPGHM9yUa9y5M0fZ/rL0bT446Tr
WjioxzU5uK9vZnc8Qzj/AOyLST9vLMn1YmsP020EMr/iuGOk/ngfiKbl9F9FKP8A9Ixo+M48y2r4s+4danX0ehL/AO37s/PmDM3tafPwfeuuTr6J4m+/4c6c
+Vthiv6H5n/2W6jlg6cIOSf3SZ8x6l9WPEmh8RPHDUyy4Y5dvlyb5V9j6P8As+OE/DHUVm/lOPq/TmzV4f8ADHgHqfiDNl0EfO1+GTk4Tm+/6M5y/wArVcX9
oXTabWeANJ1XPihDW1Bppc+qrPnH7NuZ/wDbpput0Uv+pP8AaL8UdV1XW10fPpZaXQ6dVGPdS+HZzf2csu3x/h+GlZ6uNv5Y5366n7QWT/8AcXNH4S/wjzEc
u3TQf2O39fp39S9Xzwtv+Dz2H+LpEk7pHbx3+Eif3WzS9Uxwktz5N661hSp8njslwm18BGTcuWdukvtf0vx7GPWcFkM/V8M2vUeY2p9geP3snSWpPI9JDqmJ
U7NkeuYqXY8hjxOXuXQwtJ2mS8OLXa16v994mnzRRLqmFv8AMjzUsb+5Vkg1VMn58Sc7HrV1XAo02hfvLTXb2nlfJm1dsTwz+WOk/wCl5WvXS6np2vTJIr/e
GFp+tHkpwyRV2yl5Zr3H5xb5LHs8eoxyfs7OD45zqOhjjhGt0k7KNFrJL0yYvFU45elqT7qSSOfKYbLHJ8MyrrOmv5PqMJej+h8r8N+rrGm+zPpsZ+k5xzrR
pscc1qUmh5+nJriTK9HOk6+Test8MxytiyODkhLT5ue3yXQluV2btXgjki77nHm3gk0+xePNLxbYunySXEjLiyXTbL1KzbKyUyePJwZpSJQkFXynZTN3ZGUq
ZFTp0yaLIypcApFMpU+CUZ2NFm7hgpMqsTm0BqU3t5JRlwZYz9JKM+ANUZWmimbqXcjvSKsk7dhcTlkIOfJU5WJsJi5SJbmmZlPgXmc8hWlzIOT30VKXNjjK
22yCxTpvklv4szuStg58DRo3jU+TLGZPcNF7kQnKire7IzlaIE5/JHfyVzkQcwMHWnS0/wDzv/Br00/4FHP69Koab/nf+DRpMieBco6+RY5PVM04a/DUq9cf
8n6E+pGSOT6M9Mimm/LV89uD4D1LR+fPdfJNZta9PHBm1OWWGKpQlJ1/Y5cuGxqVixYvSfRvpN4P1PXer4Ndg1GLFj0uTdJTfMv0PCRilGm+xrw6vVabG/wm
fJh3cvZJox19Efob63eD9T4l6bpdRo9VgjHQ4ZOak+XXPH9j519E/G2Hw3rMvTeqTS0Wd7dz7Rb92fO59S6pPcsmuzyjLhp5HyjPDFXvT+TPT01r734u+k+j
8SamfUfDetwY1m9VSfF/YX04+l+q8G9fx9X6t1PTSx4uWoyfB8U0vWOqaKDWl1ueHx6n/g5/VOp9a6gmtTr9RJP4m0ScKa+p+MuqaTqn1j6Zl0OohnxQzxTl
F8d0dD9p7blXTNrTXNtP7HxbQYs2HLHKpSWWLu75v5s39U1Wp1eJfis08u3tuldFnD2lrB4GxOHjToz7RWphz/U+0ftQyhk03QNslKt10+3B8MhN4skZ4pNT
i7TXDRbrNbrNcorVajJmUeUpybo7Xx+9Y7NvgOO3xh0jdSrURPtX7SUoz03QtrTpSun+h8BxSnimsmOTjOLtNd0zXk6jqtblgtTqMmTb23ybot4e5UldvS6e
E8MVJHM6rpPLrYnbdJHa0X8mLbMnW8Es2JLHe++H8F43K1X3HwxLH4E+jmo10ZxjrM+Pzo882z4Pn+pfi15Jyh1rVpNtqp9kZG+qZsS0up1OaenX+lydUZtR
0ycYJpX8GZwm3Ttj9D/SbxBLx99POp9L65qHm1SUk/MfLj7HI/Z30X7o0vizR6hxhPHkqm/sz88Y9drOmZ8kdJqMuG/zOEmivH1jX6fJlni1mWEsvMqm1f6m
fxuYdmjq2ty9N8d63V6eezJj1cpJp89z9t/TnxTpfE/hLS69Tgs+xRyJvlM/BOXK8mSU8j3Tk7b7tm3Sdc1+gxvFo9VnxY2+0JtGufh1ez659NZxj+0Dlla2
/jM3L/qfVvq19LMvjTruLqGLqGDDCGNxqUue5+RdPrtdh1X4rHlnDNbe9Salz7nQydc65l79R1Si/jLL/wBSXw23Ydn6Y8M/T/wp9PJrqnXep4smpxq4qUuL
PjX1n+oq8ZdditKpLQ6f0wj7P7nhM09dqF/xOrz5U/8ATObf+TPPTxxwe3vds3w8eXaz2OGeU36UfVP2bpTX1DUsrqOzhvt3PmeminFOkjXp9Xn0eXzdNkni
ydrg6Z28k7ccYlyv0x9V/pBl8ZeKsvVMfUtPhxTUVtlLnhFXhXwL4Q+mN9W6x1DHn12JXBSadP8A8P3Pzrl8R9Xn6ZdR1O1//wAj/wDUw6nU6nVcajU5sj/8
c2zzTw3M1116v6sePM3i/wAVQ1unTjp9NNPTp+1PufcvCfXug/VTwHi6H1bPHF1DFBY1ufq3JfmR+WXgXv8A1JaKWo00/M0uWeOSfEoSaZq+H/idn3rD+ztq
49STn1PTfgU7dS9VHrfG/iLov058ET8PdDzQnrskKqL5T92z884vFnX3plil1HP5dVW9/wCTlajJlzyc8+WeWbduU3bM/lbm03EMk3PJKb5crbFhhepxKvS5
r/JOGPlc+xKeNxja7o9Un9Mf2/S31LlF/QnQqMluW3s/sz8u6RPzIu3/AHN8+qa7U6P8Nm1OaWJP8jm6I9Kwxnq4xnSTOHHxWa32fov9nvp2Po/h/qPX9a4x
kotRbfeNHy/xD9TPE+brWrlpeq6nFg82ShGEuEr4MmPNmx6X8Pi1mSOFqnBTdGX9zRny+fc59JvtZX2L6A+Odf1jXa3pnX9bPP5kHOEssvftRb4B6M/D/wBb
Nbp3JLDNSyRd8cqz47punZNHmWTTZMmOdd4tosm9dDN+K/F5llS5nve7+5i8P+Lro/WnJmw/VTPqNPOUckJXGUX25PtHgDxJofH/AIXn0Xr2x62ENqcvf4aP
zHrtbm1OqlkzSlkm+8pO2dboerzwl5uDNLHJcXB0zXLxeodn2PwL4X1HhX6owwZXu093jn7NW/8AqcT66a3LofHq1elyOGTHTjKLPJ/jtfOccstTmcl2k5u0
crxA82rwSyajJPLk/wB0nbM8fH79lr774H8V9K+pPhyfSOsSh+Pxwr1d/wBUeG0K1f008cxlqPVpJPb5ifDiz4h0vLqtF1BZNNlyYsi/1Qk0e11Go1Oux43q
s2TI0u822avixJX6A8W+D+lfUCGLqvRtZihqJRW53x/U5/hn6WYOh6yOv6/rsMsene+Ki+OPk+K6DX67QT/4TU5cd+ym0v7GHr3XOr62Tx6nWZ5xXsptKjE4
VrX0f6zeNNP1/XYdB0uaek0r/NHs2e3+nPVdB4p8CLw7rc0ceqx4/Lim+X9z879IxSlbm27O1hefTZFkwZZ45r3g6Y5eM19V0/0V1mPWxll12m/CKdtJ81Zd
9ZfE/TOl+HNP4b6fnjPJFbZKL7L4PlHVvEfWV0+WP8dnUKr8zs+exzZ8+t3Z8k8k273SbZrx+O8pqa/Un0GlGPg7qtySbxy7v7M+D5+u63w14yydQ6fkkpwz
NtXxJfc6XSdRq9PpNmnz5McZLlKTSZ53r2mlOT3K3Lu7Lx8fv2Xlj9DdV0vRvrF4GjqsEoY+rYYe/wCaMvh/qfG/pb4V10PqBk6bk1eXp+qw98mOVe54nQ6j
X9PUo6LVZcN99kmrJYtZr46t6mOpyrUS4c03f9ztx8VkY7a9X9X+mZuleNM+LPrcutnxebI7b4MXQ/XCn2o4GeWo1mfzdVknkyPvKTbPQdGj5cVZ0zJlJ7q/
LoYZMkqXJg1Ok8puT7HaxO8r54M3W4L8K5IcOe3HTlxkjlQnF8XyTkmjlaTdPURVvuehlpnsX6HXlZxcePHfivSTjdM62PBjlDukcPJjcJcCWoyw93SOd/l8
b2z07b0SatMzy0icuULQ6/01NmyOWM03aOdtjpwyq4aZdn2QpaeN0mh67I8eknKL5o8th1+Z6qnN1ZvjNjPK5Xpc2jqPbucvU6LY20d7FLfhg33oryQUl7Ge
+XGuvaa8w4eXKzJ1vPKWkUL43I6XU8bjJ0cLqiksKt+6OnKyzXH5cbPCr/72w37H0Pc9p848LP8A71xH0CUqiv0PN9q1t0k/Sy95a9znaWfpfJbObvuZpHRh
m3rkx67EskX2v7FUZ7a5L7Uo8Pkxf+tfXIjN457X7GnHl3XbDW4E1aXJzoZXB7Zccm+PJmx1t1oIzSM0Mno4Yt1vubRqyz54I3ZRllVckY5OeSaNDlYRkqKH
ktiUqXcDRu+CuWTnkhvpFc5WBpU+BqdIyRnx3Hv+5NGpZBOZn3g8nA0WynTE8hQ52yLnyBdusN/cqU+CLlfYDQp0Hmc8FDyexDeBqlLgSn8lCnwyG/kDRv5J
RmZHMlvpBWp5FRB5E0ZlMJzVERZKRXKRW5Fcp0yjD4pm44NM1/vf+Dk4uo5IRpdgA72amp/vPKJ9RyPvyADIuorX5FdLuWR6jkS7AA6xZR+8ZvuhrqU/9oAT
rA/3lP4F+8n/ALQATjBOPUpVxGiM9bPJxVAA6wqMOXb7k0rADTES22USmsWROrAA1jqYOqyjCtpd+9m1zFgBOsNRXU7/ANDHLqCkmtgATIPLdTrNqJcNHPnp
1KdtgB2/plCOGKbouxwW7dSsACtMMab7IsWNJABKiO6m17/JDLBbZN82gAT0NEcaWCJXmjWVbeAAl+iE48tN8BD0yQARpKX9SekSlB8e4AQWwinFcdiVJvkA
CG+JqkLLL0MANz6jnxm3a+5t0eGUpb9yX6ABb8V2+mYXk1MYSk9p67FjUIRXxwAHk5/W4co2qMusilp8jr2YAY4/S/Hgc6vLPn3Oz4cf8Rr2AD2cvjE+vRyl
tXYhmUMsKlHgAOGRWKPT9OpWocmmc1FJVwAGr7CxSjKatF8tHjyO5LuAGbFXYNNDGntVL4LnFLsAGaM2p0sc2Jxk+Gc6HRcCyblwwAvG2T0OxixxhjUfZI4X
W1UuPYALw+nL44dK3x3BcfoAHs4/HJOFblwdTFkeOMXFABz5t8PrXp8jc2aNXhWfT7W6ADz/AD3HovuOdp+kwx5lLcdScaikADlyt+pwkjP5UZN2inUaWFAA
48qvKOZmhsb2seDVTg+/AAdZN+uMufG+WZ59O4vizBh6YvOUtwALc+F913o3DHGN9kRc3TADz/a9M+OfqcPnPl0cDxFpliwxp92gA3txwsV+GF/3nD7Hu5Sd
L9AAzGSw5HGSXsapy4sAMclRU3wiSyNT7sAMi2XqV+5zNbiXMk+QAk+tfYzYc8kmn7F8cjdAB1/pzWzluXJXvfYAATkw3OgACW+kQ3MAAg5PcSUnQAAKbugl
IAClZFt2ABC3VwG92AEoJPki3yAAPcxpgBFQnLsEZWuQAaE2DfAANEHJlcpcgBB//9k=
]==]

-- ======================================================================
-- textures, embedded (rendered for Hazel; see README)
-- ======================================================================
HAZEL_ART = {
    core = {ext = "png", data = [==[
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
kpKSXjT6/wFikXxKtJ6s2wAAAABJRU5ErkJggg==
]==]},
    flare = {ext = "png", data = [==[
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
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

-- V6 controller. The console owns its lifetime and the only visible controls.
local function attachDodge(gui,pg)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")

local CAS = game:GetService("ContextActionService")
local me = Players.LocalPlayer
local generation=0
local function report(message)
    if gui.Parent==pg then gui:SetAttribute("AutoDodgeStatus",message) end
end
local bonds={}
local alive,enabled=true,false
local function on(signal,fn)
    local c=signal:Connect(fn)
    table.insert(bonds,c)
    return c
end

local function log(kind,data)
    if kind=="dodgeFailed" then warn("[hazel] "..tostring(data.reason)) end
end
local function info(p)
    local c=p.Character
    if not c then return nil end
    local h=c:FindFirstChildOfClass("Humanoid")
    local root=c:FindFirstChild("HumanoidRootPart")
    if h and root then return h,root end
end
local function vec(v)
    return {math.round(v.X*100)/100,math.round(v.Y*100)/100,math.round(v.Z*100)/100}
end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local actors,nActors={},0
local function actor(p)
    if p==me then return "self" end
    if not actors[p] then nActors=nActors+1 actors[p]="p"..nActors end
    return actors[p]
end
local vimOk,vim=pcall(function() return game:GetService("VirtualInputManager") end)
if not vimOk then vim=nil end
local held={}
local busy=false
local key,source=Enum.KeyCode.Q,"Q assumed"
local vk={}
for n=65,90 do vk[string.char(n)]=n end
local function refresh()
    local keys={}
    local ok,actions=pcall(function() return CAS:GetAllBoundActionInfo() end)
    if ok and type(actions)=="table" then
        for name,entry in pairs(actions) do
            local n=string.lower(tostring(name))
            if n:find("dodge",1,true) or n:find("evade",1,true) or n:find("weave",1,true) then
                local inputs={}
                for _,k in ipairs(entry.inputTypes or {}) do table.insert(inputs,tostring(k)) end
                log("boundAction",{name=tostring(name),inputs=inputs})
            end
            if n:find("dodge",1,true) or n:find("evade",1,true) or n:find("weave",1,true) then
                for _,k in ipairs(entry.inputTypes or {}) do
                    if typeof(k)=="EnumItem" and k.EnumType==Enum.KeyCode and vk[k.Name] then
                        table.insert(keys,k)
                    end
                end
            end
        end
    end
    table.sort(keys,function(a,b)
        if a==b then return false end
        if a==Enum.KeyCode.Q then return true end
        if b==Enum.KeyCode.Q then return false end
        return a.Name<b.Name
    end)
    key=keys[1] or Enum.KeyCode.Q
    source=keys[1] and "binding found" or "Q assumed"
end
local function send(k,down)
    local code=vk[k.Name]
    if type(keypress)=="function" and type(keyrelease)=="function" and code then
        if down then keypress(code) else keyrelease(code) end
    else
        assert(vim,"Keyboard input unavailable")
        vim:SendKeyEvent(down,k,false,game)
    end
end
local function release()
    for i=#held,1,-1 do pcall(send,held[i],false) end
    table.clear(held)

end
-- Discover the game's own dodge button without changing touch or keyboard mode.
local function visibleInGui(obj)
    local cur=obj
    while cur and cur~=pg do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur=cur.Parent
    end
    return cur==pg
end
local function controlAllowed(obj)
    local cur=obj
    while cur and cur~=pg do
        local n=string.lower(cur.Name)
        if n:find("thumbstick",1,true) or n:find("joystick",1,true)
            or n:find("jump",1,true) or n:find("gift",1,true) then return false end
        cur=cur.Parent
    end
    return cur==pg
end
local buttons,misses={},{}
local weaveIds={left="71419197088008",right="115529425179249",back="95806400781357"}
local weaveTimes,byId={},{}
for dir,id in pairs(weaveIds) do
    byId[id]=dir
    weaveTimes[dir]=-math.huge
end
local directions={"back","left","right"}

local lastWeave=-math.huge

local function directionOf(obj)
    local name=obj.Name:lower():gsub("[^a-z]","")
    for _,dir in ipairs(directions) do
        for _,kind in ipairs({"weave","dodge","evade"}) do
            if name==kind..dir or name==dir..kind or name==kind..dir.."button" then return dir end
        end
    end
end
local function usable(obj)
    return obj and obj.Parent and obj.Interactable and visibleInGui(obj) and controlAllowed(obj)
        and obj.AbsoluteSize.X>8 and obj.AbsoluteSize.Y>8
end
local function axis(root,dir)
    local v=flat(dir=="back" and -root.CFrame.LookVector or root.CFrame.RightVector)
    if v.Magnitude<.01 then return nil end
    return dir=="left" and -v.Unit or v.Unit
end
local buttonObservers={}
local buttonActivity=0
local function observeButton(obj)
    for _,c in ipairs(buttonObservers) do c:Disconnect() end
    table.clear(buttonObservers)
    for _,name in ipairs({"Activated","MouseButton1Click","MouseButton1Down"}) do
        local eventName=name
        table.insert(buttonObservers,obj[eventName]:Connect(function()
            buttonActivity=buttonActivity+1
            log("dodgeButtonEvent",{button=obj.Name,signal=eventName})
        end))
    end
    for _,name in ipairs({"InputBegan","InputEnded"}) do
        local eventName=name
        table.insert(buttonObservers,obj[eventName]:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.Touch then
                buttonActivity=buttonActivity+1
                log("dodgeButtonInput",{button=obj.Name,signal=eventName})
            end
        end))
    end
end
local nextScan=0
local retryAfter={}
local function reachable(obj)
    if not usable(obj) then return false end
    local pos=obj.AbsolutePosition+obj.AbsoluteSize/2
    for _,hit in ipairs(pg:GetGuiObjectsAtPosition(pos.X,pos.Y)) do
        if hit==obj or hit:IsDescendantOf(obj) then return true end
        if hit:IsA("GuiButton") or hit.Active then return false end
    end
    return false
end
local function scan(force)
    if not force and os.clock()<nextScan then return end
    nextScan=os.clock()+.65
    local matches,rank={},{}
    for _,obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("GuiButton") and not obj:IsDescendantOf(gui) then
            local dir=directionOf(obj)
            if dir and reachable(obj) then
                local score=obj.Name:upper()=="WEAVE"..dir:upper() and 2 or 1
                if score>(rank[dir] or 0) then matches[dir],rank[dir]=obj,score end
            end
        end
    end
    local ready={}
    for _,dir in ipairs(directions) do
        if buttons[dir]~=matches[dir] then
            buttons[dir]=matches[dir]
            misses[dir],retryAfter[dir]=0,0
            log("binding",{direction=dir,button=buttons[dir] and buttons[dir].Name or "unavailable"})
        end
        if buttons[dir] then ready[#ready+1]=dir end
    end
    return #ready>0 and ("Ready · "..table.concat(ready," / ")) or "Waiting for visible weave buttons"
end
on(pg.DescendantAdded,function(obj)
    if obj:IsA("GuiButton") then nextScan=0 end
end)
local virtual,activeTouch=nil,nil
local function stopNative()
    local touch=activeTouch
    if touch then
        activeTouch=nil
        return pcall(function() touch.device:SendTouch(97,Enum.UserInputState.End,touch.pos) end)
    end
    return true
end
local function heading(obj)
    if not obj then return nil end
    local v=flat(obj.CFrame.LookVector)
    if v.Magnitude>.01 then return math.atan2(v.X,v.Z) end
end
local function turnDelta(a,b)
    if not a or not b then return 0 end
    return math.deg(math.atan2(math.sin(b-a),math.cos(b-a)))
end
-- Local observation limits, independent of the game's own recovery rules.
local ackWindow=.16
local function observationDone(age,startedWeave)
    return age>=.42 or (not startedWeave and age>=ackWindow)
end
local function canRetry(cue,now,weave)
    return cue.attempts==1 and not cue.resolved and cue.eta~=nil
        and weave<cue.sent and cue.sent+cue.eta-now>=.07
end
local function outcome(animation,travel,event)
    if not animation then return event and "noAnimation" or "noButtonEvent" end
    return travel>=2 and "confirmed" or "shortTravel"
end
local function mobileInput(choice,h,cue,token)
    local dir=choice.name
    local target=buttons[dir]
    assert(usable(target),"Bind "..dir.." dodge first")
    observeButton(target)
    local root=h.RootPart
    assert(root and not activeTouch,"Wait for character or previous touch")
    local size=target.AbsoluteSize
    assert(size.X>8 and size.Y>8,"Button too small")
    local pos=target.AbsolutePosition+size/2
    local found=false
    for _,obj in ipairs(pg:GetGuiObjectsAtPosition(pos.X,pos.Y)) do
        if obj==target or obj:IsDescendantOf(target) then found=true break end
        if obj:IsA("GuiButton") or obj.Active then break end
    end
    assert(found,dir.." button hidden or covered")
    virtual=virtual or UIS:CreateVirtualInput()
    assert(virtual,"Virtual touch unavailable")
    -- AbsolutePosition is relative to the Core UI safe area.
    virtual.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
    local origin=root.Position
    local vector=assert(axis(root,dir),"No horizontal facing")
    local before=buttonActivity
    local started=os.clock()
    local body,cam=heading(root),heading(workspace.CurrentCamera)
    local bodyTurn,camTurn,travel,peak=0,0,0,0
    local function sampleTurn()
        local delta=flat(root.Position-origin)
        travel=math.max(travel,delta:Dot(vector))
        peak=math.max(peak,delta.Magnitude)
        local b,c=heading(root),heading(workspace.CurrentCamera)
        bodyTurn=bodyTurn+turnDelta(body,b)
        camTurn=camTurn+turnDelta(cam,c)
        body,cam=b,c
    end
    local touch={device=virtual,pos=pos}
    activeTouch=touch
    log("touchDodgeAttempt",{seq=cue.seq,attempt=cue.attempts,state=h:GetState().Name,
        platformStand=h.PlatformStand,walkSpeed=h.WalkSpeed,button=target.Name,direction=dir,signal="SendTouch"})
    local ok,err=pcall(function()
        virtual:SendTouch(97,Enum.UserInputState.Begin,pos)
        repeat Run.Heartbeat:Wait() sampleTurn() until os.clock()-started>=.08 or activeTouch~=touch
    end)
    if activeTouch~=touch then return false end
    local ended,why=stopNative()
    assert(ok,tostring(err))
    assert(ended,tostring(why))
    repeat
        Run.Heartbeat:Wait()
        if token~=generation or not alive or h.Health<=0 or h.RootPart~=root or me.Character~=h.Parent then return false end
        sampleTurn()
    until observationDone(os.clock()-started,lastWeave>=started)
    local event=buttonActivity>before
    local stamp=weaveTimes[dir]
    local animation=stamp>=started
    local result=outcome(animation,travel,event)
    local confirmed=result=="confirmed"
    log("nativeDodgeCheck",{attempt=cue.attempts,state=h:GetState().Name,
        observedMs=math.round((os.clock()-started)*1000),seq=cue.seq,id=cue and cue.id,direction=dir,
        cueToWeaveMs=cue and animation and math.round((stamp-cue.t)*1000) or nil,
        button=target.Name,buttonEvent=event,animation=animation,weaveId=animation and weaveIds[dir] or nil,
        bodyTurn=math.round(bodyTurn),cameraTurn=math.round(camTurn),
        result=result,peakStuds=math.round(peak*100)/100,studs=math.round(travel*100)/100,confirmed=confirmed})
    return result
end
local lastDodge,lastChoice=-math.huge,nil
local function cooldownLeft(now)
    -- A touch reserves the observation interval. Actual weaves retain full recovery.
    return math.max(lastDodge+(UIS.TouchEnabled and ackWindow or .7),lastWeave+.7)-now
end
local function choose(mine,attacker,mobile)
    local frame=mobile and mine or workspace.CurrentCamera
    if not frame then return nil end
    local f,r=flat(frame.CFrame.LookVector),flat(frame.CFrame.RightVector)
    if f.Magnitude<.01 or r.Magnitude<.01 then return nil end
    f,r=f.Unit,r.Unit
    if mobile then scan(false) end
    local options={
        {name="left",key=Enum.KeyCode.A,op=Enum.KeyCode.D,v=-r},
        {name="right",key=Enum.KeyCode.D,op=Enum.KeyCode.A,v=r},
        {name="back",key=Enum.KeyCode.S,op=Enum.KeyCode.W,v=-f}
    }
    local params=RaycastParams.new()
    params.RespectCanCollide=true
    params.FilterType=Enum.RaycastFilterType.Exclude
    local excluded={}
    for _,p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(excluded,p.Character) end
    end
    params.FilterDescendantsInstances=excluded
    local origin=mine.Position
    local away=flat(origin-attacker.Position)
    local best,score=nil,-math.huge
    for _,o in ipairs(options) do
        if (mobile and os.clock()>=(retryAfter[o.name] or 0) and reachable(buttons[o.name])) or (not mobile and o.key~=key and not UIS:IsKeyDown(o.op)) then
            local wall=workspace:Raycast(origin,o.v*6.5,params)
            local head=workspace:Raycast(origin+Vector3.new(0,1.5,0),o.v*6.5,params)
            local dest=origin+o.v*4
            local ground=true
            for _,distance in ipairs({2,4,6}) do
                local probe=origin+o.v*distance+Vector3.new(0,2,0)
                if not workspace:Raycast(probe,Vector3.new(0,-5.5,0),params) then
                    ground=false
                    break
                end
            end
            if not wall and not head and ground then
                local value=(away+o.v*4).Magnitude-away.Magnitude
                local side=flat(attacker.CFrame.RightVector)
                local projected=away-flat(attacker.AssemblyLinearVelocity)*.18
                local clearance=math.abs((projected+o.v*4):Dot(side))
                value=value+math.min(4,clearance)*.82
                if mobile then value=value-math.min(2,misses[o.name] or 0)*.45 end
                if o.name==lastChoice then value=value-.15 end
                for _,p in ipairs(Players:GetPlayers()) do
                    if p~=me then
                        local _,root=info(p)
                        if root then
                            local gap=flat(root.Position+root.AssemblyLinearVelocity*.18-dest).Magnitude
                            if gap<4 then value=value-(4-gap)*1.5 end
                        end
                    end
                end
                if value>score then best,score=o,value end
            end
        end
    end
    return best
end
local function dodge(attacker,cue)
    if not enabled or busy or UIS:GetFocusedTextBox() or cooldownLeft(os.clock())>0 then return false end
    local h,mine=info(me)
    if not h or h.Health<=0 or h.Sit or not attacker.Parent then return false end
    local choice=choose(mine,attacker,UIS.TouchEnabled)
    if not choice then
        if not cue.skipLogged then
            cue.skipLogged=true
            log("dodgeSkipped",{id=cue.id,reason="No available input or safe path"})
        end
        return false
    end
    if h.PlatformStand or h:GetState()==Enum.HumanoidStateType.Dead then return false end
    cue.attempts=(cue.attempts or 0)+1
    cue.sent=os.clock()
    cue.pending=true
    local token=generation
    busy=true
    lastDodge,lastChoice=os.clock(),choice.name
    task.spawn(function()
        local ok,err=pcall(function()
            if token~=generation or not alive or not enabled then return end
            if UIS.TouchEnabled then
                local dir=choice.name
                local observed=mobileInput(choice,h,cue,token)
                if token~=generation or not alive or not enabled or not observed or me.Character~=h.Parent then return end
                if observed=="shortTravel" then
                    misses[dir]=0
                    report(dir.." weave started · short travel")
                elseif observed~="confirmed" then
                    if observed=="noButtonEvent" then
                        nextScan=0
                        misses[dir]=(misses[dir] or 0)+1
                        if misses[dir]>=2 then retryAfter[dir]=os.clock()+2 end
                    end
                    if canRetry(cue,os.clock(),lastWeave) then
                        cue.used=false
                        log("retryQueued",{seq=cue.seq,id=cue.id})
                        return
                    end
                    report("Native touch unconfirmed")
                else
                    misses[dir]=0
                    report(dir.." weave observed")
                end
                return
            end
            assert(source=="binding found","No native dodge key binding found")
            for _,k in ipairs({choice.key,key}) do
                if not UIS:IsKeyDown(k) then
                    send(k,true)
                    table.insert(held,k)
                end
            end
            log("dodgeAttempt",{direction=choice.name,key=key.Name,binding=source})
            report("Native input sent · "..choice.name)
            task.wait(.09)
        end)
        if token~=generation then return end
        release()
        cue.pending=false
        busy=false
        if not ok and alive and enabled then
            log("dodgeFailed",{reason=tostring(err)})
            if UIS.TouchEnabled then
                misses[choice.name]=2
                retryAfter[choice.name]=os.clock()+2
                nextScan=0
                report("Native touch failed")
            else
                report("Dodge failed · "..tostring(err):sub(1,90))
            end
        end
    end)
    return true
end
local recent,learned,locomotion={},{},{}
-- Estimated contact points in animation seconds, based on observed damage.
local windup={
    ["136670414055682"]=.718*1.03, ["79876180414911"]=.898*1.03,
    ["135874630542413"]=.900*1.05, ["124604909154973"]=.517,
    ["108809178517852"]=.301*1.05, ["129181012113087"]=.217*1.07,
    ["75575205928877"]=.283*1.07, ["101405069282492"]=.352*1.07
}
local reach={["92190420950241"]=7.5,["124604909154973"]=7.5,["80985066386665"]=7.5}
local function estimate(id)
    local samples=learned[id]
    if samples and #samples>=3 then
        local sorted={}
        for i,v in ipairs(samples) do sorted[i]=v end
        table.sort(sorted)
        for i=1,#sorted-2 do
            if sorted[i+2]-sorted[i]<=.09 then return sorted[i+1] end
        end
    end
    return windup[id]
end
local function recordHit(now)
    -- Multiple nearby attacks make attribution ambiguous. Skip those examples.
    local match,count=nil,0
    local sequences={}
    for _,r in ipairs(recent) do
        local age=now-r.t
        local phase=age*r.speed
        if not r.cue.resolved and age>=.06 and age<=1.1 and (r.length<=0 or phase<=r.length+.1) then
            match,count=r,count+1
            table.insert(sequences,r.cue.seq)
        end
    end
    if count~=1 then
        log("damageUnresolved",{candidates=count,sequences=sequences})
        return
    end
    local id=match.id
    local elapsed=now-match.t
    local phase=elapsed*match.speed
    if phase<.12 or phase>1.1 or (windup[id] and math.abs(phase-windup[id])>.16) then
        log("damageUnresolved",{candidates=1,sequences=sequences,reason="phase"})
        return
    end
    local cue=match.cue
    -- Retire only a uniquely matched cue. Other attackers may still connect.
    cue.resolved=true
    log("timing",{seq=cue.seq,id=id,actor=match.actor,inferred=true,
        cueToDamageMs=math.round(elapsed*1000),
        decisionToDamageMs=cue.sent and math.round((now-cue.sent)*1000) or nil})
    local list=learned[id] or {}
    learned[id]=list
    table.insert(list,phase)
    if #list>5 then table.remove(list,1) end
    log("correlation",{seq=cue.seq,id=id,actor=match.actor,count=#list,delayMs=math.round(elapsed*1000)})
end
local function predict(id,age,d,facing,closing,lateral,speed,phase,impact)
    if speed<=0 or facing<.4 or d>13 then return false end
    impact=impact or estimate(id)
    local horizon=.28
    local remaining
    if impact then
        remaining=(impact-(phase or age*speed))/speed
        if remaining<=0 or remaining>.27 then return false end
        horizon=math.min(horizon,remaining)
    elseif age>.32 and (age>.52 or closing<3 or facing<.82 or d>7.5) then
        return false
    end
    local range=reach[id] or 6.5
    if d<=3.8 then return true,remaining end
    if d<=5.5 then return facing>=.60 or (closing>=5 and facing>=.52),remaining end
    if facing>=.88 and d<=range and closing>=-2 then return true,remaining end
    if facing>=.95 and d<=7.15 and closing>=-1 and lateral<=6 then return true,remaining end
    if closing<2 or facing<.74 then return false end
    local t=math.min(horizon,d*closing/(closing*closing+lateral*lateral))
    local predicted=math.sqrt((d-closing*t)^2+(lateral*t)^2)
    return predicted<=range,remaining
end
local watched,cues={},{}
local evaluateCues
local serial=0

local function clear(p)
    for track,cue in pairs(cues) do
        if p==me or cue.player==p then cues[track]=nil end
    end
    if p==me then
        generation=generation+1
        busy=false
        release()
        stopNative()
    end
    if p==me then table.clear(recent) lastDodge,lastWeave=-math.huge,-math.huge nextScan=0 table.clear(retryAfter) table.clear(misses) end
    if watched[p] then
        for _,c in ipairs(watched[p]) do c:Disconnect() end
        watched[p]=nil
    end
end
local function watch(p,c)
    task.spawn(function()
        local h=c:WaitForChild("Humanoid",10)
        if not h or not alive then return end
        local animator=h:WaitForChild("Animator",10)
        if not animator or not alive or not p.Parent or p.Character~=c then return end
        clear(p)
        local cons={}
        watched[p]=cons
        if p==me then
            local prev=h.Health
            table.insert(cons,h.HealthChanged:Connect(function(value)
                if value<prev-.1 then
                    local stamp=os.clock()
                    log("damage",{before=prev,after=value})

                    recordHit(stamp)
                end
                prev=value
            end))
        end
        table.insert(cons,animator.AnimationPlayed:Connect(function(track)
            local url=tostring(track.Animation and track.Animation.AnimationId or "")
            local id=url:match("[?&]id=(%d+)") or url:match("(%d+)$")
            local _,root=info(p)
            local _,mine=info(me)
            if p==me and id and (byId[id] or track.Priority.Name:match("^Action")) then
                log("animation",{actor=actor(p),id=id or "",speed=track.Speed,length=track.Length,
                    pos=root and vec(root.Position) or nil})
            end
            if p==me then
                if byId[id] then
                    lastWeave=os.clock()
                    weaveTimes[byId[id]]=lastWeave
                end
                if id and (track.Priority.Name=="Movement" or track.Priority.Name=="Idle") then
                    locomotion[id]=true
                end
                return
            end
            if not enabled or not id or not root or not mine or h.Health<=0 or locomotion[id] then return end
            local d=(mine.Position-root.Position).Magnitude
            if d>20 then return end
            local priority=track.Priority.Name
            local action=priority=="Action" or priority=="Action2" or priority=="Action3" or priority=="Action4"
            if not action and not windup[id] and not reach[id] then return end
            if byId[id] then return end
            serial=serial+1
            cues[track]={seq=serial,player=p,humanoid=h,id=id,t=os.clock(),root=root,character=c,track=track,impact=estimate(id),priority=priority,
                logged=false,used=false}
            log("cue",{seq=serial,actor=actor(p),id=id,priority=priority,distance=d,speed=track.Speed,length=track.Length})
            if evaluateCues then evaluateCues() end
        end))
    end)
end
local playerBonds={}
local function watchPlayer(p)
    actor(p)
    playerBonds[p]=on(p.CharacterAdded,function(c) watch(p,c) end)
    if p.Character then watch(p,p.Character) end
end
for _,p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
on(Players.PlayerAdded,watchPlayer)
on(Players.PlayerRemoving,function(p)
    clear(p)
    if playerBonds[p] then playerBonds[p]:Disconnect() playerBonds[p]=nil end
    actors[p]=nil
end)

local function deferCue(best,upcoming,now)
    return best and not best.eta and upcoming[best.player] and now-best.t>.25 and best.distanceAtDecision>4
end

-- Recheck active cues as distance and facing change after the animation begins.
evaluateCues=function()
    if not enabled or not alive or gui.Parent~=pg or not next(cues) then return end
    local canDodge=enabled and not busy and not UIS:GetFocusedTextBox()
    local h,mine=info(me)
    if not h or h.Health<=0 or h.Sit then table.clear(cues) return end
    local now=os.clock()
    local best,bestScore=nil,-math.huge
    local upcoming={}
    local params
    local function clearPath(root,delta)
        if not params then
            params=RaycastParams.new()
            params.RespectCanCollide=true
            params.FilterType=Enum.RaycastFilterType.Exclude
            local exclude={}
            for _,p in ipairs(Players:GetPlayers()) do
                if p.Character then table.insert(exclude,p.Character) end
            end
            params.FilterDescendantsInstances=exclude
        end
        return workspace:Raycast(root.Position,delta,params)==nil
    end
    for track,cue in pairs(cues) do
        local p=cue.player
        local age=now-cue.t
        local root=cue.root
        if cue.resolved or (cue.used and not cue.pending) or age>(cue.impact and 2 or 1.1) or p.Character~=cue.character
            or not root.Parent or cue.humanoid.Health<=0 or not track.IsPlaying then
            cues[track]=nil
        elseif not cue.pending and now>=(cue.retryAt or 0) and track.Speed>0 then
            local delta=mine.Position-root.Position
            local offset=flat(delta)
            local d=offset.Magnitude
            if d>.01 and d<=13 and math.abs(delta.Y)<=6 then
                local facing=root.CFrame.LookVector:Dot(offset.Unit)
                local relative=flat(root.AssemblyLinearVelocity-mine.AssemblyLinearVelocity)
                local closing=relative:Dot(offset.Unit)
                local lateral=(relative-offset.Unit*closing).Magnitude
                if cue.prev and now-cue.prev>=.035 then
                    local measured=(cue.distance-d)/(now-cue.prev)
                    if math.abs(closing)<1 and measured>2 and measured<=35 then
                        closing=measured
                    end
                    cue.prev,cue.distance=now,d
                elseif not cue.prev then
                    cue.prev,cue.distance=now,d
                end
                if facing>=.4 then
                    local phase=track.TimePosition
                    if phase<=0 then phase=age*track.Speed end
                    local ready,eta=predict(cue.id,age,d,facing,closing,lateral,track.Speed,phase,cue.impact)
                    local open
                    if not cue.logged and ((d<=8 and facing>=.7) or (ready and canDodge and d<=10 and facing>=.6)) then
                        open=clearPath(root,delta)
                        if open then
                            cue.logged=true
                            table.insert(recent,{cue=cue,id=cue.id,t=cue.t,length=track.Length,
                                actor=actor(p),speed=track.Speed})
                            if #recent>64 then table.remove(recent,1) end
                            log("candidate",{seq=cue.seq,actor=actor(p),id=cue.id,distance=d,facing=facing,closing=closing,speed=track.Speed,priority=cue.priority})
                        end
                    end
                    if canDodge and cue.impact and facing>=.7 then
                        local due=(cue.impact-phase)/track.Speed
                        if due>.27 and due<.7 and d<=8 and closing>=-2 then
                            if open==nil then open=clearPath(root,delta) end
                            if open then upcoming[p]=math.min(upcoming[p] or math.huge,due) end
                        end
                    end
                    if cue.attempts and (not eta or eta<.07 or lastWeave>=cue.sent) then
                        cue.used=true
                        ready=false
                    end
                    if ready and canDodge and (cue.impact or age<=.52) then
                        local cooldown=cooldownLeft(now)
                        if cooldown>0 then
                            if not cue.cooldown then
                                cue.cooldown=true
                                log("cooldown",{seq=cue.seq,id=cue.id,remainingMs=math.round(cooldown*1000)})
                            end
                        else
                            local urgency=eta or math.min(.24,math.max(0,d-3.8)/math.max(1,closing))
                            local score=2*facing-d/9-urgency*5+(cue.impact and .35 or 0)
                            if not eta then
                                score=score-age*.8
                                if cue.priority=="Action" then score=score-.65 end
                            end
                            if score>bestScore then
                                if open==nil then open=clearPath(root,delta) end
                                if open then
                                    cue.eta=eta
                                    cue.distanceAtDecision=d
                                    best,bestScore=cue,score
                                elseif not cue.blockLogged then
                                    cue.blockLogged=true
                                    log("cueBlocked",{seq=cue.seq,id=cue.id,actor=actor(p)})
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    -- Avoid spending recovery on an old, distant cue during a known windup.
    if deferCue(best,upcoming,now) then
        best.used=true
        log("deferred",{seq=best.seq,id=best.id,reason="overlapping windup"})
        return
    end
    if best then
        local who=Players:GetPlayerFromCharacter(best.character)
        local name=who and actor(who) or "unknown"
        local ms=math.round((now-best.t)*1000)
        if dodge(best.root,best) then
            best.used=true
            log("threat",{attempt=best.attempts,seq=best.seq,id=best.id,actor=name,cueToDecisionMs=ms,estimatedLeadMs=best.eta and math.round(best.eta*1000) or nil,priority=best.priority})
        else
            best.retryAt=now+.06
        end
    end
end
on(Run.Heartbeat,evaluateCues)
local function switch(onState)
    if not alive or enabled==onState then return end
    generation=generation+1
    busy=false
    enabled=onState
    table.clear(cues)
    table.clear(recent)
    release()
    stopNative()
    for _,c in ipairs(buttonObservers) do c:Disconnect() end
    table.clear(buttonObservers)
    log("auto",{enabled=enabled})
    if enabled then
        table.clear(misses)
        table.clear(retryAfter)
        if UIS.TouchEnabled then report(scan(true))
        else refresh() report("Monitoring · "..source) end
    else report("Paused") end
end
on(Run.Heartbeat,function()
    if enabled and UIS.TouchEnabled and not busy and os.clock()>=nextScan then
        local before=buttons.back or buttons.left or buttons.right
        local message=scan(true)
        if not before or not (buttons.back or buttons.left or buttons.right) then report(message) end
    end
end)

local function destroy()
    if not alive then return end
    switch(false)
    alive=false
    for p in pairs(watched) do clear(p) end
    for _,connection in ipairs(bonds) do connection:Disconnect() end
    table.clear(bonds)
end
on(gui.Destroying,destroy)
-- Deferred signals can drop Destroying handlers when the GUI is removed.
on(Run.Heartbeat,function() if gui.Parent~=pg then destroy() end end)
return switch
end

-- Track one pointer. Crossing the drag threshold permanently cancels its tap.
local function bindFloating(handle, target, gui, input, on, extent, tap)
    local types = Enum.UserInputType
    local pointer, mouse, origin, start, downAt, moved
    local nextTap = 0
    local function place(x, y)
        local size = gui.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then return end
        local w, h = extent()
        local mx = math.min(size.X/2, w/2 + 10)
        local my = math.min(size.Y/2, h/2 + 10)
        target.Position = UDim2.fromScale(math.clamp(x,mx,size.X-mx)/size.X,
            math.clamp(y,my,size.Y-my)/size.Y)
    end
    local function center()
        local p, s = target.Position, gui.AbsoluteSize
        return Vector2.new(p.X.Scale*s.X+p.X.Offset, p.Y.Scale*s.Y+p.Y.Offset)
    end
    local function cancel()
        pointer = nil
    end
    local function refit()
        cancel()
        local c = center()
        place(c.X,c.Y)
    end
    local function update(event)
        local delta = Vector2.new(event.Position.X,event.Position.Y) - start
        if not moved and delta.Magnitude >= (mouse and 6 or 12) then moved = true end
        if moved then place(origin.X+delta.X,origin.Y+delta.Y) end
    end
    on(handle.InputBegan,function(event)
        if pointer or not target.Visible then return end
        if event.UserInputType~=types.Touch and event.UserInputType~=types.MouseButton1 then return end
        pointer, mouse, moved = event, event.UserInputType==types.MouseButton1, false
        start = Vector2.new(event.Position.X,event.Position.Y)
        origin, downAt = center(), os.clock()
    end)
    on(input.InputChanged,function(event)
        if not pointer then return end
        if event==pointer or (mouse and event.UserInputType==types.MouseMovement) then update(event) end
    end)
    on(input.InputEnded,function(event)
        if not pointer or (event~=pointer and not (mouse and event.UserInputType==types.MouseButton1)) then return end
        if event.UserInputState==Enum.UserInputState.Cancel then cancel() return end
        update(event)
        cancel()
        local now = os.clock()
        if moved then nextTap=now+.3 return end
        if tap and target.Visible and downAt>=nextTap and now-downAt<=.38 and (mouse or now-downAt>=.045) then
            nextTap=now+.35
            tap()
        end
    end)
    on(input.WindowFocusReleased,cancel)
    on(target:GetPropertyChangedSignal("Visible"),cancel)
    return refit
end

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

local CW, CH = 528, 296
local HEAD = 128

local motion = true
local grain = false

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
local shell = pane(gui, 0, 0, CW, CH, Color3.new(1,1,1), .04)
shell.AnchorPoint = Vector2.new(0.5, 0.5)
shell.Position = UDim2.fromScale(0.5, 0.5)
shell.ClipsDescendants = true
shell.ZIndex = 3
round(shell, 23)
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
for i = 1, (grain and 22 or 0) do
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
local railSub = write(shell, string.lower(CONFIG.game), 54, 39, 200, 14, 9, T.faint, "mono")
railSub.ZIndex = 12

-- key state, top right next to the chips
local keyDot = dot(shell, CW - 196, 34, 6, T.good, 0, 12)
local keyLabel = write(shell, "key active", CW - 186, 26, 90, 16, 9.5, T.good, "mono")
keyLabel.ZIndex = 12

local function headChip(glyph, x, size)
    local b = press(shell, CW + x, 16, 36, 36)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.5
    b.ZIndex = 12
    round(b, 18)
    local r = ring(b, T.hair, 0.3)
    local g = write(b, glyph, 0, 0, 36, 36, size or 12, T.dim, "monoMid", Enum.TextXAlignment.Center)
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
local tintChip = headChip("◐", -94)
local hideChip = headChip("—", -50, 15)

-- tabs: one pill bar, a lit pill slides under the chosen page
local navOrder = {
    {name = "Combat",   note = "Auto dodge"},
    {name = "Movement", note = "Traversal and speed"},
    {name = "Parkour",  note = "Rooftops and vaults"},
    {name = "Farming",  note = "Loops and payouts"},
    {name = "Visuals",  note = "ESP, chams and overlays"},
    {name = "Settings", note = "Interface and session"},
}
local barX, barY, barW, barH = 20, 64, CW - 40, 38
local bar = pane(shell, barX, barY, barW, barH, T.void, 0.45)
bar.ZIndex = 10
round(bar, 19)
ring(bar, T.hair, 0.2)
local tabW = (barW - 8) / #navOrder
local tick = pane(bar, 4, 4, tabW, barH - 8, T.raised, 0.2)
tick.ZIndex = 11
round(tick, 15)
local tickRing = ring(tick, T.hair, 0.3)
local tickGlow = pane(tick, 14, barH - 11, tabW - 28, 2, T.accent, 0)
tickGlow.ZIndex = 12

local nav = {}
for index, entry in ipairs(navOrder) do
    local b = press(bar, 4 + (index - 1) * tabW, 4, tabW, barH - 8)
    b.ZIndex = 14
    local tint = pane(b, 0, 0, tabW, barH - 8, T.bright, 1)
    tint.ZIndex = 12
    round(tint, 15)
    local num = dot(b, 6, (barH - 8) / 2, 3, T.accent, 1, 15)
    local name = write(b, string.lower(entry.name), 0, 0, tabW, barH - 8, 11, T.dim, "bold", Enum.TextXAlignment.Center)
    name.ZIndex = 15
    nav[entry.name] = {button = b, tint = tint, num = num, label = name, index = index, note = entry.note}
end

local pageTitle = write(shell, "Combat", 24, HEAD - 18, 300, 16, 11, T.text, "monoMid")
pageTitle.ZIndex = 12
local pageNote = write(shell, "", 24, HEAD - 18, CW - 48, 16, 9.5, T.faint, "mono", Enum.TextXAlignment.Right)
pageNote.ZIndex = 12
local hintLabel = write(shell, "Drag the header to move   ·   Tap the orb to reopen", 0, CH - 24, CW, 14, 8.5, T.faint, "mono",
    Enum.TextXAlignment.Center)
hintLabel.ZIndex = 12

-- ---------------------------------------------------------------- stage
local stageTop = HEAD + 4
local stageH = CH - stageTop - 30
local stage = pane(shell, 0, stageTop, CW, stageH, T.void, 1)
stage.ZIndex = 10
stage.ClipsDescendants = true


local colWidth = CW - 40

local pages = {}
local function newPage(name)
    local holder = pane(stage, 0, 0, CW, stageH, T.void, 1)
    holder.ZIndex = 11
    holder.Visible = false
    local columns = {}
    do
        local sf = make("ScrollingFrame", holder, {
            Position = UDim2.fromOffset(20, 6),
            Size = UDim2.new(0, colWidth + 6, 1, -6),
            BackgroundTransparency = 1, BorderSizePixel = 0,
            CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 2, ScrollBarImageColor3 = T.accent,
            ScrollBarImageTransparency = 0.5, ZIndex = 11, ClipsDescendants = true,
        })
        make("UIListLayout", sf, {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12)})
        make("UIPadding", sf, {PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 16)})
        columns[1] = sf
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
    round(card, 16)
    card.BackgroundTransparency = 0.1
    local cardRing = ring(card, T.hair, 0.15)

    local head = press(card, 0, 0, colWidth, 38)
    head.Size = UDim2.new(1, 0, 0, 38)
    head.ZIndex = 14
    local accent = pane(head, 16, 13, 3, 12, T.accent, 0.3)
    accent.ZIndex = 15
    local headText = write(head, (string.gsub(title, "^%l", string.upper)), 30, 0, colWidth - 64, 38, 11,
        T.text, "monoMid")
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

-- switch: a small square that lights up
local function addSwitch(group, name, default, callback)
    local line = newLine(group, 30)
    hoverLine(line)
    local hit = press(line, 0, 0, colWidth, 30)
    hit.Size = UDim2.fromScale(1, 1)
    hit.ZIndex = 17
    local label = write(line, name, 14, 0, colWidth - 60, 30, 11, T.dim, "mono")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd

    local pad = pane(line, 0, 8, 14, 14, T.raised, 0.35)
    pad.Position = UDim2.new(1, -28, 0, 8)
    pad.ZIndex = 15
    round(pad, 3)
    local padRing = ring(pad, T.edge, 0.3)
    local core = pane(pad, 3, 3, 8, 8, T.accent, 1)
    core.ZIndex = 16
    round(core, 2)
    local coreScale = make("UIScale", core, {Scale = 0.4})
    local halo = pane(line, 0, 5, 20, 20, T.accent, 1)
    halo.Position = UDim2.new(1, -31, 0, 5)
    halo.ZIndex = 14
    round(halo, 6)

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.2
        move(core, d, {BackgroundTransparency = state and 0 or 1})
        move(coreScale, d, {Scale = state and 1 or 0.4}, Enum.EasingStyle.Back)
        move(padRing, d, {Color = state and T.accent or T.edge, Transparency = state and 0 or 0.3})
        move(label, d, {TextColor3 = state and T.text or T.dim})
        move(halo, d, {BackgroundTransparency = state and 0.86 or 1})
    end
    paint(true)

    on(hit.Activated, function()
        state = not state
        paint(false)
        if callback then task.spawn(callback, state) end
    end)
    return {
        get = function() return state end,
        set = function(value)
            state = value and true or false
            paint(false)
            if callback then task.spawn(callback, state) end
        end,
    }
end

-- dial
local function addDial(group, name, low, high, default, suffix, places, callback)
    local line = newLine(group, 40)
    local label = write(line, name, 14, 2, colWidth - 110, 16, 11, T.dim, "mono")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local readout = write(line, "", 0, 2, colWidth - 16, 16, 10.5, T.accent, "monoMid", Enum.TextXAlignment.Right)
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

-- the feature itself: one switch, on or off, no pop-ups over the game
local function addToggle(group, note, default, callback)
    local line = newLine(group, 62)
    local blurb = make("TextLabel", line, {
        Position = UDim2.fromOffset(14, 15), Size = UDim2.fromOffset(208, 40),
        BackgroundTransparency = 1, Text = note, TextSize = 11, TextColor3 = T.dim,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 15,
    })
    applyFont(blurb, "mono")

    local segW, segH, segY = 144, 44, 8
    local seg = pane(line, 232, segY, segW, segH, T.void, 0.3)
    seg.ZIndex = 15
    round(seg, 22)
    ring(seg, T.hair, 0.25)
    local knobGlow = pane(line, 228, segY - 4, segW / 2 + 2, segH + 8, T.accent, 1)
    knobGlow.ZIndex = 14
    round(knobGlow, 25)
    local knob = pane(seg, 3, 3, segW / 2 - 3, segH - 6, T.accent)
    knob.ZIndex = 16
    round(knob, 20)
    local onBtn = press(seg, 0, 0, segW / 2, segH)
    onBtn.ZIndex = 18
    local offBtn = press(seg, segW / 2, 0, segW / 2, segH)
    offBtn.ZIndex = 18
    local onText = write(seg, "ON", 0, 0, segW / 2, segH, 12, T.ink, "monoMid", Enum.TextXAlignment.Center)
    onText.ZIndex = 17
    local offText = write(seg, "OFF", segW / 2, 0, segW / 2, segH, 12, T.faint, "monoMid",
        Enum.TextXAlignment.Center)
    offText.ZIndex = 17
    local statePip = dot(line, colWidth - 104, segY + segH / 2, 8, T.accent, 0, 15)
    local stateWord = write(line, "running", colWidth - 92, segY, 90, segH, 12, T.accent, "monoMid")
    stateWord.ZIndex = 15

    local state = default and true or false
    local function paint(instant)
        local d = instant and 0 or 0.24
        move(knob, d, {Position = UDim2.fromOffset(state and 3 or segW / 2, 3),
            BackgroundColor3 = state and T.accent or T.raised}, Enum.EasingStyle.Back)
        move(knobGlow, d, {Position = UDim2.fromOffset(state and 228 or 225 + segW / 2, segY - 4),
            BackgroundTransparency = state and 0.86 or 1})
        move(onText, d, {TextColor3 = state and T.ink or T.faint})
        move(offText, d, {TextColor3 = state and T.faint or T.text})
        move(statePip, d, {BackgroundColor3 = state and T.accent or T.faint})
        move(stateWord, d, {TextColor3 = state and T.accent or T.faint})
        stateWord.Text = state and "running" or "paused"
    end
    paint(true)

    local function set(value)
        value = value and true or false
        if state == value then return end
        state = value
        paint(false)
        if callback then callback(state) end
    end
    on(onBtn.Activated, function() set(true) end)
    on(offBtn.Activated, function() set(false) end)
    for _, half in ipairs({onBtn, offBtn}) do
        local lit = pane(half, 0, 0, segW / 2, segH, T.bright, 1)
        lit.Size = UDim2.fromScale(1, 1)
        lit.ZIndex = 17
        round(lit, 20)
        on(half.MouseEnter, function() move(lit, 0.12, {BackgroundTransparency = 0.94}) end)
        on(half.MouseLeave, function() move(lit, 0.16, {BackgroundTransparency = 1}) end)
    end
    return {get = function() return state end, set = set}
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
    local label = write(line, name, 14, 0, math.floor(colWidth * 0.45), 30, 11, T.dim, "mono")
    label.ZIndex = 15
    label.TextTruncate = Enum.TextTruncate.AtEnd
    local value = write(line, options[startIndex or 1], 0, 0, colWidth - 30, 30, 10.5, T.accent, "monoMid", Enum.TextXAlignment.Right)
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
    b.BackgroundColor3 = T.accent
    b.BackgroundTransparency = 0.9
    b.ZIndex = 15
    round(b, 4)
    local bRing = ring(b, T.accent, 0.6)
    local t = write(b, string.lower(name), 0, 0, colWidth - 28, 28, 10.5, T.accent, "monoMid",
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
    local a = newGroup(combat, 1, "auto dodge")
    local setDodge = attachDodge(gui,playerGui)
    local control = addToggle(a, "Weave automatically when an opponent swings.", true, setDodge)
    setDodge(control.get())

end

-- the rest of the sections are empty on purpose
for _, entry in ipairs(navOrder) do
    if entry.name ~= "Combat" then newPage(entry.name) end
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

-- ---------------------------------------------------------------- accent
local accents = {T.accent, T.aqua, T.lilac, Color3.fromRGB(255, 170, 200)}
local accentIndex = 1
on(tintChip.Activated, function()
    accentIndex = accentIndex % #accents + 1
    local colour = accents[accentIndex]
    T.accent = colour
    move(tickGlow, 0.25, {BackgroundColor3 = colour})
    for _, item in pairs(nav) do item.num.BackgroundColor3 = colour end
    move(sigilDot, 0.25, {BackgroundColor3 = colour})
    move(sigilHalo, 0.25, {BackgroundColor3 = colour})
    glowTint(bleedGlow, colour)
end)

-- ---------------------------------------------------------------- window
local launcher = press(gui, 0, 0, 50, 50)
launcher.Name = "HazelLauncher"
launcher.AnchorPoint = Vector2.new(.5,.5)
launcher.Position = UDim2.new(0, 48, .45, 0)
launcher.ZIndex = 5
launcher.Visible = false
launcher.BackgroundColor3 = Color3.new(1,1,1)
launcher.BackgroundTransparency = .06
round(launcher, 25)
make("UIGradient",launcher,{Rotation=120,Color=ColorSequence.new(T.raised,T.void)})
local rim = ring(launcher,T.accent,.28,1.4)
local halo = dot(launcher,25,25,38,T.accent,.89,6)
local _, mark = leafMark(launcher,25,25,28,7)
local light = dot(launcher,42,42,10,T.good,0,9)
ring(light,T.pit,0,2)
local function syncLight()
    light.BackgroundColor3 = gui:GetAttribute("AutoDodgeStatus")=="Paused" and T.faint or T.good
end
on(gui:GetAttributeChangedSignal("AutoDodgeStatus"),syncLight)
syncLight()
on(tintChip.Activated,function()
    rim.Color,halo.BackgroundColor3,mark.BackgroundColor3=T.accent,T.accent,T.accent
end)
local launcherScale = make("UIScale", launcher, {Scale = 1})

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
                launcherScale.Scale = 0.88
                move(launcherScale, 0.18, {Scale = 1}, Enum.EasingStyle.Back)
            end
        end)
    end
end
on(hideChip.Activated, function() setShown(false) end)
local fitLauncher = bindFloating(launcher,launcher,gui,UserInputService,on,
    function() return 50,50 end,function() setShown(true) end)
on(UserInputService.InputBegan, function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then setShown(not shown) end
end)

local grip = press(shell, 0, 0, CW - 210, 58)
grip.ZIndex = 11
local fitShell = bindFloating(grip,shell,gui,UserInputService,on,
    function() return CW*fit,CH*fit end)

-- ---------------------------------------------------------------- fit
local cameraBond
local function resize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = gui.AbsoluteSize
    if v.X<=0 or v.Y<=0 then return end
    fit = math.max(0.3, math.min(1, (v.X - 28) / CW, (v.Y - 28) / CH))
    move(shellScale,0,{Scale=shown and fit or fit*.96})
    fitLauncher()
    fitShell()
end
on(gui:GetPropertyChangedSignal("AbsoluteSize"),resize)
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
move(shellScale, 0.42, {Scale = fit})

return gui

end

-- ======================================================================
-- ======================================================================
-- PORTAL — a full-screen star map around a collapsing core
-- ======================================================================
-- ======================================================================

local function startPortal()

for _, name in ipairs({"HazelPortal", "HazelConsole", "HazelWeaveLab"}) do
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
-- blur the world behind the portal, the way a good menu sits on glass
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
-- the whole screen is space; the map sits in the middle of it, scaled to fit
local veil = pane(portal, 0, 0, 0, 0, T.void, 1)
veil.Size = UDim2.fromScale(1, 1)
veil.ZIndex = 1
make("UIGradient", veil, {
    Rotation = 90,
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 16, 44)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(5, 8, 24)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(2, 4, 12)),
    }),
})
local veilSink = press(veil, 0, 0, 0, 0)
veilSink.Size = UDim2.fromScale(1, 1)
veilSink.ZIndex = 1
local edgeStars = {}
do
    local dust = Random.new(90211)
    for i = 1, 170 do
        local size = dust:NextNumber() < 0.1 and 2 or 1
        local star = make("Frame", veil, {
            Position = UDim2.fromScale(dust:NextNumber(), dust:NextNumber()),
            Size = UDim2.fromOffset(size, size), BackgroundColor3 = (i % 7 == 0) and T.aqua or T.glint,
            BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1,
        })
        edgeStars[i] = {object = star, base = dust:NextNumber(0.25, 0.85),
            rate = dust:NextNumber(0.5, 2), phase = dust:NextNumber(0, 6.3)}
    end
end

local sheet = make("Frame", veil, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = T.void, BackgroundTransparency = 1,
    BorderSizePixel = 0, ClipsDescendants = false, ZIndex = 2,
})
local sheetScale = make("UIScale", sheet, {Scale = 1})

-- everything that pans and zooms lives in here
local space = pane(sheet, 0, 0, PW, PH, T.void, 1)
space.ZIndex = 3
local spaceScale = make("UIScale", space, {Scale = 1})

local sky = Random.new(777013)

-- depth layers: each slides with the cursor at its own rate, so the map has
-- parallax instead of sitting flat
local function layer(z)
    local f = pane(space, 0, 0, PW, PH, T.void, 1)
    f.ZIndex = z
    return f
end
local farLayer, midLayer, coreLayer, nearLayer = layer(3), layer(4), layer(5), layer(6)
local depth = {{farLayer, 5}, {midLayer, 10}, {coreLayer, 3}, {nearLayer, 15}}

-- a frame with no size; whatever is centred on it moves with it
local function mover(parent, z)
    return make("Frame", parent, {
        AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1, ZIndex = z or 1,
    })
end

-- ---------------------------------------------------------------- smoke
local smokeTex = art("smoke")
local smokes = {}
for _, plan in ipairs({
    {110, 300, 430, 0.80}, {300, 570, 480, 0.84}, {860, 480, 450, 0.82},
    {650, 60, 400, 0.86}, {50, 60, 320, 0.86}, {960, 220, 340, 0.88},
}) do
    if smokeTex then
        local s = make("ImageLabel", midLayer, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(plan[1], plan[2]),
            Size = UDim2.fromOffset(plan[3], plan[3] * 0.8), BackgroundTransparency = 1,
            Image = smokeTex, ImageColor3 = Color3.fromRGB(70, 88, 150), ImageTransparency = plan[4],
            Rotation = sky:NextNumber(0, 360), ZIndex = 1,
        })
        table.insert(smokes, {object = s, base = s.Rotation, spin = sky:NextNumber(-1.5, 1.5),
            alpha = plan[4], phase = sky:NextNumber(0, 6.3)})
    else
        for _ = 1, 5 do
            softGlow(midLayer, plan[1] + sky:NextNumber(-0.4, 0.4) * plan[3],
                plan[2] + sky:NextNumber(-0.3, 0.3) * plan[3],
                sky:NextNumber(120, 240), Color3.fromRGB(60, 76, 130), 0.075, 5, 1)
        end
    end
end

-- ---------------------------------------------------------------- long arcs
-- huge, almost-flat orbits sweeping across the frame, each with a comet
local arcs = {}
local arcPlans = {
    {cx = 430, cy = 300, rx = 600, ry = 470, from = 0.55, sweep = 1.5, fade = 0.82},
    {cx = 520, cy = 280, rx = 470, ry = 390, from = 3.10, sweep = 1.3, fade = 0.87},
    {cx = 470, cy = 320, rx = 740, ry = 540, from = 1.90, sweep = 1.1, fade = 0.90},
}
local function arcPoint(plan, t)
    local a = plan.from + t * plan.sweep
    return plan.cx + math.cos(a) * plan.rx, plan.cy + math.sin(a) * plan.ry
end
for _, plan in ipairs(arcPlans) do
    local pieces = 64
    for i = 0, pieces - 1 do
        local ax, ay = arcPoint(plan, i / pieces)
        local bx, by = arcPoint(plan, (i + 1) / pieces)
        local tail = math.abs((i / pieces) - 0.5) * 2
        segment(farLayer, ax, ay, bx, by, 1, T.bright, plan.fade + (1 - plan.fade) * 0.8 * tail, 2)
    end
    local head = mover(farLayer, 4)
    local headDot = dot(head, 0, 0, 3, T.bright, 0, 4)
    local headGlow = softGlow(head, 0, 0, 30, T.bright, 0.3, 5, 3)
    local tailDots = {}
    for k = 1, 10 do
        tailDots[k] = dot(farLayer, 0, 0, k < 4 and 2 or 1, T.bright, 1, 3)
    end
    table.insert(arcs, {plan = plan, head = head, headDot = headDot, headGlow = headGlow,
        tail = tailDots, t = sky:NextNumber(0, 1), speed = sky:NextNumber(0.018, 0.04)})
end

-- ---------------------------------------------------------------- stars
local twinklers = {}
for _ = 1, 260 do
    local x = sky:NextInteger(-24, PW + 24)
    local y = sky:NextInteger(-24, PH + 24)
    local reach = math.sqrt((x - CX) ^ 2 + ((y - CY) * 1.5) ^ 2)
    local near = math.clamp(1 - reach / 560, 0, 1)
    local bright = sky:NextNumber() < 0.07
    local base = bright and 0.2 or (0.84 - 0.36 * near)
    local s = dot(farLayer, x, y, bright and 2 or 1, T.bright, base, 3)
    local halo = bright and softGlow(farLayer, x, y, 14, T.bright, 0.35, 4, 2) or nil
    table.insert(twinklers, {object = s, halo = halo, base = base,
        phase = sky:NextNumber(0, 6.3), rate = sky:NextNumber(0.8, 2.2)})
end

-- ---------------------------------------------------------------- games
local catalogue = {
    {name = CONFIG.game, x = 742, y = 336, featured = true,
     headline = CONFIG.headline, blurb = CONFIG.blurb, players = 22, build = "just now"},
    {name = "Paper Tower", x = 790, y = 146, players = 0, build = "—",
     headline = "Climb forever", blurb = "Checkpoint memory, jump timing and skip paths. Not out yet."},
    {name = "Rift Runners", x = 482, y = 112, players = 0, build = "—",
     headline = "Run the rooftops", blurb = "Momentum, vault chains and a clean route line. Not out yet."},
    {name = "Night Market", x = 214, y = 182, players = 0, build = "—",
     headline = "Trade after dark", blurb = "Stall watch, price history and quiet alerts. Not out yet."},
    {name = "Driftline", x = 226, y = 452, players = 0, build = "—",
     headline = "Hold the drift", blurb = "Line assist, throttle shaping and ghost laps. Not out yet."},
    {name = "Deep Harbour", x = 610, y = 494, players = 0, build = "—",
     headline = "Stay above water", blurb = "Tide timers, salvage routes and shelter calls. Not out yet."},
}

-- one line through every game, smoothed with a Catmull-Rom spline
local route = {}
for i = #catalogue, 1, -1 do route[#route + 1] = catalogue[i] end
local samples = {}
local function catmull(p0, p1, p2, p3, t)
    local t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)
end
for i = 1, #route - 1 do
    local p0, p1 = route[math.max(1, i - 1)], route[i]
    local p2, p3 = route[i + 1], route[math.min(#route, i + 2)]
    for k = 0, 31 do
        local t = k / 32
        samples[#samples + 1] = {x = catmull(p0.x, p1.x, p2.x, p3.x, t), y = catmull(p0.y, p1.y, p2.y, p3.y, t)}
    end
end
samples[#samples + 1] = {x = route[#route].x, y = route[#route].y}
local routeLength = 0
samples[1].at = 0
for i = 2, #samples do
    local a, b = samples[i - 1], samples[i]
    routeLength = routeLength + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    b.at = routeLength
end
local routeParts = {}
for i = 1, #samples - 1 do
    local a, b = samples[i], samples[i + 1]
    local under = segment(nearLayer, a.x, a.y, b.x, b.y, 3, T.accent, 1, 1)
    local line = segment(nearLayer, a.x, a.y, b.x, b.y, 1, T.bright, 1, 2)
    routeParts[i] = {under = under, line = line}
end
local function routePoint(distance)
    distance = math.clamp(distance, 0, routeLength)
    local lo, hi = 1, #samples
    while hi - lo > 1 do
        local mid = math.floor((lo + hi) / 2)
        if samples[mid].at < distance then lo = mid else hi = mid end
    end
    local a, b = samples[lo], samples[hi]
    local span = math.max(0.0001, b.at - a.at)
    local t = (distance - a.at) / span
    return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t
end
-- light travelling the route
local pulses = {}
for i = 1, 2 do
    local p = mover(nearLayer, 3)
    local pd = dot(p, 0, 0, 4, T.glint, 1, 4)
    local pg = softGlow(p, 0, 0, 34, T.accent, 0.55, 6, 3)
    glowTo(pg, 0)
    pulses[i] = {object = p, core = pd, glow = pg, offset = (i - 1) * 0.5}
end

local function buildCard(entry)
    local w, h = entry.featured and 212 or 150, entry.featured and 120 or 84
    local holder = mover(nearLayer, 5)
    holder.Position = UDim2.fromOffset(entry.x, entry.y)
    local scale = make("UIScale", holder, {Scale = 1})
    local halo = softGlow(holder, 0, 10, w * 1.9, entry.featured and T.accent or T.bright,
        entry.featured and 0.24 or 0.07, 16, 5)
    local tex = entry.featured and resolveHero() or art("unavailable")
    local pic
    if tex then
        pic = make("ImageLabel", holder, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromOffset(w, h), BackgroundColor3 = T.pit, BorderSizePixel = 0,
            Image = tex, ScaleType = Enum.ScaleType.Crop, ZIndex = 6,
        })
    else
        pic = pane(holder, 0, 0, w, h, T.pit)
        pic.AnchorPoint = Vector2.new(0.5, 0.5)
        pic.Position = UDim2.fromOffset(0, 0)
        pic.ClipsDescendants = true
        pic.ZIndex = 6
        if entry.featured then
            paintHero(pic, w, h, 7)
        else
            write(pic, "NOT AVAILABLE", 0, 0, w, h, 9, T.dim, "monoMid",
                Enum.TextXAlignment.Center).ZIndex = 7
        end
    end
    round(pic, 10)
    local edgeBase = entry.featured and 0.3 or 0.55
    local edge = ring(pic, entry.featured and T.accent or T.edge, edgeBase)
    -- light catching the top of the glass
    local sheen = pane(pic, 0, 0, w, h, T.bright, 0.88)
    sheen.ZIndex = 8
    round(sheen, 10)
    make("UIGradient", sheen, {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.4, 1),
            NumberSequenceKeypoint.new(1, 1),
        }),
    })
    if entry.featured then
        local badge = pane(pic, 10, 10, 50, 18, T.void, 0.3)
        badge.ZIndex = 9
        round(badge, 9)
        dot(badge, 12, 9, 5, T.good, 0, 10)
        write(badge, "LIVE", 20, 0, 28, 18, 8, T.text, "monoMid").ZIndex = 10
    end
    local title = write(holder, entry.name, -w / 2 - 30, h / 2 + 10, w + 60, 14,
        entry.featured and 12 or 10.5, T.text, "semi", Enum.TextXAlignment.Center)
    title.ZIndex = 7
    local status = write(holder, entry.featured and "available" or "not available",
        -w / 2 - 30, h / 2 + 25, w + 60, 12, 8, entry.featured and T.good or T.faint, "mono",
        Enum.TextXAlignment.Center)
    status.ZIndex = 7
    local hit = press(holder, -w / 2, -h / 2, w, h + 44)
    hit.ZIndex = 11
    return {entry = entry, holder = holder, scale = scale, halo = halo, pic = pic,
        edge = edge, edgeBase = edgeBase, sheen = sheen, title = title, count = status, hit = hit,
        phase = sky:NextNumber(0, 6.3)}
end

local clusters = {}
for index, entry in ipairs(catalogue) do clusters[index] = buildCard(entry) end

local labelsOn = true

-- fade a card's picture and words together
local function cardShow(pack, level, duration)
    local alpha = 1 - level
    if pack.pic:IsA("ImageLabel") then
        glide(pack.pic, duration, {ImageTransparency = alpha, BackgroundTransparency = alpha})
    end
    glide(pack.edge, duration, {Transparency = 1 - (1 - pack.edgeBase) * level})
    glide(pack.sheen, duration, {BackgroundTransparency = 1 - 0.12 * level})
    glide(pack.title, duration, {TextTransparency = labelsOn and alpha or 1})
    glide(pack.count, duration, {TextTransparency = labelsOn and alpha or 1})
    glowTo(pack.halo, level, duration)
end

-- ---------------------------------------------------------------- the core
local disc = make("Frame", coreLayer, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CX, CY),
    Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, ZIndex = 1,
})
local discScale = make("UIScale", disc, {Scale = 1})
local TILT = math.rad(-6)

-- heat is whichever core got built; heat.update animates it every frame
local heat = {}
local coreTex, flareTex = art("core"), art("flare")
if coreTex and flareTex then
    local outerGlow = softGlow(disc, 0, 0, 640, T.accent, 0.28, 14, 1)
    local innerGlow = softGlow(disc, 0, 0, 290, Color3.fromRGB(130, 170, 255), 0.46, 10, 1)
    make("ImageLabel", disc, {
        AnchorPoint = Vector2.new(0.5024, 0.4977), Position = UDim2.fromOffset(0, 0),
        Size = UDim2.fromOffset(506, 174), BackgroundTransparency = 1,
        Image = coreTex, ZIndex = 2,
    })
    local function flare(w, h, colour, alpha, z)
        return make("ImageLabel", disc, {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Rotation = -6,
            Image = flareTex, ImageColor3 = colour, ImageTransparency = alpha, ZIndex = z,
        })
    end
    local wide = flare(940, 46, T.accent, 0.4, 3)
    local hot = flare(620, 12, T.glint, 0.05, 4)
    local beam = softGlow(disc, -37.8, 4, 64, T.glint, 0.55, 7, 4)
    function heat.update(pulse, flicker)
        wide.ImageTransparency = 0.36 + 0.1 * pulse
        hot.ImageTransparency = 0.12 * flicker
        hot.Size = UDim2.fromOffset(600 + 50 * pulse, 12)
        glowTo(innerGlow, 0.88 + 0.12 * pulse)
        glowTo(outerGlow, 0.9 + 0.1 * pulse)
        glowTo(beam, 0.7 + 0.3 * flicker)
    end
else
    -- no file access: draw the core from frames
    disc.Rotation = -6
    TILT = 0
    local outerGlow = softGlow(disc, 0, 0, 480, T.accent, 0.26, 14, 1)
    local innerGlow = softGlow(disc, 0, 0, 220, Color3.fromRGB(140, 178, 255), 0.42, 10, 1)
    local function ellipse(rx, ry, thick, colour, alpha, z, pieces, frontOnly)
        for i = 0, pieces - 1 do
            local a1 = (i / pieces) * math.pi * 2
            local a2 = ((i + 1) / pieces) * math.pi * 2
            local mid = (a1 + a2) / 2
            if not frontOnly or math.sin(mid) > 0 then
                local a = alpha + (1 - alpha) * 0.42 * (0.5 + 0.5 * math.cos(mid))
                segment(disc, math.cos(a1) * rx, math.sin(a1) * ry,
                    math.cos(a2) * rx, math.sin(a2) * ry, thick, colour, a, z)
            end
        end
    end
    local photon = {T.glint, T.glint, Color3.fromRGB(190, 210, 255), T.accent, T.accent,
        T.accent, T.accentD, T.accentD, T.accentD}
    for i = 0, 8 do
        local rx = 44 + i * 5.4
        ellipse(rx, rx * 0.94, i < 2 and 2 or 1, photon[i + 1], 0.04 + i * 0.095, 2, 40, false)
    end
    local flat = {{120, 13, 0.32}, {152, 16, 0.52}, {192, 20, 0.7}}
    for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.accent, f[3], 2, 44, false) end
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
    local wide = streak(780, 26, T.accent, 0.55, 3, {{0, 1}, {0.3, 0.8}, {0.5, 0.45}, {0.7, 0.8}, {1, 1}})
    dot(disc, 0, 0, 80, T.void, 0, 4)
    for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.accent, f[3], 5, 44, true) end
    ellipse(41, 40, 1, T.glint, 0.3, 5, 40, false)
    local hot = streak(420, 2, T.bright, 0, 6, {{0, 1}, {0.3, 0.5}, {0.44, 0}, {0.56, 0.25}, {0.76, 0.75}, {1, 1}})
    local beam = softGlow(disc, -36, 0, 52, T.glint, 0.75, 7, 6)
    function heat.update(pulse, flicker)
        wide.BackgroundTransparency = 0.52 + 0.08 * pulse
        hot.BackgroundTransparency = 0.12 * flicker
        glowTo(innerGlow, 0.86 + 0.14 * pulse)
        glowTo(outerGlow, 0.9 + 0.1 * pulse)
        glowTo(beam, 0.75 + 0.25 * flicker)
    end
end

-- embers riding the disc
local embers = {}
for i = 1, 48 do
    local e = dot(disc, 0, 0, sky:NextNumber() < 0.2 and 2 or 1, T.glint, 0.4, 5)
    embers[i] = {object = e, angle = sky:NextNumber(0, math.pi * 2), spin = sky:NextNumber(0.5, 1.2),
        rx = sky:NextNumber(62, 200), squash = sky:NextNumber(0.1, 0.16)}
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
-- detail: a wide still across the top, a single bar of facts beneath it
-- ======================================================================
-- the map steps back behind the detail
local detailDim = pane(sheet, -3000, -3000, PW + 6000, PH + 6000, T.void, 1)
detailDim.ZIndex = 4
detailDim.Visible = false
local previewW, previewH = 600, 262
local previewX, previewY = PW / 2 - previewW / 2, 62
local preview = make("CanvasGroup", sheet, {
    Position = UDim2.fromOffset(previewX, previewY), Size = UDim2.fromOffset(previewW, previewH),
    BackgroundColor3 = T.pit, BorderSizePixel = 0, GroupTransparency = 1,
    ZIndex = 34, Visible = false,
})
round(preview, 10)
local previewLayer, previewDrift = mountHero(preview, previewW + 40, previewH + 40, 35)
previewLayer.Position = UDim2.fromOffset(-20, -20)
local previewLive = previewLayer
local previewNone = make("Frame", preview, {
    Size = UDim2.fromOffset(previewW, previewH), BackgroundColor3 = T.pit,
    BorderSizePixel = 0, ZIndex = 44, Visible = false,
})
local noneTex = art("unavailable")
if noneTex then
    make("ImageLabel", previewNone, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = noneTex,
        ScaleType = Enum.ScaleType.Crop, ZIndex = 45,
    })
else
    write(previewNone, spaced("NOT AVAILABLE"), 0, 0, previewW, previewH, 11, T.dim, "monoMid",
        Enum.TextXAlignment.Center).ZIndex = 45
end
local previewShade = pane(preview, 0, 0, previewW, previewH, T.void, 0.2)
previewShade.ZIndex = 48
make("UIGradient", previewShade, {
    Rotation = 90,
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.62, 0.9),
        NumberSequenceKeypoint.new(1, 0.3),
    }),
})
-- a hairline frame and a cold glow sit around the still instead of corner marks
local previewEdge = make("Frame", sheet, {
    Position = UDim2.fromOffset(previewX, previewY), Size = UDim2.fromOffset(previewW, previewH),
    BackgroundTransparency = 1, ZIndex = 49, Visible = false,
})
round(previewEdge, 10)
local previewRing = ring(previewEdge, T.accent, 1, 1)
local previewGlowAt = make("Frame", sheet, {
    Position = UDim2.fromOffset(PW / 2, previewY + previewH / 2), Size = UDim2.fromOffset(0, 0),
    BackgroundTransparency = 1, ZIndex = 33, Visible = false,
})
local previewGlow = softGlow(previewGlowAt, 0, 0, 900, T.accent, 0.16, 12, 33)
local brackets = {}

-- caption burned into the bottom of the still
local plateMeta = pane(sheet, previewX + 18, previewY + previewH - 30, previewW - 36, 16, T.void, 1)
plateMeta.ZIndex = 50
plateMeta.Visible = false
local plateLeft = write(plateMeta, string.lower(CONFIG.game), 0, 0, previewW - 36, 16, 10, T.text, "monoMid")
plateLeft.ZIndex = 50
local plateRight = write(plateMeta, "880 × 470", 0, 0, previewW - 36, 16, 9, T.dim, "mono", Enum.TextXAlignment.Right)
plateRight.ZIndex = 50

local panelW, panelH = 760, 184
local panelX, panelY = PW / 2 - panelW / 2, previewY + previewH + 16
local panel = pane(sheet, panelX, panelY, panelW, panelH, T.pit, 0.08)
panel.ZIndex = 40
panel.Visible = false
round(panel, 8)
local panelRing = ring(panel, T.hair, 0.12)
local PAD = 22

local function divider(x)
    local d = pane(panel, x, 20, 1, panelH - 40, T.hair)
    d.ZIndex = 41
end

-- left: what it is
local leftW = 318
local panelEyebrow = write(panel, "", PAD, 16, leftW - 90, 14, 9, T.accent, "monoMid")
panelEyebrow.ZIndex = 41
local livePip = dot(panel, PAD + leftW - 62, 23, 5, T.good, 0, 41)
local liveWord = write(panel, "LIVE", PAD + leftW - 54, 16, 60, 14, 9, T.good, "monoMid")
liveWord.ZIndex = 41
local panelTitle = write(panel, "", PAD, 34, leftW, 28, 20, T.text, "bold")
panelTitle.ZIndex = 41
panelTitle.TextTruncate = Enum.TextTruncate.AtEnd
local panelStamp = write(panel, "", PAD, 62, leftW, 14, 9, T.faint, "mono")
panelStamp.ZIndex = 41
local panelBlurb = make("TextLabel", panel, {
    Position = UDim2.fromOffset(PAD, 84), Size = UDim2.fromOffset(leftW, 46),
    BackgroundTransparency = 1, Text = "", TextSize = 11, TextColor3 = T.dim,
    TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 41,
})
applyFont(panelBlurb, "ui")
local emptyBox = pane(panel, PAD, panelH - 44, leftW, 26, T.raised, 0.6)
emptyBox.ZIndex = 41
round(emptyBox, 4)
ring(emptyBox, T.hair, 0.4)
write(emptyBox, "configs", 10, 0, 100, 26, 9, T.faint, "mono").ZIndex = 42
local configCount = write(emptyBox, "0 · none saved", 0, 0, leftW - 10, 26, 9, T.faint, "mono",
    Enum.TextXAlignment.Right)
configCount.ZIndex = 42
divider(PAD + leftW + 20)

-- middle: three readings, stacked
local statX, statW = PAD + leftW + 40, 150
local function statBlock(slot, caption)
    local y = 18 + slot * 50
    write(panel, spaced(caption), statX, y, statW, 12, 7.5, T.faint, "mono").ZIndex = 41
    local v = write(panel, "—", statX, y + 15, statW, 18, 14, T.text, "monoMid")
    v.ZIndex = 41
    return v
end
local statPlayers = statBlock(0, "ONLINE")
local statState = statBlock(1, "STATUS")
local statBuild = statBlock(2, "BUILD")
divider(statX + statW + 10)

-- right: the actions
local actX = statX + statW + 30
local inner = panelW - PAD - actX
local panelClose = press(panel, panelW - 30, 8, 20, 20)
panelClose.ZIndex = 42
local panelCloseMark = write(panelClose, "×", 0, 0, 20, 20, 13, T.faint, "mono", Enum.TextXAlignment.Center)
panelCloseMark.ZIndex = 43
on(panelClose.MouseEnter, function() glide(panelCloseMark, 0.12, {TextColor3 = T.text}) end)
on(panelClose.MouseLeave, function() glide(panelCloseMark, 0.16, {TextColor3 = T.faint}) end)

local runY = 36
local run = press(panel, actX, runY, inner, 46)
run.BackgroundColor3 = T.accent
run.BackgroundTransparency = 0
run.ZIndex = 41
run.ClipsDescendants = true
round(run, 6)
local runScale = make("UIScale", run, {Scale = 1})
local runSheen = pane(run, -70, -12, 34, 70, T.bright, 0.74)
runSheen.Rotation = 14
runSheen.ZIndex = 41
local runText = write(run, spaced("RUN HAZEL"), 0, 0, inner, 46, 10, T.ink, "monoMid", Enum.TextXAlignment.Center)
runText.ZIndex = 43
local runGlow = pane(panel, actX - 8, runY - 6, inner + 16, 58, T.accent, 0.86)
runGlow.ZIndex = 40
round(runGlow, 12)
on(run.MouseEnter, function()
    glide(runScale, 0.25, {Scale = 1.03}, Enum.EasingStyle.Back)
    glide(runGlow, 0.14, {BackgroundTransparency = 0.7})
end)
on(run.MouseLeave, function()
    glide(runScale, 0.25, {Scale = 1})
    glide(runGlow, 0.18, {BackgroundTransparency = 0.86})
end)

local function ghost(x, w, label, action)
    local b = press(panel, x, runY + 58, w, 34)
    b.BackgroundColor3 = T.raised
    b.BackgroundTransparency = 0.45
    b.ZIndex = 41
    round(b, 6)
    local r = ring(b, T.hair, 0.3)
    local t = write(b, spaced(label), 0, 0, w, 34, 8, T.dim, "mono", Enum.TextXAlignment.Center)
    t.ZIndex = 42
    on(b.MouseEnter, function()
        glide(b, 0.14, {BackgroundTransparency = 0.2})
        glide(r, 0.14, {Transparency = 0, Color = T.accent})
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
ghost(actX, halfW, "LOADER", function(t)
    Key.copy(CONFIG.loaderText)
    t.Text = spaced("COPIED")
    task.delay(1.2, function() if t.Parent then t.Text = spaced("LOADER") end end)
end)
ghost(actX + halfW + 8, halfW, "DISCORD", function(t)
    Key.copy(CONFIG.discordUrl)
    t.Text = spaced("COPIED")
    task.delay(1.2, function() if t.Parent then t.Text = spaced("DISCORD") end end)
end)

-- loading strip, takes the run button's place
local strip = pane(panel, actX, runY, inner, 46, T.raised, 0.25)
strip.ZIndex = 45
strip.Visible = false
strip.ClipsDescendants = true
round(strip, 6)
ring(strip, T.accent, 0.4)
local stripWord = write(strip, "checking cache", 14, 8, inner - 70, 14, 9.5, T.text, "mono")
stripWord.ZIndex = 46
local stripPct = write(strip, "0%", 0, 8, inner - 14, 14, 9.5, T.accent, "monoMid", Enum.TextXAlignment.Right)
stripPct.ZIndex = 46
local stripTrack = pane(strip, 14, 31, inner - 28, 2, T.hair)
stripTrack.ZIndex = 46
local stripFill = pane(stripTrack, 0, 0, 0, 2, T.accent)
stripFill.Size = UDim2.new(0, 0, 1, 0)
stripFill.ZIndex = 47
local stripBead = dot(stripTrack, 0, 1, 7, T.glint, 0.05, 48)

-- ======================================================================
-- selection
-- ======================================================================
local selected = nil
local unlocked = false
local zoom = 1
local launching = false
local leaving = false
local CAMERA = Enum.EasingStyle.Quart
local PLATE_X, PLATE_Y = previewX + previewW / 2, previewY + previewH / 2

local function spaceTo(scale, px, py, tx, ty, duration)
    glide(spaceScale, duration or 0.8, {Scale = scale}, CAMERA, Enum.EasingDirection.InOut)
    glide(space, duration or 0.8, {
        Position = UDim2.fromOffset(tx - px * scale, ty - py * scale),
    }, CAMERA, Enum.EasingDirection.InOut)
end

local function closeDetail()
    if not selected then return end
    selected = nil
    glide(panel, 0.35, {Position = UDim2.fromOffset(panelX, panelY + 24), BackgroundTransparency = 1})
    glide(panelRing, 0.35, {Transparency = 1})
    glide(preview, 0.35, {GroupTransparency = 1})
    glide(previewRing, 0.3, {Transparency = 1})
    glowTo(previewGlow, 0, 0.35)
    glide(detailDim, 0.4, {BackgroundTransparency = 1})
    glide(plateLeft, 0.25, {TextTransparency = 1})
    glide(plateRight, 0.25, {TextTransparency = 1})
    for _, b in ipairs(brackets) do
        glide(b.a, 0.25, {BackgroundTransparency = 1})
        glide(b.b, 0.25, {BackgroundTransparency = 1})
    end
    for _, pack in ipairs(clusters) do
        cardShow(pack, 1, 0.5)
        glide(pack.title, 0.3, {TextColor3 = T.text})
        glide(pack.edge, 0.3, {Color = pack.entry.featured and T.accent or T.edge})
    end
    for _, part in ipairs(routeParts) do glide(part.line, 0.5, {BackgroundTransparency = 0.72}) end
    seat.Visible = true
    glide(seat, 0.4, {BackgroundTransparency = 0.3})
    glide(seatText, 0.4, {TextTransparency = 0})
    glide(seatRing, 0.4, {Transparency = 0.35})
    glide(backChip, 0.25, {BackgroundTransparency = 1})
    glide(backText, 0.25, {TextTransparency = 1})
    glide(identName, 0.35, {TextTransparency = 0})
    glide(identSub, 0.35, {TextTransparency = 0})
    zoom = 1
    spaceTo(1, 0, 0, 0, 0, 1.0)
    task.delay(0.36, function()
        if selected then return end
        panel.Visible = false
        preview.Visible = false
        previewEdge.Visible = false
        detailDim.Visible = false
        previewGlowAt.Visible = false
        plateMeta.Visible = false
        backChip.Visible = false
        for _, b in ipairs(brackets) do b.a.Visible = false b.b.Visible = false end
    end)
end

local function openDetail(index)
    if selected == index or not unlocked then return end
    local pack = clusters[index]
    local entry = pack.entry
    local live = entry.featured == true
    selected = index
    zoom = 1.2

    panelEyebrow.Text = string.lower(entry.name)
    panelTitle.Text = entry.headline
    panelStamp.Text = live and ("updated " .. entry.build) or "not released"
    panelBlurb.Text = entry.blurb
    statPlayers.Text = live and tostring(entry.players) or "—"
    statState.Text = live and "live" or "offline"
    statState.TextColor3 = live and T.good or T.faint
    statBuild.Text = entry.build
    liveWord.Text = live and "LIVE" or "OFFLINE"
    liveWord.TextColor3 = live and T.good or T.faint
    livePip.BackgroundColor3 = live and T.good or T.faint
    runText.Text = spaced(live and "RUN HAZEL" or "NOT AVAILABLE")
    run.BackgroundColor3 = live and T.accent or T.raised
    run.BackgroundTransparency = live and 0 or 0.3
    runText.TextColor3 = live and T.ink or T.faint
    runSheen.Visible = live
    runGlow.Visible = live
    previewLive.Visible = live
    previewNone.Visible = not live
    plateLeft.Text = string.lower(entry.name)
    plateRight.Text = live and "880 × 470" or "no signal"

    -- fly the card onto the plate; it opens up into it, everything else steps back
    spaceTo(1.2, entry.x, entry.y, PLATE_X, PLATE_Y, 0.9)
    for i, other in ipairs(clusters) do
        if i == index then
            task.delay(0.45, function() if selected == index then cardShow(other, 0, 0.35) end end)
            glide(other.title, 0.3, {TextColor3 = T.accent})
            glide(other.edge, 0.3, {Color = T.accent, Transparency = 0})
        else
            cardShow(other, 0.14, 0.5)
            glide(other.title, 0.3, {TextColor3 = T.text})
        end
    end
    for _, part in ipairs(routeParts) do glide(part.line, 0.5, {BackgroundTransparency = 0.86}) end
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
    panel.Position = UDim2.fromOffset(panelX, panelY + 24)
    panel.BackgroundTransparency = 1
    panelRing.Transparency = 1
    glide(panel, 0.6, {Position = UDim2.fromOffset(panelX, panelY), BackgroundTransparency = 0.08})
    glide(panelRing, 0.6, {Transparency = 0.12})

    -- the still, with its brackets opening outward
    local cw, ch = (live and 212 or 150) * 1.2, (live and 120 or 84) * 1.2
    preview.Visible = true
    preview.GroupTransparency = 1
    preview.Size = UDim2.fromOffset(cw, ch)
    preview.Position = UDim2.fromOffset(PLATE_X - cw / 2, PLATE_Y - ch / 2)
    previewEdge.Visible = true
    previewGlowAt.Visible = true
    detailDim.Visible = true
    glide(detailDim, 0.6, {BackgroundTransparency = 0.45})
    previewRing.Transparency = 1
    glowTo(previewGlow, 0)
    task.delay(0.5, function()
        if selected ~= index then return end
        glide(previewRing, 0.8, {Transparency = 0.5})
        glowTo(previewGlow, 1, 0.9)
        preview.GroupTransparency = 0
        glide(preview, 0.75, {
            Size = UDim2.fromOffset(previewW, previewH),
            Position = UDim2.fromOffset(previewX, previewY),
        }, CAMERA, Enum.EasingDirection.InOut)
    end)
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
        task.delay(0.9 + 0.05 * i, function()
            if selected ~= index then return end
            glide(b.a, 0.55, {Position = UDim2.fromOffset(b.x, b.y), BackgroundTransparency = 0.2})
            glide(b.b, 0.55, {Position = UDim2.fromOffset(b.x, b.y), BackgroundTransparency = 0.2})
        end)
    end
end

for index, pack in ipairs(clusters) do
    on(pack.hit.Activated, function() openDetail(index) end)
    on(pack.hit.MouseEnter, function()
        glide(pack.scale, 0.45, {Scale = 1.07}, Enum.EasingStyle.Back)
        if selected and selected ~= index then return end
        glowTo(pack.halo, 1.7, 0.3)
        glide(pack.edge, 0.25, {Transparency = 0})
        glide(pack.title, 0.2, {TextColor3 = T.accent})
    end)
    on(pack.hit.MouseLeave, function()
        glide(pack.scale, 0.55, {Scale = 1})
        if selected and selected ~= index then return end
        glowTo(pack.halo, 1, 0.4)
        if selected ~= index then
            glide(pack.edge, 0.3, {Transparency = pack.edgeBase})
            glide(pack.title, 0.3, {TextColor3 = T.text})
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
    glide(seatRing, 0.14, {Transparency = 0, Color = T.accent})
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
        spaceTo(zoom, entry.x, entry.y, PLATE_X, PLATE_Y, 0.5)
    else
        spaceTo(zoom, CX, CY, CX, CY, 0.5)
    end
end
tool("−", 0, function() applyZoom(zoom - 0.2) end)
tool("+", 1, function() applyZoom(zoom + 0.2) end)
tool("↺", 2, function() closeDetail() zoom = 1 spaceTo(1, 0, 0, 0, 0, 0.8) end)
tool("Aa", 3, function()
    labelsOn = not labelsOn
    for i, pack in ipairs(clusters) do
        local dim = selected and selected ~= i
        glide(pack.title, 0.25, {TextTransparency = labelsOn and (dim and 0.86 or 0) or 1})
        glide(pack.count, 0.25, {TextTransparency = labelsOn and (dim and 0.86 or 0) or 1})
    end
end)

-- ======================================================================
-- key gate
-- ======================================================================
local gateShade = pane(sheet, -3000, -3000, PW + 6000, PH + 6000, T.void, 1)
gateShade.ZIndex = 59
local gateBlock = press(gateShade, 0, 0, PW + 6000, PH + 6000)
gateBlock.ZIndex = 59
local gate = pane(sheet, 0, 0, PW, PH, T.void, 1)
gate.ZIndex = 60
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
local fieldGlow = pane(gate, PW / 2 - fieldW / 2 - 6, FY - 6, fieldW + 12, 52, T.accent, 1)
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
unlockBtn.BackgroundColor3 = T.accent
unlockBtn.ZIndex = 61
unlockBtn.ClipsDescendants = true
round(unlockBtn, 5)
local unlockScale = make("UIScale", unlockBtn, {Scale = 1})
local unlockSheen = pane(unlockBtn, -60, -10, 28, 54, T.bright, 0.78)
unlockSheen.Rotation = 14
unlockSheen.ZIndex = 61
local unlockText = write(unlockBtn, spaced("UNLOCK"), 0, 0, btnW, 34, 8.5,
    T.ink, "monoMid", Enum.TextXAlignment.Center)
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
        T.ink, 0.5, 64)
end

local gateStatus = write(gate, "", 0, FY + 96, PW, 16, 9, T.faint, "mono", Enum.TextXAlignment.Center)
gateStatus.ZIndex = 61
local gateFoot = write(gate, "keys rotate daily", 0, FY + 126, PW, 14, 8, T.faint, "mono", Enum.TextXAlignment.Center)
gateFoot.ZIndex = 61

-- ======================================================================
-- gate behaviour
-- ======================================================================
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
        glide(gateShade, 0.6, {BackgroundTransparency = 1})
        task.delay(0.65, function()
            if gate.Parent then gate:Destroy() end
            if gateShade.Parent then gateShade:Destroy() end
        end)

        -- the map comes online: the route draws itself, cards arrive along it
        for i, part in ipairs(routeParts) do
            task.delay(0.004 * i, function()
                if not part.line.Parent then return end
                glide(part.line, 0.3, {BackgroundTransparency = 0.72})
                glide(part.under, 0.3, {BackgroundTransparency = 0.94})
            end)
        end
        for n, pack in ipairs(route) do
            local card
            for _, c in ipairs(clusters) do if c.entry == pack then card = c end end
            task.delay(0.12 + (n - 1) * 0.11, function()
                if not card.holder.Parent then return end
                card.holder.Visible = true
                card.scale.Scale = 0.82
                glide(card.scale, 0.7, {Scale = 1}, Enum.EasingStyle.Back)
                cardShow(card, 1, 0.55)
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
    glide(fieldRing, 0.14, {Color = T.accent, Transparency = 0})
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
        setStatus(copied and "link copied — paste your key below" or CONFIG.getKeyUrl, T.accent)
    else
        local today = Key.today()
        keyField.Text = today
        Key.copy(today)
        setStatus("today's key filled in — press unlock", T.accent)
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
    if worldBlur then glide(worldBlur, 0.6, {Size = 0}) end
    glide(panel, 0.4, {Position = UDim2.fromOffset(panelX, panelY + 40)})
    glide(preview, 0.4, {GroupTransparency = 1})
    local blackout = pane(veil, 0, 0, 0, 0, T.void, 1)
    blackout.Size = UDim2.fromScale(1, 1)
    blackout.ZIndex = 200
    glide(blackout, 0.5, {BackgroundTransparency = 0}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
    task.delay(0.5, function()
        glide(sheet, 0.25, {BackgroundTransparency = 1})
        glide(blackout, 0.25, {BackgroundTransparency = 1})
        glide(veil, 0.25, {BackgroundTransparency = 1})
    end)
    task.delay(0.55, function()
        if not portal.Parent then return end
        local ok, err = pcall(startConsole)
        if not ok then
            warn("[hazel] console failed to start:", err)
            leaving = false
            launching = false
            return
        end
        for _, c in ipairs(ties) do c:Disconnect() end
        if worldBlur then worldBlur:Destroy() end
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
local portalFit = 1
local portalCamera
local function portalResize()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    local inset = 0
    pcall(function() inset = game:GetService("GuiService"):GetGuiInset().Y end)
    portalFit = math.max(0.3, math.min(v.X / PW, (v.Y - inset) / PH))
    sheet.Position = UDim2.new(0.5, 0, 0.5, inset / 2)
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
    if worldBlur and worldBlur.Parent then worldBlur:Destroy() end
    for _, c in ipairs(ties) do c:Disconnect() end
end)

-- ======================================================================
-- the sky turns
-- ======================================================================
local beat = 0
local lookX, lookY = 0, 0

on(RunService.RenderStepped, function(dt)
    if leaving or not sheet.Parent then return end
    dt = math.min(dt, 0.1)
    beat = beat + dt

    -- parallax: layers lean after the cursor, eased so it never snaps
    local mouse = UserInputService:GetMouseLocation()
    local at, size = sheet.AbsolutePosition, sheet.AbsoluteSize
    if size.X > 0 then
        local tx = math.clamp((mouse.X - at.X) / size.X * 2 - 1, -1, 1)
        local ty = math.clamp((mouse.Y - at.Y) / size.Y * 2 - 1, -1, 1)
        local ease = math.min(1, dt * 2.5)
        lookX = lookX + (tx - lookX) * ease
        lookY = lookY + (ty - lookY) * ease
        for _, d in ipairs(depth) do
            d[1].Position = UDim2.fromOffset(-lookX * d[2], -lookY * d[2])
        end
    end

    -- the heat breathes; the hot line flickers like it is being fed
    local pulse = 0.5 + 0.5 * math.sin(beat * 1.5)
    local flicker = 0.5 + 0.5 * math.sin(beat * 7.3 + math.sin(beat * 2.1) * 2)
    heat.update(pulse, flicker)

    -- embers ride the disc
    local cosT, sinT = math.cos(TILT), math.sin(TILT)
    for _, e in ipairs(embers) do
        e.angle = e.angle + e.spin * dt
        local ex, ey = math.cos(e.angle) * e.rx, math.sin(e.angle) * e.rx * e.squash
        e.object.Position = UDim2.fromOffset(ex * cosT - ey * sinT, ex * sinT + ey * cosT)
        e.object.BackgroundTransparency = 0.25 + 0.6 * math.abs(math.sin(e.angle))
    end

    -- smoke turns and breathes
    for _, smoke in ipairs(smokes) do
        smoke.object.Rotation = smoke.base + beat * smoke.spin
        smoke.object.ImageTransparency = smoke.alpha - 0.04 * math.sin(beat * 0.3 + smoke.phase)
    end

    -- comets on the long arcs, tails dragging behind
    for _, arc in ipairs(arcs) do
        arc.t = (arc.t + arc.speed * dt) % 1
        local x, y = arcPoint(arc.plan, arc.t)
        arc.head.Position = UDim2.fromOffset(x, y)
        local edgeFade = math.sin(arc.t * math.pi)
        arc.headDot.BackgroundTransparency = 1 - edgeFade
        glowTo(arc.headGlow, edgeFade)
        for k, d in ipairs(arc.tail) do
            local tx, ty = arcPoint(arc.plan, arc.t - k * 0.004)
            d.Position = UDim2.fromOffset(tx, ty)
            d.BackgroundTransparency = 1 - edgeFade * (0.75 - k * 0.07)
        end
    end

    for _, s in ipairs(edgeStars) do
        s.object.BackgroundTransparency = math.clamp(s.base + 0.2 * math.sin(beat * s.rate + s.phase), 0, 1)
    end

    -- the whole sky twinkles, every star on its own clock
    for _, s in ipairs(twinklers) do
        local wave = math.sin(beat * s.rate + s.phase)
        s.object.BackgroundTransparency = math.clamp(s.base + 0.2 * wave, 0, 1)
        if s.halo then glowTo(s.halo, 0.7 + 0.3 * wave) end
    end

    if unlocked then
        -- cards float, each on its own breath
        for _, pack in ipairs(clusters) do
            local e = pack.entry
            pack.holder.Position = UDim2.fromOffset(e.x, e.y + math.sin(beat * 0.8 + pack.phase) * 4)
        end
        -- light running the route
        for _, p in ipairs(pulses) do
            local t = (beat / 7 + p.offset) % 1
            local x, y = routePoint(t * routeLength)
            p.object.Position = UDim2.fromOffset(x, y)
            local fade = math.sin(t * math.pi)
            p.core.BackgroundTransparency = 1 - fade * 0.95
            glowTo(p.glow, fade)
        end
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
sheetScale.Scale = portalFit * 0.96
discScale.Scale = 0.2
for _, pack in ipairs(clusters) do
    pack.holder.Visible = false
    if pack.pic:IsA("ImageLabel") then pack.pic.ImageTransparency = 1 pack.pic.BackgroundTransparency = 1 end
    pack.title.TextTransparency = 1
    pack.count.TextTransparency = 1
    pack.edge.Transparency = 1
    pack.sheen.BackgroundTransparency = 1
    glowTo(pack.halo, 0)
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
gateShade.BackgroundTransparency = 1

glide(veil, 0.6, {BackgroundTransparency = 0})
for _, star in ipairs(edgeStars) do glide(star.object, 1.2, {BackgroundTransparency = star.base}) end
if worldBlur then glide(worldBlur, 0.9, {Size = 22}) end
glide(sheetScale, 0.7, {Scale = portalFit})

-- the core collapses into being
task.delay(0.25, function()
    glide(discScale, 1.5, {Scale = 1}, Enum.EasingStyle.Exponential)
end)
glide(gateShade, 0.9, {BackgroundTransparency = 0.4})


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
