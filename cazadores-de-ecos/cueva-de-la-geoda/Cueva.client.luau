-- S8-H1 v1
-- S7-6 v1
-- S6-3 v1
-- S6-2 v1
-- S1-BUG07 v1
-- Controles y guía contextual de la expedición a la Geoda.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local Controles = require(ReplicatedStorage:WaitForChild("ControlesCombate"))
local UI = require(ReplicatedStorage:WaitForChild("BitacoraUI"))
local Componentes = require(ReplicatedStorage:WaitForChild("UIComponentes"))
local Tema = require(ReplicatedStorage:WaitForChild("UITema"))
local Audio = require(ReplicatedStorage:WaitForChild("AudioContrato"))

local jugador = Players.LocalPlayer
local playerGui = jugador:WaitForChild("PlayerGui")
local cueva = workspace:WaitForChild("CuevaDeLaGeoda")
local guardian = cueva:WaitForChild("Guardian")
local cristal = guardian:WaitForChild("CristalEspalda")
local puerta = cueva:WaitForChild("Ruta"):WaitForChild("PuertaViento")
local accion = ReplicatedStorage:WaitForChild("AccionGeoda")

local function publicarZonaAudio()
	local fase = cueva:GetAttribute("Fase")
	local zona = "Isla"
	if jugador:GetAttribute("EnCueva") then
		if fase == "Combate" then
			zona = if cueva:GetAttribute("ModoFuria") then "Furia" else "Combate"
		elseif fase == "FuriaVictoria" then
			zona = "Victoria"
		else
			zona = "Cueva"
		end
	end
	jugador:SetAttribute(Audio.zona, zona)
end

jugador:GetAttributeChangedSignal("EnCueva"):Connect(publicarZonaAudio)
cueva:GetAttributeChangedSignal("Fase"):Connect(publicarZonaAudio)
cueva:GetAttributeChangedSignal("ModoFuria"):Connect(publicarZonaAudio)
accion.OnClientEvent:Connect(function(evento)
	-- Relee el estado replicado. Un aviso tardío no puede reabrir Furia.
	if evento == Audio.eventos.furia then publicarZonaAudio() end
end)
publicarZonaAudio()

local CARBON = Color3.fromRGB(17, 39, 53)
local MENTA = Color3.fromRGB(142, 225, 201)
local AMATISTA = Color3.fromRGB(194, 161, 244)
local BERMELLON = Color3.fromRGB(255, 101, 107)
-- Mismas distancias, altura y orientación que valida Guardian.server.luau.
local moduloConstantes = ReplicatedStorage:WaitForChild("ConstantesCombate", 10)
assert(moduloConstantes, "[Cueva.client] Falta ReplicatedStorage/ConstantesCombate.")
local ConstantesCombate = require(moduloConstantes)
local DISTANCIA_COMETA_MINIMA = ConstantesCombate.DISTANCIA_COMETA_MINIMA
local DISTANCIA_COMETA = ConstantesCombate.DISTANCIA_COMETA
local DISTANCIA_CRISTAL = ConstantesCombate.DISTANCIA_CRISTAL
local LIMITE_DEL_FRENTE = ConstantesCombate.LIMITE_DEL_FRENTE

local gui = Instance.new("ScreenGui")
gui.Name = "CuevaDeLaGeodaHUD"
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = playerGui

-- El portal está en el refugio, fuera del HUD de la cueva.
local guiPortal = Instance.new("ScreenGui")
guiPortal.Name = "AvisoPortalGeoda"
guiPortal.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
guiPortal.ResetOnSpawn = false
guiPortal.Enabled = false
guiPortal.Parent = playerGui
local cartelPortal = UI.objetivo(guiPortal, {ancho = 330, posicion = UDim2.new(.5, 0, .70, 0)})
cartelPortal.marco.AnchorPoint = Vector2.new(.5, .5)
local avisoPortal = 0
accion.OnClientEvent:Connect(function(evento, mensaje)
	if evento ~= "AvisoPortal" or typeof(mensaje) ~= "string" then return end
	avisoPortal += 1
	local actual = avisoPortal
	cartelPortal:actualizar("Geoda", "Portal de la Geoda", mensaje)
	guiPortal.Enabled = true
	task.delay(3.3, function()
		if actual == avisoPortal then guiPortal.Enabled = false end
	end)
end)

