local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer
local mouse = localPlayer:GetMouse()

local Window = Rayfield:CreateWindow({
	name = "Boost Hub",
	subtitle = "by xeavz",
	icon = 0,
	configuration = {
		autoSave = true,
		autoLoad = true,
		fileName = "BoostHub_ControlBots"
	}
})

local function notify(title, content, duration, icon)
	Window:Notify({
		title = title,
		content = content,
		duration = duration or 3,
		icon = icon or 4483362458,
	})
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
local OtherTab = Window:CreateTab({ name = "Other", icon = 0 })

-- Anti TP / Pull state, and a warning for features that need teleporting or pulling
local antiTpPullActive = false
do
	local NEEDS_TP = {
		"Control / Release", "Click To Control", "Teleport to Player", "Invisible Mode", "Invisible Mode 2", "Piggy Push Aura",
		"God Mode 4", "Auto Catch Everyone", "TP Piggy Lobby", "TP Player Lobby", "TP Main Menu", "TP Map Spawn",
		"Items Unlocker", "Farm Tool Setup", "Auto Find Blueprints", "Auto Find Pages", "Breakout Skin",
		"Phenna Skin", "Mall: Wrench + Hard", "Plant: Items + Hard", "Hunt: Past", "Hunt: Future",
		"Decay: Crossbow", "Delirium: Platform", "EXE: Auto Win", "Crawling Trap: Docks", "Tio: Docks",
		"Tio: Camp", "Tio: Lab", "Tio: Chase", "Tio: Final Battle", "Veggie 1: Gallery (Swarm)",
		"Veggie 2: School (Tag)", "Veggie 3: Hospital", "Veggie 4: Carnival (Traitor)", "Veggie 5: Plant (Traitor)",
	}
	local needsTp = {}
	for _, n in ipairs(NEEDS_TP) do needsTp[n] = true end

	local function warnIfNeeded(name)
		if antiTpPullActive then
			notify("Anti TP / Pull is ON", name .. " needs teleporting or pulling and may not work. Turn Anti TP / Pull off first.", 6)
		end
	end

	local function wrapTab(tab)
		local origButton, origToggle, origDropdown = tab.CreateButton, tab.CreateToggle, tab.CreateDropdown
		tab.CreateButton = function(self, o)
			if type(o) == "table" and needsTp[o.name] and o.callback then
				local cb, nm = o.callback, o.name
				o.callback = function(...)
					warnIfNeeded(nm)
					return cb(...)
				end
			end
			return origButton(self, o)
		end
		tab.CreateToggle = function(self, o)
			if type(o) == "table" and needsTp[o.name] and o.callback then
				local cb, nm = o.callback, o.name
				o.callback = function(Value, ...)
					if Value then warnIfNeeded(nm) end
					return cb(Value, ...)
				end
			end
			return origToggle(self, o)
		end
		tab.CreateDropdown = function(self, o)
			if type(o) == "table" and needsTp[o.name] and o.callback then
				local cb, nm = o.callback, o.name
				o.callback = function(...)
					warnIfNeeded(nm)
					return cb(...)
				end
			end
			return origDropdown(self, o)
		end
	end

	for _, tab in ipairs({ ControlTab, MainTab, EspTab, PlayerTab, TrollingTab, QuestsTab, FarmTab, DiscordTab, OtherTab }) do
		pcall(wrapTab, tab)
	end
end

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
local pathStep -- defined further down (pathfinding helper)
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

