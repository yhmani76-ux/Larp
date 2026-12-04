--[[
	MobileUILib - phone-friendly Luau UI library

	Quick start:

		local Library = loadstring(readfile("MobileUILib.lua"))()   -- or require(module)

		local Window = Library:CreateWindow({
			Title = "My Hub",
			Subtitle = "v1.0",
			Accent = Color3.fromRGB(88, 101, 242),
		})

		Window:AddDiscordTab({
			Name = "Home",
			Invite = "https://discord.gg/yourcode",
			Updates = "v1.0\n- First release\n- Added toggles",
			GameName = nil,            -- nil = auto from the place
		})

		local Main = Window:AddTab("Main")
		Main:AddSection("Player")
		Main:AddToggle({ Name = "Auto Farm", Description = "Farms for you.", Default = false,
			Callback = function(v) print("farm", v) end })
		Main:AddButton({ Name = "Rejoin", Description = "Rejoin this server.", ButtonText = "Go",
			Callback = function() print("rejoin") end })
		Main:AddSlider({ Name = "Walk Speed", Description = "How fast you move.",
			Min = 16, Max = 120, Default = 16, Increment = 1,
			Callback = function(v) print(v) end })
		Main:AddColorPicker({ Name = "ESP Color", Description = "Color of the outline.",
			Default = Color3.fromRGB(255, 0, 0), Callback = function(c) print(c) end })
		Main:AddTextBox({ Name = "Target", Description = "Type a name then press Apply.",
			Placeholder = "Username", ButtonText = "Apply", Callback = function(text) print(text) end })

	A Settings tab (UI size, accent color, transparency, floating button, destroy)
	is added automatically. Pass Settings = false to CreateWindow to skip it.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer

local THEME = {
	Background = Color3.fromRGB(16, 16, 22),
	Panel = Color3.fromRGB(24, 24, 32),
	Element = Color3.fromRGB(33, 33, 44),
	ElementHover = Color3.fromRGB(44, 44, 58),
	Track = Color3.fromRGB(58, 58, 74),
	Text = Color3.fromRGB(240, 240, 246),
	SubText = Color3.fromRGB(150, 150, 168),
	Accent = Color3.fromRGB(88, 101, 242),
	Online = Color3.fromRGB(59, 165, 93),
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
	props.TextSize = props.TextSize or 14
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
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = cfg.LayoutOrder or 3,
	})
	local track = new("Frame", {
		Parent = hit,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(1, -20, 0, 8),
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
		Size = UDim2.fromOffset(20, 20),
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

	local dragging = false
	local function fromInput(input)
		local w = track.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local a = math.clamp((input.Position.X - track.AbsolutePosition.X) / w, 0, 1)
		setValue(min + (max - min) * a)
	end

	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			page.ScrollingEnabled = false
			tween(knob, { Size = UDim2.fromOffset(26, 26) }, 0.12)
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
			page.ScrollingEnabled = true
			tween(knob, { Size = UDim2.fromOffset(20, 20) }, 0.12)
		end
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

function Window:_updateScale()
	local vp = self.Gui.AbsoluteSize
	local base = self._baseSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	local fit = math.clamp(math.min(vp.X * 0.94 / base.X, vp.Y * 0.92 / base.Y), 0.5, 1.6)
	local maxFit = math.min(vp.X * 0.98 / base.X, vp.Y * 0.98 / base.Y)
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
	main.Position = self._restPos + UDim2.fromOffset(0, 28)
	tween(main, { GroupTransparency = self.BaseTransparency, Position = self._restPos }, 0.28, Enum.EasingStyle.Back)
	tween(self._fab, { Rotation = 90 }, 0.3, Enum.EasingStyle.Back)
end

function Window:Hide()
	if not self.IsOpen then
		return
	end
	self.IsOpen = false
	self._token += 1
	local token = self._token
	local main = self._main
	tween(main, { GroupTransparency = 1, Position = self._restPos + UDim2.fromOffset(0, 28) }, 0.2)
	tween(self._fab, { Rotation = 0 }, 0.3, Enum.EasingStyle.Back)
	task.delay(0.22, function()
		if self._token == token and main.Parent then
			main.Visible = false
			main.Position = self._restPos
		end
	end)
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
	self.Gui:Destroy()
end

function Window:Notify(o)
	o = o or {}
	local th = self.Theme
	local toast = new("CanvasGroup", {
		Parent = self._toasts,
		Size = UDim2.fromOffset(300, 58),
		BackgroundColor3 = th.Panel,
		BorderSizePixel = 0,
		GroupTransparency = 1,
	})
	corner(toast, 10)
	local bar = new("Frame", { Parent = toast, Size = UDim2.new(0, 4, 1, 0), BorderSizePixel = 0 })
	self:_accent(bar, "BackgroundColor3")
	label({
		Parent = toast, Position = UDim2.fromOffset(16, 7), Size = UDim2.new(1, -26, 0, 20),
		Text = o.Title or "Notice", Font = Enum.Font.GothamBold, TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label({
		Parent = toast, Position = UDim2.fromOffset(16, 29), Size = UDim2.new(1, -26, 0, 20),
		Text = o.Content or "", TextColor3 = th.SubText, TextSize = 13,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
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
	tab.Page.Position = UDim2.fromOffset(0, 16)
	tab.Page.Visible = true
	tween(tab.Page, { Position = UDim2.fromOffset(0, 0) }, 0.25, Enum.EasingStyle.Quint)
end

function Window:AddTab(o)
	if type(o) == "string" then
		o = { Name = o }
	end
	o = o or {}
	local th = self.Theme
	local tab = setmetatable({
		Window = self,
		Name = o.Name or "Tab",
		IsSettings = o.IsSettings,
		_order = 0,
	}, Tab)

	local btn = new("TextButton", {
		Parent = self._tabList,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = th.Element,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		LayoutOrder = o.IsSettings and 1000 or (#self._tabs + 1),
	})
	corner(btn, 10)
	tab.Button = btn
	tab._text = label({
		Parent = btn, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -22, 1, 0),
		Text = tab.Name, Font = Enum.Font.GothamMedium, TextSize = 16,
		TextColor3 = th.SubText, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	tab._bar = new("Frame", {
		Parent = btn, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.fromOffset(4, 0), BorderSizePixel = 0,
	})
	corner(tab._bar, 4)
	self:_accent(tab._bar, "BackgroundColor3")

	tab.Page = new("ScrollingFrame", {
		Parent = self._pages,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
	})
	self:_accent(tab.Page, "ScrollBarImageColor3")
	padding(tab.Page, 12, 12, 12, 14)
	list(tab.Page, 8)

	function tab:_setSelected(sel)
		tween(btn, { BackgroundTransparency = sel and 0 or 1 }, 0.2)
		tween(tab._text, { TextColor3 = sel and th.Text or th.SubText }, 0.2)
		tween(tab._bar, { Size = UDim2.fromOffset(4, sel and 22 or 0) }, 0.25, Enum.EasingStyle.Back)
	end

	btn.Activated:Connect(function()
		self:SelectTab(tab)
	end)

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

function Tab:_nextOrder()
	self._order += 1
	return self._order
end

function Tab:_row(name, desc, clickable)
	local th = self.Window.Theme
	local row = new(clickable and "TextButton" or "Frame", {
		Parent = self.Page,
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
	corner(row, 10)
	padding(row, 12)
	list(row, 6)

	local top = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = 1,
	})
	label({
		Parent = top, Size = UDim2.new(1, -76, 1, 0), Text = name or "",
		Font = Enum.Font.GothamMedium, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if desc and desc ~= "" then
		label({
			Parent = row, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Text = desc, TextColor3 = th.SubText, TextSize = 13, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 2,
		})
	end
	return row, top
end

function Tab:_card()
	local th = self.Window.Theme
	local card = new("Frame", {
		Parent = self.Page,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = th.Element,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = self:_nextOrder(),
	})
	corner(card, 12)
	list(card, 0)
	return card
end

function Tab:AddSection(text)
	local lbl = label({
		Parent = self.Page, Size = UDim2.new(1, 0, 0, 22), Text = string.upper(text or ""),
		Font = Enum.Font.GothamBold, TextSize = 12, LayoutOrder = self:_nextOrder(),
	})
	self.Window:_accent(lbl, "TextColor3")
	return lbl
end

function Tab:AddLabel(text)
	return label({
		Parent = self.Page, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		Text = text or "", TextColor3 = self.Window.Theme.SubText, TextSize = 14, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = self:_nextOrder(),
	})
end

function Tab:AddToggle(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, true)
	local state = o.Default == true
	local OFF = Color3.fromRGB(64, 64, 82)

	local track = new("Frame", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(50, 26), BackgroundColor3 = OFF, BorderSizePixel = 0,
	})
	corner(track, 999)
	local knob = new("Frame", {
		Parent = track, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(20, 20), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	})
	corner(knob, 999)

	local function render(t)
		tween(track, { BackgroundColor3 = state and th.Accent or OFF }, t)
		tween(knob, { Position = state and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, t, Enum.EasingStyle.Back)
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
	return obj
end

function Tab:AddButton(o)
	local win = self.Window
	local row, top = self:_row(o.Name, o.Description, true)
	local pill = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(72, 26), Text = o.ButtonText or "Run", Font = Enum.Font.GothamBold,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0,
	})
	pill.BackgroundTransparency = 0
	corner(pill, 8)
	win:_accent(pill, "BackgroundColor3")
	row.Activated:Connect(function()
		tween(pill, { Size = UDim2.fromOffset(62, 22) }, 0.08).Completed:Connect(function()
			tween(pill, { Size = UDim2.fromOffset(72, 26) }, 0.15, Enum.EasingStyle.Back)
		end)
		fire(o.Callback)
	end)
	return row
end

function Tab:AddSlider(o)
	local win = self.Window
	local row, top = self:_row(o.Name, o.Description, false)
	local suffix = o.Suffix or ""
	local valueLabel = label({
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(70, 22), Font = Enum.Font.GothamBold, TextSize = 15,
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
	return {
		Set = function(v)
			slider.Set(v)
		end,
		Get = slider.Get,
	}
end

function Tab:AddColorPicker(o)
	local win = self.Window
	local th = win.Theme
	local row, top = self:_row(o.Name, o.Description, false)
	local color = o.Default or Color3.fromRGB(255, 255, 255)
	local h, s, v = color:ToHSV()
	local PANEL_H = 132

	local swatch = new("TextButton", {
		Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(56, 26), BackgroundColor3 = color, Text = "", AutoButtonColor = false,
		BorderSizePixel = 0,
	})
	corner(swatch, 8)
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
		Parent = panel, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = "#" .. color:ToHex():upper(), PlaceholderText = "#RRGGBB", TextColor3 = th.Text,
		PlaceholderColor3 = th.SubText, Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
		LayoutOrder = 4,
	})
	corner(hexBox, 8)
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
	apply(true)
	-- initial gradients
	satS.Gradient.Color = ColorSequence.new(Color3.fromHSV(h, 0, v), Color3.fromHSV(h, 1, v))
	valS.Gradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(h, s, 1))

	local open = false
	swatch.Activated:Connect(function()
		open = not open
		if open then
			panel.Visible = true
			tween(panel, { Size = UDim2.new(1, 0, 0, PANEL_H) }, 0.25, Enum.EasingStyle.Quint)
		else
			tween(panel, { Size = UDim2.new(1, 0, 0, 0) }, 0.2).Completed:Connect(function()
				if not open then
					panel.Visible = false
				end
			end)
		end
	end)

	return {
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
	}
end

function Tab:AddTextBox(o)
	local win = self.Window
	local th = win.Theme
	local row = self:_row(o.Name, o.Description, false)
	local line = new("Frame", {
		Parent = row, Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, LayoutOrder = 3,
	})
	local box = new("TextBox", {
		Parent = line, Size = UDim2.new(1, -92, 1, 0), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = o.Default or "", PlaceholderText = o.Placeholder or "Type here...", TextColor3 = th.Text,
		PlaceholderColor3 = th.SubText, Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
	})
	corner(box, 8)
	padding(box, 0, 0, 10, 10)
	local btn = new("TextButton", {
		Parent = line, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 84, 1, 0), Text = o.ButtonText or "Apply", TextColor3 = WHITE,
		Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false, BorderSizePixel = 0,
	})
	corner(btn, 8)
	win:_accent(btn, "BackgroundColor3")
	btn.Activated:Connect(function()
		tween(btn, { Size = UDim2.new(0, 76, 1, -4), Position = UDim2.new(1, 0, 0, 2) }, 0.08).Completed:Connect(function()
			tween(btn, { Size = UDim2.new(0, 84, 1, 0), Position = UDim2.new(1, 0, 0, 0) }, 0.15, Enum.EasingStyle.Back)
		end)
		fire(o.Callback, box.Text)
	end)
	return {
		Set = function(t)
			box.Text = t
		end,
		Get = function()
			return box.Text
		end,
	}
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
	local tab = self:AddTab({ Name = o.Name or "Home" })
	local link = o.Invite or "https://discord.gg/"

	-- server card ------------------------------------------------------
	local card = tab:_card()
	local banner = new("ImageLabel", {
		Parent = card, Size = UDim2.new(1, 0, 0, 100), BackgroundColor3 = th.Accent, BorderSizePixel = 0,
		Image = o.Banner or "", ScaleType = Enum.ScaleType.Crop, LayoutOrder = 1, ZIndex = 2,
	})
	local grad = new("UIGradient", { Rotation = 25, Parent = banner })
	self:_onAccent(function(c)
		grad.Color = ColorSequence.new(c, c:Lerp(Color3.new(0, 0, 0), 0.55))
	end)
	local icon = new("ImageLabel", {
		Parent = banner, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 1, 0),
		Size = UDim2.fromOffset(64, 64), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = o.Icon or "", ScaleType = Enum.ScaleType.Crop, ZIndex = 3,
	})
	corner(icon, 999)
	stroke(icon, th.Element, 0, 4)

	local info = new("Frame", {
		Parent = card, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, LayoutOrder = 2, ZIndex = 1,
	})
	padding(info, 40, 14, 14, 14)
	list(info, 8)

	local nameLbl = label({
		Parent = info, Size = UDim2.new(1, 0, 0, 24), Text = o.ServerName or "Discord Server",
		Font = Enum.Font.GothamBold, TextSize = 19, LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local stats = new("Frame", {
		Parent = info, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	list(stats, 16, true)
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
			TextColor3 = th.SubText, TextSize = 14, LayoutOrder = 2,
		})
	end
	local onlineLbl = stat(th.Online, "-- online", 1)
	local membersLbl = stat(th.SubText, "-- members", 2)

	local joinRow = new("Frame", {
		Parent = info, Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 3,
	})
	local linkBox = new("TextBox", {
		Parent = joinRow, Size = UDim2.new(1, -100, 1, 0), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Text = link, TextColor3 = th.Text, Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, TextEditable = false,
	})
	corner(linkBox, 8)
	padding(linkBox, 0, 0, 10, 10)
	local joinBtn = new("TextButton", {
		Parent = joinRow, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 92, 1, 0), Text = "Join", TextColor3 = WHITE, Font = Enum.Font.GothamBold,
		TextSize = 15, AutoButtonColor = false, BorderSizePixel = 0,
	})
	corner(joinBtn, 8)
	self:_accent(joinBtn, "BackgroundColor3")

	local joinToken = 0
	joinBtn.Activated:Connect(function()
		joinToken += 1
		local mine = joinToken
		local ok = copyText(link)
		joinBtn.Text = ok and "Copied!" or "Copy link"
		if ok then
			self:Notify({ Title = "Invite copied", Content = link })
		else
			self:Notify({ Title = "Copy not supported", Content = "Hold the link box and copy it by hand." })
			linkBox.TextEditable = true
		end
		tween(joinBtn, { Size = UDim2.new(0, 84, 1, -4), Position = UDim2.new(1, 0, 0, 2) }, 0.08).Completed:Connect(function()
			tween(joinBtn, { Size = UDim2.new(0, 92, 1, 0), Position = UDim2.new(1, 0, 0, 0) }, 0.15, Enum.EasingStyle.Back)
		end)
		task.delay(1.6, function()
			if joinToken == mine and joinBtn.Parent then
				joinBtn.Text = "Join"
			end
		end)
	end)

	-- live info from the invite API (needs an executor with request + writefile for images)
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
	padding(updPad, 14)
	list(updPad, 6)
	local updTitle = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 20), Text = "UPDATES", Font = Enum.Font.GothamBold,
		TextSize = 12, LayoutOrder = 1,
	})
	self:_accent(updTitle, "TextColor3")
	local updBody = label({
		Parent = updPad, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, RichText = true, TextSize = 14, TextYAlignment = Enum.TextYAlignment.Top,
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
	padding(gPad, 14)
	list(gPad, 8)
	local gTitle = label({
		Parent = gPad, Size = UDim2.new(1, 0, 0, 20), Text = "GAME", Font = Enum.Font.GothamBold,
		TextSize = 12, LayoutOrder = 1,
	})
	self:_accent(gTitle, "TextColor3")
	local gRow = new("Frame", {
		Parent = gPad, Size = UDim2.new(1, 0, 0, 60), BackgroundTransparency = 1, LayoutOrder = 2,
	})
	local gIcon = new("ImageLabel", {
		Parent = gRow, Size = UDim2.fromOffset(60, 60), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150",
	})
	corner(gIcon, 12)
	local gName = label({
		Parent = gRow, Position = UDim2.fromOffset(72, 6), Size = UDim2.new(1, -72, 0, 22),
		Text = o.GameName or "Loading...", Font = Enum.Font.GothamBold, TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local gPlayers = label({
		Parent = gRow, Position = UDim2.fromOffset(72, 32), Size = UDim2.new(1, -72, 0, 20),
		TextColor3 = th.SubText, TextSize = 14,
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

	return tab
end

----------------------------------------------------------------------
-- settings tab
----------------------------------------------------------------------

function Window:_buildSettings()
	local tab = self:AddTab({ Name = "Settings", IsSettings = true })
	tab:AddSection("Appearance")
	tab:AddSlider({
		Name = "UI Size", Description = "Make the whole window bigger or smaller.",
		Min = 0.6, Max = 1.3, Default = 1, Increment = 0.05,
		Callback = function(v) self:SetUserScale(v) end,
	})
	tab:AddColorPicker({
		Name = "Accent Color", Description = "Changes buttons, sliders and highlights.",
		Default = self.Theme.Accent, Callback = function(c) self:SetAccent(c) end,
	})
	tab:AddSlider({
		Name = "Transparency", Description = "Make the window see-through.",
		Min = 0, Max = 50, Default = 0, Increment = 1, Suffix = "%",
		Callback = function(v) self:SetTransparency(v / 100) end,
	})
	tab:AddToggle({
		Name = "Floating Button", Description = "Show the round open/close button. Keep it on if you play on phone.",
		Default = true, Callback = function(v) self:SetFloatingButton(v) end,
	})
	tab:AddSection("Danger zone")
	tab:AddButton({
		Name = "Destroy UI", Description = "Removes this UI completely.", ButtonText = "Destroy",
		Callback = function() self:Destroy() end,
	})
	return tab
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

	self._accentFns, self._conns, self._tabs = {}, {}, {}
	self.IsOpen = false
	self.UserScale = 1
	self.BaseTransparency = 0
	self._token = 0
	self._baseSize = opts.Size or Vector2.new(660, 380)
	self._restPos = UDim2.fromScale(0.5, 0.5)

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

	local main = new("CanvasGroup", {
		Name = "Window", Parent = gui, AnchorPoint = Vector2.new(0.5, 0.5), Position = self._restPos,
		Size = UDim2.fromOffset(self._baseSize.X, self._baseSize.Y), BackgroundColor3 = th.Background,
		BorderSizePixel = 0, GroupTransparency = 1, Visible = false,
	})
	corner(main, 16)
	stroke(main, Color3.fromRGB(70, 70, 92), 0.4, 1)
	self._main = main
	self._scale = new("UIScale", { Parent = main })
	self:_connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_updateScale()
	end)
	self:_updateScale()

	-- top bar
	local topBar = new("Frame", {
		Parent = main, Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
		Active = true,
	})
	label({
		Parent = topBar, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -80, 1, 0),
		Text = opts.Title or "UI Library", Font = Enum.Font.GothamBold, TextSize = 19,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if opts.Subtitle then
		local sub = label({
			Parent = topBar, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0),
			Size = UDim2.fromOffset(120, 20), Text = opts.Subtitle, TextSize = 13,
			TextColor3 = th.SubText, TextXAlignment = Enum.TextXAlignment.Right,
		})
		sub.Name = "Subtitle"
	end
	local closeBtn = new("TextButton", {
		Parent = topBar, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(36, 36), BackgroundColor3 = th.Element, Text = "X", TextColor3 = th.Text,
		Font = Enum.Font.GothamBold, TextSize = 16, AutoButtonColor = false, BorderSizePixel = 0,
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
	local SIDE_W = 176
	local sidebar = new("Frame", {
		Parent = main, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(0, SIDE_W, 1, -48),
		BackgroundColor3 = th.Panel, BorderSizePixel = 0,
	})
	self._tabList = new("ScrollingFrame", {
		Parent = sidebar, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 1, -82),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	list(self._tabList, 6)

	local profile = new("Frame", {
		Parent = sidebar, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, 60), BackgroundColor3 = th.Element, BorderSizePixel = 0,
	})
	corner(profile, 12)
	local avatar = new("ImageLabel", {
		Parent = profile, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(40, 40), BackgroundColor3 = th.Panel, BorderSizePixel = 0,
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
	label({
		Parent = profile, Position = UDim2.fromOffset(58, 11), Size = UDim2.new(1, -64, 0, 20),
		Text = LocalPlayer.DisplayName, Font = Enum.Font.GothamBold, TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label({
		Parent = profile, Position = UDim2.fromOffset(58, 31), Size = UDim2.new(1, -64, 0, 18),
		Text = "@" .. LocalPlayer.Name, TextColor3 = th.SubText, TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	-- content area
	self._pages = new("Frame", {
		Parent = main, Position = UDim2.fromOffset(SIDE_W, 48), Size = UDim2.new(1, -SIDE_W, 1, -48),
		BackgroundTransparency = 1, ClipsDescendants = true,
	})

	-- toasts
	self._toasts = new("Frame", {
		Parent = gui, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		ZIndex = 50,
	})
	local tl = list(self._toasts, 6)
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- floating open/close button
	local fab = new("TextButton", {
		Name = "ToggleButton", Parent = gui, Size = UDim2.fromOffset(58, 58),
		Position = UDim2.new(0, 14, 0.5, -29), Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		ZIndex = 40,
	})
	corner(fab, 999)
	stroke(fab, WHITE, 0.75, 2)
	self:_accent(fab, "BackgroundColor3")
	for i = 1, 3 do
		local bar = new("Frame", {
			Parent = fab, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, (i - 2) * 9),
			Size = UDim2.fromOffset(24, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0,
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

	-- if no user tab was added, open settings
	task.defer(function()
		if not self._selected and self._tabs[1] then
			self:SelectTab(self._tabs[1])
		end
	end)

	if opts.OpenOnStart ~= false then
		task.defer(function()
			self:Show()
		end)
	end

	return self
end

return Library
