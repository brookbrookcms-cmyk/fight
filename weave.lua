-- weave.lua | Roblox client | Luau | automatic weave and continuous recorder
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local Http = game:GetService("HttpService")
local CAS = game:GetService("ContextActionService")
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
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local dark = Color3.fromRGB(12,18,40)
local raised = Color3.fromRGB(25,37,69)
local white = Color3.fromRGB(232,237,252)
local blue = Color3.fromRGB(122,162,255)
local panel = make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
    Size=UDim2.fromOffset(340,220),BackgroundColor3=dark,BorderSizePixel=0})
make("UICorner",panel,{CornerRadius=UDim.new(0,12)})
make("UIStroke",panel,{Color=blue,Transparency=.5})
local scale = make("UIScale",panel,{Scale=1})
local function fit()
    local cam=workspace.CurrentCamera
    if cam then
        local v=cam.ViewportSize
        scale.Scale=math.max(.3,math.min(1,(v.X-12)/340,(v.Y-12)/220))
    end
end
local function label(t,x,y,w,h)
    return make("TextLabel",panel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
        BackgroundTransparency=1,Text=t,TextColor3=white,Font=Enum.Font.Gotham,
        TextSize=12,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left})
end
local function button(t,x,y,w)
    local b=make("TextButton",panel,{Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,30),
        BackgroundColor3=raised,TextColor3=white,Text=t,Font=Enum.Font.GothamMedium,TextSize=12})
    make("UICorner",b,{CornerRadius=UDim.new(0,6)})
    return b
end
label("Hazel · Weave",12,6,240,30).TextSize=17
local close=button("×",300,6,28)
local toggle=button("Disable",12,44,150)
local mark=button("Mark event",174,44,154)
local copy=button("Copy trace",12,80,150)
local hide=button("Hide",174,80,154)
local status=label("Starting…",12,120,316,88)
status.TextYAlignment=Enum.TextYAlignment.Top
local reopen=make("TextButton",gui,{Position=UDim2.new(0,12,.5,-18),Size=UDim2.fromOffset(42,36),
    BackgroundColor3=dark,TextColor3=blue,Text="✦",Visible=false,TextSize=20})
local bonds={}
local alive,enabled=true,false
local function on(signal,fn)
    local c=signal:Connect(fn)
    table.insert(bonds,c)
    return c
end
local start=os.clock()
local capacity=30000
local ring,idx,count={},0,0
local function log(kind,data)
    if not alive then return end
    idx=idx%capacity+1
    ring[idx]={t=os.clock()-start,kind=kind,data=data}
    count=math.min(count+1,capacity)
end
local function collect(seconds)
    local now=os.clock()-start
    local events={}
    for i=1,count do
        local e=ring[(idx-count+i-1)%capacity+1]
        if e and e.t>=now-seconds then
            table.insert(events,{t=math.round((e.t-now+seconds)*1000)/1000,kind=e.kind,data=e.data})
        end
    end
    return {version=3,window=seconds,events=events}
end
local incidents={}
local pending=false
local lastCapture=-math.huge
local function capture(reason)
    log("marker",{reason=reason})
    if pending or os.clock()-lastCapture<.8 then return end
    pending=true
    lastCapture=os.clock()
    task.delay(2,function()
        if not alive then return end
        local snap=collect(5)
        snap.reason=reason
        table.insert(incidents,snap)
        if #incidents>4 then table.remove(incidents,1) end
        pending=false
    end)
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
local virtual, touches = nil, {}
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
            if n:find("dodge",1,true) or n:find("evade",1,true) then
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
    if virtual then
        for id,pos in pairs(touches) do
            pcall(function() virtual:SendTouch(id,Enum.UserInputState.End,pos) end)
            touches[id]=nil
        end
    end
end
local function getVirtual()
    if virtual then return virtual end
    local ok,result=pcall(function()
        local v=UIS:CreateVirtualInput()
        assert(v,"Virtual input unavailable")
        v.ScreenInsets=Enum.ScreenInsets.None
        return v
    end)
    if ok then virtual=result end
    return virtual
