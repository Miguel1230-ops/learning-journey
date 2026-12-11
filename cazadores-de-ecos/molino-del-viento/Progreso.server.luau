-- S4.5 v1
-- S1-BUG11 v1, S1-BUG13 v1, S15-FIX03 v1
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Datos = require(script.Parent:WaitForChild("ProgresoDatos"))
local NOMBRE_ALMACEN = "CazadoresDeEcos_Progreso"
local ESPERA_GUARDADO = 3
local ESPERA_REINTENTO = 22

local enStudio = RunService:IsStudio()
local enExperienciaPublicada = game.GameId > 0 and game.PlaceId > 0
local permiteNube = enExperienciaPublicada and (not enStudio or script:GetAttribute("PermitirNubeEnStudio") == true)
local nube
if permiteNube then
	-- Una prueba de Studio con API habilitada usa un ámbito separado.
	local alcance = if enStudio then "pruebasStudio" else "jugadores"
	local ok, almacen = pcall(DataStoreService.GetDataStore, DataStoreService, NOMBRE_ALMACEN, alcance)
	if ok then
		nube = almacen
	else
		warn("[Cazadores de Ecos] El almacén no está disponible. El progreso dura esta partida.")
	end
end

local memoria = Datos.Memoria()
local sesiones = {}

local function indicar(ficha, estado)
	if ficha.jugador.Parent == Players then
		ficha.jugador:SetAttribute("EstadoGuardado", if ficha.nube then estado else "Sesion")
	end
end

local function publicarEconomia(ficha)
	local jugador = ficha.jugador
	if jugador.Parent ~= Players then
		return
	end
	for atributo, valor in pairs(Datos.Calcular(ficha.avance)) do
		jugador:SetAttribute(atributo, valor)
	end
	jugador:SetAttribute("MonedasGanadasEnCaza", ficha.avance.MonedasGanadasEnCaza or 0)
	jugador:SetAttribute("UltimoIdCicloCaza", ficha.avance.UltimoIdCicloCaza or 0)
	jugador:SetAttribute("CazaEnfriamientoHasta", ficha.avance.CazaEnfriamientoHasta or 0)
end

local function aplicar(ficha, datos)
	local combinado = Datos.Fusionar(datos, ficha.avance)
	local cambioVisible = false
	for _, atributo in ipairs(Datos.Claves) do
		if combinado[atributo] then
			ficha.avance[atributo] = true
			if ficha.jugador.Parent == Players and ficha.jugador:GetAttribute(atributo) ~= true then
				ficha.jugador:SetAttribute(atributo, true)
				cambioVisible = true
			end
		end
	end
	if combinado.RevisionEquipo >= (ficha.avance.RevisionEquipo or 0) then
		ficha.avance.RevisionEquipo = combinado.RevisionEquipo
		ficha.avance.PlaneadorEquipado = combinado.PlaneadorEquipado
		if ficha.jugador.Parent == Players then
			ficha.jugador:SetAttribute("PlaneadorEquipado", combinado.PlaneadorEquipado)
		end
	end
	for id in pairs(Datos.CONSUMIBLES) do
		local campo = id .. "Cargas"
		ficha.avance[campo] = combinado[campo]
		if ficha.jugador.Parent == Players then
			ficha.jugador:SetAttribute(campo, combinado[campo])
		end
	end
	ficha.avance.MonedasGanadasEnCaza = combinado.MonedasGanadasEnCaza
	ficha.avance.UltimoIdCicloCaza = combinado.UltimoIdCicloCaza
	ficha.avance.CazaEnfriamientoHasta = combinado.CazaEnfriamientoHasta
	ficha.avance.MonedasGastadasEnConsumibles = combinado.MonedasGastadasEnConsumibles
	ficha.avance.MonedasGastadasEnFuria = combinado.MonedasGastadasEnFuria
	ficha.avance.MonedasGastadasEnEntrenamiento = combinado.MonedasGastadasEnEntrenamiento
	for id in pairs(Datos.STATS) do
		local campo = id .. "Nivel"
		ficha.avance[campo] = combinado[campo]
		if ficha.jugador.Parent == Players then
			ficha.jugador:SetAttribute(campo, combinado[campo])
		end
	end
	ficha.avance.FuriaIntento = combinado.FuriaIntento
	ficha.avance.FuriaEstado = combinado.FuriaEstado
	ficha.avance.BastonEstilo = combinado.BastonEstilo
	if ficha.jugador.Parent == Players then
		ficha.jugador:SetAttribute("PrecioFuria", Datos.PrecioFuria(combinado))
		ficha.jugador:SetAttribute("BastonEstilo", combinado.BastonEstilo)
	end
	publicarEconomia(ficha)
	if cambioVisible and ficha.jugador.Parent == Players then
		local revision = ficha.jugador:GetAttribute("ProgresoRevision") or 0
		ficha.jugador:SetAttribute("ProgresoRevision", revision + 1)
	end
