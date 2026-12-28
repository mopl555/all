-- Astra Farm v31 — Quest fuzzy match + strict quest farming
print("[Astra v31] === STARTING ===")
if getgenv().Astra then pcall(getgenv().Astra.Stop) end
local Hub = { Running = true, Flags = {
    WalkSpeed = 16, SkillDelay = 0.8, MobName = "", QuestIdx = 1, QuestMode = "Sequential",
    Direction = "Front", MeleeRange = 8, SkillMethod = "Key Press",
    SkillDebug = false, UseSkill = { [1]=true, [2]=true, [3]=true, [4]=true },
}, Conns = {} }
getgenv().Astra = Hub

local Players          = game:GetService("Players")
local ReplicatedStorage= game:GetService("ReplicatedStorage")
local RunService       = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

local function findRemote(name)
    local pkg = ReplicatedStorage:FindFirstChild("Packages")
    local net = pkg and pkg:FindFirstChild("Net")
    if not net then return nil end
    return net:FindFirstChild("RE/" .. name) or net:FindFirstChild(name, true)
end

local CombatEvent = findRemote("CombatEvent")
local QuestRemote = findRemote("Quest")
print("[Astra v31] Combat:", CombatEvent, "Quest:", QuestRemote)

local SKILL_KEYS = { "Q", "E", "R", "C" }

local function pressSkillKey(keyName)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode[keyName], false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode[keyName], false, game)
    end)
end

local skillBtnCache = {}
local function findSkillButton(keyLabel, forceRefresh)
    if not forceRefresh and skillBtnCache[keyLabel] and skillBtnCache[keyLabel].Parent then
        return skillBtnCache[keyLabel]
    end
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if d:IsA("GuiButton") then
            if (d.Text or ""):upper() == keyLabel then skillBtnCache[keyLabel] = d; return d end
            for _, child in ipairs(d:GetDescendants()) do
                if child:IsA("TextLabel") and (child.Text or ""):upper() == keyLabel then
                    skillBtnCache[keyLabel] = d; return d
                end
            end
        end
    end
    return nil
end

local function clickButton(btn)
    if not btn then return false end
    local fired = false
    if firesignal then pcall(function() firesignal(btn.MouseButton1Click) end); fired = true end
    if getconnections then
        local ok, conns = pcall(getconnections, btn.MouseButton1Click)
        if ok and conns then
            for _, c in ipairs(conns) do pcall(function() c:Fire() end); fired = true end
        end
    end
    return fired
end

local function useSkills()
    local method = Hub.Flags.SkillMethod or "Key Press"
    local delay = Hub.Flags.SkillDelay or 0.8
    for i = 1, 4 do
        if Hub.Flags.UseSkill[i] ~= false then
            local key = SKILL_KEYS[i]
            if method == "Key Press" then
                pressSkillKey(key)
                if Hub.Flags.SkillDebug then print("[Skill] key press:", key) end
            elseif method == "GUI Click" then
                local btn = findSkillButton(key)
                if btn then
                    clickButton(btn)
                    if Hub.Flags.SkillDebug then print("[Skill] clicked:", key) end
                elseif Hub.Flags.SkillDebug then
                    print("[Skill] button not found:", key)
                end
            elseif method == "Both" then
                pressSkillKey(key)
                local btn = findSkillButton(key)
                if btn then clickButton(btn) end
            end
            task.wait(delay)
        end
    end
end

local function getChar()
    local c = LocalPlayer.Character
    if c then
        local hrp = c:FindFirstChild("HumanoidRootPart")
        local hum = c:FindFirstChildOfClass("Humanoid")
        if hrp and hum then return c, hrp, hum end
    end
end

local function questTarget()
    local q = LocalPlayer:FindFirstChild("Quest")
    if not q then return "" end
    local t = q:FindFirstChild("Target")
    return t and t.Value or ""
end

local function questActive()
    local q = LocalPlayer:FindFirstChild("Quest")
    if not q then return false end
    local target = q:FindFirstChild("Target")
    local progress = q:FindFirstChild("Progress")
    local goal = q:FindFirstChild("Goal")
    if not target then return false end
    local tv = target.Value
    if tv == nil or tv == "" or tv == "None" then return false end
    if progress and goal then return progress.Value < goal.Value end
    return true
end

local BOSS_KEYWORDS = { "boss","hammerhead","crablante","seaking","elite","king","lord" }
local function isBossName(name)
    local low = name:lower()
    for _, k in ipairs(BOSS_KEYWORDS) do
        if low:find(k, 1, true) then return true end
    end
    return false
end

local function scanMobs()
    local out, seen = {}, {}
    local spawns = workspace:FindFirstChild("Spawns")
    if spawns then
        for _, s in ipairs(spawns:GetChildren()) do
            for _, m in ipairs(s:GetChildren()) do
                if m:IsA("Model") and not seen[m] then
                    local hum = m:FindFirstChildOfClass("Humanoid")
                    local hrp = m:FindFirstChild("HumanoidRootPart")
                    if hum and hrp and hum.Health > 0 then
                        seen[m] = true; table.insert(out, m)
                    end
                end
            end
        end
    end
    if #out == 0 then
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("Model") and d ~= LocalPlayer.Character and d:FindFirstChild("HumanoidRootPart") then
                local hum = d:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and not seen[d] then
                    seen[d] = true; table.insert(out, d)
                end
            end
        end
    end
    return out
end

local function mobNames(splitBoss)
    local mobs, bosses = {}, {}
    local mobSet, bossSet = {}, {}
    for _, m in ipairs(scanMobs()) do
        if isBossName(m.Name) then
            if not bossSet[m.Name] then bossSet[m.Name] = true; table.insert(bosses, m.Name) end
        else
            if not mobSet[m.Name] then mobSet[m.Name] = true; table.insert(mobs, m.Name) end
        end
    end
    table.sort(mobs); table.sort(bosses)
    if splitBoss then return mobs, bosses end
    local all = {}
    for _, n in ipairs(mobs) do table.insert(all, n) end
    for _, n in ipairs(bosses) do table.insert(all, n) end
    return all
end

