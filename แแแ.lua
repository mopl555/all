-- Astra Farm v29 — Verbal Hub 4 tabs + Standoff + Skill Method + Bug fixes
print("[Astra v29] === STARTING ===")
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
local Lighting         = game:GetService("Lighting")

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
print("[Astra v29] Combat:", CombatEvent, "Quest:", QuestRemote)

--==== SKILL KEYS ====
local SKILL_KEYS = { "Q", "E", "R", "C" }

local function pressSkillKey(keyName)
    pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode[keyName], false, game)
        task.wait(0.05)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode[keyName], false, game)
    end)
end

-- cache findSkillButton (bug fix: สแกน PlayerGui ทุกครั้งช้ามาก)
local skillBtnCache = {}
local function findSkillButton(keyLabel, forceRefresh)
    if not forceRefresh and skillBtnCache[keyLabel] and skillBtnCache[keyLabel].Parent then
        return skillBtnCache[keyLabel]
    end
    for _, d in ipairs(PlayerGui:GetDescendants()) do
        if d:IsA("GuiButton") then
            local direct = (d.Text or ""):upper()
            if direct == keyLabel then
                skillBtnCache[keyLabel] = d
                return d
            end
            for _, child in ipairs(d:GetDescendants()) do
                if child:IsA("TextLabel") then
                    if (child.Text or ""):upper() == keyLabel then
                        skillBtnCache[keyLabel] = d
                        return d
                    end
                end
            end
        end
    end
    return nil
end

local function clickButton(btn)
    if not btn then return false end
    local fired = false
    if firesignal then
        pcall(function() firesignal(btn.MouseButton1Click) end)
        fired = true
    end
    if getconnections then
        local ok, conns = pcall(getconnections, btn.MouseButton1Click)
        if ok and conns then
            for _, c in ipairs(conns) do
                pcall(function() c:Fire() end)
                fired = true
            end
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
                    if Hub.Flags.SkillDebug then print("[Skill] clicked:", key, btn:GetFullName()) end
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

--==== Helpers ====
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
    if progress and goal then
        return progress.Value < goal.Value
    end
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

local function nearestMob(filter)
    local _, hrp = getChar()
    if not hrp then return nil end
    local best, bestD = nil, math.huge
    for _, m in ipairs(scanMobs()) do
        if filter == "" or m.Name == filter then
            local mh = m:FindFirstChild("HumanoidRootPart")
            if mh then
                local d = (mh.Position - hrp.Position).Magnitude
                if d < bestD then best, bestD = m, d end
            end
        end
    end
    return best, bestD
end

local function findFarmMob()
    local qt = questTarget()
    local qActive = questActive()
    if qActive and qt ~= "" and qt ~= "None" then
        local m = nearestMob(qt)
        if m then return m, "Quest: " .. qt end
        return nil, "Waiting for quest mob: " .. qt
    end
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
        CombatEvent:FireServer("Punch", "Left",
            p.X, p.Y, p.Z, l.X, l.Y, l.Z, u.X, u.Y, u.Z, r.X, r.Y, r.Z)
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

--==== Loops ====
table.insert(Hub.Conns, RunService.Heartbeat:Connect(function()
    local _, _, hum = getChar()
    if hum and Hub.Flags.WalkSpeed then hum.WalkSpeed = Hub.Flags.WalkSpeed end
end))

-- Auto Quest (bug fix: guard กัน task.delay ซ้อน)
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