ControlTab:CreateButton({
	name = "Clone Piggy",
	callback = function()
		local target = selectedNPC
		if not target or not target.Parent then
			notify("Clone Piggy", "Select a bot from the dropdown first.", 3)
			return
		end
		local ownHrp = getOwnRootPart()
		if not ownHrp then return end

		-- make every part of the bot copyable, copy the whole model (parts, Animator, animations, scripts), then restore
		local original = {}
		pcall(function()
			original[target] = target.Archivable
			target.Archivable = true
			for _, d in ipairs(target:GetDescendants()) do
				original[d] = d.Archivable
				d.Archivable = true
			end
		end)
		local ok, clone = pcall(function() return target:Clone() end)
		for inst, was in pairs(original) do
			pcall(function() inst.Archivable = was end)
		end
		if not ok or not clone then
			notify("Clone Piggy", "This bot can't be cloned.", 3)
			return
		end

		clone.Name = target.Name .. " (clone)"
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("LuaSourceContainer") then
				pcall(function() d.Disabled = false end)
			elseif d:IsA("BasePart") then
				pcall(function() d.Anchored = false end)
			end
		end
		clone.Parent = Workspace
		pcall(function() clone:PivotTo(ownHrp.CFrame * CFrame.new(0, 0, -6)) end)

		-- the clone has its own Animator, so start an idle or walk animation from the bot's own animations
		pcall(function()
			local hum = clone:FindFirstChildOfClass("Humanoid")
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if not animator then return end
			for _, anim in ipairs(clone:GetDescendants()) do
				if anim:IsA("Animation") then
					local nm = anim.Name:lower()
					if nm:find("idle") or nm:find("walk") then
						local track = animator:LoadAnimation(anim)
						track.Looped = true
						track:Play()
						break
					end
				end
			end
		end)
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

										-- walk to the other player along a real path (around walls), instead of just shoving the piggy sideways
										local goalPos
										if chosenSurvRoot then
											goalPos = chosenSurvRoot.Position
										else
											local awayFlat = Vector3.new(bRoot.Position.X - anchorPos.X, 0, bRoot.Position.Z - anchorPos.Z)
											local awayDir = awayFlat.Magnitude > 0.01 and awayFlat.Unit or Vector3.new(1, 0, 0)
											goalPos = bRoot.Position + (awayDir * 30)
										end
										goalPos = pathStep(bot, bHum, bRoot, goalPos)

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

do
	local TweenService = game:GetService("TweenService")
	local auraActive = false
	local auraGen = 0
	local auraMethod = "TP Method"
	local auraRange = 15
	local auraTween = nil
	local auraVel = nil
	local lastTp = 0
	local pushStamp = 0

	local ANGLES = { 0, 30, -30, 60, -60, 90, -90, 130, -130, 180 }

	-- every kind of piggy: bot piggies, player piggies (Enemy), the Tag piggy and the Traitor
	local function collectThreats()
		local list = {}
		for _, bot in ipairs(getAllPiggyBots()) do
			if bot ~= controlledModel then
				local r = bot:FindFirstChild("HumanoidRootPart")
				if r then list[#list + 1] = r.Position end
			end
		end
		local piggyFolder = Workspace:FindFirstChild("PiggyNPC")
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr ~= localPlayer and plr.Character
			if char then
				local r = char:FindFirstChild("HumanoidRootPart")
				local h = char:FindFirstChildOfClass("Humanoid")
				if r and h and h.Health > 0 then
					if char:FindFirstChild("Enemy") or char:FindFirstChild("Tag") or char:FindFirstChild("Traitor")
						or (piggyFolder and char:IsDescendantOf(piggyFolder)) then
						list[#list + 1] = r.Position
					end
				end
			end
		end
		return list
	end

	local function newParams(char)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		params.RespectCanCollide = true -- parts with no collision are ignored, so they never count as ground or walls
		return params
	end

	-- is this a safe place to stand? solid walkable ground close below, no void, nothing solid in the way
	local function isSafe(char, fromPos, toPos)
		local params = newParams(char)
		local ignore = { char }

		-- nothing solid between here and there (so you are not pushed into or through a wall)
		local wall = Workspace:Raycast(fromPos, toPos - fromPos, params)
		if wall then
			local wallModel = wall.Instance:FindFirstAncestorOfClass("Model")
			if not (wallModel and wallModel:FindFirstChildOfClass("Humanoid")) then
				return false -- a real wall (players and bots do not count)
			end
		end

		local origin = toPos + Vector3.new(0, 2, 0)
		for _ = 1, 4 do
			local hit = Workspace:Raycast(origin, Vector3.new(0, -50, 0), params)
			if not hit then return false end -- nothing below: void
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then
				ignore[#ignore + 1] = model -- a player or bot is not ground
				params.FilterDescendantsInstances = ignore
			else
				if hit.Normal.Y < 0.5 then return false end -- steep side of something, not a floor
				-- the floor must be about where you are now: not a deep drop, not inside a wall
				return hit.Position.Y <= toPos.Y + 2 and hit.Position.Y >= fromPos.Y - 16
			end
		end
		return false
	end

	local function rotate(dir, deg)
		return CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(dir)
	end

	local function minDistTo(pos, threats)
		local m = math.huge
		for _, t in ipairs(threats) do
			local d = (t - pos).Magnitude
			if d < m then m = d end
		end
		return m
	end

	local function cleanup()
		if auraTween then pcall(function() auraTween:Cancel() end) auraTween = nil end
		if auraVel then pcall(function() auraVel:Destroy() end) auraVel = nil end
	end

	local function auraStep()
		if invisibleModeActive or controllingNPC then return end
		if isActualPiggyPlayer() then return end
		local char = getOwnCharacter()
		local hum = getOwnHumanoid()
		local root = getOwnRootPart()
		if not (char and hum and root and hum.Health > 0) then return end

		local myPos = root.Position
		local threats = collectThreats()
		if #threats == 0 then return end

		-- who is close, and which way is "away" from all of them together
		local push = Vector3.zero
		local nearest = math.huge
		for _, t in ipairs(threats) do
			local d = (t - myPos).Magnitude
			if d < auraRange then
				local flat = Vector3.new(myPos.X - t.X, 0, myPos.Z - t.Z)
				if flat.Magnitude > 0.01 then
					push = push + flat.Unit * (auraRange - d)
				end
				if d < nearest then nearest = d end
			end
		end
		if nearest == math.huge then return end
		if push.Magnitude < 0.01 then push = root.CFrame.LookVector end
		local baseDir = Vector3.new(push.X, 0, push.Z).Unit

		local need = math.clamp((auraRange + 3) - nearest, 5, 40)
		local startDist = minDistTo(myPos, threats)

		if auraMethod == "Normal Push" then
			local speed = math.clamp(40 + (auraRange - nearest) * 5, 40, 120)
			for _, ang in ipairs(ANGLES) do
				local dir = rotate(baseDir, ang)
				local ahead = myPos + dir * (speed * 0.4)
				if isSafe(char, myPos, ahead) and minDistTo(ahead, threats) > startDist then
					if not auraVel or auraVel.Parent ~= root then
						if auraVel then auraVel:Destroy() end
						auraVel = Instance.new("BodyVelocity")
						auraVel.Name = "BoostHub_PushAura"
						auraVel.MaxForce = Vector3.new(1e5, 0, 1e5)
						auraVel.Parent = root
					end
					auraVel.Velocity = dir * speed
					pushStamp = os.clock()
					local mine = auraVel
					task.delay(0.25, function()
						-- stop pushing only if nothing refreshed the push in the meantime
						if auraVel == mine and mine.Parent and os.clock() - pushStamp >= 0.24 then
							mine.Velocity = Vector3.zero
						end
					end)
					return
				end
			end
			if auraVel then auraVel.Velocity = Vector3.zero end
			return
		end

		-- TP Method and Tween Method: pick the first safe spot, preferring straight away from the piggies
		for _, ang in ipairs(ANGLES) do
			local dir = rotate(baseDir, ang)
			for _, f in ipairs({ 1, 0.6 }) do
				local target = myPos + dir * (need * f)
				if minDistTo(target, threats) > startDist + 1 and isSafe(char, myPos, target) then
					local rot = root.CFrame - root.CFrame.Position
					if auraMethod == "Tween Method" then
						if auraTween then auraTween:Cancel() end
						auraTween = TweenService:Create(root, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(target) * rot })
						auraTween:Play()
					else
						if os.clock() - lastTp < 0.15 then return end
						lastTp = os.clock()
						root.CFrame = CFrame.new(target) * rot
						root.AssemblyLinearVelocity = Vector3.zero
					end
					return
				end
			end
		end
		-- no safe spot anywhere around you: stay put rather than fall
	end

	MainTab:CreateToggle({
		name = "Piggy Push Aura",
		currentValue = false,
		flag = "PiggyPushAuraToggle",
		callback = function(Value)
			auraActive = Value
			auraGen = auraGen + 1
			local gen = auraGen
			if not Value then
				cleanup()
				return
			end
			task.spawn(function()
				while auraActive and gen == auraGen do
					pcall(auraStep)
					task.wait(0.08)
				end
				cleanup()
			end)
		end,
	})

	MainTab:CreateDropdown({
		name = "Piggy Push Aura Method",
		options = { "TP Method", "Normal Push", "Tween Method" },
		currentOption = "TP Method",
		multipleOptions = false,
		flag = "PiggyPushAuraMethodDropdown",
		callback = function(options)
			local choice = resolveDropdownChoice(options)
			if choice == "TP Method" or choice == "Normal Push" or choice == "Tween Method" then
				auraMethod = choice
			end
		end,
	})

	MainTab:CreateSlider({
		name = "Push Aura Range",
		range = { 10, 40 },
		increment = 1,
		currentValue = 15,
		flag = "PiggyPushAuraRangeSlider",
		callback = function(Value)
			auraRange = math.max(10, Value)
		end,
	})
end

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

do
	local tagEspActive = false
	local tagEspGen = 0
	local TAG_COLOR = Color3.fromRGB(255, 255, 0)

	local function removeTagEsp(char)
		local hl = char:FindFirstChild("TagESP_HL")
		local bb = char:FindFirstChild("TagESP_BB")
		if hl then hl:Destroy() end
		if bb then bb:Destroy() end
	end

	local function addTagEsp(char, plr)
		if char:FindFirstChild("TagESP_HL") then return end
		local hl = Instance.new("Highlight")
		hl.Name = "TagESP_HL"
		hl.Adornee = char
		hl.FillColor = TAG_COLOR
		hl.FillTransparency = 0.5
		hl.OutlineColor = Color3.fromRGB(255, 255, 255)
		hl.OutlineTransparency = 0.5
		hl.Parent = char

		local adornee = char.PrimaryPart or char:FindFirstChildWhichIsA("BasePart")
		if adornee then
			local bb = Instance.new("BillboardGui")
			bb.Name = "TagESP_BB"
			bb.Size = UDim2.new(0, 120, 0, 36)
			bb.AlwaysOnTop = true
			bb.StudsOffset = Vector3.new(0, 3.5, 0)
			bb.Adornee = adornee
			bb.Parent = char

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(1, 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = plr.DisplayName
			lbl.TextColor3 = TAG_COLOR
			lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
			lbl.TextStrokeTransparency = 0.5
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 14
			lbl.Parent = bb
		end
	end

	EspTab:CreateToggle({
		name = "Tag ESP",
		currentValue = false,
		flag = "TagEspToggle",
		callback = function(Value)
			tagEspActive = Value
			tagEspGen = tagEspGen + 1
			local gen = tagEspGen
			if not Value then
				for _, plr in ipairs(Players:GetPlayers()) do
					if plr.Character then removeTagEsp(plr.Character) end
				end
				return
			end
			-- a light check over the (few) players instead of scanning the whole map
			task.spawn(function()
				while tagEspActive and gen == tagEspGen do
					for _, plr in ipairs(Players:GetPlayers()) do
						local char = plr.Character
						if char then
							if char:FindFirstChild("Tag") then
								addTagEsp(char, plr)
							else
								removeTagEsp(char)
							end
						end
					end
					task.wait(0.75)
				end
			end)
		end,
	})
end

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

do
	local FORCE_CLASSES = {
		BodyPosition = true, BodyVelocity = true, BodyForce = true, BodyThrust = true,
		BodyAngularVelocity = true, RocketPropulsion = true, VectorForce = true, LinearVelocity = true,
		AlignPosition = true, LineForce = true, AngularVelocity = true, Torque = true,
	}
	local conns = {}
	local gen = 0

	-- forces made by Boost Hub itself (Fly, Control Bots, ...) are named like this and are left alone
	local function isOwn(inst)
		local n = inst.Name
		return n:sub(1, 8) == "BoostHub" or n:sub(1, 11) == "ControlBots"
	end

	local function stripForce(inst)
		if FORCE_CLASSES[inst.ClassName] and not isOwn(inst) then
			pcall(function() inst:Destroy() end)
		end
	end

	local function otherSide(joint, char)
		local a, b
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			a, b = joint.Part0, joint.Part1
		elseif joint:IsA("Constraint") then
			a = joint.Attachment0 and joint.Attachment0.Parent
			b = joint.Attachment1 and joint.Attachment1.Parent
		end
		if a and not a:IsDescendantOf(char) then return a end
		if b and not b:IsDescendantOf(char) then return b end
		return nil
	end

	local function breakExternalJoints(char, root)
		local ok, joints = pcall(function() return root:GetJoints() end)
		if not ok then return end
		for _, joint in ipairs(joints) do
			if joint.Name ~= "SeatWeld" and not isOwn(joint) and otherSide(joint, char) then
				pcall(function() joint:Destroy() end)
			end
		end
	end

	local function hookCharacter(char, myGen)
		for _, d in ipairs(char:GetDescendants()) do
			stripForce(d)
		end
		if conns.descAdded then conns.descAdded:Disconnect() end
		conns.descAdded = char.DescendantAdded:Connect(function(d)
			if gen == myGen then stripForce(d) end
		end)
	end

	local function stop()
		gen = gen + 1
		for k, c in pairs(conns) do
			if c and c.Disconnect then c:Disconnect() end
			conns[k] = nil
		end
	end

	local function start()
		stop()
		local myGen = gen
		local lastGood, lastChar, graceUntil, jointTimer = nil, nil, 0, 0

		if localPlayer.Character then hookCharacter(localPlayer.Character, myGen) end
		conns.charAdded = localPlayer.CharacterAdded:Connect(function(char)
			hookCharacter(char, myGen)
		end)

		conns.beat = RunService.Heartbeat:Connect(function(dt)
			local char = localPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root then lastGood = nil return end

			-- a fresh character: let the game place it first
			if char ~= lastChar then
				lastChar = char
				lastGood = nil
				graceUntil = os.clock() + 3
			end
			local pos = root.Position
			if os.clock() < graceUntil then
				lastGood = pos
				return
			end

			-- 1) teleports: a jump far larger than walking, falling or flying could cover in one frame is undone
			if lastGood then
				local allowed = 10 + 220 * math.min(dt, 0.25)
				if (pos - lastGood).Magnitude > allowed then
					root.CFrame = CFrame.new(lastGood) * (root.CFrame - root.CFrame.Position)
					root.AssemblyLinearVelocity = Vector3.zero
					return
				end
			end
			lastGood = pos

			-- 2) pulls by speed: sideways speed far above your walk speed is cut back (jumping and falling are untouched)
			if not flyingActive then
				local hum = char:FindFirstChildOfClass("Humanoid")
				local vel = root.AssemblyLinearVelocity
				local flat = Vector3.new(vel.X, 0, vel.Z)
				local maxFlat = ((hum and hum.WalkSpeed) or 16) * 1.5 + 25
				if flat.Magnitude > maxFlat then
					local c = flat.Unit * maxFlat
					root.AssemblyLinearVelocity = Vector3.new(c.X, vel.Y, c.Z)
				end
			end

			-- 3) pulls by joints: anything outside your character welded or roped to you is cut loose
			jointTimer = jointTimer + dt
			if jointTimer >= 0.25 then
				jointTimer = 0
				breakExternalJoints(char, root)
			end
		end)
	end

	PlayerTab:CreateToggle({
		name = "Anti TP / Pull",
		currentValue = false,
		flag = "AntiTpPullToggle",
		callback = function(Value)
			antiTpPullActive = Value
			if Value then start() else stop() end
		end,
	})
end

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
function pathStep(bot, hum, hrp, goalPos)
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

do
	local selectedChapterVote, selectedModeVote = nil, nil
	local NONE_TEXT = "Open lobby menu first"

	local function getVoteOptions(folderName)
		local list = {}
		pcall(function()
			local folder = localPlayer.PlayerGui.MainMenu.PlayMenu.VotingMenu:FindFirstChild(folderName)
			if folder then
				for _, v in ipairs(folder:GetChildren()) do
					if v:IsA("ImageButton") then
						table.insert(list, v.Name)
					end
				end
			end
		end)
		return list
	end

	local function castVote(kind, value)
		pcall(function()
			ReplicatedStorage.Remotes.NewVote:FireServer(kind, value)
		end)
	end

	local function asOptions(list)
		if #list == 0 then return { NONE_TEXT } end
		return list
	end

	local chapterList = getVoteOptions("MapVoting")
	local modeList = getVoteOptions("ModeVoting")

	local ChapterDropdown, ModeDropdown
	ChapterDropdown = TrollingTab:CreateDropdown({
		name = "Vote Chapter",
		options = asOptions(chapterList),
		currentOption = nil,
		multipleOptions = false,
		callback = function(options)
			local choice = resolveDropdownChoice(options)
			if not choice or choice == NONE_TEXT then return end
			selectedChapterVote = choice
			castVote("Map", choice)
		end,
	})
	ModeDropdown = TrollingTab:CreateDropdown({
		name = "Vote Gamemode",
		options = asOptions(modeList),
		currentOption = nil,
		multipleOptions = false,
		callback = function(options)
			local choice = resolveDropdownChoice(options)
			if not choice or choice == NONE_TEXT then return end
			selectedModeVote = choice
			castVote("Piggy", choice)
		end,
	})

	-- the vote lists only exist once the lobby menu has loaded, so keep them fresh (only touches the UI if they changed)
	task.spawn(function()
		local lastChapters, lastModes = table.concat(chapterList, "|"), table.concat(modeList, "|")
		while true do
			task.wait(10)
			local newChapters = getVoteOptions("MapVoting")
			local newModes = getVoteOptions("ModeVoting")
			local c, m = table.concat(newChapters, "|"), table.concat(newModes, "|")
			if c ~= lastChapters then
				lastChapters = c
				updateDropdownOptions(ChapterDropdown, asOptions(newChapters))
			end
			if m ~= lastModes then
				lastModes = m
				updateDropdownOptions(ModeDropdown, asOptions(newModes))
			end
		end
	end)

	local autoVoteActive = false
	local autoVoteGen = 0
	TrollingTab:CreateToggle({
		name = "Auto Vote Chapter + Mode",
		currentValue = false,
		callback = function(Value)
			autoVoteActive = Value
			autoVoteGen = autoVoteGen + 1
			local gen = autoVoteGen
			if not Value then return end
			if not selectedChapterVote and not selectedModeVote then
				notify("Auto Vote", "Select a chapter or gamemode first.", 4)
			end
			task.spawn(function()
				while autoVoteActive and gen == autoVoteGen do
					if selectedChapterVote then castVote("Map", selectedChapterVote) end
					if selectedModeVote then castVote("Piggy", selectedModeVote) end
					task.wait(7.5)
				end
			end)
		end,
	})
end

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
			hrp.CFrame = CFrame.new(-368.912445, -3.70697975, -88.2102509)
		end
	end,
})

FarmTab:CreateButton({
	name = "TP Player Lobby",
	callback = function()
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = CFrame.new(-462.430878, -26.8999672, -92.9122467)
		end
	end,
})

