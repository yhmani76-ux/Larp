-- NightUI: Roblox Luau UI library
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local LocalPlayer = Players.LocalPlayer

local Library = {}
local WIDTH, HEIGHT, SIDEBAR = 580, 406, 142

local Theme = {
	Accent = Color3.fromRGB(0, 0, 255),
	AccentText = Color3.fromRGB(95, 140, 255),
	Button = Color3.fromRGB(14, 14, 140),
	Background = Color3.fromRGB(30, 30, 30),
	Dark = Color3.fromRGB(12, 12, 14),
	Text = Color3.fromRGB(235, 235, 235),
	ButtonText = Color3.fromRGB(255, 255, 255),
	On = Color3.fromRGB(0, 255, 60),
	Off = Color3.fromRGB(255, 20, 20),
	Muted = Color3.fromRGB(185, 185, 195),
}

-- Accent, AccentText, Button, ButtonText
local function palette(accent, accentText, buttonColor, buttonText)
	return {
		Accent = accent,
		AccentText = accentText,
		Button = buttonColor,
		ButtonText = buttonText,
	}
end

local rgb = Color3.fromRGB
local white, black = rgb(255, 255, 255), rgb(10, 10, 12)
local ColorOrder = { "Blue", "Red", "Dark", "Yellow", "Rose", "White" }
local Palettes = {
	Blue = palette(rgb(0, 0, 255), rgb(95, 140, 255), rgb(14, 14, 140), white),
	Red = palette(rgb(225, 0, 0), rgb(255, 90, 90), rgb(130, 12, 12), white),
	Dark = palette(rgb(85, 85, 98), rgb(205, 205, 215), rgb(45, 45, 52), white),
	Yellow = palette(rgb(255, 205, 0), rgb(255, 220, 60), rgb(220, 180, 10), black),
	Rose = palette(rgb(255, 60, 140), rgb(255, 130, 185), rgb(150, 25, 80), white),
	White = palette(rgb(240, 240, 245), rgb(255, 255, 255), rgb(215, 215, 222), black),
}

----------------------------------------------------------------- helpers
local function new(class, props, children)
	local obj = Instance.new(class)
	if obj:IsA("GuiObject") then
		obj.BorderSizePixel = 0
	end
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			obj[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = obj
	end
	if props and props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 6) })
end

local function stroke(color, thickness)
	return new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function label(parent, text, props)
	local obj = new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = text,
		TextColor3 = Theme.Text,
		TextSize = 14,
		Size = UDim2.fromScale(1, 1),
	})
	for key, value in pairs(props or {}) do
		obj[key] = value
	end
	obj.Parent = parent
	return obj
end

local clickSound -- set in CreateWindow

local lastSound = 0

local function playSound()
	if clickSound and os.clock() - lastSound > 0.15 then
		lastSound = os.clock()
		SoundService:PlayLocalSound(clickSound)
	end
end

local function button(parent, props, children)
	local obj = new("TextButton", {
		AutoButtonColor = true,
		Text = "",
		BackgroundColor3 = Theme.Button,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Theme.ButtonText,
		TextSize = 19,
	}, children)
	for key, value in pairs(props or {}) do
		obj[key] = value
	end
	obj.MouseButton1Down:Connect(playSound)
	obj.Parent = parent
	return obj
end

local function tween(obj, props, time, style)
	local info = TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(obj, info, props):Play()
end

local function run(callback, ...)
	if callback then
		task.spawn(callback, ...)
	end
end

local function badge(parent, text)
	if not text then
		return
	end
	local tag = label(parent, text, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 2, 0, -5),
		Size = UDim2.fromOffset(40, 15),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.fromRGB(255, 50, 50),
		TextColor3 = Color3.new(1, 1, 1),
		TextSize = 11,
		ZIndex = 5,
	})
	corner(7).Parent = tag
end

local function fit(obj, maxSize)
	obj.TextScaled = true
	new("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = maxSize, Parent = obj })
	new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = obj })
end

----------------------------------------------------------------- images
-- turns a link / asset id into something an ImageLabel can show (links need an executor)
local function resolveImage(source)
	if type(source) == "number" then
		return "rbxassetid://" .. source
	end
	if not source:match("^https?://") then
		return source
	end
	if not (getcustomasset and writefile and isfile) then
		warn("NightUI: image links need getcustomasset/writefile")
		return nil
	end
	local hash = 0
	for i = 1, #source do
		hash = (hash * 31 + source:byte(i)) % 2147483647
	end
	local file = "NightUI_" .. hash .. (source:lower():match("%.jpe?g") and ".jpg" or ".png")
	local ok, result = pcall(function()
		if not isfile(file) then
			local data = game:HttpGet(source)
			assert(data:sub(2, 4) == "PNG" or data:sub(1, 2) == "\255\216", "link is not a direct png/jpg")
			writefile(file, data)
		end
		return getcustomasset(file)
	end)
	if not ok then
		warn("NightUI: " .. tostring(result))
		return nil
	end
	return result
