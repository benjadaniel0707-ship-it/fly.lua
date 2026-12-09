--// ANIMACIONES ÚNICAS GUI (v6.1 - FIX MODO GUSANIN + BUNDLES)
--// Colocar como LocalScript en StarterPlayer > StarterPlayerScripts

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- ========= IDs DEL CATÁLOGO =========
local RAW = {
	Run      = "77006192486785",   -- COMIC RUN
	Idle     = "100560542426315",  -- Terrified Scared Shaking Sit
	Jump     = "98768793881080",   -- Jump Twirl
	FlyIdle  = "76361248833307",   -- Godly Aura fly pose idle
	FlyMove  = "140572381704161",  -- Flying Superhero
	Land     = "86617727183442",   -- Slow Mo Backflip (aterrizaje)
	FlyUp    = "106522459211648",  -- Superhero (al subir)
	FlyDown  = "75576999498235",   -- Superman (al bajar)
}

local FLASH_BUNDLE = 278807815842060        -- Flash Speedster Animation Pack
local BIRD_BUNDLE  = 165039665882098        -- Bird Cute Kawaii
local WORM_BUNDLE  = 64947377497157         -- Wiggly Worm Animation Pack

-- Si algún bundle no resuelve automáticamente en Studio, podés poner los IDs directos acá:
local MANUAL_PACKS = {
	Flash = {
		-- SRun  = "",
		-- SIdle = "",
		-- SJump = "",
		-- SFall = "",
	},
	Worm = {
		-- WRun  = "",
		-- WIdle = "",
		-- WJump = "",
		-- WFall = "",
	},
	Bird = {
		-- FlyBack = "",
	},
}

-- ========= VARIABLES =========
local conns = {}
local char, hum, root, animator
local tracks, loaded, resolved = {}, {}, {}
local current = nil
local flying = false
local landing, landEnd = false, 0
local flyStart = 0
local bv, bg
local flySpeed = 60
local upHeld, downHeld = false, false
local closed = false
local updateLoadedLabel = function() end

-- súper velocidad
local speedOn = false
local runSpeed = 100
local origWalk = 16
local packIds = nil
local packBusy = false

-- modo gusanin (botón aparte + movimiento lento)
local wormOn = false
local wormWalkSpeed = 7
local wormPrevWalk = 16
local wormIds = nil
local wormBusy = false

-- pack Bird Cute Kawaii (tecla W en fly)
local birdAnimId = nil
local birdBusy = false

-- fantasma visible (noclip)
local noclipOn = false
local noclipSaved = {}

-- touch fling
local hiddenfling = false

-- black hole
local blackHoleOn = false
local blackHoleStrength = 250

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(conns, c)
	return c
end

