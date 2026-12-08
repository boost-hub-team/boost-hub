local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")
local Lighting = game:GetService("Lighting")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local VirtualUser = game:GetService("VirtualUser")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local function FallbackNotify(title, content, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = tostring(title or "Boost Hub"),
            Text = tostring(content or ""),
            Duration = tonumber(duration) or 4,
        })
    end)
end

local success, Rayfield = pcall(function()
    local raw = game:HttpGet("https://sirius.menu/rayfield")
    if type(raw) == "string" and raw ~= "" then
        local fn, loadErr = loadstring(raw)
        if type(fn) == "function" then
            return fn()
        end
        warn("[Boost Hub] Rayfield compile error:", tostring(loadErr))
    end
    return nil
end)

if not success or type(Rayfield) ~= "table" then
    FallbackNotify("Boost Hub Error", "Failed to load Rayfield UI library.", 8)
    return
end

local uiReady = false

local function Notify(title, content, duration)
    local t = tostring(title or "Boost Hub")
    local c = tostring(content or "")
    local d = tonumber(duration) or 4

    if uiReady and type(Rayfield) == "table" and type(Rayfield.Notify) == "function" then
        local ok, err = pcall(function()
            Rayfield:Notify({
                Title = t,
                Content = c,
                Duration = d,
                Image = "bell",
            })
        end)
        if not ok then
            warn("[Boost Hub Notify Error]:", tostring(err))
            FallbackNotify(t, c, d)
        end
    else
        FallbackNotify(t, c, d)
    end
end

local TARGET_PLACE_ID = 12069083555
if game.PlaceId ~= TARGET_PLACE_ID then
    FallbackNotify("Wrong Game!", "Wrong Game! Are you sure that you are playing PLS WAIT?", 10)
    return
end

getgenv().BoostHubConfig = getgenv().BoostHubConfig or {
    AutoCatClick = false,
    AutoRNG = false,
    AutoGoal = false,
    AutoCollectOrbs = false,
    AutoBeg = false,
    AutoClaimStand = false,
    AntiBanEnabled = true,
    AutoChatSpam = false,
    Disable3DRender = false,
    WalkSpeed = 16,
    JumpPower = 50,
    CatClickDelay = 100,
    RNGDelay = 15,
    AutoAvoidObstacles = true,
    AutoBegMultiChat = true,
    TimedServerHop = false,
    TimedHopDelay = 15,
}

local cfg = getgenv().BoostHubConfig
cfg.WalkSpeed = tonumber(cfg.WalkSpeed) or 16
cfg.JumpPower = tonumber(cfg.JumpPower) or 50
cfg.CatClickDelay = tonumber(cfg.CatClickDelay) or 100
cfg.RNGDelay = tonumber(cfg.RNGDelay) or 15
cfg.TimedHopDelay = tonumber(cfg.TimedHopDelay) or 15
if cfg.AntiBanEnabled == nil then cfg.AntiBanEnabled = true end
if cfg.AutoAvoidObstacles == nil then cfg.AutoAvoidObstacles = true end
if cfg.AutoBegMultiChat == nil then cfg.AutoBegMultiChat = true end

getgenv().CatClickDelay = cfg.CatClickDelay / 1000
getgenv().RNGDelay = cfg.RNGDelay
getgenv().AntiBanEnabled = cfg.AntiBanEnabled

local isSyncingUI = false
local textGenText = "Type Something Here"
local textGenFont = "FredokaOne"
local textGenColor = "#ff0000"
local textGenStrokeColor = "#000000"
local textGenThickness = 1
local customAudioId = ""
local activeCustomSound = nil
local originalVolumes = {}
local morphTargetName = ""

local autoChatMessages = {
    "Every robux is appreciated!",
    "Thank for your donations! Goal is 5k",
    "Any given amount will be appreciated!",
    "My goal is to reach 5k and buy a new avatar!",
    "Currently afk. Any given amount will be appreciated!",
}

local autoBegSayEnabled = true
local autoBegMessageTemplate = "Hello %s, would you like to donate me? Any donation is highly appreciated :D"
local autoBegChatMessages = {
    "Hello %s, would you like to donate me? Any donation is highly appreciated :D",
    "Hey %s! Every robux helps me reach my goal!",
    "Hi %s, spare some robux if you can please!",
    "Hello %s, appreciate any donation you can give!",
    "Hey %s! Goal is 5k, any bit helps out a lot!",
}

local timedHopThread = nil
local timedHopMinutes = cfg.TimedHopDelay
local configInputName = "DefaultConfig"
local selectedConfigDropdown = "DefaultConfig"
local autoLoadConfigName = ""

local function getCharacterParts()
    local char = LocalPlayer and LocalPlayer.Character
    if not char or not char.Parent then
        return nil, nil, nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    return char, hrp, hum
end

local function getHttpRequest()
    if type(syn) == "table" and type(syn.request) == "function" then
        return syn.request
    end
    if type(http) == "table" and type(http.request) == "function" then
        return http.request
    end
    if type(http_request) == "function" then
        return http_request
    end
    if type(request) == "function" then
        return request
    end
    return nil
end

local function fetchServers(placeId, sortOrder, maxPages)
    local req = getHttpRequest()
    if not req then
        return nil, "Executor HTTP request function unavailable."
    end

    local collected = {}
    local cursor = ""
    local pages = tonumber(maxPages) or 1

    for _ = 1, pages do
        local url = string.format(
            "https://games.roblox.com/v1/games/%d/servers/0?sortOrder=%s&limit=100",
            placeId,
            tostring(sortOrder or "Desc")
        )
        if cursor ~= "" then
            url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
        end

        local ok, raw = pcall(function()
            return req({ Url = url, Method = "GET" })
        end)

        if not ok or type(raw) ~= "table" or type(raw.Body) ~= "string" then
            break
        end

        local decodedOk, data = pcall(function()
            return HttpService:JSONDecode(raw.Body)
        end)

        if not decodedOk or type(data) ~= "table" or type(data.data) ~= "table" then
            break
        end

        for _, server in ipairs(data.data) do
            if type(server) == "table"
                and type(server.id) == "string"
                and server.id ~= game.JobId
                and type(server.playing) == "number"
                and type(server.maxPlayers) == "number"
                and server.playing > 0
                and server.playing < server.maxPlayers then
                table.insert(collected, server)
            end
        end

        cursor = type(data.nextPageCursor) == "string" and data.nextPageCursor or ""
        if cursor == "" then
            break
        end
    end

    return collected, nil
end

local function hopToServerId(targetJobId)
    if not LocalPlayer then return end
    if type(targetJobId) == "string" and targetJobId ~= "" then
        pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, targetJobId, LocalPlayer)
        end)
    else
        pcall(function()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end)
    end
end

local adminList = { "valchuuz", "angel019999", "bvetterdays", "HayyanPro167", "HayyanProRBX" }

