-- S7-3 v1
-- S7-1 v2
-- S4.5 v1
-- S5-1 v1
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UI = require(ReplicatedStorage:WaitForChild("BitacoraUI"))
local Ecodex = require(ReplicatedStorage:WaitForChild("Ecodex"))
local Componentes = require(ReplicatedStorage:WaitForChild("UIComponentes"))
local Tokens = require(ReplicatedStorage:WaitForChild("UITema"))
local tema = UI.tema
local Cabecera = {}

local function crear(tipo, padre, props)
	local o = Instance.new(tipo)
	for k, v in props do o[k] = v end
	o.Parent = padre
	return o
end

local function pieza(padre, nombre, pos, tam, tono)
	return crear("Frame", padre, {Name = nombre, Position = pos, Size = tam, BorderSizePixel = 0, BackgroundColor3 = tono})
end

local function redondear(objeto, radio)
	crear("UICorner", objeto, {CornerRadius = UDim.new(0, radio)})
end

local function borde(objeto, color, opacidad)
	crear("UIStroke", objeto, {ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = color,
		Thickness = 1, Transparency = opacidad})
end

local function texto(padre, nombre, pos, tam, tono, fuente, medida)
	return crear("TextLabel", padre, {Name = nombre, Position = pos, Size = tam, BackgroundTransparency = 1,
		Font = fuente, TextSize = medida, TextColor3 = tono, Text = "", TextXAlignment = Enum.TextXAlignment.Left})
end

local function carta(padre, radio, opacidad)
	local arte = crear("ImageLabel", padre, {Name = "CartaNautica", Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, Image = tema.cartaNautica, ImageTransparency = opacidad,
		ScaleType = Enum.ScaleType.Crop})
	redondear(arte, radio)
	return arte
end

