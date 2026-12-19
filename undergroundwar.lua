-- @mimic0029 DISCORD!!! 
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Window = WindUI:CreateWindow({
    Title = "Boost Hub",
    Icon = "shovel",
    Author = "underground war 2.0",
    Folder = "BoostHub",
    Size = UDim2.fromOffset(580, 460),
    Theme = "Dark",
})

local Tab = Window:Tab({ Title = "Auto Farm", Icon = "leaf" })
local ESPTab = Window:Tab({ Title = "ESP", Icon = "eye" })

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local farming = false
local flagFarming = false
local auraOn = false
local enemiesESPOn = false
local alliesESPOn = false
local noclipConn = nil
local noclipUsers = 0
local originalDirtSizes = {}
local espHighlights = {}
local farmThread = nil
local flagThread = nil

local function getHRP()
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    return char:WaitForChild("HumanoidRootPart", 5)
end

local function equipShovel()
    local char = LocalPlayer.Character
    if not char then return end
    if char:FindFirstChild("Shovel") then return end
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if not backpack then return end
    local shovel = backpack:FindFirstChild("Shovel")
    if shovel then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:EquipTool(shovel) end) end
    else
        for _, tool in ipairs(backpack:GetChildren()) do
            if tool:IsA("Tool") and string.find(tool.Name, "Shovel") then
                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then pcall(function() hum:EquipTool(tool) end) end
                break
            end
        end
    end
end

local function setNoclip(state)
    if state then
        noclipUsers = noclipUsers + 1
        if noclipConn then return end
        noclipConn = RunService.Stepped:Connect(function()
            local char = LocalPlayer.Character
            if char then
                for _, part in ipairs(char:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
                end
            end
        end)
    else
        noclipUsers = math.max(0, noclipUsers - 1)
        if noclipUsers > 0 then return end
        if noclipConn then noclipConn:Disconnect() noclipConn = nil end
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then part.CanCollide = true end
            end
        end
    end
end

local function waitCancellable(seconds, checkFn)
    for i = 1, seconds do
        if not checkFn() then return false end
        task.wait(1)
    end
    return true
end

local function tweenToSpeed(pos, speed)
    speed = speed or 16
    local hrp = getHRP()
    if not hrp then return end
    local startHRP = hrp
    local dist = (hrp.Position - pos).Magnitude
    local time = math.max(0.1, dist / speed)
    local tween
    local done = false
    local success = pcall(function()
        tween = TweenService:Create(hrp, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
        tween:Play()
        tween.Completed:Connect(function() done = true end)
    end)
    if not success or not tween then return end
    local elapsed = 0
    while not done and elapsed < time + 2 do
        task.wait(0.05)
        elapsed = elapsed + 0.05
        local curChar = LocalPlayer.Character
        if not curChar or not curChar.Parent then pcall(function() tween:Cancel() end) break end
        local curHRP = curChar:FindFirstChild("HumanoidRootPart")
        if not curHRP or curHRP ~= startHRP then pcall(function() tween:Cancel() end) break end
        local hum = curChar:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then pcall(function() tween:Cancel() end) break end
    end
    if not done then pcall(function() tween:Cancel() end) end
end

local function spinInPlace(seconds, pos)
    local startTime = tick()
    local spinSpeed = 1.2
    local angle = 0
    local lastTick = tick()
    local conn
    conn = RunService.Heartbeat:Connect(function()
        if not flagFarming then if conn then conn:Disconnect() end return end
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local now = tick()
        local dt = now - lastTick
        lastTick = now
        angle = angle + spinSpeed * dt
        hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, angle, 0)
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)
    while tick() - startTime < seconds do
        if not flagFarming then break end
        task.wait(0.05)
    end
    if conn then conn:Disconnect() end
end

-- ========== SHOVEL AURA 3x ==========
local AURA_MULTIPLIER = 3
local function applyAuraToDirt(dirt)
    if not dirt or not dirt.Parent then return end
    if not originalDirtSizes[dirt] then originalDirtSizes[dirt] = dirt.Size end
    if dirt.Size ~= originalDirtSizes[dirt] * AURA_MULTIPLIER then dirt.Size = originalDirtSizes[dirt] * AURA_MULTIPLIER end
end
local function enableAura()
    auraOn = true
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") and v.Name == "Dirt" then applyAuraToDirt(v) end
    end
end
local function disableAura()
    auraOn = false
    for dirt, origSize in pairs(originalDirtSizes) do
        if dirt and dirt.Parent then pcall(function() dirt.Size = origSize end) end
    end
    originalDirtSizes = {}
end
workspace.DescendantAdded:Connect(function(v)
    if auraOn and v:IsA("BasePart") and v.Name == "Dirt" then task.wait(0.1) applyAuraToDirt(v) end
end)

-- ========== SHOVEL FARM - NEAREST DIRT ONLY ==========
local function getNearestDirt()
    local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local nearest = nil
    local nearestDist = math.huge
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") and v.Name == "Dirt" and v.Transparency < 1 then
            local dist = (v.Position - hrp.Position).Magnitude
            if dist < nearestDist then
                nearestDist = dist
                nearest = v
            end
        end
    end
    return nearest
end

local function farmLoop()
    while farming do
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not hum or hum.Health <= 0 then
            local newChar = LocalPlayer.CharacterAdded:Wait()
            newChar:WaitForChild("HumanoidRootPart", 5)
            task.wait(0.5)
            equipShovel()
            continue
        end

        equipShovel()
        -- Pick ONLY the nearest dirt right now, not a pre-made list
        local dirt = getNearestDirt()
        if not dirt then task.wait(0.5) continue end
        if not dirt.Parent or dirt.Transparency == 1 then continue end

        local targetPos = dirt.Position + Vector3.new(0, 3, 0)
        -- NO UNDERGROUND, direct tween at SPEED 24 to NEAREST dirt
        tweenToSpeed(targetPos, 24)
        if not farming then break end
        local c2 = LocalPlayer.Character
        local h2 = c2 and c2:FindFirstChildOfClass("Humanoid")
        if not c2 or not h2 or h2.Health <= 0 then continue end
        if not dirt.Parent or dirt.Transparency == 1 then continue end

        local dug = false
        local startTime = tick()
        while tick() - startTime < 2 do
            if not farming then break end
            local cc = LocalPlayer.Character
            local hh = cc and cc:FindFirstChildOfClass("Humanoid")
            if not cc or not hh or hh.Health <= 0 then dug = false break end
            if not dirt.Parent or dirt.Transparency == 1 then dug = true break end
            if cc then
                local tool = cc:FindFirstChild("Shovel") or cc:FindFirstChildOfClass("Tool")
                if tool then pcall(function() tool:Activate() end) end
            end
            task.wait(0.1)
        end
        if not farming then break end
        -- Loop back up and re-pick nearest dirt again, never random
        task.wait(0.1)
    end
end

local function startFarmLoop()
    if farmThread then pcall(function() task.cancel(farmThread) end) farmThread = nil end
    farmThread = task.spawn(farmLoop)
end

LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(1)
    if farming then equipShovel() startFarmLoop() end
end)

