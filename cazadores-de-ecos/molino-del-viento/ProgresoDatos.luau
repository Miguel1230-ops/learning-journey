-- S4.5 v1
-- S4-1 v1
local ProgresoDatos = {}

ProgresoDatos.PrecioMejoraPedernal = 60
ProgresoDatos.PrecioPlaneadorAvanzado = 65

ProgresoDatos.Claves = table.freeze({
	"Cometa",
	"VigiasDerrotados",
	"Vendaval",
	"Refugio",
	"Cornisa",
	"Pedernal",
	"Rebote",
	"TesoroRevelado",
	"MiradorGeoda",
	"SelloGeoda",
	"MolinoVista",
	"Lucero",
	"MejoraPedernal",
	"EncargoPedernal",
	"PlaneadorAvanzado",
	"LenteGeoda",
	"ConsejoGeoda",
	"ConsejoLente",
	"FaroEncendido",
	"Prisma",
	"Nimbo",
	"NimboAurora",
	"FuriaDerrotada",
	"BastonFuria",
})

local premios = {
	Cometa = { 40, 20 },
	Pedernal = { 50, 30 },
	Lucero = { 70, 50 },
	Vendaval = { 20, 10 },
	Rebote = { 30, 15 },
	FaroEncendido = { 65, 45 },
	Prisma = { 35, 20 },
	FuriaDerrotada = { 100, 60 },
}

local XP_NIVEL_DOS = 100
local XP_ENCARGO = 40
local MONEDAS_ENCARGO = 25
local PRECIO_ENTRADA_FURIA = 20
local PRECIO_REINTENTO_FURIA = 15

local function gananciasDeExpedicion(datos)
	local experiencia, monedas = 0, 0
	for nombre, premio in pairs(premios) do
		if datos[nombre] then
			experiencia += premio[1]
			monedas += premio[2]
		end
	end
	return experiencia, monedas
end

-- S1-BUG10 v1, S1-BUG14 v1
ProgresoDatos.CONSUMIBLES = table.freeze({
	PocionResonancia = table.freeze({ id = "PocionResonancia", precio = 15, cargasMax = 3, vendible = true }),
	CristalRefuerzo = table.freeze({ id = "CristalRefuerzo", precio = 20, cargasMax = 1, vendible = true }),
	TonicoVelocidad = table.freeze({ id = "TonicoVelocidad", precio = 12, cargasMax = 3, vendible = true }),
	AmuletoRetorno = table.freeze({ id = "AmuletoRetorno", precio = 10, cargasMax = 5, vendible = true }),
})

local function sanearNumero(valor, maximo)
	if type(valor) ~= "number" or valor ~= valor or valor == math.huge or valor == -math.huge then
		return 0
	end
	return math.clamp(math.floor(valor), 0, maximo or math.huge)
end

local function normalizar(datos)
	local limpio = {}
	for _, nombre in ipairs(ProgresoDatos.Claves) do
		limpio[nombre] = type(datos) == "table" and datos[nombre] == true
	end

	-- Una recompensa del final de la ruta también prueba sus pasos previos.
	limpio.Nimbo = limpio.Nimbo or limpio.NimboAurora
	limpio.Prisma = limpio.Prisma or limpio.Nimbo
	limpio.LenteGeoda = limpio.LenteGeoda or limpio.Prisma
	limpio.FaroEncendido = limpio.FaroEncendido or limpio.Prisma
	limpio.Lucero = limpio.Lucero or limpio.FaroEncendido
	limpio.Vendaval = limpio.Vendaval or limpio.Cornisa
	limpio.Rebote = limpio.Rebote or limpio.SelloGeoda
	limpio.Pedernal = limpio.Pedernal or limpio.Rebote or limpio.TesoroRevelado
		or limpio.MiradorGeoda or limpio.Lucero or limpio.LenteGeoda
	limpio.Cometa = limpio.Cometa or limpio.Vendaval or limpio.Refugio or limpio.Lucero
	limpio.VigiasDerrotados = limpio.VigiasDerrotados or limpio.Cometa
	limpio.TesoroRevelado = limpio.Pedernal
	limpio.MolinoVista = limpio.MolinoVista or limpio.Lucero
	-- Permanencia (D2): solo se bajan compras si falta el requisito base.
	limpio.MejoraPedernal = limpio.MejoraPedernal and limpio.Pedernal
	limpio.EncargoPedernal = limpio.EncargoPedernal and limpio.MejoraPedernal
	limpio.PlaneadorAvanzado = limpio.PlaneadorAvanzado and limpio.Cometa
	return limpio
