-- WindowUI library (embedded, so no download is needed)
local WindowUI = (function(...)
--[[
	WindowUI v2  -  Windows 7 (Aero) style UI library for Roblox
	-------------------------------------------------------------
	Load it:
		local WindowUI = require(path.to.WindowUI)                       -- ModuleScript
		local WindowUI = loadstring(game:HttpGet("<raw url>"))()         -- where allowed

	Window:
		local Window = WindowUI.WindowCreate({
			Title = "My Window",
			Size = UDim2.fromOffset(480, 360),
			Theme = "Dark",                 -- optional, any theme name or table
			ToggleKey = Enum.KeyCode.RightShift, -- optional show/hide key

			-- KEY SYSTEM (optional) - WindowCreate waits until a valid key is entered
			KeySystem = true,                          -- false = no key system
			KeyLink = "examplekey.com/keysystem",      -- shown in the key window + "Get Key" copies it
			Key = { "Key example luau", "system LUAU" }, -- one string or a list of valid keys
			SaveKey = true,                            -- remember the key (needs writefile/readfile)

			-- PandaAuth (optional) - validates the key online, uses your HWID
			PandaAuth = { Service = "your-service-name" }, -- or just PandaAuth = "your-service-name"
		})
		-- If the key window is closed without a valid key, the script stops there.
		-- After a successful key: WindowUI.KeyInfo holds PandaAuth's reply (is_premium, expires_on...).

	Tabs and elements:
		local Tab = Window:CreateTab("Main")
		Tab:CreateSection("Title")
		Tab:CreateLabel("text")
		Tab:CreateButton("text", function() end)
		Tab:CreateToggle("text", false, function(state) end)
		Tab:CreateSlider("text", min, max, default, function(value) end)
		Tab:CreateTextBox("text", "placeholder", function(text, enterPressed) end)
		Tab:CreateDropdown("text", {"A", "B"}, "A", function(option) end)
		Tab:CreateDivider()

	Window functions:
		Window:SetTitle(text)   Window:Minimize()   Window:ToggleMaximize()
		Window:Center()         Window:Toggle()     Window:Close()

	Popups:
		WindowUI.MessageBox({ Title, Text, Icon = "Error"|"Warning"|"Info", Buttons = {"OK"}, Callback = fn })
		WindowUI.Notify({ Title, Text, Duration = 4, Icon = "Info" })

	THEMES:
		WindowUI.SetTheme("Dark")                       -- built-in: Windows7, Dark, Emerald, Sunset
		WindowUI.SetTheme({ Accent = Color3.fromRGB(255, 0, 100) })   -- change only some colors
		WindowUI.CreateTheme("Mine", { Glass = ..., Accent = ... })   -- register your own
		WindowUI.SetTheme("Mine")
		WindowUI.GetTheme()                             -- copy of the current colors

	Theme keys: Glass, GlassDark, GlassTransparency, Border, TitleText, TitleGlow,
	Client, Body, Control, Divider, TabIdle, TabHover, TabSelected, TabBorder, Text,
	TextDim, ButtonTop, ButtonBottom, ButtonHoverTop, ButtonHoverBot, ButtonBorder,
	Accent, AccentLight, Check, Caption, CaptionHover, CloseRed, CloseRedHover,
	Font, FontBold, TextSize

	Other:
		WindowUI.ResetPositions()   -- centers every window (rescue if one gets lost)
		WindowUI.Destroy()          -- removes everything

	ASSETS: fill WindowUI.Assets with your rbxassetid strings. Anything left
	empty falls back to a simple text glyph.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local WindowUI = { Version = "2.0.0" }

----------------------------------------------------------------------
-- Assets (put your rbxassetid://... here)
----------------------------------------------------------------------
WindowUI.Assets = {
	Close    = "", -- X on the title bar
	Minimize = "",
	Maximize = "",
	Restore  = "",
	Error    = "", -- popup icon (red circle with X)
	Warning  = "",
	Info     = "",
	Check    = "", -- checkbox tick
}

----------------------------------------------------------------------
-- Themes
----------------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)

local function extend(base, over)
	local t = {}
	for k, v in pairs(base) do t[k] = v end
	for k, v in pairs(over or {}) do t[k] = v end
	return t
end

local Windows7 = {
	Glass             = Color3.fromRGB(116, 164, 214),
	GlassDark         = Color3.fromRGB(70, 116, 174),
	GlassTransparency = 0.1,
	Border            = Color3.fromRGB(28, 48, 78),
	TitleText         = Color3.fromRGB(0, 0, 0),
	TitleGlow         = Color3.fromRGB(255, 255, 255),
	Client            = Color3.fromRGB(240, 240, 240),
	Body              = Color3.fromRGB(255, 255, 255),
	Control           = Color3.fromRGB(255, 255, 255),
	Divider           = Color3.fromRGB(215, 215, 215),
	TabIdle           = Color3.fromRGB(226, 226, 226),
	TabHover          = Color3.fromRGB(234, 246, 253),
	TabSelected       = Color3.fromRGB(255, 255, 255),
	TabBorder         = Color3.fromRGB(137, 140, 149),
	Text              = Color3.fromRGB(0, 0, 0),
	TextDim           = Color3.fromRGB(100, 100, 100),
	ButtonTop         = Color3.fromRGB(242, 242, 242),
	ButtonBottom      = Color3.fromRGB(207, 207, 207),
	ButtonHoverTop    = Color3.fromRGB(234, 246, 253),
	ButtonHoverBot    = Color3.fromRGB(190, 230, 253),
	ButtonBorder      = Color3.fromRGB(112, 112, 112),
	Accent            = Color3.fromRGB(38, 120, 190),
	AccentLight       = Color3.fromRGB(140, 204, 248),
	Check             = Color3.fromRGB(30, 130, 40),
	Caption           = Color3.fromRGB(108, 150, 204),
	CaptionHover      = Color3.fromRGB(138, 186, 240),
	CloseRed          = Color3.fromRGB(199, 80, 80),
	CloseRedHover     = Color3.fromRGB(232, 17, 35),
	Font              = Enum.Font.SourceSans,
	FontBold          = Enum.Font.SourceSansBold,
	TextSize          = 16,
}

WindowUI.Themes = {
	Windows7 = Windows7,
	Dark = extend(Windows7, {
		Glass = Color3.fromRGB(64, 76, 100),
		GlassDark = Color3.fromRGB(28, 32, 42),
		Border = Color3.fromRGB(8, 10, 16),
		TitleText = Color3.fromRGB(240, 240, 245),
		TitleGlow = Color3.fromRGB(0, 0, 0),
		Client = Color3.fromRGB(42, 44, 50),
		Body = Color3.fromRGB(32, 33, 38),
		Control = Color3.fromRGB(22, 23, 27),
		Divider = Color3.fromRGB(64, 66, 74),
		TabIdle = Color3.fromRGB(52, 54, 62),
		TabHover = Color3.fromRGB(70, 75, 90),
		TabSelected = Color3.fromRGB(32, 33, 38),
		TabBorder = Color3.fromRGB(84, 88, 100),
		Text = Color3.fromRGB(236, 236, 242),
		TextDim = Color3.fromRGB(150, 152, 165),
		ButtonTop = Color3.fromRGB(76, 79, 90),
		ButtonBottom = Color3.fromRGB(50, 52, 60),
		ButtonHoverTop = Color3.fromRGB(96, 108, 135),
		ButtonHoverBot = Color3.fromRGB(62, 72, 100),
		ButtonBorder = Color3.fromRGB(100, 104, 120),
		Accent = Color3.fromRGB(70, 140, 230),
		AccentLight = Color3.fromRGB(135, 190, 255),
		Check = Color3.fromRGB(110, 220, 130),
		Caption = Color3.fromRGB(70, 86, 118),
		CaptionHover = Color3.fromRGB(96, 118, 160),
		CloseRed = Color3.fromRGB(180, 58, 58),
	}),
	Emerald = extend(Windows7, {
		Glass = Color3.fromRGB(110, 190, 150),
		GlassDark = Color3.fromRGB(56, 136, 98),
		Border = Color3.fromRGB(20, 60, 40),
		TabHover = Color3.fromRGB(230, 250, 238),
		ButtonHoverTop = Color3.fromRGB(230, 250, 238),
		ButtonHoverBot = Color3.fromRGB(170, 230, 195),
		Accent = Color3.fromRGB(26, 150, 88),
		AccentLight = Color3.fromRGB(140, 232, 182),
		Caption = Color3.fromRGB(76, 158, 118),
		CaptionHover = Color3.fromRGB(108, 200, 150),
	}),
	Sunset = extend(Windows7, {
		Glass = Color3.fromRGB(236, 156, 112),
		GlassDark = Color3.fromRGB(190, 88, 80),
		Border = Color3.fromRGB(80, 30, 30),
		TabHover = Color3.fromRGB(255, 240, 230),
		ButtonHoverTop = Color3.fromRGB(255, 240, 230),
		ButtonHoverBot = Color3.fromRGB(250, 200, 170),
		Accent = Color3.fromRGB(210, 90, 60),
		AccentLight = Color3.fromRGB(250, 190, 140),
		Caption = Color3.fromRGB(214, 120, 96),
		CaptionHover = Color3.fromRGB(240, 152, 122),
	}),
}

local T = extend(Windows7) -- the live (current) theme
WindowUI.Theme = T

----------------------------------------------------------------------
-- Theme registry (lets SetTheme restyle everything instantly)
----------------------------------------------------------------------
local registry = {}

local function track(inst, fn)
	registry[inst] = fn
	fn(inst)
	inst.Destroying:Connect(function()
		registry[inst] = nil
	end)
	return inst
end

local function bind(inst, map)
	return track(inst, function(i)
		for prop, key in pairs(map) do
			i[prop] = T[key]
		end
	end)
end

function WindowUI.SetTheme(theme)
	local src = theme
	if type(theme) == "string" then
		src = WindowUI.Themes[theme]
		if not src then
			warn("[WindowUI] Unknown theme: " .. theme)
			return
		end
	end
	if type(src) ~= "table" then
		return
	end
	for k, v in pairs(src) do
		T[k] = v
	end
	for inst, fn in pairs(registry) do
		if inst.Parent then
			pcall(fn, inst)
		end
	end
end

function WindowUI.CreateTheme(name, overrides, baseName)
	local base = WindowUI.Themes[baseName or "Windows7"] or Windows7
	WindowUI.Themes[name] = extend(base, overrides)
	return WindowUI.Themes[name]
end

function WindowUI.GetTheme()
	return extend(T)
end

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function create(class, props, children)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(radius, parent)
	return create("UICorner", { CornerRadius = UDim.new(0, radius), Parent = parent })
end

local function viewport()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

local function getGuiParent()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		return hui
	end
	local player = Players.LocalPlayer
	if player then
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if pg then
			return pg
		end
	end
	return game:GetService("CoreGui")
end

local rootGui
local function getRoot()
	if rootGui and rootGui.Parent then
		return rootGui
	end
	rootGui = create("ScreenGui", {
		Name = "WindowUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 100,
		IgnoreGuiInset = true,
		Parent = getGuiParent(),
	})
	return rootGui
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
end

-- Icon: uses your asset if set, otherwise a text glyph
local function makeIcon(parent, assetKey, glyph, size, textSize)
	local id = WindowUI.Assets[assetKey]
	if id and id ~= "" then
		return create("ImageLabel", {
			BackgroundTransparency = 1, Image = id,
			Size = size, ZIndex = 3, Parent = parent,
		})
	end
	return create("TextLabel", {
		BackgroundTransparency = 1, Text = glyph,
		Font = Enum.Font.SourceSansBold, TextSize = textSize or 14,
		TextColor3 = WHITE, Size = size, ZIndex = 3, Parent = parent,
	})
end

----------------------------------------------------------------------
-- Button skins (gradient face on a child frame so text isn't tinted)
----------------------------------------------------------------------
local ButtonSkin = {
	top = function() return T.ButtonTop end,
	bottom = function() return T.ButtonBottom end,
	hoverTop = function() return T.ButtonHoverTop end,
	hoverBottom = function() return T.ButtonHoverBot end,
	stroke = function() return T.ButtonBorder end,
}

local CaptionSkin = {
	top = function() return T.Caption:Lerp(WHITE, 0.4) end,
	bottom = function() return T.Caption end,
	hoverTop = function() return T.CaptionHover:Lerp(WHITE, 0.4) end,
	hoverBottom = function() return T.CaptionHover end,
	stroke = function() return T.Border end,
}

local CloseSkin = {
	top = function() return T.CloseRed:Lerp(WHITE, 0.35) end,
	bottom = function() return T.CloseRed end,
	hoverTop = function() return T.CloseRedHover:Lerp(WHITE, 0.25) end,
	hoverBottom = function() return T.CloseRedHover end,
	stroke = function() return T.Border end,
}

local function skin(btn, k)
	local state = "idle"
	local face = create("Frame", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
		Parent = btn,
	})
	corner(3, face)
	local grad = create("UIGradient", { Rotation = 90, Parent = face })
	local st = create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = face,
	})

	local function paint()
		local a, b
		if state == "idle" then
			a, b = k.top(), k.bottom()
		elseif state == "hover" then
			a, b = k.hoverTop(), k.hoverBottom()
		else
			a, b = k.hoverBottom(), k.hoverTop()
		end
		grad.Color = ColorSequence.new(a, b)
		st.Color = k.stroke()
	end
	track(face, paint)

	btn.MouseEnter:Connect(function() state = "hover"; paint() end)
	btn.MouseLeave:Connect(function() state = "idle"; paint() end)
	btn.MouseButton1Down:Connect(function() state = "down"; paint() end)
	btn.MouseButton1Up:Connect(function() state = "hover"; paint() end)
	return face
end

----------------------------------------------------------------------
-- Tab
----------------------------------------------------------------------
local Tab = {}
Tab.__index = Tab

function Tab:_order()
	self.Order = self.Order + 1
	return self.Order
end

local function labelStyle(lbl)
	bind(lbl, { TextColor3 = "Text", Font = "Font", TextSize = "TextSize" })
end

function Tab:CreateLabel(text)
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text or "",
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	labelStyle(lbl)
	return {
		Instance = lbl,
		SetText = function(_, t) lbl.Text = t end,
	}
end

function Tab:CreateSection(text)
	local row = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		Text = text or "Section",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	bind(lbl, { TextColor3 = "Accent", Font = "FontBold", TextSize = "TextSize" })
	local line = create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 60, 0.5, 0),
		Size = UDim2.new(1, -60, 0, 1),
		Parent = row,
	})
	bind(line, { BackgroundColor3 = "Divider" })
	local function place()
		local w = lbl.AbsoluteSize.X + 8
		line.Position = UDim2.new(0, w, 0.5, 0)
		line.Size = UDim2.new(1, -w, 0, 1)
	end
	lbl:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	task.defer(place)
