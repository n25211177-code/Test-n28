--[[
    Ryzen HvH Script v1.0 – Deagle Arena
    Оптимизация: task.*, Raycast, минимальные задержки.
    Совместимость: современные эксплоиты (Synapse X, ScriptWare, Krnl).
]]

-- === ЗАГРУЗКА БИБЛИОТЕКИ GUI (Rayfield – лёгкая, стабильная) ===
local Rayfield = loadstring(game:HttpGet("https://raw.githubusercontent.com/shlexware/Rayfield/main/source.lua"))()

-- === КОНФИГУРАЦИЯ ПО УМОЛЧАНИЮ ===
local Settings = {
    Aim = {
        Enabled = true,
        Bone = "Head",          -- Head / UpperTorso / HumanoidRootPart
        FOV = 120,              -- градусы
        WallCheck = true,
        Smoothing = 0.3
    },
    AntiAim = {
        Enabled = true,
        Mode = "Jitter"         -- Jitter / Spinbot / Desync
    },
    ESP = {
        Enabled = true,
        Box = true,
        Tracers = true,
        Name = true,
        Health = true
    },
    Gun = {
        NoRecoil = true,
        NoSpread = true,
        RapidFire = false
    }
}

-- === ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ===
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- Функция получения врагов (с Team Check)
local function GetValidEnemies()
    local enemies = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("Humanoid") then
            local team = player.Team
            if team and LocalPlayer.Team and team == LocalPlayer.Team then
                continue -- союзник
            end
            table.insert(enemies, player)
        end
    end
    return enemies
end

-- Raycast для проверки стены
local function IsVisible(origin, targetPos)
    if not Settings.Aim.WallCheck then return true end
    local ray = Ray.new(origin, (targetPos - origin).Unit * 1000)
    local hit = workspace:FindPartOnRayWithIgnoreList(ray, {LocalPlayer.Character, Camera})
    return hit == nil
end

-- Получение позиции кости
local function GetBonePos(character, bone)
    if bone == "Head" then
        local head = character:FindFirstChild("Head")
        return head and head.Position or nil
    elseif bone == "UpperTorso" then
        local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
        return torso and torso.Position or nil
    elseif bone == "HumanoidRootPart" then
        local root = character:FindFirstChild("HumanoidRootPart")
        return root and root.Position or nil
    end
    return nil
end

-- === 1. SILENT AIM (Heartbeat – каждый кадр) ===
RunService.Heartbeat:Connect(function()
    if not Settings.Aim.Enabled then return end

    local weapon = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
    if not weapon then return end

    local enemies = GetValidEnemies()
    local bestTarget, bestAngle = nil, math.huge

    for _, enemy in ipairs(enemies) do
        local char = enemy.Character
        if not char then continue end
        local bonePos = GetBonePos(char, Settings.Aim.Bone)
        if not bonePos then continue end

        -- Проверка видимости
        local origin = Camera.CFrame.Position
        if not IsVisible(origin, bonePos) then continue end

        -- Угол до цели (FOV)
        local targetVec = (bonePos - origin).Unit
        local lookVec = Camera.CFrame.LookVector
        local angle = math.deg(math.acos(lookVec:Dot(targetVec)))

        if angle <= Settings.Aim.FOV and angle < bestAngle then
            bestAngle = angle
            bestTarget = bonePos
        end
    end

    if bestTarget then
        -- Перенаправление пули через угол прицела (CFrame)
        local targetCF = CFrame.new(Camera.CFrame.Position, bestTarget)
        local smoothed = Camera.CFrame:Lerp(targetCF, Settings.Aim.Smoothing)
        Camera.CFrame = smoothed
    end
end)

-- === 2. ANTI-AIM (RenderStepped – плавно) ===
RunService.RenderStepped:Connect(function()
    if not Settings.AntiAim.Enabled then return end
    local char = LocalPlayer.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local tick = os.clock()
    if Settings.AntiAim.Mode == "Jitter" then
        -- Покачивание по Y каждые 0.1с
        local jitter = math.sin(tick * 20) * 45
        root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(jitter), 0)
    elseif Settings.AntiAim.Mode == "Spinbot" then
        root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(tick * 500), 0)
    elseif Settings.AntiAim.Mode == "Desync" then
        -- Десинхрон: поворот корпуса отдельно от головы
        local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
        if torso then
            torso.CFrame = torso.CFrame * CFrame.Angles(0, math.rad(tick * 100), 0)
        end
    end
end)

-- === 3. ESP (RenderStepped) ===
local espObjects = {}

local function CreateESP()
    -- очистка старых объектов
    for _, obj in pairs(espObjects) do
        if obj and obj.Parent then obj:Destroy() end
    end
    espObjects = {}

    if not Settings.ESP.Enabled then return end

    for _, enemy in ipairs(GetValidEnemies()) do
        local char = enemy.Character
        if not char then continue end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if not root or not hum then continue end

        local screenPos, onScreen = Camera:WorldToScreenPoint(root.Position)
        if not onScreen then continue end

        -- Box ESP
        if Settings.ESP.Box then
            local box = Instance.new("BoxHandleAdornment")
            box.Size = Vector3.new(4, 6, 1)
            box.Adornee = root
            box.Color3 = Color3.fromRGB(255, 0, 0)
            box.Transparency = 0.4
            box.ZIndex = 10
            box.Parent = char
            table.insert(espObjects, box)
        end

        -- Tracers
        if Settings.ESP.Tracers then
            local tracer = Instance.new("LineHandleAdornment")
            tracer.Width = 2
            tracer.Color3 = Color3.fromRGB(0, 255, 255)
            tracer.Transparency = 0.5
            tracer.Parent = char
            table.insert(espObjects, tracer)
            -- Обновление позиций (будет через RunService)
        end

        -- Name + Health (с использованием BillboardGui)
        if Settings.ESP.Name or Settings.ESP.Health then
            local bill = Instance.new("BillboardGui")
            bill.Size = UDim2.new(0, 200, 0, 50)
            bill.Adornee = root
            bill.StudsOffset = Vector3.new(0, 3, 0)
            bill.Parent = char

            local text = Instance.new("TextLabel", bill)
            text.Size = UDim2.new(1, 0, 1, 0)
            text.BackgroundTransparency = 1
            text.TextColor3 = Color3.fromRGB(255, 255, 255)
            text.TextStrokeTransparency = 0.5
            text.TextScaled = true

            local healthText = ""
            if Settings.ESP.Health then
                healthText = " ❤️" .. math.floor(hum.Health / hum.MaxHealth * 100) .. "%"
            end
            text.Text = (Settings.ESP.Name and enemy.Name or "") .. healthText
            table.insert(espObjects, bill)
        end
    end