FarmTab:CreateButton({
	name = "TP Main Menu",
	callback = function()
		local char = localPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end

		hrp.CFrame = CFrame.new(-458.074951, -9.62249565, 8.91219902)
		task.wait(0.1)

		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Blacklist

		local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, -15, 0), params)
		if hit and hit.Instance and hit.Instance:IsA("BasePart") then
			hit.Instance.CanCollide = true
		end
	end,
})

FarmTab:CreateButton({
	name = "TP Map Spawn",
	callback = function()
		local char = localPlayer.Character
		if not char then return end
		local voting = localPlayer.PlayerGui:FindFirstChild("MainMenu")
		voting = voting and voting:FindFirstChild("PlayMenu")
		voting = voting and voting:FindFirstChild("VotingMenu")
		voting = voting and voting:FindFirstChild("MapVoting")
		if not voting then
			notify("Teleport", "Map list not found.", 3)
			return
		end
		for _, btn in ipairs(voting:GetChildren()) do
			if btn:IsA("ImageButton") then
				local map = Workspace:FindFirstChild(btn.Name)
				if map then
					char:PivotTo(map:GetPivot())
					return
				end
			end
		end
		notify("Teleport", "No loaded map found.", 3)
	end,
})

FarmTab:CreateButton({
	name = "Map Stealer",
	callback = function()
		local HttpService = game:GetService("HttpService")
		local build = Workspace:FindFirstChild("BuildModel")
		if not build then
			notify("Build Stealer", "BuildModel not found in Workspace.", 3)
			return
		end
		if not writefile then
			notify("Build Stealer", "writefile is not supported by this executor.", 3)
			return
		end

		local data = {}
		for _, object in ipairs(build:GetChildren()) do
			local part = object:FindFirstChild("Base") or object:FindFirstChild("ColorPart")
			if part and part:IsA("BasePart") then
				table.insert(data, {
					Name = object.Name,
					CFrame = { X = part.CFrame.X, Y = part.CFrame.Y, Z = part.CFrame.Z },
					Material = part.Material.Name,
					Color = part.BrickColor.Number,
					Size = { X = part.Size.X, Y = part.Size.Y, Z = part.Size.Z },
					Rotation = { X = part.Rotation.X, Y = part.Rotation.Y, Z = part.Rotation.Z },
				})
			end
		end

		local fileName = "BuildData_" .. tostring(os.time()) .. ".json"
		pcall(function()
			writefile(fileName, HttpService:JSONEncode(data))
		end)
	end,
})

FarmTab:CreateButton({
	name = "Items Unlocker",
	callback = function()
		local PlayersService = game:GetService("Players")
		local UIS = game:GetService("UserInputService")
		local targetParent = gethui and gethui() or game:GetService("CoreGui")

		local existing = targetParent:FindFirstChild("PiggyGui")
		if existing then
			existing:Destroy()
		end

		local PiggyGui = Instance.new("ScreenGui")
		PiggyGui.Name = "PiggyGui"
		PiggyGui.Parent = targetParent
		PiggyGui.ResetOnSpawn = false
		PiggyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

		local Frame = Instance.new("Frame", PiggyGui)
		Frame.Name = "MainFrame"
		Frame.BackgroundColor3 = Color3.fromRGB(24, 24, 27)
		Frame.Position = UDim2.new(0.21, 10, 0.05, 0)
		Frame.Size = UDim2.new(0, 450, 0, 320)
		Frame.Visible = true
		Frame.Active = true
		Frame.BorderSizePixel = 0

		local FrameCorner = Instance.new("UICorner", Frame)
		FrameCorner.CornerRadius = UDim.new(0, 10)

		local FrameStroke = Instance.new("UIStroke", Frame)
		FrameStroke.Color = Color3.fromRGB(250, 204, 21)
		FrameStroke.Thickness = 1.5

		local TitleBar = Instance.new("Frame", Frame)
		TitleBar.Size = UDim2.new(1, 0, 0, 40)
		TitleBar.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
		TitleBar.BorderSizePixel = 0

		local TitleBarCorner = Instance.new("UICorner", TitleBar)
		TitleBarCorner.CornerRadius = UDim.new(0, 10)

		local TitlePatch = Instance.new("Frame", TitleBar)
		TitlePatch.Size = UDim2.new(1, 0, 0.5, 0)
		TitlePatch.Position = UDim2.new(0, 0, 0.5, 0)
		TitlePatch.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
		TitlePatch.BorderSizePixel = 0

		local TitleLabel = Instance.new("TextLabel", TitleBar)
		TitleLabel.Size = UDim2.new(1, -100, 1, 0)
		TitleLabel.Position = UDim2.new(0, 15, 0, 0)
		TitleLabel.BackgroundTransparency = 1
		TitleLabel.Text = "Items Gui (Boost Hub)"
		TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		TitleLabel.Font = Enum.Font.GothamBold
		TitleLabel.TextSize = 15
		TitleLabel.TextXAlignment = Enum.TextXAlignment.Left

		local CloseBtn = Instance.new("TextButton", TitleBar)
		CloseBtn.Size = UDim2.new(0, 22, 0, 22)
		CloseBtn.Position = UDim2.new(1, -28, 0.5, -11)
		CloseBtn.Text = "X"
		CloseBtn.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
		CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		CloseBtn.Font = Enum.Font.GothamBold
		CloseBtn.TextSize = 11
		CloseBtn.BorderSizePixel = 0
		Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(1, 0)

		CloseBtn.MouseButton1Click:Connect(function()
			Frame.Visible = false
		end)

		local TabFrame = Instance.new("Frame", Frame)
		TabFrame.Size = UDim2.new(1, 0, 0, 30)
		TabFrame.Position = UDim2.new(0, 0, 0, 40)
		TabFrame.BackgroundColor3 = Color3.fromRGB(24, 24, 27)
		TabFrame.BorderSizePixel = 0

		local currentMode = "Items"

		local function createTab(name, pos)
			local btn = Instance.new("TextButton", TabFrame)
			btn.Size = UDim2.new(0.5, 0, 1, 0)
			btn.Position = UDim2.new(pos, 0, 0, 0)
			btn.Text = name
			btn.BackgroundColor3 = Color3.fromRGB(39, 39, 42)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.BorderSizePixel = 0
			return btn
		end

		local ItemsTab = createTab("ITEMS COLLECTER", 0)
		local UnlocksTab = createTab("ITEMS UNLOCKER", 0.5)

		local ScrollingFrame = Instance.new("ScrollingFrame", Frame)
		ScrollingFrame.Name = "ScrollingFrame"
		ScrollingFrame.BackgroundTransparency = 1
		ScrollingFrame.Position = UDim2.new(0, 10, 0, 75)
		ScrollingFrame.Size = UDim2.new(1, -20, 1, -105)
		ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
		ScrollingFrame.ScrollBarThickness = 4
		ScrollingFrame.ScrollBarImageColor3 = Color3.fromRGB(250, 204, 21)
		ScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
		ScrollingFrame.BorderSizePixel = 0

		local UIGridLayout = Instance.new("UIGridLayout", ScrollingFrame)
		UIGridLayout.CellSize = UDim2.new(0, 95, 0, 100)
		UIGridLayout.CellPadding = UDim2.new(0, 8, 0, 8)
		UIGridLayout.SortOrder = Enum.SortOrder.Name

		local function updateTabs()
			ItemsTab.BackgroundColor3 = currentMode == "Items" and Color3.fromRGB(234, 179, 8) or Color3.fromRGB(39, 39, 42)
			ItemsTab.TextColor3 = currentMode == "Items" and Color3.fromRGB(16, 16, 16) or Color3.fromRGB(255, 255, 255)
			UnlocksTab.BackgroundColor3 = currentMode == "Unlocks" and Color3.fromRGB(234, 179, 8) or Color3.fromRGB(39, 39, 42)
			UnlocksTab.TextColor3 = currentMode == "Unlocks" and Color3.fromRGB(16, 16, 16) or Color3.fromRGB(255, 255, 255)
			for _, child in ipairs(ScrollingFrame:GetChildren()) do
				if child:IsA("TextButton") then
					child:Destroy()
				end
			end
		end

		ItemsTab.MouseButton1Click:Connect(function()
			currentMode = "Items"
			updateTabs()
		end)
		UnlocksTab.MouseButton1Click:Connect(function()
			currentMode = "Unlocks"
			updateTabs()
		end)

		local Footer = Instance.new("Frame", Frame)
		Footer.Name = "Footer"
		Footer.Size = UDim2.new(1, 0, 0, 24)
		Footer.Position = UDim2.new(0, 0, 1, -24)
		Footer.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
		Footer.BorderSizePixel = 0

		local ItemCountLabel = Instance.new("TextLabel", Footer)
		ItemCountLabel.Size = UDim2.new(1, -10, 1, 0)
		ItemCountLabel.Position = UDim2.new(0, 10, 0, 0)
		ItemCountLabel.BackgroundTransparency = 1
		ItemCountLabel.Text = "Scanning..."
		ItemCountLabel.TextColor3 = Color3.fromRGB(250, 204, 21)
		ItemCountLabel.Font = Enum.Font.Gotham
		ItemCountLabel.TextSize = 11
		ItemCountLabel.TextXAlignment = Enum.TextXAlignment.Left

		local ToggleButton = Instance.new("TextButton", PiggyGui)
		ToggleButton.Size = UDim2.new(0, 56, 0, 56)
		ToggleButton.Position = UDim2.new(0.85, 0, 0.13, 0)
		ToggleButton.Text = "*"
		ToggleButton.BackgroundColor3 = Color3.fromRGB(24, 24, 27)
		ToggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
		ToggleButton.BackgroundTransparency = 0.2
		ToggleButton.Font = Enum.Font.GothamBold
		ToggleButton.TextSize = 24
		ToggleButton.Active = true
		Instance.new("UICorner", ToggleButton).CornerRadius = UDim.new(0, 12)

		local dragging = false
		local dragInput, dragStart, startPos
		local dragThreshold = 5
		local hasMoved = false

		local function updateDrag(input)
			local delta = input.Position - dragStart
			if delta.Magnitude > dragThreshold then
				hasMoved = true
			end
			ToggleButton.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end

		ToggleButton.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				hasMoved = false
				dragStart = input.Position
				startPos = ToggleButton.Position
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						dragging = false
					end
				end)
			end
		end)

		ToggleButton.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				dragInput = input
			end
		end)

		UIS.InputChanged:Connect(function(input)
			if input == dragInput and dragging then
				updateDrag(input)
			end
		end)

		ToggleButton.MouseButton1Up:Connect(function()
			if not hasMoved then
				Frame.Visible = not Frame.Visible
			end
		end)

		local function buildItemFrame(item)
			local ItemFrame = Instance.new("TextButton", ScrollingFrame)
			ItemFrame.Name = item.Name
			ItemFrame.BackgroundColor3 = Color3.fromRGB(39, 39, 42)
			ItemFrame.Size = UDim2.new(0, 100, 0, 100)
			ItemFrame.Text = ""
			Instance.new("UICorner", ItemFrame).CornerRadius = UDim.new(0, 8)

			local View = Instance.new("ViewportFrame", ItemFrame)
			View.Size = UDim2.new(1, 0, 1, -24)
			View.BackgroundTransparency = 1
			pcall(function()
				local viewportclone = item:Clone()
				viewportclone.Parent = View
				local cam = Instance.new("Camera", View)
				local objectPosition = item:IsA("Model") and item:GetPivot().Position or (item:IsA("BasePart") and item.Position or Vector3.zero)
				cam.CFrame = CFrame.new(objectPosition + Vector3.new(0, 3, 1), objectPosition)
				View.CurrentCamera = cam
			end)

			local NameLabel = Instance.new("TextLabel", ItemFrame)
			NameLabel.Size = UDim2.new(1, 0, 0, 24)
			NameLabel.Position = UDim2.new(0, 0, 1, -24)
			NameLabel.BackgroundColor3 = Color3.fromRGB(16, 16, 16)
			NameLabel.Text = item.Name
			NameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			NameLabel.Font = Enum.Font.Gotham
			NameLabel.TextSize = 10

			ItemFrame.MouseButton1Click:Connect(function()
				local character = PlayersService.LocalPlayer.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart")
				if hrp and item and item.Parent then
					local originalPos = hrp.CFrame
					local targetPos = item:IsA("BasePart") and item.CFrame or (item:IsA("Model") and item:GetPivot() or nil)
					if targetPos then
						hrp.CFrame = targetPos + Vector3.new(0, 2, 0)
						task.wait(0.15)
					end
					local interact = item:FindFirstChildOfClass("ClickDetector") or item:FindFirstChildOfClass("ProximityPrompt")
					if interact then
						pcall(function()
							if interact:IsA("ClickDetector") and fireclickdetector then
								fireclickdetector(interact)
							elseif interact:IsA("ProximityPrompt") and fireproximityprompt then
								fireproximityprompt(interact)
							end
						end)
					end
					task.wait(0.05)
					if currentMode == "Unlocks" then
						for _, lock in ipairs(Workspace:GetDescendants()) do
							if lock:IsA("StringValue") and lock.Value == item.Name then
								for _, click in ipairs(lock.Parent:GetDescendants()) do
									if click:IsA("ClickDetector") then
										local clickCF
										if click.Parent:IsA("Model") then
											clickCF = click.Parent.PrimaryPart and click.Parent.PrimaryPart.CFrame or click.Parent:GetPivot()
										elseif click.Parent:IsA("BasePart") then
											clickCF = click.Parent.CFrame
										end
										if clickCF then
											hrp.CFrame = clickCF + Vector3.new(0, 2, 0)
											task.wait(0.05)
										end
										if fireclickdetector then
											pcall(function() fireclickdetector(click) end)
										end
										task.wait(0.05)
										break
									end
								end
							end
						end
					end
					hrp.CFrame = originalPos
				end
			end)
		end

		updateTabs()

		task.spawn(function()
			while PiggyGui.Parent do
				if Frame.Visible then
					local folder = Workspace:FindFirstChild("ItemFolder1")
					if folder then
						local validItems = {}
						local locks = {}
						if currentMode == "Unlocks" then
							for _, v in ipairs(Workspace:GetDescendants()) do
								if v:IsA("StringValue") then
									table.insert(locks, v)
								end
							end
						end

						for _, obj in ipairs(folder:GetChildren()) do
							local hasPrompt = obj:FindFirstChildOfClass("ClickDetector") or obj:FindFirstChildOfClass("ProximityPrompt")
							local isHidden = obj:IsA("BasePart") and obj.Transparency == 1
							if hasPrompt and not isHidden then
								if currentMode == "Unlocks" then
									for _, lock in ipairs(locks) do
										if lock.Value == obj.Name then
											table.insert(validItems, obj)
											break
										end
									end
								else
									table.insert(validItems, obj)
								end
							end
						end

						ItemCountLabel.Text = #validItems .. " " .. currentMode .. " found"

						for _, item in ipairs(validItems) do
							if not ScrollingFrame:FindFirstChild(item.Name) then
								buildItemFrame(item)
							end
						end
						for _, child in ipairs(ScrollingFrame:GetChildren()) do
							if child:IsA("TextButton") then
								local stillValid = false
								for _, v in ipairs(validItems) do
									if v.Name == child.Name then
										stillValid = true
										break
									end
								end
								if not stillValid then
									child:Destroy()
								end
							end
						end
					end
				end
				task.wait(1)
			end
		end)

	end,
})

