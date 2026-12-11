-- S8-H3 v2
-- S8-H3 v1
-- S8-H1 v1
-- S6-3 v1
-- S6-2 v1
-- S4.5 v1
-- La arena y sus objetos pertenecen a quien entra por el portal hasta que termina su visita.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local modulosGuardian = if script:FindFirstChild("GuardianVisual") then script else script.Parent
local GuardianVisual = require(modulosGuardian:WaitForChild("GuardianVisual"))
local Baston = require(ReplicatedStorage:WaitForChild("BastonEquipado"))
local VientoVisual = require(script.Parent:WaitForChild("VientoVisual"))
local ProgresoDatos = require(game:GetService("ServerScriptService"):WaitForChild("ProgresoDatos"))
local ConstantesCombate = require(ReplicatedStorage:WaitForChild("ConstantesCombate"))
local FormacionEcos = require(ReplicatedStorage:WaitForChild("FormacionEcos"))
local Audio = require(ReplicatedStorage:WaitForChild("AudioContrato"))
local AmbienteSonoro = require(game:GetService("ServerScriptService"):WaitForChild("AmbienteSonoro"))

local cueva = workspace:WaitForChild("CuevaDeLaGeoda")
local isla = workspace:WaitForChild("IslaDelViento")
local remoto = ReplicatedStorage:WaitForChild("AccionGeoda")
local guardian = cueva.Guardian
local cristal = guardian.CristalEspalda
local geoda = cueva.Geoda
local cometa = cueva.Cometa
local pedernal = cueva.Pedernal
local ruta = cueva.Ruta
local cristalAlto = cueva.CristalAlto
local VIDA_INICIAL = ConstantesCombate.VIDA_GUARDIAN_NORMAL
local ROCA = Color3.fromRGB(100, 119, 151)
local VERDE = Color3.fromRGB(126, 250, 217)
local ORO = Color3.fromRGB(255, 214, 111)
local CORAL = Color3.fromRGB(255, 116, 96)
local VIOLETA = Color3.fromRGB(190, 131, 255)
local AZUL = Color3.fromRGB(128, 218, 255)
local PISO = 20.09
local DURACION_REVELACION = 3.3
local APERTURA_GEODA = 0.58
local DURACION_INTRO = 4
local PREPARAR_CARGA = 1.4
local PREPARAR_BARRIDO = 0.95
local DURACION_BARRIDO = 0.58
local RADIO_EMBESTIDA = 3.9
local RADIO_BARRIDO = 11.35
local UMBRAL_ABSORCION_POCION = ConstantesCombate.ABSORCION_POCION * ConstantesCombate.GOLPES_ABSORCION_POCION

ruta.PuertaViento.Material = Enum.Material.SmoothPlastic
ruta.PuertaViento.Transparency = 0.72

local jugador
local personajeDelTurno
local conexionesDelTurno = {}
local coloresIniciales = { sello = ruta.SelloRebote.Color, baliza = ruta.Baliza.Color }
local fase = "Inicio"
local estado = "Acecha"
local vida = VIDA_INICIAL
local hazana = false
local selloEncendido = false
local proximo = "Embestida"
local hasta = 0
local siguientePulso = 0
local siguienteOrden = 0
local escudoHasta = 0
local DanoEvitadoAcumulado = 0
local siguienteDisparo = 0
local aviso
local proyectil
local defensaVisual
local puertaAbierta = false
local direccion = -Vector3.xAxis
local posicion = guardian.PrimaryPart.Position
local origenGuardian = posicion
local puntoAlto = cristalAlto.PrimaryPart.Position
local posCometa = cometa:GetPivot()
local posPedernal = pedernal:GetPivot()
local llevaCometa = false
local tienePedernal = false
local tieneRebote = false
local golpeo = false
local distanciaEmbestida = 0
local origenIsla
local revelacion
local revancha = false
local columnaIntacta = true
local inicioAtaque = 0
local direccionInicial = direccion
local direccionSenuelo = direccion
local proximoEscudo = 0
local progresoBarrido = 0
local enFuria = false
local intentoFuria
local resolviendoFuria = false
local finFuria = 0
local segundaEmbestida = false
local frenteSegunda
local pulsoIntroPendiente = false

local cobrarFuria = script.Parent:WaitForChild("CobrarEntradaFuria")
local registrarMuerteFuria = script.Parent:WaitForChild("RegistrarMuerteFuria")
local recompensarFuria = script.Parent:WaitForChild("RecompensarFuria")

local efectos = Instance.new("Folder")
efectos.Name = "Efectos"
efectos.Parent = cueva
efectos.DescendantAdded:Connect(function(objeto)
	if objeto:IsA("Sound") then objeto.SoundGroup = SoundService.Ataques end
end)

local function reloj()
	return workspace:GetServerTimeNow()
end

local function parte(padre, nombre, tamano, marco, color, forma)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Size = tamano
	p.CFrame = marco
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Shape = forma or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Parent = padre
	return p
end

local function plano(v)
	return Vector3.new(v.X, 0, v.Z)
end

local combateCompartido = ReplicatedStorage:FindFirstChild("Combate")
local catalogoAnimaciones = combateCompartido and combateCompartido:FindFirstChild("CatalogoAnimaciones")
local visual = GuardianVisual.new(guardian, efectos, parte, if catalogoAnimaciones then require(catalogoAnimaciones) else nil)
local transparenciaCristalOriginal = cristal.Transparency
visual:mostrarColumna(true)

local cristalesFuria = {}
local baseGuardian = guardian:GetPivot()
for i, offset in ipairs({Vector3.new(-0.92, 0.93, 2.15), Vector3.new(0.93, 0.86, 2.22), Vector3.new(0.12, -0.35, 2.12)}) do
	local veta = parte(guardian, "CristalFuria" .. i, Vector3.new(0.75, 1.8, 0.65),
		baseGuardian * CFrame.new(offset) * CFrame.Angles(0, 0, math.rad(32 + i * 23)), CORAL)
	veta.Transparency = 1
	cristalesFuria[i] = veta
end
local nucleo = parte(guardian, "NucleoCentral", Vector3.new(1.47, 1.47, 0.62),
	guardian.Pecho.CFrame * CFrame.new(0, 0, -0.53) * CFrame.Angles(0, 0, math.pi / 4), CORAL)
local reflejo = parte(guardian, "ReflejoNucleo", Vector3.new(1.19, 1.19, 0.43),
	cristal.CFrame * CFrame.new(0, 0, 0.36), CORAL)