end

local function guardar(ficha, intentos)
	if ficha.guardando or ficha.comprando or ficha.revision == ficha.guardada then
		return
	end

	ficha.guardando = true
	local revision = ficha.revision
	local datos = table.clone(ficha.avance)
	local guardado, fallo
	for intento = 1, intentos do
		guardado, fallo = Datos.Escribir(ficha.almacen, ficha.clave, datos)
		if guardado then
			break
		end
		if intento < intentos then
			task.wait(intento * 0.7)
		end
	end

	if guardado then
		ficha.guardada = math.max(ficha.guardada, revision)
		ficha.cargaConfirmada = true
		aplicar(ficha, guardado)
		indicar(ficha, if ficha.guardada == ficha.revision then "Guardado" else "SinGuardar")
	else
		if not ficha.cerrando then
			indicar(ficha, "Reintentando")
		else
			indicar(ficha, "SinGuardar")
		end
		warn("[Cazadores de Ecos] Falló el guardado del progreso:", fallo)
	end
	ficha.guardando = false
end

local function programarGuardado(ficha, demora)
	if ficha.programada or ficha.cerrando or not ficha.lista or ficha.revision == ficha.guardada then
		return
	end

	ficha.programada = true
	task.delay(demora, function()
		if ficha.cerrando then
			return
		end
		guardar(ficha, 3)
		ficha.programada = false
		local espera = if ficha.jugador:GetAttribute("EstadoGuardado") == "Reintentando"
			then ESPERA_REINTENTO else ESPERA_GUARDADO
		programarGuardado(ficha, espera)
	end)
end

local function anotarCambio(ficha)
	publicarEconomia(ficha)
	indicar(ficha, "SinGuardar")
	programarGuardado(ficha, ESPERA_GUARDADO)
end

local function cargar(ficha)
	local ok, datos
	for intento = 1, 3 do
		if ficha.cerrando then
			return
		end
		ok, datos = pcall(ficha.almacen.GetAsync, ficha.almacen, ficha.clave)
		if ok and (datos == nil or type(datos) == "table") then
			break
		end
		ok = false
		if intento < 3 then
			task.wait(intento * 0.7)
		end
	end

	-- GetAsync puede devolver una lectura anterior a una transacción ya confirmada.
	if ficha.cerrando or ficha.jugador.Parent ~= Players or ficha.cargaConfirmada then
		return
	end
	if ok then
		ficha.cargaConfirmada = true
		aplicar(ficha, datos)
		indicar(ficha, if ficha.revision == ficha.guardada then "Guardado" else "SinGuardar")
	else
		indicar(ficha, "Reintentando")
		task.delay(ESPERA_REINTENTO, function()
			if not ficha.cerrando and not ficha.cargaConfirmada then
				cargar(ficha)
			end
		end)
	end

	ficha.lista = true
	ficha.jugador:SetAttribute("ProgresoListo", true)
	programarGuardado(ficha, ESPERA_GUARDADO)
end

local function capturar(ficha, nombre)
	if nombre == "MejoraPedernal" or nombre == "PlaneadorAvanzado"
		or nombre == "FuriaDerrotada" or nombre == "BastonFuria"
		or (nombre == "EncargoPedernal" and not ficha.avance.MejoraPedernal) then
		return false
	end
	if ficha.avance[nombre] or ficha.jugador:GetAttribute(nombre) ~= true then
		return false
	end
	ficha.avance[nombre] = true
	ficha.revision += 1
	return true
end