end

function ProgresoDatos.Normalizar(datos)
	local limpio = normalizar(datos)
	local perfil = if type(datos) == "table" then datos else {}
	for id, def in pairs(ProgresoDatos.CONSUMIBLES) do
		local campo = id .. "Cargas"
		limpio[campo] = sanearNumero(perfil[campo], def.cargasMax)
	end
	limpio.MonedasGastadasEnConsumibles = sanearNumero(perfil.MonedasGastadasEnConsumibles)
	limpio.MonedasGastadasEnFuria = sanearNumero(perfil.MonedasGastadasEnFuria)
	for id, def in pairs(ProgresoDatos.STATS) do
		limpio[id .. "Nivel"] = sanearNumero(perfil[id .. "Nivel"], def.nivelMax)
	end
	limpio.MonedasGastadasEnEntrenamiento = sanearNumero(perfil.MonedasGastadasEnEntrenamiento)
	limpio.UltimoIdCicloCaza = sanearNumero(perfil.UltimoIdCicloCaza)
	limpio.CazaEnfriamientoHasta = sanearNumero(perfil.CazaEnfriamientoHasta)
	limpio.MonedasGanadasEnCaza = sanearNumero(perfil.MonedasGanadasEnCaza, ProgresoDatos.TOPE_INGRESO_CAZA)
	limpio.BastonEstilo = if limpio.BastonFuria and perfil.BastonEstilo == "Furia" then "Furia" else "Clasico"
	local intento = perfil.FuriaIntento
	local estado = perfil.FuriaEstado
	local precio = perfil.FuriaPrecioCobrado
	if type(intento) == "string" and #intento > 0 and #intento <= 64
		and (estado == "EnCurso" or estado == "Murio" or estado == "Victoria")
		and (precio == PRECIO_ENTRADA_FURIA or precio == PRECIO_REINTENTO_FURIA) then
		limpio.FuriaIntento = intento
		limpio.FuriaEstado = estado
		limpio.FuriaPrecioCobrado = precio
	end
	return limpio
end

function ProgresoDatos.Calcular(datos)
	local limpio = ProgresoDatos.Normalizar(datos)
	local experiencia, monedas = gananciasDeExpedicion(limpio)
	if limpio.EncargoPedernal then
		experiencia += XP_ENCARGO
		monedas += MONEDAS_ENCARGO
	end
	if limpio.MejoraPedernal then
		monedas -= ProgresoDatos.PrecioMejoraPedernal
	end
	if limpio.PlaneadorAvanzado then
		monedas -= ProgresoDatos.PrecioPlaneadorAvanzado
	end
	monedas += limpio.MonedasGanadasEnCaza
	monedas -= limpio.MonedasGastadasEnConsumibles + limpio.MonedasGastadasEnFuria + limpio.MonedasGastadasEnEntrenamiento
	if monedas < 0 then
		warn(("[ProgresoDatos] Saldo negativo heredado (%d monedas); nuevas compras bloqueadas."):format(monedas))
	end

	-- El nivel 2 requiere 100 XP totales. Cada tramo siguiente cuesta 20 XP más.
	local nivel, xpNivel, xpMeta = 1, experiencia, XP_NIVEL_DOS
	while xpNivel >= xpMeta do
		xpNivel -= xpMeta
		nivel += 1
		xpMeta += 20
	end
	return {
		Nivel = nivel,
		Experiencia = experiencia,
		Monedas = monedas,
		XpNivel = xpNivel,
		XpMeta = xpMeta,
	}
end

function ProgresoDatos.PuedeComprarPedernal(datos)
	local limpio = ProgresoDatos.Normalizar(datos)
	if limpio.MejoraPedernal then
		return false, "YaComprada"
	end
	if not limpio.Pedernal then
		return false, "FaltaPedernal"
	end
	local estado = ProgresoDatos.Calcular(limpio)
	if estado.Nivel < 2 then
		return false, "FaltaNivel"
	end
	if estado.Monedas < ProgresoDatos.PrecioMejoraPedernal then
		return false, "MonedasInsuficientes"
	end
	return true, "Comprada"
