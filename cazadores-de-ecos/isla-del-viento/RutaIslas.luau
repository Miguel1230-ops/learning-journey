-- S7-3 v1
-- S4.5 v1
-- Cada destino se deduce de los hitos del jugador, también al cargar una partida antigua.
local Ruta = {}
local destinos = {
	Aro = {"Aro del Viento", "Salta desde la rampa turquesa y planea a través del aro.", "Cometa siente el viento del aro. Busca la rampa junto al puente levadizo."},
	Cornisa = {"Baliza de la cornisa", "Planea por la espiral azul hacia la baliza.", "Sigue las cintas ascendentes. Enciende la baliza y baja al refugio."},
	Taller = {"Taller del Farero", "Elige el escudo rápido por 60 monedas o sigue hacia el Molino.", "Prueba el escudo en los dos faroles de mi pasarela. En el taller puedo prepararlo para el relevo."},
	Relevo = {"Relevo de los faroles", "Acepta el relevo junto al primer farol. Su chispa te mostrará el camino al Molino.", "Mira la llama. Cuando se incline, cúbrela con Pedernal. Lleva la chispa al segundo farol."},
	Inicio = {"Rescate en la Isla del Viento", "Acércate al tótem para defender el nido y rescatar a Cometa.", "El nido necesita ayuda. Busca el tótem de la Isla del Viento."},
	Refugio = {"Lleva a Cometa al refugio", "Cruza el puente y completa el rescate en la marca del refugio.", "Completa el rescate en la marca junto al puente y ven a verme."},
	Farero = {"Habla con el Farero", "Está bajo el toldo del refugio, junto al portal violeta.", "El viento del Molino te tumbará. Entra en el portal violeta junto a mi puesto y rescata a Pedernal. Su escudo te cubrirá."},
	Geoda = {"Portal de la Geoda", "Encuentra el portal violeta junto al Farero.", "El viento del Molino te tumbará. Entra en el portal violeta junto a mi puesto y rescata a Pedernal. Su escudo te cubrirá."},
	Molino = {"Rumbo al Molino", "Desde la playa de despegue, salta y planea hacia el molino. Lleva a Pedernal.", "Pedernal ya está contigo. Su escudo protegerá la chispa en el Molino."},
	Consulta = {"Vuelve con Lucero al Farero", "El Farero sabe qué falta para explorar las ruinas.", "Lucero puede abrir el Faro, pero el espejo necesita la lente del guardián. El portal de la revancha está aquí al lado."},
	Revancha = {"Recupera la lente", "Entra al portal de la Geoda junto al Farero y gana la revancha.", "Pídele la revancha al guardián. Regresa por la salida verde con la lente."},
	Faro = {"Zarpa hacia las Ruinas", "Habla con el Farero para llegar al punto de despegue.", "¡Traes la lente y a Lucero! Sigue la señal y monta la lente junto al espejo."},
	Nido = {"Nido de tormenta", "Vuelve al Faro con el Farero. Prisma revela los aros que llevan al huevo.", "Prisma ya ilumina el recorrido. El elevador de la torre te llevará hasta el salto."},
	Libre = {"Exploración libre", "Puedes volver a la torre y recorrer los tres aros de Prisma.", "La torre está abierta. Puedes volar de nuevo cuando quieras."},
}
function Ruta.destino(p)
	local id
	if p:GetAttribute("Nimbo") then id = "Libre"
	elseif p:GetAttribute("Prisma") then id = "Nido"
	elseif p:GetAttribute("Lucero") then
		if p:GetAttribute("LenteGeoda") then id = "Faro"
		elseif p:GetAttribute("ConsejoLente") then id = "Revancha"
		else id = "Consulta" end
	elseif p:GetAttribute("Pedernal") then
		if p:GetAttribute("EncargoPedernal") or p:GetAttribute("MolinoVista") then id = "Molino"
		elseif p:GetAttribute("MejoraPedernal") then id = "Relevo"
		elseif (p:GetAttribute("Nivel") or 1) >= 2 and (p:GetAttribute("Monedas") or 0) >= 60 then id = "Taller"
		else id = "Molino" end
	elseif not p:GetAttribute("Cometa") then id = "Inicio"
	elseif not p:GetAttribute("Refugio") and not p:GetAttribute("Vendaval") then id = "Aro"
	elseif not p:GetAttribute("Refugio") and not p:GetAttribute("Cornisa") then id = "Cornisa"
	elseif not p:GetAttribute("Refugio") then id = "Refugio"
	elseif p:GetAttribute("ConsejoGeoda") then id = "Geoda"
	else id = "Farero" end
	return id, destinos[id]
end
-- S5-2 v1
local hitos = {
	Inicio = "Rescata a Cometa para abrir el planeador.",
	Aro = "Despierta a Vendaval para subir con las corrientes.",
	Cornisa = "Enciende la baliza para marcar el camino al Refugio.",
	Refugio = "Lleva a Cometa al Refugio y conoce al Farero.",
	Farero = "El Farero te mostrará dónde encontrar a Pedernal.",
	Geoda = "Vence al Guardián y desbloquea el escudo de Pedernal.",
	Taller = "El escudo rápido te ayuda a proteger la chispa.",
	Relevo = "Completa el relevo para ganar experiencia y monedas.",
	Molino = "Rescata a Lucero para leer las marcas de las ruinas.",
	Consulta = "Descubre cómo conseguir la lente que falta.",
	Revancha = "Consigue la lente para usar el espejo del Faro.",
	Faro = "Enciende el Faro, abre la cámara con la lente y recoge Prisma para acceder a la torre.",
	Nido = "Abre el cascarón para rescatar a Nimbo.",
	Libre = "Repite el vuelo por los tres aros para descubrir la variante Aurora.",
}

local objetivosCortos = {
	Inicio = "Busca el tótem",
	Aro = "Cruza el aro",
	Cornisa = "Enciende la baliza",
	Refugio = "Lleva a Cometa al Refugio",
	Farero = "Habla con el Farero",
	Geoda = "Entra en la Geoda",
	Taller = "Visita el taller",
	Relevo = "Acepta el relevo",
	Molino = "Planea al Molino",
	Consulta = "Vuelve con Lucero",
	Revancha = "Recupera la lente",
	Faro = "Zarpa hacia las Ruinas",
	Nido = "Busca el huevo de Nimbo",
	Libre = "Explora las islas",
}

function Ruta.objetivoCorto(id, fase)
	if id == "Inicio" and fase == "Defensa" then return "Protege el nido" end
	if id == "Inicio" and fase == "Rescate" then return "Rescata a Cometa" end
	return objetivosCortos[id]
end

function Ruta.textoActual(id, indicacion, jugador)
	if id ~= "Inicio" then return indicacion[1], indicacion[2] end
	local fase = jugador:GetAttribute("FaseNido")
	if fase == "Rescate" then
		return jugador:GetAttribute("TituloNido") or "Rescata a Cometa",
			jugador:GetAttribute("PistaNido") or "Acércate al nido y recoge al Eco que protegiste."
	end
	if fase == "Defensa" or fase == "Perdido" then
		return jugador:GetAttribute("TituloNido") or indicacion[1], jugador:GetAttribute("PistaNido") or indicacion[2]
	end
	return indicacion[1], indicacion[2]
end

function Ruta.siguienteHito(id, jugador)
	if id == "Libre" and jugador and jugador:GetAttribute("NimboAurora") then
		return "Ya descubriste a Nimbo Aurora. Vuelve a tus islas favoritas cuando quieras."
	end
	return hitos[id] or ""
end

return Ruta
