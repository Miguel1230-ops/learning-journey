-- S6-1 v1
local BastonBase = require(script.Parent:WaitForChild("BastonBase"))

local luz = Color3.fromRGB(141, 255, 230)
local configuracion = {
	nombre = "BastonDeResonancia",
	geometria = function(crearAsta, tallar, colores)
		crearAsta(Vector3.new(.19, 4.2, .22), colores.madera)
		for _, y in {-1.94, -.34, .34, 1.88} do
			tallar("Anillo", Vector3.new(.27, .14, .29), CFrame.new(0, y, 0), Enum.Material.Metal, colores.laton)
		end
		for _, lado in {-1, 1} do
			tallar("Diapasón", Vector3.new(.11, .70, .17), CFrame.new(lado * .18, 2.20, 0)
				* CFrame.Angles(0, 0, math.rad(-lado * 24)), Enum.Material.Metal, colores.laton)
		end
		return tallar("Geoda", Vector3.new(.41, .54, .41), CFrame.new(0, 2.66, 0)
			* CFrame.Angles(0, math.rad(45), math.rad(35)), Enum.Material.Neon, colores.luz)
	end,
	colores = {
		madera = Color3.fromRGB(91, 65, 54),
		laton = Color3.fromRGB(219, 166, 88),
		luz = luz,
	},
	golpe = {
		colores = {Color3.fromRGB(244, 212, 122), luz},
		nota = 1.65,
		barrido = 1.35,
		contacto = 1,
		ancho = .39,
	},
	estela = {
		punta = 2.94,
		duracion = .20,
		emision = .8,
		color = ColorSequence.new(luz, Color3.fromRGB(244, 212, 122)),
		transparencia = NumberSequence.new(.2, 1),
	},
}

return BastonBase.conEquipamiento(function(personaje)
	return BastonBase.equipar(personaje, configuracion)
end)
