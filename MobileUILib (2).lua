--[[
	MobileUILib v3 - phone-friendly Luau UI library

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

local PRESETS = {
	Blurple = Color3.fromRGB(88, 101, 242),
	Red = Color3.fromRGB(237, 66, 69),
	Green = Color3.fromRGB(59, 165, 93),
	Pink = Color3.fromRGB(235, 90, 170),
	Orange = Color3.fromRGB(250, 140, 40),
	Cyan = Color3.fromRGB(40, 190, 220),
}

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

local function tween(inst, props, t, style, dir)
	local tw = TweenService:Create(
		inst,
		TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	)
	tw:Play()
	return tw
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
	props.TextColor3 = props.TextColor3 or THEME.Text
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
	scroll.ScrollBarThickness = 0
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
local function makeDraggable(win, handle, target, onDrag, onTap)
	local dragging, moved = false, false
	local dragStart, startPos
	handle.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging, moved = true, false
			dragStart, startPos = input.Position, target.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if not moved and onTap then
						onTap()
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
Library.Version = "3.0"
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

function Window:_onAccent(fn)
	table.insert(self._accentFns, fn)
	fn(self.Theme.Accent)
end

function Window:_accent(inst, prop)
	self:_onAccent(function(c)
		inst[prop] = c
	end)
end

function Window:SetAccent(color)
	self.Theme.Accent = color
	for _, fn in ipairs(self._accentFns) do
		fn(color)
	end
end

function Window:SetUserScale(n)
	self.UserScale = n
	self:_updateScale()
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

function Window:_homePos()
	return UDim2.new(0.5, 0, 0.5, (self._inset or 0) / 2)
end

function Window:ResetWindow()
	self._main.Size = UDim2.fromOffset(self._baseSize.X, self._baseSize.Y)
	self._restPos = self:_homePos()
	self._main.Position = self._restPos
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
	local fit = math.clamp(math.min(vp.X * 0.96 / base.X, availY * 0.95 / base.Y), 0.45, 1.6)
	local maxFit = math.min(vp.X * 0.99 / base.X, availY * 0.99 / base.Y)
	self._scale.Scale = math.min(fit * self.UserScale, maxFit)
end

function Window:Show()
	if self.IsOpen then
		return
	end
	self.IsOpen = true
	self._token += 1
	local main = self._main
	main.Visible = true
	main.GroupTransparency = 1
	main.Position = self._restPos + UDim2.fromOffset(0, 30)
	tween(main, { GroupTransparency = self.BaseTransparency, Position = self._restPos }, 0.32, Enum.EasingStyle.Back)
	tween(self._fab, { Rotation = 90 }, 0.3, Enum.EasingStyle.Back)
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
	tween(main, { GroupTransparency = 1, Position = self._restPos + UDim2.fromOffset(0, 30) }, 0.2)
	tween(self._fab, { Rotation = 0 }, 0.3, Enum.EasingStyle.Back)
	self:_applyBlur()
	task.delay(0.22, function()
		if self._token == token and main.Parent then
			main.Visible = false
			main.Position = self._restPos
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

function Window:Notify(o)
	o = o or {}
	local th = self.Theme
	local toast = new("CanvasGroup", {
		Parent = self._toasts,
		Size = UDim2.fromOffset(320, 62),
		BackgroundColor3 = th.Panel,
		BorderSizePixel = 0,
		GroupTransparency = 1,
	})
	corner(toast, 12)
	local bar = new("Frame", { Parent = toast, Size = UDim2.new(0, 5, 1, 0), BorderSizePixel = 0 })
	if TYPE_COLORS[o.Type] then
		bar.BackgroundColor3 = TYPE_COLORS[o.Type]
	else
		self:_accent(bar, "BackgroundColor3")
	end
	label({
		Parent = toast, Position = UDim2.fromOffset(18, 8), Size = UDim2.new(1, -28, 0, 22),
		Text = o.Title or "Notice", Font = Enum.Font.GothamBold, TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label({
		Parent = toast, Position = UDim2.fromOffset(18, 32), Size = UDim2.new(1, -28, 0, 22),
		Text = o.Content or "", TextColor3 = th.SubText, TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	toast.Position = UDim2.fromOffset(0, -10)
	tween(toast, { GroupTransparency = 0 }, 0.25)
	task.delay(o.Duration or 3, function()
		if not toast.Parent then
			return
		end
		local tw = tween(toast, { GroupTransparency = 1 }, 0.3)
		tw.Completed:Wait()
		toast:Destroy()
	end)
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
	local OFF = Color3.fromRGB(64, 64, 82)

	local track = new("Frame", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(52, 28), BackgroundColor3 = OFF, BorderSizePixel = 0,
	})
	corner(track, 999)
	local knob = new("Frame", {
		Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(22, 22), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	})
	corner(knob, 999)

	local function render(t)
		tween(track, { BackgroundColor3 = state and th.Accent or OFF }, t)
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

function Tab:AddColorPicker(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, false, 70, o.Icon)
	local color = o.Default or Color3.fromRGB(255, 255, 255)
	local h, s, v = color:ToHSV()
	local PANEL_H = 140

	local swatch = new("TextButton", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(62, 28), BackgroundColor3 = color, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0,
	})
	corner(swatch, 9)
	stroke(swatch, WHITE, 0.6, 1.5)

	local panel = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1,
		ClipsDescendants = true, LayoutOrder = 3, Visible = false,
	})
	list(panel, 4)

	local hexBox
	local hueS, satS, valS

	local function apply(fromHex)
		color = Color3.fromHSV(h, s, v)
		swatch.BackgroundColor3 = color
		if satS then
			satS.Gradient.Color = ColorSequence.new(Color3.fromHSV(h, 0, v), Color3.fromHSV(h, 1, v))
			valS.Gradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1))
		end
		if hexBox and not fromHex then
			hexBox.Text = "#" .. color:ToHex():upper()
		end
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
		LayoutOrder = 1, OnChange = function(a) h = a apply() end,
	})
	satS = buildSlider(win, self.Page, panel, {
		Min = 0, Max = 1, Default = s, NoFill = true, TrackColor = WHITE,
		Gradient = ColorSequence.new(WHITE, WHITE), LayoutOrder = 2,
		OnChange = function(a) s = a apply() end,
	})
	valS = buildSlider(win, self.Page, panel, {
		Min = 0, Max = 1, Default = v, NoFill = true, TrackColor = WHITE,
		Gradient = ColorSequence.new(WHITE, WHITE), LayoutOrder = 3,
		OnChange = function(a) v = a apply() end,
	})

	hexBox = new("TextBox", {
		Parent = panel, Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = "#" .. color:ToHex():upper(), PlaceholderText = "#RRGGBB", TextColor3 = th.Text,
		PlaceholderColor3 = th.SubText, Font = Enum.Font.Gotham, TextSize = 15, ClearTextOnFocus = false,
		LayoutOrder = 4,
	})
	corner(hexBox, 9)
	hexBox.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, hexBox.Text)
		if ok and c then
			h, s, v = c:ToHSV()
			hueS.Set(h, true)
			satS.Set(s, true)
			valS.Set(v, true)
			apply(true)
		end
		hexBox.Text = "#" .. color:ToHex():upper()
	end)
	satS.Gradient.Color = ColorSequence.new(Color3.fromHSV(h, 0, v), Color3.fromHSV(h, 1, v))
	valS.Gradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1))

	local open = false
	swatch.Activated:Connect(function()
		open = not open
		if open then
			panel.Visible = true
			tween(panel, { Size = UDim2.new(1, 0, 0, PANEL_H) }, 0.28, Enum.EasingStyle.Quint)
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
			h, s, v = c:ToHSV()
			hueS.Set(h, true)
			satS.Set(s, true)
			valS.Set(v, true)
			apply()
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
		Set = function(t)
			box.Text = tostring(t)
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

function Window:AddDiscordTab(o)
	o = o or {}
	local th = self.Theme
	local tab = self:AddTab({ Name = o.Name or "Home", Icon = o.TabIcon or "home" })
	local link = o.Invite or "https://discord.gg/"

	-- server card ------------------------------------------------------
	local card = tab:_card()
	local banner = new("ImageLabel", {
		Parent = card, Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = th.Accent, BorderSizePixel = 0,
		Image = o.Banner or "", ScaleType = Enum.ScaleType.Crop, LayoutOrder = 1, ZIndex = 2,
	})
	local grad = new("UIGradient", { Rotation = 25, Parent = banner })
	self:_onAccent(function(c)
		grad.Color = ColorSequence.new(c, c:Lerp(Color3.new(0, 0, 0), 0.55))
	end)
	local icon = new("ImageLabel", {
		Parent = banner, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 1, 0),
		Size = UDim2.fromOffset(74, 74), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = o.Icon or "", ScaleType = Enum.ScaleType.Crop, ZIndex = 3,
	})
	corner(icon, 999)
	stroke(icon, th.Element, 0, 5)

	local info = new("Frame", {
		Parent = card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 1,
	})
	padding(info, 46, 16, 16, 16)
	list(info, 10)

	local nameLbl = label({
		Parent = info, Size = UDim2.new(1, 0, 0, 26), Text = o.ServerName or "Discord Server",
		Font = Enum.Font.GothamBold, TextSize = 21, LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local stats = new("Frame", {
		Parent = info, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	list(stats, 18, true)
	local function stat(color, text, order)
		local f = new("Frame", {
			Parent = stats, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, LayoutOrder = order,
		})
		list(f, 7, true).VerticalAlignment = Enum.VerticalAlignment.Center
		local dot = new("Frame", {
			Parent = f, Size = UDim2.fromOffset(10, 10), BackgroundColor3 = color, BorderSizePixel = 0, LayoutOrder = 1,
		})
		corner(dot, 999)
		return label({
			Parent = f, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = text,
			TextColor3 = th.SubText, TextSize = 15, LayoutOrder = 2,
		})
	end
	local onlineLbl = stat(th.Online, "-- online", 1)
	local membersLbl = stat(th.SubText, "-- members", 2)

	local joinRow = new("Frame", {
		Parent = info, Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = 3,
	})
	local linkBox = new("TextBox", {
		Parent = joinRow, Size = UDim2.new(1, -108, 1, 0), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = link, TextColor3 = th.Text, Font = Enum.Font.Gotham, TextSize = 15, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, TextEditable = false,
	})
	corner(linkBox, 10)
	padding(linkBox, 0, 0, 12, 12)
	local joinBtn = new("TextButton", {
		Parent = joinRow, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 100, 1, 0), Text = "Join", TextColor3 = WHITE, Font = Enum.Font.GothamBold,
		TextSize = 16, AutoButtonColor = false, BorderSizePixel = 0,
	})
	corner(joinBtn, 10)
	self:_accent(joinBtn, "BackgroundColor3")

	local joinToken = 0
	joinBtn.Activated:Connect(function()
		joinToken += 1
		local mine = joinToken
		local ok = copyText(link)
		joinBtn.Text = ok and "Copied!" or "Copy link"
		if ok then
			self:Notify({ Title = "Invite copied", Content = link, Type = "success" })
		else
			self:Notify({ Title = "Copy not supported", Content = "Hold the link box and copy it by hand.", Type = "warning" })
			linkBox.TextEditable = true
		end
		tween(joinBtn, { Size = UDim2.new(0, 92, 1, -4), Position = UDim2.new(1, 0, 0, 2) }, 0.08).Completed:Connect(function()
			tween(joinBtn, { Size = UDim2.new(0, 100, 1, 0), Position = UDim2.new(1, 0, 0, 0) }, 0.15, Enum.EasingStyle.Back)
		end)
		task.delay(1.6, function()
			if joinToken == mine and joinBtn.Parent then
				joinBtn.Text = "Join"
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

	-- updates card -----------------------------------------------------
	local upd = tab:_card()
	local updPad = new("Frame", {
		Parent = upd, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	padding(updPad, 16)
	list(updPad, 8)
	local updTitle = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 22), Text = "UPDATES", Font = Enum.Font.GothamBold,
		TextSize = 13, LayoutOrder = 1,
	})
	self:_accent(updTitle, "TextColor3")
	local updBody = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, RichText = true, TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	})
	function tab:SetUpdates(text)
		if type(text) == "table" then
			text = table.concat(text, "\n")
		end
		updBody.Text = text or ""
	end
	tab:SetUpdates(o.Updates or "No updates yet.")

	-- game card --------------------------------------------------------
	local gcard = tab:_card()
	local gPad = new("Frame", {
		Parent = gcard, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	padding(gPad, 16)
	list(gPad, 10)
	local gTitle = label({
		Parent = gPad, Size = UDim2.new(1, 0, 0, 22), Text = "GAME", Font = Enum.Font.GothamBold,
		TextSize = 13, LayoutOrder = 1,
	})
	self:_accent(gTitle, "TextColor3")
	local gRow = new("Frame", {
		Parent = gPad, Size = UDim2.new(1, 0, 0, 68), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	local gIcon = new("ImageLabel", {
		Parent = gRow, Size = UDim2.fromOffset(68, 68), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150",
	})
	corner(gIcon, 14)
	local gName = label({
		Parent = gRow, Position = UDim2.fromOffset(82, 8), Size = UDim2.new(1, -82, 0, 26),
		Text = o.GameName or "Loading...", Font = Enum.Font.GothamBold, TextSize = 18,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local gPlayers = label({
		Parent = gRow, Position = UDim2.fromOffset(82, 36), Size = UDim2.new(1, -82, 0, 22),
		TextColor3 = th.SubText, TextSize = 15,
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
			Text = o.GameInfo, TextColor3 = th.SubText, TextSize = 14, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 3,
		})
	end
	task.spawn(function()
		while gPlayers.Parent do
			gPlayers.Text = "Players: " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers
			task.wait(5)
		end
	end)

	return tab
end

----------------------------------------------------------------------
-- settings tab
----------------------------------------------------------------------

function Window:_buildSettings()
	local tab = self:AddTab({ Name = "Settings", IsSettings = true })
	local sizeSlider, picker

	tab:AddSection("Size and look")
	tab:AddDropdown({
		Name = "Size Preset", Icon = "ruler", Description = "Quick sizes for the whole window.",
		Options = { "Small", "Normal", "Large", "Huge" }, Placeholder = "Custom",
		Callback = function(name)
			local map = { Small = 0.8, Normal = 1, Large = 1.15, Huge = 1.3 }
			if sizeSlider and map[name] then
				sizeSlider.Set(map[name])
			end
		end,
	})
	sizeSlider = tab:AddSlider({
		Name = "UI Size", Icon = "maximize", Description = "Make the whole window bigger or smaller.",
		Min = 0.6, Max = 1.5, Default = 1, Increment = 0.05,
		Callback = function(v) self:SetUserScale(v) end,
	})
	tab:AddDropdown({
		Name = "Accent Preset", Icon = "palette", Description = "Quick colors for buttons, sliders and highlights.",
		Options = { "Blurple", "Red", "Green", "Pink", "Orange", "Cyan" }, Placeholder = "Custom",
		Callback = function(name)
			if picker and PRESETS[name] then
				picker.Set(PRESETS[name])
			end
		end,
	})
	picker = tab:AddColorPicker({
		Name = "Accent Color", Icon = "paintbrush", Description = "Pick any color you like.",
		Default = self.Theme.Accent, Callback = function(c) self:SetAccent(c) end,
	})
	tab:AddSlider({
		Name = "Transparency", Icon = "droplets", Description = "Make the window see-through.",
		Min = 0, Max = 50, Default = 0, Increment = 1, Suffix = "%",
		Callback = function(v) self:SetTransparency(v / 100) end,
	})
	tab:AddToggle({
		Name = "Background Blur", Icon = "focus", Description = "Blurs the game behind the window while it is open.",
		Default = self.BlurEnabled, Callback = function(v) self:SetBlur(v) end,
	})
	tab:AddToggle({
		Name = "Floating Button", Icon = "circle-dot", Description = "Round open/close button. Keep it on if you play on phone.",
		Default = true, Callback = function(v) self:SetFloatingButton(v) end,
	})
	tab:AddButton({
		Name = "Reset Window", Icon = "refresh-cw", Description = "Puts the window back to its default size and place.",
		ButtonText = "Reset", Callback = function() self:ResetWindow() end,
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

function Window:_intro(title)
	local th = self.Theme
	local splash = new("CanvasGroup", {
		Parent = self.Gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(330, 124), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		GroupTransparency = 1, ZIndex = 60,
	})
	corner(splash, 18)
	stroke(splash, th.Border, 0.4, 1)
	label({
		Parent = splash, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 36), Text = title,
		Font = Enum.Font.GothamBold, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center,
	})
	local sub = label({
		Parent = splash, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 22), Text = "Loading...",
		TextColor3 = th.SubText, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center,
	})
	local trk = new("Frame", {
		Parent = splash, Position = UDim2.new(0, 30, 0, 96), Size = UDim2.new(1, -60, 0, 7),
		BackgroundColor3 = th.Track, BorderSizePixel = 0,
	})
	corner(trk, 999)
	local fill = new("Frame", { Parent = trk, Size = UDim2.fromScale(0, 1), BorderSizePixel = 0 })
	corner(fill, 999)
	self:_accent(fill, "BackgroundColor3")

	task.spawn(function()
		tween(splash, { GroupTransparency = 0 }, 0.25)
		tween(fill, { Size = UDim2.fromScale(1, 1) }, 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		task.wait(1)
		sub.Text = "Ready!"
		task.wait(0.25)
		tween(splash, { GroupTransparency = 1 }, 0.3).Completed:Wait()
		splash:Destroy()
		if self.Gui.Parent then
			self:Show()
		end
	end)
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
	if opts.Accent then
		self.Theme.Accent = opts.Accent
	end
	local th = self.Theme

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

	self._accentFns, self._conns, self._tabs = {}, {}, {}
	self.Flags = {}
	self.IsOpen = false
	self.UserScale = 1
	self.BaseTransparency = 0
	self._token = 0
	self._tabOrder = 0
	self._baseSize = opts.Size or Vector2.new(800, 400)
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
			local maxW = math.max(560, vp.X * 0.99 / sc)
			local maxH = math.max(320, (vp.Y - (self._inset or 0)) * 0.99 / sc)
			local nw = math.clamp(w + d.X / sc, 560, maxW)
			local nh = math.clamp(h + d.Y / sc, 320, maxH)
			main.Size = UDim2.fromOffset(nw, nh)
			main.Position = main.Position + UDim2.fromOffset((nw - w) * sc / 2, (nh - h) * sc / 2)
			self._restPos = main.Position
		end
	end)

	-- toasts
	self._toasts = new("Frame", {
		Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(320, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		ZIndex = 50,
	})
	local tl = list(self._toasts, 6)
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- floating open/close button
	local fab = new("TextButton", {
		Name = "ToggleButton", Parent = gui, Size = UDim2.fromOffset(60, 60),
		Position = UDim2.new(0, 14, 0.5, -30), Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		ZIndex = 40,
	})
	corner(fab, 999)
	stroke(fab, WHITE, 0.75, 2)
	self:_accent(fab, "BackgroundColor3")
	for i = 1, 3 do
		local bar = new("Frame", {
			Parent = fab, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, (i - 2) * 9),
			Size = UDim2.fromOffset(26, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0,
		})
		corner(bar, 4)
	end
	self._fab = fab
	makeDraggable(self, fab, fab, nil, function()
		self:Toggle()
	end)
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

	if opts.OpenOnStart ~= false then
		if opts.Intro ~= false then
			self:_intro(opts.Title or "UI Library")
		else
			task.defer(function()
				self:Show()
			end)
		end
	end

	return self
end

return Library