end

-- Обновление ESP при изменении игроков
Players.PlayerAdded:Connect(CreateESP)
Players.PlayerRemoving:Connect(CreateESP)
RunService.RenderStepped:Connect(CreateESP)

-- === 4. GUN MODS (на каждый выстрел через событие) ===
-- No Recoil / No Spread
LocalPlayer.CharacterAdded:Connect(function(char)
    char.ChildAdded:Connect(function(child)
        if child:IsA("Tool") and child.Name:find("Deagle") then
            -- Перехват модуля отдачи
            local recoilModule = child:FindFirstChild("Recoil")
            if recoilModule then
                recoilModule:Destroy()
            end
            -- Или патч через свойство
            child:WaitForChild("Handle"):SetAttribute("Recoil", 0)
        end
    end)
end)

-- Rapid Fire (изменение Cooldown)
if Settings.Gun.RapidFire then
    local oldFire
    hookfunction(getrenv().game.ReplicatedStorage.RemoteEvent.FireServer, function(self, ...)
        local args = {...}
        if args[1] == "Shoot" then
            task.wait(0.05) -- уменьшение задержки
        end
        return oldFire(self, ...)
    end)
end

-- === 5. GUI (Rayfield) ===
local Window = Rayfield:CreateWindow({
    Name = "Ryzen HvH",
    LoadingTitle = "Загрузка...",
    LoadingSubtitle = "by System Ryzen",
    ConfigurationSaving = {
        Enabled = false
    }
})

local RageTab = Window:CreateTab("Rage")
local VisualsTab = Window:CreateTab("Visuals")
local MiscTab = Window:CreateTab("Misc")

-- Rage Tab
RageTab:CreateToggle({
    Name = "Silent Aim",
    CurrentValue = Settings.Aim.Enabled,
    Flag = "AimEnabled",
    Callback = function(v) Settings.Aim.Enabled = v end
})
RageTab:CreateDropdown({
    Name = "Bone",
    Options = {"Head", "UpperTorso", "HumanoidRootPart"},
    CurrentOption = Settings.Aim.Bone,
    Flag = "AimBone",
    Callback = function(v) Settings.Aim.Bone = v end
})
RageTab:CreateSlider({
    Name = "FOV",
    Range = {0, 360},
    Increment = 5,
    CurrentValue = Settings.Aim.FOV,
    Flag = "AimFOV",
    Callback = function(v) Settings.Aim.FOV = v end
})
RageTab:CreateToggle({
    Name = "Anti-Aim",
    CurrentValue = Settings.AntiAim.Enabled,
    Flag = "AAEnabled",
    Callback = function(v) Settings.AntiAim.Enabled = v end
})
RageTab:CreateDropdown({
    Name = "Anti-Aim Mode",
    Options = {"Jitter", "Spinbot", "Desync"},
    CurrentOption = Settings.AntiAim.Mode,
    Flag = "AAMode",
    Callback = function(v) Settings.AntiAim.Mode = v end
})

-- Visuals Tab
VisualsTab:CreateToggle({
    Name = "ESP Enabled",
    CurrentValue = Settings.ESP.Enabled,
    Flag = "ESPEnabled",
    Callback = function(v) Settings.ESP.Enabled = v end
})
VisualsTab:CreateToggle({
    Name = "Box ESP",
    CurrentValue = Settings.ESP.Box,
    Flag = "ESPBox",
    Callback = function(v) Settings.ESP.Box = v end
})
VisualsTab:CreateToggle({
    Name = "Tracers",
    CurrentValue = Settings.ESP.Tracers,
    Flag = "ESPTracers",
    Callback = function(v) Settings.ESP.Tracers = v end
})
VisualsTab:CreateToggle({
    Name = "Name & Health",
    CurrentValue = Settings.ESP.Name,
    Flag = "ESPName",
    Callback = function(v) Settings.ESP.Name = v end
})

-- Misc Tab
MiscTab:CreateToggle({
    Name = "No Recoil / No Spread",
    CurrentValue = Settings.Gun.NoRecoil,
    Flag = "GunNoRecoil",
    Callback = function(v) Settings.Gun.NoRecoil = v end
})
MiscTab:CreateToggle({
    Name = "Rapid Fire",
    CurrentValue = Settings.Gun.RapidFire,
    Flag = "GunRapid",
    Callback = function(v) Settings.Gun.RapidFire = v end
})

-- === HOTKEY (скрытие GUI) ===
UserInput.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.LeftShift then
        Rayfield:Toggle()
    end
end)

print("Ryzen HvH загружен. Удачной игры.")