end

function ProgresoDatos.PuedeComprarPlaneador(datos)
	local limpio = ProgresoDatos.Normalizar(datos)
	if limpio.PlaneadorAvanzado then
		return false, "YaComprada"
	end
	if not limpio.Cometa then
		return false, "FaltaCometa"
	end
	if ProgresoDatos.Calcular(limpio).Monedas < ProgresoDatos.PrecioPlaneadorAvanzado then
		return false, "MonedasInsuficientes"
	end
	return true, "Comprada"
end

function ProgresoDatos.RecargaEscudo(datos)
	return if type(datos) == "table" and datos.MejoraPedernal == true then 2.65 else 3.95
end

local FLAGS_COMPRA = {
	MejoraPedernal = true,
	PlaneadorAvanzado = true,
}

function ProgresoDatos.Fusionar(anterior, ganado, opciones)
	if anterior ~= nil and type(anterior) ~= "table" then
		return nil
	end

	local compraValidada = if type(opciones) == "table" and type(opciones.compraValidada) == "table"
		then opciones.compraValidada else nil
	local guardado = ProgresoDatos.Normalizar(anterior)
	local conservado = if anterior then table.clone(anterior) else {}
	for _, nombre in ipairs(ProgresoDatos.Claves) do
		local enAnterior = conservado[nombre] == true
		local enGanado = type(ganado) == "table" and ganado[nombre] == true
		if FLAGS_COMPRA[nombre] then
			local validado = compraValidada ~= nil and compraValidada[nombre] == true
			conservado[nombre] = enAnterior or (enGanado and validado)
		else
			conservado[nombre] = enAnterior or enGanado
		end
	end
	-- La victoria y el bastón se registran en una única transacción de Furia.
	conservado.FuriaDerrotada = guardado.FuriaDerrotada
	conservado.BastonFuria = guardado.BastonFuria
	for nombre, obtenido in pairs(normalizar(conservado)) do
		conservado[nombre] = obtenido
	end
	-- Los recibos antiguos equipaban el avanzado automáticamente. Una compra nueva
	-- parte del básico y solo una elección explícita puede cambiarlo.
	local eleccion = if anterior then anterior.PlaneadorEquipado else nil
	local usaAvanzado = eleccion == "Avanzado" or (eleccion == nil and guardado.PlaneadorAvanzado)
	conservado.PlaneadorEquipado = if usaAvanzado and conservado.PlaneadorAvanzado then "Avanzado" else "Basico"
	local revision = conservado.RevisionEquipo
	conservado.RevisionEquipo = if type(revision) == "number" and revision >= 0 and revision < math.huge
		then math.floor(revision) else 0
	local version = conservado.Version
	conservado.Version = if type(version) == "number" and version >= 3 then version else 3
	for id in pairs(ProgresoDatos.CONSUMIBLES) do
		local campo = id .. "Cargas"
		conservado[campo] = guardado[campo]
	end
	conservado.MonedasGastadasEnConsumibles = guardado.MonedasGastadasEnConsumibles
	conservado.MonedasGastadasEnFuria = guardado.MonedasGastadasEnFuria
	for id in pairs(ProgresoDatos.STATS) do
		conservado[id .. "Nivel"] = guardado[id .. "Nivel"] or 0
	end
	conservado.MonedasGastadasEnEntrenamiento = guardado.MonedasGastadasEnEntrenamiento or 0
	conservado.UltimoIdCicloCaza = guardado.UltimoIdCicloCaza
	conservado.CazaEnfriamientoHasta = guardado.CazaEnfriamientoHasta
	conservado.MonedasGanadasEnCaza = sanearNumero(guardado.MonedasGanadasEnCaza, ProgresoDatos.TOPE_INGRESO_CAZA)
	conservado.BastonEstilo = guardado.BastonEstilo
	conservado.FuriaIntento = guardado.FuriaIntento
	conservado.FuriaEstado = guardado.FuriaEstado
	conservado.FuriaPrecioCobrado = guardado.FuriaPrecioCobrado
	return conservado