end
local function touchBegin(id,pos)
    assert(virtual,"Virtual touch unavailable")
    virtual:SendTouch(id,Enum.UserInputState.Begin,pos)
    touches[id]=pos
end
local function touchMove(id,pos)
    assert(touches[id],"Touch was released")
    virtual:SendTouch(id,Enum.UserInputState.Change,pos)
    touches[id]=pos
end
local function visibleInGui(obj)
    local cur=obj
    while cur and cur~=pg do
        if cur:IsA("GuiObject") and not cur.Visible then return false end
        if cur:IsA("ScreenGui") and not cur.Enabled then return false end
        cur=cur.Parent
    end
    return cur==pg
end
local function screenCenter(obj)
    local pos=obj.AbsolutePosition+obj.AbsoluteSize*.5
    local screen=obj:FindFirstAncestorWhichIsA("ScreenGui")
    if screen and not screen.IgnoreGuiInset then
        local ok,inset=pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
        if ok then pos=pos+inset end
    end
    return pos
end
local function findTouchControls(direction)
    local generic,directional,stick=nil,nil,nil
    for _,obj in ipairs(pg:GetDescendants()) do
        if not obj:IsDescendantOf(gui) and obj:IsA("GuiObject") and visibleInGui(obj)
            and obj.AbsoluteSize.X>8 and obj.AbsoluteSize.Y>8 then
            local name=string.lower(obj.Name):gsub("[^%a]","")
            if name=="thumbstickframe" then stick=obj end
            if obj:IsA("GuiButton") and obj.Interactable then
                local text=obj:IsA("TextButton") and string.lower(obj.Text):gsub("[^%a]","") or ""
                local function dodgeName(n)
                    return n:find("dodge",1,true) or n:find("evade",1,true)
                end
                if dodgeName(name) or dodgeName(text) then
                    if name:find(direction,1,true) or text:find(direction,1,true) then
                        directional=obj
                    elseif not (name:find("left",1,true) or name:find("right",1,true)
                        or name:find("back",1,true) or text:find("left",1,true)
                        or text:find("right",1,true) or text:find("back",1,true)) then
                        generic=obj
                    end
                end
            end
        end
    end
    return directional,generic,stick
end
local function mobileInput(choice,humanoid)
    assert(getVirtual(),"Virtual touch unavailable on this client")
    local directional,generic,stick=findTouchControls(choice.name)
    local button=directional or generic
    assert(button,"No visible dodge button found")
    local buttonPos=screenCenter(button)
    local mode=directional and "directional button" or "game default"
    if not directional then
        local move=flat(humanoid.MoveDirection)
        if move.Magnitude>.1 and move.Unit:Dot(choice.v)>.7 then
            mode="current movement"
        elseif stick then
            local center=screenCenter(stick)
            local size=stick.AbsoluteSize
            local radius=math.min(size.X,size.Y)*.28
            local occupied=false
            for _,input in ipairs(UIS:GetTouches()) do
                local p=Vector2.new(input.Position.X,input.Position.Y)
                if math.abs(p.X-center.X)<=size.X*.5 and math.abs(p.Y-center.Y)<=size.Y*.5 then
                    occupied=true
                end
            end
            if not occupied and radius>=8 then
                local offset=choice.name=="left" and Vector2.new(-radius,0)
                    or choice.name=="right" and Vector2.new(radius,0) or Vector2.new(0,radius)
                touchBegin(901,center)
                task.wait()
                if not enabled or not alive then return end
                touchMove(901,center+offset)
                task.wait()
                mode="virtual stick"
            end
        end
    end
    if not enabled or not alive then return end
    touchBegin(902,buttonPos)
    task.wait(.09)
    log("touchDodgeAttempt",{direction=choice.name,mode=mode})
    status.Text="Touch dodge sent · "..mode
