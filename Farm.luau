while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Поиск дверей по позиции (До 5-й двери)")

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
	local BaseSpeed = 30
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
		if Direction.Magnitude < 3 then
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
		elseif StuckTime > 0.2 then
			Speed = 15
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
-- ПОИСК ДВЕРИ (БЕЗ ЖЕСТКОГО ИНДЕКСА)
-- ==========================================
local function FindNextDoor()
	local NearestDoor = nil
	local ShortestDist = math.huge
	local HRP = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if not HRP then return nil, nil end

	-- Ищем все двери во всех комнатах
	for _, room in pairs(CurrentRooms:GetChildren()) do
		local door = room:FindFirstChild("Door")
		if door and door:IsA("Model") then
			-- Проверяем, не открыта ли дверь (если замок есть, значит закрыта)
			local isLocked = door:FindFirstChild("Lock") ~= nil
			local hasSwitch = room:FindFirstChild("Lever", true) or room:FindFirstChild("Button", true)
			
			-- Если у двери есть замок или переключатель, она ещё не пройдена
			if isLocked or hasSwitch then
				local dist = (HRP.Position - door.Position).Magnitude
				if dist < ShortestDist then
					ShortestDist = dist
					NearestDoor = door
				end
			end
		end
	end
	return NearestDoor, ShortestDist
end

-- ==========================================
-- ОТКРЫТИЕ БЛИЖАЙШЕЙ ДВЕРИ
-- ==========================================
local function OpenNearestDoor()
	local Door, Dist = FindNextDoor()
	if not Door then
		return false
	end

	local Room = Door.Parent
	SendCaption("Найдена дверь в комнате " .. Room.Name .. " (дист: " .. math.floor(Dist) .. ")")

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
			SendCaption("Беру ключ...")
			if not FlyTo(Key.Hitbox.Position) then return false end
			pcall(function() fireproximityprompt(Key:FindFirstChild("ModulePrompt", true)) end)
			task.wait(0.5)
		end
		
		SendCaption("Открываю дверь...")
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
	return true
end

-- ==========================================
-- ГЛАВНЫЙ ЦИКЛ (ДО 5 ДВЕРЕЙ)
-- ==========================================
while task.wait(1) do
	if not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("Humanoid") then
		continue
	end
	local Hum = LocalPlayer.Character.Humanoid
	
	if Hum.Health > 0 then
		SendCaption("Старт фарма...")
		
		-- Проходим 5 дверей (Ресепшн + 4 двери)
		for i = 1, 5 do
			if Hum.Health <= 0 then break end
			
			SendCaption("Ищу дверь " .. i .. "/5...")
			
			-- Пытаемся открыть ближайшую дверь
			local Success = OpenNearestDoor()
			
			if not Success then
				SendCaption("Не могу найти дверь! Жду...")
				task.wait(3)
			else
				SendCaption("Дверь " .. i .. " открыта!")
				-- Ждем, чтобы дверь открылась и прогрузилась следующая комната
				task.wait(2.5)
			end
		end
		
		if Hum.Health > 0 then
			SendCaption("Прошел 5 дверей! Умираю...")
			task.wait(2)
			Hum.Health = 0
		end
	end
	
	SendCaption("Ожидание респавна...")
	pcall(function() RemotesFolder.Lobby:FireServer() end)
	
	local RespawnTimeout = 60
	while RespawnTimeout > 0 do
		task.wait(1)
		RespawnTimeout -= 1
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid") and LocalPlayer.Character.Humanoid.Health > 0 then
			break
		end
	end
	task.wait(5)
end
