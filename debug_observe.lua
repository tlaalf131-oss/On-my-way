----------------------------------------------------------------
-- Services
----------------------------------------------------------------
local Camera = workspace.CurrentCamera
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- State / Safety Controls
----------------------------------------------------------------
local Enabled = true
local Holding = false
local AwaitingAimKey = false

local Connections = {}
local function bind(signal, callback)
	local c = signal:Connect(callback)
	table.insert(Connections, c)
	return c
end

local function cleanup()
	Enabled = false
	Holding = false
	for _, c in ipairs(Connections) do
		if c.Connected then
			c:Disconnect()
		end
	end
	table.clear(Connections)
end

----------------------------------------------------------------
-- Settings
----------------------------------------------------------------
local MIN_FOV = 50
local MAX_FOV = 300

local Settings = {
	-- Spectate lock
	SpectateEnabled = true,
	SpectatePart = "HumanoidRootPart", -- "Head" or "HumanoidRootPart"
	SmoothTime = 0.08, -- camera tween time (0 = instant)
	AimlockKey = Enum.KeyCode.LeftAlt,

	-- FOV
	FOVRadius = 120,

	-- ESP overlay (debug)
	ESPEnabled = true,
	ESPPartMode = "Full", -- "Full" | "Head"
	ShowNickname = true,
	ShowHP = true,
	ShowDistance = true,
	MaxDistance = 2000,
	TeamCheck = false,
	WallCheck = false,
}

----------------------------------------------------------------
-- UI Root
----------------------------------------------------------------
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "DebugObserveUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

----------------------------------------------------------------
-- Status Label
----------------------------------------------------------------
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.fromScale(0.15, 0.05)
StatusLabel.Position = UDim2.fromScale(0.02, 0.9)
StatusLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
StatusLabel.BackgroundTransparency = 0.3
StatusLabel.Text = "LOCK: OFF"
StatusLabel.TextScaled = true
StatusLabel.Font = Enum.Font.GothamBold
StatusLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
StatusLabel.Parent = ScreenGui
Instance.new("UICorner", StatusLabel).CornerRadius = UDim.new(0, 8)

----------------------------------------------------------------
-- Help
----------------------------------------------------------------
local HelpButton = Instance.new("TextButton")
HelpButton.Size = UDim2.fromScale(0.03, 0.05)
HelpButton.Position = UDim2.fromScale(0.18, 0.9)
HelpButton.Text = "?"
HelpButton.TextScaled = true
HelpButton.Font = Enum.Font.GothamBold
HelpButton.Parent = ScreenGui
Instance.new("UICorner", HelpButton)

local HelpFrame = Instance.new("Frame")
HelpFrame.Size = UDim2.fromScale(0.32, 0.07)
HelpFrame.Position = UDim2.fromScale(0.02, 0.82)
HelpFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
HelpFrame.Visible = false
HelpFrame.Parent = ScreenGui
Instance.new("UICorner", HelpFrame)

local HelpText = Instance.new("TextLabel")
HelpText.Size = UDim2.fromScale(1, 1)
HelpText.BackgroundTransparency = 1
HelpText.Text = "Hold your aimlock hotkey to Observe Lock. Use toggles to hide ESP/name/HP/distance and enable team/wall checks. Type a nickname to lock to that player, or add comma-separated names to the blacklist. Toggle aim part between Head/Root."
HelpText.TextScaled = true
HelpText.Font = Enum.Font.Gotham
HelpText.TextColor3 = Color3.fromRGB(230, 230, 230)
HelpText.Parent = HelpFrame

HelpButton.MouseButton1Click:Connect(function()
	HelpFrame.Visible = not HelpFrame.Visible
end)

----------------------------------------------------------------
-- Convenience Toggles
----------------------------------------------------------------
local function styleToggleButton(button)
	button.TextScaled = true
	button.Font = Enum.Font.GothamBold
	button.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
	button.TextColor3 = Color3.fromRGB(230, 230, 230)
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
end