local function parentGui(screenGui)
	local ok = pcall(function()
		screenGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok or not screenGui.Parent then
		screenGui.Parent = lp:WaitForChild("PlayerGui")
	end
end

local function toAnimId(val)
	if not val or val == "" then return nil end
	local s = tostring(val)
	if s:find("rbxassetid://") then return s end
	return "rbxassetid://" .. s
end

-- ========= RESOLVER ID REAL DE LA ANIMACIÓN =========
local function resolveId(id)
	local rawUri = toAnimId(id)
	local ok, objs = pcall(function()
		return game:GetObjects(rawUri)
	end)
	if ok and objs and objs[1] then
		local o = objs[1]
		if o:IsA("Animation") and o.AnimationId ~= "" then
			return toAnimId(o.AnimationId)
		end
		local a = o:FindFirstChildWhichIsA("Animation", true)
		if a and a.AnimationId ~= "" then
			return toAnimId(a.AnimationId)
		end
	end
	return rawUri
end

-- ========= PACKS DE ANIMACIÓN (bundle) =========
local function categorizePack(str, prefix)
	str = string.lower(str or "")
	if str:find("run") or str:find("crawl") or str:find("wiggl") or str:find("move") then
		return prefix .. "Run"
	end
	if str:find("walk") then
		return prefix .. "Walk"
	end
	if str:find("jump") then
		return prefix .. "Jump"
	end
	if str:find("fall") then
		return prefix .. "Fall"
	end
	if str:find("idle") or str:find("stand") then
		return prefix .. "Idle"
	end
	return nil
end

local function extractAnimsFromAsset(assetId, prefix, outTable)
	local ok2, objs = pcall(function()
		return game:GetObjects(toAnimId(assetId))
	end)
	if not (ok2 and objs and objs[1]) then return end

	local list = objs[1]:GetDescendants()
	table.insert(list, objs[1])
	for _, d in ipairs(list) do
		if d:IsA("Animation") and d.AnimationId ~= "" then
			local key = categorizePack(d.Parent and d.Parent.Name, prefix)
				or categorizePack(d.Name, prefix)
			if key and not outTable[key] then
				outTable[key] = toAnimId(d.AnimationId)
			end
		end
	end
end

local function loadBundlePack(bundleId, prefix, manualMap)
	local ids = {}

	-- 1) Aplicar IDs manuales si existen
	for k, v in pairs(manualMap or {}) do
		local formatted = toAnimId(v)
		if formatted then
			ids[k] = formatted
		end
	end

	-- 2) Consultar detalles del bundle
	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(bundleId)
	end)
	if ok and details and details.Items then
		for _, item in ipairs(details.Items) do
			extractAnimsFromAsset(item.Id, prefix, ids)
			local guessedKey = categorizePack(item.Name, prefix)
			if guessedKey and not ids[guessedKey] then
				ids[guessedKey] = resolveId(item.Id)
			end
		end
	end

	-- 3) Respaldos internos entre categorías del mismo pack
	local runKey, walkKey, idleKey, jumpKey, fallKey =
		prefix .. "Run", prefix .. "Walk", prefix .. "Idle", prefix .. "Jump", prefix .. "Fall"

	if not ids[runKey] and ids[walkKey] then ids[runKey] = ids[walkKey] end
	if not ids[runKey] and ids[idleKey] then ids[runKey] = ids[idleKey] end
	if not ids[idleKey] and ids[runKey] then ids[idleKey] = ids[runKey] end
	if not ids[jumpKey] and ids[runKey] then ids[jumpKey] = ids[runKey] end
	if not ids[fallKey] and (ids[jumpKey] or ids[runKey]) then
		ids[fallKey] = ids[jumpKey] or ids[runKey]
	end
	ids[walkKey] = nil

	return ids
end

local function ensurePack()
	if packIds or packBusy then
		while packBusy do task.wait(0.1) end
		return
	end
	packBusy = true
	packIds = loadBundlePack(FLASH_BUNDLE, "S", MANUAL_PACKS.Flash)
	packBusy = false
end

local function ensureWormPack()
	if wormIds or wormBusy then
		while wormBusy do task.wait(0.1) end
		return
	end
	wormBusy = true
	wormIds = loadBundlePack(WORM_BUNDLE, "W", MANUAL_PACKS.Worm)
	wormBusy = false
end

-- ========= PACK BIRD CUTE KAWAII (bundle) =========
local function ensureBirdAnim()
	if birdAnimId or birdBusy then
		while birdBusy do task.wait(0.1) end
		return
	end
	birdBusy = true

	if MANUAL_PACKS.Bird and MANUAL_PACKS.Bird.FlyBack and MANUAL_PACKS.Bird.FlyBack ~= "" then
		birdAnimId = resolveId(MANUAL_PACKS.Bird.FlyBack)
		birdBusy = false
		return
	end

	local foundId = nil
	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(BIRD_BUNDLE)
	end)
	if ok and details and details.Items then
		for _, item in ipairs(details.Items) do
			local temp = {}
			extractAnimsFromAsset(item.Id, "B", temp)
			if temp.BRun or temp.BIdle or temp.BJump or temp.BFall then
				foundId = temp.BRun or temp.BIdle or temp.BJump or temp.BFall
				break
			end
		end
	end

	birdAnimId = foundId
	birdBusy = false
end

-- ========= ANIMACIONES AUTOMÁTICAS =========
local function stopAll()
	for _, t in pairs(tracks) do
		if t.IsPlaying then t:Stop(0.15) end
	end
	current = nil
