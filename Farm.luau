while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Навигация по комнатам (Обход Г-образных)")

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
-- БАЗОВЫЙ ПОЛЕТ (ПЛАВНЫЙ, БЕЗ АНТИЧИТА)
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
	local BaseSpeed = 18 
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
		if Direction.Magnitude < 4 then
			Finished = true
			Conn:Disconnect()
			return
		end
		Direction = Direction.Unit

		local Ray = Services.Workspace:Raycast(HRP.Position, Direction * 6, RayParams)
		local Speed = BaseSpeed
		if Ray then
			Speed = 8
			local Right = Direction:Cross(Vector3.yAxis).Unit
			Direction = (Direction + Right * 1.0).Unit
		end

		HRP.CFrame = HRP.CFrame + (Direction * (Speed * Delta))
		HRP.AssemblyLinearVelocity = Vector3.zero
	end)

	local Timeout = 20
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
-- НАВИГАЦИЯ С ОБХОДОМ СТЕН (ЧЕРЕЗ ЦЕНТРЫ КОМНАТ)
-- ==========================================
local function NavigateToRoom(RoomIndex)
	local CurrentRoom = CurrentRooms:FindFirstChild(tostring(RoomIndex - 1))
	local NextRoom = CurrentRooms:FindFirstChild(tostring(RoomIndex))

	if not NextRoom then return nil end

	-- Если текущей комнаты нет (самая первая), просто летим в следующую
	if not CurrentRoom then
		local door = NextRoom:FindFirstChild("Door")
		return door and door.Position or NextRoom:GetPivot().Position
	end

	-- Получаем примерные центры комнат
	local CurrentCenter = CurrentRoom:GetPivot().Position
	local NextCenter = NextRoom:GetPivot().Position

	-- Считаем, насколько сильно комнаты смещены по X и Z
	local diffX = math.abs(NextCenter.X - CurrentCenter.X)
	local diffZ = math.abs(NextCenter.Z - CurrentCenter.Z)

	-- Если комната смещена сильно (Г-образный поворот), летим сначала в центр, потом к двери
	if diffX > 15 or diffZ > 15 then
		SendCaption("Обход поворота (Г-образная комната)...")
		-- 1. Летим в центр текущей комнаты (безопасная зона)
		FlyTo(CurrentCenter)
		task.wait(0.2)
		
		-- 2. Летим к двери следующей комнаты
		local NextDoor = NextRoom:FindFirstChild("Door")
		if NextDoor then
			return NextDoor.Position
		end
	end
	
	-- Если комната прямая, просто летим к двери
	local door = NextRoom:FindFirstChild("Door")
	return door and door.Position or NextCenter
end

-- ==========================================
-- ЛОГИКА ПРОХОЖДЕНИЯ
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

	local DoorModel = Room:FindFirstChild("Door")
	if not DoorModel then return true end

	local LockPart = DoorModel:FindFirstChild("Lock")
	
	if LockPart then
		SendCaption("Комната " .. RoomIndex .. ": Ищу ключ...")
		if LockPart.CanCollide then LockPart.CanCollide = false end
		
		local Key = Room:FindFirstChild("KeyObtain", true)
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
		
		if Key and Key:FindFirstChild("Hitbox") then
			SendCaption("Беру ключ...")
			FlyTo(Key.Hitbox.Position)
			pcall(function() fireproximityprompt(Key:FindFirstChild("ModulePrompt", true)) end)
			task.wait(0.5)
		end
		
		SendCaption("Открываю замок...")
		FlyTo(LockPart.Position)
		local UnlockPrompt = DoorModel:FindFirstChild("UnlockPrompt", true) or Room:FindFirstChild("UnlockPrompt", true)
		if UnlockPrompt then
			pcall(function() fireproximityprompt(UnlockPrompt) end)
		end
	else
		local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
		if Switch then
			FlyTo(Switch.Position)
			pcall(function() fireproximityprompt(Switch:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
		elseif DoorModel then
			-- Если это не последняя комната, прокладываем путь с обходом
			if RoomIndex < 4 then
				local TargetPos = NavigateToRoom(RoomIndex + 1)
				if TargetPos then FlyTo(TargetPos) end
			else
				FlyTo(DoorModel.Position)
			end
			
			local UnlockPrompt = DoorModel:FindFirstChild("UnlockPrompt", true) or Room:FindFirstChild("UnlockPrompt", true)
			if UnlockPrompt then
				pcall(function() fireproximityprompt(UnlockPrompt) end)
			end
		end
	end
	return true
end

-- ==========================================
-- ГЛАВНЫЙ ЦИКЛ
-- ==========================================
while task.wait(1) do
	if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("Humanoid") then continue end
	local Hum = LocalPlayer.Character.Humanoid
	
	if Hum.Health > 0 then
		SendCaption("Старт фарма...")
		local Success = true
		
		for RoomIndex = 0, 4 do
			if Hum.Health <= 0 then Success = false break end
			if not ProcessRoom(RoomIndex) then Success = false break end
			task.wait(2.5) 
		end
		
		if Success and Hum.Health > 0 then
			SendCaption("Дошел до 5-й двери! Умираю...")
			task.wait(1)
			Hum.Health = 0 
		else
			SendCaption("Погиб! Рестарт...")
		end
	end
	
	SendCaption("Ожидание возрождения...")
	
	local RespawnTimeout = 60
	while RespawnTimeout > 0 do
		task.wait(1)
		RespawnTimeout -= 1
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") and LocalPlayer.Character.Humanoid.Health > 0 then break end
	end
	task.wait(3) 
end