local function setToggleState(button, isOn, label)
	if isOn then
		button.Text = ("%s: ON"):format(label)
		button.BackgroundColor3 = Color3.fromRGB(50, 120, 80)
	else
		button.Text = ("%s: OFF"):format(label)
		button.BackgroundColor3 = Color3.fromRGB(120, 50, 50)
	end
end

local EspToggleButton = Instance.new("TextButton")
EspToggleButton.Size = UDim2.fromScale(0.12, 0.05)
EspToggleButton.Position = UDim2.fromScale(0.02, 0.68)
EspToggleButton.Parent = ScreenGui
styleToggleButton(EspToggleButton)
setToggleState(EspToggleButton, Settings.ESPEnabled, "ESP")

EspToggleButton.MouseButton1Click:Connect(function()
	Settings.ESPEnabled = not Settings.ESPEnabled
	setToggleState(EspToggleButton, Settings.ESPEnabled, "ESP")
end)

local NameToggleButton = Instance.new("TextButton")
NameToggleButton.Size = UDim2.fromScale(0.12, 0.05)
NameToggleButton.Position = UDim2.fromScale(0.15, 0.68)
NameToggleButton.Parent = ScreenGui
styleToggleButton(NameToggleButton)
setToggleState(NameToggleButton, Settings.ShowNickname, "Names")

NameToggleButton.MouseButton1Click:Connect(function()
	Settings.ShowNickname = not Settings.ShowNickname
	setToggleState(NameToggleButton, Settings.ShowNickname, "Names")
end)

local HpToggleButton = Instance.new("TextButton")
HpToggleButton.Size = UDim2.fromScale(0.12, 0.05)
HpToggleButton.Position = UDim2.fromScale(0.28, 0.68)
HpToggleButton.Parent = ScreenGui
styleToggleButton(HpToggleButton)
setToggleState(HpToggleButton, Settings.ShowHP, "HP")

HpToggleButton.MouseButton1Click:Connect(function()
	Settings.ShowHP = not Settings.ShowHP
	setToggleState(HpToggleButton, Settings.ShowHP, "HP")
end)

local DistanceToggleButton = Instance.new("TextButton")
DistanceToggleButton.Size = UDim2.fromScale(0.12, 0.05)
DistanceToggleButton.Position = UDim2.fromScale(0.41, 0.68)
DistanceToggleButton.Parent = ScreenGui
styleToggleButton(DistanceToggleButton)
setToggleState(DistanceToggleButton, Settings.ShowDistance, "Dist")

DistanceToggleButton.MouseButton1Click:Connect(function()
	Settings.ShowDistance = not Settings.ShowDistance
	setToggleState(DistanceToggleButton, Settings.ShowDistance, "Dist")
end)

local TeamToggleButton = Instance.new("TextButton")
TeamToggleButton.Size = UDim2.fromScale(0.12, 0.05)
TeamToggleButton.Position = UDim2.fromScale(0.02, 0.61)
TeamToggleButton.Parent = ScreenGui
styleToggleButton(TeamToggleButton)
setToggleState(TeamToggleButton, Settings.TeamCheck, "Team")

TeamToggleButton.MouseButton1Click:Connect(function()
	Settings.TeamCheck = not Settings.TeamCheck
	setToggleState(TeamToggleButton, Settings.TeamCheck, "Team")
end)

local WallToggleButton = Instance.new("TextButton")
WallToggleButton.Size = UDim2.fromScale(0.12, 0.05)
WallToggleButton.Position = UDim2.fromScale(0.15, 0.61)
WallToggleButton.Parent = ScreenGui
styleToggleButton(WallToggleButton)
setToggleState(WallToggleButton, Settings.WallCheck, "Wall")

WallToggleButton.MouseButton1Click:Connect(function()
	Settings.WallCheck = not Settings.WallCheck
	setToggleState(WallToggleButton, Settings.WallCheck, "Wall")
end)

