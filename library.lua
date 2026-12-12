--[[
	Mercy UI Library  (v1.0.0)
	Dark / blue sidebar UI for Roblox (Luau)

	Features:
	  - Always-there Main tab (profile card, stats, credits)
	  - Sidebar tabs with icons
	  - Buttons, Toggles (check mark: red = off, green = on), Labels
	  - Folders (mouse icon) that open a sub-page of buttons with a Back button
	  - Draggable window + floating open/close button

	See README.md for usage.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local Library = {}
Library.Version = "1.0.0"

Library.Theme = {
	Background = Color3.fromRGB(14, 14, 18),
	Panel = Color3.fromRGB(24, 24, 28),
	Accent = Color3.fromRGB(20, 20, 255),
	AccentDark = Color3.fromRGB(10, 10, 130),
	AccentHover = Color3.fromRGB(16, 16, 185),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(150, 150, 175),
	On = Color3.fromRGB(0, 220, 70),
	Off = Color3.fromRGB(235, 30, 40),
}

Library.Icons = {
	Check = "✓", -- indicator glyph for toggles
	Home = "🏠",
	Menu = "☰",
}

local Window = {}
Window.__index = Window
local Page = {}
Page.__index = Page
local Main = {}
Main.__index = Main

------------------------------------------------------------------
-- helpers
------------------------------------------------------------------

local function create(class, props, children)
	local inst = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do
		inst[k] = v
	end
	for _, c in ipairs(children or {}) do
		c.Parent = inst
	end
	inst.Parent = parent
	return inst
end

local function corner(parent, r)
	return create("UICorner", { Parent = parent, CornerRadius = UDim.new(0, r or 4) })
end

local function stroke(parent, color, thickness)
	return create("UIStroke", {
		Parent = parent,
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(parent, l, t, r, b)
	return create("UIPadding", {
		Parent = parent,
		PaddingLeft = UDim.new(0, l),
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r),
		PaddingBottom = UDim.new(0, b),
	})
end

local function tween(obj, props, t)
	TweenService:Create(obj, TweenInfo.new(t or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function getGuiParent()
	local ok, hui = pcall(function()
		return gethui and gethui()
	end)
	if ok and hui then
		return hui
	end
	local ok2 = pcall(function()
		return CoreGui:GetChildren()
	end)
	if ok2 then
		return CoreGui
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function isImage(icon)
	if type(icon) == "number" then
		return true
	end
	if type(icon) == "string" then
		return icon:match("^rbxassetid://") ~= nil or icon:match("^rbxasset://") ~= nil or icon:match("^%d+$") ~= nil
	end
	return false
end

local function normalizeImage(icon)
	local s = tostring(icon)
	if s:match("^%d+$") then
		return "rbxassetid://" .. s
	end
	return s
end

-- icon can be an emoji/text ("🏠") or an image ("rbxassetid://123" / 123)
local function makeIcon(parent, icon, theme, size)
	if icon == nil then
		return nil
	end
	if isImage(icon) then
		return create("ImageLabel", {
			Parent = parent,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size or 20, size or 20),
			Image = normalizeImage(icon),
		})
	end
	return create("TextLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = tostring(icon),
		TextColor3 = theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = size or 18,
	})
end

local function drawMouse(parent)
	local body = create("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 22),
		BackgroundColor3 = Color3.fromRGB(175, 175, 175),
		BorderSizePixel = 0,
	})
	corner(body, 8)
	local dark = Color3.fromRGB(60, 60, 60)
	create("Frame", {
		Parent = body,
		Position = UDim2.fromOffset(0, 9),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = dark,
		BorderSizePixel = 0,
	})
	create("Frame", {
		Parent = body,
		Position = UDim2.new(0.5, -1, 0, 0),
		Size = UDim2.fromOffset(2, 9),
		BackgroundColor3 = dark,
		BorderSizePixel = 0,
	})
	return body
end

local function setThumbnail(imageLabel, userId)
	task.spawn(function()
		local ok, img = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok and imageLabel.Parent then
			imageLabel.Image = img
		end
	end)
end

local function makeDraggable(handle, target, conns)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			handle:SetAttribute("Dragged", false)
		end
	end)
	table.insert(
		conns,
		UIS.InputChanged:Connect(function(input)
			if
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				local delta = input.Position - dragStart
				if delta.Magnitude > 6 then
					handle:SetAttribute("Dragged", true)
				end
				if handle:GetAttribute("Dragged") then
					target.Position = UDim2.new(
						startPos.X.Scale,
						startPos.X.Offset + delta.X,
						startPos.Y.Scale,
						startPos.Y.Offset + delta.Y
					)
				end
			end
		end)
	)
	table.insert(
		conns,
		UIS.InputEnded:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = false
			end
		end)
	)
