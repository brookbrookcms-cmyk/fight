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
    Size=UDim2.fromOffset(340,258),BackgroundColor3=dark,BorderSizePixel=0})
make("UICorner",panel,{CornerRadius=UDim.new(0,12)})
make("UIStroke",panel,{Color=blue,Transparency=.5})
local scale = make("UIScale",panel,{Scale=1})
local function fit()
    local cam=workspace.CurrentCamera
    if cam then
        local v=cam.ViewportSize
        scale.Scale=math.max(.3,math.min(1,(v.X-12)/340,(v.Y-12)/258))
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
local bind=button("Set dodge button",174,80,154)
local signalButton=button("Native touch",12,116,150)
local testButton=button("Test dodge",174,116,154)
local status=label("Starting…",12,154,316,96)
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
local boundButton,awaitBind=nil,false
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
local function findTouchControls(direction)
    if boundButton and boundButton.Parent and visibleInGui(boundButton) and controlAllowed(boundButton) then
        return nil,boundButton
    end
    local generic,directional=nil,nil
    for _,obj in ipairs(pg:GetDescendants()) do
        if not obj:IsDescendantOf(gui) and obj:IsA("GuiButton") and visibleInGui(obj)
            and controlAllowed(obj) and obj.Interactable and obj.AbsoluteSize.X>8 and obj.AbsoluteSize.Y>8 then
            local name=string.lower(obj.Name):gsub("[^%a]","")
            local txt=obj:IsA("TextButton") and string.lower(obj.Text):gsub("[^%a]","") or ""
            if name:find("dodge",1,true) or name:find("evade",1,true)
                or txt:find("dodge",1,true) or txt:find("evade",1,true) then
                if name:find(direction,1,true) or txt:find(direction,1,true) then
                    directional=obj
                elseif not (name:find("left",1,true) or name:find("right",1,true)
                    or name:find("back",1,true) or txt:find("left",1,true)
                    or txt:find("right",1,true) or txt:find("back",1,true)) then
                    generic=obj
                end
            end
        end
    end
    return directional,generic
end
local signalModes={"Activated","MouseButton1Click","MouseButton1Down"}
local signalIndex=1
-- Send a real touch to the explicitly bound game button when supported.
local virtual, activeTouch=nil,nil
local nativeUnavailable=false
local nativeLast=-math.huge
local function stopNative()
    local touch=activeTouch
    if touch then
        activeTouch=nil
        pcall(function() touch.device:SendTouch(touch.id,Enum.UserInputState.End,touch.pos) end)
    end
end
local function mobileInput(choice,humanoid)
    local target=boundButton
    assert(target and target.Parent and visibleInGui(target) and controlAllowed(target),
        "Bind the game's dodge button first")
    assert(not activeTouch,"Dodge touch already active")
    assert(os.clock()-nativeLast>=.7,"Dodge cooldown")
    local size=target.AbsoluteSize
    assert(size.X>8 and size.Y>8,"Dodge button has no usable size")
    local pos=target.AbsolutePosition+size/2
    local hits=pg:GetGuiObjectsAtPosition(pos.X,pos.Y)
    local found=false
    for _,obj in ipairs(hits) do
        if obj==target or obj:IsDescendantOf(target) then found=true break end
    end
    assert(found,"Dodge button is covered or off screen")
    if not virtual then virtual=UIS:CreateVirtualInput() end
    assert(virtual,"Virtual touch unavailable")
    local root=humanoid and humanoid.RootPart
    local origin=root and root.Position
    local activityBefore=buttonActivity
    local touch={device=virtual,id=97,pos=pos}
    activeTouch=touch
    nativeLast=os.clock()
    local ok,err=pcall(function()
        virtual:SendTouch(touch.id,Enum.UserInputState.Begin,pos)
        task.wait(.07)
    end)
    if activeTouch==touch then stopNative() end
    assert(ok,tostring(err))
    log("touchDodgeAttempt",{button=target.Name,direction="game default",signal="SendTouch"})
    task.wait(.35)
    local observed=buttonActivity>activityBefore
    local distance=root and root.Parent and origin and flat(root.Position-origin).Magnitude or 0
    log("nativeDodgeCheck",{button=target.Name,buttonEvent=observed,distance=distance})
    return observed
