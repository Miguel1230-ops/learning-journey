local Players = game:GetService("Players")

local BastonBase = require(script.Parent:WaitForChild("BastonBase"))
local Basico = require(script.Parent:WaitForChild("BastonResonancia"))
local Furia = require(script.Parent:WaitForChild("BastonFuria"))

local function equipar(personaje)
	if not personaje then return nil end
	local jugador = Players:GetPlayerFromCharacter(personaje)
	local estilo = if jugador and jugador:GetAttribute("BastonEstilo") == "Furia" then Furia else Basico
	local e = estilo.equipar(personaje)
	if not e or not jugador or e.cambioEstilo then return e end

	local function aplicarEstilo()
		if e.modelo.Parent == personaje and jugador.Character == personaje then
			equipar(personaje)
		end
	end
	e.cambioEstilo = jugador:GetAttributeChangedSignal("BastonEstilo"):Connect(function()
		if e.enGolpe then
			e.estiloPendiente = aplicarEstilo
		else
			aplicarEstilo()
		end
	end)
	table.insert(e.conexiones, e.cambioEstilo)
	table.insert(e.conexiones, jugador.CharacterRemoving:Connect(function(retirado)
		if retirado == personaje and e.modelo.Parent == personaje then
			BastonBase.quitar(personaje)
		end
	end))
	return e
end

return BastonBase.conEquipamiento(equipar)
