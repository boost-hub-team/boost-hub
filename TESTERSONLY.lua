local WindowUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/boost-hub-team/window-ui/refs/heads/main/loader.lua"))()
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local mouse = localPlayer:GetMouse()

local HttpService = game:GetService("HttpService")

-- Key system (Panda Auth, service "boosthub") runs inside WindowCreate before the menu appears.
-- If the key window is closed without a valid key, the script stops here.
local UIWindow = WindowUI.WindowCreate({
	Title = "Boost Hub | by xeavz",
	Size = UDim2.fromOffset(580, 440),
	Theme = "Dark",
	ToggleKey = Enum.KeyCode.K,
	KeySystem = true,
	KeyTitle = "Boost Hub - Key System",
	KeyText = "Enter your Boost Hub key to continue. Press Get Key to copy the key link.",
	SaveKey = true,
	KeyFile = "BoostHub_Key.txt",
	PandaAuth = { Service = "boosthub" },
})

----------------------------------------------------------------------
-- Settings saving (auto save and auto load)
----------------------------------------------------------------------
local CONFIG_FILE = "BoostHub_ControlBots.json"
local savedConfig = {}
pcall(function()
	if isfile and readfile and isfile(CONFIG_FILE) then
		local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
		if type(decoded) == "table" then
			savedConfig = decoded
		end
	end
end)

local saveQueued = false
local function saveConfig()
	if saveQueued or not writefile then return end
	saveQueued = true
	task.delay(1, function()
		saveQueued = false
		pcall(function()
			writefile(CONFIG_FILE, HttpService:JSONEncode(savedConfig))
		end)
	end)
end

-- Saved values are applied once at the very end of the script, after every function exists
local pendingApply = {}
local function applySavedConfig()
	for _, fn in ipairs(pendingApply) do
		pcall(fn)
	end
	table.clear(pendingApply)
end

----------------------------------------------------------------------
-- Adapter on top of WindowUI so the rest of the script stays unchanged
----------------------------------------------------------------------
local TabAdapter = {}
TabAdapter.__index = TabAdapter