end

-- next item on every execute (random if the executor has no file functions)
local function cycle(list, file)
	if #list <= 1 then
		return list[1]
	end
	if readfile and writefile and isfile then
		local last = 0
		if isfile(file) then
			last = tonumber(readfile(file)) or 0
		end
		local index = last % #list + 1
		writefile(file, tostring(index))
		return list[index]
	end
	return list[Random.new():NextInteger(1, #list)]
end

----------------------------------------------------------------- icons
-- Drawn with frames on a 24x24 grid (no asset ids, no rotation, so they clip correctly)
local function dot(parent, x, y, size, color)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x / 24, y / 24),
		Size = UDim2.fromScale(size / 24, size / 24),
		BackgroundColor3 = color,
		Parent = parent,
	}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
end

local function line(parent, x1, y1, x2, y2, color, width)
	width = width or 2
	local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	local steps = math.max(1, math.ceil(length / 0.6))
	for i = 0, steps do
		local t = i / steps
		dot(parent, x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, width, color)
	end
end

local function ring(parent, x, y, w, h, color, radius)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x / 24, y / 24),
		Size = UDim2.fromScale(w / 24, h / 24),
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		new("UICorner", { CornerRadius = UDim.new(radius or 0.5, 0) }),
		stroke(color, 1.6),
	})
end

local function path(parent, color, points)
	for i = 1, #points - 1 do
		line(parent, points[i][1], points[i][2], points[i + 1][1], points[i + 1][2], color)
	end
end

local Icons = {
	home = function(p, c)
		path(p, c, { { 2, 11 }, { 12, 3 }, { 22, 11 } })
		path(p, c, { { 5, 10 }, { 5, 21 }, { 19, 21 }, { 19, 10 } })
		path(p, c, { { 10, 21 }, { 10, 14 }, { 14, 14 }, { 14, 21 } })
	end,
	face = function(p, c)
		ring(p, 12, 12, 20, 20, c)
		dot(p, 8.5, 10, 3.5, c)
		dot(p, 15.5, 10, 3.5, c)
		line(p, 9, 16, 15, 16, c)
	end,
	user = function(p, c)
		dot(p, 12, 4, 5, c)
		path(p, c, { { 3, 9 }, { 21, 9 } })
		path(p, c, { { 12, 9 }, { 12, 15 }, { 8, 22 } })
		line(p, 12, 15, 16, 22, c)
	end,
	target = function(p, c)
		ring(p, 12, 12, 16, 16, c)
		dot(p, 12, 12, 4, c)
		line(p, 12, 1, 12, 6, c)
		line(p, 12, 18, 12, 23, c)
		line(p, 1, 12, 6, 12, c)
		line(p, 18, 12, 23, 12, c)
	end,
	run = function(p, c)
		dot(p, 15, 4, 4.5, c)
		path(p, c, { { 6, 11 }, { 9, 8 }, { 13, 8 }, { 16, 12 }, { 20, 13 } })
		path(p, c, { { 13, 8 }, { 10, 15 }, { 15, 18 }, { 14, 23 } })
		path(p, c, { { 10, 15 }, { 7, 19 }, { 3, 19 } })
	end,
	grid = function(p, c)
		ring(p, 6, 6, 7, 7, c)
		ring(p, 6, 18, 7, 7, c)
		ring(p, 18, 18, 7, 7, c)
		line(p, 18, 2, 18, 10, c)
		line(p, 14, 6, 22, 6, c)
	end,
	globe = function(p, c)
		ring(p, 12, 12, 20, 20, c)
		ring(p, 12, 12, 9, 20, c)
		line(p, 2, 12, 22, 12, c)
	end,
	news = function(p, c)
		ring(p, 12, 12, 19, 19, c, 0.15)
		ring(p, 8.5, 9, 6, 5, c, 0.1)
		line(p, 14, 7, 18, 7, c)
		line(p, 14, 11, 18, 11, c)
		line(p, 6, 15, 18, 15, c)
		line(p, 6, 18, 18, 18, c)
	end,
	settings = function(p, c)
		for _, y in ipairs({ 5, 12, 19 }) do
			line(p, 3, y, 21, y, c)
		end
		dot(p, 8, 5, 5, c)
		dot(p, 16, 12, 5, c)
		dot(p, 10, 19, 5, c)
	end,
	menu = function(p, c)
		for _, y in ipairs({ 6, 12, 18 }) do
			line(p, 4, y, 20, y, c, 2.6)
		end
	end,
	down = function(p, c)
		path(p, c, { { 5, 9 }, { 12, 16 }, { 19, 9 } })
	end,
	mouse = function(p, c)
		ring(p, 12, 12, 13, 20, c)
		line(p, 6, 10, 18, 10, c)
		line(p, 12, 3, 12, 10, c)
	end,
	check = function(p, c)
		line(p, 3, 13, 9, 19, c, 4)
		line(p, 9, 19, 21, 5, c, 4)
	end,
	lock = function(p, c)
		ring(p, 12, 8, 10, 12, c)
		new("Frame", {
			Position = UDim2.fromScale(4 / 24, 10 / 24),
			Size = UDim2.fromScale(16 / 24, 12 / 24),
			BackgroundColor3 = c,
			Parent = p,
		}, { corner(3) })
	end,
}

