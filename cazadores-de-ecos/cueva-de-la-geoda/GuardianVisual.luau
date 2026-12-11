-- S8-H3 v2
-- S8-H3 v1
-- S8-H1 v1
-- S6-2 v1
-- Poses del modelo de piedra y efectos dirigidos. El servidor decide los impactos.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Visual = {}
Visual.__index = Visual

local clips = {
	Idle = { duracion = 2, bucle = true },
	Embestida = { duracion = 2.50, ataque = 1.40, recuperacion = 1.85 },
	Barrido = { duracion = 2.08, ataque = .95, recuperacion = 1.53 },
}

local function cargarPistas(golem, catalogo)
	local controlador = golem:FindFirstChildOfClass("AnimationController") or Instance.new("AnimationController")
	controlador.Parent = golem
	local animador = controlador:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animador.Parent = controlador

	local pistas = {}
	for nombre, clip in clips do
		local id = catalogo[nombre]
		if type(id) == "string" and id:match("^%d+$") then id = "rbxassetid://" .. id end
		if type(id) == "string" and id:match("^rbxassetid://%d+$") then
			local animacion = Instance.new("Animation")
			animacion.Name, animacion.AnimationId = nombre, id
			animacion.Parent = animador
			local ok, pista = pcall(animador.LoadAnimation, animador, animacion)
			if ok then
				pista.Priority = if clip.bucle then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Action
				pista.Looped = clip.bucle == true
				pistas[nombre] = pista
			else
				warn("[Guardian] No se pudo cargar " .. nombre .. ": " .. tostring(pista))
			end
		end
	end
	return pistas
end

local ORO = Color3.fromRGB(255, 191, 99)
local VIOLETA = Color3.fromRGB(202, 149, 255)
local MENTA = Color3.fromRGB(128, 251, 223)
local HIELO = Color3.fromRGB(225, 255, 250)
local ARCILLA = Color3.fromRGB(92, 84, 107)
local rad = math.rad
local brazos = { Hombro = true, Brazo = true, ["Puño"] = true, ["Veta del hombro"] = true }
local cabeza = { Cabeza = true, Cejas = true, ["Mandíbula"] = true, Ojo = true }

local CORAL = Color3.fromRGB(255, 116, 96)
local NARANJA = Color3.fromRGB(255, 159, 52)
local ROJO = Color3.fromRGB(255, 48, 58)

function Visual:sonar(padre, nombre, archivo, velocidad, duracion)
	local sonido = Instance.new("Sound")
	sonido.Name = nombre
	sonido.SoundId = "rbxasset://sounds/" .. archivo
	sonido.Volume, sonido.PlaybackSpeed = .35, velocidad
	sonido.RollOffMinDistance, sonido.RollOffMaxDistance = 10, 70
	sonido.PlaybackRegionsEnabled = true
	sonido.PlaybackRegion = NumberRange.new(0, velocidad * duracion)
	sonido.Parent = padre
	sonido:Play()
	task.delay(duracion, function()
		if sonido.Parent then sonido:Stop() end
	end)
	Debris:AddItem(sonido, duracion + .2)
end

function Visual:auraActiva(activa, furia)
	local reposo = if furia then .65 else .85
	if self.aura.Enabled == activa and self.reposoAura == reposo then return end
	self.inicioPulsoAura = nil
	self.reposoAura = reposo
	self.aura.FillTransparency = reposo
	self.aura.Enabled = activa
end

function Visual:pulsarAura(tiempo)
	if not self.aura.Enabled then return end
	self.aura.FillTransparency = self.reposoAura
	self.inicioPulsoAura = tiempo
end