local function buttonWidth(text)
	return math.clamp(#tostring(text) * 8 + 28, 150, 360)
end

function TabAdapter:CreateButton(o)
	return self.tab:CreateButton(o.name, o.callback, buttonWidth(o.name))
end

function TabAdapter:CreateToggle(o)
	local flag = o.flag
	local function cb(state)
		if flag then
			savedConfig[flag] = state
			saveConfig()
		end
		if o.callback then
			o.callback(state)
		end
	end
	local obj = self.tab:CreateToggle(o.name, false, cb)
	local want = o.currentValue and true or false
	if flag and type(savedConfig[flag]) == "boolean" then
		want = savedConfig[flag]
	end
	if want then
		table.insert(pendingApply, function()
			obj:Set(true)
		end)
	end
	return obj
end

function TabAdapter:CreateSlider(o)
	local min, max = o.range[1], o.range[2]
	local inc = o.increment or 1
	local flag = o.flag
	local default = math.clamp(o.currentValue or min, min, max)
	local obj
	local function snap(v)
		return math.clamp(math.floor(v / inc + 0.5) * inc, min, max)
	end
	local function cb(v)
		local s = snap(v)
		if inc > 1 and obj and s ~= v then
			obj:Set(s)
		end
		if flag then
			savedConfig[flag] = s
			saveConfig()
		end
		if o.callback then
			o.callback(s)
		end
	end
	obj = self.tab:CreateSlider(o.name, min, max, default, cb)
	local start = default
	if flag and type(savedConfig[flag]) == "number" then
		start = snap(savedConfig[flag])
	end
	table.insert(pendingApply, function()
		obj:Set(start)
		if o.callback then
			o.callback(start)
		end
	end)
	return obj
end

local DROPDOWN_PLACEHOLDER = "Select..."

local function sameList(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i] ~= b[i] then return false end
	end
	return true
end

function TabAdapter:CreateDropdown(o)
	local flag = o.flag
	local wrapper = { Current = nil, Options = {} }
	local ctrl

	local function choose(opt)
		wrapper.Current = opt
		if flag then
			savedConfig[flag] = opt
			saveConfig()
		end
		if o.callback then
			o.callback(opt)
		end
	end

	local function build(options, selected)
		wrapper.Options = options
		ctrl = self.tab:CreateDropdown(o.name, options, selected or DROPDOWN_PLACEHOLDER, choose)
		wrapper.Instance = ctrl.Instance
	end

	local start = o.currentOption
	if type(start) == "table" then start = start[1] end
	wrapper.Current = start
	build(o.options or {}, start)

	local function contains(list, v)
		for _, x in ipairs(list) do
			if x == v then return true end
		end
		return false
	end

	-- WindowUI dropdowns have a fixed list, so a refresh rebuilds the row in place (only if the list changed)
	function wrapper:Refresh(names)
		names = names or {}
		if sameList(names, wrapper.Options) then return end
		local old = ctrl.Instance
		local order = old and old.LayoutOrder or 0
		if old then old:Destroy() end
		if wrapper.Current and not contains(names, wrapper.Current) then
			wrapper.Current = nil
		end
		build(names, wrapper.Current)
		if ctrl.Instance then
			ctrl.Instance.LayoutOrder = order
		end
	end

	function wrapper:Set(v)
		if type(v) == "table" then v = v[1] end
		if v and contains(wrapper.Options, v) then
			wrapper.Current = v
			ctrl:Set(v)
		end
	end

	function wrapper:Get()
		return wrapper.Current
	end

	if flag and type(savedConfig[flag]) == "string" then
		local saved = savedConfig[flag]
		table.insert(pendingApply, function()
			if contains(wrapper.Options, saved) then
				wrapper:Set(saved)
				choose(saved)
			end
		end)
	end
	return wrapper
end

local Window = {}
function Window:CreateTab(o)
	return setmetatable({ tab = UIWindow:CreateTab(o.name) }, TabAdapter)
end

local function notify(title, content, duration)
	local text = tostring(content or "")
	local lower = text:lower()
	local kind = "Info"
	if lower:find("not detected") or lower:find("not found") or lower:find("stopped") or lower:find("select ") then
		kind = "Warning"
	end
	pcall(function()
		WindowUI.Notify({ Title = title, Text = text, Duration = duration or 3, Icon = kind })
	end)
end

local lastSimRadiusSet = -math.huge
local lastClaimed = setmetatable({}, { __mode = "k" })
local function claimNetworkOwnership(model)
	local now = os.clock()
	-- simulation radius only needs setting occasionally, not on every call
	if now - lastSimRadiusSet > 2 then
		lastSimRadiusSet = now
		if type(sethiddenproperty) == "function" then
			pcall(function() sethiddenproperty(localPlayer, "SimulationRadius", math.huge) end)
		elseif type(setsimulationradius) == "function" then
			pcall(function() setsimulationradius(math.huge) end)
		end
	end
	if type(sethiddenproperty) == "function" and model then
		-- per-model throttle: don't walk every part of the same bot several times a second
		local last = lastClaimed[model]
		if last and now - last < 1.5 then return end
		lastClaimed[model] = now
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and not part.Anchored then
				pcall(function()
					sethiddenproperty(part, "NetworkOwner", localPlayer)
				end)
			end
		end
	end
end

local function setupHumanoid(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
end

localPlayer.CharacterAdded:Connect(setupHumanoid)
if localPlayer.Character then
	setupHumanoid(localPlayer.Character)
end

claimNetworkOwnership(nil)

local itemFolder = Workspace:FindFirstChild("ItemFolder") or Workspace:FindFirstChild("ItemFolder1")
if not itemFolder then
	for _, child in pairs(Workspace:GetChildren()) do
		if string.match(child.Name, "%d") then
			itemFolder = child
			break
		end
	end
end
if itemFolder then
	itemFolder.Name = "ItemFolder1"
end

local ControlTab = Window:CreateTab({ name = "Control", icon = 0 })
local MainTab = Window:CreateTab({ name = "Main", icon = 0 })
local EspTab = Window:CreateTab({ name = "ESP", icon = 0 })
local PlayerTab = Window:CreateTab({ name = "Player", icon = 0 })
local TrollingTab = Window:CreateTab({ name = "Trolling", icon = 0 })
local QuestsTab = Window:CreateTab({ name = "Quests & Skins", icon = 0 })
local FarmTab = Window:CreateTab({ name = "Farming & Items", icon = 0 })
local DiscordTab = Window:CreateTab({ name = "Credits", icon = 0 })

local selectedNPC = nil
local npcMap = {}
local viewingNPC = nil
local controllingNPC = false
local controlledModel = nil
local controlBotMode = "Default"
local controlBotNoclipActive = false
local antiAnchorControlledBotActive = false
local piggySpeedChangerEnabled = false
local controlledPiggySpeed = 24
local savedBotCollisions = {}
local jumpGui = nil

local UNDERGROUND_OFFSET = 7
local originalProps = {}
local savedCharParts = {}
local originalCFrame = nil
local physicsConn = nil
local npcDiedConn = nil
local clientHealthConn = nil
local clickToControlEnabled = false

local playerBodyPos = nil
local playerBodyGyro = nil
local npcBodyVel = nil

-- Invisible Mode (Safe Void Anchor + Automatic Floor/Stair Grounded Map Shadow + Self-ESP) State
local invisibleModeActive = false
local invisSavedCFrame = nil
local invisShadowModel = nil
local invisShadowRoot = nil
local invisShadowHum = nil
local invisShadowCFrame = nil
local invisLoopConn = nil
local invisCameraConn = nil
local savedInvisCharParts = {}

-- Invisible Mode 2, Anti Stunners, Anti Black Hole Trap & Bunny Hop State
local invisibleMode2Active = false
local antiStunnersActive = false
local antiBlackHoleTrapActive = false
local forceBunnyHopActive = false

local blackHoleConns = {}
local blackHoleGen = 0

local function isBlackHoleTrap(inst)
	local n = inst.Name
	return n == "BlackHoleTrap" or n == "BlackHoleTrapScript"
end

local function destroyBlackHoleTrap(inst)
	pcall(function()
		if inst:IsA("Script") or inst:IsA("LocalScript") then
			inst.Disabled = true
		end
	end)
	pcall(function() inst:Destroy() end)
end

-- One chunked scan (yields so the game never freezes) - used once on enable and as a slow safety net
local function scanBlackHoleTraps()
	for _, root in ipairs({ Workspace, ReplicatedStorage, localPlayer }) do
		if root and root.Parent then
			local count = 0
			for _, desc in ipairs(root:GetDescendants()) do
				if isBlackHoleTrap(desc) then
					destroyBlackHoleTrap(desc)
				end
				count = count + 1
				if count % 1500 == 0 then
					task.wait()
				end
			end
		end
	end
end

local function stopBlackHoleWatch()
	for _, c in ipairs(blackHoleConns) do
		pcall(function() c:Disconnect() end)
	end
	table.clear(blackHoleConns)
end

local function startBlackHoleWatch()
	stopBlackHoleWatch()
	for _, root in ipairs({ Workspace, ReplicatedStorage, localPlayer }) do
		if root then
			table.insert(blackHoleConns, root.DescendantAdded:Connect(function(inst)
				if isBlackHoleTrap(inst) then
					destroyBlackHoleTrap(inst)
				end
			end))
		end
	end
end

local function getOwnCharacter()
	return localPlayer.Character
end

local function getOwnHumanoid()
	local char = getOwnCharacter()
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getOwnRootPart()
	local char = getOwnCharacter()
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function getEffectiveAnchorPosition()
	if invisibleModeActive and invisShadowCFrame then
		return invisShadowCFrame.Position
	end
	local hrp = getOwnRootPart()
	return hrp and hrp.Position or nil
end

local function isActualPiggyPlayer()
	if controllingNPC then return false end
	local char = getOwnCharacter()
	local hum = getOwnHumanoid()
	local hrp = getOwnRootPart()
	if not (char and hum and hrp and hum.Health > 0) then return false end
	if char:FindFirstChild("Enemy") then
		return true
	end
	local piggyFolder = Workspace:FindFirstChild("PiggyNPC")
	if piggyFolder and char:IsDescendantOf(piggyFolder) then
		return true
	end
	return false
end

local function isPiggyBotModel(obj)
	if not obj or not obj:IsA("Model") then return false end
	if Players:GetPlayerFromCharacter(obj) or obj == localPlayer.Character then return false end
	local hum = obj:FindFirstChildOfClass("Humanoid")
	local hrp = obj:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp and hum.Health > 0) then return false end
	if obj:FindFirstChild("ToolRequired") then return false end
	if obj:FindFirstChild("Enemy") or (obj.Parent and obj.Parent.Name == "PiggyNPC") then
		return true
	end
	return false
end

local function isFriendlyBotModel(obj)
	if not obj or not obj:IsA("Model") then return false end
	if Players:GetPlayerFromCharacter(obj) or obj == localPlayer.Character then return false end
	local hum = obj:FindFirstChildOfClass("Humanoid")
	local hrp = obj:FindFirstChild("HumanoidRootPart")
	if not (hum and hrp and hum.Health > 0) then return false end
	if obj:FindFirstChild("ToolRequired") then
		return true
	end
	return false
end

-- Every model that owns a Humanoid is tracked via events, so finding bots no longer
-- means walking the entire Workspace each time.
local humanoidModels = {}
local botCache = { t = -math.huge, piggy = {}, friendly = {} }
local BOT_CACHE_TTL = 0.25

local function trackHumanoid(inst)
	if inst:IsA("Humanoid") then
		local m = inst.Parent
		if m and m:IsA("Model") then
			humanoidModels[m] = true
		end
	end
end

task.spawn(function()
	Workspace.DescendantAdded:Connect(function(inst)
		if inst.ClassName == "Humanoid" then
			task.defer(trackHumanoid, inst)
		end
	end)
	local count = 0
	for _, inst in ipairs(Workspace:GetDescendants()) do
		trackHumanoid(inst)
		count = count + 1
		if count % 2000 == 0 then
			task.wait()
		end
	end
end)

local function refreshBotCache()
	local now = os.clock()
	if now - botCache.t < BOT_CACHE_TTL then return end
	botCache.t = now
	local piggy, friendly = {}, {}
	for model in pairs(humanoidModels) do
		if not model.Parent or not model:IsDescendantOf(Workspace) then
			humanoidModels[model] = nil
		elseif isPiggyBotModel(model) then
			piggy[#piggy + 1] = model
		elseif isFriendlyBotModel(model) then
			friendly[#friendly + 1] = model
		end
	end
	botCache.piggy = piggy
	botCache.friendly = friendly
end

local function getAllPiggyBots()
	refreshBotCache()
	return botCache.piggy
end

local function getAllFriendlyBots()
	refreshBotCache()
	return botCache.friendly
end

local function punchAwayBot(botModel, forceStrength)
	if not botModel or not botModel.Parent then return end
	local hrp = botModel:FindFirstChild("HumanoidRootPart")
	local hum = botModel:FindFirstChildOfClass("Humanoid")
	local originPos = getEffectiveAnchorPosition()
	if not hrp then return end

	claimNetworkOwnership(botModel)
	if hrp.Anchored then
		hrp.Anchored = false
	end
	if hum then
		hum.PlatformStand = false
	end

	local pushDir
	if originPos then
		local flatDiff = Vector3.new(hrp.Position.X - originPos.X, 0, hrp.Position.Z - originPos.Z)
		pushDir = flatDiff.Magnitude > 0.01 and flatDiff.Unit or hrp.CFrame.LookVector
	else
		pushDir = hrp.CFrame.LookVector
	end

	local speed = forceStrength or 110
	local knockVel = (pushDir * speed) + Vector3.new(0, 45, 0)
	hrp.AssemblyLinearVelocity = knockVel
	hrp.AssemblyAngularVelocity = Vector3.new(math.random(-15, 15), math.random(-25, 25), math.random(-15, 15))

	local bv = Instance.new("BodyVelocity")
	bv.Name = "BoostHub_AntiStunnerImpulse"
	bv.MaxForce = Vector3.new(1e7, 1e7, 1e7)
	bv.Velocity = knockVel
	bv.Parent = hrp
	task.delay(0.2, function()
		if bv and bv.Parent then
			pcall(function() bv:Destroy() end)
		end
	end)
end

local function forceBotJumpOnce(botModel)
	if not botModel or not botModel.Parent then return end
	local hum = botModel:FindFirstChildOfClass("Humanoid")
	local hrp = botModel:FindFirstChild("HumanoidRootPart")
	if hum and hum.Health > 0 and hrp then
		claimNetworkOwnership(botModel)
		if hrp.Anchored then
			hrp.Anchored = false
		end
		hum.PlatformStand = false
		hum.Jump = true
		pcall(function()
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end)
		local jumpVel = (hum.JumpPower and hum.JumpPower > 0) and hum.JumpPower or 52
		local curVel = hrp.AssemblyLinearVelocity
		if math.abs(curVel.Y) < 6 then
			hrp.AssemblyLinearVelocity = Vector3.new(curVel.X, math.max(curVel.Y, jumpVel), curVel.Z)
		end
	end
end

local function restoreBotCollisions(model)
	if not model then return end
	for part, prevCollide in pairs(savedBotCollisions) do
		if part and part.Parent and part:IsDescendantOf(model) then
			pcall(function() part.CanCollide = prevCollide end)
		end
		savedBotCollisions[part] = nil
	end
end

local function applyControlledBotNoclip(model, enabled)
	if not model or not model.Parent then return end
	if enabled then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				if savedBotCollisions[desc] == nil then
					savedBotCollisions[desc] = desc.CanCollide
				end
				desc.CanCollide = false
			end
		end
	else
		restoreBotCollisions(model)
	end
end

local function isBotChasingSomeone(botModel, botHum, botHrp)
	if not (botModel and botHum and botHrp) then return false end
	local ownRoot = getOwnRootPart()
	if botHum.TargetPoint and botHum.TargetPoint.Magnitude > 0.01 then
		local targetDist = (botHum.TargetPoint - botHrp.Position).Magnitude
		if targetDist > 1.5 and targetDist < 90 then
			return true
		end
	end
	if botHum.MoveDirection.Magnitude > 0.35 then
		local moveTarget = botHrp.Position + (botHum.MoveDirection.Unit * 12)
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= localPlayer and plr.Character then
				local pRoot = plr.Character:FindFirstChild("HumanoidRootPart")
				local pHum = plr.Character:FindFirstChildOfClass("Humanoid")
				if pRoot and pHum and pHum.Health > 0 and not plr.Character:FindFirstChild("Enemy") then
					if (pRoot.Position - moveTarget).Magnitude < 18 or (pRoot.Position - botHrp.Position).Magnitude < 14 then
						return true
					end
				end
			end
		end
		if ownRoot and (ownRoot.Position - moveTarget).Magnitude < 12 then
			return false
		end
	end
	return false
end

local function getAliveSurvivors()
	local survivors = {}
	local mainSpawn = Workspace:FindFirstChild("GameFolder") and Workspace.GameFolder:FindFirstChild("MainSpawn")
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer and plr.Character then
			local char = plr.Character
			local hum = char:FindFirstChildOfClass("Humanoid")
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and hrp and not char:FindFirstChild("Enemy") and not char:FindFirstChild("Traitor") then
				local distFromSpawn = mainSpawn and (hrp.Position - mainSpawn.Position).Magnitude or 999
				if distFromSpawn >= 20 then
					table.insert(survivors, char)
				end
			end
		end
	end
	return survivors
end

local function setRealCharacterInvisibleLocally(char, hidden)
	if not char then return end
	if hidden then
		table.clear(savedInvisCharParts)
		for _, inst in ipairs(char:GetDescendants()) do
			pcall(function()
				if inst:IsA("BasePart") then
					savedInvisCharParts[inst] = { inst.Transparency, inst.CanCollide, inst.CanTouch, inst.LocalTransparencyModifier }
					inst.Transparency = 1
					inst.LocalTransparencyModifier = 1
					if inst.Name ~= "HumanoidRootPart" then
						inst.CanCollide = false
						inst.CanTouch = false
					end
				elseif inst:IsA("Decal") or inst:IsA("Texture") then
					savedInvisCharParts[inst] = { inst.Transparency }
					inst.Transparency = 1
				elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
					savedInvisCharParts[inst] = { inst.Enabled }
					inst.Enabled = false
				end
			end)
		end
	else
		for inst, data in pairs(savedInvisCharParts) do
			if inst and inst.Parent then
				pcall(function()
					if inst:IsA("BasePart") then
						inst.Transparency = data[1]
						inst.CanCollide = data[2]
						inst.CanTouch = data[3]
						inst.LocalTransparencyModifier = data[4] or 0
					elseif inst:IsA("Decal") or inst:IsA("Texture") then
						inst.Transparency = data[1]
					elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
						inst.Enabled = data[1]
					end
				end)
			end
		end
		table.clear(savedInvisCharParts)
	end
end

local function destroyShadowModel()
	if invisLoopConn then
		invisLoopConn:Disconnect()
		invisLoopConn = nil
	end
	if invisCameraConn then
		invisCameraConn:Disconnect()
		invisCameraConn = nil
	end
	if invisShadowModel and invisShadowModel.Parent then
		pcall(function() invisShadowModel:Destroy() end)
	end
	invisShadowModel = nil
	invisShadowRoot = nil
	invisShadowHum = nil
	invisShadowCFrame = nil
end

local function createClientShadow(startCFrame)
	destroyShadowModel()
	local shadowModel = Instance.new("Model")
	shadowModel.Name = "BoostHub_ClientShadow"

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.Transparency = 0.65
	root.Material = Enum.Material.Neon
	root.Color = Color3.fromRGB(0, 145, 255)
	root.CFrame = startCFrame
	root.Parent = shadowModel

	local torso = Instance.new("Part")
	torso.Name = "Torso"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Anchored = true
	torso.CanCollide = false
	torso.CanTouch = false
	torso.Transparency = 0.6
	torso.Material = Enum.Material.SmoothPlastic
	torso.Color = Color3.fromRGB(20, 25, 36)
	torso.CFrame = startCFrame
	torso.Parent = shadowModel

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.25, 1.25, 1.25)
	head.Anchored = true
	head.CanCollide = false
	head.CanTouch = false
	head.Transparency = 0.55
	head.Material = Enum.Material.SmoothPlastic
	head.Color = Color3.fromRGB(35, 45, 65)
	head.CFrame = startCFrame * CFrame.new(0, 1.65, 0)
	head.Parent = shadowModel

	local shadowHum = Instance.new("Humanoid")
	shadowHum.Name = "ShadowHumanoid"
	shadowHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	shadowHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	shadowHum.Parent = shadowModel

	shadowModel.PrimaryPart = root
	shadowModel.Parent = Workspace

	local hl = Instance.new("Highlight")
	hl.Name = "BoostHub_SelfShadowESP"
	hl.Adornee = shadowModel
	hl.FillColor = Color3.fromRGB(0, 175, 255)
	hl.FillTransparency = 0.65
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.OutlineTransparency = 0
	hl.Parent = shadowModel

	invisShadowModel = shadowModel
	invisShadowRoot = root
	invisShadowHum = shadowHum
	invisShadowCFrame = startCFrame

	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = shadowHum
	end

	invisCameraConn = RunService.RenderStepped:Connect(function()
		if not invisibleModeActive or not invisShadowHum or not invisShadowHum.Parent then return end
		local curCam = Workspace.CurrentCamera
		if curCam and curCam.CameraSubject ~= invisShadowHum then
			curCam.CameraType = Enum.CameraType.Custom
			curCam.CameraSubject = invisShadowHum
		end
	end)
end

local function setInvisibleMode(enabled)
	local char = getOwnCharacter()
	local hum = getOwnHumanoid()
	local hrp = getOwnRootPart()

	if enabled then
		if not (char and hum and hrp) then
			notify("Invisible Mode", "Character or HumanoidRootPart not found.", 3)
			return
		end
		if controllingNPC then
			notify("Invisible Mode", "Release bot control before activating Invisible Mode.", 3)
			return
		end

		invisSavedCFrame = hrp.CFrame
		setRealCharacterInvisibleLocally(char, true)
		createClientShadow(invisSavedCFrame)

		local voidPos = Vector3.new(invisSavedCFrame.Position.X, 5000, invisSavedCFrame.Position.Z)
		hrp.Anchored = false
		hrp.CFrame = CFrame.new(voidPos)
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.Anchored = true
		hum.PlatformStand = true

		invisibleModeActive = true

		local controlModule
		pcall(function()
			controlModule = require(localPlayer.PlayerScripts:WaitForChild("PlayerModule"):WaitForChild("ControlModule"))
		end)

		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude

		invisLoopConn = RunService.Heartbeat:Connect(function(dt)
			if not invisibleModeActive then return end
			local curChar = getOwnCharacter()
			local curHum = getOwnHumanoid()
			local curHrp = getOwnRootPart()
			if not (curChar and curHum and curHrp and invisShadowCFrame) then return end

			curHrp.Anchored = true
			curHrp.AssemblyLinearVelocity = Vector3.zero
			curHrp.AssemblyAngularVelocity = Vector3.zero
			curHrp.CFrame = CFrame.new(invisShadowCFrame.Position.X, 5000, invisShadowCFrame.Position.Z)

			local cam = Workspace.CurrentCamera
			local moveVec = Vector3.zero
			if controlModule then
				local ok, rawVec = pcall(function() return controlModule:GetMoveVector() end)
				if ok and rawVec and rawVec.Magnitude > 0.02 then
					moveVec = rawVec
				end
			end

			local speed = (curHum.WalkSpeed and curHum.WalkSpeed > 0) and curHum.WalkSpeed or 16
			local nextPos = invisShadowCFrame.Position
			local lookDir = invisShadowCFrame.LookVector

			if cam and moveVec.Magnitude > 0.05 then
				local look = cam.CFrame.LookVector
				local right = cam.CFrame.RightVector
				local flatLook = Vector3.new(look.X, 0, look.Z)
				local flatRight = Vector3.new(right.X, 0, right.Z)
				flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
				flatRight = flatRight.Magnitude > 0.01 and flatRight.Unit or Vector3.new(1, 0, 0)

				local worldDir = (flatRight * moveVec.X) - (flatLook * moveVec.Z)
				if worldDir.Magnitude > 0.05 then
					lookDir = Vector3.new(worldDir.X, 0, worldDir.Z).Unit
					nextPos = nextPos + (lookDir * speed * dt)
				end
			end

			local excludeList = { curChar }
			if invisShadowModel then
				table.insert(excludeList, invisShadowModel)
			end
			rayParams.FilterDescendantsInstances = excludeList

			local targetY = nextPos.Y
			local downHit = Workspace:Raycast(Vector3.new(nextPos.X, nextPos.Y + 4.5, nextPos.Z), Vector3.new(0, -40, 0), rayParams)
			if downHit and downHit.Instance and downHit.Instance.CanCollide then
				local groundY = downHit.Position.Y + 3
				local snapRate = groundY < nextPos.Y and 16 or 24
				targetY = nextPos.Y + ((groundY - nextPos.Y) * math.clamp(dt * snapRate, 0, 1))
			end

			local finalPos = Vector3.new(nextPos.X, targetY, nextPos.Z)
			invisShadowCFrame = CFrame.lookAt(finalPos, Vector3.new(finalPos.X + lookDir.X, finalPos.Y, finalPos.Z + lookDir.Z))

			if invisShadowRoot and invisShadowRoot.Parent and invisShadowModel and invisShadowModel.Parent then
				invisShadowRoot.CFrame = invisShadowCFrame
				local torso = invisShadowModel:FindFirstChild("Torso")
				local head = invisShadowModel:FindFirstChild("Head")
				if torso then torso.CFrame = invisShadowCFrame end
				if head then head.CFrame = invisShadowCFrame * CFrame.new(0, 1.65, 0) end
			end
		end)
	else
		invisibleModeActive = false
		local restoreCF = invisShadowCFrame or invisSavedCFrame
		destroyShadowModel()

		if hum then
			hum.PlatformStand = false
			hum.AutoRotate = true
		end
		if hrp and hrp.Parent then
			hrp.Anchored = false
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			if restoreCF then
				hrp.CFrame = restoreCF + Vector3.new(0, 2, 0)
			end
		end
		setRealCharacterInvisibleLocally(char, false)
		invisSavedCFrame = nil

		local cam = Workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			if hum then
				cam.CameraSubject = hum
			elseif hrp then
				cam.CameraSubject = hrp
			end
		end
	end
end

local function saveOriginalProp(inst, prop, val)
	originalProps[inst] = originalProps[inst] or {}
	if originalProps[inst][prop] == nil then
		originalProps[inst][prop] = val
	end
end

local function clearControllerForces()
	if playerBodyPos then
		pcall(function() playerBodyPos:Destroy() end)
		playerBodyPos = nil
	end
	if playerBodyGyro then
		pcall(function() playerBodyGyro:Destroy() end)
		playerBodyGyro = nil
	end
	if npcBodyVel then
		pcall(function() npcBodyVel:Destroy() end)
		npcBodyVel = nil
	end
end

local function setOwnCharacterHidden(hidden)
	local char = getOwnCharacter()
	if not char then return end
	if hidden then
		table.clear(savedCharParts)
		for _, inst in ipairs(char:GetDescendants()) do
			pcall(function()
				if inst:IsA("BasePart") then
					savedCharParts[inst] = { inst.Transparency, inst.CanCollide, inst.CanTouch }
					inst.Transparency = 1
					inst.CanCollide = false
					inst.CanTouch = false
				elseif inst:IsA("Decal") or inst:IsA("Texture") then
					savedCharParts[inst] = { inst.Transparency }
					inst.Transparency = 1
				elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
					savedCharParts[inst] = { inst.Enabled }
					inst.Enabled = false
				end
			end)
		end
	else
		for inst, data in pairs(savedCharParts) do
			if inst and inst.Parent then
				pcall(function()
					if inst:IsA("BasePart") then
						inst.Transparency = data[1]
						inst.CanCollide = data[2]
						inst.CanTouch = data[3]
					elseif inst:IsA("Decal") or inst:IsA("Texture") then
						inst.Transparency = data[1]
					elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
						inst.Enabled = data[1]
					end
				end)
			end
		end
		table.clear(savedCharParts)
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = true
				part.CanTouch = true
			end
		end
	end
end

local function resetCameraToPlayer()
	local char = getOwnCharacter()
	local hum = getOwnHumanoid()
	local hrp = getOwnRootPart()

	local cam = Workspace.CurrentCamera
	if not cam then
		cam = Workspace:FindFirstChildOfClass("Camera")
	end
	if not cam then return end

	cam.CameraType = Enum.CameraType.Custom
	if hum and hum.Parent then
		hum.PlatformStand = false
		hum.AutoRotate = true
		cam.CameraSubject = hum
	elseif hrp and hrp.Parent then
		cam.CameraSubject = hrp
	elseif char then
		local fallbackHum = char:FindFirstChildOfClass("Humanoid")
		if fallbackHum then
			cam.CameraSubject = fallbackHum
		end
	end
end

local function forceCameraSnapBack()
	for _, delayTime in ipairs({ 0, 0.03, 0.1, 0.25, 0.5 }) do
		task.delay(delayTime, function()
			if controllingNPC or viewingNPC or invisibleModeActive then return end
			resetCameraToPlayer()
		end)
	end
end

local function setCameraSubject(subject)
	local cam = Workspace.CurrentCamera
	if cam and subject then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = subject
	end
end

local npcHighlight = Instance.new("Highlight")
npcHighlight.FillTransparency = 1
npcHighlight.OutlineColor = Color3.fromRGB(255, 65, 65)
npcHighlight.Enabled = false

local function triggerBotJump()
	if not controllingNPC or not controlledModel then return end
	local npcHum = controlledModel:FindFirstChildOfClass("Humanoid")
	local npcRoot = npcHum and (npcHum.RootPart or controlledModel:FindFirstChild("HumanoidRootPart"))
	if npcHum and npcHum.Health > 0 then
		npcHum.Jump = true
		npcHum:ChangeState(Enum.HumanoidStateType.Jumping)
		if npcRoot then
			local jumpVel = (npcHum.JumpPower and npcHum.JumpPower > 0) and npcHum.JumpPower or 50
			local curVel = npcRoot.AssemblyLinearVelocity
			npcRoot.AssemblyLinearVelocity = Vector3.new(curVel.X, math.max(curVel.Y, jumpVel), curVel.Z)
		end
	end
end

local function ensureJumpGui()
	if jumpGui and jumpGui.Parent then return jumpGui end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("BoostHubBotJumpGui")
	if existing then existing:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "BoostHubBotJumpGui"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = playerGui

	local btn = Instance.new("TextButton")
	btn.Name = "JumpButton"
	btn.Size = UDim2.fromOffset(88, 88)
	btn.Position = UDim2.new(1, -118, 1, -165)
	btn.BackgroundColor3 = Color3.fromRGB(30, 32, 38)
	btn.BackgroundTransparency = 0.2
	btn.Text = "JUMP"
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 20
	btn.Font = Enum.Font.GothamBold
	btn.AutoButtonColor = true
	btn.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(90, 175, 255)
	stroke.Thickness = 2
	stroke.Parent = btn

	btn.Activated:Connect(triggerBotJump)
	btn.MouseButton1Down:Connect(triggerBotJump)

	jumpGui = gui
	return gui
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not controllingNPC then return end
	if input.KeyCode == Enum.KeyCode.Space then
		triggerBotJump()
	end
end)

local function stopControlling(restorePos)
	local prevControlledModel = controlledModel
	local wasControlling = controllingNPC
	controllingNPC = false
	controlledModel = nil

	if physicsConn then
		physicsConn:Disconnect()
		physicsConn = nil
	end
	if npcDiedConn then
		npcDiedConn:Disconnect()
		npcDiedConn = nil
	end
	if clientHealthConn then
		clientHealthConn:Disconnect()
		clientHealthConn = nil
	end

	restoreBotCollisions(prevControlledModel)
	clearControllerForces()

	npcHighlight.Enabled = false
	npcHighlight.Adornee = nil
	npcHighlight.Parent = nil

	if jumpGui then
		jumpGui.Enabled = false
	end

	for inst, props in pairs(originalProps) do
		if inst and inst.Parent then
			for prop, val in pairs(props) do
				pcall(function() inst[prop] = val end)
			end
		end
		originalProps[inst] = nil
	end

	local char = getOwnCharacter()
	local hum = getOwnHumanoid()
	local hrp = getOwnRootPart()

	setOwnCharacterHidden(false)

	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end

	if hrp and hrp.Parent then
		hrp.Anchored = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		if restorePos and originalCFrame then
			hrp.CFrame = originalCFrame + Vector3.new(0, 2, 0)
		else
			hrp.CFrame = hrp.CFrame + Vector3.new(0, UNDERGROUND_OFFSET + 3, 0)
		end
	end
	originalCFrame = nil

	if wasControlling then
		resetCameraToPlayer()
		forceCameraSnapBack()
	end
end

local function startControlling(npcModel)
	if controllingNPC then
		stopControlling(true)
	end
	if not npcModel or not npcModel.Parent then return end

	local npcHum = npcModel:FindFirstChildOfClass("Humanoid")
	local npcRoot = npcHum and (npcHum.RootPart or npcModel:FindFirstChild("HumanoidRootPart"))
	local char = getOwnCharacter()
	local hum = getOwnHumanoid()
	local hrp = getOwnRootPart()

	if not (npcHum and npcRoot and char and hum and hrp) then return end
	if Players:GetPlayerFromCharacter(npcModel) or npcModel == char then return end

	viewingNPC = nil
	controlledModel = npcModel
	originalCFrame = hrp.CFrame

	clearControllerForces()
	claimNetworkOwnership(npcModel)

	local baseSpeed = (npcHum.WalkSpeed and npcHum.WalkSpeed > 0) and npcHum.WalkSpeed or 16
	saveOriginalProp(npcHum, "WalkSpeed", npcHum.WalkSpeed)
	saveOriginalProp(npcHum, "AutoRotate", npcHum.AutoRotate)
	saveOriginalProp(npcHum, "PlatformStand", npcHum.PlatformStand)
	if piggySpeedChangerEnabled and isPiggyBotModel(npcModel) then
		npcHum.WalkSpeed = controlledPiggySpeed
	else
		npcHum.WalkSpeed = math.max(baseSpeed, 18)
	end
	npcHum.AutoRotate = true
	npcHum.PlatformStand = false

	for _, desc in ipairs(npcModel:GetDescendants()) do
		if desc:IsA("BodyPosition") or desc:IsA("BodyGyro") or desc:IsA("BodyVelocity") then
			pcall(function() desc:Destroy() end)
		elseif desc:IsA("BasePart") then
			if desc.Anchored then
				saveOriginalProp(desc, "Anchored", true)
				desc.Anchored = false
			end
		end
	end

	if controlBotNoclipActive then
		applyControlledBotNoclip(npcModel, true)
	end

	saveOriginalProp(hrp, "Anchored", hrp.Anchored)
	saveOriginalProp(hum, "PlatformStand", hum.PlatformStand)
	saveOriginalProp(hum, "AutoRotate", hum.AutoRotate)

	setOwnCharacterHidden(true)

	local underPos = npcRoot.Position - Vector3.new(0, UNDERGROUND_OFFSET, 0)
	hrp.Anchored = false
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(underPos)
	hum.PlatformStand = true
	hum.AutoRotate = false

	playerBodyPos = Instance.new("BodyPosition")
	playerBodyPos.Name = "BoostHub_UnderPos"
	playerBodyPos.MaxForce = Vector3.new(1e7, 1e7, 1e7)
	playerBodyPos.P = 5e4
	playerBodyPos.D = 1500
	playerBodyPos.Position = underPos
	playerBodyPos.Parent = hrp

	playerBodyGyro = Instance.new("BodyGyro")
	playerBodyGyro.Name = "BoostHub_UnderGyro"
	playerBodyGyro.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
	playerBodyGyro.P = 5e4
	playerBodyGyro.CFrame = npcRoot.CFrame
	playerBodyGyro.Parent = hrp

	npcBodyVel = Instance.new("BodyVelocity")
	npcBodyVel.Name = "BoostHub_BotMoveVel"
	npcBodyVel.MaxForce = Vector3.new(1e6, 0, 1e6)
	npcBodyVel.P = 1e4
	npcBodyVel.Velocity = Vector3.zero
	npcBodyVel.Parent = npcRoot

	npcHighlight.Adornee = npcModel
	npcHighlight.Parent = npcModel
	npcHighlight.Enabled = true

	npcDiedConn = npcHum.Died:Once(function()
		if controllingNPC then
			stopControlling(true)
		end
	end)

	local function keepAlive()
		if controllingNPC and hum then
			hum.Health = hum.MaxHealth
		end
	end
	clientHealthConn = hum.Changed:Connect(keepAlive)
	keepAlive()

	local gui = ensureJumpGui()
	gui.Enabled = (controlBotMode == "Default")

	setCameraSubject(npcHum)
	controllingNPC = true

	local controlModule
	pcall(function()
		controlModule = require(localPlayer.PlayerScripts:WaitForChild("PlayerModule"):WaitForChild("ControlModule"))
	end)

	local killerTargetChar = nil
	local lastKillerSwitch = 0

	physicsConn = RunService.Heartbeat:Connect(function()
		if not controllingNPC then return end

		local curChar = getOwnCharacter()
		local curHrp = getOwnRootPart()
		local curHum = getOwnHumanoid()

		if not npcModel or not npcModel.Parent or not npcRoot or not npcRoot.Parent or not npcHum or npcHum.Health <= 0 or not curChar or not curHrp or not curHrp.Parent or not curHum or curHum.Health <= 0 then
			stopControlling(true)
			return
		end

		claimNetworkOwnership(npcModel)

		if antiAnchorControlledBotActive and isPiggyBotModel(npcModel) then
			for _, desc in ipairs(npcModel:GetDescendants()) do
				if desc:IsA("BasePart") and desc.Anchored then
					desc.Anchored = false
				end
			end
		end

		if controlBotNoclipActive then
			applyControlledBotNoclip(npcModel, true)
		end

		local cam = Workspace.CurrentCamera
		if cam and cam.CameraSubject ~= npcHum then
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = npcHum
		end

		local targetUnderPos = npcRoot.Position - Vector3.new(0, UNDERGROUND_OFFSET, 0)
		curHum.PlatformStand = true
		curHrp.Anchored = false
		curHrp.AssemblyLinearVelocity = Vector3.zero
		curHrp.AssemblyAngularVelocity = Vector3.zero
		if playerBodyPos and playerBodyPos.Parent == curHrp then
			playerBodyPos.Position = targetUnderPos
		else
			curHrp.CFrame = CFrame.new(targetUnderPos)
		end
		if playerBodyGyro and playerBodyGyro.Parent == curHrp then
			playerBodyGyro.CFrame = npcRoot.CFrame
		end

		if controlBotMode == "Killer" then
			if jumpGui then
				jumpGui.Enabled = false
			end
			local survivors = getAliveSurvivors()
			if #survivors == 0 then
				npcHum:Move(Vector3.zero, false)
				if npcBodyVel and npcBodyVel.Parent == npcRoot then
					npcBodyVel.Velocity = Vector3.zero
				end
				stopControlling(true)
				return
			end

			local targetHum = killerTargetChar and killerTargetChar:FindFirstChildOfClass("Humanoid")
			local targetHrp = killerTargetChar and killerTargetChar:FindFirstChild("HumanoidRootPart")
			if not killerTargetChar or not killerTargetChar.Parent or not targetHum or targetHum.Health <= 0 or not targetHrp or (tick() - lastKillerSwitch) > 3 then
				killerTargetChar = survivors[1]
				lastKillerSwitch = tick()
				targetHrp = killerTargetChar:FindFirstChild("HumanoidRootPart")
			end

			if targetHrp then
				local frontPos = targetHrp.Position + (targetHrp.CFrame.LookVector * 2.5)
				npcRoot.AssemblyLinearVelocity = Vector3.zero
				npcRoot.AssemblyAngularVelocity = Vector3.zero
				npcRoot.CFrame = CFrame.lookAt(frontPos, Vector3.new(targetHrp.Position.X, frontPos.Y, targetHrp.Position.Z))
				npcHum:MoveTo(targetHrp.Position)
				if npcBodyVel and npcBodyVel.Parent == npcRoot then
					npcBodyVel.Velocity = Vector3.zero
				end
			end
			return
		end

		if jumpGui then
			jumpGui.Enabled = true
		end

		local moveVec = Vector3.zero
		if controlModule then
			local ok, rawVec = pcall(function() return controlModule:GetMoveVector() end)
			if ok and rawVec and rawVec.Magnitude > 0.02 then
				moveVec = rawVec
			end
		end
		if moveVec.Magnitude <= 0.02 and curHum.MoveDirection.Magnitude > 0.02 and cam then
			local md = curHum.MoveDirection
			local right = cam.CFrame.RightVector
			local look = cam.CFrame.LookVector
			local flatRight = Vector3.new(right.X, 0, right.Z)
			local flatLook = Vector3.new(look.X, 0, look.Z)
			if flatRight.Magnitude > 0.01 and flatLook.Magnitude > 0.01 then
				moveVec = Vector3.new(md:Dot(flatRight.Unit), 0, -md:Dot(flatLook.Unit))
			end
		end

		npcHum.PlatformStand = false
		npcHum.AutoRotate = true
		local activeSpeed
		if piggySpeedChangerEnabled and isPiggyBotModel(npcModel) then
			activeSpeed = controlledPiggySpeed
		else
			activeSpeed = (originalProps[npcHum] and originalProps[npcHum].WalkSpeed and originalProps[npcHum].WalkSpeed > 0) and originalProps[npcHum].WalkSpeed or 16
			activeSpeed = math.max(activeSpeed, 18)
		end
		npcHum.WalkSpeed = activeSpeed

		if cam and moveVec.Magnitude > 0.05 then
			local look = cam.CFrame.LookVector
			local right = cam.CFrame.RightVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local flatRight = Vector3.new(right.X, 0, right.Z)
			flatLook = flatLook.Magnitude > 0.01 and flatLook.Unit or Vector3.new(0, 0, -1)
			flatRight = flatRight.Magnitude > 0.01 and flatRight.Unit or Vector3.new(1, 0, 0)

			local worldDir = (flatRight * moveVec.X) - (flatLook * moveVec.Z)
			if worldDir.Magnitude > 0.05 then
				local unitDir = Vector3.new(worldDir.X, 0, worldDir.Z).Unit
				npcHum:Move(unitDir, false)
				npcHum:MoveTo(npcRoot.Position + unitDir * 12)
				if npcBodyVel and npcBodyVel.Parent == npcRoot then
					npcBodyVel.Velocity = unitDir * activeSpeed
				end
				local flatLookPt = Vector3.new(npcRoot.Position.X + unitDir.X, npcRoot.Position.Y, npcRoot.Position.Z + unitDir.Z)
				npcRoot.CFrame = CFrame.lookAt(npcRoot.Position, flatLookPt)
				return
			end
		end

		npcHum:Move(Vector3.zero, false)
		npcHum:MoveTo(npcRoot.Position)
		if npcBodyVel and npcBodyVel.Parent == npcRoot then
			npcBodyVel.Velocity = Vector3.zero
		end
	end)
end

local function getNPCList()
	local names, map = {}, {}
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if inst:IsA("Model") and not Players:GetPlayerFromCharacter(inst) then
			local hum = inst:FindFirstChildOfClass("Humanoid")
			local root = hum and (hum.RootPart or inst:FindFirstChild("HumanoidRootPart"))
			if hum and hum.Health > 0 and root then
				local label = inst.Name
				local count = 1
				while map[label] do
					count = count + 1
					label = inst.Name .. " (" .. count .. ")"
				end
				map[label] = inst
				table.insert(names, label)
			end
		end
	end
	table.sort(names)
	return names, map
end

local initialNames, initialMap = getNPCList()
npcMap = initialMap

local function resolveDropdownChoice(options)
	if type(options) == "table" then
		return options[1]
	end
	return options
end

local function updateDropdownOptions(dropdown, names)
	if not dropdown then return end
	pcall(function()
		if type(dropdown.Refresh) == "function" then
			dropdown:Refresh(names)
		elseif type(dropdown.SetValues) == "function" then
			dropdown:SetValues(names)
		elseif type(dropdown.Set) == "function" then
			dropdown:Set(names)
		end
	end)
end

local NPCDropdown = ControlTab:CreateDropdown({
	name = "Select Bot",
	options = initialNames,
	currentOption = nil,
	multipleOptions = false,
	flag = "SelectBotDropdown",
	callback = function(options)
		local choice = resolveDropdownChoice(options)
		selectedNPC = choice and npcMap[choice] or nil
	end,
})

ControlTab:CreateDropdown({
	name = "Control Mode",
	options = { "Default", "Killer" },
	currentOption = "Default",
	multipleOptions = false,
	flag = "ControlPiggyBotsModeDropdown",
	callback = function(options)
		local choice = resolveDropdownChoice(options)
		if choice == "Default" or choice == "Killer" then
			controlBotMode = choice
		end
	end,
})

ControlTab:CreateToggle({
	name = "Bot Noclip",
	currentValue = false,
	flag = "ControlledBotNoclipToggle",
	callback = function(Value)
		controlBotNoclipActive = Value
		if controllingNPC and controlledModel then
			applyControlledBotNoclip(controlledModel, Value)
		elseif not Value then
			restoreBotCollisions(controlledModel)
		end
	end,
})

ControlTab:CreateToggle({
	name = "Bot Anti Anchor",
	currentValue = false,
	flag = "AntiAnchorControlledPiggyToggle",
	callback = function(Value)
		antiAnchorControlledBotActive = Value
		if Value and controllingNPC and controlledModel and isPiggyBotModel(controlledModel) then
			for _, desc in ipairs(controlledModel:GetDescendants()) do
				if desc:IsA("BasePart") and desc.Anchored then
					desc.Anchored = false
				end
			end
		end
	end,
})

ControlTab:CreateToggle({
	name = "Bot Speed Changer",
	currentValue = false,
	flag = "PiggySpeedChangerToggle",
	callback = function(Value)
		piggySpeedChangerEnabled = Value
		if controllingNPC and controlledModel and isPiggyBotModel(controlledModel) then
			local hum = controlledModel:FindFirstChildOfClass("Humanoid")
			if hum then
				if Value then
					hum.WalkSpeed = controlledPiggySpeed
				elseif originalProps[hum] and originalProps[hum].WalkSpeed then
					hum.WalkSpeed = originalProps[hum].WalkSpeed
				end
			end
		end
	end,
})

ControlTab:CreateSlider({
	name = "Bot Speed",
	range = { 8, 100 },
	increment = 1,
	currentValue = 24,
	flag = "ControlledPiggySpeedSlider",
	callback = function(Value)
		controlledPiggySpeed = Value
	end,
})

task.spawn(function()
	while true do
		task.wait(5)
		local names, map = getNPCList()
		npcMap = map
		if selectedNPC and not selectedNPC.Parent then
			selectedNPC = nil
		end
		updateDropdownOptions(NPCDropdown, names)
	end
end)

ControlTab:CreateButton({
	name = "Control / Release",
	callback = function()
		if controllingNPC then
			stopControlling(true)
			return
		end
		if not selectedNPC or not selectedNPC.Parent then
			notify("Bot Controller", "Select a bot from the dropdown or tap one first.", 3)
			return
		end
		startControlling(selectedNPC)
	end,
})

ControlTab:CreateButton({
	name = "View / Unview",
	callback = function()
		if controllingNPC then
			notify("Bot Controller", "Release bot control before viewing.", 3)
			return
		end
		if viewingNPC then
			viewingNPC = nil
			resetCameraToPlayer()
			forceCameraSnapBack()
			return
		end
		if not selectedNPC or not selectedNPC.Parent then
			notify("Bot Controller", "Select a bot from the dropdown first.", 3)
			return
		end
		local hum = selectedNPC:FindFirstChildOfClass("Humanoid")
		if hum then
			viewingNPC = selectedNPC
			setCameraSubject(hum)
		end
	end,
})

ControlTab:CreateButton({
	name = "Bring Selected Bot",
	callback = function()
		if not selectedNPC or not selectedNPC.Parent then
			notify("Bot Controller", "Select a bot from the dropdown first.", 3)
			return
		end
		local ownHrp = getOwnRootPart()
		if not ownHrp then return end
		claimNetworkOwnership(selectedNPC)
		pcall(function()
			selectedNPC:PivotTo(ownHrp.CFrame * CFrame.new(0, 0, -5))
		end)
		local botHrp = selectedNPC:FindFirstChild("HumanoidRootPart")
		if botHrp then
			botHrp.AssemblyLinearVelocity = Vector3.zero
			botHrp.AssemblyAngularVelocity = Vector3.zero
		end
	end,
})

ControlTab:CreateToggle({
	name = "Click To Control",
	currentValue = false,
	flag = "ClickToControlToggle",
	callback = function(Value)
		clickToControlEnabled = Value
	end,
})

mouse.Button1Down:Connect(function()
	if not clickToControlEnabled then return end
	local target = mouse.Target
	if not target then return end

	local model = target
	while model and model ~= Workspace do
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum and (hum.RootPart or model:FindFirstChild("HumanoidRootPart")) and not Players:GetPlayerFromCharacter(model) then
			selectedNPC = model
			startControlling(model)
			break
		end
		model = model.Parent
	end
end)

MainTab:CreateButton({
	name = "Helper | LUFFY QUIT (@mr_ebay.)",
	callback = function()
		notify("Boost Hub", "This user helped to make Boost Hub", 4)
	end,
})

MainTab:CreateToggle({
	name = "Invisible Mode",
	currentValue = false,
	flag = "InvisibleModeToggle",
	callback = function(Value)
		setInvisibleMode(Value)
	end,
})

MainTab:CreateToggle({
	name = "Invisible Mode 2",
	currentValue = false,
	flag = "InvisibleMode2Toggle",
	callback = function(Value)
		invisibleMode2Active = Value
		if Value then
			task.spawn(function()
				while invisibleMode2Active do
					local anchorPos = getEffectiveAnchorPosition()
					if anchorPos then
						local survivors = getAliveSurvivors()
						local chosenSurvRoot = nil
						if #survivors > 0 then
							for _, sChar in ipairs(survivors) do
								local sRoot = sChar:FindFirstChild("HumanoidRootPart")
								if sRoot then
									chosenSurvRoot = sRoot
									break
								end
							end
						end

						for _, bot in ipairs(getAllPiggyBots()) do
							if bot ~= controlledModel then
								local bRoot = bot:FindFirstChild("HumanoidRootPart")
								local bHum = bot:FindFirstChildOfClass("Humanoid")
								if bRoot and bHum and bHum.Health > 0 then
									local distToMe = (bRoot.Position - anchorPos).Magnitude
									if distToMe <= 28 then
										claimNetworkOwnership(bot)
										if bRoot.Anchored then bRoot.Anchored = false end
										bHum.PlatformStand = false
										bHum.AutoRotate = true

										local awayFlat = Vector3.new(bRoot.Position.X - anchorPos.X, 0, bRoot.Position.Z - anchorPos.Z)
										local awayDir = awayFlat.Magnitude > 0.01 and awayFlat.Unit or Vector3.new(1, 0, 0)
										local goalPos
										if chosenSurvRoot then
											local toSurvFlat = Vector3.new(chosenSurvRoot.Position.X - bRoot.Position.X, 0, chosenSurvRoot.Position.Z - bRoot.Position.Z)
											local blendDir = toSurvFlat.Magnitude > 0.01 and ((awayDir * 0.45) + (toSurvFlat.Unit * 0.55)).Unit or awayDir
											goalPos = bRoot.Position + (blendDir * 18)
										else
											goalPos = bRoot.Position + (awayDir * 18)
										end

										local speed = math.max((bHum.WalkSpeed and bHum.WalkSpeed > 0) and bHum.WalkSpeed or 18, 18)
										bHum.WalkSpeed = speed
										bHum:MoveTo(goalPos)
										local stepDir = Vector3.new(goalPos.X - bRoot.Position.X, 0, goalPos.Z - bRoot.Position.Z)
										if stepDir.Magnitude > 0.05 then
											bRoot.AssemblyLinearVelocity = Vector3.new(stepDir.Unit.X * speed, bRoot.AssemblyLinearVelocity.Y, stepDir.Unit.Z * speed)
										end
									end
								end
							end
						end
					end
					task.wait(0.12)
				end
			end)
		end
	end,
})

MainTab:CreateToggle({
	name = "Anti Black Hole",
	currentValue = false,
	flag = "AntiBlackHoleTrapToggle",
	callback = function(Value)
		antiBlackHoleTrapActive = Value
		blackHoleGen = blackHoleGen + 1
		local myGen = blackHoleGen
		if Value then
			startBlackHoleWatch()
			task.spawn(function()
				while antiBlackHoleTrapActive and myGen == blackHoleGen do
					scanBlackHoleTraps()
					task.wait(8)
				end
			end)
		else
			stopBlackHoleWatch()
		end
	end,
})

MainTab:CreateToggle({
	name = "Anti Stunners",
	currentValue = false,
	flag = "AntiStunnersToggle",
	callback = function(Value)
		antiStunnersActive = Value
		if Value then
			task.spawn(function()
				while antiStunnersActive do
					if isActualPiggyPlayer() and not controllingNPC then
						local originPos = getEffectiveAnchorPosition()
						if originPos then
							for _, fBot in ipairs(getAllFriendlyBots()) do
								local fRoot = fBot:FindFirstChild("HumanoidRootPart")
								if fRoot and (fRoot.Position - originPos).Magnitude <= 9 then
									punchAwayBot(fBot, 115)
								end
							end
						end
					end
					task.wait(0.12)
				end
			end)
		end
	end,
})

local godMode1Active = false
MainTab:CreateToggle({
	name = "God Mode 1",
	currentValue = false,
	flag = "GodModePiggyBotsToggle",
	callback = function(Value)
		godMode1Active = Value
		if Value then
			task.spawn(function()
				while godMode1Active do
					for _, obj in ipairs(getAllPiggyBots()) do
						for _, er in ipairs(obj:GetDescendants()) do
							if er:IsA("TouchTransmitter") then
								er:Destroy()
							end
						end
					end
					task.wait(1)
				end
			end)
		end
	end,
})

local godMode2Active = false
MainTab:CreateToggle({
	name = "God Mode 2",
	currentValue = false,
	flag = "GodModeObjectsToggle",
	callback = function(Value)
		godMode2Active = Value
		if Value then
			task.spawn(function()
				while godMode2Active do
					local char = localPlayer.Character
					if char then
						for _, part in ipairs(char:GetChildren()) do
							if part:IsA("BasePart") then
								part.CanTouch = false
							end
						end
					end
					task.wait(1)
				end
			end)
		else
			local char = localPlayer.Character
			if char then
				for _, part in ipairs(char:GetChildren()) do
					if part:IsA("BasePart") then
						part.CanTouch = true
					end
				end
			end
		end
	end,
})

local godMode3Active = false
MainTab:CreateToggle({
	name = "God Mode 3",
	currentValue = false,
	flag = "GodModeStunnersToggle",
	callback = function(Value)
		godMode3Active = Value
		if Value then
			task.spawn(function()
				while godMode3Active do
					for _, obj in ipairs(getAllFriendlyBots()) do
						if obj:FindFirstChild("Enemy") then
							for _, er in ipairs(obj:GetDescendants()) do
								if er:IsA("TouchTransmitter") then
									er:Destroy()
								end
							end
						end
					end
					task.wait(1.5)
				end
			end)
		end
	end,
})

local godMode4Active = false
local GOD4_SAFE_RADIUS = 8
MainTab:CreateToggle({
	name = "God Mode 4",
	currentValue = false,
	flag = "GodMode4OrbitDefenseToggle",
	callback = function(Value)
		godMode4Active = Value
		if Value then
			local angle = 0
			task.spawn(function()
				while godMode4Active do
					angle = angle + 0.35
					local originPos = getEffectiveAnchorPosition()
					if originPos then
						local bots = getAllPiggyBots()
						local count = #bots
						for idx, bot in ipairs(bots) do
							if bot ~= controlledModel then
								local bRoot = bot:FindFirstChild("HumanoidRootPart")
								local bHum = bot:FindFirstChildOfClass("Humanoid")
								if bRoot and bHum and (bRoot.Position - originPos).Magnitude <= GOD4_SAFE_RADIUS then
									claimNetworkOwnership(bot)
									if bRoot.Anchored then bRoot.Anchored = false end
									bHum.PlatformStand = false
									bHum.AutoRotate = true
									local offsetAngle = angle + ((idx - 1) * ((math.pi * 2) / math.max(count, 1)))
									local orbitPos = Vector3.new(
										originPos.X + math.cos(offsetAngle) * GOD4_SAFE_RADIUS,
										originPos.Y,
										originPos.Z + math.sin(offsetAngle) * GOD4_SAFE_RADIUS
									)
									local tangent = Vector3.new(-math.sin(offsetAngle), 0, math.cos(offsetAngle))
									bRoot.AssemblyLinearVelocity = Vector3.new(tangent.X * 26, 0, tangent.Z * 26)
									bRoot.CFrame = CFrame.lookAt(orbitPos, Vector3.new(originPos.X, orbitPos.Y, originPos.Z))
									bHum:MoveTo(orbitPos)
								end
							end
						end
					end
					task.wait(0.05)
				end
			end)
		end
	end,
})

local disableTrapsActive = false
MainTab:CreateToggle({
	name = "Disable Traps",
	currentValue = false,
	flag = "DisableTrapsToggle",
	callback = function(Value)
		disableTrapsActive = Value
		if Value then
			task.spawn(function()
				while disableTrapsActive do
					local folder = Workspace:FindFirstChild("ItemFolder1")
					if folder then
						for _, item in pairs(folder:GetDescendants()) do
							if string.find(item.Name, "Trap") then
								for _, descendant in pairs(item:GetDescendants()) do
									if descendant:IsA("TouchTransmitter") then
										descendant:Destroy()
									end
								end
							end
						end
					end
					task.wait(0.5)
				end
			end)
		end
	end,
})

local disableCollisionActive = false
MainTab:CreateToggle({
	name = "No Vent Blocker",
	currentValue = false,
	flag = "DisableVentBlockerToggle",
	callback = function(Value)
		disableCollisionActive = Value
		if Value then
			task.spawn(function()
				while disableCollisionActive do
					local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
					if hrp and hrp:FindFirstChild("CrouchBlocker") then
						hrp:FindFirstChild("CrouchBlocker"):Destroy()
					end
					task.wait(2)
				end
			end)
		end
	end,
})

local piggyEspActive = false
EspTab:CreateToggle({
	name = "Piggy ESP",
	currentValue = false,
	flag = "PiggyEspToggle",
	callback = function(Value)
		piggyEspActive = Value
		if Value then
			task.spawn(function()
				while piggyEspActive do
					for _, obj in ipairs(Workspace:GetDescendants()) do
						if obj:FindFirstChild("Enemy") and obj:FindFirstChild("HumanoidRootPart") and not obj:FindFirstChild("CHICKEN2") and not obj:FindFirstChild("ToolRequired") and obj ~= localPlayer.Character then
							local old = obj:FindFirstChildOfClass("Highlight")
							if old and old.Name ~= "CHICKEN2" then old:Destroy() end

							local highlight = Instance.new("Highlight")
							highlight.Adornee = obj
							highlight.Name = "CHICKEN2"
							highlight.FillTransparency = 0.5
							highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
							highlight.OutlineTransparency = 0.5
							highlight.FillColor = (obj.Parent and obj.Parent.Name == "PiggyNPC") and Color3.fromRGB(0, 0, 255) or Color3.fromRGB(255, 0, 0)
							highlight.Parent = obj
						end
					end
					task.wait(1.5)
				end
			end)
		else
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj.Name == "CHICKEN2" then
					obj:Destroy()
				end
			end
		end
	end,
})

local survivorsEspActive = false
EspTab:CreateToggle({
	name = "Survivors ESP",
	currentValue = false,
	flag = "SurvivorsEspToggle",
	callback = function(Value)
		survivorsEspActive = Value
		if Value then
			task.spawn(function()
				while survivorsEspActive do
					local mainSpawn = Workspace:FindFirstChild("GameFolder") and Workspace.GameFolder:FindFirstChild("MainSpawn")
					for _, plr in ipairs(Players:GetPlayers()) do
						local char = plr.Character
						if plr ~= localPlayer and char and not char:FindFirstChild("Enemy") and not char:FindFirstChild("Traitor") then
							local hrp = char:FindFirstChild("HumanoidRootPart")
							local existing = char:FindFirstChild("SurvivorESP_HL")
							if hrp then
								local dist = mainSpawn and (hrp.Position - mainSpawn.Position).Magnitude or 999
								if dist >= 20 then
									if not existing then
										local highlight = Instance.new("Highlight")
										highlight.Name = "SurvivorESP_HL"
										highlight.FillColor = Color3.fromRGB(0, 255, 255)
										highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
										highlight.Parent = char
									end
								elseif existing then
									existing:Destroy()
								end
							end
						end
					end
					task.wait(1)
				end
			end)
		else
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character and plr.Character:FindFirstChild("SurvivorESP_HL") then
					plr.Character.SurvivorESP_HL:Destroy()
				end
			end
		end
	end,
})

local itemsEspActive = false
EspTab:CreateToggle({
	name = "Items ESP",
	currentValue = false,
	flag = "ItemsEspToggle",
	callback = function(Value)
		itemsEspActive = Value
		if Value then
			task.spawn(function()
				while itemsEspActive do
					local folder = Workspace:FindFirstChild("ItemFolder1")
					if folder then
						for _, item in pairs(folder:GetChildren()) do
							if item:IsA("BasePart") and item.Transparency ~= 1 and (item:FindFirstChildOfClass("ClickDetector") or item:FindFirstChildOfClass("ProximityPrompt")) then
								if not item:FindFirstChild("CHICKENOA2") or not item:FindFirstChild("CHICKENOA") then
									local billboard = Instance.new("BillboardGui")
									billboard.Size = UDim2.new(4, 0, 1.5, 0)
									billboard.AlwaysOnTop = true
									billboard.Adornee = item
									billboard.StudsOffset = Vector3.new(0, 3, 0)
									billboard.MaxDistance = 1000
									billboard.Name = "CHICKENOA2"
									billboard.Parent = item

									local textLabel = Instance.new("TextLabel")
									textLabel.Text = string.match(item.Name, "%d") and "Item" or item.Name
									textLabel.Size = UDim2.new(1, 0, 1, 0)
									textLabel.BackgroundTransparency = 1
									textLabel.Font = Enum.Font.SourceSansBold
									textLabel.TextColor3 = Color3.new(1, 1, 1)
									textLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
									textLabel.TextStrokeTransparency = 0.5
									textLabel.TextScaled = true
									textLabel.Parent = billboard

									local highlight = Instance.new("Highlight")
									highlight.Name = "CHICKENOA"
									local emitter = item:FindFirstChildOfClass("ParticleEmitter")
									highlight.FillColor = emitter and emitter.Color.Keypoints[1].Value or Color3.fromRGB(0, 255, 0)
									highlight.OutlineColor = Color3.new(1, 1, 1)
									highlight.FillTransparency = 0.6
									highlight.OutlineTransparency = 0.3
									highlight.Adornee = item
									highlight.Parent = item
								end
							end
						end
					end
					task.wait(1)
				end
			end)
		else
			local folder = Workspace:FindFirstChild("ItemFolder1")
			if folder then
				for _, item in pairs(folder:GetDescendants()) do
					if item.Name == "CHICKENOA" or item.Name == "CHICKENOA2" then
						item:Destroy()
					end
				end
			end
		end
	end,
})

local friendlyEspActive = false
EspTab:CreateToggle({
	name = "Friendly Bots ESP",
	currentValue = false,
	flag = "FriendlyBotsEspToggle",
	callback = function(Value)
		friendlyEspActive = Value
		if Value then
			task.spawn(function()
				while friendlyEspActive do
					for _, obj in ipairs(Workspace:GetDescendants()) do
						if obj:FindFirstChild("Enemy") and obj:FindFirstChild("HumanoidRootPart") and obj:FindFirstChild("ToolRequired") and not obj:FindFirstChild("CHICKEN") then
							local highlight = Instance.new("Highlight")
							highlight.Adornee = obj
							highlight.Name = "CHICKEN"
							highlight.FillColor = Color3.fromRGB(0, 255, 0)
							highlight.FillTransparency = 0.5
							highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
							highlight.OutlineTransparency = 0.5
							highlight.Parent = obj
						end
					end
					task.wait(1.5)
				end
			end)
		else
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj.Name == "CHICKEN" then
					obj:Destroy()
				end
			end
		end
	end,
})

local trapsEspActive = false
EspTab:CreateToggle({
	name = "Traps ESP",
	currentValue = false,
	flag = "TrapsEspToggle",
	callback = function(Value)
		trapsEspActive = Value
		if Value then
			task.spawn(function()
				while trapsEspActive do
					local folder = Workspace:FindFirstChild("ItemFolder1")
					if folder then
						for _, item in ipairs(folder:GetDescendants()) do
							if not item:FindFirstChild("CHICKEN4") and string.find(item.Name, "Trap") then
								local highlight = Instance.new("Highlight")
								highlight.Name = "CHICKEN4"
								highlight.FillTransparency = 0.5
								highlight.OutlineColor = Color3.fromRGB(0, 0, 0)
								highlight.OutlineTransparency = 0.5
								highlight.FillColor = Color3.fromRGB(255, 255, 255)
								highlight.Adornee = item
								highlight.Parent = item
							end
						end
					end
					task.wait(1.5)
				end
			end)
		else
			local folder = Workspace:FindFirstChild("ItemFolder1")
			if folder then
				for _, v in ipairs(folder:GetDescendants()) do
					if v.Name == "CHICKEN4" then
						v:Destroy()
					end
				end
			end
		end
	end,
})

local traitorEspActive = false
local traitorConns = {}
EspTab:CreateToggle({
	name = "Traitor ESP",
	currentValue = false,
	flag = "TraitorEspToggle",
	callback = function(Value)
		traitorEspActive = Value
		if Value then
			local function attachTraitorEsp(char, plr)
				if not char or char:FindFirstChild("TraitorESP_HL") then return end
				local hl = Instance.new("Highlight")
				hl.Name = "TraitorESP_HL"
				hl.Adornee = char
				hl.FillColor = Color3.fromRGB(255, 140, 0)
				hl.FillTransparency = 0.5
				hl.OutlineColor = Color3.fromRGB(255, 255, 255)
				hl.OutlineTransparency = 0.5
				hl.Parent = char

				local adornee = char.PrimaryPart or char:FindFirstChildWhichIsA("BasePart")
				if adornee then
					local bb = Instance.new("BillboardGui")
					bb.Name = "TraitorESP_BB"
					bb.Size = UDim2.new(0, 120, 0, 36)
					bb.AlwaysOnTop = true
					bb.StudsOffset = Vector3.new(0, 3.5, 0)
					bb.Adornee = adornee
					bb.Parent = char

					local lbl = Instance.new("TextLabel")
					lbl.Size = UDim2.new(1, 0, 1, 0)
					lbl.BackgroundTransparency = 1
					lbl.Text = plr.DisplayName
					lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
					lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
					lbl.TextStrokeTransparency = 0.5
					lbl.Font = Enum.Font.GothamBold
					lbl.TextSize = 14
					lbl.Parent = bb
				end
			end

			local function hookPlayer(plr)
				if traitorConns[plr] then return end
				traitorConns[plr] = plr.CharacterAdded:Connect(function(char)
					if not traitorEspActive then return end
					if char:FindFirstChild("Traitor") then
						attachTraitorEsp(char, plr)
					end
					char.ChildAdded:Connect(function(child)
						if traitorEspActive and child.Name == "Traitor" then
							attachTraitorEsp(char, plr)
						end
					end)
				end)
				if plr.Character then
					if plr.Character:FindFirstChild("Traitor") then
						attachTraitorEsp(plr.Character, plr)
					end
					plr.Character.ChildAdded:Connect(function(child)
						if traitorEspActive and child.Name == "Traitor" then
							attachTraitorEsp(plr.Character, plr)
						end
					end)
				end
			end

			for _, plr in ipairs(Players:GetPlayers()) do
				hookPlayer(plr)
			end
			traitorConns._added = Players.PlayerAdded:Connect(hookPlayer)
		else
			if traitorConns._added then
				traitorConns._added:Disconnect()
			end
			for k, conn in pairs(traitorConns) do
				if k ~= "_added" and conn and conn.Disconnect then
					conn:Disconnect()
				end
			end
			table.clear(traitorConns)

			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character then
					local hl = plr.Character:FindFirstChild("TraitorESP_HL")
					local bb = plr.Character:FindFirstChild("TraitorESP_BB")
					if hl then hl:Destroy() end
					if bb then bb:Destroy() end
				end
			end
		end
	end,
})

local IsOnMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local flyingActive = false
local flySpeed = 50
local flyKeyDown, flyKeyUp, mflyConn

local function stopFly()
	flyingActive = false
	if flyKeyDown then flyKeyDown:Disconnect() flyKeyDown = nil end
	if flyKeyUp then flyKeyUp:Disconnect() flyKeyUp = nil end
	if mflyConn then mflyConn:Disconnect() mflyConn = nil end

	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum then hum.PlatformStand = false end
	if root then
		if root:FindFirstChild("ControlBots_BV") then root.ControlBots_BV:Destroy() end
		if root:FindFirstChild("ControlBots_BG") then root.ControlBots_BG:Destroy() end
	end
end

local function startFly()
	stopFly()
	flyingActive = true
	local char = localPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and root and hum) then return end

	local bv = Instance.new("BodyVelocity")
	bv.Name = "ControlBots_BV"
	bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
	bv.Velocity = Vector3.zero
	bv.Parent = root

	local bg = Instance.new("BodyGyro")
	bg.Name = "ControlBots_BG"
	bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
	bg.P = 9e4
	bg.CFrame = root.CFrame
	bg.Parent = root

	if IsOnMobile then
		local controlModule
		pcall(function()
			controlModule = require(localPlayer.PlayerScripts:WaitForChild("PlayerModule"):WaitForChild("ControlModule"))
		end)
		mflyConn = RunService.RenderStepped:Connect(function()
			if not flyingActive or not root.Parent then return end
			local cam = Workspace.CurrentCamera
			hum.PlatformStand = true
			bg.CFrame = cam.CFrame
			local dir = controlModule and controlModule:GetMoveVector() or Vector3.zero
			bv.Velocity = (cam.CFrame.RightVector * (dir.X * flySpeed)) - (cam.CFrame.LookVector * (dir.Z * flySpeed))
		end)
	else
		local keys = { F = 0, B = 0, L = 0, R = 0 }
		flyKeyDown = mouse.KeyDown:Connect(function(k)
			k = k:lower()
			if k == "w" then keys.F = 1
			elseif k == "s" then keys.B = -1
			elseif k == "a" then keys.L = -1
			elseif k == "d" then keys.R = 1 end
		end)
		flyKeyUp = mouse.KeyUp:Connect(function(k)
			k = k:lower()
			if k == "w" then keys.F = 0
			elseif k == "s" then keys.B = 0
			elseif k == "a" then keys.L = 0
			elseif k == "d" then keys.R = 0 end
		end)
		mflyConn = RunService.RenderStepped:Connect(function()
			if not flyingActive or not root.Parent then return end
			local cam = Workspace.CurrentCamera
			hum.PlatformStand = true
			bg.CFrame = cam.CFrame
			bv.Velocity = (cam.CFrame.LookVector * (keys.F + keys.B) * flySpeed) + (cam.CFrame.RightVector * (keys.L + keys.R) * flySpeed)
		end)
	end