end
-- Use only a back-dodge key actually exposed by the game's action bindings.
local verifiedBackKey=nil
local function findBackKey()
    local ok,actions=pcall(function() return CAS:GetAllBoundActionInfo() end)
    if not ok or type(actions)~="table" then return nil end
    local matches={}
    for name,entry in pairs(actions) do
        local normalized=string.lower(tostring(name)):gsub("[^%a]","")
        if normalized:find("weaveback",1,true) or normalized:find("dodgeback",1,true)
            or normalized:find("evadeback",1,true) then
            local inputs={}
            for _,k in ipairs(entry.inputTypes or {}) do
                table.insert(inputs,tostring(k))
                if typeof(k)=="EnumItem" and k.EnumType==Enum.KeyCode and vk[k.Name] and not ({W=true,A=true,S=true,D=true})[k.Name] then
                    table.insert(matches,{key=k,name=tostring(name)})
                end
            end
            log("boundAction",{name=tostring(name),inputs=inputs})
        end
    end
    table.sort(matches,function(a,b) return a.name..a.key.Name<b.name..b.key.Name end)
    return matches[1]
end
local function testBackKey(h)
    local binding=findBackKey()
    assert(binding,"No back-dodge key exposed by game")
    local root=h.RootPart
    assert(root,"Character root unavailable")
    assert(h.MoveDirection.Magnitude<.1 and flat(root.AssemblyLinearVelocity).Magnitude<2,"Stand still for the key test")
    local origin=root.Position
    local device=UIS:CreateVirtualInput()
    assert(device,"Virtual key input unavailable")
    local ok,err=pcall(function()
        device:SendKey(true,binding.key,false)
        task.wait(.08)
    end)
    pcall(function() device:SendKey(false,binding.key,false) end)
    assert(ok,tostring(err))
    task.wait(.35)
    local distance=root.Parent and flat(root.Position-origin).Magnitude or 0
    log("nativeKeyCheck",{action=binding.name,key=binding.key.Name,distance=distance})
    if distance>=2 then verifiedBackKey=binding.key end
    return distance>=2
end
local alertStroke,alertSerial=nil,0
local function clearAlert()
    alertSerial=alertSerial+1
    if alertStroke then alertStroke:Destroy() alertStroke=nil end
end
local function mobileAlert(choice)
    clearAlert()
    local directional,generic=findTouchControls(choice and choice.name or "back")
    local target=directional or generic
    if target then
        alertStroke=Instance.new("UIStroke")
        alertStroke.Name="WeaveAlert"
        alertStroke.Color=Color3.fromRGB(255,184,72)
        alertStroke.Thickness=3
        alertStroke.Parent=target
    end
    local serial=alertSerial
    task.delay(.4,function()
        if serial==alertSerial then clearAlert() end
    end)
    local direction=choice and choice.name or "unknown"
    log("dodgeAlert",{suggested=direction,button=target and target.Name or "none"})
    status.Text="Dodge now · suggested "..direction.." · tap game button"
