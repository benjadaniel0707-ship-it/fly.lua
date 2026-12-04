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
	minBtn.Size