end
local lastDodge,lastChoice=-math.huge,nil
local function choose(mine,attacker)
    local cam=workspace.CurrentCamera
    if not cam then return nil end
    local f,r=flat(cam.CFrame.LookVector),flat(cam.CFrame.RightVector)
    if f.Magnitude<.01 or r.Magnitude<.01 then return nil end
    f,r=f.Unit,r.Unit
    local options={
        {name="left",key=Enum.KeyCode.A,op=Enum.KeyCode.D,v=-r},
        {name="right",key=Enum.KeyCode.D,op=Enum.KeyCode.A,v=r},
        {name="back",key=Enum.KeyCode.S,op=Enum.KeyCode.W,v=-f}
    }
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={me.Character}
    local origin=mine.Position
    local away=flat(origin-attacker.Position)
    local best,score=nil,-math.huge
    for _,o in ipairs(options) do
        if UIS.TouchEnabled or (o.key~=key and not UIS:IsKeyDown(o.op)) then
            local wall=workspace:Raycast(origin,o.v*4.5,params)
            local head=workspace:Raycast(origin+Vector3.new(0,1.5,0),o.v*4.5,params)
            local dest=origin+o.v*4
            local ground=workspace:Raycast(dest+Vector3.new(0,2,0),Vector3.new(0,-5.5,0),params)
            if not wall and not head and ground then
                local value=(away+o.v*4).Magnitude-away.Magnitude
                value=value+math.abs(o.v:Dot(flat(attacker.CFrame.RightVector)))*.7
                if o.name==lastChoice then value=value-.15 end
                for _,p in ipairs(Players:GetPlayers()) do
                    if p~=me then
                        local _,root=info(p)
                        if root then
                            local gap=flat(root.Position-dest).Magnitude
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
local function dodge(attacker)
    if not UIS.TouchEnabled and not UIS.KeyboardEnabled then return false end
    if not enabled or busy or UIS:GetFocusedTextBox() or os.clock()-lastDodge<.7 then return end
    local h,mine=info(me)
    if not h or h.Health<=0 or h.Sit or not attacker.Parent then return end
    local choice=choose(mine,attacker)
    if not choice then log("dodgeSkipped",{reason="No clear supported path"}) return end
    busy=true
    lastDodge,lastChoice=os.clock(),choice.name
    task.spawn(function()
        local ok,err=pcall(function()
            if not alive or not enabled then return end
            if UIS.TouchEnabled then
                mobileInput(choice,h)
                return
            end
            for _,k in ipairs({choice.key,key}) do
                if not UIS:IsKeyDown(k) then
                    send(k,true)
                    table.insert(held,k)
                end
            end
            log("dodgeAttempt",{direction=choice.name,key=key.Name,binding=source})
            status.Text="Input sent · "..choice.name.." · "..source
            task.wait(.09)
        end)
        release()
        busy=false
        if not ok and alive then
            enabled=false
            toggle.Text="Enable"
            status.Text="Input failed · "..tostring(err):sub(1,100)
        end
    end)
    return true
