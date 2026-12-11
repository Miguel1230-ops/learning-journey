--!nocheck
-- Universal ESP + Aim (works in games whose enemies are Players with a Character model)
-- Roblox is Y-up, right-handed. Screen positions are in pixels.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local env = (getgenv and getgenv()) or _G
if env.UniversalEspAim and env.UniversalEspAim.Unload then
	pcall(env.UniversalEspAim.Unload) -- prevents double loading
end

local cfg = {
	-- ESP
	EspEnabled = true,
	MaxEspDistance = 2000,
	EnemyColor = Color3.fromRGB(255, 60, 60),
	ShowName = true,
	ShowHealth = true,
	ShowDistance = true,
	-- Aim
	AimEnabled = true,
	AimButton = Enum.UserInputType.MouseButton2, -- hold to aim
	AimPart = "Head",              -- falls back to the root part
	AimMethod = "Camera",          -- "Camera" or "Mouse" (Mouse needs mousemoverel)
	FovRadius = 150,               -- pixels from screen center
	Smoothing = 0.25,              -- 0..1 per frame (UNCALIBRATED)
	MouseSensitivity = 0.5,        -- Mouse mode scale (UNCALIBRATED)
	WallCheck = true,
	MaxAimDistance = 1500,
	TeamCheck = true,              -- skips players on your Team; set false if it blocks everyone
	-- Keys
	ToggleEspKey = Enum.KeyCode.Insert,
	ToggleAimKey = Enum.KeyCode.Delete,
	UnloadKey = Enum.KeyCode.End,
}

local localPlayer = Players.LocalPlayer
local connections = {}
local espEntries = {}
local fovCircle = nil
local errorShown = false

local function guiParent()
	local ok, hui = pcall(function() return gethui() end)
	if ok and hui then return hui end
	return CoreGui
end
local parentGui = guiParent()

-- Character helpers (no game-specific data) ----------------------------------
local function getRoot(char)
	return char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart or char:FindFirstChildWhichIsA("BasePart")
end

