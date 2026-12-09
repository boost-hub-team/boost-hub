local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
if not Rayfield then
return
end
​local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local MarketplaceService = game:GetService("MarketplaceService")
​local LocalPlayer = Players.LocalPlayer
local connections = {}
local running = true
​local function trackConnection(name, signal, callback)
if connections[name] then
pcall(function()
connections[name]:Disconnect()
end)
connections[name] = nil
end
if signal and typeof(signal) == "RBXScriptSignal" then
local ok, conn = pcall(function()
return signal:Connect(callback)
end)
if ok and conn then
connections[name] = conn
end
end
end
​local function clearConnection(name)
if connections[name] then
pcall(function()
connections[name]:Disconnect()
end)
connections[name] = nil
end
end
​local function getCharacter()
if not LocalPlayer then
return nil
end
return LocalPlayer.Character
end
​local function getHumanoid()
local char = getCharacter()
if not char then
return nil
end
return char:FindFirstChildOfClass("Humanoid")
end
​local function getRoot()
local char = getCharacter()
if not char then
return nil
end
local hrp = char:FindFirstChild("HumanoidRootPart")
if hrp and hrp:IsA("BasePart") then
return hrp
end
if char.PrimaryPart and char.PrimaryPart:IsA("BasePart") then
return char.PrimaryPart
end
local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
if torso and torso:IsA("BasePart") then
return torso
end
return nil
end
​local function getCamera()
return workspace.CurrentCamera
end
​local function getMouseHitPosition()
local ok, pos = pcall(function()
local mouse = LocalPlayer and LocalPlayer:GetMouse()
if mouse and mouse.Hit then
return mouse.Hit.Position
end
return nil
end)
if ok and typeof(pos) == "Vector3" then
return pos
end
return nil
end
​local okWin, Window = pcall(function()
return Rayfield:CreateWindow({
name = "Boost Hub",
subtitle = "Universal • xeavz",
icon = 0,
toggleKey = Enum.KeyCode.RightShift,
configuration = {
autoSave = true,
autoLoad = true,
fileName = "BoostHubGen2",
},
})
end)
​if not okWin or not Window then
return
end
​local function notify(title, content, duration)
pcall(function()
if Window and type(Window.Toast) == "function" then
Window:Toast({
title = tostring(title or "Boost Hub"),
subtitle = tostring(content or ""),
duration = tonumber(duration) or 4,
})
elseif Window and type(Window.Notify) == "function" then
Window:Notify({
title = tostring(title or "Boost Hub"),
content = tostring(content or ""),
duration = tonumber(duration) or 4,
})
elseif type(Rayfield.Toast) == "function" then
Rayfield:Toast({
title = tostring(title or "Boost Hub"),
subtitle = tostring(content or ""),
duration = tonumber(duration) or 4,
})
elseif type(Rayfield.Notify) == "function" then
Rayfield:Notify({
Title = tostring(title or "Boost Hub"),
Content = tostring(content or ""),
Duration = tonumber(duration) or 4,
})
end
end)
end
​local function safeCreateTab(name)
local ok, tab = pcall(function()
return Window:CreateTab({ name = name, icon = 0 })
end)
if ok and tab then
return tab
end
local okFallback, tabFallback = pcall(function()
return Window:CreateTab(name, 0)
end)
return okFallback and tabFallback or nil
end
​local function safeAddElement(tab, methodName, props)
if not tab then
return nil
end
local fn = tab[methodName]
if type(fn) ~= "function" then
return nil
end
local ok, el = pcall(fn, tab, props)
return ok and el or nil
end
​local function safeSection(tab, title)
if not tab then
return
end
if type(tab.CreateSection) == "function" then
pcall(function()
tab:CreateSection(title)
end)
elseif type(tab.Section) == "function" then
pcall(function()
tab:Section({ Title = title })
end)
end
end
​local function httpGetSafe(url)
local ok, body = pcall(function()
return game:HttpGet(url, true)
end)
if ok and type(body) == "string" and body ~= "" then
return body
end
local req = (syn and syn.request) or (http and http.request) or http_request or request
if type(req) == "function" then
local okReq, res = pcall(function()
return req({ Url = url, Method = "GET" })
end)
if okReq and type(res) == "table" and type(res.Body) == "string" and res.Body ~= "" then
return res.Body
end
end
return nil
end
​local function runExternalScript(name, url)
task.spawn(function()
local source = httpGetSafe(url)
if not source then
notify("Loader", "Failed to download " .. name, 4)
return
end
local okLoad, fn = pcall(loadstring, source)
if not okLoad or type(fn) ~= "function" then
notify("Loader", "Failed to load " .. name, 4)
return
end
local okExec, err = pcall(fn)
if not okExec then
notify("Loader", name .. " error: " .. tostring(err), 4)
end
end)
end
​local function copyText(text, label)
local copied = false
if type(setclipboard) == "function" then
local ok = pcall(function()
setclipboard(tostring(text or ""))
end)
copied = ok
end
if copied then
notify("Clipboard", "Copied " .. (label or "value") .. ".", 3)
else
notify("Clipboard", tostring(text or ""), 4)
end
end
​local MainTab = safeCreateTab("Main")
local PlayerTab = safeCreateTab("Player")
local ESPTab = safeCreateTab("ESP")
local VisualTab = safeCreateTab("Visual")
local BotsTab = safeCreateTab("Bots")
local FunTab = safeCreateTab("Fun")
local AnimationTab = safeCreateTab("Animation")
local SettingsTab = safeCreateTab("Settings")
​-- Shared state
local defaultGravity = workspace.Gravity
local walkSpeedVal = 16
local walkSpeedOn = false
local jumpPowerVal = 50
local jumpPowerOn = false
local hipHeightVal = 2
local sprintSpeedVal = 60
local sprintOn = false
local tweenSpeedVal = 90
local flySpeedVal = 70
local flyOn = false
local spinSpeedVal = 12
local spinOn = false
local ghostOn = false
local anchorOn = false
local godModeOn = false
local antiVoidOn = false
local clickTpOn = false
local targetNameInput = ""
local waypointNameInput = ""
local coordTextInput = ""
local waypoints = {}
local lastSafeCFrame = nil
​-- Main Tab
safeSection(MainTab, "Scripts")
​safeAddElement(MainTab, "CreateButton", {
name = "Infinite Yield",
description = "Fetches and executes Infinite Yield in a background thread.",
callback = function()
runExternalScript("Infinite Yield", "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Dex Explorer",
description = "Downloads and launches Dex Explorer to inspect game hierarchy.",
callback = function()
runExternalScript("Dex Explorer", "https://raw.githubusercontent.com/infyiff/backup/main/dex.lua")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "SimpleSpy",
description = "Loads SimpleSpy to monitor RemoteEvent and RemoteFunction calls.",
callback = function()
runExternalScript("SimpleSpy", "https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "CMD-X",
description = "Fetches and runs the CMD-X admin command script asynchronously.",
callback = function()
runExternalScript("CMD-X", "https://raw.githubusercontent.com/CMD-X/CMD-X/master/Source")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Fates Admin",
description = "Loads Fates Admin in a separate thread.",
callback = function()
runExternalScript("Fates Admin", "https://raw.githubusercontent.com/fatesc/fates-admin/main/main.lua")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Nameless Admin",
description = "Fetches and executes Nameless Admin from its repository.",
callback = function()
runExternalScript("Nameless Admin", "https://raw.githubusercontent.com/FilteringEnabled/NamelessAdmin/main/Source")
end,
})
​safeSection(MainTab, "Server")
​safeAddElement(MainTab, "CreateButton", {
name = "Rejoin",
description = "Reconnects back into the current server or rejoins the place if alone.",
callback = function()
if not LocalPlayer then
return
end
if #Players:GetPlayers() <= 1 then
pcall(function()
LocalPlayer:Kick("\nRejoining...")
end)
task.wait(0.1)
pcall(function()
TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)
else
pcall(function()
TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)
end
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Small Server Hop",
description = "Finds and joins the lowest-population open public server.",
callback = function()
if not LocalPlayer then
return
end
notify("Server Hop", "Finding smallest server...", 3)
task.spawn(function()
local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
local body = httpGetSafe(url)
if not body then
notify("Server Hop", "Could not fetch server list.", 4)
return
end
local ok, decoded = pcall(function()
return HttpService:JSONDecode(body)
end)
if not ok or type(decoded) ~= "table" or type(decoded.data) ~= "table" then
notify("Server Hop", "Invalid server list response.", 4)
return
end
local smallest = nil
for _, srv in ipairs(decoded.data) do
if type(srv) == "table" and srv.id ~= game.JobId and type(srv.playing) == "number" and type(srv.maxPlayers) == "number" and srv.playing < srv.maxPlayers then
if not smallest or srv.playing < smallest.playing then
smallest = srv
end
end
end
if smallest and smallest.id then
notify("Server Hop", ("Joining server (%d/%d)..."):format(smallest.playing, smallest.maxPlayers), 4)
pcall(function()
TeleportService:TeleportToPlaceInstance(game.PlaceId, smallest.id, LocalPlayer)
end)
else
notify("Server Hop", "No smaller open server found.", 4)
end
end)
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Server Info",
description = "Shows current place name, PlaceId, PlaceVersion, and player count.",
callback = function()
local placeName = "Current Place"
local okInfo, info = pcall(function()
return MarketplaceService:GetProductInfo(game.PlaceId)
end)
if okInfo and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
placeName = info.Name
end
notify(
"Server Info",
("%s | PlaceId: %d | v%d | Players: %d"):format(placeName, game.PlaceId, game.PlaceVersion, #Players:GetPlayers()),
6
)
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Copy Place ID",
description = "Copies the current PlaceId to your clipboard.",
callback = function()
copyText(game.PlaceId, "Place ID")
end,
})
​safeAddElement(MainTab, "CreateButton", {
name = "Copy Job ID",
description = "Copies the current server JobId to your clipboard.",
callback = function()
copyText(game.JobId ~= "" and game.JobId or "Studio", "Job ID")
end,
})
​-- Player movement & safety helpers
local function getSpawnPosition()
local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
if spawnLoc and spawnLoc:IsA("BasePart") then
return spawnLoc.Position + Vector3.new(0, 4, 0)
end
return Vector3.new(0, 10, 0)
end
​local function tweenToPosition(targetPos)
local char = getCharacter()
local root = getRoot()
if not char or not root or typeof(targetPos) ~= "Vector3" then
return
end
​task.spawn(function()
local startCF = root.CFrame
local goalCF = CFrame.new(targetPos) * (startCF - startCF.Position)
local dist = (startCF.Position - targetPos).Magnitude
local speed = math.max(tonumber(tweenSpeedVal) or 90, 10)
local duration = math.clamp(dist / speed, 0.05, 4)
local elapsed = 0
​while elapsed < duration do
if not running then
return
end
local dt = RunService.RenderStepped:Wait()
elapsed += dt
local alpha = math.clamp(elapsed / duration, 0, 1)
local currentChar = getCharacter()
local currentRoot = getRoot()
if not currentChar or not currentRoot or not currentRoot.Parent then
return
end
pcall(function()
currentChar:PivotTo(startCF:Lerp(goalCF, alpha))
end)
end
end)
end
​local function applyGhostState(enabled)
local char = getCharacter()
if not char then
return
end
for _, obj in ipairs(char:GetDescendants()) do
if obj:IsA("BasePart") then
pcall(function()
obj.LocalTransparencyModifier = enabled and 0.85 or 0
end)
end
end
end
​local function applyAnchorState(enabled)
local root = getRoot()
if root then
pcall(function()
root.Anchored = enabled and true or false
end)
end
end
​local function applyRigStats()
local hum = getHumanoid()
if not hum then
return
end
pcall(function()
if walkSpeedOn then
hum.WalkSpeed = walkSpeedVal
elseif sprintOn and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
hum.WalkSpeed = sprintSpeedVal
end
if jumpPowerOn then
hum.UseJumpPower = true
hum.JumpPower = jumpPowerVal
end
if hum.RigType == Enum.HumanoidRigType.R15 then
hum.HipHeight = hipHeightVal
end
if godModeOn and hum.Health > 0 and hum.Health < hum.MaxHealth then
hum.Health = hum.MaxHealth
end
end)
if ghostOn then
applyGhostState(true)
end
if anchorOn then
applyAnchorState(true)
end
end
​-- Fly module
local flyVel = nil
local flyGyro = nil
​local function stopFly()
flyOn = false
clearConnection("fly_loop")
if flyVel then
pcall(function()
flyVel:Destroy()
end)
flyVel = nil
end
if flyGyro then
pcall(function()
flyGyro:Destroy()
end)
flyGyro = nil
end
local hum = getHumanoid()
if hum then
pcall(function()
hum.PlatformStand = false
end)
end
end
​local function startFly()
clearConnection("fly_loop")
local root = getRoot()
local hum = getHumanoid()
local cam = getCamera()
if not root or not hum or not cam then
notify("Fly", "Character or camera not ready.", 3)
return false
end
​pcall(function()
hum.PlatformStand = true
end)
​flyOn = true
trackConnection("fly_loop", RunService.RenderStepped, function()
local r = getRoot()
local h = getHumanoid()
local c = getCamera()
if not r or not h or not c or not r.Parent then
stopFly()
return
end
​if not flyVel or flyVel.Parent ~= r then
if flyVel then
pcall(function()
flyVel:Destroy()
end)
end
local bv = Instance.new("BodyVelocity")
bv.Name = "BoostHubFlyVel"
bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
bv.Velocity = Vector3.zero
bv.Parent = r
flyVel = bv
end
​if not flyGyro or flyGyro.Parent ~= r then
if flyGyro then
pcall(function()
flyGyro:Destroy()
end)
end
local bg = Instance.new("BodyGyro")
bg.Name = "BoostHubFlyGyro"
bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
bg.P = 1e4
bg.D = 120
bg.Parent = r
flyGyro = bg
end
​pcall(function()
h.PlatformStand = true
end)
​local look = c.CFrame.LookVector
local right = c.CFrame.RightVector
local flatLook = Vector3.new(look.X, 0, look.Z)
local flatRight = Vector3.new(right.X, 0, right.Z)
if flatLook.Magnitude > 0 then
flatLook = flatLook.Unit
else
flatLook = Vector3.new(0, 0, -1)
end
if flatRight.Magnitude > 0 then
flatRight = flatRight.Unit
else
flatRight = Vector3.new(1, 0, 0)
end
​local moveDir = h.MoveDirection
local dir = (look * moveDir:Dot(flatLook)) + (right * moveDir:Dot(flatRight))
if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
dir += Vector3.yAxis
end
if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
dir -= Vector3.yAxis
end
if dir.Magnitude > 1 then
dir = dir.Unit
end
​pcall(function()
flyVel.Velocity = dir * flySpeedVal
flyGyro.CFrame = c.CFrame
end)
end)
​return true
end
​trackConnection("character_added_player", LocalPlayer and LocalPlayer.CharacterAdded, function()
task.wait(0.35)
applyRigStats()
if flyOn then
startFly()
end
end)
​trackConnection("player_stats_heartbeat", RunService.Heartbeat, function()
if not running then
return
end
applyRigStats()
end)
​-- Player Tab
safeSection(PlayerTab, "Movement")
​safeAddElement(PlayerTab, "CreateSlider", {
name = "WalkSpeed",
description = "Sets target walking speed (16-300) for WalkSpeed and Sprint.",
range = { 16, 300 },
increment = 1,
default = 16,
flag = "BoostHub_WalkSpeed",
callback = function(v)
walkSpeedVal = tonumber(v) or walkSpeedVal
if walkSpeedOn then
local hum = getHumanoid()
if hum then
pcall(function()
hum.WalkSpeed = walkSpeedVal
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Enable WalkSpeed",
description = "Keeps chosen WalkSpeed active each Heartbeat; resets to 16 off.",
default = false,
flag = "BoostHub_EnableWalkSpeed",
callback = function(v)
walkSpeedOn = v and true or false
if not walkSpeedOn then
local hum = getHumanoid()
if hum then
pcall(function()
hum.WalkSpeed = sprintOn and sprintSpeedVal or 16
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "JumpPower",
description = "Sets target jump power (50-400) when Enable JumpPower is on.",
range = { 50, 400 },
increment = 1,
default = 50,
flag = "BoostHub_JumpPower",
callback = function(v)
jumpPowerVal = tonumber(v) or jumpPowerVal
if jumpPowerOn then
local hum = getHumanoid()
if hum then
pcall(function()
hum.UseJumpPower = true
hum.JumpPower = jumpPowerVal
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Enable JumpPower",
description = "Applies JumpPower each Heartbeat; resets to 50 when toggled off.",
default = false,
flag = "BoostHub_EnableJumpPower",
callback = function(v)
jumpPowerOn = v and true or false
if not jumpPowerOn then
local hum = getHumanoid()
if hum then
pcall(function()
hum.JumpPower = 50
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Hip Height (R15)",
description = "Adjusts your R15 character's HipHeight between 0 and 10.",
range = { 0, 10 },
increment = 0.1,
default = 2,
flag = "BoostHub_HipHeight",
callback = function(v)
hipHeightVal = tonumber(v) or hipHeightVal
local hum = getHumanoid()
if hum and hum.RigType == Enum.HumanoidRigType.R15 then
pcall(function()
hum.HipHeight = hipHeightVal
end)
end
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Sprint Speed",
description = "Sets boosted walking speed (20-250) while Sprint is active and LeftShift is held.",
range = { 20, 250 },
increment = 1,
default = 60,
flag = "BoostHub_SprintSpeed",
callback = function(v)
sprintSpeedVal = tonumber(v) or sprintSpeedVal
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Sprint (Hold LeftShift)",
description = "Raises walking speed to Sprint Speed while holding LeftShift.",
default = false,
flag = "BoostHub_Sprint",
callback = function(v)
sprintOn = v and true or false
if not sprintOn then
local hum = getHumanoid()
if hum then
pcall(function()
hum.WalkSpeed = walkSpeedOn and walkSpeedVal or 16
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Gravity",
description = "Adjusts workspace gravity from 0 to 400.",
range = { 0, 400 },
increment = 1,
default = math.floor(defaultGravity),
flag = "BoostHub_Gravity",
callback = function(v)
local n = tonumber(v)
if n then
pcall(function()
workspace.Gravity = n
end)
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Infinite Jump",
description = "Forces your Humanoid into the Jumping state on jump requests.",
default = false,
flag = "BoostHub_InfJump",
callback = function(v)
if v then
trackConnection("inf_jump", UserInputService.JumpRequest, function()
local hum = getHumanoid()
if hum then
pcall(function()
hum:ChangeState(Enum.HumanoidStateType.Jumping)
end)
end
end)
else
clearConnection("inf_jump")
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Noclip",
description = "Disables collisions on character BaseParts each Stepped frame.",
default = false,
flag = "BoostHub_Noclip",
callback = function(v)
if v then
trackConnection("noclip_loop", RunService.Stepped, function()
local char = getCharacter()
if not char then
return
end
for _, obj in ipairs(char:GetDescendants()) do
if obj:IsA("BasePart") and obj.CanCollide then
pcall(function()
obj.CanCollide = false
end)
end
end
end)
else
clearConnection("noclip_loop")
end
end,
})
​safeSection(PlayerTab, "Fly")
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Fly Speed",
description = "Controls flight velocity (10-300 studs/sec) when Fly is enabled.",
range = { 10, 300 },
increment = 1,
default = 70,
flag = "BoostHub_FlySpeed",
callback = function(v)
flySpeedVal = tonumber(v) or flySpeedVal
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Fly",
description = "Directional flight using movement keys, Space, and LeftControl.",
default = false,
flag = "BoostHub_Fly",
callback = function(v)
if v then
if not startFly() then
flyOn = false
end
else
stopFly()
end
end,
})
​safeSection(PlayerTab, "Protection")
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Anti AFK",
description = "Simulates input on LocalPlayer.Idled to prevent idle kicks.",
default = false,
flag = "BoostHub_AntiAFK",
callback = function(v)
if v and LocalPlayer then
trackConnection("anti_afk_loop", LocalPlayer.Idled, function()
pcall(function()
VirtualUser:CaptureController()
VirtualUser:ClickButton2(Vector2.new())
end)
end)
else
clearConnection("anti_afk_loop")
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Anti Fling",
description = "Disables collisions on other players and zeroes extreme root velocity spikes.",
default = false,
flag = "BoostHub_AntiFling",
callback = function(v)
if v then
trackConnection("anti_fling_loop", RunService.Stepped, function()
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer and plr.Character then
for _, obj in ipairs(plr.Character:GetDescendants()) do
if obj:IsA("BasePart") and obj.CanCollide then
pcall(function()
obj.CanCollide = false
end)
end
end
end
end
local root = getRoot()
if root and not flyOn then
pcall(function()
if root.AssemblyLinearVelocity.Magnitude > 150 or root.AssemblyAngularVelocity.Magnitude > 50 then
root.AssemblyLinearVelocity = Vector3.zero
root.AssemblyAngularVelocity = Vector3.zero
end
end)
end
end)
else
clearConnection("anti_fling_loop")
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Anti Void",
description = "Returns you to your last safe position when falling near or below void bounds.",
default = false,
flag = "BoostHub_AntiVoid",
callback = function(v)
antiVoidOn = v and true or false
if antiVoidOn then
trackConnection("anti_void_loop", RunService.Heartbeat, function()
local root = getRoot()
local hum = getHumanoid()
if not root or not hum then
return
end
pcall(function()
if hum.FloorMaterial ~= Enum.Material.Air then
lastSafeCFrame = root.CFrame
elseif root.Position.Y < workspace.FallenPartsDestroyHeight + 100 or root.Position.Y < -100 then
root.AssemblyLinearVelocity = Vector3.zero
if lastSafeCFrame then
root.CFrame = lastSafeCFrame + Vector3.new(0, 5, 0)
else
tweenToPosition(getSpawnPosition())
end
end
end)
end)
else
clearConnection("anti_void_loop")
end
end,
})
​safeSection(PlayerTab, "Character")
​safeAddElement(PlayerTab, "CreateToggle", {
name = "God Mode",
description = "Keeps your Humanoid Health topped up to MaxHealth each Heartbeat.",
default = false,
flag = "BoostHub_GodMode",
callback = function(v)
godModeOn = v and true or false
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Ghost",
description = "Makes your character semi-transparent locally.",
default = false,
flag = "BoostHub_Ghost",
callback = function(v)
ghostOn = v and true or false
applyGhostState(ghostOn)
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Anchor Character",
description = "Anchors or unanchors your character's root part.",
default = false,
flag = "BoostHub_Anchor",
callback = function(v)
anchorOn = v and true or false
applyAnchorState(anchorOn)
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Spin Speed",
description = "Rotation angle step in degrees (1-100) per Heartbeat when Spin is active.",
range = { 1, 100 },
increment = 1,
default = 12,
flag = "BoostHub_SpinSpeed",
callback = function(v)
spinSpeedVal = tonumber(v) or spinSpeedVal
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Spin",
description = "Continuously rotates your character around the vertical axis.",
default = false,
flag = "BoostHub_Spin",
callback = function(v)
spinOn = v and true or false
if spinOn then
trackConnection("spin_loop", RunService.Heartbeat, function()
local root = getRoot()
if root then
pcall(function()
root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(spinSpeedVal), 0)
end)
end
end)
else
clearConnection("spin_loop")
end
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Sit",
description = "Sets Humanoid.Sit to true on your current character.",
callback = function()
local hum = getHumanoid()
if hum then
pcall(function()
hum.Sit = true
end)
end
end,
})
​safeSection(PlayerTab, "Target & Teleport")
​local function findMatchingPlayer(queryText)
local q = tostring(queryText or ""):lower()
if q == "" then
return nil
end
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer then
if plr.Name:lower():sub(1, #q) == q or plr.DisplayName:lower():sub(1, #q) == q then
return plr
end
end
end
return nil
end
​safeAddElement(PlayerTab, "CreateInput", {
name = "Player Name",
description = "Start of a player's username or display name for teleporting or spectating.",
placeholder = "Username",
default = "",
flag = "BoostHub_TargetName",
callback = function(v)
targetNameInput = tostring(v or "")
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Teleport to Player",
description = "Places your character slightly behind the matched player.",
callback = function()
local targetPlr = findMatchingPlayer(targetNameInput)
local targetChar = targetPlr and targetPlr.Character
local targetRoot = targetChar and (targetChar:FindFirstChild("HumanoidRootPart") or targetChar.PrimaryPart)
local myRoot = getRoot()
if myRoot and targetRoot and targetRoot:IsA("BasePart") then
pcall(function()
myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3)
end)
else
notify("Teleport", "Player not found.", 3)
end
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Spectate Player",
description = "Switches camera subject to the matched player while enabled.",
default = false,
flag = "BoostHub_Spectate",
callback = function(v)
local cam = getCamera()
if not cam then
return
end
if v then
local targetPlr = findMatchingPlayer(targetNameInput)
local targetHum = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChildOfClass("Humanoid")
if targetHum then
pcall(function()
cam.CameraSubject = targetHum
end)
else
notify("Spectate", "Player not found.", 3)
end
else
local myHum = getHumanoid()
if myHum then
pcall(function()
cam.CameraSubject = myHum
end)
end
end
end,
})
​safeAddElement(PlayerTab, "CreateSlider", {
name = "Tween Speed",
description = "Movement speed (20-500 studs/sec) used by Click Teleport, Waypoints, and teleports.",
range = { 20, 500 },
increment = 10,
default = 90,
flag = "BoostHub_TweenSpeed",
callback = function(v)
tweenSpeedVal = tonumber(v) or tweenSpeedVal
end,
})
​safeAddElement(PlayerTab, "CreateToggle", {
name = "Click Teleport",
description = "Smoothly tweens your character toward where you click in the world.",
default = false,
flag = "BoostHub_ClickTP",
callback = function(v)
clickTpOn = v and true or false
if clickTpOn then
trackConnection("click_tp_input", UserInputService.InputBegan, function(input, gameProcessed)
if gameProcessed or not clickTpOn then
return
end
if input.UserInputType == Enum.UserInputType.MouseButton1 then
local hitPos = getMouseHitPosition()
if hitPos then
tweenToPosition(hitPos + Vector3.new(0, 3, 0))
end
end
end)
else
clearConnection("click_tp_input")
end
end,
})
​safeAddElement(PlayerTab, "CreateInput", {
name = "Coordinates (X, Y, Z)",
description = "Enter X, Y, Z separated by commas (for example: 0, 25, 0).",
placeholder = "0, 25, 0",
default = "",
flag = "BoostHub_Coords",
callback = function(v)
coordTextInput = tostring(v or "")
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Teleport to Coordinates",
description = "Smoothly moves your character to the entered X, Y, Z coordinates.",
callback = function()
local xStr, yStr, zStr = string.match(coordTextInput, "^%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*$")
local x, y, z = tonumber(xStr), tonumber(yStr), tonumber(zStr)
if x and y and z then
tweenToPosition(Vector3.new(x, y, z))
else
notify("Teleport", "Use format: X, Y, Z", 3)
end
end,
})
​safeAddElement(PlayerTab, "CreateInput", {
name = "Waypoint Name",
description = "Label for saving or teleporting to a waypoint.",
placeholder = "base",
default = "",
flag = "BoostHub_WaypointName",
callback = function(v)
waypointNameInput = tostring(v or "")
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Save Waypoint",
description = "Saves your current position under the entered Waypoint Name.",
callback = function()
local root = getRoot()
if not root then
return
end
local label = waypointNameInput ~= "" and waypointNameInput or ("spot_" .. tostring(#waypoints + 1))
waypoints[label] = root.Position
notify("Waypoints", "Saved " .. label, 3)
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Teleport to Waypoint",
description = "Smoothly moves to the saved waypoint matching Waypoint Name.",
callback = function()
local savedPos = waypoints[waypointNameInput]
if typeof(savedPos) == "Vector3" then
tweenToPosition(savedPos)
else
notify("Waypoints", "No saved waypoint with that name.", 3)
end
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Go to Spawn",
description = "Smoothly moves toward a SpawnLocation or world origin.",
callback = function()
tweenToPosition(getSpawnPosition())
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Teleport Up 50 Studs",
description = "Smoothly moves your character 50 studs upward.",
callback = function()
local root = getRoot()
if root then
tweenToPosition(root.Position + Vector3.new(0, 50, 0))
end
end,
})
​safeSection(PlayerTab, "Misc")
​safeAddElement(PlayerTab, "CreateButton", {
name = "Reset Character",
description = "Sets Humanoid Health to 0 so your character respawns.",
callback = function()
local hum = getHumanoid()
if hum then
pcall(function()
hum.Health = 0
end)
end
end,
})
​safeAddElement(PlayerTab, "CreateButton", {
name = "Reset Movement",
description = "Resets WalkSpeed, JumpPower, HipHeight, and Gravity to defaults.",
callback = function()
walkSpeedOn = false
jumpPowerOn = false
sprintOn = false
walkSpeedVal = 16
jumpPowerVal = 50
hipHeightVal = 2
local hum = getHumanoid()
if hum then
pcall(function()
hum.WalkSpeed = 16
hum.JumpPower = 50
if hum.RigType == Enum.HumanoidRigType.R15 then
hum.HipHeight = 2
end
end)
end
pcall(function()
workspace.Gravity = defaultGravity
end)
notify("Player", "Reset movement settings.", 3)
end,
})
​-- ESP Tab
local espFolder = Instance.new("Folder")
espFolder.Name = "BoostHubESP"
pcall(function()
if type(gethui) == "function" then
espFolder.Parent = gethui()
else
espFolder.Parent = game:GetService("CoreGui")
end
end)
​local showPlayerNames = false
local showNPCNames = false
local hideOthersOn = false
​local function createESPController(defaultColor, scanInterval, namesGetter, collector)
local entries = {}
local currentColor = defaultColor
local active = false
local lastScan = 0
​local function destroyEntry(model)
local item = entries[model]
if item then
if item.highlight then
pcall(function()
item.highlight:Destroy()
end)
end
if item.billboard then
pcall(function()
item.billboard:Destroy()
end)
end
entries[model] = nil
end
end
​local function createEntry(model, labelText)
local anchor = model:FindFirstChild("Head") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
if not anchor or not anchor:IsA("BasePart") then
return
end
​local hl = Instance.new("Highlight")
hl.Adornee = model
hl.FillColor = currentColor
hl.OutlineColor = Color3.new(1, 1, 1)
hl.FillTransparency = 0.6
hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
hl.Parent = espFolder
​local bb = Instance.new("BillboardGui")
bb.Adornee = anchor
bb.Size = UDim2.fromOffset(210, 30)
bb.StudsOffset = Vector3.new(0, 2.5, 0)
bb.AlwaysOnTop = true
bb.Enabled = namesGetter() and true or false
bb.Parent = espFolder
​local lbl = Instance.new("TextLabel")
lbl.BackgroundTransparency = 1
lbl.Size = UDim2.fromScale(1, 1)
lbl.TextColor3 = currentColor
lbl.TextStrokeTransparency = 0.3
lbl.TextSize = 14
lbl.Font = Enum.Font.GothamBold
lbl.Text = tostring(labelText or model.Name)
lbl.Parent = bb
​entries[model] = {
highlight = hl,
billboard = bb,
label = lbl,
title = tostring(labelText or model.Name),
anchor = anchor,
}
end
​local function refreshNameVisibility()
local show = namesGetter() and true or false
for _, item in pairs(entries) do
if item.billboard then
pcall(function()
item.billboard.Enabled = show
end)
end
end
end
​local function setColor(newColor)
if typeof(newColor) ~= "Color3" then
return
end
currentColor = newColor
for _, item in pairs(entries) do
pcall(function()
if item.highlight then
item.highlight.FillColor = currentColor
end
if item.label then
item.label.TextColor3 = currentColor
end
end)
end
end
​local function step(now)
if not active then
return
end
if now - lastScan >= scanInterval then
lastScan = now
local found = collector()
for model in pairs(entries) do
if not found[model] or not model.Parent then
destroyEntry(model)
end
end
for model, title in pairs(found) do
if not entries[model] then
createEntry(model, title)
end
end
end
​local root = getRoot()
local show = namesGetter() and true or false
for model, item in pairs(entries) do
if not model.Parent or not item.anchor or not item.anchor.Parent then
destroyEntry(model)
else
if item.billboard then
pcall(function()
item.billboard.Enabled = show
end)
end
if show and item.label then
pcall(function()
local hum = model:FindFirstChildOfClass("Humanoid")
local dist = root and math.floor((item.anchor.Position - root.Position).Magnitude) or 0
local hpText = hum and (" | " .. math.floor(hum.Health) .. " HP") or ""
item.label.Text = ("%s [%dm]%s"):format(item.title, dist, hpText)
end)
end
end
end
end
​local function setEnabled(enabled)
active = enabled and true or false
lastScan = 0
if not active then
for model in pairs(entries) do
destroyEntry(model)
end
end
end
​return {
step = step,
setEnabled = setEnabled,
refreshNameVisibility = refreshNameVisibility,
setColor = setColor,
}
end
​local playerESP = createESPController(Color3.fromRGB(255, 70, 70), 0.25, function()
return showPlayerNames
end, function()
local map = {}
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer and plr.Character then
map[plr.Character] = plr.DisplayName
end
end
return map
end)
​local npcESP = createESPController(Color3.fromRGB(255, 200, 60), 2, function()
return showNPCNames
end, function()
local map = {}
local myChar = getCharacter()
for _, desc in ipairs(workspace:GetDescendants()) do
if desc:IsA("Humanoid") and desc.Health > 0 then
local model = desc.Parent
if model and model:IsA("Model") and model ~= myChar and not Players:GetPlayerFromCharacter(model) then
map[model] = model.Name
end
end
end
return map
end)
​trackConnection("esp_render_loop", RunService.RenderStepped, function()
if not running then
return
end
local now = os.clock()
playerESP.step(now)
npcESP.step(now)
end)
​safeSection(ESPTab, "Players")
​safeAddElement(ESPTab, "CreateToggle", {
name = "Player ESP",
description = "Highlights other players through walls and tracks joins or respawns.",
default = false,
flag = "BoostHub_PlayerESP",
callback = function(v)
playerESP.setEnabled(v)
end,
})
​safeAddElement(ESPTab, "CreateToggle", {
name = "ESP Players Name",
description = "Shows floating name, distance, and health tags above highlighted players.",
default = false,
flag = "BoostHub_PlayerESPNames",
callback = function(v)
showPlayerNames = v and true or false
playerESP.refreshNameVisibility()
end,
})
​safeAddElement(ESPTab, "CreateColorPicker", {
name = "ESP Color",
description = "Changes the highlight and label color for Player ESP.",
default = Color3.fromRGB(255, 70, 70),
flag = "BoostHub_PlayerESPColor",
callback = function(color)
playerESP.setColor(color)
end,
})
​safeAddElement(ESPTab, "CreateToggle", {
name = "Hide Other Players",
description = "Hides other players' character parts locally while enabled.",
default = false,
flag = "BoostHub_HideOthers",
callback = function(v)
hideOthersOn = v and true or false
if hideOthersOn then
trackConnection("hide_others_loop", RunService.RenderStepped, function()
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer and plr.Character then
for _, obj in ipairs(plr.Character:GetDescendants()) do
if obj:IsA("BasePart") then
pcall(function()
obj.LocalTransparencyModifier = 1
end)
end
end
end
end
end)
else
clearConnection("hide_others_loop")
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer and plr.Character then
for _, obj in ipairs(plr.Character:GetDescendants()) do
if obj:IsA("BasePart") then
pcall(function()
obj.LocalTransparencyModifier = 0
end)
end
end
end
end
end
end,
})
​safeSection(ESPTab, "NPCs")
​safeAddElement(ESPTab, "CreateToggle", {
name = "NPC ESP",
description = "Highlights living non-player Humanoid models in the workspace.",
default = false,
flag = "BoostHub_NPCESP",
callback = function(v)
npcESP.setEnabled(v)
end,
})
​safeAddElement(ESPTab, "CreateToggle", {
name = "ESP NPC Names",
description = "Shows floating name, distance, and health tags above detected NPCs.",
default = false,
flag = "BoostHub_NPCESPNames",
callback = function(v)
showNPCNames = v and true or false
npcESP.refreshNameVisibility()
end,
})
​-- Visual Tab
local savedLighting = {
Brightness = Lighting.Brightness,
ClockTime = Lighting.ClockTime,
FogEnd = Lighting.FogEnd,
FogStart = Lighting.FogStart,
Ambient = Lighting.Ambient,
OutdoorAmbient = Lighting.OutdoorAmbient,
GlobalShadows = Lighting.GlobalShadows,
}
​local fullbrightOn = false
local noFogOn = false
local xrayOn = false
local xrayBackup = {}
local savedSky = nil
local shaderInstances = {}
local freecamOn = false
local freecamSpeedVal = 60
local freecamCF = nil
local savedCamType = nil
local savedCamSubject = nil
​local function applyLightingOverrides()
if fullbrightOn then
pcall(function()
Lighting.Brightness = 2
Lighting.ClockTime = 14
Lighting.Ambient = Color3.new(1, 1, 1)
Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
Lighting.GlobalShadows = false
end)
end
if noFogOn then
pcall(function()
Lighting.FogStart = 1e9
Lighting.FogEnd = 1e9
for _, child in ipairs(Lighting:GetChildren()) do
if child:IsA("Atmosphere") then
pcall(function()
child.Density = 0
end)
end
end
end)
end
end
​local function syncLightingLoop()
if fullbrightOn or noFogOn then
applyLightingOverrides()
trackConnection("visual_lighting_loop", RunService.RenderStepped, applyLightingOverrides)
else
clearConnection("visual_lighting_loop")
pcall(function()
for prop, val in pairs(savedLighting) do
Lighting[prop] = val
end
end)
end
end
​local function setXRay(enabled)
xrayOn = enabled and true or false
if xrayOn then
table.clear(xrayBackup)
local myChar = getCharacter()
for _, desc in ipairs(workspace:GetDescendants()) do
if desc:IsA("BasePart") and (not myChar or not desc:IsDescendantOf(myChar)) then
xrayBackup[desc] = desc.LocalTransparencyModifier
pcall(function()
desc.LocalTransparencyModifier = 0.55
end)
end
end
else
for part, orig in pairs(xrayBackup) do
if part and part.Parent then
pcall(function()
part.LocalTransparencyModifier = orig
end)
end
end
table.clear(xrayBackup)
end
end
​local function setSkyHidden(enabled)
if enabled then
local sky = Lighting:FindFirstChildOfClass("Sky")
if sky and not savedSky then
savedSky = sky
pcall(function()
sky.Parent = nil
end)
end
elseif savedSky then
pcall(function()
savedSky.Parent = Lighting
end)
savedSky = nil
end
end
​local function stopFreecam()
freecamOn = false
clearConnection("freecam_rotate")
clearConnection("freecam_step")
local cam = getCamera()
if cam then
pcall(function()
cam.CameraType = savedCamType or Enum.CameraType.Custom
if savedCamSubject and savedCamSubject.Parent then
cam.CameraSubject = savedCamSubject
else
local hum = getHumanoid()
if hum then
cam.CameraSubject = hum
end
end
end)
end
savedCamType = nil
savedCamSubject = nil
freecamCF = nil
end
​local function startFreecam()
stopFreecam()
local cam = getCamera()
if not cam then
return
end
savedCamType = cam.CameraType
savedCamSubject = cam.CameraSubject
freecamCF = cam.CFrame
freecamOn = true
​pcall(function()
cam.CameraType = Enum.CameraType.Scriptable
end)
​trackConnection("freecam_rotate", UserInputService.InputChanged, function(input)
if not freecamOn or not freecamCF then
return
end
if input.UserInputType == Enum.UserInputType.MouseMovement then
pcall(function()
freecamCF = freecamCF
* CFrame.Angles(0, -input.Delta.X * 0.0035, 0)
* CFrame.Angles(-input.Delta.Y * 0.0035, 0, 0)
end)
end
end)
​trackConnection("freecam_step", RunService.RenderStepped, function(dt)
if not freecamOn or not freecamCF then
return
end
local c = getCamera()
if not c then
return
end
local moveVec = Vector3.zero
if UserInputService:IsKeyDown(Enum.KeyCode.W) then
moveVec += freecamCF.LookVector
end
if UserInputService:IsKeyDown(Enum.KeyCode.S) then
moveVec -= freecamCF.LookVector
end
if UserInputService:IsKeyDown(Enum.KeyCode.D) then
moveVec += freecamCF.RightVector
end
if UserInputService:IsKeyDown(Enum.KeyCode.A) then
moveVec -= freecamCF.RightVector
end
if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
moveVec += Vector3.yAxis
end
if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
moveVec -= Vector3.yAxis
end
if moveVec.Magnitude > 0 then
moveVec = moveVec.Unit
end
local boost = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 2.5 or 1
freecamCF = CFrame.new(freecamCF.Position + moveVec * freecamSpeedVal * boost * dt) * (freecamCF - freecamCF.Position)
pcall(function()
c.CFrame = freecamCF
end)
end)
end
​safeSection(VisualTab, "Graphics")
​safeAddElement(VisualTab, "CreateToggle", {
name = "Anti Lag",
description = "Lowers graphics quality, disables shadows, simplifies parts, and hides effects/decals.",
default = false,
flag = "BoostHub_AntiLag",
callback = function(v)
if v then
pcall(function()
if type(settings) == "function" then
local okS, s = pcall(settings)
if okS and s and s.Rendering then
s.Rendering.QualityLevel = Enum.QualityLevel.Level01
end
end
Lighting.GlobalShadows = false
for _, obj in ipairs(workspace:GetDescendants()) do
if obj:IsA("BasePart") then
obj.Material = Enum.Material.SmoothPlastic
obj.Reflectance = 0
elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") then
obj.Enabled = false
elseif obj:IsA("Decal") or obj:IsA("Texture") then
obj.Transparency = 1
end
end
end)
notify("Visual", "Anti Lag enabled.", 3)
else
pcall(function()
if type(settings) == "function" then
local okS, s = pcall(settings)
if okS and s and s.Rendering then
s.Rendering.QualityLevel = Enum.QualityLevel.Automatic
end
end
Lighting.GlobalShadows = savedLighting.GlobalShadows
end)
notify("Visual", "Anti Lag disabled.", 3)
end
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "No Fog",
description = "Pushes fog out and sets Atmosphere density to 0 each RenderStepped frame.",
default = false,
flag = "BoostHub_NoFog",
callback = function(v)
noFogOn = v and true or false
syncLightingLoop()
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "Fullbright",
description = "Keeps lighting bright with shadows disabled while active.",
default = false,
flag = "BoostHub_Fullbright",
callback = function(v)
fullbrightOn = v and true or false
syncLightingLoop()
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "Shaders",
description = "Adds ColorCorrection, Bloom, and SunRays effects to Lighting.",
default = false,
flag = "BoostHub_Shaders",
callback = function(v)
for _, inst in ipairs(shaderInstances) do
pcall(function()
inst:Destroy()
end)
end
table.clear(shaderInstances)
​if v then
pcall(function()
local cc = Instance.new("ColorCorrectionEffect")
cc.Brightness = 0.04
cc.Contrast = 0.18
cc.Saturation = 0.25
cc.TintColor = Color3.fromRGB(255, 248, 240)
cc.Parent = Lighting
​local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.45
bloom.Size = 24
bloom.Threshold = 1.1
bloom.Parent = Lighting
​local sun = Instance.new("SunRaysEffect")
sun.Intensity = 0.15
sun.Spread = 0.6
sun.Parent = Lighting
​table.insert(shaderInstances, cc)
table.insert(shaderInstances, bloom)
table.insert(shaderInstances, sun)
end)
notify("Visual", "Shaders enabled.", 3)
else
notify("Visual", "Shaders disabled.", 3)
end
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "X-Ray World",
description = "Makes map BaseParts semi-transparent locally.",
default = false,
flag = "BoostHub_XRay",
callback = function(v)
setXRay(v)
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "Remove Skybox",
description = "Temporarily detaches the active Sky object from Lighting.",
default = false,
flag = "BoostHub_NoSky",
callback = function(v)
setSkyHidden(v)
end,
})
​safeAddElement(VisualTab, "CreateSlider", {
name = "Time of Day",
description = "Adjusts Lighting.ClockTime from 0 to 24 hours.",
range = { 0, 24 },
increment = 0.5,
default = 14,
flag = "BoostHub_TimeOfDay",
callback = function(v)
local n = tonumber(v)
if n then
pcall(function()
Lighting.ClockTime = n
end)
end
end,
})
​safeSection(VisualTab, "Camera")
​safeAddElement(VisualTab, "CreateSlider", {
name = "Field of View",
description = "Adjusts camera FieldOfView between 30 and 120.",
range = { 30, 120 },
increment = 1,
default = 70,
flag = "BoostHub_FOV",
callback = function(v)
local n = tonumber(v)
local cam = getCamera()
if n and cam then
pcall(function()
cam.FieldOfView = n
end)
end
end,
})
​safeAddElement(VisualTab, "CreateSlider", {
name = "Max Zoom Distance",
description = "Adjusts CameraMaxZoomDistance between 10 and 500.",
range = { 10, 500 },
increment = 5,
default = 128,
flag = "BoostHub_MaxZoom",
callback = function(v)
local n = tonumber(v)
if n and LocalPlayer then
pcall(function()
LocalPlayer.CameraMaxZoomDistance = n
end)
end
end,
})
​safeAddElement(VisualTab, "CreateSlider", {
name = "Freecam Speed",
description = "Movement speed (10-300 studs/sec) for Freecam (LeftShift boosts 2.5x).",
range = { 10, 300 },
increment = 5,
default = 60,
flag = "BoostHub_FreecamSpeed",
callback = function(v)
freecamSpeedVal = tonumber(v) or freecamSpeedVal
end,
})
​safeAddElement(VisualTab, "CreateToggle", {
name = "Freecam",
description = "Free-roaming camera steered with WASD, Space, LeftControl, and LeftShift.",
default = false,
flag = "BoostHub_Freecam",
callback = function(v)
if v then
startFreecam()
else
stopFreecam()
end
end,
})
​-- Bots Tab
local botFolder = Instance.new("Folder")
botFolder.Name = "BoostHubBots"
pcall(function()
botFolder.Parent = workspace
end)
​local npcMap = {}
local targetMap = {}
local selectedNPC = ""
local selectedTarget = ""
local selectedBotTask = "Follow Me"
local botSpeedVal = 24
local bots = {}
local morphClone = nil
local morphAnimConn = nil
local morphPhysicsConn = nil
local origParts = {}
local savedMorphAnimate = nil
local savedMorphDesc = nil
local controllingNPC = false
local viewingNPC = false
​local function refreshNPCList()
local names = {}
table.clear(npcMap)
local myChar = getCharacter()
for _, desc in ipairs(workspace:GetDescendants()) do
if desc:IsA("Humanoid") and desc.Health > 0 then
local model = desc.Parent
if model and model:IsA("Model") and model ~= myChar and model ~= morphClone and not model:IsDescendantOf(botFolder) and not Players:GetPlayerFromCharacter(model) then
local label = ("%s [%d]"):format(model.Name, #names + 1)
npcMap[label] = model
table.insert(names, label)
end
end
end
return names
end
​local function refreshTargetList()
local names = {}
table.clear(targetMap)
for _, plr in ipairs(Players:GetPlayers()) do
if plr.Character and plr.Character:FindFirstChildOfClass("Humanoid") then
local label = "[Player] " .. plr.Name
targetMap[label] = plr.Character
table.insert(names, label)
end
end
local myChar = getCharacter()
for _, desc in ipairs(workspace:GetDescendants()) do
if desc:IsA("Humanoid") and desc.Health > 0 then
local model = desc.Parent
if model and model:IsA("Model") and model ~= myChar and model ~= morphClone and not model:IsDescendantOf(botFolder) and not Players:GetPlayerFromCharacter(model) then
local label = ("[NPC] %s [%d]"):format(model.Name, #names + 1)
targetMap[label] = model
table.insert(names, label)
end
end
end
return names
end
​local function cloneRig(src, newName, keepAnimate)
if not src then
return nil
end
local ok, clone = pcall(function()
src.Archivable = true
local c = src:Clone()
src.Archivable = false
return c
end)
if not ok or not clone then
return nil
end
clone.Name = tostring(newName or "BotRig")
for _, desc in ipairs(clone:GetDescendants()) do
if desc:IsA("Script") or desc:IsA("LocalScript") then
if not (keepAnimate and desc.Name == "Animate") then
pcall(function()
desc:Destroy()
end)
end
elseif desc:IsA("BasePart") then
pcall(function()
desc.Anchored = false
end)
end
end
return clone
end
​local function snapshotOwnAnimations()
local myChar = getCharacter()
local myHum = getHumanoid()
if myChar and not savedMorphAnimate then
local existingAnimate = myChar:FindFirstChild("Animate")
if existingAnimate then
pcall(function()
existingAnimate.Archivable = true
savedMorphAnimate = existingAnimate:Clone()
existingAnimate.Archivable = false
end)
end
end
if myHum and not savedMorphDesc then
pcall(function()
savedMorphDesc = myHum:GetAppliedDescription()
end)
end
end
​local function restoreOwnAnimations()
local myChar = getCharacter()
local myHum = getHumanoid()
​if myChar then
local currentAnimate = myChar:FindFirstChild("Animate")
if savedMorphAnimate then
if currentAnimate then
pcall(function()
currentAnimate:Destroy()
end)
end
pcall(function()
savedMorphAnimate.Archivable = true
local restored = savedMorphAnimate:Clone()
restored.Name = "Animate"
restored.Disabled = false
restored.Parent = myChar
end)
elseif currentAnimate then
pcall(function()
currentAnimate.Disabled = false
end)
end
end
​if myHum then
pcall(function()
if savedMorphDesc then
myHum:ApplyDescription(savedMorphDesc)
end
local animator = myHum:FindFirstChildOfClass("Animator")
if animator then
for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
pcall(function()
tr:Stop(0.1)
end)
end
end
myHum.PlatformStand = false
myHum.Sit = false
myHum:ChangeState(Enum.HumanoidStateType.GettingUp)
end)
end
​if savedMorphAnimate then
pcall(function()
savedMorphAnimate:Destroy()
end)
savedMorphAnimate = nil
end
savedMorphDesc = nil
end
​local function copyAnimationsToCharacter(srcModel)
local myChar = getCharacter()
if not srcModel or not myChar then
return false
end
​snapshotOwnAnimations()
​local srcAnim = srcModel:FindFirstChild("Animate")
local myAnim = myChar:FindFirstChild("Animate")
local copiedCount = 0
​if not myAnim and srcAnim then
pcall(function()
srcAnim.Archivable = true
local clonedAnim = srcAnim:Clone()
srcAnim.Archivable = false
clonedAnim.Name = "Animate"
clonedAnim.Disabled = false
clonedAnim.Parent = myChar
myAnim = clonedAnim
copiedCount += 1
end)
end
​if srcAnim and myAnim then
for _, srcFolder in ipairs(srcAnim:GetChildren()) do
local myFolder = myAnim:FindFirstChild(srcFolder.Name)
if not myFolder and srcFolder:IsA("Folder") then
pcall(function()
srcFolder.Archivable = true
local fClone = srcFolder:Clone()
srcFolder.Archivable = false
fClone.Parent = myAnim
myFolder = fClone
copiedCount += 1
end)
end
if myFolder then
for _, srcClip in ipairs(srcFolder:GetChildren()) do
if srcClip:IsA("Animation") and srcClip.AnimationId ~= "" then
local myClip = myFolder:FindFirstChild(srcClip.Name) or myFolder:FindFirstChildOfClass("Animation")
if myClip and myClip:IsA("Animation") then
pcall(function()
myClip.AnimationId = srcClip.AnimationId
end)
copiedCount += 1
else
pcall(function()
local a = Instance.new("Animation")
a.Name = srcClip.Name
a.AnimationId = srcClip.AnimationId
a.Parent = myFolder
copiedCount += 1
end)
end
end
end
end
end
end
​local srcHum = srcModel:FindFirstChildOfClass("Humanoid")
local myHum = getHumanoid()
if srcHum and myHum then
pcall(function()
local srcDesc = srcHum:GetAppliedDescription()
local myDesc = myHum:GetAppliedDescription()
if srcDesc and myDesc then
for _, prop in ipairs({
"IdleAnimation",
"WalkAnimation",
"RunAnimation",
"JumpAnimation",
"FallAnimation",
"ClimbAnimation",
"SwimAnimation",
"MoodAnimation",
}) do
local animId = srcDesc[prop]
if type(animId) == "number" and animId > 0 then
myDesc[prop] = animId
copiedCount += 1
end
end
myHum:ApplyDescription(myDesc)
end
end)
end
​if myAnim then
pcall(function()
myAnim.Disabled = true
end)
task.wait(0.05)
pcall(function()
myAnim.Disabled = false
end)
end
​return copiedCount > 0
end
​local function setupMorphAnimationMirror(srcModel, cloneModel)
if morphAnimConn then
pcall(function()
morphAnimConn:Disconnect()
end)
morphAnimConn = nil
end
​local cloneHum = cloneModel and cloneModel:FindFirstChildOfClass("Humanoid")
if not cloneHum then
return
end
​local cloneAnimator = cloneHum:FindFirstChildOfClass("Animator")
if not cloneAnimator then
cloneAnimator = Instance.new("Animator")
cloneAnimator.Parent = cloneHum
end
​local playingMirrors = {}
​local function getSourceAnimator()
if srcModel and srcModel.Parent then
local sHum = srcModel:FindFirstChildOfClass("Humanoid")
local sAnim = sHum and sHum:FindFirstChildOfClass("Animator")
if sAnim then
return sAnim
end
end
local myHum = getHumanoid()
return myHum and myHum:FindFirstChildOfClass("Animator")
end
​morphAnimConn = RunService.Heartbeat:Connect(function()
if not morphClone or morphClone ~= cloneModel or not cloneModel.Parent then
for _, tr in pairs(playingMirrors) do
pcall(function()
tr:Stop(0)
end)
end
table.clear(playingMirrors)
if morphAnimConn then
pcall(function()
morphAnimConn:Disconnect()
end)
morphAnimConn = nil
end
return
end
​local activeAnimator = getSourceAnimator()
if not activeAnimator then
return
end
​local okTracks, tracks = pcall(function()
return activeAnimator:GetPlayingAnimationTracks()
end)
if not okTracks or type(tracks) ~= "table" then
return
end
​local seen = {}
for _, srcTrack in ipairs(tracks) do
local animObj = srcTrack.Animation
local animId = animObj and animObj.AnimationId
if animId and animId ~= "" then
seen[animId] = true
local mirrorTrack = playingMirrors[animId]
if not mirrorTrack then
local okLoad, loaded = pcall(function()
local a = Instance.new("Animation")
a.AnimationId = animId
return cloneAnimator:LoadAnimation(a)
end)
if okLoad and loaded then
mirrorTrack = loaded
playingMirrors[animId] = mirrorTrack
pcall(function()
mirrorTrack.Looped = srcTrack.Looped
mirrorTrack.Priority = srcTrack.Priority
mirrorTrack:Play(0.1, srcTrack.WeightCurrent, srcTrack.Speed)
end)
end
else
pcall(function()
if not mirrorTrack.IsPlaying then
mirrorTrack:Play(0.1, srcTrack.WeightCurrent, srcTrack.Speed)
end
mirrorTrack:AdjustSpeed(srcTrack.Speed)
mirrorTrack:AdjustWeight(srcTrack.WeightCurrent)
end)
end
end
end
​for animId, mirrorTrack in pairs(playingMirrors) do
if not seen[animId] then
pcall(function()
mirrorTrack:Stop(0.12)
end)
playingMirrors[animId] = nil
end
end
end)
end
​local function setSelfVisible(visible)
local char = getCharacter()
if not char then
return
end
if not visible then
table.clear(origParts)
for _, desc in ipairs(char:GetDescendants()) do
pcall(function()
if desc:IsA("BasePart") then
origParts[desc] = { desc.Transparency, desc.CanCollide }
desc.Transparency = 1
desc.CanCollide = false
elseif desc:IsA("Decal") or desc:IsA("Texture") then
origParts[desc] = { desc.Transparency }
desc.Transparency = 1
elseif desc:IsA("BillboardGui") or desc:IsA("SurfaceGui") then
origParts[desc] = { desc.Enabled }
desc.Enabled = false
end
end)
end
else
for obj, data in pairs(origParts) do
if obj and obj.Parent then
pcall(function()
if obj:IsA("BasePart") then
obj.Transparency = data[1]
obj.CanCollide = data[2]
elseif obj:IsA("Decal") or obj:IsA("Texture") then
obj.Transparency = data[1]
elseif obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
obj.Enabled = data[1]
end
end)
end
end
table.clear(origParts)
end
end
​local function unmorph()
clearConnection("morph_loop")
clearConnection("morph_physics_loop")
if morphAnimConn then
pcall(function()
morphAnimConn:Disconnect()
end)
morphAnimConn = nil
end
if morphPhysicsConn then
pcall(function()
morphPhysicsConn:Disconnect()
end)
morphPhysicsConn = nil
end
if morphClone then
pcall(function()
morphClone:Destroy()
end)
morphClone = nil
end
setSelfVisible(true)
restoreOwnAnimations()
local hum = getHumanoid()
local cam = getCamera()
if hum and cam then
pcall(function()
cam.CameraSubject = hum
end)
end
end
​local function stopControlNPC()
controllingNPC = false
clearConnection("control_npc_loop")
clearConnection("control_npc_jump")
if not viewingNPC then
local hum = getHumanoid()
local cam = getCamera()
if hum and cam then
pcall(function()
cam.CameraSubject = hum
end)
end
end
end
​local function getMoveDirectionFromInput()
local cam = getCamera()
local myHum = getHumanoid()
local moveVec = Vector3.zero
​if cam then
local look = cam.CFrame.LookVector
local right = cam.CFrame.RightVector
local flatLook = Vector3.new(look.X, 0, look.Z)
local flatRight = Vector3.new(right.X, 0, right.Z)
if flatLook.Magnitude > 0 then
flatLook = flatLook.Unit
end
if flatRight.Magnitude > 0 then
flatRight = flatRight.Unit
end
​if UserInputService:IsKeyDown(Enum.KeyCode.W) then
moveVec += flatLook
end
if UserInputService:IsKeyDown(Enum.KeyCode.S) then
moveVec -= flatLook
end
if UserInputService:IsKeyDown(Enum.KeyCode.D) then
moveVec += flatRight
end
if UserInputService:IsKeyDown(Enum.KeyCode.A) then
moveVec -= flatRight
end
end
​if moveVec.Magnitude == 0 and myHum and myHum.MoveDirection.Magnitude > 0.05 then
moveVec = myHum.MoveDirection
end
​if moveVec.Magnitude > 1 then
moveVec = moveVec.Unit
end
return moveVec
end
​local function updateDropdownSafe(dropdown, list, chosen)
if not dropdown or type(dropdown) ~= "table" then
return
end
pcall(function()
if type(dropdown.SetOptions) == "function" then
dropdown:SetOptions(list)
elseif type(dropdown.Refresh) == "function" then
dropdown:Refresh(list)
end
end)
pcall(function()
if type(dropdown.Set) == "function" then
dropdown:Set(chosen)
elseif type(dropdown.Select) == "function" then
dropdown:Select(chosen)
end
end)
end
​safeSection(BotsTab, "Control & View")
​local npcDropdown = safeAddElement(BotsTab, "CreateDropdown", {
name = "Select NPC",
description = "Selects an NPC or spawned bot (auto-refreshed every 10 seconds).",
options = { "None" },
default = "None",
multiSelect = false,
flag = "BoostHub_SelectNPC",
callback = function(v)
selectedNPC = type(v) == "table" and tostring(v[1] or "") or tostring(v or "")
end,
})
​safeAddElement(BotsTab, "CreateToggle", {
name = "Control NPC",
description = "Steers the selected NPC or bot with WASD/thumbstick and Space to jump.",
default = false,
flag = "BoostHub_ControlNPC",
callback = function(v)
if not v then
stopControlNPC()
return
end
local model = npcMap[selectedNPC]
if not model or not model.Parent then
refreshNPCList()
model = npcMap[selectedNPC]
end
local hum = model and model:FindFirstChildOfClass("Humanoid")
local root = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart"))
local cam = getCamera()
if not model or not hum or not root or not root:IsA("BasePart") then
notify("Control NPC", "Select a valid NPC or bot first.", 3)
return
end
​for _, desc in ipairs(model:GetDescendants()) do
if desc:IsA("BasePart") then
pcall(function()
desc.Anchored = false
end)
end
end
pcall(function()
hum.PlatformStand = false
hum.Sit = false
hum.AutoRotate = true
end)
​controllingNPC = true
if cam then
pcall(function()
cam.CameraSubject = hum
end)
end
​trackConnection("control_npc_jump", UserInputService.JumpRequest, function()
if controllingNPC and hum and hum.Parent and hum.Health > 0 then
pcall(function()
hum.Jump = true
hum:ChangeState(Enum.HumanoidStateType.Jumping)
end)
end
end)
​trackConnection("control_npc_loop", RunService.RenderStepped, function()
if not controllingNPC or not model.Parent or not hum.Parent or hum.Health <= 0 or not root.Parent then
stopControlNPC()
return
end
​local dir = getMoveDirectionFromInput()
pcall(function()
hum.WalkSpeed = math.max(botSpeedVal, 16)
hum:Move(dir, false)
end)
​if dir.Magnitude > 0.05 then
pcall(function()
hum:MoveTo(root.Position + dir * 8)
local flat = Vector3.new(dir.X, 0, dir.Z)
if flat.Magnitude > 0.01 then
root.CFrame = root.CFrame:Lerp(CFrame.lookAt(root.Position, root.Position + flat), 0.25)
end
end)
else
pcall(function()
hum:MoveTo(root.Position)
end)
end
​if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
pcall(function()
hum.Jump = true
end)
end
end)
end,
})
​safeAddElement(BotsTab, "CreateToggle", {
name = "View NPC",
description = "Switches your camera subject to the selected NPC's Humanoid.",
default = false,
flag = "BoostHub_ViewNPC",
callback = function(v)
viewingNPC = v and true or false
local cam = getCamera()
if not cam then
return
end
if viewingNPC then
local model = npcMap[selectedNPC]
local hum = model and model:FindFirstChildOfClass("Humanoid")
if hum then
pcall(function()
cam.CameraSubject = hum
end)
else
viewingNPC = false
notify("View NPC", "NPC not found.", 3)
end
elseif not controllingNPC then
local hum = getHumanoid()
if hum then
pcall(function()
cam.CameraSubject = hum
end)
end
end
end,
})
​safeSection(BotsTab, "Spawn & Become")
​local targetDropdown = safeAddElement(BotsTab, "CreateDropdown", {
name = "Select Player or NPC",
description = "Selects a source rig for Spawn As NPC or Become NPC.",
options = { "None" },
default = "None",
multiSelect = false,
flag = "BoostHub_SelectTarget",
callback = function(v)
selectedTarget = type(v) == "table" and tostring(v[1] or "") or tostring(v or "")
end,
})
​safeAddElement(BotsTab, "CreateButton", {
name = "Spawn As NPC",
description = "Clones the selected player or NPC into BoostHubBots near you.",
callback = function()
local src = targetMap[selectedTarget]
if not src then
notify("Spawn As NPC", "Select a player or NPC first.", 3)
return
end
local clone = cloneRig(src, src.Name .. "_Bot", false)
if not clone then
notify("Spawn As NPC", "Failed to spawn bot.", 3)
return
end
pcall(function()
clone.Parent = botFolder
end)
local hum = clone:FindFirstChildOfClass("Humanoid")
local root = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
local myRoot = getRoot()
if hum then
pcall(function()
hum.WalkSpeed = botSpeedVal
end)
end
local cf = myRoot and (myRoot.CFrame * CFrame.new(math.random(-5, 5), 0, -5)) or CFrame.new(0, 5, 0)
pcall(function()
if root and root:IsA("BasePart") then
root.CFrame = cf
else
clone:PivotTo(cf)
end
end)
table.insert(bots, {
model = clone,
hum = hum,
root = root,
task = "Idle",
angle = #bots + 1,
dest = cf.Position + Vector3.new(math.random(-30, 30), 0, math.random(-30, 30)),
})
notify("Spawn As NPC", "Spawned " .. clone.Name, 3)
end,
})
​safeAddElement(BotsTab, "CreateDropdown", {
name = "Bot Tasks",
description = "Chooses Follow Me, Orbit Others, or Just Travel for spawned bots.",
options = { "Follow Me", "Orbit Others", "Just Travel" },
default = "Follow Me",
multiSelect = false,
flag = "BoostHub_BotTasks",
callback = function(v)
selectedBotTask = type(v) == "table" and tostring(v[1] or "Follow Me") or tostring(v or "Follow Me")
end,
})
​safeAddElement(BotsTab, "CreateButton", {
name = "Run Bot Task",
description = "Applies the chosen task and Bot Speed to active spawned bots.",
callback = function()
local count = 0
for i = #bots, 1, -1 do
local b = bots[i]
if b.model and b.model.Parent then
b.task = selectedBotTask
if b.hum then
pcall(function()
b.hum.WalkSpeed = botSpeedVal
end)
end
if selectedBotTask == "Just Travel" and b.root and b.root:IsA("BasePart") then
b.dest = b.root.Position + Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
end
count += 1
else
table.remove(bots, i)
end
end
notify("Bot Tasks", ("Updated %d bot(s) to %s."):format(count, selectedBotTask), 3)
end,
})
​safeAddElement(BotsTab, "CreateToggle", {
name = "Become NPC",
description = "Morphs into a mirrored clone of the selected player or NPC.",
default = false,
flag = "BoostHub_BecomeNPC",
callback = function(v)
if not v then
unmorph()
return
end
local src = targetMap[selectedTarget]
local myRoot = getRoot()
if not src or not myRoot then
notify("Become NPC", "Select a player or NPC first.", 3)
return
end
unmorph()
copyAnimationsToCharacter(src)
​local plrName = LocalPlayer and LocalPlayer.Name or "Player"
local clone = cloneRig(src, plrName .. "_Morph", false)
if not clone then
notify("Become NPC", "Failed to morph.", 3)
return
end
local fHum = clone:FindFirstChildOfClass("Humanoid")
local fRoot = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
for _, desc in ipairs(clone:GetDescendants()) do
if desc:IsA("BasePart") then
pcall(function()
desc.CanCollide = false
desc.Massless = true
desc.Anchored = (desc == fRoot)
end)
end
end
if fHum then
pcall(function()
fHum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
fHum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
fHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
fHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
fHum.EvaluateStateMachine = false
end)
end
pcall(function()
clone.Parent = botFolder
end)
morphClone = clone
setSelfVisible(false)
setupMorphAnimationMirror(src, clone)
​local function syncMorphTransform()
local r = getRoot()
if not r or not r.Parent or not clone.Parent then
unmorph()
return
end
pcall(function()
if r.AssemblyLinearVelocity.Magnitude > 140 or r.AssemblyAngularVelocity.Magnitude > 50 then
r.AssemblyLinearVelocity = Vector3.zero
r.AssemblyAngularVelocity = Vector3.zero
end
if fRoot and fRoot:IsA("BasePart") then
fRoot.Anchored = true
fRoot.AssemblyLinearVelocity = Vector3.zero
fRoot.AssemblyAngularVelocity = Vector3.zero
fRoot.CFrame = r.CFrame
end
end)
end
​syncMorphTransform()
morphPhysicsConn = RunService.Stepped:Connect(syncMorphTransform)
trackConnection("morph_loop", RunService.RenderStepped, function()
syncMorphTransform()
if fHum then
local h = getHumanoid()
if h then
pcall(function()
fHum.WalkSpeed = h.WalkSpeed
end)
end
end
end)
end,
})
​safeAddElement(BotsTab, "CreateButton", {
name = "Copy Target Animations Only",
description = "Copies movement animations from the selected player or NPC onto your character.",
callback = function()
local src = targetMap[selectedTarget]
if not src then
notify("Copy Animations", "Select a player or NPC first.", 3)
return
end
if copyAnimationsToCharacter(src) then
notify("Copy Animations", "Copied animations from " .. src.Name .. "!", 3)
else
notify("Copy Animations", "No custom animations found on " .. src.Name .. ".", 3)
end
end,
})
​safeAddElement(BotsTab, "CreateSlider", {
name = "Bot Speed",
description = "Movement speed (8-200) for spawned bots and NPC control.",
range = { 8, 200 },
increment = 1,
default = 24,
flag = "BoostHub_BotSpeed",
callback = function(v)
botSpeedVal = tonumber(v) or botSpeedVal
end,
})
​trackConnection("bots_loop", RunService.Heartbeat, function(dt)
if not running then
return
end
local myRoot = getRoot()
for i = #bots, 1, -1 do
local b = bots[i]
if not b.model or not b.model.Parent or not b.hum or not b.root or not b.root:IsA("BasePart") or b.hum.Health <= 0 then
table.remove(bots, i)
else
local isBeingControlled = controllingNPC and npcMap[selectedNPC] == b.model
if not isBeingControlled then
pcall(function()
b.hum.WalkSpeed = botSpeedVal
end)
if b.task == "Follow Me" and myRoot then
local off = Vector3.new(math.cos(b.angle) * 5, 0, math.sin(b.angle) * 5)
pcall(function()
b.hum:MoveTo(myRoot.Position + off)
end)
elseif b.task == "Orbit Others" then
local center = nil
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LocalPlayer and plr.Character then
local pRoot = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character.PrimaryPart
if pRoot and pRoot:IsA("BasePart") then
center = pRoot.Position
break
end
end
end
if not center and myRoot then
center = myRoot.Position
end
if center then
b.angle += dt * 1.5
local pos = center + Vector3.new(math.cos(b.angle) * 8, 0, math.sin(b.angle) * 8)
pcall(function()
b.hum:MoveTo(pos)
end)
end
elseif b.task == "Just Travel" then
if (b.root.Position - b.dest).Magnitude < 6 then
b.dest = b.root.Position + Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
end
pcall(function()
b.hum:MoveTo(b.dest)
end)
end
end
end
end
end)
​task.spawn(function()
while running and Window do
local npcs = refreshNPCList()
if #npcs == 0 then
npcs = { "None" }
end
if not table.find(npcs, selectedNPC) then
selectedNPC = npcs[1]
end
updateDropdownSafe(npcDropdown, npcs, selectedNPC)
​local targets = refreshTargetList()
if #targets == 0 then
targets = { "None" }
end
if not table.find(targets, selectedTarget) then
selectedTarget = targets[1]
end
updateDropdownSafe(targetDropdown, targets, selectedTarget)
​task.wait(10)
end
end)
​-- Fun Tab
local rainbowOn = false
local footParticles = {}
local selectedParticlePreset = "None"
local trailEnabled = false
local trailInstances = {}
local auraEnabled = false
local auraColorVal = Color3.fromHex("#FACC15")
local auraLight = nil
local activeSound = nil
local musicVolumeVal = 0.5
local soundIdInput = ""
​local particlePresets = {
Fire = { Texture = "rbxassetid://258128096", Color = Color3.fromRGB(255, 120, 20), Size = 2.2, Rate = 45 },
Sparkles = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 255, 255), Size = 0.6, Rate = 60 },
Smoke = { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(180, 180, 180), Size = 3, Rate = 25 },
Hearts = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 90, 160), Size = 1.2, Rate = 25 },
}
​local function clearFootParticles()
clearConnection("foot_particles_loop")
for _, em in ipairs(footParticles) do
pcall(function()
em:Destroy()
end)
end
table.clear(footParticles)
end
​local function applyFootParticles(presetName)
clearFootParticles()
if not presetName or presetName == "None" then
return
end
local cfg = particlePresets[presetName]
local char = getCharacter()
if not cfg or not char then
return
end
​local hum = char:FindFirstChildOfClass("Humanoid")
local feet = {}
if hum and hum.RigType == Enum.HumanoidRigType.R6 then
feet = { char:FindFirstChild("Left Leg"), char:FindFirstChild("Right Leg") }
else
feet = { char:FindFirstChild("LeftFoot"), char:FindFirstChild("RightFoot") }
end
​for _, foot in ipairs(feet) do
if foot and foot:IsA("BasePart") then
pcall(function()
local pe = Instance.new("ParticleEmitter")
pe.Name = "BoostHubFootParticle"
pe.Texture = cfg.Texture
pe.Color = ColorSequence.new(cfg.Color)
pe.Size = NumberSequence.new(cfg.Size)
pe.Lifetime = NumberRange.new(0.4, 0.9)
pe.Rate = cfg.Rate
pe.Speed = NumberRange.new(1, 3)
pe.SpreadAngle = Vector2.new(180, 180)
pe.Parent = foot
table.insert(footParticles, pe)
end)
end
end
​trackConnection("foot_particles_loop", LocalPlayer and LocalPlayer.CharacterAdded, function()
task.wait(0.6)
if selectedParticlePreset ~= "None" then
applyFootParticles(selectedParticlePreset)
end
end)
end
​local function clearTrail()
for _, inst in ipairs(trailInstances) do
pcall(function()
inst:Destroy()
end)
end
table.clear(trailInstances)
end
​local function setMotionTrail(enabled)
trailEnabled = enabled and true or false
clearTrail()
if not trailEnabled then
return
end
local root = getRoot()
if not root then
return
end
pcall(function()
local a0 = Instance.new("Attachment")
a0.Name = "BoostHubTrailA0"
a0.Position = Vector3.new(1.1, 0, 0)
a0.Parent = root
​local a1 = Instance.new("Attachment")
a1.Name = "BoostHubTrailA1"
a1.Position = Vector3.new(-1.1, 0, 0)
a1.Parent = root
​local tr = Instance.new("Trail")
tr.Name = "BoostHubTrail"
tr.Attachment0 = a0
tr.Attachment1 = a1
tr.Lifetime = 0.45
tr.MinLength = 0
tr.WidthScale = NumberSequence.new({
NumberSequenceKeypoint.new(0, 1),
NumberSequenceKeypoint.new(1, 0),
})
tr.Color = ColorSequence.new(auraColorVal)
tr.Parent = root
​table.insert(trailInstances, tr)
table.insert(trailInstances, a0)
table.insert(trailInstances, a1)
end)
end
​local function clearAura()
if auraLight then
pcall(function()
auraLight:Destroy()
end)
auraLight = nil
end
end
​local function setNeonAura(enabled)
auraEnabled = enabled and true or false
clearAura()
if not auraEnabled then
return
end
local root = getRoot()
if not root then
return
end
pcall(function()
local light = Instance.new("PointLight")
light.Name = "BoostHubAura"
light.Color = auraColorVal
light.Range = 14
light.Brightness = 2
light.Shadows = true
light.Parent = root
auraLight = light
end)
end
​local function stopAudio()
if activeSound then
pcall(function()
activeSound:Stop()
activeSound:Destroy()
end)
activeSound = nil
end
end
​local function playAudioId(rawId)
local digits = string.match(tostring(rawId or ""), "%d+")
if not digits then
notify("Music", "Enter a numeric Sound ID.", 3)
return
end
stopAudio()
pcall(function()
local snd = Instance.new("Sound")
snd.Name = "BoostHubMusic"
snd.SoundId = "rbxassetid://" .. digits
snd.Volume = musicVolumeVal
snd.Looped = true
snd.Parent = SoundService
snd:Play()
activeSound = snd
end)
notify("Music", "Playing audio ID " .. digits, 3)
end
​local function triggerEmote(emoteName)
local char = getCharacter()
local animate = char and char:FindFirstChild("Animate")
local playEmote = animate and animate:FindFirstChild("PlayEmote")
if playEmote and type(playEmote.Invoke) == "function" then
local ok = pcall(function()
playEmote:Invoke(emoteName)
end)
if ok then
return
end
end
notify("Emotes", "Emote trigger unavailable on this rig.", 3)
end
​safeSection(FunTab, "Cosmetics")
​safeAddElement(FunTab, "CreateToggle", {
name = "Rainbow Character",
description = "Cycles your character's BodyColors through rainbow hues.",
default = false,
flag = "BoostHub_RainbowChar",
callback = function(v)
rainbowOn = v and true or false
if rainbowOn then
trackConnection("rainbow_char_loop", RunService.RenderStepped, function()
local char = getCharacter()
if not char then
return
end
local bodyColors = char:FindFirstChild("Body Colors") or char:FindFirstChildOfClass("BodyColors")
if not bodyColors then
return
end
local col = Color3.fromHSV((os.clock() * 0.35) % 1, 0.85, 1)
for _, prop in ipairs({
"HeadColor3",
"TorsoColor3",
"LeftArmColor3",
"RightArmColor3",
"LeftLegColor3",
"RightLegColor3",
}) do
pcall(function()
bodyColors[prop] = col
end)
end
end)
else
clearConnection("rainbow_char_loop")
end
end,
})
​safeAddElement(FunTab, "CreateDropdown", {
name = "Foot Particles",
description = "Attaches particle emitters to your feet and re-applies on respawn.",
options = { "None", "Fire", "Sparkles", "Smoke", "Hearts" },
default = "None",
multiSelect = false,
flag = "BoostHub_FootParticles",
callback = function(v)
local choice = type(v) == "table" and tostring(v[1] or "None") or tostring(v or "None")
selectedParticlePreset = choice
applyFootParticles(choice)
end,
})
​safeAddElement(FunTab, "CreateToggle", {
name = "Motion Trail",
description = "Attaches a ribbon Trail behind your character.",
default = false,
flag = "BoostHub_MotionTrail",
callback = function(v)
setMotionTrail(v)
end,
})
​safeAddElement(FunTab, "CreateToggle", {
name = "Neon Aura",
description = "Adds a colored PointLight aura around your character.",
default = false,
flag = "BoostHub_NeonAura",
callback = function(v)
setNeonAura(v)
end,
})
​safeAddElement(FunTab, "CreateColorPicker", {
name = "Aura Color",
description = "Sets color for Neon Aura and Motion Trail.",
default = Color3.fromHex("#FACC15"),
flag = "BoostHub_AuraColor",
callback = function(color)
if typeof(color) == "Color3" then
auraColorVal = color
if auraLight then
pcall(function()
auraLight.Color = auraColorVal
end)
end
for _, inst in ipairs(trailInstances) do
if inst:IsA("Trail") then
pcall(function()
inst.Color = ColorSequence.new(auraColorVal)
end)
end
end
end
end,
})
​safeAddElement(FunTab, "CreateButton", {
name = "Explosion Effect",
description = "Spawns a non-destructive visual Explosion at your position.",
callback = function()
local root = getRoot()
if not root then
return
end
pcall(function()
local exp = Instance.new("Explosion")
exp.Position = root.Position
exp.BlastRadius = 10
exp.BlastPressure = 0
exp.DestroyJointRadiusPercent = 0
exp.Visible = true
exp.Parent = workspace
end)
end,
})
​safeSection(FunTab, "Emotes")
​for _, emName in ipairs({ "dance", "wave", "point", "laugh" }) do
local displayTitle = emName:sub(1, 1):upper() .. emName:sub(2)
safeAddElement(FunTab, "CreateButton", {
name = displayTitle,
description = "Triggers the " .. displayTitle .. " emote if supported by your rig.",
callback = function()
triggerEmote(emName)
end,
})
end
​safeSection(FunTab, "Music")
​safeAddElement(FunTab, "CreateInput", {
name = "Sound ID",
description = "Enter a numeric Roblox audio ID (for example: 1837879082).",
placeholder = "1837879082",
default = "",
flag = "BoostHub_SoundID",
callback = function(v)
soundIdInput = tostring(v or "")
end,
})
​safeAddElement(FunTab, "CreateButton", {
name = "Play Audio",
description = "Plays the entered Sound ID in a loop at Music Volume.",
callback = function()
playAudioId(soundIdInput)
end,
})
​safeAddElement(FunTab, "CreateButton", {
name = "Stop Audio",
description = "Stops and removes the active audio track.",
callback = function()
stopAudio()
notify("Music", "Stopped audio.", 3)
end,
})
​safeAddElement(FunTab, "CreateSlider", {
name = "Music Volume",
description = "Adjusts audio volume from 0 to 1.",
range = { 0, 1 },
increment = 0.05,
default = 0.5,
flag = "BoostHub_MusicVolume",
callback = function(v)
local n = tonumber(v)
if n then
musicVolumeVal = n
if activeSound then
pcall(function()
activeSound.Volume = musicVolumeVal
end)
end
end
end,
})
​-- Animation Tab
local animationPacks = {
{ Name = "Zombie", Idle = 10921344533, Walk = 10921355261, Run = 616163682, Jump = 10921351278, Fall = 10921350320, Climb = 10921343576, Swim = 10921352344 },
{ Name = "Toy", Idle = 10921301576, Walk = 10921312010, Run = 10921306285, Jump = 10921308158, Fall = 10921307241, Climb = 10921300839, Swim = 10921309319 },
{ Name = "Robot", Idle = 10921248039, Walk = 10921255446, Run = 10921250460, Jump = 10921252123, Fall = 10921251156, Climb = 10921247141, Swim = 10921253142 },
{ Name = "Ninja", Idle = 10921155160, Walk = 10921162768, Run = 10921157929, Jump = 10921160088, Fall = 10921159222, Climb = 10921154678, Swim = 10921161002 },
{ Name = "Mage", Idle = 10921144709, Walk = 10921152678, Run = 10921148209, Jump = 10921149743, Fall = 10921148939, Climb = 10921143404, Swim = 10921150788 },
{ Name = "Knight", Idle = 10921117521, Walk = 10921127095, Run = 10921121197, Jump = 10921123517, Fall = 10921122579, Climb = 10921116196, Swim = 10921125160 },
{ Name = "Pirate", Idle = 750781874, Walk = 750785693, Run = 750783738, Jump = 750782230, Fall = 750780242, Climb = 750779899, Swim = 750784579 },
{ Name = "Cartoony", Idle = 10921071918, Walk = 10921082452, Run = 10921076136, Jump = 10921078135, Fall = 10921077030, Climb = 10921070953, Swim = 10921079380 },
{ Name = "Bubbly", Idle = 10921054344, Walk = 10980888364, Run = 10921057244, Jump = 10921062673, Fall = 10921061530, Climb = 10921053544, Swim = 10921063569 },
{ Name = "Werewolf", Idle = 10921330408, Walk = 10921342074, Run = 10921336997, Jump = 1083218792, Fall = 10921337907, Climb = 10921329322, Swim = 10921340419 },
{ Name = "Vampire", Idle = 10921315373, Walk = 10921326949, Run = 10921320299, Jump = 10921322186, Fall = 10921321317, Climb = 10921314188, Swim = 10921324408 },
{ Name = "Astronaut", Idle = 10921034824, Walk = 10921046031, Run = 10921039308, Jump = 10921042494, Fall = 10921040576, Climb = 10921032124, Swim = 10921044000 },
{ Name = "Elder", Idle = 10921101664, Walk = 10921111375, Run = 10921104374, Jump = 10921107367, Fall = 10921105765, Climb = 10921100400, Swim = 10921108971 },
{ Name = "Rthro", Idle = 10921258489, Walk = 10921269718, Run = 10921261968, Jump = 10921263860, Fall = 10921262864, Climb = 10921257536, Swim = 10921264784 },
}
​local packSlots = {
{ Folder = "idle", Key = "Idle" },
{ Folder = "walk", Key = "Walk" },
{ Folder = "run", Key = "Run" },
{ Folder = "jump", Key = "Jump" },
{ Folder = "fall", Key = "Fall" },
{ Folder = "climb", Key = "Climb" },
{ Folder = "swim", Key = "Swim" },
{ Folder = "swimidle", Key = "Swim" },
}
​local activePack = nil
local originalAnimIds = {}
local animSpeedVal = 1
​local function getAnimateScript()
local char = getCharacter()
if not char then
return nil
end
return char:FindFirstChild("Animate")
end
​local function captureOriginalAnimations()
table.clear(originalAnimIds)
local anim = getAnimateScript()
if not anim then
return
end
for _, desc in ipairs(anim:GetDescendants()) do
if desc:IsA("Animation") then
local key = (desc.Parent and desc.Parent.Name or "Root") .. "/" .. desc.Name
originalAnimIds[key] = desc.AnimationId
end
end
end
​local function restartAnimateScript()
local anim = getAnimateScript()
if not anim then
return
end
pcall(function()
anim.Disabled = true
end)
task.wait(0.05)
pcall(function()
anim.Disabled = false
end)
end
​local function applyPackToCharacter(pack)
local anim = getAnimateScript()
if not anim or not pack then
return false
end
if next(originalAnimIds) == nil then
captureOriginalAnimations()
end
local count = 0
for _, slot in ipairs(packSlots) do
local clipId = pack[slot.Key]
local folder = clipId and anim:FindFirstChild(slot.Folder)
if folder then
for _, child in ipairs(folder:GetChildren()) do
if child:IsA("Animation") then
pcall(function()
child.AnimationId = "rbxassetid://" .. tostring(clipId)
end)
count += 1
end
end
end
end
if count > 0 then
restartAnimateScript()
return true
end
return false
end
​local function restoreOriginalAnimations(silent)
activePack = nil
local anim = getAnimateScript()
if anim then
for _, desc in ipairs(anim:GetDescendants()) do
if desc:IsA("Animation") then
local key = (desc.Parent and desc.Parent.Name or "Root") .. "/" .. desc.Name
local orig = originalAnimIds[key]
if orig and desc.AnimationId ~= orig then
pcall(function()
desc.AnimationId = orig
end)
end
end
end
restartAnimateScript()
end
if not silent then
notify("Animation", "Restored original animations.", 3)
end
end
​trackConnection("character_added_anim", LocalPlayer and LocalPlayer.CharacterAdded, function()
task.wait(1)
captureOriginalAnimations()
if activePack then
applyPackToCharacter(activePack)
end
end)
​safeSection(AnimationTab, "Controls")
​safeAddElement(AnimationTab, "CreateButton", {
name = "Reset to Original Animation",
description = "Restores original animation IDs and restarts Animate.",
callback = function()
restoreOriginalAnimations(false)
end,
})
​safeAddElement(AnimationTab, "CreateSlider", {
name = "Animation Speed",
description = "Adjusts speed (0.25-3) on currently playing animation tracks.",
range = { 0.25, 3 },
increment = 0.05,
default = 1,
flag = "BoostHub_AnimSpeed",
callback = function(v)
local n = tonumber(v)
if not n then
return
end
animSpeedVal = n
local hum = getHumanoid()
if not hum then
return
end
local ok, tracks = pcall(function()
return hum:GetPlayingAnimationTracks()
end)
if ok and type(tracks) == "table" then
for _, track in ipairs(tracks) do
pcall(function()
track:AdjustSpeed(animSpeedVal)
end)
end
end
end,
})
​safeSection(AnimationTab, "Animation Packs")
​for _, pack in ipairs(animationPacks) do
safeAddElement(AnimationTab, "CreateButton", {
name = pack.Name,
description = "Swaps movement animations to the " .. pack.Name .. " pack.",
callback = function()
if applyPackToCharacter(pack) then
activePack = pack
notify("Animation", "Applied " .. pack.Name .. " pack.", 3)
else
notify("Animation", "Could not apply " .. pack.Name .. " pack.", 3)
end
end,
})
end
​-- Settings Tab
safeSection(SettingsTab, "Discord")
​safeAddElement(SettingsTab, "CreateButton", {
name = "Join Discord Server",
description = "Sends a Discord RPC invite request if supported and copies the invite link.",
callback = function()
local inviteLink = "https://discord.gg/fdNcwysDg"
local req = (syn and syn.request) or (http and http.request) or http_request or request
if type(req) == "function" then
pcall(function()
req({
Url = "http://127.0.0.1:6463/rpc?v=1",
Method = "POST",
Headers = {
["Content-Type"] = "application/json",
["Origin"] = "https://discord.com",
},
Body = HttpService:JSONEncode({
cmd = "INVITE_BROWSER",
args = { code = "fdNcwysDg" },
nonce = HttpService:GenerateGUID(false),
}),
})
end)
end
if type(setclipboard) == "function" then
pcall(function()
setclipboard(inviteLink)
end)
end
notify("Discord", "Invite sent & copied: " .. inviteLink, 4)
end,
})
​safeSection(SettingsTab, "Interface")
​safeAddElement(SettingsTab, "CreateKeybind", {
name = "Toggle Key",
description = "Sets the keybind used to toggle the Boost Hub window.",
value = Enum.KeyCode.RightShift,
flag = "BoostHub_ToggleKey",
callback = function(keyVal)
local enumKey = typeof(keyVal) == "EnumItem" and keyVal or Enum.KeyCode[tostring(keyVal or "")]
if enumKey and Window then
pcall(function()
if type(Window.SetToggleKey) == "function" then
Window:SetToggleKey(enumKey)
else
Window.toggleKey = enumKey
end
end)
end
end,
})
​safeAddElement(SettingsTab, "CreateButton", {
name = "Test Notification",
description = "Sends a test toast notification.",
callback = function()
notify("Universal Boost Hub", "Notifications are working properly.", 4)
end,
})
​safeSection(SettingsTab, "Reset & Unload")
​safeAddElement(SettingsTab, "CreateButton", {
name = "Restore Defaults",
description = "Resets movement stats, lighting overrides, animations, and gravity.",
callback = function()
walkSpeedOn = false
jumpPowerOn = false
sprintOn = false
godModeOn = false
ghostOn = false
anchorOn = false
fullbrightOn = false
noFogOn = false
walkSpeedVal = 16
jumpPowerVal = 50
hipHeightVal = 2
​local hum = getHumanoid()
if hum then
pcall(function()
hum.WalkSpeed = 16
hum.JumpPower = 50
if hum.RigType == Enum.HumanoidRigType.R15 then
hum.HipHeight = 2
end
end)
end
applyGhostState(false)
applyAnchorState(false)
pcall(function()
workspace.Gravity = defaultGravity
end)
syncLightingLoop()
restoreOriginalAnimations(true)
notify("Settings", "Restored default settings.", 4)
end,
})
​safeAddElement(SettingsTab, "CreateButton", {
name = "Unload Hub",
description = "Stops loops and connections, cleans up effects, and destroys the UI.",
callback = function()
running = false
stopFly()
stopFreecam()
stopControlNPC()
unmorph()
clearFootParticles()
clearTrail()
clearAura()
stopAudio()
setXRay(false)
setSkyHidden(false)
playerESP.setEnabled(false)
npcESP.setEnabled(false)
fullbrightOn = false
noFogOn = false
syncLightingLoop()
​for _, inst in ipairs(shaderInstances) do
pcall(function()
inst:Destroy()
end)
end
table.clear(shaderInstances)
​for i = #bots, 1, -1 do
if bots[i] and bots[i].model then
pcall(function()
bots[i].model:Destroy()
end)
end
table.remove(bots, i)
end
​for name, conn in pairs(connections) do
pcall(function()
conn:Disconnect()
end)
connections[name] = nil
end
​pcall(function()
if espFolder then
espFolder:Destroy()
end
if botFolder then
botFolder:Destroy()
end
if Window and type(Window.Destroy) == "function" then
Window:Destroy()
end
end)
end,
})