end

PlayerTab:CreateToggle({
	name = "Fly",
	currentValue = false,
	flag = "FlyToggle",
	callback = function(Value)
		if Value then startFly() else stopFly() end
	end,
})

local noclipActive = false
PlayerTab:CreateToggle({
	name = "Noclip",
	currentValue = false,
	flag = "NoclipToggle",
	callback = function(Value)
		noclipActive = Value
		if Value then
			task.spawn(function()
				while noclipActive do
					local char = localPlayer.Character
					if char then
						for _, child in pairs(char:GetDescendants()) do
							if child:IsA("BasePart") then
								child.CanCollide = false
							end
						end
					end
					task.wait(0.2)
				end
			end)
		else
			local char = localPlayer.Character
			if char then
				for _, child in pairs(char:GetDescendants()) do
					if child:IsA("BasePart") and (child.Name == "Torso" or child.Name == "HumanoidRootPart" or child.Name == "UpperTorso") then
						pcall(function() child.CanCollide = true end)
					end
				end
			end
		end
	end,
})

local customSpeed = 24
local speedToggleActive = false
PlayerTab:CreateSlider({
	name = "WalkSpeed Amount",
	range = { 16, 150 },
	increment = 1,
	currentValue = 24,
	flag = "WalkSpeedSlider",
	callback = function(Value)
		customSpeed = Value
	end,
})