end

function Tab:CreateDivider()
	local line = create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	bind(line, { BackgroundColor3 = "Divider" })
end

function Tab:CreateButton(text, callback, width)
	local btn = create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(width or 150, 26),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	skin(btn, ButtonSkin)
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Text = text or "Button",
		Parent = btn,
	})
	labelStyle(lbl)
	btn.MouseButton1Click:Connect(function()
		if callback then
			task.spawn(callback)
		end
	end)
	return {
		Instance = btn,
		SetText = function(_, t) lbl.Text = t end,
	}
end

function Tab:CreateToggle(text, default, callback)
	local state = default and true or false
	local row = create("TextButton", {
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	local box = create("Frame", {
		Size = UDim2.fromOffset(16, 16),
		Position = UDim2.new(0, 0, 0.5, -8),
		Parent = row,
	})
	corner(3, box)
	bind(box, { BackgroundColor3 = "Control" })
	local bs = create("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = box,
	})
	bind(bs, { Color = "ButtonBorder" })

	local tick
	local tickId = WindowUI.Assets.Check
	if tickId ~= "" then
		tick = create("ImageLabel", {
			BackgroundTransparency = 1, Image = tickId,
			Size = UDim2.fromScale(1, 1), Parent = box,
		})
	else
		tick = create("TextLabel", {
			BackgroundTransparency = 1, Text = "✓",
			TextSize = 17, Size = UDim2.fromScale(1, 1), Parent = box,
		})
		bind(tick, { TextColor3 = "Check", Font = "FontBold" })
	end

	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -26, 1, 0),
		Text = text or "Toggle",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	labelStyle(lbl)

	local function refresh()
		tick.Visible = state
	end
	refresh()

	local function set(v, silent)
		state = v and true or false
		refresh()
		if callback and not silent then
			task.spawn(callback, state)
		end
	end

	row.MouseEnter:Connect(function() bs.Color = T.Accent end)
	row.MouseLeave:Connect(function() bs.Color = T.ButtonBorder end)
	row.MouseButton1Click:Connect(function() set(not state) end)

	return {
		Instance = row,
		Set = function(_, v) set(v) end,
		Get = function() return state end,
	}
