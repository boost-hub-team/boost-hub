-- Zirty Hub | Auto Farm
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Window = WindUI:CreateWindow({
    Title = "Boost Hub",
    Icon = "shovel",
    Author = "xeavz",
    Folder = "boostihub",
    Size = UDim2.fromOffset(580, 460),
    Theme = "Dark",
})

local Tab = Window:Tab({
    Title = "Auto Farm",
    Icon = "leaf",
})

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local farming = false
local flagFarming = false
local noclipConn = nil
local noclipUsers = 0

local function getHRP()
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    return char:WaitForChild("HumanoidRootPart")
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
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end)
    else
        noclipUsers = math.max(0, noclipUsers - 1)
        if noclipUsers > 0 then return end
        if noclipConn then
            noclipConn:Disconnect()
            noclipConn = nil
        end
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                    part.CanCollide = true
                end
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
    local dist = (hrp.Position - pos).Magnitude
    local time = math.max(0.1, dist / speed)
    local tween = TweenService:Create(hrp, TweenInfo.new(time, Enum.EasingStyle.Linear), {
        CFrame = CFrame.new(pos)
    })
    tween:Play()
    tween.Completed:Wait()
end

local function undergroundTweenTo(pos, speed)
    speed = speed or 16
    local hrp = getHRP()
    local underCurrent = hrp.Position + Vector3.new(0, -10, 0)
    local underTarget = pos + Vector3.new(0, -10, 0)
    tweenToSpeed(underCurrent, speed)
    tweenToSpeed(underTarget, speed)
    tweenToSpeed(pos, speed)
end

-- Spin in place for X seconds, slow, no flying
-- Keeps exact position, only rotates Y. No Y movement = no flying / no fling
local function spinInPlace(seconds, pos)
    local startTime = tick()
    local spinSpeed = 1.2 -- radians per second, ~68 deg/sec, slow spin
    local angle = 0
    local lastTick = tick()

    -- Lock position: keep HRP at pos while spinning
    local conn
    conn = RunService.Heartbeat:Connect(function()
        if not flagFarming then
            if conn then conn:Disconnect() end
            return
        end
        local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local now = tick()
        local dt = now - lastTick
        lastTick = now
        angle = angle + spinSpeed * dt
        -- CFrame.new(pos) keeps you grounded, Angles only rotates
        hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, angle, 0)
        -- Kill any velocity so you don't fly / get flung
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)

    while tick() - startTime < seconds do
        if not flagFarming then break end
        task.wait(0.05)
    end

    if conn then conn:Disconnect() end
end

-- ========== SHOVEL FARM ==========
local function getDirts()
    local dirts = {}
    for _, v in ipairs(workspace:GetDescendants()) do
        if v:IsA("BasePart") and v.Name == "Dirt" then
            if v.Transparency < 1 then
                table.insert(dirts, v)
            end
        end
    end
    return dirts
end

local function farmLoop()
    while farming do
        equipShovel()
        local dirts = getDirts()
        local hrp = getHRP()
        table.sort(dirts, function(a, b)
            return (a.Position - hrp.Position).Magnitude < (b.Position - hrp.Position).Magnitude
        end)
        if #dirts == 0 then task.wait(1) continue end
        for _, dirt in ipairs(dirts) do
            if not farming then break end
            if not dirt or not dirt.Parent then continue end
            if dirt.Transparency == 1 then continue end
            equipShovel()
            local targetPos = dirt.Position + Vector3.new(0, 3, 0)
            local underPos = targetPos + Vector3.new(0, -10, 0)
            tweenToSpeed(underPos, 16)
            if not farming then break end
            tweenToSpeed(targetPos, 16)
            if not farming then break end
            local char = LocalPlayer.Character
            if char then
                local tool = char:FindFirstChild("Shovel") or char:FindFirstChildOfClass("Tool")
                if tool then
                    for i = 1, 2 do
                        if not farming then break end
                        pcall(function() tool:Activate() end)
                        task.wait(1)
                    end
                else task.wait(2) end
            else task.wait(2) end
            if not farming then break end
            tweenToSpeed(underPos, 16)
            task.wait(0.2)
        end
        task.wait(0.5)
    end
