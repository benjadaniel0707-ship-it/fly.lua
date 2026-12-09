--// ANIMACIONES ÚNICAS GUI (v6.7 - REPRODUCCIÓN INMEDIATA)
--// LocalScript en StarterPlayer > StarterPlayerScripts, o ejecutar con executor

if getgenv and getgenv().AnimUnicasLoaded then
	warn("[AnimacionesUnicas] ya cargado")
	return
end
if getgenv then getgenv().AnimUnicasLoaded = true end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

-- ========= IDs DEL CATÁLOGO =========
local RAW = {
	Run      = "77006192486785",
	Idle     = "100560542426315",
	Jump     = "98768793881080",
	FlyIdle  = "76361248833307",
	FlyMove  = "140572381704161",
	Land     = "86617727183442",
	FlyUp    = "106522459211648",
	FlyDown  = "75576999498235",
}

local FLASH_BUNDLE     = 266561373986256
local FLASH_BUNDLE_ALT = 278807815842060
local BIRD_BUNDLE      = 165039665882098
local WORM_BUNDLE      = 64947377497157
local FIGHTER_BUNDLE   = 128509543354949
local GHOST_BUNDLE     = 126719361076026

local MANUAL_PACKS = {
	Flash   = {},
	Worm    = {},
	Bird    = {},
	Fighter = {},
	Ghost   = {},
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

local speedOn = false
local runSpeed = 100
local origWalk = 16
local packIds = nil
local packBusy = false

local wormOn = false
local wormWalkSpeed = 7
local wormPrevWalk = 16
local wormIds = nil
local wormBusy = false

local fighterOn = false
local fighterIds = nil
local fighterBusy = false

local ghostOn = false
local ghostIds = nil
local ghostBusy = false

local defaultAnimDisabled = false
local animAnimateScript = nil

local birdAnimId = nil
local birdBusy = false

local noclipOn = false
local noclipSaved = {}

local hiddenfling = false

local magnetOn = false
local magnetStrength = 250

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude or Enum.RaycastFilterType.Blacklist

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

local function resolveId(id)
	local formatted = toAnimId(id)
	if not formatted then return nil end
	local ok, objs = pcall(function()
		return game:GetObjects(formatted)
	end)
	if ok and type(objs) == "table" and objs[1] then
		local o = objs[1]
		if o:IsA("Animation") and o.AnimationId ~= "" then
			return toAnimId(o.AnimationId)
		end
		local a = o:FindFirstChildWhichIsA("Animation", true)
		if a and a.AnimationId ~= "" then
			return toAnimId(a.AnimationId)
		end
	end
	return formatted
end

-- ========= PACKS =========
local function categorizePack(str, prefix)
	str = string.lower(str or "")
	if str:find("run") or str:find("crawl") or str:find("wiggl") or str:find("move") then
		return prefix .. "Run"
	end
	if str:find("walk") then return prefix .. "Walk" end
	if str:find("jump") then return prefix .. "Jump" end
	if str:find("fall") or str:find("freefall") then return prefix .. "Fall" end
	if str:find("idle") or str:find("stand") then return prefix .. "Idle" end
	return nil
end

local function loadBundlePack(bundleId, prefix, manualMap)
	local ids = {}
	local all = {}

	for k, v in pairs(manualMap or {}) do
		local formatted = toAnimId(v)
		if formatted then ids[k] = formatted end
	end

	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(tonumber(bundleId) or bundleId)
	end)

	if ok and type(details) == "table" and details.Items then
		for _, item in ipairs(details.Items) do
			if item.Id then
				local animId = "rbxassetid://" .. tostring(item.Id)
				table.insert(all, animId)
				local key = categorizePack(item.Name, prefix)
				if key and not ids[key] then
					ids[key] = animId
				end
			end
		end
	end

	local runKey, walkKey, idleKey, jumpKey, fallKey =
		prefix .. "Run", prefix .. "Walk", prefix .. "Idle", prefix .. "Jump", prefix .. "Fall"

	if not ids[runKey] and ids[walkKey] then ids[runKey] = ids[walkKey] end
	if not ids[runKey] and ids[idleKey] then ids[runKey] = ids[idleKey] end
	if not ids[runKey] and all[1] then ids[runKey] = all[1] end
	if not ids[idleKey] and ids[runKey] then ids[idleKey] = ids[runKey] end
	if not ids[jumpKey] and ids[runKey] then ids[jumpKey] = ids[runKey] end
	if not ids[fallKey] and (ids[jumpKey] or ids[runKey]) then
		ids[fallKey] = ids[jumpKey] or ids[runKey]
	end
	ids[walkKey] = nil

	return ids
end

local function mergePacks(dest, src)
	if type(src) ~= "table" then return end
	for k, v in pairs(src) do
		if not dest[k] then dest[k] = v end
	end
end

local function ensurePack()
	if packIds then return packIds end
	if packBusy then
		local t0 = os.clock()
		while packBusy and os.clock() - t0 < 15 do task.wait(0.1) end
		return packIds
	end
	packBusy = true
	local merged = {}
	local ok1, res1 = pcall(loadBundlePack, FLASH_BUNDLE, "S", MANUAL_PACKS.Flash)
	if ok1 then mergePacks(merged, res1) end
	local ok2, res2 = pcall(loadBundlePack, FLASH_BUNDLE_ALT, "S", {})
	if ok2 then mergePacks(merged, res2) end
	packIds = merged
	packBusy = false
	return packIds
end

local function ensureWormPack()
	if wormIds then return wormIds end
	if wormBusy then
		local t0 = os.clock()
		while wormBusy and os.clock() - t0 < 15 do task.wait(0.1) end
		return wormIds
	end
	wormBusy = true
	local ok, res = pcall(loadBundlePack, WORM_BUNDLE, "W", MANUAL_PACKS.Worm)
	wormIds = (ok and type(res) == "table") and res or {}
	wormBusy = false
	return wormIds
end

