while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Плавный полет с облетом (До 5-й двери)")

local Services = setmetatable({}, {
	__index = function(self, Key) return game:GetService(Key) end
})

local LocalPlayer = Services.Players.LocalPlayer
local RemotesFolder = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CurrentRooms = Services.Workspace:FindFirstChild("CurrentRooms")

local function SendCaption(Text)
	if firesignal and RemotesFolder:FindFirstChild("Caption") then
		firesignal(RemotesFolder.Caption.OnClientEvent, "[Farm] " .. Text)
	elseif RemotesFolder:FindFirstChild("CaptionClient") then
		RemotesFolder.CaptionClient:Fire("[Farm] " .. Text)
	end
	print("[Farm]: " .. Text)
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
pcall(function()
	fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true))
end)
pcall(function()
	Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy()
end)

-- ==========================================
-- ПЛАВНЫЙ ПОЛЕТ С ОБЛЕТОМ ПРЕПЯТСТВИЙ
-- ==========================================
local function FlyTo(TargetPos)
	local Char = LocalPlayer.Character
	if not Char then return end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	local Hum = Char:FindFirstChild("Humanoid")
	if not HRP or not Hum then return end

	-- Отключаем гравитацию, чтобы не падать
	local OldGravity = Services.Workspace.Gravity
	Services.Workspace.Gravity = 0

	local StartPos = HRP.Position
	local CurrentPos = StartPos
	local BaseSpeed = 25 -- Обычная скорость полета
	local Distance = (TargetPos - StartPos).Magnitude
	
	local Finished = false
	local StuckTime = 0
	local RayParams = RaycastParams.new()
	RayParams.FilterType = Enum.RaycastFilterType.Exclude
	RayParams.FilterDescendantsInstances = {Char, Services.Workspace:FindFirstChild("Drops")}
	
	local Conn
	Conn = Services.RunService.RenderStepped:Connect(function(Delta)
		if not HRP.Parent then Conn:Disconnect() return end

		-- 1. Проверяем, не застряли ли мы (не двигаемся)
		if (HRP.Position - CurrentPos).Magnitude < 0.5 and not Finished then
			StuckTime += Delta
			-- Если застряли дольше 0.3 секунды, включаем Noclip (проходим сквозь стену)
			if StuckTime > 0.3 then
				for _, P in pairs(Char:GetDescendants()) do
					if P:IsA("BasePart") then P.CanCollide = false end
				end
			end
		else
			StuckTime = 0
			CurrentPos = HRP.Position
		end

		-- 2. Считаем направление к цели
		local Direction = (TargetPos - HRP.Position)
		local DistToGoal = Direction.Magnitude
		if DistToGoal < 3 then
			Finished = true
			Conn:Disconnect()
			return
		end
		Direction = Direction.Unit

		-- 3. Проверяем, есть ли стена впереди (Raycast)
		local Ray = Services.Workspace:Raycast(HRP.Position, Direction * 5, RayParams)
		local Speed = BaseSpeed

		if Ray then
			-- Если впереди стена, сильно замедляемся
			Speed = 5 
			-- И пытаемся облететь её (сдвигаем направление вбок)
			local Right = Direction:Cross(Vector3.yAxis).Unit
			Direction = (Direction + Right * 0.8).Unit -- Плавный обход
		elseif StuckTime > 0.3 then
			-- Если мы застряли и включили Noclip, летим медленно напрямую
			Speed = 10
		end

		-- 4. Двигаем персонажа плавно (без телепортов)
		local MoveStep = Direction * (Speed * Delta)
		HRP.CFrame = HRP.CFrame + MoveStep
		HRP.AssemblyLinearVelocity = Vector3.zero
	end)

	-- Ждём окончания
	while not Finished and Conn.Connected do
		task.wait(0.05)
		-- Защита от вечного полета (если он вообще никуда не летит)
		if not HRP.Parent then break end
	end

	if Conn.Connected then Conn:Disconnect() end

	-- Возвращаем гравитацию и коллизию
	Services.Workspace.Gravity = OldGravity
	for _, P in pairs(Char:GetDescendants()) do
		if P:IsA("BasePart") and (P.Name == "LeftFoot" or P.Name == "RightFoot" or P.Name == "LeftLeg" or P.Name == "RightLeg") then
			P.CanCollide = true
		end
	end
	task.wait(0.2)
end

pcall(function()
	for _, Object in pairs(CurrentRooms["0"].Assets:GetChildren()) do
		if Object.Name == "Potted_Plant" then
			Object.Collision.CanCollide = false
		end
	end
end)

local TARGET_ROOM = 4 
SendCaption("Начинаю путь до 5-й двери...")

for RoomIndex = 0, TARGET_ROOM do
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
		
		if Door:FindFirstChild("Lock") then
			Door.Lock.CanCollide = false
			
			local Key = Room:FindFirstChild("KeyObtain", true)
			
			-- Если ключ в ящике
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
			
			-- Летим к ключу
			if Key and Key:FindFirstChild("Hitbox") then
				FlyTo(Key.Hitbox.Position)
				pcall(function() fireproximityprompt(Key:FindFirstChild("ModulePrompt", true)) end)
				task.wait(0.5)
			end
			
			-- Летим к замку
			Door.Lock.CanCollide = false
			FlyTo(Door.Lock.Position)
			pcall(function() fireproximityprompt(Door:FindFirstChild("UnlockPrompt", true)) end)
		else
			local Switch = Room:FindFirstChild("Lever", true) or Room:FindFirstChild("Button", true)
			if Switch then
				FlyTo(Switch.Position)
				pcall(function() fireproximityprompt(Switch:FindFirstChildWhichIsA("ProximityPrompt", true)) end)
			else
				FlyTo(Door.Position)
			end
		end
	end
	
	task.wait(0.5)
end

SendCaption("Долетел до 5-й двери! Умираю...")
task.wait(2)

local Hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
if Hum then Hum.Health = 0 end

task.wait(3)
pcall(function() RemotesFolder.Lobby:FireServer() end)