end

-- S15-FIX03 v1
ProgresoDatos.PAGO_MAXIMO_CAZA = 240
ProgresoDatos.TOPE_INGRESO_CAZA = 1_000_000

ProgresoDatos.MOTIVOS = table.freeze({
	Enfriamiento = true,
	CicloInvalido = true,
	PagoInvalido = "PagoInvalido",
	LimiteAlcanzado = "LimiteAlcanzado",
	StatDesconocido = "StatDesconocido",
	NivelMaximo = "NivelMaximo",
	StackLleno = true,
	SinCargas = true,
	ConsumibleDesconocido = true,
	NoDisponible = true,
	Ok = true,
	Comprada = true,
	YaComprada = true,
	FaltaPedernal = true,
	FaltaCometa = true,
	FaltaNivel = true,
	MonedasInsuficientes = true,
	PerfilIlegible = true,
	GuardadoNoDisponible = true,
	FuriaYaDerrotada = true,
	IntentoFuriaInvalido = true,
	EstiloDesconocido = true,
	FaltaBastonFuria = true,
})

local FALLO_FORMATO_HEREDADO = "El perfil antiguo tiene un formato desconocido."

function ProgresoDatos.codigoDeFallo(fallo)
	if fallo == nil or fallo == "" then
		return "GuardadoNoDisponible"
	end
	if type(fallo) == "string" and ProgresoDatos.MOTIVOS[fallo] then
		return fallo
	end
	if fallo == FALLO_FORMATO_HEREDADO then
		return "PerfilIlegible"
	end
	warn("[ProgresoDatos] Fallo interno normalizado:", fallo)
	return "GuardadoNoDisponible"
end

local function actualizar(almacen, clave, transformar)
	local ok, resultado = pcall(function()
		return almacen:UpdateAsync(clave, function(anterior, informacionClave)
			local cambiado = transformar(anterior)
			if cambiado and informacionClave then
				return cambiado, informacionClave:GetUserIds(), informacionClave:GetMetadata()
			end
			return cambiado
		end)
	end)
	if ok and type(resultado) == "table" then
		return resultado
	end
	return nil, ProgresoDatos.codigoDeFallo(if ok then FALLO_FORMATO_HEREDADO else resultado)
end

function ProgresoDatos.Escribir(almacen, clave, ganado)
	return actualizar(almacen, clave, function(anterior)
		-- S3-F5: stats (Entrenamiento)
-- S4-6 v1
ProgresoDatos.STATS = table.freeze({
	Vitalidad  = table.freeze({ id = "Vitalidad",  precioBase = 20, nivelMax = 10, bonoPorNivel = 10, vendible = true }),
	Fuerza     = table.freeze({ id = "Fuerza",     precioBase = 30, nivelMax = 10, bonoPorNivel = 2, vendible = true }),
	Agilidad   = table.freeze({ id = "Agilidad",   precioBase = 25, nivelMax = 10, bonoPorNivel = 3, vendible = true }),
	Resonancia = table.freeze({ id = "Resonancia", precioBase = 35, nivelMax = 5,  bonoPorNivel = 5, vendible = true }),
	Suerte     = table.freeze({ id = "Suerte",     precioBase = 40, nivelMax = 5,  bonoPorNivel = 2, vendible = true }),
})

function ProgresoDatos.costoSiguienteNivel(id, nivelActual)
	local def = ProgresoDatos.STATS[id]
	if not def or nivelActual >= def.nivelMax then return nil end
	return def.precioBase * (nivelActual + 1)
end

function ProgresoDatos.PuedeMejorarStat(datos, id)
	local def = ProgresoDatos.STATS[id]
	if not def then return false, "StatDesconocido" end
	if def.vendible ~= true then return false, "NoDisponible" end
	local limpio = ProgresoDatos.Normalizar(datos)
	local nivel = limpio[id .. "Nivel"] or 0
	if nivel >= def.nivelMax then return false, "NivelMaximo" end
	local costo = ProgresoDatos.costoSiguienteNivel(id, nivel)
	if ProgresoDatos.Calcular(limpio).Monedas < costo then return false, "MonedasInsuficientes" end
	return true, "Ok"
end

function ProgresoDatos.AplicarMejoraStat(anterior, id)
	local perfil = ProgresoDatos.Fusionar(anterior)
	if not perfil then return nil, "PerfilIlegible" end
	local puede, motivo = ProgresoDatos.PuedeMejorarStat(perfil, id)
	if not puede then return nil, motivo end
	local nivel = perfil[id .. "Nivel"] or 0
	local costo = ProgresoDatos.costoSiguienteNivel(id, nivel)
	perfil[id .. "Nivel"] = nivel + 1
	perfil.MonedasGastadasEnEntrenamiento += costo
	return perfil, "Ok"
end

function ProgresoDatos.MejorarStat(almacen, clave, ganado, id)
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local combinado = ProgresoDatos.Fusionar(anterior, ganado)
		if not combinado then return nil end
		local actualizado, codigo = ProgresoDatos.AplicarMejoraStat(combinado, id)
		motivo = codigo
		return actualizado or combinado
	end)
	return perfil, if perfil then motivo else fallo