local function isAlive(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health > 0 end
	return true -- custom characters: assume alive
end

local function getHealth(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then return hum.Health end
	local attr = char:GetAttribute("Health")
	if typeof(attr) == "number" then return attr end
	return nil
end

local function getAimPart(char)
	return char:FindFirstChild(cfg.AimPart) or getRoot(char)
end

local function isFiniteVec(v)
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z
		and math.abs(v.X) < 1e6 and math.abs(v.Y) < 1e6 and math.abs(v.Z) < 1e6
end

local function isEnemy(player)
	if player == localPlayer then return false end
	if cfg.TeamCheck and player.Team ~= nil and player.Team == localPlayer.Team then
		return false
	end
	return true
end

-- ESP -------------------------------------------------------------------------
local function removeEsp(player)
	local e = espEntries[player]
	if not e then return end
	e.highlight:Destroy()
	e.billboard:Destroy()
	espEntries[player] = nil
end

local function createEsp(char, root)
	local highlight = Instance.new("Highlight")
	highlight.Adornee = char
	highlight.FillColor = cfg.EnemyColor
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.FillTransparency = 0.6
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = parentGui

	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = root
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(170, 40)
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

local function updateEsp()
	local localChar = localPlayer.Character
	local localRoot = localChar and getRoot(localChar)
	for player in pairs(espEntries) do
		if not player.Parent then removeEsp(player) end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local root = char and getRoot(char)
		local entry = espEntries[player]
		local show = cfg.EspEnabled and localRoot ~= nil and isEnemy(player)
			and char ~= nil and root ~= nil and isAlive(char)
			and (root.Position - localRoot.Position).Magnitude <= cfg.MaxEspDistance
		if not show then
			if entry then removeEsp(player) end
		else
			if entry and entry.char ~= char then
				removeEsp(player)
				entry = nil
			end
			if not entry then
				entry = createEsp(char, root)
				espEntries[player] = entry
			end
			local parts = {}
			if cfg.ShowName then table.insert(parts, player.DisplayName) end
			if cfg.ShowHealth then
				local hp = getHealth(char)
				if hp then table.insert(parts, math.floor(hp) .. " HP") end
			end
			if cfg.ShowDistance then
				table.insert(parts, math.floor((root.Position - localRoot.Position).Magnitude) .. " studs")
			end
			entry.label.Text = table.concat(parts, " | ")
		end
	end
end

-- Aim -------------------------------------------------------------------------
local function hasLineOfSight(camera, part, char)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local exclude = { char }
	if localPlayer.Character then table.insert(exclude, localPlayer.Character) end
	params.FilterDescendantsInstances = exclude
	local origin = camera.CFrame.Position
	return Workspace:Raycast(origin, part.Position - origin, params) == nil
end

local function getBestTarget(camera)
	local vp = camera.ViewportSize
	local center = Vector2.new(vp.X / 2, vp.Y / 2)
	local best, bestDist = nil, cfg.FovRadius
	for _, player in ipairs(Players:GetPlayers()) do
		if isEnemy(player) and player.Character and isAlive(player.Character) then
			local part = getAimPart(player.Character)
			if part and isFiniteVec(part.Position)
				and (part.Position - camera.CFrame.Position).Magnitude <= cfg.MaxAimDistance then
				local screen, onScreen = camera:WorldToViewportPoint(part.Position)
				if onScreen and screen.Z > 0 then
					local d = (Vector2.new(screen.X, screen.Y) - center).Magnitude
					if d < bestDist and (not cfg.WallCheck or hasLineOfSight(camera, part, player.Character)) then
						best, bestDist = part, d
					end
				end
			end
		end
	end
	return best
end

local drawingOk, circle = pcall(function()
	local c = Drawing.new("Circle")
	c.Thickness = 1
	c.NumSides = 64
	c.Filled = false
	c.Color = Color3.new(1, 1, 1)
	return c
end)
if drawingOk then fovCircle = circle end

local function updateAim()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local vp = camera.ViewportSize
	if fovCircle then
		fovCircle.Position = Vector2.new(vp.X / 2, vp.Y / 2)
		fovCircle.Radius = cfg.FovRadius
		fovCircle.Visible = cfg.AimEnabled
	end
	if not cfg.AimEnabled then return end
	if not UserInputService.WindowFocused then return end
	if not UserInputService:IsMouseButtonPressed(cfg.AimButton) then return end

	local target = getBestTarget(camera)
	if not target then return end

	if cfg.AimMethod == "Mouse" and mousemoverel then
		local screen = camera:WorldToViewportPoint(target.Position)
		local dx = (screen.X - vp.X / 2) * cfg.MouseSensitivity
		local dy = (screen.Y - vp.Y / 2) * cfg.MouseSensitivity
		mousemoverel(dx, dy)
	else
		local pos = camera.CFrame.Position
		camera.CFrame = camera.CFrame:Lerp(CFrame.new(pos, target.Position), cfg.Smoothing)
	end
end

-- Lifecycle -------------------------------------------------------------------
local function safeRun(fn)
	local ok, err = pcall(fn)
	if not ok and not errorShown then
		errorShown = true
		warn("[UniversalEspAim] runtime error: " .. tostring(err))
	end
end

local function unload()
	pcall(function() RunService:UnbindFromRenderStep("UniversalEspAim") end)
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
	for player in pairs(espEntries) do removeEsp(player) end
	if fovCircle then pcall(function() fovCircle:Remove() end) end
	env.UniversalEspAim = nil
end
env.UniversalEspAim = { Unload = unload, Config = cfg }

table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == cfg.ToggleEspKey then cfg.EspEnabled = not cfg.EspEnabled end
	if input.KeyCode == cfg.ToggleAimKey then cfg.AimEnabled = not cfg.AimEnabled end
	if input.KeyCode == cfg.UnloadKey then unload() end
end))
table.insert(connections, Players.PlayerRemoving:Connect(removeEsp))

RunService:BindToRenderStep("UniversalEspAim", Enum.RenderPriority.Camera.Value + 1, function()
	safeRun(updateEsp)
	safeRun(updateAim)
end)

print("[UniversalEspAim] loaded. Insert = ESP, Delete = aim, End = unload. Hold right mouse to aim.")