function Cabecera.crear(gui, jugador)
	local pos = UDim2.fromOffset
	local grupo = pieza(gui, "Progreso", UDim2.new(1, -12, 0, 10), pos(210, 48), Tokens.BaseOscura)
	grupo.AnchorPoint, grupo.BackgroundTransparency, grupo.Visible = Vector2.new(1, 0), 1, false
	local filaGrupo = Componentes.Fila(grupo, 6, true)
	filaGrupo.HorizontalAlignment = Enum.HorizontalAlignment.Right
	local cuerpo = Componentes.PanelBase(grupo, "Instrumento", pos(156, 48))
	Componentes.Fila(cuerpo, 5, true, 8)
	local nivel = Componentes.Texto(cuerpo, "", 28, 13, Tokens.AcentoOro, true)
	nivel.Name, nivel.Size = "Nivel", pos(28, 28)
	nivel.TextXAlignment = Enum.TextXAlignment.Center
	nivel.BackgroundColor3, nivel.BackgroundTransparency = Tokens.BaseOscura, .10
	redondear(nivel, 14)
	borde(nivel, Tokens.AcentoOro, .40)
	local function dato(icono, ancho)
		local celda = pieza(cuerpo, icono, pos(0,0), pos(ancho,34), tema.panel)
		celda.BackgroundTransparency = 1
		Componentes.Fila(celda, 3, true)
		Componentes.Icono(celda, icono, 14)
		local columna = pieza(celda, "Datos", pos(0,0), UDim2.new(1,-17,1,0), tema.panel)
		columna.BackgroundTransparency = 1
		Componentes.Fila(columna, 2, false)
		local valor = Componentes.Texto(columna, "", 17, 11, Tokens.TextoPrincipal, true)
		valor.Name = "Valor"
		valor.TextTruncate = Enum.TextTruncate.None
		valor.TextScaled = true
		crear("UITextSizeConstraint", valor, {MinTextSize = 9, MaxTextSize = 11})
		return valor, columna
	end
	local xp, datosXP = dato("xp", 56)
	local _, avance = Componentes.Medidor(datosXP)
	local saldo = dato("monedas", 46)
	saldo.TextXAlignment = Enum.TextXAlignment.Right
	local bolsa = Componentes.BotonBase(grupo, "Mochila", pos(48, 48))
	Componentes.Fila(bolsa, 0, false, 5).HorizontalAlignment = Enum.HorizontalAlignment.Center
	Componentes.Icono(bolsa, "bitacora", 24)
	local mando = Componentes.Texto(bolsa, "↑", 12, 11, Tokens.AcentoTurquesa, true)
	mando.TextXAlignment, mando.Visible = Enum.TextXAlignment.Center, false

	local aviso = pieza(gui, "Aviso", UDim2.new(1, -13, 0, 69), pos(318, 90), tema.panel)
	aviso.AnchorPoint = Vector2.new(1, 0)
	aviso.Visible = false
	redondear(aviso, 10)
	borde(aviso, tema.laton, .42)
	local vineta = pieza(aviso, "Sello", pos(8, 8), pos(62, 74), tema.tinta)
	redondear(vineta, 7)
	borde(vineta, tema.borde, .3)
	carta(vineta, 7, .28)
	local simbolos = {}
	for _, id in {"Moneda", "Estrella", "Faro", "Chispa"} do
		local s = UI.icono(vineta, id, 29, tema.oro, UDim2.fromScale(.5, .5))
		s.AnchorPoint, s.Visible = Vector2.new(.5, .5), false
		simbolos[id] = s
	end
	local retrato = crear("ViewportFrame", vineta, {Name = "RetratoLucero", Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, Ambient = Color3.fromRGB(160, 184, 192),
		LightColor = tema.papel, LightDirection = Vector3.new(.45, -1, -.5), Visible = false})
	local tipo = texto(aviso, "Clase", pos(82, 8), UDim2.new(1, -91, 0, 14), tema.oro, tema.negrita, 10)
	local titulo = texto(aviso, "Titulo", pos(82, 23), UDim2.new(1, -91, 0, 26), tema.papel, tema.titulo, 22)
	titulo.TextTruncate = Enum.TextTruncate.AtEnd
	local detalle = texto(aviso, "Detalle", pos(82, 51), UDim2.new(1, -91, 0, 32), tema.suave, tema.lectura, 13)
	detalle.TextWrapped = true
	detalle.TextYAlignment = Enum.TextYAlignment.Top
	local abrirFicha = crear("TextButton", aviso, {Name = "AbrirFicha", Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1, BorderSizePixel = 0, Text = "", Selectable = true, Visible = false,
		ZIndex = 2})
	local destinoAviso = aviso.Position
	local efecto, animacion
	local ultimoAvance

	local function adaptar(ancho)
		local estrecho = ancho < 690
		local bordePantalla = if estrecho then -9 else -13
		grupo.Position = UDim2.fromScale(1, 0)
		aviso.Size = pos(math.clamp(ancho - 18, 240, 318), 90)
		titulo.TextSize = if ancho < 350 then 19 else 22
		detalle.TextSize = if ancho < 350 then 12 else 13
		destinoAviso = if estrecho then UDim2.new(1, bordePantalla, 1, -222) else UDim2.new(1, bordePantalla, 0, 68)
		if efecto then efecto:Cancel() end
		aviso.Position = destinoAviso
	end

	local function actualizar(conMando)
		local listo = jugador:GetAttribute("ProgresoListo") == true
		local exp = jugador:GetAttribute("XpNivel") or 0
		local meta = math.max(1, jugador:GetAttribute("XpMeta") or 100)
		local fraccion = if listo then math.clamp(exp / meta, 0, 1) else 0
		nivel.Text = if listo then tostring(jugador:GetAttribute("Nivel") or 1) else ""
		saldo.Text = if listo then tostring(jugador:GetAttribute("Monedas") or 0) else "…"
		xp.Text = if listo then ("%d/%d"):format(exp, meta) else ""
		mando.Visible = conMando
		if fraccion ~= ultimoAvance then
			if animacion then animacion:Cancel() end
			local destino = UDim2.fromScale(fraccion, 1)
			if ultimoAvance ~= nil and grupo.Visible and not GuiService.ReducedMotionEnabled then
				if fraccion < ultimoAvance then avance.Size = UDim2.fromScale(0, 1) end
				animacion = TweenService:Create(avance, TweenInfo.new(.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = destino})
				animacion:Play()
			else
				avance.Size = destino
			end
			ultimoAvance = fraccion
		end
	end

	local function notificar(noticia)
		if efecto then efecto:Cancel() end
		for id, s in simbolos do s.Visible = id == noticia.icono end
		tipo.Text, titulo.Text, detalle.Text = noticia.clase, noticia.titulo, noticia.detalle
		abrirFicha.Visible = noticia.eco == true
		retrato.Visible = false
		if noticia.eco then
			if not retrato.CurrentCamera then Ecodex.retratoLucero(retrato, jugador) end
			retrato.Visible = retrato.CurrentCamera ~= nil
			simbolos.Chispa.Visible = not retrato.Visible
		end
		aviso.Visible = true
		aviso.Position = destinoAviso
		if not GuiService.ReducedMotionEnabled then
			aviso.Position += pos(12, 0)
			efecto = TweenService:Create(aviso, TweenInfo.new(.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = destinoAviso})
			efecto:Play()
		end
	end

	return {progreso = grupo, boton = bolsa, aviso = aviso, abrirFicha = abrirFicha,
		actualizar = actualizar, adaptar = adaptar, notificar = notificar}
end

return Cabecera