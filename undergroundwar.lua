-- Boost Hub | Auto Farm
local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Window = WindUI:CreateWindow({
    Title = "BoostHub",
    Icon = "shovel",
    Author = "xeavz",
    Folder = "DirtyBoostHub",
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
local noclipConn = nil

local function getHRP()
    local char = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
    return char:WaitForChild("HumanoidRootPart")
end

local function setNoclip(state)
    if state then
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
        if noclipConn then
            noclipConn:Disconnect()
            noclipConn = nil
        end
        -- restore collision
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

local function tweenTo(pos, time)
    local hrp = getHRP()
    local tween = TweenService:Create(hrp, TweenInfo.new(time, Enum.EasingStyle.Linear), {
        CFrame = CFrame.new(pos)
    })
    tween:Play()
    tween.Completed:Wait()
end

local function farmLoop()
    while farming do
        local dirts = getDirts()
        local hrp = getHRP()
        table.sort(dirts, function(a, b)
            return (a.Position - hrp.Position).Magnitude < (b.Position - hrp.Position).Magnitude
        end)

        if #dirts == 0 then
            task.wait(1)
            continue
        end

        for _, dirt in ipairs(dirts) do
            if not farming then break end
            if not dirt or not dirt.Parent then continue end
            if dirt.Transparency == 1 then continue end

            local targetPos = dirt.Position + Vector3.new(0, 3, 0)
            local underPos = targetPos + Vector3.new(0, -10, 0)

            -- 1. Underground tween to target
            tweenTo(underPos, 0.8)
            if not farming then break end

            -- 2. Tween up to dirt
            tweenTo(targetPos, 0.5)
            if not farming then break end

            -- 3. Wait 2 seconds (digging)
            local char = LocalPlayer.Character
            if char then
                local tool = char:FindFirstChildOfClass("Tool")
                if tool then
                    for i = 1, 2 do
                        if not farming then break end
                        pcall(function() tool:Activate() end)
                        task.wait(1)
                    end
                else
                    task.wait(2)
                end
            else
                task.wait(2)
            end

            if not farming then break end

            -- 4. Tween back underground
            tweenTo(underPos, 0.5)
            task.wait(0.2)
        end

        task.wait(0.5)
    end
end

Tab:Button({
    Title = "Delete AntiCheat",
    Desc = "Deletes AntiCheat",
    Callback = function()
        local anti = workspace:FindFirstChild("AntiCheat")
        if anti then
            anti:Destroy()
            WindUI:Notify({ Title = "Deleted", Content = "AntiDirt folder deleted", Duration = 3 })
        else
            local found = false
            for _, v in ipairs(game:GetDescendants()) do
                if v.Name == "AntiCheat" then
                    v:Destroy()
                    found = true
                end
            end
            WindUI:Notify({
                Title = found and "Deleted" or "Not Found",
                Content = found and "AntiCheat deleted" or "No AntiCheat folder found",
                Duration = 3,
            })
        end
    end
})

Tab:Toggle({
    Title = "Auto Shovel Farm",
    Desc = "Noclip + Tweens underground -> up -> wait 2s -> underground -> next Dirt",
    Default = false,
    Callback = function(state)
        farming = state
        setNoclip(state)
        if farming then
            task.spawn(farmLoop)
            WindUI:Notify({ Title = "Auto Farm ON", Content = "Noclip ON, Farming Dirt...", Duration = 3 })
        else
            WindUI:Notify({ Title = "Auto Farm OFF", Content = "Noclip OFF, Stopped", Duration = 3 })
        end
    end
})