local function ensureFighterPack()
	if fighterIds then return fighterIds end
	if fighterBusy then
		local t0 = os.clock()
		while fighterBusy and os.clock() - t0 < 15 do task.wait(0.1) end
		return fighterIds
	end
	fighterBusy = true
	local ok, res = pcall(loadBundlePack, FIGHTER_BUNDLE, "F", MANUAL_PACKS.Fighter)
	fighterIds = (ok and type(res) == "table") and res or {}
	fighterBusy = false
	return fighterIds
end

local function ensureGhostPack()
	if ghostIds then return ghostIds end
	if ghostBusy then
		local t0 = os.clock()
		while ghostBusy and os.clock() - t0 < 15 do task.wait(0.1) end
		return ghostIds
	end
	ghostBusy = true
	local ok, res = pcall(loadBundlePack, GHOST_BUNDLE, "G", MANUAL_PACKS.Ghost)
	ghostIds = (ok and type(res) == "table") and res or {}
	ghostBusy = false
	return ghostIds
end

local function ensureBirdAnim()
	if birdAnimId then return birdAnimId end
	if birdBusy then
		local t0 = os.clock()
		while birdBusy and os.clock() - t0 < 15 do task.wait(0.1) end
		return birdAnimId
	end
	birdBusy = true

	if MANUAL_PACKS.Bird.FlyBack and MANUAL_PACKS.Bird.FlyBack ~= "" then
		birdAnimId = resolveId(MANUAL_PACKS.Bird.FlyBack)
		birdBusy = false
		return birdAnimId
	end

	local ok, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(tonumber(BIRD_BUNDLE) or BIRD_BUNDLE)
	end)
	if ok and type(details) == "table" and details.Items and details.Items[1] and details.Items[1].Id then
		birdAnimId = "rbxassetid://" .. tostring(details.Items[1].Id)
	end

	birdBusy = false
	return birdAnimId
end

-- ========= ANIMACIONES =========
local function stopAll()
	for _, t in pairs(tracks) do
		pcall(function()
			if t.IsPlaying then t:Stop(0.15) end
		end)
	end
	current = nil
end

local LOOPED = {
	Run = true, Idle = true, FlyIdle = true, FlyMove = true, FlyUp = true, FlyDown = true, FlyBack = true,
	SRun = true, SIdle = true, SFall = true,
	WRun = true, WIdle = true, WFall = true,
	FRun = true, FIdle = true, FFall = true,
	GRun = true, GIdle = true, GFall = true,
}

local function play(name)
	if not name then return end
	local t = tracks[name]
	if current ~= name then
		if current and tracks[current] then
			pcall(function() tracks[current]:Stop(0.15) end)
		end
		current = name
		if t and loaded[name] then
			pcall(function() t:Play(0.15) end)
		end
	elseif t and loaded[name] and t.Looped and not t.IsPlaying then
		pcall(function() t:Play(0.15) end)
	end
end

-- Se reproduce en el acto: ya no espera a Length
local function loadTrack(name, animId)
	if not animId or animId == "" or not animator then return end
	if tracks[name] then return end

	local a = Instance.new("Animation")
	a.AnimationId = animId
	local ok, t = pcall(function() return animator:LoadAnimation(a) end)
	if not (ok and t) then return end

	t.Priority = Enum.AnimationPriority.Action4
	t.Looped = LOOPED[name] or false
	tracks[name] = t
	loaded[name] = true

	if current == name then
		pcall(function() t:Play(0.15) end)
	end
	updateLoadedLabel()

	task.spawn(function()
		local s = os.clock()
		while t.Length == 0 and os.clock() - s < 6 do task.wait(0.1) end
		updateLoadedLabel()
	end)
end

local function loadSet(ids)
	if type(ids) ~= "table" then return end
	for n, id in pairs(ids) do
		loadTrack(n, id)
	end
end

local function isMoving()
	return hum and hum.MoveDirection.Magnitude > 0.1
end

-- ========= ANIMACIÓN POR DEFECTO (compartido) =========
local function killAllTracks()
	if not animator then return end
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		pcall(function() t:Stop(0) end)
	end
	current = nil
end

local function applyDefaultAnim()
	local shouldDisable = wormOn or fighterOn or ghostOn
	if shouldDisable and not defaultAnimDisabled then
		defaultAnimDisabled = true
		local a = char and char:FindFirstChild("Animate")
		if a and a:IsA("BaseScript") then
			animAnimateScript = a
			a.Disabled = true
		end
		killAllTracks()
	elseif (not shouldDisable) and defaultAnimDisabled then
		defaultAnimDisabled = false
		if animAnimateScript and animAnimateScript.Parent then
			animAnimateScript.Disabled = false
		end
		animAnimateScript = nil
		killAllTracks()
	end
end

local function setupCharacter(c)
	if not c then return end
	stopAll()
	tracks, loaded = {}, {}
	char = c
	hum = c:WaitForChild("Humanoid", 10)
	root = c:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then return end
	animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5)
	if not animator then return end

	flying = false
	landing = false
	upHeld, downHeld = false, false
	animAnimateScript = nil
	defaultAnimDisabled = false
	rayParams.FilterDescendantsInstances = { char }

	if wormOn then
		hum.WalkSpeed = wormWalkSpeed
	elseif speedOn then
		hum.WalkSpeed = runSpeed
	end
	if wormOn or fighterOn or ghostOn then
		applyDefaultAnim()
	end

	for name, id in pairs(RAW) do
		resolved[name] = resolved[name] or resolveId(id)
		loadTrack(name, resolved[name])
	end

	local myAnimator = animator

	task.spawn(function()
		loadSet(ensurePack())
		if animator ~= myAnimator then return end
		updateLoadedLabel()
	end)

	task.spawn(function()
		loadSet(ensureWormPack())
		if animator ~= myAnimator then return end
		updateLoadedLabel()
	end)

	task.spawn(function()
		loadSet(ensureFighterPack())
		if animator ~= myAnimator then return end
		updateLoadedLabel()
	end)

	task.spawn(function()
		loadSet(ensureGhostPack())
		if animator ~= myAnimator then return end
		updateLoadedLabel()
	end)

	task.spawn(function()
		local id = ensureBirdAnim()
		if animator ~= myAnimator or not id then return end
		loadTrack("FlyBack", id)
		updateLoadedLabel()
	end)
end