--==== FUZZY MATCHING ====
local function matchMobName(mobName, targetName)
    if targetName == "" or targetName == "None" then return true end
    local mLow = mobName:lower()
    local tLow = targetName:lower()
    if mLow == tLow then return true end
    -- "Criminals" (target) → "Criminal" (mob)
    if tLow:sub(-1) == "s" and mLow == tLow:sub(1, -2) then return true end
    -- "Criminal" (mob) → "Criminals" (target)
    if (mLow .. "s") == tLow then return true end
    -- contains
    if tLow:find(mLow, 1, true) then return true end
    if mLow:find(tLow, 1, true) then return true end
    -- mob ends with s
    if mLow:sub(-1) == "s" and mLow:sub(1, -2) == tLow then return true end
    return false
end

local function nearestMob(filter)
    local _, hrp = getChar()
    if not hrp then return nil end
    local best, bestD = nil, math.huge
    for _, m in ipairs(scanMobs()) do
        if matchMobName(m.Name, filter) then
            local mh = m:FindFirstChild("HumanoidRootPart")
            if mh then
                local d = (mh.Position - hrp.Position).Magnitude
                if d < bestD then best, bestD = m, d end
            end
        end
    end
    return best, bestD
end

--==== STRICT QUEST FARMING ====
local function findFarmMob()
    local qt = questTarget()
    local qActive = questActive()

    -- STRICT: quest active + target → ต้องฟามตาม Target เท่านั้น
    if qActive and qt ~= "" and qt ~= "None" then
        local m = nearestMob(qt)
        if m then return m, "Quest: " .. qt end
        return nil, "Waiting for quest mob: " .. qt .. " (no match)"
    end

    -- quest active แต่ target ว่าง → fallback MobName
    if qActive and (qt == "" or qt == "None") then
        if Hub.Flags.MobName ~= "" then
            local m = nearestMob(Hub.Flags.MobName)
            if m then return m, "Fallback: " .. Hub.Flags.MobName end
        end
        return nil, "Quest active, no target"
    end

    -- ไม่มี quest → MobName หรือ Any
    if Hub.Flags.MobName ~= "" then
        local m = nearestMob(Hub.Flags.MobName)
        if m then return m, Hub.Flags.MobName end
        return nil, "Waiting for " .. Hub.Flags.MobName
    end
    local m = nearestMob("")
    return m, "Any"
end

local function getWarpPos(mobPos, hrp, dirName, range)
    local dir = mobPos - hrp.Position
    local flat = Vector3.new(dir.X, 0, dir.Z)
    if flat.Magnitude < 1e-3 then flat = Vector3.new(1, 0, 0) end
    flat = flat.Unit
    if dirName == "Front" then return mobPos - flat * range + Vector3.new(0, 3, 0)
    elseif dirName == "Back" then return mobPos + flat * range + Vector3.new(0, 3, 0)
    elseif dirName == "Left" then
        local left = Vector3.new(-flat.Z, 0, flat.X)
        return mobPos + left * range + Vector3.new(0, 3, 0)
    elseif dirName == "Right" then
        local right = Vector3.new(flat.Z, 0, -flat.X)
        return mobPos + right * range + Vector3.new(0, 3, 0)
    elseif dirName == "Above" then return mobPos + Vector3.new(0, range + 3, 0)
    elseif dirName == "Below" then return mobPos + Vector3.new(0, -range + 3, 0) end
    return mobPos - flat * range + Vector3.new(0, 3, 0)
end

local function fireQuest(idx)
    idx = idx or Hub.Flags.QuestIdx or 1
    if QuestRemote then
        pcall(function() QuestRemote:FireServer("GetQuest", idx) end)
        task.wait(0.05)
        pcall(function() QuestRemote:FireServer("GetQuest", idx) end)
        return true
    end
    return false
end

local function punchAt(mob)
    if not CombatEvent or not mob then return end
    local _, hrp = getChar()
    if not hrp then return end
    local mh = mob:FindFirstChild("HumanoidRootPart")
    if not mh then return end
    local dist = (mh.Position - hrp.Position).Magnitude
    if dist > Hub.Flags.MeleeRange then
        if Hub.Flags.SkillDebug then
            print(string.format("[Punch] out of range: %.1f > %d", dist, Hub.Flags.MeleeRange))
        end
        return
    end
    local dir = mh.Position - hrp.Position
    local flat = Vector3.new(dir.X, 0, dir.Z)
    if flat.Magnitude > 1e-3 then
        flat = flat.Unit
        hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat)
    end
    task.wait(0.05)
    local look = CFrame.lookAt(hrp.Position, hrp.Position + (flat.Magnitude > 0 and flat or hrp.CFrame.LookVector))
    local p, l, u, r = hrp.Position, look.LookVector, look.UpVector, look.RightVector
    pcall(function()
        CombatEvent:FireServer("Punch", "Left", p.X, p.Y, p.Z, l.X, l.Y, l.Z, u.X, u.Y, u.Z, r.X, r.Y, r.Z)
    end)
    task.wait(0.02)
    pcall(function()
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        task.wait(0.04)
        VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
    end)
    task.wait(0.02)
    pcall(function()
        CombatEvent:FireServer("PunchHit", {mob})
    end)
end

table.insert(Hub.Conns, RunService.Heartbeat:Connect(function()
    local _, _, hum = getChar()
    if hum and Hub.Flags.WalkSpeed then hum.WalkSpeed = Hub.Flags.WalkSpeed end
end))

local lastQuestFire = 0
local questRetryScheduled = false
task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoQuest then
            pcall(function()
                local now = os.clock()
                if now - lastQuestFire >= 3 then
                    local idx = Hub.Flags.QuestIdx
                    print("[Astra] Auto Quest -> GetQuest " .. idx)
                    fireQuest(idx)
                    lastQuestFire = now
                    if Hub.Flags.QuestMode == "Sequential" and not questRetryScheduled then
                        questRetryScheduled = true
                        task.delay(1, function()
                            if Hub.Running and not questActive() then
                                local nextIdx = Hub.Flags.QuestIdx + 1
                                if nextIdx > 30 then nextIdx = 1 end
                                Hub.Flags.QuestIdx = nextIdx
                                print("[Astra] Quest failed -> next:", nextIdx)
                            end
                            questRetryScheduled = false
                        end)
                    end
                end
            end)
        end
        task.wait(0.5)
    end
end)

