local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local flingEvent = ReplicatedStorage:WaitForChild("FlingEvent")

-- Configuración de tus emotes del catálogo
local EMOTES = {
	{
		Name = "Raiden Punch",
		Id = 115203580644128,
		FlingPower = 110,
		Duration = 3.5
	},
	{
		Name = "Realistic Punch",
		Id = 113491263286233,
		FlingPower = 140,
		Duration = 1.5
	},
	{
		Name = "Huge Punch",
		Id = 91107792756845,
		FlingPower = 220,
		Duration = 1.8
	}
}

-- Variables de estado
local currentTrack = nil
local activeFlingPower = 0
local isAttacking = false
local hitDebounce = {}
local isMinimized = false

-- Función para crear el Mini Menú Verde
local function createMenu()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FlingFightMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = player:WaitForChild("PlayerGui")

	-- Contenedor principal
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 225, 0, 180)
	mainFrame.Position = UDim2.new(1, -240, 1, -195)
	mainFrame.BackgroundColor3 = Color3.fromRGB(16, 42, 24) -- Verde oscuro
	mainFrame.BorderSizePixel = 0
	mainFrame.ClipsDescendants = true
	mainFrame.Parent = screenGui

	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, 10)
	uiCorner.Parent = mainFrame

	local uiStroke = Instance.new("UIStroke")
	uiStroke.Color = Color3.fromRGB(46, 204, 113) -- Borde verde brillante
	uiStroke.Thickness = 2
	uiStroke.Parent = mainFrame

	-- Barra superior
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.new(1, 0, 0, 34)
	topBar.BackgroundColor3 = Color3.fromRGB(22, 64, 36) -- Verde cabecera
	topBar.BorderSizePixel = 0
	topBar.Parent = mainFrame

	local topCorner = Instance.new("UICorner")
	topCorner.CornerRadius = UDim.new(0, 10)
	topCorner.Parent = topBar

	-- Título "Fling Fight"
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -65, 1, 0)
	title.Position = UDim2.new(0, 10, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "Fling Fight"
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(210, 255, 220)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.Parent = topBar

	-- Botón Minimizar / Agrandar (- / +)
	local minBtn = Instance.new("TextButton")
	minBtn.Name = "MinimizeButton"
	minBtn.Size = UDim2.new(0, 24, 0, 24)
	minBtn.Position = UDim2.new(1, -56, 0, 5)
	minBtn.BackgroundColor3 = Color3.fromRGB(34, 139, 75)
	minBtn.Text = "-"
	minBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	minBtn.Font = Enum.Font.GothamBold
	minBtn.TextSize = 16
	minBtn.Parent = topBar

	local minCorner = Instance.new("UICorner")
	minCorner.CornerRadius = UDim.new(0, 6)
	minCorner.Parent = minBtn

	-- Botón Cerrar (X)
	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseButton"
	closeBtn.Size = UDim2.new(0, 24, 0, 24)
	closeBtn.Position = UDim2.new(1, -28, 0, 5)
	closeBtn.BackgroundColor3 = Color3.fromRGB(24, 95, 50)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Parent = topBar

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 6)
	closeCorner.Parent = closeBtn

	-- Contenedor de casillas
	local listFrame = Instance.new("Frame")
	listFrame.Name = "ListFrame"
	listFrame.Size = UDim2.new(1, -16, 1, -42)
	listFrame.Position = UDim2.new(0, 8, 0, 38)
	listFrame.BackgroundTransparency = 1
	listFrame.Parent = mainFrame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listFrame

	-- Lógica de Minimizar (-) y Agrandar (+)
	minBtn.MouseButton1Click:Connect(function()
		isMinimized = not isMinimized
		if isMinimized then
			minBtn.Text = "+"
			listFrame.Visible = false
			mainFrame.Size = UDim2.new(0, 225, 0, 34)
			mainFrame.Position = UDim2.new(1, -240, 1, -49)
		else
			minBtn.Text = "-"
			listFrame.Visible = true
			mainFrame.Size = UDim2.new(0, 225, 0, 180)
			mainFrame.Position = UDim2.new(1, -240, 1, -195)
		end
	end)

	-- Lógica de Cerrar (X)
	closeBtn.MouseButton1Click:Connect(function()
		if currentTrack then
			currentTrack:Stop()
			currentTrack = nil
		end
		isAttacking = false
		mainFrame.Visible = false
	end)

	-- Atajo con tecla M para volver a abrir si se cerró con la X
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.KeyCode == Enum.KeyCode.M then
			mainFrame.Visible = not mainFrame.Visible
		end
	end)

	return listFrame
end

-- Función para reproducir emote del catálogo y activar hitbox
local function playEmoteWithFling(emoteData)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	if currentTrack then
		currentTrack:Stop()
		currentTrack = nil
	end

	local desc = humanoid:GetAppliedDescription()
	desc:AddEmote(emoteData.Name, emoteData.Id)
	humanoid:ApplyDescription(desc)

	pcall(function()
		humanoid:PlayEmote(emoteData.Name)
	end)

	isAttacking = true
	activeFlingPower = emoteData.FlingPower
	table.clear(hitDebounce)

	task.wait(0.1)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			if track.Priority == Enum.AnimationPriority.Action or track.Priority == Enum.AnimationPriority.Core then
				currentTrack = track
			end
		end
	end

	task.delay(emoteData.Duration, function()
		if activeFlingPower == emoteData.FlingPower then
			isAttacking = false
		end
	end)
end

-- Configurar detección de impacto en el personaje
local function setupCharacterHitbox(character)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Touched:Connect(function(hit)
				if not isAttacking then return end
				
				local targetChar = hit:FindFirstAncestorOfClass("Model")
				if targetChar and targetChar ~= character then
					local targetHumanoid = targetChar:FindFirstChildOfClass("Humanoid")
					if targetHumanoid and not hitDebounce[targetChar] then
						hitDebounce[targetChar] = true
						flingEvent:FireServer(targetChar, activeFlingPower)
						
						task.delay(0.45, function()
							hitDebounce[targetChar] = nil
						end)
					end
				end
			end)
		end
	end
end

-- Inicializar menú y botones verdes
local listFrame = createMenu()

for i, emote in ipairs(EMOTES) do
	local btn = Instance.new("TextButton")
	btn.Name = emote.Name
	btn.Size = UDim2.new(1, 0, 0, 38)
	btn.BackgroundColor3 = Color3.fromRGB(30, 115, 62) -- Botón verde
	btn.Text = emote.Name .. "  [Fling: " .. emote.FlingPower .. "]"
	btn.TextColor3 = Color3.fromRGB(240, 255, 245)
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 13
	btn.LayoutOrder = i
	btn.Parent = listFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	local btnStroke = Instance.new("UIStroke")
	btnStroke.Color = Color3.fromRGB(55, 185, 105)
	btnStroke.Thickness = 1
	btnStroke.Parent = btn

	btn.MouseButton1Click:Connect(function()
		playEmoteWithFling(emote)
	end)
end

if player.Character then
	setupCharacterHitbox(player.Character)
end
player.CharacterAdded:Connect(setupCharacterHitbox)