end

function ProgresoDatos.AplicarIngresoCaza(anterior, pago)
	if type(anterior) ~= "table" then
		return nil, "PerfilIlegible"
	end
	if type(pago) ~= "number" or pago ~= pago or pago == math.huge or pago == -math.huge
		or pago ~= math.floor(pago) or pago < 1 or pago > ProgresoDatos.PAGO_MAXIMO_CAZA then
		return nil, "PagoInvalido"
	end
	local actual = sanearNumero(anterior.MonedasGanadasEnCaza, ProgresoDatos.TOPE_INGRESO_CAZA)
	if actual + pago > ProgresoDatos.TOPE_INGRESO_CAZA then
		return nil, "LimiteAlcanzado"
	end
	local copia = {}
	for k, v in pairs(anterior) do
		copia[k] = v
	end
	copia.MonedasGanadasEnCaza = actual + pago
	return copia, "Ok"
end

return ProgresoDatos.Fusionar(anterior, ganado)
	end)
end

local validadores = {
	MejoraPedernal = ProgresoDatos.PuedeComprarPedernal,
	PlaneadorAvanzado = ProgresoDatos.PuedeComprarPlaneador,
}

function ProgresoDatos.Comprar(almacen, clave, ganado, producto)
	local validar = assert(validadores[producto], "Producto desconocido")
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local cambiado = ProgresoDatos.Fusionar(anterior, ganado)
		if not cambiado then
			return nil
		end
		-- UpdateAsync puede repetir la validación si otro servidor escribe primero.
		local permitido, causa = validar(cambiado)
		motivo = causa
		if permitido then
			cambiado[producto] = true
		end
		return cambiado
	end)
	if not perfil then
		return nil, fallo or "PerfilIlegible"
	end
	return perfil, motivo
end

function ProgresoDatos.PuedeEquipar(perfil, eleccion)
	if eleccion ~= "Basico" and eleccion ~= "Avanzado" then
		return false, "PlaneadorDesconocido"
	end
	if not perfil.Cometa then
		return false, "FaltaCometa"
	end
	if eleccion == "Avanzado" and not perfil.PlaneadorAvanzado then
		return false, "FaltaPlaneador"
	end
	return true, "Equipado"
end

function ProgresoDatos.Equipar(almacen, clave, ganado, eleccion)
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local cambiado = ProgresoDatos.Fusionar(anterior, ganado)
		if not cambiado then
			return nil
		end
		local permitido, causa = ProgresoDatos.PuedeEquipar(cambiado, eleccion)
		motivo = causa
		if permitido and cambiado.PlaneadorEquipado ~= eleccion then
			cambiado.PlaneadorEquipado = eleccion
			cambiado.RevisionEquipo += 1
		end
		return cambiado
	end)
	return perfil, if perfil then motivo else fallo
end

function ProgresoDatos.Memoria()
	local perfiles = {}
	local memoria = {}

	function memoria:GetAsync(clave)
		local perfil = perfiles[clave]
		return if perfil then table.clone(perfil) else nil
	end

	function memoria:UpdateAsync(clave, actualizar)
		local cambiado = actualizar(self:GetAsync(clave))
		if cambiado then
			perfiles[clave] = table.clone(cambiado)
		end
		return cambiado
	end

	return memoria
