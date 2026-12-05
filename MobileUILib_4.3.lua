--[[
	MobileUILib v4.3 - phone-friendly Luau UI library

	WINDOW
		local Window = Library:CreateWindow({
			Title = "My Hub", Subtitle = "v2.0",
			Accent = Color3.fromRGB(88, 101, 242),
			Size = Vector2.new(800, 400),   -- design size (wide). Players can also drag the corner grip to resize
			Intro = true,                   -- little loading splash
			Settings = true,                -- auto Settings tab
			ToggleButton = true,            -- round floating open/close button
			ToggleKey = Enum.KeyCode.RightShift,
		})

	TABS
		Window:AddDiscordTab({ Name, Invite, Updates, GameName, GameInfo, Banner, Icon, Members, Online })
		Window:AddTabSection("MAIN")                       -- small heading in the tab list
		local Tab = Window:AddTab({ Name = "Main", Icon = "rbxassetid://..." })   -- or Window:AddTab("Main")

	ELEMENTS  (all take Name, Description, Callback, and an optional Flag for configs)
		Tab:AddSection(text)      Tab:AddLabel(text)       Tab:AddDivider()
		Tab:AddParagraph({ Title, Content })
		Tab:AddToggle({ Default })                -> obj:AddSettings() gives a collapsible panel under the toggle
		Tab:AddButton({ ButtonText })
		Tab:AddSlider({ Min, Max, Default, Increment, Suffix })
		Tab:AddColorPicker({ Default })
		Tab:AddTextBox({ Default, Placeholder, ButtonText })
		Tab:AddDropdown({ Options = {...}, Default, Placeholder, Search })
		Tab:AddMultiDropdown({ Options = {...}, Default = {...} })

	ICONS  (put Icons.lua next to this file in your repo; ~1500 Lucide icons)
		Icon = "home" works on tabs and on every element (toggle, slider, dropdown ...)
		CreateWindow({ IconsUrl = "<raw url of Icons.lua>", IconQuality = "high" | "fast", Blur = true })

	NEW IN v4.3
		21 themes (Window:SetTheme / CreateWindow({ Theme = "Nord" })), see Library.Themes for the names
		Notify({ Title, Content, Type, Duration, Icon, Buttons = { { Text, Callback, Close } }, Progress = 0..1, Stack })
			-> returns { Dismiss, Update({ Title, Content, Progress }), SetProgress(0..1) }
			swipe sideways to dismiss, hold to pause, identical popups stack as x2 / x3, extra popups queue up
			Window:ClearNotifications()      CreateWindow({ MaxNotifications = 4 })
		NotifyPosition also takes "TopCenter" | "BottomCenter"
		Tab:AddProgress({ Min, Max, Default })   Tab:AddStat({ Value })   Tab:AddSegmented({ Options, Default })
		Tab:AddGroup({ Name, Open }) -> collapsible group, add elements to the returned table like a Tab
		Window:SetSizeMul(n) scales the whole window (text included) and always fits the screen
		Round button settings live in code only: CreateWindow({ ToggleButton, ToggleSize, ToggleImage })

	NEW IN v4.2
		Loading screen with real steps: CreateWindow({ Intro = true, LoadingImage = "rbxassetid://123" (or icon name),
			LoadingTips = { "tip one", "tip two" } })     -- Intro = false skips it

	NEW IN v4.1
		Window:Notify({ Title, Content, Duration (0 = stays until tapped), Type, Icon })  -> slides in bottom right
		CreateWindow({ NotifyPosition = "BottomRight" | "TopRight" | "BottomLeft" | "TopLeft" })
		AddDiscordTab({ ..., Info = "your text (rich text ok)", InfoTitle = "About" })  tab:SetInfo(text, title)

	NEW IN v4
		CreateWindow({ Theme = "Dark" | "Midnight" | "Ocean" | "Rose" | "Forest" | "Amoled" | "Light",
			ToggleImage = "rbxassetid://123" or "ghost" (icon name), ToggleSize = 62 })
		Window:SetTheme(name)   Window:SetToggleImage(id)   Window:SetToggleSize(n)

	OTHER
		Window:Notify({ Title, Content, Duration, Type = "success"|"error"|"warning" })
		Window:SaveConfig(name) / Window:LoadConfig(name)    (needs writefile/readfile)
		Window:Show() / Hide() / Toggle() / Destroy() / ResetWindow()
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer

local THEME = {
	Background = Color3.fromRGB(14, 14, 20),
	Panel = Color3.fromRGB(23, 23, 31),
	Element = Color3.fromRGB(32, 32, 43),
	ElementHover = Color3.fromRGB(44, 44, 58),
	Track = Color3.fromRGB(58, 58, 74),
	Text = Color3.fromRGB(242, 242, 248),
	SubText = Color3.fromRGB(150, 150, 170),
	Accent = Color3.fromRGB(88, 101, 242),
	Online = Color3.fromRGB(59, 165, 93),
	Border = Color3.fromRGB(70, 70, 92),
}

local TYPE_COLORS = {
	success = Color3.fromRGB(59, 165, 93),
	error = Color3.fromRGB(237, 66, 69),
	warning = Color3.fromRGB(250, 166, 26),
}
local TYPE_ICONS = { success = "circle-check", error = "circle-x", warning = "triangle-alert", info = "info" }
local TYPE_GLYPH = { success = "+", error = "x", warning = "!", info = "i" }

local PRESETS = {
	Blurple = Color3.fromRGB(88, 101, 242),
	Red = Color3.fromRGB(237, 66, 69),
	Green = Color3.fromRGB(59, 165, 93),
	Pink = Color3.fromRGB(235, 90, 170),
	Orange = Color3.fromRGB(250, 140, 40),
	Cyan = Color3.fromRGB(40, 190, 220),
	Purple = Color3.fromRGB(150, 100, 240),
	Yellow = Color3.fromRGB(250, 200, 40),
	Teal = Color3.fromRGB(30, 200, 170),
	Lime = Color3.fromRGB(140, 210, 50),
	White = Color3.fromRGB(235, 235, 245),
}
local PRESET_NAMES = { "Blurple", "Red", "Green", "Pink", "Orange", "Cyan", "Purple", "Yellow", "Teal", "Lime", "White" }

local THEMES = {
	Dark = THEME,
	Midnight = {
		Background = Color3.fromRGB(8, 10, 24), Panel = Color3.fromRGB(14, 18, 38), Element = Color3.fromRGB(22, 28, 54),
		ElementHover = Color3.fromRGB(32, 40, 74), Track = Color3.fromRGB(48, 58, 100), Text = Color3.fromRGB(235, 240, 255),
		SubText = Color3.fromRGB(140, 155, 200), Border = Color3.fromRGB(50, 62, 110), Accent = Color3.fromRGB(99, 132, 255),
		Online = THEME.Online,
	},
	Ocean = {
		Background = Color3.fromRGB(8, 22, 30), Panel = Color3.fromRGB(12, 32, 44), Element = Color3.fromRGB(18, 46, 62),
		ElementHover = Color3.fromRGB(26, 62, 82), Track = Color3.fromRGB(40, 84, 108), Text = Color3.fromRGB(230, 248, 252),
		SubText = Color3.fromRGB(130, 175, 190), Border = Color3.fromRGB(40, 90, 112), Accent = Color3.fromRGB(32, 190, 220),
		Online = THEME.Online,
	},
	Rose = {
		Background = Color3.fromRGB(24, 12, 18), Panel = Color3.fromRGB(34, 18, 26), Element = Color3.fromRGB(48, 26, 38),
		ElementHover = Color3.fromRGB(64, 36, 50), Track = Color3.fromRGB(92, 52, 72), Text = Color3.fromRGB(255, 240, 246),
		SubText = Color3.fromRGB(190, 140, 160), Border = Color3.fromRGB(100, 56, 76), Accent = Color3.fromRGB(240, 90, 150),
		Online = THEME.Online,
	},
	Forest = {
		Background = Color3.fromRGB(10, 20, 14), Panel = Color3.fromRGB(15, 29, 20), Element = Color3.fromRGB(22, 42, 30),
		ElementHover = Color3.fromRGB(30, 58, 42), Track = Color3.fromRGB(48, 84, 62), Text = Color3.fromRGB(236, 250, 240),
		SubText = Color3.fromRGB(140, 180, 152), Border = Color3.fromRGB(50, 88, 64), Accent = Color3.fromRGB(70, 200, 110),
		Online = THEME.Online,
	},
	Amoled = {
		Background = Color3.fromRGB(0, 0, 0), Panel = Color3.fromRGB(10, 10, 12), Element = Color3.fromRGB(20, 20, 24),
		ElementHover = Color3.fromRGB(32, 32, 38), Track = Color3.fromRGB(52, 52, 62), Text = Color3.fromRGB(245, 245, 250),
		SubText = Color3.fromRGB(140, 140, 155), Border = Color3.fromRGB(40, 40, 50), Accent = Color3.fromRGB(88, 101, 242),
		Online = THEME.Online,
	},
	Light = {
		Background = Color3.fromRGB(240, 241, 246), Panel = Color3.fromRGB(228, 230, 238), Element = Color3.fromRGB(250, 250, 253),
		ElementHover = Color3.fromRGB(234, 236, 246), Track = Color3.fromRGB(200, 204, 218), Text = Color3.fromRGB(28, 30, 40),
		SubText = Color3.fromRGB(100, 106, 128), Border = Color3.fromRGB(190, 194, 210), Accent = Color3.fromRGB(88, 101, 242),
		Online = THEME.Online,
	},
}
-- builds a full theme from one hue: every surface is a step of the same tint
local function makeTheme(h, s, accent, light)
	local function c(sat, v)
		return Color3.fromHSV(h, math.clamp(sat, 0, 1), v)
	end
	if light then
		return {
			Background = c(s * 0.5, 0.96), Panel = c(s * 0.8, 0.92), Element = c(s * 0.25, 0.995),
			ElementHover = c(s * 0.7, 0.95), Track = c(s * 1.1, 0.82), Text = c(0.35, 0.14),
			SubText = c(0.2, 0.45), Border = c(s, 0.78), Accent = accent, Online = THEME.Online,
		}
	end
	return {
		Background = c(s, 0.07), Panel = c(s, 0.11), Element = c(s, 0.16), ElementHover = c(s, 0.22),
		Track = c(s * 0.9, 0.32), Text = c(0.05, 0.98), SubText = c(0.22, 0.72), Border = c(s * 0.9, 0.34),
		Accent = accent, Online = THEME.Online,
	}
end

THEMES.Slate = makeTheme(0.60, 0.12, Color3.fromRGB(120, 150, 200))
THEMES.Nord = makeTheme(0.60, 0.35, Color3.fromRGB(136, 192, 208))
THEMES.Dracula = makeTheme(0.70, 0.45, Color3.fromRGB(255, 121, 198))
THEMES.Cyberpunk = makeTheme(0.83, 0.75, Color3.fromRGB(0, 240, 255))
THEMES.Crimson = makeTheme(0.99, 0.65, Color3.fromRGB(230, 57, 70))
THEMES.Sunset = makeTheme(0.03, 0.60, Color3.fromRGB(255, 138, 76))
THEMES.Gold = makeTheme(0.12, 0.55, Color3.fromRGB(240, 185, 40))
THEMES.Coffee = makeTheme(0.07, 0.45, Color3.fromRGB(205, 150, 100))
THEMES.Mint = makeTheme(0.45, 0.60, Color3.fromRGB(60, 220, 170))
THEMES.Lavender = makeTheme(0.74, 0.50, Color3.fromRGB(167, 139, 250))
THEMES.Sakura = makeTheme(0.95, 0.20, Color3.fromRGB(240, 100, 150), true)
THEMES.Ice = makeTheme(0.55, 0.25, Color3.fromRGB(40, 150, 230), true)
THEMES.Matcha = makeTheme(0.28, 0.22, Color3.fromRGB(90, 170, 70), true)
THEMES.Sunrise = makeTheme(0.08, 0.25, Color3.fromRGB(250, 130, 50), true)

local THEME_NAMES = {
	"Dark", "Midnight", "Ocean", "Rose", "Forest", "Amoled", "Slate", "Nord", "Dracula", "Cyberpunk", "Crimson",
	"Sunset", "Gold", "Coffee", "Mint", "Lavender", "Light", "Sakura", "Ice", "Matcha", "Sunrise",
}
local THEME_KEYS = { "Background", "Panel", "Element", "ElementHover", "Track", "Text", "SubText", "Border" }
local ActiveTheme = THEME

local WHITE = Color3.new(1, 1, 1)

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------

local function global(name)
	local ok, env = pcall(function()
		return getgenv()
	end)
	if not ok or type(env) ~= "table" then
		ok, env = pcall(getfenv)
	end
	if ok and type(env) == "table" then
		return env[name]
	end
	return nil
end

local function new(class, props, children)
	local inst = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do
		inst[k] = v
	end
	if children then
		for _, c in ipairs(children) do
			c.Parent = inst
		end
	end
	inst.Parent = parent
	return inst
end

-- every running tween remembers where it is heading, so a theme change can retarget it
local Goals = setmetatable({}, { __mode = "k" })
local Running = setmetatable({}, { __mode = "k" })

local function tween(inst, props, t, style, dir)
	local tw = TweenService:Create(
		inst,
		TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	local goals, running = Goals[inst], Running[inst]
	if not goals then
		goals, running = {}, {}
		Goals[inst], Running[inst] = goals, running
	end
	for k, v in pairs(props) do
		goals[k], running[k] = v, tw
	end
	tw.Completed:Connect(function()
		for k in pairs(props) do
			if running[k] == tw then
				running[k], goals[k] = nil, nil
			end
		end
	end)
	tw:Play()
	return tw
end

-- sets a property right now and stops any tween that was still heading to the old value
local function settle(inst, prop, value)
	local running, goals = Running[inst], Goals[inst]
	local tw = running and running[prop]
	if tw then
		tw:Cancel()
		for k, other in pairs(running) do
			if other == tw then
				local goal = goals[k]
				running[k], goals[k] = nil, nil
				if k ~= prop and goal ~= nil then
					pcall(function()
						inst[k] = goal
					end)
				end
			end
		end
	end
	inst[prop] = value
end

local function corner(parent, r)
	return new("UICorner", { CornerRadius = UDim.new(0, r), Parent = parent })
end

local function stroke(parent, color, transparency, thickness)
	return new("UIStroke", {
		Color = color,
		Transparency = transparency or 0,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

local function padding(parent, t, b, l, r)
	if b == nil then
		b, l, r = t, t, t
	end
	return new("UIPadding", {
		PaddingTop = UDim.new(0, t),
		PaddingBottom = UDim.new(0, b),
		PaddingLeft = UDim.new(0, l),
		PaddingRight = UDim.new(0, r),
		Parent = parent,
	})
end

local function list(parent, gap, horizontal)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		Parent = parent,
	})
end

local function label(props)
	props.BackgroundTransparency = 1
	props.BorderSizePixel = 0
	props.Font = props.Font or Enum.Font.Gotham
	props.TextSize = props.TextSize or 15
	props.TextColor3 = props.TextColor3 or ActiveTheme.Text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return new("TextLabel", props)
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
end

local function fire(cb, ...)
	if cb then
		task.spawn(cb, ...)
	end
end

-- icons ---------------------------------------------------------------
local IconSet = nil
local IconHigh = true

local function setIcon(img, icon)
	if icon == nil or icon == "" then
		img.Visible = false
		return false
	end
	local name = tostring(icon)
	local data = IconSet and IconSet.Get and IconSet.Get(name, IconHigh)
	if data then
		img.Image = data.Image
		img.ImageRectSize = data.RectSize
		img.ImageRectOffset = data.RectOffset
		img.Visible = true
		return true
	end
	local id = name
	if name:find("^%d+$") then
		id = "rbxassetid://" .. name
	end
	if id:find("^rbxassetid://") or id:find("^rbxthumb://") or id:find("^rbxasset://") then
		img.Image = id
		img.ImageRectSize = Vector2.new(0, 0)
		img.ImageRectOffset = Vector2.new(0, 0)
		img.Visible = true
		return true
	end
	img.Visible = false
	return false
end

local function newIcon(parent, icon, size, color)
	local img = new("ImageLabel", {
		Parent = parent, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1,
		BorderSizePixel = 0, ImageColor3 = color or WHITE,
	})
	setIcon(img, icon)
	return img
end

-- custom rounded scrollbar (fades out when idle) ------------------------
local function makeScrollbar(win, scroll)
	-- Roblox still draws a thin gray bar at thickness 0 on some devices, so hide the native one completely
	scroll.ScrollBarThickness = 0
	scroll.ScrollBarImageTransparency = 1
	scroll.TopImage, scroll.MidImage, scroll.BottomImage = "", "", ""
	local track = new("Frame", {
		Parent = scroll.Parent,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(
			scroll.Position.X.Scale + scroll.Size.X.Scale, scroll.Position.X.Offset + scroll.Size.X.Offset - 3,
			scroll.Position.Y.Scale, scroll.Position.Y.Offset + 6
		),
		Size = UDim2.new(0, 5, scroll.Size.Y.Scale, scroll.Size.Y.Offset - 12),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Visible = scroll.Visible,
	})
	local thumb = new("Frame", {
		Parent = track, Size = UDim2.fromScale(1, 0.3), BackgroundTransparency = 1, BorderSizePixel = 0,
		ZIndex = 11,
	})
	corner(thumb, 999)
	win:_accent(thumb, "BackgroundColor3")
	local token = 0
	local function update(flash)
		local sc = (win._scale and win._scale.Scale) or 1
		local canvas = scroll.AbsoluteCanvasSize.Y / sc
		local view = scroll.AbsoluteWindowSize.Y / sc
		if canvas <= view + 1 then
			thumb.Visible = false
			return
		end
		thumb.Visible = true
		local frac = math.clamp(view / canvas, 0.08, 1)
		local p = math.clamp(scroll.CanvasPosition.Y / (canvas - view), 0, 1)
		thumb.Size = UDim2.new(1, 0, frac, 0)
		thumb.Position = UDim2.new(0, 0, (1 - frac) * p, 0)
		if flash then
			token += 1
			local mine = token
			tween(thumb, { BackgroundTransparency = 0.2 }, 0.12)
			task.delay(0.9, function()
				if token == mine and thumb.Parent then
					tween(thumb, { BackgroundTransparency = 1 }, 0.35)
				end
			end)
		end
	end
	for _, prop in ipairs({ "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" }) do
		pcall(function()
			scroll:GetPropertyChangedSignal(prop):Connect(function()
				update(prop == "CanvasPosition")
			end)
		end)
	end
	scroll:GetPropertyChangedSignal("Visible"):Connect(function()
		track.Visible = scroll.Visible
	end)
	update(false)
end

local function copyText(text)
	local fn = global("setclipboard") or global("toclipboard") or global("set_clipboard")
	if not fn then
		local c = global("Clipboard")
		if type(c) == "table" and c.set then
			fn = c.set
		end
	end
	if fn then
		local ok = pcall(fn, text)
		return ok
	end
	return false
end

local function getGuiParent()
	local hui = global("gethui")
	if hui then
		local ok, r = pcall(hui)
		if ok and r then
			return r
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function commas(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	out = out:gsub("^,", "")
	return out
end

local function countUp(lbl, target, suffix)
	task.spawn(function()
		local steps = 24
		for i = 1, steps do
			if not lbl.Parent then
				return
			end
			local e = 1 - (1 - i / steps) ^ 3
			lbl.Text = commas(target * e) .. suffix
			task.wait(0.02)
		end
		if lbl.Parent then
			lbl.Text = commas(target) .. suffix
		end
	end)
end

-- drag helper: moves `target` when dragging `handle`; calls onTap if it was only a tap
local function makeDraggable(win, handle, target, onDrag, onTap, onRelease)
	local dragging, moved = false, false
	local dragStart, startPos
	handle.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging, moved = true, false
			dragStart, startPos = input.Position, target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if not moved then
						if onTap then
							onTap()
						end
					elseif onRelease then
						onRelease()
					end
				end
			end)
		end
	end)
	win:_connect(UserInputService.InputChanged, function(input)
		if dragging and isMove(input) then
			local delta = input.Position - dragStart
			if delta.Magnitude > 8 then
				moved = true
			end
			if moved then
				target.Position = UDim2.new(
					startPos.X.Scale, startPos.X.Offset + delta.X,
					startPos.Y.Scale, startPos.Y.Offset + delta.Y
				)
				if onDrag then
					onDrag(target.Position)
				end
			end
		end
	end)
end

-- generic slider (used by Slider and ColorPicker)
local function buildSlider(win, page, parent, cfg)
	local th = win.Theme
	local min, max = cfg.Min, cfg.Max
	local inc = cfg.Increment or 0
	local res = {}

	local hit = new("TextButton", {
		Parent = parent,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = cfg.LayoutOrder or 3,
	})
	local track = new("Frame", {
		Parent = hit,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.new(1, -24, 0, 9),
		BackgroundColor3 = cfg.TrackColor or th.Track,
		BorderSizePixel = 0,
	})
	corner(track, 999)
	if cfg.Gradient then
		res.Gradient = new("UIGradient", { Color = cfg.Gradient, Parent = track })
	end

	local fill
	if not cfg.NoFill then
		fill = new("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 })
		corner(fill, 999)
		win:_accent(fill, "BackgroundColor3")
	end

	local knob = new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
	corner(knob, 999)
	stroke(knob, Color3.new(0, 0, 0), 0.6, 1)

	local value = math.clamp(cfg.Default or min, min, max)

	local function render()
		local a = (max > min) and (value - min) / (max - min) or 0
		a = math.clamp(a, 0, 1)
		if fill then
			fill.Size = UDim2.fromScale(a, 1)
		end
		knob.Position = UDim2.fromScale(a, 0.5)
	end

	local function setValue(v, silent)
		v = math.clamp(v, min, max)
		if inc > 0 then
			v = math.clamp(math.floor((v - min) / inc + 0.5) * inc + min, min, max)
			v = math.round(v * 10000) / 10000
		end
		local changed = v ~= value
		value = v
		render()
		if changed and not silent and cfg.OnChange then
			cfg.OnChange(v)
		end
	end

	local dragging, pending, active = false, false, false
	local startPos
	local function fromInput(input)
		local w = track.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local a = math.clamp((input.Position.X - track.AbsolutePosition.X) / w, 0, 1)
		setValue(min + (max - min) * a)
	end

	hit.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		active = true
		startPos = input.Position
		tween(knob, { Size = UDim2.fromOffset(28, 28) }, 0.12)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			page.ScrollingEnabled = false
			fromInput(input)
		else
			-- touch: wait to see if the finger goes sideways (slider) or up/down (scroll the page)
			pending = true
		end
	end)
	win:_connect(UserInputService.InputChanged, function(input)
		if not active or not isMove(input) then
			return
		end
		if dragging then
			fromInput(input)
		elseif pending then
			local d = input.Position - startPos
			if math.abs(d.X) > 8 or math.abs(d.Y) > 8 then
				if math.abs(d.X) > math.abs(d.Y) then
					pending, dragging = false, true
					page.ScrollingEnabled = false
					fromInput(input)
				else
					pending, active = false, false
					tween(knob, { Size = UDim2.fromOffset(22, 22) }, 0.12)
				end
			end
		end
	end)
	win:_connect(UserInputService.InputEnded, function(input)
		if not active or not isPress(input) then
			return
		end
		if pending then
			fromInput(input)
		end
		if dragging then
			page.ScrollingEnabled = true
		end
		dragging, pending, active = false, false, false
		tween(knob, { Size = UDim2.fromOffset(22, 22) }, 0.12)
	end)

	render()
	res.Set = setValue
	res.Get = function()
		return value
	end
	return res
end

----------------------------------------------------------------------
-- classes
----------------------------------------------------------------------

local Library = {}
Library.Version = "4.3"
Library.Themes = THEME_NAMES
Library.IconsUrl = "https://raw.githubusercontent.com/yhmani76-ux/Larp/refs/heads/main/Icons.lua"

function Library:SetIcons(set)
	Library._icons = set
end
local Window = {}
Window.__index = Window
local Tab = {}
Tab.__index = Tab

function Window:_connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(self._conns, c)
	return c
end

function Window:_onAccent(fn, owner)
	table.insert(self._accentFns, fn)
	if owner then
		self._accentOwner[fn] = owner
	end
	fn(self.Theme.Accent)
end

function Window:_accent(inst, prop)
	self:_onAccent(function(c)
		inst[prop] = c
	end, inst)
end

-- runs every accent callback; the ones that belong to destroyed elements (closed popups ...) are dropped
function Window:_runAccent(color)
	for i = #self._accentFns, 1, -1 do
		local fn = self._accentFns[i]
		local owner = self._accentOwner[fn]
		if owner and not owner:IsDescendantOf(self.Gui) then
			table.remove(self._accentFns, i)
			self._accentOwner[fn] = nil
		else
			fn(color)
		end
	end
end

function Window:SetAccent(color)
	self.Theme.Accent = color
	self:_runAccent(color)
end

-- scales the whole window (text included); returns the size that really fits the screen
function Window:SetSizeMul(n)
	self.SizeMul = math.clamp(tonumber(n) or 1, 0.5, 2)
	self:_updateScale()
	return self._effMul
end

-- runs `fn` every time the window size or scale is recalculated
function Window:_onLayout(fn)
	table.insert(self._layoutFns, fn)
	fn()
end

function Window:SetTransparency(a)
	self.BaseTransparency = a
	if self.IsOpen then
		tween(self._main, { GroupTransparency = a }, 0.2)
	end
end

function Window:SetFloatingButton(on)
	self._fab.Visible = on
end

function Window:SetToggleImage(img)
	local has = img ~= nil and tostring(img) ~= "" and setIcon(self._fabImage, img)
	if not has then
		self._fabImage.Visible = false
	end
	self._fabBars.Visible = not has
	self._fab.BackgroundTransparency = has and 1 or 0
	self._fabStroke.Transparency = has and 0.45 or 0.7
end

function Window:SetToggleSize(n)
	self._fabSize = n
	self._fab.Size = UDim2.fromOffset(n, n)
	for i, bar in ipairs(self._fabBarList) do
		bar.Size = UDim2.fromOffset(n * 0.43, math.max(3, n * 0.065))
		bar.Position = UDim2.new(0.5, 0, 0.5, (i - 2) * n * 0.15)
	end
end

local COLOR_PROPS = {
	Frame = { "BackgroundColor3" },
	CanvasGroup = { "BackgroundColor3" },
	ScrollingFrame = { "BackgroundColor3" },
	TextLabel = { "BackgroundColor3", "TextColor3" },
	TextButton = { "BackgroundColor3", "TextColor3" },
	TextBox = { "BackgroundColor3", "TextColor3", "PlaceholderColor3" },
	ImageLabel = { "BackgroundColor3", "ImageColor3" },
	ImageButton = { "BackgroundColor3", "ImageColor3" },
	UIStroke = { "Color" },
}

-- swaps every surface color of the live UI to another theme (accent is separate)
function Window:SetTheme(t)
	local def = type(t) == "table" and t or THEMES[t]
	if not def then
		return false
	end
	local old = {}
	for _, k in ipairs(THEME_KEYS) do
		old[k] = self.Theme[k]
	end
	for _, k in ipairs(THEME_KEYS) do
		if def[k] then
			self.Theme[k] = def[k]
		end
	end
	ActiveTheme = self.Theme
	local pairsList = {}
	for _, k in ipairs(THEME_KEYS) do
		if old[k] ~= self.Theme[k] then
			table.insert(pairsList, { old[k], self.Theme[k] })
		end
	end
	-- a color that is mid-tween counts as the color it is heading to, so nothing is missed or reverted
	for _, d in ipairs(self.Gui:GetDescendants()) do
		local props = COLOR_PROPS[d.ClassName] or (d:IsA("GuiObject") and COLOR_PROPS.Frame)
		if props then
			local goals = Goals[d]
			for _, prop in ipairs(props) do
				local eff = (goals and goals[prop]) or d[prop]
				for _, pr in ipairs(pairsList) do
					if eff == pr[1] then
						settle(d, prop, pr[2])
						break
					end
				end
			end
		end
	end
	self.ThemeName = type(t) == "string" and t or "Custom"
	-- gradients and other accent-derived parts depend on the surface colors too
	self:_runAccent(self.Theme.Accent)
	return true
end

function Window:_homePos()
	return UDim2.new(0.5, 0, 0.5, (self._inset or 0) / 2)
end

function Window:ResetWindow()
	self.SizeMul = 1
	self._frame = self._baseSize
	self._restPos = self:_homePos()
	self._main.Position = self._restPos
	self:_updateScale()
end

local MIN_W, MIN_H = 560, 320

-- sidebar width follows the window width, text never shrinks
function Window:_applyLayout()
	if not self._sidebar then
		return
	end
	local w = self._main.Size.X.Offset
	local sideW = math.clamp(math.floor(w * 0.27), 150, 214)
	self._sidebar.Size = UDim2.new(0, sideW, 1, -56)
	self._pages.Position = UDim2.fromOffset(sideW, 56)
	self._pages.Size = UDim2.new(1, -sideW, 1, -56)
end

function Window:_updateScale()
	local vp = self.Gui.AbsoluteSize
	local base = self._baseSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	local availY = vp.Y - (self._inset or 0)
	if availY < 100 then
		return
	end
	-- base fit: the design size fills the screen; text stays readable (never below 0.85) so the frame shrinks instead
	local fit = math.clamp(math.min(vp.X * 0.96 / base.X, availY * 0.95 / base.Y), 0.85, 1.6)
	-- biggest scale at which the smallest usable window still fits the screen: the size slider can never overflow
	local cap = math.max(0.5, math.min(vp.X * 0.98 / MIN_W, availY * 0.97 / MIN_H))
	local sc = math.clamp(fit * self.SizeMul, 0.5, cap)
	sc = math.floor(sc * 100 + 0.5) / 100
	self._effMul = sc / fit
	self._targetScale = sc
	self._scale.Scale = sc
	local f = self._frame
	local w = math.min(f.X, vp.X * 0.98 / sc)
	local h = math.min(f.Y, availY * 0.97 / sc)
	self._main.Size = UDim2.fromOffset(w, h)
	self:_applyLayout()
	-- popups follow the screen width
	if self._toasts then
		self._toasts.Size = UDim2.fromOffset(math.min(self._toastW, vp.X - 28), 0)
	end
	for _, fn in ipairs(self._layoutFns) do
		fn()
	end
end

function Window:Show()
	if self.IsOpen then
		return
	end
	self.IsOpen = true
	self._token += 1
	local main = self._main
	local sc = self._targetScale or self._scale.Scale
	main.Visible = true
	main.GroupTransparency = 1
	main.Position = self._restPos + UDim2.fromOffset(0, 26)
	self._scale.Scale = sc * 0.86
	tween(main, { GroupTransparency = self.BaseTransparency, Position = self._restPos }, 0.3, Enum.EasingStyle.Quint)
	tween(self._scale, { Scale = sc }, 0.4, Enum.EasingStyle.Back)
	tween(self._fabBars, { Rotation = 90 }, 0.3, Enum.EasingStyle.Back)
	self:_applyBlur()
end

function Window:Hide()
	if not self.IsOpen then
		return
	end
	self.IsOpen = false
	self._token += 1
	local token = self._token
	local main = self._main
	local sc = self._targetScale or self._scale.Scale
	tween(main, { GroupTransparency = 1, Position = self._restPos + UDim2.fromOffset(0, 26) }, 0.22)
	tween(self._scale, { Scale = sc * 0.9 }, 0.22)
	tween(self._fabBars, { Rotation = 0 }, 0.3, Enum.EasingStyle.Back)
	self:_applyBlur()
	task.delay(0.24, function()
		if self._token == token and main.Parent then
			main.Visible = false
			main.Position = self._restPos
			self._scale.Scale = self._targetScale or sc
		end
	end)
end

function Window:_applyBlur()
	if self._blur then
		tween(self._blur, { Size = (self.BlurEnabled and self.IsOpen) and 18 or 0 }, 0.3)
	end
end

function Window:SetBlur(on)
	self.BlurEnabled = on
	self:_applyBlur()
end

function Window:Toggle()
	if self.IsOpen then
		self:Hide()
	else
		self:Show()
	end
end

function Window:Destroy()
	for _, c in ipairs(self._conns) do
		c:Disconnect()
	end
	if self._blur then
		self._blur:Destroy()
	end
	self.Gui:Destroy()
end

-- notification corners: they stack up from the edge and slide in from the side (or from above / below)
local NOTIFY_POS = {
	BottomRight = { anchor = Vector2.new(1, 1), x = -14, side = 1, slideY = 0, bottom = true, h = Enum.HorizontalAlignment.Right },
	TopRight = { anchor = Vector2.new(1, 0), x = -14, side = 1, slideY = 0, bottom = false, h = Enum.HorizontalAlignment.Right },
	BottomLeft = { anchor = Vector2.new(0, 1), x = 14, side = -1, slideY = 0, bottom = true, h = Enum.HorizontalAlignment.Left },
	TopLeft = { anchor = Vector2.new(0, 0), x = 14, side = -1, slideY = 0, bottom = false, h = Enum.HorizontalAlignment.Left },
	BottomCenter = { anchor = Vector2.new(0.5, 1), x = 0, side = 0, slideY = 1, bottom = true, h = Enum.HorizontalAlignment.Center },
	TopCenter = { anchor = Vector2.new(0.5, 0), x = 0, side = 0, slideY = -1, bottom = false, h = Enum.HorizontalAlignment.Center },
}

function Window:SetNotifyPosition(name)
	local cfg = NOTIFY_POS[name] or NOTIFY_POS.BottomRight
	self.NotifyPosition = NOTIFY_POS[name] and name or "BottomRight"
	self._notifyCfg = cfg
	local t = self._toasts
	t.AnchorPoint = cfg.anchor
	local xScale = cfg.anchor.X
	if cfg.bottom then
		t.Position = UDim2.new(xScale, cfg.x, 1, -14)
	else
		t.Position = UDim2.new(xScale, cfg.x, 0, (self._inset or 0) + 8)
	end
	self._toastLayout.HorizontalAlignment = cfg.h
	self._toastLayout.VerticalAlignment = cfg.bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top
end

-- shows queued popups as soon as there is room
function Window:_pump()
	while #self._toastActive < self.MaxNotifications and #self._toastQueue > 0 do
		local ticket = table.remove(self._toastQueue, 1)
		ticket.queued = false
		self:_toast(ticket.o, ticket.handle)
	end
end

function Window:ClearNotifications()
	self._toastQueue = {}
	for _, t in ipairs({ table.unpack(self._toastActive) }) do
		t.dismiss()
	end
end

-- Notify({ Title, Content, Duration (0 = stays until tapped), Type = "info"|"success"|"error"|"warning", Icon,
--          Buttons = { { Text, Callback, Close = true } }, Progress = 0..1, Stack = true, Dismissable = true })
-- returns { Dismiss, Update({ Title, Content, Progress }), SetProgress(0..1) }
function Window:Notify(o)
	if type(o) == "string" then
		o = { Title = o }
	end
	o = o or {}
	-- the same popup again = bump the counter instead of piling up copies
	if o.Stack ~= false and o.Progress == nil and not o.Buttons then
		local key = (o.Type or "info") .. "|" .. tostring(o.Title) .. "|" .. tostring(o.Content)
		for _, t in ipairs(self._toastActive) do
			if t.key == key then
				t.bump()
				return t.handle
			end
		end
	end
	local handle = {}
	if #self._toastActive >= self.MaxNotifications then
		local ticket = { o = o, handle = handle, queued = true }
		function handle.Dismiss()
			if ticket.queued then
				ticket.queued = false
				local i = table.find(self._toastQueue, ticket)
				if i then
					table.remove(self._toastQueue, i)
				end
			end
		end
		function handle.Update(p)
			for k, v in pairs(p or {}) do
				o[k] = v
			end
		end
		function handle.SetProgress(p)
			o.Progress = p
		end
		table.insert(self._toastQueue, ticket)
		return handle
	end
	return self:_toast(o, handle)
end

function Window:_toast(o, handle)
	local th = self.Theme
	local cfg = self._notifyCfg
	local W = self._toasts.Size.X.Offset
	local kind = o.Type or "info"
	local color = TYPE_COLORS[kind] -- info has no color of its own: it follows the accent
	local tint = color or th.Accent
	local dur = o.Duration
	if dur == nil then
		dur = o.Progress ~= nil and 0 or 4
	end
	self._toastCount += 1

	local entry = { key = kind .. "|" .. tostring(o.Title) .. "|" .. tostring(o.Content), handle = handle }
	table.insert(self._toastActive, entry)

	local wrap = new("Frame", {
		Parent = self._toasts, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = cfg.bottom and self._toastCount or -self._toastCount,
	})
	local offscreen = UDim2.fromOffset(cfg.side * (W + 50), cfg.slideY * 120)
	local toast = new("CanvasGroup", {
		Parent = wrap, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Panel, BorderSizePixel = 0, GroupTransparency = 1, Position = offscreen,
	})
	corner(toast, 14)
	local edge = stroke(toast, tint, 0.55, 1)
	local pulse = new("UIScale", { Parent = toast })
	if not color then
		self:_accent(edge, "Color")
	end

	-- the tap layer sits under the content so buttons on the popup keep working
	local tap = new("TextButton", {
		Parent = toast, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "",
		AutoButtonColor = false, ZIndex = 1,
	})
	local strip = new("Frame", {
		Parent = toast, Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = tint, BorderSizePixel = 0, ZIndex = 3,
	})
	if not color then
		self:_accent(strip, "BackgroundColor3")
	end

	local body = new("Frame", {
		Parent = toast, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, ZIndex = 2,
	})
	padding(body, 14, 18, 20, 16)
	list(body, 12, true)

	local badge = new("Frame", {
		Parent = body, Size = UDim2.fromOffset(38, 38), BackgroundColor3 = tint,
		BackgroundTransparency = 0.8, BorderSizePixel = 0, LayoutOrder = 1,
	})
	corner(badge, 999)
	local ic = newIcon(badge, o.Icon or TYPE_ICONS[kind] or TYPE_ICONS.info, 22, tint)
	ic.AnchorPoint = Vector2.new(0.5, 0.5)
	ic.Position = UDim2.fromScale(0.5, 0.5)
	local glyph
	if not ic.Visible then
		glyph = label({
			Parent = badge, Size = UDim2.fromScale(1, 1), Text = TYPE_GLYPH[kind] or "i",
			Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = tint,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
	if not color then
		self:_accent(badge, "BackgroundColor3")
		self:_accent(ic, "ImageColor3")
		if glyph then
			self:_accent(glyph, "TextColor3")
		end
	end

	local col = new("Frame", {
		Parent = body, Size = UDim2.new(1, -50, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2,
	})
	list(col, 3)
	local titleLbl = label({
		Parent = col, Size = UDim2.new(1, -34, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Text = o.Title or "Notice", Font = Enum.Font.GothamBold, TextSize = 16, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 1,
	})
	local contentLbl = label({
		Parent = col, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Text = o.Content or "", TextColor3 = th.SubText, TextSize = 14, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2, Visible = (o.Content or "") ~= "",
	})

	-- action buttons: the first one is filled, the rest are quiet
	local dead, remaining, total, held, hover = false, dur, dur, false, false
	local dismiss
	if type(o.Buttons) == "table" and #o.Buttons > 0 then
		local rowB = new("Frame", {
			Parent = col, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, LayoutOrder = 3,
		})
		padding(rowB, 8, 0, 0, 0)
		list(rowB, 8, true).Wraps = true
		for i, b in ipairs(o.Buttons) do
			local primary = i == 1
			local btn = new("TextButton", {
				Parent = rowB, Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = primary and tint or th.Element, Text = b.Text or "OK",
				TextColor3 = primary and WHITE or th.Text, Font = Enum.Font.GothamBold, TextSize = 14,
				AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
			})
			corner(btn, 9)
			padding(btn, 0, 0, 14, 14)
			if primary and not color then
				self:_accent(btn, "BackgroundColor3")
			end
			btn.Activated:Connect(function()
				fire(b.Callback)
				if b.Close ~= false then
					dismiss()
				end
			end)
		end
	end

	-- counter for stacked duplicates
	local counter = label({
		Parent = toast, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = "x2", TextSize = 12,
		Font = Enum.Font.GothamBold, BackgroundTransparency = 0, BackgroundColor3 = th.Element,
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Visible = false,
	})
	corner(counter, 999)
	padding(counter, 0, 0, 9, 9)

	-- timer / progress bar along the bottom edge
	local bar
	if dur > 0 or o.Progress ~= nil then
		local barBG = new("Frame", {
			Parent = toast, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 4), BackgroundTransparency = 1, ZIndex = 3,
		})
		bar = new("Frame", {
			Parent = barBG, Size = UDim2.fromScale(o.Progress and math.clamp(o.Progress, 0, 1) or 1, 1),
			BackgroundColor3 = tint, BorderSizePixel = 0, ZIndex = 3,
		})
		if not color then
			self:_accent(bar, "BackgroundColor3")
		end
	end

	function dismiss(dirX)
		if dead then
			return
		end
		dead = true
		local i = table.find(self._toastActive, entry)
		if i then
			table.remove(self._toastActive, i)
		end
		self:_pump()
		local out = dirX and UDim2.fromOffset(dirX * (W + 50), 0) or offscreen
		local tw = tween(toast, { Position = out, GroupTransparency = 1 }, 0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		tw.Completed:Connect(function()
			if not wrap.Parent then
				return
			end
			local h = wrap.AbsoluteSize.Y
			wrap.AutomaticSize = Enum.AutomaticSize.None
			wrap.Size = UDim2.new(1, 0, 0, h)
			tween(wrap, { Size = UDim2.new(1, 0, 0, 0) }, 0.2).Completed:Connect(function()
				wrap:Destroy()
			end)
		end)
	end
	entry.dismiss = dismiss

	local count = 1
	function entry.bump()
		count += 1
		counter.Text = "x" .. count
		counter.Visible = true
		remaining = total
		tween(pulse, { Scale = 1.05 }, 0.08).Completed:Connect(function()
			tween(pulse, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		end)
	end

	-- timer: pauses while a finger / mouse is on the popup
	if dur > 0 then
		task.spawn(function()
			while not dead do
				local dt = task.wait()
				if dead then
					break
				end
				if not (held or hover) then
					remaining -= dt
					bar.Size = UDim2.fromScale(math.max(remaining, 0) / total, 1)
					if remaining <= 0 then
						dismiss()
						break
					end
				end
			end
		end)
	end

	local function setProgress(p)
		o.Progress = p
		if bar then
			tween(bar, { Size = UDim2.fromScale(math.clamp(p, 0, 1), 1) }, 0.25, Enum.EasingStyle.Quint)
		end
		if p >= 1 and dur == 0 then
			task.delay(1.4, dismiss)
		end
	end

	handle.Dismiss = function()
		dismiss()
	end
	handle.SetProgress = setProgress
	function handle.Update(p)
		p = p or {}
		if p.Title then
			titleLbl.Text = p.Title
		end
		if p.Content then
			contentLbl.Text = p.Content
			contentLbl.Visible = p.Content ~= ""
		end
		if p.Progress ~= nil then
			setProgress(p.Progress)
		end
	end
	if o.Progress ~= nil and o.Progress >= 1 and dur == 0 then
		task.delay(1.4, dismiss)
	end

	-- tap closes it, swipe sideways throws it away, holding it pauses the timer
	tap.MouseEnter:Connect(function()
		hover = true
	end)
	tap.MouseLeave:Connect(function()
		hover = false
	end)
	tap.InputBegan:Connect(function(input)
		if not isPress(input) then
			return
		end
		held = true
		local startX = input.Position.X
		local dx, swiping = 0, false
		local conn
		conn = UserInputService.InputChanged:Connect(function(ci)
			if not isMove(ci) then
				return
			end
			dx = ci.Position.X - startX
			if math.abs(dx) > 10 then
				swiping = true
			end
			if swiping and not dead then
				toast.Position = UDim2.fromOffset(dx, 0)
				toast.GroupTransparency = math.clamp(math.abs(dx) / (W * 0.9), 0, 0.8)
			end
		end)
		input.Changed:Connect(function()
			if input.UserInputState ~= Enum.UserInputState.End then
				return
			end
			held = false
			conn:Disconnect()
			if dead then
				return
			end
			if swiping then
				if math.abs(dx) > W * 0.3 then
					dismiss(dx > 0 and 1 or -1)
				else
					tween(toast, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, 0.3, Enum.EasingStyle.Back)
				end
			elseif o.Dismissable ~= false then
				dismiss()
			end
		end)
	end)

	tween(toast, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, 0.5, Enum.EasingStyle.Back)
	return handle
end

----------------------------------------------------------------------
-- configs (needs writefile / readfile)
----------------------------------------------------------------------

function Window:_configPath(name)
	return "MobileUILib/" .. self.ConfigFolder .. "/" .. tostring(name) .. ".json"
end

function Window:SaveConfig(name)
	name = (name and name ~= "") and name or "default"
	local writefile = global("writefile")
	if not writefile then
		self:Notify({ Title = "Not supported", Content = "This executor can't save files.", Type = "error" })
		return false
	end
	local data = {}
	for flag, obj in pairs(self.Flags) do
		local ok, v = pcall(obj.Get)
		if ok and v ~= nil then
			if typeof(v) == "Color3" then
				v = { __color = v:ToHex() }
			end
			data[flag] = v
		end
	end
	local makefolder = global("makefolder")
	if makefolder then
		pcall(makefolder, "MobileUILib")
		pcall(makefolder, "MobileUILib/" .. self.ConfigFolder)
	end
	local ok = pcall(function()
		writefile(self:_configPath(name), HttpService:JSONEncode(data))
	end)
	self:Notify({
		Title = ok and "Config saved" or "Save failed",
		Content = ok and name or "Could not write the file.",
		Type = ok and "success" or "error",
	})
	return ok
end

function Window:LoadConfig(name)
	name = (name and name ~= "") and name or "default"
	local readfile, isfile = global("readfile"), global("isfile")
	if not readfile then
		self:Notify({ Title = "Not supported", Content = "This executor can't read files.", Type = "error" })
		return false
	end
	local path = self:_configPath(name)
	if isfile then
		local okf, exists = pcall(isfile, path)
		if okf and not exists then
			self:Notify({ Title = "Config not found", Content = name, Type = "warning" })
			return false
		end
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok or type(data) ~= "table" then
		self:Notify({ Title = "Load failed", Content = "File is missing or broken.", Type = "error" })
		return false
	end
	for flag, v in pairs(data) do
		local obj = self.Flags[flag]
		if obj then
			if type(v) == "table" and v.__color then
				local okc, c = pcall(Color3.fromHex, v.__color)
				v = okc and c or nil
			end
			if v ~= nil then
				pcall(obj.Set, v)
			end
		end
	end
	self:Notify({ Title = "Config loaded", Content = name, Type = "success" })
	return true
end

----------------------------------------------------------------------
-- tabs
----------------------------------------------------------------------

function Window:SelectTab(tab)
	if self._selected == tab then
		return
	end
	local prev = self._selected
	if prev then
		prev:_setSelected(false)
		prev.Page.Visible = false
	end
	self._selected = tab
	tab:_setSelected(true)
	tab.Page.Position = UDim2.fromOffset(0, 18)
	tab.Page.Visible = true
	tween(tab.Page, { Position = UDim2.fromOffset(0, 0) }, 0.28, Enum.EasingStyle.Quint)
end

function Window:AddTabSection(text)
	self._tabOrder += 1
	return label({
		Parent = self._tabList, Size = UDim2.new(1, 0, 0, 26), Text = "   " .. string.upper(text or ""),
		Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = self.Theme.SubText,
		LayoutOrder = self._tabOrder,
	})
end

function Window:AddTab(o)
	if type(o) == "string" then
		o = { Name = o }
	end
	o = o or {}
	local win = self
	local th = self.Theme
	local tab = setmetatable({
		Window = self,
		Name = o.Name or "Tab",
		IsSettings = o.IsSettings,
		_order = 0,
	}, Tab)

	if o.IsSettings then
		tab.Button = self._gearBtn
		self._gearBtn.Activated:Connect(function()
			self:SelectTab(tab)
		end)
	else
		self._tabOrder += 1
		local btn = new("TextButton", {
			Parent = self._tabList,
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = th.Element,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			BorderSizePixel = 0,
			LayoutOrder = self._tabOrder,
		})
		corner(btn, 12)
		tab.Button = btn

		local textX = 18
		if o.Icon then
			tab._icon = newIcon(btn, o.Icon, 24, th.SubText)
			tab._icon.AnchorPoint = Vector2.new(0, 0.5)
			tab._icon.Position = UDim2.new(0, 14, 0.5, 0)
			if tab._icon.Visible then
				textX = 46
			end
		end
		tab._text = label({
			Parent = btn, Position = UDim2.fromOffset(textX, 0), Size = UDim2.new(1, -(textX + 4), 1, 0),
			Text = tab.Name, Font = Enum.Font.GothamMedium, TextSize = 17,
			TextColor3 = th.SubText, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		tab._bar = new("Frame", {
			Parent = btn, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 5, 0.5, 0),
			Size = UDim2.fromOffset(4, 0), BorderSizePixel = 0,
		})
		corner(tab._bar, 4)
		self:_accent(tab._bar, "BackgroundColor3")
		btn.Activated:Connect(function()
			self:SelectTab(tab)
		end)
	end

	tab.Page = new("ScrollingFrame", {
		Parent = self._pages,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	})
	makeScrollbar(self, tab.Page)
	padding(tab.Page, 14, 16, 14, 18)
	list(tab.Page, 10)

	function tab:_setSelected(sel)
		if self.IsSettings then
			tween(win._gearBtn, { BackgroundColor3 = sel and th.Accent or th.Panel }, 0.2)
			tween(win._gearIcon, { ImageColor3 = sel and WHITE or th.SubText }, 0.2)
			return
		end
		tween(self.Button, { BackgroundTransparency = sel and 0 or 1 }, 0.2)
		tween(self._text, { TextColor3 = sel and th.Text or th.SubText }, 0.2)
		if self._icon then
			tween(self._icon, { ImageColor3 = sel and th.Accent or th.SubText }, 0.2)
		end
		tween(self._bar, { Size = UDim2.fromOffset(4, sel and 24 or 0) }, 0.28, Enum.EasingStyle.Back)
	end

	table.insert(self._tabs, tab)
	if not o.IsSettings and not self._firstTab then
		self._firstTab = tab
		self:SelectTab(tab)
	end
	return tab
end

----------------------------------------------------------------------
-- Tab elements
----------------------------------------------------------------------

function Tab:_host()
	return self._parent or self.Page
end

function Tab:_nextOrder()
	self._order += 10
	return self._order
end

function Tab:_flag(o, obj)
	if o.Flag then
		self.Window.Flags[o.Flag] = obj
	end
	return obj
end

-- returns row, top (header strip), title label
function Tab:_row(name, desc, clickable, rightW, icon)
	local th = self.Window.Theme
	local row = new(clickable and "TextButton" or "Frame", {
		Parent = self:_host(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Element,
		BorderSizePixel = 0,
		LayoutOrder = self:_nextOrder(),
	})
	if clickable then
		row.Text = ""
		row.AutoButtonColor = false
		row.InputBegan:Connect(function(i)
			if isPress(i) then
				tween(row, { BackgroundColor3 = th.ElementHover }, 0.1)
			end
		end)
		row.InputEnded:Connect(function(i)
			if isPress(i) then
				tween(row, { BackgroundColor3 = th.Element }, 0.2)
			end
		end)
	end
	corner(row, 12)
	padding(row, 14)
	list(row, 8)

	local top = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = 1,
	})
	local titleX = 0
	if icon then
		local ic = newIcon(top, icon, 24, th.SubText)
		ic.AnchorPoint = Vector2.new(0, 0.5)
		ic.Position = UDim2.new(0, 0, 0.5, 0)
		if ic.Visible then
			titleX = 34
			self.Window:_accent(ic, "ImageColor3")
		end
	end
	local title = label({
		Parent = top, Position = UDim2.fromOffset(titleX, 0),
		Size = UDim2.new(1, -((rightW or 70) + 8 + titleX), 1, 0), Text = name or "",
		Font = Enum.Font.GothamMedium, TextSize = 17, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if desc and desc ~= "" then
		label({
			Parent = row, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Text = desc, TextColor3 = th.SubText, TextSize = 14, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2,
		})
	end
	return row, top, title
end

function Tab:_card()
	local th = self.Window.Theme
	local card = new("Frame", {
		Parent = self:_host(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Element,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = self:_nextOrder(),
	})
	corner(card, 14)
	list(card, 0)
	return card
end

function Tab:AddSection(text)
	local lbl = label({
		Parent = self:_host(), Size = UDim2.new(1, 0, 0, 24), Text = string.upper(text or ""),
		Font = Enum.Font.GothamBold, TextSize = 13, LayoutOrder = self:_nextOrder(),
	})
	self.Window:_accent(lbl, "TextColor3")
	return lbl
end

function Tab:AddLabel(text)
	return label({
		Parent = self:_host(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Text = text or "", TextColor3 = self.Window.Theme.SubText, TextSize = 15, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = self:_nextOrder(),
	})
end

function Tab:AddDivider()
	return new("Frame", {
		Parent = self:_host(), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = self.Window.Theme.Track,
		BorderSizePixel = 0, LayoutOrder = self:_nextOrder(),
	})
end

function Tab:AddParagraph(o)
	local row = self:_row(o.Title, o.Content, false, 0, o.Icon)
	return row
end

function Tab:AddToggle(o)
	local tab = self
	local win = self.Window
	local th = win.Theme
	local row, top, title = self:_row(o.Name, o.Description, true, 58, o.Icon)
	local state = o.Default == true

	local track = new("Frame", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(52, 28), BackgroundColor3 = th.Track, BorderSizePixel = 0,
	})
	corner(track, 999)
	local knob = new("Frame", {
		Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	})
	corner(knob, 999)

	local function render(t)
		tween(track, { BackgroundColor3 = state and th.Accent or th.Track }, t)
		tween(knob, { Position = state and UDim2.new(1, -25, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, t, Enum.EasingStyle.Back)
	end
	win:_onAccent(function()
		render(0)
	end)

	local obj = {}
	function obj.Set(v, silent)
		state = v == true
		render(0.18)
		if not silent then
			fire(o.Callback, state)
		end
	end
	function obj.Get()
		return state
	end
	row.Activated:Connect(function()
		obj.Set(not state)
	end)

	-- toggle + extra settings (dropdowns, sliders, colors ...) in a collapsible panel
	local sub
	function obj.AddSettings()
		if sub then
			return sub
		end
		title.Size = UDim2.new(1, -(58 + 44 + 8) - title.Position.X.Offset, 1, 0)
		local arrowBtn = new("TextButton", {
			Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0),
			Size = UDim2.fromOffset(36, 28), BackgroundColor3 = th.Panel, Text = "v", TextColor3 = th.SubText,
			Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false, BorderSizePixel = 0,
		})
		corner(arrowBtn, 8)
		local panel = new("CanvasGroup", {
			Parent = tab:_host(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = th.Panel, BorderSizePixel = 0, LayoutOrder = row.LayoutOrder + 1,
			Visible = false, GroupTransparency = 1,
		})
		corner(panel, 12)
		padding(panel, 10)
		list(panel, 8)
		sub = setmetatable({ Window = win, Page = tab.Page, _parent = panel, _order = 0 }, Tab)
		local open = false
		arrowBtn.Activated:Connect(function()
			open = not open
			tween(arrowBtn, { Rotation = open and 180 or 0 }, 0.2)
			if open then
				panel.Visible = true
				panel.GroupTransparency = 1
				tween(panel, { GroupTransparency = 0 }, 0.25)
			else
				tween(panel, { GroupTransparency = 1 }, 0.15).Completed:Connect(function()
					if not open then
						panel.Visible = false
					end
				end)
			end
		end)
		return sub
	end

	return self:_flag(o, obj)
end

function Tab:AddButton(o)
	local win = self.Window
	local row, top = self:_row(o.Name, o.Description, true, 88, o.Icon)
	local pill = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(82, 30), Text = o.ButtonText or "Run", Font = Enum.Font.GothamBold,
		TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center,
	})
	pill.BackgroundTransparency = 0
	corner(pill, 9)
	win:_accent(pill, "BackgroundColor3")
	row.Activated:Connect(function()
		tween(pill, { Size = UDim2.fromOffset(72, 26) }, 0.08).Completed:Connect(function()
			tween(pill, { Size = UDim2.fromOffset(82, 30) }, 0.15, Enum.EasingStyle.Back)
		end)
		fire(o.Callback)
	end)
	return row
end

function Tab:AddSlider(o)
	local win = self.Window
	local row, top = self:_row(o.Name, o.Description, false, 90, o.Icon)
	local suffix = o.Suffix or ""
	local valueLabel = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 24), Font = Enum.Font.GothamBold, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	win:_accent(valueLabel, "TextColor3")
	local function fmt(v)
		if math.floor(v) == v then
			return tostring(v) .. suffix
		end
		return string.format("%.2f", v) .. suffix
	end
	local slider = buildSlider(win, self.Page, row, {
		Min = o.Min or 0, Max = o.Max or 100, Default = o.Default, Increment = o.Increment or 1,
		OnChange = function(v)
			valueLabel.Text = fmt(v)
			fire(o.Callback, v)
		end,
	})
	valueLabel.Text = fmt(slider.Get())
	return self:_flag(o, {
		Set = function(v)
			slider.Set(v)
		end,
		Get = slider.Get,
	})
end

-- progress bar: obj.Set(value) animates it, value goes from Min to Max (0-100 by default)
function Tab:AddProgress(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, false, 70, o.Icon)
	local min, max = o.Min or 0, o.Max or 100
	local suffix = o.Suffix or "%"
	local valueLabel = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(64, 24), Font = Enum.Font.GothamBold, TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	win:_accent(valueLabel, "TextColor3")
	local track = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = th.Track, BorderSizePixel = 0, LayoutOrder = 3,
	})
	corner(track, 999)
	local fill = new("Frame", { Parent = track, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 })
	corner(fill, 999)
	win:_accent(fill, "BackgroundColor3")

	local value = min
	local obj = {}
	function obj.Set(v)
		value = math.clamp(tonumber(v) or min, min, max)
		valueLabel.Text = math.floor(value + 0.5) .. suffix
		tween(fill, { Size = UDim2.fromScale((value - min) / math.max(max - min, 1e-6), 1) }, 0.3, Enum.EasingStyle.Quint)
	end
	function obj.Get()
		return value
	end
	obj.Set(o.Default or min)
	return self:_flag(o, obj)
end

-- read-only value on the right (Value = "text or number"); obj.Set(v) changes it
function Tab:AddStat(o)
	local win = self.Window
	local _, top = self:_row(o.Name, o.Description, false, 150, o.Icon)
	local val = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(144, 24), Text = tostring(o.Value or "-"), Font = Enum.Font.GothamBold,
		TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	win:_accent(val, "TextColor3")
	return {
		Set = function(v)
			val.Text = tostring(v)
		end,
		Get = function()
			return val.Text
		end,
	}
end

-- segmented control for 2-4 short options; a pill slides to the chosen one
function Tab:AddSegmented(o)
	local win = self.Window
	local th = win.Theme
	local row = self:_row(o.Name, o.Description, false, 0, o.Icon)
	local options = {}
	for _, v in ipairs(o.Options or {}) do
		table.insert(options, tostring(v))
	end
	local n = math.max(#options, 1)
	local holder = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = th.Panel, BorderSizePixel = 0, LayoutOrder = 3,
	})
	corner(holder, 11)
	local inner = new("Frame", { Parent = holder, Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1 })
	local pill = new("Frame", { Parent = inner, Size = UDim2.new(1 / n, -4, 1, 0), BorderSizePixel = 0 })
	corner(pill, 8)
	win:_accent(pill, "BackgroundColor3")

	local buttons, current = {}, nil
	local obj = {}
	local function paint(animate)
		local idx = table.find(options, current) or 1
		tween(pill, { Position = UDim2.new((idx - 1) / n, 2, 0, 0) }, animate and 0.25 or 0, Enum.EasingStyle.Quint)
		for i, b in ipairs(buttons) do
			tween(b, { TextColor3 = i == idx and WHITE or th.SubText }, animate and 0.2 or 0)
		end
	end
	function obj.Set(v, silent)
		v = tostring(v)
		if not table.find(options, v) then
			return
		end
		current = v
		paint(true)
		if not silent then
			fire(o.Callback, current)
		end
	end
	function obj.Get()
		return current
	end
	for i, name in ipairs(options) do
		local b = new("TextButton", {
			Parent = inner, Position = UDim2.fromScale((i - 1) / n, 0), Size = UDim2.new(1 / n, 0, 1, 0),
			BackgroundTransparency = 1, Text = name, Font = Enum.Font.GothamBold, TextSize = 14,
			TextColor3 = th.SubText, AutoButtonColor = false, ZIndex = 2, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		b.Activated:Connect(function()
			obj.Set(name)
		end)
		buttons[i] = b
	end
	current = o.Default ~= nil and tostring(o.Default) or options[1]
	paint(false)
	return self:_flag(o, obj)
end

-- collapsible group: add elements to the returned table exactly like on a Tab
function Tab:AddGroup(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, true, 40, o.Icon)
	local arrow = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(28, 28), Text = "v", Font = Enum.Font.GothamBold, TextSize = 14,
		TextColor3 = th.SubText, TextXAlignment = Enum.TextXAlignment.Center,
	})
	local panel = new("CanvasGroup", {
		Parent = self:_host(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Panel, BorderSizePixel = 0, LayoutOrder = row.LayoutOrder + 1,
		Visible = o.Open == true, GroupTransparency = o.Open == true and 0 or 1,
	})
	corner(panel, 12)
	padding(panel, 10)
	list(panel, 8)
	local open = o.Open == true
	arrow.Rotation = open and 180 or 0
	row.Activated:Connect(function()
		open = not open
		tween(arrow, { Rotation = open and 180 or 0 }, 0.2)
		if open then
			panel.Visible = true
			tween(panel, { GroupTransparency = 0 }, 0.25)
		else
			tween(panel, { GroupTransparency = 1 }, 0.15).Completed:Connect(function()
				if not open then
					panel.Visible = false
				end
			end)
		end
	end)
	return setmetatable({ Window = win, Page = self.Page, _parent = panel, _order = 0 }, Tab)
end

function Tab:AddColorPicker(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, false, 84, o.Icon)
	local color = o.Default or Color3.fromRGB(255, 255, 255)
	local h, s, v = color:ToHSV()
	local SQ_H = 132
	local PANEL_H = 254

	local swatch = new("TextButton", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(74, 30), BackgroundColor3 = color, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0,
	})
	corner(swatch, 10)
	stroke(swatch, WHITE, 0.55, 1.5)

	local panel = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
		ClipsDescendants = true, LayoutOrder = 3, Visible = false,
	})
	list(panel, 8)

	-- saturation / brightness square
	local sq = new("TextButton", {
		Parent = panel, Size = UDim2.new(1, 0, 0, SQ_H), BackgroundColor3 = Color3.fromHSV(h, 1, 1), Text = "",
		AutoButtonColor = false, BorderSizePixel = 0, ClipsDescendants = true, LayoutOrder = 1,
	})
	corner(sq, 10)
	local whiteLayer = new("Frame", {
		Parent = sq, Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	})
	corner(whiteLayer, 10)
	new("UIGradient", { Parent = whiteLayer, Transparency = NumberSequence.new(0, 1) })
	local blackLayer = new("Frame", {
		Parent = sq, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0,
	})
	corner(blackLayer, 10)
	new("UIGradient", { Parent = blackLayer, Rotation = 90, Transparency = NumberSequence.new(1, 0) })
	local cursor = new("Frame", {
		Parent = sq, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = color,
		BorderSizePixel = 0, ZIndex = 3,
	})
	corner(cursor, 999)
	stroke(cursor, WHITE, 0, 3)

	local hueS, hexBox, rBox, gBox, bBox

	local function paint(skipText)
		color = Color3.fromHSV(h, s, v)
		swatch.BackgroundColor3 = color
		sq.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		cursor.BackgroundColor3 = color
		cursor.Position = UDim2.fromScale(s, 1 - v)
		if not skipText and hexBox then
			hexBox.Text = "#" .. color:ToHex():upper()
			rBox.Text = tostring(math.floor(color.R * 255 + 0.5))
			gBox.Text = tostring(math.floor(color.G * 255 + 0.5))
			bBox.Text = tostring(math.floor(color.B * 255 + 0.5))
		end
	end
	local function apply(skipText)
		paint(skipText)
		fire(o.Callback, color)
	end

	local rainbow = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
		ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
		ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
		ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
		ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
		ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
	})
	hueS = buildSlider(win, self.Page, panel, {
		Min = 0, Max = 1, Default = h, NoFill = true, TrackColor = WHITE, Gradient = rainbow,
		LayoutOrder = 2, OnChange = function(a)
			h = a
			apply()
		end,
	})

	-- hex + R G B inputs
	local inputs = new("Frame", {
		Parent = panel, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 3,
	})
	list(inputs, 6, true)
	local function inputBox(scale, placeholder, order)
		local b = new("TextBox", {
			Parent = inputs, Size = UDim2.new(scale, -5, 1, 0), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
			Text = "", PlaceholderText = placeholder, TextColor3 = th.Text, PlaceholderColor3 = th.SubText,
			Font = Enum.Font.Gotham, TextSize = 15, ClearTextOnFocus = false, LayoutOrder = order,
		})
		corner(b, 9)
		return b
	end
	hexBox = inputBox(0.34, "#RRGGBB", 1)
	rBox = inputBox(0.22, "R", 2)
	gBox = inputBox(0.22, "G", 3)
	bBox = inputBox(0.22, "B", 4)

	local function setColor(c, silent)
		h, s, v = c:ToHSV()
		hueS.Set(h, true)
		if silent then
			paint()
		else
			apply()
		end
	end
	hexBox.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, hexBox.Text)
		if ok and c then
			setColor(c)
		else
			paint()
		end
	end)
	local function fromRGB()
		local r = math.clamp(tonumber(rBox.Text) or 0, 0, 255)
		local g = math.clamp(tonumber(gBox.Text) or 0, 0, 255)
		local b = math.clamp(tonumber(bBox.Text) or 0, 0, 255)
		setColor(Color3.fromRGB(r, g, b))
	end
	rBox.FocusLost:Connect(fromRGB)
	gBox.FocusLost:Connect(fromRGB)
	bBox.FocusLost:Connect(fromRGB)

	-- quick colors
	local quick = new("Frame", {
		Parent = panel, Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = 4,
	})
	list(quick, 8, true)
	local QUICK = {
		Color3.fromRGB(237, 66, 69), Color3.fromRGB(250, 140, 40), Color3.fromRGB(250, 200, 40),
		Color3.fromRGB(59, 165, 93), Color3.fromRGB(40, 190, 220), Color3.fromRGB(88, 101, 242),
		Color3.fromRGB(235, 90, 170), Color3.fromRGB(255, 255, 255),
	}
	for i, c in ipairs(QUICK) do
		local b = new("TextButton", {
			Parent = quick, Size = UDim2.fromOffset(28, 28), BackgroundColor3 = c, Text = "",
			AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
		})
		corner(b, 999)
		stroke(b, WHITE, 0.7, 1)
		b.Activated:Connect(function()
			setColor(c)
		end)
	end

	-- square dragging (locks page scrolling while the finger is on it)
	local dragging = false
	local function fromInput(input)
		local ap, as = sq.AbsolutePosition, sq.AbsoluteSize
		if as.X <= 0 or as.Y <= 0 then
			return
		end
		s = math.clamp((input.Position.X - ap.X) / as.X, 0, 1)
		v = 1 - math.clamp((input.Position.Y - ap.Y) / as.Y, 0, 1)
		apply()
	end
	sq.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			self.Page.ScrollingEnabled = false
			tween(cursor, { Size = UDim2.fromOffset(30, 30) }, 0.12)
			fromInput(input)
		end
	end)
	win:_connect(UserInputService.InputChanged, function(input)
		if dragging and isMove(input) then
			fromInput(input)
		end
	end)
	win:_connect(UserInputService.InputEnded, function(input)
		if dragging and isPress(input) then
			dragging = false
			self.Page.ScrollingEnabled = true
			tween(cursor, { Size = UDim2.fromOffset(22, 22) }, 0.12)
		end
	end)

	paint()

	local open = false
	swatch.Activated:Connect(function()
		open = not open
		if open then
			panel.Visible = true
			tween(panel, { Size = UDim2.new(1, 0, 0, PANEL_H) }, 0.3, Enum.EasingStyle.Quint)
		else
			tween(panel, { Size = UDim2.new(1, 0, 0, 0) }, 0.2).Completed:Connect(function()
				if not open then
					panel.Visible = false
				end
			end)
		end
	end)

	return self:_flag(o, {
		Set = function(c)
			setColor(c)
		end,
		Get = function()
			return color
		end,
	})
