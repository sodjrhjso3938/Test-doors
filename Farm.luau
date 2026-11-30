while not game:IsLoaded() do
	task.wait(1)
end

print("Abysall Hub death farm for DOORS - 7 Door Edition")

local Services = setmetatable({}, {
	__index = function(self, Key)
		return game:GetService(Key)
	end
})

local QueueTeleport = queue_on_teleport or queueonteleport
local TeleportCode = [==[
	loadstring(game:HttpGet("https://raw.githubusercontent.com/bocaj111004/Abysall/refs/heads/main/Scripts/DeathFarm.luau"))()
]==]

local LocalPlayer = Services.Players.LocalPlayer
local RemotesFolder = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CurrentRooms = Services.Workspace:FindFirstChild("CurrentRooms")
local GameData = Services.ReplicatedStorage:FindFirstChild("GameData")

local function SendCaption(Text)
	if firesignal then
		firesignal(RemotesFolder.Caption.OnClientEvent, "[Abysall Hub] " .. Text)
	else
		RemotesFolder.CaptionClient:Fire("[Abysall Hub] " .. Text)
	end
end

-- ============ ЛОББИ / ПОДКЛЮЧЕНИЕ ============
if game.PlaceId == 6516141723 then
	SendCaption("Joining a run...")
	QueueTeleport(TeleportCode)
	RemotesFolder.CreateElevator:FireServer({
		Mods = {},
		Settings = {},
		Destination = "Hotel",
		FriendsOnly = false,
		MaxPlayers = "1"
	})
	return
end

if GameData and GameData.Floor.Value ~= "Hotel" then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local function SendCaption(Text)
			if firesignal then
				firesignal(RemotesFolder.Caption.OnClientEvent, "[Abysall Hub] " .. Text)
			else
				RemotesFolder.CaptionClient:Fire("[Abysall Hub] " .. Text)
			end
		end
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/bocaj111004/Abysall/refs/heads/main/Scripts/DeathFarm.luau"))()]=])
		SendCaption("Joining a run...")
		RemotesFolder.CreateElevator:FireServer({
			Mods = {},
			Settings = {},
			Destination = "Hotel",
			FriendsOnly = false,
			MaxPlayers = "1"
		})
	]==])
	RemotesFolder.Lobby:FireServer()
	return
end

if game.PlaceId ~= 6839171747 then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local function SendCaption(Text)
			if firesignal then
				firesignal(RemotesFolder.Caption.OnClientEvent, "[Abysall Hub] " .. Text)
			else
				RemotesFolder.CaptionClient:Fire("[Abysall Hub] " .. Text)
			end
		end
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/bocaj111004/Abysall/refs/heads/main/Scripts/DeathFarm.luau"))()]=])
		SendCaption("Joining a run...")
		RemotesFolder.CreateElevator:FireServer({
			Mods = {},
			Settings = {},
			Destination = "Hotel",
			FriendsOnly = false,
			MaxPlayers = "1"
		})
	]==])
	Services.TeleportService:Teleport(6516141723)
	return
end

if #CurrentRooms:GetChildren() > 1 or LocalPlayer.Character then
	SendCaption("Run already started, joining a new one...")
	QueueTeleport(TeleportCode)
	RemotesFolder.PlayAgain:FireServer()
	return
end

while #CurrentRooms:GetChildren() < 1 or not LocalPlayer.Character do
	task.wait(1)
end

local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 9e9)

if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	RemotesFolder.PreRunShop:FireServer({}, true)
end

task.wait(1)
fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true))
Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy()

-- ============ ПРОХОД ДО 7-Й ДВЕРИ ============
local function WalkPosition(TargetPosition)
	local RootPart = LocalPlayer.Character:WaitForChild("HumanoidRootPart", 9e9)
	local Humanoid = LocalPlayer.Character:WaitForChild("Humanoid", 9e9)

	local Finished = false
	local Connection = Services.RunService.RenderStepped:Connect(function()
		Humanoid:MoveTo(TargetPosition)
		if LocalPlayer:DistanceFromCharacter(TargetPosition) < 6 then
			Finished = true
		end
	end)

	while task.wait() do
		if Finished then
			Connection:Disconnect()
			break
		end
	end
	task.wait()
	return true
