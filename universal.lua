-- Boost Hub (Rayfield Gen2 - Full Nil-Safe Version)

local function safeHttpGet(url)
	if type(url) ~= "string" or url == "" then
		return nil
	end
	if game and type(game.HttpGet) == "function" then
		local ok, body = pcall(function()
			return game:HttpGet(url, true)
		end)
		if ok and type(body) == "string" and body ~= "" then
			return body
		end
	end
	local req = (type(syn) == "table" and type(syn.request) == "function" and syn.request)
		or (type(http) == "table" and type(http.request) == "function" and http.request)
		or (type(http_request) == "function" and http_request)
		or (type(request) == "function" and request)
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

local function safeLoadstring(code, chunkName)
	local compiler = (type(loadstring) == "function" and loadstring) or (type(load) == "function" and load)
	if type(compiler) ~= "function" then
		return nil, "No loadstring/load available"
	end
	return compiler(code, chunkName)
end

local rayfieldSource = safeHttpGet("https://sirius.menu/gen2")
if not rayfieldSource then
	warn("[BoostHub] Failed to download Rayfield Gen2.")
	return
end

local rayfieldLoader, compileErr = safeLoadstring(rayfieldSource, "RayfieldGen2")
if type(rayfieldLoader) ~= "function" then
	warn("[BoostHub] Failed to compile Rayfield Gen2: " .. tostring(compileErr))
	return
end

local okLib, Rayfield = pcall(rayfieldLoader)
if not okLib or type(Rayfield) ~= "table" then
	warn("[BoostHub] Rayfield Gen2 failed to initialize: " .. tostring(Rayfield))
	return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	local okWait, plr = pcall(function()
		return Players.PlayerAdded:Wait()
	end)
	if okWait then
		LocalPlayer = plr
	end
end

local connections = {}
local running = true

local function safeCallMethod(obj, methodName, ...)
	if (type(obj) == "table" or typeof(obj) == "Instance") and type(obj[methodName]) == "function" then
		return pcall(obj[methodName], obj, ...)
	end
	return false, "Method missing: " .. tostring(methodName)
end

local function trackConnection(name, signal, callback)
	if connections[name] then
		pcall(function()
			connections[name]:Disconnect()
		end)
		connections[name] = nil
	end
	if signal and typeof(signal) == "RBXScriptSignal" and type(callback) == "function" then
		local ok, conn = pcall(function()
			return signal:Connect(callback)
		end)
		if ok and conn then
			connections[name] = conn
		end
	end
end

local function clearConnection(name)
	if connections[name] then
		pcall(function()
			connections[name]:Disconnect()
		end)
		connections[name] = nil
	end
end

local function getCharacter()
	return LocalPlayer and LocalPlayer.Character or nil
end

local function getHumanoid()
	local char = getCharacter()
	return char and char:FindFirstChildOfClass("Humanoid") or nil
end

local function getRoot()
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

local function getCamera()
	return workspace.CurrentCamera
end

local function getMouseHitPosition()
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

if type(Rayfield.CreateWindow) ~= "function" then
	warn("[BoostHub] Rayfield.CreateWindow is nil.")
	return
end

local okWin, Window = pcall(function()
	return Rayfield:CreateWindow({
		name = "Boost Hub",
		subtitle = "Universal • by xeavz",
		toggleKey = Enum.KeyCode.RightShift,
		configuration = {
			autoSave = true,
			autoLoad = true,
			fileName = "BoostHub_Gen2",
		},
	})
end)

if not okWin or not Window then
	warn("[BoostHub] Failed to create Window: " .. tostring(Window))
	return
end

local function notify(title, content, duration)
	local t = tostring(title or "Boost Hub")
	local c = tostring(content or "")
	local d = tonumber(duration) or 4
	if Window and type(Window.Toast) == "function" then
		pcall(function()
			Window:Toast({
				title = t,
				subtitle = c,
				duration = d,
			})
		end)
	elseif Rayfield and type(Rayfield.Notify) == "function" then
		pcall(function()
			Rayfield:Notify({
				Title = t,
				Content = c,
				Duration = d,
			})
		end)
	end
end

local function runExternalScript(name, url)
	task.spawn(function()
		local source = safeHttpGet(url)
		if not source then
			notify("Loader", "Failed to download " .. name, 4)
			return
		end
		local fn, loadErr = safeLoadstring(source, name)
		if type(fn) ~= "function" then
			notify("Loader", "Failed to compile " .. name .. ": " .. tostring(loadErr), 4)
			return
		end
		local okExec, err = pcall(fn)
		if not okExec then
			notify("Loader", name .. " error: " .. tostring(err), 4)
		end
	end)
end

local function copyText(text, label)
	local str = tostring(text or "")
	local copied = false
	if type(setclipboard) == "function" then
		copied = pcall(function()
			setclipboard(str)
		end)
	end
	if copied then
		notify("Clipboard", "Copied " .. (label or "value") .. ".", 3)
	else
		notify("Clipboard", str, 4)
	end
end

-- Safe UI builders for Rayfield Gen2
local function createTab(tabName)
	if Window and type(Window.CreateTab) == "function" then
		local ok, tab = pcall(function()
			return Window:CreateTab({ name = tabName })
		end)
		if ok and tab then
			return tab
		end
	end
	return {}
end

local function addSection(tab, title)
	safeCallMethod(tab, "CreateSection", { name = title, title = title })
end

