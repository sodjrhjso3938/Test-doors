while not game:IsLoaded() do
	task.wait(1)
end

print("Doors Farm - Fly to Door 5 with Path Logic")

local Services = setmetatable({}, {
	__index = function(self, Key)
		return game:GetService(Key)
	end
})

local QueueTeleport = queue_on_teleport or queueonteleport
local FarmURL = "https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"

local TeleportCode = [==[
	loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()
]==]

local LocalPlayer = Services.Players.LocalPlayer
local RemotesFolder = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CurrentRooms = Services.Workspace:FindFirstChild("CurrentRooms")
local GameData = Services.ReplicatedStorage:FindFirstChild("GameData")
local LatestRoom = GameData and GameData:FindFirstChild("LatestRoom")

local TARGET_DOOR = 5          -- до какой двери летим (5-я)
local FLY_SPEED = 120          -- скорость полёта (стадов)
local SHOW_PATH = true         -- визуализация маршрута

local function SendCaption(Text)
	if firesignal then
		firesignal(RemotesFolder.Caption.OnClientEvent, "[Farm] " .. Text)
	else
		RemotesFolder.CaptionClient:Fire("[Farm] " .. Text)
	end
end

-- ============================================================
-- ВИЗУАЛИЗАЦИЯ ПУТИ
-- ============================================================
local VizFolder = Instance.new("Folder")
VizFolder.Name = "PathViz"
VizFolder.Parent = Services.Workspace

local function CreatePathPoint(Position, Color)
	if not SHOW_PATH then return end
	local Part = Instance.new("Part")
	Part.Size = Vector3.new(1.5, 1.5, 1.5)
	Part.Shape = Enum.PartType.Ball
	Part.Material = Enum.Material.Neon
	Part.Color = Color or Color3.fromRGB(0, 255, 150)
	Part.Anchored = true
	Part.CanCollide = false
	Part.CFrame = CFrame.new(Position)
	Part.Parent = VizFolder
	Services.Debris:AddItem(Part, 30)
end

local function CreatePathLine(From, To, Color)
	if not SHOW_PATH then return end
	local Distance = (To - From).Magnitude
	local Part = Instance.new("Part")
	Part.Size = Vector3.new(0.15, 0.15, Distance)
	Part.Material = Enum.Material.Neon
	Part.Color = Color or Color3.fromRGB(0, 200, 255)
	Part.Anchored = true
	Part.CanCollide = false
	Part.CFrame = CFrame.lookAt((From + To) / 2, To)
	Part.Parent = VizFolder
	Services.Debris:AddItem(Part, 30)
end

local function HighlightObject(Object, Color)
	if not SHOW_PATH or not Object then return end
	local Box = Instance.new("BoxHandleAdornment")
	Box.Size = Object:GetExtentsSize()
	Box.Adornee = Object
	Box.AlwaysOnTop = true
	Box.ZIndex = 5
	Box.Transparency = 0.4
	Box.Color3 = Color or Color3.fromRGB(255, 220, 0)
	Box.Parent = Object
	Services.Debris:AddItem(Box, 10)
end

-- ============================================================
-- ПОЛЁТ (телепорт-движение, а не ходьба)
-- ============================================================
local function FlyToPosition(TargetPosition, Label)
	local Char = LocalPlayer.Character
	if not Char then return end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	local Humanoid = Char:FindFirstChildOfClass("Humanoid")
	if not HRP or not Humanoid then return end

	CreatePathPoint(TargetPosition, Color3.fromRGB(255, 100, 100))
	CreatePathLine(HRP.Position, TargetPosition)

	local StartPos = HRP.Position
	local Distance = (TargetPosition - StartPos).Magnitude
	local Duration = math.clamp(Distance / FLY_SPEED, 0.3, 3)
	local StartTime = tick()

	local Connection
	Connection = Services.RunService.RenderStepped:Connect(function()
		local T = math.clamp((tick() - StartTime) / Duration, 0, 1)
		-- Плавное движение (ease in-out)
		local Alpha = T < 0.5 and 2 * T * T or 1 - (-2 * T + 2) ^ 2 / 2
		local NewPos = StartPos:Lerp(TargetPosition, Alpha)

		if HRP.Parent then
			HRP.CFrame = CFrame.new(NewPos)
			HRP.Velocity = Vector3.zero
		end

		if T >= 1 then
			Connection:Disconnect()
		end
	end)

	-- Ждём прибытия
	local Timeout = Duration + 2
	while Timeout > 0 do
		if (HRP.Position - TargetPosition).Magnitude < 4 then break end
		task.wait(0.05)
		Timeout -= 0.05
	end
	task.wait(0.1)
