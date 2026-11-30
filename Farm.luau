while not game:IsLoaded() do
	task.wait(1)
end

print("Abysall Hub death farm - 7 Door Edition (Path Tracker)")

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
		Mods = {}, Settings = {}, Destination = "Hotel", FriendsOnly = false, MaxPlayers = "1"
	})
	return
end

if GameData and GameData.Floor.Value ~= "Hotel" then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local function SendCaption(Text)
			if firesignal then firesignal(RemotesFolder.Caption.OnClientEvent, "[Abysall Hub] " .. Text)
			else RemotesFolder.CaptionClient:Fire("[Abysall Hub] " .. Text) end
		end
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		SendCaption("Joining a run...")
		RemotesFolder.CreateElevator:FireServer({Mods={}, Settings={}, Destination="Hotel", FriendsOnly=false, MaxPlayers="1"})
	]==])
	RemotesFolder.Lobby:FireServer()
	return
end

if game.PlaceId ~= 6839171747 then
	QueueTeleport([==[
		local RemotesFolder = game:GetService("ReplicatedStorage").RemotesFolder
		local function SendCaption(Text)
			if firesignal then firesignal(RemotesFolder.Caption.OnClientEvent, "[Abysall Hub] " .. Text)
			else RemotesFolder.CaptionClient:Fire("[Abysall Hub] " .. Text) end
		end
		local QueueTeleport = queue_on_teleport or queueonteleport
		QueueTeleport([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		SendCaption("Joining a run...")
		RemotesFolder.CreateElevator:FireServer({Mods={}, Settings={}, Destination="Hotel", FriendsOnly=false, MaxPlayers="1"})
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

-- ============ ДВИЖЕНИЕ ============
local function WalkPosition(TargetPosition)
	local Humanoid = LocalPlayer.Character:WaitForChild("Humanoid", 9e9)
	local Finished = false
	local Connection = Services.RunService.RenderStepped:Connect(function()
		Humanoid:MoveTo(TargetPosition)
		if LocalPlayer:DistanceFromCharacter(TargetPosition) < 6 then
			Finished = true
		end
	end)
	while task.wait() do
		if Finished then Connection:Disconnect() break end
	end
	task.wait()
end

-- ============ ОТКРЫТИЕ ДВЕРИ ============
local function OpenDoorByRoomIndex(RoomIndex)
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

	if Door:FindFirstChild("Lock") then
		SendCaption("Getting key for room " .. RoomIndex .. "...")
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
	else
		local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
		if Switch then
			WalkPosition(Switch.Position)
			local Prompt = Switch:FindFirstChildWhichIsA("ProximityPrompt", true)
			if Prompt then fireproximityprompt(Prompt) end
		else
			WalkPosition(Door.Position)
		end
	end

	return true
end

-- ============ ПРОХОД ДО 7-Й ДВЕРИ ============
local TARGET_ROOM_INDEX = 6  -- 7-я дверь

SendCaption("Starting path to door 7...")

for _, Object in pairs(CurrentRooms["0"].Assets:GetChildren()) do
	if Object.Name == "Potted_Plant" then
		Object.Collision.CanCollide = false
	end
end
OpenDoorByRoomIndex(0)
task.wait(1.5)

for RoomIndex = 1, TARGET_ROOM_INDEX do
	local Timeout = 25
	while LatestRoom and LatestRoom.Value < RoomIndex and Timeout > 0 do
		task.wait(0.5)
		Timeout -= 0.5
	end
	if Timeout <= 0 then
		SendCaption("Timeout waiting for room " .. RoomIndex .. ", retrying...")
	end
	SendCaption("Moving to room " .. RoomIndex .. " (door " .. (RoomIndex + 1) .. ")...")
	OpenDoorByRoomIndex(RoomIndex)
	task.wait(1)
end

-- ============ СМЕРТЬ НА 7-Й ДВЕРИ ============
SendCaption("Reached door 7! Dying now...")
while LatestRoom and LatestRoom.Value < TARGET_ROOM_INDEX do task.wait(0.5) end
task.wait(2)

if replicatesignal then
	replicatesignal(LocalPlayer.Kill)
else
	SendCaption("Waiting ~20 sec to die from drowning...")
	RemotesFolder.Underwater:FireServer(true)
end

LocalPlayer:GetAttributeChangedSignal("Alive"):Wait()
SendCaption("Died at door 7! Rejoining...")

RemotesFolder.PlayAgain:FireServer()
QueueTeleport(TeleportCode)
