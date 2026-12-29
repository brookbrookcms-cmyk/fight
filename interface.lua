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
local ART_VERSION = "5"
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
    core = {ext = "png", data = [==[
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
QmCC
]==]},
    flare = {ext = "png", data = [==[
iVBORw0KGgoAAAANSUhEUgAAAgAAAAAwCAYAAABnncJ+AAAlPElEQVR42u1dbXYbya4jO9n/Yt523lrSuD/UVQRAypk4jmPHrXNmkthSf6sAgiCZ+P//i/t1
v+7Xu73yvgQvvnBfgvt1v97n9f2+BPfrft2g/EXvxU027tdNAO7X/bqB4b5eXxAs/+QzdZOL+3UTgPt1g9D9+ieuxXsfP+7rdZOJ+3UTgPt1g9ZXPNesP4CI
zH2EACIzNzQkwQSfBS7cyMxAIALX36/PY28e++eP99f+AcgOMvfhPGBpbyT0eNeG8FoQ+9P3A1/o2bwJxP26CcAN5Pc5/YFjKFRcoGq4LWAsn04D6f2P639g
SM/rvYiIY2+b98PYG8nAnAX+YSQAvG/e1+P3SgweREKPO/Zx8fYLdtZnD4IjKC4RgUg/7X15lfQwGXkdwH2lFEn+g+d0v24CcAP6ffyvAOwFfOvvIVFwvTXt
OMEozkiFiMjjAiZCsqi3SMTsgH/tcB2L7CMikCnRu5OHRRgQBJaRSjro3HABMmoX17V4bBP0C+xjW2rAIYQgaJ/rA9jX79qvQUqGn/tAlLbKYMSE+FEd96H3
x8nDQMqUNxB5+6uEAp/8e3oThpsA3K8vBOz5jvupcDr3Yp8CHP53j64XwNfPDyICx1PwB/2CCcP691LJK5oOAcj9fgnTc7yGs1LwiLyBCu2VZxSgQsJ/oRcX
V3kgNCwdsA61CASDJev8Fa6PBGN9EAv8sa9lP8a6T7g+l/SZx7Ede79yX5lg0MVo+0JXW5piEZwWAW0HpIbEeJ9cseBn8/3SHvhk68FNFG4CcIP7Fzu+1GgL
Jp0baPPiukGVIlMH87CobgLhHYqH4nDK6k1RrEXnwAOaHh88JCKHRMk9zy5AdoF5XtF0Vx4UoIGUqFUJTQG4KwIK1Nlux9rHY7MQyNpqAkv+aaH0tKaDz+E6
3+TraNsi2WBF8qwZYCssqtTU31VtWW/1Z8yfq4k0gdIlO1XiR0T7388cPzDJJFH568xr7f6/CiRf893FB19rbpJwE4Ab5D/wMaVKv1um7sDK0mzGQVEtA3S3
sykYXdIzQgBWwD4IDCzSfbxPFYN1jCJpTzn7BahZ+rbkzwkDthxN51PbSgJrAnYM0eUGsKPwBXpPOQOxrgsH4FOIuv8p+7hAkkBfQFByBxduJURbF4PiVmx6
yMz3ah/WuuZRn4XsS+iMKTsh6oWqNmtrOfyunll57Iig0tHQc5J9X5PaY8/sRG7XZ8WHscWuwwyYzibSiMWfUhvwAdetmxzcBODLA33+kW3qQskLYowRJIeF
bNZai5eDJIM3O9CDoipChLXla1E96Phq8d8ychQw5BVpS2SXlN/O6Vq64Y2BitUKTT+kIcI6VrpIChC0jss1zIrwI5Ys7mtejsbBfY/o3HIgOmDgoH3FIiUS
mXI6ZREuGBYR4Afn3Ic0QvqT2yNzok21XfIVcNRcCocj65XSISLRAGRfBmyGUeQQDYABVYI0sk+rpCiCtp4jzwowcRGVRshCyvPFz6Pfe05VQEhBugD3h9QF
fIC17yYGNwH4Z4D+jffNIUdqYKGmqHlh4dV5f5YXFZiUukxxUZHuNoSlL6geSWYzmq39e55e8q3+Hs7ZLyJh+j48MuZj8rwxO9mlxM7WV7kO8SR6TAV4AQda
tJPdCHUv5KOcfyfyhFBVYP1eigMIECr//ri3IC2DvPstBeDpiAJtGOFRcij7hYF1gkDSP0fH7dUP7ltYh0P7X9t0oCwyClJhQlIaXjVR5Oio74mnCoAisoGm
UjC55KeIU0quNvB30p/FIB+Dl3jq+6LXcr5UtvJb6xX+4pp5E4ObAHxYsM+32cakCHI+OWoBFWk+swXekYN0HSqPZw7fLQYbhKF6qjQqxq40tzeb6bJJoIuL
tKjMcuXNgW6KhUTGHq1FSOlckRyX7QlQMdxXttpT1J9SI88oqdvdqRBUiiJDj48/Adi98GcMTgZNmyYVoOTv7hEwpmVKAacmIKAsGJmw6L+IwzrX8iBg5LIB
PMA9VVkoztEX/51aid7/QJ5DxADWeq7uFQh42SMThVIo5H63iP54kBAjfUqg7PkJ9orkvi6bmISmnmIkCod4V6IRN1cW3kJJ+FvE4CYFX5wA5KfbnzvQZdO2
mFcek6REArhMjRS9DGotQkEAuVdJXgTzyfklgRLJ4iUrHxSNPzYEk8HV1V8LWSunayA/A2ItxrlzszDQDXb3E0nqtfIeeQ8kKJiEcORtSoCoAynkooJEPRf1
NoR4EoqvrNx+imRTQJRmoIjIJFl9R8rQqFtAGBsPNli3CFLD85LQ+bPRjgUXk2zKQ1IknSs/f26Kku5pQJko0ECAFAtRt4jw8P0xdeSZ5O7PnVQubPUHLZ02
Emt5NtBSRv48us+jCDMpDhFmmE1LrS3j7VX6GZz2SHl2W3oLn4EY5E0I3pQAfIoKtvwU+8noLuIm45rT3HPyCH0f2CSWkzM8qeNcijy+jGgi/4/f82zGsS1D
k3xe8uvRFst8su1H5H00kIc0uNHIHNG3W9ftGBawlGiKfwYpg6M8O+dm06V3rV/HQEzSXOMO/qpKpKQ2vBSxKTftvNKAgoDIAZNJAEsgehcpj15yfYG7y9oY
SzWAOXIvCTxEVl/EQKP+Y39JpDJE0hOVXuDfS9XCYBas6L2bExdpan0l1jUJa3zElQNNUoOlr0KTMMSQuXIFZJqVW84ppfSFpEi49EpowhWVZRoZQmiXyf1s
tVJXVlc+atSen4sMvM0hfv8C3V7zQ+9DnfJq/tJIdY4MtPQrhiiSFn6WE01yxwX0aZKndl/DlsBb1zuW3WF19QJo3hVOpXY3S80lgFPeU3TrRpAk6m1Nc9VA
V16B1HsUXTlRWfjojWssjQIjF947oPkiQg2NcqwO5riaBhUyRO83wEoBK0ZLHjbJnfMhZvTLrQ5AcCxFNSDFYEXVtg+W/x8gS0rBxqxTVQhOedGxduOifnGc
ECzwhp3Diu7rEYFmtKTP4UQiCtBbtcIG9d6IStWPdX4ut/ceD0q4Q54ZJiiqBrKiBlHggg2ZYrA9xHfTyDtsbUhLscHyk79FCvAO6zn+ZVj7V1MA+UG3n62J
TdWJU653AYVJ//XVcfc3WIsfwB8KHMvQxrk9qLmo5eCl45rmsOHu9QuoWIqElN+l+Y5mwtJz+J728CY6Vg/GpresdERQDCX7hikHosRkuH9gnXw12eH7pSDe
pHchTF1t8MjfGwzBgB2USqm8bk8dPK6B3tvHfTpFncmEAOiD+oHSQfWEFphDpPsyFRZAY+fdzyb1C9gSUD+8At+IFa6HsP7MFrGfkm4odaIrHRoVhxxru91s
bRT35+VF4JLBwSwpDkz7jsP0u17toXW2et209KP1NmAqm5M5cDYJS1CxjjcH7876jqf3UNDPtjSFEAelVR+DEHwyZeBrE4D8gNtOW8ySIuveJa3J0mTMCWHq
SYayw6L27oQvQxapAYMDPiSvTI1YrLUsPB/wpASKCYyqGKmtYtktD22LC/E4uESqjvh9XdLy30ZokvLrtV3ObVqOf5sK9b3YEusiGpqLnzwDWwHh67IMFemK
RAq5SSIQ/vdaUOtcQYSA0zq5iEdWNMpR/uP/J0nbDtQQ1UDew8CHc58W+wt2k6EL8HE9zCufH6wQ7K/RaakDiBkvKOrP/FZwTR4DLfVb/gBLCcjTilZNt5UJ
8khw2SCkRTSs22SP/DcRyCL4YyUAPEWW5uhHA3hOR4T17ZBUEebKA61CUM8IK2Da8oF6S6TIEqKiqZHyCcbmRwLr/NeIwPcb/P/ANrX8JkJy4+NCk+raBrUo
tSiv9T33qBQhneOkFM2BM7VFrTSU4Rp++YLrQBb+vmV+kzzhbFSz6+JSv+fOrQWdTqqrCEKqG0xF0FavqzMcdwVMaaFbix79ntUKKb9a7zmaSc8jdyA3KDO5
knTJOq4sklYKg6oH2EQyI1w1yIPytkl15BnWfefCFkj5xorZXB1YUniKCQ9FBKgMpCJlUF6YSgBhKsL+Owwo19+/baLAjYa2WiHfrSrpK6ZMKQP7rKYQVI1I
o0WVyrj+LqAPAUUtXYRJ4gS+LepG6X3pRkx29JOgRmWcnLuP1igLLccvfTIsENFWzUe0XhB8btvo2VG9elG40PdC/w0bRPUxyED+KyTg+w38b7ZNWpgz+qQ1
ikp7ZMhgR1HsevDTcm5kBFTZn0iAdzGz/B33wxeADkRzE3kDmRxcydxalhYAmNdpN8ixqLgZEkMVjJazj2idAEHKynNzXGoPePu5pEymqHmTpENTCgzkAupu
3CslYRGL3r+/S/lFjDhFcYyRfpHIlPuxBwBF2vOzAHOBuAJxkQCOlitqhwAlbStIGeA/Q70GJdkHAXxoSoFl/52fR0sfbDWDSIZE8qHb0i6V7kmAGPQono7W
TIi8AVrOeFS6w74vysBgQ5TcDJxaKtnmXISsP6KoWckgvPIie6kt0NXInsZT859jLfe/UGUB81CsVM/N4xnigCNfkSb4U5H7P6EGfL9B/hVy/tRUh8u1mnTG
zVyW85YebKDc4H3UaY498F1md0atEXNITXjvc87lBtbZL2KbA93gs363v7RcEijT4NDkSgZhUuAl+l/tdzdYtvtHpYPh/WCTSu5SVBAG3G28YqXmqLJEJR/Z
TIc57Ef2vYyVNNFPxwOua1fnk5ERx0H3PSV9kIiII/dKX+Tu2trBqYbr78exj7fUmaMk8wukMs7q2ofzur1XHj8hIMy/3/n9iIijovRFBJJy+6IkbHPdWYQ1
IxAnAeH1meN6CNefWeShAPCsz2QIcD/+f17Eq46jOhyCuj5jkxzOzcPqQRBncEZ/Py3JqRJqD50w3a58EWv7WiWAKnUMUjm4P8M2n9rALE41JDrRZ9BlBSa0
I6P7hpOmVLI3IqM3xtK4gQzCAVJIjkrrSAokde1K9M6ibn94EZT/RHvhT92y+PsHBev8ha1pmUrzeHvDDC6PWQu85LyMVXs0nEN7zbDuXPyRSJ/NEgcbuvTN
hGW5epXEcVhr3CMbuz8OPSCV4ORI9r+OBYwMNKEB08FSeDPtGFiP+8oCedS5p5nfknug+1au/R77Hh+2WHDkoFJ33WMCaQHBlTKxCNylcv53dbIxwx//vlID
YSkGlu1h21igrfs+JOKvzx/je9qx7pDQ3rNNk4iIswBNQPoB9HF5AtgrsCN8/hlUTdgATSmFIgwnUTUMXgRVFUT6X4rElFoI+r3I6aHHj8exS6UAXD0gxQOI
w0yCaivVnFiVSEIUhhDPhBaJphsc6fqQA8AKTDV9kamKB3e+XuqLFeVGBK7vV5GY6e+aYGMtyio+YERnm/41taOlmTRDAnp++7MHtccafCJhLZb7aNAIibL2
vdRUBZOacDwInVvxMja9NSHA3yAA+ZPf5M8/l71pRJjBatqXRsXmWrWxrQdF5mKxO7w4Nun9XIZDwMKGKmGjGmmCIzjpfpd2XioDZ4TVxjt4WYexoYbb36+L
vl/T3JK/ggifj5WO5SESvX+Gc9BibjPw6udRbvR2HNf7JcLfPQCy/0fSeARJ3DkD4o6KGxg7cGrEHPt4jwu0DyIj+pmg962fZxx0jfm9x7WtdV0O29ZBkbz+
+xE5rfeun6/7+62OOY79nsexfZPrFXFegLlA89zA/4iYEcAPiuDtvfSzRzS+iEBt5wGg50U0QKkA2+c+lkUKziIIOI0gnJtchL0nhVAQqeH/rvNjsJd0R3s/
7/fl9wLPP88eB1VPQJB8Xt/FcyYxQKkkTKDghk0lHUqaQj43mj1Ryg+4yRL9nAlUM4rGUOWxUzunVjjY4AshUAJ+1Zz6iOjjmlv/ClM3rv3KYKlQY6kQqqUK
UmrnGEgABiNlVg3zEwC3ltr8btr/M28Dfo8sfP8lwM/h58KZMs1AcqiUY47rOEqylOO1nO9DEk2CYHV2HyS75lrUwdKqR1/RIkUGZMQQERKoqjlrAOQ8euRo
Zq0pwixwskiQ9qlglgQeFQUWyB8UUT8B0QV0yXnkY/9Z1+IYQC4JDJOANwlsDjr/YwbJK59eQOlg/I227YDroOY/Z/A75Peyrzwi49t1LQtM9+fxOA7d/iFg
Glmf2/8lva8B9dr+NyI++jW0bNPmNa3XT5SS+mQC8mizyKQAn7/X57yWQDGIFtW+/vr769+IiB8FwDgf/95qwyITP4ScgH73eO8PIw38GdC/mSyc5Gf4UUoH
ftT2N7jp50PAno6JSIwQGtB+L9WiCNK5CUuuz+7zh/wOvG/4fiDH/PhM2GcngnKKsvNYr6HqDOg4yAy6idtSYraZ82wkRYlZiKK0rwMsPRSdIEXMhEXIEViV
UsKwtyeqVKVx6nk9FdlEdVpkucgNE6Y0dcdVqdb/ItQMvrOD/rNnX6rMK6PUG3TNON4IwfGbSn2NN/VVpiSelLyRYCJRCnGHDiclg9HWewFRIHa0Nkx849y8
dRwdIvogRpeNfGLgSX3+vI6YZdiF9fCu/D/qWg3tNEWC4xpqeHW7nm8Ovc3bga8GP9zzfzpeeXjtvrpbn6fAwfdXqkKK8RHjRcYvPJMxKijP7DtQUimgyu72
FLqbw5cqybCFGNJDiPYM+qX1Z0tTRd4tUE+7gf9PNL1kH4uZpqWVAmwN0vRxWLuIuZtjDo8djZDWKJWeW2sAlREi21YDHAyVMTFcEDKKZg5ziblBDZ4839D2
2Ba/uioq8xraYJ5pfTcQk7LgkPJQfVj6wCF9UmEVDt06U2trXfC0CZ590QuqzqG03dA9UksgbWV/2lZck0TrOvpaG0/Kjts5ezALfV8bFGojy1cjtFYxYmbG
IAOulEXz3o2gj/0PrSrpDRMB3/+jdJCz4CAAPK9Ku3R3Remnjy8NbWIjhrv+EOwH8+xfbogZTReP1txleMj40fD+7cmKwRPQE8/BU2AkydzVjqmLW5rZbNqO
9JvPvp1M2QbXgKcrDnLshzylUkrIEv6elGfKzVIndmmh7kNz71Oa4iCD26CepKYTJqm/qR3k4BdlYsyfH237o1wv7z3o3Hh7XUGpqJ/ViYzAIamDxzX4JueY
+a1KBuNo6YCuwtjP+dwksuYI9AfJ7z92VOxpgsfK8EMiZ5X/Y0fbS3LPJtf79s6dOqjOgibvt/RBTwNMqYP9+1Qp3dMBc8rA/Am8bYrC3b+Qgz+igN79FFUV
oRUTp/kqwrwYWmUxpQ1aJD3K9HRuyZExDII8JUFNnriNIMlF1JmDou1o6YfHd26QoVo6YEoNsFrBrZipVNHKsCHXxYdIzVMup2ZQmRk4zw4rRhhZETgXwTtX
nxjvPYEGrynehTdPAfz3DXXX5RAWD5sY7+MA/jkFjjbEgk2A4/jv6E55ThOp6SO1p/sFmCds3OY0CKNFxKFk5yW/BBMH6xTYptKxg5xL2mxs79gyVPhvtihJ
uvyNXoLpXNN8DBBz3mwUnIkTexS88105oY825KhKH7M1NN/TECeC9F9Mf8N7t+ueSYjX9DdPhBOxw7oM5pOfqWEQQsAOItCHdnqMMgDKdrcx8CgZd7vWz0F6
hUnfsSXrnCTkobEQS8kKylOe22VczXGzw57Basx9x0v/7uWG2qwIVi4I+lopqD03HIaBswFIWwwtf93HaxKRCTX8SWMiBpkswuDzEUi2EWm6hUyWT6cJj+y+
T95nMyfm0GjpJZzBKzBpmmyZlt/XColmFDQx/QHqRGDE74VeYkmvEy8f89hx+8VT/CsmwPd2KaJ5DOKnFAT/7QiGYTHtmuPZTaKufn7vuXrA3Z/ojXB4XzsP
m7QWSqVAxnmSVnqGjReltiHoA2549O4+JC7hMXe/qxdQa2I93HTevY1JdvLyVECvn51RBs6115P+lFRPhLYXpfcqsdM0EdiAiTDD4dAs50ljH2kC5OoMclCb
+HfUX4CUln1sUHNm7V9JRSv3E4VJKxBEyZBzXoBxNud+LXqWo92lgbHd9FOTn9wEIyRHq3X1UPd7c/xTCWL4iOChWiCoDNDNbkO0ybrgaQY0WNSL6I54tJxz
7M6FPko5PQoOnY/ge/LSNo9oeTIib+eUc+LzWcsMqEU36Fs3SOfDUKW9/lGDJV6+eGE8r/XqRF/RdfwwJAUFzpPTOGSfPcGzH8SqP3OCGaxfmGA4Re7vh4V/
9PVZ+gDgJ9nM99omqHVqtDGwUoJD3yuQJ6LV1frmiZnXgo725Yywfua75h+Ww+eWQNqCFJZA3n2+meGjE5LeyOdsqgT34OeMG6boX4hXSsMUePpH0hgK/jyE
iFNMTggeueUfY+dBHvKzF6azaua9bE+I2m6qNFRfMGDbXAZcqYlcx8KdIE9L+Zxh8xyCqg0ev888RP3QKoY1CyBpUY1HhLOa+ZynPeu4fk8la1yqRmBf8if2
uN/yqWivflhv//W+1lIYLlOvL9aptqfsbX21G58aKJg0tLkARBB0BAVscI52+ls/yzHZaPthKXJsQ8xjh/l7pnL1vkw03MjHNSMtKg4zoSSGToR8bd01E316
ZKD7HNKcVXK9dLtsinM/S5HNsxZPypT6Mb4fIN+NgD4IOci/vE1oL2/rwNUXuyHSpwlopYp7aUmYvJYDAw7KVz1nx2xOq9a0Z7iZb2fJSJr0KWaibNA2vNwm
rO1ntKl+aOagDZ5ZtRveGnV7TPCj2t56N0Ppk08AbI2CBLyZhKUavLghygMXfoRWSLCyUoZHxNSCOETaF4WBxyCndgkMSQGFDBcqkK90A7j+Pw4CZezBO5lz
7b3UvFuDnxSDGbuyWWHQCP5pff4G8+vPpCY6JGkLYMtI4qC8u/fs579n70oYa1z2VN62bq9J3QuURKUIGZXczLtCsg0sYd9/1Pk7SeDBYOHjjLfFCjYsiafy
WaRr3Q3d3TgRC5b4tRdEjiY5of3IeZjT4O6C93r4qyB9twL+gEQg/+BNzl/4FD2o5nRuzmjpD87jayHOau6khfQGQrBe5N4O9CwQHKUtM8lYm9TMbvXUoSIQ
YOc3uzM7uVd4gIbfQKUNnjJGDmRRRZJMbBTRlsRegLlnI0TvqFgRPSS69/JOGQEsvoXcY3iTPjtP5UtqC9uVDO66iDQgp1U4fdpg8jwJbSmc6aoJKxWQ/vhi
IEuKqumZSOtEp5PzMJR18TMDkciDLonsS5JJ2lAH1t437bikKkYm6VX/fskJB004rLk7gxHMxvQSsfXyMc4zIydp3Y6Nl4s2R4BUvDZh8Axptbu7Z1q0bQFF
TJMOE9rdlO9nqCTPbcPh9zOipWW5qoLnj6w1Ke1Y5Pzz5xXv7wvQ9zCgL6QG/B4ZEKkqGLjYWwAZcrNWIfmuZ3SC8ERyE0Ng6KIreXCaLcDDRFznY5nRvTI6
kz1lUZF2oztif2QK3bwocwUkpZBGVtQbAemaYWqCjDlWRQNmboR5Q9jXwMFSmfC0tbIYDm1cr/g1EFKNUQt59rJF9x3QNYGFZGWITVEdOCWBrRjYKGSKoCO3
u0OB1nrwc4laGPizgrD+7sY0jGViNto31XWtswP4vaepZ2w8fDL6NzUFwF3kMBKLAdDE/e05bbQcv/BGrxcPLQ/VhpO693xBocBE5qOrkDtVYIQ+pd1dlXHX
PJOZELFSJqtwxkgKUu4NEaqcygI/CjDf44A/oWcg3+FByP/+udS8WsrEu4rkU3JvKSRAo5su54OYNqcAOBOfRpdkRknaum6nKZMCJWUAUSxEMN+fYWbhc8sV
lGT7T0YC66rEYFvbaoOD0ppMCZNR4pW7lz8pCOhlpVspyGhjk3lQStqgpF1PHDrydzpmnjughszcPeHbOcqo4yRxfB47+1T6tmdpg7W1n4WkqlSy9nn3z9SB
Uq+sT76kfRRYMaXMNkFhJjs7fPMJeKaVIXXQewA0S+pKlNkvwOpgtFx3tU/O5wRmyL23IEAifJgCCZXr6Ty2oiCDiKpBTex0YVX68PeNFQAxDGJSPN1f8BqQ
xTtjyT/3+v5255cf9RzxDgf5+iHWGIyFLLPxl7CBpC2smmaYzpunq2WrQhobqdgZ+oJRUV6/FDy5C404aHtMmV1OUbFKveplFhNjDM090tb+qzNl8wG8eO/O
Vn7pw0jSKiw6MYs2Q6GUFyU008jkugT979xOeo063t0fqbGTKBJEuqShFN9L69nOYJgkMcOeq0oPZCuP41728pxH0MhpmPvbZf0gwmTOebDiEEJQGMBE4ub/
S2VAytAd3qd+l0ys8shbZmShGkJxqk2ibegxRMn6bfhN6jVqjWmCzHMmZXlZnqh42wuS1hhI0x3qa/LvPcwbYGtdvsU6+4VB/20O8fuXumbvQwaeXYxfJAVh
rF/G2p5NqotM602d6k4O72xoC4U7d+ELq3fXijJomREQrfa1t6mr0bOpZVCSl9defRVhJLmdkyRg9Qf4REbEj5BshQGsa5adqOR4zYCUz4rhMXRQlExEDJ/v
vlIBIeDvY4+VLPRnbCxZ9HRHOmlwaT6aux3m5I9BitZ7fpKiAXlmPJcsMrl0Be3E2KZmWz98HTLjk/ZUoYqw5ByRg7P2N9WIZz8+MQASsJv1Q8CQDXfiY3C1
hcy3CO873zJmWqYoqZzshjtoPXNZaWgIUfY0hl8PVWiedOL7sIDyT0f6Xy0F8Gej9rd9wH5hv3DJNEQCZnIgjTwkQjffABX17nXOzH9MIDaApUbZkoHclQ7Z
jVPp0h8GVcDEYjZBRlw91VMmihUpcp+CqgNIVQC4V4Gs59y7YBcBLCBL9U1AkqN0v1LOa0v+EZoqGEoWQ1JE1lo7orUXhXsgqGRxHd9OH8hwtNyjYsOfGSmf
C+mixhGlR4hKIKDlXoiS+af2ZqOBr3+PHGAzoz9rQ/4/Y24Ny6oDuENwDIYXjvR9hG4WaXA3fYuYU/fh9fBK3KM8PeaWZxk+TDkMeZZiSKVQanKoeFH3Abez
znjrni834N8E4INpKvkXH8RfNBpaxP50D6lN23kJE1lQSq24h4Gb/boq0aoLuDl8OnBNLm5z/ntaZLdFDSUq3iuBJt3sdEKaDK8caEixhEq2NlcB2QZQy7kx
yKcRjDJXqcdB2k+TeXIaFiQz07miIrXhUm9wrnMr4FGsgYTnwr3L5wa+eJaGMoKxSFBEa5YzfSdYIRCekaAOkZ1ISGnb1IDDqk/4PJwQTzL3PnIpwaN7at/N
1rhGCFs931yZIJ4Zr4G3ZmTcDZDVF+9sqibE0HLJcBXmLQAUH2xtv183AXgXcP5TD+0rjwFoYi2nB9Dmil9gu4Y+ETyBy794gU1OS4Q0FSo58ZQWnZyTdulQ
cpVI8bfV5YDWREcIsNaCndLgJob8veStMzuB8rJOanYEWPRpUX05yj2VEF2BYFUA6C2SjbRtE+CY5UlpTCVRXLaQ2dJAcJzseXqRkG1EamaTlz11JT0rQmvF
3c8oc+dDAVWGavlz6cVk6dUtmrJQMuEKzFzf3kfCTlk13V5N1tOqg/qqwdQ7Tc0BVrOfZuqTD6lZDy+0sf18IHsD/U0A/nli8KsPe/7yNqcgr3UQk8WefwIt
Dcy5zXZapBLhi3lXNNZi6W2VnbRIhQJCiI1K0oPDGn2hz6w0S6UBDFgX37CmSGr8g1UE+Fhf9Vm0gofo6onekVN/QLIuppHkuywxxPAmM7qA+flIS3+H5rfz
CTDDItDdXYq6URaRA1VLeA7a+8qvaopT69YzJEUESy+0ggmYZwVaVdCc9pRTV/J2KnH1lNn+/TmkOnLoWOjfGVPb3C/0hPj/G6B6A/1NAD4VMXhvcvCniUJE
DEbFcY9o3b+bWbB3QzOw4oZGCyh4yMmTGbheN86gXZK5RrvL4Y5hQeX86LSwrmPsbVuz7XsqBdOeDzUWuvVPszTCAhg3x2l1gbZqCPs9TMLedtKkJjSYZewe
RaLk9MAYaeo957a+Hp2f4jvZdj5TYVhRagAfabI4u9SnlBnU9Abq6Ed8ZT3/CG1Kz1P0pIOk3yNOe3HBS2ugNH2T8ZtgiE+8lt6vmwD8U+Tgb5OE137hfkdd
eBKxYDgSXKNBL6DQOeDaScybK+XQ0XCDAasIHLu2kj6Vs9VIliMpmkx0YYTFQczTJJws8NLDp0GdVByEDSl6llZhArOux9ki+GxVJRqiMvi7CZXVnJ4H17bP
MDf9BnXbHugg1jFPZsSWMliK1nBOT78KVj6ofgKtpFjKBkiRwZOAHPhb390b3O/XTQA+6RcjP/kX+XVqgxvUeDX9L6onA9QagyuVBMFDR+KJwmF12Z5rHsow
K52MNsyJiYWOmg5qwFIo0nK+aj+Xv3O/hGTpPNAbSO2wG7JvbfKinSz9+jTTXPp1iWj17VbjLwN1aOZFDGShHf9UJWM8TbegTXHGHvkvkdOhJ8DvfTfwRdav
+3UTgPv1jl+0/OTH/1bn9AJQ/NcjgzY7TXJNy5CavR8Hlw6az4+JZWXIFLQCXE3Id8UD1DQnxejGEblE2TlExN64x5rwtPlXgFVVnA3kvX31VmaQva8/BnMm
uIf/zyP4JprDFQ385Wf6BvT7dROA+/VpI/XPvDi9jlDgSfll7xg3H+9zzKFSrQWw3Bo2zL2eadMfO/J5m1knDN4fOsPmv3vDGh4Ssas76HICch5Pbx96n/1+
XZ5dz381B34D+f26CcD9+tQLR36hc33ra/GCSjH5ANC73I0GzZei3CegPJnQMIXTmLZ1A/QN4PfrJgD36164vgyZ+AiLeH7y47+f/ft1v24CcL/u1x9fUPO+
Xvczdb/u100A7tf9uoHgM0Xm9724X/frfr3q9T9j6IiL1P7pHwAAAABJRU5ErkJggg==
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
AIY9T+iTrn0/dCERJ8zfX9AgeQehQhFf/9k=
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
            Image = smokeTex, ImageColor3 = Color3.fromRGB(122, 122, 138), ImageTransparency = plan[4],
            Rotation = sky:NextNumber(0, 360), ZIndex = 1,
        })
        table.insert(smokes, {object = s, base = s.Rotation, spin = sky:NextNumber(-1.5, 1.5),
            alpha = plan[4], phase = sky:NextNumber(0, 6.3)})
    else
        for _ = 1, 5 do
            softGlow(midLayer, plan[1] + sky:NextNumber(-0.4, 0.4) * plan[3],
                plan[2] + sky:NextNumber(-0.3, 0.3) * plan[3],
                sky:NextNumber(120, 240), Color3.fromRGB(104, 104, 116), 0.075, 5, 1)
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
    local under = segment(nearLayer, a.x, a.y, b.x, b.y, 3, T.ember, 1, 1)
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
    local pd = dot(p, 0, 0, 4, T.hot, 1, 4)
    local pg = softGlow(p, 0, 0, 34, T.ember, 0.55, 6, 3)
    glowTo(pg, 0)
    pulses[i] = {object = p, core = pd, glow = pg, offset = (i - 1) * 0.5}
end

local function buildCard(entry)
    local w, h = entry.featured and 212 or 150, entry.featured and 120 or 84
    local holder = mover(nearLayer, 5)
    holder.Position = UDim2.fromOffset(entry.x, entry.y)
    local scale = make("UIScale", holder, {Scale = 1})
    local halo = softGlow(holder, 0, 10, w * 1.9, entry.featured and T.ember or T.bright,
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
    local edge = ring(pic, entry.featured and T.ember or T.edge, edgeBase)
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
    local outerGlow = softGlow(disc, 0, 0, 640, T.ember, 0.28, 14, 1)
    local innerGlow = softGlow(disc, 0, 0, 290, Color3.fromRGB(255, 190, 120), 0.46, 10, 1)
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
    local wide = flare(940, 46, T.ember, 0.4, 3)
    local hot = flare(620, 12, T.hot, 0.05, 4)
    local beam = softGlow(disc, -37.8, 4, 64, T.hot, 0.55, 7, 4)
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
    local outerGlow = softGlow(disc, 0, 0, 480, T.ember, 0.26, 14, 1)
    local innerGlow = softGlow(disc, 0, 0, 220, Color3.fromRGB(255, 198, 132), 0.42, 10, 1)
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
    local photon = {T.hot, T.hot, Color3.fromRGB(255, 206, 150), T.ember, T.ember,
        T.ember, T.emberD, T.emberD, T.emberD}
    for i = 0, 8 do
        local rx = 44 + i * 5.4
        ellipse(rx, rx * 0.94, i < 2 and 2 or 1, photon[i + 1], 0.04 + i * 0.095, 2, 40, false)
    end
    local flat = {{120, 13, 0.32}, {152, 16, 0.52}, {192, 20, 0.7}}
    for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.ember, f[3], 2, 44, false) end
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
    local wide = streak(780, 26, T.ember, 0.55, 3, {{0, 1}, {0.3, 0.8}, {0.5, 0.45}, {0.7, 0.8}, {1, 1}})
    dot(disc, 0, 0, 80, T.void, 0, 4)
    for _, f in ipairs(flat) do ellipse(f[1], f[2], 1, T.ember, f[3], 5, 44, true) end
    ellipse(41, 40, 1, T.hot, 0.3, 5, 40, false)
    local hot = streak(420, 2, T.bright, 0, 6, {{0, 1}, {0.3, 0.5}, {0.44, 0}, {0.56, 0.25}, {0.76, 0.75}, {1, 1}})
    local beam = softGlow(disc, -36, 0, 52, T.hot, 0.75, 7, 6)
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
    local e = dot(disc, 0, 0, sky:NextNumber() < 0.2 and 2 or 1, T.hot, 0.4, 5)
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
local statState = statBlock(1, "STATUS")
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
    glide(panel, 0.35, {Position = UDim2.fromOffset(panelX + 30, panelY), BackgroundTransparency = 1})
    glide(panelRing, 0.35, {Transparency = 1})
    glide(preview, 0.35, {GroupTransparency = 1})
    glide(plateLeft, 0.25, {TextTransparency = 1})
    glide(plateRight, 0.25, {TextTransparency = 1})
    for _, b in ipairs(brackets) do
        glide(b.a, 0.25, {BackgroundTransparency = 1})
        glide(b.b, 0.25, {BackgroundTransparency = 1})
    end
    for _, pack in ipairs(clusters) do
        cardShow(pack, 1, 0.5)
        glide(pack.title, 0.3, {TextColor3 = T.text})
        glide(pack.edge, 0.3, {Color = pack.entry.featured and T.ember or T.edge})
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
    run.BackgroundColor3 = live and T.ember or T.raised
    run.BackgroundTransparency = live and 0 or 0.3
    runText.TextColor3 = live and Color3.fromRGB(30, 18, 6) or T.faint
    runSheen.Visible = live
    runGlow.Visible = live
    previewLive.Visible = live
    previewNone.Visible = not live
    plateLeft.Text = spaced("PLATE 0" .. index) .. "    " .. string.lower(entry.name)
    plateRight.Text = live and "880 × 470" or "no signal"

    -- fly the card onto the plate; it opens up into it, everything else steps back
    spaceTo(1.2, entry.x, entry.y, PLATE_X, PLATE_Y, 0.9)
    for i, other in ipairs(clusters) do
        if i == index then
            task.delay(0.45, function() if selected == index then cardShow(other, 0, 0.35) end end)
            glide(other.title, 0.3, {TextColor3 = T.ember})
            glide(other.edge, 0.3, {Color = T.ember, Transparency = 0})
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
    panel.Position = UDim2.fromOffset(panelX + 30, panelY)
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
    task.delay(0.5, function()
        if selected ~= index then return end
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
        glide(pack.title, 0.2, {TextColor3 = T.ember})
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
    if worldBlur then glide(worldBlur, 0.6, {Size = 0}) end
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
sheetScale.Scale = 0.96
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

glide(veil, 0.6, {BackgroundTransparency = 0.35})
if worldBlur then glide(worldBlur, 0.9, {Size = 22}) end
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
