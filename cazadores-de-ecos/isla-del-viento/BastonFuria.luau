-- S6-1 v1
local BastonBase = require(script.Parent:WaitForChild("BastonBase"))

local luz = Color3.fromRGB(255, 120, 120)
local configuracion = {
	nombre = "BastonDeFuria",
	geometria = function(crearAsta, tallar, colores)
		crearAsta(Vector3.new(.24, 4.2, .26), colores.madera)
		for _, y in {-1.94, -.34, .34, 1.88} do
			tallar("Anillo", Vector3.new(.32, .16, .34), CFrame.new(0, y, 0), Enum.Material.Metal, colores.laton)
			tallar("CristalAnillo", Vector3.new(.13, .13, .12), CFrame.new(0, y, -.17)
				* CFrame.Angles(0, 0, math.rad(45)), Enum.Material.Neon, colores.luz)
		end
		for _, lado in {-1, 1} do
			tallar("Diapasón", Vector3.new(.14, .85, .20), CFrame.new(lado * .18, 2.20, 0)
				* CFrame.Angles(0, 0, math.rad(-lado * 24)), Enum.Material.Metal, colores.laton)
		end
		return tallar("Geoda", Vector3.new(.55, .70, .55), CFrame.new(0, 2.66, 0)
			* CFrame.Angles(0, math.rad(45), math.rad(35)), Enum.Material.Neon, colores.luz)
	end,
	colores = {
		madera = Color3.fromRGB(110, 45, 45),
		laton = Color3.fromRGB(220, 100, 80),
		luz = luz,
	},
	golpe = {
		colores = {Color3.fromRGB(255, 48, 29), Color3.fromRGB(255, 151, 45)},
		nota = .72,
		barrido = .92,
		contacto = .88,
		ancho = .50,
	},
	estela = {
		punta = 3.06,
		duracion = .26,
		emision = 1,
		color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, luz),
			ColorSequenceKeypoint.new(.32, Color3.fromRGB(255, 75, 35)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(155, 12, 26)),
		}),
		transparencia = NumberSequence.new(.12, 1),
		ancho = NumberSequence.new(1, 0),
	},
	aura = {
		color = ColorSequence.new(Color3.fromRGB(255, 94, 53), Color3.fromRGB(220, 20, 42)),
		textura = "rbxasset://textures/particles/fire_main.dds",
		ritmoMinimo = 4,
		ritmoMaximo = 26,
		periodo = .48,
	},
}

return BastonBase.conEquipamiento(function(personaje)
	return BastonBase.equipar(personaje, configuracion)
end)