local function addButton(tab, opts)
	local ok, el = safeCallMethod(tab, "CreateButton", {
		name = opts.Title,
		description = opts.Desc,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addToggle(tab, opts)
	local ok, el = safeCallMethod(tab, "CreateToggle", {
		name = opts.Title,
		description = opts.Desc,
		default = opts.Value or false,
		flag = opts.Flag,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addSlider(tab, opts)
	local valCfg = opts.Value or {}
	local minV = valCfg.Min or 0
	local maxV = valCfg.Max or 100
	local defV = valCfg.Default or minV
	local ok, el = safeCallMethod(tab, "CreateSlider", {
		name = opts.Title,
		description = opts.Desc,
		range = { minV, maxV },
		increment = opts.Step or 1,
		default = defV,
		flag = opts.Flag,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addInput(tab, opts)
	local ok, el = safeCallMethod(tab, "CreateInput", {
		name = opts.Title,
		description = opts.Desc,
		placeholder = opts.Placeholder or "",
		default = opts.Value or "",
		flag = opts.Flag,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addDropdown(tab, opts)
	local ok, el = safeCallMethod(tab, "CreateDropdown", {
		name = opts.Title,
		description = opts.Desc,
		options = opts.Values or { "None" },
		default = opts.Value or "None",
		multi = opts.Multi or false,
		flag = opts.Flag,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addColorPicker(tab, opts)
	local ok, el = safeCallMethod(tab, "CreateColorPicker", {
		name = opts.Title,
		description = opts.Desc,
		default = opts.Default or Color3.new(1, 1, 1),
		flag = opts.Flag,
		callback = opts.Callback,
	})
	return ok and el or nil
end

local function addKeybind(tab, opts)
	local cfg = {
		name = opts.Title,
		description = opts.Desc,
		default = opts.Default or Enum.KeyCode.RightShift,
		flag = opts.Flag,
		callback = opts.Callback,
	}
	if type(tab.CreateKeybind) == "function" then
		local ok, el = pcall(tab.CreateKeybind, tab, cfg)
		return ok and el or nil
	elseif type(tab.CreateBind) == "function" then
		local ok, el = pcall(tab.CreateBind, tab, cfg)
		return ok and el or nil
	end
	return nil
end

-- Tabs
local MainTab = createTab("Main")
local PlayerTab = createTab("Player")
local ESPTab = createTab("ESP")
local VisualTab = createTab("Visual")
local BotsTab = createTab("Bots")
local FunTab = createTab("Fun")
local AnimationTab = createTab("Animation")
local SettingsTab = createTab("Settings")

-- Shared state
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

-- Main Tab
addSection(MainTab, "Scripts")

addButton(MainTab, {
	Title = "Infinite Yield",
	Desc = "Fetches and executes Infinite Yield in a background thread.",
	Callback = function()
		runExternalScript("Infinite Yield", "https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source")
	end,
})

addButton(MainTab, {
	Title = "Dex Explorer",
	Desc = "Downloads and launches Dex Explorer.",
	Callback = function()
		runExternalScript("Dex Explorer", "https://raw.githubusercontent.com/infyiff/backup/main/dex.lua")
	end,
})

addButton(MainTab, {
	Title = "SimpleSpy",
	Desc = "Loads SimpleSpy to monitor RemoteEvent and RemoteFunction calls.",
	Callback = function()
		runExternalScript("SimpleSpy", "https://raw.githubusercontent.com/exxtremestuffs/SimpleSpySource/master/SimpleSpy.lua")
	end,
})

addButton(MainTab, {
	Title = "CMD-X",
	Desc = "Fetches and runs the CMD-X admin command script.",
	Callback = function()
		runExternalScript("CMD-X", "https://raw.githubusercontent.com/CMD-X/CMD-X/master/Source")
	end,
})

addButton(MainTab, {
	Title = "Fates Admin",
	Desc = "Loads Fates Admin in a separate thread.",
	Callback = function()
		runExternalScript("Fates Admin", "https://raw.githubusercontent.com/fatesc/fates-admin/main/main.lua")
	end,
})

addButton(MainTab, {
	Title = "Nameless Admin",
	Desc = "Fetches and executes Nameless Admin.",
	Callback = function()
		runExternalScript("Nameless Admin", "https://raw.githubusercontent.com/FilteringEnabled/NamelessAdmin/main/Source")
	end,
})

addSection(MainTab, "Server")

addButton(MainTab, {
	Title = "Rejoin",
	Desc = "Reconnects you back into the current server instance.",
	Callback = function()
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

addButton(MainTab, {
	Title = "Small Server Hop",
	Desc = "Teleports you into the lowest-population open server found.",
	Callback = function()
		if not LocalPlayer then
			return
		end
		notify("Server Hop", "Finding smallest server...", 3)
		task.spawn(function()
			local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
			local body = safeHttpGet(url)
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

addButton(MainTab, {
	Title = "Server Info",
	Desc = "Shows the current place name, PlaceId, PlaceVersion, and player count.",
	Callback = function()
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

addButton(MainTab, {
	Title = "Copy Place ID",
	Desc = "Copies the current PlaceId to your clipboard.",
	Callback = function()
		copyText(game.PlaceId, "Place ID")
	end,
})

addButton(MainTab, {
	Title = "Copy Job ID",
	Desc = "Copies the current server JobId to your clipboard.",
	Callback = function()
		copyText(game.JobId ~= "" and game.JobId or "Studio", "Job ID")
	end,
})

-- Player movement & safety helpers
local function getSpawnPosition()
	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc and spawnLoc:IsA("BasePart") then
		return spawnLoc.Position + Vector3.new(0, 4, 0)
	end
	return Vector3.new(0, 10, 0)
end

local function tweenToPosition(targetPos)
	local char = getCharacter()
	local root = getRoot()
	if not char or not root or typeof(targetPos) ~= "Vector3" then
		return
	end

	task.spawn(function()
		local startCF = root.CFrame
		local goalCF = CFrame.new(targetPos) * (startCF - startCF.Position)
		local dist = (startCF.Position - targetPos).Magnitude
		local speed = math.max(tonumber(tweenSpeedVal) or 90, 10)
		local duration = math.clamp(dist / speed, 0.05, 4)
		local elapsed = 0

		while elapsed < duration do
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

local function applyGhostState(enabled)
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

local function applyAnchorState(enabled)
	local root = getRoot()
	if root then
		pcall(function()
			root.Anchored = enabled and true or false
		end)
	end
end

local function applyRigStats()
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

-- Fly module
local flyVel = nil
local flyGyro = nil

local function stopFly()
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

local function startFly()
	clearConnection("fly_loop")
	local root = getRoot()
	local hum = getHumanoid()
	local cam = getCamera()
	if not root or not hum or not cam then
		notify("Fly", "Character or camera not ready.", 3)
		return false
	end

	pcall(function()
		hum.PlatformStand = true
	end)

	flyOn = true
	trackConnection("fly_loop", RunService.RenderStepped, function()
		local r = getRoot()
		local h = getHumanoid()
		local c = getCamera()
		if not r or not h or not c or not r.Parent then
			stopFly()
			return
		end

		if not flyVel or flyVel.Parent ~= r then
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

		if not flyGyro or flyGyro.Parent ~= r then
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

		pcall(function()
			h.PlatformStand = true
		end)

		local look = c.CFrame.LookVector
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

		local moveDir = h.MoveDirection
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

		pcall(function()
			flyVel.Velocity = dir * flySpeedVal
			flyGyro.CFrame = c.CFrame
		end)
	end)

	return true
end

trackConnection("character_added_player", LocalPlayer and LocalPlayer.CharacterAdded, function()
	task.wait(0.35)
	applyRigStats()
	if flyOn then
		startFly()
	end
end)

trackConnection("player_stats_heartbeat", RunService.Heartbeat, function()
	if not running then
		return
	end
	applyRigStats()
end)

-- Player Tab
addSection(PlayerTab, "Movement")

addSlider(PlayerTab, {
	Title = "WalkSpeed",
	Desc = "Sets target walking speed (16-300).",
	Step = 1,
	Value = { Min = 16, Max = 300, Default = 16 },
	Callback = function(v)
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

addToggle(PlayerTab, {
	Title = "Enable WalkSpeed",
	Desc = "Keeps chosen WalkSpeed active each Heartbeat.",
	Value = false,
	Callback = function(v)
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

addSlider(PlayerTab, {
	Title = "JumpPower",
	Desc = "Sets target jump power (50-400).",
	Step = 1,
	Value = { Min = 50, Max = 400, Default = 50 },
	Callback = function(v)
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

addToggle(PlayerTab, {
	Title = "Enable JumpPower",
	Desc = "Applies JumpPower each Heartbeat.",
	Value = false,
	Callback = function(v)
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

addSlider(PlayerTab, {
	Title = "Hip Height (R15)",
	Desc = "Adjusts R15 HipHeight between 0 and 10.",
	Step = 0.1,
	Value = { Min = 0, Max = 10, Default = 2 },
	Callback = function(v)
		hipHeightVal = tonumber(v) or hipHeightVal
		local hum = getHumanoid()
		if hum and hum.RigType == Enum.HumanoidRigType.R15 then
			pcall(function()
				hum.HipHeight = hipHeightVal
			end)
		end
	end,
})

addSlider(PlayerTab, {
	Title = "Sprint Speed",
	Desc = "Sets walking speed while holding LeftShift.",
	Step = 1,
	Value = { Min = 20, Max = 250, Default = 60 },
	Callback = function(v)
		sprintSpeedVal = tonumber(v) or sprintSpeedVal
	end,
})

addToggle(PlayerTab, {
	Title = "Sprint (Hold LeftShift)",
	Desc = "Raises walking speed while holding LeftShift.",
	Value = false,
	Callback = function(v)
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

addSlider(PlayerTab, {
	Title = "Gravity",
	Desc = "Adjusts workspace gravity from 0 to 400.",
	Step = 1,
	Value = { Min = 0, Max = 400, Default = math.floor(defaultGravity) },
	Callback = function(v)
		local n = tonumber(v)
		if n then
			pcall(function()
				workspace.Gravity = n
			end)
		end
	end,
})

addToggle(PlayerTab, {
	Title = "Infinite Jump",
	Desc = "Allows jumping in mid-air.",
	Value = false,
	Callback = function(v)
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

addToggle(PlayerTab, {
	Title = "Noclip",
	Desc = "Disables collisions on character BaseParts.",
	Value = false,
	Callback = function(v)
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

addSection(PlayerTab, "Fly")

addSlider(PlayerTab, {
	Title = "Fly Speed",
	Desc = "Controls flight velocity (10-300 studs/sec).",
	Step = 1,
	Value = { Min = 10, Max = 300, Default = 70 },
	Callback = function(v)
		flySpeedVal = tonumber(v) or flySpeedVal
	end,
})

addToggle(PlayerTab, {
	Title = "Fly",
	Desc = "Enables directional flight (Space up, LeftControl down).",
	Value = false,
	Callback = function(v)
		if v then
			if not startFly() then
				flyOn = false
			end
		else
			stopFly()
		end
	end,
})

addSection(PlayerTab, "Protection")

addToggle(PlayerTab, {
	Title = "Anti AFK",
	Desc = "Prevents idle disconnect using VirtualUser.",
	Value = false,
	Callback = function(v)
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

addToggle(PlayerTab, {
	Title = "Anti Fling",
	Desc = "Disables other players' collisions and clamps extreme root velocity.",
	Value = false,
	Callback = function(v)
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

addToggle(PlayerTab, {
	Title = "Anti Void",
	Desc = "Returns you to your last safe grounded CFrame if falling into the void.",
	Value = false,
	Callback = function(v)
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

addSection(PlayerTab, "Character")

addToggle(PlayerTab, {
	Title = "God Mode",
	Desc = "Keeps Humanoid Health topped up to MaxHealth.",
	Value = false,
	Callback = function(v)
		godModeOn = v and true or false
	end,
})

addToggle(PlayerTab, {
	Title = "Ghost",
	Desc = "Makes your character semi-transparent locally.",
	Value = false,
	Callback = function(v)
		ghostOn = v and true or false
		applyGhostState(ghostOn)
	end,
})

addToggle(PlayerTab, {
	Title = "Anchor Character",
	Desc = "Anchors or unanchors your root part.",
	Value = false,
	Callback = function(v)
		anchorOn = v and true or false
		applyAnchorState(anchorOn)
	end,
})

addSlider(PlayerTab, {
	Title = "Spin Speed",
	Desc = "Rotation step in degrees per Heartbeat (1-100).",
	Step = 1,
	Value = { Min = 1, Max = 100, Default = 12 },
	Callback = function(v)
		spinSpeedVal = tonumber(v) or spinSpeedVal
	end,
})

addToggle(PlayerTab, {
	Title = "Spin",
	Desc = "Spins your character continuously.",
	Value = false,
	Callback = function(v)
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

addButton(PlayerTab, {
	Title = "Sit",
	Desc = "Sets Humanoid.Sit to true.",
	Callback = function()
		local hum = getHumanoid()
		if hum then
			pcall(function()
				hum.Sit = true
			end)
		end
	end,
})

addSection(PlayerTab, "Target & Teleport")

local function findMatchingPlayer(queryText)
	local q = tostring(queryText or ""):lower()
	if q == "" then
		return nil
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local uname = tostring(plr.Name or ""):lower()
			local dname = tostring(plr.DisplayName or ""):lower()
			if uname:sub(1, #q) == q or dname:sub(1, #q) == q then
				return plr
			end
		end
	end
	return nil
end

addInput(PlayerTab, {
	Title = "Player Name",
	Desc = "Enter the start of a username or display name.",
	Value = "",
	Placeholder = "Username",
	Callback = function(v)
		targetNameInput = tostring(v or "")
	end,
})

addButton(PlayerTab, {
	Title = "Teleport to Player",
	Desc = "Teleports behind the matched player.",
	Callback = function()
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

addToggle(PlayerTab, {
	Title = "Spectate Player",
	Desc = "Switches CameraSubject to the matched player.",
	Value = false,
	Callback = function(v)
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

addSlider(PlayerTab, {
	Title = "Tween Speed",
	Desc = "Movement speed for tween teleports (20-500 studs/sec).",
	Step = 10,
	Value = { Min = 20, Max = 500, Default = 90 },
	Callback = function(v)
		tweenSpeedVal = tonumber(v) or tweenSpeedVal
	end,
})

addToggle(PlayerTab, {
	Title = "Click Teleport",
	Desc = "Tweens near the clicked cursor position.",
	Value = false,
	Callback = function(v)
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

addInput(PlayerTab, {
	Title = "Coordinates (X, Y, Z)",
	Desc = "Format: 0, 25, 0",
	Value = "",
	Placeholder = "0, 25, 0",
	Callback = function(v)
		coordTextInput = tostring(v or "")
	end,
})

addButton(PlayerTab, {
	Title = "Teleport to Coordinates",
	Desc = "Tweens to the entered X, Y, Z coordinates.",
	Callback = function()
		local xStr, yStr, zStr = string.match(coordTextInput, "^%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*,%s*(%-?[%d%.]+)%s*$")
		local x, y, z = tonumber(xStr), tonumber(yStr), tonumber(zStr)
		if x and y and z then
			tweenToPosition(Vector3.new(x, y, z))
		else
			notify("Teleport", "Use format: X, Y, Z", 3)
		end
	end,
})

addInput(PlayerTab, {
	Title = "Waypoint Name",
	Desc = "Label for saving or loading a waypoint.",
	Value = "",
	Placeholder = "base",
	Callback = function(v)
		waypointNameInput = tostring(v or "")
	end,
})

addButton(PlayerTab, {
	Title = "Save Waypoint",
	Desc = "Saves your current position under Waypoint Name.",
	Callback = function()
		local root = getRoot()
		if not root then
			return
		end
		local count = 0
		for _ in pairs(waypoints) do
			count += 1
		end
		local label = waypointNameInput ~= "" and waypointNameInput or ("spot_" .. tostring(count + 1))
		waypoints[label] = root.Position
		notify("Waypoints", "Saved " .. label, 3)
	end,
})

addButton(PlayerTab, {
	Title = "Teleport to Waypoint",
	Desc = "Tweens to the saved waypoint matching Waypoint Name.",
	Callback = function()
		local savedPos = waypoints[waypointNameInput]
		if typeof(savedPos) == "Vector3" then
			tweenToPosition(savedPos)
		else
			notify("Waypoints", "No saved waypoint with that name.", 3)
		end
	end,
})

addButton(PlayerTab, {
	Title = "Go to Spawn",
	Desc = "Tweens to SpawnLocation.",
	Callback = function()
		tweenToPosition(getSpawnPosition())
	end,
})

addButton(PlayerTab, {
	Title = "Teleport Up 50 Studs",
	Desc = "Tweens 50 studs upward.",
	Callback = function()
		local root = getRoot()
		if root then
			tweenToPosition(root.Position + Vector3.new(0, 50, 0))
		end
	end,
})

addSection(PlayerTab, "Misc")

addButton(PlayerTab, {
	Title = "Reset Character",
	Desc = "Respawns your character.",
	Callback = function()
		local hum = getHumanoid()
		if hum then
			pcall(function()
				hum.Health = 0
			end)
		end
	end,
})

addButton(PlayerTab, {
	Title = "Reset Movement",
	Desc = "Resets WalkSpeed, JumpPower, HipHeight, and Gravity.",
	Callback = function()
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

-- ESP Tab
local espFolder = Instance.new("Folder")
espFolder.Name = "BoostHubESP"
pcall(function()
	if type(gethui) == "function" then
		espFolder.Parent = gethui()
	else
		espFolder.Parent = game:GetService("CoreGui")
	end
end)

local showPlayerNames = false
local showNPCNames = false
local hideOthersOn = false

local function createESPController(defaultColor, scanInterval, namesGetter, collector)
	local entries = {}
	local currentColor = defaultColor
	local active = false
	local lastScan = 0

	local function destroyEntry(model)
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

	local function createEntry(model, labelText)
		local anchor = model:FindFirstChild("Head") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
		if not anchor or not anchor:IsA("BasePart") then
			return
		end

		local hl = Instance.new("Highlight")
		hl.Adornee = model
		hl.FillColor = currentColor
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.FillTransparency = 0.6
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = espFolder

		local bb = Instance.new("BillboardGui")
		bb.Adornee = anchor
		bb.Size = UDim2.fromOffset(210, 30)
		bb.StudsOffset = Vector3.new(0, 2.5, 0)
		bb.AlwaysOnTop = true
		bb.Enabled = namesGetter() and true or false
		bb.Parent = espFolder

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.TextColor3 = currentColor
		lbl.TextStrokeTransparency = 0.3
		lbl.TextSize = 14
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = tostring(labelText or model.Name)
		lbl.Parent = bb

		entries[model] = {
			highlight = hl,
			billboard = bb,
			label = lbl,
			title = tostring(labelText or model.Name),
			anchor = anchor,
		}
	end

	local function refreshNameVisibility()
		local show = namesGetter() and true or false
		for _, item in pairs(entries) do
			if item.billboard then
				pcall(function()
					item.billboard.Enabled = show
				end)
			end
		end
	end

	local function setColor(newColor)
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

	local function step(now)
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

		local root = getRoot()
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

	local function setEnabled(enabled)
		active = enabled and true or false
		lastScan = 0
		if not active then
			for model in pairs(entries) do
				destroyEntry(model)
			end
		end
	end

	return {
		step = step,
		setEnabled = setEnabled,
		refreshNameVisibility = refreshNameVisibility,
		setColor = setColor,
	}
end

local playerESP = createESPController(Color3.fromRGB(255, 70, 70), 0.25, function()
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

local npcESP = createESPController(Color3.fromRGB(255, 200, 60), 2, function()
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

trackConnection("esp_render_loop", RunService.RenderStepped, function()
	if not running then
		return
	end
	local now = os.clock()
	playerESP.step(now)
	npcESP.step(now)
end)

addSection(ESPTab, "Players")

addToggle(ESPTab, {
	Title = "Player ESP",
	Desc = "Highlights other players' characters through walls.",
	Value = false,
	Callback = function(v)
		playerESP.setEnabled(v)
	end,
})

addToggle(ESPTab, {
	Title = "ESP Players Name",
	Desc = "Shows floating name, distance, and HP tags above players.",
	Value = false,
	Callback = function(v)
		showPlayerNames = v and true or false
		playerESP.refreshNameVisibility()
	end,
})

addColorPicker(ESPTab, {
	Title = "ESP Color",
	Desc = "Sets Player ESP highlight and label color.",
	Default = Color3.fromRGB(255, 70, 70),
	Callback = function(color)
		playerESP.setColor(color)
	end,
})

addToggle(ESPTab, {
	Title = "Hide Other Players",
	Desc = "Hides other players' characters locally.",
	Value = false,
	Callback = function(v)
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

addSection(ESPTab, "NPCs")

addToggle(ESPTab, {
	Title = "NPC ESP",
	Desc = "Highlights living NPC models in workspace.",
	Value = false,
	Callback = function(v)
		npcESP.setEnabled(v)
	end,
})

addToggle(ESPTab, {
	Title = "ESP NPC Names",
	Desc = "Shows floating name, distance, and HP tags above NPCs.",
	Value = false,
	Callback = function(v)
		showNPCNames = v and true or false
		npcESP.refreshNameVisibility()
	end,
})

-- Visual Tab
local savedLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
	FogStart = Lighting.FogStart,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	GlobalShadows = Lighting.GlobalShadows,
}

local fullbrightOn = false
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

local function applyLightingOverrides()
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

local function syncLightingLoop()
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

local function setXRay(enabled)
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

local function setSkyHidden(enabled)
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

local function stopFreecam()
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

local function startFreecam()
	stopFreecam()
	local cam = getCamera()
	if not cam then
		return
	end
	savedCamType = cam.CameraType
	savedCamSubject = cam.CameraSubject
	freecamCF = cam.CFrame
	freecamOn = true

	pcall(function()
		cam.CameraType = Enum.CameraType.Scriptable
	end)

	trackConnection("freecam_rotate", UserInputService.InputChanged, function(input)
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

	trackConnection("freecam_step", RunService.RenderStepped, function(dt)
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

addSection(VisualTab, "Graphics")

addToggle(VisualTab, {
	Title = "Anti Lag",
	Desc = "Lowers rendering quality and disables shadows/effects.",
	Value = false,
	Callback = function(v)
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

addToggle(VisualTab, {
	Title = "No Fog",
	Desc = "Clears Lighting fog and Atmosphere density.",
	Value = false,
	Callback = function(v)
		noFogOn = v and true or false
		syncLightingLoop()
	end,
})

addToggle(VisualTab, {
	Title = "Fullbright",
	Desc = "Brightens Lighting and disables shadows.",
	Value = false,
	Callback = function(v)
		fullbrightOn = v and true or false
		syncLightingLoop()
	end,
})

addToggle(VisualTab, {
	Title = "Shaders",
	Desc = "Adds ColorCorrection, Bloom, and SunRays post-processing.",
	Value = false,
	Callback = function(v)
		for _, inst in ipairs(shaderInstances) do
			pcall(function()
				inst:Destroy()
			end)
		end
		table.clear(shaderInstances)

		if v then
			pcall(function()
				local cc = Instance.new("ColorCorrectionEffect")
				cc.Brightness = 0.04
				cc.Contrast = 0.18
				cc.Saturation = 0.25
				cc.TintColor = Color3.fromRGB(255, 248, 240)
				cc.Parent = Lighting

				local bloom = Instance.new("BloomEffect")
				bloom.Intensity = 0.45
				bloom.Size = 24
				bloom.Threshold = 1.1
				bloom.Parent = Lighting

				local sun = Instance.new("SunRaysEffect")
				sun.Intensity = 0.15
				sun.Spread = 0.6
				sun.Parent = Lighting

				table.insert(shaderInstances, cc)
				table.insert(shaderInstances, bloom)
				table.insert(shaderInstances, sun)
			end)
			notify("Visual", "Shaders enabled.", 3)
		else
			notify("Visual", "Shaders disabled.", 3)
		end
	end,
})

addToggle(VisualTab, {
	Title = "X-Ray World",
	Desc = "Makes world BaseParts semi-transparent locally.",
	Value = false,
	Callback = function(v)
		setXRay(v)
	end,
})

addToggle(VisualTab, {
	Title = "Remove Skybox",
	Desc = "Temporarily hides the active Sky object.",
	Value = false,
	Callback = function(v)
		setSkyHidden(v)
	end,
})

addSlider(VisualTab, {
	Title = "Time of Day",
	Desc = "Adjusts Lighting.ClockTime (0-24).",
	Step = 0.5,
	Value = { Min = 0, Max = 24, Default = 14 },
	Callback = function(v)
		local n = tonumber(v)
		if n then
			pcall(function()
				Lighting.ClockTime = n
			end)
		end
	end,
})

addSection(VisualTab, "Camera")

addSlider(VisualTab, {
	Title = "Field of View",
	Desc = "Adjusts Camera FieldOfView (30-120).",
	Step = 1,
	Value = { Min = 30, Max = 120, Default = 70 },
	Callback = function(v)
		local n = tonumber(v)
		local cam = getCamera()
		if n and cam then
			pcall(function()
				cam.FieldOfView = n
			end)
		end
	end,
})

addSlider(VisualTab, {
	Title = "Max Zoom Distance",
	Desc = "Adjusts CameraMaxZoomDistance (10-500).",
	Step = 5,
	Value = { Min = 10, Max = 500, Default = 128 },
	Callback = function(v)
		local n = tonumber(v)
		if n and LocalPlayer then
			pcall(function()
				LocalPlayer.CameraMaxZoomDistance = n
			end)
		end
	end,
})

addSlider(VisualTab, {
	Title = "Freecam Speed",
	Desc = "Sets Freecam speed (10-300 studs/sec).",
	Step = 5,
	Value = { Min = 10, Max = 300, Default = 60 },
	Callback = function(v)
		freecamSpeedVal = tonumber(v) or freecamSpeedVal
	end,
})

addToggle(VisualTab, {
	Title = "Freecam",
	Desc = "Enables free-roaming scriptable camera.",
	Value = false,
	Callback = function(v)
		if v then
			startFreecam()
		else
			stopFreecam()
		end
	end,
})

-- Bots Tab
local botFolder = Instance.new("Folder")
botFolder.Name = "BoostHubBots"
pcall(function()
	botFolder.Parent = workspace
end)

local npcMap = {}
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

local function refreshNPCList()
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

local function refreshTargetList()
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

local function cloneRig(src, newName, keepAnimate)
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

local function snapshotOwnAnimations()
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

local function restoreOwnAnimations()
	local myChar = getCharacter()
	local myHum = getHumanoid()

	if myChar then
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

	if myHum then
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

	if savedMorphAnimate then
		pcall(function()
			savedMorphAnimate:Destroy()
		end)
		savedMorphAnimate = nil
	end
	savedMorphDesc = nil
end

local function copyAnimationsToCharacter(srcModel)
	local myChar = getCharacter()
	if not srcModel or not myChar then
		return false
	end

	snapshotOwnAnimations()

	local srcAnim = srcModel:FindFirstChild("Animate")
	local myAnim = myChar:FindFirstChild("Animate")
	local copiedCount = 0

	if not myAnim and srcAnim then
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

	if srcAnim and myAnim then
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

	local srcHum = srcModel:FindFirstChildOfClass("Humanoid")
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

	if myAnim then
		pcall(function()
			myAnim.Disabled = true
		end)
		task.wait(0.05)
		pcall(function()
			myAnim.Disabled = false
		end)
	end

	return copiedCount > 0
end

local function setupMorphAnimationMirror(srcModel, cloneModel)
	if morphAnimConn then
		pcall(function()
			morphAnimConn:Disconnect()
		end)
		morphAnimConn = nil
	end

	local cloneHum = cloneModel and cloneModel:FindFirstChildOfClass("Humanoid")
	if not cloneHum then
		return
	end

	local cloneAnimator = cloneHum:FindFirstChildOfClass("Animator")
	if not cloneAnimator then
		cloneAnimator = Instance.new("Animator")
		cloneAnimator.Parent = cloneHum
	end

	local playingMirrors = {}

	local function getSourceAnimator()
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

	morphAnimConn = RunService.Heartbeat:Connect(function()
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

		local activeAnimator = getSourceAnimator()
		if not activeAnimator then
			return
		end

		local okTracks, tracks = pcall(function()
			return activeAnimator:GetPlayingAnimationTracks()
		end)
		if not okTracks or type(tracks) ~= "table" then
			return
		end

		local seen = {}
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

		for animId, mirrorTrack in pairs(playingMirrors) do
			if not seen[animId] then
				pcall(function()
					mirrorTrack:Stop(0.12)
				end)
				playingMirrors[animId] = nil
			end
		end
	end)
end

local function setSelfVisible(visible)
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

local function unmorph()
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

local function stopControlNPC()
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

local function getMoveDirectionFromInput()
	local cam = getCamera()
	local myHum = getHumanoid()
	local moveVec = Vector3.zero

	if cam then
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

		if UserInputService:IsKeyDown(Enum.KeyCode.W) then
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

	if moveVec.Magnitude == 0 and myHum and myHum.MoveDirection.Magnitude > 0.05 then
		moveVec = myHum.MoveDirection
	end

	if moveVec.Magnitude > 1 then
		moveVec = moveVec.Unit
	end
	return moveVec
end

addSection(BotsTab, "Control & View")

local npcDropdown = addDropdown(BotsTab, {
	Title = "Select NPC",
	Desc = "Chooses from detected live NPCs and spawned bots.",
	Values = { "None" },
	Value = "None",
	Multi = false,
	Callback = function(v)
		selectedNPC = type(v) == "table" and tostring(v[1] or "") or tostring(v or "")
	end,
})

addToggle(BotsTab, {
	Title = "Control NPC",
	Value = false,
	Desc = "Steers the selected NPC with movement and jump inputs.",
	Callback = function(v)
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

		for _, desc in ipairs(model:GetDescendants()) do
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

		controllingNPC = true
		if cam then
			pcall(function()
				cam.CameraSubject = hum
			end)
		end

		trackConnection("control_npc_jump", UserInputService.JumpRequest, function()
			if controllingNPC and hum and hum.Parent and hum.Health > 0 then
				pcall(function()
					hum.Jump = true
					hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end)
			end
		end)

		trackConnection("control_npc_loop", RunService.RenderStepped, function()
			if not controllingNPC or not model.Parent or not hum.Parent or hum.Health <= 0 or not root.Parent then
				stopControlNPC()
				return
			end

			local dir = getMoveDirectionFromInput()
			pcall(function()
				hum.WalkSpeed = math.max(botSpeedVal, 16)
				hum:Move(dir, false)
			end)

			if dir.Magnitude > 0.05 then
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

			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				pcall(function()
					hum.Jump = true
				end)
			end
		end)
	end,
})

addToggle(BotsTab, {
	Title = "View NPC",
	Value = false,
	Desc = "Switches CameraSubject to the selected NPC.",
	Callback = function(v)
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

addSection(BotsTab, "Spawn & Become")

local targetDropdown = addDropdown(BotsTab, {
	Title = "Select Player or NPC",
	Desc = "Picks a source rig for Spawn As NPC or Become NPC.",
	Values = { "None" },
	Value = "None",
	Multi = false,
	Callback = function(v)
		selectedTarget = type(v) == "table" and tostring(v[1] or "") or tostring(v or "")
	end,
})

addButton(BotsTab, {
	Title = "Spawn As NPC",
	Desc = "Clones the selected player or NPC near you.",
	Callback = function()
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

addDropdown(BotsTab, {
	Title = "Bot Tasks",
	Desc = "Chooses Follow Me, Orbit Others, or Just Travel.",
	Values = { "Follow Me", "Orbit Others", "Just Travel" },
	Value = "Follow Me",
	Multi = false,
	Callback = function(v)
		selectedBotTask = type(v) == "table" and tostring(v[1] or "Follow Me") or tostring(v or "Follow Me")
	end,
})

addButton(BotsTab, {
	Title = "Run Bot Task",
	Desc = "Applies the selected task to all active spawned bots.",
	Callback = function()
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

addToggle(BotsTab, {
	Title = "Become NPC",
	Value = false,
	Desc = "Morphs your character visually into the selected player or NPC.",
	Callback = function(v)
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

		local plrName = LocalPlayer and LocalPlayer.Name or "Player"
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

		local function syncMorphTransform()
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

		syncMorphTransform()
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

addButton(BotsTab, {
	Title = "Copy Target Animations Only",
	Desc = "Copies animations from the selected player or NPC onto your rig.",
	Callback = function()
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

addSlider(BotsTab, {
	Title = "Bot Speed",
	Desc = "Sets movement speed for spawned bots (8-200).",
	Step = 1,
	Value = { Min = 8, Max = 200, Default = 24 },
	Callback = function(v)
		botSpeedVal = tonumber(v) or botSpeedVal
	end,
})

trackConnection("bots_loop", RunService.Heartbeat, function(dt)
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

local function updateDropdownItems(dropdownObj, list, selectedVal)
	if not dropdownObj then
		return
	end
	for _, m in ipairs({ "Refresh", "SetOptions", "SetValues", "UpdateOptions" }) do
		if type(dropdownObj[m]) == "function" then
			pcall(dropdownObj[m], dropdownObj, list)
			break
		end
	end
	for _, m in ipairs({ "Select", "Set", "SetValue" }) do
		if type(dropdownObj[m]) == "function" then
			pcall(dropdownObj[m], dropdownObj, selectedVal)
			break
		end
	end
end

task.spawn(function()
	while running and Window do
		local npcs = refreshNPCList()
		if #npcs == 0 then
			npcs = { "None" }
		end
		if not table.find(npcs, selectedNPC) then
			selectedNPC = npcs[1]
		end
		updateDropdownItems(npcDropdown, npcs, selectedNPC)

		local targets = refreshTargetList()
		if #targets == 0 then
			targets = { "None" }
		end
		if not table.find(targets, selectedTarget) then
			selectedTarget = targets[1]
		end
		updateDropdownItems(targetDropdown, targets, selectedTarget)

		task.wait(10)
	end
end)

-- Fun Tab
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

local particlePresets = {
	Fire = { Texture = "rbxassetid://258128096", Color = Color3.fromRGB(255, 120, 20), Size = 2.2, Rate = 45 },
	Sparkles = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 255, 255), Size = 0.6, Rate = 60 },
	Smoke = { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = Color3.fromRGB(180, 180, 180), Size = 3, Rate = 25 },
	Hearts = { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = Color3.fromRGB(255, 90, 160), Size = 1.2, Rate = 25 },
}

local function clearFootParticles()
	clearConnection("foot_particles_loop")
	for _, em in ipairs(footParticles) do
		pcall(function()
			em:Destroy()
		end)
	end
	table.clear(footParticles)
end

local function applyFootParticles(presetName)
	clearFootParticles()
	if not presetName or presetName == "None" then
		return
	end
	local cfg = particlePresets[presetName]
	local char = getCharacter()
	if not cfg or not char then
		return
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	local feet = {}
	if hum and hum.RigType == Enum.HumanoidRigType.R6 then
		feet = { char:FindFirstChild("Left Leg"), char:FindFirstChild("Right Leg") }
	else
		feet = { char:FindFirstChild("LeftFoot"), char:FindFirstChild("RightFoot") }
	end

	for _, foot in ipairs(feet) do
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

	trackConnection("foot_particles_loop", LocalPlayer and LocalPlayer.CharacterAdded, function()
		task.wait(0.6)
		if selectedParticlePreset ~= "None" then
			applyFootParticles(selectedParticlePreset)
		end
	end)
end

local function clearTrail()
	for _, inst in ipairs(trailInstances) do
		pcall(function()
			inst:Destroy()
		end)
	end
	table.clear(trailInstances)
end

local function setMotionTrail(enabled)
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

		local a1 = Instance.new("Attachment")
		a1.Name = "BoostHubTrailA1"
		a1.Position = Vector3.new(-1.1, 0, 0)
		a1.Parent = root

		local tr = Instance.new("Trail")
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

		table.insert(trailInstances, tr)
		table.insert(trailInstances, a0)
		table.insert(trailInstances, a1)
	end)
end

local function clearAura()
	if auraLight then
		pcall(function()
			auraLight:Destroy()
		end)
		auraLight = nil
	end
end

local function setNeonAura(enabled)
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

local function stopAudio()
	if activeSound then
		pcall(function()
			activeSound:Stop()
			activeSound:Destroy()
		end)
		activeSound = nil
	end
end

local function playAudioId(rawId)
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

local function triggerEmote(emoteName)
	local char = getCharacter()
	local animate = char and char:FindFirstChild("Animate")
	local playEmote = animate and animate:FindFirstChild("PlayEmote")
	if playEmote and playEmote:IsA("BindableFunction") then
		local ok = pcall(function()
			playEmote:Invoke(emoteName)
		end)
		if ok then
			return
		end
	end
	notify("Emotes", "Emote trigger unavailable on this rig.", 3)
end

addSection(FunTab, "Cosmetics")

addToggle(FunTab, {
	Title = "Rainbow Character",
	Desc = "Cycles your character's BodyColors through rainbow hues.",
	Value = false,
	Callback = function(v)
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

addDropdown(FunTab, {
	Title = "Foot Particles",
	Desc = "Attaches particle emitters to your character's feet.",
	Values = { "None", "Fire", "Sparkles", "Smoke", "Hearts" },
	Value = "None",
	Multi = false,
	Callback = function(v)
		local choice = type(v) == "table" and tostring(v[1] or "None") or tostring(v or "None")
		selectedParticlePreset = choice
		applyFootParticles(choice)
	end,
})

addToggle(FunTab, {
	Title = "Motion Trail",
	Desc = "Attaches a ribbon Trail behind your character.",
	Value = false,
	Callback = function(v)
		setMotionTrail(v)
	end,
})

addToggle(FunTab, {
	Title = "Neon Aura",
	Desc = "Adds a colored PointLight aura around your character.",
	Value = false,
	Callback = function(v)
		setNeonAura(v)
	end,
})

addColorPicker(FunTab, {
	Title = "Aura Color",
	Desc = "Sets color for Neon Aura and Motion Trail.",
	Default = Color3.fromHex("#FACC15"),
	Callback = function(color)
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

addButton(FunTab, {
	Title = "Explosion Effect",
	Desc = "Spawns a non-destructive visual Explosion at your position.",
	Callback = function()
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

addSection(FunTab, "Emotes")

for _, emName in ipairs({ "dance", "wave", "point", "laugh" }) do
	local displayTitle = emName:sub(1, 1):upper() .. emName:sub(2)
	addButton(FunTab, {
		Title = displayTitle,
		Desc = "Triggers the " .. displayTitle .. " emote.",
		Callback = function()
			triggerEmote(emName)
		end,
	})
end

addSection(FunTab, "Music")

addInput(FunTab, {
	Title = "Sound ID",
	Desc = "Enter a numeric Roblox audio asset ID.",
	Value = "",
	Placeholder = "1837879082",
	Callback = function(v)
		soundIdInput = tostring(v or "")
	end,
})

addButton(FunTab, {
	Title = "Play Audio",
	Desc = "Plays the entered Sound ID in a loop.",
	Callback = function()
		playAudioId(soundIdInput)
	end,
})

addButton(FunTab, {
	Title = "Stop Audio",
	Desc = "Stops and removes the active audio track.",
	Callback = function()
		stopAudio()
		notify("Music", "Stopped audio.", 3)
	end,
})

addSlider(FunTab, {
	Title = "Music Volume",
	Desc = "Adjusts playback volume from 0 to 1.",
	Step = 0.05,
	Value = { Min = 0, Max = 1, Default = 0.5 },
	Callback = function(v)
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

-- Animation Tab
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

local packSlots = {
	{ Folder = "idle", Key = "Idle" },
	{ Folder = "walk", Key = "Walk" },
	{ Folder = "run", Key = "Run" },
	{ Folder = "jump", Key = "Jump" },
	{ Folder = "fall", Key = "Fall" },
	{ Folder = "climb", Key = "Climb" },
	{ Folder = "swim", Key = "Swim" },
	{ Folder = "swimidle", Key = "Swim" },
}

local activePack = nil
local originalAnimIds = {}
local animSpeedVal = 1

local function getAnimateScript()
	local char = getCharacter()
	return char and char:FindFirstChild("Animate") or nil
end

local function captureOriginalAnimations()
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

local function restartAnimateScript()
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

local function applyPackToCharacter(pack)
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

local function restoreOriginalAnimations(silent)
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

trackConnection("character_added_anim", LocalPlayer and LocalPlayer.CharacterAdded, function()
	task.wait(1)
	captureOriginalAnimations()
	if activePack then
		applyPackToCharacter(activePack)
	end
end)

addSection(AnimationTab, "Controls")

addButton(AnimationTab, {
	Title = "Reset to Original Animation",
	Desc = "Restores the animation IDs your character joined with.",
	Callback = function()
		restoreOriginalAnimations(false)
	end,
})

addSlider(AnimationTab, {
	Title = "Animation Speed",
	Desc = "Adjusts playback speed (0.25-3) for active tracks.",
	Step = 0.05,
	Value = { Min = 0.25, Max = 3, Default = 1 },
	Callback = function(v)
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

addSection(AnimationTab, "Animation Packs")

for _, pack in ipairs(animationPacks) do
	addButton(AnimationTab, {
		Title = pack.Name,
		Desc = "Applies the " .. pack.Name .. " animation pack.",
		Callback = function()
			if applyPackToCharacter(pack) then
				activePack = pack
				notify("Animation", "Applied " .. pack.Name .. " pack.", 3)
			else
				notify("Animation", "Could not apply " .. pack.Name .. " pack.", 3)
			end
		end,
	})
end

-- Settings Tab
addSection(SettingsTab, "Discord")

addButton(SettingsTab, {
	Title = "Join Discord Server",
	Desc = "Sends Discord RPC invite and copies link to clipboard.",
	Callback = function()
		local inviteLink = "https://discord.gg/fdNcwysDg"
		local req = (type(syn) == "table" and type(syn.request) == "function" and syn.request)
			or (type(http) == "table" and type(http.request) == "function" and http.request)
			or (type(http_request) == "function" and http_request)
			or (type(request) == "function" and request)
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

addSection(SettingsTab, "Interface")

addKeybind(SettingsTab, {
	Title = "Toggle Key",
	Desc = "Sets the keybind used to show or hide Boost Hub.",
	Default = Enum.KeyCode.RightShift,
	Callback = function(keyVal)
		local enumKey = typeof(keyVal) == "EnumItem" and keyVal or Enum.KeyCode[tostring(keyVal or "")]
		if enumKey and Window then
			if type(Window.SetToggleKey) == "function" then
				pcall(Window.SetToggleKey, Window, enumKey)
			elseif type(Window.Toggle) == "function" then
				pcall(Window.Toggle, Window)
			end
		end
	end,
})

addButton(SettingsTab, {
	Title = "Test Notification",
	Desc = "Sends a test Rayfield Gen2 Toast notification.",
	Callback = function()
		notify("Universal Boost Hub", "Notifications are working properly.", 4)
	end,
})

addSection(SettingsTab, "Reset & Unload")

addButton(SettingsTab, {
	Title = "Restore Defaults",
	Desc = "Resets movement stats, lighting, animations, and gravity.",
	Callback = function()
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

addButton(SettingsTab, {
	Title = "Unload Hub",
	Desc = "Stops loops, cleans up instances, and destroys the UI.",
	Callback = function()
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

		for _, inst in ipairs(shaderInstances) do
			pcall(function()
				inst:Destroy()
			end)
		end
		table.clear(shaderInstances)

		for i = #bots, 1, -1 do
			if bots[i] and bots[i].model then
				pcall(function()
					bots[i].model:Destroy()
				end)
			end
			table.remove(bots, i)
		end

		for name, conn in pairs(connections) do
			pcall(function()
				conn:Disconnect()
			end)
			connections[name] = nil
		end

		pcall(function()
			if espFolder then
				espFolder:Destroy()
			end
			if botFolder then
				botFolder:Destroy()
			end
			if Window and type(Window.Destroy) == "function" then
				Window:Destroy()
			elseif Rayfield and type(Rayfield.Destroy) == "function" then
				Rayfield:Destroy()
			end
		end)
	end,
})

notify("Boost Hub", "Loaded successfully (Rayfield Gen2).", 4)