-- ========= GUI =========
local gui = Instance.new("ScreenGui")
gui.Name = "AnimacionesUnicasGUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
parentGui(gui)

local GREEN = Color3.fromRGB(40, 190, 90)
local DARK = Color3.fromRGB(18, 40, 26)
local BTN = Color3.fromRGB(30, 140, 70)
local RED = Color3.fromRGB(190, 40, 40)
local FULL_H = 450

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 260, 0, FULL_H)
main.Position = UDim2.new(0.5, -130, 0.5, -225)
main.BackgroundColor3 = DARK
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", main)
stroke.Color = GREEN
stroke.Thickness = 2

local title = Instance.new("Frame")
title.Size = UDim2.new(1, 0, 0, 30)
title.BackgroundColor3 = GREEN
title.BorderSizePixel = 0
title.Active = true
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
closeBtn.BackgroundColor3 = RED

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.new(1, 0, 1, -30)
content.Position = UDim2.new(0, 0, 0, 30)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 5
content.ScrollBarImageColor3 = GREEN
content.ScrollingDirection = Enum.ScrollingDirection.Y
content.CanvasSize = UDim2.new(0, 0, 0, 890)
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

local function makeSlider(y, minV, maxV, init, onChange)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, -30, 0, 10)
	bar.Position = UDim2.new(0, 15, 0, y)
	bar.BackgroundColor3 = Color3.fromRGB(45, 70, 55)
	bar.BorderSizePixel = 0
	bar.Active = true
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
		local w = bar.AbsoluteSize.X
		if w > 0 then
			setRel((i.Position.X - bar.AbsolutePosition.X) / w)
		end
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

local speedLbl = makeLabel("Velocidad: " .. flySpeed, 74, 18, 13)
makeSlider(100, 10, 300, flySpeed, function(v)
	flySpeed = v
	speedLbl.Text = "Velocidad: " .. v
end)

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

local magnetBtn = Instance.new("TextButton")
magnetBtn.Size = UDim2.new(1, -20, 0, 32)
magnetBtn.Position = UDim2.new(0, 10, 0, 438)
magnetBtn.BackgroundColor3 = BTN
magnetBtn.Text = "IMÁN: OFF"
magnetBtn.TextColor3 = Color3.new(1, 1, 1)
magnetBtn.Font = Enum.Font.GothamBold
magnetBtn.TextSize = 14
magnetBtn.BorderSizePixel = 0
magnetBtn.Parent = content
Instance.new("UICorner", magnetBtn).CornerRadius = UDim.new(0, 8)

local ringBtn = Instance.new("TextButton")
ringBtn.Size = UDim2.new(1, -20, 0, 34)
ringBtn.Position = UDim2.new(0, 10, 0, 478)
ringBtn.BackgroundColor3 = RED
ringBtn.Text = "BLACK HOLE"
ringBtn.TextColor3 = Color3.new(1, 1, 1)
ringBtn.Font = Enum.Font.GothamBold
ringBtn.TextSize = 15
ringBtn.BorderSizePixel = 0
ringBtn.Parent = content
Instance.new("UICorner", ringBtn).CornerRadius = UDim.new(0, 8)
local ringStroke = Instance.new("UIStroke", ringBtn)
ringStroke.Color = Color3.fromRGB(255, 120, 120)
ringStroke.Thickness = 1

local fighterBtn = Instance.new("TextButton")
fighterBtn.Size = UDim2.new(1, -20, 0, 32)
fighterBtn.Position = UDim2.new(0, 10, 0, 518)
fighterBtn.BackgroundColor3 = Color3.fromRGB(40, 55, 45)
fighterBtn.Text = "[ ] MODO FIGHTER"
fighterBtn.TextColor3 = Color3.new(1, 1, 1)
fighterBtn.Font = Enum.Font.GothamBold
fighterBtn.TextSize = 14
fighterBtn.BorderSizePixel = 0
fighterBtn.Parent = content
Instance.new("UICorner", fighterBtn).CornerRadius = UDim.new(0, 8)
local fighterStroke = Instance.new("UIStroke", fighterBtn)
fighterStroke.Color = Color3.fromRGB(120, 140, 125)
fighterStroke.Thickness = 1

-- ===== JUGADORES: TP + PEGARSE =====
local playersLbl = makeLabel("JUGADORES", 560, 16, 11, Color3.fromRGB(150, 210, 170))

local playerList = Instance.new("ScrollingFrame")
playerList.Size = UDim2.new(1, -20, 0, 200)
playerList.Position = UDim2.new(0, 10, 0, 578)
playerList.BackgroundColor3 = Color3.fromRGB(12, 30, 19)
playerList.BorderSizePixel = 0
playerList.ScrollBarThickness = 5
playerList.ScrollBarImageColor3 = GREEN
playerList.ScrollingDirection = Enum.ScrollingDirection.Y
playerList.CanvasSize = UDim2.new(0, 0, 0, 0)
playerList.AutomaticCanvasSize = Enum.AutomaticSize.Y
playerList.Parent = content
Instance.new("UICorner", playerList).CornerRadius = UDim.new(0, 8)
local listLayout = Instance.new("UIListLayout", playerList)
listLayout.Padding = UDim.new(0, 4)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
local listPad = Instance.new("UIPadding", playerList)
listPad.PaddingTop = UDim.new(0, 4)
listPad.PaddingBottom = UDim.new(0, 4)
listPad.PaddingLeft = UDim.new(0, 4)
listPad.PaddingRight = UDim.new(0, 4)

local stickBtn = Instance.new("TextButton")
stickBtn.Size = UDim2.new(1, -20, 0, 32)
stickBtn.Position = UDim2.new(0, 10, 0, 786)
stickBtn.BackgroundColor3 = BTN
stickBtn.Text = "PEGARSE AL JUGADOR: OFF"
stickBtn.TextColor3 = Color3.new(1, 1, 1)
stickBtn.Font = Enum.Font.GothamBold
stickBtn.TextSize = 13
stickBtn.BorderSizePixel = 0
stickBtn.Parent = content
Instance.new("UICorner", stickBtn).CornerRadius = UDim.new(0, 8)