end

local function play(name)
	local t = tracks[name]
	if current ~= name then
		if current and tracks[current] then tracks[current]:Stop(0.15) end
		current = name
		if t and loaded[name] then
			t:Play(0.15)
		end
	elseif t and loaded[name] and t.Looped and not t.IsPlaying then
		t:Play(0.15)
	end
end

local LOOPED = {
	Run = true, Idle = true, FlyIdle = true, FlyMove = true, FlyUp = true, FlyDown = true, FlyBack = true,
	SRun = true, SIdle = true, SFall = true,
	WRun = true, WIdle = true, WFall = true,
}

local function loadTrack(name, animId)
	if not animId or animId == "" then return end
	local a = Instance.new("Animation")
	a.AnimationId = animId
	local ok, t = pcall(function() return animator:LoadAnimation(a) end)
	if ok and t then
		t.Priority = Enum.AnimationPriority.Action4
		tracks[name] = t
		task.spawn(function()
			local s = os.clock()
			while t.Length == 0 and os.clock() - s < 6 do task.wait(0.1) end
			loaded[name] = t.Length > 0
			t.Looped = LOOPED[name] or false
			if current == name and loaded[name] and not t.IsPlaying then
				t:Play(0.15)
			end
			updateLoadedLabel()
		end)
	end
end

local function setupCharacter(c)
	char = c
	hum = c:WaitForChild("Humanoid")
	root = c:WaitForChild("HumanoidRootPart")
	animator = hum:WaitForChild("Animator")
	flying = false
	landing = false
	current = nil
	tracks, loaded = {}, {}
	rayParams.FilterDescendantsInstances = { char }

	if wormOn then
		wormPrevWalk = 16
		hum.WalkSpeed = wormWalkSpeed
	elseif speedOn then
		origWalk = 16
		hum.WalkSpeed = runSpeed
	end

	for name, id in pairs(RAW) do
		resolved[name] = resolved[name] or resolveId(id)
		loadTrack(name, resolved[name])
	end

	local myAnimator = animator

	-- pack Flash Speedster
	task.spawn(function()
		ensurePack()
		if animator ~= myAnimator then return end
		for name, id in pairs(packIds or {}) do
			loadTrack(name, id)
		end
		updateLoadedLabel()
	end)

	-- pack Wiggly Worm (modo gusanin)
	task.spawn(function()
		ensureWormPack()
		if animator ~= myAnimator then return end
		for name, id in pairs(wormIds or {}) do
			loadTrack(name, id)
		end
		updateLoadedLabel()
	end)

	-- pack Bird Cute Kawaii (tecla W en fly)
	task.spawn(function()
		ensureBirdAnim()
		if animator ~= myAnimator or not birdAnimId then return end
		loadTrack("FlyBack", birdAnimId)
		updateLoadedLabel()
	end)
end

-- ========= GUI PRINCIPAL =========
local gui = Instance.new("ScreenGui")
gui.Name = "AnimacionesUnicasGUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
parentGui(gui)

local GREEN = Color3.fromRGB(40, 190, 90)
local DARK = Color3.fromRGB(18, 40, 26)
local BTN = Color3.fromRGB(30, 140, 70)
local FULL_H = 468

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 260, 0, FULL_H)
main.Position = UDim2.new(0.5, -130, 0.3, 0)
main.BackgroundColor3 = DARK
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", main)
stroke.Color = GREEN
stroke.Thickness = 2

local title = Instance.new("Frame")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundColor3 = GREEN
title.BorderSizePixel = 0
title.Parent = main

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -70, 1, 0)
titleLbl.Position = UDim2.new(0, 8, 0, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "Animaciones únicas GUI"
titleLbl.TextColor3 = Color3.new(1, 1, 1)
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = title

local function smallBtn(text, xOffset)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 26, 0, 22)
	b.Position = UDim2.new(1, xOffset, 0, 4)
	b.BackgroundColor3 = Color3.fromRGB(20, 110, 55)
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.BorderSizePixel = 0
	b.Parent = title
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end
local minBtn = smallBtn("-", -58)
local closeBtn = smallBtn("X", -30)
closeBtn.BackgroundColor3 = Color3.fromRGB(190, 50, 50)