local function crearFuria(clase, padre, propiedades)
	local objeto = Instance.new(clase)
	for nombre, valor in propiedades do
		objeto[nombre] = valor
	end
	objeto.Parent = padre
	return objeto
end

local danoHUD = crearFuria("ScreenGui", playerGui, {
	Name = "ImpactoGuardianHUD", ScreenInsets = Enum.ScreenInsets.None,
	ResetOnSpawn = false, DisplayOrder = 20, Enabled = false,
})
local bordeDano = crearFuria("Frame", danoHUD, {
	Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8),
	BackgroundTransparency = 1, BorderSizePixel = 0,
})
local contornoDano = crearFuria("UIStroke", bordeDano, {
	Color = BERMELLON, Thickness = 8, Transparency = 1,
})
local golpeSeco = crearFuria("Sound", game:GetService("SoundService"), {
	Name = "GolpeRecibidoGuardian", SoundId = "rbxasset://sounds/action_jump_land.mp3",
	PlaybackSpeed = .81, Volume = .65,
})
local fadeDano
local camaraImpacto, marcoSinImpacto, marcoConImpacto
local pasoImpacto = "ImpactoGuardian"
local prioridadImpacto = Enum.RenderPriority.Camera.Value

local function restaurarCamaraImpacto()
	if camaraImpacto and camaraImpacto.CFrame == marcoConImpacto then
		camaraImpacto.CFrame = marcoSinImpacto
	end
	marcoSinImpacto, marcoConImpacto = nil, nil
end

local function pararSacudida()
	RunService:UnbindFromRenderStep(pasoImpacto .. "Restaurar")
	RunService:UnbindFromRenderStep(pasoImpacto)
	restaurarCamaraImpacto()
	camaraImpacto = nil
end

local function impactoGuardian()
	if fadeDano then fadeDano:Cancel() end
	danoHUD.Enabled = true
	contornoDano.Transparency = .19
	local tween = TweenService:Create(contornoDano, TweenInfo.new(.40), {Transparency = 1})
	fadeDano = tween
	tween.Completed:Once(function()
		if fadeDano == tween then
			fadeDano = nil
			danoHUD.Enabled = false
		end
		tween:Destroy()
	end)
	tween:Play()
	golpeSeco:Stop()
	golpeSeco:Play()

	pararSacudida()
	local camara = workspace.CurrentCamera
	if GuiService.ReducedMotionEnabled or not camara or camara.CameraType == Enum.CameraType.Scriptable then return end
	camaraImpacto = camara
	local inicio = os.clock()
	RunService:BindToRenderStep(pasoImpacto .. "Restaurar", prioridadImpacto - 1, restaurarCamaraImpacto)
	RunService:BindToRenderStep(pasoImpacto, prioridadImpacto + 2, function()
		local edad = os.clock() - inicio
		if edad >= .30 or GuiService.ReducedMotionEnabled or workspace.CurrentCamera ~= camara
			or camara.CameraType == Enum.CameraType.Scriptable then
			pararSacudida()
			return
		end
		local amplitud = .80 * (1 - edad / .30)
		marcoSinImpacto = camara.CFrame
		camara.CFrame *= CFrame.new(Vector3.new(math.sin(edad * 78), math.sin(edad * 111) * .5, 0) * amplitud)
		marcoConImpacto = camara.CFrame
	end)
end

jugador.CharacterRemoving:Connect(pararSacudida)
accion.OnClientEvent:Connect(function(evento)
	if evento == "ImpactoGuardian" then impactoGuardian() end
end)

