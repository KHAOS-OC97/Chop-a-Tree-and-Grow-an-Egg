--[=[
MARKET SNIPER HOC NOC | Chop a Tree and Grow an Egg
RGB interface + icon minimization + per-player local configuration.
The market operations below use the same Market remote actions as the
supplied original script. This file does not add teleport functionality.
Persistence requirements (executor environment): readfile + writefile.
makefolder is optional; without it, the JSON file is stored at the root.
Configurations are local to this device/executor and keyed by PlaceId/UserId.
]=]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local LocalPlayer = Players.LocalPlayer
local EggGame = ReplicatedStorage:WaitForChild("EggGame")
local Market = EggGame:WaitForChild("Remotes"):WaitForChild("Market")
local Config = require(EggGame:WaitForChild("Config"))
local okShared, Shared = pcall(require, ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CURRENCY = okShared and Shared.Market and Shared.Market.CashOff and "Points" or "Cash"
local MarketCfg = okShared and Shared.Market or {}
-- Market categories: pets by rarity, eggs by egg, fruits by fruit.
local KINDS = {"Pet", "Egg", "Fruit"}
local CATS = {Pet = Config.Tiers or {"Celestial", "Cosmic"}, Egg = {}, Fruit = {}}
for _, egg in Config.Eggs or {} do
if type(egg) == "table" and type(egg.Key) == "string" then
table.insert(CATS.Egg, egg.Key)
end
end
for _, fruit in Config.Fruits or {} do
if type(fruit) == "table" and type(fruit.Name) == "string" then
table.insert(CATS.Fruit, fruit.Name)
end
end
local MUTATIONS = {}
for _, mutation in Config.Mutations or {} do
local name = type(mutation) == "table" and mutation.Name or mutation
if type(name) == "string" and name ~= "Normal" then
table.insert(MUTATIONS, name)
end
end
local function kindSettings(on, cats)
return {
on = on,
maxPrice = 50,
minIncome = 0,
mutatedOnly = false,
cats = cats,
muts = {},
}
end
local settings = {
on = false,
kinds = {
Pet = kindSettings(true, {Celestial = true, Cosmic = true}),
Egg = kindSettings(false, {}),
Fruit = kindSettings(false, {}),
},
autoSell = false,
markupMode = "pct",
markupPct = 20,
markupAdd = 5,
autoRelist = false,
relistEvery = 10,
}
-- ═══════════════════════════════════════════════════════════════════════
-- HOC NOC | PER-PLAYER LOCAL CONFIGURATION
-- Each player + game gets a separate JSON file on their own device.
-- ═══════════════════════════════════════════════════════════════════════
local uiPrefs = {selectedTab = "Pet"}
local STORAGE_FOLDER = "HOCNOC_MarketSniper"
local canRead = type(readfile) == "function"
local canWrite = type(writefile) == "function"
local canSave = canRead and canWrite
local storageFile
if canSave then
if type(makefolder) == "function" then
pcall(makefolder, STORAGE_FOLDER)
storageFile = STORAGE_FOLDER .. "/"
else
storageFile = ""
end
storageFile = storageFile .. string.format(
"MarketSniper_%s_%s.json",
tostring(game.PlaceId),
tostring(LocalPlayer.UserId)
)
end
local lastSavedSnapshot
local function mergeConfig(destination, source, parentKey)
if type(destination) ~= "table" or type(source) ~= "table" then
return
end
for key, value in pairs(source) do
local current = destination[key]
if type(current) == "table" and type(value) == "table" then
mergeConfig(current, value, key)
elseif current ~= nil and type(current) == type(value) then
destination[key] = value
elseif current == nil
and (parentKey == "cats" or parentKey == "muts")
and type(value) == "boolean" then
destination[key] = value
end
end
end
local function loadSettings()
if not canSave then
warn("[HOC NOC] Executor file APIs unavailable; settings will reset next execution.")
return
end
local readOK, content = pcall(readfile, storageFile)
if not readOK or type(content) ~= "string" or content == "" then
print("[HOC NOC] No saved profile found. Using default settings.")
return
end
local decodeOK, data = pcall(function()
return HttpService:JSONDecode(content)
end)
if not decodeOK or type(data) ~= "table" then
warn("[HOC NOC] Saved JSON is invalid. Using default settings.")
return
end
if data.userId ~= nil and tonumber(data.userId) ~= LocalPlayer.UserId then
warn("[HOC NOC] Profile UserId mismatch. Ignoring file.")
return
end
if data.placeId ~= nil and tonumber(data.placeId) ~= game.PlaceId then
warn("[HOC NOC] Profile PlaceId mismatch. Ignoring file.")
return
end
local savedSettings = type(data.settings) == "table" and data.settings or data
mergeConfig(settings, savedSettings)
if type(data.ui) == "table" then
mergeConfig(uiPrefs, data.ui)
end
print("[HOC NOC] Profile loaded for " .. LocalPlayer.Name .. " (" .. tostring(LocalPlayer.UserId) .. ")")
end
local function saveSettings(force)
if not canSave then
return false
end
local payload = {
version = 1,
userId = LocalPlayer.UserId,
playerName = LocalPlayer.Name,
placeId = game.PlaceId,
settings = settings,
ui = uiPrefs,
}
local encodeOK, encoded = pcall(function()
return HttpService:JSONEncode(payload)
end)
if not encodeOK then
warn("[HOC NOC] Could not encode profile: " .. tostring(encoded))
return false
end
if not force and encoded == lastSavedSnapshot then
return true
end
local writeOK, writeError = pcall(writefile, storageFile, encoded)
if not writeOK then
warn("[HOC NOC] Could not write profile: " .. tostring(writeError))
return false
end
lastSavedSnapshot = encoded
return true
end
loadSettings()
-- ═══════════════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════════════
local SUFFIXES = {
"K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid",
"Sxd", "Spd", "Ocd", "Nod", "Vg", "UVg", "DVg", "TVg", "QaVg", "QiVg", "SxVg", "SpVg", "OcVg", "NoVg", "Tg"
}
local SUFFIX = {}
for i, suffix in SUFFIXES do
SUFFIX[suffix:lower()] = 10 ^ (3 * i)
end
local function parseNumber(value)
value = tostring(value):lower():gsub("[%s,$]", "")
local number, suffix = value:match("^([%d%.]+)(%a*)$")
number = tonumber(number)
if not number then return nil end
if suffix == "" then return number end
return SUFFIX[suffix] and number * SUFFIX[suffix] or nil
end
local function money(value)
local ok, formatted = pcall(Config.formatCash, value)
return ok and formatted or tostring(value)
end
local function amount(value)
if CURRENCY == "Points" then
local ok, formatted = pcall(Config.formatNumber, value)
return ok and formatted or tostring(value)
end
return money(value)
end
local function balance()
if CURRENCY == "Points" then
return tonumber(LocalPlayer:GetAttribute("TimePoints")) or 0
end
local wallet = LocalPlayer:FindFirstChild("Wallet")
local cash = wallet and wallet:FindFirstChild("Cash")
return cash and cash.Value or 0
end
local function income(entry)
local ok, value = pcall(
Config.petIncome,
entry.Tier,
entry.Mutation or "Normal",
tonumber(entry.Giant) or 0,
entry.Name
)
return ok and tonumber(value) or 0
end
local function ask(...)
local ok, result = pcall(Market.InvokeServer, Market, ...)
return ok and type(result) == "table" and result or nil
end
-- ═══════════════════════════════════════════════════════════════════════
-- HOC NOC RGB INTERFACE
-- ═══════════════════════════════════════════════════════════════════════
local guiParent
if type(gethui) == "function" then
local getOK, hui = pcall(gethui)
if getOK and hui then guiParent = hui end
end
guiParent = guiParent or game:GetService("CoreGui")
local oldGui = guiParent:FindFirstChild("MarketSniper")
if oldGui then
oldGui:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "MarketSniper"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
gui.Parent = guiParent
local function make(className, parent, properties)
local object = Instance.new(className)
for property, value in pairs(properties) do
object[property] = value
end
object.Parent = parent
return object
end
local BG = Color3.fromRGB(18, 20, 32) -- deep smoked-glass tint
local CARD = Color3.fromRGB(22, 25, 39) -- translucent glass surfaces
local CARD_HI = Color3.fromRGB(23, 26, 38)
local LINE = Color3.fromRGB(43, 46, 62)
local TEXT = Color3.fromRGB(245, 246, 255)
local DIM = Color3.fromRGB(135, 139, 158)
local ACCENT = Color3.fromRGB(160, 90, 255)
local GOOD = Color3.fromRGB(70, 230, 145)
local WARN = Color3.fromRGB(255, 185, 70)
local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local ROW = UserInputService.TouchEnabled and 30 or 22
local QUICK = TweenInfo.new(0.15, Enum.EasingStyle.Quad)
local function tween(object, properties)
TweenService:Create(object, QUICK, properties):Play()
end
local RGB_SEQUENCE = ColorSequence.new({
ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 35, 85)),
ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 145, 35)),
ColorSequenceKeypoint.new(0.33, Color3.fromRGB(220, 255, 40)),
ColorSequenceKeypoint.new(0.50, Color3.fromRGB(30, 255, 145)),
ColorSequenceKeypoint.new(0.67, Color3.fromRGB(35, 175, 255)),
ColorSequenceKeypoint.new(0.83, Color3.fromRGB(180, 55, 255)),
ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 35, 85)),
})
local function animatedRGB(target, duration)
local gradient = make("UIGradient", target, {
Color = RGB_SEQUENCE,
Rotation = 0,
})
local animation = TweenService:Create(
gradient,
TweenInfo.new(duration or 6, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
{Rotation = 360}
)
animation:Play()
return gradient
end
local function rgbBorder(target, thickness)
local stroke = make("UIStroke", target, {
Color = Color3.new(1, 1, 1),
Thickness = thickness or 2,
ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
})
animatedRGB(stroke, 6)
return stroke
end
local function corner(object, radius)
make("UICorner", object, {CornerRadius = UDim.new(0, radius)})
end
local order = 0
local function nextOrder()
order += 1
return order
end
local function text(parent, properties)
properties.BackgroundTransparency = 1
properties.TextColor3 = properties.TextColor3 or TEXT
properties.Font = properties.Font or FONT
properties.TextSize = properties.TextSize or 12
properties.TextXAlignment = properties.TextXAlignment or Enum.TextXAlignment.Left
properties.TextTruncate = properties.TextTruncate or Enum.TextTruncate.AtEnd
return make("TextLabel", parent, properties)
end
local win = make("Frame", gui, {
Size = UDim2.fromOffset(700, 0),
AutomaticSize = Enum.AutomaticSize.Y,
Position = UDim2.fromOffset(40, 120),
BackgroundColor3 = BG,
BackgroundTransparency = 0.22, -- smoked-glass effect
Active = true,
})
corner(win, 14)
rgbBorder(win, 2)
make("UIPadding", win, {
PaddingTop = UDim.new(0, 10),
PaddingBottom = UDim.new(0, 12),
PaddingLeft = UDim.new(0, 12),
PaddingRight = UDim.new(0, 12),
})
make("UIListLayout", win, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
local function vlist(parent, width)
local frame = make("Frame", parent, {
Size = UDim2.new(width, 0, 0, 0),
AutomaticSize = Enum.AutomaticSize.Y,
BackgroundTransparency = 1,
LayoutOrder = nextOrder(),
})
make("UIListLayout", frame, {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder})
return frame
end
local function hlist(parent, gap)
local frame = make("Frame", parent, {
Size = UDim2.new(1, 0, 0, 0),
AutomaticSize = Enum.AutomaticSize.Y,
BackgroundTransparency = 1,
LayoutOrder = nextOrder(),
})
make("UIListLayout", frame, {
FillDirection = Enum.FillDirection.Horizontal,
Padding = UDim.new(0, gap),
SortOrder = Enum.SortOrder.LayoutOrder,
})
return frame
end
local function card(parent, width, offset)
local frame = make("Frame", parent, {
Size = UDim2.new(width, offset or 0, 0, 0),
AutomaticSize = Enum.AutomaticSize.Y,
BackgroundColor3 = CARD,
BackgroundTransparency = 0.22, -- matching translucent inner cards
LayoutOrder = nextOrder(),
})
corner(frame, 9)
make("UIStroke", frame, {Color = LINE, Thickness = 1})
make("UIPadding", frame, {
PaddingTop = UDim.new(0, 8),
PaddingBottom = UDim.new(0, 8),
PaddingLeft = UDim.new(0, 10),
PaddingRight = UDim.new(0, 10),
})
make("UIListLayout", frame, {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder})
return frame
end
local function label(parent, value)
return text(parent, {
Size = UDim2.new(1, 0, 0, 16),
Text = value,
TextColor3 = DIM,
TextSize = 11,
LayoutOrder = nextOrder(),
})
end
local function header(parent, value)
local heading = text(parent, {
Size = UDim2.new(1, 0, 0, 20),
Text = string.upper(value),
TextColor3 = ACCENT,
TextSize = 10,
Font = FONT_BOLD,
LayoutOrder = nextOrder(),
})
animatedRGB(heading, 8)
return heading
end
local function hoverRow(parent)
local row = make("TextButton", parent, {
Size = UDim2.new(1, 0, 0, ROW),
BackgroundColor3 = CARD_HI,
BackgroundTransparency = 1,
Text = "",
AutoButtonColor = false,
LayoutOrder = nextOrder(),
})
corner(row, 5)
row.MouseEnter:Connect(function()
tween(row, {BackgroundTransparency = 0})
end)
row.MouseLeave:Connect(function()
tween(row, {BackgroundTransparency = 1})
end)
return row
end
local function check(parent, value, onClick)
local row = hoverRow(parent)
local square = make("Frame", row, {
Size = UDim2.fromOffset(14, 14),
Position = UDim2.new(0, 4, 0.5, -7),
BackgroundColor3 = BG,
})
corner(square, 4)
local stroke = make("UIStroke", square, {Color = LINE, Thickness = 1})
local dot = make("Frame", square, {
Size = UDim2.fromOffset(6, 6),
Position = UDim2.fromOffset(4, 4),
BackgroundColor3 = Color3.new(1, 1, 1),
Visible = false,
})
corner(dot, 2)
local title = text(row, {
Size = UDim2.new(1, -26, 1, 0),
Position = UDim2.fromOffset(26, 0),
Text = value,
})
row.MouseButton1Click:Connect(onClick)
local function setChecked(on)
tween(square, {BackgroundColor3 = on and ACCENT or BG})
stroke.Color = on and ACCENT or LINE
dot.Visible = on
title.TextColor3 = on and TEXT or DIM
end
return setChecked, row
end
local function toggle(parent, value, initial, onChange)
local on = initial
local row = hoverRow(parent)
local title = text(row, {
Size = UDim2.new(1, -44, 1, 0),
Position = UDim2.fromOffset(4, 0),
Text = value,
})
local track = make("Frame", row, {
Size = UDim2.fromOffset(30, 16),
Position = UDim2.new(1, -34, 0.5, -8),
BackgroundColor3 = LINE,
})
corner(track, 8)
local knob = make("Frame", track, {
Size = UDim2.fromOffset(12, 12),
Position = UDim2.fromOffset(2, 2),
BackgroundColor3 = Color3.new(1, 1, 1),
})
corner(knob, 6)
local function show()
tween(track, {BackgroundColor3 = on and ACCENT or LINE})
tween(knob, {Position = UDim2.fromOffset(on and 16 or 2, 2)})
title.TextColor3 = on and TEXT or DIM
end
row.MouseButton1Click:Connect(function()
on = not on
show()
onChange(on)
end)
show()
end
local function numberBox(row, value, width, rightOffset)
local box = make("TextBox", row, {
Size = UDim2.new(0, width, 1, -4),
Position = UDim2.new(1, -(width + (rightOffset or 0)), 0, 2),
BackgroundColor3 = BG,
Text = value,
TextColor3 = TEXT,
Font = FONT_MED,
TextSize = 12,
ClearTextOnFocus = false,
TextXAlignment = Enum.TextXAlignment.Right,
})
corner(box, 5)
local stroke = make("UIStroke", box, {Color = LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
make("UIPadding", box, {PaddingRight = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6)})
box.Focused:Connect(function() stroke.Color = ACCENT end)
box.FocusLost:Connect(function() stroke.Color = LINE end)
return box
end
local function field(row, value, onDone, width)
local box = numberBox(row, value, width or 70, 4)
box.FocusLost:Connect(function()
local number = parseNumber(box.Text)
if number then onDone(number) end
box.Text = tostring(onDone(nil))
end)
return box
end
local function input(parent, title, value, onDone)
local row = make("Frame", parent, {
Size = UDim2.new(1, 0, 0, ROW),
BackgroundTransparency = 1,
LayoutOrder = nextOrder(),
})
text(row, {
Size = UDim2.new(1, -80, 1, 0),
Position = UDim2.fromOffset(4, 0),
Text = title,
TextColor3 = DIM,
})
field(row, value, onDone)
end
local function suffixInput(parent, title, onChange, initialValue)
local num, suffixIndex = 0, 0
local initial = tonumber(initialValue) or 0
if initial > 0 then
for i = #SUFFIXES, 1, -1 do
local multiplier = 10 ^ (3 * i)
if initial >= multiplier and initial % multiplier == 0 then
num = initial / multiplier
suffixIndex = i
break
end
end
if suffixIndex == 0 then num = initial end
end
local function apply()
onChange(num * (suffixIndex > 0 and 10 ^ (3 * suffixIndex) or 1))
end
local row = make("Frame", parent, {
Size = UDim2.new(1, 0, 0, ROW),
BackgroundTransparency = 1,
LayoutOrder = nextOrder(),
})
text(row, {
Size = UDim2.new(1, -104, 1, 0),
Position = UDim2.fromOffset(4, 0),
Text = title,
TextColor3 = DIM,
})
local box = numberBox(row, tostring(num), 48, 52)
box.FocusLost:Connect(function()
local number = tonumber((box.Text:gsub("[%s,$]", "")))
if number and number >= 0 then
num = number
apply()
end
box.Text = tostring(num)
end)
local pick = make("TextButton", row, {
Size = UDim2.new(0, 46, 1, -4),
Position = UDim2.new(1, -50, 0, 2),
BackgroundColor3 = CARD_HI,
Text = (suffixIndex == 0 and "—" or SUFFIXES[suffixIndex]) .. " ▾",
TextColor3 = TEXT,
Font = FONT_MED,
TextSize = 12,
AutoButtonColor = false,
})
corner(pick, 5)
make("UIStroke", pick, {Color = LINE, Thickness = 1})
local list = make("ScrollingFrame", row, {
Size = UDim2.new(0, 64, 0, ROW * 6),
Position = UDim2.new(1, -68, 1, 2),
BackgroundColor3 = CARD_HI,
Visible = false,
ZIndex = 20,
BorderSizePixel = 0,
CanvasSize = UDim2.new(),
AutomaticCanvasSize = Enum.AutomaticSize.Y,
ScrollBarThickness = 3,
ScrollBarImageColor3 = ACCENT,
})
corner(list, 6)
make("UIStroke", list, {Color = LINE, Thickness = 1})
make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
for i = 0, #SUFFIXES do
local button = make("TextButton", list, {
Size = UDim2.new(1, 0, 0, ROW - 4),
BackgroundTransparency = 1,
Text = i == 0 and "—" or SUFFIXES[i],
TextColor3 = TEXT,
Font = FONT,
TextSize = 12,
ZIndex = 21,
LayoutOrder = i,
})
button.MouseButton1Click:Connect(function()
suffixIndex = i
pick.Text = (i == 0 and "—" or SUFFIXES[i]) .. " ▾"
list.Visible = false
apply()
end)
end
pick.MouseButton1Click:Connect(function()
list.Visible = not list.Visible
end)
end
local function checkList(parent, title, names, selected)
local column = card(parent, 1 / 3, -6)
local heading = header(column, title)
local list = make("ScrollingFrame", column, {
Size = UDim2.new(1, 0, 0, ROW * 6),
BackgroundTransparency = 1,
BorderSizePixel = 0,
LayoutOrder = nextOrder(),
CanvasSize = UDim2.new(),
AutomaticCanvasSize = Enum.AutomaticSize.Y,
ScrollBarThickness = 3,
ScrollBarImageColor3 = ACCENT,
})
make("UIListLayout", list, {SortOrder = Enum.SortOrder.LayoutOrder})
local function updateCount()
local count = 0
for _ in pairs(selected) do count += 1 end
heading.Text = string.upper(title) .. (count > 0 and (" · " .. count) or "")
end
for _, name in names do
local setTick
setTick = check(list, name, function()
selected[name] = not selected[name] or nil
setTick(selected[name] == true)
updateCount()
saveSettings(false)
end)
setTick(selected[name] == true)
end
updateCount()
end
-- ═══════════════════════════════════════════════════════════════════════
-- TITLE BAR
-- ═══════════════════════════════════════════════════════════════════════
local bar = make("Frame", win, {
Size = UDim2.new(1, 0, 0, 28),
BackgroundTransparency = 1,
LayoutOrder = nextOrder(),
})
local logo = make("TextLabel", bar, {
Size = UDim2.fromOffset(26, 26),
Position = UDim2.new(0, 0, 0.5, -13),
BackgroundColor3 = BG,
Text = "H",
TextColor3 = Color3.new(1, 1, 1),
Font = FONT_BOLD,
TextSize = 15,
})
corner(logo, 7)
animatedRGB(logo, 5)
rgbBorder(logo, 1.5)
local titleName = text(bar, {
Size = UDim2.new(0, 270, 0, 17),
Position = UDim2.fromOffset(36, 0),
Text = "MARKET SNIPER HOC NOC",
Font = FONT_BOLD,
TextSize = 14,
TextColor3 = TEXT,
})
animatedRGB(titleName, 5)
text(bar, {
Size = UDim2.new(0, 360, 0, 12),
Position = UDim2.fromOffset(36, 16),
Text = "CHOP A TREE AND GROW AN EGG • HOC NOC RGB HUB",
TextColor3 = DIM,
TextSize = 9,
})
local close = make("TextButton", bar, {
Size = UDim2.fromOffset(ROW, ROW),
Position = UDim2.new(1, -ROW, 0.5, -ROW / 2),
BackgroundColor3 = CARD_HI,
BackgroundTransparency = 1,
Text = "×",
TextColor3 = DIM,
Font = FONT,
TextSize = 18,
AutoButtonColor = false,
})
local minimize = make("TextButton", bar, {
Size = UDim2.fromOffset(ROW, ROW),
Position = UDim2.new(1, -2 * ROW - 4, 0.5, -ROW / 2),
BackgroundColor3 = CARD_HI,
BackgroundTransparency = 1,
Text = "–",
TextColor3 = DIM,
Font = FONT,
TextSize = 18,
AutoButtonColor = false,
})
for _, button in {close, minimize} do
corner(button, 6)
button.MouseEnter:Connect(function()
tween(button, {BackgroundTransparency = 0})
button.TextColor3 = TEXT
end)
button.MouseLeave:Connect(function()
tween(button, {BackgroundTransparency = 1})
button.TextColor3 = DIM
end)
end
-- Drag window using the title bar.
do
local dragFrom, dragStart
bar.InputBegan:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
dragFrom, dragStart = win.Position, input.Position
end
end)
UserInputService.InputChanged:Connect(function(input)
if dragFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
local delta = input.Position - dragStart
win.Position = UDim2.fromOffset(dragFrom.X.Offset + delta.X, dragFrom.Y.Offset + delta.Y)
end
end)
UserInputService.InputEnded:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
dragFrom = nil
end
end)
end
-- Keep window sized and positioned within the available viewport.
local uiScale = make("UIScale", win, {})
local placed = false
local function fit(viewport)
local camera = workspace.CurrentCamera
if not camera then return end
if not viewport then
local topLeftInset, bottomRightInset = GuiService:GetGuiInset()
viewport = camera.ViewportSize - topLeftInset - bottomRightInset
end
local absolute = win.AbsoluteSize
local width = absolute.X / math.max(uiScale.Scale, 0.01)
local height = absolute.Y / math.max(uiScale.Scale, 0.01)
if width <= 0 or height <= 0 then return end
local scale = math.min(1, (viewport.X - 16) / width, (viewport.Y - 16) / height)
scale = math.max(0.45, scale)
if math.abs(uiScale.Scale - scale) > 0.01 then
uiScale.Scale = scale
end
local scaledWidth, scaledHeight = width * scale, height * scale
local x = placed and win.Position.X.Offset or (viewport.X - scaledWidth) / 2
local y = placed and win.Position.Y.Offset or 8
win.Position = UDim2.fromOffset(
math.clamp(x, 0, math.max(0, viewport.X - scaledWidth)),
math.clamp(y, 0, math.max(0, viewport.Y - scaledHeight))
)
placed = true
end
local cameraConnection
local function connectCamera()
if cameraConnection then cameraConnection:Disconnect() end
local camera = workspace.CurrentCamera
if camera then
cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
if win.Visible then fit() end
end)
end
end
connectCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(connectCamera)
UserInputService.InputEnded:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
if win.Visible then task.defer(fit) end
end
end)
-- Compact HOC icon; minimized UI remains clickable and draggable.
local miniIcon = make("TextButton", gui, {
Size = UDim2.fromOffset(56, 56),
Position = UDim2.fromOffset(40, 120),
BackgroundColor3 = BG,
BackgroundTransparency = 0.18, -- matching compact glass icon
Text = "",
Visible = false,
AutoButtonColor = false,
ZIndex = 1000,
})
corner(miniIcon, 16)
rgbBorder(miniIcon, 2)
local miniText = make("TextLabel", miniIcon, {
Size = UDim2.fromScale(1, 1),
BackgroundTransparency = 1,
Text = "HOC",
TextColor3 = TEXT,
Font = FONT_BOLD,
TextSize = 13,
ZIndex = 1001,
})
animatedRGB(miniText, 5)
-- ═══════════════════════════════════════════════════════════════════════
-- STATUS
-- ═══════════════════════════════════════════════════════════════════════
local pill = make("Frame", win, {
Size = UDim2.new(1, 0, 0, 26),
BackgroundColor3 = CARD,
LayoutOrder = nextOrder(),
})
corner(pill, 13)
make("UIStroke", pill, {Color = LINE, Thickness = 1})
local statusDot = make("Frame", pill, {
Size = UDim2.fromOffset(8, 8),
Position = UDim2.new(0, 12, 0.5, -4),
BackgroundColor3 = DIM,
})
corner(statusDot, 4)
local status = text(pill, {
Size = UDim2.new(1, -32, 1, 0),
Position = UDim2.fromOffset(28, 0),
Text = "Off",
TextColor3 = TEXT,
TextSize = 12,
})
status:GetPropertyChangedSignal("Text"):Connect(function()
local current = status.Text
statusDot.BackgroundColor3 = current:find("^Watching") and GOOD
or (current:find("busy") or current:find("Not enough") or current:find("Nothing")) and WARN
or DIM
end)
-- ═══════════════════════════════════════════════════════════════════════
-- MAIN CONTROLS AND CATEGORY TABS
-- ═══════════════════════════════════════════════════════════════════════
local body = hlist(win, 8)
local left = card(body, 0.25, -6)
header(left, "Main")
toggle(left, "Auto buy", settings.on, function(on)
settings.on = on
saveSettings(false)
end)
toggle(left, "Auto sell bought", settings.autoSell, function(on)
settings.autoSell = on
saveSettings(false)
end)
local tickPct, tickAdd, pctRow, addRow
local function showMode()
tickPct(settings.markupMode == "pct")
tickAdd(settings.markupMode == "add")
end
tickPct, pctRow = check(left, "Markup %", function()
settings.markupMode = "pct"
showMode()
saveSettings(false)
end)
field(pctRow, tostring(settings.markupPct), function(number)
if number then settings.markupPct = number end
saveSettings(false)
return tostring(settings.markupPct)
end, 46)
tickAdd, addRow = check(left, "Markup +", function()
settings.markupMode = "add"
showMode()
saveSettings(false)
end)
field(addRow, amount(settings.markupAdd), function(number)
if number then settings.markupAdd = number end
saveSettings(false)
return amount(settings.markupAdd)
end, 46)
showMode()
toggle(left, "Auto relist", settings.autoRelist, function(on)
settings.autoRelist = on
saveSettings(false)
end)
input(left, "Every, min", tostring(settings.relistEvery), function(number)
if number then settings.relistEvery = math.max(1, number) end
saveSettings(false)
return tostring(settings.relistEvery)
end)
label(left, (" Game takes %g%% + %g%%"):format(
(tonumber(MarketCfg.ListFee) or 0) * 100,
(tonumber(MarketCfg.Tax) or 0) * 100
))
local right = vlist(body, 0.75)
right.Size = UDim2.new(0.75, -2, 0, 0)
local tabRow = make("Frame", right, {
Size = UDim2.new(1, 0, 0, ROW + 10),
BackgroundColor3 = CARD,
LayoutOrder = nextOrder(),
})
corner(tabRow, 9)
rgbBorder(tabRow, 1.5)
make("UIPadding", tabRow, {
PaddingTop = UDim.new(0, 4),
PaddingBottom = UDim.new(0, 4),
PaddingLeft = UDim.new(0, 4),
PaddingRight = UDim.new(0, 4),
})
make("UIListLayout", tabRow, {
FillDirection = Enum.FillDirection.Horizontal,
Padding = UDim.new(0, 4),
SortOrder = Enum.SortOrder.LayoutOrder,
})
local tabs, panels = {}, {}
local TAB_NAME = {Pet = "Pets", Egg = "Eggs", Fruit = "Fruits"}
local CAT_TITLE = {Pet = "Rarity", Egg = "Eggs", Fruit = "Fruits"}
local shown
local function showKind(kind)
shown = kind
uiPrefs.selectedTab = kind
for key, button in pairs(tabs) do
tween(button, {BackgroundTransparency = key == kind and 0 or 1})
button.TextColor3 = key == kind and Color3.new(1, 1, 1) or DIM
panels[key].Visible = key == kind
end
saveSettings(false)
end
local function retitle(kind)
local kindConfig = settings.kinds[kind]
tabs[kind].Text = TAB_NAME[kind] .. (kindConfig.on and " •" or "")
end
for index, kind in KINDS do
local kindConfig = settings.kinds[kind]
local tab = make("TextButton", tabRow, {
Size = UDim2.new(1 / 3, -3, 1, 0),
BackgroundColor3 = ACCENT,
BackgroundTransparency = 1,
Font = FONT_MED,
TextSize = 13,
LayoutOrder = index,
Text = "",
AutoButtonColor = false,
})
corner(tab, 6)
tab.MouseEnter:Connect(function()
if shown ~= kind then tab.TextColor3 = TEXT end
end)
tab.MouseLeave:Connect(function()
if shown ~= kind then tab.TextColor3 = DIM end
end)
tab.MouseButton1Click:Connect(function()
showKind(kind)
end)
tabs[kind] = tab
local panel = hlist(right, 8)
panels[kind] = panel
local options = card(panel, 1 / 3, -6)
header(options, "Filters")
toggle(options, "Buy " .. TAB_NAME[kind]:lower(), kindConfig.on, function(on)
kindConfig.on = on
retitle(kind)
saveSettings(false)
end)
toggle(options, "Only mutated", kindConfig.mutatedOnly, function(on)
kindConfig.mutatedOnly = on
saveSettings(false)
end)
input(options, "Max price", amount(kindConfig.maxPrice), function(number)
if number then kindConfig.maxPrice = number end
saveSettings(false)
return amount(kindConfig.maxPrice)
end)
if kind == "Pet" then
suffixInput(options, "Min $/s", function(value)
kindConfig.minIncome = value
saveSettings(false)
end, kindConfig.minIncome)
end
checkList(panel, CAT_TITLE[kind], CATS[kind], kindConfig.cats)
checkList(panel, "Mutations", MUTATIONS, kindConfig.muts)
retitle(kind)
end
local initialTab = uiPrefs.selectedTab
if initialTab ~= "Pet" and initialTab ~= "Egg" and initialTab ~= "Fruit" then
initialTab = "Pet"
end
showKind(initialTab)
-- ═══════════════════════════════════════════════════════════════════════
-- HISTORY
-- ═══════════════════════════════════════════════════════════════════════
local histCard = card(win, 1)
header(histCard, "History")
local histBox = make("ScrollingFrame", histCard, {
Size = UDim2.new(1, 0, 0, 84),
BackgroundTransparency = 1,
BorderSizePixel = 0,
LayoutOrder = nextOrder(),
CanvasSize = UDim2.new(),
AutomaticCanvasSize = Enum.AutomaticSize.Y,
ScrollBarThickness = 3,
ScrollBarImageColor3 = ACCENT,
ScrollingDirection = Enum.ScrollingDirection.Y,
})
make("UIListLayout", histBox, {SortOrder = Enum.SortOrder.LayoutOrder})
local histEmpty = text(histBox, {
Size = UDim2.new(1, 0, 0, 16),
Text = "Nothing yet",
TextColor3 = DIM,
TextSize = 11,
})
local histN = 0
local HIST_MAX = 50
local WORD_COLOR = {
Bought = "#5fd68a",
Listed = "#8b70ff",
Relisted = "#8b70ff",
Missed = "#7a7a8c",
Failed = "#e06c6c",
}
local function history(word, name, price, note)
histEmpty.Visible = false
histN += 1
text(histBox, {
Size = UDim2.new(1, -6, 0, 16),
LayoutOrder = -histN,
TextSize = 11,
RichText = true,
TextColor3 = TEXT,
Text = ('<font color="#73737d">%s</font> <font color="%s">%s</font> %s <font color="#73737d">%s%s</font>'):format(
os.date("%H:%M"),
WORD_COLOR[word] or "#ebebf0",
word,
tostring(name),
price and amount(price) or "",
note and (" " .. tostring(note)) or ""
),
})
local rows = {}
for _, child in histBox:GetChildren() do
if child:IsA("TextLabel") and child ~= histEmpty then
table.insert(rows, child)
end
end
table.sort(rows, function(a, b)
return a.LayoutOrder > b.LayoutOrder
end)
for index = 1, #rows - HIST_MAX do
rows[index]:Destroy()
end
end
local WHY = {
Gone = "taken",
PriceUp = "price up",
Later = "busy",
Poor = "no " .. CURRENCY,
Refunded = "refunded",
Bad = "gone",
Full = "10 listings max",
Pending = "busy",
}
local function why(result)
return result and (WHY[result.code] or tostring(result.code)) or "no answer"
end
local function itemName(name, mutation)
local count = (mutation and mutation ~= "Normal") and #string.split(mutation, "+") or 0
return tostring(name) .. (count > 0 and (" +" .. count) or "")
end
-- ═══════════════════════════════════════════════════════════════════════
-- MINIMIZE / RESTORE / KEYBOARD HOTKEY
-- ═══════════════════════════════════════════════════════════════════════
local minimized = false
local function setMinimized(state)
minimized = state
if minimized then
miniIcon.Position = UDim2.fromOffset(win.Position.X.Offset, win.Position.Y.Offset)
win.Visible = false
miniIcon.Visible = true
else
miniIcon.Visible = false
win.Visible = true
task.defer(fit)
end
end
minimize.MouseButton1Click:Connect(function()
setMinimized(true)
end)
-- Drag the minimized icon without triggering its restore click after a drag.
do
local dragInput, dragStart, startPosition, moved
miniIcon.InputBegan:Connect(function(input)
if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
dragInput = input
dragStart = input.Position
startPosition = miniIcon.Position
moved = false
end
end)
UserInputService.InputChanged:Connect(function(input)
if dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput) then
local delta = input.Position - dragStart
if math.abs(delta.X) + math.abs(delta.Y) > 5 then moved = true end
if moved then
miniIcon.Position = UDim2.fromOffset(
startPosition.X.Offset + delta.X,
startPosition.Y.Offset + delta.Y
)
end
end
end)
miniIcon.MouseButton1Click:Connect(function()
if moved then return end
setMinimized(false)
saveSettings(false)
end)
UserInputService.InputEnded:Connect(function(input)
if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then
dragInput = nil
end
end)
end
-- RightControl toggles the large window and the compact HOC icon.
UserInputService.InputBegan:Connect(function(input, gameProcessed)
if gameProcessed or not gui.Parent then return end
if UserInputService:GetFocusedTextBox() then return end
if input.KeyCode == Enum.KeyCode.RightControl then
setMinimized(not minimized)
end
end)
-- Close UI. The current Auto Buy preference is deliberately preserved in the
-- profile; destroying this GUI ends all loops through their gui.Parent checks.
close.MouseButton1Click:Connect(function()
saveSettings(true)
gui:Destroy()
end)
gui.Destroying:Connect(function()
saveSettings(true)
end)
-- ═══════════════════════════════════════════════════════════════════════
-- SELLING
-- ═══════════════════════════════════════════════════════════════════════
local function sellPrice(paid)
local price = settings.markupMode == "pct"
and math.floor(paid * (1 + settings.markupPct / 100))
or math.floor(paid + settings.markupAdd)
local maximum = MarketCfg.MaxPrice
maximum = type(maximum) == "table" and tonumber(maximum[CURRENCY]) or tonumber(maximum) or math.huge
return math.clamp(price, tonumber(MarketCfg.MinPrice) or 1, maximum)
end
local function handleOf(kind, tool)
if not tool:IsA("Tool") then return nil end
if kind == "Pet" then return tool:GetAttribute("PetId") end
if kind == "Egg" then return tool:GetAttribute("EggId") end
if tool:GetAttribute("Fruit")
and tool:GetAttribute("Secured") == true
and tool:GetAttribute("GiantEggId") == nil then
return tool
end
return nil
end
local function itemTools(kind)
local found = {}
local roots = {LocalPlayer:FindFirstChildOfClass("Backpack"), LocalPlayer.Character}
for _, root in roots do
if root then
for _, tool in root:GetChildren() do
local handle = handleOf(kind, tool)
if handle then found[handle] = tool end
end
end
end
return found
end
local function sameItem(kind, tool, item, strict)
local mutation, giant, matches
if kind == "Pet" then
matches = tool:GetAttribute("PetSpecies") == item.Name and tool:GetAttribute("PetTier") == item.Tier
mutation, giant = tool:GetAttribute("PetMutation"), tool:GetAttribute("PetGiant")
elseif kind == "Egg" then
matches = true
mutation, giant = tool:GetAttribute("EggMutation"), tool:GetAttribute("EggGiant")
else
matches = tool:GetAttribute("Fruit") == item.Name
mutation, giant = tool:GetAttribute("Mutation"), tool:GetAttribute("Giant")
end
if matches and strict then
matches = (mutation or "Normal") == (item.Mutation or "Normal")
and (tonumber(giant) or 0) == (tonumber(item.Giant) or 0)
end
return matches
end
local pending, claimed = {}, {}
local WAIT_LIMIT = 15 * 60
local function sellPending()
if #pending == 0 then return end
local mine = ask("mine", true)
for _, item in mine and mine.inbox or {} do
ask("collect", item.Index)
end
local tools = {}
for index = #pending, 1, -1 do
local pendingItem = pending[index]
tools[pendingItem.kind] = tools[pendingItem.kind] or itemTools(pendingItem.kind)
local handle
for candidate, tool in pairs(tools[pendingItem.kind]) do
if not pendingItem.before[candidate] and not claimed[candidate] and sameItem(pendingItem.kind, tool, pendingItem.e) then
handle = candidate
end
end
if handle then
local price = sellPrice(pendingItem.e.Price)
local result = ask("sell", handle, pendingItem.kind, CURRENCY, price)
if result and result.ok then
claimed[handle] = true
table.remove(pending, index)
history("Listed", itemName(pendingItem.e.Name, pendingItem.e.Mutation), price)
elseif not (result and (result.code == "Later" or result.code == "Pending")) then
table.remove(pending, index)
history("Failed", itemName(pendingItem.e.Name, pendingItem.e.Mutation), price, "sell: " .. why(result))
end
task.wait(1)
elseif os.clock() - pendingItem.at > WAIT_LIMIT then
table.remove(pending, index)
history("Failed", itemName(pendingItem.e.Name, pendingItem.e.Mutation), nil, "never arrived")
end
end
end
task.spawn(function()
while gui.Parent do
if settings.autoSell then sellPending() end
task.wait(3)
end
end)
-- ═══════════════════════════════════════════════════════════════════════
-- RELISTING
-- ═══════════════════════════════════════════════════════════════════════
local function relist(listing)
local kind = listing.Item.Kind
local name = itemName(listing.Item.Name, listing.Item.Mutation)
local before = itemTools(kind)
local cancelResult = ask("cancel", listing.Id)
if not (cancelResult and cancelResult.code == "Returned") then
if not (cancelResult and cancelResult.code == "Sold") then
history("Failed", name, listing.Price, "relist: " .. why(cancelResult))
end
return
end
local handle
for _ = 1, 60 do
for candidate, tool in pairs(itemTools(kind)) do
if not before[candidate] and sameItem(kind, tool, listing.Item, true) then
handle = candidate
end
end
if handle then break end
task.wait(2)
end
if not handle then
history("Failed", name, listing.Price, "relist: did not come back")
return
end
claimed[handle] = true
local result
for _ = 1, 6 do
result = ask("sell", handle, kind, listing.Currency or CURRENCY, listing.Price)
if not (result and (result.code == "Later" or result.code == "Pending")) then break end
task.wait(1.5)
end
history(
result and result.ok and "Relisted" or "Failed",
name,
listing.Price,
not (result and result.ok) and ("relist: " .. why(result)) or nil
)
end
task.spawn(function()
local last = os.clock()
while gui.Parent do
if settings.autoRelist and os.clock() - last >= settings.relistEvery * 60 then
last = os.clock()
local mine = ask("mine", true)
for _, listing in mine and mine.listings or {} do
if not (settings.autoRelist and gui.Parent) then break end
if listing.Step == "Open" and listing.Item and CATS[listing.Item.Kind] then
relist(listing)
task.wait(1.5)
end
end
elseif not settings.autoRelist then
last = os.clock() - settings.relistEvery * 60
end
task.wait(2)
end
end)
-- ═══════════════════════════════════════════════════════════════════════
-- BUYING FILTERS AND LOOP
-- ═══════════════════════════════════════════════════════════════════════
local tried = {}
local function wanted(entry, kind)
local kindConfig = settings.kinds[kind]
if entry.Mine or type(entry.Id) ~= "string" or tried[entry.Id] then return false end
if (tonumber(entry.Price) or math.huge) > kindConfig.maxPrice then return false end
if kindConfig.mutatedOnly and (entry.Mutation == nil or entry.Mutation == "Normal") then return false end
if next(kindConfig.muts) then
local hasMutation = false
for _, mutation in string.split(entry.Mutation or "", "+") do
if kindConfig.muts[mutation] then
hasMutation = true
break
end
end
if not hasMutation then return false end
end
return kind ~= "Pet" or income(entry) >= kindConfig.minIncome
end
task.spawn(function()
while gui.Parent do
if not settings.on then
status.Text = "Off"
task.wait(0.5)
continue
end
local watching = false
for _, kind in KINDS do
local kindConfig = settings.kinds[kind]
for _, category in CATS[kind] do
if not (settings.on and gui.Parent) then break end
if kindConfig.on and kindConfig.cats[category] then
watching = true
local listing = ask("list", kind, CURRENCY, category, 1)
if listing and listing.code == "Later" then
status.Text = "Market is busy, waiting..."
task.wait(1.2)
elseif listing and listing.ok and type(listing.entries) == "table" then
local fitCount = 0
for _, entry in listing.entries do
if wanted(entry, kind) then fitCount += 1 end
end
status.Text = ("Watching • %s %s • %s: %d fit your filters"):format(
amount(balance()), CURRENCY, category, fitCount
)
for _, entry in listing.entries do
if wanted(entry, kind) then
if balance() < entry.Price then
status.Text = "Not enough " .. CURRENCY .. " for " .. tostring(entry.Name)
break
end
tried[entry.Id] = true
local before = itemTools(kind)
local result = ask("buy", entry.Id, CURRENCY, entry.Price)
if result and (result.code == "Later" or result.code == "Pending") then
tried[entry.Id] = nil
task.wait(1.2)
break
end
local got = result and result.ok and result.code ~= "Refunded"
history(
got and "Bought" or "Missed",
itemName(entry.Name, entry.Mutation),
entry.Price,
not got and why(result)
or (kind == "Pet" and (money(income(entry)) .. "/s") or kind)
)
if got then
table.insert(pending, {
e = entry,
kind = kind,
before = before,
at = os.clock(),
})
end
end
end
end
task.wait(0.6)
end
end
end
if not watching then
status.Text = "Nothing to buy: tick a kind and something in its list"
task.wait(0.5)
end
end
end)
-- ═══════════════════════════════════════════════════════════════════════
-- AUTO SAVE + FIRST LAYOUT + SELF CHECKS
-- ═══════════════════════════════════════════════════════════════════════
task.defer(fit)
win:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
if win.Visible then fit() end
end)
task.spawn(function()
while gui.Parent do
saveSettings(false)
task.wait(2)
end
end)
-- Save immediately after minimizing too.
minimize.MouseButton1Click:Connect(function()
saveSettings(false)
end)
assert(
parseNumber("2.5k") == 2500
and parseNumber("1T") == 1e12
and parseNumber("1Qi") == 1e18
and math.abs(parseNumber("2Tg") / 2e93 - 1) < 1e-9
and parseNumber("abc") == nil,
"parseNumber broken"
)
do
local oldMode, oldPct, oldAdd = settings.markupMode, settings.markupPct, settings.markupAdd
settings.markupPct, settings.markupAdd = 20, 5
settings.markupMode = "pct"
assert(sellPrice(100) == 120, "sellPrice % broken")
settings.markupMode = "add"
assert(sellPrice(100) == 105, "sellPrice + broken")
settings.markupMode, settings.markupPct, settings.markupAdd = oldMode, oldPct, oldAdd
end
print("[HOC NOC] MARKET SNIPER loaded successfully.")
print("[HOC NOC] Hotkey: RightControl | Minimize: HOC icon | Profile: " .. tostring(storageFile or "unavailable"))