PlayerTab:CreateToggle({
	name = "Custom WalkSpeed",
	currentValue = false,
	flag = "CustomWalkSpeedToggle",
	callback = function(Value)
		speedToggleActive = Value
		if Value then
			task.spawn(function()
				while speedToggleActive do
					local char = localPlayer.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum then hum.WalkSpeed = customSpeed end
					task.wait(0.3)
				end
			end)
		else
			local char = localPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = 16 end
		end
	end,
})

local customJump = 70
local jumpToggleActive = false
PlayerTab:CreateSlider({
	name = "JumpPower Amount",
	range = { 50, 250 },
	increment = 5,
	currentValue = 70,
	flag = "JumpPowerSlider",
	callback = function(Value)
		customJump = Value
	end,
})

PlayerTab:CreateToggle({
	name = "Custom JumpPower",
	currentValue = false,
	flag = "CustomJumpPowerToggle",
	callback = function(Value)
		jumpToggleActive = Value
		if Value then
			task.spawn(function()
				while jumpToggleActive do
					local char = localPlayer.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid")
					if hum then hum.JumpPower = customJump end
					task.wait(0.3)
				end
			end)
		else
			local char = localPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.JumpPower = 50 end
		end
	end,
})

local function GetPlayerNames()
	local names = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer then
			table.insert(names, plr.Name)
		end
	end
	return names
