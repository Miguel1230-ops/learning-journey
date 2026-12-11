--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local GestorConexiones = {}
GestorConexiones.__index = GestorConexiones

export type Gestor = typeof(setmetatable({} :: {
	conexiones: {RBXScriptConnection},
	atributoQA: string?,
}, GestorConexiones))

-- S2-QA: publica el número de conexiones activas en pruebas de Studio.
local function publicarConteo(gestor: Gestor)
	local atributoQA = gestor.atributoQA
	if not atributoQA or not RunService:IsStudio() then return end

	local jugador = Players.LocalPlayer
	if not jugador or jugador:GetAttribute("QA_ContarConexionesRefugio") ~= true then return end

	local playerGui = jugador:FindFirstChildOfClass("PlayerGui")
	if not playerGui then return end

	local total = 0
	for _, conexion in ipairs(gestor.conexiones) do
		if conexion.Connected then
			total += 1
		end
	end
	playerGui:SetAttribute(atributoQA, total)
end

function GestorConexiones.nuevo(atributoQA: string?): Gestor
	local gestor: Gestor = setmetatable({ conexiones = {}, atributoQA = atributoQA }, GestorConexiones)
	publicarConteo(gestor)
	return gestor
end

function GestorConexiones.conectar(
	self: Gestor,
	senal: RBXScriptSignal,
	callback: (...any) -> ()
): RBXScriptConnection
	local conexion = senal:Connect(callback)
	table.insert(self.conexiones, conexion)
	publicarConteo(self)
	return conexion
end

function GestorConexiones.limpiar(self: Gestor)
	for _, conexion in ipairs(self.conexiones) do
		conexion:Disconnect()
	end
	table.clear(self.conexiones)
	publicarConteo(self)
end

return GestorConexiones
