-- weave.lua | Roblox client | Luau
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Http = game:GetService("HttpService")
local vimOk, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
if not vimOk then VIM = nil end
local me = Players.LocalPlayer
local pg = me:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("HazelWeaveLab")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "HazelWeaveLab"
gui.ResetOnSpawn = false
gui.DisplayOrder = 70
gui.Parent = pg
local function make(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local dark = Color3.fromRGB(12, 18, 40)
local raised = Color3.fromRGB(25, 37, 69)
local blue = Color3.fromRGB(122, 162, 255)
local white = Color3.fromRGB(232, 237, 252)
local function round(o, r) make("UICorner", o, {CornerRadius = UDim.new(0, r)}) end
local panel = make("Frame", gui, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(360, 418), BackgroundColor3 = dark, BorderSizePixel = 0
})
round(panel, 12)
make("UIStroke", panel, {Color = blue, Transparency = 0.5})
local scale = make("UIScale", panel, {Scale = 1})
local function fit()
    local cam = workspace.CurrentCamera
    if cam then
        local v = cam.ViewportSize
        scale.Scale = math.max(0.3, math.min(1, (v.X - 16) / 360, (v.Y - 16) / 418))
    end
end
local function label(s, x, y, w, h)
    return make("TextLabel", panel, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, Text = s, TextColor3 = white,
        Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left
    })
end
local function field(placeholder, y)
    local b = make("TextBox", panel, {
        Position = UDim2.fromOffset(14, y), Size = UDim2.fromOffset(332, 29),
        BackgroundColor3 = raised, BorderSizePixel = 0, Text = "",
        PlaceholderText = placeholder, TextColor3 = white, PlaceholderColor3 = Color3.fromRGB(145, 160, 195),
        Font = Enum.Font.Code, TextSize = 12, ClearTextOnFocus = false
    })
    round(b, 5)
    return b
end
local function button(s, x, y, w)
    local b = make("TextButton", panel, {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 32),
        BackgroundColor3 = raised, BorderSizePixel = 0, Text = s, TextColor3 = white,
        Font = Enum.Font.GothamMedium, TextSize = 12
    })
    round(b, 6)
    return b
end
label("Hazel · Weave lab", 14, 8, 260, 26).TextSize = 17
local close = button("×", 314, 8, 32)
label("Attack animation IDs (comma separated)", 14, 39, 332, 20)
local ids = field("Animation IDs from recording", 60)
label("Dodge key chords (e.g. A,Q if verified)", 14, 94, 332, 20)
local left = field("Left keys", 116)
local right = field("Right keys", 150)
local back = field("Back keys", 184)
label("Radius (studs) / cooldown (seconds)", 14, 218, 332, 20)
local radius = field("8 / 0.70", 239)
radius.Text = "8 / 0.70"
local enable = button("Enable weave", 14, 279, 160)
local record = button("Record 30s", 184, 279, 162)
local copy = button("Copy trace", 14, 317, 160)
local hide = button("Hide", 184, 317, 162)
local status = label("Record manual dodges and attacks first.", 14, 354, 332, 52)
status.TextWrapped = true
status.TextYAlignment = Enum.TextYAlignment.Top
local reopen = make("TextButton", gui, {
    Position = UDim2.new(0, 12, 0.5, -18), Size = UDim2.fromOffset(42, 36),
    BackgroundColor3 = dark, TextColor3 = blue, Text = "✦", TextSize = 20, Visible = false
})
round(reopen, 8)
local bonds = {}
local function on(sig, fn)
    local c = sig:Connect(fn)
    table.insert(bonds, c)
    return c
end
local enabled, recording, alive = false, false, true
local trace, started, sampleClock, stopped = {}, 0, 0, 0
local actors, nextActor = {}, 0
local function actorId(p)
    if p == me then return "self" end
    if not actors[p] then nextActor = nextActor + 1 actors[p] = "p" .. nextActor end
    return actors[p]
end
local function vec(v)
    return {math.round(v.X * 100) / 100, math.round(v.Y * 100) / 100, math.round(v.Z * 100) / 100}
end
local function log(kind, data)
    if not recording or #trace >= 2000 then return end
    table.insert(trace, {t = math.round((os.clock() - started) * 1000) / 1000, kind = kind, data = data})
end
local function characterInfo(p)
    local c = p.Character
    if not c then return nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    local root = c:FindFirstChild("HumanoidRootPart")
    if not h or not root then return nil end
    return h, root
end
local function animId(s)
    return tostring(s or ""):match("(%d+)$")
