while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Финальная версия (До 5 двери + Авторестарт)")

local Services = setmetatable({}, {
	__index = function(self, Key) return game:GetService(Key) end
})

local LocalPlayer = Services.Players.LocalPlayer
local RemotesFolder = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CurrentRooms = Services.Workspace:FindFirstChild("CurrentRooms")

local function SendCaption(Text)
	pcall(function()
		if firesignal and RemotesFolder:FindFirstChild("Caption") then
			firesignal(RemotesFolder.Caption.OnClientEvent, "[Farm] " .. Text)
		elseif RemotesFolder:FindFirstChild("CaptionClient") then
			RemotesFolder.CaptionClient:Fire("[Farm] " .. Text)
		end
	end)
	print("[Farm]: " .. Text)
end

-- Ждем загрузки персонажа и первой комнаты
while #CurrentRooms:GetChildren() < 1 or not LocalPlayer.Character do
	task.wait(1)
end

local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 9e9)
if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	pcall(function() RemotesFolder.PreRunShop:FireServer({}, true) end)
end

task.wait(1)
pcall(function() fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true)) end)
pcall(function() Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy() end)

-- ==========================================
-- ПЛАВНЫЙ ПОЛЕТ С ОБЛЕТОМ И NOCLIP
-- ==========================================
local function FlyTo(TargetPos)
	local Char = LocalPlayer.Character
	if not Char then return false end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	local Hum = Char:FindFirstChild("Humanoid")
	if not HRP or not Hum or Hum.Health <= 0 then return false end

	local OldGravity = Services.Workspace.Gravity
	Services.Workspace.Gravity = 0

	local StartPos = HRP.Position
	local CurrentPos = StartPos
	local BaseSpeed = 25 
	local Finished = false
	local StuckTime = 0
	
	local RayParams = RaycastParams.new()
	RayParams.FilterType = Enum.RaycastFilterType.Exclude
	RayParams.FilterDescendantsInstances = {Char}
	
	local Conn
	Conn = Services.RunService.RenderStepped:Connect(function(Delta)
		if not HRP.Parent or Hum.Health <= 0 then
			Finished = true
			return
		end

		-- Проверка на застревание
		if (HRP.Position - CurrentPos).Magnitude < 0.5 and not Finished then
			StuckTime += Delta
			if StuckTime > 0.2 then
				-- Включаем Noclip (проходим сквозь)
				for _, P in pairs(Char:GetDescendants()) do
					if P:IsA("BasePart") then P.CanCollide = false end
				end
			end
		else
			StuckTime = 0
			CurrentPos = HRP.Position
		end

		local Direction = (TargetPos - HRP.Position)
		if Direction.Magnitude < 3 then
			Finished = true
			Conn:Disconnect()
			return
		end
		Direction = Direction.Unit

		local Ray = Services.Workspace:Raycast(HRP.Position, Direction * 5, RayParams)
		local Speed = BaseSpeed

		if Ray then
			Speed = 5 -- Замедляемся перед стеной
			local Right = Direction:Cross(Vector3.yAxis).Unit
			Direction = (Direction + Right * 0.8).Unit -- Облет
		elseif StuckTime > 0.2 then
			Speed = 10
		end

		HRP.CFrame = HRP.CFrame + (Direction * (Speed * Delta))
		HRP.AssemblyLinearVelocity = Vector3.zero
	end)

	local Timeout = 15 -- Максимум 15 сек на полет
	while not Finished and Conn.Connected and Timeout > 0 do
		task.wait(0.05)
		Timeout -= 0.05
	end

	if Conn.Connected then Conn:Disconnect() end

	Services.Workspace.Gravity = OldGravity
	for _, P in pairs(Char:GetDescendants()) do
		if P:IsA("BasePart") and (P.Name == "LeftFoot" or P.Name == "RightFoot" or P.Name == "LeftLeg" or P.Name == "RightLeg") then
			P.CanCollide = true
		end
	end
	task.wait(0.1)
	return true
end

-- ==========================================
-- ЛОГИКА ОТКРЫТИЯ ДВЕРИ
-- ==========================================
local function ProcessRoom(RoomIndex)
	local Timeout = 30
	while not CurrentRooms:FindFirstChild(tostring(RoomIndex)) and Timeout > 0 do
		if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("Humanoid") or LocalPlayer.Character.Humanoid.Health <= 0 then
			return false -- Умерли пока ждали
		end
		task.wait(0.5)
		Timeout -= 0.5
	end

	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then return false end

	local Door = Room:FindFirstChild("Door")
	if Door then
		SendCaption("Дверь " .. (RoomIndex + 1))
		pcall(function()
			for _, Object in pairs(Room:GetDescendants()) do
				if Object.Name == "Potted_Plant" and Object:FindFirstChild("Collision") then
					Object.Collision.CanCollide = false
				end
			end
		end)

		if Door:FindFirstChild("Lock") then
			pcall(function() Door.Lock.CanCollide = false end)
			
			local Key = Room:FindFirstChild("KeyObtain", true)
			if not Key then
				for _, obj in pairs(Room:GetDescendants()) do
					if obj.Name == "Drawer" and obj:FindFirstChildWhichIsA("ProximityPrompt", true) then
						if not FlyTo(obj.Position) then return false end
						pcall(function() fireproximityprompt(obj:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
						task.wait(0.5)
						Key = Room:FindFirstChild("KeyObtain", true)
						if Key then break end
					end
				end
			end
			
			if Key and Key:FindFirstChild("Hitbox") then
				if not FlyTo(Key.Hitbox.Position) then return false end
				pcall(function() fireproximityprompt(Key:FindFirstChild("ModulePrompt", true)) end)
				task.wait(0.5)
			end
			
			if not FlyTo(Door.Lock.Position) then return false end
			pcall(function() fireproximityprompt(Door:FindFirstChild("UnlockPrompt", true)) end)
		else
			local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
			if Switch then
				if not FlyTo(Switch.Position) then return false end
				pcall(function() fireproximityprompt(Switch:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
			else
				if not FlyTo(Door.Position) then return false end
			end
		end
	end
	return true
end

-- ==========================================
-- ГЛАВНЫЙ ЦИКЛ С АВТО-РЕСТАРТОМ
-- ==========================================
while task.wait(1) do
	if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("Humanoid") then
		continue
	end
	local Hum = LocalPlayer.Character.Humanoid
	
	-- Если мы живы, начинаем цикл до 5 двери
	if Hum.Health > 0 then
		SendCaption("Начинаю фарм до 5-й двери...")
		local Success = true
		
		for RoomIndex = 0, 4 do
			-- Если умерли во время прохождения, прерываем цикл
			if Hum.Health <= 0 then
				Success = false
				break
			end
			
			if not ProcessRoom(RoomIndex) then
				Success = false
				break
			end
			task.wait(1)
		end
		
		-- Если дошли до 5-й двери и живы, убиваем себя
		if Success and Hum.Health > 0 then
			SendCaption("Долетел до 5-й двери! Умираю...")
			task.wait(2)
			Hum.Health = 0
		else
			SendCaption("Персонаж погиб! Начинаю заново после респавна...")
		end
	end
	
	-- Ждем возрождения (пока Alive не станет true)
	SendCaption("Ожидание респавна...")
	pcall(function() RemotesFolder.Lobby:FireServer() end) -- Пытаемся кинуть в лобби
	
	task.wait(5) -- Пауза перед следующей попыткой
end