local lastFarmLog = 0
local lastFilter = ""
task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoFarm then
            pcall(function()
                local _, hrp = getChar()
                if hrp then
                    local mob, filter = findFarmMob()
                    if filter ~= lastFilter then
                        print("[Farm] Target: " .. filter)
                        lastFilter = filter
                    end
                    if mob then
                        local mh = mob:FindFirstChild("HumanoidRootPart")
                        if mh then
                            local pos = getWarpPos(mh.Position, hrp, Hub.Flags.Direction, Hub.Flags.MeleeRange)
                            hrp.CFrame = CFrame.lookAt(pos, mh.Position)
                            hrp.Velocity = Vector3.zero
                        end
                    else
                        local now = os.clock()
                        if Hub.Flags.SkillDebug and now - lastFarmLog > 3 then
                            print("[Farm]", filter or "no mob")
                            lastFarmLog = now
                        end
                    end
                end
            end)
        end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.BringMobs then
            pcall(function()
                local _, hrp = getChar()
                if hrp then
                    local tn = questTarget()
                    if tn == "" or tn == "None" then tn = Hub.Flags.MobName end
                    for _, m in ipairs(scanMobs()) do
                        if matchMobName(m.Name, tn) then
                            local mh = m:FindFirstChild("HumanoidRootPart")
                            if mh then
                                mh.CFrame = hrp.CFrame * CFrame.new(0, 0, -3)
                                mh.Velocity = Vector3.zero
                            end
                        end
                    end
                end
            end)
        end
        task.wait(0.15)
    end
end)

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoPunch then
            pcall(function()
                local mob = findFarmMob()
                if mob then punchAt(mob) end
            end)
        end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoSkills then
            pcall(useSkills)
            task.wait(0.1)
        else
            task.wait(0.5)
        end
    end
end)

--==== SPECTRA UI ====
local uiOk, uiErr = pcall(function()
local T = {
    Bg=Color3.fromRGB(16,16,19), Sidebar=Color3.fromRGB(11,11,13), Panel=Color3.fromRGB(21,21,25),
    Row=Color3.fromRGB(26,26,31), Stroke=Color3.fromRGB(36,36,42), Accent=Color3.fromRGB(235,38,70),
    AccentDim=Color3.fromRGB(105,16,32), Text=Color3.fromRGB(236,236,240), Sub=Color3.fromRGB(135,135,146),
    Dim=Color3.fromRGB(70,70,80), Off=Color3.fromRGB(42,42,49), White=Color3.new(1,1,1),
    Font=Enum.Font.Gotham, Medium=Enum.Font.GothamMedium, Bold=Enum.Font.GothamBold,
    ToggleKey=Enum.KeyCode.RightShift,
}
local W, H, SIDE = 660, 450, 170
local Conns = {}

local function New(class, props, children)
    local obj = Instance.new(class)
    local parent
    for k,v in pairs(props or {}) do if k=="Parent" then parent=v else obj[k]=v end end
    for _,c in ipairs(children or {}) do c.Parent=obj end
    if parent then obj.Parent=parent end
    return obj
end
local function Corner(r) return New("UICorner",{CornerRadius=(r=="full") and UDim.new(1,0) or UDim.new(0,r or 6)}) end
local function Stroke(color,thick,trans) return New("UIStroke",{Color=color or T.Stroke,Thickness=thick or 1,Transparency=trans or 0,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}) end
local function Tween(obj,t,goal,style,dir,delay)
    local tw=TweenService:Create(obj,TweenInfo.new(t,style or Enum.EasingStyle.Quint,dir or Enum.EasingDirection.Out,0,false,delay or 0),goal)
    tw:Play(); return tw
end
local function Label(props)
    local base={BackgroundTransparency=1,Font=T.Font,TextColor3=T.Text,TextSize=13,TextXAlignment=Enum.TextXAlignment.Left}
    for k,v in pairs(props) do base[k]=v end
    return New("TextLabel",base)
end
local function Seg(parent,x,y,w,h,rot,color)
    return New("Frame",{Parent=parent,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),Rotation=rot or 0,BackgroundColor3=color or T.White,BorderSizePixel=0},{Corner(2)})
end

local function MakeIcon(kind,parent,color,size,bg)
    local holder=New("Frame",{Name="Icon_"..kind,Parent=parent,BackgroundTransparency=1,Size=UDim2.fromOffset(18,18)})
    if size and size~=18 then New("UIScale",{Parent=holder,Scale=size/18}) end
    local parts={}
    local function line(x,y,w,h,rot) local f=Seg(holder,x,y,w,h,rot,color); table.insert(parts,{f,"BackgroundColor3"}); return f end
    local function ring(x,y,w,h,th,rad)
        local f=New("Frame",{Parent=holder,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),BackgroundTransparency=1})
        New("UICorner",{Parent=f,CornerRadius=rad or UDim.new(1,0)})
        local s=New("UIStroke",{Parent=f,Color=color,Thickness=th or 1.5})
        table.insert(parts,{s,"Color"}); return f
    end
    local function dot(x,y,d) local f=line(x,y,d,d); f.UICorner.CornerRadius=UDim.new(1,0); return f end
    local function knob(x,y,d) local f=ring(x,y,d,d,1.5); f.BackgroundTransparency=0; f.BackgroundColor3=bg or T.Sidebar; return f end
    if kind=="eye" then ring(9,9,16,10,1.5); dot(9,9,4)
    elseif kind=="combat" then ring(9,9,11,11,1.5); line(9,1.5,1.5,4); line(9,16.5,1.5,4); line(1.5,9,4,1.5); line(16.5,9,4,1.5); dot(9,9,2.5)
    elseif kind=="world" then ring(9,9,16,16,1.5); ring(9,9,7,16,1.2); line(9,9,16,1.2)
    elseif kind=="view" then ring(9,7.5,16,11,1.5,UDim.new(0,2)); line(9,13.8,1.5,3); line(9,15.8,8,1.5)
    elseif kind=="configs" then for _,y in ipairs({4,9,14}) do line(9,y,16,1.5) end; knob(5,4,5); knob(12.5,9,5); knob(7,14,5)
    elseif kind=="gear" then for i=0,7 do local a=math.rad(i*45); line(9+math.cos(a)*6.3,9+math.sin(a)*6.3,3,3.5,i*45+90) end; local r=ring(9,9,10,10,2.2); r.BackgroundTransparency=0; r.BackgroundColor3=bg or T.Bg
    elseif kind=="close" then line(9,9,14,1.8,45); line(9,9,14,1.8,-45)
    elseif kind=="minimize" then line(9,9,12,1.8)
    elseif kind=="chevron" then line(7,8,6.2,1.6,45); line(11,8,6.2,1.6,-45)
    end
    local obj={Frame=holder}
    function obj:SetColor(c,t) for _,p in ipairs(parts) do if t then Tween(p[1],t,{[p[2]]=c}) else p[1][p[2]]=c end end end
    return obj