end
local threatIds, chords = {}, {}
local distance, cooldown, lastDodge = 8, 0.7, -math.huge
local keyNames = {}
for _, k in ipairs(Enum.KeyCode:GetEnumItems()) do keyNames[string.upper(k.Name)] = k end
local vk = {}
for n = 65, 90 do vk[string.char(n)] = n end
for n = 48, 57 do vk[string.char(n)] = n end
vk.SPACE = 32
vk.LEFTSHIFT = 160
vk.RIGHTSHIFT = 161
vk.LEFTCONTROL = 162
vk.RIGHTCONTROL = 163
vk.TAB = 9
local held = {}
local function send(key, down)
    local code = vk[string.upper(key.Name)]
    if type(keypress) == "function" and type(keyrelease) == "function" and code then
        if down then keypress(code) else keyrelease(code) end
    else
        assert(VIM, "VirtualInputManager unavailable")
        VIM:SendKeyEvent(down, key, false, game)
    end
end
local function release()
    for i = #held, 1, -1 do pcall(send, held[i], false) end
    table.clear(held)
end
local function stopWeave()
    enabled = false
    release()
    enable.Text = "Enable weave"
end
local function parseChord(s)
    local out, seen = {}, {}
    for name in string.gmatch(string.upper(s), "[^,%s+]+") do
        local k = keyNames[name]
        if not k or k == Enum.KeyCode.Unknown or seen[k] then return nil end
        seen[k] = true
        table.insert(out, k)
    end
    if #out == 0 or #out > 4 then return nil end
    return out
end
local function configure()
    local set = {}
    for id in string.gmatch(ids.Text, "%d+") do set[id] = true end
    if not next(set) then return false, "Enter verified attack animation IDs." end
    local l, r, b = parseChord(left.Text), parseChord(right.Text), parseChord(back.Text)
    if not l or not r or not b then return false, "Enter valid keys for all three dodges." end
    local d, cd = radius.Text:match("^%s*([%d%.]+)%s*/%s*([%d%.]+)%s*$")
    d, cd = tonumber(d), tonumber(cd)
    if not d or not cd or d < 1 or d > 40 or cd < 0.7 or cd > 10 then
        return false, "Use radius 1–40 and cooldown ≥ 0.70s."
    end
    threatIds, chords, distance, cooldown = set, {l, r, b}, d, cd
    return true
end
local direction = 0
local function dodge()
    if not enabled or #held > 0 or UIS:GetFocusedTextBox() or os.clock() - lastDodge < cooldown then return end
    local h = characterInfo(me)
    if not h or h.Health <= 0 or h.Sit then return end
    direction = direction % 3 + 1
    local chord = chords[direction]
    if not chord then return end
    lastDodge = os.clock()
    local ok, err = pcall(function()
        for _, key in ipairs(chord) do
            if not UIS:IsKeyDown(key) then
                send(key, true)
                table.insert(held, key)
            end
        end
    end)
    if not ok then
        stopWeave()
        status.Text = "Input API unavailable: " .. tostring(err):sub(1, 90)
        return
    end
    status.Text = "Dodge attempted · " .. ({"left", "right", "back"})[direction]
    task.delay(0.09, release)
end

local watched = {}
local function watchCharacter(p, c)
    local function attach()
        local h = c:WaitForChild("Humanoid", 10)
        if not h or not alive then return end
        local animator = h:WaitForChild("Animator", 10)
        if not animator or not alive or p.Character ~= c then return end
        if watched[p] then watched[p]:Disconnect() end
        local conn = animator.AnimationPlayed:Connect(function(track)
            local id = animId(track.Animation and track.Animation.AnimationId)
            local _, root = characterInfo(p)
            log("animation", {actor = actorId(p), id = id or "", speed = track.Speed,
                length = track.Length, position = root and vec(root.Position) or nil})
            if not enabled or p == me or not id or not threatIds[id] then return end
            local _, mine = characterInfo(me)
            if not mine or not root then return end
            local delta = mine.Position - root.Position
            if delta.Magnitude > distance or delta.Magnitude < 0.01 then return end
            if root.CFrame.LookVector:Dot(delta.Unit) < 0 then return end
            dodge()
        end)
        watched[p] = conn
        table.insert(bonds, conn)
    end
    task.spawn(attach)
end
local function watchPlayer(p)
    actorId(p)
    on(p.CharacterAdded, function(c) watchCharacter(p, c) end)
    if p.Character then watchCharacter(p, p.Character) end
