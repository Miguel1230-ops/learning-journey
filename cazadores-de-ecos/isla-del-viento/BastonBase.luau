-- S6-1 v1
-- El servidor anima el mismo bastón que ven el atacante y los demás jugadores.
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local BastonBase = {}
local equipados = {}
local impactosPorHilo = {}
local rad = math.rad

local function pieza(modelo, nombre, medida, marco, material, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = nombre, medida, marco
	p.Material, p.Color = material, color
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
	p.Parent = modelo
	return p
end

local function crearEstela(mango, configuracion)
	local raiz, punta = Instance.new("Attachment"), Instance.new("Attachment")
	raiz.Position, punta.Position = Vector3.new(0, .6, 0), Vector3.new(0, configuracion.punta, 0)
	raiz.Parent, punta.Parent = mango, mango

	local estela = Instance.new("Trail")
	estela.Attachment0, estela.Attachment1 = raiz, punta
	estela.Enabled, estela.FaceCamera, estela.LightEmission = false, true, configuracion.emision
	estela.Lifetime, estela.MinLength = configuracion.duracion, .025
	estela.Color, estela.Transparency = configuracion.color, configuracion.transparencia
	if configuracion.ancho then estela.WidthScale = configuracion.ancho end
	estela.Parent = mango
	return estela
end

local function crearAura(geoda, configuracion)
	local aura = Instance.new("ParticleEmitter")
	aura.Name = "Aura"
	aura.Color = configuracion.color
	aura.Texture = configuracion.textura
	aura.LightEmission = .8
	aura.Rate = configuracion.ritmoMinimo
	aura.Lifetime = NumberRange.new(.35, .55)
	aura.Speed = NumberRange.new(.5, 1.35)
	aura.SpreadAngle = Vector2.new(160, 160)
	aura.Rotation = NumberRange.new(-175, 175)
	aura.Acceleration = Vector3.new(0, 1.7, 0)
	aura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, .14),
		NumberSequenceKeypoint.new(.25, .48, .12),
		NumberSequenceKeypoint.new(1, 0),
	})
	aura.Transparency = NumberSequence.new(.15, 1)
	aura.Parent = geoda
	return aura, TweenService:Create(aura, TweenInfo.new(
		configuracion.periodo, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true
	), {Rate = configuracion.ritmoMaximo})
end