end

local TpDropdown
local function refreshTpDropdown()
	if not TpDropdown then return end
	updateDropdownOptions(TpDropdown, GetPlayerNames())
end

TpDropdown = PlayerTab:CreateDropdown({
	name = "Teleport to Player",
	options = GetPlayerNames(),
	currentOption = nil,
	multipleOptions = false,
	flag = "TeleportToPlayerDropdown",
	callback = function(options)
		local selectedName = resolveDropdownChoice(options)
		if not selectedName then return end
		local targetPlr = Players:FindFirstChild(selectedName)
		local targetRoot = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart")
		local localRoot = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if targetRoot and localRoot then
			localRoot.CFrame = targetRoot.CFrame + Vector3.new(0, 3, 0)
		end
	end,
})

Players.PlayerAdded:Connect(refreshTpDropdown)
Players.PlayerRemoving:Connect(refreshTpDropdown)

TrollingTab:CreateToggle({
	name = "Bunny Hop Piggy",
	currentValue = false,
	flag = "ForceBunnyHopPiggyToggle",
	callback = function(Value)
		forceBunnyHopActive = Value
		if Value then
			task.spawn(function()
				while forceBunnyHopActive do
					for _, bot in ipairs(getAllPiggyBots()) do
						if bot ~= controlledModel then
							forceBotJumpOnce(bot)
						end
					end
					task.wait(0.35)
				end
			end)
		end
	end,
})