local playersHint = makeLabel("TP = viajar | PEGAR = quedarse pegado", 824, 20, 11, Color3.fromRGB(150, 210, 170))

local stickTarget = nil
local stickOn = false

local function refreshStickBtn()
	if stickOn and stickTarget then
		stickBtn.Text = "PEGADO A: " .. stickTarget.Name
		stickBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	elseif stickTarget then
		stickBtn.Text = "PEGARSE A " .. stickTarget.Name .. ": OFF"
		stickBtn.BackgroundColor3 = BTN
	else
		stickBtn.Text = "PEGARSE AL JUGADOR: OFF"
		stickBtn.BackgroundColor3 = BTN
	end
end

local function teleportTo(plr)
	local tc = plr.Character
	local tr = tc and tc:FindFirstChild("HumanoidRootPart")
	if not (tr and root and root.Parent) then return end
	root.CFrame = tr.CFrame * CFrame.new(0, 0, 4)
	root.AssemblyLinearVelocity = Vector3.zero
	if bv then bv.Velocity = Vector3.zero end
end

local function addRow(plr, index)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 28)
	row.LayoutOrder = index
	row.BackgroundColor3 = (stickOn and stickTarget == plr) and Color3.fromRGB(45, 115, 72) or Color3.fromRGB(26, 60, 40)
	row.BorderSizePixel = 0
	row.Parent = playerList
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -116, 1, 0)
	nameLbl.Position = UDim2.new(0, 6, 0, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.Font = Enum.Font.Gotham
	nameLbl.TextSize = 11
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Parent = row

	local tpBtn = Instance.new("TextButton")
	tpBtn.Size = UDim2.new(0, 50, 0, 22)
	tpBtn.Position = UDim2.new(1, -108, 0, 3)
	tpBtn.BackgroundColor3 = Color3.fromRGB(40, 90, 190)
	tpBtn.Text = "TP"
	tpBtn.TextColor3 = Color3.new(1, 1, 1)
	tpBtn.Font = Enum.Font.GothamBold
	tpBtn.TextSize = 11
	tpBtn.BorderSizePixel = 0
	tpBtn.Parent = row
	Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0, 6)

	local pegBtn = Instance.new("TextButton")
	pegBtn.Size = UDim2.new(0, 50, 0, 22)
	pegBtn.Position = UDim2.new(1, -54, 0, 3)
	pegBtn.BackgroundColor3 = (stickOn and stickTarget == plr) and Color3.fromRGB(60, 200, 100) or BTN
	pegBtn.Text = "PEGAR"
	pegBtn.TextColor3 = Color3.new(1, 1, 1)
	pegBtn.Font = Enum.Font.GothamBold
	pegBtn.TextSize = 10
	pegBtn.BorderSizePixel = 0
	pegBtn.Parent = row
	Instance.new("UICorner", pegBtn).CornerRadius = UDim.new(0, 6)

	connect(tpBtn.MouseButton1Click, function()
		teleportTo(plr)
	end)

	connect(pegBtn.MouseButton1Click, function()
		if stickTarget == plr and stickOn then
			stickOn = false
		else
			stickTarget = plr
			stickOn = true
			teleportTo(plr)
		end
		refreshStickBtn()
		renderPlayers()
	end)
end

function renderPlayers()
	for _, c in ipairs(playerList:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	local i = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp then
			i = i + 1
			addRow(plr, i)
		end
	end
	if i == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 30)
		empty.LayoutOrder = 1
		empty.BackgroundTransparency = 1
		empty.Text = "No hay otros jugadores"
		empty.TextColor3 = Color3.fromRGB(150, 210, 170)
		empty.Font = Enum.Font.Gotham
		empty.TextSize = 11
		empty.Parent = playerList
	end
end

connect(stickBtn.MouseButton1Click, function()
	if not stickTarget then
		stickBtn.Text = "ELEGÍ UN JUGADOR CON 'PEGAR'"
		task.delay(1.6, refreshStickBtn)
		return
	end
	stickOn = not stickOn
	refreshStickBtn()
	renderPlayers()
end)

connect(Players.PlayerAdded, function()
	task.defer(renderPlayers)
end)
connect(Players.PlayerRemoving, function(plr)
	if stickTarget == plr then
		stickTarget = nil
		stickOn = false
		refreshStickBtn()
	end
	task.defer(renderPlayers)
end)

task.defer(renderPlayers)
refreshStickBtn()

-- ========= GUI MODO GUSANIN =========
local wormGui = Instance.new("ScreenGui")
wormGui.Name = "ModoGusaninGUI"
wormGui.ResetOnSpawn = false
wormGui.DisplayOrder = 1000
parentGui(wormGui)

local wormFrame = Instance.new("Frame")
wormFrame.Size = UDim2.new(0, 180, 0, 44)
wormFrame.Position = UDim2.new(0.5, 145, 0.5, -225)
wormFrame.BackgroundColor3 = DARK
wormFrame.BorderSizePixel = 0
wormFrame.Active = true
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