end

function Tab:CreateSlider(text, min, max, default, callback)
	min, max = min or 0, max or 100
	local value = math.clamp(default or min, min, max)
	local window = self.Window

	local row = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	local label = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	labelStyle(label)

	local track_ = create("Frame", {
		Position = UDim2.fromOffset(6, 28),
		Size = UDim2.new(1, -18, 0, 8),
		Parent = row,
	})
	corner(4, track_)
	bind(track_, { BackgroundColor3 = "Control" })
	local ts = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = track_,
	})
	bind(ts, { Color = "ButtonBorder" })

	local fill = create("Frame", {
		BackgroundColor3 = WHITE, BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1), Parent = track_,
	})
	corner(4, fill)
	local fg = create("UIGradient", { Rotation = 90, Parent = fill })
	track(fg, function(g) g.Color = ColorSequence.new(T.AccentLight, T.Accent) end)

	local knob = create("Frame", {
		BackgroundColor3 = WHITE,
		Size = UDim2.fromOffset(10, 18),
		Position = UDim2.new(0, -5, 0.5, -9),
		ZIndex = 2,
		Parent = track_,
	})
	corner(3, knob)
	local kg = create("UIGradient", { Rotation = 90, Parent = knob })
	track(kg, function(g) g.Color = ColorSequence.new(T.ButtonTop, T.ButtonBottom) end)
	local ks = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = knob,
	})
	bind(ks, { Color = "ButtonBorder" })

	-- big invisible hit area (easy to grab on touch screens)
	local hit = create("TextButton", {
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 24),
		ZIndex = 4,
		Parent = row,
	})

	local function render()
		local a = (value - min) / math.max(max - min, 1e-9)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.new(a, -5, 0.5, -9)
		label.Text = string.format("%s: %s", text or "Slider", tostring(value))
	end
	render()

	local function setFromX(x)
		local a = math.clamp((x - track_.AbsolutePosition.X) / math.max(track_.AbsoluteSize.X, 1), 0, 1)
		local v = math.floor(min + (max - min) * a + 0.5)
		if v ~= value then
			value = v
			render()
			if callback then
				task.spawn(callback, value)
			end
		end
	end

	local dragging = false
	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and isMove(input) then
			setFromX(input.Position.X)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if isPress(input) then
			dragging = false
		end
	end)

	return {
		Instance = row,
		Set = function(_, v) value = math.clamp(v, min, max); render() end,
		Get = function() return value end,
	}
