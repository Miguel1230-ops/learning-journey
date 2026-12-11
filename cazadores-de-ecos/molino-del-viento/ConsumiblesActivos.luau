--!strict
-- S4.5 v1
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ConsumiblesActivos = {}

type EstadoJugador = {
	tonicoHasta: number,
	cooldown: { [string]: number },
	conexionLatido: RBXScriptConnection?,
	conexionMuerte: RBXScriptConnection?,
}

local activos: { [Player]: EstadoJugador } = {}

local COOLDOWN = 1.5
local DURACION_TONICO = 30
local MULTIPLICADOR_TONICO = 1.3
local VELOCIDAD_BASE = 16
local TOPE_VELOCIDAD = 1.6
local INTERVALO_REVISOR = 0.5

local ZONAS_PROHIBIDAS = { "EnCueva", "EnMolino", "EnFaro", "EnEncargoPedernal" }

local function obtenerConsumirBindable(): BindableFunction?
	local progreso = ServerScriptService:FindFirstChild("ConsumirConsumible")
	if progreso and progreso:IsA("BindableFunction") then
		return progreso
	end
	return nil
end

local function estaEnZonaProhibida(jugador: Player): boolean
	for _, attr in ipairs(ZONAS_PROHIBIDAS) do
		if jugador:GetAttribute(attr) == true then
			return true
		end
	end
	if jugador:GetAttribute("FaseNido") == "Defensa" then
		return true
	end
	return false
end

local function obtenerDestinoInicio(): CFrame?
	local isla = Workspace:FindFirstChild("IslaDelViento")
	local inicio = if isla then isla:FindFirstChild("Inicio") else nil
	if not inicio then
		return nil
	end
	if inicio:IsA("BasePart") then
		return CFrame.new(inicio.Position + Vector3.new(0, 3, 0))
	end
	if inicio:IsA("Model") then
		return inicio:GetPivot() + Vector3.new(0, 3, 0)
	end
	return nil
end

local function desconectarVigilancia(estado: EstadoJugador)
	if estado.conexionLatido then
		estado.conexionLatido:Disconnect()
		estado.conexionLatido = nil
	end
	if estado.conexionMuerte then
		estado.conexionMuerte:Disconnect()
		estado.conexionMuerte = nil
	end
end

local function iniciarVigilanciaTonico(jugador: Player, estado: EstadoJugador, humanoide: Humanoid)
	desconectarVigilancia(estado)
	estado.conexionMuerte = humanoide.Died:Connect(function()
		ConsumiblesActivos.limpiar(jugador)
	end)
	local acumulado = 0
	estado.conexionLatido = RunService.Heartbeat:Connect(function(dt)
		acumulado += dt
		if acumulado < INTERVALO_REVISOR then
			return
		end
		acumulado = 0
		if os.clock() >= estado.tonicoHasta then
			desconectarVigilancia(estado)
			estado.tonicoHasta = 0
			local personaje = jugador.Character
			local h = if personaje then personaje:FindFirstChildOfClass("Humanoid") else nil
			if h and h.Health > 0 then
				h.WalkSpeed = VELOCIDAD_BASE
			end
		end
	end)
end

function ConsumiblesActivos.usar(jugador: Player, id: string): (boolean, string, number?)
	if typeof(jugador) ~= "Instance" or not jugador:IsA("Player") or jugador.Parent ~= Players then
		return false, "JugadorInvalido", nil
	end
	if type(id) ~= "string" or (id ~= "TonicoVelocidad" and id ~= "AmuletoRetorno") then
		return false, "ConsumibleDesconocido", nil
	end

	local personaje = jugador.Character
	local humanoide = if personaje then personaje:FindFirstChildOfClass("Humanoid") else nil
	local root = if personaje then personaje:FindFirstChild("HumanoidRootPart") else nil
	if not personaje or not humanoide or humanoide.Health <= 0 or not root or not root:IsA("BasePart") then
		return false, "PersonajeNoVivo", nil
	end

	if estaEnZonaProhibida(jugador) then
		return false, "ZonaProhibida", nil
	end

	local destinoInicio: CFrame? = nil
	if id == "AmuletoRetorno" then
		destinoInicio = obtenerDestinoInicio()
		if not destinoInicio then
			return false, "SinDestino", nil
		end
	end

	local ahora = os.clock()
	local estado = activos[jugador]
	if not estado then
		estado = { tonicoHasta = 0, cooldown = {}, conexionLatido = nil, conexionMuerte = nil }
		activos[jugador] = estado
	end

	if ahora < (estado.cooldown[id] or 0) then
		return false, "EnCooldown", nil
	end

	local consumir = obtenerConsumirBindable()
	if not consumir then
		return false, "ServicioNoDisponible", nil
	end

	local okConsumo, motivo = consumir:Invoke(jugador, id)
	if not okConsumo then
		return false, if type(motivo) == "string" then motivo else "SinCargas", nil
	end

	estado.cooldown[id] = ahora + COOLDOWN

	if id == "TonicoVelocidad" then
		estado.tonicoHasta = ahora + DURACION_TONICO
		local mult = ConsumiblesActivos.multiplicadorDeVelocidad(jugador, ahora)
		humanoide.WalkSpeed = VELOCIDAD_BASE * mult
		iniciarVigilanciaTonico(jugador, estado, humanoide)
		return true, "Ok", DURACION_TONICO
	elseif id == "AmuletoRetorno" and destinoInicio then
		personaje:PivotTo(destinoInicio)
		root.AssemblyLinearVelocity = Vector3.zero
		return true, "Ok", nil
	end

	return false, "ConsumibleDesconocido", nil
end

function ConsumiblesActivos.multiplicadorDeVelocidad(jugador: Player, ahora: number?): number
	local estado = activos[jugador]
	if not estado then
		return 1.0
	end
	local t = ahora or os.clock()
	if t < estado.tonicoHasta then
		return math.min(MULTIPLICADOR_TONICO, TOPE_VELOCIDAD)
	end
	return 1.0
end

function ConsumiblesActivos.limpiar(jugador: Player): ()
	local estado = activos[jugador]
	if estado then
		desconectarVigilancia(estado)
		activos[jugador] = nil
	end
	local personaje = jugador.Character
	local humanoide = if personaje then personaje:FindFirstChildOfClass("Humanoid") else nil
	if humanoide then
		humanoide.WalkSpeed = VELOCIDAD_BASE
	end
end

Players.PlayerRemoving:Connect(function(jugador)
	local estado = activos[jugador]
	if estado then
		desconectarVigilancia(estado)
		activos[jugador] = nil
	end
end)

return ConsumiblesActivos