end

-- ============================================================
-- ПОИСК КРАТЧАЙШЕГО ПУТИ К ЦЕЛИ (учёт стен / мебели)
-- ============================================================
-- Простая логика: если прямой путь пересекает препятствие — делаем обходную точку.
local function FindShortestPath(FromPos, ToPos, Room)
	local RayParams = RaycastParams.new()
	RayParams.FilterType = Enum.RaycastFilterType.Exclude
	RayParams.FilterDescendantsInstances = {LocalPlayer.Character, VizFolder}

	local Direction = ToPos - FromPos
	local Result = Services.Workspace:Raycast(FromPos, Direction, RayParams)

	if not Result then
		-- Прямой путь свободен
		return {FromPos, ToPos}
	end

	-- Обход препятствия: ставим промежуточную точку сбоку
	local ObstaclePos = Result.Position
	local Perpendicular = Direction.Unit:Cross(Vector3.yAxis).Unit * 8

	local WaypointA = ObstaclePos + Perpendicular
	local WaypointB = ObstaclePos - Perpendicular

	-- Выбираем точку ближе к цели
	local BestWaypoint = (WaypointA - ToPos).Magnitude < (WaypointB - ToPos).Magnitude and WaypointA or WaypointB

	-- Поднимаем немного вверх, чтобы не застрять
	BestWaypoint = BestWaypoint + Vector3.new(0, 2, 0)

	return {FromPos, BestWaypoint, ToPos}
end

local function FlyPath(PathPoints)
	for i = 1, #PathPoints - 1 do
		FlyToPosition(PathPoints[i + 1])
	end
end

-- ============================================================
-- ОТКРЫТИЕ ДВЕРИ (с поиском ключа и облётом)
-- ============================================================
local function OpenDoorWithPath(RoomIndex)
	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then
		SendCaption("Room " .. RoomIndex .. " not found, waiting...")
		local Timeout = 15
		while not CurrentRooms:FindFirstChild(tostring(RoomIndex)) and Timeout > 0 do
			task.wait(0.5)
			Timeout -= 0.5
		end
		Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
		if not Room then return false end
	end

	local Door = Room:FindFirstChild("Door")
	if not Door then return false end

	local HRP = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not HRP then return false end

	-- ---- Если есть замок ----
	if Door:FindFirstChild("Lock") then
		HighlightObject(Door.Lock, Color3.fromRGB(255, 50, 50))

		local Key = Room:FindFirstChild("KeyObtain", true)

		if Key and Key:FindFirstChild("Hitbox") then
			-- 1) Летим к ключу по кратчайшему пути
			SendCaption("Flying to key (room " .. RoomIndex .. ")...")
			HighlightObject(Key, Color3.fromRGB(255, 220, 0))

			local PathToKey = FindShortestPath(HRP.Position, Key.Hitbox.Position, Room)
			FlyPath(PathToKey)

			-- 2) Берём ключ
			local Prompt = Key:FindFirstChild("ModulePrompt", true)
			if Prompt then
				fireproximityprompt(Prompt)
				task.wait(0.3)
			end
		end

		-- 3) Летим к замку и открываем
		SendCaption("Flying to lock (room " .. RoomIndex .. ")...")
		if Door.Lock.CanCollide then Door.Lock.CanCollide = false end

		local PathToLock = FindShortestPath(HRP.Position, Door.Lock.Position, Room)
		FlyPath(PathToLock)

		local UnlockPrompt = Door:FindFirstChild("UnlockPrompt", true)
		if UnlockPrompt then
			fireproximityprompt(UnlockPrompt)
			task.wait(0.3)
		end
	else
		-- ---- Простая дверь (рычаг / кнопка) ----
		local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
		if Switch then
			HighlightObject(Switch, Color3.fromRGB(0, 255, 200))
			SendCaption("Flying to switch (room " .. RoomIndex .. ")...")
			local Path = FindShortestPath(HRP.Position, Switch.Position, Room)
			FlyPath(Path)
			local Prompt = Switch:FindFirstChildWhichIsA("ProximityPrompt", true)
			if Prompt then fireproximityprompt(Prompt) end
		else
			HighlightObject(Door, Color3.fromRGB(0, 255, 200))
			SendCaption("Flying to door (room " .. RoomIndex .. ")...")
			local Path = FindShortestPath(HRP.Position, Door.Position, Room)
			FlyPath(Path)
		end
	end

	return true
