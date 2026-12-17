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

local function claimNetworkOwnership(model)
	if type(sethiddenproperty) == "function" then
		pcall(function() sethiddenproperty(localPlayer, "SimulationRadius", math.huge) end)
	elseif type(setsimulationradius) == "function" then
		pcall(function() setsimulationradius(math.huge) end)
	end
	if type(sethiddenproperty) == "function" and model then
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
local DiscordTab = Window:CreateTab({ name = "Discord", icon = 0 })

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

local function forceDestroyBlackHoleTraps()
	local containers = { Workspace, ReplicatedStorage }
	if localPlayer then
		table.insert(containers, localPlayer)
		local char = localPlayer.Character
		if char then
			table.insert(containers, char)
		end
		local bp = localPlayer:FindFirstChildOfClass("Backpack")
		if bp then
			table.insert(containers, bp)
		end
	end

	for _, root in ipairs(containers) do
		if root and root.Parent then
			for _, desc in ipairs(root:GetDescendants()) do
				if desc and (desc.Name == "BlackHoleTrap" or desc.Name == "BlackHoleTrapScript") then
					pcall(function()
						if desc:IsA("Script") or desc:IsA("LocalScript") then
							desc.Disabled = true
						end
					end)
					pcall(function() desc:Destroy() end)
					pcall(function() desc.Parent = nil end)
				end
			end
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

local function getAllPiggyBots()
	local list = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isPiggyBotModel(obj) then
			table.insert(list, obj)
		end
	end
	return list
end

local function getAllFriendlyBots()
	local list = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isFriendlyBotModel(obj) then
			table.insert(list, obj)
		end
	end
	return list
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
		notify("Invisible Mode", "Auto-grounded map shadow active! Walk normally up/down stairs and floors.", 3)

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
		notify("Invisible Mode", "Disabled, restored character, and returned camera.", 2.5)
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
				notify("Killer Mode", "All alive survivors eliminated! Bot released.", 3)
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
	name = "Select Bot / NPC",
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
	name = "Control Piggy Bots Mode",
	options = { "Default", "Killer" },
	currentOption = "Default",
	multipleOptions = false,
	flag = "ControlPiggyBotsModeDropdown",
	callback = function(options)
		local choice = resolveDropdownChoice(options)
		if choice == "Default" or choice == "Killer" then
			controlBotMode = choice
			notify("Bot Controller", "Mode set to: " .. controlBotMode, 2.5)
		end
	end,
})

ControlTab:CreateToggle({
	name = "Noclip (Controlled Bot)",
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
	name = "Anti Anchor (Controlled Piggy Bot)",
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
	name = "Piggy Speed Changer (When Controlling)",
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
	name = "Controlled Piggy Speed",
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
	name = "Control / Release Bot",
	callback = function()
		if controllingNPC then
			stopControlling(true)
			notify("Bot Controller", "Released bot control and restored your camera.", 2.5)
			return
		end
		if not selectedNPC or not selectedNPC.Parent then
			notify("Bot Controller", "Select a bot from the dropdown or tap one first.", 3)
			return
		end
		startControlling(selectedNPC)
		notify("Bot Controller", "Controlling " .. selectedNPC.Name .. " (" .. controlBotMode .. " Mode)!", 3)
	end,
})

ControlTab:CreateButton({
	name = "View / Unview Bot",
	callback = function()
		if controllingNPC then
			notify("Bot Controller", "Release bot control before viewing.", 3)
			return
		end
		if viewingNPC then
			viewingNPC = nil
			resetCameraToPlayer()
			forceCameraSnapBack()
			notify("Bot Controller", "Camera returned to your character.", 2.5)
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
			notify("Bot Controller", "Viewing " .. selectedNPC.Name .. ". Click again to unview.", 3)
		end
	end,
})