end

local Old=PlayerGui:FindFirstChild("SpectraUI"); if Old then Old:Destroy() end
local Gui=New("ScreenGui",{Name="SpectraUI",ResetOnSpawn=false,IgnoreGuiInset=true,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,Parent=PlayerGui})
local Holder=New("Frame",{Parent=Gui,AnchorPoint=Vector2.new(.5,0),Position=UDim2.new(.5,0,.5,-H/2),Size=UDim2.fromOffset(W,H),BackgroundTransparency=1})
local Scale=New("UIScale",{Parent=Holder,Scale=.88})
local Shadows={}
for i=1,4 do
    local s=New("Frame",{Parent=Holder,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.new(.5,0,.5,5),Size=UDim2.new(1,i*9,1,i*9),BackgroundColor3=Color3.new(0,0,0),BackgroundTransparency=1,ZIndex=0},{Corner(10+i*4)})
    Shadows[i]={s,.76+i*.055}
end
local Main=New("CanvasGroup",{Parent=Holder,Size=UDim2.fromScale(1,1),BackgroundColor3=T.Bg,GroupTransparency=1,ZIndex=1},{Corner(8)})
local Outline=New("Frame",{Parent=Holder,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=5},{Corner(8)})
local OutlineStroke=Stroke(T.Stroke,1,1); OutlineStroke.Parent=Outline

local Overlay=New("Frame",{Parent=Main,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=50})
local Blocker=New("TextButton",{Parent=Overlay,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Text="",Visible=false,ZIndex=1})
local ActivePopup
local function ClosePopup()
    if not ActivePopup then return end
    local p=ActivePopup; ActivePopup=nil
    Blocker.Visible=false
    if p.onClose then p.onClose() end
    Tween(p.frame,.16,{Size=UDim2.fromOffset(p.w,0),BackgroundTransparency=1},Enum.EasingStyle.Quad,Enum.EasingDirection.In)
    Tween(p.stroke,.16,{Transparency=1})
    task.delay(.17,function() p.frame:Destroy() end)
end
Blocker.MouseButton1Click:Connect(ClosePopup)

local function OpenPopup(anchor,w,h,build,onClose)
    ClosePopup()
    local s=Scale.Scale
    local rel=(anchor.AbsolutePosition-Main.AbsolutePosition)/s
    local aSize=anchor.AbsoluteSize/s
    local x=math.clamp(rel.X+aSize.X-w,8,W-w-8)
    local below=rel.Y+aSize.Y+4
    local up=below+h>H-8
    local frame=New("Frame",{Parent=Overlay,ZIndex=2,ClipsDescendants=true,AnchorPoint=Vector2.new(0,up and 1 or 0),
        Position=UDim2.fromOffset(x,up and (rel.Y-4) or below),Size=UDim2.fromOffset(w,0),BackgroundColor3=T.Panel},{
        Corner(6),New("UIPadding",{PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4),PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)})})
    local st=Stroke(T.Stroke); st.Parent=frame
    build(frame,ClosePopup)
    Blocker.Visible=true
    ActivePopup={frame=frame,w=w,onClose=onClose,stroke=st}
    Tween(frame,.3,{Size=UDim2.fromOffset(w,h)})
end

local function MakeRow(parent,text,order,height)
    local row=New("Frame",{Parent=parent,LayoutOrder=order,Size=UDim2.new(1,0,0,height or 30),BackgroundColor3=T.Row,BackgroundTransparency=1},{Corner(5)})
    local lbl=Label({Parent=row,Position=UDim2.fromOffset(8,0),Size=UDim2.new(.6,0,1,0),Text=text})
    local right=New("Frame",{Parent=row,BackgroundTransparency=1,AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,-8,.5,0),Size=UDim2.new(.6,0,1,0)})
    New("UIListLayout",{Parent=right,FillDirection=Enum.FillDirection.Horizontal,HorizontalAlignment=Enum.HorizontalAlignment.Right,VerticalAlignment=Enum.VerticalAlignment.Center,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,10)})
    row.MouseEnter:Connect(function() Tween(row,.2,{BackgroundTransparency=0}); Tween(lbl,.2,{Position=UDim2.fromOffset(11,0)}) end)
    row.MouseLeave:Connect(function() Tween(row,.25,{BackgroundTransparency=1}); Tween(lbl,.25,{Position=UDim2.fromOffset(8,0)}) end)
    return row,right
end

local function MakeToggle(parent,default,callback)
    local state=default and true or false
    local btn=New("TextButton",{Parent=parent,LayoutOrder=10,AutoButtonColor=false,Text="",Size=UDim2.fromOffset(32,17),BackgroundColor3=state and T.Accent or T.Off},{Corner("full")})
    local st=Stroke(state and T.Accent or T.Stroke,1,state and .35 or 0); st.Parent=btn
    local knob=New("Frame",{Parent=btn,AnchorPoint=Vector2.new(0,.5),Position=state and UDim2.new(1,-15,.5,0) or UDim2.new(0,2,.5,0),Size=UDim2.fromOffset(13,13),BackgroundColor3=state and T.White or T.Sub},{Corner("full")})
    local function set(v,silent)
        state=v
        Tween(btn,.25,{BackgroundColor3=v and T.Accent or T.Off})
        Tween(st,.25,{Color=v and T.Accent or T.Stroke,Transparency=v and .35 or 0})
        Tween(knob,.4,{Position=v and UDim2.new(1,-15,.5,0) or UDim2.new(0,2,.5,0),BackgroundColor3=v and T.White or T.Sub},Enum.EasingStyle.Back)
        if not silent and callback then task.spawn(callback,v) end
    end
    btn.MouseButton1Click:Connect(function() set(not state) end)
    return {Set=set,Get=function() return state end}
end