local encuadreFuria = crearFuria("ScreenGui", playerGui, {
	Name = "PresentacionFuriaHUD", ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ResetOnSpawn = false, DisplayOrder = 19, Enabled = false,
})
local placaFuria = crearFuria("Frame", encuadreFuria, {
	AnchorPoint = Vector2.new(.5, 1), Position = UDim2.new(.5, 0, 1, -16),
	Size = UDim2.new(1, -26, 0, 80), BackgroundColor3 = Color3.fromRGB(36, 21, 31),
	BackgroundTransparency = .06, BorderSizePixel = 0,
})
crearFuria("UISizeConstraint", placaFuria, {MaxSize = Vector2.new(402, 80)})
crearFuria("UICorner", placaFuria, {CornerRadius = UDim.new(0, 12)})
crearFuria("UIStroke", placaFuria, {Color = BERMELLON, Transparency = .4})
crearFuria("TextLabel", placaFuria, {
	Name = "Desafio", BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 8),
	Size = UDim2.new(1, -30, 0, 17), Text = "DESAFÍO DE LA GEODA", Font = Enum.Font.GothamBold,
	TextSize = 12, TextColor3 = BERMELLON, TextXAlignment = Enum.TextXAlignment.Left,
})
crearFuria("TextLabel", placaFuria, {
	Name = "Titulo", BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 25),
	Size = UDim2.new(1, -30, 0, 38), Text = "Furia de Cristal", Font = Enum.Font.GothamBold,
	TextSize = 27, TextColor3 = Color3.fromRGB(249, 241, 237), TextXAlignment = Enum.TextXAlignment.Left,
})
local botonSaltarFuria = crearFuria("TextButton", encuadreFuria, {
	Name = "SaltarFuria", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -13, 0, 9),
	Size = UDim2.fromOffset(84, 44), BackgroundColor3 = CARBON, Text = "Saltar", Font = Enum.Font.GothamMedium,
	TextSize = 14, TextColor3 = Color3.fromRGB(247, 243, 239),
})
crearFuria("UICorner", botonSaltarFuria, {CornerRadius = UDim.new(0, 8)})

local avisoFuria = crearFuria("ScreenGui", playerGui, {
	Name = "AvisoFuriaHUD", ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	ResetOnSpawn = false, DisplayOrder = 18, Enabled = false,
})
local cartelFuria = UI.objetivo(avisoFuria, {ancho = 330, posicion = UDim2.new(.5, 0, .58, 0)})
cartelFuria.marco.AnchorPoint = Vector2.new(.5, .5)
local numeroAvisoFuria = 0
local escenaFuria

local function terminarFuria()
	local escena = escenaFuria
	if not escena then return end
	escenaFuria = nil
	ContextActionService:UnbindAction("SaltarFuria")
	RunService:UnbindFromRenderStep("EncuadreFuria")
	local camara = escena.camara
	if camara and camara.CameraType == Enum.CameraType.Scriptable then
		camara.CFrame = escena.marco
		camara.Focus = escena.foco
		camara.FieldOfView = escena.fov
		camara.CameraType = escena.tipo
	end
	escena.aura:Destroy()
	escena.rugido:Destroy()
	encuadreFuria.Enabled = false
	jugador:SetAttribute("GeodaPresentando", false)
end

local function saltarFuria()
	if not escenaFuria then return end
	accion:FireServer("OmitirIntroGuardian")
	terminarFuria()
end
botonSaltarFuria.Activated:Connect(saltarFuria)
jugador.CharacterRemoving:Connect(terminarFuria)
jugador:GetAttributeChangedSignal("EnCueva"):Connect(function()
	if not jugador:GetAttribute("EnCueva") then
		terminarFuria()
		avisoFuria.Enabled = false
	end
end)