ControlTab:CreateToggle({
	name = "Click / Tap Bot in World to Control",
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
			notify("Bot Controller", "Controlling " .. model.Name .. " (" .. controlBotMode .. " Mode)!", 2.5)
			break
		end
		model = model.Parent
	end
end)

MainTab:CreateToggle({
	name = "Invisible Mode (Void Shadow + Self-ESP)",
	currentValue = false,
	flag = "InvisibleModeToggle",
	callback = function(Value)
		setInvisibleMode(Value)
	end,
})

MainTab:CreateToggle({
	name = "Invisible Mode 2 (Repel Piggy Chase)",
	currentValue = false,
	flag = "InvisibleMode2Toggle",
	callback = function(Value)
		invisibleMode2Active = Value
		if Value then
			notify("Invisible Mode 2", "Piggy bots will avoid your position and target other players.", 3)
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
	name = "Anti Black Hole Trap",
	currentValue = false,
	flag = "AntiBlackHoleTrapToggle",
	callback = function(Value)
		antiBlackHoleTrapActive = Value
		if Value then
			forceDestroyBlackHoleTraps()
			notify("Anti Black Hole Trap", "Force-deleting BlackHoleTrap and BlackHoleTrapScript.", 2.5)
			task.spawn(function()
				while antiBlackHoleTrapActive do
					forceDestroyBlackHoleTraps()
					task.wait(0.25)
				end
			end)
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
			notify("Anti Stunners", "Active: Punches Friendly Bots within 9 studs away when you are Piggy.", 3)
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
	name = "God Mode (Piggy Bots Only)",
	currentValue = false,
	flag = "GodModePiggyBotsToggle",
	callback = function(Value)
		godMode1Active = Value
		if Value then
			task.spawn(function()
				while godMode1Active do
					for _, obj in ipairs(Workspace:GetDescendants()) do
						if obj:FindFirstChild("Enemy") and obj:FindFirstChild("HumanoidRootPart") and not obj:FindFirstChild("ToolRequired") then
							for _, er in ipairs(obj:GetDescendants()) do
								if er:IsA("TouchTransmitter") then
									er:Destroy()
								end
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
	name = "God Mode 2 (Objects Only)",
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
	name = "God Mode 3 (Piggy Stunners Only)",
	currentValue = false,
	flag = "GodModeStunnersToggle",
	callback = function(Value)
		godMode3Active = Value
		if Value then
			task.spawn(function()
				while godMode3Active do
					for _, obj in ipairs(Workspace:GetDescendants()) do
						if obj:FindFirstChild("Enemy") and obj:FindFirstChild("HumanoidRootPart") and obj:FindFirstChild("ToolRequired") then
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
	name = "God Mode 4 (8-Stud Orbit Defense)",
	currentValue = false,
	flag = "GodMode4OrbitDefenseToggle",
	callback = function(Value)
		godMode4Active = Value
		if Value then
			notify("God Mode 4", "Active: Any Piggy within 8 studs will be forced into an 8-stud FE orbit around you.", 3)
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
	name = "Disable Vent Crouch Blocker",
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
	name = "Fly (PC & Mobile)",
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
					if (child.Name == "Torso" or child.Name == "HumanoidRootPart" or child.Name == "UpperTorso") then
						child.CanCollide = true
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
	name = "Enable Custom WalkSpeed",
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
	name = "Enable Custom JumpPower",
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
	name = "Force Bunny Hop Piggy",
	currentValue = false,
	flag = "ForceBunnyHopPiggyToggle",
	callback = function(Value)
		forceBunnyHopActive = Value
		if Value then
			notify("Force Bunny Hop Piggy", "Forcing Piggy bots to bunny hop (FE)!", 2.5)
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
	name = "Kill Piggy (FE)",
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
				notify("Control Bots", "Sent Piggy into the void!", 3)
			end
		else
			notify("Control Bots", "No valid Piggy bot found.", 3)
		end
	end,
})

TrollingTab:CreateButton({
	name = "Kill Piggy Bots Tool (FE)",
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
	name = "Piggy Punch Tool (FE)",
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
				notify("Piggy Punch", "Punched " .. model.Name .. " backward (FE)!", 2)
			end
		end)
		notify("Piggy Punch Tool", "Added 'Piggy Punch Tool' to your Backpack!", 3)
	end,
})

local spinBotsActive = false
TrollingTab:CreateToggle({
	name = "Spin Piggy Bots",
	currentValue = false,
	flag = "SpinPiggyBotsToggle",
	callback = function(Value)
		spinBotsActive = Value
		if Value then
			task.spawn(function()
				while spinBotsActive do
					for _, obj in ipairs(Workspace:GetDescendants()) do
						if obj:FindFirstChild("Enemy") and not obj:FindFirstChild("ToolRequired") and obj ~= localPlayer.Character then
							claimNetworkOwnership(obj)
							local hrp = obj:FindFirstChild("HumanoidRootPart")
							if hrp and not hrp:FindFirstChild("Spinning") then
								local spin = Instance.new("BodyAngularVelocity")
								spin.Name = "Spinning"
								spin.MaxTorque = Vector3.new(0, math.huge, 0)
								spin.AngularVelocity = Vector3.new(0, 35, 0)
								spin.Parent = hrp
							end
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
	name = "Freeze Piggy Bots (FE)",
	currentValue = false,
	flag = "FreezePiggyBotsToggle",
	callback = function(Value)
		freezeBotsActive = Value
		if Value then
			task.spawn(function()
				while freezeBotsActive do
					local ownHrp = getOwnRootPart()
					if ownHrp then
						for _, obj in ipairs(Workspace:GetDescendants()) do
							if isPiggyBotModel(obj) then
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
										notify("Freeze Bots", obj.Name .. " chased a target: unfrozen & synced to real location.", 2.5)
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
					task.wait(0.15)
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
	name = "Force Dance Piggy Bots (FE)",
	currentValue = false,
	flag = "ForceDancePiggyBotsToggle",
	callback = function(Value)
		danceBotsActive = Value
		if Value then
			notify("Force Dance", "Piggy bots are now dancing (custom rig + FE sway)!", 2.5)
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
	name = "Piggy Moonwalk (FE)",
	currentValue = false,
	flag = "PiggyMoonwalkToggle",
	callback = function(Value)
		moonwalkBotsActive = Value
		if Value then
			notify("Piggy Moonwalk", "Piggy bots are now moonwalking backwards (FE)!", 2.5)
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

local congaBotsActive = false
TrollingTab:CreateToggle({
	name = "Piggy Conga Line / Train (FE)",
	currentValue = false,
	flag = "PiggyCongaLineToggle",
	callback = function(Value)
		congaBotsActive = Value
		if Value then
			notify("Piggy Conga", "Piggy bots are lining up in a conga train!", 2.5)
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
										local dir = diff.Unit
										hum:Move(dir, false)
										hum:MoveTo(targetSlot)
										hrp.AssemblyLinearVelocity = Vector3.new(dir.X * 22, hrp.AssemblyLinearVelocity.Y, dir.Z * 22)
										hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(targetSlot.X, hrp.Position.Y, targetSlot.Z))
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
		end
	end,
})

local orbitPlayersActive = false
local ORBIT_MIN_RADIUS = 8
TrollingTab:CreateToggle({
	name = "Orbit Other Players (FE, 8+ Studs)",
	currentValue = false,
	flag = "OrbitOtherPlayersToggle",
	callback = function(Value)
		orbitPlayersActive = Value
		if Value then
			notify("Orbit Players", "Orbiting other players at 8+ studs so bots never lose control.", 3)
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
					task.wait(0.06)
				end
			end)
		end
	end,
})

local chaseSelectedBotActive = false
TrollingTab:CreateToggle({
	name = "Force Piggy Bots To Chase..",
	currentValue = false,
	flag = "ForcePiggyBotsChaseToggle",
	callback = function(Value)
		chaseSelectedBotActive = Value
		if Value then
			if not selectedNPC or not selectedNPC.Parent then
				notify("Bot Chase", "Select a target Bot/NPC in the Control tab first!", 3)
			else
				notify("Bot Chase", "All Piggy bots are now chasing " .. selectedNPC.Name .. "!", 3)
			end
			task.spawn(function()
				while chaseSelectedBotActive do
					if selectedNPC and selectedNPC.Parent then
						local targetRoot = selectedNPC:FindFirstChild("HumanoidRootPart") or selectedNPC.PrimaryPart or selectedNPC:FindFirstChildWhichIsA("BasePart")
						if targetRoot then
							for _, obj in ipairs(Workspace:GetDescendants()) do
								if obj ~= selectedNPC and isPiggyBotModel(obj) then
									claimNetworkOwnership(obj)
									local hum = obj:FindFirstChildOfClass("Humanoid")
									local hrp = obj:FindFirstChild("HumanoidRootPart")
									if hum and hum.Health > 0 and hrp then
										if hrp.Anchored then hrp.Anchored = false end
										hum.PlatformStand = false
										hum.AutoRotate = true
										local speed = (hum.WalkSpeed and hum.WalkSpeed > 0) and hum.WalkSpeed or 18
										hum.WalkSpeed = math.max(speed, 18)
										hum:MoveTo(targetRoot.Position)
										local delta = Vector3.new(targetRoot.Position.X - hrp.Position.X, 0, targetRoot.Position.Z - hrp.Position.Z)
										if delta.Magnitude > 2 then
											local dir = delta.Unit
											hum:Move(dir, false)
											hrp.AssemblyLinearVelocity = Vector3.new(dir.X * hum.WalkSpeed, hrp.AssemblyLinearVelocity.Y, dir.Z * hum.WalkSpeed)
										end
									end
								end
							end
						end
					end
					task.wait(0.15)
				end
			end)
		end
	end,
})

local spamDoorsActive = false
TrollingTab:CreateToggle({
	name = "Spam Open Doors",
	currentValue = false,
	flag = "SpamOpenDoorsToggle",
	callback = function(Value)
		spamDoorsActive = Value
		if Value then
			task.spawn(function()
				while spamDoorsActive do
					local foundSound = false
					for _, descendant in ipairs(Workspace:GetDescendants()) do
						if descendant:IsA("Sound") and descendant.SoundId == "rbxassetid://320946744" then
							local cd = descendant.Parent and descendant.Parent:FindFirstChildOfClass("ClickDetector")
							if cd and fireclickdetector then
								fireclickdetector(cd)
								foundSound = true
							end
						end
					end
					if not foundSound then
						for _, descendant in ipairs(Workspace:GetDescendants()) do
							if descendant:IsA("RemoteEvent") and descendant.Parent then
								local cd = descendant.Parent:FindFirstChildOfClass("ClickDetector")
								local wc = descendant.Parent:FindFirstChildOfClass("WeldConstraint")
								if cd and wc and fireclickdetector then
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
			notify("Control Bots", "Voted for Heist!", 2)
		end)
	end,
})

TrollingTab:CreateButton({
	name = "Vote Distraction",
	callback = function()
		pcall(function()
			ReplicatedStorage.Remotes.NewVote:FireServer("Map", "Distraction")
			notify("Control Bots", "Voted for Distraction!", 2)
		end)
	end,
})

local selectedBook1Chapter = "Chapter 1 | House"
local autoFarmActive = false

local BOOK1_CHAPTERS = {
	"Chapter 1 | House",
	"Chapter 2 | Station",
	"Chapter 3 | Gallery",
	"Chapter 4 | Forest",
	"Chapter 5 | School",
	"Chapter 6 | Hospital",
	"Chapter 7 | Metro",
	"Chapter 8 | Carnival",
	"Chapter 9 | City",
	"Chapter 10 | Mall",
	"Chapter 11 | Outpost",
	"Chapter 12 | Plant",
}

local function getInstanceCFrame(inst)
	if not inst or not inst.Parent then return nil end
	if inst:IsA("BasePart") then
		return inst.CFrame
	elseif inst:IsA("Model") then
		return inst.PrimaryPart and inst.PrimaryPart.CFrame or inst:GetPivot()
	elseif inst:IsA("Attachment") then
		return inst.WorldCFrame
	elseif inst.Parent then
		if inst.Parent:IsA("BasePart") then
			return inst.Parent.CFrame
		elseif inst.Parent:IsA("Model") then
			return inst.Parent.PrimaryPart and inst.Parent.PrimaryPart.CFrame or inst.Parent:GetPivot()
		end
	end
	return nil
end

local function findTargetPartByName(targetName)
	local exact = Workspace:FindFirstChild(targetName, true)
	if exact and (exact:IsA("BasePart") or exact:IsA("Model") or exact:IsA("Attachment")) then
		return exact
	end
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc.Name == targetName and (desc:IsA("BasePart") or desc:IsA("Model") or desc:IsA("Attachment")) then
			return desc
		end
	end
	return nil
end

local function triggerPromptNear(rootObj, hrp)
	local prompts = {}
	if rootObj then
		if rootObj:IsA("ProximityPrompt") then
			table.insert(prompts, rootObj)
		end
		for _, p in ipairs(rootObj:GetDescendants()) do
			if p:IsA("ProximityPrompt") then
				table.insert(prompts, p)
			end
		end
		if #prompts == 0 and rootObj.Parent then
			for _, p in ipairs(rootObj.Parent:GetDescendants()) do
				if p:IsA("ProximityPrompt") then
					table.insert(prompts, p)
				end
			end
		end
	end

	if #prompts == 0 and hrp then
		for _, desc in ipairs(Workspace:GetDescendants()) do
			if desc:IsA("ProximityPrompt") then
				local pCf = getInstanceCFrame(desc.Parent)
				if pCf and (pCf.Position - hrp.Position).Magnitude <= 14 then
					table.insert(prompts, desc)
				end
			end
		end
	end

	for _, prompt in ipairs(prompts) do
		pcall(function()
			prompt.HoldDuration = 0
			if fireproximityprompt then
				fireproximityprompt(prompt)
			else
				prompt:InputHoldBegin()
				task.wait(0.05)
				prompt:InputHoldEnd()
			end
		end)
	end
end

local function collectAndUseStep(itemName, destinationPartName, isLastStep)
	if not autoFarmActive then return false end
	local hrp = getOwnRootPart()
	if not hrp then return false end

	-- 1. Get the requested item from Workspace (or Backpack/Character if already held)
	local backpack = localPlayer:FindFirstChildOfClass("Backpack")
	local char = getOwnCharacter()
	local hasItem = (backpack and backpack:FindFirstChild(itemName)) or (char and char:FindFirstChild(itemName))

	if not hasItem then
		local itemTarget = findTargetPartByName(itemName)
		if itemTarget then
			local itemCf = getInstanceCFrame(itemTarget)
			if itemCf then
				hrp.CFrame = itemCf + Vector3.new(0, 2.5, 0)
				task.wait(0.2)
				triggerPromptNear(itemTarget, hrp)
				for _, desc in ipairs(itemTarget:IsA("Instance") and itemTarget:GetDescendants() or {}) do
					if desc:IsA("ClickDetector") and fireclickdetector then
						pcall(function() fireclickdetector(desc) end)
					end
				end
				task.wait(0.2)
			end
		end
	end

	if not autoFarmActive then return false end
	hrp = getOwnRootPart()
	if not hrp then return false end

	-- 2. Teleport to the target part and fire ProximityPrompt
	if destinationPartName then
		local destInst = findTargetPartByName(destinationPartName)
		if destInst then
			local destCf = getInstanceCFrame(destInst)
			if destCf then
				hrp.CFrame = destCf + Vector3.new(0, 2.5, 0)
				task.wait(0.2)
				triggerPromptNear(destInst, hrp)
				task.wait(0.2)
			end
		end
	end

	-- 3. If this is the final step, teleport to ExitDoor
	if isLastStep and autoFarmActive then
		hrp = getOwnRootPart()
		local exitDoor = findTargetPartByName("ExitDoor")
		if hrp and exitDoor then
			local exitCf = getInstanceCFrame(exitDoor)
			if exitCf then
				hrp.CFrame = exitCf + Vector3.new(0, 2.5, 0)
				task.wait(0.25)
			end
		end
	end

	return true
end

local function runChapter1HouseAutoFarm()
	local steps = {
		{ item = "GreenGear", dest = "-935044374628852400", last = false },
		{ item = "RedGear", dest = "-935044374628852400", last = false },
		{ item = "WhiteKey", dest = "3186898337593076700", last = false },
		{ item = "Hammer", dest = "3186898337593076700", last = false },
		{ item = "Wrench", dest = "3052649738395095600", last = false },
		{ item = "YellowKey", dest = "-2284472144345846300", last = false },
		{ item = "Code", dest = "-201800098794139700", last = true },
	}

	for _, step in ipairs(steps) do
		if not autoFarmActive then break end
		collectAndUseStep(step.item, step.dest, step.last)
		task.wait(0.2)
	end
end

FarmTab:CreateDropdown({
	name = "Chapter Select (Book 1 Only)",
	options = BOOK1_CHAPTERS,
	currentOption = "Chapter 1 | House",
	multipleOptions = false,
	flag = "ChapterSelectBook1Dropdown",
	callback = function(options)
		local choice = resolveDropdownChoice(options)
		if choice then
			selectedBook1Chapter = choice
			notify("Chapter Select", "Selected: " .. selectedBook1Chapter, 2.5)
		end
	end,
})

FarmTab:CreateToggle({
	name = "Auto Farm",
	currentValue = false,
	flag = "AutoFarmToggle",
	callback = function(Value)
		autoFarmActive = Value
		if Value then
			if selectedBook1Chapter ~= "Chapter 1 | House" then
				notify("Auto Farm", selectedBook1Chapter .. " selected (currently only Chapter 1 | House sequence is configured).", 3.5)
				return
			end
			notify("Auto Farm", "Running Auto Farm for " .. selectedBook1Chapter .. "...", 3)
			task.spawn(function()
				while autoFarmActive do
					runChapter1HouseAutoFarm()
					task.wait(1)
				end
			end)
		else
			notify("Auto Farm", "Auto Farm stopped.", 2)
		end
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
	name = "Teleport To Piggy Lobby",
	callback = function()
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = CFrame.new(-368.912445, -3.70697975, -88.2102509)
		end
	end,
})

FarmTab:CreateButton({
	name = "Teleport To Player Lobby",
	callback = function()
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = CFrame.new(-462.430878, -26.8999672, -92.9122467)
		end
	end,
})

FarmTab:CreateButton({
	name = "Teleport To Main Menu",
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
	name = "Build Mode Map Stealer",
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
			notify("Build Stealer", "Saved " .. #data .. " parts to " .. fileName, 4)
		end)
	end,
})

FarmTab:CreateButton({
	name = "Items Gui / Unlocker [REWORK]",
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

		notify("Items GUI", "Opened Items GUI / Unlocker!", 3)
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
				notify("Farm Tool", "Teleported to " .. selectedDoor.Name .. "!", 2.5)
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

		notify("Farm Tool", "Equip 'Farm Tool', click a door, then tap Confirm!", 4)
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
	name = "Breakout Skin (Bunker)",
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
			notify("Breakout", "Positioned & Post2 cleared.", 3)
		else
			notify("Breakout", "Bunker map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Phenna Skin (Temple)",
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
			notify("Temple", "Candles collected!", 3)
		else
			notify("Temple", "Temple map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Laura Skin (Camp)",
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
			notify("Camp", "Camp puzzle initiated.", 3)
		else
			notify("Camp", "Camp map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Bela Skin (Mansion)",
	callback = function()
		local map = Workspace:FindFirstChild("Mansion") or Workspace:FindFirstChild("Mansion", true)
		if map then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
			notify("Mansion", "Hard mode enabled & Mansion solver running.", 3)
		else
			notify("Mansion", "Mansion map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Mall: Collect Wrench & Hard Mode",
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
			notify("Mall", "Wrench collected & Mall routine started.", 3)
		else
			notify("Mall", "Mall map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Plant: Auto Collect Items & Hard Mode",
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
			notify("Plant", "Hard mode enabled & Plant items checked.", 3)
		else
			notify("Plant", "Plant map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "The Hunt: Complete Past",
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
			notify("The Hunt", "Past section triggered.", 3)
		else
			notify("The Hunt", "TimeTravel map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Docks: Collect Crawling Trap Candles",
	callback = function()
		local map = Workspace:FindFirstChild("Docks") or Workspace:FindFirstChild("Docks", true)
		local folder = Workspace:FindFirstChild("ItemFolder1")
		local hrp = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if map and hrp and folder then
			for _, candle in ipairs(folder:GetChildren()) do
				if candle.Name == "Candle" then
					local cf = candle:IsA("BasePart") and candle.CFrame or (candle:IsA("Model") and candle:GetPivot())
					if cf then
						hrp.CFrame = cf + Vector3.new(0, 3, 0)
						task.wait(0.2)
					end
					local cd = candle:FindFirstChildOfClass("ClickDetector") or candle:FindFirstChildWhichIsA("ClickDetector", true)
					if cd and fireclickdetector then
						pcall(function() fireclickdetector(cd) end)
					end
				end
			end
			notify("Docks", "Crawling Trap sequence initiated.", 3)
		else
			notify("Docks", "Docks map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Holiday Spirit: Theater Hard Mode",
	callback = function()
		local map = Workspace:FindFirstChild("Theater") or Workspace:FindFirstChild("Theater", true)
		if map then
			pcall(function()
				local btn = localPlayer.PlayerGui.MainMenu.Title.SettingsMenu.HardModeOn
				if firesignal then
					firesignal(btn.MouseButton1Click)
				end
			end)
			notify("Holiday Spirit", "Hard mode enabled & Theater routine started.", 3)
		else
			notify("Holiday Spirit", "Theater map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Decay: Grab Bunny Crossbow",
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
			notify("Decay", "Crossbow acquired & routine started.", 3)
		else
			notify("Decay", "Bunny chapter not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "Delirium: Safety Platform",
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
			notify("Delirium", "Teleported to safety platform.", 3)
		else
			notify("Delirium", "Delirium map not detected!", 3)
		end
	end,
})

QuestsTab:CreateButton({
	name = "The Hunt: Complete Future",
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
		notify("The Hunt", "Future steps triggered.", 3)
	end,
})

QuestsTab:CreateButton({
	name = "Teleport To PIGGY.EXE HouseHold",
	callback = function()
		pcall(function()
			game:GetService("TeleportService"):Teleport(17687435907, localPlayer)
		end)
	end,
})

QuestsTab:CreateButton({
	name = "PIGGY.EXE: Auto Win",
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

DiscordTab:CreateButton({
	name = "Discord Server",
	callback = function()
		if type(setclipboard) == "function" then
			setclipboard("https://discord.gg/peVaVDAHH")
			notify("Discord", "Copied Discord invite to clipboard!", 3)
		else
			notify("Discord", "Invite: https://discord.gg/peVaVDAHH", 5)
		end
	end,
})

DiscordTab:CreateButton({
	name = "2 Discord Server",
	callback = function()
		if type(setclipboard) == "function" then
			setclipboard("https://discord.gg/phFYGUqnM")
			notify("Discord", "Copied 2nd Discord invite to clipboard!", 3)
		else
			notify("Discord", "Invite: https://discord.gg/phFYGUqnM", 5)
		end
	end,
})