local function recibir(jugador)
	if sesiones[jugador] or jugador.Parent ~= Players then
		return
	end

	local almacen = if nube and jugador.UserId > 0 then nube else memoria
	local ficha = {
		jugador = jugador,
		almacen = almacen,
		nube = almacen == nube,
		clave = "jugador:" .. jugador.UserId,
		avance = {},
		observadores = {},
		revision = 0,
		guardada = 0,
	}
	sesiones[jugador] = ficha
	jugador:SetAttribute("ModoGuardado", if ficha.nube then "Nube" else "Sesion")
	jugador:SetAttribute("ProgresoListo", false)
	jugador:SetAttribute("ProgresoRevision", 0)
	jugador:SetAttribute("PrecioFuria", Datos.PrecioFuria(ficha.avance))
	jugador:SetAttribute("BastonEstilo", "Clasico")
	indicar(ficha, "Cargando")

	for _, nombre in ipairs(Datos.Claves) do
		if jugador:GetAttribute(nombre) == nil then
			jugador:SetAttribute(nombre, false)
		end
		local function anotar()
			if ficha.cerrando or not capturar(ficha, nombre) then
				return
			end
			anotarCambio(ficha)
		end
		table.insert(ficha.observadores, jugador:GetAttributeChangedSignal(nombre):Connect(anotar))
		anotar()
	end
	publicarEconomia(ficha)
	task.spawn(cargar, ficha)
end

local function tramitar(jugador, opcion, validar, escribir)
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando or ficha.jugador.Parent ~= Players then
		return false, "ProgresoNoListo"
	end
	-- Serializar lecturas y escrituras del perfil, incluidas las cargas.
	local esperarCompra = escribir == Datos.Consumir or escribir == Datos.RegistrarMuerteFuria
		or escribir == Datos.RecompensarFuria
	while ficha.guardando or (esperarCompra and ficha.comprando) do
		if ficha.cerrando or jugador.Parent ~= Players then return false, "ProgresoNoListo" end
		task.wait()
	end
	if ficha.cerrando or jugador.Parent ~= Players then return false, "ProgresoNoListo" end
	if ficha.comprando then
		return false, "Comprando"
	end
	if permiteNube and jugador.UserId > 0 and not ficha.nube then
		return false, "GuardadoNoDisponible"
	end

	local revisionAnterior = ficha.revision
	for _, nombre in ipairs(Datos.Claves) do
		capturar(ficha, nombre)
	end
	if ficha.revision ~= revisionAnterior then
		anotarCambio(ficha)
	end
	local puede, motivo = validar(ficha.avance, opcion)
	if not puede then
		return false, motivo
	end
	if escribir == Datos.Equipar then
		if os.clock() < (ficha.proximoEquipo or 0) then
			return false, "Comprando"
		end
		ficha.proximoEquipo = os.clock() + 0.5
	end

	ficha.comprando = true
	local revision = ficha.revision
	local perfil, resultado = escribir(ficha.almacen, ficha.clave, table.clone(ficha.avance), opcion)
	ficha.comprando = false
	if not perfil then
		indicar(ficha, "Reintentando")
		warn("[Cazadores de Ecos] No se pudo confirmar el cambio de equipo:", resultado)
		local codigo = if type(resultado) == "string" and Datos.MOTIVOS[resultado]
			then resultado else "GuardadoNoDisponible"
		return false, codigo
	end
	ficha.guardada = math.max(ficha.guardada, revision)
	ficha.cargaConfirmada = true
	aplicar(ficha, perfil)
	indicar(ficha, if ficha.guardada == ficha.revision then "Guardado" else "SinGuardar")
	programarGuardado(ficha, ESPERA_GUARDADO)
	local precioFuria = if escribir == Datos.CobrarEntradaFuria and resultado == "Ok" then perfil.FuriaPrecioCobrado else nil
	return resultado == "Comprada" or resultado == "Equipado" or resultado == "Ok", resultado, precioFuria
end

local ingresoCaza = Instance.new("BindableFunction")
ingresoCaza.Name = "RegistrarIngresoCaza"
ingresoCaza.OnInvoke = function(jugador, idCiclo, pago, enfriamientoHasta)
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando or jugador.Parent ~= Players then
		return false, "ProgresoNoListo"
	end
	if not Datos.IdCicloCazaValido(idCiclo) then
		return false, "CicloInvalido"
	end
	if idCiclo <= (ficha.avance.UltimoIdCicloCaza or 0) then return true, "Ok" end
	local ahora = workspace:GetServerTimeNow()
	if ahora < (ficha.proximoIngresoCaza or 0) then return false, "Comprando" end
	ficha.proximoIngresoCaza = ahora + 1

	local _, motivoPago = Datos.AplicarIngresoCaza({}, pago)
	if motivoPago ~= "Ok" then return false, motivoPago end
	if type(enfriamientoHasta) ~= "number" or not (enfriamientoHasta > ahora) or enfriamientoHasta == math.huge then
		return false, "CicloInvalido"
	end
	return tramitar(jugador, { id = idCiclo, pago = pago, hasta = enfriamientoHasta, ahora = ahora },
		function() return true end, Datos.RegistrarIngresoCaza)