end

function ProgresoDatos.PuedeComprarConsumible(datos, id)
	local def = ProgresoDatos.CONSUMIBLES[id]
	if not def then return false, "ConsumibleDesconocido" end
	if not def.vendible then return false, "NoDisponible" end
	local limpio = ProgresoDatos.Normalizar(datos)
	if limpio[id .. "Cargas"] >= def.cargasMax then return false, "StackLleno" end
	if ProgresoDatos.Calcular(limpio).Monedas < def.precio then return false, "MonedasInsuficientes" end
	return true, "Ok"
end

function ProgresoDatos.PuedeConsumir(datos, id)
	if not ProgresoDatos.CONSUMIBLES[id] then return false, "ConsumibleDesconocido" end
	if ProgresoDatos.Normalizar(datos)[id .. "Cargas"] <= 0 then return false, "SinCargas" end
	return true, "Ok"
end

function ProgresoDatos.AplicarCompraConsumible(anterior, id)
	local perfil = ProgresoDatos.Fusionar(anterior)
	if not perfil then return nil, "PerfilIlegible" end
	local puede, motivo = ProgresoDatos.PuedeComprarConsumible(anterior, id)
	if not puede then return nil, motivo end
	local campo = id .. "Cargas"
	perfil[campo] += 1
	perfil.MonedasGastadasEnConsumibles += ProgresoDatos.CONSUMIBLES[id].precio
	return perfil, "Ok"
end

function ProgresoDatos.AplicarConsumo(anterior, id)
	local perfil = ProgresoDatos.Fusionar(anterior)
	if not perfil then return nil, "PerfilIlegible" end
	local puede, motivo = ProgresoDatos.PuedeConsumir(anterior, id)
	if not puede then return nil, motivo end
	perfil[id .. "Cargas"] -= 1
	return perfil, "Ok"
end

local function actualizarConsumible(almacen, clave, ganado, id, aplicar)
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local combinado = ProgresoDatos.Fusionar(anterior, ganado)
		if not combinado then
			motivo = nil
			return nil
		end
		local actualizado, codigo = aplicar(combinado, id)
		motivo = codigo
		return actualizado or combinado
	end)
	return perfil, if perfil then motivo else fallo
end

function ProgresoDatos.ComprarConsumible(almacen, clave, ganado, id)
	return actualizarConsumible(almacen, clave, ganado, id, ProgresoDatos.AplicarCompraConsumible)
end

function ProgresoDatos.Consumir(almacen, clave, ganado, id)
	return actualizarConsumible(almacen, clave, ganado, id, ProgresoDatos.AplicarConsumo)
end

local function actualizarFuria(almacen, clave, ganado, opcion, aplicar)
	local codigo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local combinado = ProgresoDatos.Fusionar(anterior, ganado)
		if not combinado then return nil end
		codigo = aplicar(combinado, opcion)
		return combinado
	end)
	return perfil, if perfil then codigo else fallo
end

function ProgresoDatos.PrecioFuria(perfil)
	return if perfil.FuriaEstado == "Murio" then PRECIO_REINTENTO_FURIA else PRECIO_ENTRADA_FURIA
end

function ProgresoDatos.PuedeCobrarEntradaFuria(perfil, intento)
	if type(intento) ~= "string" or #intento == 0 or #intento > 64 then
		return false, "IntentoFuriaInvalido"
	end
	if not perfil.Pedernal then return false, "FaltaPedernal" end
	if perfil.FuriaDerrotada then return false, "FuriaYaDerrotada" end
	if perfil.FuriaIntento == intento then
		if perfil.FuriaEstado == "EnCurso" then return true, "Ok" end
		return false, "IntentoFuriaInvalido"
	end
	if ProgresoDatos.Calcular(perfil).Monedas < ProgresoDatos.PrecioFuria(perfil) then
		return false, "MonedasInsuficientes"
	end
	return true, "Ok"
end

