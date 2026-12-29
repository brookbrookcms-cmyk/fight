-- weave.lua | Roblox client | Luau | continuous recorder v2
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
local record = button("Mark event", 184, 279, 162)
local copy = button("Copy trace", 14, 317, 160)
local hide = button("Hide", 184, 317, 162)
local status = label("Recording continuously · last 15 seconds.", 14, 354, 332, 52)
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
local enabled, alive = false, true
local sessionStart = os.clock()
local CAPACITY, WINDOW = 6000, 15
local buffer, writeIndex, count = {}, 0, 0
local sampleClock = 0
local incidents, pendingCapture, lastCapture = {}, false, -math.huge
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
    if not alive then return end
    writeIndex = writeIndex % CAPACITY + 1
    buffer[writeIndex] = {t = os.clock() - sessionStart, kind = kind, data = data}
    count = math.min(count + 1, CAPACITY)
end
local function collect(seconds)
    local now = os.clock() - sessionStart
    local result = {}
    for i = 1, count do
        local index = (writeIndex - count + i - 1) % CAPACITY + 1
        local e = buffer[index]
        if e and e.t >= now - seconds and e.t <= now then
            table.insert(result, {t = math.round((e.t - now + seconds) * 1000) / 1000,
                kind = e.kind, data = e.data})
        end
    end
    return {version = 2, window = seconds, events = result}
end
local function capture(reason)
    log("marker", {reason = reason})
    if pendingCapture or os.clock() - lastCapture < 0.8 then return end
    pendingCapture = true
    lastCapture = os.clock()
    status.Text = "Capturing incident · 3s before / 2s after."
    task.delay(2, function()
        if not alive then return end
        local snapshot = collect(5)
        snapshot.reason = reason
        table.insert(incidents, snapshot)
        if #incidents > 4 then table.remove(incidents, 1) end
        pendingCapture = false
        status.Text = "Incident saved locally. Copy trace to export."
    end)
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
local function chooseDirection(mine, attacker)
    local right = mine.CFrame.RightVector
    local back = -mine.CFrame.LookVector
    local vectors = {-right, right, back}
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {me.Character}
    local best, bestScore
    for step = 1, 3 do
        local i = (direction + step - 1) % 3 + 1
        local v = vectors[i]
        local flat = Vector3.new(v.X, 0, v.Z)
        if flat.Magnitude > 0.01 then
            flat = flat.Unit
            local obstruction = workspace:Raycast(mine.Position, flat * 5, params)
            if not obstruction then
                local delta = mine.Position - attacker.Position
                local away = Vector3.new(delta.X, 0, delta.Z)
                local score = away.Magnitude > 0.01 and flat:Dot(away.Unit) or 0
                if not bestScore or score > bestScore + 0.001 then best, bestScore = i, score end
            end
        end
    end
    return best
end
local function dodge(attacker)
    if not enabled or #held > 0 or UIS:GetFocusedTextBox() or os.clock() - lastDodge < cooldown then return end
    local h, mine = characterInfo(me)
    if not h or not mine or h.Health <= 0 or h.Sit or not attacker.Parent then return end
    local choice = chooseDirection(mine, attacker)
    if not choice then
        log("dodgeSkipped", {reason = "blocked directions"})
        return
    end
    direction = choice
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
    log("dodgeAttempt", {direction = ({"left", "right", "back"})[direction]})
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
        if p == me then
            local lastHealth = h.Health
            local healthConn = h.HealthChanged:Connect(function(value)
                local delta = value - lastHealth
                if delta < -0.1 then
                    log("damage", {before = lastHealth, after = value, amount = -delta})
                    capture("damage")
                end
                lastHealth = value
            end)
            table.insert(bonds, healthConn)
        end
        local conn = animator.AnimationPlayed:Connect(function(track)
            local id = animId(track.Animation and track.Animation.AnimationId)
            local _, root = characterInfo(p)
            local _, mine = characterInfo(me)
            if p == me or (root and mine and (root.Position - mine.Position).Magnitude <= 24) then
                log("animation", {actor = actorId(p), id = id or "", speed = track.Speed,
                    length = track.Length, position = root and vec(root.Position) or nil,
                    look = root and vec(root.CFrame.LookVector) or nil,
                    distance = root and mine and math.round((root.Position - mine.Position).Magnitude * 100) / 100 or nil})
            end
            if not enabled or p == me or not id or not threatIds[id] then return end
            local _, mine = characterInfo(me)
            if not mine or not root then return end
            local delta = mine.Position - root.Position
            if delta.Magnitude > distance or delta.Magnitude < 0.01 then return end
            if root.CFrame.LookVector:Dot(delta.Unit) < 0 then return end
            log("threat", {actor = actorId(p), id = id, distance = delta.Magnitude})
            dodge(root)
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
    sampleClock = sampleClock + dt
    if sampleClock < 0.05 then return end
    sampleClock = 0
    local h, mine = characterInfo(me)
    if not h or not mine then return end
    log("sample", {actor = "self", pos = vec(mine.Position), look = vec(mine.CFrame.LookVector),
        velocity = vec(mine.AssemblyLinearVelocity), move = vec(h.MoveDirection),
        state = h:GetState().Name, health = h.Health})
    local nearby = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= me then
            local otherH, root = characterInfo(p)
            if otherH and root then
                local delta = root.Position - mine.Position
                local d = delta.Magnitude
                if d <= 24 then table.insert(nearby, {p = p, h = otherH, root = root, d = d}) end
            end
        end
    end
    table.sort(nearby, function(a, b) return a.d < b.d end)
    for i = 1, math.min(6, #nearby) do
        local n = nearby[i]
        local delta = mine.Position - n.root.Position
        local facing = delta.Magnitude > 0.01 and n.root.CFrame.LookVector:Dot(delta.Unit) or 0
        local relative = n.root.AssemblyLinearVelocity - mine.AssemblyLinearVelocity
        local closing = delta.Magnitude > 0.01 and relative:Dot(delta.Unit) or 0
        log("nearby", {actor = actorId(n.p), pos = vec(n.root.Position),
            look = vec(n.root.CFrame.LookVector), velocity = vec(n.root.AssemblyLinearVelocity),
            distance = math.round(n.d * 100) / 100, facing = math.round(facing * 100) / 100,
            closing = math.round(closing * 100) / 100, state = n.h:GetState().Name})
    end
end)
on(enable.Activated, function()
    if enabled then stopWeave() status.Text = "Weave disabled." return end
    local ok, message = configure()
    if not ok then status.Text = message return end
    enabled = true
    enable.Text = "Disable weave"
    status.Text = "Listening for configured animations."
end)
on(record.Activated, function()
    capture("manual")
end)
on(copy.Activated, function()
    if pendingCapture then status.Text = "Wait for the incident capture." return end
    local snapshot = incidents[#incidents] or collect(10)
    if #snapshot.events == 0 then status.Text = "No events recorded yet." return end
    local data = Http:JSONEncode(snapshot)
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
    alive = false
    stopWeave()
    if cameraBond then cameraBond:Disconnect() end
    for _, c in ipairs(bonds) do c:Disconnect() end
end)
