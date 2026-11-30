-- Скрипт написан на основе оригинального DeathFarm от Abysall Hub
while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Скрипт запущен (До 5-й двери)")

local Services = setmetatable({}, {
	__index = function(self, Key) return game:GetService(Key) end
})

local LocalPlayer = Services.Players.LocalPlayer
local RemotesFolder = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CurrentRooms = Services.Workspace:FindFirstChild("CurrentRooms")
local GameData = Services.ReplicatedStorage:FindFirstChild("GameData")

-- Функция для уведомлений в игре (безопасная)
local function SendCaption(Text)
	if firesignal and RemotesFolder:FindFirstChild("Caption") then
		firesignal(RemotesFolder.Caption.OnClientEvent, "[Farm] " .. Text)
	elseif RemotesFolder:FindFirstChild("CaptionClient") then
		RemotesFolder.CaptionClient:Fire("[Farm] " .. Text)
	end
	print("[Farm]: " .. Text)
end

-- Ждём загрузки
while #CurrentRooms:GetChildren() < 1 or not LocalPlayer.Character do
	task.wait(1)
end

local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 9e9)
if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	RemotesFolder.PreRunShop:FireServer({}, true)
end

task.wait(1)
pcall(function()
	fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true))
end)
pcall(function()
	Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy()
end)

-- Оригинальная функция ходьбы от Abysall (без жестких телепортов)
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
	task.wait(0.5) -- Небольшая пауза, чтобы игра успела прогрузить
	return true
end

-- Убираем коллизию у цветка в первой комнате
pcall(function()
	for _, Object in pairs(CurrentRooms["0"].Assets:GetChildren()) do
		if Object.Name == "Potted_Plant" then
			Object.Collision.CanCollide = false
		end
	end
end)

-- Главный цикл (проходим комнаты 0, 1, 2, 3, 4 - это и есть 1-5 двери)
local TARGET_ROOM = 4 

SendCaption("Начинаю путь до 5-й двери...")

for RoomIndex = 0, TARGET_ROOM do
	-- Ждём, пока комната прогрузится в игре
	local Timeout = 30
	while not CurrentRooms:FindFirstChild(tostring(RoomIndex)) and Timeout > 0 do
		task.wait(0.5)
		Timeout -= 0.5
	end

	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then
		SendCaption("Не дождался комнаты " .. RoomIndex)
		break
	end

	local Door = Room:FindFirstChild("Door")
	if Door then
		SendCaption("Прохожу дверь " .. (RoomIndex + 1))
		
		-- Если дверь с замком
		if Door:FindFirstChild("Lock") then
			Door.Lock.CanCollide = false
			
			-- Ищем ключ
			local Key = Room:FindFirstChild("KeyObtain", true)
			
			-- Если ключ в ящике (часто бывает на 5-й двери)
			if not Key then
				for _, obj in pairs(Room:GetDescendants()) do
					if obj.Name == "Drawer" and obj:FindFirstChildWhichIsA("ProximityPrompt", true) then
						WalkPosition(obj.Position)
						pcall(function()
							fireproximityprompt(obj:FindFirstChildWhichIsA("ProximityPrompt", true))
						end)
						task.wait(0.5)
						Key = Room:FindFirstChild("KeyObtain", true)
						if Key then break end
					end
				end
			end
			
			-- Идём к ключу
			if Key and Key:FindFirstChild("Hitbox") then
				WalkPosition(Key.Hitbox.Position)
				pcall(function()
					fireproximityprompt(Key:FindFirstChild("ModulePrompt", true))
				end)
				task.wait(0.5)
			end
			
			-- Идём к замку и открываем
			Door.Lock.CanCollide = false
			WalkPosition(Door.Lock.Position)
			pcall(function()
				fireproximityprompt(Door:FindFirstChild("UnlockPrompt", true))
			end)
		else
			-- Простая дверь (рычаг/кнопка)
			local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
			if Switch then
				WalkPosition(Switch.Position)
				pcall(function()
					fireproximityprompt(Switch:FindFirstChildWhichIsA("ProximityPrompt", true))
				end)
			else
				WalkPosition(Door.Position)
			end
		end
	end
	
	task.wait(1) -- Пауза между дверями
end

-- Смерть на 5-й двери
SendCaption("Долетел до 5-й двери! Умираю...")
task.wait(2)

local Humanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
if Humanoid then
	Humanoid.Health = 0
end

-- Автоматический перезаход в лобби (если поддерживается)
task.wait(3)
pcall(function()
	RemotesFolder.Lobby:FireServer()
end)