local function MakeDropdown(parent,getOptions,default,callback)
    local value=default or (getOptions()[1] or "Any")
    local b=New("TextButton",{Parent=parent,LayoutOrder=5,AutoButtonColor=false,Text="",Size=UDim2.fromOffset(0,22),AutomaticSize=Enum.AutomaticSize.X,BackgroundColor3=T.Panel,BackgroundTransparency=1},{Corner(5),New("UIPadding",{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,4)})})
    local st=Stroke(T.Stroke,1,1); st.Parent=b
    New("UIListLayout",{Parent=b,FillDirection=Enum.FillDirection.Horizontal,VerticalAlignment=Enum.VerticalAlignment.Center,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,3)})
    local txt=Label({Parent=b,LayoutOrder=1,Size=UDim2.fromOffset(0,22),AutomaticSize=Enum.AutomaticSize.X,TextSize=11,TextColor3=T.Sub,Text=tostring(value)})
    local chevHolder=New("Frame",{Parent=b,LayoutOrder=2,Size=UDim2.fromOffset(14,14),BackgroundTransparency=1})
    local chev=MakeIcon("chevron",chevHolder,T.Sub,14)
    b.MouseButton1Click:Connect(function()
        local options=getOptions()
        Tween(chev.Frame,.3,{Rotation=180}); chev:SetColor(T.Accent,.2)
        Tween(txt,.2,{TextColor3=T.Text})
        OpenPopup(b,math.max(160,b.AbsoluteSize.X),math.min(#options*24+8,200),function(pop,close)
            local scroll=New("ScrollingFrame",{Parent=pop,Size=UDim2.new(1,0,1,0),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=2,ScrollBarImageColor3=T.Accent,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y})
            New("UIListLayout",{Parent=scroll,SortOrder=Enum.SortOrder.LayoutOrder})
            for i,opt in ipairs(options) do
                local sel=(opt==value)
                local ob=New("TextButton",{Parent=scroll,LayoutOrder=i,AutoButtonColor=false,Text="",Size=UDim2.new(1,0,0,24),BackgroundColor3=T.Row,BackgroundTransparency=1},{Corner(4)})
                local ol=Label({Parent=ob,Position=UDim2.fromOffset(sel and 18 or 10,0),Size=UDim2.new(1,-12,1,0),TextSize=12,Text=tostring(opt),TextColor3=sel and T.Accent or T.Text})
                local baseX=sel and 18 or 10
                ob.MouseEnter:Connect(function() Tween(ob,.15,{BackgroundTransparency=0}); Tween(ol,.2,{Position=UDim2.fromOffset(baseX+4,0)}) end)
                ob.MouseLeave:Connect(function() Tween(ob,.15,{BackgroundTransparency=1}); Tween(ol,.2,{Position=UDim2.fromOffset(baseX,0)}) end)
                ob.MouseButton1Click:Connect(function()
                    value=opt; txt.Text=tostring(opt); close()
                    if callback then task.spawn(callback,opt) end
                end)
            end
        end,function()
            Tween(chev.Frame,.3,{Rotation=0}); chev:SetColor(T.Sub,.2); Tween(txt,.2,{TextColor3=T.Sub})
        end)
    end)
    return {Get=function() return value end,Set=function(v) value=v; txt.Text=tostring(v) end}
end

local function MakeSlider(container,text,min,max,default,suffix,callback,order)
    local row=New("Frame",{Parent=container,LayoutOrder=order,Size=UDim2.new(1,0,0,46),BackgroundColor3=T.Row,BackgroundTransparency=1},{Corner(5)})
    Label({Parent=row,Position=UDim2.fromOffset(8,4),Size=UDim2.new(1,-70,0,20),Text=text})
    local valLbl=Label({Parent=row,AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-8,0,4),Size=UDim2.fromOffset(60,20),TextXAlignment=Enum.TextXAlignment.Right,Font=T.Bold,TextSize=12,TextColor3=T.Accent,Text=""})
    local hit=New("TextButton",{Parent=row,AutoButtonColor=false,Text="",BackgroundTransparency=1,Position=UDim2.new(0,8,0,24),Size=UDim2.new(1,-16,0,16)})
    local track=New("Frame",{Parent=hit,AnchorPoint=Vector2.new(0,.5),Position=UDim2.fromScale(0,.5),Size=UDim2.new(1,0,0,4),BackgroundColor3=T.Off,BorderSizePixel=0},{Corner("full")})
    local fill=New("Frame",{Parent=track,Size=UDim2.fromScale(0,1),BackgroundColor3=T.Accent,BorderSizePixel=0},{Corner("full")})
    local knob=New("Frame",{Parent=track,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(0,.5),Size=UDim2.fromOffset(12,12),BackgroundColor3=T.White},{Corner("full"),Stroke(T.Accent,2)})
    local value
    local function set(v,silent)
        v=math.clamp(math.floor(v+.5),min,max)
        if v==value then return end
        value=v
        local p=(v-min)/(max-min)
        Tween(fill,.12,{Size=UDim2.fromScale(p,1)})
        Tween(knob,.12,{Position=UDim2.fromScale(p,.5)})
        valLbl.Text=tostring(v)..(suffix or "")
        if not silent and callback then task.spawn(callback,v) end
    end
    set(default or min,true)
    local dragging=false
    local function fromX(x) set(min+math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)*(max-min)) end
    hit.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            dragging=true; Tween(knob,.2,{Size=UDim2.fromOffset(16,16)},Enum.EasingStyle.Back); fromX(i.Position.X)
        end
    end)
    table.insert(Conns,UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then fromX(i.Position.X) end
    end))
    table.insert(Conns,UserInputService.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch) then
            dragging=false; Tween(knob,.2,{Size=UDim2.fromOffset(12,12)})
        end
    end))
    row.MouseEnter:Connect(function() Tween(row,.2,{BackgroundTransparency=0}) end)
    row.MouseLeave:Connect(function() Tween(row,.25,{BackgroundTransparency=1}) end)
    return {Set=set,Get=function() return value end}
end

local function MakeButton(container,text,callback,order)
    local b=New("TextButton",{Parent=container,LayoutOrder=order,AutoButtonColor=false,Text="",ClipsDescendants=true,Size=UDim2.new(1,0,0,30),BackgroundColor3=T.Row},{Corner(6)})
    local st=Stroke(T.Stroke); st.Parent=b
    local l=Label({Parent=b,Size=UDim2.fromScale(1,1),TextXAlignment=Enum.TextXAlignment.Center,Font=T.Medium,TextSize=12,Text=text})
    b.MouseEnter:Connect(function() Tween(st,.2,{Color=T.Accent}); Tween(l,.2,{TextColor3=T.White}) end)
    b.MouseLeave:Connect(function() Tween(st,.2,{Color=T.Stroke}); Tween(l,.2,{TextColor3=T.Text}) end)
    b.MouseButton1Click:Connect(function() if callback then task.spawn(callback) end end)