-- icon: built-in name or "rbxassetid://..."
local function icon(parent, name, color, size, position)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position or UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local function draw(newColor)
		holder:ClearAllChildren()
		if Icons[name] then
			Icons[name](holder, newColor)
		elseif tostring(name):match("^rbx") then
			new("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = name,
				ImageColor3 = newColor,
				Parent = holder,
			})
		else
			label(holder, tostring(name), { TextColor3 = newColor, TextSize = size - 4 })
		end
	end
	draw(color)
	return draw
end

local function thumbnail(image, userId)
	task.spawn(function()
		local ok, url = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok then
			image.Image = url
		end
	end)
end

----------------------------------------------------------------- pages
local Page = {}
Page.__index = Page

local function createPage(window)
	local frame = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Accent,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
		Parent = window.Content,
	})
	local layout = new("UIListLayout", {
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = frame,
	})
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		frame.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y / window.Scale.Scale + 28)
	end)
	return setmetatable({ Window = window, Frame = frame, Order = 0, Cells = 2 }, Page)
end

function Page:_row(height)
	self.Order = self.Order + 1
	return new("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		LayoutOrder = self.Order,
		Parent = self.Frame,
	})
end

-- two columns: [button][indicator]  [button][indicator]
function Page:_cell(options)
	if self.Cells >= 2 then
		self.Row = self:_row(40)
		self.Cells = 0
	end
	local cell = new("Frame", {
		Position = UDim2.fromScale(self.Cells * 0.5, 0),
		Size = UDim2.new(0.5, -4, 1, 0),
		BackgroundTransparency = 1,
		Parent = self.Row,
	})
	self.Cells = self.Cells + 1
	local main = button(cell, {
		Size = UDim2.new(1, -34, 1, 0),
		Text = options.Name or "Button",
		BackgroundTransparency = 0.15,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, { corner(6), stroke(Theme.Accent) })
	local side = new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 30, 1, 0),
		BackgroundTransparency = 1,
		Parent = cell,
	})
	fit(main, 20)
	badge(main, options.Badge)
	return main, side
end

function Page:AddButton(options)
	local main, side = self:_cell(options)
	icon(side, options.SideIcon or "mouse", Theme.Muted, 22)
	main.Activated:Connect(function()
		run(options.Callback)
	end)
	return main
end

function Page:AddToggle(options)
	local main, side = self:_cell(options)
	local state = options.Default == true
	local draw = icon(side, "check", state and Theme.On or Theme.Off, 22)
	local toggle = {}

	function toggle:Set(value)
		value = value == true
		if value == state then
			return
		end
		state = value
		draw(state and Theme.On or Theme.Off)
		run(options.Callback, state)
	end

	function toggle:Get()
		return state
	end

	main.Activated:Connect(function()
		toggle:Set(not state)
	end)
	if state then
		run(options.Callback, true)
	end
	return toggle
end

-- a button that opens its own page of buttons, with a Back button
function Page:AddMenu(options)
	local window = self.Window
	local parentPage = self
	local page = createPage(window)

	page:AddButton({
		Name = options.BackText or "رجوع",
		Callback = function()
			window:_show(parentPage)
		end,
	})
	self:AddButton({
		Name = options.Name,
		Badge = options.Badge,
		SideIcon = "menu",
		Callback = function()
			window:_show(page)
		end,
	})
	return page
end