-- ========== FLAG FARM ==========
local POS_A = Vector3.new(25.5, 3.4, -176.2)
local POS_B = Vector3.new(-24.7, 3.4, 176.1)
local POS_C = Vector3.new(-7.6, 17.5, 74.6)
local POS_D = Vector3.new(7.8, 17.5, -75.3)
local function isWrongTeam()
    local team = LocalPlayer.Team
    if team and team.Name == "Red" then return true end
    return false
end
local function isEnemy(plr)
    if plr == LocalPlayer then return false end
    if LocalPlayer.Team and plr.Team then return plr.Team ~= LocalPlayer.Team end
    return true
end
local function flagLoop()
    while flagFarming do
        if isWrongTeam() then
            WindUI:Notify({ Title = "Flag Farm Stopped", Content = "This team is not compatible yet!", Duration = 4 })
            flagFarming = false setNoclip(false) break
        end
        tweenToSpeed(POS_A, 16)
        if not flagFarming then break end
        if not waitCancellable(20, function() return flagFarming end) then break end
        tweenToSpeed(POS_B, 16)
        if not flagFarming then break end
        if not waitCancellable(25, function() return flagFarming end) then break end
        tweenToSpeed(POS_C, 16)
        if not flagFarming then break end
        tweenToSpeed(POS_B, 16)
        if not flagFarming then break end
        if not waitCancellable(45, function() return flagFarming end) then break end
        tweenToSpeed(POS_A, 16)
        if not flagFarming then break end
        if not waitCancellable(15, function() return flagFarming end) then break end
        local upPos = POS_A + Vector3.new(0, 13, 0)
        tweenToSpeed(upPos, 16)
        if not flagFarming then break end
        tweenToSpeed(POS_D, 16)
        if not flagFarming then break end
        spinInPlace(10, POS_D)
        if not flagFarming then break end
        tweenToSpeed(POS_A, 16)
        if not flagFarming then break end
        if not waitCancellable(45, function() return flagFarming end) then break end
        task.wait(0.5)
    end
end

-- ========== ESP ==========
local function createESP(plr, color)
    if espHighlights[plr] then return end
    local char = plr.Character
    if not char then return end
    local hl = Instance.new("Highlight")
    hl.Name = "ZirtyESP"
    hl.FillColor = color
    hl.OutlineColor = color
    hl.FillTransparency = 0.5
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = char
    hl.Parent = char
    espHighlights[plr] = hl
    local head = char:FindFirstChild("Head")
    if head and not head:FindFirstChild("ZirtyESP_Tag") then
        local bill = Instance.new("BillboardGui")
        bill.Name = "ZirtyESP_Tag"
        bill.Size = UDim2.new(0, 100, 0, 30)
        bill.StudsOffset = Vector3.new(0, 2.5, 0)
        bill.AlwaysOnTop = true
        bill.Adornee = head
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.Text = plr.Name
        label.TextColor3 = color
        label.TextScaled = true
        label.Font = Enum.Font.GothamBold
        label.TextStrokeTransparency = 0
        label.Parent = bill
        bill.Parent = head
    end