end

local function newScroll(parent, theme)
	local s = create("ScrollingFrame", {
		Parent = parent,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.Accent,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
	})
	padding(s, 10, 10, 14, 10)
	return s
end

------------------------------------------------------------------
-- window
------------------------------------------------------------------

function Library:CreateWindow(opts)
	opts = opts or {}

	local theme = {}
	for k, v in pairs(Library.Theme) do
		theme[k] = v
	end
	for k, v in pairs(opts.Theme or {}) do
		theme[k] = v
	end

	local self = setmetatable({
		Theme = theme,
		Tabs = {},
		_conns = {},
		_alive = true,
		Visible = true,
		Title = opts.Title or "Mercy UI",
	}, Window)

	local gui = create("ScreenGui", {
		Name = "UI_" .. tostring(math.random(100000, 999999)),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 999,
		Parent = getGuiParent(),
	})
	self.Gui = gui

	local frame = create("Frame", {
		Parent = gui,
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = opts.Size or UDim2.fromOffset(560, 320),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(frame, 6)
	stroke(frame, theme.Accent, 2)
	self.Frame = frame

	-- top bar
	local top = create("Frame", {
		Parent = frame,
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	create("TextLabel", {
		Parent = top,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -60, 1, 0),
		Text = self.Title,
		TextColor3 = theme.Accent,
		Font = Enum.Font.GothamBold,
		TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local minimize = create("TextButton", {
		Parent = top,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = theme.AccentDark,
		Text = "—",
		TextColor3 = theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		AutoButtonColor = false,
	})
	corner(minimize, 4)
	minimize.Activated:Connect(function()
		self:SetVisible(false)
	end)
	makeDraggable(top, frame, self._conns)

	-- sidebar + content
	local side = create("ScrollingFrame", {
		Parent = frame,
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(0, 150, 1, -38),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	})
	create("UIListLayout", { Parent = side, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })
	padding(side, 6, 6, 6, 6)
	self.Sidebar = side

	self.Content = create("Frame", {
		Parent = frame,
		Position = UDim2.fromOffset(150, 38),
		Size = UDim2.new(1, -150, 1, -38),
		BackgroundColor3 = theme.Panel,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})

	-- floating open/close button
	local toggle = create("TextButton", {
		Parent = gui,
		Size = UDim2.fromOffset(46, 46),
		Position = UDim2.new(0, 16, 0.5, -23),
		BackgroundColor3 = theme.Background,
		Text = "",
		AutoButtonColor = false,
	})
	corner(toggle, 8)
	stroke(toggle, theme.Accent, 2)
	makeIcon(toggle, opts.Icon or Library.Icons.Menu, theme, 26)
	makeDraggable(toggle, toggle, self._conns)
	toggle.Activated:Connect(function()
		if toggle:GetAttribute("Dragged") then
			return
		end
		self:Toggle()
	end)

	if opts.ToggleKey then
		table.insert(
			self._conns,
			UIS.InputBegan:Connect(function(input, gpe)
				if not gpe and input.KeyCode == opts.ToggleKey then
					self:Toggle()
				end
			end)
		)
	end

	-- Main tab (always exists, always first)
	self:_buildMain(opts)
	self:SelectTab(self.MainTab)

	return self
end

function Window:SetVisible(v)
	self.Visible = v and true or false
	self.Frame.Visible = self.Visible
end

function Window:Toggle()
	self:SetVisible(not self.Visible)
end

function Window:Destroy()
	self._alive = false
	for _, c in ipairs(self._conns) do
		c:Disconnect()
	end
	self.Gui:Destroy()
end

function Window:_sidebarButton(name, icon)
	local theme = self.Theme
	local btn = create("TextButton", {
		Parent = self.Sidebar,
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = theme.AccentDark,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = #self.Tabs + 1,
	})
	corner(btn, 4)
	local box = create("Frame", {
		Parent = btn,
		Size = UDim2.new(0, 36, 1, 0),
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	})
	corner(box, 4)
	makeIcon(box, icon, theme, 18)
	create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -44, 1, 0),
		Text = name,
		TextColor3 = theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	return btn
end

function Window:ShowPage(page)
	if self.CurrentPage then
		self.CurrentPage.Frame.Visible = false
	end
	page.Frame.Visible = true
	self.CurrentPage = page
	page.Tab.Current = page
end

function Window:SelectTab(tab)
	for _, t in ipairs(self.Tabs) do
		tween(t.Button, { BackgroundColor3 = (t == tab) and self.Theme.Accent or self.Theme.AccentDark })
	end
	self.CurrentTab = tab
	self:ShowPage(tab.Current or tab)
end

function Window:CreateTab(opts)
	opts = opts or {}
	local btn = self:_sidebarButton(opts.Name or "Tab", opts.Icon)

	local tab = self:_newPage(opts, nil)
	tab.Tab = tab
	tab.Current = tab
	tab.Button = btn
	tab.Name = opts.Name or "Tab"

	table.insert(self.Tabs, tab)
	btn.Activated:Connect(function()
		self:SelectTab(tab)
	end)
	return tab
end

------------------------------------------------------------------
-- pages (tabs + folders share the same API)
------------------------------------------------------------------

function Window:_newPage(opts, parentPage)
	local theme = self.Theme
	local page = setmetatable({ Window = self, Parent = parentPage, _order = 0 }, Page)
	page.Frame = newScroll(self.Content, theme)
	local cols = opts.Columns or 2
	create("UIGridLayout", {
		Parent = page.Frame,
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal,
		CellPadding = UDim2.fromOffset(8, 8),
		CellSize = (cols == 1) and UDim2.new(1, 0, 0, 36) or UDim2.new(0.5, -4, 0, 36),
	})
	return page
end

function Page:_row()
	self._order += 1
	return create("Frame", { Parent = self.Frame, BackgroundTransparency = 1, LayoutOrder = self._order })
end

function Page:_button(row, text, rightInset)
	local theme = self.Window.Theme
	local b = create("TextButton", {
		Parent = row,
		Size = UDim2.new(1, -(rightInset or 0), 1, 0),
		BackgroundColor3 = theme.AccentDark,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = theme.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	corner(b, 3)
	b.MouseEnter:Connect(function()
		tween(b, { BackgroundColor3 = theme.AccentHover })
	end)
	b.MouseLeave:Connect(function()
		tween(b, { BackgroundColor3 = theme.AccentDark })
	end)
	b.Activated:Connect(function()
		tween(b, { BackgroundColor3 = theme.Accent }, 0.08)
		task.delay(0.12, function()
			if b.Parent then
				tween(b, { BackgroundColor3 = theme.AccentDark }, 0.15)
			end
		end)
	end)
	return b
end

function Page:_side(row)
	local theme = self.Window.Theme
	local s = create("TextButton", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 36, 1, 0),
		BackgroundColor3 = theme.Background,
		Text = "",
		AutoButtonColor = false,
	})
	corner(s, 3)
	return s
end

function Page:_addBack(text)
	local row = self:_row()
	local btn = self:_button(row, text or "Back", 42)
	local side = self:_side(row)
	drawMouse(side)
	local function back()
		self.Window:ShowPage(self.Parent)
	end
	btn.Activated:Connect(back)
	side.Activated:Connect(back)
end

-- Page:AddButton({Name = "...", Callback = function() end})
function Page:AddButton(opts)
	opts = opts or {}
	local row = self:_row()
	local btn = self:_button(row, opts.Name or "Button", 0)
	btn.Activated:Connect(function()
		if opts.Callback then
			task.spawn(opts.Callback)
		end
	end)
	return {
		SetText = function(_, t)
			btn.Text = t
		end,
	}
end

-- Page:AddToggle({Name = "...", Default = false, Callback = function(state) end})
function Page:AddToggle(opts)
	opts = opts or {}
	local theme = self.Window.Theme
	local row = self:_row()
	local btn = self:_button(row, opts.Name or "Toggle", 42)
	local ind = self:_side(row)
	ind.Text = Library.Icons.Check
	ind.TextSize = 22
	ind.Font = Enum.Font.GothamBold
	local ring = stroke(ind, theme.Off, 1.5)

	local state = false
	local obj = {}

	local function render()
		local c = state and theme.On or theme.Off
		tween(ind, { TextColor3 = c })
		ring.Color = c
	end

	function obj:Set(v, silent)
		state = v and true or false
		render()
		if not silent and opts.Callback then
			task.spawn(opts.Callback, state)
		end
	end
	function obj:Get()
		return state
	end

	local function flip()
		obj:Set(not state)
	end
	btn.Activated:Connect(flip)
	ind.Activated:Connect(flip)

	ind.TextColor3 = theme.Off
	if opts.Default then
		obj:Set(true)
	end
	return obj
end

-- Page:AddLabel("text")
function Page:AddLabel(text)
	local theme = self.Window.Theme
	local row = self:_row()
	local l = create("TextLabel", {
		Parent = row,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = text or "",
		TextColor3 = theme.SubText,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
	})
	return {
		SetText = function(_, t)
			l.Text = t
		end,
	}
end

-- Page:AddFolder({Name = "...", Columns = 2, BackText = "Back"}) -> Page
-- Button with a mouse icon. Opens a sub-page that has the same Add... methods.
function Page:AddFolder(opts)
	opts = opts or {}
	local row = self:_row()
	local btn = self:_button(row, opts.Name or "Folder", 42)
	local side = self:_side(row)
	drawMouse(side)

	local sub = self.Window:_newPage(opts, self)
	sub.Tab = self.Tab
	sub:_addBack(opts.BackText)

	local function open()
		self.Window:ShowPage(sub)
	end
	btn.Activated:Connect(open)
	side.Activated:Connect(open)
	return sub
end

------------------------------------------------------------------
-- Main tab
------------------------------------------------------------------

function Window:_buildMain(opts)
	local theme = self.Theme
	local lp = Players.LocalPlayer

	local btn = self:_sidebarButton(opts.MainName or "Main", opts.MainIcon or Library.Icons.Home)
	local obj = setmetatable({ Window = self, Name = "Main", Button = btn, _statLabels = {} }, Main)
	obj.Tab = obj
	obj.Current = obj

	local scroll = newScroll(self.Content, theme)
	obj.Frame = scroll
	create("UIListLayout", { Parent = scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) })

	-- profile card
	local card = create("Frame", {
		Parent = scroll,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 132),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	corner(card, 6)
	stroke(card, theme.Accent, 1)

	local avatar = create("ImageLabel", {
		Parent = card,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = theme.Panel,
		BorderSizePixel = 0,
	})
	corner(avatar, 8)
	stroke(avatar, theme.Accent, 2)
	setThumbnail(avatar, lp.UserId)

	create("TextLabel", {
		Parent = card,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(96, 14),
		Size = UDim2.new(1, -108, 0, 22),
		Text = (opts.Greeting or "Hello") .. ", @" .. lp.Name,
		TextColor3 = theme.Accent,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	obj._subtitle = create("TextLabel", {
		Parent = card,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(96, 40),
		Size = UDim2.new(1, -108, 0, 44),
		Text = opts.Subtitle or "",
		TextColor3 = theme.SubText,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	obj._stats = create("Frame", {
		Parent = card,
		Position = UDim2.fromOffset(12, 94),
		Size = UDim2.new(1, -24, 0, 28),
		BackgroundColor3 = theme.Panel,
		BorderSizePixel = 0,
	})
	corner(obj._stats, 4)
	create("UIListLayout", {
		Parent = obj._stats,
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	-- credits
	create("TextLabel", {
		Parent = scroll,
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		Text = opts.CreditsTitle or "Script Developers",
		TextColor3 = theme.Accent,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	obj._credits = create("Frame", {
		Parent = scroll,
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 112),
	})
	create("UIListLayout", {
		Parent = obj._credits,
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	-- footer
	create("TextLabel", {
		Parent = scroll,
		LayoutOrder = 4,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Text = "© All rights reserved " .. self.Title .. "   v" .. (opts.Version or Library.Version),
		TextColor3 = theme.SubText,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	self.MainTab = obj
	btn.Activated:Connect(function()
		self:SelectTab(obj)
	end)
	table.insert(self.Tabs, obj)

	obj:AddStat("Players", function()
		return #Players:GetPlayers() .. "/" .. Players.MaxPlayers
	end)
end

-- Window.MainTab:SetSubtitle("text")
function Main:SetSubtitle(text)
	self._subtitle.Text = text or ""
end

-- Window.MainTab:AddStat("Label", value or function)
function Main:AddStat(label, value)
	local theme = self.Window.Theme
	local lbl = create("TextLabel", {
		Parent = self._stats,
		BackgroundTransparency = 1,
		Text = "",
		TextColor3 = theme.SubText,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		LayoutOrder = #self._statLabels + 1,
	})
	local function refresh()
		local v = value
		if type(v) == "function" then
			local ok, r = pcall(v)
			v = ok and r or "?"
		end
		lbl.Text = label .. ": " .. tostring(v)
	end
	refresh()
	if type(value) == "function" then
		task.spawn(function()
			while self.Window._alive and lbl.Parent do
				task.wait(2)
				refresh()
			end
		end)
	end
	table.insert(self._statLabels, lbl)
	for _, l in ipairs(self._statLabels) do
		l.Size = UDim2.new(1 / #self._statLabels, 0, 1, 0)
	end
end

-- Window.MainTab:AddCredit({Name=, Handle=, Role=, Image= or UserId=})
function Main:AddCredit(opts)
	opts = opts or {}
	local theme = self.Window.Theme
	local c = create("Frame", {
		Parent = self._credits,
		Size = UDim2.fromOffset(110, 110),
		BackgroundTransparency = 1,
		LayoutOrder = #self._credits:GetChildren(),
	})
	local av = create("ImageLabel", {
		Parent = c,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	corner(av, 28)
	stroke(av, theme.Accent, 2)
	if opts.Image then
		av.Image = normalizeImage(opts.Image)
	elseif opts.UserId then
		setThumbnail(av, opts.UserId)
	end

	local function line(y, text, color, size, font)
		create("TextLabel", {
			Parent = c,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, 16),
			Text = text or "",
			TextColor3 = color,
			Font = font,
			TextSize = size,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	line(60, opts.Name, theme.Text, 14, Enum.Font.GothamBold)
	line(76, opts.Handle, theme.Accent, 12, Enum.Font.Gotham)
	line(92, opts.Role, theme.SubText, 10, Enum.Font.Gotham)
end

return Library