end
for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
on(Players.PlayerAdded, watchPlayer)
on(Players.PlayerRemoving, function(p)
    if watched[p] then watched[p]:Disconnect() watched[p] = nil end
    actors[p] = nil
end)
on(UIS.InputBegan, function(input, processed)
    if UIS:GetFocusedTextBox() then return end
    if input.UserInputType == Enum.UserInputType.Keyboard then
        log("keyDown", {key = input.KeyCode.Name, processed = processed})
    elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        log("pointerDown", {type = input.UserInputType.Name, x = input.Position.X, y = input.Position.Y, processed = processed})
    end
end)
on(UIS.InputEnded, function(input, processed)
    if UIS:GetFocusedTextBox() then return end
    if input.UserInputType == Enum.UserInputType.Keyboard then
        log("keyUp", {key = input.KeyCode.Name, processed = processed})
    elseif input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        log("pointerUp", {type = input.UserInputType.Name, x = input.Position.X, y = input.Position.Y, processed = processed})
    end
end)
on(Run.Heartbeat, function(dt)
    if not recording then return end
    if os.clock() - started >= 30 or #trace >= 2000 then
        recording = false
        stopped = os.clock()
        record.Text = "Record 30s"
        status.Text = "Trace ready. Press Copy trace."
        return
    end
    sampleClock = sampleClock + dt
    if sampleClock < 0.1 then return end
    sampleClock = 0
    local _, mine = characterInfo(me)
    for _, p in ipairs(Players:GetPlayers()) do
        local h, root = characterInfo(p)
        if h and root and (p == me or (mine and (root.Position - mine.Position).Magnitude <= 40)) then
            log("sample", {actor = actorId(p), pos = vec(root.Position), look = vec(root.CFrame.LookVector),
                velocity = vec(root.AssemblyLinearVelocity), move = vec(h.MoveDirection), state = h:GetState().Name, health = h.Health})
        end
    end
end)
on(enable.Activated, function()
    if enabled then stopWeave() status.Text = "Weave disabled." return end
    if recording then status.Text = "Stop recording first." return end
    local ok, message = configure()
    if not ok then status.Text = message return end
    enabled = true
    enable.Text = "Disable weave"
    status.Text = "Listening for configured animations."
end)
on(record.Activated, function()
    if recording then
        recording = false
        stopped = os.clock()
        record.Text = "Record 30s"
        status.Text = "Trace ready. Press Copy trace."
        return
    end
    stopWeave()
    trace, actors, nextActor = {}, {}, 0
    started, sampleClock, recording, stopped = os.clock(), 0, true, 0
    record.Text = "Stop recording"
    status.Text = "Recording. Perform each dodge, then observe attacks."
end)
on(copy.Activated, function()
    if recording then status.Text = "Stop recording first." return end
    if #trace == 0 then status.Text = "No trace yet." return end
    local data = Http:JSONEncode({version = 1, duration = math.round(((stopped > 0 and stopped or os.clock()) - started) * 1000) / 1000, events = trace})
    if type(setclipboard) == "function" and pcall(setclipboard, data) then
        status.Text = "Trace copied."
        return
    end
    local overlay = make("TextBox", gui, {
        AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(0.85, 0, 0.7, 0), BackgroundColor3 = dark, TextColor3 = white,
        Text = data, TextSize = 12, Font = Enum.Font.Code, MultiLine = true,
        ClearTextOnFocus = false, TextWrapped = true, ZIndex = 10
    })
    overlay:CaptureFocus()
    overlay:ReleaseFocus(false)
    status.Text = "Select and copy the trace. Close this window to dismiss it."
    local dismiss = make("TextButton", overlay, {
        Position = UDim2.new(1, -70, 0, 0), Size = UDim2.fromOffset(70, 28),
        Text = "Close", BackgroundColor3 = raised, TextColor3 = white, ZIndex = 11
    })
    dismiss.Activated:Connect(function() overlay:Destroy() end)
end)
on(hide.Activated, function() panel.Visible = false reopen.Visible = true end)
on(reopen.Activated, function() panel.Visible = true reopen.Visible = false end)
on(close.Activated, function() gui:Destroy() end)
local cameraBond
local function watchCamera()
    if cameraBond then cameraBond:Disconnect() end
    if workspace.CurrentCamera then cameraBond = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
    fit()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"), watchCamera)
watchCamera()
on(gui.Destroying, function()
    alive, recording = false, false
    stopWeave()
    if cameraBond then cameraBond:Disconnect() end
    for _, c in ipairs(bonds) do c:Disconnect() end
end)