local function presentarFuria(modelo, inicio, duracion, nucleo)
	if modelo ~= guardian or not modelo.PrimaryPart or not jugador:GetAttribute("EnCueva")
		or type(inicio) ~= "number" or type(duracion) ~= "number"
		or duracion <= 0 or workspace:GetServerTimeNow() - inicio >= duracion then return end
	terminarFuria()
	numeroAvisoFuria += 1
	avisoFuria.Enabled = false
	local base = modelo.PrimaryPart
	if typeof(nucleo) ~= "Instance" or not nucleo:IsA("BasePart") or not nucleo:IsDescendantOf(modelo) then
		nucleo = modelo:FindFirstChild("NucleoCentral")
	end
	local reducir = GuiService.ReducedMotionEnabled
	local camara = if reducir then nil else workspace.CurrentCamera
	local aura = crearFuria("Highlight", modelo, {
		Name = "AuraCinematicaFuria", Adornee = modelo, FillColor = BERMELLON, OutlineColor = Color3.fromRGB(255, 162, 116),
		FillTransparency = .77, OutlineTransparency = .25, DepthMode = Enum.HighlightDepthMode.Occluded,
	})
	local rugido = crearFuria("Sound", base, {
		Name = "RugidoFuria", SoundId = "rbxasset://sounds/impact_explosion_03.mp3", Volume = .64,
		PlaybackSpeed = .46, RollOffMinDistance = 12, RollOffMaxDistance = 105,
	})
	crearFuria("EqualizerSoundEffect", rugido, {LowGain = 5, MidGain = 0, HighGain = -13})
	escenaFuria = {
		camara = camara, marco = camara and camara.CFrame, foco = camara and camara.Focus,
		fov = camara and camara.FieldOfView, tipo = camara and camara.CameraType, aura = aura, rugido = rugido,
	}
	jugador:SetAttribute("GeodaPresentando", true)
	encuadreFuria.Enabled = true
	if camara then camara.CameraType = Enum.CameraType.Scriptable end
	ContextActionService:BindActionAtPriority("SaltarFuria", function(_, estado)
		if estado == Enum.UserInputState.Begin then saltarFuria() end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.Return, Enum.KeyCode.ButtonB)

	local tomoFase = cueva:GetAttribute("Fase") == "PresentacionFuria"
	local sono = false
	RunService:BindToRenderStep("EncuadreFuria", Enum.RenderPriority.Camera.Value + 1, function()
		local elapsed = math.max(0, workspace:GetServerTimeNow() - inicio)
		local humanoide = jugador.Character and jugador.Character:FindFirstChildOfClass("Humanoid")
		local fase = cueva:GetAttribute("Fase") == "PresentacionFuria"
		tomoFase = tomoFase or fase
		if elapsed >= duracion or (tomoFase and not fase) or (not fase and elapsed > .5)
			or not humanoide or humanoide.Health <= 0 or (camara and workspace.CurrentCamera ~= camara) then
			terminarFuria()
			return
		end
		local progreso = elapsed / duracion
		if not sono and progreso >= .54 then
			sono = true
			if progreso < .75 then rugido:Play() end
		end
		if not camara then return end
		local giro = TweenService:GetValue(math.clamp(progreso / .53, 0, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local acercamiento = TweenService:GetValue(math.clamp((progreso - .47) / .43, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		local golpe = math.max(0, 1 - math.abs(progreso - .55) / .12)
		local frente = modelo:GetPivot().LookVector
		local lado = frente:Cross(Vector3.yAxis)
		local centro = base.Position + Vector3.yAxis * 2
		local pecho = if nucleo then nucleo.Position else centro
		local objetivoCamara = centro:Lerp(pecho, acercamiento)
		local posicionCamara = objetivoCamara + frente * (16 - 7 * acercamiento)
			+ lado * (7 - 9 * giro) + Vector3.yAxis * (3 - 1.4 * acercamiento)
		local vibracion = Vector3.new(math.sin(elapsed * 37), math.sin(elapsed * 47), 0) * (.19 * golpe)
		camara.CFrame = CFrame.lookAt(posicionCamara, objetivoCamara) * CFrame.new(vibracion)
		camara.Focus = CFrame.new(objetivoCamara)
		camara.FieldOfView = 64 - 22 * acercamiento
		aura.FillTransparency = .77 - .18 * golpe
	end)
end

accion.OnClientEvent:Connect(function(evento, dato, inicio, duracion, nucleo)
	if evento == "IntroduccionFuria" then
		presentarFuria(dato, inicio, duracion, nucleo)
	elseif evento == "AvisoFuria" and type(dato) == "string" and jugador:GetAttribute("EnCueva") then
		numeroAvisoFuria += 1
		local actual = numeroAvisoFuria
		cartelFuria:actualizar("Geoda", "Furia de Cristal", dato)
		avisoFuria.Enabled = true
		task.delay(3.6, function()
			if actual == numeroAvisoFuria then avisoFuria.Enabled = false end
		end)
	end
end)


local objetivo = UI.objetivo(gui, {ancho = 322})
local acciones = UI.acciones(gui)

local barraJefe = Componentes.PanelBase(gui, "VidaJefe", UDim2.new(1, -24, 0, 40))
barraJefe.AnchorPoint = Vector2.new(.5, 0)
barraJefe.Position = UDim2.new(.5, 0, 0, 88)
barraJefe.Visible = false
crearFuria("UISizeConstraint", barraJefe, {MaxSize = Vector2.new(360, 40)})
local nombreJefe = Componentes.Texto(barraJefe, "", 16, 14, Tema.AcentoOro, true)
nombreJefe.Name, nombreJefe.Position = "Nombre", UDim2.fromOffset(12, 5)
nombreJefe.TextScaled = true
crearFuria("UITextSizeConstraint", nombreJefe, {MinTextSize = 10, MaxTextSize = 14})
local hpJefe = Componentes.Texto(barraJefe, "", 16, 12, Tema.TextoPrincipal, true)
hpJefe.Name, hpJefe.Size = "HP", UDim2.fromOffset(78, 16)
hpJefe.TextXAlignment = Enum.TextXAlignment.Right

local carril = crearFuria("Frame", barraJefe, {
	Name = "Medidor", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 25),
})
local segmentos = Componentes.Fila(carril, Tema.Espacio.XS, true)
local tramoHP = ConstantesCombate.VIDA_GUARDIAN_FURIA / 4
local rellenos = {}
for i = 1, 4 do
	local tramo, relleno = Componentes.Medidor(carril)
	tramo.Name, tramo.LayoutOrder = "Tramo" .. i, i
	relleno.BackgroundColor3 = Tema.Peligro
	rellenos[i] = relleno
end

local placaTiempo = crearFuria("Frame", barraJefe, {
	Name = "TiempoFuria", BackgroundTransparency = 1, Size = UDim2.fromOffset(60, 28),
	Position = UDim2.new(1, -68, .5, -14), Visible = false,
})
local cronometroFuria = Componentes.Texto(placaTiempo, "", 28, 14, Tema.Peligro, true)
cronometroFuria.Name = "Reloj"
cronometroFuria.TextXAlignment = Enum.TextXAlignment.Center
local escalaTiempo = crearFuria("UIScale", placaTiempo, {Scale = 1})
local pulsoTiempo
local function actualizarTiempoFuria(visible)
	placaTiempo.Visible = visible
	local segundos = math.max(0, math.ceil(cueva:GetAttribute("TiempoFuriaRestante") or 0))
	cronometroFuria.Text = ("%02d:%02d"):format(math.floor(segundos / 60), segundos % 60)
	local pulsar = visible and segundos > 0 and segundos <= 30 and not GuiService.ReducedMotionEnabled
	if pulsar and not pulsoTiempo then
		pulsoTiempo = TweenService:Create(escalaTiempo, TweenInfo.new(.44, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {Scale = 1.08})
		pulsoTiempo:Play()
	elseif not pulsar and pulsoTiempo then
		pulsoTiempo:Cancel()
		pulsoTiempo:Destroy()
		pulsoTiempo = nil
		escalaTiempo.Scale = 1
	end
end
gui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not gui.Enabled then actualizarTiempoFuria(false) end
end)

-- La marca sigue al cristal. Sólo aparece durante la apertura real del Guardián.
local marcador = Instance.new("BillboardGui")
marcador.Name = "CristalExpuesto"
marcador.Adornee = cristal
marcador.Size = UDim2.fromOffset(43, 38)
marcador.StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0)
marcador.MaxDistance = 42
marcador.AlwaysOnTop = true
marcador.Enabled = false
marcador.Parent = playerGui
local disco = Instance.new("Frame")
disco.Name = "Abertura"
disco.Position = UDim2.fromOffset(4, 0)
disco.Size = UDim2.fromOffset(34, 34)
disco.BackgroundColor3 = CARBON
disco.BorderSizePixel = 0
disco.Parent = marcador
local curva = Instance.new("UICorner")
curva.CornerRadius = UDim.new(1, 0)
curva.Parent = disco
local anillo = Instance.new("UIStroke")
anillo.Thickness = 2
anillo.Color = AMATISTA
anillo.Parent = disco
UI.icono(disco, "Geoda", 24, AMATISTA, UDim2.fromOffset(5, 5))

local function actualizarPantallas()
	local dentro = jugador:GetAttribute("EnCueva") == true
	if dentro then guiPortal.Enabled = false end
	gui.Enabled = dentro and not jugador:GetAttribute("GeodaPresentando") and not jugador:GetAttribute("BitacoraAbierta")
	if not gui.Enabled then marcador.Enabled = false end
end
jugador:GetAttributeChangedSignal("EnCueva"):Connect(actualizarPantallas)
jugador:GetAttributeChangedSignal("GeodaPresentando"):Connect(actualizarPantallas)
jugador:GetAttributeChangedSignal("BitacoraAbierta"):Connect(actualizarPantallas)
actualizarPantallas()

local function enCombate()
	return cueva:GetAttribute("Fase") == "Combate"
end

local ultimaOrden = -1
local function enviar(tipo)
	if not gui.Enabled then
		return
	end
	local tiempo = os.clock()
	if tiempo - ultimaOrden >= 0.12 then
		ultimaOrden = tiempo
		accion:FireServer(tipo)
	end
end

local function rafaga()
	if enCombate() and (jugador:GetAttribute("PulsoCuevaListoEn") or 0) <= workspace:GetServerTimeNow() then
		enviar("GolpeBaston")
	end
end

local function companero()
	local ahora = workspace:GetServerTimeNow()
	if enCombate() then
		if (jugador:GetAttribute("OrdenCometaListaEn") or 0) <= ahora then
			enviar("Cometa")
		end
	end
end

local function escudoRevancha()
	return jugador:GetAttribute("EnCueva") and gui.Enabled and jugador:GetAttribute("Pedernal") == true
end

local function proteger()
	local ahora = workspace:GetServerTimeNow()
	if escudoRevancha() and (jugador:GetAttribute("EscudoHasta") or 0) <= ahora
		and (not enCombate() or (jugador:GetAttribute("EscudoCombateListoEn") or 0) <= ahora) then
		enviar("Escudo")
	end
end

Controles.ataque(function() return gui.Enabled and enCombate() end, rafaga)
Controles.escudoBreve(escudoRevancha, proteger)

local function vincular(nombre, responder, disponible, ...)
	ContextActionService:BindActionAtPriority(nombre, function(_, entrada)
		if jugador:GetAttribute("EnCueva") ~= true or UserInputService:GetFocusedTextBox() or jugador:GetAttribute("BitacoraAbierta") then
			return Enum.ContextActionResult.Pass
		end
		if jugador:GetAttribute("GeodaPresentando") then
			return Enum.ContextActionResult.Sink
		end
		if not disponible() then
			return Enum.ContextActionResult.Pass
		end
		if entrada == Enum.UserInputState.Begin then
			responder()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, ...)
end
vincular("GeodaBaston", rafaga, enCombate, Enum.KeyCode.ButtonX)
vincular("GeodaCompanero", companero, enCombate, Enum.KeyCode.C, Enum.KeyCode.ButtonY)
vincular("GeodaEscudoRevancha", proteger, escudoRevancha, Enum.KeyCode.R, Enum.KeyCode.ButtonL1)
local function plano(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function raizViva()
	local personaje = jugador.Character
	local humanoide = personaje and personaje:FindFirstChildOfClass("Humanoid")
	if humanoide and humanoide.Health > 0 then
		return personaje:FindFirstChild("HumanoidRootPart")
	end
	return nil
end

local function posiciones(root)
	local base = guardian.PrimaryPart
	if not root or not base then
		return false, false, false
	end
	local lado = plano(root.Position - base.Position)
	local frente = plano(guardian:GetPivot().LookVector)
	if frente.Magnitude > 0.1 then
		frente = frente.Unit
	end
	local espalda = lado.Magnitude <= 0.1 or frente:Dot(lado.Unit) <= LIMITE_DEL_FRENTE
	return lado.Magnitude >= DISTANCIA_COMETA_MINIMA and lado.Magnitude <= DISTANCIA_COMETA,
		(root.Position - cristal.Position).Magnitude <= DISTANCIA_CRISTAL,
		espalda
end

local transcurrido = 0
RunService.Heartbeat:Connect(function(dt)
	if not gui.Enabled then
		return
	end
	transcurrido += dt
	if transcurrido < 0.065 then
		return
	end
	transcurrido = 0
	local fase = cueva:GetAttribute("Fase") or "Inicio"
	local ataque = cueva:GetAttribute("EstadoGuardian")
	local mensaje = cueva:GetAttribute("Titulo")
	local combate = fase == "Combate"
	local furia = cueva:GetAttribute("ModoFuria") == true
	local nucleoExpuesto = furia and cueva:GetAttribute("NucleoExpuesto") == true
	local esSegunda = furia and cueva:GetAttribute("SegundaEmbestida") == true
	local pedernal = jugador:GetAttribute("Pedernal") == true
	local reloj = workspace:GetServerTimeNow()
	local listo = (jugador:GetAttribute("PulsoCuevaListoEn") or 0) <= reloj
	local aliadoListo = (jugador:GetAttribute("OrdenCometaListaEn") or 0) <= reloj
	local escudo = math.max(0, (jugador:GetAttribute("EscudoHasta") or 0) - reloj)
	local recargaEscudo = math.max(0, (jugador:GetAttribute("EscudoCombateListoEn") or 0) - reloj)
	local mando = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local tactil = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local root = raizViva()
	local cometaCerca, cristalCerca, detras = posiciones(root)
	local puedeLlamar = combate and ataque == "Aviso" and cometaCerca and aliadoListo
	local haciaCristal = root and plano(cristal.Position-root.Position)
	local apuntando = haciaCristal and (haciaCristal.Magnitude < .65 or root.CFrame.LookVector:Dot(haciaCristal.Unit) >= .34)
	local puedeGolpear = combate and ataque == "Expuesto" and cristalCerca and detras and apuntando and listo
	local distanciaPuerta = root and puerta.CFrame:PointToObjectSpace(root.Position)
	local juntoViento = distanciaPuerta and math.abs(distanciaPuerta.X) <= 10
		and math.abs(distanciaPuerta.Y) <= 6 and math.abs(distanciaPuerta.Z) <= 8
	local cruzado = distanciaPuerta and distanciaPuerta.X > 4
	local vidaMax = if furia then ConstantesCombate.VIDA_GUARDIAN_FURIA
		else cueva:GetAttribute("MaxVidaGuardian") or ConstantesCombate.VIDA_GUARDIAN_NORMAL
	local vida = math.clamp(cueva:GetAttribute("VidaGuardian") or vidaMax, 0, vidaMax)

	marcador.Enabled = combate and ataque == "Expuesto"
	marcador.Adornee = if nucleoExpuesto then guardian:FindFirstChild("ReflejoNucleo") or cristal else cristal
	anillo.Color = if puedeGolpear then MENTA elseif nucleoExpuesto then BERMELLON else AMATISTA
	actualizarTiempoFuria(furia and combate)

	local titulo = mensaje or "Cueva de la Geoda"
	local pista = cueva:GetAttribute("Pista") or ""
	local simbolo = "Geoda"
	if puedeLlamar then
		simbolo, titulo, pista = "Eco", "Llama a Cometa", "Distrae al Guardián o atrae su carga hacia la columna."
	elseif puedeGolpear then
		simbolo = "Baston"
		titulo = if nucleoExpuesto then "Golpea el núcleo" else "Golpea el cristal"
		pista = "Estás a su espalda. Ataca antes de que se cierre."
	elseif combate and (ataque == "PrepararBarrido" or ataque == "Barrido") then
		if escudo > 0 then
			simbolo, titulo, pista = "Escudo", "Pedernal te cubre", "El escudo detiene la hoja de cristal."
		elseif pedernal and recargaEscudo <= 0 then
			simbolo, titulo, pista = "Escudo", "¡Barrido de cristal!", "Usa el escudo o salta cuando la hoja llegue a tus pies."
		else
			simbolo, titulo, pista = "Salto", "¡Barrido de cristal!", "Observa el puño violeta. Salta la hoja o pasa detrás del Guardián."
		end
	elseif combate and ataque == "Aviso" then
		titulo, pista = "¡Va a cargar!", "Esquiva hacia un lado o llévalo a la columna agrietada."
	elseif combate and ataque == "Embestida" then
		titulo = if esSegunda then "¡Segunda embestida!" else "Sal de su trayectoria"
		pista = if esSegunda then "Apártate de la nueva trayectoria." else "Deja pasar la embestida y rodea al Guardián."
	elseif combate and ataque == "PrepararDobleEmbestida" then
		titulo, pista = "Mira su puño", "El Guardián gira para volver a cargar."
	elseif combate and ataque == "SigueACometa" then
		simbolo, titulo, pista = "Eco", "Persigue a Cometa", "Rodea al Guardián mientras se distrae."
	elseif combate and ataque == "Expuesto" then
		if not cristalCerca then
			titulo = if nucleoExpuesto then "Núcleo expuesto" else "Cristal expuesto"
			pista = if nucleoExpuesto then "Acércate a la marca roja en su espalda." else "Acércate a la marca violeta en su espalda."
		elseif not detras then
			titulo = "Rodéalo"
			pista = if nucleoExpuesto then "El núcleo queda al alcance desde su espalda." else "El cristal se abre por la espalda."
		elseif not apuntando then
			titulo = if nucleoExpuesto then "Apunta al núcleo" else "Apunta al cristal"
			pista = "Gira hacia la abertura para conectar el golpe."
		else
			simbolo, titulo, pista = "Baston", "Recupera el bastón", "Mantente cerca para poder golpear."
		end
	elseif combate and ataque == "Recupera" and mensaje == "¡Golpe al cristal!" then
		titulo, pista = "Armadura fracturada", "Toma distancia antes de la siguiente carga."
	elseif combate and mensaje == "El bastón chocó con la armadura" then
		titulo, pista = "El golpe rebotó", "Distráelo para descubrir el cristal de su espalda."
	elseif combate and ataque == "Acecha" then
		titulo, pista = "Atrae al Guardián", "Coloca la columna entre su carga y tu siguiente paso."
	elseif fase == "Salida" then
		if cruzado then
			titulo = if cueva:GetAttribute("SelloEncendido") then "Sello de Rebote encendido" else "Mirador de la Geoda"
			pista = "Sigue el camino y enciende la baliza."
		elseif juntoViento and escudo > 0 then
			simbolo, titulo, pista = "Escudo", "Escudo activo", "Cruza ahora el pasadizo azul."
		else
			simbolo, titulo, pista = "Viento", "Pasadizo de viento", "Sigue la luz azul y levanta el escudo al acercarte."
		end
	end
	local mostrarVida = combate or fase == "Gana"
	barraJefe.Visible = mostrarVida
	if mostrarVida then
		nombreJefe.Text = if furia then "Furia de Cristal" else "Guardián de la Geoda"
		hpJefe.Text = ("%d/%d HP"):format(vida, vidaMax)
		local espacioReloj = if furia and combate then 64 else 0
		nombreJefe.Size = UDim2.new(1, -110 - espacioReloj, 0, 16)
		hpJefe.Position = UDim2.new(1, -90 - espacioReloj, 0, 5)
		carril.Size = UDim2.new(1, -24 - espacioReloj, 0, 7)
		local cantidad = math.ceil(vidaMax / tramoHP)
		for i, relleno in rellenos do
			local tramo = relleno.Parent
			tramo.Visible = i <= cantidad
			tramo.Size = UDim2.new(1 / cantidad, -segmentos.Padding.Offset * (cantidad - 1) / cantidad, 1, 0)
			relleno.Size = UDim2.fromScale(math.clamp(vida / tramoHP - (i - 1), 0, 1), 1)
		end
	end
	objetivo:actualizar(simbolo, titulo, pista)

	local lista = {}
	if combate then
		local recarga = math.max(0, (jugador:GetAttribute("PulsoCuevaListoEn") or 0) - reloj)
		table.insert(lista, {icono = "Baston", texto = if listo then "Golpear" else "Recargando",
			tecla = if tactil then "" elseif mando then "X" else "M1", activar = rafaga,
			progreso = if recarga > 0 then math.clamp(1 - recarga / .83, 0, 1) else nil})
		if ataque == "Aviso" and cometaCerca then
			table.insert(lista, {icono = "Eco", texto = if aliadoListo then "Llamar" else "Recargando",
				tecla = if tactil then "" elseif mando then "Y" else "C", activar = companero})
		end
	end
	if pedernal and (combate or fase == "Salida" or juntoViento) then
		local texto = if escudo > 0 then "Protegido" elseif recargaEscudo > 0 then ("%.1f s"):format(recargaEscudo) else "Escudo"
		table.insert(lista, {icono = "Escudo", texto = texto, activar = proteger,
			tecla = if tactil then "" elseif mando then "L1" else "M2"})
	end
	acciones:actualizar(lista)
	acciones:visible(#lista > 0)
end)