-- list of names with pictures; Players = true lists everyone in the server
function Page:AddDropdown(options)
	self.Cells = 2
	local row = self:_row(40)
	local title = options.Name or "اختر"
	local header = button(row, {
		Size = UDim2.new(1, 0, 0, 40),
		Text = title,
		TextColor3 = Theme.ButtonText,
		TextSize = 16,
	}, { corner(6), stroke(Theme.Accent) })
	icon(header, "down", Theme.ButtonText, 18, UDim2.new(0, 18, 0.5, 0))
	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 156),
		BackgroundColor3 = Theme.Dark,
		ScrollBarThickness = 3,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = row,
	}, { corner(6), new("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.Name }) })

	local function setOpen(open)
		list.Visible = open
		row.Size = UDim2.new(1, 0, 0, open and 200 or 40)
	end

	local function add(item)
		if type(item) == "string" then
			item = { Name = item }
		end
		local entry = button(list, {
			Name = item.Name,
			Size = UDim2.new(1, -6, 0, 36),
			BackgroundTransparency = 0.5,
		}, { corner(6) })
		local picture = new("ImageLabel", {
			Position = UDim2.fromOffset(4, 3),
			Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = Theme.Background,
			Parent = entry,
		}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
		if item.UserId then
			thumbnail(picture, item.UserId)
		elseif item.Image then
			task.spawn(function()
				picture.Image = resolveImage(item.Image) or ""
			end)
		end
		label(entry, item.Name, {
			Position = UDim2.fromOffset(42, 0),
			Size = UDim2.new(1, -48, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		entry.Activated:Connect(function()
			header.Text = item.Name
			setOpen(false)
			run(options.Callback, item.Player or item.Name)
		end)
	end

	local function refresh(items)
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		if options.Players then
			for _, plr in ipairs(Players:GetPlayers()) do
				add({ Name = plr.Name, UserId = plr.UserId, Player = plr })
			end
		else
			for _, item in ipairs(items or options.Options or {}) do
				add(item)
			end
		end
	end

	header.Activated:Connect(function()
		if not list.Visible and options.Players then
			refresh()
		end
		setOpen(not list.Visible)
	end)
	refresh()
	return { Refresh = function(_, items) refresh(items) end }
end

-- plain text line, wraps and grows by itself
function Page:AddLabel(options)
	if type(options) == "string" then
		options = { Text = options }
	end
	self.Cells = 2
	local row = self:_row(0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	local text = label(row, options.Text or "", {
		Size = UDim2.new(1, 0, 0, 26),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextColor3 = options.Color or Theme.Text,
		TextSize = options.Size or 15,
		TextXAlignment = options.Align or Enum.TextXAlignment.Center,
		BackgroundTransparency = 0.4,
		BackgroundColor3 = Theme.Dark,
	})
	corner(6).Parent = text
	stroke(Theme.Button).Parent = text
	new("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = text,
	})
	return {
		Set = function(_, value)
			text.Text = tostring(value)
		end,
	}
end

-- cool label: icon, title, text and a rotating glow border
function Page:AddCard(options)
	self.Cells = 2
	local color = options.Color or Theme.AccentText
	local row = self:_row(0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	local card = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Dark,
		Parent = row,
	}, { corner(12) })

	local border = stroke(Color3.new(1, 1, 1), 2)
	border.Parent = card
	local glow = new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, color),
			ColorSequenceKeypoint.new(0.5, Theme.Dark),
			ColorSequenceKeypoint.new(1, color),
		}),
		Parent = border,
	})
	TweenService:Create(glow, TweenInfo.new(3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 }):Play()

	icon(card, options.Icon or "news", color, 26, UDim2.new(0, 26, 0, 26))

	local holder = new("Frame", {
		Position = UDim2.fromOffset(50, 0),
		Size = UDim2.new(1, -62, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = card,
	}, {
		new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }),
		new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }),
	})
	local function textLine(text, order, textColor, size)
		return label(holder, text, {
			Size = UDim2.new(1, 0, 0, 20),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			TextWrapped = true,
			TextColor3 = textColor,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
	end
	local title = textLine(options.Title or "", 1, color, 18)
	local body = textLine(options.Text or "", 2, Theme.Text, 14)

	return {
		Set = function(_, newTitle, newText)
			title.Text = newTitle or title.Text
			body.Text = newText or body.Text
		end,
	}
end

-- row of circles with a value or picture inside and a title under it
function Page:AddCircles(items)
	self.Cells = 2
	local row = self:_row(100)
	local values = {}
	for index, item in ipairs(items) do
		local column = new("Frame", {
			Position = UDim2.fromScale((index - 1) / #items, 0),
			Size = UDim2.fromScale(1 / #items, 1),
			BackgroundTransparency = 1,
			Parent = row,
		})
		local circle = button(column, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 3),
			Size = UDim2.fromOffset(70, 70),
			BackgroundColor3 = Theme.Dark,
		}, {
			new("UICorner", { CornerRadius = UDim.new(1, 0) }),
			stroke(item.Color or Theme.AccentText, 3),
		})
		if item.Image or item.UserId then
			local picture = new("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Parent = circle,
			}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }) })
			if item.UserId then
				thumbnail(picture, item.UserId)
			else
				task.spawn(function()
					picture.Image = resolveImage(item.Image) or ""
				end)
			end
		end
		values[index] = label(circle, tostring(item.Text or ""), {
			TextColor3 = Theme.Text,
			TextSize = 18,
		})
		label(column, item.Title or "", {
			Position = UDim2.fromOffset(0, 78),
			Size = UDim2.new(1, 0, 0, 18),
			TextSize = 13,
		})
		circle.Activated:Connect(function()
			run(item.Callback)
		end)
	end
	return {
		Set = function(_, index, text)
			values[index].Text = tostring(text)
		end,
	}