end

local function SectionAPI(items)
    assert(typeof(items) == "Instance", "SectionAPI: items must be Instance")
    local S,n={},0
    local function o() n+=1; return n end
    function S:Toggle(text,default,opt)
        opt=opt or {}
        local _,right=MakeRow(items,text,o())
        return MakeToggle(right,default,opt.Callback)
    end
    function S:Dropdown(text,getOptions,default,cb)
        local _,right=MakeRow(items,text,o())
        return MakeDropdown(right,getOptions,default,cb)
    end
    function S:Slider(text,min,max,def,suffix,cb) return MakeSlider(items,text,min,max,def,suffix,cb,o()) end
    function S:Button(text,cb) return MakeButton(items,text,cb,o()) end
    function S:Holder(height) return New("Frame",{Parent=items,LayoutOrder=o(),Size=UDim2.new(1,0,0,height),BackgroundTransparency=1}) end
    return S
end

local Sidebar=New("Frame",{Parent=Main,Size=UDim2.new(0,SIDE,1,0),BackgroundColor3=T.Sidebar,BorderSizePixel=0})
New("Frame",{Parent=Sidebar,AnchorPoint=Vector2.new(1,0),Position=UDim2.fromScale(1,0),Size=UDim2.new(0,1,1,0),BackgroundColor3=T.Stroke,BorderSizePixel=0})
local LogoArea=New("Frame",{Parent=Sidebar,Size=UDim2.new(1,0,0,78),BackgroundTransparency=1})
local LogoPulse=New("Frame",{Parent=LogoArea,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(31,33),Size=UDim2.fromOffset(34,34),BackgroundTransparency=1},{Corner("full"),Stroke(T.Accent,1.5,1)})
local Logo=New("Frame",{Parent=LogoArea,Position=UDim2.fromOffset(14,16),Size=UDim2.fromOffset(34,34),BackgroundColor3=T.White},{Corner("full"),New("UIGradient",{Rotation=45,Color=ColorSequence.new(Color3.fromRGB(255,75,105),Color3.fromRGB(140,12,36))})})
Seg(Logo,13.5,16.5,17,3,-65); Seg(Logo,20.5,16.5,17,3,65); Seg(Logo,17,21,7,2.5,0)
Label({Parent=LogoArea,Position=UDim2.fromOffset(56,15),Size=UDim2.fromOffset(110,16),RichText=true,Font=T.Bold,TextSize=15,Text='<font color="#EB2646">ASTRA</font>  HUB'})
Label({Parent=LogoArea,Position=UDim2.fromOffset(56,32),Size=UDim2.fromOffset(110,10),Font=T.Medium,TextSize=8,TextColor3=T.Sub,Text="A HERO'S DESTINY"})
New("Frame",{Parent=LogoArea,Position=UDim2.fromOffset(56,46),Size=UDim2.fromOffset(0,13),AutomaticSize=Enum.AutomaticSize.X,BackgroundColor3=T.AccentDim},{Corner(3),New("UIPadding",{PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)}),Label({Size=UDim2.fromScale(0,1),AutomaticSize=Enum.AutomaticSize.X,Font=T.Bold,TextSize=8,TextColor3=Color3.fromRGB(255,170,185),Text="BUILD v31  |  QUEST STRICT"})})
New("Frame",{Parent=Sidebar,Position=UDim2.fromOffset(14,78),Size=UDim2.new(1,-28,0,1),BackgroundColor3=T.Stroke,BorderSizePixel=0})
task.spawn(function()
    while Gui.Parent do
        LogoPulse.Size=UDim2.fromOffset(34,34)
        LogoPulse.UIStroke.Transparency=.1
        Tween(LogoPulse,1.6,{Size=UDim2.fromOffset(54,54)},Enum.EasingStyle.Quad)
        Tween(LogoPulse.UIStroke,1.6,{Transparency=1},Enum.EasingStyle.Quad)
        task.wait(2.4)
    end
end)
local TabHolder=New("Frame",{Parent=Sidebar,Position=UDim2.fromOffset(0,92),Size=UDim2.new(1,0,1,-130),BackgroundTransparency=1})
local Highlight=New("Frame",{Parent=TabHolder,Position=UDim2.fromOffset(8,0),Size=UDim2.new(1,-16,0,34),BackgroundColor3=T.Row},{Corner(6),New("UIGradient",{Transparency=NumberSequence.new(0,.85)})})
local Indicator=New("Frame",{Parent=TabHolder,AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,0,0,7),Size=UDim2.fromOffset(3,20),BackgroundColor3=T.Accent,BorderSizePixel=0,ZIndex=3},{Corner(2),Stroke(T.Accent,2,.7)})
Label({Parent=Sidebar,AnchorPoint=Vector2.new(0,1),Position=UDim2.new(0,14,1,-12),Size=UDim2.new(1,-20,0,10),TextSize=8,Font=T.Medium,TextColor3=T.Dim,Text="VERSION 31.0  ·  SPECTRA"})

local Content=New("Frame",{Parent=Main,Position=UDim2.fromOffset(SIDE,0),Size=UDim2.new(1,-SIDE,1,0),BackgroundTransparency=1})
local TopBar=New("Frame",{Parent=Content,Size=UDim2.new(1,0,0,44),BackgroundTransparency=1})
local Title=Label({Parent=TopBar,Position=UDim2.fromOffset(18,0),Size=UDim2.new(1,-100,1,0),Font=T.Bold,TextSize=15,Text=""})
local function TopButton(kind,xOff,hoverColor)
    local b=New("TextButton",{Parent=TopBar,AnchorPoint=Vector2.new(1,.5),Position=UDim2.new(1,xOff,.5,0),Size=UDim2.fromOffset(26,26),BackgroundColor3=hoverColor,BackgroundTransparency=1,Text="",AutoButtonColor=false},{Corner(6)})
    local ic=MakeIcon(kind,b,T.Sub,14)
    ic.Frame.AnchorPoint=Vector2.new(.5,.5); ic.Frame.Position=UDim2.fromScale(.5,.5)
    b.MouseEnter:Connect(function() Tween(b,.2,{BackgroundTransparency=0}); ic:SetColor(T.White,.2) if kind=="close" then Tween(ic.Frame,.35,{Rotation=90}) end end)
    b.MouseLeave:Connect(function() Tween(b,.2,{BackgroundTransparency=1}); ic:SetColor(T.Sub,.2) if kind=="close" then Tween(ic.Frame,.35,{Rotation=0}) end end)
    return b