end

function Tab:CreateTextBox(text, placeholder, callback)
	local row = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 48),
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Text = text or "Input",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	labelStyle(lbl)
	local box = create("TextBox", {
		Position = UDim2.fromOffset(0, 21),
		Size = UDim2.new(1, -8, 0, 24),
		ClearTextOnFocus = false,
		Text = "",
		PlaceholderText = placeholder or "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	corner(3, box)
	bind(box, {
		BackgroundColor3 = "Control", TextColor3 = "Text",
		PlaceholderColor3 = "TextDim", Font = "Font", TextSize = "TextSize",
	})
	local bs = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = box,
	})
	bind(bs, { Color = "ButtonBorder" })
	create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = box })

	box.Focused:Connect(function() bs.Color = T.Accent end)
	box.FocusLost:Connect(function(enter)
		bs.Color = T.ButtonBorder
		if callback then
			task.spawn(callback, box.Text, enter)
		end
	end)
	return {
		Instance = box,
		Get = function() return box.Text end,
		Set = function(_, t) box.Text = t end,
	}
end

function Tab:CreateDropdown(text, options, default, callback)
	options = options or {}
	local current = default or options[1]

	local row = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self:_order(),
		Parent = self.Content,
	})
	create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 3),
		Parent = row,
	})
	local lbl = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Text = text or "Dropdown",
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = row,
	})
	labelStyle(lbl)

	local head = create("TextButton", {
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Size = UDim2.new(1, -8, 0, 26),
		LayoutOrder = 2,
		Parent = row,
	})
	skin(head, ButtonSkin)
	local headLabel = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Text = tostring(current or ""),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
		Parent = head,
	})
	labelStyle(headLabel)
	local arrow = create("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 0),
		Size = UDim2.fromOffset(16, 26),
		Text = "▼", TextSize = 11, ZIndex = 2,
		Parent = head,
	})
	bind(arrow, { TextColor3 = "TextDim" })

	local list = create("Frame", {
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		LayoutOrder = 3,
		Parent = row,
	})
	bind(list, { BackgroundColor3 = "Control" })
	local ls = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = list,
	})
	bind(ls, { Color = "ButtonBorder" })
	create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local function close()
		list.Visible = false
		arrow.Text = "▼"
	end

	local function choose(opt)
		current = opt
		headLabel.Text = tostring(opt)
		close()
		if callback then
			task.spawn(callback, opt)
		end
	end

	for i, opt in ipairs(options) do
		local item = create("TextButton", {
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Size = UDim2.new(1, 0, 0, 24),
			Text = tostring(opt),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = i,
			Parent = list,
		})
		bind(item, { TextColor3 = "Text", Font = "Font", TextSize = "TextSize" })
		create("UIPadding", { PaddingLeft = UDim.new(0, 8), Parent = item })
		item.MouseEnter:Connect(function()
			item.BackgroundColor3 = T.TabHover
			item.BackgroundTransparency = 0
		end)
		item.MouseLeave:Connect(function()
			item.BackgroundTransparency = 1
		end)
		item.MouseButton1Click:Connect(function() choose(opt) end)
	end

	head.MouseButton1Click:Connect(function()
		list.Visible = not list.Visible
		arrow.Text = list.Visible and "▲" or "▼"
	end)

	return {
		Instance = row,
		Get = function() return current end,
		Set = function(_, v) current = v; headLabel.Text = tostring(v) end,
	}
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
local Window = {}
Window.__index = Window

local windows = {}
local watchingViewport = false

function Window:_connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(self.Connections, c)
	return c
end

function Window:Clamp()
	if self.Maximized or self.Closed then return end
	local vp = viewport()
	local f = self.Frame
	local size, pos = f.AbsoluteSize, f.AbsolutePosition
	local keep = 90 -- how much of the title bar must stay on screen
	local x = math.clamp(pos.X, keep - size.X, vp.X - keep)
	local y = math.clamp(pos.Y, 0, vp.Y - 34)
	f.Position = UDim2.fromOffset(x, y)
end

function Window:FitToScreen()
	if self.Maximized or self.Closed then return end
	local vp = viewport()
	local s = self.Frame.AbsoluteSize
	local w = math.min(s.X, vp.X - 16)
	local h = math.min(s.Y, vp.Y - 16)
	if w ~= s.X or h ~= s.Y then
		self.Frame.Size = UDim2.fromOffset(w, h)
	end
	self:Clamp()
end

function Window:Center()
	if self.Maximized then return end
	local s = self.Frame.AbsoluteSize
	self.Frame.Position = UDim2.new(0.5, -s.X / 2, 0.5, -s.Y / 2)
end

function Window:CreateTab(name, icon)
	local tab = setmetatable({ Name = name, Window = self, Order = 0, Hover = false }, Tab)

	local button = create("TextButton", {
		AutoButtonColor = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		Text = "",
		LayoutOrder = #self.Tabs + 1,
		Parent = self.TabBar,
	})
	corner(4, button)
	local bstroke = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = button,
	})
	create("UIPadding", {
		PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = button,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 5),
		Parent = button,
	})
	if icon and icon ~= "" then
		create("ImageLabel", {
			BackgroundTransparency = 1, Image = icon,
			Size = UDim2.fromOffset(16, 16), Parent = button,
		})
	end
	local label = create("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		Text = name or "Tab",
		Parent = button,
	})

	tab.Refresh = function()
		local active = self.ActiveTab == tab
		button.BackgroundColor3 = active and T.TabSelected or (tab.Hover and T.TabHover or T.TabIdle)
		bstroke.Color = T.TabBorder
		label.TextColor3 = active and T.Text or T.TextDim
		label.Font = T.Font
		label.TextSize = T.TextSize
		button.Size = UDim2.fromOffset(0, active and 27 or 24)
	end
	track(button, function() tab.Refresh() end)

	local content = create("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Visible = false,
		Parent = self.Body,
	})
	create("UIPadding", {
		PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
		Parent = content,
	})
	create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 9),
		Parent = content,
	})

	tab.Button = button
	tab.Content = content
	table.insert(self.Tabs, tab)

	button.MouseEnter:Connect(function() tab.Hover = true; tab.Refresh() end)
	button.MouseLeave:Connect(function() tab.Hover = false; tab.Refresh() end)
	button.MouseButton1Click:Connect(function() self:SelectTab(tab) end)

	if not self.ActiveTab then
		self:SelectTab(tab)
	end
	return tab
