--!nocheck
-- Universal ESP + Aim v3 (Luau)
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
	AimOnShoot = true,           -- permanent: only redirect when MouseButton1 is pressed
	ShowFov = true,
	IncludeBots = true,          -- permanent: include NPCs/bots
	TeamCheck = true,            -- permanent: ignore teammates (friends still targeted)
	ShowName = true,
	ShowHealth = true,
	ShowDistance = true,
	WallCheck = true,
	HeadshotPercent = 70,        -- 0..100% chance to prefer Head over HumanoidRootPart on lock
	FovRadius = 150,
	Smoothing = 0.25,            -- 0.05 (very smooth) .. 1.0 (instant snap) per frame at 60 FPS
	LeadSeconds = 0,             -- 0 for hitscan; ~0.015-0.03 for projectiles / lag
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
local connections: { RBXScriptConnection } = {}
local lockedTarget: Model? = nil
local lockedPartName: string = "Head"
local status = { target = "none", reason = "idle" }
local lastAimClock = 0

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

local function getHead(char: Model): BasePart?
	local direct = char:FindFirstChild("Head")
	if direct and direct:IsA("BasePart") then return direct end
	for _, name in ipairs({ "head", "Head_", "UpperHead", "Head1" }) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then return p end
	end
	return nil
end

local function isAlive(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health > 0 end
	for _, attrName in ipairs({ "Health", "HP", "health" }) do
		local attr = char:GetAttribute(attrName)
		if typeof(attr) == "number" then return attr > 0 end
	end
	return true
end

local function getHealth(char: Model): number?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health end
	for _, attrName in ipairs({ "Health", "HP", "health" }) do
		local attr = char:GetAttribute(attrName)
		if typeof(attr) == "number" then return attr end
	end
	return nil
end

local function isFiniteVec(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function isEnemyPlayer(player: Player): boolean
	if player == localPlayer then return false end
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

local function isAimPointValid(camera: Camera, part: BasePart, char: Model): boolean
	if not part or not part.Parent then return false end
	if not isFiniteVec(part.Position) then return false end
	local dist = (part.Position - camera.CFrame.Position).Magnitude
	if dist > cfg.MaxAimDistance then return false end
	if cfg.WallCheck and not hasLineOfSight(camera, part, char) then return false end
	return true
end

local function rollAimPartName(): string
	if math.random(1, 100) <= cfg.HeadshotPercent then
		return "Head"
	end
	return "HumanoidRootPart"
end

-- Resolves the part to actually aim at for a locked char. Preferred name is
-- tried first; falls back to the other part and then to getRoot if the
-- preferred part is invalid (LOS blocked, missing, out of range).
local function resolveAimPart(camera: Camera, char: Model, preferredName: string): BasePart?
	local head = getHead(char)
	local root = getRoot(char)
	local ordered: { BasePart } = {}
	local pref = char:FindFirstChild(preferredName)
	if pref and pref:IsA("BasePart") then table.insert(ordered, pref) end
	if head and head ~= pref then table.insert(ordered, head) end
	if root and root ~= pref and root ~= head then table.insert(ordered, root) end
	for _, p in ipairs(ordered) do
		if isAimPointValid(camera, p, char) then return p end
	end
	return nil
end

local function isStillValidTarget(char: Model, targets): boolean
	if not char or not char.Parent then return false end
	if not isAlive(char) then return false end
	for _, t in ipairs(targets) do
		if t.char == char then return true end
	end
	return false
end

-- Picks the target whose best visible part (Head or root) is closest to the
-- crosshair and inside FOV. Evaluates both parts so a target with Head behind
-- cover but torso exposed is still selectable.
local function getBestTarget(camera: Camera, targets): (Model?, string?)
	local vp = camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local bestChar: Model? = nil
	local bestDist = cfg.FovRadius
	local blocked = false

	for _, t in ipairs(targets) do
		local char = t.char
		if isAlive(char) then
			local head = getHead(char)
			local root = getRoot(char)
			local candidateParts: { BasePart } = {}
			if head then table.insert(candidateParts, head) end
			if root and root ~= head then table.insert(candidateParts, root) end
			for _, p in ipairs(candidateParts) do
				if isFiniteVec(p.Position) then
					local dist3 = (p.Position - camera.CFrame.Position).Magnitude
					if dist3 <= cfg.MaxAimDistance then
						local screen, onScreen = camera:WorldToViewportPoint(p.Position)
						if onScreen and screen.Z > 0 then
							local d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
							if d < bestDist then
								if cfg.WallCheck and not hasLineOfSight(camera, p, char) then
									blocked = true
								else
									bestChar = char
									bestDist = d
								end
							end
						end
					end
				end
			end
		end
	end
	if bestChar then return bestChar, nil end
	return nil, if blocked then "closest target blocked by wall" else "no targets in FOV"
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

-- updateAim: snap=true means set camera directly (used on LMB press so the
-- first shot is accurate); snap=false means frame-rate independent lerp using
-- cfg.Smoothing with an adaptive snap for large angular errors.
local function updateAim(targets, snap: boolean?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	fovFrame.Size = UDim2.fromOffset(cfg.FovRadius * 2, cfg.FovRadius * 2)
	fovFrame.Visible = cfg.AimEnabled and cfg.ShowFov

	if not cfg.AimEnabled then
		lockedTarget = nil
		status.target = "none"
		status.reason = "aim off"
		lastAimClock = os.clock()
		return
	end
	if not UserInputService.WindowFocused then
		lockedTarget = nil
		status.target = "none"
		status.reason = "window not focused"
		lastAimClock = os.clock()
		return
	end
	if cfg.AimOnShoot and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		lockedTarget = nil
		status.target = "none"
		status.reason = "waiting for shot (LMB)"
		lastAimClock = os.clock()
		return
	end

	local targetChar: Model? = nil
	local targetPart: BasePart? = nil

	if lockedTarget and isStillValidTarget(lockedTarget, targets) then
		local p = resolveAimPart(camera, lockedTarget, lockedPartName)
		if p then
			targetChar = lockedTarget
			targetPart = p
		end
	end

	if not targetPart then
		lockedTarget = nil
		local newChar, reason = getBestTarget(camera, targets)
		if newChar then
			lockedTarget = newChar
			lockedPartName = rollAimPartName()
			targetChar = newChar
			targetPart = resolveAimPart(camera, newChar, lockedPartName)
		else
			status.target = "none"
			status.reason = reason or "no target"
			lastAimClock = os.clock()
			return
		end
	end

	if not targetPart or not targetChar then
		status.target = if targetChar then targetChar.Name else "none"
		status.reason = "no valid aim part (blocked)"
		lastAimClock = os.clock()
		return
	end

	status.target = targetChar.Name
	status.reason = "locked (" .. targetPart.Name .. ")"

	-- Optional lead for projectiles / lag. Capped so teleports don't fling aim.
	local aimPos = targetPart.Position
	if cfg.LeadSeconds > 0 then
		local vel = targetPart.AssemblyLinearVelocity
		if vel.Magnitude > 300 then vel = vel.Unit * 300 end
		aimPos = aimPos + vel * cfg.LeadSeconds
	end

	local camPos = camera.CFrame.Position
	local desired = CFrame.lookAt(camPos, aimPos)

	local now = os.clock()
	local dt = math.clamp(now - lastAimClock, 1 / 240, 0.1)
	lastAimClock = now

	if snap then
		camera.CFrame = desired
		return
	end

	local alpha = 1 - (1 - cfg.Smoothing) ^ (dt * 60)
	local dot = camera.CFrame.LookVector:Dot(desired.LookVector)
	local angle = math.acos(math.clamp(dot, -1, 1))
	if angle > math.rad(20) then
		alpha = math.max(alpha, 0.75)
	end
	camera.CFrame = camera.CFrame:Lerp(desired, math.clamp(alpha, 0, 1))
end

-- Interface ------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "UniversalEspAimMenu"
gui.ResetOnSpawn = false
gui.Parent = parentGui

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(260, 340)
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
list.Size = UDim2.new(1, -20, 0, 236)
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
makeToggle("Show FOV", function() return cfg.ShowFov end, function(v) cfg.ShowFov = v end)
makeToggle("Wall check", function() return cfg.WallCheck end, function(v) cfg.WallCheck = v end)
makeStepper("Headshot %", function() return cfg.HeadshotPercent end, function(v) cfg.HeadshotPercent = v end, 10, 0, 100)
makeStepper("FOV", function() return cfg.FovRadius end, function(v) cfg.FovRadius = v end, 10, 30, 400)
makeStepper("Smooth", function() return cfg.Smoothing end, function(v) cfg.Smoothing = math.floor(v * 100 + 0.5) / 100 end, 0.05, 0.05, 1)

local statusLabel = Instance.new("TextLabel")
statusLabel.Position = UDim2.fromOffset(10, 276)
statusLabel.Size = UDim2.new(1, -20, 0, 56)
statusLabel.BackgroundTransparency = 1
statusLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
statusLabel.Font = Enum