end
local CloseBtn=TopButton("close",-12,T.Accent)
local MinBtn=TopButton("minimize",-42,T.Row)
local Pages=New("Frame",{Parent=Content,Position=UDim2.fromOffset(0,44),Size=UDim2.new(1,0,1,-44),BackgroundTransparency=1})
local Window,Tabs,Current={},{},nil

local function NewColumn(page,side)
    return New("ScrollingFrame",{Parent=page,Position=side==1 and UDim2.fromOffset(16,0) or UDim2.new(.5,6,0,0),Size=UDim2.new(.5,-22,1,-10),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=2,ScrollBarImageColor3=T.Accent,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollingDirection=Enum.ScrollingDirection.Y},{
        New("UIListLayout",{Padding=UDim.new(0,14),SortOrder=Enum.SortOrder.LayoutOrder}),
        New("UIPadding",{PaddingRight=UDim.new(0,6),PaddingBottom=UDim.new(0,10)})})
end

function Window:Select(tab)
    if Current==tab then return end
    ClosePopup()
    local old=Current; Current=tab
    if old then
        old.Icon:SetColor(T.Sub,.25)
        Tween(old.Label,.25,{TextColor3=T.Sub,Position=UDim2.fromOffset(48,0)})
        local op=old.Page
        Tween(op,.15,{GroupTransparency=1,Position=UDim2.fromOffset(0,-6)}).Completed:Connect(function()
            if Current~=old then op.Visible=false end
        end)
    end
    tab.Icon:SetColor(T.White,.25)
    Tween(tab.Label,.25,{TextColor3=T.White,Position=UDim2.fromOffset(52,0)})
    local y=(tab.Index-1)*38
    Tween(Highlight,.4,{Position=UDim2.fromOffset(8,y)})
    Tween(Indicator,.45,{Position=UDim2.new(1,0,0,y+7)},Enum.EasingStyle.Back)
    Tween(Title,.12,{TextTransparency=1}).Completed:Connect(function()
        Title.Text=Current and Current.Name or ""
        Tween(Title,.25,{TextTransparency=0})
    end)
    local p=tab.Page
    p.Visible=true; p.GroupTransparency=1; p.Position=UDim2.fromOffset(0,12)
    Tween(p,.4,{GroupTransparency=0,Position=UDim2.fromOffset(0,0)},nil,nil,.06)
end

function Window:AddTab(name,icon)
    local i=#Tabs+1
    local btn=New("TextButton",{Parent=TabHolder,AutoButtonColor=false,Text="",BackgroundTransparency=1,Position=UDim2.fromOffset(0,(i-1)*38),Size=UDim2.new(1,0,0,34),ZIndex=2})
    local ic=MakeIcon(icon,btn,T.Sub,16,T.Sidebar)
    ic.Frame.AnchorPoint=Vector2.new(0,.5); ic.Frame.Position=UDim2.new(0,20,.5,0)
    local lbl=Label({Parent=btn,Position=UDim2.fromOffset(48,0),Size=UDim2.new(1,-48,1,0),Font=T.Medium,TextSize=13,TextColor3=T.Sub,Text=name})
    local page=New("CanvasGroup",{Parent=Pages,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false,GroupTransparency=1})
    local tab={Name=name,Button=btn,Icon=ic,Label=lbl,Page=page,Index=i}
    tab.LeftCol,tab.RightCol=NewColumn(page,1),NewColumn(page,2)
    function tab:Section(side,title)
        local col=(side=="Right") and tab.RightCol or tab.LeftCol
        local sec=New("Frame",{Parent=col,LayoutOrder=#col:GetChildren(),Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1})
        New("UIListLayout",{Parent=sec,Padding=UDim.new(0,2),SortOrder=Enum.SortOrder.LayoutOrder})
        Label({Parent=sec,LayoutOrder=0,Size=UDim2.new(1,0,0,24),Font=T.Medium,TextSize=12,TextColor3=T.Sub,Text=title})
        return SectionAPI(sec)
    end
    btn.MouseButton1Click:Connect(function() Window:Select(tab) end)
    table.insert(Tabs,tab)
    if not Current then Window:Select(tab) end
    return tab
end

local dragging,dragStart,startPos=false,nil,nil
local function HookDrag(obj)
    obj.InputBegan:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
            dragging,dragStart,startPos=true,input.Position,Holder.Position
            input.Changed:Connect(function()
                if input.UserInputState==Enum.UserInputState.End then dragging=false end
            end)
        end
    end)
end
HookDrag(LogoArea); HookDrag(TopBar)
table.insert(Conns,UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local d=input.Position-dragStart
        Tween(Holder,.14,{Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+d.X,startPos.Y.Scale,startPos.Y.Offset+d.Y)},Enum.EasingStyle.Quad)
    end
end))

local Visible,Minimized=false,false
local function SetVisible(v)
    Visible=v
    if v then
        Holder.Visible=true
        Tween(Scale,.5,{Scale=1},Enum.EasingStyle.Back)
        Tween(Main,.3,{GroupTransparency=0})
        Tween(OutlineStroke,.3,{Transparency=0})
        for _,s in ipairs(Shadows) do Tween(s[1],.45,{BackgroundTransparency=s[2]}) end
    else
        ClosePopup()
        Tween(Scale,.25,{Scale=.9},Enum.EasingStyle.Quad,Enum.EasingDirection.In)
        Tween(Main,.22,{GroupTransparency=1})
        Tween(OutlineStroke,.22,{Transparency=1})
        for _,s in ipairs(Shadows) do Tween(s[1],.22,{BackgroundTransparency=1}) end
        task.delay(.26,function() if not Visible then Holder.Visible=false end end)
    end
end
MinBtn.MouseButton1Click:Connect(function()
    Minimized=not Minimized; ClosePopup()
    Tween(Holder,.45,{Size=Minimized and UDim2.fromOffset(W,78) or UDim2.fromOffset(W,H)})
end)
CloseBtn.MouseButton1Click:Connect(function()
    SetVisible(false)
    task.delay(.3,function()
        for _,c in ipairs(Conns) do c:Disconnect() end
        Gui:Destroy()
    end)
end)
table.insert(Conns,UserInputService.InputBegan:Connect(function(input,gp)
    if gp then return end
    if input.KeyCode==T.ToggleKey then SetVisible(not Visible) end
end))