local AimPartToggleButton = Instance.new("TextButton")
AimPartToggleButton.Size = UDim2.fromScale(0.12, 0.05)
AimPartToggleButton.Position = UDim2.fromScale(0.28, 0.61)
AimPartToggleButton.Parent = ScreenGui
styleToggleButton(AimPartToggleButton)
AimPartToggleButton.Text = Settings.SpectatePart == "Head" and "Aim: Head" or "Aim: Root"

AimPartToggleButton.MouseButton1Click:Connect(function()
	Settings.SpectatePart = Settings.SpectatePart == "Head" and "HumanoidRootPart" or "Head"
	AimPartToggleButton.Text = Settings.SpectatePart == "Head" and "Aim: Head" or "Aim: Root"
end)

local AimKeyButton = Instance.new("TextButton")
AimKeyButton.Size = UDim2.fromScale(0.12, 0.05)
AimKeyButton.Position = UDim2.fromScale(0.41, 0.61)
AimKeyButton.Parent = ScreenGui
styleToggleButton(AimKeyButton)
AimKeyButton.Text = ("Key: %s"):format(Settings.AimlockKey.Name)

AimKeyButton.MouseButton1Click:Connect(function()
	AwaitingAimKey = true
	AimKeyButton.Text = "Press key..."
end)

local NicknameInput = Instance.new("TextBox")
NicknameInput.Size = UDim2.fromScale(0.25, 0.05)
NicknameInput.Position = UDim2.fromScale(0.55, 0.68)
NicknameInput.PlaceholderText = "Aimlock nickname"
NicknameInput.Text = ""
NicknameInput.ClearTextOnFocus = false
NicknameInput.TextScaled = true
NicknameInput.Font = Enum.Font.Gotham
NicknameInput.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
NicknameInput.TextColor3 = Color3.fromRGB(230, 230, 230)
NicknameInput.Parent = ScreenGui
Instance.new("UICorner", NicknameInput).CornerRadius = UDim.new(0, 8)

local BlacklistInput = Instance.new("TextBox")
BlacklistInput.Size = UDim2.fromScale(0.25, 0.05)
BlacklistInput.Position = UDim2.fromScale(0.55, 0.61)
BlacklistInput.PlaceholderText = "Blacklist nicknames (comma-separated)"
BlacklistInput.Text = ""
BlacklistInput.ClearTextOnFocus = false
BlacklistInput.TextScaled = true
BlacklistInput.Font = Enum.Font.Gotham
BlacklistInput.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
BlacklistInput.TextColor3 = Color3.fromRGB(230, 230, 230)
BlacklistInput.Parent = ScreenGui
Instance.new("UICorner", BlacklistInput).CornerRadius = UDim.new(0, 8)

----------------------------------------------------------------
-- ESP Internals
----------------------------------------------------------------
local containers = {} -- [player] = {highlight=..., billboard=..., label=...}

local function getHumanoid(char)
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function getRoot(char)
	return char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
end

local function isEnemy(plr)
	if not Settings.TeamCheck then
		return true
	end
	if not LocalPlayer.Team or not plr.Team then
		return true
	end
	return LocalPlayer.Team ~= plr.Team
end

local function destroyAllESP()
	for plr, c in pairs(containers) do
		if c.highlight then
			c.highlight.Enabled = false
			c.highlight:Destroy()
		end
		if c.billboard then
			c.billboard.Enabled = false
			c.billboard:Destroy()
		end
		containers[plr] = nil
	end
end

local function ensureForPlayer(plr)
	if plr == LocalPlayer then
		return
	end
	if containers[plr] then
		return
	end

	local hl = Instance.new("Highlight")
	hl.Name = "DebugESP_Highlight"
	hl.Enabled = false
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = "DebugESP_Billboard"
	bb.Enabled = false
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(240, 70)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.Parent = workspace

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = bb

	containers[plr] = { highlight = hl, billboard = bb, label = label }
end

local function removeForPlayer(plr)
	local c = containers[plr]
	if not c then
		return
	end
	if c.highlight then
		c.highlight:Destroy()
	end
	if c.billboard then
		c.billboard:Destroy()
	end
	containers[plr] = nil
