local P    = game:GetService("Players")
local R    = game:GetService("RunService")
local UIS  = game:GetService("UserInputService")
local T    = game:GetService("TweenService")
local plr  = P.LocalPlayer

local FLY_IDS = { 133965316214893, 83739357666592, 101170675501592, 133894991704970 }
local LAND_ID = 71249649760012

local SPEED, MIN_SPD, MAX_SPD = 120, 25, 500

local sheet = {
	idle  = 105615965391929,
	walk  = 132359763739846,
	run   = 102395666091912,
	jump  = 125759104424231,
	fall  = 114894735088933,
	climb = 139712632411464,
	swim  = 73293817715118,
	land  = LAND_ID,
}

local prio = {
	idle  = Enum.AnimationPriority.Idle,
	walk  = Enum.AnimationPriority.Movement,
	run   = Enum.AnimationPriority.Movement,
	climb = Enum.AnimationPriority.Movement,
	swim  = Enum.AnimationPriority.Movement,
	fly   = Enum.AnimationPriority.Movement,
	jump  = Enum.AnimationPriority.Action,
	fall  = Enum.AnimationPriority.Action,
	land  = Enum.AnimationPriority.Action4,
}

local alias = {
	Idle1 = "idle", Idle2 = "idle",
	WalkAnim = "walk", RunAnim = "run",
	JumpAnim = "jump", FallAnim = "fall",
	ClimbAnim = "climb", Swim = "swim", SwimIdle = "swim",
}

local pack, hum, anim = {}, nil, nil
local live, held, conns, hook = false, nil, {}, nil

local fly = { on = false, bv = nil, bg = nil, loop = nil }
local down, landUntil, prevAir, prevVy, badFly = false, 0, false, 0, 0

local gui, box, valLbl
local bAnimOn, bAnimOff, bFlyOn, bFlyOff, bUp, bDown

local function drain(t)
	for i = #t, 1, -1 do pcall(function() t[i]:Disconnect() end) t[i] = nil end
end

local function tint(b, on)
	T:Create(b, TweenInfo.new(0.12), {
		BackgroundColor3 = on and Color3.fromRGB(190, 28, 38) or Color3.fromRGB(26, 32, 54)
	}):Play()
end

-- ===================== animaciones =====================
local function loadFly(i)
	local id = FLY_IDS[i]
	if not id then
		pack.fly = pack.run
		return
	end
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. id
	local t = anim:LoadAnimation(a)
	t.Looped = true
	t.Priority = prio.fly
	pack.fly = t

	task.delay(0.7, function()
		if not live or pack.fly ~= t then return end
		if t.Length == 0 then
			pcall(function() t:Destroy() end)
			loadFly(i + 1)
		end
	end)
end

local function build()
	for k, id in next, sheet do
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. id
		local t = anim:LoadAnimation(a)
		t.Looped = (k ~= "jump" and k ~= "fall" and k ~= "land")
		t.Priority = prio[k]
		pack[k] = t
	end
	loadFly(1)
end

local function run(k, fade, force)
	local t = pack[k]
	if not t then return end
	if held == k and t.IsPlaying and not force then return end
	held = k
	for ok, ot in next, pack do
		if ok ~= k and ot.IsPlaying then ot:Stop(fade) end
	end
	if force or not t.IsPlaying then
		pcall(function() t:Play(fade) end)
	end
end