end
local lastDodge,lastChoice=-math.huge,nil
local function choose(mine,attacker,forceBack)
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
    local excluded={}
    for _,p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(excluded,p.Character) end
    end
    params.FilterDescendantsInstances=excluded
    local origin=mine.Position
    local away=flat(origin-attacker.Position)
    local best,score=nil,-math.huge
    for _,o in ipairs(options) do
        if (not forceBack or o.name=="back") and (UIS.TouchEnabled or (o.key~=key and not UIS:IsKeyDown(o.op))) then
            local wall=workspace:Raycast(origin,o.v*6.5,params)
            local head=workspace:Raycast(origin+Vector3.new(0,1.5,0),o.v*6.5,params)
            local dest=origin+o.v*6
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
    if not enabled or busy or UIS:GetFocusedTextBox() or os.clock()-lastDodge<.7 then return false end
    local h,mine=info(me)
    if not h or h.Health<=0 or h.Sit or not attacker.Parent then return false end
    local choice=choose(mine,attacker,UIS.TouchEnabled and verifiedBackKey~=nil)
    if not choice then
        log("dodgeSkipped",{reason="No clear path"})
        return false
    end
    busy=true
    lastDodge,lastChoice=os.clock(),choice.name
    task.spawn(function()
        local ok,err=pcall(function()
            if not alive or not enabled then return end
            if UIS.TouchEnabled then
                if nativeUnavailable then
                    mobileAlert(choice)
                    return
                end
                if verifiedBackKey then
                    local binding=findBackKey()
                    assert(binding and binding.key==verifiedBackKey,"Back binding changed; test again")
                    local device=UIS:CreateVirtualInput()
                    local ok,err=pcall(function()
                        device:SendKey(true,binding.key,false)
                        task.wait(.08)
                    end)
                    pcall(function() device:SendKey(false,binding.key,false) end)
                    assert(ok,tostring(err))
                    log("dodgeAttempt",{direction="back",key=binding.key.Name,binding=binding.name})
                    status.Text="Bound back-dodge key sent"
                    return
                end
                local observed=mobileInput(choice,h)
                if not observed then
                    nativeUnavailable=true
                    mobileAlert(choice)
                    status.Text="Native touch unconfirmed · tap highlighted dodge"
                    capture("native input unconfirmed")
                else
                    status.Text="Game button received input · check dodge"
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
            status.Text="Native input sent · "..choice.name
            task.wait(.09)
        end)
        release()
        busy=false
        if not ok and alive then
            log("dodgeFailed",{reason=tostring(err)})
            if UIS.TouchEnabled then
                nativeUnavailable=true
                mobileAlert(choice)
                status.Text="Native touch failed · tap highlighted dodge"
            else
                status.Text="Dodge failed · "..tostring(err):sub(1,90)
            end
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
        if age>.55 or p.Character~=cue.character or not cue.root.Parent or not cue.track.IsPlaying then
            cues[p]=nil
        elseif not cue.used then
            local root=cue.root
            local delta=mine.Position-root.Position
            local d=delta.Magnitude
            if d>.01 and d<=10 and math.abs(delta.Y)<=7 then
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
                    local ready=d<=3.8 or contact<=.18
                        or (cue.action and facing>=.7 and closing>=3 and contact<=.42)
                        or (cue.action and d<=5.5 and facing>=.65 and age<=.4)
                    if ready then
                        local score=facing*2-d/8.5+math.min(4,math.max(0,closing))*.15
                        local params=RaycastParams.new()
                        params.FilterType=Enum.RaycastFilterType.Exclude
                        params.FilterDescendantsInstances={me.Character,cue.character}
                        if score>bestScore then
                            -- Other avatars should not be mistaken for a wall.
                            local excluded={me.Character,cue.character}
                            for _,other in ipairs(Players:GetPlayers()) do
                                if other.Character then table.insert(excluded,other.Character) end
                            end
                            params.FilterDescendantsInstances=excluded
                            local obstruction=workspace:Raycast(root.Position,delta,params)
                            if not obstruction then
                                best,bestScore=cue,score
                            elseif not cue.blockLogged then
                                cue.blockLogged=true
                                log("cueBlocked",{id=cue.id,part=obstruction.Instance.Name})
                            end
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
    if cueClock>=.03 then cueClock=0 evaluateCues() end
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
    if UIS.TouchEnabled then return true end
    return UIS.KeyboardEnabled
end
local function pauseInput(message)
    enabled=false
    release()
    stopNative()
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
    if UIS.TouchEnabled then
        return "Native dodge · bind game button first"
    end
    return "Monitoring · "..key.Name.." ("..source..")"
end
on(toggle.Activated,function()
    if not inputAllowed() then
        pauseInput("Input unavailable · recording continues.")
        return
    end
    enabled=not enabled
    if enabled then nativeUnavailable=false end
    if not enabled then release() stopNative() end
    if enabled then refresh() end
    toggle.Text=enabled and "Disable" or "Enable"
    status.Text=enabled and monitoringText() or "Disabled · recording continues"
end)
on(mark.Activated,function() capture("manual") status.Text="Saving incident…" end)
on(signalButton.Activated,function()
    status.Text="Bind the game's dodge button, then tap Test dodge."
end)
on(testButton.Activated,function()
    log("signalTestStarted",{signal="native binding check",button=boundButton and boundButton.Name or "none"})
    if not UIS.TouchEnabled then status.Text="Signal test is for mobile." return end
    if not findBackKey() and (not boundButton or not boundButton.Parent or not controlAllowed(boundButton)) then
        status.Text="Set the actual dodge button first."
        return
    end
    local h=info(me)
    if not h or h.Health<=0 then status.Text="Wait until your character respawns." return end
    local ok,result=pcall(function()
        if findBackKey() then return testBackKey(h) end
        return mobileInput({name="back"},h)
    end)
    local err=not ok and result or nil
    log("signalTestResult",{ok=ok and result==true,buttonEvent=ok and result==true,error=err and tostring(err) or nil})
    capture("signal test")
    if ok then
        if result then nativeUnavailable=false end
        status.Text=result and (verifiedBackKey and "Back-key movement observed" or "Button received input · check movement") or "No response · native input unconfirmed"
    else
        log("dodgeFailed",{reason=tostring(err)})
        status.Text="Test failed · "..tostring(err):sub(1,85)
    end
end)
local exportFrame
local function shortTrace(trace)
    local out={}
    local important={
        cue=true,candidate=true,threat=true,damage=true,correlation=true,
        moveDodge=true,moveResult=true,dodgeAlert=true,dodgeFailed=true,dodgeSkipped=true,dodgeAttempt=true,
        nativeKeyCheck=true,nativeDodgeCheck=true,touchDodgeAttempt=true,dodgeButtonBound=true,dodgeButtonInput=true,
        dodgeButtonEvent=true,bindHitTest=true,boundAction=true,
        signalTestStarted=true,signalTestResult=true,signalSelected=true,marker=true
    }
    for _,event in ipairs(trace.events or {}) do
        if important[event.kind] then
            table.insert(out,event)
            if #out>24 then table.remove(out,1) end
        end
    end
    return {version=trace.version,reason=trace.reason,window=trace.window,events=out}
end
on(copy.Activated,function()
    if exportFrame then exportFrame:Destroy() end
    local trace=incidents[#incidents] or collect(8)
    local ok,short,full=pcall(function()
        return Http:JSONEncode(shortTrace(trace)),Http:JSONEncode(trace)
    end)
    if not ok then status.Text="Export failed · "..tostring(short):sub(1,80) return end
    exportFrame=make("Frame",gui,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),
        Size=UDim2.fromScale(.94,.84),BackgroundColor3=dark,BorderSizePixel=0,ZIndex=20,Active=true})
    local frame=exportFrame
    make("UICorner",frame,{CornerRadius=UDim.new(0,10)})
    local function exportButton(text,x,y,w,fn)
        local btn=make("TextButton",frame,{Position=UDim2.new(x,3,y,3),Size=UDim2.new(w,-6,0,32),
            BackgroundColor3=raised,TextColor3=white,Text=text,TextSize=12,ZIndex=22})
        btn.Activated:Connect(fn)
        return btn
    end
    local hint=make("TextLabel",frame,{Position=UDim2.new(.02,0,0,40),Size=UDim2.new(.96,0,0,38),
        BackgroundTransparency=1,TextColor3=white,TextSize=12,TextWrapped=true,
        Text="Hold text to select and copy. Short mode includes key events.",ZIndex=21})
    local box=make("TextBox",frame,{Position=UDim2.new(.02,0,0,80),Size=UDim2.new(.96,0,1,-122),
        BackgroundColor3=raised,TextColor3=white,TextSize=14,Font=Enum.Font.Code,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
        MultiLine=true,TextWrapped=true,ClearTextOnFocus=false,TextEditable=true,Text="",ZIndex=21})
    local pageLabel=make("TextLabel",frame,{Position=UDim2.new(.28,0,1,-38),Size=UDim2.new(.44,0,0,32),
        BackgroundTransparency=1,TextColor3=white,TextSize=12,ZIndex=22})
    local data,mode,page=short,"Short",1
    local pages,offsets=1,{}
    local modeButton
    local function showPage()
        local first=(page-1)*900+1
        local after=math.min(page*900+1,#offsets)
        box.Text=data:sub(offsets[first],offsets[after]-1)
        pageLabel.Text=mode.." · "..page.."/"..pages
    end
    local function setData(value)
        data=value
        offsets={}
        for byte in utf8.codes(data) do table.insert(offsets,byte) end
        table.insert(offsets,#data+1)
        pages=math.max(1,math.ceil((#offsets-1)/900))
        page=1
        showPage()
    end
    local function selectPage()
        box:CaptureFocus()
        task.defer(function()
            if box.Parent then
                box.CursorPosition=#box.Text+1
                box.SelectionStart=1
            end
        end)
    end
    exportButton("Copy page",0,0,.26,function()
        local clipboard=setclipboard or toclipboard or set_clipboard
        local requested=false
        if type(clipboard)=="function" then requested=pcall(clipboard,box.Text) end
        if requested then
            hint.Text="Clipboard requested. If empty, hold the text and copy."
        else
            hint.Text="Clipboard unavailable. Hold the text and copy."
            selectPage()
        end
    end)
    exportButton("Select",.26,0,.23,selectPage)
    modeButton=exportButton("Full",.49,0,.24,function()
        if mode=="Short" then
            mode="Full"
            modeButton.Text="Short"
            setData(full)
        else
            mode="Short"
            modeButton.Text="Full"
            setData(short)
        end
    end)
    exportButton("Close",.73,0,.27,function()
        frame:Destroy()
        exportFrame=nil
    end)
    local prev=make("TextButton",frame,{Position=UDim2.new(.02,0,1,-38),Size=UDim2.new(.23,0,0,32),
        BackgroundColor3=raised,TextColor3=white,Text="Previous",TextSize=12,ZIndex=22})
    local nextBtn=make("TextButton",frame,{Position=UDim2.new(.75,0,1,-38),Size=UDim2.new(.23,0,0,32),
        BackgroundColor3=raised,TextColor3=white,Text="Next",TextSize=12,ZIndex=22})
    prev.Activated:Connect(function() page=math.max(1,page-1) showPage() end)
    nextBtn.Activated:Connect(function() page=math.min(pages,page+1) showPage() end)
    setData(short)
    status.Text="Trace export open"
end)
on(bind.Activated,function()
    if not UIS.TouchEnabled then status.Text="Touch binding is for mobile." return end
    awaitBind=true
    status.Text="Tap the game's dodge button once."
end)
local bindConnections={}
local bindSerial=0
local function clearBindConnections()
    for _,c in ipairs(bindConnections) do c:Disconnect() end
    table.clear(bindConnections)
end
on(UIS.InputBegan,function(input)
    if not awaitBind or input.UserInputType~=Enum.UserInputType.Touch then return end
    clearBindConnections()
    bindSerial=bindSerial+1
    local serial=bindSerial
    local pos=input.Position
    local objects=pg:GetGuiObjectsAtPosition(pos.X,pos.Y)
    local seen,names={},{}
    for _,obj in ipairs(objects) do
        local cur=obj
        while cur and cur~=pg do
            if cur:IsA("GuiButton") and not seen[cur] and not cur:IsDescendantOf(gui)
                and visibleInGui(cur) then
                seen[cur]=true
                if #names<12 then table.insert(names,cur.Name) end
                if controlAllowed(cur) and cur.Interactable then
                    local candidate=cur
                    table.insert(bindConnections,candidate.Activated:Connect(function()
                        if not awaitBind then return end
                        boundButton=candidate
                        observeButton(candidate)
                        awaitBind=false
                        status.Text="Dodge button set · "..candidate.Name
                        log("dodgeButtonBound",{name=candidate.Name})
                        clearBindConnections()
                    end))
                end
            end
            cur=cur.Parent
        end
    end
    log("bindHitTest",{buttons=names})
    status.Text="Waiting for button activation…"
    task.delay(1,function()
        if awaitBind and serial==bindSerial then
            clearBindConnections()
            status.Text="No eligible button activated · tap dodge again"
        end
    end)
end)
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
    stopNative()
    release()
    clearAlert()
    for _,c in ipairs(buttonObservers) do c:Disconnect() end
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

