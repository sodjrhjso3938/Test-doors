while not game:IsLoaded() do task.wait(1) end
print("Abysall Hub Farm - Умный облет (A* Pathfinding, Speed 20)")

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
-- АЛГОРИТМ ПОИСКА ПУТИ (A*)
-- ==========================================
local function FindPath(StartPos, EndPos)
	local Path = {}
	local GridStep = 4 -- Шаг сетки (4 стада)
	local MaxNodes = 1500 -- Ограничение памяти

	local function ToGrid(V) return Vector3.new(math.round(V.X/GridStep)*GridStep, math.round(V.Y/GridStep)*GridStep, math.round(V.Z/GridStep)*GridStep) end
	local startNode = ToGrid(StartPos)
	local endNode = ToGrid(EndPos)

	local RayParams = RaycastParams.new()
	RayParams.FilterType = Enum.RaycastFilterType.Exclude
	RayParams.FilterDescendantsInstances = {LocalPlayer.Character}

	local function IsWalkable(Pos)
		-- Проверяем, есть ли стены в этой точке
		local CheckPart = Services.Workspace:FindPartOnRay(Ray.new(Pos + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0)), LocalPlayer.Character)
		if not CheckPart then return false end
		local Hit = Services.Workspace:Spherecast(Pos, 2, Vector3.new(0, 0, 0), RayParams)
		return Hit == nil
	end

	local OpenSet = { startNode }
	local CameFrom = {}
	local GScore = { [startNode] = 0 }
	local FScore = { [startNode] = (StartPos - EndPos).Magnitude }
	
	local Neighbors = {
		Vector3.new(GridStep, 0, 0), Vector3.new(-GridStep, 0, 0),
		Vector3.new(0, 0, GridStep), Vector3.new(0, 0, -GridStep),
		Vector3.new(GridStep, 0, GridStep), Vector3.new(-GridStep, 0, -GridStep),
		Vector3.new(GridStep, 0, -GridStep), Vector3.new(-GridStep, 0, GridStep)
	}

	local Iterations = 0
	while #OpenSet > 0 and Iterations < MaxNodes do
		Iterations += 1
		
		-- Ищем узел с наименьшим FScore
		local Current = OpenSet[1]
		local LowestF = FScore[Current] or math.huge
		local CurrentIndex = 1
		
		for i, Node in ipairs(OpenSet) do
			if (FScore[Node] or math.huge) < LowestF then
				LowestF = FScore[Node]
				Current = Node
				CurrentIndex = i
			end
		end
		
		if (Current - endNode).Magnitude < GridStep * 1.5 then
			-- Путь найден!
			local PathNode = Current
			table.insert(Path, 1, EndPos)
			while CameFrom[PathNode] do
				table.insert(Path, 1, PathNode)
				PathNode = CameFrom[PathNode]
			end
			return Path
		end
		
		table.remove(OpenSet, CurrentIndex)
		
		for _, Offset in ipairs(Neighbors) do
			local Neighbor = Current + Offset
			local TentativeG = (GScore[Current] or 0) + Offset.Magnitude
			
			if TentativeG < (GScore[Neighbor] or math.huge) then
				if IsWalkable(Neighbor) then
					CameFrom[Neighbor] = Current
					GScore[Neighbor] = TentativeG
					FScore[Neighbor] = TentativeG + (Neighbor - endNode).Magnitude
					
					if not table.find(OpenSet, Neighbor) then
						table.insert(OpenSet, Neighbor)
					end
				end
			end
		end
	end
	
	-- Если путь не найден, летим напрямую
	return { EndPos }
end

-- ==========================================
-- ПОЛЕТ ПО НАЙДЕННОМУ ПУТИ
-- ==========================================
local function FlyTo(TargetPos)
	local Char = LocalPlayer.Character
	if not Char then return false end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	local Hum = Char:FindFirstChild("Humanoid")
	if not HRP or not Hum or Hum.Health <= 0 then return false end

	local Path = FindPath(HRP.Position, TargetPos)
	local OldGravity = Services.Workspace.Gravity
	Services.Workspace.Gravity = 0
	
	-- Отключаем коллизию на время полета, чтобы A* не спотыкался о мелкий мусор (но он летит по воздуху, а не сквозь стены)
	for _, P in pairs(Char:GetDescendants()) do
		if P:IsA("BasePart") then P.CanCollide = false end
	end

	for i = 1, #Path do
		local TargetNode = Path[i]
		local Speed = 20 -- ТВОЯ СКОРОСТЬ
		local Finished = false
		
		local Conn
		Conn = Services.RunService.RenderStepped:Connect(function(Delta)
			if not HRP.Parent or Hum.Health <= 0 then Finished = true return end
			
			local Direction = (TargetNode - HRP.Position)
			if Direction.Magnitude < 2 then
				Finished = true
				Conn:Disconnect()
				return
			end
			
			HRP.CFrame = CFrame.new(HRP.Position + Direction.Unit * Speed * Delta)
			HRP.AssemblyLinearVelocity = Vector3.zero
		end)
		
		local Timeout = 10
		while not Finished and Conn.Connected and Timeout > 0 do
			task.wait(0.05)
			Timeout -= 0.05
		end
		
		if Conn.Connected then Conn:Disconnect() end
	end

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

	local DoorPart = DoorModel:FindFirstChild("Door")
	local DoorPos = DoorPart and DoorPart.Position or DoorModel:GetPivot().Position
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