end

-- wide text box with a small label button on the right
function Page:AddInput(options)
	self.Cells = 2
	local row = self:_row(44)
	local box = new("TextBox", {
		Position = UDim2.fromScale(0.08, 0),
		Size = UDim2.new(0.72, 0, 1, 0),
		BackgroundColor3 = Theme.Button,
		BackgroundTransparency = 0.35,
		Font = Enum.Font.GothamMedium,
		PlaceholderText = options.Placeholder or "",
		PlaceholderColor3 = Theme.ButtonText,
		Text = "",
		TextColor3 = Theme.ButtonText,
		TextSize = 15,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		Parent = row,
	}, { stroke(Theme.Accent) })

	local side = button(row, {
		Position = UDim2.new(0.8, 4, 0, 0),
		Size = UDim2.fromOffset(46, 44),
		Text = options.Side or "OK",
		TextColor3 = options.SideColor or Theme.ButtonText,
		TextSize = 13,
		TextWrapped = true,
		BackgroundTransparency = 0.35,
	}, { stroke(Theme.Accent) })

	box.FocusLost:Connect(function()
		run(options.Callback, box.Text)
	end)
	side.Activated:Connect(function()
		run(options.SideCallback, box.Text)
	end)
	return box
end

----------------------------------------------------------------- window
local Window = {}
Window.__index = Window

function Window:_show(page)
	if self.Current then
		self.Current.Frame.Visible = false
	end
	self.Current = page
	page.Frame.Visible = true
end

function Window:_select(tabButton, page)
	for _, other in ipairs(self.TabButtons) do
		tween(other, { BackgroundTransparency = other == tabButton and 0 or 0.5 })
	end
	self:_show(page)
end

function Window:_addTab(options, page)
	local tab = button(self.Sidebar, {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Theme.Accent,
		BackgroundTransparency = 0.5,
		LayoutOrder = #self.TabButtons + 1,
	}, { corner(7) })

	icon(tab, options.Icon or "grid", Theme.ButtonText, 20, UDim2.new(0, 18, 0.5, 0))
	new("Frame", {
		Position = UDim2.fromOffset(36, 3),
		Size = UDim2.new(0, 1, 1, -6),
		BackgroundColor3 = Theme.Muted,
		Parent = tab,
	})
	local name = label(tab, options.Name or "Tab", {
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.new(1, -44, 1, 0),
		TextColor3 = Theme.ButtonText,
		TextSize = 16,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	fit(name, 18)
	badge(tab, options.Badge)

	table.insert(self.TabButtons, tab)
	tab.Activated:Connect(function()
		self:_select(tab, page.Gate or page)
	end)
	return tab
end

local function copyText(text)
	local copy = setclipboard or toclipboard
	if copy then
		return pcall(copy, text)
	end
	return false
end

-- page shown instead of a locked tab
function Window:_lockPage(options)
	local gate = createPage(self)
	local row = gate:_row(60)
	icon(row, "lock", Theme.AccentText, 52)
	gate:AddLabel({ Text = options.LockText or "هذا القسم للمشتركين فقط", Size = 17 })

	local invite = options.Discord or self.Discord
	if invite then
		local copyRow = gate:_row(40)
		local copy = button(copyRow, {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.7, 0, 1, 0),
			Text = options.CopyText or "نسخ رابط الديسكورد",
			TextSize = 16,
		}, { corner(8), stroke(Theme.Accent) })
		copy.Activated:Connect(function()
			if copyText(invite) then
				self:Notify("تم نسخ الرابط")
			else
				self:Notify(invite, 8)
			end
		end)
	end
	return gate
end

function Window:CreateTab(options)
	local page = createPage(self)
	local tab = self:_addTab(options, page)

	if options.Locked and not self:IsBuyer(options.Buyers) then
		page.Gate = self:_lockPage(options)
		local mark = new("Frame", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -3, 0.5, 0),
			Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1,
			Parent = tab,
		})
		icon(mark, "lock", Color3.fromRGB(255, 205, 60), 15)
		local window = self
		function page:Unlock()
			if not self.Gate then
				return
			end
			if window.Current == self.Gate then
				window:_show(self)
			end
			self.Gate.Frame:Destroy()
			self.Gate = nil
			mark:Destroy()
		end
	else
		function page:Unlock() end
	end
	return page
end

-- true if the local player is in the buyers list (window list or tab list)
function Window:IsBuyer(extra)
	if self.Buyer then
		return true
	end
	for _, list in ipairs({ self.Buyers, extra or {} }) do
		if table.find(list, LocalPlayer.UserId) or table.find(list, LocalPlayer.Name) then
			return true
		end
	end
	return false
end

