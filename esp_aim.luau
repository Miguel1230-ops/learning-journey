--!nocheck
-- Universal ESP + Aim v2 with interface (Luau)
-- Roblox is Y-up, right-handed. Screen positions are in pixels.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local env = (getgenv and getgenv()) or _G
if env.UniversalEspAimV2 and env.UniversalEspAimV2.Unload then
	pcall(env.UniversalEspAimV2.Unload)
end

local cfg = {
	EspEnabled = true,
	AimEnabled = true,
	AimOnShoot = true,           -- only redirect when MouseButton1 is pressed
	ShowFov = true,
	IncludeBots = true,
	IgnoreFriends = true,
	ShowName = true,
	ShowHealth = true,
	ShowDistance = true,
	WallCheck = true,
	TeamCheck = false,           -- off by default: many games use team colors, not Player.Team
	HeadshotPercent = 70,        -- 0..100% chance to aim at Head instead of HumanoidRootPart
	FovRadius = 150,
	Smoothing = 0.25,            -- used when AimOnShoot is OFF
	MaxAimDistance = 1500,
	MaxEspDistance = 2000,
	EnemyColor = Color3.fromRGB(255, 60, 60),
	UnloadKey = Enum.KeyCode.End,
	MenuKey = Enum.KeyCode.LeftShift,
	AltMenuKey = Enum.KeyCode.RightShift,
}

local localPlayer = Players.LocalPlayer
while not localPlayer do
	Players.PlayerAdded:Wait()
	localPlayer = Players.LocalPlayer
end