do
	local dragging, dragStart, startPos
	connect(wormBtn.InputBegan, function(i)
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
		"\nGusanín / Fighter / Fantasma desactivan las de por defecto"
	packLbl.Text = "Flash: " .. m("SRun", "C") .. " " .. m("SIdle", "Q") .. " " .. m("SJump", "S") ..
		" | Gusanin: " .. m("WRun", "C") .. " " .. m("WIdle", "Q") .. " " .. m("WJump", "S") ..
		"\nFighter: " .. m("FRun", "C") .. " " .. m("FIdle", "Q") .. " " .. m("FJump", "S") ..
		" | Ghost: " .. m("GRun", "C") .. " " .. m("GIdle", "Q") .. " " .. m("GJump", "S")
end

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
		pcall(function() tracks.FlyBack:Stop(0.15) end)
	end
	if bv then bv:Destroy() bv = nil end
	if bg then bg:Destroy() bg = nil end
	if hum then hum.PlatformStand = false end
	flyBtn.Text = "FLY: OFF"
	flyBtn.BackgroundColor3 = BTN
end

local function startFly()
	cam = workspace.CurrentCamera
	if not (hum and root and cam) or landing then return end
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
	play("FlyIdle")
end

local function doLand()
	if landing then return end
	stopFly()
	landing = true
	local t = tracks.Land
	local len = (t and t.Length > 0) and t.Length or 0.35
	landEnd = os.clock() + len
	play("Land")
end

connect(flyBtn.MouseButton1Click, function()
	if flying then stopFly() else startFly() end
end)

-- ========= SÚPER VELOCIDAD =========
local function setSpeedMode(on)
	speedOn = on
	current = nil
	if on then
		if hum then
			if hum.WalkSpeed > 0 and hum.WalkSpeed ~= runSpeed then origWalk = hum.WalkSpeed end
			if not wormOn then hum.WalkSpeed = runSpeed end
		end
		speedBtn.Text = "SÚPER VELOCIDAD: ON"
		speedBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
		loadSet(ensurePack())
		play(isMoving() and "SRun" or "SIdle")
	else
		if hum and not wormOn then hum.WalkSpeed = origWalk end
		speedBtn.Text = "SÚPER VELOCIDAD: OFF"
		speedBtn.BackgroundColor3 = BTN
	end
end

connect(speedBtn.MouseButton1Click, function()
	setSpeedMode(not speedOn)
end)

-- ========= MODO GUSANIN =========
local function setWormMode(on)
	wormOn = on
	current = nil
	if wormOn then
		if hum then
			if hum.WalkSpeed > 0 and hum.WalkSpeed ~= wormWalkSpeed then
				wormPrevWalk = hum.WalkSpeed
			end
			hum.WalkSpeed = wormWalkSpeed
		end
		applyDefaultAnim()
		wormBtn.Text = "MODO GUSANIN: ON"
		wormBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
		loadSet(ensureWormPack())
		play(isMoving() and "WRun" or "WIdle")
	else
		if hum then
			hum.WalkSpeed = speedOn and runSpeed or wormPrevWalk
		end
		applyDefaultAnim()
		wormBtn.Text = "MODO GUSANIN: OFF"
		wormBtn.BackgroundColor3 = BTN
	end
end

connect(wormBtn.MouseButton1Click, function()
	setWormMode(not wormOn)
end)

-- ========= MODO FIGHTER =========
local function setFighterMode(on)
	fighterOn = on
	current = nil
	if fighterOn then
		applyDefaultAnim()
		fighterBtn.Text = "[X] MODO FIGHTER"
		fighterBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
		fighterStroke.Color = Color3.fromRGB(150, 255, 180)
		loadSet(ensureFighterPack())
		play(isMoving() and "FRun" or "FIdle")
	else
		applyDefaultAnim()
		fighterBtn.Text = "[ ] MODO FIGHTER"
		fighterBtn.BackgroundColor3 = Color3.fromRGB(40, 55, 45)
		fighterStroke.Color = Color3.fromRGB(120, 140, 125)
	end
end

connect(fighterBtn.MouseButton1Click, function()
	setFighterMode(not fighterOn)
end)

-- ========= NOCLIP + FANTASMA (Ghost Pack) =========
local function restoreCollisions()
	for part in pairs(noclipSaved) do
		if part and part.Parent then part.CanCollide = true end
	end
	noclipSaved = {}
end

local function setNoclip(on)
	noclipOn = on
	ghostOn = on
	current = nil
	if on then
		applyDefaultAnim()
		ghostBtn.Text = "FANTASMA VISIBLE: ON"
		ghostBtn.BackgroundColor3 = Color3.fromRGB(120, 140, 210)
		loadSet(ensureGhostPack())
		play(isMoving() and "GRun" or "GIdle")
	else
		applyDefaultAnim()
		ghostBtn.Text = "FANTASMA VISIBLE: OFF"
		ghostBtn.BackgroundColor3 = BTN
		restoreCollisions()
	end
end

connect(ghostBtn.MouseButton1Click, function()
	setNoclip(not noclipOn)
end)

connect(RunService.Stepped, function()
	if closed or not noclipOn or not char or not char.Parent then return end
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
			local t0 = os.clock()
			while hiddenfling and not closed and not (c and c.Parent and hrp and hrp.Parent) do
				RunService.Heartbeat:Wait()
				c = lp.Character
				hrp = c and c:FindFirstChild("HumanoidRootPart")
				if os.clock() - t0 > 5 then break end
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

-- ========= IMÁN =========
local function setMagnet(on)
	magnetOn = on
	if magnetOn then
		magnetBtn.Text = "IMÁN: ON"
		magnetBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 100)
	else
		magnetBtn.Text = "IMÁN: OFF"
		magnetBtn.BackgroundColor3 = BTN
	end
end

connect(magnetBtn.MouseButton1Click, function()
	setMagnet(not magnetOn)
end)

connect(RunService.Heartbeat, function()
	if closed or not magnetOn or not root or not root.Parent then return end
	local center = root.Position
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and not obj.Anchored then
			local inChar = char and (obj == char or obj:IsDescendantOf(char))
			local par = obj.Parent
			local hasHum = par and (par:FindFirstChildOfClass("Humanoid") or (par.Parent and par.Parent:FindFirstChildOfClass("Humanoid")))
			if not inChar and not hasHum then
				local delta = center - obj.Position
				local dist = delta.Magnitude
				if dist > 0.5 then
					obj.AssemblyLinearVelocity = delta.Unit * math.min(magnetStrength, dist * 12)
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

-- ========= BLACK HOLE (anillo) =========
local ringLoaded = false

local RING_SCRIPT = [==[
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G

local function playSound(soundId)
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. soundId
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
end

pcall(playSound, "2865227271")

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "SuperRingPartsGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 300, 0, 560)
MainFrame.Position = UDim2.new(0.5, -150, 0.5, -280)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 20)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, 0, 0, 40)
Title.Text = "Super Ring Parts V6 by lukas"
Title.TextColor3 = Color3.fromRGB(0, 0, 0)
Title.BackgroundColor3 = Color3.fromRGB(0, 204, 204)
Title.Font = Enum.Font.Fondamento
Title.TextSize = 22
Title.Active = true
Title.Parent = MainFrame
Instance.new("UICorner", Title).CornerRadius = UDim.new(0, 20)

local ToggleButton = Instance.new("TextButton")
ToggleButton.Size = UDim2.new(0.8, 0, 0, 40)
ToggleButton.Position = UDim2.new(0.1, 0, 0.1, 0)
ToggleButton.Text = "Ring Off"
ToggleButton.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
ToggleButton.TextColor3 = Color3.fromRGB(0, 0, 0)
ToggleButton.Font = Enum.Font.Fondamento
ToggleButton.TextSize = 18
ToggleButton.Parent = MainFrame
Instance.new("UICorner", ToggleButton).CornerRadius = UDim.new(0, 10)

local config = {
	radius = 50,
	height = 100,
	rotationSpeed = 10,
	attractionStrength = 1000,
}

local function saveConfig()
	if not writefile then return end
	pcall(function()
		writefile("SuperRingPartsConfig.txt", HttpService:JSONEncode(config))
	end)
end

local function loadConfig()
	if not (isfile and readfile) then return end
	pcall(function()
		if isfile("SuperRingPartsConfig.txt") then
			config = HttpService:JSONDecode(readfile("SuperRingPartsConfig.txt"))
		end
	end)
end

pcall(loadConfig)

local function createControl(name, positionY, color, labelText, defaultValue, callback)
	local DecreaseButton = Instance.new("TextButton")
	DecreaseButton.Size = UDim2.new(0.2, 0, 0, 40)
	DecreaseButton.Position = UDim2.new(0.1, 0, positionY, 0)
	DecreaseButton.Text = "-"
	DecreaseButton.BackgroundColor3 = color
	DecreaseButton.TextColor3 = Color3.fromRGB(0, 0, 0)
	DecreaseButton.Font = Enum.Font.Fondamento
	DecreaseButton.TextSize = 18
	DecreaseButton.Parent = MainFrame

	local IncreaseButton = Instance.new("TextButton")
	IncreaseButton.Size = UDim2.new(0.2, 0, 0, 40)
	IncreaseButton.Position = UDim2.new(0.7, 0, positionY, 0)
	IncreaseButton.Text = "+"
	IncreaseButton.BackgroundColor3 = color
	IncreaseButton.TextColor3 = Color3.fromRGB(0, 0, 0)
	IncreaseButton.Font = Enum.Font.Fondamento
	IncreaseButton.TextSize = 18
	IncreaseButton.Parent = MainFrame

	local Display = Instance.new("TextLabel")
	Display.Size = UDim2.new(0.4, 0, 0, 40)
	Display.Position = UDim2.new(0.3, 0, positionY, 0)
	Display.Text = labelText .. ": " .. defaultValue
	Display.BackgroundColor3 = Color3.fromRGB(255, 153, 51)
	Display.TextColor3 = Color3.fromRGB(0, 0, 0)
	Display.Font = Enum.Font.Fondamento
	Display.TextSize = 18
	Display.Parent = MainFrame

	local TextBox = Instance.new("TextBox")
	TextBox.Size = UDim2.new(0.8, 0, 0, 35)
	TextBox.Position = UDim2.new(0.1, 0, positionY + 0.1, 0)
	TextBox.PlaceholderText = "Enter " .. labelText
	TextBox.BackgroundColor3 = Color3.fromRGB(0, 0, 255)
	TextBox.TextColor3 = Color3.fromRGB(0, 0, 0)
	TextBox.Font = Enum.Font.Fondamento
	TextBox.TextSize = 18
	TextBox.Parent = MainFrame
	Instance.new("UICorner", TextBox).CornerRadius = UDim.new(0, 10)

	DecreaseButton.MouseButton1Click:Connect(function()
		local value = tonumber(Display.Text:match("%d+"))
		value = math.max(0, value - 10)
		Display.Text = labelText .. ": " .. value
		callback(value)
		playSound("12221967")
		saveConfig()
	end)

	IncreaseButton.MouseButton1Click:Connect(function()
		local value = tonumber(Display.Text:match("%d+"))
		value = math.min(10000, value + 10)
		Display.Text = labelText .. ": " .. value
		callback(value)
		playSound("12221967")
		saveConfig()
	end)

	TextBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			local newValue = tonumber(TextBox.Text)
			if newValue then
				newValue = math.clamp(newValue, 0, 10000)
				Display.Text = labelText .. ": " .. newValue
				TextBox.Text = ""
				callback(newValue)
				playSound("12221967")
				saveConfig()
			else
				TextBox.Text = ""
			end
		end
	end)
end

createControl("Radius", 0.2, Color3.fromRGB(153, 153, 0), "Radius", config.radius, function(value)
	config.radius = value
end)

createControl("Height", 0.4, Color3.fromRGB(153, 0, 153), "Height", config.height, function(value)
	config.height = value
end)

createControl("RotationSpeed", 0.6, Color3.fromRGB(0, 153, 153), "Rotation Speed", config.rotationSpeed, function(value)
	config.rotationSpeed = value
end)

createControl("AttractionStrength", 0.8, Color3.fromRGB(153, 0, 0), "Attraction Strength", config.attractionStrength, function(value)
	config.attractionStrength = value
end)

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Size = UDim2.new(0, 30, 0, 30)
MinimizeButton.Position = UDim2.new(1, -35, 0, 5)
MinimizeButton.Text = "-"
MinimizeButton.BackgroundColor3 = Color3.fromRGB(255, 255, 0)
MinimizeButton.TextColor3 = Color3.fromRGB(0, 0, 0)
MinimizeButton.Font = Enum.Font.Fondamento
MinimizeButton.TextSize = 15
MinimizeButton.Parent = MainFrame
Instance.new("UICorner", MinimizeButton).CornerRadius = UDim.new(0, 15)

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.new(0, 30, 0, 30)
CloseButton.Position = UDim2.new(1, -70, 0, 5)
CloseButton.Text = "X"
CloseButton.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
CloseButton.TextColor3 = Color3.fromRGB(0, 0, 0)
CloseButton.Font = Enum.Font.Fondamento
CloseButton.TextSize = 15
CloseButton.Parent = MainFrame
Instance.new("UICorner", CloseButton).CornerRadius = UDim.new(0, 15)

CloseButton.MouseButton1Click:Connect(function()
	ScreenGui:Destroy()
end)

local minimized = false
MinimizeButton.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		MainFrame:TweenSize(UDim2.new(0, 300, 0, 40), "Out", "Quad", 0.3, true)
		MinimizeButton.Text = "+"
		for _, child in pairs(MainFrame:GetChildren()) do
			if child:IsA("GuiObject") and child ~= Title and child ~= MinimizeButton and child ~= CloseButton then
				child.Visible = false
			end
		end
	else
		MainFrame:TweenSize(UDim2.new(0, 300, 0, 560), "Out", "Quad", 0.3, true)
		MinimizeButton.Text = "-"
		for _, child in pairs(MainFrame:GetChildren()) do
			if child:IsA("GuiObject") then
				child.Visible = true
			end
		end
	end
	playSound("12221967")
end)