local FarmTab=Window:AddTab("Farm","combat")
local MobTab=Window:AddTab("Mob / Boss","view")
local SkillTab=Window:AddTab("Skills","eye")
local InfoTab=Window:AddTab("Info","configs")

local farm=FarmTab:Section("Left","Auto Farm")
farm:Toggle("Auto Quest",false,{Callback=function(v)
    Hub.Flags.AutoQuest=v
    if v then task.spawn(function() task.wait(0.3); fireQuest() end) end
end})
farm:Dropdown("Quest ID",function()
    local opts={} for i=1,30 do table.insert(opts,"GetQuest "..i) end return opts
end,"GetQuest 1",function(opt) Hub.Flags.QuestIdx=tonumber(opt:match("%d+")) or 1 end)
farm:Dropdown("Quest Mode",function() return {"Sequential","Fixed"} end,"Sequential",function(opt) Hub.Flags.QuestMode=opt end)
farm:Toggle("Auto Farm Mobs",false,{Callback=function(v) Hub.Flags.AutoFarm=v end})
farm:Toggle("Bring Mobs",false,{Callback=function(v) Hub.Flags.BringMobs=v end})
farm:Toggle("Auto Punch",false,{Callback=function(v) Hub.Flags.AutoPunch=v end})
farm:Toggle("Auto Skills (Q/E/R/C)",false,{Callback=function(v) Hub.Flags.AutoSkills=v end})
farm:Slider("WalkSpeed",16,300,16,"",function(v) Hub.Flags.WalkSpeed=v end)

local farmAct=FarmTab:Section("Right","Actions")
farmAct:Button("Open Quest Now",function() fireQuest(); print("[Astra] Quest fired:", Hub.Flags.QuestIdx) end)
farmAct:Button("Attack Nearest Once",function()
    local m=findFarmMob()
    if m then punchAt(m); print("[Astra] Punched", m.Name) end
end)
farmAct:Button("Use Skills Once",function() useSkills() end)

local mobSec=MobTab:Section("Left","Target")
mobSec:Dropdown("Target Mob (Normal)",function()
    local mobs=mobNames(true)
    local opts={"Any"}
    for _,n in ipairs(mobs) do table.insert(opts,n) end
    return opts
end,"Any",function(opt) Hub.Flags.MobName=(opt=="Any") and "" or opt end)
mobSec:Dropdown("Target Boss",function()
    local mobs,bosses=mobNames(true)
    local opts={"None"}
    for _,n in ipairs(bosses) do table.insert(opts,n) end
    return opts
end,"None",function(opt) if opt~="None" then Hub.Flags.MobName=opt end end)
mobSec:Button("Refresh Mob List",function()
    local mobs,bosses=mobNames(true)
    skillBtnCache = {}
    print("[Astra] Mobs:"..#mobs.." Bosses:"..#bosses)
end)

local warpSec=MobTab:Section("Right","Warp Settings")
warpSec:Dropdown("Warp Direction",function()
    return {"Front","Back","Left","Right","Above","Below"}
end,"Front",function(opt) Hub.Flags.Direction=opt end)
warpSec:Slider("Standoff Distance",3,100,8," studs",function(v) Hub.Flags.MeleeRange=v end)

local sk=SkillTab:Section("Left","Auto Skill")
sk:Toggle("Auto Skills Loop",false,{Callback=function(v) Hub.Flags.AutoSkills=v end})
sk:Slider("Skill Delay",0.1,3,0.8,"s",function(v) Hub.Flags.SkillDelay=v end)
sk:Dropdown("Skill Method",function() return {"Key Press","GUI Click","Both"} end,"Key Press",function(opt) Hub.Flags.SkillMethod=opt end)
sk:Toggle("Skill Debug",false,{Callback=function(v) Hub.Flags.SkillDebug=v end})

local picker=SkillTab:Section("Right","Pick Skills")
for i = 1, 4 do
    picker:Toggle("Use Skill " .. i .. " (" .. SKILL_KEYS[i] .. ")", true, {Callback=function(v)
        Hub.Flags.UseSkill[i] = v
    end})
end

local infoSec=InfoTab:Section("Left","Status")
local statusLbl=Label({Parent=infoSec:Holder(130),Position=UDim2.fromOffset(0,0),Size=UDim2.new(1,0,0,130),TextSize=12,TextColor3=T.Sub,Text="Loading...",TextWrapped=true})
task.spawn(function()
    while Hub.Running do
        local _, _, hum = getChar()
        local qa = questActive()
        local qt = questTarget()
        local mob, filter = findFarmMob()
        statusLbl.Text = string.format("HP: %d/%d  WS: %d\nQuest Active: %s\nQuest Target: '%s'\nFarm Target: %s\nMob Found: %s\nMethod: %s",
            hum and hum.Health or 0, hum and hum.MaxHealth or 0, hum and hum.WalkSpeed or 0,
            qa and "YES" or "NO",
            qt ~= "" and qt or "-",
            filter or "-",
            mob and mob.Name or "NONE",
            Hub.Flags.SkillMethod or "?")
        task.wait(1)
    end
end)

local debugSec=InfoTab:Section("Right","Debug")
debugSec:Button("Show State (log)",function()
    print("=== STATE ===")
    print("MeleeRange:", Hub.Flags.MeleeRange, "Direction:", Hub.Flags.Direction)
    print("SkillMethod:", Hub.Flags.SkillMethod, "SkillDelay:", Hub.Flags.SkillDelay)
    print("MobName:", Hub.Flags.MobName ~= "" and Hub.Flags.MobName or "Any")
    print("Quest Active:", questActive(), "Quest Target:", questTarget())
    local m, f = findFarmMob()
    print("Farm Target:", f, "Mob Found:", m and m.Name or "NONE")
    for i = 1, 4 do print("UseSkill["..i.."]:", Hub.Flags.UseSkill[i]) end
    for _, k in ipairs(SKILL_KEYS) do
        local b = findSkillButton(k)
        print("Btn", k, ":", b and b:GetFullName() or "NOT FOUND")
    end
end)

SetVisible(true)
return {Conns=Conns}
end)

if not uiOk then
    warn("[Astra v31] UI ERROR: " .. tostring(uiErr))
    print(debug.traceback())
else
    print("[Astra v31] UI OK — Ready")
end

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    pcall(function()
        local g = PlayerGui:FindFirstChild("SpectraUI")
        if g then g:Destroy() end
    end)
end