end

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    if farming then equipShovel() end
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

local function flagLoop()
    while flagFarming do
        if isWrongTeam() then
            WindUI:Notify({ Title = "Flag Farm Stopped", Content = "This team is not compatible yet!", Duration = 4 })
            flagFarming = false
            setNoclip(false)
            break
        end

        -- 1. Tween to A, wait 20 sec
        tweenToSpeed(POS_A, 16)
        if not flagFarming then break end
        if not waitCancellable(20, function() return flagFarming end) then break end

        -- 2. Underground tween to B, wait 25 sec
        undergroundTweenTo(POS_B, 16)
        if not flagFarming then break end
        if not waitCancellable(25, function() return flagFarming end) then break end

        -- 3. Tween to C, immediately UNDERGROUND tween back to B, wait 45s
        tweenToSpeed(POS_C, 16)
        if not flagFarming then break end
        undergroundTweenTo(POS_B, 16)
        if not flagFarming then break end
        if not waitCancellable(45, function() return flagFarming end) then break end

        -- 4. Underground tween back to A, tween 13 studs UP, then tween to D
        undergroundTweenTo(POS_A, 16)
        if not flagFarming then break end
        local upPos = POS_A + Vector3.new(0, 13, 0) -- 25.5, 16.4, -176.2
        tweenToSpeed(upPos, 16)
        if not flagFarming then break end
        tweenToSpeed(POS_D, 16)
        if not flagFarming then break end

        -- NEW: At D, wait 10 seconds and SPIN (slow, no flying)
        spinInPlace(10, POS_D)
        if not flagFarming then break end

        -- 5. Immediately UNDERGROUND tween back to A, wait 45s, then REPEAT whole loop
        undergroundTweenTo(POS_A, 16)
        if not flagFarming then break end
        if not waitCancellable(45, function() return flagFarming end) then break end

        task.wait(0.5)
        -- loop repeats automatically
    end
end

Tab:Button({
    Title = "Delete AntiCheat",
    Desc = "Deletes AntiCheat",
    Callback = function()
        local anti = workspace:FindFirstChild("AntiCheat")
        if anti then
            anti:Destroy()
            WindUI:Notify({ Title = "Deleted", Content = "AntiCheat folder deleted", Duration = 3 })
        else
            local found = false
            for _, v in ipairs(game:GetDescendants()) do
                if v.Name == "AntiCheat" then v:Destroy() found = true end
            end
            WindUI:Notify({
                Title = found and "Deleted" or "Not Found",
                Content = found and "AntiCheat deleted" or "No AntiCheat found",
                Duration = 3,
            })
        end
    end
})

Tab:Toggle({
    Title = "Auto Shovel Farm",
    Desc = "Auto equip Shovel + Auto resume if died + Noclip",
    Default = false,
    Callback = function(state)
        farming = state
        setNoclip(state)
        if farming then
            equipShovel()
            task.spawn(farmLoop)
            WindUI:Notify({ Title = "Auto Farm ON", Content = "Shovel auto-equipped, will resume if you die", Duration = 3 })
        else
            WindUI:Notify({ Title = "Auto Farm OFF", Content = "Stopped", Duration = 3 })
        end
    end
})

Tab:Toggle({
    Title = "Auto Flag Farm",
    Desc = "Noclip + Speed 16 | Blue only | D: spin 10s then repeat",
    Default = false,
    Callback = function(state)
        if state then
            if isWrongTeam() then
                WindUI:Notify({ Title = "Cannot Start", Content = "This team is not compatible yet!", Duration = 4 })
                flagFarming = false
                return
            end
            flagFarming = true
            setNoclip(true)
            task.spawn(flagLoop)
            WindUI:Notify({ Title = "Flag Farm ON", Content = "Noclip ON, Speed 16", Duration = 3 })
        else
            flagFarming = false
            setNoclip(false)
            WindUI:Notify({ Title = "Flag Farm OFF", Content = "Noclip OFF, Stopped", Duration = 3 })
        end
    end
})