nucleo.Transparency, reflejo.Transparency = 1, 1
local luzNucleo = Instance.new("PointLight")
luzNucleo.Color, luzNucleo.Range, luzNucleo.Brightness = CORAL, 16, 1.6
luzNucleo.Enabled = false
luzNucleo.Parent = nucleo
local function mostrarCristalesFuria()
	local restantes = math.clamp(math.ceil(vida / ConstantesCombate.DANO_BASE_JUGADOR) - 1, 0, #cristalesFuria)
	local nucleoExpuesto = enFuria and vida > 0 and restantes == 0
	for i, veta in ipairs(cristalesFuria) do
		veta.Transparency = if enFuria and i <= restantes then 0.05 else 1
	end
	cristal.Transparency = if enFuria then 1 else transparenciaCristalOriginal
	nucleo.Transparency = if not enFuria or vida <= 0 then 1 elseif nucleoExpuesto then 0 else 0.46
	reflejo.Transparency = if nucleoExpuesto then 0.05 else 1
	reflejo.Color = if estado == "Expuesto" then VERDE else CORAL
	luzNucleo.Enabled = enFuria and vida > 0
	luzNucleo.Brightness = if nucleoExpuesto then 3.8 else 1.6

	cueva:SetAttribute("NucleoExpuesto", nucleoExpuesto)
end

local function cerca(root, punto, alcance)
	return root and (root.Position - punto).Magnitude <= alcance
end

local function dentro(pos, zona)
	local a = zona.CFrame:PointToObjectSpace(pos)
	local b = zona.Size / 2
	return math.abs(a.X) <= b.X and math.abs(a.Y) <= b.Y and math.abs(a.Z) <= b.Z
end

local function avatar(quien)
	local char = quien and quien.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and h and h.Health > 0 then
		return root, h
	end
	return nil
end

local function informacion(titulo, pista)
	cueva:SetAttribute("Titulo", titulo)
	cueva:SetAttribute("Pista", pista)
end

local function cambiarFase(nueva, titulo, pista)
	local furiaAnterior = enFuria and fase == "Combate"
	fase = nueva
	visual:auraActiva(nueva == "Combate", enFuria)
	cueva:SetAttribute("Fase", nueva)
	local furiaActiva = enFuria and nueva == "Combate"
	if jugador and jugador.Parent == Players and furiaAnterior ~= furiaActiva then
		remoto:FireClient(jugador, Audio.eventos.furia, furiaActiva)
	end
	informacion(titulo, pista)
end

local function cambiarEstado(nuevo, duracionVisual)
	estado = nuevo
	visual:cambiarEstado(nuevo, duracionVisual)
	cueva:SetAttribute("EstadoGuardian", nuevo)
	cristal.Color = if nuevo == "Expuesto" then VERDE else ROCA
	cristal.Material = if nuevo == "Expuesto" then Enum.Material.Neon else Enum.Material.Slate
	if enFuria then
		for _, veta in ipairs(cristalesFuria) do veta.Color = if nuevo == "Expuesto" then VERDE else CORAL end
		reflejo.Color = if nuevo == "Expuesto" then VERDE else CORAL
	end
end

local function indicador(padre, nombre, verbo, distancia)
	local p = Instance.new("ProximityPrompt")
	p.Name = "Accion"
	p.ObjectText = nombre
	p.ActionText = verbo
	p.MaxActivationDistance = distancia
	p.ClickablePrompt = true
	p.RequiresLineOfSight = false
	p.Parent = padre
	return p
end

local trial = parte(isla, "PruebaDeLaGeoda", Vector3.new(1.7, 1.8, 1.7),
	CFrame.new(-51, 22.2, 4.55) * CFrame.Angles(0, 0, 0.4), VIOLETA)
local portal = parte(isla.Rutas, "PortalDeLaGeoda", Vector3.new(1.75, 1.85, 1.75),
	CFrame.new(87.15, 22.25, 9.25) * CFrame.Angles(0, 0, 0.4), VIOLETA)
local atajo = indicador(trial, "Cueva de la Geoda", "Probar con Cometa", 8.0)
local entrada = indicador(portal, "Expedición a la Geoda", "Entrar con Cometa", 7.5)
local reto = indicador(cueva.Totem, "Guardián de la Geoda", "Comenzar desafío", 8.5)
local retoFuria = indicador(cueva.Totem, "Furia de Cristal", "Desafiar · 20 monedas", 8.5)
retoFuria.Name = "Furia"
retoFuria.KeyboardKeyCode = Enum.KeyCode.F
retoFuria.GamepadKeyCode = Enum.KeyCode.ButtonY
retoFuria.UIOffset = Vector2.new(0, 84)
retoFuria.Enabled = false

local function actualizarRetoFuria(quien)
	local disponible = jugador == quien and quien:GetAttribute("Pedernal") == true
		and quien:GetAttribute("FuriaDerrotada") ~= true
		and reto.Enabled and not enFuria and not resolviendoFuria
	retoFuria.Enabled = disponible
	if disponible then
		retoFuria.ActionText = ("Desafiar · %d monedas"):format(quien:GetAttribute("PrecioFuria") or 20)
	end
end
local volver = indicador(cueva.SalidaIsla, "Isla del Viento", "Volver a la isla", 7)
local abrir = indicador(geoda.Punto, "Geoda del guardián", "Abrir geoda", 8.5)
local descubrir = indicador(ruta.Baliza, "Mirador de la Geoda", "Encender baliza", 8.5)
local playa = isla:WaitForChild("MolinoDelViento"):WaitForChild("PlayaDespegue")
local refugioViento = isla:WaitForChild("RefugioDelViento")
local salidaRelevo = refugioViento:WaitForChild("InicioEncargo")
local primeraLuz = refugioViento:WaitForChild("Faro1")
local function faltaRelevo(quien)
	return not quien:GetAttribute("EncargoPedernal") and not quien:GetAttribute("Lucero")
end
local seguirMolino = indicador(ruta.Baliza, "Mirador de la Geoda", "Seguir al Molino", 8.5)
seguirMolino.Name = "SeguirAlMolino"
seguirMolino.Enabled = false
local retornoLente = parte(cueva, "SalidaAlRefugio", Vector3.new(0.8, 2.05, 0.8),
	CFrame.new(346.95, 22.5, -70.9) * CFrame.Angles(0, 0, math.rad(29)), VERDE)
local salidaLente = indicador(retornoLente, "Refugio del Viento", "Volver con la lente", 7.5)
local lente = parte(geoda, "LenteDeLaGeoda", Vector3.new(0.18, 2.12, 2.12), CFrame.new(350, 24.2, -80),
	AZUL, Enum.PartType.Cylinder)
local aroLente = parte(geoda, "BordeDeLaLente", Vector3.new(0.135, 2.42, 2.42), CFrame.new(350.13, 24.2, -80),
	ORO, Enum.PartType.Cylinder)
lente.Transparency = 1
aroLente.Transparency = 1
retornoLente.Transparency = 1
salidaLente.Enabled = false
atajo.Enabled = RunService:IsStudio() and game.GameId == 0 and isla:GetAttribute("AtajosDePrueba") == true
trial.Transparency = if atajo.Enabled then 0 else 1
entrada.Enabled = true
abrir.Enabled = false
descubrir.Enabled = false

local function puedeUsar(quien, p)
	local root = avatar(quien)
	return quien == jugador and quien.Character == personajeDelTurno and quien:GetAttribute("EnCueva") == true
		and p.Enabled and cerca(root, p.Parent.Position, p.MaxActivationDistance + 0.65)
end

local function transparenciaOriginal(objeto)
	local partes = {}
	for _, hijo in ipairs(objeto:GetDescendants()) do
		if hijo:IsA("BasePart") then
			partes[hijo] = hijo.Transparency
		end
	end
	return partes
end

local pedernalPartes = transparenciaOriginal(pedernal)
local plantillaPedernal = pedernal:Clone()
plantillaPedernal.Name = "PedernalCompanero"
plantillaPedernal.Parent = ReplicatedStorage
local cristalPartes = transparenciaOriginal(cristalAlto)
local armadura = transparenciaOriginal(geoda.Caparazon)
local piezasGeoda = {}
for pieza in pairs(armadura) do
	local separacion = plano(pieza.Position - geoda.PrimaryPart.Position)
	piezasGeoda[pieza] = {
		marco = pieza.CFrame,
		direccion = if separacion.Magnitude > 0.1 then separacion.Unit else Vector3.yAxis,
	}
end

local function mostrar(partes, visible)
	for p, t in pairs(partes) do
		p.Transparency = if visible then t else 1
	end
end

local function animarGeoda(tiempo)
	if not revelacion then
		return
	end
	local edad = math.max(0, tiempo - revelacion.inicio)
	if revelacion.nuevo and not revelacion.rocaAbierta then
		local progreso = math.clamp((edad - APERTURA_GEODA) / 0.59, 0, 1)
		local vuelo = 1 - (1 - progreso) ^ 3
		for pieza, datos in pairs(piezasGeoda) do
			if edad < APERTURA_GEODA then
				local temblor = math.sin(edad * 38) * edad * 0.19
				pieza.CFrame = datos.marco + Vector3.new(temblor, 0, -temblor * 0.54)
			else
				local avance = datos.direccion * vuelo * 3.45
				pieza.CFrame = (datos.marco + avance + Vector3.yAxis * math.sin(vuelo * math.pi) * 1.65)
					* CFrame.Angles(vuelo * 0.35, 0, vuelo * 0.5)
				pieza.Transparency = armadura[pieza] + (1 - armadura[pieza]) * progreso
			end
		end
		revelacion.rocaAbierta = progreso >= 1
	end
	if edad >= APERTURA_GEODA then
		if not revelacion.visible then
			mostrar(pedernalPartes, true)
			revelacion.visible = true
		end
		local subida = 1 - (1 - math.clamp((edad - APERTURA_GEODA) / 0.73, 0, 1)) ^ 3
		local altura = -0.95 + subida * 2.52 + math.sin(edad * 4) * 0.12 * subida
		local lugar = posPedernal.Position + Vector3.yAxis * altura
		local frente = CFrame.lookAt(lugar, lugar + Vector3.new(-1, 0, -0.72))
		pedernal:PivotTo(frente * CFrame.Angles(0, (1 - subida) * 0.68, (1 - subida) * 0.13))
	end
	if edad >= DURACION_REVELACION then
		revelacion = nil
	end
end

local function orientar()
	guardian:PivotTo(CFrame.lookAt(posicion, posicion + direccion))
end

local function quitarAviso()
	if aviso then
		aviso:Destroy()
		aviso = nil
	end
end

local function quitarProyectil()
	if proyectil then
		proyectil.pieza:Destroy()
		proyectil = nil
	end
end

local function moverA(quien, destino)
	local char = quien.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		char:PivotTo(destino)
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function restablecerArena()
	revelacion = nil
	quitarAviso()
	quitarProyectil()
	for _, efecto in efectos:GetChildren() do
		if efecto ~= visual.columna and efecto ~= visual.filo then efecto:Destroy() end
	end
	defensaVisual = nil
	escudoHasta, proximoEscudo, siguienteDisparo = 0, 0, 0
	siguientePulso, siguienteOrden, hasta, inicioAtaque = 0, 0, 0, 0
	llevaCometa, tienePedernal, tieneRebote, selloEncendido = false, false, false, false
	revancha, hazana, golpeo, puertaAbierta = false, false, false, false
	vida, columnaIntacta, proximo = VIDA_INICIAL, true, "Embestida"
	enFuria, intentoFuria, resolviendoFuria = false, nil, false
	finFuria, segundaEmbestida, pulsoIntroPendiente = 0, false, false
	visual:auraActiva(false, false)
	cueva:SetAttribute("ModoFuria", false)
	cueva:SetAttribute("MaxVidaGuardian", VIDA_INICIAL)
	cueva:SetAttribute("TiempoFuriaRestante", nil)
	cueva:SetAttribute("SegundaEmbestida", nil)
	retoFuria.Enabled = false
	mostrarCristalesFuria()
	for pieza, datos in piezasGeoda do pieza.CFrame = datos.marco end
	mostrar(armadura, true)
	mostrar(cristalPartes, true)
	mostrar(pedernalPartes, false)
	cometa:PivotTo(posCometa)
	pedernal:PivotTo(posPedernal)
	visual:mostrarColumna(true)
	ruta.PuertaViento.CanCollide, ruta.PuertaViento.Transparency = true, 0.72
	ruta.SelloRebote.Color, ruta.Baliza.Color = coloresIniciales.sello, coloresIniciales.baliza
	cueva:SetAttribute("SelloEncendido", false)
	cueva:SetAttribute("Hazana", false)
	cueva:SetAttribute("VidaGuardian", VIDA_INICIAL)
	entrada.ActionText, atajo.ActionText = "Entrar con Cometa", "Probar con Cometa"
	reto.ActionText = "Comenzar desafío"
	reto.Enabled = false
	descubrir.Enabled, seguirMolino.Enabled, volver.Enabled = false, false, false
	abrir.ActionText = "Abrir geoda"
	abrir.Enabled = false
	lente.Transparency = 1
	aroLente.Transparency = 1
	retornoLente.Transparency = 1
	salidaLente.Enabled = false
	posicion = origenGuardian
	direccion = -Vector3.xAxis
	orientar()
	visual:pose("Acecha", 0)
	cambiarEstado("Acecha")
	cambiarFase("Inicio", "Cueva de la Geoda", "Acércate al tótem. Cometa conoce el punto débil del guardián.")
end

local consumoDelCombate
local humanoideConCristal
local vitalidadAplicada = 0
local humanoideConVitalidad

local function obtenerConsumiblesActivos()
	local modulo = game:GetService("ServerScriptService"):FindFirstChild("ConsumiblesActivos")
	return if modulo and modulo:IsA("ModuleScript") then require(modulo) else nil
end

local function limpiarConsumibles(quien)
	consumoDelCombate = nil
	if humanoideConCristal then
		humanoideConCristal.MaxHealth -= 50
		humanoideConCristal.Health = math.min(humanoideConCristal.Health, humanoideConCristal.MaxHealth)
		humanoideConCristal = nil
	end
	if humanoideConVitalidad and vitalidadAplicada > 0 then
		humanoideConVitalidad.MaxHealth = math.max(100, humanoideConVitalidad.MaxHealth - vitalidadAplicada)
		humanoideConVitalidad.Health = math.min(humanoideConVitalidad.Health, humanoideConVitalidad.MaxHealth)
		humanoideConVitalidad = nil
		vitalidadAplicada = 0
	end
	quien:SetAttribute("BonusPocionActivo", nil)
	local activos = obtenerConsumiblesActivos()
	if activos then activos.limpiar(quien) end
end

local function activarConsumibles(quien, humanoide)
	local inicio = {}
	consumoDelCombate = inicio
	if humanoide then
		local vitNivel = quien:GetAttribute("VitalidadNivel") or 0
		if vitNivel > 0 then
			vitalidadAplicada = vitNivel * ConstantesCombate.BONO_VITALIDAD_POR_NIVEL
			humanoideConVitalidad = humanoide
			humanoide.MaxHealth += vitalidadAplicada
			humanoide.Health += vitalidadAplicada
		end
		local activos = obtenerConsumiblesActivos()
		local multTonico = if activos then activos.multiplicadorDeVelocidad(quien, os.clock()) else 1.0
		local agiNivel = quien:GetAttribute("AgilidadNivel") or 0
		local multVel = math.min(multTonico * (1 + agiNivel * ConstantesCombate.BONO_AGILIDAD_POR_NIVEL), ConstantesCombate.TOPE_VELOCIDAD_STATS)
		humanoide.WalkSpeed = 16 * multVel
	end
	local consumir = script.Parent:FindFirstChild("ConsumirConsumible")
	if not consumir then return true end

	local function vigente()
		return consumoDelCombate == inicio and jugador == quien and quien.Parent == Players
			and humanoide.Health > 0 and humanoide.Parent == quien.Character
	end
	local pocion = quien:GetAttribute("PocionResonanciaCargas")
	local okPocion = pocion and pocion > 0 and consumir:Invoke(quien, "PocionResonancia")
	if not vigente() then return false end
	local cristal = quien:GetAttribute("CristalRefuerzoCargas")
	local okCristal = cristal and cristal > 0 and consumir:Invoke(quien, "CristalRefuerzo")
	if not vigente() then return false end
	if okPocion then quien:SetAttribute("BonusPocionActivo", true) end
	if okCristal then
		humanoideConCristal = humanoide
		humanoide.MaxHealth += 50
		humanoide.Health += 50
	end
	return true
end

local function liberar(quien)
	if not quien or jugador ~= quien then return end
	limpiarConsumibles(quien)
	if enFuria and fase == "Combate" and quien.Parent == Players then
		remoto:FireClient(quien, Audio.eventos.furia, false)
	end
	jugador = nil
	for _, conexion in conexionesDelTurno do conexion:Disconnect() end
	table.clear(conexionesDelTurno)
	Baston.quitar(personajeDelTurno)
	personajeDelTurno, origenIsla = nil, nil
	quien:SetAttribute("EnCueva", false)
	for _, atributo in {"PulsoCuevaListoEn", "OrdenCometaListaEn", "EscudoHasta", "EscudoCombateListoEn"} do
		quien:SetAttribute(atributo, 0)
	end
	restablecerArena()
	cueva:SetAttribute("TitularExpedicion", nil)
end

local function registrarDerrota(quien, personaje)
	if jugador ~= quien or personajeDelTurno ~= personaje or resolviendoFuria then return end
	if enFuria and intentoFuria and (fase == "Combate" or fase == "PresentacionFuria") then
		resolviendoFuria = true
		local intento = intentoFuria
		for _ = 1, 3 do
			local ok, motivo = registrarMuerteFuria:Invoke(quien, intento)
			if ok or (motivo ~= "Comprando" and motivo ~= "GuardadoNoDisponible") then break end
			task.wait(0.3)
		end
	end
	if personajeDelTurno == personaje then liberar(quien) end
end

local function actualizarProgreso(quien)
	if jugador ~= quien then return end
	if quien:GetAttribute("Pedernal") and not tienePedernal then
		tienePedernal = true
		mostrar(armadura, false)
		mostrar(pedernalPartes, true)
		reto.ActionText = "Jugar revancha"
	end
	tieneRebote = quien:GetAttribute("Rebote") == true
	selloEncendido = quien:GetAttribute("SelloGeoda") == true
	cueva:SetAttribute("SelloEncendido", selloEncendido)
	ruta.SelloRebote.Color = if selloEncendido then ORO else coloresIniciales.sello
	ruta.Baliza.Color = if quien:GetAttribute("MiradorGeoda") then ORO else coloresIniciales.baliza
	actualizarRetoFuria(quien)
end

local function entrarCueva(quien, p)
	local root, h = avatar(quien)
	if quien.Parent ~= Players or not p.Enabled or not cerca(root, p.Parent.Position, p.MaxActivationDistance + 0.65)
		or not quien:GetAttribute("ProgresoListo") or quien:GetAttribute("FaseNido") == "Defensa"
		or quien:GetAttribute("EnCueva") or quien:GetAttribute("EnMolino") or quien:GetAttribute("EnFaro")
		or quien:GetAttribute("EnEncargoPedernal") then
		return
	end
	if not quien:GetAttribute("Cometa") and p ~= atajo then
		remoto:FireClient(quien, "AvisoPortal", "Rescata a Cometa antes de entrar a la cueva.")
		return
	end
	if jugador then
		remoto:FireClient(quien, "AvisoPortal", "Hay una expedición en curso. Vuelve al portal cuando quede libre.")
		return
	end
	jugador, personajeDelTurno, origenIsla = quien, quien.Character, root.CFrame
	cueva:SetAttribute("TitularExpedicion", quien.UserId)
	entrada.ActionText, atajo.ActionText = "Consultar expedición en curso", "Consultar expedición en curso"
	llevaCometa = true
	actualizarProgreso(quien)
	reto.Enabled, volver.Enabled = true, true
	actualizarRetoFuria(quien)
	descubrir.Enabled = tienePedernal and not quien:GetAttribute("MiradorGeoda")
	if quien:GetAttribute("LenteGeoda") then
		retornoLente.Transparency, salidaLente.Enabled = 0.1, true
		cambiarFase("Revancha", "La lente de la Geoda", "La salida verde te lleva de vuelta al farero.")
	elseif descubrir.Enabled then
		cambiarFase("Salida", "Enciende la baliza", "Usa el escudo de Pedernal para cruzar el pasadizo de viento.")
	end
	local titular = personajeDelTurno
	local function abandonar()
		if personajeDelTurno == titular then liberar(quien) end
	end
	table.insert(conexionesDelTurno, h.Died:Connect(function() registrarDerrota(quien, titular) end))
	table.insert(conexionesDelTurno, quien.CharacterRemoving:Connect(function(c)
		if c == titular and not resolviendoFuria then
			if h.Health <= 0 then registrarDerrota(quien, titular) else abandonar() end
		end
	end))
	table.insert(conexionesDelTurno, quien:GetAttributeChangedSignal("ProgresoRevision"):Connect(function()
		if personajeDelTurno == titular then actualizarProgreso(quien) end
	end))
	table.insert(conexionesDelTurno, quien:GetAttributeChangedSignal("PrecioFuria"):Connect(function()
		if personajeDelTurno == titular then actualizarRetoFuria(quien) end
	end))
	quien:SetAttribute("EnCueva", true)
	h.Health = h.MaxHealth
	moverA(quien, cueva.Entrada.CFrame)
	cometa:PivotTo(posCometa)
	if tienePedernal then
		pedernal:PivotTo(cueva.Entrada.CFrame * CFrame.new(-3, 2.4, -1))
		mostrar(pedernalPartes, true)
	end
end

atajo.Triggered:Connect(function(quien)
	entrarCueva(quien, atajo)
end)
entrada.Triggered:Connect(function(quien)
	entrarCueva(quien, entrada)
end)
volver.Triggered:Connect(function(quien)
	if resolviendoFuria or not puedeUsar(quien, volver) then
		return
	end
	local destino = origenIsla or isla.Inicio.CFrame * CFrame.new(0, 3.4, 0)
	liberar(quien)
	moverA(quien, destino)
end)

seguirMolino.Triggered:Connect(function(quien)
	if not puedeUsar(quien, seguirMolino) or fase == "Combate" or fase == "Presentacion" or fase == "PresentacionFuria" or resolviendoFuria
		or not quien:GetAttribute("MiradorGeoda") or not quien:GetAttribute("Pedernal") then
		return
	end
	liberar(quien)
	local posicion = Vector3.new(playa.Position.X, 23.65, playa.Position.Z - 1.12)
	local llegadaMolino = playa.Parent.Llegada.Position
	local destino = llegadaMolino
	if faltaRelevo(quien) then
		local frente = plano(primeraLuz.Position - salidaRelevo.Position)
		if frente.Magnitude > .01 then frente = frente.Unit end
		posicion = salidaRelevo.Position - frente*2.6 + Vector3.yAxis * 1.1
		destino = primeraLuz.Position
	end
	moverA(quien, CFrame.lookAt(posicion, Vector3.new(destino.X, posicion.Y, destino.Z)))
end)

salidaLente.Triggered:Connect(function(quien)
	if not puedeUsar(quien, salidaLente) or not quien:GetAttribute("LenteGeoda") then
		return
	end
	local refugio = isla:FindFirstChild("RefugioDelViento")
	local farero = refugio and refugio:FindFirstChild("PuntoFarero")
	local llegada = Vector3.new(82.4, 23.65, 3.1)
	local destino = if farero then CFrame.lookAt(llegada, Vector3.new(farero.Position.X, llegada.Y, farero.Position.Z))
		else origenIsla or isla.Inicio.CFrame * CFrame.new(0, 3.4, 0)
	liberar(quien)
	moverA(quien, destino)
end)

local function explosion(centro, tono, radio, tiempo)
	local a = CFrame.new(centro) * CFrame.Angles(0, 0, math.pi / 2)
	local p = parte(efectos, "Pulso", Vector3.new(0.12, 1.5, 1.5), a, tono, Enum.PartType.Cylinder)
	p.Transparency = 0.25
	local tween = TweenService:Create(p, TweenInfo.new(tiempo), {
		Size = Vector3.new(0.12, 2 * radio, 2 * radio),
		Transparency = 1,
	})
	tween.Completed:Once(function()
		p:Destroy()
	end)
	tween:Play()
end

local function entrarEnCombate()
	if consumoDelCombate then return end
	local quien = jugador
	local root, humanoide = avatar(quien)
	if not root then return end
	quien:SetAttribute("BonusPocionActivo", nil)
	if not activarConsumibles(quien, humanoide) then return end
	Baston.equipar(quien.Character)
	orientar()
	visual:pose("Acecha", 0)
	cambiarEstado("Acecha")
	if enFuria then
		finFuria = reloj() + ConstantesCombate.DURACION_FURIA_SEGUNDOS
		cambiarFase("Combate", "Furia de Cristal", "Esquiva sus cargas y rompe sus tres cristales para exponer el núcleo.")
	else
		cambiarFase("Combate", "Guardián de la Geoda", "Guía su carga a la columna agrietada o pide a Cometa que lo distraiga.")
	end
end

local function prepararCombate(quien, h)
	h.Health = h.MaxHealth
	DanoEvitadoAcumulado = 0
	revancha = tienePedernal
	vida = if enFuria then ConstantesCombate.VIDA_GUARDIAN_FURIA else VIDA_INICIAL
	hazana = false
	proximo = "Embestida"
	columnaIntacta = true
	visual:mostrarColumna(true)
	escudoHasta, proximoEscudo = 0, 0
	quien:SetAttribute("EscudoHasta", 0)
	quien:SetAttribute("EscudoCombateListoEn", 0)
	posicion = origenGuardian
	direccion = -Vector3.xAxis
	orientar()
	quitarAviso()
	quitarProyectil()
	mostrar(cristalPartes, true)
	reto.Enabled, retoFuria.Enabled = false, false
	abrir.Enabled = false
	descubrir.Enabled = false
	retornoLente.Transparency = 1
	salidaLente.Enabled = false
	cueva:SetAttribute("MaxVidaGuardian", vida)
	cueva:SetAttribute("VidaGuardian", vida)
	cueva:SetAttribute("ModoFuria", enFuria)
	cueva:SetAttribute("Hazana", false)
	mostrarCristalesFuria()
	if enFuria then
		cueva:SetAttribute("TiempoFuriaRestante", ConstantesCombate.DURACION_FURIA_SEGUNDOS)
		inicioAtaque = reloj()
		hasta = inicioAtaque + ConstantesCombate.DURACION_INTRO_FURIA
		pulsoIntroPendiente = true
		cambiarEstado("Presentacion")
		cambiarFase("PresentacionFuria", "Furia de Cristal", "")
		remoto:FireClient(quien, "IntroduccionFuria", guardian, inicioAtaque, ConstantesCombate.DURACION_INTRO_FURIA, nucleo)
	elseif not quien:GetAttribute("VioIntroduccionGeoda") and not revancha then
		quien:SetAttribute("VioIntroduccionGeoda", true)
		inicioAtaque = reloj()
		hasta = inicioAtaque + DURACION_INTRO
		cambiarEstado("Presentacion")
		cambiarFase("Presentacion", "Despierta el guardián", "")
		remoto:FireClient(quien, "IntroduccionGuardian", guardian, inicioAtaque, DURACION_INTRO)
	else
		entrarEnCombate()
	end
end
local function comenzar(quien)
	if not puedeUsar(quien, reto) or resolviendoFuria or fase == "Combate" or fase == "Presentacion"
		or fase == "PresentacionFuria" or fase == "Gana" or revelacion then
		return
	end
	local _, h = avatar(quien)
	prepararCombate(quien, h)
end
reto.Triggered:Connect(comenzar)

local avisosFuria = {
	MonedasInsuficientes = "Te faltan monedas para desafiar a Furia de Cristal.",
	FaltaPedernal = "Rescata a Pedernal antes de desafiar a Furia de Cristal.",
	FuriaYaDerrotada = "Ya derrotaste a Furia de Cristal.",
}

local function comenzarFuria(quien)
	if not puedeUsar(quien, retoFuria) or enFuria or resolviendoFuria or revelacion
		or quien:GetAttribute("Pedernal") ~= true or quien:GetAttribute("FuriaDerrotada") == true then return end
	local _, h = avatar(quien)
	local personaje = personajeDelTurno
	resolviendoFuria = true
	retoFuria.Enabled = false
	local ok, motivo, intento = cobrarFuria:Invoke(quien)
	if jugador ~= quien or personajeDelTurno ~= personaje then return end
	if h.Health <= 0 or quien.Character ~= personaje then
		if ok and h.Health <= 0 and quien.Parent == Players then
			registrarMuerteFuria:Invoke(quien, intento)
		end
		liberar(quien)
		return
	end
	resolviendoFuria = false
	if not ok then
		actualizarRetoFuria(quien)
		remoto:FireClient(quien, "AvisoFuria", avisosFuria[motivo] or "No pude confirmar la entrada. Inténtalo de nuevo.")
		return
	end
	enFuria, intentoFuria = true, intento
	prepararCombate(quien, h)
end

local function recuperar(duracion)
	quitarAviso()
	cambiarEstado("Recupera", duracion)
	visual:pose("Recupera", 0)
	hasta = reloj() + duracion
end

local function mostrarPuntoDebil(mensaje)
	quitarAviso()
	cambiarEstado("Expuesto")
	hasta = reloj() + 3.45
	visual:pose("Expuesto", 1)
	informacion(mensaje or "¡Cristal expuesto!", "Rodéalo, mira el cristal de su espalda y golpéalo con el bastón.")
	visual:esquirlas(cristal.Position, VERDE)
end

local function avisar(destino, tiempo)
	local delta = plano(destino - posicion)
	if delta.Magnitude > 0.1 then
		direccion = delta.Unit
	end
	orientar()
	inicioAtaque = tiempo
	local base = Vector3.new(posicion.X, PISO, posicion.Z)
	visual:pulsarAura(tiempo)
	AmbienteSonoro.atenuarMusica(remoto, jugador)
	if proximo == "Embestida" then
		proximo = "Barrido"
		distanciaEmbestida = 23
		segundaEmbestida = false
		if enFuria then cueva:SetAttribute("SegundaEmbestida", false) end
		aviso = visual:carril(base, direccion, distanciaEmbestida, RADIO_EMBESTIDA * 2, PREPARAR_CARGA)
		cambiarEstado("Aviso", PREPARAR_CARGA)
		informacion("¡Embestida!", "Lleva su carga a la columna dorada o llama a Cometa.")
		hasta = tiempo + PREPARAR_CARGA
	else
		proximo = "Embestida"
		aviso = visual:sectorBarrido(PISO, RADIO_BARRIDO, PREPARAR_BARRIDO)
		cambiarEstado("PrepararBarrido", PREPARAR_BARRIDO)
		informacion("¡Barrido de cristal!", "Mira el puño violeta. Salta sobre la hoja o rodea al guardián.")
		hasta = tiempo + PREPARAR_BARRIDO
	end
end

local function limitarArena(p)
	return Vector3.new(math.clamp(p.X, 288.5, 346), p.Y, math.clamp(p.Z, -103.6, -56.4))
end

local function terminarPorTiempo(quien)
	local personaje = personajeDelTurno
	limpiarConsumibles(quien)
	Baston.quitar(personaje)
	quitarAviso()
	quitarProyectil()
	cambiarEstado("Recupera")
	visual:pose("Recupera", 1)
	guardian:PivotTo(CFrame.lookAt(posicion, posicion + direccion) * CFrame.new(0, -1.65, 0) * CFrame.Angles(math.rad(-31), 0, 0))
	explosion(posicion, CORAL, 8.2, 0.62)
	cambiarFase("FuriaAgotada", "Se agotó el tiempo", "El Guardián agotó su furia. Vuelve a intentarlo.")
	task.delay(0.82, function()
		if jugador ~= quien or personajeDelTurno ~= personaje or fase ~= "FuriaAgotada" then return end
		moverA(quien, cueva.Entrada.CFrame)
		restablecerArena()
		actualizarProgreso(quien)
		reto.Enabled, volver.Enabled = true, true
		actualizarRetoFuria(quien)
		descubrir.Enabled = tienePedernal and not quien:GetAttribute("MiradorGeoda")
		if quien:GetAttribute("LenteGeoda") then
			retornoLente.Transparency, salidaLente.Enabled = 0.1, true
		end
		cambiarFase("Inicio", "Se agotó el tiempo", "Volviste a la entrada. Puedes desafiar a Furia de Cristal otra vez.")
	end)
end

local function danarJugador(h, dano)
	if dano <= 0 then return end
	local receptor, antes = jugador, h.Health
	h:TakeDamage(dano)
	if receptor and receptor.Parent == Players and h.Health < antes then
		remoto:FireClient(receptor, "ImpactoGuardian")
	end
end

local function jugarCombate(root, h, dt, tiempo)
	visual:actualizarAura(tiempo)
	if enFuria then
		local restante = math.max(0, math.ceil(finFuria - tiempo))
		if cueva:GetAttribute("TiempoFuriaRestante") ~= restante then
			cueva:SetAttribute("TiempoFuriaRestante", restante)
		end
		if restante <= 0 then
			terminarPorTiempo(jugador)
			return
		end
	end
	if estado == "Acecha" then
		local d = plano(root.Position - posicion)
		local alcance = if proximo == "Embestida" then 18.5 else 11.2
		if d.Magnitude <= alcance then
			avisar(root.Position, tiempo)
		elseif d.Magnitude > 0.1 then
			direccion = d.Unit
			posicion = limitarArena(posicion + direccion * math.min(d.Magnitude, (if enFuria then ConstantesCombate.VELOCIDAD_GUARDIAN_FURIA else 10.8) * dt))
			orientar()
		end
	elseif estado == "Aviso" then
		visual:pose(estado, math.clamp((tiempo - inicioAtaque) / PREPARAR_CARGA, 0, 1))
		if tiempo >= hasta then
			quitarAviso()
			golpeo = false
			cambiarEstado("Embestida", distanciaEmbestida / (if enFuria then 45 else 36))
			visual:pose("Embestida", 1)
		end
	elseif estado == "SigueACometa" then
		local progreso = math.clamp((tiempo - inicioAtaque) / 0.68, 0, 1)
		local angulo = math.atan2(direccionInicial:Cross(direccionSenuelo).Y, direccionInicial:Dot(direccionSenuelo))
		direccion = CFrame.fromAxisAngle(Vector3.yAxis, angulo * progreso):VectorToWorldSpace(direccionInicial)
		orientar()
		visual:pose(estado, progreso)
		if progreso >= 1 then mostrarPuntoDebil("¡Cometa apartó su mirada!") end
	elseif estado == "PrepararBarrido" then
		visual:pose(estado, math.clamp((tiempo - inicioAtaque) / PREPARAR_BARRIDO, 0, 1))
		if tiempo >= hasta then
			visual:encenderSector(aviso)
			cambiarEstado("Barrido", DURACION_BARRIDO)
			inicioAtaque, progresoBarrido, golpeo = tiempo, 0, false
		end
	elseif estado == "Barrido" then
		local progreso = math.clamp((tiempo - inicioAtaque) / DURACION_BARRIDO, 0, 1)
		visual:pose(estado, progreso)
		local lado = plano(root.Position - posicion)
		local base = guardian:GetPivot()
		local angulo = math.deg(math.atan2(lado:Dot(base.RightVector), lado:Dot(base.LookVector)))
		-- Recorrer todo el sector desde el último paso evita saltarse al avatar entre cuadros.
		local dentroDelArco = angulo >= visual.inicioBarrido - visual.recorridoBarrido * progreso - visual.margenBarrido
			and angulo <= visual.inicioBarrido - visual.recorridoBarrido * progresoBarrido + visual.margenBarrido
		local pies = root.Position.Y - h.HipHeight - root.Size.Y * 0.5
		if h.RigType == Enum.HumanoidRigType.R6 then
			local pierna = root.Parent:FindFirstChild("Left Leg")
			pies -= if pierna then pierna.Size.Y else 2
		end
		if not golpeo and lado.Magnitude < RADIO_BARRIDO and dentroDelArco and pies < PISO + 2.3 then
			golpeo = true
			if tiempo >= escudoHasta then
				local dano = if enFuria then ConstantesCombate.DANO_GUARDIAN_FURIA_BARRIDO else 24
				if jugador:GetAttribute("BonusPocionActivo") then
					DanoEvitadoAcumulado += ConstantesCombate.ABSORCION_POCION
					if DanoEvitadoAcumulado + 1e-9 >= UMBRAL_ABSORCION_POCION then
						DanoEvitadoAcumulado = 0
						dano = 0
					end
				end
				danarJugador(h, dano)
			else
				VientoVisual.impacto(root.Position, root.Position - posicion, "Bloqueo", efectos)
			end
		end
		progresoBarrido = progreso
		if progreso >= 1 then recuperar(1.12) end
	elseif estado == "PrepararDobleEmbestida" then
		local progreso = math.clamp((tiempo - inicioAtaque) / ConstantesCombate.LECTURA_DOBLE_EMBESTIDA, 0, 1)
		visual:girarSegunda(posicion, frenteSegunda, direccion, progreso)
		visual:pose("Aviso", progreso)
		if tiempo >= hasta then
			orientar()
			cambiarEstado("Embestida", distanciaEmbestida / (if enFuria then 45 else 36))
			visual:pose("Embestida", 1)
		end
	elseif estado == "Embestida" then
		local avance = math.min(distanciaEmbestida, (if enFuria then 45 else 36) * dt)
		posicion = limitarArena(posicion + direccion * avance)
		distanciaEmbestida -= avance
		orientar()
		visual:pose("Embestida", 1)
		if columnaIntacta and plano(posicion - visual.centroColumna).Magnitude < 4.1 then
			columnaIntacta = false
			visual:mostrarColumna(false)
			mostrarPuntoDebil("¡La columna quebró su guardia!")
			return
		elseif not enFuria and not hazana and plano(posicion - puntoAlto).Magnitude < 4.9 then
			hazana = true
			cueva:SetAttribute("Hazana", true)
			mostrar(cristalPartes, false)
			visual:esquirlas(puntoAlto, ORO)
			mostrarPuntoDebil("¡Hazaña del cristal alto!")
			return
		end
		if not golpeo and root.Position.Y < 27 and plano(root.Position - posicion).Magnitude < RADIO_EMBESTIDA then
			golpeo = true
			local dano = if enFuria then ConstantesCombate.DANO_GUARDIAN_FURIA_EMBESTIDA else 34
			if jugador:GetAttribute("BonusPocionActivo") then
				DanoEvitadoAcumulado += ConstantesCombate.ABSORCION_POCION
				if DanoEvitadoAcumulado + 1e-9 >= UMBRAL_ABSORCION_POCION then
					DanoEvitadoAcumulado = 0
					dano = 0
				end
			end
			danarJugador(h, dano)
		end
		if distanciaEmbestida <= 0 then
			if enFuria and not golpeo and not segundaEmbestida then
				frenteSegunda = direccion
				local delta = plano(root.Position - posicion)
				if delta.Magnitude > 0.1 then direccion = delta.Unit end
				segundaEmbestida = true
				cueva:SetAttribute("SegundaEmbestida", true)
				distanciaEmbestida = ConstantesCombate.DOBLE_EMBESTIDA_AVANCE
				inicioAtaque, hasta = tiempo, tiempo + ConstantesCombate.LECTURA_DOBLE_EMBESTIDA
				visual:pulsarAura(tiempo)
				AmbienteSonoro.atenuarMusica(remoto, jugador)
				visual:avisarSegunda(Vector3.new(posicion.X, PISO + .2, posicion.Z))
				cambiarEstado("PrepararDobleEmbestida", ConstantesCombate.LECTURA_DOBLE_EMBESTIDA)
				visual:pose("Aviso", 0)
			else
				if enFuria then cueva:SetAttribute("SegundaEmbestida", false) end
				recuperar(1.14)
			end
		end
	elseif estado == "Expuesto" and tiempo >= hasta then
		recuperar(0.82)
		informacion("El guardián volvió a cubrirse", "Puedes distraerlo en su próxima embestida.")
	elseif estado == "Recupera" and tiempo >= hasta then
		cambiarEstado("Acecha")
		informacion("Guardián de la Geoda", "Observa sus hombros. Si se inclina, prepara una carga.")
	end
end

local function ganar()
	limpiarConsumibles(jugador)
	Baston.quitar(jugador and jugador.Character)
	quitarAviso()
	cambiarEstado("Recupera")
	guardian:PivotTo(CFrame.lookAt(posicion, posicion + direccion) * CFrame.Angles(math.rad(-22), 0, 0))
	if enFuria then
		cambiarFase("FuriaVictoria", "¡Furia de Cristal vencida!", "Confirmando tu recompensa…")
		return
	end
	local muestraLente = revancha and not jugador:GetAttribute("LenteGeoda")
	abrir.ActionText = if muestraLente then "Recoger lente" elseif revancha then "Canalizar geoda" else "Abrir geoda"
	if muestraLente then
		lente.Transparency = 0.15
		aroLente.Transparency = 0.08
	end
	abrir.Enabled = true
	cambiarFase("Gana", "¡Guardián derrotado!", if muestraLente then "Algo brilla en el pedestal. Acércate para recoger la lente."
		elseif hazana then "La geoda y la hazaña del cristal te esperan."
		else "El tesoro está a salvo. Acércate a la geoda.")
end

local function guardarVictoriaFuria(quien)
	if resolviendoFuria or not intentoFuria then return end
	local intento = intentoFuria
	resolviendoFuria = true
	retoFuria.Enabled = false
	local ok
	for _ = 1, 3 do
		local motivo
		ok, motivo = recompensarFuria:Invoke(quien, intento)
		if ok or (motivo ~= "Comprando" and motivo ~= "GuardadoNoDisponible") then break end
		task.wait(.3)
	end
	if jugador ~= quien or intento ~= intentoFuria then return end
	resolviendoFuria = false
	if ok then
		intentoFuria = nil
		informacion("¡Furia de Cristal vencida!", "+100 EXP · +60 monedas · Bastón de Furia desbloqueado.")
		descubrir.Enabled = tienePedernal and not quien:GetAttribute("MiradorGeoda")
		if quien:GetAttribute("LenteGeoda") then
			retornoLente.Transparency, salidaLente.Enabled = 0.1, true
		end
	else
		retoFuria.ActionText = "Confirmar recompensa"
		retoFuria.Enabled = true
		informacion("¡Furia de Cristal vencida!", "Usa el tótem para volver a confirmar el premio.")
	end
end

retoFuria.Triggered:Connect(function(quien)
	if fase == "FuriaVictoria" and puedeUsar(quien, retoFuria) then
		guardarVictoriaFuria(quien)
	else
		comenzarFuria(quien)
	end
end)

local function golpearGuardian(quien, root)
	if jugador ~= quien or personajeDelTurno ~= root.Parent or fase ~= "Combate" or not quien:GetAttribute("EnCueva") then return end
	if enFuria and reloj() >= finFuria then
		terminarPorTiempo(quien)
		return
	end
	local lado = plano(root.Position - posicion)
	local acertado = estado == "Expuesto" and Baston.enArco(root, cristal.Position, 8)
		and (lado.Magnitude <= 0.1 or direccion:Dot(lado.Unit) <= 0.35)
	if not acertado then
		if Baston.enArco(root,posicion,9.2) then
			local contacto = posicion + (if lado.Magnitude>.01 then lado.Unit*2.1 else Vector3.zero)
			Baston.impacto(contacto,"Armadura",efectos)
			informacion("El bastón chocó con la armadura", "Rodéalo y apunta al cristal cuando quede expuesto.")
		end
		return
	end
	local impacto = if enFuria and vida <= ConstantesCombate.DANO_BASE_JUGADOR then reflejo.Position else cristal.Position
	Baston.impacto(impacto,"Cristal",efectos)
	local multiplicador = if quien:GetAttribute("BonusPocionActivo") then ConstantesCombate.MULTIPLICADOR_POCION else 1.0
	local fuerzaNivel = quien:GetAttribute("FuerzaNivel") or 0
	local esCrit = math.random() < (fuerzaNivel * ConstantesCombate.BONO_FUERZA_CRIT_POR_NIVEL)
	local dano = ConstantesCombate.DANO_BASE_JUGADOR * multiplicador * (if esCrit then ConstantesCombate.CRIT_MULTIPLICADOR else 1.0)
	if esCrit then
		informacion("¡CRÍTICO!", "Golpe crítico ×2 de daño.")
	end
	vida = math.max(0, vida - dano)
	cueva:SetAttribute("VidaGuardian", vida)
	if enFuria then
		local restantes = math.max(0, math.ceil(vida / ConstantesCombate.DANO_BASE_JUGADOR) - 1)
		for i, veta in ipairs(cristalesFuria) do
			if i > restantes and veta.Transparency < 1 then visual:esquirlas(veta.Position, CORAL) end
		end
		mostrarCristalesFuria()
	end
	visual:esquirlas(impacto, if enFuria then CORAL else ORO)
	if vida <= 0 then
		ganar()
		if enFuria then guardarVictoriaFuria(quien) end
	else
		recuperar(1.08)
		local titulo = if enFuria and vida <= ConstantesCombate.DANO_BASE_JUGADOR then "¡Núcleo expuesto!" else "¡Golpe al cristal!"
		informacion(titulo, ("Quedan %d HP al Guardián."):format(vida))
	end
end

local function orden(root, tiempo)
	if fase ~= "Combate" or not llevaCometa or tiempo < siguienteOrden then
		return
	end
	local haciaJugador = plano(root.Position - posicion)
	if estado ~= "Aviso" or haciaJugador.Magnitude > 26 or haciaJugador.Magnitude < 0.2 then
		siguienteOrden = tiempo + 0.24
		jugador:SetAttribute("OrdenCometaListaEn", siguienteOrden)
		return
	end
	direccionInicial, direccionSenuelo = direccion, -haciaJugador.Unit
	inicioAtaque = tiempo
	quitarAviso()
	cambiarEstado("SigueACometa")
	informacion("Cometa llama su atención", "Prepárate para golpear el cristal.")
	visual:rafaga(cometa:GetPivot().Position, guardian.Cabeza.Position)
	siguienteOrden = tiempo + 0.75
	jugador:SetAttribute("OrdenCometaListaEn", siguienteOrden)
end

local function escudo(root, tiempo)
	if not tienePedernal or fase == "Presentacion" or fase == "PresentacionFuria" or tiempo < escudoHasta then
		return
	end
	local multResonancia = 1 + (jugador:GetAttribute("ResonanciaNivel") or 0) * ConstantesCombate.BONO_RESONANCIA_POR_NIVEL
	if fase == "Combate" then
		if not revancha or tiempo < proximoEscudo then return end
		escudoHasta = tiempo + (1.2 * multResonancia)
		proximoEscudo = tiempo + ProgresoDatos.RecargaEscudo({MejoraPedernal = jugador:GetAttribute("MejoraPedernal")})
		jugador:SetAttribute("EscudoCombateListoEn", proximoEscudo)
	else
		escudoHasta = tiempo + (3.3 * multResonancia)
	end
	jugador:SetAttribute("EscudoHasta", escudoHasta)
	if fase == "Salida" then
		informacion("Escudo activo", "Cruza el viento y toca la baliza del mirador.")
	end
end

remoto.OnServerEvent:Connect(function(quien, tipo)
	if quien ~= jugador or not quien:GetAttribute("EnCueva") then
		return
	end
	local root = avatar(quien)
	if root and (root.Position - cueva.Entrada.Position).Magnitude <= 137 then
		local t = reloj()
		if tipo == "OmitirIntroGuardian" and (fase == "Presentacion" or fase == "PresentacionFuria") then
			entrarEnCombate()
		elseif tipo == "GolpeBaston" and fase == "Combate" and t >= siguientePulso then
			siguientePulso = t + .83
			jugador:SetAttribute("PulsoCuevaListoEn",siguientePulso)
			Baston.golpear(root,function() golpearGuardian(quien, root) end)
		elseif tipo == "Cometa" then
			orden(root, t)
		elseif tipo == "Escudo" then
			escudo(root, t)
		end
	end
end)

abrir.Triggered:Connect(function(quien)
	if fase ~= "Gana" or not puedeUsar(quien, abrir) then
		return
	end
	abrir.Enabled = false
	local nuevo = not tienePedernal
	local nuevaMutacion = hazana and not tieneRebote
	tienePedernal = true
	if hazana then
		tieneRebote = true
		quien:SetAttribute("Rebote", true)
	end
	quien:SetAttribute("TesoroRevelado", true)
	quien:SetAttribute("Pedernal", true)
	reto.ActionText = "Jugar revancha"
	reto.Enabled = true
	actualizarRetoFuria(quien)
	descubrir.Enabled = not quien:GetAttribute("MiradorGeoda")
	if revancha then
		local nuevaLente = not quien:GetAttribute("LenteGeoda")
		quien:SetAttribute("LenteGeoda", true)
		lente.Transparency = 1
		aroLente.Transparency = 1
		retornoLente.Transparency = 0.1
		salidaLente.Enabled = true
		cambiarFase("Revancha", if nuevaLente then "¡Lente de la Geoda conseguida!" else "¡Revancha ganada!",
			"La salida verde te lleva al farero. Él sabe cómo montar la lente en las ruinas.")
	else
		cambiarFase("Salida", if hazana then "¡Pedernal aprendió Rebote!" else "¡Eco Pedernal rescatado!",
			"Usa su escudo junto al pasadizo de viento para abrirte camino.")
	end
	if nuevo or nuevaMutacion then
		local inicio = reloj() + 0.17
		revelacion = { inicio = inicio, nuevo = nuevo, rocaAbierta = false, visible = false }
		pedernal:PivotTo(posPedernal)
		mostrar(pedernalPartes, false)
		remoto:FireClient(quien, "Revelacion", inicio, nuevaMutacion, APERTURA_GEODA, DURACION_REVELACION)
	else
		explosion(geoda.PrimaryPart.Position, ORO, 9.5, 0.48)
	end
end)

descubrir.Triggered:Connect(function(quien)
	if not tienePedernal or not puedeUsar(quien, descubrir) then
		return
	end
	descubrir.Enabled = false
	ruta.Baliza.Color = ORO
	quien:SetAttribute("MiradorGeoda", true)
	if faltaRelevo(quien) then
		cambiarFase("Final", "Un farol pide ayuda", "La baliza te lleva al primer farol del relevo. Allí puedes probar el escudo de Pedernal.")
	else
		cambiarFase("Final", "El molino se ve desde aquí", "Usa la baliza para seguir al Molino. Desde la playa podrás despegar con Cometa.")
	end
end)

local function mostrarEscudo(root, tiempo)
	local activo = tiempo < escudoHasta
	if activo and not defensaVisual then
		defensaVisual = parte(efectos, "EscudoPedernal", Vector3.new(6.5, 6.5, 6.5),
			CFrame.new(root.Position), AZUL, Enum.PartType.Ball)
		VientoVisual.escudo(defensaVisual)
	elseif not activo and defensaVisual then
		defensaVisual:Destroy()
		defensaVisual = nil
	end
	if defensaVisual then
		defensaVisual.Position = root.Position
	end
end

local function actualizarSalida(root, h, tiempo, dt)
	local activo = tiempo < escudoHasta
	local d = ruta.PuertaViento.CFrame:PointToObjectSpace(root.Position)
	local cruzando = math.abs(d.X) < 1.5 and math.abs(d.Z) < ruta.PuertaViento.Size.Z / 2 + 1
	puertaAbierta = activo or (puertaAbierta and cruzando)
	ruta.PuertaViento.CanCollide = not puertaAbierta
	ruta.PuertaViento.Transparency = if puertaAbierta then 0.93 else 0.72
	if not proyectil and tiempo >= siguienteDisparo and dentro(root.Position, ruta.ZonaViento) then
		local origen = ruta.PuntoProyectil.Position
		local pieza = parte(efectos, "ProyectilDeViento", Vector3.new(1.6, 1.6, 1.6), CFrame.new(origen),
			VIOLETA, Enum.PartType.Ball)
		local avance = -Vector3.xAxis
		VientoVisual.avisar(origen, origen+avance*10, VIOLETA, efectos)
		proyectil = { pieza = pieza, avanza = avance, reflejado = false, dispara = tiempo+.57, estela = VientoVisual.estela(pieza) }
		siguienteDisparo = tiempo + 2.6
	end
	if not proyectil then
		return
	end

	local p = proyectil.pieza
	if tiempo < proyectil.dispara then
		local carga = 1 - math.clamp((proyectil.dispara-tiempo)/.57,0,1)
		p.Size = Vector3.one * (.45 + 1.15*carga)
		return
	end
	if proyectil.reflejado then
		local delta = ruta.SelloRebote.Position - p.Position
		if delta.Magnitude < 1.55 then
			quitarProyectil()
			if not selloEncendido then
				selloEncendido = true
				cueva:SetAttribute("SelloEncendido", true)
				jugador:SetAttribute("SelloGeoda", true)
				ruta.SelloRebote.Color = ORO
				explosion(ruta.SelloRebote.Position, ORO, 7.5, 0.54)
				informacion("¡Pedernal devolvió el disparo!", "La mutación encendió el sello oculto del mirador.")
			end
			return
		end
		proyectil.avanza = delta.Unit
	end
	p.Position += proyectil.avanza * (if proyectil.reflejado then 26 else 16) * dt
	if not proyectil.reflejado and cerca(root, p.Position, 3.05) then
		VientoVisual.impacto(root.Position,proyectil.avanza,if activo then (if tieneRebote then "Rebote" else "Bloqueo") else "Daño",efectos)
		if activo and tieneRebote then
			proyectil.reflejado = true
			p.Color = ORO
			proyectil.estela.Color = ColorSequence.new(ORO, VERDE)
		else
			if not activo then
				h:TakeDamage(15)
				root:ApplyImpulse(Vector3.new(-19, 5, 0) * root.AssemblyMass)
			end
			quitarProyectil()
		end
	elseif p.Position.X < 350 then
		quitarProyectil()
	end
end

local function acompanar(root)
	local t = reloj()
	if fase == "Combate" and (estado == "SigueACometa" or estado == "Expuesto") then
		local sitio = posicion + direccion * 6 + Vector3.new(0, 3.7, 0)
		cometa:PivotTo(cometa:GetPivot():Lerp(CFrame.lookAt(sitio, posicion), 0.25))
	else
		cometa:PivotTo(FormacionEcos.pose("Cometa", root.CFrame, t, cometa:GetPivot(), 0.28))
	end
	if tienePedernal and not revelacion then
		pedernal:PivotTo(FormacionEcos.pose("Pedernal", root.CFrame, t, pedernal:GetPivot(), 0.28))
	end
end

local function recibir(quien)
	quien:SetAttribute("EnCueva", false)
end

cueva:SetAttribute("MaxVidaGuardian", VIDA_INICIAL)
cueva:SetAttribute("TitularExpedicion", nil)
restablecerArena()
Players.PlayerAdded:Connect(recibir)
Players.PlayerRemoving:Connect(liberar)
for _, conectado in Players:GetPlayers() do recibir(conectado) end

while true do
	local dt = math.min(task.wait(0.055), 0.115)
	local titular = jugador
	if not titular or resolviendoFuria then continue end
	local root, h = avatar(titular)
	if not root or titular.Character ~= personajeDelTurno or not titular:GetAttribute("EnCueva") then
		local humanoideAnterior = personajeDelTurno and personajeDelTurno:FindFirstChildOfClass("Humanoid")
		if humanoideAnterior and humanoideAnterior.Health <= 0 then
			task.spawn(registrarDerrota, titular, personajeDelTurno)
		else
			liberar(titular)
		end
		continue
	end
	local t = reloj()
	animarGeoda(t)
	seguirMolino.ActionText = if faltaRelevo(titular) then "Ir al relevo del Farero" else "Seguir al Molino"
	seguirMolino.Enabled = not descubrir.Enabled and fase ~= "Combate" and fase ~= "Presentacion" and fase ~= "PresentacionFuria"
		and fase ~= "FuriaAgotada" and fase ~= "Gana"
		and titular:GetAttribute("MiradorGeoda") == true and tienePedernal
	if tienePedernal then mostrarEscudo(root, t) end
	if fase == "Presentacion" or fase == "PresentacionFuria" then
		if t >= hasta then
			entrarEnCombate()
		else
			local duracion = if enFuria then ConstantesCombate.DURACION_INTRO_FURIA else DURACION_INTRO
			local progreso = math.clamp((t - inicioAtaque) / duracion, 0, 1)
			if enFuria and pulsoIntroPendiente and progreso >= 0.54 then
				pulsoIntroPendiente = false
				explosion(posicion, CORAL, 10.2, 0.59)
			end
			local agachado = (1 - math.min(progreso / 0.65, 1)) ^ 2
			local golpe = math.max(0, 1 - math.abs(progreso - 0.68) / 0.12)
			local cuerpo = CFrame.lookAt(posicion, posicion + direccion) * CFrame.new(0, -1.35 * agachado - golpe * 0.54, 0)
			guardian:PivotTo(cuerpo * CFrame.Angles(math.rad(-15 * agachado - 7 * golpe), 0, 0))
			visual:pose("Presentacion", progreso)
		end
	elseif fase == "Combate" then
		jugarCombate(root, h, dt, t)
	elseif tienePedernal then
		actualizarSalida(root, h, t, dt)
	end
	if jugador == titular then acompanar(root) end
end