TrollingTab:CreateButton({
	name = "Kill Piggy",
	callback = function()
		local piggyFolder = Workspace:FindFirstChild("PiggyNPC")
		local model = piggyFolder and piggyFolder:FindFirstChildOfClass("Model")
		if model and model.Name ~= "Prototype" then
			claimNetworkOwnership(model)
			local hum = model:FindFirstChildOfClass("Humanoid")
			local rPart = model:FindFirstChild("HumanoidRootPart")
			if hum and rPart then
				for _, v in ipairs(model:GetChildren()) do
					if v:IsA("BasePart") then v.CanCollide = false end
				end
				rPart.Anchored = false
				hum.PlatformStand = true
				local bv = Instance.new("BodyVelocity")
				bv.Velocity = Vector3.new(0, -1000, 0)
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.P = math.huge
				bv.Parent = rPart
			end
		else
			notify("Control Bots", "No valid Piggy bot found.", 3)
		end
	end,
})

TrollingTab:CreateButton({
	name = "Kill Bots Tool",
	callback = function()
		local backpack = localPlayer:WaitForChild("Backpack")
		if backpack:FindFirstChild("Kill Piggy Bots Tool") then
			backpack["Kill Piggy Bots Tool"]:Destroy()
		end

		local ft = Instance.new("Tool")
		ft.Name = "Kill Piggy Bots Tool"
		ft.RequiresHandle = false
		ft.Parent = backpack

		ft.Activated:Connect(function()
			local obj = mouse.Target
			if not obj or obj.Anchored or obj:FindFirstChildOfClass("BodyVelocity") then return end

			local root = obj.Parent and obj.Parent:FindFirstChild("HumanoidRootPart")
			local hum = obj.Parent and obj.Parent:FindFirstChildOfClass("Humanoid")
			if root and hum and obj.Parent.Name ~= "Prototype" then
				claimNetworkOwnership(obj.Parent)
				for _, v in ipairs(obj.Parent:GetDescendants()) do
					if v:IsA("BasePart") and v.CanCollide then
						v.CanCollide = false
					end
				end
				hum.PlatformStand = true
				local bv = Instance.new("BodyVelocity")
				bv.Velocity = Vector3.new(0, -1000, 0)
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.P = math.huge
				bv.Parent = root
			end
		end)
	end,
})