function Visual:actualizarAura(tiempo)
	if self.pistas and not self.pistaActiva and self.estado == "Acecha"
		and self.pistas.Idle and self.pistas.Idle.Length > 0 then
		self:cambiarEstado("Acecha")
	end
	local inicio = self.inicioPulsoAura
	if not inicio then return end
	local edad = tiempo - inicio
	if edad >= .40 - 1e-6 then
		self.inicioPulsoAura = nil
		self.aura.FillTransparency = self.reposoAura
		return
	end
	local progreso = math.clamp(1 - math.abs(edad - .20) / .20, 0, 1)
	local intensidad = TweenService:GetValue(progreso, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	self.aura.FillTransparency = self.reposoAura - .20 * intensidad
end

function Visual:carril(base, frente, distancia, ancho, duracion)
	local centro = base + frente * (distancia / 2)
	local linea = self.parte(self.efectos, "LineaDeEmbestida", Vector3.new(ancho * .88, .08, distancia),
		CFrame.lookAt(centro, centro + frente), CORAL)
	linea.Transparency = .70
	TweenService:Create(linea, TweenInfo.new(duracion, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{Size = Vector3.new(ancho, .10, distancia), Transparency = .24}):Play()
	TweenService:Create(linea, TweenInfo.new(duracion / 6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 5, true),
		{Color = NARANJA}):Play()
	for _, lado in {-1, 1} do
		local borde = Instance.new("Attachment")
		borde.Name = if lado < 0 then "PolvoIzquierdo" else "PolvoDerecho"
		borde.Position = Vector3.new(lado * ancho * .42, .12, distancia * .23)
		borde.Parent = linea
		local polvo = Instance.new("ParticleEmitter")
		polvo.Texture = "rbxasset://textures/particles/smoke_main.dds"
		polvo.Color = ColorSequence.new(Color3.fromRGB(209, 166, 143), CORAL)
		polvo.Rate = 0
		polvo.Lifetime = NumberRange.new(.32, .54)
		polvo.Speed = NumberRange.new(2, 6)
		polvo.Size = NumberSequence.new(.55, 1.7)
		polvo.SpreadAngle = Vector2.new(45, 75)
		polvo.Transparency = NumberSequence.new(.48, 1)
		polvo.Parent = borde
		polvo:Emit(13)
	end
	self:sonar(linea, "RugidoEmbestida", "impact_explosion_03.mp3", .60, .6)
	return linea
end

function Visual:sectorBarrido(piso, radio, duracion)
	local grupo = Instance.new("Folder")
	grupo.Name = "SectorDelBarrido"
	local base = self.guardian:GetPivot()
	local centro = Vector3.new(base.X, piso + .04, base.Z)
	local function tramo(a, b)
		local p = self.parte(grupo, "Trazo", Vector3.new(.34, .065, (b-a).Magnitude),
			CFrame.lookAt((a+b)/2,b), Color3.fromRGB(133, 88, 223))
		p.Transparency = .67
		TweenService:Create(p, TweenInfo.new(duracion, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{Color = VIOLETA, Transparency = .38}):Play()
		return p
	end
	local margen = self.margenBarrido
	local pasosExtra = margen / self.recorridoBarrido
	local anterior = centro + self.direccionBarrido(base, -pasosExtra) * radio
	local radioInicial = tramo(centro, anterior)
	for i = 1, 12 do
		local progreso = i / 12 * (1 + pasosExtra * 2) - pasosExtra
		local punto = centro + self.direccionBarrido(base, progreso) * radio
		tramo(anterior, punto)
		anterior = punto
	end
	tramo(anterior, centro)
	grupo.Parent = self.efectos
	self:sonar(radioInicial, "CorteBarrido", "action_falling.ogg", 1.7, .34)
	return grupo
end

function Visual:encenderSector(sector)
	for _, trazo in sector:GetChildren() do
		trazo.Color, trazo.Transparency = VIOLETA, .24
	end
end

function Visual:avisarSegunda(base)
	for i = 1, 8 do
		local angulo = i * math.pi / 4
		local salida = Vector3.new(math.cos(angulo), 0, math.sin(angulo))
		local medida = Vector3.new(.14, .27, .14)
		local p = self.parte(self.efectos, "ChispaSegundaEmbestida", medida, CFrame.new(base + salida * 1.1), ROJO)
		if i == 1 then self:sonar(p, "RugidoSegundo", "impact_explosion_03.mp3", .85, .2) end
		TweenService:Create(p, TweenInfo.new(.25),
			{Size = medida * 3, Position = p.Position + salida * 2.5 + Vector3.yAxis * .65, Transparency = 1}):Play()
		Debris:AddItem(p, .28)
	end
end

function Visual:girarSegunda(posicion, inicial, destino, progreso)
	local giro = TweenService:GetValue(math.min(progreso * 2, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local frente = CFrame.fromAxisAngle(Vector3.yAxis, math.pi * giro):VectorToWorldSpace(inicial)
	if progreso > .5 then
		local ajuste = math.atan2(frente:Cross(destino).Y, frente:Dot(destino))
		frente = CFrame.fromAxisAngle(Vector3.yAxis, ajuste * (progreso * 2 - 1)):VectorToWorldSpace(frente)
	end
	self.guardian:PivotTo(CFrame.lookAt(posicion, posicion + frente))
end

local function segmento(a, b)
	return CFrame.lookAt((a + b) / 2, b)
end

function Visual.new(guardian, efectos, parte, catalogo)
	local self = setmetatable({ guardian = guardian, efectos = efectos, parte = parte, juntas = {} }, Visual)
	local aura = Instance.new("Highlight")
	aura.Name, aura.Adornee = "AuraFuria", guardian
	aura.FillColor, aura.OutlineColor = Color3.fromRGB(180, 32, 49), CORAL
	aura.FillTransparency, aura.OutlineTransparency = .85, .55
	aura.DepthMode, aura.Enabled = Enum.HighlightDepthMode.Occluded, false
	aura.Parent = guardian
	self.aura = aura
	local base = guardian:GetPivot()
	for _, pieza in guardian:GetChildren() do
		local esPuno = string.sub(pieza.Name, 1, 2) == "Pu"
		local esBrazo = brazos[pieza.Name] or esPuno
		local esCabeza = cabeza[pieza.Name] or string.sub(pieza.Name, 1, 4) == "Mand"
		if pieza:IsA("BasePart") and (esBrazo or esCabeza) then
			local reposo = base:ToObjectSpace(pieza.CFrame)
			local lado = math.sign(reposo.X)
			local pivote = if esBrazo then Vector3.new(lado * 3.15, 1.2, 0) else Vector3.new(0, 1.95, -0.2)
			local centro = CFrame.new(pivote)
			table.insert(self.juntas, {pieza = pieza, centro = centro, offset = centro:Inverse() * reposo, lado = lado,
				brazo = esBrazo, ojo = pieza.Name == "Ojo" and pieza.Color or nil})
			if esPuno and lado > 0 then
				self.puno = pieza
			end
		end
	end
	local columna = Instance.new("Model")
	columna.Name = "ColumnaAgrietada"
	columna.Parent = efectos
	self.centroColumna = Vector3.new(305, 20.08, -67.5)
	local pie = CFrame.new(self.centroColumna) * CFrame.Angles(0, rad(14), 0)
	for i, nivel in ipairs({
		{Vector3.new(4.2, 1.1, 3.8), CFrame.new(0, 0.55, 0)},
		{Vector3.new(2.9, 5.7, 2.65), CFrame.new(0, 3.85, 0)},
		{Vector3.new(3.3, 1.05, 2.95), CFrame.new(-0.23, 7.1, 0) * CFrame.Angles(0, 0, rad(7))},
	}) do
		local roca = parte(columna, "Estrato" .. i, nivel[1], pie * nivel[2], ARCILLA)
		roca.Material = Enum.Material.Slate
	end
	for _, cara in {-1, 1} do
		local puntos = {Vector3.new(-0.72, 6.7, cara * 1.34), Vector3.new(0.33, 4.9, cara * 1.34),
			Vector3.new(-0.56, 3.8, cara * 1.34), Vector3.new(0.35, 1.08, cara * 1.34)}
		for i = 2, #puntos do
			local anterior, punto = puntos[i - 1], puntos[i]
			local a, b = pie * anterior, pie * punto
			parte(columna, "Grieta", Vector3.new(0.17, 0.14, (b-a).Magnitude), segmento(a,b), ORO)
			a = pie * Vector3.new(cara * 1.46, anterior.Y, anterior.X)
			b = pie * Vector3.new(cara * 1.46, punto.Y, punto.X)
			parte(columna, "Grieta", Vector3.new(0.17, 0.14, (b-a).Magnitude), segmento(a,b), ORO)
		end
	end
	self.columna = columna
	self.filo = parte(efectos, "FiloDelBarrido", Vector3.one, CFrame.new(), VIOLETA)
	self.filo.Transparency = 1
	local rastroA = Instance.new("Attachment")
	local rastroB = Instance.new("Attachment")
	rastroA.Parent = self.filo
	rastroB.Parent = self.filo
	local rastro = Instance.new("Trail")
	rastro.Attachment0, rastro.Attachment1 = rastroA, rastroB
	rastro.Color = ColorSequence.new(VIOLETA, Color3.fromRGB(117, 91, 230))
	rastro.Transparency = NumberSequence.new(0.35, 1)
	rastro.Lifetime = 0.22
	rastro.LightEmission = 0.9
	rastro.Enabled = false
	rastro.Parent = self.filo
	self.rastro, self.rastroA, self.rastroB = rastro, rastroA, rastroB
	-- S8-H3 v3: el rig es el cuerpo visible; Guardian conserva el pivote de combate.
	local golem = guardian:FindFirstChild("GolemAnimado")
	if golem and golem:IsA("Model") and golem:FindFirstChildWhichIsA("Bone", true) then
		for _, pieza in golem:GetDescendants() do
			if pieza:IsA("BasePart") then
				pieza.Anchored, pieza.CanCollide, pieza.CanTouch, pieza.CanQuery = true, false, false, false
			end
		end
		for _, pieza in guardian:GetChildren() do
			if pieza:IsA("BasePart") then
				pieza.Transparency = 1
				pieza.CastShadow = false
			end
		end

		local pecho = golem:FindFirstChild("Pecho", true)
		local cabezaRig = golem:FindFirstChild("Cabeza", true)
		local mano = golem:FindFirstChild("Mano.R", true)
		if pecho and pecho:IsA("Bone") then
			local centro = base:PointToObjectSpace(pecho.WorldPosition)
			guardian.Pecho.CFrame = base * CFrame.new(centro.X, centro.Y, -1.78)
			-- Punto estable en la espalda para que HUD y servidor apunten al mismo sitio.
			guardian.CristalEspalda.CFrame = base * CFrame.new(centro.X, centro.Y, 2.19)
		end
		self.cabezaRig = if cabezaRig and cabezaRig:IsA("Bone") then cabezaRig else nil
		self.manoRig = if mano and mano:IsA("Bone") then mano else nil
		if self.cabezaRig then guardian.Cabeza.Position = self.cabezaRig.WorldPosition end
		table.clear(self.juntas)
		aura.Adornee = golem
		if catalogo then self.pistas = cargarPistas(golem, catalogo) end
	end
	return self
end

-- El reloj de combate decide cuándo se entra en cada tramo del clip.
function Visual:cambiarEstado(estado, duracion)
	if not self.pistas then return end
	local nombre, desde, hasta
	if estado == "Acecha" then
		nombre = "Idle"
	elseif estado == "Aviso" or estado == "PrepararDobleEmbestida" then
		nombre, desde, hasta = "Embestida", 0, clips.Embestida.ataque
		if estado == "PrepararDobleEmbestida" then desde = hasta - duracion end
	elseif estado == "PrepararBarrido" then
		nombre, desde, hasta = "Barrido", 0, clips.Barrido.ataque
	elseif estado == "Embestida" or estado == "Barrido" then
		nombre = estado
		desde, hasta = clips[nombre].ataque, clips[nombre].recuperacion
	elseif estado == "Recupera" and (self.estado == "Embestida" or self.estado == "Barrido") and duracion then
		nombre = self.estado
		desde, hasta = clips[nombre].recuperacion, clips[nombre].duracion
	end
	self.estado = estado
	local pista = nombre and self.pistas[nombre]
	if pista and pista.Length <= 0 then pista = nil end
	if self.pistaActiva and self.pistaActiva ~= pista then self.pistaActiva:Stop(.07) end
	self.pistaActiva = pista

	if not pista then return end
	local clip = clips[nombre]
	local escala = pista.Length / clip.duracion
	local velocidad = if duracion and desde and hasta then (hasta - desde) * escala / duracion else escala
	if not pista.IsPlaying then pista:Play(.07, 1, velocidad) else pista:AdjustSpeed(velocidad) end
	if desde then pista.TimePosition = desde * escala end
end

function Visual:esquirlas(punto, color)
	for i = 1, 7 do
		local angulo = i * math.pi * 2 / 7
		local salida = Vector3.new(math.cos(angulo), 0.65 + (i % 3) * 0.24, math.sin(angulo)).Unit
		local inicio = punto + salida * 0.38
		local final = inicio + salida * (2.2 + i % 3)
		local p = self.parte(self.efectos, "Esquirla", Vector3.new(0.22, 0.33, 0.82),
			CFrame.lookAt(inicio, final), color)
		TweenService:Create(p, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{CFrame = p.CFrame + (final - inicio), Transparency = 1}):Play()
		Debris:AddItem(p, 0.42)
	end
end

function Visual:mostrarColumna(visible)
	for _, pieza in self.columna:GetChildren() do
		pieza.Transparency = if visible then 0 else 1
		if pieza.Material == Enum.Material.Slate then
			pieza.CanCollide = visible
			pieza.CanQuery = visible
		end
	end
	if not visible then
		self:esquirlas(self.centroColumna + Vector3.yAxis * 4, ORO)
	end
end

function Visual:rafaga(origen, destino)
	local distancia = (destino - origen).Magnitude
	if distancia < 0.15 then return end
	local marco = CFrame.lookAt(origen, destino)
	for i = -1, 1 do
		local inicio = origen + marco.RightVector * i * 0.65
		local fin = destino + marco.RightVector * i * 0.13
		local flecha = self.parte(self.efectos, "LanzaDeViento", Vector3.new(0.22, 0.38, math.min(3.5, distancia * 0.55)),
			CFrame.lookAt(inicio, fin), if i == 0 then HIELO else MENTA)
		TweenService:Create(flecha, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{CFrame = CFrame.lookAt(fin, fin + marco.LookVector), Transparency = 1}):Play()
		Debris:AddItem(flecha, 0.21)
	end
end

-- El mismo arco horizontal se usa para buscar impactos y dibujar la hoja.
Visual.inicioBarrido = 79
Visual.recorridoBarrido = 177
Visual.margenBarrido = 10
function Visual.direccionBarrido(base, progreso)
	local angulo = rad(Visual.inicioBarrido - Visual.recorridoBarrido * progreso)
	return base.LookVector * math.cos(angulo) + base.RightVector * math.sin(angulo)
end

function Visual:pose(estado, progreso)
	local base = self.guardian:GetPivot()
	local elevacion, torsion, mirada, inclinacion = 0, 0, 0, 0
	local despertar = 0
	if estado == "Presentacion" then
		despertar = math.clamp((progreso - 0.06) / 0.40, 0, 1)
		local levanta = math.clamp(progreso / 0.52, 0, 1)
		local planta = math.clamp((progreso - 0.55) / 0.13, 0, 1)
		elevacion, inclinacion = 80 * levanta * (1 - planta), (1 - progreso) * 25
	elseif estado == "Aviso" or estado == "Embestida" then
		elevacion, inclinacion = -26 * progreso, 24 * progreso
	elseif estado == "PrepararBarrido" then
		elevacion, torsion, mirada = 39 * progreso, -72 * progreso, -20 * progreso
	elseif estado == "Barrido" then
		elevacion, torsion, mirada = 39, -72 + 145 * progreso, -20 + 48 * progreso
	elseif estado == "Expuesto" or estado == "SigueACometa" then
		inclinacion, elevacion = 25, -17
	end
	for _, j in self.juntas do
		local rotacion
		if j.brazo then
			if estado == "Presentacion" and j.lado < 0 then
				rotacion = CFrame.Angles(rad(elevacion * 0.25), 0, rad(-11 * elevacion / 80))
			elseif (estado == "PrepararBarrido" or estado == "Barrido") and j.lado < 0 then
				rotacion = CFrame.Angles(rad(-15), 0, rad(-8))
			else
				rotacion = CFrame.Angles(0, rad(torsion), 0) * CFrame.Angles(rad(elevacion), 0, rad(j.lado * elevacion * 0.58))
			end
		else
			rotacion = CFrame.Angles(rad(inclinacion), rad(mirada), 0)
		end
		j.pieza.CFrame = base * j.centro * rotacion * j.offset
		if j.ojo then
			j.pieza.Color = if estado == "Presentacion" then Color3.fromRGB(49, 39, 41):Lerp(j.ojo, despertar) else j.ojo
		end
	end
	if self.cabezaRig then self.guardian.Cabeza.Position = self.cabezaRig.TransformedWorldCFrame.Position end
	local preparando, barriendo = estado == "PrepararBarrido", estado == "Barrido"
	if preparando or barriendo then
		local direccion = Visual.direccionBarrido(base, if preparando then 0 else progreso)
		local punta = base.Position + direccion * (if preparando then 4.7 + 5.8 * progreso else 10.5) - Vector3.yAxis * 2.1
		local origen = if self.manoRig then self.manoRig.TransformedWorldCFrame.Position else self.puno.Position
		local largo = math.max((punta - origen).Magnitude, 0.1)
		self.filo.Size = Vector3.new(0.58, 0.48, largo)
		self.filo.CFrame = segmento(origen, punta)
		self.filo.Transparency = if preparando then 0.50 - progreso * 0.28 else 0.04
		self.rastroA.Position, self.rastroB.Position = Vector3.new(0,0,largo/2), Vector3.new(0,0,-largo/2)
		self.rastro.Enabled = barriendo
	else
		self.filo.Transparency = 1
		self.rastro.Enabled = false
	end
end

return Visual
