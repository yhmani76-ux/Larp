# LarpUILib

A phone-friendly Roblox (Luau) UI library for executors. Big touch targets, a draggable and resizable window, a round open/close button, 31 themes, smooth popups, configs, and a ready-made Settings tab.

Everything below was written from the library source. Anything marked *(optional)* can be left out.

---

## Contents

1. [Quick start](#quick-start)
2. [Loading the library](#loading-the-library)
3. [CreateWindow options](#createwindow-options)
4. [Tabs](#tabs)
5. [Elements](#elements)
6. [Element objects (Set / Get)](#element-objects-set--get)
7. [Notifications (popups)](#notifications-popups)
8. [Window functions](#window-functions)
9. [Themes](#themes)
10. [Settings tab](#settings-tab)
11. [Credits](#credits)
12. [Configs and Flags](#configs-and-flags)
13. [Icons](#icons)
14. [Round button](#round-button)
15. [Sizing and screen fit](#sizing-and-screen-fit)
16. [Image cards explained](#image-cards-explained)
17. [Troubleshooting](#troubleshooting)
18. [Changes in this version](#changes-in-this-version)

---

## Quick start

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/yhmani76-ux/Larp/refs/heads/main/LarpUi.lua"))()

local Window = Library:CreateWindow({
	Title = "My Hub",
	Accent = Color3.fromRGB(88, 101, 242),
	Theme = "Dark",
	Credits = { Author = "Goofy", Role = "Scripter & UI", Discord = "https://discord.gg/yourinvite" },
})

Window:AddDiscordTab({ Name = "Home", Invite = "https://discord.gg/yourinvite" })

local Main = Window:AddTab({ Name = "Main", Icon = "home" })

Main:AddToggle({
	Name = "God Mode", Default = false, Flag = "God",
	Callback = function(on) print(on) end,
})

Main:AddSlider({
	Name = "Walk Speed", Min = 16, Max = 200, Default = 16, Flag = "Speed",
	Callback = function(v) print(v) end,
})

Window:Notify({ Title = "Loaded", Content = "Hello!", Type = "success" })
```

A full script with every element is in `MobileUILib_Example.lua`.

---

## Loading the library

From a link (GitHub raw):

```lua
local Library = loadstring(game:HttpGet("YOUR_RAW_LINK"))()
```

From a local file:

```lua
local Library = loadstring(readfile("MobileUILib__4_.lua"))()
```

The library returns a table. `Library:CreateWindow(opts)` returns the `Window`.

---

## CreateWindow options

| Option | Default | What it does |
|---|---|---|
| `Title` | `"UI Library"` | Text in the top bar and the loading screen |
| `Accent` | blurple | Main color (buttons, sliders, highlights) |
| `Theme` | `"Dark"` | Any name from the [theme list](#themes) |
| `Size` | `Vector2.new(800, 400)` | Design size. Players can also drag the corner grip |
| `Intro` | `true` | Loading splash. `false` skips it |
| `LoadingImage` | none | Image id or icon name shown in the splash |
| `LoadingTips` | built-in tips | Table of tip strings shown while loading |
| `OpenOnStart` | `true` | Open the window when it is built |
| `Settings` | `true` | Builds the Settings tab and gear button |
| `ToggleButton` | `true` | Show the round floating button |
| `ToggleKey` | `Enum.KeyCode.RightShift` | Keyboard key that opens/closes |
| `ToggleImage` | none | Picture for the round button (asset id or icon name) |
| `ToggleSize` | `62` | Size of the round button |
| `Blur` | `true` | Blur the game behind the window while open |
| `NotifyPosition` | `"BottomRight"` | `BottomRight`, `TopRight`, `BottomLeft`, `TopLeft` |
| `NotifyWidth` | `340` | Popup width |
| `ConfigFolder` | `Title` | Folder name used for saved configs |
| `Credits` | none | See [Credits](#credits) |
| `Name` | `"MobileUILib"` | Name of the ScreenGui (an old one with the same name is removed) |
| `Icons` | auto | A ready icon set table (advanced) |
| `IconsUrl` | built-in link | Link to your own `Icons.lua` |
| `IconQuality` | `"high"` | `"high"` or `"fast"` |

`Subtitle` is no longer drawn. The version label was removed on purpose.

---

## Tabs

```lua
Window:AddTabSection("MAIN")                         -- small heading in the tab list
local Tab = Window:AddTab({ Name = "Main", Icon = "home" })
local Tab2 = Window:AddTab("Other")                  -- a plain string also works
```

`Icon` can be a Lucide icon name (`"home"`, `"shield"`) or an `rbxassetid://` image.

### Home (Discord) tab

```lua
local Home = Window:AddDiscordTab({
	Name = "Home",
	TabIcon = "home",
	Invite = "https://discord.gg/yourinvite",
	ServerName = "My Server",       -- otherwise it is loaded from Discord
	Icon = "rbxassetid://123",      -- server icon (otherwise loaded from Discord)
	Banner = "rbxassetid://123",    -- banner (otherwise loaded from Discord)
	Members = 1200, Online = 300,   -- only if you want to force the numbers
	GameName = "My Game",
	GameInfo = "Short text about the game.",
	InfoTitle = "About",
	Info = "Welcome to My Hub!",    -- a string, or a table of lines
	Updates = { "- Added themes", "- Fixed bugs" },
})

Home:SetInfo("New text", "News")    -- text, optional new title
Home:SetUpdates("- New line")
Home:Refresh()                      -- reload member/online counts
```

The Join Server button copies the invite. The Info card and the Updates card sit directly under each other. `<b>` tags are stripped from Info and Updates; other rich text tags still work.

---

## Elements

All elements take `Name`, `Description`, `Icon`, `Callback` and an optional `Flag` (used for configs).

### Text

```lua
Tab:AddSection("Title")                 -- small colored heading
Tab:AddLabel("Some text")               -- wrapping text
Tab:AddDivider()                        -- thin line
Tab:AddParagraph({ Title = "Hi", Icon = "info", Content = "Description text" })
```

### Button

```lua
Tab:AddButton({ Name = "Run", Description = "Does a thing", ButtonText = "Go", Callback = function() end })
```

### Toggle

```lua
local t = Tab:AddToggle({ Name = "God Mode", Default = false, Flag = "God", Callback = function(on) end })

-- optional collapsible panel under the toggle
local panel = t.AddSettings()
panel:AddSlider({ Name = "Strength", Min = 1, Max = 10, Default = 5 })
panel:AddDropdown({ Name = "Mode", Options = { "Soft", "Hard" } })
```

### Slider

```lua
Tab:AddSlider({ Name = "Speed", Min = 16, Max = 200, Default = 16, Increment = 1, Suffix = " sp", Callback = function(v) end })
```

### Stepper (minus / plus)

```lua
Tab:AddStepper({ Name = "Count", Min = 1, Max = 10, Default = 1, Step = 1, Suffix = "", Callback = function(v) end })
```

### Progress bar

```lua
local bar = Tab:AddProgress({ Name = "Loading", Min = 0, Max = 100, Default = 40, Suffix = "%" })
bar.Set(80)
```

### Segmented choice

```lua
Tab:AddSegmented({ Name = "Mode", Options = { "Easy", "Normal", "Hard" }, Default = "Normal", Callback = function(v) end })
```

### Dropdown and multi-dropdown

```lua
local d = Tab:AddDropdown({
	Name = "Team", Options = { "Red", "Blue" }, Default = "Red", Placeholder = "Pick one", Search = true,
	Callback = function(name) end,
})
d.Refresh({ "Red", "Blue", "Green" })      -- replace the list

Tab:AddMultiDropdown({
	Name = "Targets", Options = { "Players", "Items" }, Default = { "Players" },
	Callback = function(list) end,          -- table of selected names
})
```

### Color picker

```lua
Tab:AddColorPicker({ Name = "ESP Color", Default = Color3.fromRGB(255, 80, 80), Callback = function(c) end })
```

### Text box

```lua
Tab:AddTextBox({ Name = "Message", Placeholder = "Type here...", ButtonText = "Send", Default = "", Callback = function(text) end })
```

### Keybind

```lua
Tab:AddKeybind({
	Name = "Fly Key", Default = Enum.KeyCode.F,   -- or "F"
	Callback = function(key) end,                  -- the bound key was pressed
	Changed = function(key) end,                   -- the player picked a new key
})
```

### Group (collapsible section)

```lua
local g = Tab:AddGroup({ Name = "Extra", Icon = "folder", Open = false })
g:AddToggle({ Name = "Option A" })
g:AddButton({ Name = "Option B", Callback = function() end })
g:SetOpen(true)
```

### Image card

```lua
Tab:AddImage({ Image = "rbxassetid://123", Height = 140, Caption = "Text under the picture" })
```

See [Image cards explained](#image-cards-explained).

---

## Element objects (Set / Get)

Elements that keep a value return an object:

| Element | Functions |
|---|---|
| Toggle | `Set(bool)`, `Get()`, `AddSettings()` |
| Slider | `Set(n)`, `Get()` |
| Stepper | `Set(n)`, `Get()` |
| Progress | `Set(n)`, `Get()` |
| Segmented | `Set(text)`, `Get()` |
| Dropdown | `Set(name)`, `Get()`, `Refresh(list)` |
| Multi-dropdown | `Set(list)`, `Get()`, `Refresh(list)` |
| Color picker | `Set(Color3)`, `Get()` |
| Text box | `Set(text)`, `Get()` |
| Keybind | `Set(key)`, `Get()`, `GetKey()` |
| Image | `Set(image)` |

---

## Notifications (popups)

```lua
Window:Notify({
	Title = "Update found",
	Content = "Install it now?",
	Type = "info",          -- "info" | "success" | "warning" | "error"
	Icon = "download",      -- optional icon name
	Duration = 4,           -- seconds. 0 = stays until tapped
	Progress = 0.5,         -- 0..1 shows a progress bar (stays until finished)
	Actions = {             -- buttons inside the popup
		{ Text = "Later" },
		{ Text = "Install", Primary = true, Callback = function() end },
	},
	Force = false,          -- true = show even when Popups are switched off
})
```

| Option | Notes |
|---|---|
| `Duration` | Default is the "Popup Time" from Settings (4 seconds). Popups with `Actions` default to 8. Popups with `Progress` stay until finished |
| `Actions` | Each action: `Text`, `Callback`, `Primary` (accent colored), `Keep = true` (do not close after pressing) |
| Same popup twice | Becomes a counter badge (x2, x3 ...) instead of stacking |
| Limit | At most 5 popups at once. The oldest closes first |

Returns a handle:

```lua
local n = Window:Notify({ Title = "Downloading", Progress = 0 })
n.Update({ Progress = 0.5, Content = "Halfway" })
n.Update({ Title = "Done", Type = "success", Icon = "circle-check" })
n.Dismiss()
```

`Update` accepts `Title`, `Content`, `Type`, `Icon`, `Progress`, `Duration`.

### How popups look and behave

- Tinted card with a colored side stripe, a colored border, and a small type label (INFO, SUCCESS, WARNING, ERROR).
- Smooth entry: older popups slide to make room, then the new one glides in with a small bounce and the icon pops.
- Tap a popup, or swipe it toward the screen edge, to close it. It shrinks slightly while pressed and while closing.
- A thin bar at the bottom shows the time left.
- Position is set with `NotifyPosition` or `Window:SetNotifyPosition(name)`.

---

## Window functions

| Function | What it does |
|---|---|
| `Window:Show()` / `Hide()` / `Toggle()` | Open, close, flip |
| `Window:Destroy()` | Remove the UI completely |
| `Window:ResetWindow()` | Default size and place |
| `Window:SetTheme(name)` | Change every surface color (accent stays) |
| `Window:SetAccent(Color3)` | Change the accent color |
| `Window:SetSizeMul(n)` | Scale the whole UI (Settings uses 0.6 to 1.4) |
| `Window:SetTransparency(0..1)` | Make the window see-through |
| `Window:SetBlur(bool)` | Background blur on/off |
| `Window:SetFloatingButton(bool)` | Show or hide the round button |
| `Window:SetToggleImage(id or icon)` | Picture on the round button |
| `Window:SetToggleSize(n)` | Round button size |
| `Window:SetNotifyPosition(name)` | Popup corner |
| `Window:SelectTab(tab)` | Switch to a tab |
| `Window:SaveConfig(name)` / `LoadConfig(name)` | Save or load flags |

Window fields you can read or set: `Window.NotifyEnabled` (popups on/off), `Window.NotifyTime` (default popup seconds), `Window.ThemeName`.

---

## Themes

31 themes:

**Dark:** Dark, Midnight, Ocean, Rose, Forest, Amoled, Purple, Sunset, Mocha, Mint, Crimson, Nord, Dracula, Cyberpunk, Slate, Gold, Aurora, Ember, Lavender, Matrix, Ice, Bubblegum, Graphite, Abyss, Toxic, Ruby

**Light:** Light, Sakura, Cloud, Paper, Lemon

```lua
Window:SetTheme("Aurora")
```

Picking a theme in Settings also sets that theme's accent color. Pick an accent after the theme if you want a different one. You can also pass a table with `Background`, `Panel`, `Element`, `ElementHover`, `Track`, `Text`, `SubText`, `Border` colors to `SetTheme`.

Accent presets in Settings: Blurple, Red, Green, Pink, Orange, Cyan, Purple, Yellow, Teal, Lime, Sky, White.

---

## Settings tab

Built automatically (`Settings = true`). Opened with the gear button in the profile card.

- **Theme:** theme dropdown, accent color, accent preset
- **Size:** size preset, UI Size slider, transparency, background blur, reset window
- **Notifications:** corner, Popups on/off, Popup Time, preview popups, preview progress
- **Config:** config name + save, load
- **Credits:** the "Made by" card
- **Danger zone:** destroy UI

The gear lights up in the accent color while Settings is open and always follows theme and accent changes.

---

## Credits

```lua
Library:CreateWindow({
	Title = "My Hub",
	Credits = {
		Author = "Goofy",                          -- "Made by Goofy"
		Role = "Lead Scripter & UI Designer",
		Thanks = { "Nova", "Pixel", "Echo" },      -- or a single string
		Discord = "https://discord.gg/yourinvite", -- adds a Copy button
	},
})
```

Shown at the bottom of Settings. If you give no `Credits`, the card says "Made by Goofy" and "Built with MobileUILib". Set `Author` to change it.

---

## Configs and Flags

Give any element a `Flag` to include it in configs:

```lua
Tab:AddToggle({ Name = "God", Flag = "God" })
Window:SaveConfig("legit")
Window:LoadConfig("legit")
```

- Files are saved to `MobileUILib/<ConfigFolder>/<name>.json`.
- Needs an executor with `writefile`, `readfile` (and `makefolder`, `isfile` where available). Without them a popup says it is not supported.
- Colors are stored as hex and restored automatically.
- Settings elements (theme, accent, size, popups) have flags too, so they save with your config.

---

## Icons

Icons use the Lucide set (about 1500 names), loaded from `Icons.lua`.

```lua
Window:AddTab({ Name = "Home", Icon = "home" })
Tab:AddToggle({ Name = "Shield", Icon = "shield" })
```

- Use your own file with `IconsUrl = "<raw link to Icons.lua>"`.
- If the file cannot be loaded, icons are skipped and everything else still works.
- You can also use `rbxassetid://123` or a plain number as an icon.

---

## Round button

The floating open/close button is configured in code only (there is no UI for it):

```lua
Library:CreateWindow({ ToggleButton = true, ToggleSize = 62, ToggleImage = "rbxassetid://123" })
Window:SetToggleImage("ghost")
Window:SetToggleSize(70)
Window:SetFloatingButton(false)
```

- Drag it anywhere. It snaps to the nearest screen edge.
- Tap it to open or close.
- The three-bar icon turns when the window opens.

---

## Sizing and screen fit

- The window scales to fit the screen automatically.
- **UI Size** scales everything together. Text is never drawn smaller than 0.85x; below that the window frame shrinks instead, so the size matches the slider.
- After any size change, and after you drag the window, it is moved back so the whole window stays on screen.
- Drag the dots in the bottom-right corner to resize. Drag the top bar to move.
- The sidebar width follows the window width.
- There is no separate text size setting any more. One UI Size controls it all.

---

## Image cards explained

An image card is a picture with an optional line of text under it.

```lua
Tab:AddImage({
	Image = "rbxassetid://123456789",
	Height = 140,
	Caption = "Optional text under the picture",
})
```

`Image` can be:

| Value | Shows |
|---|---|
| `"rbxassetid://123456789"` | Your own picture. Upload it to Roblox and copy the id |
| `"rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150"` | The icon of the current game |
| `"rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150"` | The player's face photo |

`Height` is how tall the card is. `Caption` is optional. `card.Set(newImage)` changes the picture later.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| No icons | The `Icons.lua` link could not load. Set `IconsUrl` to a working raw link |
| Config buttons say "not supported" | Your executor has no `writefile` / `readfile` |
| Copy button says "not supported" | Your executor has no `setclipboard` |
| No popups show | Popups may be off in Settings, or `Window.NotifyEnabled = false`. Use `Force = true` to override |
| Window is off screen | Settings, Reset Window. Resizing and dragging also clamp it back on screen now |
| Server icon or banner is empty | Needs `request` and `getcustomasset` + `writefile`. Otherwise pass `Icon` and `Banner` yourself |
| Two scrollbars | Fixed. Only the custom rounded one is used |
| Round button missing | `ToggleButton = false` was set, or `Window:SetFloatingButton(false)` was called |

---

## Changes in this version

- Removed the second (native) scrollbar. Only the rounded accent scrollbar remains.
- The settings gear now updates immediately when the theme or accent changes.
- The Updates card sits directly under the Info card (exact text heights, no empty gap).
- The version / Subtitle label in the top bar was removed.
- `<b>` tags removed from the default text and stripped from Info and Updates.
- Text size setting removed. One UI Size drives the whole interface, and the window is kept on screen after size changes and drags.
- 12 new themes (Aurora, Ember, Lavender, Matrix, Ice, Bubblegum, Graphite, Abyss, Toxic, Ruby, Paper, Lemon) and 6 new accent presets.
- New popups: tinted card, colored stripe and border, type label, smooth stacking, bounce-in, press feedback, close mark, popup on/off and popup time settings.
- Credits card in Settings, set with `Credits = { ... }`.
- Round button settings are code-only.