TrollingTab:CreateButton({
	name = "Punch Tool",
	callback = function()
		local backpack = localPlayer:WaitForChild("Backpack")
		if backpack:FindFirstChild("Piggy Punch Tool") then
			backpack["Piggy Punch Tool"]:Destroy()
		end

		local punchTool = Instance.new("Tool")
		punchTool.Name = "Piggy Punch Tool"
		punchTool.ToolTip = "Click a Piggy bot to FE punch them backward!"
		punchTool.RequiresHandle = false
		punchTool.Parent = backpack

		punchTool.Activated:Connect(function()
			local target = mouse.Target
			if not target then return end
			local model = target
			while model and model ~= Workspace and not isPiggyBotModel(model) do
				model = model.Parent
			end
			if not model or not isPiggyBotModel(model) then return end

			local hrp = model:FindFirstChild("HumanoidRootPart")
			local hum = model:FindFirstChildOfClass("Humanoid")
			local ownRoot = getOwnRootPart()
			if hrp and hum then
				claimNetworkOwnership(model)
				if hrp.Anchored then hrp.Anchored = false end
				local punchDir
				if ownRoot then
					local flatDiff = Vector3.new(hrp.Position.X - ownRoot.Position.X, 0, hrp.Position.Z - ownRoot.Position.Z)
					punchDir = flatDiff.Magnitude > 0.01 and flatDiff.Unit or hrp.CFrame.LookVector
				else
					punchDir = hrp.CFrame.LookVector
				end
				local knockbackVel = (punchDir * 95) + Vector3.new(0, 42, 0)
				hrp.AssemblyLinearVelocity = knockbackVel
				hrp.AssemblyAngularVelocity = Vector3.new(math.random(-15, 15), math.random(-25, 25), math.random(-15, 15))
				local bv = Instance.new("BodyVelocity")
				bv.Name = "BoostHub_PunchImpulse"
				bv.MaxForce = Vector3.new(1e7, 1e7, 1e7)
				bv.Velocity = knockbackVel
				bv.Parent = hrp
				task.delay(0.18, function()
					if bv and bv.Parent then
						pcall(function() bv:Destroy() end)
					end
				end)
			end
		end)
	end,
})

local spinBotsActive = false
TrollingTab:CreateToggle({
	name = "Spin Bots",
	currentValue = false,
	flag = "SpinPiggyBotsToggle",
	callback = function(Value)
		spinBotsActive = Value
		if Value then
			task.spawn(function()
				while spinBotsActive do
					for _, obj in ipairs(getAllPiggyBots()) do
						local hrp = obj:FindFirstChild("HumanoidRootPart")
						if hrp and not hrp:FindFirstChild("Spinning") then
							claimNetworkOwnership(obj)
							local spin = Instance.new("BodyAngularVelocity")
							spin.Name = "Spinning"
							spin.MaxTorque = Vector3.new(0, math.huge, 0)
							spin.AngularVelocity = Vector3.new(0, 35, 0)
							spin.Parent = hrp
						end
					end
					task.wait(1.5)
				end
			end)
		else
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj.Name == "Spinning" and obj:IsA("BodyAngularVelocity") then
					obj:Destroy()
				end
			end
		end
	end,
})

local freezeBotsActive = false
local frozenBotData = {}
TrollingTab:CreateToggle({
	name = "Freeze Bots",
	currentValue = false,
	flag = "FreezePiggyBotsToggle",
	callback = function(Value)
		freezeBotsActive = Value
		if Value then
			task.spawn(function()
				while freezeBotsActive do
					local ownHrp = getOwnRootPart()
					if ownHrp then
						for _, obj in ipairs(getAllPiggyBots()) do
							do
								local hrp = obj:FindFirstChild("HumanoidRootPart")
								local hum = obj:FindFirstChildOfClass("Humanoid")
								if hrp and hum then
									local dist = (hrp.Position - ownHrp.Position).Magnitude
									local chasingOther = isBotChasingSomeone(obj, hum, hrp)
									if frozenBotData[obj] and chasingOther then
										local info = frozenBotData[obj]
										if info.anchorForce and info.anchorForce.Parent then
											pcall(function() info.anchorForce:Destroy() end)
										end
										hrp.Anchored = false
										hrp.AssemblyLinearVelocity = Vector3.zero
										if info.walkSpeed and info.walkSpeed > 0 then
											hum.WalkSpeed = info.walkSpeed
										end
										if info.realCFrame then
											hrp.CFrame = info.realCFrame
										end
										frozenBotData[obj] = nil
									elseif dist <= 120 and not chasingOther then
										claimNetworkOwnership(obj)
										if hrp.Anchored then
											hrp.Anchored = false
										end
										if not frozenBotData[obj] then
											local bp = Instance.new("BodyPosition")
											bp.Name = "BoostHub_FEFreezePos"
											bp.MaxForce = Vector3.new(1e7, 1e7, 1e7)
											bp.P = 1e5
											bp.D = 2000
											bp.Position = hrp.Position
											bp.Parent = hrp

											frozenBotData[obj] = {
												walkSpeed = (hum.WalkSpeed and hum.WalkSpeed > 0) and hum.WalkSpeed or 16,
												realCFrame = hrp.CFrame,
												anchorForce = bp,
											}
										else
											local info = frozenBotData[obj]
											if info.anchorForce and info.anchorForce.Parent == hrp then
												info.anchorForce.Position = info.realCFrame.Position
											end
										end
										hum.WalkSpeed = 0
										hum:Move(Vector3.zero, false)
										hrp.AssemblyLinearVelocity = Vector3.zero
										hrp.AssemblyAngularVelocity = Vector3.zero
									end
								end
							end
						end
					end
					task.wait(0.2)
				end
			end)
		else
			for obj, info in pairs(frozenBotData) do
				if obj and obj.Parent then
					local hrp = obj:FindFirstChild("HumanoidRootPart")
					local hum = obj:FindFirstChildOfClass("Humanoid")
					if info and info.anchorForce and info.anchorForce.Parent then
						pcall(function() info.anchorForce:Destroy() end)
					end
					if hrp then
						hrp.Anchored = false
						hrp.AssemblyLinearVelocity = Vector3.zero
						if info and info.realCFrame then
							hrp.CFrame = info.realCFrame
						end
					end
					if hum then
						hum.WalkSpeed = (info and info.walkSpeed and info.walkSpeed > 0) and info.walkSpeed or 16
					end
				end
			end
			table.clear(frozenBotData)
		end
	end,
})

local danceBotsActive = false
local danceTracks = {}
local DANCE_ANIM_IDS = {
	"rbxassetid://507771019",
	"rbxassetid://507776043",
	"rbxassetid://507777268",
	"rbxassetid://182435998",
	"rbxassetid://182436842",
	"rbxassetid://182436935",
}

local function stopAllBotDances()
	for model, track in pairs(danceTracks) do
		if track then
			pcall(function() track:Stop() end)
			pcall(function() track:Destroy() end)
		end
		danceTracks[model] = nil
	end
	for _, bot in ipairs(getAllPiggyBots()) do
		local hrp = bot:FindFirstChild("HumanoidRootPart")
		if hrp then
			local danceGyro = hrp:FindFirstChild("BoostHub_DanceGyro")
			if danceGyro then
				pcall(function() danceGyro:Destroy() end)
			end
		end
	end
end

TrollingTab:CreateToggle({
	name = "Dance Bots",
	currentValue = false,
	flag = "ForceDancePiggyBotsToggle",
	callback = function(Value)
		danceBotsActive = Value
		if Value then
			task.spawn(function()
				local phase = 0
				while danceBotsActive do
					phase = phase + 0.55
					for _, obj in ipairs(getAllPiggyBots()) do
						if obj ~= controlledModel then
							claimNetworkOwnership(obj)
							local hum = obj:FindFirstChildOfClass("Humanoid")
							local animCtrl = obj:FindFirstChildOfClass("AnimationController")
							local hrp = obj:FindFirstChild("HumanoidRootPart")

							local controller = hum or animCtrl
							if controller then
								local existingTrack = danceTracks[obj]
								if not existingTrack or not existingTrack.IsPlaying then
									local animator = controller:FindFirstChildOfClass("Animator")
									if not animator then
										animator = Instance.new("Animator")
										animator.Parent = controller
									end
									pcall(function()
										for _, playing in ipairs(animator:GetPlayingAnimationTracks()) do
											if playing.Priority == Enum.AnimationPriority.Movement or playing.Priority == Enum.AnimationPriority.Core then
												playing:AdjustWeight(0.05)
											end
										end
									end)
									local chosenId = DANCE_ANIM_IDS[math.random(1, #DANCE_ANIM_IDS)]
									local anim = Instance.new("Animation")
									anim.AnimationId = chosenId
									local ok, track = pcall(function()
										return animator:LoadAnimation(anim)
									end)
									if ok and track then
										track.Priority = Enum.AnimationPriority.Action4
										track.Looped = true
										pcall(function()
											track:Play(0.1, 1, 1.15)
										end)
										danceTracks[obj] = track
									end
								end
							end

							if hrp and not hrp.Anchored then
								local danceGyro = hrp:FindFirstChild("BoostHub_DanceGyro")
								if not danceGyro then
									danceGyro = Instance.new("BodyGyro")
									danceGyro.Name = "BoostHub_DanceGyro"
									danceGyro.MaxTorque = Vector3.new(4e5, 8e5, 4e5)
									danceGyro.P = 12000
									danceGyro.D = 600
									danceGyro.Parent = hrp
								end
								local yawTwist = math.sin(phase) * 0.65
								local hipTilt = math.cos(phase * 2) * 0.18
								local baseLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
								if baseLook.Magnitude < 0.01 then
									baseLook = Vector3.new(0, 0, -1)
								end
								danceGyro.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + baseLook.Unit) * CFrame.Angles(hipTilt, yawTwist, -hipTilt)

								local sideStep = hrp.CFrame.RightVector * (math.sin(phase) * 6)
								local bounceY = math.abs(math.sin(phase * 2)) * 8
								hrp.AssemblyLinearVelocity = Vector3.new(sideStep.X, bounceY, sideStep.Z)
							end
						end
					end
					task.wait(0.09)
				end
			end)
		else
			stopAllBotDances()
		end
	end,
})

local moonwalkBotsActive = false
TrollingTab:CreateToggle({
	name = "Moonwalk Bots",
	currentValue = false,
	flag = "PiggyMoonwalkToggle",
	callback = function(Value)
		moonwalkBotsActive = Value
		if Value then
			task.spawn(function()
				while moonwalkBotsActive do
					for _, bot in ipairs(getAllPiggyBots()) do
						if bot ~= controlledModel then
							local hrp = bot:FindFirstChild("HumanoidRootPart")
							local hum = bot:FindFirstChildOfClass("Humanoid")
							if hrp and hum and hum.Health > 0 then
								claimNetworkOwnership(bot)
								local flatVel = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
								local moveDir
								if hum.MoveDirection.Magnitude > 0.05 then
									moveDir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z).Unit
								elseif flatVel.Magnitude > 0.5 then
									moveDir = flatVel.Unit
								end
								local bg = hrp:FindFirstChild("BoostHub_MoonwalkBG")
								if not bg then
									bg = Instance.new("BodyGyro")
									bg.Name = "BoostHub_MoonwalkBG"
									bg.MaxTorque = Vector3.new(0, 1e6, 0)
									bg.P = 15000
									bg.D = 800
									bg.Parent = hrp
								end
								if moveDir then
									bg.CFrame = CFrame.lookAt(hrp.Position, hrp.Position - moveDir)
								else
									bg.CFrame = hrp.CFrame
								end
							end
						end
					end
					task.wait(0.08)
				end
			end)
		else
			for _, bot in ipairs(getAllPiggyBots()) do
				local hrp = bot:FindFirstChild("HumanoidRootPart")
				if hrp then
					local bg = hrp:FindFirstChild("BoostHub_MoonwalkBG")
					if bg then pcall(function() bg:Destroy() end) end
				end
			end
		end
	end,
})

local PathfindingService = game:GetService("PathfindingService")
local botPathState = setmetatable({}, { __mode = "k" })
local activePathJobs = 0
local MAX_PATH_JOBS = 2          -- never compute more than this many paths at once (keeps lag low)
local PATH_MIN_INTERVAL = 1.0    -- minimum seconds between path calculations per bot
local PATH_GOAL_MOVED = 6        -- recalculate only when the target moved this many studs
local PATH_DIRECT_RANGE = 8      -- close enough: just walk straight

local function clearPathState()
	for bot in pairs(botPathState) do
		botPathState[bot] = nil
	end
end