local function cobrarFuria(perfil, intento)
	local puede, motivo = ProgresoDatos.PuedeCobrarEntradaFuria(perfil, intento)
	if puede and perfil.FuriaIntento ~= intento then
		local precio = ProgresoDatos.PrecioFuria(perfil)
		perfil.MonedasGastadasEnFuria += precio
		perfil.FuriaIntento = intento
		perfil.FuriaEstado = "EnCurso"
		perfil.FuriaPrecioCobrado = precio
	end
	return motivo
end

function ProgresoDatos.CobrarEntradaFuria(almacen, clave, ganado, intento)
	return actualizarFuria(almacen, clave, ganado, intento, cobrarFuria)
end

function ProgresoDatos.PuedeRegistrarMuerteFuria(perfil, intento)
	if intento == nil or perfil.FuriaIntento ~= intento or perfil.FuriaDerrotada
		or (perfil.FuriaEstado ~= "EnCurso" and perfil.FuriaEstado ~= "Murio") then
		return false, "IntentoFuriaInvalido"
	end
	return true, "Ok"
end

local function registrarMuerteFuria(perfil, intento)
	local puede, motivo = ProgresoDatos.PuedeRegistrarMuerteFuria(perfil, intento)
	if puede then perfil.FuriaEstado = "Murio" end
	return motivo
end

function ProgresoDatos.RegistrarMuerteFuria(almacen, clave, ganado, intento)
	return actualizarFuria(almacen, clave, ganado, intento, registrarMuerteFuria)
end

function ProgresoDatos.PuedeRecompensarFuria(perfil, intento)
	if intento == nil or perfil.FuriaIntento ~= intento
		or (perfil.FuriaEstado ~= "EnCurso" and perfil.FuriaEstado ~= "Victoria") then
		return false, "IntentoFuriaInvalido"
	end
	return true, "Ok"
end

local function recompensarFuria(perfil, intento)
	local puede, motivo = ProgresoDatos.PuedeRecompensarFuria(perfil, intento)
	if puede and not perfil.FuriaDerrotada then
		perfil.FuriaEstado = "Victoria"
		perfil.FuriaDerrotada = true
		perfil.BastonFuria = true
		perfil.BastonEstilo = "Furia"
	end
	return motivo
end

function ProgresoDatos.RecompensarFuria(almacen, clave, ganado, intento)
	return actualizarFuria(almacen, clave, ganado, intento, recompensarFuria)
end

function ProgresoDatos.PuedeCambiarEstiloBaston(perfil, estilo)
	if estilo ~= "Clasico" and estilo ~= "Furia" then return false, "EstiloDesconocido" end
	if estilo == "Furia" and not perfil.BastonFuria then return false, "FaltaBastonFuria" end
	return true, "Ok"
end

local function cambiarEstiloBaston(perfil, estilo)
	local puede, motivo = ProgresoDatos.PuedeCambiarEstiloBaston(perfil, estilo)
	if puede then perfil.BastonEstilo = estilo end
	return motivo
end

function ProgresoDatos.CambiarEstiloBaston(almacen, clave, ganado, estilo)
	return actualizarFuria(almacen, clave, ganado, estilo, cambiarEstiloBaston)
end

-- S3-F5: stats (Entrenamiento)
ProgresoDatos.STATS = table.freeze({
	Vitalidad  = table.freeze({ id = "Vitalidad",  precioBase = 20, nivelMax = 10, bonoPorNivel = 10, vendible = true }),
	Fuerza     = table.freeze({ id = "Fuerza",     precioBase = 30, nivelMax = 10, bonoPorNivel = 2, vendible = true }),
	Agilidad   = table.freeze({ id = "Agilidad",   precioBase = 25, nivelMax = 10, bonoPorNivel = 3, vendible = true }),
	Resonancia = table.freeze({ id = "Resonancia", precioBase = 35, nivelMax = 5,  bonoPorNivel = 5, vendible = true }),
	Suerte     = table.freeze({ id = "Suerte",     precioBase = 40, nivelMax = 5,  bonoPorNivel = 2, vendible = true }),
})

function ProgresoDatos.costoSiguienteNivel(id, nivelActual)
	local def = ProgresoDatos.STATS[id]
	if not def or nivelActual >= def.nivelMax then return nil end
	return def.precioBase * (nivelActual + 1)
end