FarmTab:CreateButton({
	name = "Farm Tool Setup",
	callback = function()
		local playerGui = localPlayer:WaitForChild("PlayerGui")
		local backpack = localPlayer:WaitForChild("Backpack")

		if backpack:FindFirstChild("Farm Tool") then
			backpack["Farm Tool"]:Destroy()
		end
		if localPlayer.Character and localPlayer.Character:FindFirstChild("Farm Tool") then
			localPlayer.Character["Farm Tool"]:Destroy()
		end
		if playerGui:FindFirstChild("BoostHubFarmGui") then
			playerGui.BoostHubFarmGui:Destroy()
		end

		local selectedDoor = nil
		local selectionBox = Instance.new("SelectionBox")
		selectionBox.Name = "FarmToolHighlight"
		selectionBox.Color3 = Color3.fromRGB(0, 255, 140)
		selectionBox.LineThickness = 0.08
		selectionBox.SurfaceTransparency = 0.75
		selectionBox.SurfaceColor3 = Color3.fromRGB(0, 255, 140)
		selectionBox.Parent = Workspace

		local farmGui = Instance.new("ScreenGui")
		farmGui.Name = "BoostHubFarmGui"
		farmGui.ResetOnSpawn = false
		farmGui.Parent = playerGui

		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromOffset(220, 118)
		frame.Position = UDim2.new(0.5, -110, 0.72, 0)
		frame.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
		frame.BorderSizePixel = 0
		frame.Visible = false
		frame.Parent = farmGui
		Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -16, 0, 28)
		titleLbl.Position = UDim2.fromOffset(8, 6)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Text = "Door: None"
		titleLbl.TextColor3 = Color3.fromRGB(235, 235, 245)
		titleLbl.TextSize = 13
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.Parent = frame

		local confirmBtn = Instance.new("TextButton")
		confirmBtn.Size = UDim2.new(1, -16, 0, 32)
		confirmBtn.Position = UDim2.fromOffset(8, 38)
		confirmBtn.BackgroundColor3 = Color3.fromRGB(45, 165, 95)
		confirmBtn.Text = "Confirm Door & Farm"
		confirmBtn.TextColor3 = Color3.new(1, 1, 1)
		confirmBtn.TextSize = 13
		confirmBtn.Font = Enum.Font.GothamBold
		confirmBtn.Parent = frame
		Instance.new("UICorner", confirmBtn).CornerRadius = UDim.new(0, 7)

		local clearBtn = Instance.new("TextButton")
		clearBtn.Size = UDim2.new(1, -16, 0, 26)
		clearBtn.Position = UDim2.fromOffset(8, 76)
		clearBtn.BackgroundColor3 = Color3.fromRGB(65, 65, 75)
		clearBtn.Text = "Cancel / Clear"
		clearBtn.TextColor3 = Color3.fromRGB(220, 220, 225)
		clearBtn.TextSize = 12
		clearBtn.Font = Enum.Font.Gotham
		clearBtn.Parent = frame
		Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 7)

		local function getPartCFrame(inst)
			if not inst then return nil end
			if inst:IsA("BasePart") then return inst.CFrame end
			if inst:IsA("Model") then
				return inst:GetPivot()
			end
			if inst.Parent and inst.Parent:IsA("BasePart") then
				return inst.Parent.CFrame
			end
			if inst.Parent and inst.Parent:IsA("Model") then
				return inst.Parent:GetPivot()
			end
			return nil
		end

		local function findClickable(inst)
			if not inst then return nil end
			local cd = inst:FindFirstChildOfClass("ClickDetector") or (inst.Parent and inst.Parent:FindFirstChildOfClass("ClickDetector"))
			if cd then return "ClickDetector", cd end
			local pp = inst:FindFirstChildOfClass("ProximityPrompt") or (inst.Parent and inst.Parent:FindFirstChildOfClass("ProximityPrompt"))
			if pp then return "ProximityPrompt", pp end
			return nil, nil
		end

		confirmBtn.MouseButton1Click:Connect(function()
			if not selectedDoor or not selectedDoor.Parent then
				notify("Farm Tool", "No valid door selected.", 3)
				return
			end
			local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
			local targetCF = getPartCFrame(selectedDoor)
			if hrp and targetCF then
				hrp.CFrame = targetCF * CFrame.new(0, 0, 4) + Vector3.new(0, 2, 0)
				task.wait(0.15)
				local kind, trigger = findClickable(selectedDoor)
				if kind == "ClickDetector" and fireclickdetector then
					pcall(function() fireclickdetector(trigger) end)
				elseif kind == "ProximityPrompt" and fireproximityprompt then
					pcall(function() fireproximityprompt(trigger) end)
				end
			end
		end)

		clearBtn.MouseButton1Click:Connect(function()
			selectedDoor = nil
			selectionBox.Adornee = nil
			titleLbl.Text = "Door: None"
			frame.Visible = false
		end)

		local highlightTool = Instance.new("Tool")
		highlightTool.Name = "Farm Tool"
		highlightTool.ToolTip = "Equip, click a door, then press Confirm"
		highlightTool.RequiresHandle = false
		highlightTool.Parent = backpack

		local equipped = false
		local clickConn

		highlightTool.Equipped:Connect(function()
			equipped = true
			frame.Visible = true
			if clickConn then clickConn:Disconnect() end
			clickConn = mouse.Button1Down:Connect(function()
				if not equipped then return end
				local target = mouse.Target
				if target then
					local doorCandidate = target
					if target.Parent and (target.Parent:FindFirstChildOfClass("ClickDetector") or target.Parent:FindFirstChildOfClass("ProximityPrompt") or string.find(string.lower(target.Parent.Name), "door")) then
						doorCandidate = target.Parent
					end
					selectedDoor = doorCandidate
					selectionBox.Adornee = doorCandidate:IsA("BasePart") and doorCandidate or target
					titleLbl.Text = "Door: " .. doorCandidate.Name
					frame.Visible = true
				end
			end)
		end)

		highlightTool.Unequipped:Connect(function()
			equipped = false
			if clickConn then
				clickConn:Disconnect()
				clickConn = nil
			end
		end)

		highlightTool.Destroying:Connect(function()
			if clickConn then clickConn:Disconnect() end
			if selectionBox then selectionBox:Destroy() end
			if farmGui then farmGui:Destroy() end
		end)

	end,
})

local autoBlueprintsActive = false
FarmTab:CreateToggle({
	name = "Auto Find Blueprints",
	currentValue = false,
	flag = "AutoFindBlueprintsToggle",
	callback = function(Value)
		autoBlueprintsActive = Value
		if Value then
			task.spawn(function()
				local meshIds = { "60791940" }
				while autoBlueprintsActive do
					local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						for _, child in ipairs(Workspace:GetDescendants()) do
							if child:IsA("Part") and child:FindFirstChildOfClass("ClickDetector") then
								for _, mesh in ipairs(child:GetChildren()) do
									if mesh:IsA("SpecialMesh") then
										for _, id in ipairs(meshIds) do
											if tostring(mesh.MeshId):find(id) then
												local orig = hrp.CFrame
												hrp.CFrame = child.CFrame * CFrame.new(0, 3, 0)
												task.wait(0.2)
												fireclickdetector(child:FindFirstChildOfClass("ClickDetector"))
												task.wait(0.3)
												hrp.CFrame = orig
												break
											end
										end
									end
								end
							end
						end
					end
					task.wait(2)
				end
			end)
		end
	end,
})