local dragging, dragStart, startPos
local function beginDrag(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = MainFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end
MainFrame.InputBegan:Connect(beginDrag)
Title.InputBegan:Connect(beginDrag)
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
	end
end)

local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
local humanoidRootPart = character:WaitForChild("HumanoidRootPart")

local Folder = Instance.new("Folder", Workspace)
local Part = Instance.new("Part", Folder)
local Attachment1 = Instance.new("Attachment", Part)
Part.Anchored = true
Part.CanCollide = false
Part.Transparency = 1

if not genv.Network then
	genv.Network = {
		BaseParts = {},
		Velocity = Vector3.new(14.46262424, 14.46262424, 14.46262424)
	}

	genv.Network.RetainPart = function(Part)
		if typeof(Part) == "Instance" and Part:IsA("BasePart") and Part:IsDescendantOf(Workspace) then
			table.insert(genv.Network.BaseParts, Part)
			Part.CustomPhysicalProperties = PhysicalProperties.new(0, 0, 0, 0, 0)
			Part.CanCollide = false
		end
	end

	local function EnablePartControl()
		LocalPlayer.ReplicationFocus = Workspace
		RunService.Heartbeat:Connect(function()
			if sethiddenproperty then
				pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", math.huge)
			end
			for _, P in pairs(genv.Network.BaseParts) do
				if P:IsDescendantOf(Workspace) then
					P.Velocity = genv.Network.Velocity
				end
			end
		end)
	end

	EnablePartControl()