function Window:Toggle()
	local show = not self.Main.Visible
	if show and self.BaseScale then
		self.Scale.Scale = self.BaseScale * 0.85
		tween(self.Scale, { Scale = self.BaseScale }, 0.25, Enum.EasingStyle.Back)
	end
	self.Main.Visible = show
end

-- values can be a number, text, or a function that returns one
function Window:SetStats(stats)
	for key, value in pairs(stats) do
		self.Stats[key] = value
	end
	self:_refreshStats()
end

function Window:_refreshStats()
	local function show(key)
		local value = self.Stats[key]
		if type(value) == "function" then
			local ok, result = pcall(value)
			value = ok and result or nil
		end
		if value ~= nil then
			self.StatLabels[key].Text = self.StatNames[key] .. ": " .. tostring(value)
		else
			self.StatLabels[key].Text = self.StatNames[key] .. ": ~~~"
		end
	end
	show("Subscribers")
	show("Users")
end

function Window:Notify(text, duration)
	playSound()
	local note = label(self.Gui, text, {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 260, 1, -20),
		Size = UDim2.fromOffset(240, 44),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Dark,
		TextWrapped = true,
		ZIndex = 10,
	})
	corner(8).Parent = note
	stroke(Theme.Accent, 2).Parent = note
	tween(note, { Position = UDim2.new(1, -16, 1, -20) }, 0.3)
	task.delay(duration or 3, function()
		tween(note, { Position = UDim2.new(1, 260, 1, -20) }, 0.3)
		task.wait(0.3)
		note:Destroy()
	end)
end

-- camera follows a player; call with nil to go back to yourself
function Window:Watch(target, onStop)
	for _, connection in ipairs(self.WatchConnections or {}) do
		connection:Disconnect()
	end
	self.WatchConnections = {}

	local function view(character)
		local humanoid = character and character:WaitForChild("Humanoid", 5)
		if humanoid then
			workspace.CurrentCamera.CameraSubject = humanoid
		end
	end

	if not target or not target.Parent then
		task.spawn(view, LocalPlayer.Character)
		return false
	end

	task.spawn(view, target.Character)
	self.WatchConnections = {
		target.CharacterAdded:Connect(view),
		LocalPlayer.CharacterAdded:Connect(function()
			task.wait(0.5)
			view(target.Character) -- keep watching after you respawn
		end),
		Players.PlayerRemoving:Connect(function(leaving)
			if leaving == target then
				self:Watch(nil)
				run(onStop)
			end
		end),
	}
	return true
end

function Window:Destroy()
	self:Watch(nil)
	if clickSound then
		clickSound:Destroy()
		clickSound = nil
	end
	for _, connection in ipairs(self.Connections) do
		connection:Disconnect()
	end
	self.Gui:Destroy()
end

local function makeDraggable(window, handle, target, canDrag)
	local dragging, startInput, startPosition
	local moved = false
	handle.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		moved = false
		if canDrag and not canDrag() then
			return
		end
		dragging, startInput, startPosition = input, input.Position, target.Position
	end)
	table.insert(window.Connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		local isMouse = dragging.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input ~= dragging and not isMouse then
			return
		end
		local delta = input.Position - startInput
		if delta.Magnitude > 6 then
			moved = true
		end
		target.Position = UDim2.new(
			startPosition.X.Scale, startPosition.X.Offset + delta.X,
			startPosition.Y.Scale, startPosition.Y.Offset + delta.Y
		)
	end))
	table.insert(window.Connections, UserInputService.InputEnded:Connect(function(input)
		if input == dragging or (dragging and input.UserInputType == dragging.UserInputType) then
			dragging = nil
		end
	end))
	return function()
		return moved
	end
end

