local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")
​local SCRIPT_NAME = "Boost Hub"
local CREATOR_TEXT = "made by xeavz"
local DISCORD_LINK = "https://discord.gg/Wr7cgHxYF"
local FAR_FROM_SPAWN_DISTANCE = 2000
local NO_COIN_WAIT_SECONDS = 17
local SPAWN_TP_DELAY_SECONDS = 3
​local localplayer = Players.LocalPlayer
if not localplayer then
repeat
task.wait(0.1)
localplayer = Players.LocalPlayer
until localplayer
end
​local function safeCall(fn, ...)
if type(fn) ~= "function" then
return false, nil
end
return pcall(fn, ...)
end
​local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
​local window = Rayfield:CreateWindow({
name = SCRIPT_NAME,
subtitle = CREATOR_TEXT,
theme = "default",
})
​local function notify(title, content, duration)
local text = tostring(content or title or "")
local header = tostring(title or SCRIPT_NAME)
local dur = tonumber(duration) or 2.5
​local ok = safeCall(function()
window:Notify({
title = header,
content = text,
duration = dur,
})
end)
if not ok then
safeCall(function()
window:Notify({
Title = header,
Content = text,
Duration = dur,
})
end)
end
end
​local autoGetDroppedGun = false
local gunDropTakeExp = false
local autoShootMurderer = false
local wallCheckEnabled = true
local shootOffset = 2.8
local offsetToPingMult = 1.0
local killAllActive = false
local autoKillEveryone = false
local espEnabled = false
​local tweenAutoFarm = false
local xpFarmEnabled = false
local noclipDuringFarm = true
local farmTweenSpeed = 14
local isMovingToCoin = false
local noCoinsActionRunning = false
​-- Webhook & Session Stats State
local webhookUrl = ""
local webhookEnabled = false
local webhookInterval = 60
local sessionStats = {
coinsCollected = 0,
playersKilledAuto = 0,
murderersKilledWithGun = 0,
startTime = os.clock(),
}
local trackedMurderer = nil
local hadGunWhileMurdererAlive = false
local countedMurdererRound = false
​local skippedCoins = setmetatable({}, { __mode = "k" })
local savedPartCollisions = setmetatable({}, { __mode = "k" })
​local function isFarmActive()
return tweenAutoFarm or xpFarmEnabled
end
​local function getCharacterParts()
local char = localplayer and localplayer.Character
if not char or not char.Parent then
return nil, nil, nil
end
local hrp = char:FindFirstChild("HumanoidRootPart")
if not hrp or not hrp:IsA("BasePart") then
hrp = char:FindFirstChildWhichIsA("BasePart")
end
if not hrp or not hrp:IsA("BasePart") then
return char, nil, nil
end
local humanoid = char:FindFirstChildOfClass("Humanoid")
return char, hrp, humanoid
end
​local function formatDuration(seconds)
local total = math.max(0, math.floor(tonumber(seconds) or 0))
local hrs = math.floor(total / 3600)
local mins = math.floor((total % 3600) / 60)
local secs = total % 60
if hrs > 0 then
return string.format("%dh %dm %ds", hrs, mins, secs)
end
return string.format("%dm %ds", mins, secs)
end
​local function getHttpRequestFn()
if type(request) == "function" then
return request
end
if type(http_request) == "function" then
return http_request
end
if type(syn) == "table" and type(syn.request) == "function" then
return syn.request
end
if type(http) == "table" and type(http.request) == "function" then
return http.request
end
return nil
end
​local function sendWebhookReport(reasonText, manualTrigger)
local url = tostring(webhookUrl or ""):match("^%s*(.-)%s*$")
if url == "" then
if manualTrigger then
notify(SCRIPT_NAME, "Enter a valid Discord Webhook URL first.")
end
return false
end
​local reqFn = getHttpRequestFn()
if not reqFn then
if manualTrigger then
notify(SCRIPT_NAME, "Executor does not support HTTP requests.")
end
return false
end
​local uptime = formatDuration(os.clock() - sessionStats.startTime)
local payloadTable = {
username = SCRIPT_NAME,
embeds = {
{
title = SCRIPT_NAME .. " - Session Report",
description = reasonText or "Automated session stats update",
color = 4225760,
fields = {
{
name = "Player",
value = string.format("%s (@%s)", localplayer.DisplayName, localplayer.Name),
inline = true,
},
{
name = "Session Time",
value = uptime,
inline = true,
},
{
name = "Coins Collected",
value = tostring(sessionStats.coinsCollected),
inline = true,
},
{
name = "Killed (Auto Kill All)",
value = tostring(sessionStats.playersKilledAuto),
inline = true,
},
{
name = "Murderers Killed (Gun)",
value = tostring(sessionStats.murderersKilledWithGun),
inline = true,
},
},
footer = {
text = SCRIPT_NAME .. " • " .. CREATOR_TEXT,
},
},
},
}
​local okEncode, jsonBody = safeCall(function()
return HttpService:JSONEncode(payloadTable)
end)
if not okEncode or type(jsonBody) ~= "string" then
if manualTrigger then
notify(SCRIPT_NAME, "Failed to encode webhook payload.")
end
return false
end
​local okSend, response = safeCall(function()
return reqFn({
Url = url,
Method = "POST",
Headers = {
["Content-Type"] = "application/json",
},
Body = jsonBody,
})
end)
​local success = okSend and type(response) == "table" and (response.Success == true or (tonumber(response.StatusCode) or 0) >= 200 and (tonumber(response.StatusCode) or 0) < 300)
if manualTrigger then
if success then
notify(SCRIPT_NAME, "Webhook report sent!")
else
notify(SCRIPT_NAME, "Failed to send webhook.")
end
end
return success
end
​local function applyFarmNoclip(enable)
local char = localplayer and localplayer.Character
if not char or not char.Parent then
return
end
for _, part in ipairs(char:GetDescendants()) do
if part and part:IsA("BasePart") then
if enable then
if savedPartCollisions[part] == nil then
savedPartCollisions[part] = part.CanCollide
end
safeCall(function()
part.CanCollide = false
end)
else
local prev = savedPartCollisions[part]
if prev ~= nil then
safeCall(function()
part.CanCollide = prev
end)
savedPartCollisions[part] = nil
end
end
end
end
end
​local function cancelActiveTween()
isMovingToCoin = false
local _, hrp, humanoid = getCharacterParts()
if hrp and hrp.Anchored then
safeCall(function()
hrp.Anchored = false
end)
end
if humanoid then
safeCall(function()
humanoid.PlatformStand = false
end)
end
applyFarmNoclip(false)
end
​local function getCoinContainer()
local ok, res = safeCall(function()
for _, child in ipairs(Workspace:GetChildren()) do
if child then
if child.Name == "CoinContainer" then
return child
end
local cc = child:FindFirstChild("CoinContainer", true)
if cc then
return cc
end
end
end
return Workspace:FindFirstChild("CoinContainer", true)
end)
return ok and res or nil
end
​local function getMap()
local cc = getCoinContainer()
if cc and cc.Parent and cc.Parent:IsA("Model") then
return cc.Parent
end
return nil
end
​local function getSpawnLocationCFrame()
local spawnCF = nil
safeCall(function()
for _, desc in ipairs(Workspace:GetDescendants()) do
if desc and desc:IsA("SpawnLocation") then
spawnCF = desc.CFrame
break
end
end
end)
return spawnCF
end
​local function isFarFromSpawnLocation(hrp, threshold)
if not hrp or not hrp.Parent then
return false
end
local distLimit = tonumber(threshold) or FAR_FROM_SPAWN_DISTANCE
local spawnCF = getSpawnLocationCFrame()
local refPos = (typeof(spawnCF) == "CFrame") and spawnCF.Position or Vector3.zero
return (hrp.Position - refPos).Magnitude >= distLimit
end
​local function hasItem(player, itemName)
if not player or type(itemName) ~= "string" then
return false
end
local ok, found = safeCall(function()
local bp = player:FindFirstChild("Backpack")
if bp and bp:FindFirstChild(itemName) then
return true
end
local char = player.Character
if char and char:FindFirstChild(itemName) then
return true
end
return false
end)
return ok and found == true
end
​local function getPlayerData()
local ok, data = safeCall(function()
local remotes = ReplicatedStorage:FindFirstChild("Remotes") or ReplicatedStorage
if not remotes then
return nil
end
local getData = remotes:FindFirstChild("GetPlayerData") or ReplicatedStorage:FindFirstChild("GetPlayerData", true)
if getData and getData:IsA("RemoteFunction") then
local invokedOk, res = pcall(function()
return getData:InvokeServer()
end)
if invokedOk and type(res) == "table" then
return res
end
end
return nil
end)
return ok and data or nil
end
​local function findMurderer()
local data = getPlayerData()
local playersList = Players:GetPlayers()
for _, plr in ipairs(playersList) do
if plr then
if hasItem(plr, "Knife") then
return plr
end
local pData = data and data[plr.Name]
if type(pData) == "table" and pData.Role == "Murderer" then
return plr
end
end
end
return nil
end
​local function findSheriff()
local data = getPlayerData()
local playersList = Players:GetPlayers()
for _, plr in ipairs(playersList) do
if plr then
if hasItem(plr, "Gun") then
return plr
end
local pData = data and data[plr.Name]
if type(pData) == "table" and (pData.Role == "Sheriff" or pData.Role == "Hero") then
return plr
end
end
end
return nil
end
​local function getPlayerRole(plr)
if not plr then
return "Innocent"
end
if hasItem(plr, "Knife") then
return "Murderer"
end
if hasItem(plr, "Gun") or findSheriff() == plr then
return "Sheriff"
end
local data = getPlayerData()
local pData = data and data[plr.Name]
if type(pData) == "table" then
if pData.Role == "Murderer" then
return "Murderer"
elseif pData.Role == "Sheriff" or pData.Role == "Hero" then
return "Sheriff"
end
end
return "Innocent"
end
​-- Tracks if you held a Gun in inventory and the Murderer died in that moment
local function updateMurdererGunKillTracker()
local m = findMurderer()
if m ~= trackedMurderer then
trackedMurderer = m
hadGunWhileMurdererAlive = false
countedMurdererRound = false
end
​if not trackedMurderer or trackedMurderer == localplayer or not trackedMurderer.Parent then
hadGunWhileMurdererAlive = false
return
end
​local mChar = trackedMurderer.Character
local mHum = mChar and mChar:FindFirstChildOfClass("Humanoid")
local murdererAlive = mChar ~= nil and mChar.Parent ~= nil and mHum ~= nil and mHum.Health > 0
local iHaveGun = hasItem(localplayer, "Gun")
​if murdererAlive then
if iHaveGun then
hadGunWhileMurdererAlive = true
else
-- Gun disappeared while murderer is still alive: do not count
hadGunWhileMurdererAlive = false
end
else
-- Murderer died: count only if we had the gun in inventory when they died
if not countedMurdererRound and (iHaveGun or hadGunWhileMurdererAlive) then
countedMurdererRound = true
sessionStats.murderersKilledWithGun += 1
end
hadGunWhileMurdererAlive = false
end
end
​-- Role ESP system (Sheriff = Blue, Murderer = Red, Innocent = Green)
local espFolder = nil
local function getESPFolder()
if espFolder and espFolder.Parent then
return espFolder
end
local parent = localplayer and localplayer:FindFirstChildOfClass("PlayerGui")
if not parent then
return nil
end
local existing = parent:FindFirstChild("BoostHubRoleESPFolder")
if existing then
espFolder = existing
return existing
end
local f = Instance.new("Folder")
f.Name = "BoostHubRoleESPFolder"
f.Parent = parent
espFolder = f
return f
end
​local function clearESP()
if espFolder then
safeCall(function()
espFolder:ClearAllChildren()
end)
end
end
​local function getRoleStyle(role)
if role == "Murderer" then
return Color3.fromRGB(255, 65, 65), "[Murderer]"
elseif role == "Sheriff" then
return Color3.fromRGB(70, 155, 255), "[Sheriff]"
else
return Color3.fromRGB(75, 220, 120), "[Innocent]"
end
end
​local function updateRoleESP()
local folder = getESPFolder()
if not folder then
return
end
if not espEnabled then
clearESP()
return
end
​local activeChars = {}
for _, plr in ipairs(Players:GetPlayers()) do
if plr and plr ~= localplayer and plr.Character and plr.Character.Parent then
local char = plr.Character
local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
local hum = char:FindFirstChildOfClass("Humanoid")
if head and head:IsA("BasePart") and hum and hum.Health > 0 then
activeChars[char] = true
local role = getPlayerRole(plr)
local color, tagPrefix = getRoleStyle(role)
​local tagName = "ESP_" .. tostring(plr.UserId)
local entryFrame = folder:FindFirstChild(tagName)
if not entryFrame then
entryFrame = Instance.new("Folder")
entryFrame.Name = tagName
entryFrame.Parent = folder
end
​local highlight = entryFrame:FindFirstChild("RoleHighlight")
if not highlight then
highlight = Instance.new("Highlight")
highlight.Name = "RoleHighlight"
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.FillTransparency = 0.65
highlight.OutlineTransparency = 0
highlight.Parent = entryFrame
end
highlight.Adornee = char
highlight.FillColor = color
highlight.OutlineColor = color
​local billboard = entryFrame:FindFirstChild("RoleBillboard")
if not billboard then
billboard = Instance.new("BillboardGui")
billboard.Name = "RoleBillboard"
billboard.AlwaysOnTop = true
billboard.Size = UDim2.new(0, 150, 0, 28)
billboard.StudsOffset = Vector3.new(0, 2.5, 0)
billboard.Parent = entryFrame
​local lbl = Instance.new("TextLabel")
lbl.Name = "Label"
lbl.Size = UDim2.new(1, 0, 1, 0)
lbl.BackgroundTransparency = 0.35
lbl.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
lbl.Font = Enum.Font.GothamBold
lbl.TextSize = 11
lbl.Parent = billboard
​local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = lbl
end
​billboard.Adornee = head
local lbl = billboard:FindFirstChild("Label")
if lbl and lbl:IsA("TextLabel") then
local distText = ""
local _, myHRP = getCharacterParts()
if myHRP then
local d = math.floor((myHRP.Position - head.Position).Magnitude)
distText = string.format(" [%dm]", d)
end
lbl.TextColor3 = color
lbl.Text = string.format("%s %s%s", tagPrefix, plr.DisplayName, distText)
end
end
end
end
​for _, child in ipairs(folder:GetChildren()) do
local hl = child:FindFirstChild("RoleHighlight")
if hl and hl:IsA("Highlight") and not activeChars[hl.Adornee] then
child:Destroy()
end
end
end
​local function isTargetVisibleAndInCamera(targetPlayer)
if not targetPlayer or not targetPlayer.Parent then
return false
end
local char = targetPlayer.Character
if not char or not char.Parent then
return false
end
local targetPart = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Head")
if not targetPart or not targetPart:IsA("BasePart") then
return false
end
​local cam = Workspace.CurrentCamera
local originPos = nil
if cam then
local _, onScreen = cam:WorldToViewportPoint(targetPart.Position)
if not onScreen then
return false
end
originPos = cam.CFrame.Position
end
​if typeof(originPos) ~= "Vector3" then
local _, myHRP = getCharacterParts()
if myHRP then
originPos = myHRP.Position
else
return false
end
end
​local direction = targetPart.Position - originPos
local dist = direction.Magnitude
if dist <= 0.05 then
return true
end
​local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local excludeList = {}
if localplayer and localplayer.Character then
table.insert(excludeList, localplayer.Character)
end
table.insert(excludeList, char)
if espFolder then
table.insert(excludeList, espFolder)
end
params.FilterDescendantsInstances = excludeList
params.IgnoreWater = true
​local ok, rayResult = safeCall(function()
return Workspace:Raycast(originPos, direction, params)
end)
if ok and rayResult then
return false
end
​return true
end
​local function getPingSeconds()
local ok, ping = safeCall(function()
return localplayer:GetNetworkPing()
end)
if ok and type(ping) == "number" and ping == ping and ping > 0 then
return math.clamp(ping, 0, 2)
end
return 0.08
end
​local function getPredictedPosition(targetPlayer, customOffset)
if not targetPlayer or not targetPlayer.Parent then
return nil
end
local char = targetPlayer.Character
if not char or not char.Parent then
return nil
end
​local root = char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso")
if not root or not root:IsA("BasePart") then
return nil
end
​local humanoid = char:FindFirstChildOfClass("Humanoid")
local offset = tonumber(customOffset)
if offset == nil or offset ~= offset then
offset = shootOffset
end
​local pingMult = tonumber(offsetToPingMult)
if pingMult == nil or pingMult ~= pingMult then
pingMult = 1.0
end
​local pingSeconds = getPingSeconds()
​local velocity = Vector3.zero
safeCall(function()
local v = root.AssemblyLinearVelocity
if typeof(v) == "Vector3" then
velocity = v
end
end)
​local moveDir = Vector3.zero
if humanoid then
safeCall(function()
local m = humanoid.MoveDirection
if typeof(m) == "Vector3" then
moveDir = m
end
end)
end
​local walkSpeed = 16
if humanoid and type(humanoid.WalkSpeed) == "number" then
walkSpeed = humanoid.WalkSpeed
end
​local rootPos = root.Position
if typeof(rootPos) ~= "Vector3" then
return nil
end
​local leadTime = (offset * 0.04) + (pingSeconds * pingMult)
return rootPos + (velocity * leadTime) + (moveDir * (walkSpeed * leadTime * 0.5))
end
​local function getGunTool()
local char = localplayer and localplayer.Character
if char then
local gun = char:FindFirstChild("Gun")
if gun and gun:IsA("Tool") then
return gun
end
end
local bp = localplayer and localplayer:FindFirstChild("Backpack")
if bp then
local gun = bp:FindFirstChild("Gun")
if gun and gun:IsA("Tool") then
return gun
end
end
return nil
end
​local function shootAtMurderer(silentNoTarget, bypassWallCheck)
local murderer = findMurderer()
if not murderer or murderer == localplayer then
if not silentNoTarget then
notify(SCRIPT_NAME, "No murderer target found.")
end
return false
end
​if wallCheckEnabled and not bypassWallCheck and not isTargetVisibleAndInCamera(murderer) then
return false
end
​local predictedPos = getPredictedPosition(murderer, shootOffset)
if typeof(predictedPos) ~= "Vector3" then
if not silentNoTarget then
notify(SCRIPT_NAME, "Could not calculate target position.")
end
return false
end
​local gun = getGunTool()
if not gun then
if not silentNoTarget then
notify(SCRIPT_NAME, "Gun not found in Backpack or Character.")
end
return false
end
​local char, hrp, humanoid = getCharacterParts()
if not char or not hrp then
if not silentNoTarget then
notify(SCRIPT_NAME, "Local character not ready.")
end
return false
end
​local bp = localplayer:FindFirstChild("Backpack")
if gun.Parent == bp and humanoid then
safeCall(function()
humanoid:EquipTool(gun)
end)
task.wait(0.05)
end
​local fired = false
safeCall(function()
local knifeLocal = gun:FindFirstChild("KnifeLocal")
local createBeam = knifeLocal and knifeLocal:FindFirstChild("CreateBeam")
local remoteFunc = createBeam and createBeam:FindFirstChild("RemoteFunction")
if remoteFunc and remoteFunc:IsA("RemoteFunction") then
remoteFunc:InvokeServer(1, predictedPos, "AH2")
fired = true
end
end)
​if not fired then
safeCall(function()
local shootRemote = gun:FindFirstChild("Shoot")
if shootRemote and shootRemote:IsA("RemoteEvent") then
local originCF = (hrp and hrp.Parent) and hrp.CFrame or CFrame.identity
local targetCF = CFrame.lookAt(predictedPos, predictedPos + Vector3.new(0, 0, -1))
shootRemote:FireServer(originCF, targetCF)
fired = true
end
end)
end
​return fired
end
​local function teleportBehindMurdererAndShoot(studsBehind)
local distBehind = tonumber(studsBehind) or 15
local murderer = findMurderer()
if not murderer or murderer == localplayer or not murderer.Character then
return false
end
​local mHRP = murderer.Character:FindFirstChild("HumanoidRootPart")
if not mHRP or not mHRP:IsA("BasePart") then
return false
end
​local char, hrp, humanoid = getCharacterParts()
if not char or not hrp then
return false
end
​local behindCF = mHRP.CFrame * CFrame.new(0, 0, distBehind)
local lookAtMurderer = CFrame.lookAt(behindCF.Position, mHRP.Position)
​safeCall(function()
if humanoid then
humanoid.PlatformStand = false
end
hrp.Anchored = false
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.CFrame = lookAtMurderer
end)
​task.wait(0.06)
return shootAtMurderer(true, true)
end
​local function killAllAsMurderer(silent, fromAutoKillAll)
if killAllActive then
return
end
if findMurderer() ~= localplayer then
if not silent then
notify(SCRIPT_NAME, "You are not the Murderer.")
end
return
end
​local char, hrp, humanoid = getCharacterParts()
if not char or not hrp or not humanoid then
if not silent then
notify(SCRIPT_NAME, "Character missing.")
end
return
end
​local bp = localplayer:FindFirstChild("Backpack")
local knife = char:FindFirstChild("Knife") or (bp and bp:FindFirstChild("Knife"))
if not knife or not knife:IsA("Tool") then
if not silent then
notify(SCRIPT_NAME, "Knife not found.")
end
return
end
​if knife.Parent ~= char then
safeCall(function()
humanoid:EquipTool(knife)
end)
task.wait(0.05)
end
​killAllActive = true
local stabRemote = knife:FindFirstChild("Stab")
local serverAliveTargets = 0
​for _, plr in ipairs(Players:GetPlayers()) do
if plr and plr ~= localplayer and plr.Character then
local _, currentHRP = getCharacterParts()
if not currentHRP then
break
end
local targetHRP = plr.Character:FindFirstChild("HumanoidRootPart")
local targetHum = plr.Character:FindFirstChildOfClass("Humanoid")
if targetHRP and targetHRP:IsA("BasePart") and targetHum and targetHum.Health > 0 then
serverAliveTargets += 1
safeCall(function()
targetHRP.Anchored = true
targetHRP.CFrame = currentHRP.CFrame + (currentHRP.CFrame.LookVector * 1)
if stabRemote and stabRemote:IsA("RemoteEvent") then
stabRemote:FireServer("Slash")
end
end)
task.wait(0.05)
end
end
end
​if fromAutoKillAll and serverAliveTargets > 0 then
sessionStats.playersKilledAuto += serverAliveTargets
end
​killAllActive = false
if not silent then
notify(SCRIPT_NAME, "Finished Kill All pass.")
end
end
​local function teleportToSpawnLocation()
local char, hrp, humanoid = getCharacterParts()
if not char or not hrp then
notify(SCRIPT_NAME, "Character missing.")
return false
end
​local spawnCF = getSpawnLocationCFrame()
if typeof(spawnCF) == "CFrame" then
safeCall(function()
if humanoid then
humanoid.PlatformStand = false
end
hrp.Anchored = false
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.CFrame = spawnCF * CFrame.new(0, 3, 0)
end)
notify(SCRIPT_NAME, "Teleported to lobby.")
return true
end
​notify(SCRIPT_NAME, "SpawnLocation not found.")
return false
end
​local function getDroppedGun()
local map = getMap()
if not map then
return nil
end
return map:FindFirstChild("GunDrop")
end
​local function collectDroppedGun(useTouchExploit)
local gunDrop = getDroppedGun()
if not gunDrop or not gunDrop.Parent then
notify(SCRIPT_NAME, "No dropped gun found.")
return false
end
​local char, hrp = getCharacterParts()
if not char or not hrp then
notify(SCRIPT_NAME, "Character or HumanoidRootPart missing.")
return false
end
​local targetCFrame = nil
if gunDrop:IsA("Model") then
local ok, piv = safeCall(function()
return gunDrop:GetPivot()
end)
if ok and typeof(piv) == "CFrame" then
targetCFrame = piv
end
elseif gunDrop:IsA("BasePart") then
targetCFrame = gunDrop.CFrame
else
local fallbackPart = gunDrop:FindFirstChildWhichIsA("BasePart", true)
if fallbackPart then
targetCFrame = fallbackPart.CFrame
end
end
​if typeof(targetCFrame) ~= "CFrame" then
notify(SCRIPT_NAME, "Could not read dropped gun position.")
return false
end
​if useTouchExploit and type(firetouchinterest) == "function" then
local touchPart = gunDrop:FindFirstChildWhichIsA("BasePart", true) or (gunDrop:IsA("BasePart") and gunDrop or nil)
if touchPart and touchPart:IsA("BasePart") then
safeCall(function()
if gunDrop:IsA("Model") then
gunDrop:PivotTo(hrp.CFrame)
elseif gunDrop:IsA("BasePart") then
gunDrop.CFrame = hrp.CFrame
end
firetouchinterest(hrp, touchPart, 0)
task.wait()
firetouchinterest(hrp, touchPart, 1)
end)
end
end
​local prevCFrame = hrp.CFrame
safeCall(function()
hrp.CFrame = targetCFrame * CFrame.new(0, 1.5, 0)
end)
​local gotGun = false
local bp = localplayer:FindFirstChild("Backpack")
local conn = nil
if bp then
conn = bp.ChildAdded:Connect(function(item)
if item and item.Name == "Gun" then
gotGun = true
end
end)
end
​local deadline = os.clock() + 1.5
repeat
task.wait(0.05)
until gotGun or not gunDrop or not gunDrop.Parent or os.clock() >= deadline
​if conn then
safeCall(function()
conn:Disconnect()
end)
end
​local _, restoredHRP = getCharacterParts()
if restoredHRP then
safeCall(function()
restoredHRP.CFrame = prevCFrame
end)
end
​if gotGun then
notify(SCRIPT_NAME, "Picked up dropped gun!")
return true
else
notify(SCRIPT_NAME, "Moved to gun; equip/touch if pickup was delayed.")
return false
end
end
​local function getExactCFrame(obj)
if not obj or not obj.Parent then
return nil
end
if obj:IsA("BasePart") then
local cf = obj.CFrame
return typeof(cf) == "CFrame" and cf or nil
end
if obj:IsA("Model") then
local ok, piv = safeCall(function()
return obj:GetPivot()
end)
if ok and typeof(piv) == "CFrame" then
return piv
end
end
local part = obj:FindFirstChildWhichIsA("BasePart", true)
if part and part:IsA("BasePart") then
return part.CFrame
end
return nil
end
​local function isCoinTargetCollected(obj)
if not obj or not obj.Parent then
return true
end
if skippedCoins[obj] then
return true
end
local okAttr, collected = safeCall(function()
return obj:GetAttribute("Collected")
end)
if okAttr and collected == true then
return true
end
if obj:IsA("BasePart") then
if type(obj.Transparency) == "number" and obj.Transparency >= 0.98 then
return true
end
end
return false
end
​local function isValidCoinTarget(obj)
local container = getCoinContainer()
if not container or not obj or not obj.Parent then
return false
end
if not obj:IsDescendantOf(container) then
return false
end
if isCoinTargetCollected(obj) then
return false
end
return typeof(getExactCFrame(obj)) == "CFrame"
end
​local function getNearestCoinTarget(hrp)
if not hrp or not hrp.Parent then
return nil, nil, math.huge
end
local hrpPos = hrp.Position
if typeof(hrpPos) ~= "Vector3" then
return nil, nil, math.huge
end
​local container = getCoinContainer()
if not container then
return nil, nil, math.huge
end
​local nearestObj = nil
local nearestCF = nil
local shortestDist = math.huge
​local ok, items = safeCall(function()
return container:GetDescendants()
end)
if not ok or type(items) ~= "table" then
return nil, nil, math.huge
end
​for _, desc in ipairs(items) do
if desc and isValidCoinTarget(desc) then
local cf = getExactCFrame(desc)
if typeof(cf) == "CFrame" then
local dist = (hrpPos - cf.Position).Magnitude
if dist < shortestDist then
shortestDist = dist
nearestObj = desc
nearestCF = cf
end
end
end
end
​return nearestObj, nearestCF, shortestDist
end
​local function runXPNoCoinsRoleAction()
if not xpFarmEnabled or noCoinsActionRunning then
return
end
noCoinsActionRunning = true
​task.spawn(function()
cancelActiveTween()
local _, hrp = getCharacterParts()
if hrp and isFarFromSpawnLocation(hrp, FAR_FROM_SPAWN_DISTANCE) then
notify(SCRIPT_NAME, "2000+ studs from spawn; waiting 17s for coins...")
local deadline = os.clock() + NO_COIN_WAIT_SECONDS
while xpFarmEnabled and os.clock() < deadline do
local _, curHRP = getCharacterParts()
if curHRP and getNearestCoinTarget(curHRP) then
notify(SCRIPT_NAME, "Coin spawned! Resuming farm...")
break
end
task.wait(0.25)
end
noCoinsActionRunning = false
return
end
​local role = getPlayerRole(localplayer)
if role == "Murderer" then
notify(SCRIPT_NAME, "No coins left (Murderer) - Killing everyone!")
killAllAsMurderer(true, false)
elseif role == "Sheriff" then
notify(SCRIPT_NAME, "No coins left (Sheriff) - TP 15 studs behind Murderer & shooting!")
for _ = 1, 5 do
if not xpFarmEnabled then
break
end
teleportBehindMurdererAndShoot(15)
task.wait(0.2)
end
else
notify(SCRIPT_NAME, "No coins left (Innocent) - TP to SpawnLocation in 3s...")
task.wait(SPAWN_TP_DELAY_SECONDS)
if xpFarmEnabled then
local _, curHRP = getCharacterParts()
if not (curHRP and isFarFromSpawnLocation(curHRP, FAR_FROM_SPAWN_DISTANCE)) then
teleportToSpawnLocation()
end
end
end
​task.wait(0.5)
noCoinsActionRunning = false
end)
end
​safeCall(function()
Workspace.DescendantAdded:Connect(function(ch)
if ch and ch.Name == "GunDrop" and autoGetDroppedGun then
task.spawn(function()
task.wait(0.2)
collectDroppedGun(gunDropTakeExp)
end)
end
end)
end)
​safeCall(function()
localplayer.CharacterAdded:Connect(function()
table.clear(skippedCoins)
cancelActiveTween()
end)
end)
​safeCall(function()
RunService.Stepped:Connect(function()
if isFarmActive() and noclipDuringFarm then
applyFarmNoclip(true)
end
end)
end)
​local function tweenToCoinTarget(hrp, humanoid, targetObj)
if not hrp or not hrp.Parent or not humanoid or not targetObj then
return
end
if not isValidCoinTarget(targetObj) then
return
end
​local targetCF = getExactCFrame(targetObj)
if typeof(targetCF) ~= "CFrame" then
skippedCoins[targetObj] = true
return
end
​if noclipDuringFarm then
applyFarmNoclip(true)
end
​isMovingToCoin = true
safeCall(function()
hrp.Anchored = false
humanoid.PlatformStand = true
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end)
​local maxTravelTime = 12.0
local elapsed = 0
local reachedTarget = false
​while elapsed < maxTravelTime do
if not isFarmActive() or not isMovingToCoin or not isValidCoinTarget(targetObj) or not hrp or not hrp.Parent then
break
end
​local liveCF = getExactCFrame(targetObj)
if typeof(liveCF) == "CFrame" then
targetCF = liveCF
end
​local dt = RunService.Heartbeat:Wait()
local stepDt = (type(dt) == "number" and dt > 0) and math.min(dt, 0.1) or 0.016
elapsed += stepDt
​local curPos = hrp.Position
if typeof(curPos) ~= "Vector3" then
break
end
​local goalPos = targetCF.Position
local delta = goalPos - curPos
local dist = delta.Magnitude
​if dist <= 1.35 then
reachedTarget = true
safeCall(function()
hrp.CFrame = CFrame.new(goalPos)
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end)
break
end
​local speed = math.clamp(tonumber(farmTweenSpeed) or 14, 6, 20)
local moveDist = math.min(dist, speed * stepDt)
local nextPos = curPos + (delta.Unit * moveDist)
​safeCall(function()
if noclipDuringFarm then
applyFarmNoclip(true)
end
humanoid.PlatformStand = true
hrp.Anchored = false
hrp.CFrame = CFrame.new(nextPos)
hrp.AssemblyLinearVelocity = delta.Unit * speed
hrp.AssemblyAngularVelocity = Vector3.zero
end)
end
​isMovingToCoin = false
safeCall(function()
if hrp and hrp.Parent then
hrp.AssemblyLinearVelocity = Vector3.zero
hrp.AssemblyAngularVelocity = Vector3.zero
end
if humanoid and humanoid.Parent and not isFarmActive() then
humanoid.PlatformStand = false
end
end)
​if reachedTarget then
if isValidCoinTarget(targetObj) then
task.wait(0.1)
end
if not isValidCoinTarget(targetObj) then
-- Coin was collected during tween before moving to another coin
sessionStats.coinsCollected += 1
else
skippedCoins[targetObj] = true
end
end
end
​local function parseSliderValue(a, b)
local candidate = a
if type(candidate) == "table" then
candidate = candidate.value or candidate.Value or candidate[1]
elseif type(candidate) ~= "number" and type(b) == "number" then
candidate = b
end
local num = tonumber(candidate)
if num ~= nil and num == num then
return num
end
return nil
end
​local function parseTextValue(a, b)
local candidate = a
if type(candidate) == "table" then
candidate = candidate.value or candidate.Value or candidate.text or candidate.Text or candidate[1]
elseif type(candidate) ~= "string" and type(b) == "string" then
candidate = b
end
if candidate ~= nil then
return tostring(candidate)
end
return ""
end
​-- Movable Floating ScreenGui Buttons Manager
local floatingButtonsGui = nil
local activeFloatingButtons = {}
​local function getFloatingButtonsGui()
if floatingButtonsGui and floatingButtonsGui.Parent then
return floatingButtonsGui
end
local parentGui = nil
local okCore, core = safeCall(function()
return CoreGui
end)
if okCore and core then
parentGui = core
else
parentGui = localplayer and localplayer:FindFirstChildOfClass("PlayerGui")
end
if not parentGui then
return nil
end
​local existing = parentGui:FindFirstChild("BoostHubFloatingButtonsGui")
if existing then
floatingButtonsGui = existing
return existing
end
​local sg = Instance.new("ScreenGui")
sg.Name = "BoostHubFloatingButtonsGui"
sg.ResetOnSpawn = false
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.DisplayOrder = 100
sg.Parent = parentGui
floatingButtonsGui = sg
return sg
end
​local function setFloatingButtonVisible(id, labelText, defaultPos, accentColor, visible, actionFn)
local sg = getFloatingButtonsGui()
if not sg then
return
end
​if not visible then
local existing = activeFloatingButtons[id] or sg:FindFirstChild("FloatBtn_" .. id)
if existing then
existing:Destroy()
end
activeFloatingButtons[id] = nil
return
end
​if activeFloatingButtons[id] and activeFloatingButtons[id].Parent then
return
end
​local btn = Instance.new("TextButton")
btn.Name = "FloatBtn_" .. id
btn.Size = UDim2.new(0, 148, 0, 42)
btn.Position = defaultPos
btn.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
btn.TextColor3 = Color3.fromRGB(242, 246, 255)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 12
btn.Text = labelText
btn.AutoButtonColor = false
btn.Active = true
btn.Parent = sg
​local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = btn
​local stroke = Instance.new("UIStroke")
stroke.Color = accentColor or Color3.fromRGB(64, 122, 224)
stroke.Thickness = 1.5
stroke.Parent = btn
​local dragHandle = Instance.new("TextLabel")
dragHandle.Size = UDim2.new(0, 18, 1, 0)
dragHandle.Position = UDim2.new(0, 4, 0, 0)
dragHandle.BackgroundTransparency = 1
dragHandle.Text = "::"
dragHandle.TextColor3 = Color3.fromRGB(130, 142, 170)
dragHandle.Font = Enum.Font.GothamBold
dragHandle.TextSize = 12
dragHandle.Parent = btn
​-- Touch & Mouse dragging + tap detection
local dragging = false
local dragInput = nil
local dragStart = nil
local startPos = nil
local movedEnough = false
​btn.InputBegan:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
dragging = true
dragInput = input
dragStart = input.Position
startPos = btn.Position
movedEnough = false
end
end)
​btn.InputChanged:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
dragInput = input
end
end)
​local changedConn = UserInputService.InputChanged:Connect(function(input)
if dragging and input == dragInput and dragStart and startPos then
local delta = input.Position - dragStart
if delta.Magnitude > 6 then
movedEnough = true
end
btn.Position = UDim2.new(
startPos.X.Scale,
startPos.X.Offset + delta.X,
startPos.Y.Scale,
startPos.Y.Offset + delta.Y
)
end
end)
​local endedConn = UserInputService.InputEnded:Connect(function(input)
if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
dragging = false
if not movedEnough then
safeCall(function()
TweenService:Create(
btn,
TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
{ BackgroundColor3 = Color3.fromRGB(36, 44, 64) }
):Play()
task.delay(0.1, function()
if btn and btn.Parent then
TweenService:Create(
btn,
TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
{ BackgroundColor3 = Color3.fromRGB(16, 19, 27) }
):Play()
end
end)
end)
safeCall(actionFn)
end
end
end)
​btn.Destroying:Connect(function()
if changedConn then
changedConn:Disconnect()
end
if endedConn then
endedConn:Disconnect()
end
end)
​activeFloatingButtons[id] = btn
end
​task.spawn(function()
while true do
safeCall(updateMurdererGunKillTracker)
task.wait(0.1)
end
end)
​task.spawn(function()
while true do
if autoShootMurderer then
safeCall(shootAtMurderer, true, false)
end
task.wait(0.15)
end
end)
​task.spawn(function()
while true do
if autoKillEveryone then
safeCall(killAllAsMurderer, true, true)
task.wait(0.35)
else
task.wait(0.25)
end
end
end)
​task.spawn(function()
while true do
if espEnabled then
safeCall(updateRoleESP)
task.wait(0.2)
else
clearESP()
task.wait(0.35)
end
end
end)
​task.spawn(function()
while true do
local waitSecs = math.clamp(tonumber(webhookInterval) or 60, 15, 300)
local elapsed = 0
while elapsed < waitSecs do
task.wait(1)
elapsed += 1
if not webhookEnabled then
break
end
end
if webhookEnabled and webhookUrl ~= "" then
safeCall(sendWebhookReport, "Periodic Stats Update", false)
end
end
end)
​task.spawn(function()
local noCoinWarned = false
while true do
if isFarmActive() then
local _, hrp, humanoid = getCharacterParts()
if hrp and humanoid and type(humanoid.Health) == "number" and humanoid.Health > 0 then
local targetObj = getNearestCoinTarget(hrp)
if targetObj then
noCoinWarned = false
tweenToCoinTarget(hrp, humanoid, targetObj)
else
if not noCoinWarned then
noCoinWarned = true
notify(SCRIPT_NAME, "No Coins Were Found In Coin container")
end
if xpFarmEnabled then
runXPNoCoinsRoleAction()
end
task.wait(0.25)
end
else
task.wait(0.3)
end
else
noCoinWarned = false
cancelActiveTween()
task.wait(0.2)
end
task.wait(0.02)
end
end)
​-- Rayfield Gen2 Tabs & Controls
local farmTab = window:CreateTab({ name = "Farm" })
local combatTab = window:CreateTab({ name = "Combat" })
local buttonsTab = window:CreateTab({ name = "Buttons" })
local webhookTab = window:CreateTab({ name = "Webhook" })
local miscTab = window:CreateTab({ name = "Misc" })
​farmTab:CreateToggle({
name = "Auto Farm",
value = tweenAutoFarm,
callback = function(state)
tweenAutoFarm = state == true
if not isFarmActive() then
cancelActiveTween()
elseif noclipDuringFarm then
applyFarmNoclip(true)
end
end,
})
​farmTab:CreateToggle({
name = "XP Farm",
value = xpFarmEnabled,
callback = function(state)
xpFarmEnabled = state == true
if not isFarmActive() then
cancelActiveTween()
elseif noclipDuringFarm then
applyFarmNoclip(true)
end
end,
})
​farmTab:CreateToggle({
name = "Noclip Auto Farm",
value = noclipDuringFarm,
callback = function(state)
noclipDuringFarm = state == true
if isFarmActive() then
applyFarmNoclip(noclipDuringFarm)
elseif not noclipDuringFarm then
applyFarmNoclip(false)
end
end,
})
​farmTab:CreateSlider({
name = "Tween Speed",
min = 6,
max = 20,
value = farmTweenSpeed,
step = 1,
callback = function(a, b)
local num = parseSliderValue(a, b)
if num then
farmTweenSpeed = math.clamp(num, 6, 20)
end
end,
})
​combatTab:CreateToggle({
name = "Role ESP",
value = espEnabled,
callback = function(state)
espEnabled = state == true
if not espEnabled then
clearESP()
else
safeCall(updateRoleESP)
end
end,
})
​combatTab:CreateButton({
name = "TP to Dropped Gun",
callback = function()
collectDroppedGun(gunDropTakeExp)
end,
})
​combatTab:CreateToggle({
name = "Auto Grab Gun",
value = autoGetDroppedGun,
callback = function(state)
autoGetDroppedGun = state == true
end,
})
​combatTab:CreateToggle({
name = "Exp Gun Grab",
value = gunDropTakeExp,
callback = function(state)
gunDropTakeExp = state == true
end,
})
​combatTab:CreateButton({
name = "Shoot Murderer",
callback = function()
shootAtMurderer(false, false)
end,
})
​combatTab:CreateToggle({
name = "Auto Shoot",
value = autoShootMurderer,
callback = function(state)
autoShootMurderer = state == true
end,
})
​combatTab:CreateToggle({
name = "Wall Check",
value = wallCheckEnabled,
callback = function(state)
wallCheckEnabled = state == true
end,
})
​combatTab:CreateSlider({
name = "Aim Offset",
min = 0,
max = 10,
value = shootOffset,
step = 0.1,
callback = function(a, b)
local num = parseSliderValue(a, b)
if num then
shootOffset = num
end
end,
})
​combatTab:CreateButton({
name = "Kill Everyone",
callback = function()
killAllAsMurderer(false, false)
end,
})
​combatTab:CreateToggle({
name = "Auto Kill Everyone",
value = autoKillEveryone,
callback = function(state)
autoKillEveryone = state == true
end,
})
​buttonsTab:CreateToggle({
name = "Shoot Murderer Button",
value = false,
callback = function(state)
setFloatingButtonVisible(
"ShootMurderer",
"Shoot Murderer",
UDim2.new(0.5, -74, 0.2, 0),
Color3.fromRGB(70, 155, 255),
state == true,
function()
shootAtMurderer(false, false)
end
)
end,
})
​buttonsTab:CreateToggle({
name = "Kill All Button",
value = false,
callback = function(state)
setFloatingButtonVisible(
"KillAll",
"Kill All",
UDim2.new(0.5, -74, 0.28, 0),
Color3.fromRGB(255, 65, 65),
state == true,
function()
killAllAsMurderer(false, false)
end
)
end,
})
​buttonsTab:CreateToggle({
name = "TP To Lobby",
value = false,
callback = function(state)
setFloatingButtonVisible(
"TPLobby",
"TP To Lobby",
UDim2.new(0.5, -74, 0.36, 0),
Color3.fromRGB(75, 220, 120),
state == true,
function()
teleportToSpawnLocation()
end
)
end,
})
​local createdInput = safeCall(function()
webhookTab:CreateInput({
name = "Webhook URL",
placeholder = "https://discord.com/api/webhooks/...",
removeTextAfterFocusLost = false,
callback = function(a, b)
webhookUrl = parseTextValue(a, b)
end,
})
end)
​if not createdInput then
safeCall(function()
webhookTab:CreateTextbox({
name = "Webhook URL",
placeholder = "https://discord.com/api/webhooks/...",
callback = function(a, b)
webhookUrl = parseTextValue(a, b)
end,
})
end)
end
​webhookTab:CreateToggle({
name = "Enable Webhook",
value = webhookEnabled,
callback = function(state)
webhookEnabled = state == true
end,
})
​webhookTab:CreateSlider({
name = "Send Interval (sec)",
min = 15,
max = 300,
value = webhookInterval,
step = 5,
callback = function(a, b)
local num = parseSliderValue(a, b)
if num then
webhookInterval = math.clamp(num, 15, 300)
end
end,
})
​webhookTab:CreateButton({
name = "Send Stats Now",
callback = function()
sendWebhookReport("Manual Stats Report", true)
end,
})
​webhookTab:CreateButton({
name = "Reset Session Stats",
callback = function()
sessionStats.coinsCollected = 0
sessionStats.playersKilledAuto = 0
sessionStats.murderersKilledWithGun = 0
sessionStats.startTime = os.clock()
notify(SCRIPT_NAME, "Session stats reset.")
end,
})
​miscTab:CreateButton({
name = "Copy Discord Invite",
callback = function()
local copied = false
if type(setclipboard) == "function" then
local ok = pcall(setclipboard, DISCORD_LINK)
copied = ok == true
elseif type(toclipboard) == "function" then
local ok = pcall(toclipboard, DISCORD_LINK)
copied = ok == true
end
if copied then
notify(SCRIPT_NAME, "Copied Discord invite link!")
else
notify(SCRIPT_NAME, "Link: " .. DISCORD_LINK)
end
end,
})
​return {
Name = SCRIPT_NAME,
Creator = CREATOR_TEXT,
Discord = DISCORD_LINK,
Stats = sessionStats,
GetMap = getMap,
FindMurderer = findMurderer,
FindSheriff = findSheriff,
GetPredictedPosition = getPredictedPosition,
ShootMurderer = shootAtMurderer,
KillAll = killAllAsMurderer,
CollectDroppedGun = collectDroppedGun,
GetNearestCoinTarget = getNearestCoinTarget,
SendWebhookReport = sendWebhookReport,
}