function ProgresoDatos.PuedeMejorarStat(datos, id)
	local def = ProgresoDatos.STATS[id]
	if not def then return false, "StatDesconocido" end
	if def.vendible ~= true then return false, "NoDisponible" end
	local limpio = ProgresoDatos.Normalizar(datos)
	local nivel = limpio[id .. "Nivel"] or 0
	if nivel >= def.nivelMax then return false, "NivelMaximo" end
	local costo = ProgresoDatos.costoSiguienteNivel(id, nivel)
	if ProgresoDatos.Calcular(limpio).Monedas < costo then return false, "MonedasInsuficientes" end
	return true, "Ok"
end

function ProgresoDatos.AplicarMejoraStat(anterior, id)
	local perfil = ProgresoDatos.Fusionar(anterior)
	if not perfil then return nil, "PerfilIlegible" end
	local puede, motivo = ProgresoDatos.PuedeMejorarStat(perfil, id)
	if not puede then return nil, motivo end
	local nivel = perfil[id .. "Nivel"] or 0
	local costo = ProgresoDatos.costoSiguienteNivel(id, nivel)
	perfil[id .. "Nivel"] = nivel + 1
	perfil.MonedasGastadasEnEntrenamiento += costo
	return perfil, "Ok"
end

function ProgresoDatos.MejorarStat(almacen, clave, ganado, id)
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local combinado = ProgresoDatos.Fusionar(anterior, ganado)
		if not combinado then return nil end
		local actualizado, codigo = ProgresoDatos.AplicarMejoraStat(combinado, id)
		motivo = codigo
		return actualizado or combinado
	end)
	return perfil, if perfil then motivo else fallo
end

function ProgresoDatos.AplicarIngresoCaza(anterior, pago)
	if type(anterior) ~= "table" then
		return nil, "PerfilIlegible"
	end
	if type(pago) ~= "number" or pago ~= pago or pago == math.huge or pago == -math.huge
		or pago ~= math.floor(pago) or pago < 1 or pago > ProgresoDatos.PAGO_MAXIMO_CAZA then
		return nil, "PagoInvalido"
	end
	local actual = sanearNumero(anterior.MonedasGanadasEnCaza, ProgresoDatos.TOPE_INGRESO_CAZA)
	if actual + pago > ProgresoDatos.TOPE_INGRESO_CAZA then
		return nil, "LimiteAlcanzado"
	end
	local copia = {}
	for k, v in pairs(anterior) do
		copia[k] = v
	end
	copia.MonedasGanadasEnCaza = actual + pago
	return copia, "Ok"
end

function ProgresoDatos.IdCicloCazaValido(id)
	return type(id) == "number" and id % 1 == 0 and id >= 1 and id <= 9007199254740991
end

function ProgresoDatos.RegistrarIngresoCaza(almacen, clave, ganado, ingreso)
	if type(ingreso) ~= "table" or not ProgresoDatos.IdCicloCazaValido(ingreso.id) then
		return nil, "CicloInvalido"
	end
	local motivo
	local perfil, fallo = actualizar(almacen, clave, function(anterior)
		local combinado = ProgresoDatos.Fusionar(anterior, ganado)
		if not combinado then return nil end
		if ingreso.id <= combinado.UltimoIdCicloCaza then
			motivo = "Ok"
			return combinado
		end
		local pagado, codigo = ProgresoDatos.AplicarIngresoCaza(combinado, ingreso.pago)
		if not pagado then
			motivo = codigo
			return combinado
		end
		if type(ingreso.ahora) ~= "number" or not (ingreso.ahora >= 0 and ingreso.ahora < math.huge)
			or type(ingreso.hasta) ~= "number" or not (ingreso.hasta > ingreso.ahora and ingreso.hasta < math.huge) then
			motivo = "CicloInvalido"
			return combinado
		end
		if combinado.CazaEnfriamientoHasta > ingreso.ahora then
			motivo = "Enfriamiento"
			return combinado
		end
		pagado.UltimoIdCicloCaza = ingreso.id
		pagado.CazaEnfriamientoHasta = math.ceil(ingreso.hasta)
		motivo = "Ok"
		return pagado
	end)
	return perfil, if perfil then motivo else fallo
end

return ProgresoDatos