end

-- ============================================================
-- ЛОББИ / ПЕРЕХОД МЕЖДУ ПЛЕЙСАМИ
-- ============================================================
if game.PlaceId == 6516141723 then
	SendCaption("Joining a run...")
	QueueTeleport(TeleportCode)
	RemotesFolder.CreateElevator:FireServer({
		Mods = {}, Settings = {}, Destination = "Hotel", FriendsOnly = false, MaxPlayers = "1"
	})
	return
end

if GameData and GameData.Floor.Value ~= "Hotel" then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		RemotesFolder.CreateElevator:FireServer({Mods={}, Settings={}, Destination="Hotel", FriendsOnly=false, MaxPlayers="1"})
	]==])
	RemotesFolder.Lobby:FireServer()
	return
end

if game.PlaceId ~= 6839171747 then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		RemotesFolder.CreateElevator:FireServer({Mods={}, Settings={}, Destination="Hotel", FriendsOnly=false, MaxPlayers="1"})
	]==])
	Services.TeleportService:Teleport(6516141723)
	return
end

if #CurrentRooms:GetChildren() > 1 or LocalPlayer.Character then
	SendCaption("Run already started, rejoining...")
	QueueTeleport(TeleportCode)
	RemotesFolder.PlayAgain:FireServer()
	return
end

while #CurrentRooms:GetChildren() < 1 or not LocalPlayer.Character do
	task.wait(1)
end

-- Пропускаем магазин
local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 9e9)
if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	RemotesFolder.PreRunShop:FireServer({}, true)
end

task.wait(1)
fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true))
Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy()

-- Убираем коллизию у растений в первой комнате
for _, Object in pairs(CurrentRooms["0"].Assets:GetChildren()) do
	if Object.Name == "Potted_Plant" then
		Object.Collision.CanCollide = false
	end
end

-- ============================================================
-- ОСНОВНОЙ ЦИКЛ: ЛЕТИМ ДО 5-Й ДВЕРИ
-- ============================================================
SendCaption("Starting flight to door " .. TARGET_DOOR .. "...")

-- Комната 0 = дверь 1, комната 4 = дверь 5
local TARGET_ROOM_INDEX = TARGET_DOOR - 1

for RoomIndex = 0, TARGET_ROOM_INDEX do
	-- Ждём, пока LatestRoom подтвердит, что мы в нужной комнате
	local Timeout = 30
	while LatestRoom and LatestRoom.Value < RoomIndex and Timeout > 0 do
		task.wait(0.3)
		Timeout -= 0.3
	end

	SendCaption("Door " .. (RoomIndex + 1) .. "/" .. TARGET_DOOR .. " - opening...")
	OpenDoorWithPath(RoomIndex)
	task.wait(0.8)
end

-- ============================================================
-- СМЕРТЬ НА 5-Й ДВЕРИ
-- ============================================================
SendCaption("Reached door " .. TARGET_DOOR .. "! Dying now...")
task.wait(2)

if replicatesignal then
	replicatesignal(LocalPlayer.Kill)
else
	SendCaption("Waiting ~20 sec to die from drowning...")
	RemotesFolder.Underwater:FireServer(true)
end

LocalPlayer:GetAttributeChangedSignal("Alive"):Wait()
SendCaption("Died at door " .. TARGET_DOOR .. "! Rejoining...")

RemotesFolder.PlayAgain:FireServer()
QueueTeleport(TeleportCode)