end

for _, plr in ipairs(Players:GetPlayers()) do
	ensureForPlayer(plr)
end
bind(Players.PlayerAdded, ensureForPlayer)
bind(Players.PlayerRemoving, removeForPlayer)

----------------------------------------------------------------
-- STOP Button
----------------------------------------------------------------
local StopButton = Instance.new("TextButton")
StopButton.Size = UDim2.fromScale(0.10, 0.05)
StopButton.Position = UDim2.fromScale(0.85, 0.9)
StopButton.Text = "STOP"
StopButton.TextScaled = true
StopButton.Font = Enum.Font.GothamBold
StopButton.BackgroundColor3 = Color3.fromRGB(170, 55, 55)
StopButton.TextColor3 = Color3.fromRGB(255, 255, 255)
StopButton.Parent = ScreenGui
Instance.new("UICorner", StopButton).CornerRadius = UDim.new(0, 8)

StopButton.MouseButton1Click:Connect(function()
	destroyAllESP() -- kills Highlight + BillboardGui
	cleanup() -- disconnects events / stops loops
	if ScreenGui then
		ScreenGui:Destroy()
	end
end)

----------------------------------------------------------------
-- FOV Circle
----------------------------------------------------------------
local FOVCircle = Instance.new("Frame")
FOVCircle.BackgroundTransparency = 1
FOVCircle.BorderSizePixel = 0
FOVCircle.Size = UDim2.fromOffset(Settings.FOVRadius * 2, Settings.FOVRadius * 2)
FOVCircle.Parent = ScreenGui

local Stroke = Instance.new("UIStroke")
Stroke.Thickness = 2
Stroke.Transparency = 0.4
Stroke.Color = Color3.new(1, 1, 1)
Stroke.Parent = FOVCircle

Instance.new("UICorner", FOVCircle).CornerRadius = UDim.new(1, 0)

----------------------------------------------------------------
-- FOV Slider
----------------------------------------------------------------
local SliderFrame = Instance.new("Frame")
SliderFrame.Size = UDim2.fromScale(0.25, 0.05)
SliderFrame.Position = UDim2.fromScale(0.02, 0.75)
SliderFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
SliderFrame.Parent = ScreenGui
Instance.new("UICorner", SliderFrame)

local SliderBar = Instance.new("Frame")
SliderBar.Size = UDim2.fromScale(0.9, 0.3)
SliderBar.Position = UDim2.fromScale(0.05, 0.35)
SliderBar.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
SliderBar.Parent = SliderFrame
Instance.new("UICorner", SliderBar)

local SliderFill = Instance.new("Frame")
SliderFill.BackgroundColor3 = Color3.fromRGB(100, 200, 255)
SliderFill.Size = UDim2.fromScale((Settings.FOVRadius - MIN_FOV) / (MAX_FOV - MIN_FOV), 1)
SliderFill.Parent = SliderBar
Instance.new("UICorner", SliderFill)

local dragging = false
local function updateSlider(x)
	local rel = math.clamp((x - SliderBar.AbsolutePosition.X) / SliderBar.AbsoluteSize.X, 0, 1)
	SliderFill.Size = UDim2.fromScale(rel, 1)
	Settings.FOVRadius = math.floor(MIN_FOV + (MAX_FOV - MIN_FOV) * rel)
	FOVCircle.Size = UDim2.fromOffset(Settings.FOVRadius * 2, Settings.FOVRadius * 2)
end

SliderBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		updateSlider(input.Position.X)
	end
end)

bind(UserInputService.InputChanged, function(input)
	if not Enabled then
		return
	end
	if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
		updateSlider(input.Position.X)
	end
end)

bind(UserInputService.InputEnded, function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = false
	end
end)