end

function Window:SelectTab(tab)
	self.ActiveTab = tab
	for _, t in ipairs(self.Tabs) do
		t.Content.Visible = (t == tab)
		t.Refresh()
	end
end

function Window:SetTitle(text)
	self.TitleLabel.Text = text
end

function Window:SetVisible(v)
	self.Frame.Visible = v and true or false
end

function Window:Toggle()
	self.Frame.Visible = not self.Frame.Visible
end

function Window:Minimize()
	if self.Maximized then return end
	self.Minimized = not self.Minimized
	self.Client.Visible = not self.Minimized
	if self.Grip then self.Grip.Visible = not self.Minimized end
	if self.Minimized then
		self.RestoreSize = self.Frame.Size
		self.Frame.Size = UDim2.new(self.Frame.Size.X.Scale, self.Frame.Size.X.Offset, 0, 30)
	else
		self.Frame.Size = self.RestoreSize
	end
	self:Clamp()
end

function Window:ToggleMaximize()
	if self.Minimized then return end
	self.Maximized = not self.Maximized
	if self.Grip then self.Grip.Visible = not self.Maximized end
	if self.Maximized then
		self.PrevSize, self.PrevPos = self.Frame.Size, self.Frame.Position
		self.Frame.Position = UDim2.fromScale(0, 0)
		self.Frame.Size = UDim2.fromScale(1, 1)
	else
		self.Frame.Size, self.Frame.Position = self.PrevSize, self.PrevPos
		self:Clamp()
	end
end

function Window:SetTheme(theme)
	WindowUI.SetTheme(theme)
end

function Window:Close()
	if self.Closed then return end
	self.Closed = true
	for _, c in ipairs(self.Connections) do
		c:Disconnect()
	end
	for i, w in ipairs(windows) do
		if w == self then
			table.remove(windows, i)
			break
		end
	end
	local s = self.Frame.Size
	local tw = TweenService:Create(self.Frame, TweenInfo.new(0.12), {
		Size = UDim2.new(s.X.Scale, s.X.Offset * 0.96, s.Y.Scale, s.Y.Offset * 0.96),
	})
	tw:Play()
	tw.Completed:Wait()
	self.Frame:Destroy()
	if self.OnClose then
		self.OnClose()
	end
end

Window.Destroy = Window.Close

local function watchViewport()
	if watchingViewport then return end
	watchingViewport = true
	local function hook(cam)
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			for _, w in ipairs(windows) do
				w:FitToScreen()
			end
		end)
	end
	if workspace.CurrentCamera then
		hook(workspace.CurrentCamera)
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if workspace.CurrentCamera then
			hook(workspace.CurrentCamera)
		end
	end)
end

local function arg(a, b)
	if a == WindowUI then
		return b
	end
	return a
end