end

-- Открытие двери с ключом
local function OpenLockedDoor(RoomIndex)
	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then return end

	SendCaption("Getting key for room " .. RoomIndex .. "...")
	local Door = Room:FindFirstChild("Door")
	if not Door then return end

	Door.Lock.CanCollide = false
	WalkPosition(Door.Lock.Position)

	local Key = Room:FindFirstChild("KeyObtain", true)
	if Key then
		WalkPosition(Key.Hitbox.Position)
		fireproximityprompt(Key:FindFirstChild("ModulePrompt", true))
	end

	SendCaption("Opening door " .. RoomIndex .. "...")
	Door.Lock.CanCollide = false
	WalkPosition(Door.Lock.Position)
	fireproximityprompt(Door:FindFirstChild("UnlockPrompt", true))
end

-- Дверь без ключа (просто рычаг/кнопка)
local function OpenSimpleDoor(RoomIndex)
	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then return end

	local Door = Room:FindFirstChild("Door")
	if not Door then return end

	-- Если есть рычаг/кнопка
	local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
	if Switch then
		WalkPosition(Switch.Position)
		local Prompt = Switch:FindFirstChildWhichIsA("ProximityPrompt", true)
		if Prompt then
			fireproximityprompt(Prompt)
		end
	else
		-- Просто подходим к двери
		WalkPosition(Door.Position)
	end
end

-- Комната 0 (первая с ключом)
for _, Object in pairs(CurrentRooms["0"].Assets:GetChildren()) do
	if Object.Name == "Potted_Plant" then
		Object.Collision.CanCollide = false
	end
end

SendCaption("Starting 7-door run...")
OpenLockedDoor(0)

-- Ждём пока сгенерируется комната 1
while not CurrentRooms:FindFirstChild("1") do task.wait(0.1) end
task.wait(1)

-- Проходим комнаты 1..6 (двери 2-7)
for RoomIndex = 1, 6 do
	-- Ждём появления комнаты
	local Timeout = 20
	while not CurrentRooms:FindFirstChild(tostring(RoomIndex)) and Timeout > 0 do
		task.wait(0.5)
		Timeout -= 0.5
	end

	if not CurrentRooms:FindFirstChild(tostring(RoomIndex)) then
		SendCaption("Timeout waiting for room " .. RoomIndex)
		break
	end

	SendCaption("Going through room " .. RoomIndex .. "...")

	-- Пробуем сначала замок, потом простую дверь
	local Room = CurrentRooms[tostring(RoomIndex)]
	local Door = Room:FindFirstChild("Door")

	if Door and Door:FindFirstChild("Lock") then
		OpenLockedDoor(RoomIndex)
	else
		OpenSimpleDoor(RoomIndex)
	end

	task.wait(1)
end

-- ============ СМЕРТЬ НА 7-Й ДВЕРИ ============
SendCaption("Reached door 7! Dying now...")

-- Ждём чтобы гарантированно оказаться в 7-й комнате
while not CurrentRooms:FindFirstChild("6") do task.wait(0.5) end
task.wait(2)

-- Убиваем персонажа
if replicatesignal then
	replicatesignal(LocalPlayer.Kill)
else
	SendCaption("Waiting ~20 sec to die from drowning...")
	RemotesFolder.Underwater:FireServer(true)
end

-- Ждём смерти
LocalPlayer:GetAttributeChangedSignal("Alive"):Wait()
SendCaption("Died at door 7! Rejoining...")

RemotesFolder.PlayAgain:FireServer()
QueueTeleport(TeleportCode)
