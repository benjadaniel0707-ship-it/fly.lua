local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- CONFIG
local FLY_BUNDLE = 19301911367966
local LAND_BUNDLE = 105110321655892
local SPEED = 60
local LAND_SLOT = "idle" -- qué animación del pack Hero Landing se usa al aterrizar
-- IDs manuales (opcional): si algo no carga, pon aquí el ID, ej: flyIdle = 123456
local OVERRIDE = { flyIdle = nil, flyRun = nil, land = nil }

if _G.SupermanFlyCleanup then pcall(_G.SupermanFlyCleanup) end

-- Buscar animaciones del bundle
local function fetch(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and res and #res > 0 then return res end
    local req = request or http_request or (syn and syn.request)
    if req then
        local ok2, r = pcall(req, { Url = url, Method = "GET" })
        if ok2 and r and r.Body then return r.Body end
    end
end

local function getItems(bundleId)
    local body = fetch("https://catalog.roblox.com/v1/bundles/" .. bundleId .. "/details")
    if not body then return {} end
    local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
    if not ok or not data or not data.items then return {} end
    local items = {}
    for _, it in ipairs(data.items) do
        if it.type == "Asset" then table.insert(items, it) end
    end
    return items
end

local function find(items, key)
    for _, it in ipairs(items) do
        if it.name:lower():find(key, 1, true) then return it end
    end
end

local flyItems, landItems = getItems(FLY_BUNDLE), getItems(LAND_BUNDLE)
for _, it in ipairs(flyItems) do print("[FLY]", it.id, it.name) end
for _, it in ipairs(landItems) do print("[LAND]", it.id, it.name) end

local idle = find(flyItems, "idle")
local run = find(flyItems, "run") or find(flyItems, "walk")
local land = find(landItems, LAND_SLOT) or landItems[1]

local ids = {
    flyIdle = OVERRIDE.flyIdle or (idle and idle.id),
    flyRun = OVERRIDE.flyRun or (run and run.id),
    land = OVERRIDE.land or (land and land.id),
}

-- GUI
local parent = (gethui and gethui()) or game:GetService("CoreGui")
if parent:FindFirstChild("SupermanFly") then parent.SupermanFly:Destroy() end
local gui = Instance.new("ScreenGui", parent)
gui.Name = "SupermanFly"
gui.ResetOnSpawn = false

local menu = Instance.new("Frame", gui)
menu.Size = UDim2.new(0, 190, 0, 104)
menu.Position = UDim2.new(0.02, 0, 0.4, 0)
menu.BackgroundColor3 = Color3.fromRGB(20, 30, 60)
menu.BorderSizePixel = 0
menu.Active = true
menu.Draggable = true
Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", menu)
title.Size = UDim2.new(1, -70, 0, 28)
title.Position = UDim2.new(0, 10, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Superman Fly"
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(255, 220, 60)
title.Font = Enum.Font.GothamBold
title.TextSize = 15

local function smallBtn(text, xOffset, color)
    local b = Instance.new("TextButton", menu)
    b.Size = UDim2.new(0, 26, 0, 22)
    b.Position = UDim2.new(1, xOffset, 0, 4)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 16
    b.BorderSizePixel = 0
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end
local minBtn = smallBtn("-", -58, Color3.fromRGB(70, 80, 120))
local closeBtn = smallBtn("X", -30, Color3.fromRGB(190, 40, 50))

local btn = Instance.new("TextButton", menu)
btn.Size = UDim2.new(1, -20, 0, 38)
btn.Position = UDim2.new(0, 10, 0, 34)
btn.Text = "Fly: OFF"
btn.BackgroundColor3 = Color3.fromRGB(30, 70, 160)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 16
btn.BorderSizePixel = 0
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

local hint = Instance.new("TextLabel", menu)
hint.Size = UDim2.new(1, 0, 0, 20)
hint.Position = UDim2.new(0, 0, 0, 78)
hint.BackgroundTransparency = 1
hint.Text = "Q = volar   |   E = apagar"
hint.TextColor3 = Color3.fromRGB(170, 180, 220)
hint.Font = Enum.Font.Gotham
hint.TextSize = 12

-- Logo flotante "S" (menú minimizado)
local logo = Instance.new("TextButton", gui)
logo.Size = UDim2.new(0, 50, 0, 50)
logo.Visible = false
logo.Text = "S"
logo.BackgroundColor3 = Color3.fromRGB(200, 30, 40)
logo.TextColor3 = Color3.fromRGB(255, 220, 60)
logo.Font = Enum.Font.GothamBlack
logo.TextSize = 30
logo.BorderSizePixel = 0
logo.Active = true
logo.Draggable = true
Instance.new("UICorner", logo).CornerRadius = UDim.new(1, 0)
local stroke = Instance.new("UIStroke", logo)
stroke.Color = Color3.fromRGB(255, 220, 60)
stroke.Thickness = 2

minBtn.MouseButton1Click:Connect(function()
    logo.Position = menu.Position
    menu.Visible = false
    logo.Visible = true
end)
logo.MouseButton1Click:Connect(function()
    menu.Position = logo.Position
    logo.Visible = false
    menu.Visible = true
end)

-- Animaciones
local tracks, current = {}, nil
local function loadTracks(char)
    tracks, current = {}, nil
    local hum = char:WaitForChild("Humanoid")
    local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
    for name, id in pairs(ids) do
        if id then
            local a = Instance.new("Animation")
            a.AnimationId = "rbxassetid://" .. id
            local ok, t = pcall(function() return animator:LoadAnimation(a) end)
            if ok and t then
                t.Priority = Enum.AnimationPriority.Action4
                t.Looped = true
                tracks[name] = t
            end
        end
    end
end

local function play(name)
    if current == name then return end
    if current and tracks[current] then tracks[current]:Stop(0.2) end
    current = name
    if name and tracks[name] then tracks[name]:Play(0.2) end
end

-- Vuelo
local controls
pcall(function() controls = require(player.PlayerScripts.PlayerModule):GetControls() end)

local flying, landed = false, false
local bv, bg, conn, landConn, charConn, inputConn

local function cleanFly()
    if conn then conn:Disconnect() conn = nil end
    if bv then bv:Destroy() bv = nil end
    if bg then bg:Destroy() bg = nil end
end

local function landNow()
    flying, landed = false, true
    cleanFly()
    btn.Text = "Fly: OFF"
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
    play("land")
end

local function stopFly()
    flying = false
    cleanFly()
    btn.Text = "Fly: OFF"
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
    play(nil)
end

local function startFly()
    if flying then return end
    local char = player.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) then return end
    flying, landed = true, false
    btn.Text = "Fly: ON"
    hum.PlatformStand = true

    bv = Instance.new("BodyVelocity", hrp)
    bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    bv.Velocity = Vector3.zero
    bg = Instance.new("BodyGyro", hrp)
    bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    bg.P = 9e4

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { char }

    conn = RunService.RenderStepped:Connect(function()
        if not hrp.Parent then stopFly() return end
        local cf = camera.CFrame
        local mv = controls and controls:GetMoveVector() or Vector3.zero
        local dir = cf.RightVector * mv.X + cf.LookVector * (-mv.Z)
        local moving = dir.Magnitude > 0.1
        local vel = moving and dir.Unit * SPEED or Vector3.zero
        bv.Velocity = vel

        local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
        if flat.Magnitude > 0.01 then
            bg.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat)
        end

        play(moving and "flyRun" or "flyIdle")

        -- aterrizaje automático al bajar cerca del suelo
        if vel.Y < -1 then
            local dist = hum.HipHeight + hrp.Size.Y / 2 + 2
            if workspace:Raycast(hrp.Position, Vector3.new(0, -dist, 0), params) then
                landNow()
            end
        end
    end)
end

-- Botón del menú
btn.MouseButton1Click:Connect(function()
    if flying then stopFly() else startFly() end
end)

-- Teclado: Q prende, E apaga
inputConn =