local function createWindowRaw(a, b)
	local opts = arg(a, b) or {}
	if opts.Theme then
		WindowUI.SetTheme(opts.Theme)
	end
	watchViewport()

	local self = setmetatable({
		Tabs = {}, Connections = {},
		Minimized = false, Maximized = false, Closed = false,
		OnClose = opts.OnClose,
	}, Window)

	local vp = viewport()
	local reqSize = opts.Size or UDim2.fromOffset(480, 360)
	local w = reqSize.X.Scale * vp.X + reqSize.X.Offset
	local h = reqSize.Y.Scale * vp.Y + reqSize.Y.Offset
	w = math.min(w, vp.X - 16)
	h = math.min(h, vp.Y - 16)
	local minSize = opts.MinSize or Vector2.new(300, 200)

	local frame = create("Frame", {
		Name = "Window_" .. (opts.Title or "Window"),
		BackgroundColor3 = WHITE,
		Size = UDim2.fromOffset(w, h),
		Position = opts.Position or UDim2.new(0.5, -w / 2, 0.5, -h / 2),
		Parent = getRoot(),
	})
	corner(8, frame)
	track(frame, function(f) f.BackgroundTransparency = T.GlassTransparency end)
	local fg = create("UIGradient", { Rotation = 90, Parent = frame })
	track(fg, function(g) g.Color = ColorSequence.new(T.Glass, T.GlassDark) end)

	local outer = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = frame,
	})
	bind(outer, { Color = "Border" })

	-- Aero shine across the title area
	local shine = create("Frame", {
		BackgroundColor3 = WHITE, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 38),
		Parent = frame,
	})
	corner(8, shine)
	create("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new(0.45, 1),
		Parent = shine,
	})

	-- Title bar
	local titleBar = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
		Parent = frame,
	})
	local iconOffset = 10
	if opts.Icon and opts.Icon ~= "" then
		create("ImageLabel", {
			BackgroundTransparency = 1, Image = opts.Icon,
			Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(16, 16),
			Parent = titleBar,
		})
		iconOffset = 30
	end
	local titleLabel = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(iconOffset, 0),
		Size = UDim2.new(1, -iconOffset - 110, 1, 0),
		Text = opts.Title or "Window",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = titleBar,
	})
	track(titleLabel, function(l)
		l.Font = T.Font
		l.TextSize = 18
		l.TextColor3 = T.TitleText
		l.TextStrokeColor3 = T.TitleGlow
		l.TextStrokeTransparency = 0.55
	end)

	local btnHolder = create("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 2),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		Parent = titleBar,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = btnHolder,
	})

	local function captionButton(width, skinDef, assetKey, glyph, order, onClick)
		local btn = create("TextButton", {
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
			Size = UDim2.fromOffset(width, 20),
			LayoutOrder = order, Parent = btnHolder,
		})
		skin(btn, skinDef)
		makeIcon(btn, assetKey, glyph, UDim2.fromScale(1, 1), 14)
		btn.MouseButton1Click:Connect(onClick)
		return btn
	end

	local showMin = opts.ShowMinimize ~= false
	local showMax = opts.ShowMaximize ~= false
	if showMin then
		captionButton(28, CaptionSkin, "Minimize", "–", 1, function() self:Minimize() end)
	end
	if showMax then
		captionButton(28, CaptionSkin, "Maximize", "▢", 2, function() self:ToggleMaximize() end)
	end
	captionButton(46, CloseSkin, "Close", "X", 3, function() self:Close() end)

	-- Client area
	local client = create("Frame", {
		Position = UDim2.fromOffset(8, 31),
		Size = UDim2.new(1, -16, 1, -39),
		Parent = frame,
	})
	corner(3, client)
	bind(client, { BackgroundColor3 = "Client" })
	local cs = create("UIStroke", {
		Thickness = 1, Transparency = 0.25,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = client,
	})
	bind(cs, { Color = "Border" })

	local tabBar = create("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 0, 28),
		ZIndex = 3,
		Parent = client,
	})
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2),
		Parent = tabBar,
	})

	local body = create("Frame", {
		Position = UDim2.fromOffset(6, 31),
		Size = UDim2.new(1, -12, 1, -37),
		ClipsDescendants = true,
		Parent = client,
	})
	corner(3, body)
	bind(body, { BackgroundColor3 = "Body" })
	local bs = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = body,
	})
	bind(bs, { Color = "TabBorder" })

	if opts.Dialog then
		tabBar.Visible = false
		body.Position = UDim2.fromOffset(6, 6)
		body.Size = UDim2.new(1, -12, 1, -12)
	end

	self.Frame, self.TitleLabel, self.Client = frame, titleLabel, client
	self.TabBar, self.Body, self.TitleBar = tabBar, body, titleBar
	table.insert(windows, self)

	-- Dragging (clamped so the title bar can never leave the screen)
	local dragging, dragStart, startPos = false, nil, nil
	titleBar.InputBegan:Connect(function(input)
		if self.Maximized then return end
		if isPress(input) then
			dragging = true
			dragStart = input.Position
			startPos = frame.AbsolutePosition
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	self:_connect(UserInputService.InputChanged, function(input)
		if dragging and isMove(input) then
			local d = input.Position - dragStart
			frame.Position = UDim2.fromOffset(startPos.X + d.X, startPos.Y + d.Y)
			self:Clamp()
		end
	end)
	self:_connect(UserInputService.InputEnded, function(input)
		if isPress(input) then
			dragging = false
		end
	end)

	-- Resize grip
	if opts.Resizable ~= false then
		local grip = create("TextButton", {
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -2, 1, -2),
			Size = UDim2.fromOffset(20, 20),
			ZIndex = 20,
			Parent = frame,
		})
		local g = create("TextLabel", {
			BackgroundTransparency = 1, Text = "◢", TextSize = 14,
			Size = UDim2.fromScale(1, 1), ZIndex = 21, Parent = grip,
		})
		bind(g, { TextColor3 = "TextDim" })
		self.Grip = grip

		local resizing, rStart, rSize = false, nil, nil
		grip.InputBegan:Connect(function(input)
			if isPress(input) then
				resizing = true
				rStart = input.Position
				rSize = frame.AbsoluteSize
				input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End then
						resizing = false
					end
				end)
			end
		end)
		self:_connect(UserInputService.InputChanged, function(input)
			if resizing and isMove(input) then
				local d = input.Position - rStart
				local v = viewport()
				local pos = frame.AbsolutePosition
				local nw = math.clamp(rSize.X + d.X, minSize.X, math.max(minSize.X, v.X - pos.X))
				local nh = math.clamp(rSize.Y + d.Y, minSize.Y, math.max(minSize.Y, v.Y - pos.Y))
				frame.Size = UDim2.fromOffset(nw, nh)
			end
		end)
		self:_connect(UserInputService.InputEnded, function(input)
			if isPress(input) then
				resizing = false
			end
		end)
	end

	-- Optional show/hide key
	if opts.ToggleKey then
		self:_connect(UserInputService.InputBegan, function(input, processed)
			if not processed and input.KeyCode == opts.ToggleKey then
				self:Toggle()
			end
		end)
	end

	task.defer(function()
		self:FitToScreen()
	end)
	return self
end

-- Public WindowCreate: runs the key system first (if enabled), then builds the window
function WindowUI.WindowCreate(a, b)
	local opts = arg(a, b) or {}
	if opts.KeySystem then
		if opts.Theme then
			WindowUI.SetTheme(opts.Theme)
		end
		local ok = WindowUI.RunKeySystem(opts)
		if not ok then
			-- key window was closed without a valid key: stop this script quietly
			task.wait(math.huge)
		end
	end
	return createWindowRaw(opts)
end

-- Alias so both naming styles work
WindowUI.CreateWindow = WindowUI.WindowCreate

function WindowUI.ResetPositions()
	for _, w in ipairs(windows) do
		w:Center()
	end
end

function WindowUI.Destroy()
	for i = #windows, 1, -1 do
		local w = windows[i]
		for _, c in ipairs(w.Connections) do
			c:Disconnect()
		end
		w.Closed = true
	end
	windows = {}
	if rootGui then
		rootGui:Destroy()
		rootGui = nil
	end
end

----------------------------------------------------------------------
-- MessageBox
----------------------------------------------------------------------
local iconColors = {
	Error = Color3.fromRGB(205, 50, 50),
	Warning = Color3.fromRGB(232, 168, 20),
	Info = Color3.fromRGB(50, 120, 200),
}
local iconGlyphs = { Error = "X", Warning = "!", Info = "i" }