function BastonBase.equipar(personaje, configuracion)
	if not personaje then return nil end
	local anterior = equipados[personaje]
	if anterior then
		if anterior.modelo.Parent == personaje and (anterior.configuracion == configuracion or anterior.enGolpe) then
			return anterior
		end
		BastonBase.quitar(personaje)
	end

	local mano = personaje:FindFirstChild("RightHand") or personaje:FindFirstChild("Right Arm")
	local torso = personaje:FindFirstChild("UpperTorso") or personaje:FindFirstChild("Torso")
	local humanoide = personaje:FindFirstChildOfClass("Humanoid")
	if not mano or not torso or (humanoide and humanoide.Health <= 0) then return nil end

	local modelo = Instance.new("Model")
	modelo.Name = configuracion.nombre
	local agarre = CFrame.new(0, if mano.Name == "Right Arm" then -0.94 else -0.14, -0.15)
		* CFrame.Angles(rad(-17), 0, rad(-11))
	local mango
	local function crearAsta(medida, color)
		mango = pieza(modelo, "Asta", medida, mano.CFrame * agarre, Enum.Material.Wood, color)
		modelo.PrimaryPart = mango
	end
	local function tallar(nombre, medida, offset, material, color)
		local p = pieza(modelo, nombre, medida, mango.CFrame * offset, material, color)
		local union = Instance.new("WeldConstraint")
		union.Part0, union.Part1, union.Parent = mango, p, p
		return p
	end
	local geoda = configuracion.geometria(crearAsta, tallar, configuracion.colores)
	local estela = crearEstela(mango, configuracion.estela)
	local luz = Instance.new("PointLight")
	luz.Color, luz.Brightness, luz.Range = configuracion.colores.luz, 0, 9
	luz.Parent = geoda
	local aura, pulso
	if configuracion.aura then aura, pulso = crearAura(geoda, configuracion.aura) end

	local grip = Instance.new("Motor6D")
	grip.Name, grip.Part0, grip.Part1, grip.C0, grip.Parent = "Empuñadura", mano, mango, agarre, mango
	local hombro = personaje:FindFirstChild("RightShoulder", true) or torso:FindFirstChild("Right Shoulder")
	local cintura = personaje:FindFirstChild("Waist", true)
	local e = {
		modelo = modelo, mango = mango, estela = estela, juntas = {}, orden = 0,
		configuracion = configuracion, conexiones = {},
		geoda = geoda, luz = luz, aura = aura, pulso = pulso,
	}
	for i, j in {grip, hombro, cintura} do
		if j and j:IsA("Motor6D") then e.juntas[i] = {motor = j, base = j.C0} end
	end
	equipados[personaje] = e

	local function limpiar()
		if equipados[personaje] ~= e then return end
		equipados[personaje] = nil
		e.estiloPendiente = nil
		for _, conexion in e.conexiones do
			conexion:Disconnect()
		end
		table.clear(e.conexiones)
		if e.pulsoImpacto then e.pulsoImpacto:Cancel() end
		if pulso then
			pulso:Cancel()
			pulso:Destroy()
		end
		for _, j in e.juntas do
			if j.tween then j.tween:Cancel() end
			if j.motor.Parent then j.motor.C0 = j.base end
		end
	end
	e.limpiar = limpiar
	table.insert(e.conexiones, modelo.Destroying:Once(limpiar))
	if humanoide then
		e.muerte = humanoide.Died:Once(function()
			if equipados[personaje] == e then BastonBase.quitar(personaje) end
		end)
		table.insert(e.conexiones, e.muerte)
	end
	modelo.Parent = personaje
	if pulso then pulso:Play() end
	return e
end

function BastonBase.quitar(personaje)
	local e = personaje and equipados[personaje]
	if e then
		e.limpiar()
		e.modelo:Destroy()
	end
end

function BastonBase.enArco(root, punto, alcance)
	local d = punto - root.Position
	if d.Magnitude > alcance or math.abs(d.Y) > 5.5 then return false end
	local plano = Vector3.new(d.X, 0, d.Z)
	local frente = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return plano.Magnitude < .65 or (frente.Magnitude > .01 and frente.Unit:Dot(plano.Unit) >= .34)
end