----------------------------------------------------------------
-- Minimize UI
----------------------------------------------------------------
local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Size = UDim2.fromScale(0.06, 0.05)
MinimizeButton.Position = UDim2.fromScale(0.25, 0.9)
MinimizeButton.Text = "MIN"
MinimizeButton.TextScaled = true
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
MinimizeButton.TextColor3 = Color3.fromRGB(230, 230, 230)
MinimizeButton.Parent = ScreenGui
Instance.new("UICorner", MinimizeButton).CornerRadius = UDim.new(0, 8)

local Minimized = false
local function setUiMinimized(state)
	Minimized = state
	SliderFrame.Visible = not state
	FOVCircle.Visible = not state
	EspToggleButton.Visible = not state
	NameToggleButton.Visible = not state
	HpToggleButton.Visible = not state
	DistanceToggleButton.Visible = not state
	TeamToggleButton.Visible = not state
	WallToggleButton.Visible = not state
	AimPartToggleButton.Visible = not state
	AimKeyButton.Visible = not state
	NicknameInput.Visible = not state
	BlacklistInput.Visible = not state
	HelpFrame.Visible = not state and HelpFrame.Visible
	HelpButton.Visible = not state
	StopButton.Visible = not state
	StatusLabel.Visible = not state
end

MinimizeButton.MouseButton1Click:Connect(function()
	setUiMinimized(not Minimized)
	MinimizeButton.Text = Minimized and "OPEN" or "MIN"
end)

----------------------------------------------------------------
-- Target Selection (closest in FOV)
----------------------------------------------------------------
local function getPreferredTarget()
	local needle = NicknameInput.Text
	if not needle or needle == "" then
		return nil
	end
	needle = string.lower(needle)
	for _, v in ipairs(Players:GetPlayers()) do
		if v ~= LocalPlayer and (string.lower(v.DisplayName) == needle or string.lower(v.Name) == needle) then
			local hum = v.Character and v.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				return v
			end
		end
	end
	return nil
end

local function getBlacklistSet()
	local list = BlacklistInput.Text or ""
	local result = {}
	for entry in string.gmatch(list, "([^,]+)") do
		local trimmed = string.lower(string.gsub(entry, "^%s*(.-)%s*$", "%1"))
		if trimmed ~= "" then
			result[trimmed] = true
		end
	end
	return result
end

local function isBlacklisted(plr)
	local blacklist = getBlacklistSet()
	local displayName = plr.DisplayName and string.lower(plr.DisplayName) or ""
	local name = plr.Name and string.lower(plr.Name) or ""
	return blacklist[displayName] or blacklist[name]
end

local function isSameTeam(plr)
	if not Settings.TeamCheck then
		return false
	end
	if not LocalPlayer.Team or not plr.Team then
		return false
	end
	return LocalPlayer.Team == plr.Team
end

local function hasLineOfSight(plr)
	if not Settings.WallCheck then
		return true
	end
	if not plr.Character then
		return false
	end
	local root = getRoot(plr.Character)
	if not root then
		return false
	end
	local origin = Camera.CFrame.Position
	local direction = root.Position - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Blacklist
	params.FilterDescendantsInstances = { LocalPlayer.Character, plr.Character }
	local result = workspace:Raycast(origin, direction, params)
	return result == nil
end

local function GetClosestPlayer()
	local preferred = getPreferredTarget()
	if preferred and not isBlacklisted(preferred) and not isSameTeam(preferred) and hasLineOfSight(preferred) then
		return preferred
	end

	local best, bestDist = nil, Settings.FOVRadius
	local mouse = UserInputService:GetMouseLocation()

	for _, v in ipairs(Players:GetPlayers()) do
		if v ~= LocalPlayer and v.Character and v.Character:FindFirstChild("Humanoid") and v.Character:FindFirstChild("HumanoidRootPart") then
			if isBlacklisted(v) then
				continue
			end
			if isSameTeam(v) then
				continue
			end
			local hum = v.Character.Humanoid
			if hum.Health > 0 then
				if not hasLineOfSight(v) then
					continue
				end
				local pos, onScreen = Camera:WorldToScreenPoint(v.Character.HumanoidRootPart.Position)
				if onScreen then
					local d = (Vector2.new(mouse.X, mouse.Y) - Vector2.new(pos.X, pos.Y)).Magnitude
					if d < bestDist then
						bestDist = d
						best = v
					end
				end
			end
		end
	end
	return best