local content = Instance.new("Frame")
content.Size = UDim2.new(1, 0, 1, -30)
content.Position = UDim2.new(0, 0, 0, 30)
content.BackgroundTransparency = 1
content.Parent = main

local function makeLabel(text, y, h, size, color)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -20, 0, h)
	l.Position = UDim2.new(0, 10, 0, y)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Font = Enum.Font.Gotham
	l.TextSize = size
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = content
	return l
end

local status = makeLabel("Animación: ---", 8, 20, 13, Color3.fromRGB(180, 255, 200))

local flyBtn = Instance.new("TextButton")
flyBtn.Size = UDim2.new(1, -20, 0, 32)
flyBtn.Position = UDim2.new(0, 10, 0, 34)
flyBtn.BackgroundColor3 = BTN
flyBtn.Text = "FLY: OFF"
flyBtn.TextColor3 = Color3.new(1, 1, 1)
flyBtn.Font = Enum.Font.GothamBold
flyBtn.TextSize = 15
flyBtn.BorderSizePixel = 0
flyBtn.Parent = content
Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 8)

-- ===== barra genérica =====
local function makeSlider(y, minV, maxV, init, onChange)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -30, 0, 10)
	bar.Position = UDim2.new(0, 15, 0, y)
	bar.BackgroundColor3 = Color3.fromRGB(45, 70, 55)
	bar.BorderSizePixel = 0
	bar.Parent = content
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = GREEN
	fill.BorderSizePixel = 0
	fill.Parent = bar
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 18, 0, 18)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.new(1, 1, 1)
	knob.BorderSizePixel = 0
	knob.Parent = bar
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local function setRel(rel)
		rel = math.clamp(rel, 0, 1)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		onChange(math.floor(minV + (maxV - minV) * rel))
	end
	setRel((init - minV) / (maxV - minV))

	local sliding = false
	local function update(i)
		setRel((i.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X)
	end
	connect(bar.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			update(i)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if sliding and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			update(i)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)
end

-- ===== velocidad de vuelo =====
local speedLbl = makeLabel("Velocidad: " .. flySpeed, 74, 18, 13)
makeSlider(100, 10, 300, flySpeed, function(v)
	flySpeed = v
	speedLbl.Text = "Velocidad: " .. v
end)

-- ===== subir / bajar =====
local upBtn = Instance.new("TextButton")
upBtn.Size = UDim2.new(0.5, -15, 0, 32)
upBtn.Position = UDim2.new(0, 10, 0, 130)
upBtn.BackgroundColor3 = BTN
upBtn.Text = "▲ Subir"
upBtn.TextColor3 = Color3.new(1, 1, 1)
upBtn.Font = Enum.Font.GothamBold
upBtn.TextSize = 13
upBtn.BorderSizePixel = 0
upBtn.Parent = content
Instance.new("UICorner", upBtn).CornerRadius = UDim.new(0, 8)

local downBtn = upBtn:Clone()
downBtn.Position = UDim2.new(0.5, 5, 0, 130)
downBtn.Text = "▼ Bajar"
downBtn.Parent = content

local hint = makeLabel("Cargando animaciones...", 168, 72, 11, Color3.fromRGB(150, 210, 170))
hint.TextWrapped = true
hint.TextYAlignment = Enum.TextYAlignment.Top

-- ===== SÚPER VELOCIDAD =====
local speedBtn = Instance.new("TextButton")
speedBtn.Size = UDim2.new(1, -20, 0, 32)
speedBtn.Position = UDim2.new(0, 10, 0, 246)
speedBtn.BackgroundColor3 = BTN
speedBtn.Text = "SÚPER VELOCIDAD: OFF"
speedBtn.TextColor3 = Color3.new(1, 1, 1)
speedBtn.Font = Enum.Font.GothamBold
speedBtn.TextSize = 14
speedBtn.BorderSizePixel = 0
speedBtn.Parent = content
Instance.new("UICorner", speedBtn).CornerRadius = UDim.new(0, 8)

local runLbl = makeLabel("Velocidad al correr: " .. runSpeed, 286, 18, 13)
makeSlider(312, 16, 500, runSpeed, function(v)
	runSpeed = v
	runLbl.Text = "Velocidad al correr: " .. v
	if speedOn and not wormOn and hum then hum.WalkSpeed = v end
end)

local packLbl = makeLabel("Packs: cargando...", 332, 18, 11, Color3.fromRGB(150, 210, 170))

-- ===== FANTASMA VISIBLE (noclip) =====
local ghostBtn = Instance.new("TextButton")
ghostBtn.Size = UDim2.new(1, -20, 0, 32)
ghostBtn.Position = UDim2.new(0, 10, 0, 358)
ghostBtn.BackgroundColor3 = BTN
ghostBtn.Text = "FANTASMA VISIBLE: OFF"
ghostBtn.TextColor3 = Color3.new(1, 1, 1)
ghostBtn.Font = Enum.Font.GothamBold
ghostBtn.TextSize = 14
ghostBtn.BorderSizePixel = 0
ghostBtn.Parent = content
Instance.new("UICorner", ghostBtn).CornerRadius = UDim.new(0, 8)

-- ===== TOUCH FLING =====
local flingBtn = Instance.new("TextButton")
flingBtn.Size = UDim2.new(1, -20, 0, 32)
flingBtn.Position = UDim2.new(0, 10, 0, 398)
flingBtn.BackgroundColor3 = BTN
flingBtn.Text = "TOUCH FLING: OFF"
flingBtn.TextColor3 = Color3.new(1, 1, 1)
flingBtn.Font = Enum.Font.GothamBold
flingBtn.TextSize = 14
flingBtn.BorderSizePixel = 0
flingBtn.Parent = content
Instance.new("UICorner", flingBtn).CornerRadius = UDim.new(0, 8)

-- ===== BLACK HOLE =====
local blackHoleBtn = Instance.new("TextButton")
blackHoleBtn.Size = UDim2.new(1, -20, 0, 32)
blackHoleBtn.Position = UDim2.new(0, 10, 0, 438)
blackHoleBtn.BackgroundColor3 = BTN
blackHoleBtn.Text = "BLACK HOLE: OFF"
blackHoleBtn.TextColor3 = Color3.new(1, 1, 1)
blackHoleBtn.Font = Enum.Font.GothamBold
blackHoleBtn.TextSize = 14
blackHoleBtn.BorderSizePixel = 0
blackHoleBtn.Parent = content
Instance.new("UICorner", blackHoleBtn).CornerRadius = UDim.new(0, 8)

-- ========= GUI APARTE: MODO GUSANIN =========
local wormGui = Instance.new("ScreenGui")
wormGui.Name = "ModoGusaninGUI"
wormGui.ResetOnSpawn = false
wormGui.DisplayOrder = 1000
parentGui(wormGui)

local wormFrame = Instance.new("Frame")
wormFrame.Size = UDim2.new(0, 180, 0, 44)
wormFrame.Position = UDim2.new(0.5, 145, 0.3, 0)
wormFrame.BackgroundColor3 = DARK
wormFrame.BorderSizePixel = 0
wormFrame.Parent = wormGui
Instance.new("UICorner", wormFrame).CornerRadius = UDim.new(0, 10)
local wormStroke = Instance.new("UIStroke", wormFrame)
wormStroke.Color = GREEN
wormStroke.Thickness = 2

local wormBtn = Instance.new("TextButton")
wormBtn.Size = UDim2.new(1, -8, 1, -8)
wormBtn.Position = UDim2.new(0, 4, 0, 4)
wormBtn.BackgroundColor3 = BTN
wormBtn.Text = "MODO GUSANIN: OFF"
wormBtn.TextColor3 = Color3.new(1, 1, 1)
wormBtn.Font = Enum.Font.GothamBold
wormBtn.TextSize = 13
wormBtn.BorderSizePixel = 0
wormBtn.Parent = wormFrame
Instance.new("UICorner", wormBtn).CornerRadius = UDim.new(0, 8)

-- arrastrar botón aparte de Modo Gusanin
do
	local dragging, dragStart, startPos
	connect(wormFrame.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = i.Position
			startPos = wormFrame.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			wormFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

updateLoadedLabel = function()
	local function m(n, label) return label .. (loaded[n] and " ✓" or " ✗") end
	hint.Text = m("Run", "Correr") .. "  " .. m("Idle", "Quieto") .. "  " .. m("Jump", "Salto") ..
		"\n" .. m("FlyIdle", "Vuelo quieto") .. "  " .. m("FlyMove", "Vuelo") .. "  " .. m("Land", "Aterrizaje") ..
		"\n" .. m("FlyUp", "Subir") .. "  " .. m("FlyDown", "Bajar") .. "  " .. m("FlyBack", "Pájaro (W)") ..
		"\nPC: Espacio = subir, Ctrl = bajar"
	packLbl.Text = "Flash: " .. m("SRun", "C") .. " " .. m("SIdle", "Q") .. " " .. m("SJump", "S") ..
		" | Gusanin: " .. m("WRun", "C") .. " " .. m("WIdle", "Q") .. " " .. m("WJump", "S")
end

-- ========= ARRASTRAR MENÚ PRINCIPAL =========
do
	local dragging, dragStart, startPos
	connect(title.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = i.Position
			startPos = main.Position
		end
	end)
	connect(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- ========= SUBIR / BAJAR (botones) =========
local function holdButton(btn, setter)
	connect(btn.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then setter(true) end
	end)
	connect(btn.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then setter(false) end
	end)
end
holdButton(upBtn, function(v) upHeld = v end)
holdButton(downBtn, function(v) downHeld = v end)

-- ========= FLY =========
local function stopFly()
	flying = false
	if tracks.FlyBack and tracks.FlyBack.IsPlaying then
		tracks.FlyBack:Stop(0.15)
	end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end
	if hum then hum.PlatformStand = false end
	flyBtn.Text = "FLY: OFF"
	flyBtn.BackgroundColor3 = BTN
end

local function startFly()
	if not (hum and root) or landing then return end
	flying = true
	flyStart = os.clock()
	hum.PlatformStand = true
	bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
	bg.P = 9000
	bg.CFrame = cam.CFrame
	bg.Parent = root
	flyBtn.Text = "FLY: ON"
	flyBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
end

local function doLand()
	if landing then return end
	stopFly()
	landing = true
	local t = tracks.Land
	local len = (t and loaded.Land and t.Length > 0) and t.Length or 0.1
	landEnd = os.clock() + len
	play("Land")
end

connect(flyBtn.MouseButton1Click, function()
	if flying then stopFly() else startFly() end
end)

-- ========= SÚPER VELOCIDAD (toggle) =========
local function setSpeedMode(on)
	speedOn = on
	if on then
		if hum then
			if hum.WalkSpeed > 0 then origWalk = hum.WalkSpeed end
			if not wormOn then hum.WalkSpeed = runSpeed end
		end
		speedBtn.Text = "SÚPER VELOCIDAD: ON"
		speedBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		if hum and not wormOn then hum.WalkSpeed = origWalk end
		speedBtn.Text = "SÚPER VELOCIDAD: OFF"
		speedBtn.BackgroundColor3 = BTN
	end
end

connect(speedBtn.MouseButton1Click, function()
	setSpeedMode(not speedOn)
end)

-- ========= MODO GUSANIN (botón aparte + lento al moverse) =========
local function setWormMode(on)
	wormOn = on
	if wormOn then
		if hum then
			if hum.WalkSpeed > 0 and hum.WalkSpeed ~= wormWalkSpeed then
				wormPrevWalk = hum.WalkSpeed
			end
			hum.WalkSpeed = wormWalkSpeed
		end
		wormBtn.Text = "MODO GUSANIN: ON"
		wormBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
		current = nil -- fuerza reproducir de inmediato la animación del gusanin
	else
		if hum then
			hum.WalkSpeed = speedOn and runSpeed or wormPrevWalk
		end
		wormBtn.Text = "MODO GUSANIN: OFF"
		wormBtn.BackgroundColor3 = BTN
		current = nil
	end
end

connect(wormBtn.MouseButton1Click, function()
	setWormMode(not wormOn)
end)

-- ========= FANTASMA VISIBLE (noclip) =========
local function restoreCollisions()
	for part in pairs(noclipSaved) do
		if part and part.Parent then part.CanCollide = true end
	end
	noclipSaved = {}
end

local function setNoclip(on)
	noclipOn = on
	if on then
		ghostBtn.Text = "FANTASMA VISIBLE: ON"
		ghostBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		ghostBtn.Text = "FANTASMA VISIBLE: OFF"
		ghostBtn.BackgroundColor3 = BTN
		restoreCollisions()
	end
end

connect(ghostBtn.MouseButton1Click, function()
	setNoclip(not noclipOn)
end)

connect(RunService.Stepped, function()
	if closed or not noclipOn or not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			noclipSaved[p] = true
			p.CanCollide = false
		end
	end
end)

-- ========= TOUCH FLING =========
if not ReplicatedStorage:FindFirstChild("juisdfj0i32i0eidsuf0iok") then
	local detection = Instance.new("Decal")
	detection.Name = "juisdfj0i32i0eidsuf0iok"
	detection.Parent = ReplicatedStorage
end

local function setFling(on)
	hiddenfling = on
	if hiddenfling then
		flingBtn.Text = "TOUCH FLING: ON"
		flingBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		flingBtn.Text = "TOUCH FLING: OFF"
		flingBtn.BackgroundColor3 = BTN
	end
end

connect(flingBtn.MouseButton1Click, function()
	setFling(not hiddenfling)
end)

task.spawn(function()
	local hrp, c, vel, movel = nil, nil, nil, 0.1
	while not closed do
		RunService.Heartbeat:Wait()
		if closed then break end
		if hiddenfling then
			while hiddenfling and not closed and not (c and c.Parent and hrp and hrp.Parent) do
				RunService.Heartbeat:Wait()
				c = lp.Character
				hrp = c and c:FindFirstChild("HumanoidRootPart")
			end

			if hiddenfling and not closed and c and c.Parent and hrp and hrp.Parent then
				vel = hrp.AssemblyLinearVelocity
				hrp.AssemblyLinearVelocity = vel * 10000 + Vector3.new(0, 10000, 0)
				RunService.RenderStepped:Wait()
				if c and c.Parent and hrp and hrp.Parent then
					hrp.AssemblyLinearVelocity = vel
				end
				RunService.Stepped:Wait()
				if c and c.Parent and hrp and hrp.Parent then
					hrp.AssemblyLinearVelocity = vel + Vector3.new(0, movel, 0)
					movel = movel * -1
				end
			end
		end
	end
end)

-- ========= BLACK HOLE =========
local function setBlackHole(on)
	blackHoleOn = on
	if blackHoleOn then
		blackHoleBtn.Text = "BLACK HOLE: ON"
		blackHoleBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		blackHoleBtn.Text = "BLACK HOLE: OFF"
		blackHoleBtn.BackgroundColor3 = BTN
	end
end

connect(blackHoleBtn.MouseButton1Click, function()
	setBlackHole(not blackHoleOn)
end)

connect(RunService.Heartbeat, function()
	if closed or not blackHoleOn or not root or not root.Parent then return end
	local center = root.Position
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and not obj.Anchored then
			local inChar = char and (obj == char or obj:IsDescendantOf(char))
			local hasHum = obj.Parent and (obj.Parent:FindFirstChildOfClass("Humanoid") or (obj.Parent.Parent and obj.Parent.Parent:FindFirstChildOfClass("Humanoid")))
			if not inChar and not hasHum then
				local delta = center - obj.Position
				local dist = delta.Magnitude
				if dist > 0.5 then
					obj.AssemblyLinearVelocity = delta.Unit * math.min(blackHoleStrength, dist * 12)
				end
			end
		end
	end
end)

-- ========= MINIMIZAR / CERRAR =========
local minimized = false
connect(minBtn.MouseButton1Click, function()
	minimized = not minimized
	content.Visible = not minimized
	main.Size = minimized and UDim2.new(0, 260, 0, 30) or UDim2.new(0, 260, 0, FULL_H)
	minBtn.Text = minimized and "+" or "-"
end)

connect(closeBtn.MouseButton1Click, function()
	closed = true
	setWormMode(false)
	setBlackHole(false)
	setFling(false)
	if speedOn then setSpeedMode(false) end
	if noclipOn then setNoclip(false) end
	stopFly()
	stopAll()
	for _, c in ipairs(conns) do c:Disconnect() end
	wormGui:Destroy()
	gui:Destroy()
end)

-- ========= LOOP PRINCIPAL =========
connect(RunService.RenderStepped, function()
	if closed or not (hum and root and hum.Parent) then return end

	if wormOn and hum.WalkSpeed ~= wormWalkSpeed then
		hum.WalkSpeed = wormWalkSpeed
	end

	if landing then
		if os.clock() >= landEnd then
			landing = false
		else
			play("Land")
			status.Text = "Animación: Land"
			return
		end
	end

	local moving = hum.MoveDirection.Magnitude > 0.1
	local wHeld = UIS:IsKeyDown(Enum.KeyCode.W)

	if flying and bv and bg then
		cam = workspace.CurrentCamera
		local dir = Vector3.zero
		if moving then
			local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
			if look.Magnitude > 0 and right.Magnitude > 0 then
				local f = hum.MoveDirection:Dot(look.Unit)
				local r = hum.MoveDirection:Dot(right.Unit)
				dir = cam.CFrame.LookVector * f + cam.CFrame.RightVector * r
			end
		end
		if upHeld or UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
		if downHeld or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		bv.Velocity = dir * flySpeed
		bg.CFrame = cam.CFrame
		moving = dir.Magnitude > 0.1

		if dir.Y < -0.05 and os.clock() - flyStart > 0.6 then
			local reach = 6 + flySpeed * 0.03
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams)
			if hit then
				doLand()
				return
			end
		end
	end

	local state = hum:GetState()
	local airborne = (state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
	local function pick(a, b) return loaded[a] and a or b end
	local desired
	if flying then
		local goingUp = upHeld or UIS:IsKeyDown(Enum.KeyCode.Space)
		local goingDown = downHeld or UIS:IsKeyDown(Enum.KeyCode.LeftControl)
		if not moving then
			desired = "FlyIdle"
		elseif wHeld and loaded.FlyBack then
			desired = "FlyBack"
		elseif goingUp and not goingDown then
			desired = "FlyUp"
		elseif goingDown and not goingUp then
			desired = "FlyDown"
		else
			desired = "FlyMove"
		end
	elseif wormOn then
		if state == Enum.HumanoidStateType.Jumping then
			desired = pick("WJump", "Jump")
		elseif state == Enum.HumanoidStateType.Freefall then
			desired = pick("WFall", pick("WJump", "Jump"))
		elseif moving then
			desired = pick("WRun", "Run")
		else
			desired = pick("WIdle", "Idle")
		end
	elseif speedOn then
		if state == Enum.HumanoidStateType.Jumping then
			desired = pick("SJump", "Jump")
		elseif state == Enum.HumanoidStateType.Freefall then
			desired = pick("SFall", pick("SJump", "Jump"))
		elseif moving then
			desired = pick("SRun", "Run")
		else
			desired = pick("SIdle", "Idle")
		end
	elseif airborne then
		desired = "Jump"
	elseif moving then
		desired = "Run"
	else
		desired = "Idle"
	end
	play(desired)
	status.Text = "Animación: " .. desired .. (wormOn and " [GUSANIN]" or "")
end)

-- ========= RESPAWN =========
connect(lp.CharacterAdded, function(c)
	if closed then return end
	stopFly()
	noclipSaved = {}
	task.wait(0.5)
	setupCharacter(c)
end)

setupCharacter(lp.Character or lp.CharacterAdded:Wait())