end

function Tab:AddTextBox(o)
	local win = self.Window
	local th = win.Theme
	local row = self:_row(o.Name, o.Description, false, 0, o.Icon)
	local line = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, LayoutOrder = 3,
	})
	local box = new("TextBox", {
		Parent = line, Size = UDim2.new(1, -100, 1, 0), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = o.Default or "", PlaceholderText = o.Placeholder or "Type here...", TextColor3 = th.Text,
		PlaceholderColor3 = th.SubText, Font = Enum.Font.Gotham, TextSize = 15, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
	})
	corner(box, 10)
	padding(box, 0, 0, 12, 12)
	local btn = new("TextButton", {
		Parent = line, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 92, 1, 0), Text = o.ButtonText or "Apply", TextColor3 = WHITE,
		Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = false, BorderSizePixel = 0,
	})
	corner(btn, 10)
	win:_accent(btn, "BackgroundColor3")
	btn.Activated:Connect(function()
		tween(btn, { Size = UDim2.new(0, 84, 1, -4), Position = UDim2.new(1, 0, 0, 2) }, 0.08).Completed:Connect(function()
			tween(btn, { Size = UDim2.new(0, 92, 1, 0), Position = UDim2.new(1, 0, 0, 0) }, 0.15, Enum.EasingStyle.Back)
		end)
		fire(o.Callback, box.Text)
	end)
	return self:_flag(o, {
		Set = function(t, silent)
			box.Text = tostring(t)
			if not silent then
				fire(o.Callback, box.Text)
			end
		end,
		Get = function()
			return box.Text
		end,
	})
