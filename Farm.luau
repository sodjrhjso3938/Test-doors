while not game:IsLoaded() do
	task.wait(1)
end

print("Doors Farm - A* Fly to Door 5")

local Services = setmetatable({}, {
	__index = function(self, Key) return game:GetService(Key) end
})

local QueueTeleport = queue_on_teleport or queueonteleport
local TeleportCode = [==[
	loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()
]==]

local LP = Services.Players.LocalPlayer
local RF = Services.ReplicatedStorage:FindFirstChild("RemotesFolder")
local CR = Services.Workspace:FindFirstChild("CurrentRooms")
local GD = Services.ReplicatedStorage:FindFirstChild("GameData")
local LatestRoom = GD and GD:FindFirstChild("LatestRoom")

local TARGET_DOOR   = 5
local FLY_SPEED     = 100
local GRID_STEP     = 4      -- шаг сетки A* (меньше = точнее, но медленнее)
local MAX_GRID_DIST = 60     -- макс. дистанция поиска
local SHOW_PATH     = true
local VIZ_LIFETIME  = 15

local function Caption(t)
	if firesignal then firesignal(RF.Caption.OnClientEvent, "[Farm] "..t)
	else RF.CaptionClient:Fire("[Farm] "..t) end
end

-- ============================================================
-- ВИЗУАЛИЗАЦИЯ (Beam + Attachment + шар)
-- ============================================================
local Viz = Instance.new("Folder")
Viz.Name = "PathViz"
Viz.Parent = Services.Workspace

local function VizPoint(pos, color)
	if not SHOW_PATH then return end
	local p = Instance.new("Part")
	p.Size = Vector3.new(1.2,1.2,1.2)
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.fromRGB(0,255,150)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CFrame = CFrame.new(pos)
	p.Parent = Viz
	Services.Debris:AddItem(p, VIZ_LIFETIME)
end

local function VizBeam(from, to, color)
	if not SHOW_PATH then return end
	local a0 = Instance.new("Attachment")
	a0.WorldPosition = from
	a0.Parent = Viz

	local a1 = Instance.new("Attachment")
	a1.WorldPosition = to
	a1.Parent = Viz

	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Color = ColorSequence.new(color or Color3.fromRGB(0,200,255))
	beam.Width0 = 0.25
	beam.Width1 = 0.25
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(0.2)
	beam.LightEmission = 1
	beam.Parent = Viz

	Services.Debris:AddItem(a0, VIZ_LIFETIME)
	Services.Debris:AddItem(a1, VIZ_LIFETIME)
	Services.Debris:AddItem(beam, VIZ_LIFETIME)
end

local function VizBox(obj, color)
	if not SHOW_PATH or not obj then return end
	local b = Instance.new("BoxHandleAdornment")
	b.Size = obj:GetExtentsSize()
	b.Adornee = obj
	b.AlwaysOnTop = true
	b.ZIndex = 5
	b.Transparency = 0.35
	b.Color3 = color or Color3.fromRGB(255,220,0)
	b.Parent = obj
	Services.Debris:AddItem(b, VIZ_LIFETIME)
end

-- ============================================================
-- ПОЛЁТ (телепорт через RenderStepped)
-- ============================================================
local function FlyTo(target)
	local char = LP.Character
	if not char then return false end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return false end

	local start = hrp.Position
	local dist = (target - start).Magnitude
	if dist < 2 then return true end

	VizPoint(target, Color3.fromRGB(255,80,80))
	VizBeam(start, target, Color3.fromRGB(255,150,150))

	local dur = math.clamp(dist / FLY_SPEED, 0.15, 2.5)
	local t0 = tick()
	local done = false

	local conn
	conn = Services.RunService.RenderStepped:Connect(function()
		local t = math.clamp((tick() - t0) / dur, 0, 1)
		local a = t < 0.5 and 2*t*t or 1 - (-2*t+2)^2/2
		if hrp.Parent then
			hrp.CFrame = CFrame.new(start:Lerp(target, a))
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		if t >= 1 then
			done = true
			conn:Disconnect()
		end
	end)

	local timeout = dur + 2
	while not done and timeout > 0 do
		task.wait(0.03)
		timeout -= 0.03
	end
	if conn.Connected then conn:Disconnect() end
	return true
end

-- ============================================================
-- A* ПО СЕТКЕ (реальный поиск кратчайшего пути)
-- ============================================================
local function makeGridKey(gx, gy, gz) return gx..":"..gy..":"..gz end

-- Проверка проходимости клетки рейкастами по 3 осям
local function isFree(pos, rayParams)
	-- Проверяем, что в точке нет препятствия (сфера радиусом 2)
	local checks = {
		Vector3.new(0,0,0),
		Vector3.new(2,0,0), Vector3.new(-2,0,0),
		Vector3.new(0,2,0), Vector3.new(0,-2,0),
		Vector3.new(0,0,2), Vector3.new(0,0,-2),
	}
	for _, off in ipairs(checks) do
		local r = Services.Workspace:Spherecast(pos, 1.5, off, rayParams)
		if r then return false end
	end
	return true