-- the permanent main tab
local function buildHome(window, options)
	local page = createPage(window)
	local tab = window:_addTab({ Name = options.HomeName or "الرئيسية", Icon = "home" }, page)

	local card = page:_row(342)
	card.BackgroundTransparency = 0
	card.BackgroundColor3 = Theme.Dark
	corner(14).Parent = card
	stroke(Theme.Accent).Parent = card

	local avatar = new("ImageLabel", {
		Position = UDim2.fromOffset(14, 14),
		Size = UDim2.fromOffset(88, 88),
		BackgroundColor3 = Theme.Background,
		Parent = card,
	}, { corner(12), stroke(Theme.Accent) })
	thumbnail(avatar, LocalPlayer.UserId)

	local right = { TextXAlignment = Enum.TextXAlignment.Right }
	local function info(text, y, color, size)
		local obj = label(card, text, right)
		obj.Position = UDim2.new(0, 110, 0, y)
		obj.Size = UDim2.new(1, -124, 0, 20)
		obj.TextColor3 = color
		obj.TextSize = size
		return obj
	end
	info((options.Greeting or "مساء النور") .. " , @" .. LocalPlayer.Name, 20, Theme.Text, 15)
	info(options.Hint or ("اضغط [" .. window.Key.Name .. "] لاخفاء الواجهة"), 44, Theme.Muted, 13)

	local status = label(card, options.Status or ("الاشتراك : " .. (window:IsBuyer() and "مشترك" or "لايوجد")), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 72),
		Size = UDim2.fromOffset(160, 30),
		TextColor3 = Theme.AccentText,
		BackgroundTransparency = 0.5,
		BackgroundColor3 = Theme.Button,
	})
	corner(8).Parent = status
	stroke(Theme.Button).Parent = status

	local bar = new("Frame", {
		Position = UDim2.fromOffset(14, 108),
		Size = UDim2.new(1, -28, 0, 36),
		BackgroundColor3 = Theme.Background,
		Parent = card,
	}, { corner(8), stroke(Theme.Button) })
	local function stat(column, iconName, color)
		local holder = new("Frame", {
			Position = UDim2.fromScale(column / 3, 0),
			Size = UDim2.fromScale(1 / 3, 1),
			BackgroundTransparency = 1,
			Parent = bar,
		})
		icon(holder, iconName, color, 16, UDim2.new(1, -14, 0.5, 0))
		local obj = label(holder, "", { Size = UDim2.new(1, -26, 1, 0) })
		fit(obj, 14)
		return obj
	end
	window.StatLabels = {
		Subscribers = stat(0, "check", Color3.fromRGB(255, 205, 60)),
		Users = stat(1, "user", Theme.On),
	}
	window.StatNames = { Subscribers = "المشتركين", Users = "المستخدمين" }
	local players = stat(2, "globe", Theme.AccentText)
	window:_refreshStats()
	task.spawn(function()
		while window.Gui.Parent do
			task.wait(10)
			window:_refreshStats()
		end
	end)

	local function count(leaving)
		local total = #Players:GetPlayers() - (leaving and 1 or 0)
		players.Text = "اللاعبين: " .. total .. "/" .. Players.MaxPlayers
	end
	count()
	table.insert(window.Connections, Players.PlayerAdded:Connect(function()
		count()
	end))
	table.insert(window.Connections, Players.PlayerRemoving:Connect(function()
		count(true)
	end))

	new("Frame", {
		Position = UDim2.fromOffset(14, 152),
		Size = UDim2.new(1, -28, 0, 1),
		BackgroundColor3 = Theme.Button,
		Parent = card,
	})
	local heading = info(options.DevTitle or "مطورين السكربت", 158, Theme.AccentText, 16)
	heading.Position = UDim2.fromOffset(14, 158)
	heading.Size = UDim2.new(1, -28, 0, 20)

	local developers = options.Developers or {}
	for index, dev in ipairs(developers) do
		local column = new("Frame", {
			Position = UDim2.new((index - 1) / #developers, 0, 0, 182),
			Size = UDim2.new(1 / #developers, 0, 0, 130),
			BackgroundTransparency = 1,
			Parent = card,
		})
		label(column, dev.Name or "Dev", { Size = UDim2.new(1, 0, 0, 18) })
		local picture = new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 22),
			Size = UDim2.fromOffset(70, 70),
			BackgroundColor3 = Theme.Background,
			Image = dev.Image or "",
			Parent = column,
		}, { new("UICorner", { CornerRadius = UDim.new(1, 0) }), stroke(Theme.Accent) })
		if dev.UserId then
			thumbnail(picture, dev.UserId)
		end
		label(column, dev.Handle or "", {
			Position = UDim2.fromOffset(0, 95),
			Size = UDim2.new(1, 0, 0, 16),
			TextColor3 = Theme.AccentText,
			TextSize = 13,
		})
		label(column, dev.Role or "", {
			Position = UDim2.fromOffset(0, 112),
			Size = UDim2.new(1, 0, 0, 14),
			TextColor3 = Theme.Muted,
			TextSize = 11,
		})
	end

	label(card, (options.Footer or "© NightUI") .. "  •  " .. (options.Version or "v1"), {
		Position = UDim2.new(0, 0, 1, -20),
		Size = UDim2.new(1, 0, 0, 16),
		TextColor3 = Theme.Muted,
		TextSize = 11,
	})

	window:_select(tab, page)
	return page
end