-- WindowUI.MessageBox({ Title, Text, Icon = "Error"|"Warning"|"Info", Buttons = {"OK"}, Callback = function(btnText) end })
function WindowUI.MessageBox(a, b)
	local opts = arg(a, b) or {}
	local kind = opts.Icon or "Info"

	local win = WindowUI.WindowCreate({
		Title = opts.Title or kind,
		Size = UDim2.fromOffset(390, 170),
		Dialog = true,
		Resizable = false,
		ShowMinimize = false,
		ShowMaximize = false,
	})

	local top = create("Frame", {
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, -46),
		Parent = win.Body,
	})
	bind(top, { BackgroundColor3 = "Body" })

	local iconHolder = create("Frame", {
		BackgroundColor3 = iconColors[kind] or iconColors.Info,
		Position = UDim2.fromOffset(18, 20),
		Size = UDim2.fromOffset(42, 42),
		Parent = top,
	})
	corner(21, iconHolder)
	if WindowUI.Assets[kind] and WindowUI.Assets[kind] ~= "" then
		iconHolder.BackgroundTransparency = 1
	else
		create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(WHITE:Lerp(iconHolder.BackgroundColor3, 0.55), iconHolder.BackgroundColor3),
			Parent = iconHolder,
		})
		iconHolder.BackgroundColor3 = WHITE
	end
	local ic = makeIcon(iconHolder, kind, iconGlyphs[kind] or "i", UDim2.fromScale(1, 1), 28)
	if ic:IsA("TextLabel") then ic.TextSize = 28 end

	local msg = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(74, 14),
		Size = UDim2.new(1, -88, 1, -22),
		Text = opts.Text or "",
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = top,
	})
	labelStyle(msg)

	local bottom = create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		Parent = win.Body,
	})
	bind(bottom, { BackgroundColor3 = "Client" })
	local sep = create("Frame", {
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Parent = bottom,
	})
	bind(sep, { BackgroundColor3 = "Divider" })
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = bottom,
	})
	create("UIPadding", { PaddingRight = UDim.new(0, 12), Parent = bottom })

	for i, label in ipairs(opts.Buttons or { "OK" }) do
		local btn = create("TextButton", {
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
			Size = UDim2.fromOffset(82, 26),
			LayoutOrder = i,
			Parent = bottom,
		})
		skin(btn, ButtonSkin)
		local l = create("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			ZIndex = 2, Text = label, Parent = btn,
		})
		labelStyle(l)
		btn.MouseButton1Click:Connect(function()
			if opts.Callback then
				task.spawn(opts.Callback, label)
			end
			win:Close()
		end)
	end

	return win
end

----------------------------------------------------------------------
-- Notify (small toast in the bottom-right corner)
----------------------------------------------------------------------
local toastHolder
local function getToastHolder()
	if toastHolder and toastHolder.Parent then
		return toastHolder
	end
	toastHolder = create("Frame", {
		Name = "Toasts",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -12, 1, -12),
		Size = UDim2.fromOffset(290, 500),
		Parent = getRoot(),
	})
	create("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = toastHolder,
	})
	return toastHolder
end

