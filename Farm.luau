while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Стабильная версия")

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
-- ПРОСТОЙ И НАДЕЖНЫЙ ПОЛЕТ (БЕЗ ОШИБОК)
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
	local Distance = (TargetPos - StartPos).Magnitude
	local Speed = 25 -- Безопасная скорость
	local Duration = Distance / Speed
	local TimeElapsed = 0
	local Finished = false

	local Conn
	Conn = Services.RunService.RenderStepped:Connect(function(Delta)
		if not HRP.Parent or Hum.Health <= 0 then Finished = true return end
		
		TimeElapsed += Delta
		local Alpha = math.clamp(TimeElapsed / Duration, 0, 1)
		
		-- Включаем Noclip на время полета
		for _, P in pairs(Char:GetDescendants()) do
			if P:IsA("BasePart") then P.CanCollide = false end
		end
		
		-- Плавно летим по прямой
		HRP.CFrame = CFrame.new(StartPos:Lerp(TargetPos, Alpha))
		HRP.AssemblyLinearVelocity = Vector3.zero
		
		if Alpha >= 1 then
			Finished = true
			Conn:Disconnect()
		end
	end)

	local Timeout = Duration + 3
	while not Finished and Timeout > 0 do
		task.wait(0.05)
		Timeout -= 0.05
	end

	if Conn.Connected then Conn:Disconnect() end
	Services.Workspace.Gravity = OldGravity
	
	-- Возвращаем коллизию ногам, чтобы не провалиться под пол
	for _, P in pairs(Char:GetDescendants()) do
		if P:IsA("BasePart") and (P.Name == "LeftFoot" or P.Name == "RightFoot" or P.Name == "LeftLeg" or P.Name == "RightLeg") then
			P.CanCollide = true
		end
	end
	task.wait(0.1)
	return true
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

	-- Берем позицию ТОЛЬКО у детали, игнорируя модель
	local DoorPart = DoorModel:FindFirstChild("Door")
	local DoorPos = DoorPart and DoorPart.Position or DoorModel:GetPivot().Position
	
	local LockPart = DoorModel:FindFirstChild("Lock")
	if LockPart and not LockPart:IsA("BasePart") then LockPart = nil end
	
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
		else
			FlyTo(DoorPos)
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
			task.wait(2) 
		end
		
		if Success and Hum.Health > 0 then
			SendCaption("Дошел до 5-й двери! Умираю...")
			task.wait(1)
			Hum.Health = 0 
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