end
ingresoCaza.Parent = script.Parent

local function publicarCompra(nombre, producto, validar)
	local compra = Instance.new("BindableFunction")
	compra.Name = nombre
	compra.OnInvoke = function(jugador)
		return tramitar(jugador, producto, validar, Datos.Comprar)
	end
	compra.Parent = script.Parent
end

publicarCompra("ComprarMejoraRefugio", "MejoraPedernal", Datos.PuedeComprarPedernal)
publicarCompra("ComprarPlaneadorRefugio", "PlaneadorAvanzado", Datos.PuedeComprarPlaneador)

local equipar = Instance.new("BindableFunction")
equipar.Name = "EquiparPlaneadorRefugio"
equipar.OnInvoke = function(jugador, eleccion)
	return tramitar(jugador, eleccion, Datos.PuedeEquipar, Datos.Equipar)
end
equipar.Parent = script.Parent

local function publicarConsumible(nombre, id)
	local compra = Instance.new("BindableFunction")
	compra.Name = nombre
	compra.OnInvoke = function(jugador)
		return tramitar(jugador, id, Datos.PuedeComprarConsumible, Datos.ComprarConsumible)
	end
	compra.Parent = script.Parent
	return compra
end

local comprasConsumibles = {
	PocionResonancia = publicarConsumible("ComprarPocionResonancia", "PocionResonancia"),
	CristalRefuerzo = publicarConsumible("ComprarCristalRefuerzo", "CristalRefuerzo"),
	TonicoVelocidad = publicarConsumible("ComprarTonicoVelocidad", "TonicoVelocidad"),
	AmuletoRetorno = publicarConsumible("ComprarAmuletoRetorno", "AmuletoRetorno"),
}
local consumir = Instance.new("BindableFunction")
consumir.Name = "ConsumirConsumible"
consumir.OnInvoke = function(jugador, id)
	return tramitar(jugador, id, Datos.PuedeConsumir, Datos.Consumir)
end
consumir.Parent = script.Parent

local compraRemota = Instance.new("RemoteFunction")
compraRemota.Name = "ComprarConsumible"
compraRemota.OnServerInvoke = function(jugador, id)
	local compra = if type(id) == "string" then comprasConsumibles[id] else nil
	if not compra then return false, "ConsumibleDesconocido" end
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando then return false, "ProgresoNoListo" end
	local ahora = os.clock()
	if ahora < (ficha.proximaCompraConsumible or 0) then return false, "Comprando" end
	ficha.proximaCompraConsumible = ahora + 0.5
	return compra:Invoke(jugador)
end
compraRemota.Parent = ReplicatedStorage

local ConsumiblesActivos = require(script.Parent:WaitForChild("ConsumiblesActivos"))
local usarRemoto = Instance.new("RemoteFunction")
usarRemoto.Name = "UsarConsumible"
usarRemoto.OnServerInvoke = function(jugador, payload)
	local id = if type(payload) == "table" then payload.id elseif type(payload) == "string" then payload else nil
	if type(id) ~= "string" or not Datos.CONSUMIBLES[id] then
		return false, "ConsumibleDesconocido"
	end
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando then
		return false, "ProgresoNoListo"
	end
	local ahora = os.clock()
	if ahora < (ficha.proximoUsoConsumible or 0) then
		return false, "EnCooldown"
	end
	ficha.proximoUsoConsumible = ahora + 0.5
	return ConsumiblesActivos.usar(jugador, id)
end
usarRemoto.Parent = ReplicatedStorage

local mejorarStatBindable = Instance.new("BindableFunction")
mejorarStatBindable.Name = "MejorarStat"
mejorarStatBindable.OnInvoke = function(jugador, payload)
	local stat = if type(payload) == "table" then payload.stat elseif type(payload) == "string" then payload else nil
	return tramitar(jugador, stat, Datos.PuedeMejorarStat, Datos.MejorarStat)
end
mejorarStatBindable.Parent = script.Parent

local mejorarStatRemoto = Instance.new("RemoteFunction")
mejorarStatRemoto.Name = "MejorarStat"
mejorarStatRemoto.OnServerInvoke = function(jugador, payload)
	local stat = if type(payload) == "table" then payload.stat elseif type(payload) == "string" then payload else nil
	if type(stat) ~= "string" or not Datos.STATS[stat] then
		return false, "StatDesconocido"
	end
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando then
		return false, "ProgresoNoListo"
	end
	local ahora = os.clock()
	if ahora < (ficha.proximaMejoraStat or 0) then
		return false, "Comprando"
	end
	ficha.proximaMejoraStat = ahora + 0.5
	return mejorarStatBindable:Invoke(jugador, stat)