local espEntries: { [Model]: { highlight: Highlight, billboard: BillboardGui, label: TextLabel, char: Model } } = {}
local trackedBots: { [Model]: boolean } = {}
local friendCache: { [number]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local lockedTarget: Model? = nil
local lockedPartName: string = "Head"
local status = { target = "none", reason = "idle" }

local function guiParent()
	local ok, hui = pcall(function() return gethui() end)
	if ok and hui then return hui end
	return CoreGui
end
local parentGui = guiParent()

-- Character & bot helpers ----------------------------------------------------
local function getRoot(char: Model): BasePart?
	return (char:FindFirstChild("HumanoidRootPart")
		or char.PrimaryPart
		or char:FindFirstChildWhichIsA("BasePart")) :: BasePart?
end

local function isAlive(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health > 0 end
	return true
end

local function getHealth(char: Model): number?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health end
	local attr = char:GetAttribute("Health")
	if typeof(attr) == "number" then return attr end
	return nil
end

local function isFiniteVec(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function isFriend(player: Player): boolean
	if not cfg.IgnoreFriends then return false end
	local uid = player.UserId
	if friendCache[uid] ~= nil then
		return friendCache[uid]
	end
	local ok, res = pcall(function()
		return localPlayer:IsFriendsWith(uid)
	end)
	local val = if ok and res == true then true else false
	friendCache[uid] = val
	return val
end

local function isEnemyPlayer(player: Player): boolean
	if player == localPlayer then return false end
	if isFriend(player) then return false end
	if cfg.TeamCheck and player.Team ~= nil and player.Team == localPlayer.Team then
		return false
	end
	return true
end

local function registerPotentialBot(inst: Instance)
	if inst:IsA("Humanoid") and inst.Parent and inst.Parent:IsA("Model") then
		trackedBots[inst.Parent] = true
	end
end

for _, desc in ipairs(Workspace:GetDescendants()) do
	registerPotentialBot(desc)
end
table.insert(connections, Workspace.DescendantAdded:Connect(registerPotentialBot))
table.insert(connections, Workspace.DescendantRemoving:Connect(function(inst)
	if inst:IsA("Model") then
		trackedBots[inst] = nil
		if lockedTarget == inst then lockedTarget = nil end
	elseif inst:IsA("Humanoid") and inst.Parent and inst.Parent:IsA("Model") then
		trackedBots[inst.Parent] = nil
		if lockedTarget == inst.Parent then lockedTarget = nil end
	end
end))

local function collectTargets(): { { char: Model, name: string, isBot: boolean, player: Player? } }
	local list = {}
	local playerChars: { [Model]: boolean } = {}
	if localPlayer.Character then
		playerChars[localPlayer.Character] = true
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if char then
			playerChars[char] = true
			if isEnemyPlayer(player) then
				table.insert(list, { char = char, name = player.DisplayName, isBot = false, player = player })
			end
		end
	end
	if cfg.IncludeBots then
		for model in pairs(trackedBots) do
			if not model.Parent then
				trackedBots[model] = nil
			elseif not playerChars[model] then
				table.insert(list, { char = model, name = model.Name, isBot = true, player = nil })
			end
		end
	end
	return list
end

-- ESP ------------------------------------------------------------------------
local function removeEsp(char: Model)
	local e = espEntries[char]
	if not e then return end
	pcall(function() e.highlight:Destroy() end)
	pcall(function() e.billboard:Destroy() end)
	espEntries[char] = nil
end

local function createEsp(char: Model, root: BasePart)
	local highlight = Instance.new("Highlight")
	highlight.Name = "UniversalEspHighlight"
	highlight.Adornee = char
	highlight.FillColor = cfg.EnemyColor
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = char

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "UniversalEspBillboard"
	billboard.Adornee = root
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(180, 40)
	billboard.StudsOffset = Vector3.new(0, 3.5, 0)
	billboard.Parent = parentGui

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.Parent = billboard

	return { highlight = highlight, billboard = billboard, label = label, char = char }
end

local function updateEsp(targets)
	local localChar = localPlayer.Character
	local localRoot = localChar and getRoot(localChar)
	local activeSet: { [Model]: boolean } = {}

	for _, t in ipairs(targets) do
		local char = t.char
		local root = getRoot(char)
		local distOk = true
		if localRoot and root then
			distOk = (root.Position - localRoot.Position).Magnitude <= cfg.MaxEspDistance
		end
		local show = cfg.EspEnabled and root ~= nil and isAlive(char) and distOk
		if show and root then
			activeSet[char] = true
			local entry = espEntries[char]
			if not entry then
				entry = createEsp(char, root)
				espEntries[char] = entry
			end
			local parts = {}
			if cfg.ShowName then
				table.insert(parts, if t.isBot then ("[BOT] " .. t.name) else t.name)
			end
			if cfg.ShowHealth then
				local hp = getHealth(char)
				if hp then table.insert(parts, math.floor(hp) .. " HP") end
			end
			if cfg.ShowDistance and localRoot then
				table.insert(parts, math.floor((root.Position - localRoot.Position).Magnitude) .. " studs")
			end
			entry.label.Text = table.concat(parts, " | ")
		end
	end

	for char in pairs(espEntries) do
		if not activeSet[char] or not char.Parent then
			removeEsp(char)
		end
	end
end

-- Aim ------------------------------------------------------------------------
local function hasLineOfSight(camera: Camera, part: BasePart, char: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local exclude: { Instance } = { char }
	if localPlayer.Character then table.insert(exclude, localPlayer.Character) end
	params.FilterDescendantsInstances = exclude
	local origin = camera.CFrame.Position
	return Workspace:Raycast(origin, part.Position - origin, params) == nil
end

local function pickAimPart(char: Model, partName: string): BasePart?
	local p = char:FindFirstChild(partName)
	if p and p:IsA("BasePart") then return p end
	return getRoot(char)
end

local function rollAimPartName(): string
	if math.random(1, 100) <= cfg.HeadshotPercent then
		return "Head"
	end
	return "HumanoidRootPart"
end

local function isValidLockedTarget(camera: Camera, char: Model, targets): boolean
	if not char.Parent or not isAlive(char) then return false end
	local found = false
	for _, t in ipairs(targets) do
		if t.char == char then found = true; break end
	end
	if not found then return false end
	local part = pickAimPart(char, lockedPartName)
	if not part or not isFiniteVec(part.Position) then return false end
	if (part.Position - camera.CFrame.Position).Magnitude > cfg.MaxAimDistance then return false end
	if cfg.WallCheck and not hasLineOfSight(camera, part, char) then return false end
	return true
end

local function getBestTarget(camera: Camera, targets): (Model?, BasePart?, string?)
	local vp = camera.ViewportSize
	local center = Vector2.new(vp.X / 2, vp.Y / 2)
	local bestChar: Model? = nil
	local bestPart: BasePart? = nil
	local bestDist = cfg.FovRadius
	local reason: string? = "no targets in FOV"

	for _, t in ipairs(targets) do
		local char = t.char
		if isAlive(char) then
			local part = pickAimPart(char, "Head")
			if part and isFiniteVec(part.Position) then
				local dist3 = (part.Position - camera.CFrame.Position).Magnitude
				if dist3 <= cfg.MaxAimDistance then
					local screen, onScreen = camera:WorldToViewportPoint(part.Position)
					if onScreen and screen.Z > 0 then
						local d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
						if d < bestDist then
							if cfg.WallCheck and not hasLineOfSight(camera, part, char) then
								reason = "closest target blocked by wall"
							else
								bestChar, bestPart, bestDist = char, part, d
								reason = nil
							end
						end
					end
				end
			end
		end
	end
	return bestChar, bestPart, reason
end

local fovGui = Instance.new("ScreenGui")
fovGui.Name = "UniversalEspAimFov"
fovGui.IgnoreGuiInset = true
fovGui.ResetOnSpawn = false
fovGui.Parent = parentGui

local fovFrame = Instance.new("Frame")
fovFrame.AnchorPoint = Vector2.new(0.5, 0.5)
fovFrame.Position = UDim2.fromScale(0.5, 0.5)
fovFrame.Size = UDim2.fromOffset(cfg.FovRadius * 2, cfg.FovRadius * 2)
fovFrame.BackgroundTransparency = 1
fovFrame.Parent = fovGui
Instance.new("UICorner", fovFrame).CornerRadius = UDim.new(1, 0)
local fovStroke = Instance.new("UIStroke")
fovStroke.Thickness = 1.5
fovStroke.Color = Color3.new(1, 1, 1)
fovStroke.Parent = fovFrame

local function updateAim(targets)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	fovFrame.Size = UDim2.fromOffset(cfg.FovRadius * 2, cfg.FovRadius * 2)
	fovFrame.Visible = cfg.AimEnabled and cfg.ShowFov

	if not cfg.AimEnabled then
		lockedTarget = nil
		status.target = "none"
		status.reason = "aim off"
		return
	end
	if not UserInputService.WindowFocused then
		lockedTarget = nil
		status.target = "none"
		status.reason = "window not focused"
		return
	end
	if cfg.AimOnShoot and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		lockedTarget = nil
		status.target = "none"
		status.reason = "waiting for shot (LMB)"
		return
	end

	local targetPart: BasePart? = nil
	if lockedTarget and isValidLockedTarget(camera, lockedTarget, targets) then
		targetPart = pickAimPart(lockedTarget, lockedPartName)
	else
		lockedTarget = nil
		local newChar, _, reason = getBestTarget(camera, targets)
		if newChar then
			lockedTarget = newChar
			lockedPartName = rollAimPartName()
			targetPart = pickAimPart(newChar, lockedPartName)
		else
			status.target = "none"
			status.reason = reason or "no target"
			return
		end
	end

	if not targetPart then
		lockedTarget = nil
		status.target = "none"
		status.reason = "no target part"
		return
	end

	status.target = if lockedTarget then lockedTarget.Name else "?"
	status.reason = "locked (" .. lockedPartName .. ")"

	local pos = camera.CFrame.Position
	if cfg.AimOnShoot then
		camera.CFrame = CFrame.new(pos, targetPart.Position)
	else
		camera.CFrame = camera.CFrame:Lerp(CFrame.new(pos, targetPart.Position), cfg.Smoothing)
	end
end

-- Interface ------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "UniversalEspAimMenu"
gui.ResetOnSpawn = false
gui.Parent = parentGui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(260, 452)
frame.Position = UDim2.fromOffset(20, 120)
frame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundTransparency = 1
title.Text = "ESP + Aim  (Shift: hide)"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = frame

local list = Instance.new("Frame")
list.Position = UDim2.fromOffset(10, 36)
list.Size = UDim2.new(1, -20, 0, 340)
list.BackgroundTransparency = 1
list.Parent = frame
local layout = Instance.new("UIListLayout", list)
layout.Padding = UDim.new(0, 6)

local function makeToggle(label: string, getter: () -> boolean, setter: (boolean) -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 28)
	b.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 13
	b.BorderSizePixel = 0
	b.Parent = list
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	local function refresh()
		b.Text = label .. ": " .. (getter() and "ON" or "OFF")
		b.BackgroundColor3 = getter() and Color3.fromRGB(40, 110, 60) or Color3.fromRGB(45, 45, 55)
	end
	b.MouseButton1Click:Connect(function() setter(not getter()); refresh() end)
	refresh()
end

local function makeStepper(label: string, getter: () -> number, setter: (number) -> (), step: number, min: number, max: number)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 28)
	row.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
	row.BorderSizePixel = 0
	row.Parent = list
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
	local text = Instance.new("TextLabel")
	text.Size = UDim2.new(1, -60, 1, 0)
	text.Position = UDim2.fromOffset(8, 0)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Font = Enum.Font.Gotham
	text.TextSize = 12
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Parent = row
	local function refresh() text.Text = label .. ": " .. tostring(getter()) end
	local function bump(dir: number)
		local v = math.clamp(getter() + dir * step, min, max)
		setter(v)
		refresh()
	end
	local minus = Instance.new("TextButton")
	minus.Size = UDim2.fromOffset(24, 22)
	minus.Position = UDim2.new(1, -54, 0, 3)
	minus.Text = "-"
	minus.BackgroundColor3 = Color3.fromRGB(70, 70, 85)
	minus.TextColor3 = Color3.new(1, 1, 1)
	minus.Parent = row
	minus.MouseButton1Click:Connect(function() bump(-1) end)
	local plus = minus:Clone()
	plus.Position = UDim2.new(1, -26, 0, 3)
	plus.Text = "+"
	plus.Parent = row
	plus.MouseButton1Click:Connect(function() bump(1) end)
	refresh()
end

makeToggle("ESP", function() return cfg.EspEnabled end, function(v) cfg.EspEnabled = v end)
makeToggle("Aim", function() return cfg.AimEnabled end, function(v) cfg.AimEnabled = v end)
makeToggle("Aim on Shoot", function() return cfg.AimOnShoot end, function(v) cfg.AimOnShoot = v end)
makeToggle("Show FOV", function() return cfg.ShowFov end, function(v) cfg.ShowFov = v end)
makeToggle("Include Bots", function() return cfg.IncludeBots end, function(v) cfg.IncludeBots = v end)
makeToggle("Ignore Friends", function() return cfg.IgnoreFriends end, function(v) cfg.IgnoreFriends = v end)
makeToggle("Wall check", function() return cfg.WallCheck end, function(v) cfg.WallCheck = v end)
makeToggle("Team check", function() return cfg.TeamCheck end, function(v) cfg.TeamCheck = v end)
makeStepper("Headshot %", function() return cfg.HeadshotPercent end, function(v) cfg.HeadshotPercent = v end, 10, 0, 100)
makeStepper("FOV", function() return cfg.FovRadius end, function(v) cfg.FovRadius = v end, 10, 30, 400)
makeStepper("Smooth", function() return cfg.Smoothing end, function(v) cfg.Smoothing = math.floor(v * 100 + 0.5) / 100 end, 0.05, 0.05, 1)

local statusLabel = Instance.new("TextLabel")
statusLabel.Position = UDim2.fromOffset(10, 384)
statusLabel.Size = UDim2.new(1, -20, 0, 60)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 12
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.TextYAlignment = Enum.TextYAlignment.Top
statusLabel.TextWrapped = true
statusLabel.Parent = frame

-- Drag the panel by its title bar
do
	local dragging, dragStart, startPos
	title.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging, dragStart, startPos = true, input.Position, frame.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local d = input.Position - dragStart
			frame.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
	end)
end

-- Lifecycle ------------------------------------------------------------------
local function unload()
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	for char in pairs(espEntries) do removeEsp(char) end
	pcall(function() fovGui:Destroy() end)
	pcall(function() gui:Destroy() end)
	env.UniversalEspAimV2 = nil
end
env.UniversalEspAimV2 = { Unload = unload, Config = cfg }

table.insert(connections, UserInputService.InputBegan:Connect(function(input)
	if UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == cfg.MenuKey or input.KeyCode == cfg.AltMenuKey then
		frame.Visible = not frame.Visible
	elseif input.KeyCode == cfg.UnloadKey then
		unload()
	elseif cfg.AimEnabled and cfg.AimOnShoot and input.UserInputType == Enum.UserInputType.MouseButton1 then
		local targets = collectTargets()
		updateAim(targets)
	end
end))
table.insert(connections, Players.PlayerRemoving:Connect(function(player)
	friendCache[player.UserId] = nil
	if player.Character then removeEsp(player.Character) end
end))

table.insert(connections, RunService.RenderStepped:Connect(function()
	local ok, err = pcall(function()
		local targets = collectTargets()
		updateEsp(targets)
		updateAim(targets)
	end)
	if not ok then
		status.reason = "error: " .. tostring(err)
	end
	statusLabel.Text = string.format("Target: %s\nStatus: %s", status.target, status.reason)
end))

print("[UniversalEspAimV2] loaded. Shift = menu, End = unload.")