local autoPagesActive = false
FarmTab:CreateToggle({
	name = "Auto Find Pages",
	currentValue = false,
	flag = "AutoFindPagesToggle",
	callback = function(Value)
		autoPagesActive = Value
		if Value then
			task.spawn(function()
				local targetId = "rbxassetid://6714051581"
				while autoPagesActive do
					local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						for _, child in ipairs(Workspace:GetDescendants()) do
							if child:IsA("Part") then
								local cd = child:FindFirstChildOfClass("ClickDetector")
								if cd then
									for _, mesh in ipairs(child:GetChildren()) do
										if mesh:IsA("SpecialMesh") and mesh.MeshId == targetId then
											local orig = hrp.CFrame
											hrp.CFrame = child.CFrame + Vector3.new(0, 3, 0)
											task.wait(0.2)
											fireclickdetector(cd)
											task.wait(0.3)
											hrp.CFrame = orig
										end
									end
								end
							end
						end
					end
					task.wait(2)
				end
			end)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Breakout Skin",
	callback = function()
		local b = Workspace:FindFirstChild("Bunker") or Workspace:FindFirstChild("Bunker", true)
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		if b then
			hrp.CFrame = CFrame.new(821.329407, 13.0502357, -81.8983536)
			task.wait(0.3)
			local loaded = Workspace:FindFirstChild("LoadedMap")
			local part4 = loaded and loaded:FindFirstChild("Part4")
			local rope = part4 and part4:FindFirstChild("ObstacleCourse")
			local post2 = rope and rope:FindFirstChild("RopeEvent") and rope.RopeEvent:FindFirstChild("Post2")
			if post2 then
				pcall(function() post2:Destroy() end)
			end
		else
			notify("Breakout", "Bunker map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Phenna Skin",
	callback = function()
		local map = Workspace:FindFirstChild("Temple") or Workspace:FindFirstChild("Temple", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp and folder then
			for _, can in ipairs(folder:GetChildren()) do
				if can.Name == "Candle" then
					local cf = can:IsA("BasePart") and can.CFrame or (can:IsA("Model") and can:GetPivot())
					if cf then
						hrp.CFrame = cf + Vector3.new(0, 3, 0)
						task.wait(0.25)
					end
					local cd = can:FindFirstChildOfClass("ClickDetector") or can:FindFirstChildWhichIsA("ClickDetector", true)
					if cd and fireclickdetector then
						pcall(function() fireclickdetector(cd) end)
					end
				end
			end
		else
			notify("Temple", "Temple map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Laura Skin",
	callback = function()
		local map = Workspace:FindFirstChild("Camp") or Workspace:FindFirstChild("Camp", true)
		if map then
			for _, value in ipairs(map:GetDescendants()) do
				if value:IsA("Decal") and string.find(tostring(value.Texture), "6075543224") then
					local cd = value.Parent and (value.Parent:FindFirstChildOfClass("ClickDetector") or value.Parent:FindFirstChildWhichIsA("ClickDetector", true))
					if cd and fireclickdetector then
						pcall(function() fireclickdetector(cd) end)
					end
				end
			end
		else
			notify("Camp", "Camp map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Bela Skin",
	callback = function()
		local map = Workspace:FindFirstChild("Mansion") or Workspace:FindFirstChild("Mansion", true)
		if map then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
		else
			notify("Mansion", "Mansion map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Mall: Wrench + Hard",
	callback = function()
		local map = Workspace:FindFirstChild("Mall") or Workspace:FindFirstChild("Mall", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
			if folder then
				for _, w in ipairs(folder:GetChildren()) do
					if w.Name == "Wrench" then
						local cf = w:IsA("BasePart") and w.CFrame or (w:IsA("Model") and w:GetPivot())
						if cf then
							hrp.CFrame = cf + Vector3.new(0, 3, 0)
							task.wait(0.2)
						end
						local cd = w:FindFirstChildOfClass("ClickDetector") or w:FindFirstChildWhichIsA("ClickDetector", true)
						if cd and fireclickdetector then
							pcall(function() fireclickdetector(cd) end)
						end
					end
				end
			end
		else
			notify("Mall", "Mall map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Plant: Items + Hard",
	callback = function()
		local map = Workspace:FindFirstChild("Plant") or Workspace:FindFirstChild("Plant", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
			if folder then
				for _, item in ipairs(folder:GetChildren()) do
					local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
					local cd = item:FindFirstChildOfClass("ClickDetector") or item:FindFirstChildWhichIsA("ClickDetector", true)
					local pp = item:FindFirstChildOfClass("ProximityPrompt") or item:FindFirstChildWhichIsA("ProximityPrompt", true)
					if part and (cd or pp) then
						hrp.CFrame = part.CFrame + Vector3.new(0, 3, 0)
						task.wait(0.2)
						if cd and fireclickdetector then
							pcall(function() fireclickdetector(cd) end)
						elseif pp and fireproximityprompt then
							pcall(function() fireproximityprompt(pp) end)
						end
					end
				end
			end
		else
			notify("Plant", "Plant map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Hunt: Past",
	callback = function()
		local map = Workspace:FindFirstChild("TimeTravel") or Workspace:FindFirstChild("TimeTravel", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp and folder then
			for _, yk in ipairs(folder:GetChildren()) do
				if yk.Name == "YellowKey" and yk:FindFirstChild("Item") then
					hrp.CFrame = yk.Item.CFrame + Vector3.new(0, 3, 0)
					task.wait(0.2)
					local pp = yk.Item:FindFirstChildOfClass("ProximityPrompt")
					if pp and fireproximityprompt then
						pcall(function() fireproximityprompt(pp) end)
					end
				end
			end
		else
			notify("The Hunt", "TimeTravel map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Holiday: Hard Mode",
	callback = function()
		local map = Workspace:FindFirstChild("Theater") or Workspace:FindFirstChild("Theater", true)
		if map then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
		else
			notify("Holiday Spirit", "Theater map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Decay: Crossbow",
	callback = function()
		local map = Workspace:FindFirstChild("Bunny") or Workspace:FindFirstChild("Bunny", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp and folder and folder:FindFirstChild("Crossbow") then
			local cbItem = folder.Crossbow
			local cf = cbItem:IsA("BasePart") and cbItem.CFrame or (cbItem:IsA("Model") and cbItem:GetPivot())
			if cf then
				hrp.CFrame = cf + Vector3.new(0, 3, 0)
				task.wait(0.3)
			end
			local pp = cbItem:FindFirstChildOfClass("ProximityPrompt") or cbItem:FindFirstChildWhichIsA("ProximityPrompt", true)
			if pp and fireproximityprompt then
				pcall(function() fireproximityprompt(pp) end)
			end
		else
			notify("Decay", "Bunny chapter not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Delirium: Platform",
	callback = function()
		local loaded = Workspace:FindFirstChild("LoadedMap")
		local forest = loaded and loaded:FindFirstChild("ForestPart1")
		if forest then
			local part = Instance.new("Part")
			part.Parent = Workspace
			part.Size = Vector3.new(10, 1.5, 10)
			part.Anchored = true
			part.CFrame = CFrame.new(-300.542755, 249.32283, -594.703308)
			local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.CFrame = part.CFrame + Vector3.new(0, 3, 0)
			end
		else
			notify("Delirium", "Delirium map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Hunt: Future",
	callback = function()
		local map = Workspace:FindFirstChild("TimeTravel") or Workspace:FindFirstChild("TimeTravel", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not (map and hrp and folder) then
			notify("The Hunt", "TimeTravel map not detected!", 3)
			return
		end

		for _, elek in ipairs(folder:GetChildren()) do
			if elek.Name == "ElevatorKey" and elek:FindFirstChild("Item") then
				hrp.CFrame = elek.Item.CFrame + Vector3.new(0, 3, 0)
				task.wait(0.3)
				local pp = elek.Item:FindFirstChildOfClass("ProximityPrompt")
				if pp and fireproximityprompt then
					pcall(function() fireproximityprompt(pp) end)
				end
			end
		end

		for _, cf in ipairs({
			CFrame.new(548.789856, 408.825012, 287.943878),
			CFrame.new(413.911926, 408.199982, 396.380157),
			CFrame.new(538.059875, 424.45929, 351.074829),
		}) do
			hrp.CFrame = cf
			task.wait(0.25)
			for _, desc in ipairs(Workspace:GetDescendants()) do
				if desc:IsA("ClickDetector") and desc.Parent and desc.Parent:IsA("BasePart") then
					if (hrp.Position - desc.Parent.Position).Magnitude < 40 and fireclickdetector then
						pcall(function() fireclickdetector(desc) end)
						break
					end
				end
			end
		end
	end,
})

QuestsTab:CreateButton({
	name = "TP EXE House",
	callback = function()
		pcall(function()
			game:GetService("TeleportService"):Teleport(17687435907, localPlayer)
		end)
	end,
})

QuestsTab:CreateButton({
	name = "EXE: Auto Win",
	callback = function()
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		local folder = Workspace:FindFirstChild("ItemFolder1")
		if not hrp then return end

		if folder then
			for _, key in ipairs(folder:GetChildren()) do
				local cf = key:IsA("BasePart") and key.CFrame or (key:IsA("Model") and key:GetPivot())
				if cf then
					hrp.CFrame = cf + Vector3.new(0, 2, 0)
					task.wait(0.15)
				end
				local cd = key:FindFirstChildOfClass("ClickDetector") or key:FindFirstChildWhichIsA("ClickDetector", true)
				if cd and fireclickdetector then
					pcall(function() fireclickdetector(cd) end)
				end
			end
		end
		hrp.CFrame = CFrame.new(184.999969, 17.5, -98)
	end,
})

-- ============================================================
-- Auto Tio & Auto 3 Veggieteers (used with permission from the original script owner)
-- ============================================================
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local questBusy = false
local docksFreezeConn = nil

local questBusySince = 0
local function runQuest(label, fn)
	if questBusy and os.clock() - questBusySince < 240 then
		notify(label, "Another quest part is still running.", 3)
		return
	end
	questBusy = true
	questBusySince = os.clock()
	local ok, err = pcall(fn)
	questBusy = false
	if not ok then
		notify(label, "Stopped: " .. tostring(err):sub(1, 90), 5)
	end
end

local function questCharacter()
	local char = localPlayer.Character or localPlayer.CharacterAdded:Wait()
	return char, char:WaitForChild("HumanoidRootPart")
end

local function setCharacterCollide(char, state)
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = state
		end
	end
end

local function fireClick(detector)
	if detector and fireclickdetector then
		pcall(function()
			fireclickdetector(detector)
		end)
	end
end

local function firePrompt(prompt)
	if prompt and fireproximityprompt then
		pcall(function()
			fireproximityprompt(prompt)
		end)
	end
end

-- Tio parts: delete every ProximityPrompt (they break the quest) and keep deleting new ones
local promptGuard = { conn = nil, expires = 0 }

local function releasePromptGuard()
	promptGuard.expires = 0
	if promptGuard.conn then
		promptGuard.conn:Disconnect()
		promptGuard.conn = nil
	end
end

local function holdPromptGuard(seconds)
	local expiry = os.clock() + seconds
	if expiry > promptGuard.expires then
		promptGuard.expires = expiry
	end
	if promptGuard.conn then return end
	promptGuard.conn = Workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("ProximityPrompt") then
			pcall(function() inst:Destroy() end)
		end
	end)
	task.spawn(function()
		while promptGuard.conn and os.clock() < promptGuard.expires do
			task.wait(1)
		end
		if promptGuard.conn then
			promptGuard.conn:Disconnect()
			promptGuard.conn = nil
		end
	end)
	local count = 0
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			pcall(function() d:Destroy() end)
		end
		count = count + 1
		if count % 2000 == 0 then
			task.wait()
		end
	end
end

-- Walks to an item and clicks it, retrying once if it is still on the ground afterwards
local function grabItem(item, delay)
	delay = delay or 0.3
	local _, hrp = questCharacter()
	local home = item.Parent
	for _ = 1, 2 do
		if not item.Parent or item.Parent ~= home then
			return true
		end
		hrp.CFrame = item:GetPivot()
		task.wait(delay)
		fireClick(item:FindFirstChildOfClass("ClickDetector") or item:FindFirstChildWhichIsA("ClickDetector", true))
		task.wait(delay)
	end
	return not item.Parent or item.Parent ~= home
end

-- Pins a piggy bot to the ground so it can't chase you while a quest part runs
local function freezePiggyNpc(model)
	if not model:IsA("Model") or not model:FindFirstChild("Enemy") or model:FindFirstChild("ToolRequired") then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if hum and root and model.Parent and model.Parent.Name == "PiggyNPC" then
		hum.PlatformStand = true
		local bv = Instance.new("BodyVelocity")
		bv.Velocity = Vector3.new(0, -1000, 0)
		bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
		bv.P = math.huge
		bv.Parent = root
		return true
	end
	return false
end

-- Freezes every current piggy bot and watches for new ones (no full-map scans)
local function watchAndFreezePiggyBots(firstNewOnly, existingOnly)
	local folder = Workspace:FindFirstChild("PiggyNPC")
	if not folder then return nil end
	for _, model in ipairs(folder:GetChildren()) do
		freezePiggyNpc(model)
	end
	if existingOnly then return nil end
	local conn
	conn = folder.ChildAdded:Connect(function(model)
		task.defer(function()
			if freezePiggyNpc(model) and firstNewOnly and conn then
				conn:Disconnect()
				conn = nil
			end
		end)
	end)
	return conn
end

-- Picks up an item from ItemFolder1, then uses it on whatever asks for it
local function pickAndUseItem(name, delay)
	delay = delay or 0.45
	local _, hrp = questCharacter()
	local folder = Workspace:FindFirstChild("ItemFolder1")
	local item = folder and folder:FindFirstChild(name)
	if not item then return end
	task.wait(0.01)
	grabItem(item, delay)
	for _, v in ipairs(Workspace:GetDescendants()) do
		if v:IsA("StringValue") and v.Value == name then
			local parent = v.Parent
			if parent then
				fireClick(parent:FindFirstChildOfClass("ClickDetector"))
			end
		end
	end
end

-- ---------------- Tio ----------------

local function tioDocks()
	if not Workspace:FindFirstChild("Docks") then
		notify("Tio", "Docks map not detected.", 4)
		return
	end
	local char, hrp = questCharacter()
	setCharacterCollide(char, false)
	if docksFreezeConn then
		docksFreezeConn:Disconnect()
		docksFreezeConn = nil
	end
	docksFreezeConn = watchAndFreezePiggyBots(false)

	local function equipBackpackTools()
		for _, tool in ipairs(localPlayer.Backpack:GetChildren()) do
			if tool:IsA("Tool") then
				tool.Parent = char
			end
		end
	end

	local function collectAndUse(name)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local item = folder and folder:FindFirstChild(name)
		if not item then return end
		grabItem(item, 0.3)
		for _, v in ipairs(Workspace:GetDescendants()) do
			if v:IsA("StringValue") and v.Value == name then
				local target = v.Parent
				if target then
					local part = target:IsA("BasePart") and target or target:FindFirstChildWhichIsA("BasePart", true)
					if part then
						hrp.CFrame = part.CFrame
						task.wait(0.3)
					end
					equipBackpackTools()
					task.wait(0.2)
					for _, d in ipairs(target:GetDescendants()) do
						if d:IsA("ClickDetector") then
							fireClick(d)
							break
						end
					end
					task.wait(0.2)
					break
				end
			end
		end
	end

	collectAndUse("Hammer")
	collectAndUse("YellowKey")
	task.wait(0.45)
	collectAndUse("WhiteKey")
	collectAndUse("RedKey")
	collectAndUse("Candle")
	collectAndUse("GreenKey")
	task.wait(0.45)

	local readCFrames = {
		CFrame.new(1686.40698, 192.109055, -1061.74512),
		CFrame.new(1628.36963, 170.006943, -1142.4574),
		CFrame.new(1553.06958, 167.754852, -1136.25732),
	}
	local dialCFrames = {
		CFrame.new(1513.83679, 193.122147, -1100.17017),
		CFrame.new(1513.83679, 192.231522, -1100.17017),
		CFrame.new(1513.83679, 191.340881, -1100.17017),
	}
	local function findPartAt(cf)
		for _, p in ipairs(Workspace:GetDescendants()) do
			if p:IsA("BasePart") and (p.CFrame.Position - cf.Position).Magnitude <= 0.2 then
				return p
			end
		end
		return nil
	end

	local wanted = {}
	for i, cf in ipairs(readCFrames) do
		local part = findPartAt(cf)
		local gui = part and part:FindFirstChildWhichIsA("SurfaceGui")
		local label = gui and gui:FindFirstChildWhichIsA("TextLabel")
		if label then
			wanted[i] = tonumber(label.Text)
		end
	end

	hrp.CFrame = CFrame.new(1517.21143, 189.046921, -1100.21704)
	task.wait(0.5)
	for i, target in ipairs(wanted) do
		local dial = findPartAt(dialCFrames[i])
		local detector = dial and dial:FindFirstChildOfClass("ClickDetector")
		local value = dial and dial:FindFirstChildOfClass("IntValue")
		if detector and value then
			local tries = 0
			while value.Value ~= target and tries < 60 do
				fireClick(detector)
				task.wait(0.1)
				tries = tries + 1
			end
		end
	end
	hrp.CFrame = CFrame.new(1495.00391, 190.695953, -1108.08777)
end

local function tioCamp()
	local camp = Workspace:FindFirstChild("Camp")
	if not camp then
		notify("Tio", "Camp map not detected.", 4)
		return
	end
	local char, hrp = questCharacter()
	local startCFrame = hrp.CFrame
	setCharacterCollide(char, false)

	local function findButton(text)
		for _, d in ipairs(camp:GetDescendants()) do
			if d:IsA("TextLabel") and d.Text == text then
				return d.Parent.Parent
			end
		end
		return nil
	end

	local function press(part)
		if part and part:IsA("BasePart") then
			task.wait(0.2)
			fireClick(part:FindFirstChildOfClass("ClickDetector"))
		end
	end

	hrp.CFrame = CFrame.new(-1420.61768, 335.795959, 334.345459, 0.0117773721, 2.31783979e-8, -0.99993062, 7.53942242e-9, 1, 2.32688055e-8, 0.99993062, -7.81294496e-9, 0.0117773721)
	for _, key in ipairs({ "4", "6", "7", "8", "5", "4" }) do
		press(findButton(key))
		task.wait(0.5)
	end
	for _, d in ipairs(camp:GetDescendants()) do
		if d:IsA("Decal") and d.Texture == "http://www.roblox.com/asset/?id=168702527" then
			press(d.Parent)
			break
		end
	end
	task.wait(0.45)
	hrp.CFrame = startCFrame
	setCharacterCollide(char, true)
end

local function tioLab()
	local lab = Workspace:FindFirstChild("Lab")
	if not lab then
		notify("Tio", "Lab map not detected.", 4)
		return
	end
	local char, hrp = questCharacter()
	local folder = Workspace:FindFirstChild("ItemFolder1")
	local wrench = folder and folder:FindFirstChild("Wrench")
	if wrench then
		local startCFrame = hrp.CFrame
		task.wait(0.01)
		grabItem(wrench, 0.45)
		for _, v in ipairs(Workspace:GetDescendants()) do
			if v:IsA("StringValue") and v.Value == "Wrench" then
				for _, d in ipairs(v.Parent:GetDescendants()) do
					if d:IsA("ClickDetector") then
						fireClick(d)
					end
				end
			end
		end
		hrp.CFrame = startCFrame
	end
	task.wait(0.25)

	local function press(part)
		if part and part:IsA("BasePart") then
			task.wait(0.4)
			fireClick(part:FindFirstChildOfClass("ClickDetector"))
		end
	end

	local codeValue
	for _, d in ipairs(lab:GetDescendants()) do
		if d:IsA("Decal") then
			local p = d.Parent
			p = p and p.Parent
			p = p and p.Parent
			p = p and p.Parent
			local iv = p and p:FindFirstChildOfClass("IntValue")
			if iv then
				codeValue = iv
				break
			end
		end
	end

	local digitSymbols = {
		["1"] = {
			"http://www.roblox.com/asset/?id=7909837414",
			"http://www.roblox.com/asset/?id=7909829734",
			"http://www.roblox.com/asset/?id=7909840082"
		},
		["2"] = {
			"http://www.roblox.com/asset/?id=7909815725",
			"http://www.roblox.com/asset/?id=7909832607",
			"http://www.roblox.com/asset/?id=7909837414"
		},
		["3"] = {
			"http://www.roblox.com/asset/?id=7909815725",
			"http://www.roblox.com/asset/?id=7909851715",
			"http://www.roblox.com/asset/?id=7909849032",
			"http://www.roblox.com/asset/?id=7909836119",
			"http://www.roblox.com/asset/?id=7909836119"
		},
		["4"] = {
			"http://www.roblox.com/asset/?id=7909840082",
			"http://www.roblox.com/asset/?id=7909837414",
			"http://www.roblox.com/asset/?id=7909819471",
			"http://www.roblox.com/asset/?id=7909849032"
		},
		["5"] = {
			"http://www.roblox.com/asset/?id=7909840082",
			"http://www.roblox.com/asset/?id=7909814042",
			"http://www.roblox.com/asset/?id=7909827446",
			"http://www.roblox.com/asset/?id=7909836119"
		},
		["6"] = {
			"http://www.roblox.com/asset/?id=7909854318",
			"http://www.roblox.com/asset/?id=7909814042",
			"http://www.roblox.com/asset/?id=7909927579"
		},
		["7"] = {
			"http://www.roblox.com/asset/?id=7909854318",
			"http://www.roblox.com/asset/?id=7909836119",
			"http://www.roblox.com/asset/?id=7909827446",
			"http://www.roblox.com/asset/?id=7909836119",
			"http://www.roblox.com/asset/?id=7909829734"
		},
		["8"] = {
			"http://www.roblox.com/asset/?id=7909836119",
			"http://www.roblox.com/asset/?id=7909814042",
			"http://www.roblox.com/asset/?id=7909846695",
			"http://www.roblox.com/asset/?id=7909851715",
			"http://www.roblox.com/asset/?id=7909815725"
		},
		["9"] = {
			"http://www.roblox.com/asset/?id=7909829734",
			"http://www.roblox.com/asset/?id=7909814042",
			"http://www.roblox.com/asset/?id=7909829734",
			"http://www.roblox.com/asset/?id=7909836119"
		}
	}

	local buttonCache = {}
	hrp.CFrame = CFrame.new(-1211.47327, 149.625015, -399.902496, 0.0222649388, -2.01946424e-8, 0.999752104, -7.13673742e-8, 1, 2.17890328e-8, -0.999752104, -7.18348119e-8, 0.0222649388)
	if codeValue then
		local digits = tostring(codeValue.Value)
		for i = 1, #digits do
			local symbols = digitSymbols[digits:sub(i, i)]
			if symbols then
				for _, texture in ipairs(symbols) do
					if buttonCache[texture] then
						press(buttonCache[texture])
						task.wait(0.5)
					else
						for _, d in ipairs(lab:GetDescendants()) do
							if d:IsA("Decal") and d.Texture == texture then
								buttonCache[texture] = d.Parent
								press(d.Parent)
								task.wait(0.5)
								break
							end
						end
					end
				end
			end
		end
	end
	task.wait(0.5)
	for _, d in ipairs(lab:GetDescendants()) do
		if d:IsA("Decal") and d.Texture == "http://www.roblox.com/asset/?id=168702527" then
			press(d.Parent)
			break
		end
	end
end

local function tioChase()
	local map = Workspace:FindFirstChild("LoadedMap")
	if not (map and map:FindFirstChild("Phase1Events")) then
		notify("Tio", "Chase part not detected.", 4)
		return
	end
	local char, hrp = questCharacter()
	setCharacterCollide(char, false)
	hrp.CFrame = CFrame.new(-1698.177, 121.329437, -372.648834, -0.99852097, -4.99183308e-8, 0.0543680713, -4.70742059e-8, 1, 5.35930234e-8, -0.0543680713, 5.09544229e-8, -0.99852097)
	notify("Tio", "Complete this part manually.", 5)
end

local function tioFinalBattle()
	local map = Workspace:FindFirstChild("LoadedMap")
	local phase2 = map and map:FindFirstChild("Phase2Events")
	if not phase2 then
		notify("Tio", "Final Battle not detected.", 4)
		return
	end
	local wanted = { WoodenSword = true, Grass = true, Carrot = true, Bone = true, Bat = true, RustySword = true }
	for _, item in ipairs(phase2:GetChildren()) do
		if wanted[item.Name] then
			local script = item:FindFirstChildOfClass("Script")
			if script and string.match(script.Name, "Item") then
				local char = localPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp then
					task.wait(0.01)
					grabItem(item, 0.2)
					for _, v in ipairs(Workspace:GetDescendants()) do
						if v:IsA("StringValue") and v.Name == "ToolRequired" and v.Value == item.Name then
							for _, d in ipairs(v.Parent:GetDescendants()) do
								if d:IsA("ClickDetector") then
									fireClick(d)
									break
								end
							end
						end
					end
				end
			end
		end
	end
	local function pinDown(name)
		local npc = phase2:FindFirstChild(name)
		local root = npc and npc:FindFirstChild("HumanoidRootPart")
		if root then
			local bv = Instance.new("BodyVelocity")
			bv.Velocity = Vector3.new(0, -1000, 0)
			bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			bv.P = math.huge
			bv.Parent = root
		end
	end
	pinDown("Sentinel1")
	pinDown("Sentinel2")
	local tio = phase2:FindFirstChild("TIOPhase2")
	local tioHum = tio and tio:FindFirstChildOfClass("Humanoid")
	if tioHum then
		tioHum.PlatformStand = true
	end
end

-- ---------------- Veggieteers ----------------

local function veggieHospital()
	if not Workspace:FindFirstChild("Hospital") then
		notify("Veggieteers", "Hospital map not detected.", 4)
		return
	end
	local _, hrp = questCharacter()
	for _, name in ipairs({ "WhiteKey", "Hammer", "Plank" }) do
		pickAndUseItem(name)
	end
	task.wait(0.45)
	local tbl = Workspace.LoadedMap.Part1.Table
	local drawer = tbl.Drawer.MainPart
	if drawer then
		hrp.CFrame = drawer.CFrame
		task.wait(0.45)
		firePrompt(drawer.Attachment.ProximityPrompt)
		task.wait(0.5)
		tbl.InputCode:InvokeServer("0524")
		task.wait(1.5)
		firePrompt(tbl.HeartKeyTrigger.ProximityPrompt)
		task.wait(0.45)
		hrp.CFrame = CFrame.new(-9.24168205, 17.3961563, -280.00592)
	end
end

local function veggieCarnival()
	if not Workspace:FindFirstChild("Carnival") then
		notify("Veggieteers", "Carnival map not detected. Join Traitor mode.", 5)
		return
	end
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local _, hrp = questCharacter()
	local memoryDone = false
	local part1 = Workspace.LoadedMap:FindFirstChild("Part1")
	local lock = part1 and part1:FindFirstChild("Lock")

	if lock and lock:FindFirstChildOfClass("ClickDetector") then
		hrp.CFrame = lock:GetPivot()
		task.wait(0.45)
		fireClick(lock:FindFirstChildOfClass("ClickDetector"))
		task.wait(0.45)
		for _, d in ipairs(part1:GetDescendants()) do
			if d.Name == "PowerPanel" then
				local panel = d:FindFirstChild("Panel")
				local attachment = panel and panel:FindFirstChild("Attachment")
				local prompt = attachment and attachment:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					firePrompt(prompt)
				end
			end
		end
		task.wait(0.45)
		local letterUi = playerGui:FindFirstChild("QuestLetterInputUI")
		local remote = letterUi and letterUi:FindFirstChild("InputCodeRemote")
		if remote and remote.Value then
			remote.Value:InvokeServer("APPLEPIE")
		end
	end

	-- Memory minigame: the script repeats the pattern by clicking the squares itself
	task.spawn(function()
		local warningGui = Instance.new("ScreenGui")
		warningGui.Name = "WarningUI"
		warningGui.DisplayOrder = 999
		warningGui.Parent = playerGui
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 0.1, 0)
		label.Position = UDim2.new(0, 0, 0.05, 0)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 0, 0)
		label.TextSize = 35
		label.Font = Enum.Font.FredokaOne
		label.Text = "Please Do NOT Touch/Click Your Screen!"
		label.Parent = warningGui

		local memoryUi = playerGui:WaitForChild("QuestMemoryInputUI", 10)
		local inputFrame = memoryUi and memoryUi:FindFirstChild("InputFrame", true)
		if inputFrame then
			local queue = {}
			local lastChange = 0
			local baseColors = {}
			local pending = {}
			local collecting = false
			local clicking = false
			local alive = true
			local aliveConn
			aliveConn = memoryUi.AncestryChanged:Connect(function(_, newParent)
				if not newParent then
					alive = false
					if aliveConn then
						aliveConn:Disconnect()
						aliveConn = nil
					end
				end
			end)
			for _, child in ipairs(inputFrame:GetChildren()) do
				if child:IsA("GuiObject") then
					baseColors[child] = child.BackgroundColor3
				end
			end
			local function clickGui(obj)
				if not obj or not obj.Parent then return end
				local inset = GuiService:GetGuiInset()
				local x = obj.AbsolutePosition.X + obj.AbsoluteSize.X / 2
				local y = obj.AbsolutePosition.Y + obj.AbsoluteSize.Y / 2
				VirtualInputManager:SendMouseButtonEvent(x + inset.X, y + inset.Y, 0, false, game, 1)
			end
			local function collectFlashes()
				collecting = true
				task.wait(0.05)
				local count, list = 0, {}
				for obj in pairs(pending) do
					count = count + 1
					table.insert(list, obj)
				end
				if count > 0 and count < 5 then
					for _, obj in ipairs(list) do
						table.insert(queue, obj)
						lastChange = tick()
					end
				end
				pending = {}
				collecting = false
			end
			local function replayQueue()
				if #queue == 0 or clicking then return end
				clicking = true
				task.wait(0.8)
				for _, obj in ipairs(queue) do
					if not alive then break end
					clickGui(obj)
					task.wait(0.4)
				end
				queue = {}
				task.wait(1)
				clicking = false
			end
			for _, child in ipairs(inputFrame:GetChildren()) do
				if child:IsA("GuiObject") then
					child:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
						if alive and not clicking and child.BackgroundColor3 ~= baseColors[child] then
							pending[child] = true
							if not collecting then
								task.spawn(collectFlashes)
							end
						end
					end)
				end
			end
			while alive do
				task.wait(0.2)
				if not memoryUi or not memoryUi.Parent then break end
				if #queue > 0 and tick() - lastChange > 1.5 and not clicking then
					replayQueue()
				end
			end
			if aliveConn then aliveConn:Disconnect() end
		end
		memoryDone = true
		warningGui:Destroy()
	end)
	local waited = 0
	repeat
		task.wait(0.5)
		waited = waited + 0.5
	until memoryDone or waited > 180

	for _, name in ipairs({ "WhiteKey", "Wrench", "Mallet", "Hammer", "WaterGun", "KeyCode" }) do
		pickAndUseItem(name)
	end
	task.wait(0.45)
	for _ = 1, 200 do
		local wheel = Workspace.LoadedMap:FindFirstChild("Part2") and Workspace.LoadedMap.Part2:FindFirstChild("FerrisWheel")
		local trigger = wheel and wheel:FindFirstChild("PuzzleBoxTrigger")
		local attachment = trigger and trigger:FindFirstChild("Attachment")
		local prompt = attachment and attachment:FindFirstChildOfClass("ProximityPrompt")
		if not prompt then break end
		hrp.CFrame = trigger.CFrame
		task.wait(0.15)
		firePrompt(prompt)
		task.wait(0.1)
	end
	task.wait(0.5)

	-- Traitor mode only: deliver the PotatoPlush
	local gameFolder = Workspace:FindFirstChild("GameFolder")
	local traitorFlag = gameFolder and gameFolder:FindFirstChild("TraitorEnabled")
	if traitorFlag and traitorFlag.Value == true then
		local char = localPlayer.Character
		local plush = Workspace:FindFirstChild("ItemFolder1") and Workspace.ItemFolder1:FindFirstChild("PotatoPlush")
		if char and plush then
			hrp.CFrame = plush.CFrame
			task.wait(0.5)
			fireClick(plush:FindFirstChildOfClass("ClickDetector"))
			task.wait(0.5)
			local held = localPlayer.Backpack:FindFirstChild("PotatoPlush")
			if held then
				held.Parent = char
			end
			task.wait(0.45)
			for _ = 1, 60 do
				if not char:FindFirstChild("PotatoPlush") then break end
				local partTwo = Workspace.LoadedMap:FindFirstChild("Part2")
				local npc = partTwo and partTwo:GetChildren()[7]
				local torso = npc and npc:FindFirstChild("UpperTorso")
				if torso then
					hrp.CFrame = torso:GetPivot() * CFrame.new(-3, 0, 2)
				end
				task.wait(0.5)
			end
		end
	end
	task.wait(0.45)
	hrp.CFrame = CFrame.new(-385.756989, 79.276001, 450.947998)
end

local function veggiePlant()
	if not Workspace:FindFirstChild("Plant") then
		notify("Veggieteers", "Plant map not detected. Join Traitor mode.", 5)
		return
	end
	local char, hrp = questCharacter()
	local itemFolder = Workspace:FindFirstChild("ItemFolder1")
	local loadedMap = Workspace:FindFirstChild("LoadedMap")
	local plant = Workspace.Plant
	local freezeConn

	local function body()
		Workspace.Gravity = 5
		setCharacterCollide(char, false)
		freezeConn = watchAndFreezePiggyBots(false, true)

		local function useObject(obj, after)
			if obj then
				local detector = obj:FindFirstChildOfClass("ClickDetector")
				if detector then
					hrp.CFrame = obj:IsA("Model") and obj:GetPivot() or obj.CFrame
					task.wait(0.45)
					fireClick(detector)
					task.wait(after or 0.45)
				end
			end
		end
		local function useItem(name)
			useObject(itemFolder:FindFirstChild(name))
			for _, v in ipairs(Workspace:GetDescendants()) do
				if v:IsA("StringValue") and v.Value == name then
					useObject(v.Parent)
				end
			end
		end

		for _, part in ipairs(loadedMap.Part1:GetChildren()) do
			if part.Name == "Part" and part:IsA("MeshPart") then
				useObject(part, 0.1)
			end
		end
		useItem("GreenVial")
		for _ = 1, 2 do
			useObject(itemFolder:FindFirstChild("Battery"))
			for _, d in ipairs(plant:GetDescendants()) do
				if d:IsA("Sound") and d.SoundId == "rbxassetid://582374365" then
					useObject(d.Parent)
					task.wait(0.45)
				end
			end
		end
		useItem("PinkVial")
		task.wait(0.45)
		useObject(itemFolder:FindFirstChild("TNT"))
		local tnt = loadedMap.Part1.SecretRoom.TNTPart
		hrp.CFrame = tnt.CFrame
		fireClick(tnt:FindFirstChildOfClass("ClickDetector"))
		task.wait(2.5)

		for _, d in ipairs(plant:GetDescendants()) do
			if d:IsA("ClickDetector") and d.Parent.Name == "WellGear" then
				for _, gear in ipairs({ "RedGear", "GreenGear" }) do
					useObject(itemFolder:FindFirstChild(gear))
					hrp.CFrame = d.Parent.CFrame
					task.wait(0.45)
					fireClick(d)
					task.wait(0.45)
				end
			end
		end
		task.wait(0.45)

		for _, d in ipairs(plant:GetDescendants()) do
			if d:IsA("ClickDetector") and d.Parent.Name == "VialEvent" then
				for _, potion in ipairs({ "GreenPotion", "RedPotion", "PurplePotion" }) do
					useObject(itemFolder:FindFirstChild(potion))
					hrp.CFrame = d.Parent:GetPivot()
					task.wait(0.45)
					fireClick(d)
					task.wait(0.45)
				end
			end
		end

		local faucetPrompt
		for _, child in ipairs(plant:GetChildren()) do
			local quest = child:FindFirstChild("Phase2Quest")
			local faucet = quest and quest.Events:FindFirstChild("Faucet")
			if faucet then
				local attachment = faucet.EffectPart:FindFirstChild("Attachment", true)
				local prompt = attachment and attachment:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					faucetPrompt = prompt
					break
				end
			end
		end
		if faucetPrompt then
			useObject(itemFolder:FindFirstChild("EmptyBucket"))
			task.wait(0.45)
			hrp.CFrame = faucetPrompt.Parent.Parent.CFrame
			task.wait(0.45)
			firePrompt(faucetPrompt)
		end
		task.wait(0.45)

		for _, d in ipairs(plant:GetDescendants()) do
			if d:IsA("ClickDetector") and d.Parent.Name == "WaterEvent" then
				useObject(itemFolder:FindFirstChild("FilledBucket"))
				hrp.CFrame = d.Parent:GetPivot()
				task.wait(0.45)
				fireClick(d)
			end
		end
		task.wait(0.45)

		local function takeHeartTo(findTarget)
			local heart = itemFolder:FindFirstChild("Heart")
			if not heart then return end
			useObject(heart)
			task.wait(0.5)
			local held = localPlayer.Backpack:FindFirstChild("Heart")
			if held then
				held.Parent = char
				task.wait(0.2)
			end
			local target = findTarget()
			if target then
				hrp.CFrame = target.CFrame
				task.wait(1)
			end
		end
		takeHeartTo(function()
			for _, child in ipairs(plant:GetChildren()) do
				local quest = child:FindFirstChild("Phase2Quest")
				local bot = quest and quest.Events:FindFirstChild("MrsPBot")
				local root = bot and bot:FindFirstChild("HumanoidRootPart")
				if root then return root end
			end
		end)
		takeHeartTo(function()
			for _, d in ipairs(plant:GetDescendants()) do
				if d:IsA("Model") and d:FindFirstChild("Projectiles") then
					return d:FindFirstChild("HumanoidRootPart")
				end
			end
		end)
	end

	local ok, err = pcall(body)
	Workspace.Gravity = 196.2
	if freezeConn then
		freezeConn:Disconnect()
	end
	if not ok then
		error(err, 0)
	end
end


-- ---------------- Crawling Trap (Docks) ----------------
-- Full chain from the original: grab candles, light them with the Docks decal switches,
-- then drag the "Cold" piggy bot into the trap.
local function crawlingTrapDocks()
	local docks = Workspace:FindFirstChild("Docks")
	if not docks then
		notify("Crawling Trap", "Docks map not detected.", 4)
		return
	end
	local char, hrp = questCharacter()
	local startCFrame = hrp.CFrame
	setCharacterCollide(char, false)

	local folder = Workspace:FindFirstChild("ItemFolder1")
	if folder then
		for _, candle in ipairs(folder:GetChildren()) do
			if candle.Name == "Candle" then
				hrp.CFrame = candle:GetPivot() + Vector3.new(0, 3, 0)
				task.wait(0.2)
				fireClick(candle:FindFirstChildOfClass("ClickDetector") or candle:FindFirstChildWhichIsA("ClickDetector", true))
			end
		end
	end
	for _, d in ipairs(docks:GetDescendants()) do
		if d:IsA("Decal") and d.Texture == "http://www.roblox.com/asset/?id=6075543224" and d.Parent then
			fireClick(d.Parent:FindFirstChildOfClass("ClickDetector"))
		end
	end
	task.wait(0.5)

	local npcFolder = Workspace:FindFirstChild("PiggyNPC")
	if npcFolder and npcFolder:FindFirstChild("Cold") then
		for _ = 1, 60 do
			local cold = npcFolder:FindFirstChild("Cold")
			if not cold then break end
			local hum = cold:FindFirstChildOfClass("Humanoid")
			local root = hum and hum.RootPart
			if root then
				root.CFrame = CFrame.new(1628.9032, 164.584946, -1111.82703, 0.0403436199, 5.02392581e-8, 0.99918586, -2.88136768e-8, 1, -4.9116796e-8, -0.99918586, -2.68086691e-8, 0.0403436199)
			end
			task.wait(0.5)
		end
	end
	hrp.CFrame = startCFrame
	setCharacterCollide(char, true)
end

-- ---------------- Gallery & School (Veggieteers) ----------------
local function veggieGallery()
	if not Workspace:FindFirstChild("Gallery") then
		notify("Veggieteers", "Gallery map not detected. Join Swarm mode.", 5)
		return
	end
	local char, hrp = questCharacter()
	local folder = Workspace:FindFirstChild("ItemFolder1")
	local hammer = folder and folder:FindFirstChild("Hammer")
	if hammer then
		hrp.CFrame = hammer.CFrame
		task.wait(0.25)
		fireClick(hammer:FindFirstChildOfClass("ClickDetector"))
		task.wait(0.35)
		local held = localPlayer.Backpack:FindFirstChild("Hammer")
		if held then
			held.Parent = char
		end
		task.wait(0.45)
		local checked = 0
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("PVInstance") then
				local children = obj:GetChildren()
				if #children == 9 then
					local match = false
					for _, c in ipairs(children) do
						if c:IsA("BasePart") and c.Color == Color3.fromRGB(108, 88, 75) then
							match = true
							break
						end
					end
					if match then
						char:PivotTo(obj:GetPivot() * CFrame.new(-1, 0, 2))
						task.wait(0.3)
					end
				end
			end
			checked = checked + 1
			if checked % 2000 == 0 then
				task.wait()
			end
		end
	end
	task.wait(0.45)
	local remote = Workspace:FindFirstChild("Remote", true)
	if remote then
		hrp.CFrame = remote.CFrame
		task.wait(0.25)
		fireClick(remote:FindFirstChildOfClass("ClickDetector"))
	end
	task.wait(0.45)
	for _ = 1, 2 do
		local battery = Workspace:FindFirstChild("Battery", true)
		if battery then
			hrp.CFrame = battery.CFrame
			task.wait(0.25)
			fireClick(battery:FindFirstChildOfClass("ClickDetector"))
			task.wait(0.45)
		end
	end
end

local function veggieSchool()
	if not Workspace:FindFirstChild("School") then
		notify("Veggieteers", "School map not detected. Join Tag mode.", 5)
		return
	end
	local map = Workspace:FindFirstChild("LoadedMap")
	local part1 = map and map:FindFirstChild("Part1")
	local lock = part1 and part1:FindFirstChild("Lock")
	fireClick(lock and lock:FindFirstChildOfClass("ClickDetector"))
	task.wait(0.25)
	local total = 0
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj.Name == "Board" then
			for _, d in ipairs(obj:GetDescendants()) do
				if d:IsA("TextLabel") then
					total = total + (tonumber(d.Text) or 0)
				end
			end
		end
	end
	ReplicatedStorage.Remotes.ChapterEvent:FireServer("_VGC", tostring(total))
end

-- ---------------- Buttons ----------------

QuestsTab:CreateButton({ name = "Crawling Trap: Docks", callback = function() runQuest("Crawling Trap", crawlingTrapDocks) end })
QuestsTab:CreateButton({
	name = "Tio Requirements",
	callback = function()
		notify(
			"Auto Tio",
			"1) Have all chapters beaten and have Savior mode, or you will fail at Camp. 2) Order: Docks -> Camp -> Lab -> Chase (finish it manually) -> Final Battle. Press each part only inside its own map, one at a time.",
			12
		)
	end,
})
QuestsTab:CreateButton({ name = "Tio: Docks", callback = function() runQuest("Tio", function() holdPromptGuard(120) tioDocks() end) end })
QuestsTab:CreateButton({ name = "Tio: Camp", callback = function() runQuest("Tio", function() holdPromptGuard(120) tioCamp() end) end })
QuestsTab:CreateButton({ name = "Tio: Lab", callback = function() runQuest("Tio", function() holdPromptGuard(120) tioLab() end) end })
QuestsTab:CreateButton({ name = "Tio: Chase", callback = function() runQuest("Tio", function() holdPromptGuard(300) tioChase() end) end })
QuestsTab:CreateButton({ name = "Tio: Final Battle", callback = function() runQuest("Tio", function() holdPromptGuard(180) tioFinalBattle() end) end })
QuestsTab:CreateButton({
	name = "Veggieteers Instructions",
	callback = function()
		notify(
			"Auto Veggieteers",
			"Do the parts in order 1 to 5, each inside its own map. 1 Gallery needs Swarm mode. 2 School needs Tag mode. 3 Hospital has no special mode. 4 Carnival and 5 Plant need Traitor mode. Don't touch your screen while Carnival solves its memory game.",
			15
		)
	end,
})
QuestsTab:CreateButton({ name = "Veggie 1: Gallery (Swarm)", callback = function() runQuest("Veggieteers", function() releasePromptGuard() veggieGallery() end) end })
QuestsTab:CreateButton({ name = "Veggie 2: School (Tag)", callback = function() runQuest("Veggieteers", function() releasePromptGuard() veggieSchool() end) end })
QuestsTab:CreateButton({ name = "Veggie 3: Hospital", callback = function() runQuest("Veggieteers", function() releasePromptGuard() veggieHospital() end) end })
QuestsTab:CreateButton({ name = "Veggie 4: Carnival (Traitor)", callback = function() runQuest("Veggieteers", function() releasePromptGuard() veggieCarnival() end) end })
QuestsTab:CreateButton({ name = "Veggie 5: Plant (Traitor)", callback = function() runQuest("Veggieteers", function() releasePromptGuard() veggiePlant() end) end })

DiscordTab:CreateButton({
	name = "Discord Server",
	callback = function()
		if type(setclipboard) == "function" then
			setclipboard("https://discord.gg/kp36fBk346")
		else
			notify("Discord", "Invite: https://discord.gg/kp36fBk346", 5)
		end
	end,
})

DiscordTab:CreateButton({
	name = "Tester | Slyto",
	callback = function()
		notify("Boost Hub", "This user used Boost Hub in BETA release", 4)
	end,
})

DiscordTab:CreateButton({
	name = "Tester | carytal",
	callback = function()
		notify("Boost Hub", "This user used Boost Hub in BETA release", 4)
	end,
})

DiscordTab:CreateButton({
	name = "Owner | xeavz",
	callback = function()
		notify("Boost Hub", "Owner of Boost Hub", 4)
	end,
})

OtherTab:CreateButton({
	name = "Play Delta Chase Theme",
	callback = function()
		local SoundService = game:GetService("SoundService")
		local old = SoundService:FindFirstChild("BoostHub_DeltaChaseTheme")
		if old then old:Destroy() end
		local sound = Instance.new("Sound")
		sound.Name = "BoostHub_DeltaChaseTheme"
		sound.SoundId = "rbxassetid://7306741001"
		sound.Volume = 1
		sound.Parent = SoundService
		sound.Ended:Connect(function() sound:Destroy() end)
		local ok = pcall(function() sound:Play() end)
		if not ok then
			notify("Delta Chase Theme", "The sound could not be played.", 3)
		end
	end,
})