local function land()
	if not live or not pack.land or os.clock() < landUntil then return end
	landUntil = os.clock() + 1.1
	run("land", 0.06, true)

	local hrp = hum and hum.RootPart
	if hrp then
		local ring = Instance.new("Part")
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(255, 235, 180)
		ring.Transparency = 0.3
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.3, 3, 3)
		ring.CFrame = CFrame.new(hrp.Position - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Parent = workspace
		T:Create(ring, TweenInfo.new(0.55), {
			Size = Vector3.new(0.3, 22, 22), Transparency = 1
		}):Play()
		game:GetService("Debris"):AddItem(ring, 0.7)
	end
end

local function read()
	if not hum or not hum.Parent or hum.Health <= 0 then return nil end
	if os.clock() < landUntil then return "land" end

	if fly.on then
		local vy = hum.RootPart and hum.RootPart.AssemblyLinearVelocity.Y or 0
		if down or vy < -6 then return "fall" end
		return "fly"
	end

	local s = hum:GetState()
	if s == Enum.HumanoidStateType.Climbing then return "climb" end
	if s == Enum.HumanoidStateType.Swimming then return "swim" end
	if hum.FloorMaterial == Enum.Material.Air then
		local y = hum.RootPart and hum.RootPart.AssemblyLinearVelocity.Y or 0
		return y > 2 and "jump" or "fall"
	end
	if hum.MoveDirection.Magnitude > 0.1 then
		return hum.WalkSpeed >= 20 and "run" or "walk"
	end
	return "idle"
end

local function unmount()
	live = false
	if hook then hook:Disconnect() hook = nil end
	drain(conns)
	for _, t in next, pack do pcall(function() t:Stop(0.15) end) end
	table.clear(pack)
	if hum and hum.Parent then
		local o = hum.Parent:FindFirstChild("Animate")
		if o then o.Disabled = false end
	end
	hum, anim, held, badFly = nil, nil, nil, 0
	if bAnimOn then tint(bAnimOn, false) tint(bAnimOff, true) end
end

local function mount(char)
	unmount()
	local h = char and char:WaitForChild("Humanoid", 10)
	if not h then return end
	if h.RigType ~= Enum.HumanoidRigType.R15 then
		warn("[anim] pack R15, avatar R6")
		return
	end
	local a = h:FindFirstChildOfClass("Animator") or Instance.new("Animator", h)
	hum, anim = h, a

	local o = char:FindFirstChild("Animate")
	if o then o.Disabled = true end

	build()
	for _, t in next, a:GetPlayingAnimationTracks() do t:Stop(0.1) end
	live = true

	hook = a.AnimationPlayed:Connect(function(tr)
		local nm = tr.Animation and tr.Animation.Name
		local k = nm and alias[nm]
		if not k then return end
		if tr == pack[k] then return end
		tr:Stop(0.1)
		if held == k and pack[k] and pack[k].IsPlaying then return end
		held = nil
		run(k, 0.1)
	end)

	conns[#conns + 1] = R.Heartbeat:Connect(function()
		if not live or not hum then return end

		-- emote de vuelo muerto: comprobar peso real
		if fly.on and pack.fly and pack.fly ~= pack.run and pack.fly.IsPlaying then
			if pack.fly.Weight < 0.01 then
				badFly = badFly + 1
				if badFly > 45 then pack.fly = pack.run badFly = 0 end
			else
				badFly = 0
			end
		end

		local air = hum.FloorMaterial == Enum.Material.Air
		local vy = hum.RootPart and hum.RootPart.AssemblyLinearVelocity.Y or 0
		if prevAir and not air and not fly.on and prevVy < -28 then land() end
		prevAir, prevVy = air, vy

		local k = read()
		if k then run(k, 0.15) end
	end)

	if bAnimOn then tint(bAnimOn, true) tint(bAnimOff, false) end
end

-- ===================== vuelo =====================
local function stopFly()
	fly.on = false
	down = false
	if fly.loop then fly.loop:Disconnect() fly.loop = nil end
	if fly.bv then fly.bv:Destroy() fly.bv = nil end
	if fly.bg then fly.bg:Destroy() fly.bg = nil end
	local h = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	if h then h.PlatformStand = false end
	if bFlyOn then tint(bFlyOn, false) tint(bFlyOff, true) end
end

local function startFly()
	local c = plr.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	local h   = c and c:FindFirstChildOfClass("Humanoid")
	if not hrp or not h then return end

	if not live then mount(c) end
	task.wait(0.05)
	if not live or not hum then return end

	fly.on = true

	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.P = 1e5
	bv.Velocity = Vector3.zero
	bv.Parent = hrp
	fly.bv = bv

	local bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	bg.P = 1e5
	bg.D = 60
	bg.CFrame = hrp.CFrame
	bg.Parent = hrp
	fly.bg = bg

	-- solo PlatformStand, sin ChangeState(Physics)
	h.PlatformStand = true

	fly.loop = R.RenderStepped:Connect(function()
		if not fly.on or not hrp.Parent then return end
		if not h.PlatformStand then h.PlatformStand = true end

		local cam = workspace.CurrentCamera
		bg.CFrame = CFrame.new(hrp.Position, hrp.Position + cam.CFrame.LookVector)

		local spd = (UIS:IsKeyDown(Enum.KeyCode.LeftShift)) and (SPEED * 2.2) or SPEED
		local v = Vector3.zero

		if UIS.KeyboardEnabled then
			local look, right = cam.CFrame.LookVector, cam.CFrame.RightVector
			if UIS:IsKeyDown(Enum.KeyCode.W) then v += look end
			if UIS:IsKeyDown(Enum.KeyCode.S) then v -= look end
			if UIS:IsKeyDown(Enum.KeyCode.D) then v += right end
			if UIS:IsKeyDown(Enum.KeyCode.A) then v -= right end
		elseif h.MoveDirection.Magnitude > 0.05 then
			v = h.MoveDirection
		end

		v = v * spd
		if UIS:IsKeyDown(Enum.KeyCode.Space) then v += Vector3.yAxis * spd end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or down then v -= Vector3.yAxis * spd end

		bv.Velocity = v
	end)

	if bFlyOn then tint(bFlyOn, true) tint(bFlyOff, false) end
end

local function flipFly()
	if fly.on then stopFly() else startFly() end
end

-- ===================== menú =====================
local function row(parent, txt, order)
	local wrap = Instance.new("Frame")
	wrap.Size = UDim2.new(1, 0, 0, 30)
	wrap.BackgroundTransparency = 1
	wrap.LayoutOrder = order
	wrap.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.44, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.Text = txt
	lbl.TextColor3 = Color3.fromRGB(190, 198, 220)
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = wrap

	local function b(txt2, x, w)
		local x2 = Instance.new("TextButton")
		x2.Size = UDim2.new(w, 0, 1, 0)
		x2.Position = UDim2.new(x, 0, 0, 0)
		x2.BackgroundColor3 = Color3.fromRGB(26, 32, 54)
		x2.BorderSizePixel = 0
		x2.Font = Enum.Font.GothamBold
		x2.Text = txt2
		x2.TextSize = 11
		x2.TextColor3 = Color3.fromRGB(230, 235, 250)
		x2.AutoButtonColor = false
		x2.Parent = wrap
		Instance.new("UICorner", x2).CornerRadius = UDim.new(0, 6)
		return x2
	end

	return b("ON", 0.46, 0.26), b("OFF", 0.74, 0.26)
end

local function boot()
	if gui then return end

	gui = Instance.new("ScreenGui")
	gui.Name = "spx"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = plr:WaitForChild("PlayerGui")

	box = Instance.new("Frame")
	box.Size = UDim2.fromOffset(238