local function postura(e, duracion, giros)
	for i, j in e.juntas do
		if not j.motor.Parent then continue end
		if j.tween then j.tween:Cancel() end
		local r = giros[i] or CFrame.identity
		local destino = CFrame.new(j.base.Position) * r * j.base.Rotation
		j.tween = TweenService:Create(j.motor, TweenInfo.new(duracion, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {C0 = destino})
		j.tween:Play()
	end
end

local function sonido(padre, nombre, archivo, volumen, velocidad)
	local s = Instance.new("Sound")
	s.Name, s.SoundId = nombre, "rbxasset://sounds/" .. archivo
	s.Volume, s.PlaybackSpeed, s.RollOffMaxDistance = volumen, velocidad, 56
	s.Parent = padre
	Debris:AddItem(s, 1.5)
	return s
end

local function orientarEjeX(punto, direccion)
	local arriba = if math.abs(direccion.Y) > .98 then Vector3.zAxis else Vector3.yAxis
	local ejeZ = direccion:Cross(arriba).Unit
	return CFrame.fromMatrix(punto, direccion, ejeZ:Cross(direccion), ejeZ)
end

local function onda(e, root)
	local frente = root.CFrame.LookVector
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = e.geoda, e.geoda
	local punto = e.geoda.Position
	local destino = punto + frente * 3
	local tangenteInicio = (frente + root.CFrame.RightVector * .75 + Vector3.yAxis * .45).Unit
	local tangenteFin = (frente - root.CFrame.RightVector * .75 - Vector3.yAxis * .45).Unit
	a.WorldCFrame = orientarEjeX(punto, tangenteInicio)
	b.WorldCFrame = orientarEjeX(destino, tangenteFin)
	local arco = Instance.new("Beam")
	arco.Name = "OndaResonancia"
	arco.Attachment0, arco.Attachment1 = a, b
	arco.Width0, arco.Width1 = .3, e.configuracion.golpe.ancho
	arco.CurveSize0, arco.CurveSize1 = 1.7, 1.7
	arco.FaceCamera, arco.LightEmission, arco.LightInfluence = true, .8, 0
	arco.Color = ColorSequence.new(table.unpack(e.configuracion.golpe.colores))
	arco.Transparency = NumberSequence.new(.08, .28)
	arco.Parent = a
	Debris:AddItem(a, .15)
	Debris:AddItem(b, .15)
end

local function pulsarAura(e)
	if not e.aura or e.aura.Parent ~= e.geoda then return end
	if e.pulsoImpacto then e.pulsoImpacto:Cancel() end
	e.pulso:Pause()
	local base = e.aura.Rate
	local pulso = TweenService:Create(e.aura, TweenInfo.new(.20, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true),
		{Rate = e.configuracion.aura.ritmoMaximo + 22})
	e.pulsoImpacto = pulso
	pulso.Completed:Once(function(estado)
		if estado == Enum.PlaybackState.Completed and e.pulsoImpacto == pulso then
			e.pulsoImpacto = nil
			e.aura.Rate = base
			e.pulso:Play()
		end
		pulso:Destroy()
	end)
	pulso:Play()
end

function BastonBase.golpear(root, impacto, guardar)
	local personaje = root.Parent
	local e = personaje and equipados[personaje]
	if not e then return end
	e.orden += 1
	e.enGolpe = true
	local orden = e.orden
	local function ultimoGolpe()
		return equipados[personaje] == e and e.orden == orden
	end
	local function vigente()
		if not ultimoGolpe() or e.modelo.Parent ~= personaje or root.Parent ~= personaje then return false end
		local h = personaje:FindFirstChildOfClass("Humanoid")
		return h and h.Health > 0
	end
	local ajustes = e.configuracion.golpe
	e.luz.Brightness, e.geoda.Transparency = 0, 0
	TweenService:Create(e.luz, TweenInfo.new(.11), {Brightness = 2}):Play()
	TweenService:Create(e.geoda, TweenInfo.new(.11), {Transparency = .3}):Play()
	local nota = sonido(e.geoda, "PreparacionResonancia", "volume_slider.ogg", .25, ajustes.nota)
	nota:Play()
	postura(e, .11, {CFrame.Angles(rad(-52), 0, rad(-38)), CFrame.Angles(rad(73), rad(-33), rad(41)), CFrame.Angles(0, rad(-21), 0)})
	task.delay(.11, function()
		if nota.Parent then nota:Stop() end
		if not vigente() then return end
		TweenService:Create(e.luz, TweenInfo.new(.09), {Brightness = 0}):Play()
		TweenService:Create(e.geoda, TweenInfo.new(.09), {Transparency = 0}):Play()
		onda(e, root)
		e.estela.Enabled = true
		postura(e, .16, {CFrame.Angles(rad(-76), 0, rad(43)), CFrame.Angles(rad(89), rad(64), rad(-23)), CFrame.Angles(0, rad(30), rad(-5))})
	end)
	task.delay(.20, function()
		if not vigente() then return end
		local hilo = coroutine.running()
		-- El callback resuelve el contacto en este mismo hilo.
		local golpe = {equipo = e, frente = root.CFrame.LookVector, conecto = false}
		impactosPorHilo[hilo] = golpe
		local ok, fallo = pcall(impacto)
		impactosPorHilo[hilo] = nil
		if not ok then error(fallo, 0) end
		if not golpe.conecto and vigente() then
			sonido(e.geoda, "BarridoResonancia", "action_falling.ogg", .26, ajustes.barrido):Play()
		end
	end)
	task.delay(.30, function()
		if not vigente() then return end
		e.estela.Enabled = false
		postura(e, .24, {})
	end)
	task.delay(if guardar then 1.3 else .54, function()
		if not ultimoGolpe() then return end
		local debeGuardar = guardar and vigente() and guardar()
		if not ultimoGolpe() then return end

		e.enGolpe = false
		local aplicarEstilo = e.estiloPendiente
		e.estiloPendiente = nil
		if not vigente() then return end
		if debeGuardar then
			BastonBase.quitar(personaje)
		elseif aplicarEstilo then
			aplicarEstilo()
		end
	end)
end

local function anillo(padre, eje, color)
	local aro = pieza(padre, "AnilloResonancia", Vector3.new(.04, 1, 1),
		padre.CFrame * eje, Enum.Material.Neon, color)
	aro.Shape, aro.Anchored, aro.Transparency = Enum.PartType.Cylinder, true, 1
	local expansion = TweenInfo.new(.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local desvanecer = TweenInfo.new(.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, cara in {Enum.NormalId.Right, Enum.NormalId.Left} do
		local superficie = Instance.new("SurfaceGui")
		superficie.Face, superficie.LightInfluence = cara, 0
		superficie.Parent = aro
		local borde = Instance.new("ImageLabel")
		borde.BackgroundTransparency, borde.Size = 1, UDim2.fromScale(1, 1)
		borde.Image = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
		borde.ImageRectOffset, borde.ImageRectSize = Vector2.new(50, 50), Vector2.new(156, 156)
		borde.ImageColor3 = color
		borde.Parent = superficie
		TweenService:Create(borde, desvanecer, {ImageTransparency = 1}):Play()
	end
	TweenService:Create(aro, expansion, {Size = Vector3.new(.04, 5, 5)}):Play()
	Debris:AddItem(aro, .35)
end

function BastonBase.impacto(punto, tipo, efectos)
	if tipo == "Aire" then return end
	local contacto = impactosPorHilo[coroutine.running()]
	if contacto then contacto.conecto = true end
	local e = contacto and contacto.equipo
	local ajustes = e and e.configuracion.golpe
	local colores = ajustes and ajustes.colores or {Color3.fromRGB(219, 166, 88), Color3.fromRGB(141, 255, 230)}
	local cristal = tipo == "Cristal"
	local golpe = pieza(efectos, "Impacto" .. tipo, Vector3.one * .08, CFrame.new(punto), Enum.Material.Neon, colores[1])
	golpe.Anchored, golpe.Transparency = true, 1

	local audio = sonido(golpe, "ContactoResonancia", if cristal then "volume_slider.ogg" else "action_jump_land.mp3",
		.5, (if cristal then 1.18 else .75) * (ajustes and ajustes.contacto or 1))
	local ecualizador = Instance.new("EqualizerSoundEffect")
	if cristal then
		ecualizador.MidGain = 3
		local eco = Instance.new("ReverbSoundEffect")
		eco.DecayTime, eco.WetLevel, eco.DryLevel = .42, -10, 0
		eco.Parent = audio
	else
		ecualizador.LowGain = 5
	end
	ecualizador.Parent = audio
	audio:Play()
	if e and e.modelo.Parent and e.aura then pulsarAura(e) end

	local frente = (contacto and contacto.frente or Vector3.zAxis) * Vector3.new(1, 0, 1)
	anillo(golpe, orientarEjeX(Vector3.zero, if frente.Magnitude > .01 then frente.Unit else Vector3.zAxis), colores[1])
	anillo(golpe, CFrame.Angles(0, 0, math.pi / 2), colores[2])
	Debris:AddItem(golpe, 1.5)
end

function BastonBase.conEquipamiento(equipar)
	return {
		equipar = equipar,
		quitar = BastonBase.quitar,
		enArco = BastonBase.enArco,
		impacto = BastonBase.impacto,
		golpear = function(root, impacto, guardar)
			if equipar(root.Parent) then BastonBase.golpear(root, impacto, guardar) end
		end,
	}
end

return BastonBase