end

----------------------------------------------------------------
-- Observe Lock Input
----------------------------------------------------------------
bind(UserInputService.InputBegan, function(input, gp)
	if not Enabled or gp then
		return
	end

	if AwaitingAimKey and input.UserInputType == Enum.UserInputType.Keyboard then
		Settings.AimlockKey = input.KeyCode
		AimKeyButton.Text = ("Key: %s"):format(Settings.AimlockKey.Name)
		AwaitingAimKey = false
		return
	end

	if input.KeyCode == Settings.AimlockKey then
		Holding = true
		StatusLabel.Text = "LOCK: ON"
		StatusLabel.TextColor3 = Color3.fromRGB(80, 255, 80)
		Stroke.Transparency = 0.1
	end
end)

bind(UserInputService.InputEnded, function(input)
	if input.KeyCode == Settings.AimlockKey then
		Holding = false
		StatusLabel.Text = "LOCK: OFF"
		StatusLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
		Stroke.Transparency = 0.4
	end
end)

----------------------------------------------------------------
-- Main Loop
----------------------------------------------------------------
bind(RunService.RenderStepped, function()
	if not Enabled then
		return
	end

	-- Move FOV circle to mouse
	local mouse = UserInputService:GetMouseLocation()
	FOVCircle.Position = UDim2.fromOffset(mouse.X - Settings.FOVRadius, mouse.Y - Settings.FOVRadius)

	-- Update ESP
	for plr, c in pairs(containers) do
		local char = plr.Character
		local hum = getHumanoid(char)
		local root = getRoot(char)

		if not Settings.ESPEnabled or not char or not hum or hum.Health <= 0 or not root then
			c.highlight.Enabled = false
			c.billboard.Enabled = false
			continue
		end

		local enemy = isEnemy(plr)
		if not enemy then
			c.highlight.Enabled = false
			c.billboard.Enabled = false
			continue
		end

		local dist = (Camera.CFrame.Position - root.Position).Magnitude
		if Settings.MaxDistance and dist > Settings.MaxDistance then
			c.highlight.Enabled = false
			c.billboard.Enabled = false
			continue
		end

		if Settings.ESPPartMode == "Head" then
			local head = char:FindFirstChild("Head")
			c.highlight.Adornee = head
			c.billboard.Adornee = head or root
		else
			c.highlight.Adornee = char
			c.billboard.Adornee = root
		end

		c.highlight.FillColor = Color3.fromRGB(255, 80, 80)
		c.highlight.OutlineColor = Color3.fromRGB(255, 200, 200)

		local lines = {}
		if Settings.ShowNickname then
			table.insert(lines, plr.DisplayName)
		end
		if Settings.ShowHP then
			table.insert(lines, ("HP: %d"):format(math.floor(hum.Health + 0.5)))
		end
		if Settings.ShowDistance then
			table.insert(lines, ("%dm"):format(math.floor(dist + 0.5)))
		end

		c.label.Text = table.concat(lines, "\n")
		c.highlight.Enabled = true
		c.billboard.Enabled = true
	end

	-- Observe lock (spectate look-at)
	if Holding and Settings.SpectateEnabled then
		local target = GetClosestPlayer()
		if target and target.Character then
			local part = target.Character:FindFirstChild(Settings.SpectatePart) or target.Character:FindFirstChild("HumanoidRootPart")
			if part then
				local look = CFrame.new(Camera.CFrame.Position, part.Position)
				if Settings.SmoothTime and Settings.SmoothTime > 0 then
					TweenService:Create(Camera, TweenInfo.new(Settings.SmoothTime), { CFrame = look }):Play()
				else
					Camera.CFrame = look
				end
			end
		end
	end
end)
