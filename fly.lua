--// ANIMACIONES ÚNICAS GUI (v6)
--// v5 + FANTASMA VISIBLE (noclip)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")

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

local FLASH_BUNDLE = 278807815842060 -- Flash Speedster Animation Pack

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
local packIds = nil      -- { Run=, Idle=, Jump=, Fall= } (AnimationId reales del pack)
local packBusy = false

-- fantasma visible (noclip)
local noclipOn = false
local noclipSaved = {}   -- partes a las que les quité la colisión

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(conns, c)
	return c
end

-- ========= RESOLVER ID REAL DE LA ANIMACIÓN =========
local function resolveId(id)
	local ok, objs = pcall(function()
		return game:GetObjects("rbxassetid://" .. id)
	end)
	if ok and objs and objs[1] then
		local o = objs[1]
		if o:IsA("Animation") then return o.AnimationId end
		local a = o:FindFirstChildWhichIsA("Animation", true)
		if a then return a.AnimationId end
	end
	return "rbxassetid://" .. id
end

-- ========= PACK FLASH SPEEDSTER (bundle) =========
local function categorize(str)
	str = string.lower(str or "")
	if str:find("run") then return "SRun" end
	if str:find("walk") then return "SWalk" end
	if str:find("jump") then return "SJump" end
	if str:find("fall") then return "SFall" end
	if str:find("idle") then return "SIdle" end
	return nil
end

local function ensurePack()
	if packIds or packBusy then
		while packBusy do task.wait(0.1) end
		return
	end
	packBusy = true
	local ids = {}
	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(FLASH_BUNDLE)
	end)
	if ok and details and details.Items then
		for _, item in ipairs(details.Items) do
			if item.Type == "Asset" then
				local ok2, objs = pcall(function()
					return game:GetObjects("rbxassetid://" .. item.Id)
				end)
				if ok2 and objs and objs[1] then
					local list = objs[1]:GetDescendants()
					table.insert(list, objs[1])
					for _, d in ipairs(list) do
						if d:IsA("Animation") then
							local key = categorize(d.Parent and d.Parent.Name) or categorize(d.Name) or categorize(item.Name)
							if key and not ids[key] then
								ids[key] = d.AnimationId
							end
						end
					end
				end
			end
		end
	end
	if not ids.SRun and ids.SWalk then ids.SRun = ids.SWalk end
	ids.SWalk = nil
	packIds = ids
	packBusy = false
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
		if t and loaded[name] then t:Play(0.15) end
	elseif t and loaded[name] and t.Looped and not t.IsPlaying then
		t:Play(0.15)
	end
end

local LOOPED = {
	Run = true, Idle = true, FlyIdle = true, FlyMove = true, FlyUp = true, FlyDown = true,
	SRun = true, SIdle = true, SFall = true,
}

local function loadTrack(name, animId)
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

	if speedOn then
		origWalk = 16
		hum.WalkSpeed = runSpeed
	end

	for name, id in pairs(RAW) do
		resolved[name] = resolved[name] or resolveId(id)
		loadTrack(name, resolved[name])
	end

	-- pack Flash Speedster
	local myAnimator = animator
	task.spawn(function()
		ensurePack()
		if animator ~= myAnimator then return end
		for name, id in pairs(packIds or {}) do
			loadTrack(name, id)
		end
		updateLoadedLabel()
	end)
end

-- ========= GUI =========
local gui = Instance.new("ScreenGui")
gui.Name = "AnimacionesUnicasGUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okParent or not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

local GREEN = Color3.fromRGB(40, 190, 90)
local DARK = Color3.fromRGB(18, 40, 26)
local BTN = Color3.fromRGB(30, 140, 70)
local FULL_H = 428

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
	if speedOn and hum then hum.WalkSpeed = v end
end)

local packLbl = makeLabel("Pack Flash: cargando...", 332, 18, 11, Color3.fromRGB(150, 210, 170))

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

updateLoadedLabel = function()
	local function m(n, label) return label .. (loaded[n] and " ✓" or " ✗") end
	hint.Text = m("Run", "Correr") .. "  " .. m("Idle", "Quieto") .. "  " .. m("Jump", "Salto") ..
		"\n" .. m("FlyIdle", "Vuelo quieto") .. "  " .. m("FlyMove", "Vuelo") .. "  " .. m("Land", "Aterrizaje") ..
		"\n" .. m("FlyUp", "Subir") .. "  " .. m("FlyDown", "Bajar") ..
		"\nPC: Espacio = subir, Ctrl = bajar"
	packLbl.Text = "Flash: " .. m("SRun", "Correr") .. "  " .. m("SIdle", "Quieto") .. "  " ..
		m("SJump", "Salto") .. "  " .. m("SFall", "Caída")
end

-- ========= ARRASTRAR MENÚ =========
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

-- aterrizaje automático: termina el fly y hace el emote de aterrizaje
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
			hum.WalkSpeed = runSpeed
		end
		speedBtn.Text = "SÚPER VELOCIDAD: ON"
		speedBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		if hum then hum.WalkSpeed = origWalk end
		speedBtn.Text = "SÚPER VELOCIDAD: OFF"
		speedBtn.BackgroundColor3 = BTN
	end
end

connect(speedBtn.MouseButton1Click, function()
	setSpeedMode(not speedOn)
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

-- se aplica en cada paso de física para que el juego no vuelva a activar la colisión
connect(RunService.Stepped, function()
	if closed or not noclipOn or not char then return end
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			noclipSaved[p] = true
			p.CanCollide = false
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
	if speedOn then setSpeedMode(false) end
	if noclipOn then setNoclip(false) end
	stopFly()
	stopAll()
	for _, c in ipairs(conns) do c:Disconnect() end
	gui:Destroy()
end)

-- ========= LOOP PRINCIPAL =========
connect(RunService.RenderStepped, function()
	if closed or not (hum and root and hum.Parent) then return end

	-- aterrizando: se reproduce el emote completo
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

		-- detectar suelo al ir hacia abajo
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
		if goingUp and not goingDown then
			desired = "FlyUp"
		elseif goingDown and not goingUp then
			desired = "FlyDown"
		else
			desired = moving and "FlyMove" or "FlyIdle"
		end
	elseif speedOn then
		-- súper velocidad: pack Flash Speedster (si no cargó, usa las normales)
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
	status.Text = "Animación: " .. desired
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