end
-- S4-6 v1
for id, def in pairs(Datos.STATS) do
	mejorarStatRemoto:SetAttribute(id .. "Vendible", def.vendible == true)
end
mejorarStatRemoto.Parent = ReplicatedStorage

local cobrarFuria = Instance.new("BindableFunction")
cobrarFuria.Name = "CobrarEntradaFuria"
cobrarFuria.OnInvoke = function(jugador)
	local ficha = sesiones[jugador]
	if not ficha then return false, "ProgresoNoListo" end
	if ficha.cobrandoFuria then return false, "Comprando" end
	ficha.cobrandoFuria = true
	local intento = ficha.intentoFuriaPendiente or HttpService:GenerateGUID(false)
	ficha.intentoFuriaPendiente = intento
	local ok, motivo, precio = tramitar(jugador, intento, Datos.PuedeCobrarEntradaFuria, Datos.CobrarEntradaFuria)
	if ok or motivo ~= "GuardadoNoDisponible" then ficha.intentoFuriaPendiente = nil end
	ficha.cobrandoFuria = false
	return ok, motivo, if ok then intento else nil, precio
end
cobrarFuria.Parent = script.Parent

local function publicarResultadoFuria(nombre, validar, escribir)
	local resultado = Instance.new("BindableFunction")
	resultado.Name = nombre
	resultado.OnInvoke = function(jugador, intento)
		return tramitar(jugador, intento, validar, escribir)
	end
	resultado.Parent = script.Parent
end

publicarResultadoFuria("RegistrarMuerteFuria", Datos.PuedeRegistrarMuerteFuria, Datos.RegistrarMuerteFuria)
publicarResultadoFuria("RecompensarFuria", Datos.PuedeRecompensarFuria, Datos.RecompensarFuria)

local cambiarEstilo = Instance.new("BindableFunction")
cambiarEstilo.Name = "CambiarEstiloBaston"
cambiarEstilo.OnInvoke = function(jugador, estilo)
	return tramitar(jugador, estilo, Datos.PuedeCambiarEstiloBaston, Datos.CambiarEstiloBaston)
end
cambiarEstilo.Parent = script.Parent

local estiloRemoto = Instance.new("RemoteFunction")
estiloRemoto.Name = "CambiarEstiloBaston"
estiloRemoto.OnServerInvoke = function(jugador, estilo)
	if estilo ~= "Clasico" and estilo ~= "Furia" then return false, "EstiloDesconocido" end
	local ficha = sesiones[jugador]
	if not ficha or not ficha.lista or ficha.cerrando then return false, "ProgresoNoListo" end
	local ahora = os.clock()
	if ahora < (ficha.proximoEstiloBaston or 0) then return false, "Comprando" end
	ficha.proximoEstiloBaston = ahora + 0.5
	if ficha.avance.BastonEstilo == estilo then return true, "Ok" end
	return cambiarEstilo:Invoke(jugador, estilo)
end
estiloRemoto.Parent = ReplicatedStorage

local function cerrar(ficha, limite)
	if ficha.cerrando then
		return
	end
	ficha.cerrando = true
	for _, nombre in ipairs(Datos.Claves) do
		capturar(ficha, nombre)
	end
	for _, conexion in ipairs(ficha.observadores) do
		conexion:Disconnect()
	end

	while (ficha.guardando or ficha.comprando) and os.clock() < limite do
		task.wait()
	end
	if os.clock() < limite - 1 then
		guardar(ficha, 1)
	else
		warn("[Cazadores de Ecos] Tiempo insuficiente para guardado final al cerrar.")
	end
	sesiones[ficha.jugador] = nil
end

Players.PlayerAdded:Connect(recibir)
Players.PlayerRemoving:Connect(function(jugador)
	local ficha = sesiones[jugador]
	if ficha then
		cerrar(ficha, os.clock() + 12)
	end
end)
for _, jugador in ipairs(Players:GetPlayers()) do
	recibir(jugador)
end

game:BindToClose(function()
	local limite = os.clock() + 27
	for _, ficha in pairs(sesiones) do
		task.spawn(cerrar, ficha, limite)
	end
	while next(sesiones) and os.clock() < limite do
		task.wait()
	end
end)
