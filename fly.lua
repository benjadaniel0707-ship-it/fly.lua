local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local AvatarEditorService = game:GetService("AvatarEditorService")
local InsertService = game:GetService("InsertService")

local player = Players.LocalPlayer
local BUNDLE_ID = 100631627459825

local ghostOn = false
local ghostIds = {}      -- idle/walk/run/jump/fall/climb/swim -> AnimationId
local originals = {}     -- backup de animaciones originales
local savedCollide = {}  -- backup de CanCollide
local noclipConn

-- ===== GUI =====
local gui = Instance.new("ScreenGui")
gui.Name = "FantasmaGUI"
gui.ResetOnSpawn = false
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

local frame = Instance.new("Frame", gui)
frame.Size = UDim2.new(0, 230, 0, 120)
frame.Position = UDim2.new(0.5, -115, 0.3, 0)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
frame.Active = true
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", frame)
title.Size = UDim2.new(1, -70, 0, 28)
title.Position = UDim2.new(0, 10, 0, 0)
title.BackgroundTransparency = 1
title.Text = "👻 Fantasma"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left

local function smallBtn(txt, x)
    local b = Instance.new("TextButton", frame)
    b.Size = UDim2.new(0, 24, 0, 22)
    b.Position = UDim2.new(1, x, 0, 3)
    b.Text = txt
    b.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 14
    Instance.new("UICorner", b)
    return b
end
local minBtn = smallBtn("-", -58)
local closeBtn = smallBtn("X", -30)

local body = Instance.new("Frame", frame)
body.Size = UDim2.new(1, 0, 1, -30)
body.Position = UDim2.new(0, 0, 0, 30)
body.BackgroundTransparency = 1

local toggle = Instance.new("TextButton", body)
toggle.Size = UDim2.new(1, -20, 0, 40)
toggle.Position = UDim2.new(0, 10, 0, 5)
toggle.Text = "FANTASMA VISIBLE: OFF"
toggle.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
toggle.TextColor3 = Color3.new(1, 1, 1)
toggle.Font = Enum.Font.GothamBold
toggle.TextSize = 14
Instance.new("UICorner", toggle)

local status = Instance.new("TextLabel", body)
status.Size = UDim2.new(1, -20, 0, 30)
status.Position = UDim2.new(0, 10, 0, 50)
status.BackgroundTransparency = 1
status.Text = "Cargando pack Ghost..."
status.TextColor3 = Color3.fromRGB(200, 200, 200)
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.TextWrapped = true

-- arrastrar menú
do
    local dragging, dragStart, startPos
    frame.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, frame.Position
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    frame.Size = minimized and UDim2.new(0, 230, 0, 30) or UDim2.new(0, 230, 0, 120)
    minBtn.Text = minimized and "+" or "-"
end)

-- ===== Cargar IDs del bundle =====
local KEYS = { "idle", "walk", "run", "jump", "fall", "climb", "swim" }

local function resolveAnimId(assetId)
    local ok, model = pcall(function() return InsertService:LoadAsset(assetId) end)
    if ok and model then
        local anim = model:FindFirstChildWhichIsA("Animation", true)
        if anim and anim.AnimationId ~= "" then
            local id = anim.AnimationId
            model:Destroy()
            return id
        end
        model:Destroy()
    end
    return "rbxassetid://" .. assetId
end

task.spawn(function()
    local ok, info = pcall(function()
        return AvatarEditorService:GetItemDetails(BUNDLE_ID, Enum.AvatarItemType.Bundle)
    end)
    if not ok or not info or not info.BundledItems then
        status.Text = "No se pudo leer el bundle"
        return
    end
    for _, item in ipairs(info.BundledItems) do
        local n = string.lower(item.Name or "")
        for _, key in ipairs(KEYS) do
            if string.find(n, key) and not ghostIds[key] then
                ghostIds[key] = resolveAnimId(item.Id)
            end
        end
    end
    local count = 0
    for _ in pairs(ghostIds) do count += 1 end
    status.Text = count .. " animaciones del pack cargadas"
end)

-- ===== Animaciones =====
local function setAnims(char, useGhost)
    local animate = char:FindFirstChild("Animate")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not animate or not hum then return end

    for key, ghostId in pairs(ghostIds) do
        local folder = animate:FindFirstChild(key)
        if folder then
            for _, anim in ipairs(folder:GetChildren()) do
                if anim:IsA("Animation") then
                    local k = key .. "/" .. anim.Name
                    if useGhost then
                        if not originals[k] then originals[k] = anim.AnimationId end
                        anim.AnimationId = ghostId
                    elseif originals[k] then
                        anim.AnimationId = originals[k]
                    end
                end
            end
        end
    end

    for _, t in ipairs(hum:GetPlayingAnimationTracks()) do t:Stop() end
    animate.Disabled = true
    task.wait()
    animate.Disabled = false

    if not useGhost then originals = {} end
end

-- ===== Noclip =====
local function startNoclip()
    savedCollide = {}
    noclipConn = RunService.Stepped:Connect(function()
        local char = player.Character
        if not char then return end
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                if savedCollide[p] == nil then savedCollide[p] = p.CanCollide end
                p.CanCollide = false
            end
        end
    end)
end

local function stopNoclip()
    if noclipConn then noclipConn:Disconnect() noclipConn = nil end
    for p, v in pairs(savedCollide) do
        if p and p.Parent then p.CanCollide = v end
    end
    savedCollide = {}
end

-- ===== Activar / desactivar =====
local function setGhost(state)
    ghostOn = state
    toggle.Text = "FANTASMA VISIBLE: " .. (state and "ON" or "OFF")
    toggle.BackgroundColor3 = state and Color3.fromRGB(50, 150, 80) or Color3.fromRGB(150, 50, 50)
    if state then startNoclip() else stopNoclip() end
    if player.Character then setAnims(player.Character, state) end
end

toggle.MouseButton1Click:Connect(function() setGhost(not ghostOn) end)

closeBtn.MouseButton1Click:Connect(function()
    if ghostOn then setGhost(false) end
    gui:Destroy()
end)

-- al reaparecer con el modo activo
player.CharacterAdded:Connect(function(char)
    if ghostOn then
        char:WaitForChild("Humanoid")
        char:WaitForChild("Animate")
        task.wait(0.5)
        originals = {}
        savedCollide = {}
        setAnims(char, true)
    end
end)
