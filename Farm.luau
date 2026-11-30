while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Исправлена структура Model.Door")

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

while #CurrentRooms:GetChildren() < 1 or not LocalPlayer.Character do task.wait(1) end

local MainUI = LocalPlayer.PlayerGui:WaitForChild("MainUI", 9e9)
if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	pcall(function() RemotesFolder.PreRunShop:FireServer({}, true) end)
end

task.wait(1)
pcall(function() fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true)) end)
pcall(function() Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy() end)

-- ==========================================
-- ПОЛЕТ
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
	local BaseSpeed = 35
	local Finished = false
	local StuckTime = 0
	
	local RayParams = RaycastParams.new()
	RayParams.FilterType = Enum.RaycastFilterType.Exclude
	RayParams.FilterDescendantsInstances = {Char}
	
	local Conn
	Conn = Services.RunService.RenderStepped:Connect(function(Delta)
		if not HRP.Parent or Hum.Health <= 0 then Finished = true return end

		if (HRP.Position - CurrentPos).Magnitude < 0.5 and not Finished then
			StuckTime += Delta
			if StuckTime > 0.2 then
				for _, P in pairs(Char:GetDescendants()) do
					if P:IsA("BasePart") then P.CanCollide = false end
				end
			end
		else
			StuckTime = 0
			CurrentPos = HRP.Position
		end

		local Direction = (TargetPos - HRP.Position)
		if Direction.Magnitude < 4 then -- Если долетели
			Finished = true
			Conn:Disconnect()
			return
		end
		Direction = Direction.Unit

		local Ray = Services.Workspace:Raycast(HRP.Position, Direction * 6, RayParams)
		local Speed = BaseSpeed
		if Ray then
			Speed = 10 
			local Right = Direction:Cross(Vector3.yAxis).Unit
			Direction = (Direction + Right * 1.0).Unit
		end

		HRP.CFrame = HRP.CFrame + (Direction * (Speed * Delta))
		HRP.AssemblyLinearVelocity = Vector3.zero
	end)

	local Timeout = 15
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
-- ГЛАВНАЯ ЛОГИКА (С учетом Model.Door)
-- ==========================================
local function ProcessRoom(RoomIndex)
	local Timeout = 20
	while not CurrentRooms:FindFirstChild(tostring(RoomIndex)) and Timeout > 0 do
		if not LocalPlayer.Character or LocalPlayer.Character.Humanoid.Health <= 0 then return false end
		task.wait(0.5)
		Timeout -= 0.5
	end

	local Room = CurrentRooms:FindFirstChild(tostring(RoomIndex))
	if not Room then return false end

	-- ВАЖНО: Ищем Модель Door
	local DoorModel = Room:FindFirstChild("Door")
	if not DoorModel then 
		SendCaption("Модель Door не найдена в комнате " .. RoomIndex)
		return true -- Пропускаем комнату
	end

	-- Внутри Модели Door ищем саму дверь (Part) и замок (Lock)
	local DoorPart = DoorModel:FindFirstChild("Door") or DoorModel:FindFirstChildWhichIsA("BasePart")
	local LockPart = DoorModel:FindFirstChild("Lock")
	
	-- Если дверь заперта на ключ (есть Lock)
	if LockPart then
		SendCaption("Комната " .. RoomIndex .. ": Дверь заперта, ищу ключ...")
		if LockPart.CanCollide then LockPart.CanCollide = false end
		
		local Key = Room:FindFirstChild("KeyObtain", true)
		
		-- Ищем в ящиках
		if not Key then
			for _, obj in pairs(Room:GetDescendants()) do
				if obj.Name == "Drawer" and obj:FindFirstChildWhichIsA("ProximityPrompt", true) then
					FlyTo(obj.Position)
					pcall(function() fireproximityprompt(obj:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
					task.wait(0.5)
					Key = Room:FindFirstChild("KeyObtain", true)
					if Key then break end
				end
			end
		end
		
		-- Берем ключ
		if Key and Key:FindFirstChild("Hitbox") then
			SendCaption("Комната " .. RoomIndex .. ": Беру ключ...")
			FlyTo(Key.Hitbox.Position)
			pcall(function() fireproximityprompt(Key:FindFirstChild("ModulePrompt", true)) end)
			task.wait(0.5)
		end
		
		-- Летим к замку
		SendCaption("Комната " .. RoomIndex .. ": Открываю замок...")
		FlyTo(LockPart.Position)
		local UnlockPrompt = DoorModel:FindFirstChild("UnlockPrompt", true) or Room:FindFirstChild("UnlockPrompt", true)
		if UnlockPrompt then
			pcall(function() fireproximityprompt(UnlockPrompt) end)
		end
	else
		-- Дверь без замка (просто кнопка или рычаг)
		local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
		if Switch then
			FlyTo(Switch.Position)
			pcall(function() fireproximityprompt(Switch:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
		elseif DoorPart then
			FlyTo(DoorPart.Position)
			local UnlockPrompt = DoorModel:FindFirstChild("UnlockPrompt", true) or Room:FindFirstChild("UnlockPrompt", true)
			if UnlockPrompt then
				pcall(function() fireproximityprompt(UnlockPrompt) end)
			end
		end
	end
	
	return true
end

-- ==========================================
-- ЦИКЛ
-- ==========================================
while task.wait(1) do
	if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("Humanoid") then continue end
	local Hum = LocalPlayer.Character.Humanoid
	
	if Hum.Health > 0 then
		SendCaption("Старт фарма...")
		local Success = true
		
		for RoomIndex = 0, 4 do
			if Hum.Health <= 0 then Success = false break end
			
			if not ProcessRoom(RoomIndex) then
				Success = false
				break
			end
			task.wait(2)
		end
		
		if Success and Hum.Health > 0 then
			SendCaption("Дошел до 5-й двери! Умираю...")
			task.wait(1)
			Hum.Health = 0
		else
			SendCaption("Погиб! Рестарт...")
		end
	end
	
	SendCaption("Ждем респавн...")
	pcall(function() RemotesFolder.Lobby:FireServer() end)
	
	local RespawnTimeout = 60
	while RespawnTimeout > 0 do
		task.wait(1)
		RespawnTimeout -= 1
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") and LocalPlayer.Character.Humanoid.Health > 0 then break end
	end
	task.wait(5)
end
