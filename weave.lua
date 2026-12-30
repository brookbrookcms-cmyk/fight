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
local panel=make("Frame",gui,{AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,0,5),
    Size=UDim2.fromOffset(318,78),BackgroundColor3=dark,BorderSizePixel=0})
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
local toggle=button("Auto Dodge · OFF",8,7,152)
local copy=button("Copy Fights",166,7,144)
local status=label("Recording fights",9,39,300,34)
local exportFrame
local bonds={}
local alive,enabled=true,false
local function on(signal,fn)
    local c=signal:Connect(fn)
    table.insert(bonds,c)
    return c
end
local start=os.clock()
-- Keep only combat events. Compact completed batches without dropping older fights.
local batches,events={},{}
local eventCount=0
local function log(kind,data)
    if not alive or kind=="boundAction" or kind=="dodgeButtonEvent" or kind=="dodgeButtonInput" then return end
    if kind=="animation" and (data.actor~="self" or not data.id) then return end
    eventCount=eventCount+1
    events[#events+1]={t=math.round((os.clock()-start)*1000)/1000,kind=kind,data=data}
    if #events>=128 then
        local ok,json=pcall(Http.JSONEncode,Http,events)
        if ok then
            batches[#batches+1]=json:sub(2,-2)
            events={}
        end
    end
end
local function sessionJson()
    local body=table.concat(batches,",")
    if #events>0 then
        local tail=Http:JSONEncode(events):sub(2,-2)
        body=body..(#body>0 and "," or "")..tail
    end
    return '{"version":6,"duration":'..tostring(math.round((os.clock()-start)*1000)/1000)..',"events":['..body..']}'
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
local function mobileInput(choice,h,cue)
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
        if not alive or h.Health<=0 or h.RootPart~=root or me.Character~=h.Parent then return false end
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
local alertStroke,alertSerial=nil,0
local function clearAlert()
    alertSerial=alertSerial+1
    if alertStroke then alertStroke:Destroy() alertStroke=nil end
end
local function mobileAlert(choice)
    clearAlert()
    local target=buttons[choice.name]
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
    busy=true
    lastDodge,lastChoice=os.clock(),choice.name
    task.spawn(function()
        local ok,err=pcall(function()
            if not alive or not enabled or exportFrame then return end
            if UIS.TouchEnabled then
                local dir=choice.name
                local observed=mobileInput(choice,h,cue)
                if not alive or not enabled or not observed or me.Character~=h.Parent then return end
                if observed=="shortTravel" then
                    misses[dir]=0
                    status.Text=dir.." weave started · short travel"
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
                    mobileAlert(choice)
                    status.Text="Native touch unconfirmed · tap highlighted dodge"
                else
                    misses[dir]=0
                    status.Text=dir.." weave observed"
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
        cue.pending=false
        busy=false
        if not ok and alive and enabled then
            log("dodgeFailed",{reason=tostring(err)})
            if UIS.TouchEnabled then
                misses[choice.name]=2
                retryAfter[choice.name]=os.clock()+2
                nextScan=0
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
        if not animator or not alive or p.Character~=c then return end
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
            if not id or not root or not mine or h.Health<=0 or locomotion[id] then return end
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
    if not alive or not next(cues) then return end
    local canDodge=enabled and not busy and not exportFrame and not UIS:GetFocusedTextBox()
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
    enabled=onState
    table.clear(cues)
    table.clear(recent)
    release()
    stopNative()
    clearAlert()
    toggle.Text=enabled and "Auto Dodge · ON" or "Auto Dodge · OFF"
    toggle.BackgroundColor3=enabled and Color3.fromRGB(21,117,93) or raised
    log("auto",{enabled=enabled})
    if enabled then
        table.clear(misses)
        table.clear(retryAfter)
        if UIS.TouchEnabled then status.Text=scan(true)
        else refresh() status.Text="Monitoring · "..source end
    else status.Text="Auto off · recording fights" end
end
on(toggle.Activated,function() switch(not enabled) end)
on(Run.Heartbeat,function()
    if enabled and UIS.TouchEnabled and not busy and not exportFrame and os.clock()>=nextScan then
        local before=buttons.back or buttons.left or buttons.right
        local message=scan(true)
        if not before or not (buttons.back or buttons.left or buttons.right) then status.Text=message end
    end
end)
local function clipboardWrite(data)
    local fn=setclipboard or toclipboard or set_clipboard
    if type(fn)~="function" then return false end
    local ok,result=pcall(fn,data)
    return ok and result~=false
end
local pressedAt
on(copy.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1 then pressedAt=os.clock() end
end)
on(copy.Activated,function()
    local manualExport=pressedAt and os.clock()-pressedAt>=.55
    pressedAt=nil
    if exportFrame then exportFrame:Destroy() exportFrame=nil end
    local ok,full=pcall(sessionJson)
    if not ok then status.Text="Export failed · "..tostring(full):sub(1,65) return end
    if clipboardWrite(full) then
        status.Text="Clipboard requested · "..eventCount.." events · hold Copy Fights for text"
        if not manualExport then return end
    end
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
        Text="Hold text to select and copy. All recorded fights are included.",ZIndex=21})
    local box=make("TextBox",frame,{Position=UDim2.new(.02,0,0,80),Size=UDim2.new(.96,0,1,-122),
        BackgroundColor3=raised,TextColor3=white,TextSize=14,Font=Enum.Font.Code,
        TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top,
        MultiLine=true,TextWrapped=true,ClearTextOnFocus=false,TextEditable=true,Text="",ZIndex=21})
    local pageLabel=make("TextLabel",frame,{Position=UDim2.new(.28,0,1,-38),Size=UDim2.new(.44,0,0,32),
        BackgroundTransparency=1,TextColor3=white,TextSize=12,ZIndex=22})
    local page,pages=1,1
    local offsets={}
    local function showPage()
        box.Text=full:sub(offsets[page],offsets[page+1]-1)
        pageLabel.Text=page.." / "..pages
    end
    local n=0
    for byte in utf8.codes(full) do
        if n%900==0 then offsets[#offsets+1]=byte end
        n=n+1
    end
    pages=#offsets
    offsets[pages+1]=#full+1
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
    exportButton("Copy all",.49,0,.24,function()
        hint.Text=clipboardWrite(full) and "Clipboard requested" or "Use Select or Copy page"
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
    showPage()
    status.Text="Session export · "..eventCount.." events"
end)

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
switch(false)