end

local ringPartsEnabled = false

local function RetainPart(P)
	if P:IsA("BasePart") and not P.Anchored and P:IsDescendantOf(workspace) then
		if P.Parent == LocalPlayer.Character or P:IsDescendantOf(LocalPlayer.Character) then
			return false
		end
		P.CustomPhysicalProperties = PhysicalProperties.new(0, 0, 0, 0, 0)
		P.CanCollide = false
		return true
	end
	return false
end

local parts = {}
local function addPart(part)
	if RetainPart(part) then
		if not table.find(parts, part) then
			table.insert(parts, part)
		end
	end
end

local function removePart(part)
	local index = table.find(parts, part)
	if index then
		table.remove(parts, index)
	end
end

for _, part in pairs(workspace:GetDescendants()) do
	addPart(part)
end

workspace.DescendantAdded:Connect(addPart)
workspace.DescendantRemoving:Connect(removePart)

RunService.Heartbeat:Connect(function()
	if not ringPartsEnabled then return end
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		local tornadoCenter = hrp.Position
		for _, part in pairs(parts) do
			if part.Parent and not part.Anchored then
				local pos = part.Position
				local distance = (Vector3.new(pos.X, tornadoCenter.Y, pos.Z) - tornadoCenter).Magnitude
				local angle = math.atan2(pos.Z - tornadoCenter.Z, pos.X - tornadoCenter.X)
				local newAngle = angle + math.rad(config.rotationSpeed)
				local targetPos = Vector3.new(
					tornadoCenter.X + math.cos(newAngle) * math.min(config.radius, distance),
					tornadoCenter.Y + (config.height * (math.abs(math.sin((pos.Y - tornadoCenter.Y) / config.height)))),
					tornadoCenter.Z + math.sin(newAngle) * math.min(config.radius, distance)
				)
				local directionToTarget = (targetPos - part.Position).unit
				part.Velocity = directionToTarget * config.attractionStrength
			end
		end
	end
end)

ToggleButton.MouseButton1Click:Connect(function()
	ringPartsEnabled = not ringPartsEnabled
	ToggleButton.Text = ringPartsEnabled and "Tornado On" or "Tornado Off"
	ToggleButton.BackgroundColor3 = ringPartsEnabled and Color3.fromRGB(50, 205, 50) or Color3.fromRGB(160, 82, 45)
	playSound("12221967")
end)

local icon = ""
pcall(function()
	local userId = Players:GetUserIdFromNameAsync("Robloxlukasgames")
	icon = Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size420x420)
end)

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Icon = icon,
			Duration = 5
		})
	end)
end

task.spawn(function()
	task.wait(1)
	notify("Hey", "Enjoy the Script!")
	task.wait(1)
	notify("TIPS", "Click Textbox To edit Any of them")
	task.wait(1)
	notify("Credits", "On scriptblox!")
end)

local hue = 0
RunService.Heartbeat:Connect(function()
	hue = (hue + 0.01) % 1
	MainFrame.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
end)

local textHue = 0
RunService.Heartbeat:Connect(function()
	textHue = (textHue + 0.01) % 1
	Title.TextColor3 = Color3.fromHSV(textHue, 1, 1)
end)

local function extraButton(text, col, xPos)
	local b = Instance.new("TextButton")
	b.Parent = MainFrame
	b.BackgroundColor3 = col
	b.BorderSizePixel = 1
	b.BorderColor3 = Color3.fromRGB(17, 17, 17)
	b.Position = UDim2.new(xPos, 0, 1, -50)
	b.Size = UDim2.new(0.2, 0, 0, 45)
	b.Font = Enum.Font.Legacy
	b.TextColor3 = Color3.fromRGB(242, 243, 243)
	b.Text = text
	b.TextSize = 16
	b.TextScaled = true
	b.TextWrapped = true
	b.Active = true
	return b
end