local function checkAndHopForAdmins(player)
    if not player or player == LocalPlayer then return false end
    local pName = string.lower(tostring(player.Name or ""))
    local pDisp = string.lower(tostring(player.DisplayName or ""))

    for _, adminName in ipairs(adminList) do
        local targetLower = string.lower(adminName)
        if pName == targetLower or pDisp == targetLower then
            Notify("Admin Detected!", "Admin joined the server. Hopping to protect your account.", 10)
            task.wait(1.5)
            local servers = fetchServers(game.PlaceId, "Desc", 1)
            if servers and #servers > 0 then
                hopToServerId(servers[math.random(1, #servers)].id)
            else
                hopToServerId(nil)
            end
            return true
        end
    end
    return false
end

for _, p in ipairs(Players:GetPlayers()) do
    checkAndHopForAdmins(p)
end

Players.PlayerAdded:Connect(function(p)
    if not p then return end
    p.CharacterAdded:Connect(function()
        checkAndHopForAdmins(p)
    end)
    checkAndHopForAdmins(p)
end)

local updateTogglesAndSettings
local applyAutoCatClick, applyAutoRNG, applyAutoGoal, applyAutoCollectOrbs, applyAutoClaimStand, applyAutoBeg, applyAutoChatSpam, applyDisable3DRender

local function sanitizeConfigName(name)
    return tostring(name or ""):gsub("[\\/:*?\"<>|]", "")
end

local function getSavedConfigsList()
    local list = { "DefaultConfig" }
    pcall(function()
        if type(makefolder) == "function" then
            pcall(function() makefolder("BoostHubConfigs") end)
        end
        if type(listfiles) == "function" then
            local files = listfiles("BoostHubConfigs")
            if type(files) == "table" then
                for _, file in ipairs(files) do
                    local rawName = tostring(file):match("([^/\\]+)$")
                    if rawName and rawName:sub(-5) == ".json" then
                        local configName = rawName:sub(1, -6)
                        if configName ~= "" and configName ~= "AutoLoadConfig" and not table.find(list, configName) then
                            table.insert(list, configName)
                        end
                    end
                end
            end
        end
    end)
    return list
end

local function saveConfiguration(configName)
    if type(writefile) ~= "function" then
        Notify("Error", "Your executor does not support writefile!", 5)
        return
    end
    local safeName = sanitizeConfigName(configName)
    if safeName == "" then
        Notify("Error", "Invalid configuration name!", 4)
        return
    end

    local ok, err = pcall(function()
        if type(makefolder) == "function" then
            pcall(function() makefolder("BoostHubConfigs") end)
        end
        local configData = {
            AutoCatClick = cfg.AutoCatClick == true,
            AutoRNG = cfg.AutoRNG == true,
            AutoGoal = cfg.AutoGoal == true,
            AutoCollectOrbs = cfg.AutoCollectOrbs == true,
            AutoBeg = cfg.AutoBeg == true,
            AutoClaimStand = cfg.AutoClaimStand == true,
            AntiBanEnabled = getgenv().AntiBanEnabled == true,
            AutoChatSpam = cfg.AutoChatSpam == true,
            Disable3DRender = cfg.Disable3DRender == true,
            WalkSpeed = cfg.WalkSpeed,
            JumpPower = cfg.JumpPower,
            CatClickDelay = cfg.CatClickDelay,
            RNGDelay = cfg.RNGDelay,
            AutoBegSay = autoBegSayEnabled == true,
            AutoBegMessage = autoBegMessageTemplate,
            AutoAvoidObstacles = cfg.AutoAvoidObstacles == true,
            AutoBegMultiChat = cfg.AutoBegMultiChat == true,
            TimedServerHop = cfg.TimedServerHop == true,
            TimedHopDelay = cfg.TimedHopDelay,
        }
        writefile("BoostHubConfigs/" .. safeName .. ".json", HttpService:JSONEncode(configData))
    end)

    if ok then
        Notify("Configuration Saved", "Successfully saved configuration: " .. safeName, 3)
    else
        Notify("Save Error", tostring(err), 6)
    end
end

local function loadConfiguration(configName)
    if type(readfile) ~= "function" then
        Notify("Error", "Your executor does not support readfile!", 5)
        return
    end
    local safeName = sanitizeConfigName(configName)
    if safeName == "" then
        Notify("Load Error", "Configuration name is empty!", 4)
        return
    end

    local ok, content = pcall(function()
        return readfile("BoostHubConfigs/" .. safeName .. ".json")
    end)

    if not ok or type(content) ~= "string" then
        Notify("Load Error", "Config file '" .. safeName .. "' not found!", 4)
        return
    end

    local decodeOk, data = pcall(function()
        return HttpService:JSONDecode(content)
    end)

    if not decodeOk or type(data) ~= "table" then
        Notify("Load Error", "Failed to parse JSON configuration file.", 4)
        return
    end

    cfg.WalkSpeed = tonumber(data.WalkSpeed) or 16
    cfg.JumpPower = tonumber(data.JumpPower) or 50
    cfg.CatClickDelay = tonumber(data.CatClickDelay) or 100
    getgenv().CatClickDelay = cfg.CatClickDelay / 1000
    cfg.RNGDelay = tonumber(data.RNGDelay) or 15
    getgenv().RNGDelay = cfg.RNGDelay

    getgenv().AntiBanEnabled = data.AntiBanEnabled ~= false
    cfg.AntiBanEnabled = getgenv().AntiBanEnabled
    autoBegSayEnabled = data.AutoBegSay ~= false
    if type(data.AutoBegMessage) == "string" and data.AutoBegMessage ~= "" then
        autoBegMessageTemplate = data.AutoBegMessage
    end

    cfg.AutoAvoidObstacles = data.AutoAvoidObstacles ~= false
    cfg.AutoBegMultiChat = data.AutoBegMultiChat ~= false
    cfg.TimedHopDelay = tonumber(data.TimedHopDelay) or 15
    timedHopMinutes = cfg.TimedHopDelay

    applyAutoCatClick(data.AutoCatClick == true)
    applyAutoRNG(data.AutoRNG == true)
    applyAutoGoal(data.AutoGoal == true)
    applyAutoCollectOrbs(data.AutoCollectOrbs == true)
    applyAutoClaimStand(data.AutoClaimStand == true)
    applyAutoBeg(data.AutoBeg == true)
    applyAutoChatSpam(data.AutoChatSpam == true)
    applyDisable3DRender(data.Disable3DRender == true)
    cfg.TimedServerHop = data.TimedServerHop == true

    local _, _, hum = getCharacterParts()
    if hum then
        pcall(function()
            hum.WalkSpeed = cfg.WalkSpeed
            hum.UseJumpPower = true
            hum.JumpPower = cfg.JumpPower
        end)
    end

    if updateTogglesAndSettings then
        updateTogglesAndSettings()
    end
    Notify("Configuration Loaded", "Loaded configuration: " .. safeName, 3)
end

local Window = Rayfield:CreateWindow({
    Name = "Boost Hub",
    Icon = 0,
    LoadingTitle = "Boost Hub",
    LoadingSubtitle = "by xeavz",
    Theme = "Default",
    DisableRayfieldPrompts = false,
    DisableBuildWarnings = false,
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "BoostHubConfigs",
        FileName = "BoostHubSave",
    },
    Discord = {
        Enabled = true,
        Invite = "gydHWv8Bx",
        RememberJoins = true,
    },
    KeySystem = true,
    KeySettings = {
        Title = "Boost Hub - Key System",
        Subtitle = "Enter your key to continue",
        Note = "Get your key from our Discord: https://discord.gg/gydHWv8Bx",
        FileName = "BoostHubKeyFile",
        SaveKey = true,
        GrabKeyFromSite = false,
        Key = { "boosthubkeyyea" },
    },
})

uiReady = true

local MainTab = Window:CreateTab("Main", 4483362458)
local FarmTab = Window:CreateTab("Farm", 4483362458)
local EventsTab = Window:CreateTab("Events", 4483362458)
local ClientTab = Window:CreateTab("Client", 4483362458)
local AutomationTab = Window:CreateTab("Automation", 4483362458)
local HopTab = Window:CreateTab("Hop", 4483362458)
local TeleportTab = Window:CreateTab("Teleport", 4483362458)
local VisualTab = Window:CreateTab("Visual", 4483362458)
local ConfigureTab = Window:CreateTab("Configure", 4483362458)
local OtherTab = Window:CreateTab("Other", 4483362458)
local SettingsTab = Window:CreateTab("Settings", 4483362458)

local function SendChatMessage(msg)
    if type(msg) ~= "string" or msg == "" then return end
    pcall(function()
        if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
            local channels = TextChatService:FindFirstChild("TextChannels")
            local generalChannel = channels and channels:FindFirstChild("RBXGeneral")
            if generalChannel and type(generalChannel.SendAsync) == "function" then
                generalChannel:SendAsync(msg)
                return
            end
        end
        local legacyRemote = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
        local sayReq = legacyRemote and legacyRemote:FindFirstChild("SayMessageRequest")
        if sayReq and type(sayReq.FireServer) == "function" then
            sayReq:FireServer(msg, "All")
        end
    end)
end

local obstacleKeywords = { "chair", "seat", "trampoline", "piano", "obby", "stage", "bounce" }

local function isObstacle(instance)
    if not instance then return false end
    local name = string.lower(tostring(instance.Name or ""))
    local parent = instance.Parent
    local parentName = parent and string.lower(tostring(parent.Name or "")) or ""
    for _, kw in ipairs(obstacleKeywords) do
        if string.find(name, kw, 1, true) or (parentName ~= "" and string.find(parentName, kw, 1, true)) then
            return true
        end
    end
    return false
end

local function avoidObstaclesNear(position)
    if not cfg.AutoAvoidObstacles or typeof(position) ~= "Vector3" then
        return position
    end
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj and obj:IsA("BasePart") then
            local ok, isObs = pcall(isObstacle, obj)
            if ok and isObs then
                local delta = position - obj.Position
                if delta.Magnitude < 6 and delta.Magnitude > 0.01 then
                    local offset = delta.Unit * 5
                    return position + Vector3.new(offset.X, 0, offset.Z)
                end
            end
        end
    end
    return position
end

local function HasClaimedStand()
    if not LocalPlayer then return false end
    local displayLower = string.lower(tostring(LocalPlayer.DisplayName or ""))
    local nameLower = string.lower(tostring(LocalPlayer.Name or ""))
    local char = LocalPlayer.Character
    local coreGui = nil
    pcall(function() coreGui = game:GetService("CoreGui") end)

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj and not obj:IsA("Tool")
            and (not char or not obj:IsDescendantOf(char))
            and (not coreGui or not obj:IsDescendantOf(coreGui)) then
            if obj:IsA("TextLabel") or obj:IsA("TextBox") then
                local text = string.lower(tostring(obj.Text or ""))
                if text ~= "" and ((displayLower ~= "" and string.find(text, displayLower, 1, true)) or (nameLower ~= "" and string.find(text, nameLower, 1, true))) then
                    local parent1 = obj.Parent
                    local parent2 = parent1 and parent1.Parent
                    local p1 = parent1 and string.lower(tostring(parent1.Name or "")) or ""
                    local p2 = parent2 and string.lower(tostring(parent2.Name or "")) or ""
                    if (string.find(p1, "stand", 1, true) or string.find(p2, "stand", 1, true) or string.find(text, "stand", 1, true))
                        and not string.find(p1, "shop", 1, true) and not string.find(p2, "shop", 1, true) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

local function AttemptClaimStand()
    if HasClaimedStand() then
        return false
    end
    local char, hrp = getCharacterParts()
    if not char or not hrp then return false end

    local originalCFrame = hrp.CFrame
    local emitters = {}

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj and obj:IsA("BasePart") and not obj:IsDescendantOf(char) then
            local nLower = string.lower(tostring(obj.Name or ""))
            if (string.find(nLower, "baseemitter", 1, true) or string.find(nLower, "stand", 1, true))
                and not string.find(nLower, "shop", 1, true) then
                table.insert(emitters, obj)
            end
        end
    end

    if #emitters == 0 then
        return false
    end

    for i = #emitters, 2, -1 do
        local j = math.random(1, i)
        emitters[i], emitters[j] = emitters[j], emitters[i]
    end

    local claimed = false
    for _, targetPart in ipairs(emitters) do
        if targetPart and targetPart.Parent then
            pcall(function()
                if hrp and hrp.Parent then
                    hrp.CFrame = targetPart.CFrame + Vector3.new(0, 3, 0)
                end
            end)
            task.wait(0.4)

            local prompt = nil
            local parentModel = targetPart.Parent
            if parentModel then
                for _, desc in ipairs(parentModel:GetDescendants()) do
                    if desc and desc:IsA("ProximityPrompt") and desc.Enabled then
                        prompt = desc
                        break
                    end
                end
            end

            if not prompt then
                for _, desc in ipairs(workspace:GetDescendants()) do
                    if desc and desc:IsA("ProximityPrompt") and desc.Enabled then
                        local pPart = desc.Parent
                        if pPart and pPart:IsA("BasePart") and (pPart.Position - targetPart.Position).Magnitude < 15 then
                            prompt = desc
                            break
                        end
                    end
                end
            end

            if prompt then
                if type(fireproximityprompt) == "function" then
                    pcall(function() fireproximityprompt(prompt) end)
                else
                    pcall(function()
                        if prompt.InputHoldBegin and prompt.InputHoldEnd then
                            prompt:InputHoldBegin()
                            task.wait(0.1)
                            prompt:InputHoldEnd()
                        end
                    end)
                end

                local startTime = tick()
                while tick() - startTime < 2 do
                    pcall(function()
                        if hrp and hrp.Parent and targetPart and targetPart.Parent then
                            hrp.CFrame = targetPart.CFrame + Vector3.new(0, 3, 0)
                        end
                    end)
                    task.wait(0.2)
                end
                task.wait(1)
                if HasClaimedStand() then
                    claimed = true
                    break
                end
            end
        end
    end

    pcall(function()
        if hrp and hrp.Parent then
            hrp.CFrame = originalCFrame
        end
    end)
    return claimed
end

-- MAIN TAB
MainTab:CreateSection("Hub Updates")
MainTab:CreateButton({
    Name = "View Update Log",
    Callback = function()
        Notify(
            "Boost Hub - Update Log",
            "[+] Added Winter Wonderland: Find All 12 Elfes\n[+] Added Auto Avoid Obstacles\n[+] Added Multi-Chat Spammer for Auto Beg\n[+] Added Timed Auto Server Hop\n[+] Added Hop To Most Players Server",
            12
        )
    end,
})

MainTab:CreateSection("Player Stats")
local walkSpeedSlider = MainTab:CreateSlider({
    Name = "Walk Speed",
    Range = { 16, 300 },
    Increment = 1,
    Suffix = " WS",
    CurrentValue = cfg.WalkSpeed,
    Flag = "WalkSpeedSlider",
    Callback = function(speed)
        cfg.WalkSpeed = tonumber(speed) or 16
        local _, _, hum = getCharacterParts()
        if hum then
            hum.WalkSpeed = cfg.WalkSpeed
        end
        if not isSyncingUI and cfg.WalkSpeed > 16 and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
        end
    end,
})

local jumpPowerSlider = MainTab:CreateSlider({
    Name = "Jump Power",
    Range = { 50, 400 },
    Increment = 1,
    Suffix = " JP",
    CurrentValue = cfg.JumpPower,
    Flag = "JumpPowerSlider",
    Callback = function(power)
        cfg.JumpPower = tonumber(power) or 50
        local _, _, hum = getCharacterParts()
        if hum then
            hum.UseJumpPower = true
            hum.JumpPower = cfg.JumpPower
        end
        if not isSyncingUI and cfg.JumpPower > 50 and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
        end
    end,
})

MainTab:CreateSection("Performance Settings")
applyDisable3DRender = function(state)
    cfg.Disable3DRender = state == true
    pcall(function()
        if RunService.Set3dRenderingEnabled then
            RunService:Set3dRenderingEnabled(not cfg.Disable3DRender)
        end
    end)
end

local renderToggle = MainTab:CreateToggle({
    Name = "Disable 3D Render",
    CurrentValue = cfg.Disable3DRender,
    Flag = "Disable3DRenderToggle",
    Callback = function(state)
        applyDisable3DRender(state)
        if not isSyncingUI then
            Notify("3D Render", state and "3D Rendering Disabled!" or "3D Rendering Enabled!", 3)
        end
    end,
})

MainTab:CreateSection("Movement Abilities")
local flying = false
local flySpeed = 50
local bodyVel, bodyGyro
local flyConnection

MainTab:CreateToggle({
    Name = "Fly",
    CurrentValue = false,
    Flag = "FlyToggle",
    Callback = function(state)
        flying = state == true
        if flying and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        local _, hrp, humanoid = getCharacterParts()

        if flying then
            if not hrp or not humanoid then
                flying = false
                return
            end
            if bodyVel then pcall(function() bodyVel:Destroy() end) bodyVel = nil end
            if bodyGyro then pcall(function() bodyGyro:Destroy() end) bodyGyro = nil end

            bodyVel = Instance.new("BodyVelocity")
            bodyVel.MaxForce = Vector3.new(1e9, 1e9, 1e9)
            bodyVel.Velocity = Vector3.zero
            bodyVel.Parent = hrp

            bodyGyro = Instance.new("BodyGyro")
            bodyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
            bodyGyro.CFrame = hrp.CFrame
            bodyGyro.Parent = hrp

            humanoid.PlatformStand = true
            if flyConnection then flyConnection:Disconnect() flyConnection = nil end

            flyConnection = RunService.RenderStepped:Connect(function()
                if not flying or not hrp or not hrp.Parent or not humanoid or not humanoid.Parent then
                    if flyConnection then flyConnection:Disconnect() flyConnection = nil end
                    return
                end
                local cam = workspace.CurrentCamera
                local moveDir = Vector3.zero
                if cam then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + cam.CFrame.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - cam.CFrame.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - cam.CFrame.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + cam.CFrame.RightVector end
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir = moveDir + Vector3.new(0, 1, 0) end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir = moveDir - Vector3.new(0, 1, 0) end
                if moveDir.Magnitude == 0 then
                    local joyDir = humanoid.MoveDirection
                    if joyDir.Magnitude > 0 then
                        moveDir = joyDir
                    end
                    if humanoid.Jump then
                        moveDir = moveDir + Vector3.new(0, 1, 0)
                    end
                end
                if moveDir.Magnitude > 1 then
                    moveDir = moveDir.Unit
                end
                if bodyVel then bodyVel.Velocity = moveDir * flySpeed end
                if cam and bodyGyro then
                    bodyGyro.CFrame = cam.CFrame
                end
            end)
        else
            if flyConnection then flyConnection:Disconnect() flyConnection = nil end
            if bodyVel then pcall(function() bodyVel:Destroy() end) bodyVel = nil end
            if bodyGyro then pcall(function() bodyGyro:Destroy() end) bodyGyro = nil end
            if humanoid and humanoid.Parent then
                humanoid.PlatformStand = false
            end
        end
    end,
})

local infiniteJump = false
MainTab:CreateToggle({
    Name = "Infinite Jump",
    CurrentValue = false,
    Flag = "InfiniteJumpToggle",
    Callback = function(state)
        infiniteJump = state == true
        if infiniteJump and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
        end
    end,
})

UserInputService.JumpRequest:Connect(function()
    if infiniteJump then
        local _, _, hum = getCharacterParts()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

local noclip = false
MainTab:CreateToggle({
    Name = "Noclip",
    CurrentValue = false,
    Flag = "NoclipToggle",
    Callback = function(state)
        noclip = state == true
        if noclip and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
        end
    end,
})

RunService.Stepped:Connect(function()
    if noclip then
        local char = getCharacterParts()
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part and part:IsA("BasePart") then
                    part.CanCollide = false
                end
            end
        end
    end
end)

MainTab:CreateToggle({
    Name = "Anchor Character",
    CurrentValue = false,
    Flag = "AnchorCharacterToggle",
    Callback = function(state)
        local _, hrp = getCharacterParts()
        if hrp then
            hrp.Anchored = state == true
        end
    end,
})

local invisSavedTransparencies = {}
MainTab:CreateToggle({
    Name = "Invisible",
    CurrentValue = false,
    Flag = "InvisibleToggle",
    Callback = function(state)
        local char = getCharacterParts()
        if not char then return end
        if state then
            if not getgenv().AntiBanEnabled then
                Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
            end
            invisSavedTransparencies = {}
            for _, v in ipairs(char:GetDescendants()) do
                if v and (v:IsA("BasePart") or v:IsA("Decal") or v:IsA("Texture")) then
                    invisSavedTransparencies[v] = v.Transparency
                    v.Transparency = 1
                end
            end
        else
            for v, trans in pairs(invisSavedTransparencies) do
                if v and v.Parent then
                    pcall(function() v.Transparency = trans end)
                end
            end
            invisSavedTransparencies = {}
        end
    end,
})

local lowGravity = false
local origGravity = workspace.Gravity
MainTab:CreateToggle({
    Name = "Low Gravity",
    CurrentValue = false,
    Flag = "LowGravityToggle",
    Callback = function(state)
        lowGravity = state == true
        if lowGravity then
            if not getgenv().AntiBanEnabled then
                Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
            end
            origGravity = workspace.Gravity
            workspace.Gravity = 60
            Notify("Low Gravity", "Low Gravity enabled!", 3)
        else
            workspace.Gravity = origGravity
            Notify("Low Gravity", "Gravity restored to normal.", 3)
        end
    end,
})

MainTab:CreateSection("Protection & Player Tools")
local antiAfkConnection
MainTab:CreateToggle({
    Name = "Anti AFK",
    CurrentValue = true,
    Flag = "AntiAFKToggle",
    Callback = function(state)
        getgenv().AntiAfk = state == true
        if antiAfkConnection then antiAfkConnection:Disconnect() antiAfkConnection = nil end
        if getgenv().AntiAfk and LocalPlayer then
            antiAfkConnection = LocalPlayer.Idled:Connect(function()
                if getgenv().AntiAfk then
                    pcall(function()
                        VirtualUser:CaptureController()
                        VirtualUser:ClickButton2(Vector2.new())
                    end)
                    Notify("Anti AFK", "Prevented AFK Kick!", 2)
                end
            end)
        end
    end,
})

local antiFlingConnection
MainTab:CreateToggle({
    Name = "Anti Fling",
    CurrentValue = false,
    Flag = "AntiFlingToggle",
    Callback = function(state)
        getgenv().AntiFling = state == true
        if antiFlingConnection then antiFlingConnection:Disconnect() antiFlingConnection = nil end
        if getgenv().AntiFling then
            antiFlingConnection = RunService.Stepped:Connect(function()
                if not getgenv().AntiFling then return end
                for _, player in ipairs(Players:GetPlayers()) do
                    if player and player ~= LocalPlayer and player.Character then
                        for _, part in ipairs(player.Character:GetDescendants()) do
                            if part and part:IsA("BasePart") then
                                part.CanCollide = false
                            end
                        end
                    end
                end
            end)
        end
    end,
})

local targetPlayerName = ""
MainTab:CreateInput({
    Name = "Target Player",
    CurrentValue = "",
    PlaceholderText = "Player Name...",
    RemoveTextAfterFocusLost = false,
    Flag = "TargetPlayerInput",
    Callback = function(text)
        targetPlayerName = tostring(text or "")
    end,
})

MainTab:CreateButton({
    Name = "Teleport To Player",
    Callback = function()
        if targetPlayerName == "" then
            Notify("Error", "Please enter a player name first!", 3)
            return
        end
        if not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        local queryLower = string.lower(targetPlayerName)
        local targetPlayer = nil
        for _, p in ipairs(Players:GetPlayers()) do
            if p and (string.find(string.lower(tostring(p.Name or "")), queryLower, 1, true)
                or string.find(string.lower(tostring(p.DisplayName or "")), queryLower, 1, true)) then
                targetPlayer = p
                break
            end
        end
        local targetHrp = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        local _, myHrp = getCharacterParts()
        if targetHrp and myHrp then
            myHrp.CFrame = targetHrp.CFrame + Vector3.new(0, 3, 0)
            Notify("Teleported", "Teleported to " .. tostring(targetPlayer.DisplayName), 3)
        else
            Notify("Error", "Player not found or character missing!", 3)
        end
    end,
})

-- FARM TAB
FarmTab:CreateSection("Automation Delays")
local catClickDelaySlider = FarmTab:CreateSlider({
    Name = "Adjust Delay Of Click (Ms)",
    Range = { 100, 10000 },
    Increment = 50,
    Suffix = " ms",
    CurrentValue = cfg.CatClickDelay,
    Flag = "CatClickDelaySlider",
    Callback = function(ms)
        local val = tonumber(ms) or 100
        cfg.CatClickDelay = val
        getgenv().CatClickDelay = val / 1000
    end,
})

local rngDelaySlider = FarmTab:CreateSlider({
    Name = "Adjust Delay For Auto RNG (Sec)",
    Range = { 5, 50 },
    Increment = 1,
    Suffix = " sec",
    CurrentValue = cfg.RNGDelay,
    Flag = "RNGDelaySlider",
    Callback = function(sec)
        local val = tonumber(sec) or 15
        cfg.RNGDelay = val
        getgenv().RNGDelay = val
    end,
})

FarmTab:CreateSection("Automation Toggles")
local gato = nil
local function acharGato()
    if gato and gato.Parent then return gato end
    for _, o in ipairs(workspace:GetDescendants()) do
        if o and o:IsA("ClickDetector") and o.Parent then
            local n = string.lower(tostring(o.Parent.Name or ""))
            if string.find(n, "cat", 1, true) or string.find(n, "gato", 1, true) or string.find(n, "leader", 1, true) or string.find(n, "clic", 1, true) then
                gato = o
                return o
            end
        end
    end
    return nil
end

local function clickLoop(alvo)
    local cx = (type(getconnections) == "function" and getconnections(alvo.MouseClick)) or {}
    while getgenv().AutoCatClick and alvo and alvo.Parent do
        if type(cx) == "table" and #cx > 0 then
            for _, c in ipairs(cx) do
                if (type(c) == "table" or type(c) == "userdata") and type(c.Fire) == "function" then
                    pcall(function() c:Fire() end)
                end
            end
        elseif type(fireclickdetector) == "function" then
            pcall(function() fireclickdetector(alvo) end)
        end
        local delayVal = tonumber(getgenv().CatClickDelay) or 0.1
        if getgenv().AntiBanEnabled then
            delayVal = delayVal + math.random(1, 10) / 100
        end
        task.wait(delayVal)
    end
end

applyAutoCatClick = function(state)
    local active = state == true
    getgenv().AutoCatClick = active
    cfg.AutoCatClick = active
    if active then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        local tgt = acharGato()
        if tgt then
            if not isSyncingUI then
                Notify("Auto Cat Click", "Status: Successfully clicking!", 3)
            end
            task.spawn(clickLoop, tgt)
        else
            if not isSyncingUI then
                Notify("Auto Cat Click", "Status: Cat target not found.", 3)
            end
            getgenv().AutoCatClick = false
            cfg.AutoCatClick = false
        end
    else
        gato = nil
    end
end

local catClickToggle = FarmTab:CreateToggle({
    Name = "Auto Cat Click",
    CurrentValue = cfg.AutoCatClick,
    Flag = "AutoCatClickToggle",
    Callback = function(state)
        applyAutoCatClick(state)
    end,
})

applyAutoRNG = function(state)
    local active = state == true
    getgenv().AutoRNG = active
    cfg.AutoRNG = active
    if active then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        task.spawn(function()
            while getgenv().AutoRNG do
                local rngPart = workspace:FindFirstChild("RNGButton", true)
                local _, hrp = getCharacterParts()
                if rngPart and rngPart:IsA("PVInstance") and hrp then
                    pcall(function()
                        hrp.CFrame = rngPart:GetPivot() + Vector3.new(0, 3, 0)
                    end)
                end
                local delaySec = tonumber(getgenv().RNGDelay) or 15
                if getgenv().AntiBanEnabled then
                    delaySec = delaySec + math.random(1, 4)
                end
                local elapsed = 0
                while elapsed < delaySec and getgenv().AutoRNG do
                    task.wait(0.5)
                    elapsed = elapsed + 0.5
                end
            end
        end)
    end
end

local rngToggle = FarmTab:CreateToggle({
    Name = "Auto RNG",
    CurrentValue = cfg.AutoRNG,
    Flag = "AutoRNGToggle",
    Callback = function(state)
        if state and getgenv().AutoGoal then
            Notify("Conflict Warning", "Auto RNG and Auto Goal cannot run at the same time.", 5)
            getgenv().AutoRNG = false
            cfg.AutoRNG = false
            return
        end
        applyAutoRNG(state)
    end,
})

applyAutoGoal = function(state)
    local active = state == true
    getgenv().AutoGoal = active
    cfg.AutoGoal = active
    if not active then return end
    if not isSyncingUI and not getgenv().AntiBanEnabled then
        Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
    end
    task.spawn(function()
        local TWEEN_SPEED = 20
        while getgenv().AutoGoal do
            local _, hrp = getCharacterParts()
            local soccerBall = workspace:FindFirstChild("SoccerBall", true)
            if soccerBall and hrp then
                local ballPart = soccerBall:IsA("BasePart") and soccerBall or soccerBall:FindFirstChildWhichIsA("BasePart", true)
                if ballPart and ballPart.Parent then
                    local originalCanCollide = ballPart.CanCollide
                    ballPart.CanCollide = false
                    local targetPos = ballPart.CFrame + Vector3.new(0, 1.5, -3.5)
                    local distance = (hrp.Position - targetPos.Position).Magnitude
                    local tweenTime = math.max(0.1, distance / TWEEN_SPEED)
                    local tweenInfo = TweenInfo.new(tweenTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
                    local tween = TweenService:Create(hrp, tweenInfo, { CFrame = targetPos })
                    tween:Play()
                    tween.Completed:Wait()
                    if ballPart and ballPart.Parent then
                        ballPart.CanCollide = originalCanCollide
                        if getgenv().AutoGoal then
                            pcall(function()
                                ballPart.Anchored = false
                                ballPart:ApplyImpulse(Vector3.new(0, 10, 80) * ballPart:GetMass())
                                ballPart.AssemblyLinearVelocity = Vector3.new(0, 12, 45)
                            end)
                        end
                    end
                end
            end
            task.wait(4)
        end
    end)
    if not isSyncingUI then
        Notify("Auto Goal", "Auto Goal activated (Tween Speed 20, 4s Push Delay)!", 3)
    end
end

local goalToggle = FarmTab:CreateToggle({
    Name = "Auto Goal",
    CurrentValue = cfg.AutoGoal,
    Flag = "AutoGoalToggle",
    Callback = function(state)
        if state and getgenv().AutoRNG then
            Notify("Conflict Warning", "Auto RNG and Auto Goal cannot run at the same time.", 5)
            getgenv().AutoGoal = false
            cfg.AutoGoal = false
            return
        end
        applyAutoGoal(state)
    end,
})

-- EVENTS TAB
EventsTab:CreateSection("Special Events")
applyAutoCollectOrbs = function(state)
    local active = state == true
    getgenv().AutoCollectOrbs = active
    cfg.AutoCollectOrbs = active
    if active then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        if not isSyncingUI then
            Notify("Auto Collect Orbs", "Started collecting DiscoOrbs!", 3)
        end
        task.spawn(function()
            while getgenv().AutoCollectOrbs do
                local _, hrp = getCharacterParts()
                local orb = workspace:FindFirstChild("DiscoOrb", true)
                if orb and orb:IsA("PVInstance") and hrp then
                    pcall(function()
                        hrp.CFrame = orb:GetPivot() + Vector3.new(0, 3, 0)
                    end)
                else
                    Notify("Auto Collect Orbs", "No more orbs found! Auto Collect stopped.", 4)
                    getgenv().AutoCollectOrbs = false
                    cfg.AutoCollectOrbs = false
                    break
                end
                task.wait(0.3)
            end
        end)
    end
end

local orbsToggle = EventsTab:CreateToggle({
    Name = "Auto Collect Orbs [NEW]",
    CurrentValue = cfg.AutoCollectOrbs,
    Flag = "AutoCollectOrbsToggle",
    Callback = function(state)
        applyAutoCollectOrbs(state)
    end,
})

EventsTab:CreateSection("Winter Wonderland")
local function getTargetCFrame(obj)
    if not obj then return nil end
    if obj:IsA("PVInstance") then
        local ok, cf = pcall(function() return obj:GetPivot() end)
        if ok and typeof(cf) == "CFrame" then return cf end
    end
    local part = obj:FindFirstChildWhichIsA("BasePart", true)
    return part and part.CFrame or nil
end

local function findElfPrompt(elfObj, elfPos)
    if not elfObj then return nil end
    for _, desc in ipairs(elfObj:GetDescendants()) do
        if desc and desc:IsA("ProximityPrompt") then
            return desc
        end
    end
    if typeof(elfPos) == "Vector3" then
        for _, desc in ipairs(workspace:GetDescendants()) do
            if desc and desc:IsA("ProximityPrompt") then
                local parent = desc.Parent
                local pPos = nil
                if parent and parent:IsA("BasePart") then
                    pPos = parent.Position
                elseif parent and parent:IsA("Attachment") and parent.Parent and parent.Parent:IsA("BasePart") then
                    pPos = parent.Parent.Position
                elseif parent and parent:IsA("PVInstance") then
                    local ok, cf = pcall(function() return parent:GetPivot() end)
                    if ok and typeof(cf) == "CFrame" then pPos = cf.Position end
                end
                if pPos and (pPos - elfPos).Magnitude <= 14 then
                    return desc
                end
            end
        end
    end
    return nil
end

local function makeProximityPromptsInstant()
    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc and desc:IsA("ProximityPrompt") then
            pcall(function()
                desc.HoldDuration = 0
                desc.MaxActivationDistance = math.max(desc.MaxActivationDistance, 25)
            end)
        end
    end
end

local findingElves = false
EventsTab:CreateButton({
    Name = "Find All 12 Elfes",
    Callback = function()
        if findingElves then
            Notify("Winter Wonderland", "Already searching for all 12 elves!", 3)
            return
        end
        if not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        findingElves = true
        makeProximityPromptsInstant()
        Notify("Winter Wonderland", "ProximityPrompts set to instant! Searching for Elf1 - Elf12...", 4)
        task.spawn(function()
            local foundCount = 0
            local triggeredCount = 0
            for i = 1, 12 do
                local elfObj = workspace:FindFirstChild("Elf" .. tostring(i), true)
                local targetCf = getTargetCFrame(elfObj)
                local _, hrp = getCharacterParts()
                if elfObj and targetCf and hrp then
                    foundCount = foundCount + 1
                    pcall(function()
                        hrp.CFrame = targetCf + Vector3.new(0, 3, 0)
                    end)
                    makeProximityPromptsInstant()
                    task.wait(0.25)
                    local prompt = findElfPrompt(elfObj, targetCf.Position)
                    if prompt then
                        pcall(function()
                            prompt.HoldDuration = 0
                            prompt.Enabled = true
                        end)
                        task.wait(5)
                        pcall(function()
                            if prompt.InputHoldBegin then
                                prompt:InputHoldBegin()
                            end
                            if type(fireproximityprompt) == "function" then
                                fireproximityprompt(prompt)
                            end
                        end)
                        task.wait(0.25)
                        pcall(function()
                            if prompt.InputHoldEnd then
                                prompt:InputHoldEnd()
                            end
                        end)
                        triggeredCount = triggeredCount + 1
                    end
                end
                task.wait(0.2)
            end
            findingElves = false
            Notify(
                "Winter Wonderland Complete!",
                string.format("Finished checking Elf1-Elf12! Found: %d/12 | Held Prompts: %d", foundCount, triggeredCount),
                7
            )
        end)
    end,
})

-- CLIENT TAB
ClientTab:CreateSection("Custom Audio Player")
ClientTab:CreateInput({
    Name = "Audio ID",
    CurrentValue = "",
    PlaceholderText = "18483545",
    RemoveTextAfterFocusLost = false,
    Flag = "AudioIDInput",
    Callback = function(text)
        customAudioId = tostring(text or ""):gsub("%D", "")
    end,
})

ClientTab:CreateButton({
    Name = "Play Custom Audio",
    Callback = function()
        if customAudioId == "" then
            Notify("Error", "Please enter a valid numeric Audio ID first!", 3)
            return
        end
        if activeCustomSound then
            pcall(function()
                activeCustomSound:Stop()
                activeCustomSound:Destroy()
            end)
            activeCustomSound = nil
        end
        originalVolumes = {}
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj and obj:IsA("Sound") then
                originalVolumes[obj] = obj.Volume
                obj.Volume = 0
            end
        end
        for _, obj in ipairs(SoundService:GetDescendants()) do
            if obj and obj:IsA("Sound") then
                originalVolumes[obj] = obj.Volume
                obj.Volume = 0
            end
        end
        local sound = Instance.new("Sound")
        sound.SoundId = "rbxassetid://" .. customAudioId
        sound.Volume = 1
        sound.Looped = true
        sound.Parent = SoundService
        pcall(function() sound:Play() end)
        activeCustomSound = sound
        Notify("Audio Playing", "Custom audio playing locally. Game music muted.", 4)
    end,
})

ClientTab:CreateButton({
    Name = "Stop Custom Audio & Restore Game Music",
    Callback = function()
        if activeCustomSound then
            pcall(function()
                activeCustomSound:Stop()
                activeCustomSound:Destroy()
            end)
            activeCustomSound = nil
        end
        for sound, vol in pairs(originalVolumes) do
            if sound and sound.Parent then
                pcall(function() sound.Volume = vol end)
            end
        end
        originalVolumes = {}
        Notify("Audio Stopped", "Custom audio stopped and game music restored.", 3)
    end,
})

ClientTab:CreateSection("Client-Side Morph")
ClientTab:CreateInput({
    Name = "Target Username",
    CurrentValue = "",
    PlaceholderText = "Username...",
    RemoveTextAfterFocusLost = false,
    Flag = "MorphUsernameInput",
    Callback = function(text)
        morphTargetName = tostring(text or "")
    end,
})

ClientTab:CreateButton({
    Name = "Morph into Player",
    Callback = function()
        if morphTargetName == "" then
            Notify("Error", "Please enter a username first!", 3)
            return
        end
        task.spawn(function()
            local queryLower = string.lower(morphTargetName)
            local targetPlayer = nil
            for _, p in ipairs(Players:GetPlayers()) do
                if p and (string.lower(tostring(p.Name or "")) == queryLower or string.lower(tostring(p.DisplayName or "")) == queryLower) then
                    targetPlayer = p
                    break
                end
            end
            local localChar, _, humanoid = getCharacterParts()
            if not localChar or not humanoid then
                Notify("Morph Error", "Your character is missing!", 4)
                return
            end

            if targetPlayer and targetPlayer.Character then
                local targetChar = targetPlayer.Character
                for _, v in ipairs(localChar:GetChildren()) do
                    if v and (v:IsA("Accessory") or v:IsA("Clothing") or v:IsA("ShirtGraphic") or v:IsA("BodyColors")) then
                        v:Destroy()
                    end
                end
                for _, v in ipairs(targetChar:GetChildren()) do
                    if v and (v:IsA("Accessory") or v:IsA("Clothing") or v:IsA("ShirtGraphic") or v:IsA("BodyColors")) then
                        v:Clone().Parent = localChar
                    end
                end
                local targetHead = targetChar:FindFirstChild("Head")
                local localHead = localChar:FindFirstChild("Head")
                if targetHead and localHead then
                    local targetFace = targetHead:FindFirstChildOfClass("Decal")
                    local localFace = localHead:FindFirstChildOfClass("Decal")
                    if targetFace then
                        if localFace then
                            localFace.Texture = targetFace.Texture
                        else
                            targetFace:Clone().Parent = localHead
                        end
                    end
                end
                Notify("Morph Success", "Locally morphed into " .. tostring(targetPlayer.DisplayName) .. "!", 4)
            else
                local successId, targetUserId = pcall(function()
                    return Players:GetUserIdFromNameAsync(morphTargetName)
                end)
                if not successId or not targetUserId then
                    Notify("Morph Error", "Could not find user: " .. morphTargetName, 4)
                    return
                end
                local successDesc, humanoidDesc = pcall(function()
                    return Players:GetHumanoidDescriptionFromUserId(targetUserId)
                end)
                if not successDesc or not humanoidDesc then
                    Notify("Morph Error", "Failed to load appearance (restricted items).", 4)
                    return
                end
                local successApply = pcall(function()
                    humanoid:ApplyDescription(humanoidDesc)
                end)
                if successApply then
                    Notify("Morph Success", "Locally morphed into " .. morphTargetName .. "!", 4)
                else
                    Notify("Morph Error", "Failed to apply description locally.", 4)
                end
            end
        end)
    end,
})

-- AUTOMATION TAB
AutomationTab:CreateSection("Anti-Ban Protection")
local function applyAntiBan(state)
    local active = state == true
    getgenv().AntiBanEnabled = active
    cfg.AntiBanEnabled = active
end

local antiBanToggle = AutomationTab:CreateToggle({
    Name = "Anti-Ban Safe Mode",
    CurrentValue = cfg.AntiBanEnabled,
    Flag = "AntiBanToggle",
    Callback = function(state)
        applyAntiBan(state)
        if not isSyncingUI then
            Notify("Anti-Ban", state and "Anti-Ban Safe Mode Enabled!" or "Anti-Ban Safe Mode Disabled!", 3)
        end
    end,
})

AutomationTab:CreateSection("Stand & Begging Tasks")
AutomationTab:CreateButton({
    Name = "Claim Stand",
    Callback = function()
        if not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        local successClaim = AttemptClaimStand()
        if successClaim then
            Notify("Claim Stand", "Successfully claimed stand and returned!", 3)
        elseif HasClaimedStand() then
            Notify("Claim Stand", "You already own a valid player stand!", 4)
        else
            Notify("Claim Stand", "Could not locate a claimable stand!", 4)
        end
    end,
})

applyAutoClaimStand = function(state)
    cfg.AutoClaimStand = state == true
    if cfg.AutoClaimStand then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        if not isSyncingUI then
            Notify("Auto Claim Stand", "Auto Claim Stand enabled! Checking stand status...", 3)
        end
        task.spawn(function()
            while cfg.AutoClaimStand do
                if not cfg.AutoBeg and not HasClaimedStand() then
                    AttemptClaimStand()
                end
                task.wait(5)
            end
        end)
    elseif not isSyncingUI then
        Notify("Auto Claim Stand", "Auto Claim Stand disabled.", 3)
    end
end

local autoClaimStandToggle = AutomationTab:CreateToggle({
    Name = "Auto Claim Stand",
    CurrentValue = cfg.AutoClaimStand,
    Flag = "AutoClaimStandToggle",
    Callback = function(state)
        applyAutoClaimStand(state)
    end,
})

local avoidObstaclesToggle = AutomationTab:CreateToggle({
    Name = "Auto Avoid Obstacles [NEW]",
    CurrentValue = cfg.AutoAvoidObstacles,
    Flag = "AutoAvoidObstaclesToggle",
    Callback = function(state)
        cfg.AutoAvoidObstacles = state == true
        if not isSyncingUI then
            Notify("Auto Avoid", state and "Obstacle avoidance enabled!" or "Obstacle avoidance disabled.", 3)
        end
    end,
})

local begMultiChatToggle = AutomationTab:CreateToggle({
    Name = "Auto Beg Multi-Chat Spammer [NEW]",
    CurrentValue = cfg.AutoBegMultiChat,
    Flag = "AutoBegMultiChatToggle",
    Callback = function(state)
        cfg.AutoBegMultiChat = state == true
        if not isSyncingUI then
            Notify("Multi-Chat Beg", state and "Multi-Chat Auto Beg enabled!" or "Single message mode active.", 3)
        end
    end,
})

for i = 1, 5 do
    AutomationTab:CreateInput({
        Name = "Auto Beg Chat Message " .. tostring(i),
        CurrentValue = autoBegChatMessages[i],
        PlaceholderText = "Enter message...",
        RemoveTextAfterFocusLost = false,
        Flag = "AutoBegChatMsg" .. tostring(i),
        Callback = function(text)
            if type(text) == "string" and text ~= "" then
                autoBegChatMessages[i] = text
            end
        end,
    })
end

local begSayToggle = AutomationTab:CreateToggle({
    Name = "Auto Beg Say Toggle",
    CurrentValue = autoBegSayEnabled,
    Flag = "AutoBegSayToggle",
    Callback = function(state)
        autoBegSayEnabled = state == true
        if not isSyncingUI then
            Notify("Auto Beg Say", state and "Target greeting enabled!" or "Target greeting disabled.", 3)
        end
    end,
})

AutomationTab:CreateInput({
    Name = "Auto Beg Greeting Message",
    CurrentValue = autoBegMessageTemplate,
    PlaceholderText = "Hello %s, donate please!",
    RemoveTextAfterFocusLost = false,
    Flag = "AutoBegGreetingInput",
    Callback = function(text)
        if type(text) == "string" and text ~= "" then
            autoBegMessageTemplate = text
        end
    end,
})

applyAutoBeg = function(state)
    local active = state == true
    cfg.AutoBeg = active
    if active then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        if not isSyncingUI then
            Notify("Auto Beg", "Auto Beg pathfinding started!", 3)
        end
        task.spawn(function()
            local beggedPlayers = {}
            local playerTrackers = {}
            task.wait(2.5)
            while cfg.AutoBeg do
                local char, hrp, humanoid = getCharacterParts()
                if not char or not hrp or not humanoid then
                    task.wait(1)
                    continue
                end
                humanoid.WalkSpeed = 23

                local equippedTool = char:FindFirstChild("DonationSign")
                if not equippedTool then
                    task.wait(1)
                    local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
                    local backpackTool = bp and bp:FindFirstChild("DonationSign")
                    if backpackTool then
                        pcall(function() humanoid:EquipTool(backpackTool) end)
                        task.wait(0.8)
                        equippedTool = char:FindFirstChild("DonationSign")
                    end
                end
                if not equippedTool then
                    Notify("Auto Beg", "Buy a Sign in a shop for this to work!", 6)
                    cfg.AutoBeg = false
                    pcall(function() humanoid.WalkSpeed = 16 end)
                    break
                end

                local currentTime = tick()
                for _, p in ipairs(Players:GetPlayers()) do
                    if p and p ~= LocalPlayer and p.Character then
                        local pHrp = p.Character:FindFirstChild("HumanoidRootPart")
                        if pHrp then
                            local pPos = pHrp.Position
                            if not playerTrackers[p.UserId] then
                                playerTrackers[p.UserId] = { pos = pPos, time = currentTime }
                            elseif (pPos - playerTrackers[p.UserId].pos).Magnitude > 3 then
                                playerTrackers[p.UserId].pos = pPos
                                playerTrackers[p.UserId].time = currentTime
                            end
                        end
                    end
                end

                local targetPlayer = nil
                local validPlayerCount = 0
                for _, p in ipairs(Players:GetPlayers()) do
                    if p and p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                        local tracker = playerTrackers[p.UserId]
                        local isAfk = tracker and ((currentTime - tracker.time) >= 180) or false
                        if not isAfk then
                            local hasPaidItem = false
                            for _, desc in ipairs(p.Character:GetDescendants()) do
                                if desc and (desc:IsA("Accessory") or desc:IsA("Clothing") or desc:IsA("ShirtGraphic") or desc:IsA("BodyColors")) then
                                    hasPaidItem = true
                                    break
                                end
                            end
                            if hasPaidItem then
                                validPlayerCount = validPlayerCount + 1
                                if not beggedPlayers[p.UserId] then
                                    targetPlayer = p
                                    break
                                end
                            end
                        end
                    end
                end

                if not targetPlayer and validPlayerCount > 0 then
                    beggedPlayers = {}
                    task.wait(1)
                    continue
                end

                if targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") then
                    beggedPlayers[targetPlayer.UserId] = true
                    local attemptStartTime = tick()
                    local reachedTarget = false

                    while cfg.AutoBeg and targetPlayer.Parent and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") do
                        local targetHrp = targetPlayer.Character.HumanoidRootPart
                        if not hrp or not hrp.Parent or not humanoid or not humanoid.Parent then break end

                        if tick() - attemptStartTime >= 40 then
                            pcall(function() hrp.CFrame = targetHrp.CFrame + Vector3.new(0, 3, 0) end)
                            task.wait(0.5)
                            reachedTarget = true
                            break
                        end
                        if (hrp.Position - targetHrp.Position).Magnitude <= 8 then
                            reachedTarget = true
                            break
                        end

                        local randomStuds = math.random(5, 7)
                        local destination = avoidObstaclesNear(targetHrp.Position + (targetHrp.CFrame.LookVector * randomStuds))
                        local path = PathfindingService:CreatePath({
                            AgentRadius = 2,
                            AgentHeight = 5,
                            AgentCanJump = true,
                        })
                        local ok = pcall(function()
                            path:ComputeAsync(hrp.Position, destination)
                        end)

                        if ok and path.Status == Enum.PathStatus.Success then
                            for _, waypoint in ipairs(path:GetWaypoints()) do
                                if not cfg.AutoBeg or not targetPlayer.Parent or not targetPlayer.Character or not targetPlayer.Character:FindFirstChild("HumanoidRootPart") then
                                    break
                                end
                                if tick() - attemptStartTime >= 40 then
                                    pcall(function() hrp.CFrame = targetPlayer.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0) end)
                                    task.wait(0.5)
                                    reachedTarget = true
                                    break
                                end
                                humanoid:MoveTo(waypoint.Position)
                                if waypoint.Action == Enum.PathWaypointAction.Jump then
                                    humanoid.Jump = true
                                end
                                local reached = false
                                local conn = humanoid.MoveToFinished:Connect(function()
                                    reached = true
                                end)
                                local startWait = tick()
                                while not reached and tick() - startWait < 1.2 and cfg.AutoBeg do
                                    task.wait(0.1)
                                end
                                if conn then conn:Disconnect() end
                            end
                        else
                            humanoid:MoveTo(destination)
                            task.wait(1)
                        end
                        task.wait(0.2)
                    end

                    if reachedTarget and targetPlayer and targetPlayer.Parent and targetPlayer.Character then
                        if cfg.AutoBeg and autoBegSayEnabled and targetPlayer.Name then
                            local template = autoBegMessageTemplate
                            if cfg.AutoBegMultiChat then
                                local activeMsgs = {}
                                for _, m in ipairs(autoBegChatMessages) do
                                    if type(m) == "string" and m ~= "" then
                                        table.insert(activeMsgs, m)
                                    end
                                end
                                if #activeMsgs > 0 then
                                    template = activeMsgs[math.random(1, #activeMsgs)]
                                end
                            end
                            local formattedOk, greetingMsg = pcall(string.format, template, targetPlayer.Name)
                            SendChatMessage(formattedOk and greetingMsg or template)
                        end

                        local elapsed = 0
                        while elapsed < 25 and cfg.AutoBeg do
                            local targetHrp = targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart")
                            if targetHrp and hrp and hrp.Parent then
                                local lookAtPos = Vector3.new(targetHrp.Position.X, hrp.Position.Y, targetHrp.Position.Z)
                                pcall(function() hrp.CFrame = CFrame.lookAt(hrp.Position, lookAtPos) end)
                                if (hrp.Position - targetHrp.Position).Magnitude > 10 then
                                    humanoid:MoveTo(targetHrp.Position)
                                end
                            else
                                break
                            end
                            task.wait(0.5)
                            elapsed = elapsed + 0.5
                        end
                    end
                else
                    local spawnLoc = workspace:FindFirstChild("SpawnLocation", true)
                    if spawnLoc and spawnLoc:IsA("PVInstance") and humanoid and humanoid.Parent then
                        pcall(function()
                            humanoid:MoveTo(spawnLoc:GetPivot().Position)
                        end)
                    end
                    task.wait(3)
                end
                task.wait(1)
            end

            local _, _, currentHum = getCharacterParts()
            if currentHum then
                pcall(function() currentHum.WalkSpeed = 16 end)
            end
        end)
    else
        local _, _, currentHum = getCharacterParts()
        if currentHum then
            pcall(function() currentHum.WalkSpeed = 16 end)
        end
    end
end

local autoBegToggle = AutomationTab:CreateToggle({
    Name = "Auto Beg",
    CurrentValue = cfg.AutoBeg,
    Flag = "AutoBegToggle",
    Callback = function(state)
        applyAutoBeg(state)
    end,
})

AutomationTab:CreateSection("Advanced Automation & Chat")
local autoEquipSign = false
local charAddedConn
AutomationTab:CreateToggle({
    Name = "Auto Equip Sign on Spawn",
    CurrentValue = false,
    Flag = "AutoEquipSignToggle",
    Callback = function(state)
        autoEquipSign = state == true
        if charAddedConn then charAddedConn:Disconnect() charAddedConn = nil end
        if autoEquipSign and LocalPlayer then
            if not getgenv().AntiBanEnabled then
                Notify("Ban Warning", "Warning! There is a chance that you can get banned", 3)
            end
            charAddedConn = LocalPlayer.CharacterAdded:Connect(function(char)
                if not autoEquipSign or not char then return end
                task.wait(1.5)
                local humanoid = char:FindFirstChildOfClass("Humanoid")
                if humanoid then
                    local bp = LocalPlayer:FindFirstChild("Backpack")
                    local signTool = (bp and bp:FindFirstChild("DonationSign")) or char:FindFirstChild("DonationSign")
                    if signTool then
                        pcall(function() humanoid:EquipTool(signTool) end)
                    end
                end
            end)
            Notify("Auto Equip", "Auto Equip Sign enabled!", 3)
        end
    end,
})

local autoRejoin = false
local rejoinConn
AutomationTab:CreateToggle({
    Name = "Auto Rejoin on Kick",
    CurrentValue = false,
    Flag = "AutoRejoinToggle",
    Callback = function(state)
        autoRejoin = state == true
        if rejoinConn then rejoinConn:Disconnect() rejoinConn = nil end
        if autoRejoin then
            pcall(function()
                local coreGui = game:GetService("CoreGui")
                rejoinConn = coreGui.ChildAdded:Connect(function(child)
                    if autoRejoin and child and (child.Name == "RobloxPromptGui" or child.Name == "ErrorPrompt") then
                        task.wait(2)
                        hopToServerId(nil)
                    end
                end)
            end)
            Notify("Auto Rejoin", "Auto Rejoin enabled!", 3)
        end
    end,
})

AutomationTab:CreateSection("Custom Auto Spam Messages")
for i = 1, 5 do
    AutomationTab:CreateInput({
        Name = "Spam Message " .. tostring(i),
        CurrentValue = autoChatMessages[i],
        PlaceholderText = "Enter message...",
        RemoveTextAfterFocusLost = false,
        Flag = "SpamMsgInput" .. tostring(i),
        Callback = function(text)
            if type(text) == "string" and text ~= "" then
                autoChatMessages[i] = text
            end
        end,
    })
end

applyAutoChatSpam = function(state)
    local active = state == true
    getgenv().AutoChatSpam = active
    cfg.AutoChatSpam = active
    if active then
        if not isSyncingUI and not getgenv().AntiBanEnabled then
            Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
        end
        task.spawn(function()
            while cfg.AutoChatSpam do
                local activeMessages = {}
                for _, msg in ipairs(autoChatMessages) do
                    if type(msg) == "string" and msg ~= "" then
                        table.insert(activeMessages, msg)
                    end
                end
                if #activeMessages > 0 then
                    SendChatMessage(activeMessages[math.random(1, #activeMessages)])
                end
                local waitTime = 25
                if getgenv().AntiBanEnabled then
                    waitTime = math.max(5, waitTime + math.random(-4, 5))
                end
                local elapsed = 0
                while elapsed < waitTime and cfg.AutoChatSpam do
                    task.wait(0.5)
                    elapsed = elapsed + 0.5
                end
            end
        end)
        if not isSyncingUI then
            Notify("Auto Chat", "Auto Chat Spammer enabled (25s delay)!", 3)
        end
    end
end

local autoChatSpamToggle = AutomationTab:CreateToggle({
    Name = "Auto Chat Spammer",
    CurrentValue = cfg.AutoChatSpam,
    Flag = "AutoChatSpamToggle",
    Callback = function(state)
        applyAutoChatSpam(state)
    end,
})

-- HOP TAB
HopTab:CreateSection("Server Hopping Tasks")
HopTab:CreateButton({
    Name = "Normal Server Hop",
    Callback = function()
        Notify("Server Hop", "Searching for a new server...", 3)
        task.spawn(function()
            local servers = fetchServers(game.PlaceId, "Desc", 1)
            if servers and #servers > 0 then
                hopToServerId(servers[math.random(1, #servers)].id)
            else
                hopToServerId(nil)
            end
        end)
    end,
})

HopTab:CreateButton({
    Name = "Small Server Hop",
    Callback = function()
        Notify("Small Server Hop", "Searching for low-player servers...", 3)
        task.spawn(function()
            local servers, err = fetchServers(game.PlaceId, "Asc", 5)
            if not servers then
                Notify("Error", tostring(err), 4)
                return
            end
            if #servers > 0 then
                local chosen = servers[1]
                Notify("Small Server Hop", "Found server with " .. tostring(chosen.playing) .. " players! Teleporting...", 3)
                hopToServerId(chosen.id)
            else
                Notify("Server Hop Failed", "Could not find a smaller server right now.", 4)
            end
        end)
    end,
})

HopTab:CreateButton({
    Name = "Hop To Most Players Server [NEW]",
    Callback = function()
        Notify("Most Players Hop", "Searching for high-player servers...", 3)
        task.spawn(function()
            local servers, err = fetchServers(game.PlaceId, "Desc", 1)
            if not servers then
                Notify("Error", tostring(err), 4)
                return
            end
            if #servers > 0 then
                local best = servers[1]
                for _, s in ipairs(servers) do
                    if s.playing > best.playing then
                        best = s
                    end
                end
                Notify("Server Found", "Teleporting to server with " .. tostring(best.playing) .. " players!", 3)
                hopToServerId(best.id)
            else
                Notify("Server Hop Failed", "Could not find a populated server right now.", 4)
            end
        end)
    end,
})

HopTab:CreateSection("Timed Auto Server Hop [NEW]")
local timedHopSlider = HopTab:CreateSlider({
    Name = "Timed Hop Interval (Minutes)",
    Range = { 1, 60 },
    Increment = 1,
    Suffix = " min",
    CurrentValue = cfg.TimedHopDelay,
    Flag = "TimedHopIntervalSlider",
    Callback = function(minutes)
        timedHopMinutes = tonumber(minutes) or 15
        cfg.TimedHopDelay = timedHopMinutes
    end,
})

local timedHopGeneration = 0
local function startTimedServerHop()
    timedHopGeneration = timedHopGeneration + 1
    local myGen = timedHopGeneration
    task.spawn(function()
        while cfg.TimedServerHop and timedHopGeneration == myGen do
            local waitTime = (tonumber(timedHopMinutes) or 15) * 60
            local elapsed = 0
            while elapsed < waitTime and cfg.TimedServerHop and timedHopGeneration == myGen do
                task.wait(1)
                elapsed = elapsed + 1
            end
            if cfg.TimedServerHop and timedHopGeneration == myGen then
                Notify("Timed Hop", "Auto server hopping after " .. tostring(timedHopMinutes) .. " minutes...", 4)
                task.wait(2)
                local servers = fetchServers(game.PlaceId, "Desc", 1)
                if servers and #servers > 0 then
                    hopToServerId(servers[math.random(1, #servers)].id)
                else
                    hopToServerId(nil)
                end
            end
        end
    end)
end

local timedHopToggle = HopTab:CreateToggle({
    Name = "Timed Auto Server Hop [NEW]",
    CurrentValue = cfg.TimedServerHop,
    Flag = "TimedAutoServerHopToggle",
    Callback = function(state)
        cfg.TimedServerHop = state == true
        if cfg.TimedServerHop then
            if not isSyncingUI then
                Notify("Timed Hop Enabled", "Will server hop every " .. tostring(timedHopMinutes) .. " minutes.", 4)
            end
            startTimedServerHop()
        else
            timedHopGeneration = timedHopGeneration + 1
            if not isSyncingUI then
                Notify("Timed Hop Disabled", "Timed auto server hop turned off.", 3)
            end
        end
    end,
})

-- TELEPORT TAB
TeleportTab:CreateSection("Location Teleports")
local function TeleportToTarget(targetObj, displayName)
    if not getgenv().AntiBanEnabled then
        Notify("Ban Warning", "Warning! There is a chance that you can get banned", 4)
    end
    local _, hrp = getCharacterParts()
    if targetObj and targetObj:IsA("PVInstance") and hrp then
        pcall(function()
            hrp.CFrame = targetObj:GetPivot() + Vector3.new(0, 3, 0)
        end)
        Notify("Teleported", "Teleported to " .. tostring(displayName), 3)
    else
        Notify("Error", tostring(displayName) .. " target not found!", 3)
    end
end

TeleportTab:CreateButton({
    Name = "Teleport To RNG",
    Callback = function()
        TeleportToTarget(workspace:FindFirstChild("RNGButton", true), "RNGButton")
    end,
})

TeleportTab:CreateButton({
    Name = "Teleport To SoccerBall",
    Callback = function()
        TeleportToTarget(workspace:FindFirstChild("SoccerBall", true), "SoccerBall")
    end,
})

-- VISUAL TAB
VisualTab:CreateSection("Performance & Graphics")
VisualTab:CreateToggle({
    Name = "Anti Lag / FPS Boost",
    CurrentValue = false,
    Flag = "AntiLagToggle",
    Callback = function(state)
        if state then
            pcall(function()
                Lighting.GlobalShadows = false
                Lighting.FogEnd = 9e9
                for _, v in ipairs(Lighting:GetChildren()) do
                    if v and v:IsA("PostEffect") then
                        v.Enabled = false
                    end
                end
                for _, obj in ipairs(workspace:GetDescendants()) do
                    if obj then
                        if obj:IsA("BasePart") then
                            obj.Material = Enum.Material.SmoothPlastic
                            obj.Reflectance = 0
                        elseif obj:IsA("Decal") or obj:IsA("Texture") then
                            obj.Texture = ""
                        elseif obj:IsA("ParticleEmitter") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
                            obj.Enabled = false
                        end
                    end
                end
            end)
            Notify("FPS Boost", "Anti Lag applied successfully!", 3)
        else
            Notify("FPS Boost", "Rejoin the game to restore default graphics.", 3)
        end
    end,
})

local origBrightness, origClock, origShadows
VisualTab:CreateToggle({
    Name = "Full Bright",
    CurrentValue = false,
    Flag = "FullBrightToggle",
    Callback = function(state)
        if state then
            origBrightness = Lighting.Brightness
            origClock = Lighting.ClockTime
            origShadows = Lighting.GlobalShadows
            Lighting.Brightness = 2
            Lighting.ClockTime = 14
            Lighting.GlobalShadows = false
            Notify("Full Bright", "Full Bright enabled!", 3)
        else
            if origBrightness ~= nil then Lighting.Brightness = origBrightness end
            if origClock ~= nil then Lighting.ClockTime = origClock end
            if origShadows ~= nil then Lighting.GlobalShadows = origShadows end
        end
    end,
})

local fpsPingDisplay = false
VisualTab:CreateToggle({
    Name = "FPS & Ping Display",
    CurrentValue = false,
    Flag = "FPSPingToggle",
    Callback = function(state)
        fpsPingDisplay = state == true
        if fpsPingDisplay then
            task.spawn(function()
                while fpsPingDisplay do
                    local dt = RunService.RenderStepped:Wait()
                    local fps = dt > 0 and math.floor(1 / dt) or 0
                    local ping = 0
                    pcall(function()
                        local net = Stats:FindFirstChild("Network")
                        local serverStats = net and net:FindFirstChild("ServerStatsItem")
                        local dataPing = serverStats and serverStats:FindFirstChild("Data Ping")
                        if dataPing and type(dataPing.GetValue) == "function" then
                            ping = math.floor(dataPing:GetValue())
                        end
                    end)
                    Notify("Performance Stats", string.format("FPS: %d | Ping: %d ms", fps, ping), 2)
                    task.wait(6)
                end
            end)
            Notify("Stats", "FPS & Ping Tracker started!", 3)
        end
    end,
})

VisualTab:CreateSection("Player Visibility")
VisualTab:CreateToggle({
    Name = "Hide Other Players",
    CurrentValue = false,
    Flag = "HidePlayersToggle",
    Callback = function(state)
        getgenv().HideOthers = state == true
        for _, p in ipairs(Players:GetPlayers()) do
            if p and p ~= LocalPlayer and p.Character then
                for _, part in ipairs(p.Character:GetDescendants()) do
                    if part and (part:IsA("BasePart") or part:IsA("Decal")) then
                        pcall(function() part.Transparency = getgenv().HideOthers and 1 or 0 end)
                    end
                end
            end
        end
        Notify("Hide Players", getgenv().HideOthers and "Hidden other players!" or "Showed other players!", 3)
    end,
})

Players.PlayerAdded:Connect(function(p)
    if not p then return end
    p.CharacterAdded:Connect(function(char)
        if getgenv().HideOthers and char then
            task.wait(1)
            for _, part in ipairs(char:GetDescendants()) do
                if part and (part:IsA("BasePart") or part:IsA("Decal")) then
                    pcall(function() part.Transparency = 1 end)
                end
            end
        end
    end)
end)

VisualTab:CreateSection("Player ESP")
local espEnabled = false
local espObjects = {}
local espLabels = {}
local espConnections = {}

local function removeESP(plr)
    if espObjects[plr] then
        for _, obj in ipairs(espObjects[plr]) do
            pcall(function() obj:Destroy() end)
        end
        espObjects[plr] = nil
    end
    espLabels[plr] = nil
end

local function createESP(plr)
    if not plr or plr == LocalPlayer then return end
    removeESP(plr)
    local char = plr.Character
    if not char then return end
    local objs = {}

    local highlight = Instance.new("Highlight")
    highlight.Name = "BoostHubESP"
    highlight.FillColor = Color3.fromRGB(0, 255, 120)
    highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
    highlight.FillTransparency = 0.6
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Adornee = char
    highlight.Parent = char
    table.insert(objs, highlight)

    local head = char:FindFirstChild("Head")
    if head then
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "BoostHubESPName"
        billboard.Size = UDim2.new(0, 160, 0, 36)
        billboard.StudsOffset = Vector3.new(0, 2.5, 0)
        billboard.AlwaysOnTop = true
        billboard.Adornee = head
        billboard.Parent = head

        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, 0, 1, 0)
        label.BackgroundTransparency = 1
        label.TextColor3 = Color3.fromRGB(255, 255, 255)
        label.TextStrokeTransparency = 0
        label.TextSize = 14
        label.Font = Enum.Font.GothamBold
        label.Text = tostring(plr.DisplayName) .. " (@" .. tostring(plr.Name) .. ")"
        label.Parent = billboard
        table.insert(objs, billboard)
        espLabels[plr] = label
    end
    espObjects[plr] = objs
end

local function hookPlayerESP(plr)
    if not plr or plr == LocalPlayer then return end
    if plr.Character then
        createESP(plr)
    end
    table.insert(espConnections, plr.CharacterAdded:Connect(function()
        task.wait(1)
        if espEnabled then
            createESP(plr)
        end
    end))
end

VisualTab:CreateToggle({
    Name = "Player ESP",
    CurrentValue = false,
    Flag = "PlayerESPToggle",
    Callback = function(state)
        espEnabled = state == true
        if espEnabled then
            for _, p in ipairs(Players:GetPlayers()) do
                hookPlayerESP(p)
            end
            table.insert(espConnections, Players.PlayerAdded:Connect(hookPlayerESP))
            table.insert(espConnections, Players.PlayerRemoving:Connect(removeESP))
            task.spawn(function()
                while espEnabled do
                    local _, myHrp = getCharacterParts()
                    for plr, label in pairs(espLabels) do
                        pcall(function()
                            local theirHrp = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                            if myHrp and theirHrp and label and label.Parent then
                                local dist = math.floor((myHrp.Position - theirHrp.Position).Magnitude)
                                label.Text = tostring(plr.DisplayName) .. " (@" .. tostring(plr.Name) .. ")\n[" .. tostring(dist) .. " studs]"
                            end
                        end)
                    end
                    task.wait(0.5)
                end
            end)
            Notify("Player ESP", "Player ESP enabled!", 3)
        else
            for _, conn in ipairs(espConnections) do
                pcall(function() conn:Disconnect() end)
            end
            espConnections = {}
            for plr in pairs(espObjects) do
                removeESP(plr)
            end
            Notify("Player ESP", "Player ESP disabled!", 3)
        end
    end,
})

VisualTab:CreateSection("RichText Formatting Generator")
VisualTab:CreateInput({
    Name = "Type Text",
    CurrentValue = "",
    PlaceholderText = "testing",
    RemoveTextAfterFocusLost = false,
    Flag = "RichTextInput",
    Callback = function(text)
        if type(text) == "string" and text ~= "" then textGenText = text end
    end,
})

VisualTab:CreateInput({
    Name = "Choose Font",
    CurrentValue = "",
    PlaceholderText = "FredokaOne",
    RemoveTextAfterFocusLost = false,
    Flag = "RichFontInput",
    Callback = function(font)
        if type(font) == "string" and font ~= "" then textGenFont = font end
    end,
})

VisualTab:CreateInput({
    Name = "Choose Text Color (HEX)",
    CurrentValue = "",
    PlaceholderText = "#ff0000",
    RemoveTextAfterFocusLost = false,
    Flag = "RichColorInput",
    Callback = function(color)
        if type(color) == "string" and color ~= "" then textGenColor = color end
    end,
})

VisualTab:CreateSlider({
    Name = "Stroke Thickness",
    Range = { 1, 5 },
    Increment = 1,
    Suffix = " px",
    CurrentValue = 1,
    Flag = "StrokeThicknessSlider",
    Callback = function(thickness)
        textGenThickness = tonumber(thickness) or 1
    end,
})

VisualTab:CreateButton({
    Name = "Copy Formatted RichText",
    Callback = function()
        local formattedResult = string.format(
            '<font color="%s" face="%s"><stroke color="%s" thickness="%d">%s</stroke></font>',
            textGenColor,
            textGenFont,
            textGenStrokeColor,
            textGenThickness,
            textGenText
        )
        if type(setclipboard) == "function" then
            setclipboard(formattedResult)
            Notify("RichText Copied!", "Result: " .. formattedResult, 4)
        else
            Notify("Error", "Your executor does not support setclipboard!", 3)
        end
    end,
})

-- CONFIGURE TAB
ConfigureTab:CreateSection("Configuration Manager")
ConfigureTab:CreateInput({
    Name = "Configuration Name",
    CurrentValue = "",
    PlaceholderText = "MyConfig...",
    RemoveTextAfterFocusLost = false,
    Flag = "ConfigNameInput",
    Callback = function(text)
        if type(text) == "string" and text ~= "" then configInputName = text end
    end,
})

ConfigureTab:CreateButton({
    Name = "Save Configuration",
    Callback = function()
        saveConfiguration(configInputName)
    end,
})

local configDropdown = ConfigureTab:CreateDropdown({
    Name = "Select Configuration",
    Options = getSavedConfigsList(),
    CurrentOption = { "DefaultConfig" },
    MultipleOptions = false,
    Flag = "SelectConfigDropdown",
    Callback = function(selected)
        if type(selected) == "table" then
            selectedConfigDropdown = tostring(selected[1] or "DefaultConfig")
        else
            selectedConfigDropdown = tostring(selected or "DefaultConfig")
        end
    end,
})

ConfigureTab:CreateButton({
    Name = "Refresh Config List",
    Callback = function()
        pcall(function()
            if configDropdown and type(configDropdown.Refresh) == "function" then
                local newList = getSavedConfigsList()
                configDropdown:Refresh(newList, newList[1] or "DefaultConfig")
            end
        end)
        Notify("Refreshed", "Configuration list updated!", 2)
    end,
})

ConfigureTab:CreateButton({
    Name = "Load Selected Configuration",
    Callback = function()
        loadConfiguration(selectedConfigDropdown)
    end,
})

ConfigureTab:CreateSection("Auto Load Configuration Setting")
ConfigureTab:CreateInput({
    Name = "What Configuration You Need to Auto Load",
    CurrentValue = "",
    PlaceholderText = "ConfigName...",
    RemoveTextAfterFocusLost = false,
    Flag = "AutoLoadConfigInput",
    Callback = function(text)
        autoLoadConfigName = tostring(text or "")
    end,
})

ConfigureTab:CreateButton({
    Name = "Set Auto Load Configuration",
    Callback = function()
        if type(writefile) == "function" then
            local ok, err = pcall(function()
                if type(makefolder) == "function" then
                    pcall(function() makefolder("BoostHubConfigs") end)
                end
                writefile("BoostHubConfigs/AutoLoadConfig.json", sanitizeConfigName(autoLoadConfigName))
            end)
            if ok then
                Notify("Auto Load Saved", "Will auto-load configuration: " .. autoLoadConfigName, 3)
            else
                Notify("Error", tostring(err), 4)
            end
        else
            Notify("Error", "Executor does not support writefile!", 3)
        end
    end,
})

ConfigureTab:CreateSection("UI Theme Settings")
ConfigureTab:CreateDropdown({
    Name = "UI Theme",
    Options = { "Default", "AmberGlow", "Light", "Ocean", "Serenity" },
    CurrentOption = { "Default" },
    MultipleOptions = false,
    Flag = "UIThemeDropdown",
    Callback = function(selected)
        local chosen = type(selected) == "table" and selected[1] or selected
        pcall(function()
            if Window and type(Window.ModifyTheme) == "function" then
                Window.ModifyTheme(chosen)
            end
        end)
        Notify("Theme Changed", "UI theme updated to " .. tostring(chosen), 3)
    end,
})

-- OTHER TAB
local function loadExternalScript(url, hubName)
    local ok, compiled = pcall(function()
        local raw = game:HttpGet(url)
        if type(raw) == "string" and raw ~= "" then
            return loadstring(raw)
        end
        return nil
    end)
    if ok and type(compiled) == "function" then
        local runOk, runErr = pcall(compiled)
        if runOk then
            Notify(hubName, "Loaded " .. hubName .. " successfully!", 3)
        else
            Notify(hubName .. " Error", tostring(runErr), 4)
        end
    else
        Notify(hubName .. " Error", "Failed to fetch or compile " .. hubName .. "!", 4)
    end
end

OtherTab:CreateSection("External Hubs & Scripts")
OtherTab:CreateButton({
    Name = "Prixy Hub",
    Callback = function()
        loadExternalScript("https://scriptblox.com/raw/FIXED-DONATIONS-PLS-WAIT-Prixy-Hub-auto-Cat-237080", "Prixy Hub")
    end,
})

OtherTab:CreateButton({
    Name = "Cookie Hub",
    Callback = function()
        loadExternalScript("https://raw.githubusercontent.com/bkarzhiger1-design/cookie-hub/refs/heads/main/cookie-hub.lua", "Cookie Hub")
    end,
})

-- SETTINGS TAB
SettingsTab:CreateSection("Developer Info")
SettingsTab:CreateButton({
    Name = "Made By xeavz | Boost Hub",
    Callback = function()
        Notify("Boost Hub", "Thanks for using Boost Hub by xeavz!", 3)
    end,
})

SettingsTab:CreateSection("Community & Links")
local DiscordInvite = "https://discord.gg/gydHWv8Bx"
local ScriptBloxLink = "https://scriptblox.com/u/guyy"

SettingsTab:CreateButton({
    Name = "Join Discord Server",
    Callback = function()
        if type(setclipboard) == "function" then
            setclipboard(DiscordInvite)
            Notify("Discord Link", "Discord invite copied to clipboard!", 3)
        else
            Notify("Error", "Failed to copy link.", 3)
        end
    end,
})

SettingsTab:CreateButton({
    Name = "ScriptBlox Channel Link",
    Callback = function()
        if type(setclipboard) == "function" then
            setclipboard(ScriptBloxLink)
            Notify("ScriptBlox Link", "ScriptBlox link copied to clipboard!", 3)
        else
            Notify("Error", "Failed to copy link.", 3)
        end
    end,
})

SettingsTab:CreateSection("Keybinds")
SettingsTab:CreateKeybind({
    Name = "Toggle Key UI",
    CurrentKeybind = "RightControl",
    HoldToHold = false,
    Flag = "ToggleUIKeybind",
    Callback = function()
    end,
})

local function safeSetElement(el, val)
    if el and type(el.Set) == "function" then
        pcall(function() el:Set(val) end)
    end
end

updateTogglesAndSettings = function()
    isSyncingUI = true
    safeSetElement(walkSpeedSlider, cfg.WalkSpeed)
    safeSetElement(jumpPowerSlider, cfg.JumpPower)
    safeSetElement(catClickDelaySlider, cfg.CatClickDelay)
    safeSetElement(rngDelaySlider, cfg.RNGDelay)
    safeSetElement(renderToggle, cfg.Disable3DRender)
    safeSetElement(catClickToggle, cfg.AutoCatClick)
    safeSetElement(rngToggle, cfg.AutoRNG)
    safeSetElement(goalToggle, cfg.AutoGoal)
    safeSetElement(orbsToggle, cfg.AutoCollectOrbs)
    safeSetElement(antiBanToggle, getgenv().AntiBanEnabled)
    safeSetElement(autoClaimStandToggle, cfg.AutoClaimStand)
    safeSetElement(avoidObstaclesToggle, cfg.AutoAvoidObstacles)
    safeSetElement(begMultiChatToggle, cfg.AutoBegMultiChat)
    safeSetElement(begSayToggle, autoBegSayEnabled)
    safeSetElement(autoBegToggle, cfg.AutoBeg)
    safeSetElement(autoChatSpamToggle, cfg.AutoChatSpam)
    safeSetElement(timedHopSlider, cfg.TimedHopDelay)
    safeSetElement(timedHopToggle, cfg.TimedServerHop)
    isSyncingUI = false
end

task.spawn(function()
    task.wait(1)
    pcall(function()
        if type(readfile) == "function" then
            local ok, autoName = pcall(function()
                return readfile("BoostHubConfigs/AutoLoadConfig.json")
            end)
            if ok and type(autoName) == "string" and autoName ~= "" then
                loadConfiguration(autoName)
            end
        end
    end)
    Notify("Boost Hub Loaded", "Welcome to Boost Hub!", 4)
end)