function Library:CreateWindow(options)
	options = options or {}
	local colorName = options.Color or cycle(options.Colors or ColorOrder, "NightUI_color.txt")
	for key, value in pairs(Palettes[colorName] or Palettes.Blue) do
		Theme[key] = value
	end
	for key, value in pairs(options.Theme or {}) do
		Theme[key] = value
	end

	local parent = (gethui and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
	local old = parent:FindFirstChild("NightUI")
	if old then
		old:Destroy()
	end

	local window = setmetatable({
		Connections = {},
		TabButtons = {},
		Stats = { Subscribers = options.Subscribers, Users = options.Users },
		Buyers = options.Buyers or {},
		Buyer = options.IsBuyer == true,
		Discord = options.Discord,
		Key = options.ToggleKey or Enum.KeyCode.B,
		ColorName = colorName,
	}, Window)

	if clickSound then
		clickSound:Destroy()
	end
	if options.Sound == false then
		clickSound = nil
	else
		clickSound = new("Sound", {
			SoundId = options.Sound or "rbxasset://sounds/clickfast.wav",
			Volume = options.Volume or 0.6,
			Parent = SoundService,
		})
		task.spawn(ContentProvider.PreloadAsync, ContentProvider, { clickSound })
	end

	window.Gui = new("ScreenGui", {
		Name = "NightUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = parent,
	})
	window.Main = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		BackgroundColor3 = Theme.Background,
		Parent = window.Gui,
	}, { stroke(Theme.Accent, 3) })
	window.Scale = new("UIScale", { Parent = window.Main })

	local function resize()
		local view = window.Gui.AbsoluteSize
		if view.X > 0 then
			window.BaseScale = math.min(1.6, view.X * 0.92 / WIDTH, view.Y * 0.9 / HEIGHT)
			window.Scale.Scale = window.BaseScale
		end
	end
	window.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Theme.Dark,
		Active = true,
		Parent = window.Main,
	})
	label(bar, options.Title or "NightUI", {
		Font = Enum.Font.GothamMedium,
		TextColor3 = Theme.AccentText,
		TextSize = 27,
	})

	-- lock button: stops the window from being dragged
	local locked = false
	local lock = button(bar, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 1,
	})
	local drawLock = icon(lock, "lock", Theme.Accent, 24)
	lock.Activated:Connect(function()
		locked = not locked
		drawLock(locked and Theme.Off or Theme.Accent)
	end)
	makeDraggable(window, bar, window.Main, function()
		return not locked
	end)

	window.Sidebar = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(0, SIDEBAR, 1, -36),
		BackgroundColor3 = Theme.Dark,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = window.Main,
	})
	new("UIListLayout", {
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = window.Sidebar,
	})
	new("UIPadding", {
		PaddingTop = UDim.new(0, 9),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 3),
		PaddingRight = UDim.new(0, 3),
		Parent = window.Sidebar,
	})

	window.Content = new("Frame", {
		Position = UDim2.fromOffset(SIDEBAR, 36),
		Size = UDim2.new(1, -SIDEBAR, 1, -36),
		BackgroundTransparency = 1,
		Parent = window.Main,
	})

	-- animated blue / dark gradient: rotating border + moving line
	local dark = Theme.Accent:Lerp(Color3.new(0, 0, 0), 0.85)
	local function gradient(target)
		return new("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Theme.Accent),
				ColorSequenceKeypoint.new(0.5, dark),
				ColorSequenceKeypoint.new(1, Theme.Accent),
			}),
			Parent = target,
		})
	end
	local border = window.Main:FindFirstChildOfClass("UIStroke")
	border.Color = Color3.new(1, 1, 1)
	local borderGradient = gradient(border)
	local line = new("Frame", {
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
		Parent = window.Main,
	})
	local lineGradient = gradient(line)
	local spin
	spin = RunService.RenderStepped:Connect(function()
		if not window.Gui.Parent then
			spin:Disconnect()
			return
		end
		local now = os.clock()
		borderGradient.Rotation = (now * (options.SpinSpeed or 90)) % 360
		lineGradient.Offset = Vector2.new((now * 0.6) % 2 - 1, 0)
	end)
	table.insert(window.Connections, spin)

	-- floating open/close button
	local opener = button(window.Gui, {
		Position = UDim2.new(0, 40, 0.45, 0),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Theme.Dark,
	}, { corner(9), stroke(Theme.Button, 2) })
	icon(opener, options.Logo or "face", Theme.Accent, 28)
	local images = options.Images or (options.Image and { options.Image }) or {}
	if #images > 0 then
		local chosen = cycle(images, "NightUI_index.txt")
		task.spawn(function()
			local asset = resolveImage(chosen)
			if not asset or not window.Gui.Parent then
				return
			end
			new("ImageLabel", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.fromOffset(options.ImageSize or 96, options.ImageSize or 96),
				Rotation = options.ImageRotation or -15,
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
				Image = asset,
				ZIndex = 8,
				Parent = window.Main,
			})
			for _, child in ipairs(opener:GetChildren()) do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			new("ImageLabel", {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.new(1, -8, 1, -8),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
				Image = asset,
				Parent = opener,
			})
		end)
	end
	local wasDragged = makeDraggable(window, opener, opener)
	opener.Activated:Connect(function()
		if not wasDragged() then
			window:Toggle()
		end
	end)

	table.insert(window.Connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == window.Key then
			window:Toggle()
		end
	end))

	window.Home = buildHome(window, options)
	return window
end

return Library