extraButton("Fly Gui", Color3.fromRGB(0, 0, 255), 0).MouseButton1Click:Connect(function()
	loadstring(game:HttpGet("https://pastebin.com/raw/YSL3xKYU"))()
end)

extraButton("No Fall Dmg", Color3.fromRGB(255, 0, 0), 0.2).MouseButton1Click:Connect(function()
	local runsvc = game:GetService("RunService")
	local rstepped = runsvc.RenderStepped
	local novel = Vector3.zero
	local function nofalldamage(chr)
		local root = chr:WaitForChild("HumanoidRootPart")
		local con
		con = runsvc.Heartbeat:Connect(function()
			if not root.Parent then con:Disconnect() return end
			local oldvel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = novel
			rstepped:Wait()
			root.AssemblyLinearVelocity = oldvel
		end)
	end
	nofalldamage(LocalPlayer.Character)
	LocalPlayer.CharacterAdded:Connect(nofalldamage)
end)

extraButton("Noclip", Color3.fromRGB(0, 0, 0), 0.4).MouseButton1Click:Connect(function()
	local clip = false
	RunService.Stepped:Connect(function()
		if clip then return end
		local c = LocalPlayer.Character
		if c then
			for _, v in pairs(c:GetDescendants()) do
				if v:IsA("BasePart") and v.CanCollide then
					v.CanCollide = false
				end
			end
		end
	end)
end)

extraButton("Inf Jump", Color3.fromRGB(0, 255, 0), 0.6).MouseButton1Click:Connect(function()
	UserInputService.JumpRequest:Connect(function()
		local c = LocalPlayer.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end)
end)

extraButton("Inf Yield", Color3.fromRGB(0, 255, 255), 0.8).MouseButton1Click:Connect(function()
	loadstring(game:HttpGet("https://raw.githubusercontent.com/EdgeIY/infiniteyield/master/source"))()
end)
]==]

connect(ringBtn.MouseButton1Click, function()
	if ringLoaded then
		ringBtn.Text = "BLACK HOLE (activo)"
		task.delay(1.2, function()
			if not closed then ringBtn.Text = "BLACK HOLE" end
		end)
		return
	end

	if not loadstring then
		ringBtn.Text = "BLACK HOLE: sin loadstring"
		return
	end

	local fn, err = loadstring(RING_SCRIPT, "SuperRingParts")
	if not fn then
		warn("[AnimacionesUnicas] ring: " .. tostring(err))
		ringBtn.Text = "BLACK HOLE: error"
		return
	end

	ringLoaded = true
	ringBtn.Text = "BLACK HOLE: ON"
	ringBtn.BackgroundColor3 = Color3.fromRGB(120, 15, 15)

	minimized = true
	content.Visible = false
	main.Size = UDim2.new(0, 260, 0, 30)
	main.Position = UDim2.new(0.5, -130, 0, 20)
	minBtn.Text = "+"

	local ok, e = pcall(fn)
	if not ok then
		warn("[AnimacionesUnicas] ring: " .. tostring(e))
		ringBtn.Text = "BLACK HOLE: error"
		ringLoaded = false
	end
end)

connect(closeBtn.MouseButton1Click, function()
	closed = true
	setWormMode(false)
	setFighterMode(false)
	setNoclip(false)
	setMagnet(false)
	setFling(false)
	stickOn = false
	if speedOn then setSpeedMode(false) end
	stopFly()
	stopAll()
	if hum then hum.WalkSpeed = 16 end
	local sg = lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("SuperRingPartsGUI")
	if sg then sg:Destroy() end
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	wormGui:Destroy()
	gui:Destroy()
	if getgenv then getgenv().AnimUnicasLoaded = false end
end)

-- ========= LOOP PRINCIPAL =========
connect(RunService.RenderStepped, function()
	if closed or not (hum and root and hum.Parent and root.Parent) then return end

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
		if moving and cam then
			local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
			if look.Magnitude > 0 and right.Magnitude > 0 then
				local f = hum.MoveDirection:Dot(look.Unit)
				local r = hum.MoveDirection:Dot(right.Unit)
				dir = cam.CFrame.LookVector * f + cam.CFrame.RightVector * r
			end
		end
		if upHeld or UIS:IsKeyDown(Enum.KeyCode.Space) then
			dir = dir + Vector3.yAxis
		end
		if downHeld or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
			dir = dir - Vector3.yAxis
		end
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

	if stickOn and stickTarget then
		local tc = stickTarget.Character
		local tr = tc and tc:FindFirstChild("HumanoidRootPart")
		if tr and tr.Parent then
			root.CFrame = tr.CFrame * CFrame.new(0, 0, 3.5)
			root.AssemblyLinearVelocity = Vector3.zero
			if bv then bv.Velocity = Vector3.zero end
			status.Text = "Pegado a " .. stickTarget.Name
		end
	end

	local state = hum:GetState()
	local airborne = (state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping)
	local function pick(a, b) return (loaded[a] and a) or b end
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
	elseif fighterOn then
		if state == Enum.HumanoidStateType.Jumping then
			desired = pick("FJump", "Jump")
		elseif state == Enum.HumanoidStateType.Freefall then
			desired = pick("FFall", pick("FJump", "Jump"))
		elseif moving then
			desired = pick("FRun", "Run")
		else
			desired = pick("FIdle", "Idle")
		end
	elseif ghostOn then
		if state == Enum.HumanoidStateType.Jumping then
			desired = pick("GJump", "Jump")
		elseif state == Enum.HumanoidStateType.Freefall then
			desired = pick("GFall", pick("GJump", "Jump"))
		elseif moving then
			desired = pick("GRun", "Run")
		else
			desired = pick("GIdle", "Idle")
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
	status.Text = "Animación: " .. desired
		.. (wormOn and " [GUSANIN]" or "")
		.. (fighterOn and " [FIGHTER]" or "")
		.. (ghostOn and " [FANTASMA]" or "")
end)

-- ========= RESPAWN =========
connect(lp.CharacterAdded, function(c)
	if closed then return end
	stopFly()
	noclipSaved = {}
	task.wait(0.5)
	if not closed then setupCharacter(c) end
end)

pcall(setupCharacter, lp.Character or lp.CharacterAdded:Wait())