end

local function AStar(startPos, goalPos, rayParams)
	local sx, sy, sz = startPos.X, startPos.Y, startPos.Z
	local gx, gy, gz = goalPos.X, goalPos.Y, goalPos.Z

	local function snap(v) return math.floor(v / GRID_STEP) * GRID_STEP end
	sx, sy, sz = snap(sx), snap(sy), snap(sz)
	gx, gy, gz = snap(gx), snap(gy), snap(gz)

	local startKey = makeGridKey(sx, sy, sz)
	local goalKey  = makeGridKey(gx, gy, gz)

	local function h(x,y,z) return (Vector3.new(x,y,z) - Vector3.new(gx,gy,gz)).Magnitude end

	local open = {}
	local openSet = {}
	local came = {}
	local gScore = {}
	local fScore = {}

	table.insert(open, {x=sx,y=sy,z=sz, key=startKey})
	openSet[startKey] = true
	gScore[startKey] = 0
	fScore[startKey] = h(sx,sy,sz)

	-- 26 направлений (соседи по 3D-сетке)
	local dirs = {}
	for dx=-1,1 do for dy=-1,1 do for dz=-1,1 do
		if dx~=0 or dy~=0 or dz~=0 then
			table.insert(dirs, {dx*GRID_STEP, dy*GRID_STEP, dz*GRID_STEP})
		end
	end end end

	local maxIter = 2000
	local iter = 0

	while #open > 0 and iter < maxIter do
		iter += 1

		-- Берём узел с наименьшим fScore
		local bestIdx, bestF = 1, math.huge
		for i, node in ipairs(open) do
			local f = fScore[node.key] or math.huge
			if f < bestF then bestF = f; bestIdx = i end
		end
		local current = table.remove(open, bestIdx)
		openSet[current.key] = nil

		if current.key == goalKey then
			-- Восстанавливаем путь
			local path = {}
			local k = current.key
			while k do
				local x,y,z = k:match("([^:]+):([^:]+):([^:]+)")
				table.insert(path, 1, Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
				k = came[k]
			end
			return path
		end

		for _, d in ipairs(dirs) do
			local nx, ny, nz = current.x + d[1], current.y + d[2], current.z + d[3]
			local nkey = makeGridKey(nx,ny,nz)
			local npos = Vector3.new(nx,ny,nz)

			-- Ограничение по дистанции
			if (npos - startPos).Magnitude > MAX_GRID_DIST then continue end

			-- Проверка проходимости (только если клетка ещё не в пути)
			if not gScore[nkey] then
				if not isFree(npos, rayParams) then continue end
			end

			local stepCost = d[1]^2 + d[2]^2 + d[3]^2
			local tentative = (gScore[current.key] or math.huge) + math.sqrt(stepCost)

			if tentative < (gScore[nkey] or math.huge) then
				came[nkey] = current.key
				gScore[nkey] = tentative
				fScore[nkey] = tentative + h(nx,ny,nz)

				if not openSet[nkey] then
					table.insert(open, {x=nx,y=ny,z=nz, key=nkey})
					openSet[nkey] = true
				end
			end
		end
	end

	-- Если путь не найден — возвращаем прямую с обходом
	return {startPos, goalPos}
end

-- ============================================================
-- ПОЛЁТ ПО A*-ПУТИ
-- ============================================================
local function FlyPathTo(target)
	local char = LP.Character
	if not char then return false end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = {char, Viz}

	local path = AStar(hrp.Position, target, rayParams)

	-- Визуализируем весь путь
	for i = 1, #path - 1 do
		VizPoint(path[i], Color3.fromRGB(0,255,200))
		VizBeam(path[i], path[i+1], Color3.fromRGB(0,200,255))
	end

	-- Летим по точкам
	for i = 2, #path do
		if not FlyTo(path[i]) then return false end
	end
	return true
end

-- ============================================================
-- ОТКРЫТИЕ ДВЕРИ (с ключом и A*)
-- ============================================================
local function OpenRoom(RoomIndex)
	local room = CR:FindFirstChild(tostring(RoomIndex))
	if not room then
		Caption("Room "..RoomIndex.." not found, waiting...")
		local t = 15
		while not CR:FindFirstChild(tostring(RoomIndex)) and t > 0 do
			task.wait(0.5); t -= 0.5
		end
		room = CR:FindFirstChild(tostring(RoomIndex))
		if not room then return false end
	end

	local door = room:FindFirstChild("Door")
	if not door then return false end

	-- ---- Замок + ключ ----
	if door:FindFirstChild("Lock") then
		VizBox(door.Lock, Color3.fromRGB(255,50,50))

		local key = room:FindFirstChild("KeyObtain", true)
		if key and key:FindFirstChild("Hitbox") then
			Caption("Room "..RoomIndex..": flying to KEY...")
			VizBox(key, Color3.fromRGB(255,220,0))
			FlyPathTo(key.Hitbox.Position)

			local prompt = key:FindFirstChild("ModulePrompt", true)
			if prompt then
				fireproximityprompt(prompt)
				task.wait(0.3)
			end
		end

		Caption("Room "..RoomIndex..": flying to LOCK...")
		if door.Lock.CanCollide then door.Lock.CanCollide = false end
		FlyPathTo(door.Lock.Position)

		local unlock = door:FindFirstChild("UnlockPrompt", true)
		if unlock then
			fireproximityprompt(unlock)
			task.wait(0.3)
		end
	else
		-- ---- Простая дверь (рычаг/кнопка) ----
		local sw = room:FindFirstChild("Lever", true) or room:FindFirstChild("Button", true)
		if sw then
			VizBox(sw, Color3.fromRGB(0,255,200))
			Caption("Room "..RoomIndex..": flying to SWITCH...")
			FlyPathTo(sw.Position)
			local p = sw:FindFirstChildWhichIsA("ProximityPrompt", true)
			if p then fireproximityprompt(p) end
		else
			VizBox(door, Color3.fromRGB(0,255,200))
			Caption("Room "..RoomIndex..": flying to DOOR...")
			FlyPathTo(door.Position)
		end
	end
	return true
end

-- ============================================================
-- ЛОББИ / ПЕРЕХОДЫ
-- ============================================================
if game.PlaceId == 6516141723 then
	Caption("Joining a run...")
	QueueTeleport(TeleportCode)
	RF.CreateElevator:FireServer({Mods={},Settings={},Destination="Hotel",FriendsOnly=false,MaxPlayers="1"})
	return
end

if GD and GD.Floor.Value ~= "Hotel" then
	QueueTeleport([==[
		local RF=game:GetService("ReplicatedStorage").RemotesFolder
		local Q=queue_on_teleport or queueonteleport
		Q([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		RF.CreateElevator:FireServer({Mods={},Settings={},Destination="Hotel",FriendsOnly=false,MaxPlayers="1"})
	]==])
	RF.Lobby:FireServer()
	return
end

if game.PlaceId ~= 6839171747 then
	QueueTeleport([==[
		local RF=game:GetService("ReplicatedStorage").RemotesFolder
		local Q=queue_on_teleport or queueonteleport
		Q([=[loadstring(game:HttpGet("https://raw.githubusercontent.com/sodjrhjso3938/Test-doors/refs/heads/main/Farm.luau"))()]=])
		RF.CreateElevator:FireServer({Mods={},Settings={},Destination="Hotel",FriendsOnly=false,MaxPlayers="1"})
	]==])
	Services.TeleportService:Teleport(6516141723)
	return
end

if #CR:GetChildren() > 1 or LP.Character then
	Caption("Run started, rejoining...")
	QueueTeleport(TeleportCode)
	RF.PlayAgain:FireServer()
	return
end

while #CR:GetChildren() < 1 or not LP.Character do task.wait(1) end

local MainUI = LP.PlayerGui:WaitForChild("MainUI", 9e9)
if MainUI:FindFirstChild("ItemShop") then
	MainUI.ItemShop.Visible = false
	RF.PreRunShop:FireServer({}, true)
end

task.wait(1)
fireproximityprompt(Services.Workspace:FindFirstChild("SkipPrompt", true))
Services.Workspace:FindFirstChild("Luggage_Cart_Crouch", true):Destroy()

for _, o in pairs(CR["0"].Assets:GetChildren()) do
	if o.Name == "Potted_Plant" then o.Collision.CanCollide = false end
end

-- ============================================================
-- ГЛАВНЫЙ ЦИКЛ
-- ============================================================
Caption("Starting flight to door "..TARGET_DOOR.."...")
local targetRoom = TARGET_DOOR - 1

for i = 0, targetRoom do
	local t = 30
	while LatestRoom and LatestRoom.Value < i and t > 0 do
		task.wait(0.3); t -= 0.3
	end
	Caption("Door "..(i+1).."/"..TARGET_DOOR.." - opening...")
	OpenRoom(i)
	task.wait(0.6)
end

Caption("Reached door "..TARGET_DOOR.."! Dying...")
task.wait(2)

if replicatesignal then
	replicatesignal(LP.Kill)
else
	Caption("Waiting ~20s (drowning)...")
	RF.Underwater:FireServer(true)
end

LP:GetAttributeChangedSignal("Alive"):Wait()
Caption("Died at door "..TARGET_DOOR.."! Rejoining...")
RF.PlayAgain:FireServer()
QueueTeleport(TeleportCode) ф