-- Returns the next position the bot should walk to in order to reach goalPos using pathfinding.
-- Falls back to the goal itself (straight line) if no path exists.
local function pathStep(bot, hum, hrp, goalPos)
	local pos = hrp.Position
	local flatToGoal = Vector3.new(goalPos.X - pos.X, 0, goalPos.Z - pos.Z).Magnitude
	if flatToGoal < PATH_DIRECT_RANGE and math.abs(goalPos.Y - pos.Y) < 6 then
		return goalPos
	end

	local now = os.clock()
	local st = botPathState[bot]
	if not st then
		st = { wps = nil, idx = 1, goal = nil, t = -math.huge, progress = now, busy = false }
		botPathState[bot] = st
	end

	-- stuck for a while on the same waypoint -> throw the path away so a new one is calculated
	if st.wps and now - st.progress > 2.5 then
		st.wps = nil
	end

	local needNew = (not st.wps) or (st.goal and (st.goal - goalPos).Magnitude > PATH_GOAL_MOVED)
	if needNew and not st.busy and now - st.t > PATH_MIN_INTERVAL and activePathJobs < MAX_PATH_JOBS then
		st.busy = true
		st.t = now
		activePathJobs = activePathJobs + 1
		local startPos = pos
		task.spawn(function()
			local ok, path = pcall(function()
				local p = PathfindingService:CreatePath({
					AgentRadius = 2.5,
					AgentHeight = 5.5,
					AgentCanJump = true,
				})
				p:ComputeAsync(startPos, goalPos)
				return p
			end)
			if ok and path and path.Status == Enum.PathStatus.Success then
				local wps = path:GetWaypoints()
				st.wps = wps
				st.idx = (#wps >= 2) and 2 or 1
				st.progress = os.clock()
			else
				st.wps = nil
			end
			st.goal = goalPos
			st.busy = false
			activePathJobs = activePathJobs - 1
		end)
	end

	local wps = st.wps
	if wps then
		while st.idx <= #wps do
			local wp = wps[st.idx]
			local flat = Vector3.new(wp.Position.X - pos.X, 0, wp.Position.Z - pos.Z).Magnitude
			if flat < 3.5 and math.abs(wp.Position.Y - pos.Y) < 6 then
				st.idx = st.idx + 1
				st.progress = now
			else
				break
			end
		end
		local wp = wps[st.idx]
		if wp then
			if wp.Action == Enum.PathWaypointAction.Jump then
				hum.Jump = true
			end
			return wp.Position
		end
	end
	return goalPos
end

local congaBotsActive = false
TrollingTab:CreateToggle({
	name = "Conga Line",
	currentValue = false,
	flag = "PiggyCongaLineToggle",
	callback = function(Value)
		congaBotsActive = Value
		if Value then
			task.spawn(function()
				while congaBotsActive do
					local bots = getAllPiggyBots()
					local leaderPos = nil
					if selectedNPC and selectedNPC.Parent then
						local selRoot = selectedNPC:FindFirstChild("HumanoidRootPart") or selectedNPC.PrimaryPart
						if selRoot then leaderPos = selRoot.Position end
					end
					if not leaderPos then
						local ownRoot = getOwnRootPart()
						if ownRoot then leaderPos = ownRoot.Position end
					end

					if leaderPos and #bots > 0 then
						local prevPos = leaderPos
						for idx, bot in ipairs(bots) do
							if bot ~= controlledModel then
								claimNetworkOwnership(bot)
								local hum = bot:FindFirstChildOfClass("Humanoid")
								local hrp = bot:FindFirstChild("HumanoidRootPart")
								if hum and hrp then
									if hrp.Anchored then hrp.Anchored = false end
									hum.PlatformStand = false
									hum.AutoRotate = true
									local targetSlot = prevPos - (hrp.CFrame.LookVector * 4.5)
									if idx == 1 then
										targetSlot = prevPos + Vector3.new(4.5, 0, 0)
									end
									local diff = Vector3.new(targetSlot.X - hrp.Position.X, 0, targetSlot.Z - hrp.Position.Z)
									if diff.Magnitude > 1.5 then
										local stepPos = pathStep(bot, hum, hrp, targetSlot)
										local stepDiff = Vector3.new(stepPos.X - hrp.Position.X, 0, stepPos.Z - hrp.Position.Z)
										local dir = stepDiff.Magnitude > 0.05 and stepDiff.Unit or diff.Unit
										hum:Move(dir, false)
										hum:MoveTo(stepPos)
										hrp.AssemblyLinearVelocity = Vector3.new(dir.X * 22, hrp.AssemblyLinearVelocity.Y, dir.Z * 22)
										if stepDiff.Magnitude > 0.05 then
											hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(stepPos.X, hrp.Position.Y, stepPos.Z))
										end
									else
										hum:Move(Vector3.zero, false)
										hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
									end
									prevPos = hrp.Position
								end
							end
						end
					end
					task.wait(0.12)
				end
			end)
		else
			clearPathState()
		end
	end,
})

local orbitPlayersActive = false
local ORBIT_MIN_RADIUS = 8
TrollingTab:CreateToggle({
	name = "Orbit Players",
	currentValue = false,
	flag = "OrbitOtherPlayersToggle",
	callback = function(Value)
		orbitPlayersActive = Value
		if Value then
			local orbitAngle = 0
			task.spawn(function()
				while orbitPlayersActive do
					orbitAngle = orbitAngle + 0.28
					local survivors = getAliveSurvivors()
					local bots = getAllPiggyBots()
					if #survivors > 0 and #bots > 0 then
						for idx, bot in ipairs(bots) do
							if bot ~= controlledModel then
								local targetChar = survivors[((idx - 1) % #survivors) + 1]
								local tRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
								local bRoot = bot:FindFirstChild("HumanoidRootPart")
								local bHum = bot:FindFirstChildOfClass("Humanoid")
								if tRoot and bRoot and bHum then
									claimNetworkOwnership(bot)
									if bRoot.Anchored then bRoot.Anchored = false end
									bHum.PlatformStand = false
									bHum.AutoRotate = true
									local radius = ORBIT_MIN_RADIUS + ((idx % 3) * 2)
									local slotAngle = orbitAngle + idx
									local dest = Vector3.new(
										tRoot.Position.X + math.cos(slotAngle) * radius,
										tRoot.Position.Y,
										tRoot.Position.Z + math.sin(slotAngle) * radius
									)
									local tangent = Vector3.new(-math.sin(slotAngle), 0, math.cos(slotAngle))
									bRoot.AssemblyLinearVelocity = Vector3.new(tangent.X * 26, bRoot.AssemblyLinearVelocity.Y, tangent.Z * 26)
									bRoot.CFrame = CFrame.lookAt(dest, Vector3.new(tRoot.Position.X, dest.Y, tRoot.Position.Z))
									bHum:MoveTo(dest)
								end
							end
						end
					end
					task.wait(0.08)
				end
			end)
		end
	end,
})

local chaseSelectedBotActive = false
TrollingTab:CreateToggle({
	name = "Bots Chase Target",
	currentValue = false,
	flag = "ForcePiggyBotsChaseToggle",
	callback = function(Value)
		chaseSelectedBotActive = Value
		if Value then
			if not selectedNPC or not selectedNPC.Parent then
				notify("Bot Chase", "Select a target Bot/NPC in the Control tab first!", 3)
			else
			end
			task.spawn(function()
				while chaseSelectedBotActive do
					if selectedNPC and selectedNPC.Parent then
						local targetRoot = selectedNPC:FindFirstChild("HumanoidRootPart") or selectedNPC.PrimaryPart or selectedNPC:FindFirstChildWhichIsA("BasePart")
						if targetRoot then
							for _, obj in ipairs(getAllPiggyBots()) do
								if obj ~= selectedNPC then
									claimNetworkOwnership(obj)
									local hum = obj:FindFirstChildOfClass("Humanoid")
									local hrp = obj:FindFirstChild("HumanoidRootPart")
									if hum and hum.Health > 0 and hrp then
										if hrp.Anchored then hrp.Anchored = false end
										hum.PlatformStand = false
										hum.AutoRotate = true
										local speed = (hum.WalkSpeed and hum.WalkSpeed > 0) and hum.WalkSpeed or 18
										hum.WalkSpeed = math.max(speed, 18)
										local goal = targetRoot.Position
										local delta = Vector3.new(goal.X - hrp.Position.X, 0, goal.Z - hrp.Position.Z)
										if delta.Magnitude > 2 then
											local stepPos = pathStep(obj, hum, hrp, goal)
											local stepDiff = Vector3.new(stepPos.X - hrp.Position.X, 0, stepPos.Z - hrp.Position.Z)
											local dir = stepDiff.Magnitude > 0.05 and stepDiff.Unit or delta.Unit
											hum:MoveTo(stepPos)
											hum:Move(dir, false)
											hrp.AssemblyLinearVelocity = Vector3.new(dir.X * hum.WalkSpeed, hrp.AssemblyLinearVelocity.Y, dir.Z * hum.WalkSpeed)
										else
											hum:MoveTo(goal)
										end
									end
								end
							end
						end
					end
					task.wait(0.2)
				end
			end)
		else
			clearPathState()
		end
	end,
})

local spamDoorsActive = false
local doorCache = { t = -math.huge, sound = {}, fallback = {} }
local function refreshDoorCache()
	local sound, fallback = {}, {}
	local count = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("Sound") then
			if d.SoundId == "rbxassetid://320946744" then
				local cd = d.Parent and d.Parent:FindFirstChildOfClass("ClickDetector")
				if cd then sound[#sound + 1] = cd end
			end
		elseif d:IsA("RemoteEvent") and d.Parent then
			local cd = d.Parent:FindFirstChildOfClass("ClickDetector")
			local wc = d.Parent:FindFirstChildOfClass("WeldConstraint")
			if cd and wc then fallback[#fallback + 1] = cd end
		end
		count = count + 1
		if count % 1500 == 0 then
			task.wait()
		end
	end
	doorCache.sound, doorCache.fallback, doorCache.t = sound, fallback, os.clock()
end

TrollingTab:CreateToggle({
	name = "Spam Open Doors",
	currentValue = false,
	flag = "SpamOpenDoorsToggle",
	callback = function(Value)
		spamDoorsActive = Value
		if Value then
			task.spawn(function()
				while spamDoorsActive do
					if os.clock() - doorCache.t > 6 then
						refreshDoorCache()
					end
					if fireclickdetector then
						local fired = false
						for _, cd in ipairs(doorCache.sound) do
							if cd.Parent then
								fireclickdetector(cd)
								fired = true
							end
						end
						if not fired then
							for _, cd in ipairs(doorCache.fallback) do
								if cd.Parent then
									fireclickdetector(cd)
								end
							end
						end
					end
					task.wait(0.5)
				end
			end)
		end
	end,
})

TrollingTab:CreateButton({
	name = "Vote Heist",
	callback = function()
		pcall(function()
			ReplicatedStorage.Remotes.NewVote:FireServer("Map", "Heist")
		end)
	end,
})

TrollingTab:CreateButton({
	name = "Vote Distraction",
	callback = function()
		pcall(function()
			ReplicatedStorage.Remotes.NewVote:FireServer("Map", "Distraction")
		end)
	end,
})

local autoCatchEveryoneActive = false
local AUTO_CATCH_PREDICTION_STUDS = 6
local AUTO_CATCH_INTERVAL = 2.5

FarmTab:CreateToggle({
	name = "Auto Catch Everyone",
	currentValue = false,
	flag = "AutoCatchEveryoneToggle",
	callback = function(Value)
		autoCatchEveryoneActive = Value
		if Value then
			task.spawn(function()
				while autoCatchEveryoneActive do
					if isActualPiggyPlayer() then
						local ownHrp = getOwnRootPart()
						local survivors = getAliveSurvivors()
						if ownHrp and #survivors > 0 then
							for _, survChar in ipairs(survivors) do
								if not autoCatchEveryoneActive or not isActualPiggyPlayer() then
									break
								end
								while autoCatchEveryoneActive and isActualPiggyPlayer() and survChar and survChar.Parent do
									local sHum = survChar:FindFirstChildOfClass("Humanoid")
									local sHrp = survChar:FindFirstChild("HumanoidRootPart")
									local curOwnHrp = getOwnRootPart()
									if not (sHum and sHum.Health > 0 and sHrp and curOwnHrp) then
										break
									end

									local flatVel = Vector3.new(sHrp.AssemblyLinearVelocity.X, 0, sHrp.AssemblyLinearVelocity.Z)
									local leadDir
									if flatVel.Magnitude > 0.5 then
										leadDir = flatVel.Unit
									elseif sHum.MoveDirection.Magnitude > 0.05 then
										leadDir = Vector3.new(sHum.MoveDirection.X, 0, sHum.MoveDirection.Z).Unit
									else
										leadDir = Vector3.new(sHrp.CFrame.LookVector.X, 0, sHrp.CFrame.LookVector.Z).Unit
									end

									local predictedPos = sHrp.Position + (leadDir * AUTO_CATCH_PREDICTION_STUDS)
									curOwnHrp.CFrame = CFrame.lookAt(predictedPos, Vector3.new(sHrp.Position.X, predictedPos.Y, sHrp.Position.Z))
									task.wait(AUTO_CATCH_INTERVAL)
								end
							end
						else
							task.wait(1)
						end
					else
						task.wait(1)
					end
				end
			end)
		end
	end,
})

FarmTab:CreateButton({
	name = "TP Piggy Lobby",
	callback = function()
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = CFrame.new(-368.912445, -3.70697975, -88.2102509