end
local recent,learned,locomotion={},{},{}
local watched,cues={},{}
local function clear(p)
    cues[p]=nil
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
        if not animator or not alive or p.Character~=c then return end
        clear(p)
        local cons={}
        watched[p]=cons
        if p==me then
            local prev=h.Health
            table.insert(cons,h.HealthChanged:Connect(function(value)
                if value<prev-.1 then
                    log("damage",{before=prev,after=value})
                    capture("damage")
                    local best,score=nil,math.huge
                    for _,r in ipairs(recent) do
                        local age=os.clock()-r.t
                        if age>=0 and age<=.5 then
                            local v=age+r.d/40-r.facing*.1
                            if v<score then best,score=r,v end
                        end
                    end
                    if best then
                        learned[best.id]=(learned[best.id] or 0)+1
                        log("correlation",{id=best.id,count=learned[best.id]})
                        table.clear(recent)
                    end
                end
                prev=value
            end))
        end
        table.insert(cons,animator.AnimationPlayed:Connect(function(track)
            local id=tostring(track.Animation and track.Animation.AnimationId or ""):match("(%d+)$")
            local _,root=info(p)
            local _,mine=info(me)
            if p==me or (root and mine and (root.Position-mine.Position).Magnitude<=24) then
                log("animation",{actor=actor(p),id=id or "",speed=track.Speed,length=track.Length,
                    pos=root and vec(root.Position) or nil})
            end
            if p==me then
                if id and (track.Priority.Name=="Movement" or track.Priority.Name=="Idle") then
                    locomotion[id]=true
                end
                return
            end
            if not id or not root or not mine or h.Health<=0 or locomotion[id] then return end
            local d=(mine.Position-root.Position).Magnitude
            if d>20 then return end
            local priority=track.Priority.Name
            local action=priority=="Action" or priority=="Action2" or priority=="Action3" or priority=="Action4"
            if not action and priority~="Core" and (learned[id] or 0)<3 then return end
            if cues[p] and cues[p].action and not action and os.clock()-cues[p].t<.65 then return end
            cues[p]={id=id,t=os.clock(),root=root,character=c,track=track,action=action,priority=priority,
                logged=false,used=false}
            log("cue",{actor=actor(p),id=id,priority=priority,distance=d})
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
for _,pair in ipairs({{UIS.InputBegan,"Down"},{UIS.InputEnded,"Up"}}) do
    on(pair[1],function(input,processed)
        if input.UserInputType==Enum.UserInputType.Keyboard then
            log("key"..pair[2],{key=input.KeyCode.Name,processed=processed})
        elseif input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then
            log("pointer"..pair[2],{type=input.UserInputType.Name,x=input.Position.X,y=input.Position.Y,processed=processed})
        end
    end)
end
-- Recheck active cues as distance and facing change after the animation begins.
local function evaluateCues()
    if not enabled or busy then return end
    local h,mine=info(me)
    if not h or h.Health<=0 or h.Sit then return end
    local now=os.clock()
    local best,bestScore=nil,-math.huge
    for p,cue in pairs(cues) do
        local age=now-cue.t
        if age>.85 or p.Character~=cue.character or not cue.root.Parent or not cue.track.IsPlaying then
            cues[p]=nil
        elseif not cue.used then
            local root=cue.root
            local delta=mine.Position-root.Position
            local d=delta.Magnitude
            if d>.01 and d<=8.5 and math.abs(delta.Y)<=7 then
                local facing=root.CFrame.LookVector:Dot(delta.Unit)
                local closing=(root.AssemblyLinearVelocity-mine.AssemblyLinearVelocity):Dot(delta.Unit)
                local contact=closing>1 and math.max(0,(d-3)/closing) or math.huge
                local credible=cue.action or (learned[cue.id] or 0)>=3
                    or (cue.priority=="Core" and facing>=.7 and closing>=4 and d<=7.5)
                if credible and facing>=.4 then
                    if not cue.logged then
                        cue.logged=true
                        table.insert(recent,{id=cue.id,t=cue.t,d=d,facing=facing})
                        if #recent>100 then table.remove(recent,1) end
                        log("candidate",{actor=actor(p),id=cue.id,distance=d,facing=facing,priority=cue.priority})
                    end
                    local ready=d<=4.2 or contact<=.18 or age>=.2
                    if ready then
                        local score=facing*2-d/8.5+math.min(4,math.max(0,closing))*.15
                        local params=RaycastParams.new()
                        params.FilterType=Enum.RaycastFilterType.Exclude
                        params.FilterDescendantsInstances={me.Character,cue.character}
                        if score>bestScore and not workspace:Raycast(root.Position,delta,params) then
                            best,bestScore=cue,score
                        end
                    end
                end
            end
        end
    end
    if best then
        if now-lastDodge>=.7 then
            log("threat",{id=best.id,age=now-best.t,priority=best.priority})
            if dodge(best.root) then best.used=true end
        end
    end
end
local cueClock=0
on(Run.Heartbeat,function(dt)
    cueClock=cueClock+dt
    if cueClock>=.05 then cueClock=0 evaluateCues() end
end)
local tickClock=0
on(Run.Heartbeat,function(dt)
    tickClock=tickClock+dt
    if tickClock<.1 then return end
    tickClock=0
    local h,mine=info(me)
    if not h or not mine then return end
    log("sample",{actor="self",pos=vec(mine.Position),look=vec(mine.CFrame.LookVector),
        velocity=vec(mine.AssemblyLinearVelocity),move=vec(h.MoveDirection),state=h:GetState().Name,health=h.Health})
    local nearby={}
    for _,p in ipairs(Players:GetPlayers()) do
        if p~=me then
            local oh,root=info(p)
            if oh and root then
                local d=(root.Position-mine.Position).Magnitude
                if d<=24 then table.insert(nearby,{p=p,root=root,d=d}) end
            end
        end
    end
    table.sort(nearby,function(a,b) return a.d<b.d end)
    for i=1,math.min(6,#nearby) do
        local n=nearby[i]
        local delta=mine.Position-n.root.Position
        local facing=delta.Magnitude>.01 and n.root.CFrame.LookVector:Dot(delta.Unit) or 0
        local closing=delta.Magnitude>.01 and (n.root.AssemblyLinearVelocity-mine.AssemblyLinearVelocity):Dot(delta.Unit) or 0
        log("nearby",{actor=actor(n.p),pos=vec(n.root.Position),look=vec(n.root.CFrame.LookVector),
            velocity=vec(n.root.AssemblyLinearVelocity),distance=n.d,facing=facing,closing=closing})
    end
end)
local function inputAllowed()
    if UIS.TouchEnabled then return getVirtual()~=nil end
    return UIS.KeyboardEnabled
end
local function pauseInput(message)
    enabled=false
    release()
    toggle.Text="Enable"
    status.Text=message
end
on(UIS.LastInputTypeChanged,function(kind)
    if kind==Enum.UserInputType.Touch and not UIS.TouchEnabled then
        pauseInput("Touch detected · input paused.")
    end
end)
on(UIS:GetPropertyChangedSignal("TouchEnabled"),function()
    release()
    if not inputAllowed() then pauseInput("Input unavailable · recording continues.") end
end)
local function monitoringText()
    if UIS.TouchEnabled then return "Touch monitoring · native dodge button required" end
    return "Monitoring · "..key.Name.." ("..source..")"
end
on(toggle.Activated,function()
    if not inputAllowed() then
        pauseInput("Input unavailable · recording continues.")
        return
    end
    enabled=not enabled
    if not enabled then release() end
    if enabled then refresh() end
    toggle.Text=enabled and "Disable" or "Enable"
    status.Text=enabled and monitoringText() or "Disabled · recording continues"
end)
on(mark.Activated,function() capture("manual") status.Text="Saving incident…" end)
on(copy.Activated,function()
    if pending then status.Text="Incident capture in progress." return end
    local data=Http:JSONEncode(incidents[#incidents] or collect(15))
    if type(setclipboard)=="function" and pcall(setclipboard,data) then
        status.Text="Trace copied." return
    end
    local box=make("TextBox",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
        Size=UDim2.fromScale(.85,.7),BackgroundColor3=dark,TextColor3=white,Text=data,
        MultiLine=true,TextWrapped=true,ClearTextOnFocus=false,ZIndex=10})
    local dismiss=make("TextButton",box,{Position=UDim2.new(1,-65,0,0),Size=UDim2.fromOffset(65,28),
        Text="Close",ZIndex=11})
    dismiss.Activated:Connect(function() box:Destroy() end)
end)
on(hide.Activated,function() panel.Visible=false reopen.Visible=true end)
on(reopen.Activated,function() panel.Visible=true reopen.Visible=false end)
on(close.Activated,function() gui:Destroy() end)
local cameraConn
local function cameraChanged()
    if cameraConn then cameraConn:Disconnect() end
    if workspace.CurrentCamera then cameraConn=workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
    fit()
end
on(workspace:GetPropertyChangedSignal("CurrentCamera"),cameraChanged)
cameraChanged()
on(gui.Destroying,function()
    alive,enabled=false,false
    release()
    for p in pairs(watched) do clear(p) end
    if cameraConn then cameraConn:Disconnect() end
    for _,c in ipairs(bonds) do c:Disconnect() end
end)
refresh()
if inputAllowed() then
    enabled=true
    toggle.Text="Disable"
    status.Text=monitoringText()
else
    pauseInput("Input unavailable · recording continues.")
end
task.delay(3,function() if alive and enabled then refresh() end end)

