-- Ожидание загрузки
while not game:IsLoaded() do task.wait(1) end
print("=== FARM DOOR 5 STARTED ===")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local LP = Players.LocalPlayer
local CR = Workspace:WaitForChild("CurrentRooms")
local RF = ReplicatedStorage:WaitForChild("RemotesFolder")

-- Безопасное нажатие кнопок
local function pressPrompt(prompt)
    if not prompt then return end
    if fireproximityprompt then
        fireproximityprompt(prompt)
    else
        -- Запасной вариант для мобилок
        prompt:InputHoldBegin()
        task.wait(prompt.HoldDuration + 0.1)
        prompt:InputHoldEnd()
    end
end

-- Прямой полёт (телепорт) к точке
local function FlyTo(targetPos)
    local char = LP.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChild("Humanoid")
    if not hrp or not hum then return end

    local startPos = hrp.Position
    local dist = (targetPos - startPos).Magnitude
    if dist < 3 then return end

    local speed = 100 -- Скорость полёта
    local duration = dist / speed
    local t0 = tick()

    local conn
    conn = RunService.RenderStepped:Connect(function()
        local t = math.clamp((tick() - t0) / duration, 0, 1)
        if hrp.Parent then
            hrp.CFrame = CFrame.new(startPos:Lerp(targetPos, t))
            hrp.AssemblyLinearVelocity = Vector3.zero
        end
        if t >= 1 then
            conn:Disconnect()
        end
    end)
    task.wait(duration + 0.1)
    if conn.Connected then conn:Disconnect() end
end

-- Умное открытие двери
local function ProcessRoom(idx)
    local room = CR:FindFirstChild(tostring(idx))
    if not room then return false end
    local door = room:FindFirstChild("Door")
    if not door then return false end

    print("Прохожу дверь: " .. (idx + 1))

    -- Если дверь заперта (есть замок)
    if door:FindFirstChild("Lock") then
        
        -- 1. Ищем ключ
        local key = room:FindFirstChild("KeyObtain", true)
        
        -- Если ключа нет на виду, проверяем ящики (для 5-й двери)
        if not key then
            for _, obj in pairs(room:GetDescendants()) do
                if obj.Name == "Drawer" or obj.Name == "Drawer_Base" then
                    print("Ищу ключ в ящике...")
                    FlyTo(obj.Position)
                    local prompt = obj:FindFirstChildWhichIsA("ProximityPrompt", true)
                    if prompt then
                        pressPrompt(prompt)
                        task.wait(0.5)
                    end
                end
            end
            key = room:FindFirstChild("KeyObtain", true) -- Проверяем еще раз
        end

        -- 2. Летим к ключу и берем
        if key and key:FindFirstChild("Hitbox") then
            print("Лечу к ключу")
            FlyTo(key.Hitbox.Position)
            pressPrompt(key:FindFirstChild("ModulePrompt", true))
            task.wait(0.5)
        end

        -- 3. Летим к замку и открываем
        print("Лечу к замку")
        door.Lock.CanCollide = false
        FlyTo(door.Lock.Position)
        pressPrompt(door:FindFirstChild("UnlockPrompt", true))
        task.wait(0.5)

    else
        -- Дверь без замка (рычаг/кнопка)
        local switch = room:FindFirstChild("Lever", true) or room:FindFirstChild("Button", true)
        if switch then
            print("Лечу к рычагу")
            FlyTo(switch.Position)
            pressPrompt(switch:FindFirstChildWhichIsA("ProximityPrompt", true))
        else
            FlyTo(door.Position)
        end
    end
    return true
end

-- ГЛАВНЫЙ ЦИКЛ (Летим до 5 двери)
local TARGET_DOOR = 5

for i = 0, TARGET_DOOR - 1 do
    -- Ждём, пока сгенерируется комната
    local timeout = 20
    while not CR:FindFirstChild(tostring(i)) and timeout > 0 do
        task.wait(0.5)
        timeout -= 0.5
    end

    if CR:FindFirstChild(tostring(i)) then
        ProcessRoom(i)
        task.wait(0.5) -- Небольшая пауза перед следующей
    else
        print("Не дождался комнаты " .. i)
    end
end

print("Долетел до 5 двери! Умираю...")
task.wait(1)

-- Умираем без ошибок
if LP.Character then
    local hum = LP.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.Health = 0
    end
end
