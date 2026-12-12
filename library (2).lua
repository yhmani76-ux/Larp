--[[
	Mercy UI Library  v2.0.0
	Arabic / RTL sidebar UI for Roblox (Luau)

	- Icons are asset IDs (no emojis). Slots with no ID show a neutral placeholder.
	- Main tab is always there: profile, players / users / subscribers, credits.
	- Toggles use a drawn check mark: red = off, green = on.
	- Folders (mouse icon) open a sub-page with a Back button.

	See README.md
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local Library = {}
Library.Version = "2.0.0"

Library.Font = Enum.Font.GothamBold
Library.FontLight = Enum.Font.Gotham

Library.Theme = {
	Background = Color3.fromRGB(12, 12, 16),
	Panel = Color3.fromRGB(21, 21, 26),
	Accent = Color3.fromRGB(30, 40, 255),
	Title = Color3.fromRGB(60, 80, 255),
	AccentDark = Color3.fromRGB(12, 14, 120),
	AccentHover = Color3.fromRGB(18, 22, 170),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(140, 142, 165),
	On = Color3.fromRGB(40, 230, 95),
	Off = Color3.fromRGB(240, 55, 65),
	OnBg = Color3.fromRGB(9, 40, 20),
	OffBg = Color3.fromRGB(44, 11, 16),
}

-- Optional overrides for the built-in drawn icons. Put an asset id here to replace them.
-- Library.Icons.Check = 0
-- Library.Icons.Mouse = 0
Library.Icons = {
	Check = 0,
	Mouse = 0,
	Menu = 0,
}

local ROW_H, GAP = 44, 10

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

local function stroke(parent, color, thickness, transparency)
	return create("UIStroke", {
		Parent = parent,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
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

-- icon can be:
--   123456 | "rbxassetid://123456"            (asset id)
--   "https://....png"                         (image link, executor only: needs writefile + getcustomasset)
--   { Image = id, Offset = Vector2, Size = Vector2 }   (spritesheet)
local function isImage(icon)
	local t = type(icon)
	if t == "number" then
		return icon > 0
	end
	if t == "string" then
		return icon:match("^rbxassetid://%d+") ~= nil
			or icon:match("^rbxasset://") ~= nil
			or icon:match("^%d+$") ~= nil
			or icon:match("^https?://") ~= nil
	end
	if t == "table" then
		return icon.Image ~= nil and isImage(icon.Image)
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

local urlCache = {}

local function loadUrlImage(label, url)
	task.spawn(function()
		if not (writefile and getcustomasset and isfile) then
			warn("[UI] image links need an executor with writefile/getcustomasset")
			return
		end
		if not urlCache[url] then
			local hash = 0
			for i = 1, #url do
				hash = (hash * 31 + url:byte(i)) % 2147483647
			end
			local ext = url:lower():match("%.(jpe?g)") or "png"
			local path = "mercy_ui_cache/" .. hash .. "." .. ext
			pcall(function()
				if makefolder and not isfolder("mercy_ui_cache") then
					makefolder("mercy_ui_cache")
				end
			end)
			if not isfile(path) then
				local ok, data = pcall(function()
					return game:HttpGet(url)
				end)
				if not ok or not data or #data == 0 then
					warn("[UI] could not download image: " .. url)
					return
				end
				pcall(writefile, path, data)
			end
			local ok2, asset = pcall(getcustomasset, path)
			if ok2 then
				urlCache[url] = asset
			end
		end
		if urlCache[url] and label.Parent then
			label.Image = urlCache[url]
		end
	end)
end

local function setImage(label, icon)
	if type(icon) == "table" then
		if icon.Offset then
			label.ImageRectOffset = icon.Offset
		end
		if icon.Size then
			label.ImageRectSize = icon.Size
		end
		icon = icon.Image
	end
	if type(icon) == "string" and icon:match("^https?://") then
		loadUrlImage(label, icon)
	else
		label.Image = normalizeImage(icon)
	end
end

local function makeImage(parent, icon, size)
	local img = create("ImageLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
	})
	setImage(img, icon)
	return img
end

-- shows the asset icon, or a neutral placeholder when no id is set
local function makeIcon(parent, icon, theme, size)
	if isImage(icon) then
		return makeImage(parent, icon, size or 20)
	end
	local ph = create("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
	})
	corner(ph, 3)
	stroke(ph, theme.SubText, 1.5)
	return ph
end

-- mouse icon (vector) or asset override
local function drawMouse(parent)
	if isImage(Library.Icons.Mouse) then
		return makeImage(parent, Library.Icons.Mouse, 20)
	end
	local body = create("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 22),
		BackgroundColor3 = Color3.fromRGB(175, 178, 190),
		BorderSizePixel = 0,
	})
	corner(body, 8)
	create("UIScale", { Parent = body, Scale = 1.2 })
	local dark = Color3.fromRGB(55, 57, 70)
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

-- drawn check mark (two rounded bars), colour set with :SetColor(c)
local function drawCheck(parent, theme)
	local obj = {}
	if isImage(Library.Icons.Check) then
		local img = makeImage(parent, Library.Icons.Check, 20)
		function obj.SetColor(c)
			img.ImageColor3 = c
		end
		return obj
	end
	local box = create("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 1,
	})
	create("UIScale", { Parent = box, Scale = 1.3 })
	local function bar(cx, cy, len, rot)
		local f = create("Frame", {
			Parent = box,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(3, len),
			Rotation = rot,
			BorderSizePixel = 0,
			BackgroundColor3 = theme.Off,
		})
		corner(f, 2)
		return f
	end
	local a = bar(5.5, 14.5, 8, -45)
	local b = bar(13.5, 11, 16.5, 42.5)
	function obj.SetColor(c)
		tween(a, { BackgroundColor3 = c })
		tween(b, { BackgroundColor3 = c })
	end
	return obj