local toastCount = 0
-- WindowUI.Notify({ Title, Text, Duration = 4, Icon = "Info"|"Warning"|"Error" })
function WindowUI.Notify(a, b)
	local opts = arg(a, b) or {}
	local kind = opts.Icon or "Info"
	toastCount = toastCount + 1

	local toast = create("CanvasGroup", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = toastCount,
		Parent = getToastHolder(),
	})
	corner(6, toast)
	bind(toast, { BackgroundColor3 = "Client" })
	local st = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = toast,
	})
	bind(st, { Color = "Border" })
	-- colored side bar (outside the list layout so it doesn't take a slot)
	create("Frame", {
		BackgroundColor3 = iconColors[kind] or iconColors.Info,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 5, 1, 0),
		ZIndex = 2,
		Parent = toast,
	})

	-- content container (padding + vertical list)
	local inner = create("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = toast,
	})
	create("UIPadding", {
		PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 10),
		Parent = inner,
	})
	create("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = inner })

	local title = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		Text = opts.Title or "Notification",
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
		Parent = inner,
	})
	bind(title, { TextColor3 = "Text", Font = "FontBold", TextSize = "TextSize" })

	local body = create("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = opts.Text or "",
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
		Parent = inner,
	})
	bind(body, { TextColor3 = "TextDim", Font = "Font", TextSize = "TextSize" })

	local dead = false
	local function dismiss()
		if dead then return end
		dead = true
		local tw = TweenService:Create(toast, TweenInfo.new(0.25), { GroupTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		toast:Destroy()
	end

	local click = create("TextButton", {
		BackgroundTransparency = 1, Text = "",
		Size = UDim2.fromScale(1, 1), ZIndex = 10, Parent = toast,
	})
	click.MouseButton1Click:Connect(dismiss)

	toast.GroupTransparency = 1
	TweenService:Create(toast, TweenInfo.new(0.2), { GroupTransparency = 0 }):Play()
	task.delay(opts.Duration or 4, dismiss)
end

----------------------------------------------------------------------
-- Key system (local keys and/or PandaAuth)
----------------------------------------------------------------------
local HttpService = game:GetService("HttpService")

local function trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function httpGet(url)
	local ok, res = pcall(function()
		return game:HttpGet(url)
	end)
	if ok and type(res) == "string" then
		return res
	end
	local req = (syn and syn.request) or request or http_request or (http and http.request)
	if req then
		local ok2, r = pcall(req, { Url = url, Method = "GET" })
		if ok2 and type(r) == "table" and (r.Success or r.StatusCode == 200) then
			return r.Body
		end
	end
	return nil
end

-- Hardware ID (executor's gethwid, or Roblox's analytics client id as a fallback)
function WindowUI.GetHWID()
	local ok, id = pcall(function()
		if gethwid then
			return gethwid()
		end
	end)
	if ok and type(id) == "string" and id ~= "" then
		return id
	end
	ok, id = pcall(function()
		return game:GetService("RbxAnalyticsService"):GetClientId()
	end)
	if ok and type(id) == "string" and id ~= "" then
		return id
	end
	return "unknown"
end

-- Validates a key against PandaAuth (https://pandadevelopment.net/v2_validation)
-- returns: ok (bool), message (string), data (table or nil)
function WindowUI.ValidatePandaKey(service, key, hwid)
	hwid = hwid or WindowUI.GetHWID()
	local url = string.format(
		"https://pandadevelopment.net/v2_validation?key=%s&service=%s&hwid=%s",
		HttpService:UrlEncode(key), HttpService:UrlEncode(service), HttpService:UrlEncode(hwid)
	)
	local body = httpGet(url)
	if not body then
		return false, "Could not reach PandaAuth (HTTP requests are not available here)."
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(body)
	end)
	if not ok or type(data) ~= "table" then
		return false, "Unexpected response from PandaAuth."
	end
	if data.V2_Authentication == "success" then
		return true, data.message or "Key accepted.", data
	end
	return false, data.message or data.reason or "Invalid key.", data
end

local function readSavedKey(file)
	if not (isfile and readfile) then return nil end
	local ok, res = pcall(function()
		if isfile(file) then
			return readfile(file)
		end
	end)
	if ok and type(res) == "string" and trim(res) ~= "" then
		return trim(res)
	end
	return nil
end

local function writeSavedKey(file, key)
	if writefile then
		pcall(writefile, file, key)
	end
end

-- Shows the key window and waits. Returns true if a valid key was entered.
function WindowUI.RunKeySystem(opts)
	opts = opts or {}

	-- local keys
	local keys = {}
	if type(opts.Key) == "string" then
		keys[1] = trim(opts.Key)
	elseif type(opts.Key) == "table" then
		for _, k in ipairs(opts.Key) do
			keys[#keys + 1] = trim(k)
		end
	end

	-- PandaAuth settings
	local service, customHwid
	if type(opts.PandaAuth) == "string" then
		service = opts.PandaAuth
	elseif type(opts.PandaAuth) == "table" then
		service, customHwid = opts.PandaAuth.Service, opts.PandaAuth.HWID
	end
	service = service or opts.PandaService

	local link = opts.KeyLink
	if link ~= nil and trim(link) == "" then
		link = nil -- empty string counts as "not set"
	end
	if not link and service then
		link = "https://pandav3.link/getkey?service=" .. HttpService:UrlEncode(service)
	end

	local keyFile = opts.KeyFile or "WindowUI_Key.txt"
	local saveKey = opts.SaveKey ~= false

	-- returns ok, message
	local function check(raw)
		local key = trim(raw)
		if key == "" then
			return false, "Please enter a key."
		end
		for _, k in ipairs(keys) do
			if k ~= "" and key == k then
				return true, "Key accepted."
			end
		end
		if service then
			local ok, msg, data = WindowUI.ValidatePandaKey(service, key, customHwid)
			if ok then
				WindowUI.KeyInfo = data
				return true, msg
			end
			return false, msg
		end
		return false, "Invalid key."
	end

	-- already have a saved valid key? skip the window
	if saveKey then
		local saved = readSavedKey(keyFile)
		if saved then
			local ok = check(saved)
			if ok then
				return true
			end
		end
	end

	local done, success = false, false
	local win = createWindowRaw({
		Title = opts.KeyTitle or ((opts.Title or "Script") .. " - Key System"),
		Size = UDim2.fromOffset(420, 260),
		Dialog = true,
		Resizable = false,
		ShowMinimize = false,
		ShowMaximize = false,
		OnClose = function()
			done = true
		end,
	})
	local body = win.Body

	local msg = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 0, 34),
		Text = opts.KeyText or "Enter your key to continue.",
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = body,
	})
	labelStyle(msg)

	local box = create("TextBox", {
		Position = UDim2.fromOffset(14, 48),
		Size = UDim2.new(1, -28, 0, 28),
		ClearTextOnFocus = false,
		Text = "",
		PlaceholderText = "Paste your key here",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = body,
	})
	corner(3, box)
	bind(box, {
		BackgroundColor3 = "Control", TextColor3 = "Text",
		PlaceholderColor3 = "TextDim", Font = "Font", TextSize = "TextSize",
	})
	local boxStroke = create("UIStroke", {
		Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = box,
	})
	bind(boxStroke, { Color = "ButtonBorder" })
	create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = box })
	box.Focused:Connect(function() boxStroke.Color = T.Accent end)
	box.FocusLost:Connect(function() boxStroke.Color = T.ButtonBorder end)

	-- read-only box with the link (so it can always be selected and copied)
	if link then
		local linkBox = create("TextBox", {
			Position = UDim2.fromOffset(14, 82),
			Size = UDim2.new(1, -28, 0, 22),
			ClearTextOnFocus = false,
			TextEditable = false,
			Text = link,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = body,
		})
		corner(3, linkBox)
		bind(linkBox, {
			BackgroundColor3 = "Client", TextColor3 = "Accent", Font = "Font", TextSize = "TextSize",
		})
		create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = linkBox })
	end

	local status = create("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 110),
		Size = UDim2.new(1, -28, 0, 44),
		Text = "",
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = body,
	})
	bind(status, { Font = "Font", TextSize = "TextSize", TextColor3 = "TextDim" })

	local function setStatus(text, kind)
		status.Text = text
		if kind == "bad" then
			status.TextColor3 = Color3.fromRGB(200, 40, 40)
		elseif kind == "good" then
			status.TextColor3 = Color3.fromRGB(30, 140, 50)
		else
			status.TextColor3 = T.TextDim
		end
	end

	-- button row
	local bottom = create("Frame", {
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 46),
		Parent = body,
	})
	bind(bottom, { BackgroundColor3 = "Client" })
	local sep = create("Frame", { BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 1), Parent = bottom })
	bind(sep, { BackgroundColor3 = "Divider" })
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
		Parent = bottom,
	})
	create("UIPadding", { PaddingRight = UDim.new(0, 12), Parent = bottom })

	local function addButton(text, width, order, fn)
		local btn = create("TextButton", {
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
			Size = UDim2.fromOffset(width, 26), LayoutOrder = order, Parent = bottom,
		})
		skin(btn, ButtonSkin)
		local l = create("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			ZIndex = 2, Text = text, Parent = btn,
		})
		labelStyle(l)
		btn.MouseButton1Click:Connect(fn)
		return btn
	end

	if link then
		addButton("Get Key", 90, 1, function()
			local copy = setclipboard or toclipboard
			local copied = copy and pcall(copy, link)
			if copied then
				setStatus("Key link copied to clipboard.", "good")
			else
				setStatus("Select the link above and copy it (Ctrl+C).", "info")
			end
		end)
	end

	local checking = false
	local function submit()
		if checking or done then return end
		checking = true
		setStatus("Checking key...", "info")
		local ok, message = check(box.Text)
		if ok then
			setStatus(message, "good")
			if saveKey then
				writeSavedKey(keyFile, trim(box.Text))
			end
			success = true
			done = true
			task.delay(0.4, function()
				win:Close()
			end)
		else
			setStatus(message, "bad")
			checking = false
		end
	end

	addButton("Check Key", 100, 2, function()
		task.spawn(submit)
	end)
	box.FocusLost:Connect(function(enter)
		if enter then
			task.spawn(submit)
		end
	end)

	while not done do
		task.wait(0.1)
	end
	return success
end

return WindowUI
end)()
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
		local choice 