-- Auto Farm (ใช้ Standoff + Direction)
local lastFarmLog = 0
task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoFarm then
            pcall(function()
                local _, hrp = getChar()
                if hrp then
                    local mob, filter = findFarmMob()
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
                        if tn == "" or m.Name == tn then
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

-- Auto Skills (bug fix: guard loop)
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

--====================================================================
-- VERBAL HUB UI (4 tabs)
--====================================================================
local uiOk, uiErr = pcall(function()
local T = {
    Glass=Color3.fromRGB(186,192,184), Side=Color3.fromRGB(66,58,74),
    Nav1=Color3.fromRGB(98,90,106), Nav2=Color3.fromRGB(62,55,70),
    Panel1=Color3.fromRGB(82,74,90), Panel2=Color3.fromRGB(150,116,138),
    Bar=Color3.fromRGB(76,68,84), Card=Color3.fromRGB(10,9,13),
    Dark=Color3.fromRGB(32,28,38), Text=Color3.fromRGB(245,243,250),
    Sub=Color3.fromRGB(196,190,206), Dim=Color3.fromRGB(150,144,160),
    Green=Color3.fromRGB(70,255,120), Purple=Color3.fromRGB(122,92,230),
    Red=Color3.fromRGB(214,58,68), Orange=Color3.fromRGB(255,176,40),
    Pink=Color3.fromRGB(255,80,170), Yellow=Color3.fromRGB(255,214,60),
    White=Color3.new(1,1,1),
}
local Bold, Medium, Regular = Enum.Font.GothamBold, Enum.Font.GothamMedium, Enum.Font.Gotham

local function new(class, props, children)
    local o = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do if k == "Parent" then parent = v else o[k] = v end end
    for _, c in ipairs(children or {}) do c.Parent = o end
    if parent then o.Parent = parent end
    return o
end
local function corner(r) return new("UICorner", {CornerRadius = UDim.new(0, r)}) end
local function stroke(color, th, tr)
    return new("UIStroke", {Color = color, Thickness = th or 1, Transparency = tr or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
end
local function gradient(c1, c2, rot) return new("UIGradient", {Color = ColorSequence.new(c1, c2), Rotation = rot or 90}) end
local function tween(o, t, props, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
    tw:Play(); return tw
end
local function mkLabel(parent, txt, size, color, font, props)
    local l = new("TextLabel", {BackgroundTransparency = 1, Text = txt, TextSize = size,
        TextColor3 = color or T.Text, Font = font or Regular, TextXAlignment = Enum.TextXAlignment.Left,
        Size = UDim2.fromOffset(260, size + 6), Parent = parent})
    for k, v in pairs(props or {}) do l[k] = v end
    return l
end

-- Icons (ย่อ)
local D = {}
local function S(c) return c:GetAttribute("S") or 1 end
function D.line(c,k,x1,y1,x2,y2,th)
    th=th or 2; local dx,dy=x2-x1,y2-y1; local len=math.sqrt(dx*dx+dy*dy)
    return new("Frame",{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,BackgroundColor3=k,
        Position=UDim2.fromScale(((x1+x2)/2)/24,((y1+y2)/2)/24),Size=UDim2.fromScale((len+th)/24,th/24),
        Rotation=math.deg(math.atan2(dy,dx)),Parent=c},{corner(999)})
end
function D.poly(c,k,pts,th,closed)
    for i=1,#pts-1 do D.line(c,k,pts[i][1],pts[i][2],pts[i+1][1],pts[i+1][2],th) end
    if closed then D.line(c,k,pts[#pts][1],pts[#pts][2],pts[1][1],pts[1][2],th) end
end
function D.circle(c,k,cx,cy,r,th)
    th=th or 2
    local f=new("Frame",{AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1,
        Position=UDim2.fromScale(cx/24,cy/24),Size=UDim2.fromScale((2*r-th)/24,(2*r-th)/24),Parent=c},{corner(999)})
    new("UIStroke",{Color=k,Thickness=math.max(1,th*S(c)),Parent=f}); return f
end
function D.dot(c,k,cx,cy,r)
    return new("Frame",{AnchorPoint=Vector2.new(.5,.5),BorderSizePixel=0,BackgroundColor3=k,
        Position=UDim2.fromScale(cx/24,cy/24),Size=UDim2.fromScale(2*r/24,2*r/24),Parent=c},{corner(999)})
end
function D.rect(c,k,x,y,w,h,rad,th)
    th=th or 2
    local f=new("Frame",{BackgroundTransparency=1,
        Position=UDim2.fromScale((x+th/2)/24,(y+th/2)/24),Size=UDim2.fromScale((w-th)/24,(h-th)/24),Parent=c},
        {corner(math.floor((rad or 0)*S(c)))})
    new("UIStroke",{Color=k,Thickness=math.max(1,th*S(c)),Parent=f})
end
function D.box(c,k,x,y,w,h,rad)
    return new("Frame",{BorderSizePixel=0,BackgroundColor3=k,
        Position=UDim2.fromScale(x/24,y/24),Size=UDim2.fromScale(w/24,h/24),Parent=c},
        {corner(math.floor((rad or 0)*S(c)))})
end

local Icons = {}
Icons.home = function(c,k) D.poly(c,k,{{2.5,11.5},{12,3},{21.5,11.5}}); D.poly(c,k,{{5.5,9},{5.5,21},{18.5,21},{18.5,9}}); D.rect(c,k,9.8,13.5,4.4,7.5,1) end
Icons.layers = function(c,k) D.poly(c,k,{{12,3},{21,8},{12,13},{3,8}},2,true); D.poly(c,k,{{3,12.5},{12,17.5},{21,12.5}}); D.poly(c,k,{{3,16.5},{12,21.5},{21,16.5}}) end
Icons.gear = function(c,k) for i=0,7 do local a=math.rad(i*45); D.line(c,k,12+math.cos(a)*7,12+math.sin(a)*7,12+math.cos(a)*9.6,12+math.sin(a)*9.6,3.4) end; D.circle(c,k,12,12,7.2,2); D.circle(c,k,12,12,3,2) end
Icons.pulse = function(c,k) D.poly(c,k,{{2,12},{6,12},{9,5},{14,19},{17,12},{22,12}}) end
Icons.close = function(c,k) D.line(c,k,6,6,18,18,2.6); D.line(c,k,18,6,6,18,2.6) end
Icons.chevLeft = function(c,k) D.poly(c,k,{{15,5},{8,12},{15,19}},2.2) end
Icons.chevRight = function(c,k) D.poly(c,k,{{9,5},{16,12},{9,19}},2.2) end
Icons.chevDown = function(c,k) D.poly(c,k,{{5,9},{12,16},{19,9}},2.2) end
Icons.chevUp = function(c,k) D.poly(c,k,{{4,16},{12,7},{20,16}},3) end
Icons.sidebar = function(c,k) D.rect(c,k,3,4,18,16,3); D.line(c,k,9.5,5,9.5,19) end
Icons.bolt = function(c,k) D.poly(c,k,{{13,2},{5,14},{12,14},{11,22},{19,10},{12,10}},2,true) end
Icons.shield = function(c,k) D.poly(c,k,{{12,2.5},{20,5.5},{19.2,13},{12,21.5},{4.8,13},{4,5.5}},2,true) end
Icons.expand = function(c,k) D.line(c,k,14,10,20,4); D.poly(c,k,{{15,4},{20,4},{20,9}}); D.line(c,k,10,14,4,20); D.poly(c,k,{{4,15},{4,20},{9,20}}) end
Icons.compress = function(c,k) D.line(c,k,20,4,14,10); D.poly(c,k,{{14,5},{14,10},{19,10}}); D.line(c,k,4,20,10,14); D.poly(c,k,{{5,14},{10,14},{10,19}}) end
Icons.search = function(c,k) D.circle(c,k,10.5,10.5,7,2); D.line(c,k,15.5,15.5,20.5,20.5,2.4) end
Icons.chevrons = function(c,k) D.poly(c,k,{{5,6},{11,12},{5,18}}); D.poly(c,k,{{13,6},{19,12},{13,18}}) end
Icons.user = function(c,k) D.circle(c,k,12,8,4.2,2); D.poly(c,k,{{4,21},{5,16.5},{8.5,14},{15.5,14},{19,16.5},{20,21}}) end
Icons.star = function(c,k) local pts={}; for i=0,9 do local a=math.rad(-90+i*36); local r=(i%2==0) and 9.5 or 4.2; table.insert(pts,{12+math.cos(a)*r,12.8+math.sin(a)*r}) end; D.poly(c,k,pts,1.8,true) end
Icons.target = function(c,k) D.circle(c,k,12,12,9,2); D.circle(c,k,12,12,3.5,2); D.line(c,k,12,2,12,6,2.5); D.line(c,k,12,18,12,22,2.5); D.line(c,k,2,12,6,12,2.5); D.line(c,k,18,12,22,12,2.5) end

local function icon(name, parent, size, color, pos)
    local c = new("Frame", {Name = "Icon_"..name, BackgroundTransparency = 1,
        Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), Parent = parent})
    c:SetAttribute("S", size/24)
    if Icons[name] then Icons[name](c, color or T.Text) end
    return c
end

local GuiParent
do
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then GuiParent = hui
    else
        local ok2 = pcall(function() local f = Instance.new("Folder"); f.Parent = game:GetService("CoreGui"); f:Destroy() end)
        if ok2 then GuiParent = game:GetService("CoreGui") else GuiParent = PlayerGui end
    end
end
local Old = GuiParent:FindFirstChild("VerbalHubUI")
if Old then Old:Destroy() end

local Gui = new("ScreenGui", {Name = "VerbalHubUI", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999, Parent = GuiParent})

local ToastHolder = new("Frame", {AnchorPoint = Vector2.new(1,1), Position = UDim2.new(1,-20,1,-20),
    Size = UDim2.fromOffset(290,400), BackgroundTransparency = 1, Parent = Gui},
    {new("UIListLayout", {VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0,8), SortOrder = Enum.SortOrder.LayoutOrder})})
local function notify(title, msg, col)
    col = col or T.Green
    local holder = new("Frame", {Size = UDim2.fromOffset(290,64), BackgroundTransparency = 1, Parent = ToastHolder})
    local f = new("Frame", {Position = UDim2.fromOffset(320,0), Size = UDim2.fromScale(1,1),
        BackgroundColor3 = T.Card, Parent = holder}, {corner(10), stroke(col,1.2,.4)})
    new("Frame", {Position = UDim2.fromOffset(8,12), Size = UDim2.new(0,3,1,-24), BackgroundColor3 = col, BorderSizePixel = 0, Parent = f}, {corner(2)})
    mkLabel(f, title, 14, T.Text, Bold, {Position = UDim2.fromOffset(20,10)})
    mkLabel(f, msg, 12, T.Sub, Regular, {Position = UDim2.fromOffset(20,32), Size = UDim2.new(1,-30,0,16), TextTruncate = Enum.TextTruncate.AtEnd})
    local prog = new("Frame", {Position = UDim2.new(0,10,1,-3), Size = UDim2.new(1,-20,0,2), BackgroundColor3 = col, BorderSizePixel = 0, Parent = f})
    tween(f, .45, {Position = UDim2.fromOffset(0,0)}, Enum.EasingStyle.Back)
    tween(prog, 3, {Size = UDim2.new(0,0,0,2)}, Enum.EasingStyle.Linear)
    task.delay(3, function()
        tween(f, .35, {Position = UDim2.fromOffset(320,0)}, Enum.EasingStyle.Quint, Enum.EasingDirection.In).Completed:Wait()
        holder:Destroy()
    end)
end

local function iconButton(parent, name, size, pos, color, bg, iconScale)
    local b = new("TextButton", {Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(size, size),
        Position = pos, BackgroundColor3 = bg or T.White, BackgroundTransparency = bg and 0 or 1, Parent = parent},
        {corner(bg and 5 or 8)})
    local sc = new("UIScale", {Parent = b})
    local ic = icon(name, b, math.floor(size*(iconScale or .58)), color or T.Text)
    ic.AnchorPoint = Vector2.new(.5,.5); ic.Position = UDim2.fromScale(.5,.5)
    b.MouseEnter:Connect(function() tween(b, .2, {BackgroundTransparency = bg and .25 or .88}) end)
    b.MouseLeave:Connect(function() tween(b, .2, {BackgroundTransparency = bg and 0 or 1}); tween(sc, .2, {Scale = 1}) end)
    b.MouseButton1Down:Connect(function() tween(sc, .12, {Scale = .86}) end)
    b.MouseButton1Up:Connect(function() tween(sc, .35, {Scale = 1}, Enum.EasingStyle.Back) end)
    return b, ic
end

local W, H = 1040, 640
local Main = new("Frame", {Name = "Main", AnchorPoint = Vector2.new(.5,.5), Position = UDim2.fromScale(.5,.5),
    Size = UDim2.fromOffset(W,H), BackgroundColor3 = T.Glass, BackgroundTransparency = .28,
    ClipsDescendants = true, Visible = true, Parent = Gui},
    {corner(26), stroke(T.White,2,.35)})
local MainScale = new("UIScale", {Scale = 1, Parent = Main})
local maximized = false
local function fitScale()
    local vp = workspace.CurrentCamera.ViewportSize
    if maximized then return math.min(vp.X*.97/W, vp.Y*.97/H) end
    return math.min(1, vp.X*.92/W, vp.Y*.92/H)
end
MainScale.Scale = fitScale()

local Sidebar = new("Frame", {Position = UDim2.fromOffset(12,12), Size = UDim2.fromOffset(200,616),
    BackgroundTransparency = 1, Parent = Main})

local LogoCard = new("Frame", {Size = UDim2.fromOffset(200,108), BackgroundColor3 = T.Side, Parent = Sidebar},
    {corner(16), stroke(T.White,1,.85)})
icon("home", LogoCard, 44, T.Text, UDim2.fromOffset(18,32))
mkLabel(LogoCard, "ASTRA HUB", 16, T.Text, Medium, {Position = UDim2.fromOffset(74,36)})
mkLabel(LogoCard, "A HERO'S DESTINY", 9, T.Dim, Regular, {Position = UDim2.fromOffset(74,58)})

local NavCard = new("Frame", {Position = UDim2.fromOffset(0,116), Size = UDim2.fromOffset(200,380),
    BackgroundColor3 = T.White, Parent = Sidebar},
    {corner(16), stroke(T.White,1,.8), gradient(T.Nav1, T.Nav2, 90)})

local NavList = new("ScrollingFrame", {Position = UDim2.fromOffset(6,10), Size = UDim2.new(1,-12,1,-20),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = T.Sub,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = NavCard},
    {new("UIListLayout", {Padding = UDim.new(0,4), SortOrder = Enum.SortOrder.LayoutOrder})})

local activeNav
local function setNav(item)
    if activeNav == item then return end
    if activeNav then
        tween(activeNav.btn, .25, {BackgroundTransparency = 1})
        tween(activeNav.bar, .25, {Size = UDim2.fromOffset(3,0)})
        tween(activeNav.text, .25, {TextColor3 = T.Sub})
    end
    activeNav = item
    tween(item.btn, .25, {BackgroundTransparency = .1})
    tween(item.bar, .4, {Size = UDim2.fromOffset(3,26)}, Enum.EasingStyle.Back)
    tween(item.text, .25, {TextColor3 = T.Text})
end

local function navItem(parent, order, iconName, text, onClick)
    local btn = new("TextButton", {Text = "", AutoButtonColor = false, LayoutOrder = order,
        Size = UDim2.new(1,-6,0,50), BackgroundColor3 = T.Dark, BackgroundTransparency = 1, Parent = parent},
        {corner(8)})
    local bar = new("Frame", {AnchorPoint = Vector2.new(0,.5), Position = UDim2.new(0,6,.5,0),
        Size = UDim2.fromOffset(3,0), BackgroundColor3 = T.White, BorderSizePixel = 0, Parent = btn}, {corner(2)})
    icon(iconName, btn, 20, T.Sub, UDim2.fromOffset(20,15))
    local tx = mkLabel(btn, text, 15, T.Sub, Regular, {Position = UDim2.fromOffset(50,14), Size = UDim2.fromOffset(120,22), TextTruncate = Enum.TextTruncate.AtEnd})
    local item = {btn = btn, bar = bar, text = tx}
    btn.MouseEnter:Connect(function() if activeNav ~= item then tween(btn, .2, {BackgroundTransparency = .6}) end end)
    btn.MouseLeave:Connect(function() if activeNav ~= item then tween(btn, .2, {BackgroundTransparency = 1}) end end)
    btn.MouseButton1Click:Connect(function()
        setNav(item)
        if onClick then onClick() end
    end)
    return item
end

local Profile = new("Frame", {Position = UDim2.fromOffset(0,504), Size = UDim2.fromOffset(200,58),
    BackgroundColor3 = Color3.fromRGB(104,94,112), Parent = Sidebar}, {corner(14), stroke(T.White,1,.85)})
new("Frame", {Position = UDim2.fromOffset(40,39), Size = UDim2.fromOffset(10,10), BackgroundColor3 = T.Green,
    Parent = Profile}, {corner(5), stroke(Color3.fromRGB(104,94,112),2)})
mkLabel(Profile, LocalPlayer.DisplayName, 14, T.Text, Medium, {Position = UDim2.fromOffset(60,11), Size = UDim2.fromOffset(130,18), TextTruncate = Enum.TextTruncate.AtEnd})
mkLabel(Profile, "@"..LocalPlayer.Name, 12, T.Dim, Regular, {Position = UDim2.fromOffset(60,30), Size = UDim2.fromOffset(130,16), TextTruncate = Enum.TextTruncate.AtEnd})

local Content = new("Frame", {Position = UDim2.fromOffset(222,12), Size = UDim2.fromOffset(806,560),
    BackgroundColor3 = T.White, Parent = Main}, {corner(14), gradient(T.Panel1, T.Panel2, 90)})
local BorderStroke = new("UIStroke", {Thickness = 2.5, Color = T.White, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = Content})
local BorderGrad = new("UIGradient", {Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(40,220,90)),
    ColorSequenceKeypoint.new(.5, Color3.fromRGB(190,255,140)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(40,220,90)),
}), Parent = BorderStroke})

local TopBar = new("Frame", {Size = UDim2.fromOffset(806,72), BackgroundTransparency = 1, Parent = Content})
new("Frame", {Position = UDim2.fromOffset(0,72), Size = UDim2.fromOffset(806,1), BackgroundColor3 = T.White,
    BackgroundTransparency = .85, BorderSizePixel = 0, Parent = Content})
local tSidebar = iconButton(TopBar, "sidebar", 36, UDim2.fromOffset(14,18), T.Text)
local TitleLbl = mkLabel(TopBar, "Auto Farm", 19, T.Text, Medium, {Position = UDim2.fromOffset(134,10)})
local SubLbl = mkLabel(TopBar, "Farm, Quest & Skills", 14, T.Sub, Regular, {Position = UDim2.fromOffset(134,40), Size = UDim2.fromOffset(280,18)})

local Ver = new("TextLabel", {Position = UDim2.fromOffset(420,20), Size = UDim2.fromOffset(58,26),
    BackgroundColor3 = T.Dark, BackgroundTransparency = .3, Text = "v29", TextSize = 11, Font = Medium,
    TextColor3 = T.Sub, Parent = TopBar}, {corner(13), stroke(T.Sub,1,.5)})

local Toolbar = new("Frame", {Position = UDim2.fromOffset(806-262-14,14), Size = UDim2.fromOffset(262,44),
    BackgroundTransparency = 1, Parent = TopBar}, {corner(10), stroke(T.White,1.2,.45)})
local toolNames = {"shield","expand","search","compress","chevrons"}
local tools = {}
for i, n in ipairs(toolNames) do
    tools[n] = iconButton(Toolbar, n, 34, UDim2.fromOffset(6+(i-1)*36,5), T.Text)
end

local TabBar = new("Frame", {Position = UDim2.fromOffset(8,80), Size = UDim2.fromOffset(790,40),
    BackgroundColor3 = Color3.fromRGB(70,62,78), BackgroundTransparency = .35, Parent = Content}, {corner(10)})
local TabPill = new("Frame", {Position = UDim2.fromOffset(6,5), Size = UDim2.fromOffset(120,30),
    BackgroundColor3 = T.Dark, Parent = TabBar}, {corner(15), stroke(T.White,1,.9)})
local tabNames = {"Farm", "Mob/Boss", "Skills", "Info"}
local tabButtons = {}
for i, n in ipairs(tabNames) do
    local b = new("TextButton", {Text = n, AutoButtonColor = false, Font = Medium, TextSize = 14,
        TextColor3 = i == 1 and T.Text or T.Sub, BackgroundTransparency = 1,
        Position = UDim2.fromOffset(6+(i-1)*126,5), Size = UDim2.fromOffset(120,30), Parent = TabBar})
    tabButtons[i] = b
end

local PagesHolder = new("Frame", {Position = UDim2.fromOffset(0,126), Size = UDim2.fromOffset(806,430),
    BackgroundTransparency = 1, ClipsDescendants = true, Parent = Content})
local Pages = {}
for i = 1, 4 do
    Pages[i] = new("Frame", {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Visible = i == 1, Parent = PagesHolder})
end

local currentTab = 1
local function switchTab(i)
    i = math.clamp(i, 1, #Pages)
    if i == currentTab then return end
    local dir = i > currentTab and 1 or -1
    for j, p in ipairs(Pages) do if j ~= i then p.Visible = false end end
    Pages[i].Position = UDim2.fromOffset(40*dir, 0)
    Pages[i].Visible = true
    tween(Pages[i], .45, {Position = UDim2.fromOffset(0,0)})
    currentTab = i
    tween(TabPill, .45, {Position = UDim2.fromOffset(tabButtons[i].Position.X.Offset, 5)}, Enum.EasingStyle.Quint)
    for j, tb in ipairs(tabButtons) do tween(tb, .25, {TextColor3 = j == i and T.Text or T.Sub}) end
end
for i, b in ipairs(tabButtons) do b.MouseButton1Click:Connect(function() switchTab(i) end) end

-- Components
local function compScroll(parent)
    return new("ScrollingFrame", {Size = UDim2.new(1,-6,1,0), BackgroundTransparency = 1,
        BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = T.Sub, CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = parent}, {
        new("UIListLayout", {Padding = UDim.new(0,10), SortOrder = Enum.SortOrder.LayoutOrder}),
        new("UIPadding", {PaddingLeft = UDim.new(0,20), PaddingRight = UDim.new(0,20),
            PaddingTop = UDim.new(0,10), PaddingBottom = UDim.new(0,16)}),
    })
end
local compOrder = 0
local function compBase(parent, h)
    compOrder += 1
    return new("Frame", {LayoutOrder = compOrder, Size = UDim2.new(1,0,0,h), BackgroundColor3 = T.Card,
        BackgroundTransparency = .05, Parent = parent}, {corner(10), stroke(T.White,1,.92)})
end
local function SectionLbl(parent, text)
    compOrder += 1
    mkLabel(parent, text, 13, T.Sub, Bold, {LayoutOrder = compOrder, Size = UDim2.new(1,0,0,20)})
end
local function Toggle(parent, text, default, cb)
    local f = compBase(parent, 52)
    mkLabel(f, text, 14, T.Text, Medium, {Position = UDim2.fromOffset(16,15)})
    local sw = new("TextButton", {Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(1,.5),
        Position = UDim2.new(1,-16,.5,0), Size = UDim2.fromOffset(46,24), BackgroundColor3 = T.Dark,
        Parent = f}, {corner(12), stroke(T.White,1,.8)})
    local knob = new("Frame", {AnchorPoint = Vector2.new(0,.5), Position = UDim2.new(0,3,.5,0),
        Size = UDim2.fromOffset(18,18), BackgroundColor3 = T.Sub, Parent = sw}, {corner(9)})
    local state = default
    local function render(t)
        tween(sw, t, {BackgroundColor3 = state and T.Green or T.Dark})
        tween(knob, t, {Position = state and UDim2.new(1,-21,.5,0) or UDim2.new(0,3,.5,0),
            BackgroundColor3 = state and T.White or T.Sub}, Enum.EasingStyle.Back)
    end
    render(0)
    sw.MouseButton1Click:Connect(function()
        state = not state
        render(.3)
        task.spawn(cb, state)
    end)
end
local function Slider(parent, text, min, max, default, suffix, cb)
    local f = compBase(parent, 66)
    mkLabel(f, text, 14, T.Text, Medium, {Position = UDim2.fromOffset(16,12)})
    local val = mkLabel(f, tostring(default)..suffix, 13, T.Green, Medium, {AnchorPoint = Vector2.new(1,0),
        Position = UDim2.new(1,-16,0,12), Size = UDim2.fromOffset(100,18), TextXAlignment = Enum.TextXAlignment.Right})
    local track = new("TextButton", {Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(16,44),
        Size = UDim2.new(1,-32,0,6), BackgroundColor3 = Color3.fromRGB(44,40,52), Parent = f}, {corner(3)})
    local rel0 = (default - min) / (max - min)
    local fill = new("Frame", {Size = UDim2.fromScale(rel0,1), BackgroundColor3 = T.Green, BorderSizePixel = 0, Parent = track}, {corner(3)})
    local knob = new("Frame", {AnchorPoint = Vector2.new(.5,.5), Position = UDim2.fromScale(1,.5),
        Size = UDim2.fromOffset(16,16), BackgroundColor3 = T.White, Parent = fill}, {corner(8), stroke(T.Green,2)})
    local dragging = false
    local function set(px)
        local rel = math.clamp((px - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        local v = math.floor(min + (max - min)*rel + .5)
        tween(fill, .08, {Size = UDim2.fromScale(rel,1)})
        val.Text = tostring(v)..suffix
        cb(v)
    end
    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; set(input.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            set(input.Position.X)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end
local function Button(parent, text, iconName, cb)
    compOrder += 1
    local b = new("TextButton", {LayoutOrder = compOrder, Text = "", AutoButtonColor = false,
        Size = UDim2.new(1,0,0,46), BackgroundColor3 = T.Card, BackgroundTransparency = .05, Parent = parent},
        {corner(10), stroke(T.White,1,.92)})
    icon(iconName, b, 18, T.Green, UDim2.fromOffset(16,14))
    mkLabel(b, text, 14, T.Text, Medium, {Position = UDim2.fromOffset(44,13)})
    icon("chevRight", b, 14, T.Dim, UDim2.new(1,-30,0,16))
    b.MouseEnter:Connect(function() tween(b, .2, {BackgroundColor3 = Color3.fromRGB(26,24,32)}) end)
    b.MouseLeave:Connect(function() tween(b, .2, {BackgroundColor3 = T.Card}) end)
    b.MouseButton1Click:Connect(function() task.spawn(cb) end)
end

--==== Dropdown (Verbal style) ====
local function Dropdown(parent, text, getOptions, default, cb)
    local f = compBase(parent, 56)
    mkLabel(f, text, 13, T.Dim, Regular, {Position = UDim2.fromOffset(16,8)})
    local btn = new("TextButton", {Text = tostring(default or "Any") .. "  ▾", AutoButtonColor = false,
        Position = UDim2.fromOffset(16,28), Size = UDim2.new(1,-32,0,30),
        BackgroundColor3 = T.Dark, TextColor3 = T.Text, Font = Medium, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = f}, {corner(6)})
    btn.MouseButton1Click:Connect(function()
        local options = getOptions()
        local idx = 1
        local function nextOpt()
            btn.Text = tostring(options[idx]) .. "  ▾"
            cb(options[idx])
        end
        nextOpt()
        idx = (idx % #options) + 1
    end)
end

--==== PAGE 1: FARM ====
local P1Scroll = compScroll(Pages[1])
SectionLbl(P1Scroll, "AUTO FARM")
Toggle(P1Scroll, "Auto Quest", false, function(v)
    Hub.Flags.AutoQuest = v
    if v then task.spawn(function() task.wait(0.3); fireQuest() end) end
end)
Toggle(P1Scroll, "Auto Farm Mobs", false, function(v) Hub.Flags.AutoFarm = v end)
Toggle(P1Scroll, "Bring Mobs", false, function(v) Hub.Flags.BringMobs = v end)
Toggle(P1Scroll, "Auto Punch", false, function(v) Hub.Flags.AutoPunch = v end)
Toggle(P1Scroll, "Auto Skills (Q/E/R/C)", false, function(v) Hub.Flags.AutoSkills = v end)
Slider(P1Scroll, "WalkSpeed", 16, 300, 16, "", function(v) Hub.Flags.WalkSpeed = v end)
SectionLbl(P1Scroll, "ACTIONS")
Button(P1Scroll, "Open Quest Now", "bolt", function() fireQuest(); notify("Quest","Fired",T.Green) end)
Button(P1Scroll, "Attack Nearest Once", "shield", function()
    local m = findFarmMob()
    if m then punchAt(m); notify("Attack","Punched "..m.Name,T.Orange) end
end)
Button(P1Scroll, "Use Skills Once", "bolt", function() useSkills(); notify("Skills","Q/E/R/C",T.Purple) end)

--==== PAGE 2: MOB / BOSS (Standoff + Direction + Target) ====
local P2Scroll = compScroll(Pages[2])
SectionLbl(P2Scroll, "TARGET")
Button(P2Scroll, "Target Mob (Normal)", "target", function()
    local mobs = mobNames(true)
    local opts = { "Any" }
    for _, n in ipairs(mobs) do table.insert(opts, n) end
    local current = Hub.Flags.MobName
    local idx = 1
    for i, o in ipairs(opts) do if o == current then idx = i; break end end
    idx = (idx % #opts) + 1
    Hub.Flags.MobName = (opts[idx] == "Any") and "" or opts[idx]
    notify("Target Mob", opts[idx], T.Orange)
end)
Button(P2Scroll, "Target Boss", "star", function()
    local _, bosses = mobNames(true)
    local opts = { "None" }
    for _, n in ipairs(bosses) do table.insert(opts, n) end
    local current = Hub.Flags.MobName
    local idx = 1
    for i, o in ipairs(opts) do if o == current then idx = i; break end end
    idx = (idx % #opts) + 1
    if opts[idx] ~= "None" then
        Hub.Flags.MobName = opts[idx]
    end
    notify("Target Boss", opts[idx], T.Yellow)
end)

SectionLbl(P2Scroll, "WARP SETTINGS")
Button(P2Scroll, "Warp Direction: " .. Hub.Flags.Direction, "expand", function()
    local dirs = { "Front", "Back", "Left", "Right", "Above", "Below" }
    local idx = 1
    for i, d in ipairs(dirs) do if d == Hub.Flags.Direction then idx = i; break end end
    idx = (idx % #dirs) + 1
    Hub.Flags.Direction = dirs[idx]
    notify("Direction", dirs[idx], T.Purple)
end)

Slider(P2Scroll, "Standoff Distance", 3, 100, 8, " studs", function(v)
    Hub.Flags.MeleeRange = v
end)

SectionLbl(P2Scroll, "ACTIONS")
Button(P2Scroll, "Refresh Mob List", "search", function()
    local mobs, bosses = mobNames(true)
    print("[Astra] Mobs:"..#mobs.." Bosses:"..#bosses)
    notify("Mob List", #mobs.." mobs / "..#bosses.." bosses", T.Green)
    skillBtnCache = {}  -- clear cache ด้วย
end)

--==== PAGE 3: SKILLS ====
local P3Scroll = compScroll(Pages[3])
SectionLbl(P3Scroll, "SKILL SETTINGS")
Toggle(P3Scroll, "Auto Skills Loop", false, function(v) Hub.Flags.AutoSkills = v end)
Slider(P3Scroll, "Skill Delay", 0.1, 3, 0.8, "s", function(v) Hub.Flags.SkillDelay = v end)

Button(P3Scroll, "Skill Method: " .. Hub.Flags.SkillMethod, "gear", function()
    local methods = { "Key Press", "GUI Click", "Both" }
    local idx = 1
    for i, m in ipairs(methods) do if m == Hub.Flags.SkillMethod then idx = i; break end end
    idx = (idx % #methods) + 1
    Hub.Flags.SkillMethod = methods[idx]
    notify("Skill Method", methods[idx], T.Green)
end)

SectionLbl(P3Scroll, "SKILL PICKER")
Toggle(P3Scroll, "Use Skill Q (1)", true, function(v) Hub.Flags.UseSkill[1] = v end)
Toggle(P3Scroll, "Use Skill E (2)", true, function(v) Hub.Flags.UseSkill[2] = v end)
Toggle(P3Scroll, "Use Skill R (3)", true, function(v) Hub.Flags.UseSkill[3] = v end)
Toggle(P3Scroll, "Use Skill C (4)", true, function(v) Hub.Flags.UseSkill[4] = v end)

SectionLbl(P3Scroll, "TEST")
Button(P3Scroll, "Test Press Q", "bolt", function() pressSkillKey("Q"); notify("Test","Q",T.Purple) end)
Button(P3Scroll, "Test Press E", "bolt", function() pressSkillKey("E"); notify("Test","E",T.Purple) end)
Button(P3Scroll, "Test Press R", "bolt", function() pressSkillKey("R"); notify("Test","R",T.Purple) end)
Button(P3Scroll, "Test Press C", "bolt", function() pressSkillKey("C"); notify("Test","C",T.Purple) end)
Button(P3Scroll, "Test Click Q", "bolt", function()
    local b = findSkillButton("Q", true)
    if b then
        local ok = clickButton(b)
        notify("Test Click Q", b:GetFullName().." fired="..tostring(ok), T.Green)
    else
        notify("Test Click Q", "Button NOT found", T.Red)
    end
end)

--==== PAGE 4: INFO ====
local P4Scroll = compScroll(Pages[4])
SectionLbl(P4Scroll, "STATUS")
local statusLbl = mkLabel(P4Scroll, "Loading...", 14, T.Sub, Regular, {LayoutOrder = 99})
task.spawn(function()
    while Hub.Running do
        local _, _, hum = getChar()
        local qa = questActive()
        statusLbl.Text = string.format("HP:%d/%d  WS:%d  Quest:%s  MeleeRng:%d  Method:%s",
            hum and hum.Health or 0, hum and hum.MaxHealth or 0, hum and hum.WalkSpeed or 0,
            qa and "active" or "none",
            Hub.Flags.MeleeRange or 0,
            Hub.Flags.SkillMethod or "?")
        task.wait(1)
    end
end)
SectionLbl(P4Scroll, "DEBUG")
Toggle(P4Scroll, "Skill Debug (log)", false, function(v) Hub.Flags.SkillDebug = v end)
Button(P4Scroll, "Show State (log)", "search", function()
    print("=== STATE ===")
    print("MeleeRange:", Hub.Flags.MeleeRange, "Direction:", Hub.Flags.Direction)
    print("SkillMethod:", Hub.Flags.SkillMethod, "SkillDelay:", Hub.Flags.SkillDelay)
    print("MobName:", Hub.Flags.MobName ~= "" and Hub.Flags.MobName or "Any")
    for i = 1, 4 do print("UseSkill["..i.."]:", Hub.Flags.UseSkill[i]) end
    for _, k in ipairs(SKILL_KEYS) do
        local b = findSkillButton(k)
        print("Btn", k, ":", b and b:GetFullName() or "NOT FOUND")
    end
end)

--==== NAV ====
local FarmNav = navItem(NavList, 1, "bolt", "Auto Farm", function() switchTab(1) end)
local MobNav  = navItem(NavList, 2, "target", "Mob / Boss", function() switchTab(2) end)
local SkillNav= navItem(NavList, 3, "pulse", "Skills", function() switchTab(3) end)
local InfoNav = navItem(NavList, 4, "user", "Info & Debug", function() switchTab(4) end)
setNav(FarmNav)

local function makeDraggable(handle, target)
    local dragging, startPos, startInput
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, startInput, startPos = true, input.Position, target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - startInput
            tween(target, .12, {Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                startPos.Y.Scale, startPos.Y.Offset + d.Y)}, Enum.EasingStyle.Sine)
        end
    end)
end
makeDraggable(TopBar, Main)
makeDraggable(LogoCard, Main)

local visible = true
local function setVisible(v)
    if v == visible then return end
    visible = v
    if v then
        Main.Visible = true
        tween(MainScale, .5, {Scale = fitScale()}, Enum.EasingStyle.Back)
    else
        tween(MainScale, .3, {Scale = 0}, Enum.EasingStyle.Back, Enum.EasingDirection.In).Completed:Connect(function()
            if not visible then Main.Visible = false end
        end)
    end
end
tools.compress.MouseButton1Click:Connect(function() setVisible(false) end)
tools.expand.MouseButton1Click:Connect(function()
    maximized = not maximized
    tween(Main, .5, {Position = UDim2.fromScale(.5,.5)})
    tween(MainScale, .5, {Scale = fitScale()}, Enum.EasingStyle.Quint)
end)
tools.shield.MouseButton1Click:Connect(function() notify("Status", "Running", T.Green) end)
tools.search.MouseButton1Click:Connect(function() skillBtnCache = {}; notify("Cache", "Cleared skill button cache", T.Purple) end)
tools.chevrons.MouseButton1Click:Connect(function()
    local collapsed = not (Sidebar.Position.X.Offset < 0)
    tween(Sidebar, .5, {Position = UDim2.fromOffset(collapsed and -200 or 12, 12)})
    tween(Content, .5, {Position = UDim2.fromOffset(collapsed and 22 or 222, 12)})
    tween(Main, .5, {Size = UDim2.fromOffset(collapsed and 1040-210 or 1040, 640)})
end)
UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightShift then setVisible(not visible) end
end)

notify("Astra Hub v29", "4 tabs + Standoff + Bug fixes", T.Green)
end)

if not uiOk then
    warn("[Astra v29] UI ERROR: " .. tostring(uiErr))
    print(debug.traceback())
else
    print("[Astra v29] UI OK — Ready")
end

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    pcall(function()
        local g = PlayerGui:FindFirstChild("VerbalHubUI")
        if g then g:Destroy() end
    end)
end