end

-- single + multi select dropdown ---------------------------------------
function Tab:_dropdown(o, multi)
	local win = self.Window
	local th = win.Theme
	local PILL_W = 170
	local ITEM_H, GAP, MAXV = 38, 4, 5
	local row, top = self:_row(o.Name, o.Description, false, PILL_W, o.Icon)

	local options = {}
	for _, v in ipairs(o.Options or {}) do
		table.insert(options, tostring(v))
	end

	local current = nil
	local set = {}
	if multi then
		for _, v in ipairs(o.Default or {}) do
			set[tostring(v)] = true
		end
	elseif o.Default ~= nil then
		current = tostring(o.Default)
	end

	local pill = new("TextButton", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(PILL_W, 32), BackgroundColor3 = th.Panel, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0,
	})
	corner(pill, 9)
	stroke(pill, th.Track, 0.3, 1)
	local pillText = label({
		Parent = pill, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -38, 1, 0), TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local arrow = label({
		Parent = pill, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(18, 18), Text = "v", Font = Enum.Font.GothamBold, TextSize = 14,
		TextColor3 = th.SubText, TextXAlignment = Enum.TextXAlignment.Center,
	})

	local box = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true,
		LayoutOrder = 3, Visible = false,
	})
	list(box, 6)
	local searchBox = new("TextBox", {
		Parent = box, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = "", PlaceholderText = "Search...", TextColor3 = th.Text, PlaceholderColor3 = th.SubText,
		Font = Enum.Font.Gotham, TextSize = 15, ClearTextOnFocus = false, LayoutOrder = 1, Visible = false,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	corner(searchBox, 9)
	padding(searchBox, 0, 0, 12, 12)
	local scroll = new("ScrollingFrame", {
		Parent = box, Size = UDim2.new(1, 0, 0, ITEM_H), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
	})
	win:_accent(scroll, "ScrollBarImageColor3")
	list(scroll, GAP)
	padding(scroll, 0, 0, 0, 6)
	local empty = label({
		Parent = scroll, Size = UDim2.new(1, 0, 0, ITEM_H), Text = "No options", TextColor3 = th.SubText,
		TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
	})

	local entries = {}
	local open = false

	local function selectedList()
		local out = {}
		for _, name in ipairs(options) do
			if set[name] then
				table.insert(out, name)
			end
		end
		return out
	end

	local function updatePill()
		local has
		if multi then
			local l = selectedList()
			has = #l > 0
			pillText.Text = has and table.concat(l, ", ") or (o.Placeholder or "None")
		else
			has = current ~= nil
			pillText.Text = current or (o.Placeholder or "Select...")
		end
		pillText.TextColor3 = has and th.Text or th.SubText
	end

	local function paint(animate)
		local t = animate and 0.15 or 0
		for _, e in ipairs(entries) do
			local on
			if multi then
				on = set[e.name] == true
			else
				on = current == e.name
			end
			tween(e.inner, {
				Size = on and UDim2.fromOffset(e.dot, e.dot) or UDim2.fromOffset(0, 0),
				BackgroundColor3 = th.Accent,
			}, t, Enum.EasingStyle.Back)
			tween(e.txt, { TextColor3 = on and th.Text or th.SubText }, t)
		end
	end
	win:_onAccent(function()
		paint(false)
	end)

	local function targetHeight()
		local n = 0
		for _, e in ipairs(entries) do
			if e.btn.Visible then
				n += 1
			end
		end
		empty.Visible = n == 0
		local rows = math.max(1, math.min(n, MAXV))
		local h = rows * ITEM_H + (rows - 1) * GAP
		scroll.Size = UDim2.new(1, 0, 0, h)
		return h + (searchBox.Visible and 40 or 0)
	end

	local function setOpen(v)
		open = v
		tween(arrow, { Rotation = v and 180 or 0 }, 0.2)
		if v then
			box.Visible = true
			tween(box, { Size = UDim2.new(1, 0, 0, targetHeight()) }, 0.28, Enum.EasingStyle.Quint)
		else
			tween(box, { Size = UDim2.new(1, 0, 0, 0) }, 0.2).Completed:Connect(function()
				if not open then
					box.Visible = false
				end
			end)
		end
	end

	local obj = {}

	local function build()
		for _, e in ipairs(entries) do
			e.btn:Destroy()
		end
		entries = {}
		searchBox.Visible = #options > 7 or o.Search == true
		for i, name in ipairs(options) do
			local btn = new("TextButton", {
				Parent = scroll, Size = UDim2.new(1, 0, 0, ITEM_H), BackgroundColor3 = th.Panel, Text = "",
				AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
			})
			corner(btn, 9)
			local txt = label({
				Parent = btn, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -52, 1, 0), Text = name,
				TextSize = 15, TextColor3 = th.SubText, TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local outerSize = multi and 22 or 20
			local dot = multi and 12 or 10
			local outer = new("Frame", {
				Parent = btn, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(outerSize, outerSize), BackgroundColor3 = th.Track, BorderSizePixel = 0,
			})
			corner(outer, multi and 6 or 999)
			local inner = new("Frame", {
				Parent = outer, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(0, 0), BackgroundColor3 = th.Accent, BorderSizePixel = 0,
			})
			corner(inner, multi and 3 or 999)
			btn.InputBegan:Connect(function(input)
				if isPress(input) then
					tween(btn, { BackgroundColor3 = th.ElementHover }, 0.1)
				end
			end)
			btn.InputEnded:Connect(function(input)
				if isPress(input) then
					tween(btn, { BackgroundColor3 = th.Panel }, 0.2)
				end
			end)
			btn.Activated:Connect(function()
				if multi then
					set[name] = not set[name] or nil
					paint(true)
					updatePill()
					fire(o.Callback, selectedList())
				else
					current = name
					paint(true)
					updatePill()
					fire(o.Callback, current)
					setOpen(false)
				end
			end)
			table.insert(entries, { name = name, btn = btn, txt = txt, inner = inner, dot = dot })
		end
		empty.Visible = #entries == 0
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = searchBox.Text:lower()
		for _, e in ipairs(entries) do
			e.btn.Visible = q == "" or e.name:lower():find(q, 1, true) ~= nil
		end
		if open then
			tween(box, { Size = UDim2.new(1, 0, 0, targetHeight()) }, 0.15)
		end
	end)

	pill.Activated:Connect(function()
		setOpen(not open)
	end)

	if multi then
		function obj.Set(l, silent)
			set = {}
			for _, v in ipairs(l or {}) do
				set[tostring(v)] = true
			end
			paint(true)
			updatePill()
			if not silent then
				fire(o.Callback, selectedList())
			end
		end
		function obj.Get()
			return selectedList()
		end
	else
		function obj.Set(v, silent)
			current = v ~= nil and tostring(v) or nil
			paint(true)
			updatePill()
			if not silent then
				fire(o.Callback, current)
			end
		end
		function obj.Get()
			return current
		end
	end

	function obj.Refresh(newOptions)
		options = {}
		for _, v in ipairs(newOptions or {}) do
			table.insert(options, tostring(v))
		end
		local keep = {}
		for _, name in ipairs(options) do
			keep[name] = true
		end
		for name in pairs(set) do
			if not keep[name] then
				set[name] = nil
			end
		end
		if current and not keep[current] then
			current = nil
		end
		build()
		paint(false)
		updatePill()
		if open then
			box.Size = UDim2.new(1, 0, 0, targetHeight())
		end
	end

	build()
	paint(false)
	updatePill()
	return self:_flag(o, obj)
end

function Tab:AddDropdown(o)
	return self:_dropdown(o, false)
end

function Tab:AddMultiDropdown(o)
	return self:_dropdown(o, true)
end

----------------------------------------------------------------------
-- Discord home tab
----------------------------------------------------------------------

local function inviteCode(link)
	link = tostring(link or "")
	return link:match("discord%.gg/([%w%-_]+)")
		or link:match("discord%.com/invite/([%w%-_]+)")
		or link:match("discordapp%.com/invite/([%w%-_]+)")
		or (not link:find("/") and link ~= "" and link or nil)
end

local function httpGet(url)
	local req = global("request") or global("http_request")
	if not req then
		local syn = global("syn")
		req = type(syn) == "table" and syn.request or nil
	end
	if not req then
		local fl = global("fluxus")
		req = type(fl) == "table" and fl.request or nil
	end
	if req then
		local ok, res = pcall(req, { Url = url, Method = "GET" })
		if ok and res and res.Body and (res.StatusCode == 200 or res.Success) then
			return res.Body
		end
	end
	local ok, body = pcall(function()
		return HttpService:GetAsync(url)
	end)
	if ok then
		return body
	end
	return nil
end

local function webImage(url, target, fileName)
	local writefile, getasset = global("writefile"), global("getcustomasset") or global("getsynasset")
	if not (writefile and getasset) then
		return
	end
	task.spawn(function()
		local body = httpGet(url)
		if not body then
			return
		end
		local path = "mobileui_" .. fileName .. ".png"
		if pcall(writefile, path, body) then
			local ok, asset = pcall(getasset, path)
			if ok and asset and target.Parent then
				target.Image = asset
			end
		end
	end)
end

function Tab:_cardIn(parent)
	local th = self.Window.Theme
	local card = new("Frame", {
		Parent = parent, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Element, BorderSizePixel = 0, ClipsDescendants = true,
	})
	corner(card, 14)
	list(card, 0)
	return card
end

-- home layout: server + game on the left, info + updates on the right (each column stacks tight, no gaps);
-- on a narrow window everything becomes one column: server, info, game, updates
local function homeLayout(tab, leftW)
	local row = new("Frame", {
		Parent = tab:_host(), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = tab:_nextOrder(),
	})
	local lay = list(row, 10, true)
	local function column(order)
		local col = new("Frame", {
			Parent = row, Size = UDim2.new(0, leftW, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1, LayoutOrder = order,
		})
		list(col, 10)
		return col
	end
	local colL, colR = column(1), column(2)
	-- card = { frame, wide column, wide order, narrow order }
	local cards = {
		{ tab:_cardIn(colL), colL, 1, 1 },
		{ tab:_cardIn(colR), colR, 1, 2 },
		{ tab:_cardIn(colL), colL, 2, 3 },
		{ tab:_cardIn(colR), colR, 2, 4 },
	}
	local mode
	local function relayout()
		local sc = (tab.Window._scale and tab.Window._scale.Scale) or 1
		local wide = row.AbsoluteSize.X / sc >= 500
		if wide == mode then
			return
		end
		mode = wide
		lay.FillDirection = wide and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
		colL.Visible, colR.Visible = wide, wide
		colL.Size = UDim2.new(0, leftW, 0, 0)
		colR.Size = UDim2.new(1, -(leftW + 10), 0, 0)
		for _, c in ipairs(cards) do
			c[1].Parent = wide and c[2] or row
			c[1].LayoutOrder = wide and c[3] or c[4]
		end
	end
	row:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	tab.Window:_onLayout(relayout)
	return cards[1][1], cards[2][1], cards[3][1], cards[4][1]
end

local function lines(v)
	if type(v) == "table" then
		return table.concat(v, "\n")
	end
	return v
end

function Window:AddDiscordTab(o)
	o = o or {}
	local th = self.Theme
	local tab = self:AddTab({ Name = o.Name or "Home", Icon = o.TabIcon or "home" })
	local link = o.Invite or "https://discord.gg/"
	local LEFT_W = 252

	-- left: server card, right: your info text ----------------------------------
	local serverCard, infoCard, gameCard, updCard = homeLayout(tab, LEFT_W)

	local banner = new("ImageLabel", {
		Parent = serverCard, Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = th.Accent, BorderSizePixel = 0,
		Image = o.Banner or "", ScaleType = Enum.ScaleType.Crop, LayoutOrder = 1, ZIndex = 2,
	})
	local grad = new("UIGradient", { Rotation = 25, Parent = banner })
	self:_onAccent(function(c)
		grad.Color = ColorSequence.new(c, c:Lerp(Color3.new(0, 0, 0), 0.55))
	end)
	local icon = new("ImageLabel", {
		Parent = banner, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 1, 0),
		Size = UDim2.fromOffset(54, 54), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = o.Icon or "", ScaleType = Enum.ScaleType.Crop, ZIndex = 3,
	})
	corner(icon, 999)
	stroke(icon, th.Element, 0, 4)

	local info = new("Frame", {
		Parent = serverCard, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 1,
	})
	padding(info, 36, 14, 14, 14)
	list(info, 8)

	local nameLbl = label({
		Parent = info, Size = UDim2.new(1, 0, 0, 22), Text = o.ServerName or "Discord Server",
		Font = Enum.Font.GothamBold, TextSize = 17, LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local stats = new("Frame", {
		Parent = info, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	list(stats, 14, true)
	local function stat(color, text, order)
		local f = new("Frame", {
			Parent = stats, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, LayoutOrder = order,
		})
		list(f, 6, true).VerticalAlignment = Enum.VerticalAlignment.Center
		local dot = new("Frame", {
			Parent = f, Size = UDim2.fromOffset(9, 9), BackgroundColor3 = color, BorderSizePixel = 0, LayoutOrder = 1,
		})
		corner(dot, 999)
		return label({
			Parent = f, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = text,
			TextColor3 = th.SubText, TextSize = 13, LayoutOrder = 2,
		})
	end
	local onlineLbl = stat(th.Online, "-- online", 1)
	local membersLbl = stat(th.SubText, "-- members", 2)

	local joinBtn = new("TextButton", {
		Parent = info, Size = UDim2.new(1, 0, 0, 38), Text = "Join Server", TextColor3 = WHITE,
		Font = Enum.Font.GothamBold, TextSize = 15, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = 3,
	})
	corner(joinBtn, 10)
	self:_accent(joinBtn, "BackgroundColor3")
	local linkBox = new("TextBox", {
		Parent = info, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = link, TextColor3 = th.SubText, Font = Enum.Font.Gotham, TextSize = 13, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, TextEditable = false, LayoutOrder = 4,
	})
	corner(linkBox, 9)
	padding(linkBox, 0, 0, 10, 10)

	local joinToken = 0
	joinBtn.Activated:Connect(function()
		joinToken += 1
		local mine = joinToken
		local ok = copyText(link)
		joinBtn.Text = ok and "Copied!" or "Copy the link"
		if ok then
			self:Notify({ Title = "Invite copied", Content = "Paste it in Discord to join.", Type = "success" })
		else
			self:Notify({ Title = "Copy not supported", Content = "Hold the link box and copy it by hand.", Type = "warning" })
			linkBox.TextEditable = true
		end
		tween(joinBtn, { BackgroundTransparency = 0.35 }, 0.08).Completed:Connect(function()
			tween(joinBtn, { BackgroundTransparency = 0 }, 0.25)
		end)
		task.delay(1.6, function()
			if joinToken == mine and joinBtn.Parent then
				joinBtn.Text = "Join Server"
			end
		end)
	end)

	function tab:Refresh()
		task.spawn(function()
			local code = inviteCode(link)
			if not code then
				return
			end
			local body = httpGet("https://discord.com/api/v10/invites/" .. code .. "?with_counts=true")
			if not body then
				return
			end
			local ok, data = pcall(function()
				return HttpService:JSONDecode(body)
			end)
			if not ok or type(data) ~= "table" then
				return
			end
			local guild = data.guild or {}
			if guild.name and not o.ServerName then
				nameLbl.Text = guild.name
			end
			if data.approximate_presence_count then
				countUp(onlineLbl, data.approximate_presence_count, " online")
			end
			if data.approximate_member_count then
				countUp(membersLbl, data.approximate_member_count, " members")
			end
			if guild.id and guild.icon and not o.Icon then
				webImage("https://cdn.discordapp.com/icons/" .. guild.id .. "/" .. guild.icon .. ".png?size=128", icon, "icon")
			end
			if guild.id and not o.Banner then
				if guild.banner then
					webImage("https://cdn.discordapp.com/banners/" .. guild.id .. "/" .. guild.banner .. ".png?size=480", banner, "banner")
				elseif guild.splash then
					webImage("https://cdn.discordapp.com/splashes/" .. guild.id .. "/" .. guild.splash .. ".png?size=480", banner, "splash")
				end
			end
		end)
	end
	if o.Online then
		onlineLbl.Text = commas(o.Online) .. " online"
	end
	if o.Members then
		membersLbl.Text = commas(o.Members) .. " members"
	end
	tab:Refresh()

	-- info card: next to the server, put anything you want here ---------------
	local infoPad = new("Frame", {
		Parent = infoCard, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	padding(infoPad, 16)
	list(infoPad, 8)
	local infoTitle = label({
		Parent = infoPad, Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.GothamBold, TextSize = 13,
		LayoutOrder = 1, Text = string.upper(o.InfoTitle or "About"),
	})
	self:_accent(infoTitle, "TextColor3")
	local infoBody = label({
		Parent = infoPad, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		RichText = true, TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2,
	})
	function tab:SetInfo(text, title)
		infoBody.Text = lines(text) or ""
		if title then
			infoTitle.Text = string.upper(title)
		end
	end
	tab:SetInfo(
		o.Info or ("Welcome, <b>" .. LocalPlayer.DisplayName .. "</b>!\nTap <b>Join Server</b> to copy our Discord invite."),
		o.InfoTitle
	)

	-- game (under the server) and updates (under the info) ----------------------------
	local gPad = new("Frame", {
		Parent = gameCard, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	padding(gPad, 16)
	list(gPad, 10)
	local gTitle = label({
		Parent = gPad, Size = UDim2.new(1, 0, 0, 20), Text = "GAME", Font = Enum.Font.GothamBold,
		TextSize = 13, LayoutOrder = 1,
	})
	self:_accent(gTitle, "TextColor3")
	local gRow = new("Frame", {
		Parent = gPad, Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	local gIcon = new("ImageLabel", {
		Parent = gRow, Size = UDim2.fromOffset(58, 58), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150",
	})
	corner(gIcon, 12)
	local gName = label({
		Parent = gRow, Position = UDim2.fromOffset(70, 6), Size = UDim2.new(1, -70, 0, 24),
		Text = o.GameName or "Loading...", Font = Enum.Font.GothamBold, TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local gPlayers = label({
		Parent = gRow, Position = UDim2.fromOffset(70, 32), Size = UDim2.new(1, -70, 0, 20),
		TextColor3 = th.SubText, TextSize = 13,
	})
	if not o.GameName then
		task.spawn(function()
			local ok, info2 = pcall(function()
				return MarketplaceService:GetProductInfo(game.PlaceId)
			end)
			gName.Text = (ok and info2 and info2.Name) or game.Name
		end)
	end
	if o.GameInfo then
		label({
			Parent = gPad, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Text = o.GameInfo, TextColor3 = th.SubText, TextSize = 13, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 3,
		})
	end
	task.spawn(function()
		while gPlayers.Parent do
			gPlayers.Text = "Players: " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers
			task.wait(5)
		end
	end)

	local updPad = new("Frame", {
		Parent = updCard, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	padding(updPad, 16)
	list(updPad, 8)
	local updTitle = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 20), Text = "UPDATES", Font = Enum.Font.GothamBold,
		TextSize = 13, LayoutOrder = 1,
	})
	self:_accent(updTitle, "TextColor3")
	local updBody = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, RichText = true, TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	})
	function tab:SetUpdates(text)
		updBody.Text = lines(text) or ""
	end
	tab:SetUpdates(o.Updates or "No updates yet.")

	return tab
end

----------------------------------------------------------------------
-- settings tab
----------------------------------------------------------------------

function Window:_buildSettings()
	local tab = self:AddTab({ Name = "Settings", IsSettings = true })
	local sizeSlider, picker

	tab:AddSection("Theme")
	tab:AddDropdown({
		Name = "Theme", Icon = "swatch-book", Description = "Changes every surface color of the UI.",
		Options = THEME_NAMES, Default = self.ThemeName, Flag = "Theme",
		Callback = function(name)
			self:SetTheme(name)
			local def = THEMES[name]
			if def and def.Accent and picker then
				picker.Set(def.Accent)
			end
		end,
	})
	picker = tab:AddColorPicker({
		Name = "Accent Color", Icon = "paintbrush", Description = "Buttons, sliders and highlights. Tap the box.",
		Default = self.Theme.Accent, Flag = "Accent", Callback = function(c) self:SetAccent(c) end,
	})
	tab:AddDropdown({
		Name = "Accent Preset", Icon = "palette", Description = "Quick accent colors.",
		Options = PRESET_NAMES, Placeholder = "Custom",
		Callback = function(name)
			if picker and PRESETS[name] then
				picker.Set(PRESETS[name])
			end
		end,
	})

	tab:AddSection("Size")
	tab:AddDropdown({
		Name = "Window Preset", Icon = "app-window", Description = "Scales the whole window, text included.",
		Options = { "Small", "Normal", "Large", "Huge" }, Placeholder = "Custom",
		Callback = function(name)
			local map = { Small = 0.8, Normal = 1, Large = 1.15, Huge = 1.3 }
			if sizeSlider and map[name] then
				sizeSlider.Set(map[name])
			end
		end,
	})
	sizeSlider = tab:AddSlider({
		Name = "Window Size", Icon = "maximize", Description = "Always fits your screen: it stops at the biggest size that fits.",
		Min = 0.7, Max = 1.5, Default = 1, Increment = 0.05, Flag = "WindowSize",
		Callback = function(v)
			local fits = self:SetSizeMul(v)
			-- the screen is too small for this size: pull the slider back to the biggest one that fits
			fits = math.floor(fits * 20) / 20
			if v - fits > 0.01 then
				sizeSlider.Set(fits)
			end
		end,
	})
	tab:AddSlider({
		Name = "Transparency", Icon = "droplets", Description = "Make the window see-through.",
		Min = 0, Max = 50, Default = 0, Increment = 1, Suffix = "%", Flag = "Transparency",
		Callback = function(v) self:SetTransparency(v / 100) end,
	})
	tab:AddToggle({
		Name = "Background Blur", Icon = "focus", Description = "Blurs the game behind the window while it is open.",
		Default = self.BlurEnabled, Flag = "Blur", Callback = function(v) self:SetBlur(v) end,
	})
	tab:AddButton({
		Name = "Reset Window", Icon = "refresh-cw", Description = "Puts the window back to its default size and place.",
		ButtonText = "Reset", Callback = function()
			self:ResetWindow()
			sizeSlider.Set(1)
		end,
	})

	tab:AddSection("Notifications")
	tab:AddDropdown({
		Name = "Notification Corner", Icon = "bell", Description = "Where popups appear. Swipe a popup sideways to dismiss it.",
		Options = { "BottomRight", "TopRight", "BottomLeft", "TopLeft", "BottomCenter", "TopCenter" },
		Default = self.NotifyPosition, Flag = "NotifyCorner", Callback = function(name) self:SetNotifyPosition(name) end,
	})
	tab:AddButton({
		Name = "Preview Popups", Icon = "bell-ring", Description = "Shows every kind: info, success, warning, error and progress.",
		ButtonText = "Preview", Callback = function()
			self:Notify({ Title = "Heads up", Content = "Tap a popup to close it, or swipe it away.", Type = "info" })
			task.wait(0.3)
			self:Notify({
				Title = "It worked", Content = "Popups can have buttons.", Type = "success",
				Buttons = { { Text = "Nice" }, { Text = "Again", Close = false, Callback = function()
					self:Notify({ Title = "Again!", Type = "success", Duration = 2 })
				end } },
			})
			task.wait(0.3)
			self:Notify({ Title = "Careful", Content = "Orange means warning.", Type = "warning" })
			task.wait(0.3)
			self:Notify({ Title = "Oops", Content = "Red means something failed.", Type = "error" })
			task.wait(0.3)
			local p = self:Notify({ Title = "Working...", Content = "A progress popup.", Progress = 0 })
			for i = 1, 10 do
				task.wait(0.15)
				p.SetProgress(i / 10)
			end
			p.Update({ Title = "Done", Content = "Progress finished." })
		end,
	})
	tab:AddButton({
		Name = "Clear Popups", Icon = "bell-off", Description = "Closes every popup right now.", ButtonText = "Clear",
		Callback = function() self:ClearNotifications() end,
	})

	tab:AddSection("Config")
	local nameBox = tab:AddTextBox({
		Name = "Config Name", Icon = "save", Description = "Saves every element that has a Flag.",
		Default = "default", ButtonText = "Save",
		Callback = function(text) self:SaveConfig(text) end,
	})
	tab:AddButton({
		Name = "Load Config", Icon = "download", Description = "Loads the config named above.", ButtonText = "Load",
		Callback = function() self:LoadConfig(nameBox.Get()) end,
	})

	tab:AddSection("Danger zone")
	tab:AddButton({
		Name = "Destroy UI", Icon = "trash-2", Description = "Removes this UI completely.", ButtonText = "Destroy",
		Callback = function() self:Destroy() end,
	})
	return tab
end

----------------------------------------------------------------------
-- intro splash
----------------------------------------------------------------------

local DEFAULT_TIPS = {
	"Drag the top bar to move the window.",
	"Drag the dots in the corner to resize it.",
	"Tap the round button to open or close.",
	"Settings has themes, colors and configs.",
}

-- loading screen: dimmed game, spinner with your logo, real progress steps, rotating tips
function Window:_splashStart(title, opts)
	local th = self.Theme
	local gui = self.Gui
	local S = { alive = true, shown = 0, target = 0, cap = nil, elapsed = 0, loops = {} }

	local vp = gui.AbsoluteSize
	local fit = 1
	if vp.X > 0 and vp.Y > 0 then
		fit = math.clamp(math.min(vp.X * 0.9 / 380, vp.Y * 0.9 / 252), 0.6, 1.15)
	end

	local overlay = new("Frame", {
		Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 58, Active = true,
	})
	local card = new("CanvasGroup", {
		Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 252), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		GroupTransparency = 1, ZIndex = 60,
	})
	corner(card, 22)
	stroke(card, th.Border, 0.3, 1)
	local cs = new("UIScale", { Parent = card, Scale = fit * 0.9 })

	local topLine = new("Frame", {
		Parent = card, Size = UDim2.new(1, 0, 0, 3), BorderSizePixel = 0, ZIndex = 61,
	})
	self:_accent(topLine, "BackgroundColor3")

	-- spinner ring with the logo inside
	local ring = new("Frame", {
		Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26),
		Size = UDim2.fromOffset(68, 68), BackgroundTransparency = 1,
	})
	local ringTrack = new("Frame", { Parent = ring, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	corner(ringTrack, 999)
	stroke(ringTrack, th.Track, 0.1, 5)
	local arc = new("Frame", { Parent = ring, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	corner(arc, 999)
	local arcStroke = stroke(arc, th.Accent, 0, 5)
	self:_accent(arcStroke, "Color")
	local arcGrad = new("UIGradient", {
		Parent = arcStroke,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.42, 0.1),
			NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1),
		}),
	})
	local logoOk = false
	if opts and opts.LoadingImage then
		local img = new("ImageLabel", {
			Parent = ring, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(46, 46), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
		})
		corner(img, 999)
		logoOk = setIcon(img, opts.LoadingImage)
		if not logoOk then
			img:Destroy()
		end
	end
	if not logoOk then
		local letter = label({
			Parent = ring, Size = UDim2.fromScale(1, 1), Text = string.upper(string.sub(title, 1, 1)),
			Font = Enum.Font.GothamBold, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Center,
		})
		self:_accent(letter, "TextColor3")
	end

	label({
		Parent = card, Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 32), Text = title,
		Font = Enum.Font.GothamBold, TextSize = 25, TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local statusLbl = label({
		Parent = card, Position = UDim2.fromOffset(30, 148), Size = UDim2.new(1, -120, 0, 18), Text = "Starting",
		TextColor3 = th.SubText, TextSize = 14,
	})
	local pctLbl = label({
		Parent = card, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, 148),
		Size = UDim2.fromOffset(70, 18), Text = "0%", Font = Enum.Font.GothamBold, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	self:_accent(pctLbl, "TextColor3")

	local track = new("Frame", {
		Parent = card, Position = UDim2.new(0, 30, 0, 172), Size = UDim2.new(1, -60, 0, 8),
		BackgroundColor3 = th.Track, BorderSizePixel = 0, ClipsDescendants = true,
	})
	corner(track, 999)
	local fill = new("Frame", {
		Parent = track, Size = UDim2.new(0, 0, 1, 0), BorderSizePixel = 0, ClipsDescendants = true,
	})
	corner(fill, 999)
	self:_accent(fill, "BackgroundColor3")
	local shimmer = new("Frame", {
		Parent = fill, Position = UDim2.new(0, -70, 0, 0), Size = UDim2.new(0, 60, 1, 0),
		BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, BorderSizePixel = 0,
	})
	new("UIGradient", {
		Parent = shimmer,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
		}),
	})

	local tipLbl = label({
		Parent = card, Position = UDim2.fromOffset(30, 196), Size = UDim2.new(1, -60, 0, 38),
		TextColor3 = th.SubText, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	local tips = (opts and opts.LoadingTips) or DEFAULT_TIPS
	tipLbl.Text = tips[1] or ""

	local function loop(inst, seconds, goal)
		local tw = TweenService:Create(
			inst, TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), goal
		)
		tw:Play()
		table.insert(S.loops, tw)
	end
	loop(arcGrad, 1.05, { Rotation = 360 })
	loop(shimmer, 1.3, { Position = UDim2.new(1, 0, 0, 0) })

	tween(overlay, { BackgroundTransparency = 0.45 }, 0.3)
	tween(card, { GroupTransparency = 0 }, 0.3)
	tween(cs, { Scale = fit }, 0.45, Enum.EasingStyle.Back)
	if self._blur and self.BlurEnabled then
		tween(self._blur, { Size = 14 }, 0.4)
	end

	-- the bar eases toward its target and keeps creeping while something slow (like a download) runs
	task.spawn(function()
		while S.alive do
			if S.cap and S.target < S.cap then
				S.target = math.min(S.cap, S.target + 0.12)
			end
			local diff = S.target - S.shown
			S.shown = math.abs(diff) < 0.2 and S.target or (S.shown + diff * 0.1)
			fill.Size = UDim2.new(S.shown / 100, 0, 1, 0)
			pctLbl.Text = math.floor(S.shown + 0.5) .. "%"
			local dt = task.wait()
			S.elapsed += (type(dt) == "number" and dt or 0.03)
		end
	end)

	task.spawn(function()
		local i = 1
		while S.alive and #tips > 1 do
			task.wait(1.9)
			if not S.alive then
				break
			end
			i = i % #tips + 1
			tween(tipLbl, { TextTransparency = 1 }, 0.2).Completed:Wait()
			tipLbl.Text = tips[i]
			tween(tipLbl, { TextTransparency = 0 }, 0.25)
		end
	end)

	function S:Set(p, text, cap)
		if p > self.target then
			self.target = p
		end
		self.cap = cap
		if text then
			statusLbl.Text = text
		end
	end

	function S:Finish(onDone)
		task.spawn(function()
			self:Set(72, "Preparing tabs", 90)
			while self.elapsed < 1.5 do
				task.wait()
			end
			self:Set(94, "Applying theme")
			task.wait(0.3)
			self.cap = nil
			self:Set(100, "Ready!")
			local guard = 0
			while self.shown < 99.5 and guard < 120 do
				guard += 1
				task.wait()
			end
			task.wait(0.25)
			for _, tw in ipairs(self.loops) do
				pcall(function()
					tw:Cancel()
				end)
			end
			tween(card, { GroupTransparency = 1 }, 0.3)
			tween(cs, { Scale = fit * 1.08 }, 0.3, Enum.EasingStyle.Quint)
			tween(overlay, { BackgroundTransparency = 1 }, 0.3)
			task.wait(0.32)
			self.alive = false
			card:Destroy()
			overlay:Destroy()
			if onDone then
				onDone()
			end
		end)
	end

	return S
end

----------------------------------------------------------------------
-- window
----------------------------------------------------------------------

function Library:CreateWindow(opts)
	opts = opts or {}
	local self = setmetatable({}, Window)
	self.Theme = {}
	for k, v in pairs(THEME) do
		self.Theme[k] = v
	end
	self.ThemeName = THEMES[opts.Theme or "Dark"] and (opts.Theme or "Dark") or "Dark"
	for k, v in pairs(THEMES[self.ThemeName]) do
		self.Theme[k] = v
	end
	if opts.Accent then
		self.Theme.Accent = opts.Accent
	end
	ActiveTheme = self.Theme
	local th = self.Theme

	self._accentFns, self._conns, self._tabs, self._layoutFns = {}, {}, {}, {}
	self._accentOwner = setmetatable({}, { __mode = "k" })
	self.Flags = {}
	self.IsOpen = false
	self.BaseTransparency = 0
	self._token = 0
	self._tabOrder = 0
	self._baseSize = opts.Size or Vector2.new(800, 400)
	self.SizeMul = 1
	self._frame = self._baseSize * 1
	self._inset = GuiService:GetGuiInset().Y
	self._restPos = self:_homePos()
	local folder = tostring(opts.ConfigFolder or opts.Title or "default"):gsub("[^%w_%-]", "_")
	self.ConfigFolder = folder

	local guiName = opts.Name or "MobileUILib"
	local parent = getGuiParent()
	local old = parent:FindFirstChild(guiName)
	if old then
		old:Destroy()
	end

	local gui = new("ScreenGui", {
		Name = guiName, Parent = parent, ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	self.Gui = gui

	self.BlurEnabled = opts.Blur ~= false
	pcall(function()
		local oldBlur = Lighting:FindFirstChild("MobileUILibBlur")
		if oldBlur then
			oldBlur:Destroy()
		end
		local blur = Instance.new("BlurEffect")
		blur.Name = "MobileUILibBlur"
		blur.Size = 0
		blur.Parent = Lighting
		self._blur = blur
	end)

	-- loading screen (visible while the icons download and the window is built)
	local splash
	if opts.OpenOnStart ~= false and opts.Intro ~= false then
		splash = self:_splashStart(opts.Title or "UI Library", opts)
		splash:Set(8, "Loading icons", 34)
	end
	self._splash = splash

	-- icon set (Icons.lua). Missing file = no icons, everything else still works.
	IconHigh = opts.IconQuality ~= "fast"
	IconSet = opts.Icons or Library._icons or IconSet
	if not IconSet then
		local okIcons, res = pcall(function()
			return loadstring(game:HttpGet(opts.IconsUrl or Library.IconsUrl))()
		end)
		if okIcons and type(res) == "table" and res.Get then
			IconSet = res
			Library._icons = res
		end
	end

	if splash then
		splash:Set(40, "Building window", 62)
	end

	local main = new("CanvasGroup", {
		Name = "Window", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = self._restPos,
		Size = UDim2.fromOffset(self._baseSize.X, self._baseSize.Y), BackgroundColor3 = th.Background,
		BorderSizePixel = 0, GroupTransparency = 1, Visible = false,
	})
	corner(main, 18)
	stroke(main, th.Border, 0.35, 1)
	self._main = main
	self._scale = new("UIScale", { Parent = main })
	self:_connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_updateScale()
	end)
	self:_updateScale()

	-- top bar
	local topBar = new("Frame", {
		Parent = main, Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Active = true,
	})
	local line = new("Frame", {
		Parent = topBar, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2), BorderSizePixel = 0,
	})
	local lineGrad = new("UIGradient", { Parent = line })
	self:_onAccent(function(c)
		lineGrad.Color = ColorSequence.new(c, c:Lerp(th.Panel, 0.9))
	end)
	local logo = new("Frame", {
		Parent = topBar, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(10, 28), BorderSizePixel = 0,
	})
	corner(logo, 5)
	self:_accent(logo, "BackgroundColor3")
	label({
		Parent = topBar, Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -200, 1, 0),
		Text = opts.Title or "UI Library", Font = Enum.Font.GothamBold, TextSize = 21,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if opts.Subtitle then
		label({
			Parent = topBar, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0),
			Size = UDim2.fromOffset(120, 22), Text = opts.Subtitle, TextSize = 14,
			TextColor3 = th.SubText, TextXAlignment = Enum.TextXAlignment.Right,
		})
	end
	local closeBtn = new("TextButton", {
		Parent = topBar, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(40, 40), BackgroundColor3 = th.Element, Text = "X", TextColor3 = th.Text,
		Font = Enum.Font.GothamBold, TextSize = 17, AutoButtonColor = false, BorderSizePixel = 0,
	})
	corner(closeBtn, 999)
	closeBtn.InputBegan:Connect(function(i)
		if isPress(i) then
			tween(closeBtn, { BackgroundColor3 = Color3.fromRGB(200, 60, 70) }, 0.12)
		end
	end)
	closeBtn.InputEnded:Connect(function(i)
		if isPress(i) then
			tween(closeBtn, { BackgroundColor3 = th.Element }, 0.2)
		end
	end)
	closeBtn.Activated:Connect(function()
		self:Hide()
	end)
	makeDraggable(self, topBar, main, function(pos)
		self._restPos = pos
	end)

	-- sidebar (tabs + profile)
	local SIDE_W = 214
	local TOP_H = 56
	local sidebar = new("Frame", {
		Parent = main, Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.new(0, SIDE_W, 1, -TOP_H),
		BackgroundColor3 = th.Panel, BorderSizePixel = 0,
	})
	self._sidebar = sidebar
	self._tabList = new("ScrollingFrame", {
		Parent = sidebar, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -86),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	list(self._tabList, 5)
	makeScrollbar(self, self._tabList)

	local profile = new("Frame", {
		Parent = sidebar, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 62), BackgroundColor3 = th.Element, BorderSizePixel = 0,
	})
	corner(profile, 14)
	local avatar = new("ImageLabel", {
		Parent = profile, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(44, 44), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
	})
	corner(avatar, 999)
	local av = stroke(avatar, WHITE, 0.5, 2)
	self:_accent(av, "Color")
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(
				LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok and avatar.Parent then
			avatar.Image = img
		end
	end)
	local gearW = opts.Settings ~= false and 50 or 0
	label({
		Parent = profile, Position = UDim2.fromOffset(62, 11), Size = UDim2.new(1, -(62 + gearW + 4), 0, 22),
		Text = LocalPlayer.DisplayName, Font = Enum.Font.GothamBold, TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label({
		Parent = profile, Position = UDim2.fromOffset(62, 33), Size = UDim2.new(1, -(62 + gearW + 4), 0, 18),
		Text = "@" .. LocalPlayer.Name, TextColor3 = th.SubText, TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	-- settings gear lives in the profile card (Settings tab opens from here)
	local gear = new("TextButton", {
		Parent = profile, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(38, 38), BackgroundColor3 = th.Panel, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0, Visible = opts.Settings ~= false,
	})
	corner(gear, 11)
	self._gearBtn = gear
	self._gearIcon = newIcon(gear, "settings", 24, th.SubText)
	self._gearIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	self._gearIcon.Position = UDim2.fromScale(0.5, 0.5)
	if not self._gearIcon.Visible then
		gear.Text = "SET"
		gear.Font = Enum.Font.GothamBold
		gear.TextSize = 12
		gear.TextColor3 = th.SubText
	end

	-- content area
	self._pages = new("Frame", {
		Parent = main, Position = UDim2.fromOffset(SIDE_W, TOP_H), Size = UDim2.new(1, -SIDE_W, 1, -TOP_H),
		BackgroundTransparency = 1, ClipsDescendants = true,
	})

	-- resize grip (bottom right)
	local grip = new("TextButton", {
		Parent = main, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0),
		Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Text = "", ZIndex = 20,
	})
	for _, p in ipairs({ { 9, 9 }, { 9, 17 }, { 17, 9 }, { 9, 25 }, { 17, 17 }, { 25, 9 } }) do
		local d = new("Frame", {
			Parent = grip, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -p[1], 1, -p[2]),
			Size = UDim2.fromOffset(4, 4), BackgroundColor3 = th.SubText, BackgroundTransparency = 0.3,
			BorderSizePixel = 0, ZIndex = 21,
		})
		corner(d, 999)
	end
	local resizing, lastPos = false, nil
	grip.InputBegan:Connect(function(input)
		if isPress(input) then
			resizing, lastPos = true, input.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					resizing = false
				end
			end)
		end
	end)
	self:_connect(UserInputService.InputChanged, function(input)
		if resizing and isMove(input) then
			local d = input.Position - lastPos
			lastPos = input.Position
			local sc = self._scale.Scale
			local vp = gui.AbsoluteSize
			local w, h = main.Size.X.Offset, main.Size.Y.Offset
			local maxW = math.max(MIN_W, vp.X * 0.98 / sc)
			local maxH = math.max(MIN_H, (vp.Y - (self._inset or 0)) * 0.97 / sc)
			local nw = math.clamp(w + d.X / sc, MIN_W, maxW)
			local nh = math.clamp(h + d.Y / sc, MIN_H, maxH)
			self._frame = Vector2.new(nw, nh)
			main.Size = UDim2.fromOffset(nw, nh)
			main.Position = main.Position + UDim2.fromOffset((nw - w) * sc / 2, (nh - h) * sc / 2)
			self._restPos = main.Position
			self:_applyLayout()
		end
	end)

	-- notifications (bottom right by default, slide in from the side)
	self._toastW = opts.NotifyWidth or 340
	self._toastCount = 0
	self._toastActive, self._toastQueue = {}, {}
	self.MaxNotifications = opts.MaxNotifications or 4
	self._toasts = new("Frame", {
		Parent = gui, Size = UDim2.fromOffset(self._toastW, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, ZIndex = 50,
	})
	self._toastLayout = list(self._toasts, 8)
	self:SetNotifyPosition(opts.NotifyPosition or "BottomRight")

	-- floating open/close button: draggable, optional photo, squash animation, snaps to the screen edge
	local FAB = opts.ToggleSize or 62
	local fab = new("TextButton", {
		Name = "ToggleButton", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(FAB, FAB), Position = UDim2.new(0, 14 + FAB / 2, 0.5, 0),
		Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 40,
	})
	corner(fab, 999)
	self._fabStroke = stroke(fab, WHITE, 0.7, 2)
	local fabScale = new("UIScale", { Parent = fab })
	self:_accent(fab, "BackgroundColor3")
	self._fabBars = new("Frame", {
		Parent = fab, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 41,
	})
	self._fabBarList = {}
	for i = 1, 3 do
		local bar = new("Frame", {
			Parent = self._fabBars, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = WHITE,
			BorderSizePixel = 0, ZIndex = 42,
		})
		corner(bar, 4)
		self._fabBarList[i] = bar
	end
	self._fabImage = new("ImageLabel", {
		Parent = fab, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
		Visible = false, ZIndex = 41,
	})
	corner(self._fabImage, 999)
	self._fab = fab
	self:SetToggleSize(FAB)

	fab.InputBegan:Connect(function(input)
		if isPress(input) then
			tween(fabScale, { Scale = 0.78 }, 0.1)
		end
	end)
	fab.InputEnded:Connect(function(input)
		if isPress(input) then
			tween(fabScale, { Scale = 1 }, 0.5, Enum.EasingStyle.Elastic)
		end
	end)
	local function snapFab()
		local vp = gui.AbsoluteSize
		local half = self._fabSize / 2
		local cx = fab.AbsolutePosition.X + fab.AbsoluteSize.X / 2
		local cy = fab.AbsolutePosition.Y + fab.AbsoluteSize.Y / 2
		local x = cx < vp.X / 2 and (10 + half) or (vp.X - 10 - half)
		local y = math.clamp(cy, 10 + half, math.max(10 + half, vp.Y - 10 - half))
		tween(fab, { Position = UDim2.fromOffset(x, y) }, 0.4, Enum.EasingStyle.Back)
	end
	makeDraggable(self, fab, fab, nil, function()
		self:Toggle()
	end, snapFab)
	fab.Visible = opts.ToggleButton ~= false

	-- keyboard toggle (desktop)
	local key = opts.ToggleKey or Enum.KeyCode.RightShift
	self:_connect(UserInputService.InputBegan, function(input, processed)
		if not processed and input.KeyCode == key then
			self:Toggle()
		end
	end)

	if opts.Settings ~= false then
		self:_buildSettings()
	end

	task.defer(function()
		if not self._selected and self._tabs[1] then
			self:SelectTab(self._tabs[1])
		end
	end)

	if splash then
		splash:Set(66, "Preparing tabs", 88)
	end
	if opts.OpenOnStart ~= false then
		task.defer(function()
			if splash then
				splash:Finish(function()
					self:Show()
				end)
			else
				self:Show()
			end
		end)
	end

	self:_updateScale()
	if opts.ToggleImage then
		self:SetToggleImage(opts.ToggleImage)
	end

	return self
end

return Library