end

local function drawMenu(parent, theme)
	if isImage(Library.Icons.Menu) then
		return makeImage(parent, Library.Icons.Menu, 26)
	end
	for i = 0, 2 do
		local f = create("Frame", {
			Parent = parent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, (i - 1) * 7),
			Size = UDim2.fromOffset(20, 3),
			BackgroundColor3 = theme.Text,
			BorderSizePixel = 0,
		})
		corner(f, 2)
	end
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

local function newScroll(parent, theme, auto)
	local s = create("ScrollingFrame", {
		Parent = parent,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.Accent,
		AutomaticCanvasSize = auto and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		CanvasSize = UDim2.new(),
		Visible = false,
	})
	padding(s, 10, 10, 12, 10)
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
		RTL = opts.RTL ~= false,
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
		Size = opts.Size or UDim2.fromScale(0.56, 0.84),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	corner(frame, 6)
	stroke(frame, theme.Accent, 2)
	create("UISizeConstraint", {
		Parent = frame,
		MinSize = Vector2.new(480, 280),
		MaxSize = Vector2.new(720, 440),
	})
	self.Frame = frame

	-- top bar
	local top = create("Frame", {
		Parent = frame,
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	create("TextLabel", {
		Parent = top,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -60, 1, 0),
		Text = self.Title,
		TextColor3 = theme.Title,
		Font = Library.Font,
		TextSize = 23,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local minimize = create("TextButton", {
		Parent = top,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = theme.AccentDark,
		Text = "",
		AutoButtonColor = false,
	})
	corner(minimize, 4)
	create("Frame", {
		Parent = minimize,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 2),
		BackgroundColor3 = theme.Text,
		BorderSizePixel = 0,
	})
	minimize.Activated:Connect(function()
		self:SetVisible(false)
	end)
	makeDraggable(top, frame, self._conns)

	-- sidebar + content
	local side = create("ScrollingFrame", {
		Parent = frame,
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(0, 164, 1, -44),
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
		Position = UDim2.fromOffset(164, 44),
		Size = UDim2.new(1, -164, 1, -44),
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
	if isImage(opts.Icon) then
		makeImage(toggle, opts.Icon, 28)
	else
		drawMenu(toggle, theme)
	end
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
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundColor3 = theme.AccentDark,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = #self.Tabs + 1,
	})
	corner(btn, 4)
	local box = create("Frame", {
		Parent = btn,
		Size = UDim2.new(0, 44, 1, 0),
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	})
	corner(box, 4)
	makeIcon(box, icon, theme, 24)
	create("TextLabel", {
		Parent = btn,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(1, -52, 1, 0),
		Text = name,
		TextColor3 = theme.Text,
		Font = Library.Font,
		TextSize = 17,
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

-- Window:CreateTab({Name = "تخريب", Icon = 123456, Columns = 2})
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
	local page = setmetatable({
		Window = self,
		Parent = parentPage,
		_count = 0,
		_cols = (opts.Columns == 1) and 1 or 2,
	}, Page)
	page.Frame = newScroll(self.Content, self.Theme, false)
	return page
end

-- manual grid so columns fill right-to-left in RTL mode
function Page:_row()
	local rtl = self.Window.RTL
	local cols = self._cols
	local idx = self._count
	self._count += 1
	local col = idx % cols
	local r = math.floor(idx / cols)
	local y = r * (ROW_H + GAP)

	local row = create("Frame", {
		Parent = self.Frame,
		BackgroundTransparency = 1,
		Size = (cols == 1) and UDim2.new(1, 0, 0, ROW_H) or UDim2.new(0.5, -GAP / 2, 0, ROW_H),
		Position = UDim2.fromOffset(0, y),
	})
	if cols == 2 and ((col == 0) == rtl) then
		row.AnchorPoint = Vector2.new(1, 0)
		row.Position = UDim2.new(1, 0, 0, y)
	end
	self.Frame.CanvasSize = UDim2.fromOffset(0, (r + 1) * (ROW_H + GAP) + 10)
	return row
end

function Page:_button(row, text, hasSide)
	local theme = self.Window.Theme
	local rtl = self.Window.RTL
	local b = create("TextButton", {
		Parent = row,
		Size = hasSide and UDim2.new(1, -54, 1, 0) or UDim2.fromScale(1, 1),
		Position = (hasSide and not rtl) and UDim2.fromOffset(54, 0) or UDim2.fromOffset(0, 0),
		BackgroundColor3 = theme.AccentDark,
		AutoButtonColor = false,
		Text = text,
		TextColor3 = theme.Text,
		Font = Library.Font,
		TextSize = 18,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	corner(b, 4)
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
	local rtl = self.Window.RTL
	local s = create("TextButton", {
		Parent = row,
		AnchorPoint = rtl and Vector2.new(1, 0) or Vector2.new(0, 0),
		Position = rtl and UDim2.fromScale(1, 0) or UDim2.fromScale(0, 0),
		Size = UDim2.new(0, 44, 1, 0),
		BackgroundColor3 = theme.Background,
		Text = "",
		AutoButtonColor = false,
	})
	corner(s, 4)
	return s
end

function Page:_addBack(text)
	local row = self:_row()
	local btn = self:_button(row, text or "رجوع", true)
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
	local btn = self:_button(row, opts.Name or "زر", false)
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
	local btn = self:_button(row, opts.Name or "تفعيل", true)
	local ind = self:_side(row)
	local ring = stroke(ind, theme.Off, 1.5)
	local check = drawCheck(ind, theme)

	local state = false
	local obj = {}

	local function render()
		local c = state and theme.On or theme.Off
		tween(ind, { BackgroundColor3 = state and theme.OnBg or theme.OffBg })
		ring.Color = c
		check.SetColor(c)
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

	ind.BackgroundColor3 = theme.OffBg
	check.SetColor(theme.Off)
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
		Font = Library.FontLight,
		TextSize = 13,
		TextWrapped = true,
		TextXAlignment = self.Window.RTL and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left,
	})
	return {
		SetText = function(_, t)
			l.Text = t
		end,
	}
end

-- Page:AddFolder({Name = "...", Columns = 2, BackText = "رجوع"}) -> Page
function Page:AddFolder(opts)
	opts = opts or {}
	local row = self:_row()
	local btn = self:_button(row, opts.Name or "مجلد", true)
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
	local rtl = self.RTL
	local lp = Players.LocalPlayer
	local alignText = rtl and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left

	local btn = self:_sidebarButton(opts.MainName or "الرئيسية", opts.MainIcon)
	local obj = setmetatable({ Window = self, Name = "Main", Button = btn, _cells = {} }, Main)
	obj.Tab = obj
	obj.Current = obj

	local scroll = newScroll(self.Content, theme, true)
	obj.Frame = scroll
	create("UIListLayout", { Parent = scroll, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) })

	-- profile card
	local card = create("Frame", {
		Parent = scroll,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 148),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	corner(card, 6)
	stroke(card, theme.Accent, 1)

	local avatar = create("ImageLabel", {
		Parent = card,
		AnchorPoint = rtl and Vector2.new(0, 0) or Vector2.new(1, 0),
		Position = rtl and UDim2.fromOffset(12, 12) or UDim2.new(1, -12, 0, 12),
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = theme.Panel,
		BorderSizePixel = 0,
	})
	corner(avatar, 8)
	stroke(avatar, theme.Accent, 2)
	setThumbnail(avatar, lp.UserId)

	local textPos = rtl and UDim2.fromOffset(96, 0) or UDim2.fromOffset(12, 0)
	local textW = UDim2.new(1, -108, 0, 0)
	local function textLabel(y, h, text, color, font, size)
		return create("TextLabel", {
			Parent = card,
			BackgroundTransparency = 1,
			Position = UDim2.new(textPos.X.Scale, textPos.X.Offset, 0, y),
			Size = UDim2.new(1, -108, 0, h),
			Text = text,
			TextColor3 = color,
			Font = font,
			TextSize = size,
			TextWrapped = true,
			TextXAlignment = alignText,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
	end

	local hour = tonumber(os.date("%H")) or 12
	local greeting = opts.Greeting or (hour < 12 and "صباح النور" or "مساء النور")
	textLabel(12, 24, greeting .. ", @" .. lp.Name, theme.Title, Library.Font, 18)

	local hint
	if opts.ToggleKey then
		hint = "اضغط [" .. opts.ToggleKey.Name .. "] لاخفاء الواجهة"
	else
		hint = "اضغط على زر القائمة لاخفاء الواجهة"
	end
	textLabel(38, 18, hint, theme.SubText, Library.FontLight, 12)
	obj._subtitle = textLabel(58, 30, opts.Subtitle or "", theme.SubText, Library.FontLight, 12)

	obj._stats = create("Frame", {
		Parent = card,
		Position = UDim2.fromOffset(12, 96),
		Size = UDim2.new(1, -24, 0, 40),
		BackgroundColor3 = theme.Panel,
		BorderSizePixel = 0,
	})
	corner(obj._stats, 4)

	-- credits
	create("TextLabel", {
		Parent = scroll,
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		Text = opts.CreditsTitle or "مطورين السكربت",
		TextColor3 = theme.Title,
		Font = Library.Font,
		TextSize = 15,
		TextXAlignment = alignText,
	})
	obj._credits = create("Frame", {
		Parent = scroll,
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 128),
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
		Text = "© جميع الحقوق محفوظة " .. self.Title .. "  v" .. (opts.Version or Library.Version),
		TextColor3 = theme.SubText,
		Font = Library.FontLight,
		TextSize = 11,
		TextXAlignment = alignText,
	})

	self.MainTab = obj
	btn.Activated:Connect(function()
		self:SelectTab(obj)
	end)
	table.insert(self.Tabs, obj)

	-- stats: players (auto), then users / subscribers if given
	obj:AddStat("اللاعبين", function()
		return #Players:GetPlayers() .. "/" .. Players.MaxPlayers
	end)
	if opts.Users ~= nil then
		obj:AddStat("المستخدمين", opts.Users)
	end
	if opts.Subscribers ~= nil then
		obj:AddStat("المشتركين", opts.Subscribers)
	end
end

function Main:SetSubtitle(text)
	self._subtitle.Text = text or ""
end

function Main:_layoutStats()
	local rtl = self.Window.RTL
	local n = #self._cells
	for i, cell in ipairs(self._cells) do
		local w = 1 / n
		cell.Size = UDim2.new(w, 0, 1, 0)
		cell.Position = UDim2.new(rtl and (1 - i * w) or ((i - 1) * w), 0, 0, 0)
	end
end

-- Window.MainTab:AddStat("المشتركين", 76 | "76" | function() return 76 end)
-- Stats fill from the right in RTL (first added = rightmost). Returns an object with :Set(v)
function Main:AddStat(label, value)
	local theme = self.Window.Theme
	local cell = create("Frame", { Parent = self._stats, BackgroundTransparency = 1 })
	local val = create("TextLabel", {
		Parent = cell,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 18),
		Text = "",
		TextColor3 = theme.Text,
		Font = Library.Font,
		TextSize = 16,
	})
	create("TextLabel", {
		Parent = cell,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 14),
		Text = label,
		TextColor3 = theme.SubText,
		Font = Library.FontLight,
		TextSize = 11,
	})

	local function refresh()
		local v = value
		if type(v) == "function" then
			local ok, r = pcall(v)
			v = ok and r or nil
		end
		val.Text = (v == nil) and "—" or tostring(v)
	end
	refresh()
	if type(value) == "function" then
		task.spawn(function()
			while self.Window._alive and cell.Parent do
				task.wait(2)
				refresh()
			end
		end)
	end

	table.insert(self._cells, cell)
	self:_layoutStats()

	return {
		Set = function(_, v)
			value = v
			refresh()
		end,
	}
end

-- Window.MainTab:AddCredit({Name=, Handle=, Role=, Image= (asset id) or UserId=})
function Main:AddCredit(opts)
	opts = opts or {}
	local theme = self.Window.Theme
	local n = #self._credits:GetChildren() -- includes the layout object
	local c = create("Frame", {
		Parent = self._credits,
		Size = UDim2.fromOffset(120, 120),
		BackgroundTransparency = 1,
		LayoutOrder = self.Window.RTL and -n or n,
	})
	local av = create("ImageLabel", {
		Parent = c,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = theme.Background,
		BorderSizePixel = 0,
	})
	corner(av, 32)
	stroke(av, theme.Accent, 2)
	if isImage(opts.Image) then
		setImage(av, opts.Image)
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
	line(70, opts.Name, theme.Text, 15, Library.Font)
	line(88, opts.Handle, theme.Title, 13, Library.FontLight)
	line(105, opts.Role, theme.SubText, 12, Library.FontLight)
end

return Library