end
local function removeESP(plr)
    local hl = espHighlights[plr]
    if hl then pcall(function() hl:Destroy() end) espHighlights[plr] = nil end
    if plr.Character then
        local head = plr.Character:FindFirstChild("Head")
        if head then local tag = head:FindFirstChild("ZirtyESP_Tag") if tag then pcall(function() tag:Destroy() end) end end
    end
end
local function refreshESP()
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr == LocalPlayer then continue end
        local enemy = isEnemy(plr)
        local shouldShow = (enemy and enemiesESPOn) or ((not enemy) and alliesESPOn)
        if shouldShow then createESP(plr, enemy and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(0, 255, 0))
        else removeESP(plr) end
    end
end
Players.PlayerAdded:Connect(function(plr)
    plr.CharacterAdded:Connect(function() task.wait(1) refreshESP() end)
end)
for _, plr in ipairs(Players:GetPlayers()) do
    plr.CharacterAdded:Connect(function() task.wait(1) refreshESP() end)
end
RunService.Heartbeat:Connect(function()
    if enemiesESPOn or alliesESPOn then refreshESP() end
end)

-- ========== AUTO FARM TAB ==========
Tab:Button({
    Title = "Delete AntiCheat Folder",
    Desc = "gets rid of that annoying AntiCheat folder so it stops messing with you",
    Callback = function()
        local anti = workspace:FindFirstChild("AntiCheat")
        if anti then anti:Destroy() WindUI:Notify({ Title = "Deleted", Content = "AntiCheat folder deleted", Duration = 3 })
        else
            local found = false
            for _, v in ipairs(game:GetDescendants()) do if v.Name == "AntiCheat" then v:Destroy() found = true end end
            WindUI:Notify({ Title = found and "Deleted" or "Not Found", Content = found and "AntiCheat deleted" or "No AntiCheat folder found", Duration = 3 })
        end
    end
})
Tab:Toggle({
    Title = "Shovel Aura", Desc = "makes all the dirt piles way bigger so they are much easier to hit", Default = false,
    Callback = function(state)
        if state then enableAura() WindUI:Notify({ Title = "Shovel Aura ON", Content = "All Dirt parts enlarged 3x", Duration = 3 })
        else disableAura() WindUI:Notify({ Title = "Shovel Aura OFF", Content = "Dirt sizes restored", Duration = 3 }) end
    end
})
Tab:Toggle({
    Title = "Disable 3D Render", Desc = "turns your screen black but the farm keeps going, way less lag and better fps", Default = false,
    Callback = function(state)
        pcall(function() RunService:Set3dRenderingEnabled(not state) end)
        WindUI:Notify({ Title = state and "3D Render OFF" or "3D Render ON", Content = state and "Rendering disabled" or "Rendering enabled", Duration = 3 })
    end
})
Tab:Toggle({
    Title = "Auto Shovel Farm", Desc = "just digs the closest dirt pile for you over and over, no need to do anything", Default = false,
    Callback = function(state)
        farming = state
        setNoclip(state)
        if farming then
            equipShovel()
            startFarmLoop()
            WindUI:Notify({ Title = "Auto Farm ON", Content = "Speed 24, No underground, Respawn fixed", Duration = 3 })
        else
            if farmThread then pcall(function() task.cancel(farmThread) end) farmThread = nil end
            WindUI:Notify({ Title = "Auto Farm OFF", Content = "Stopped", Duration = 3 })
        end
    end
})
Tab:Toggle({
    Title = "Auto Flag Farm", Desc = "just tweens to other teams flag and captures it for you (blue team only)", Default = false,
    Callback = function(state)
        if state then
            if isWrongTeam() then WindUI:Notify({ Title = "Cannot Start", Content = "This team is not compatible yet!", Duration = 4 }) flagFarming = false return end
            flagFarming = true setNoclip(true) flagThread = task.spawn(flagLoop) WindUI:Notify({ Title = "Flag Farm ON", Content = "Noclip ON, Speed 16", Duration = 3 })
        else flagFarming = false setNoclip(false) WindUI:Notify({ Title = "Flag Farm OFF", Content = "Noclip OFF, Stopped", Duration = 3 }) end
    end
})

-- ========== ESP TAB ==========
ESPTab:Toggle({
    Title = "Enemies ESP", Desc = "lets you see the other team through walls, they glow red so you know where they are", Default = false,
    Callback = function(state) enemiesESPOn = state refreshESP() WindUI:Notify({ Title = state and "Enemies ESP ON" or "Enemies ESP OFF", Content = state and "Enemies are red" or "Enemies ESP removed", Duration = 3 }) end
})
ESPTab:Toggle({
    Title = "ESP Allies", Desc = "lets you see your own team through walls, they glow green so you dont get confused", Default = false,
    Callback = function(state) alliesESPOn = state refreshESP() WindUI:Notify({ Title = state and "Allies ESP ON" or "Allies ESP OFF", Content = state and "Allies are green" or "Allies ESP removed", Duration = 3 }) end
})
