-- Universal Silent Aim + Menu (Мобильная версия)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local Settings = {
    SilentAim = false,
    AimRadius = 500,
    AimPart = "Head",
    AutoShoot = false,
    TriggerBot = false,
    ShootDelay = 100,
    TriggerKey = "RightShift",
    WallCheck = false,
    FOV = 100,
    ShowFOV = true,
    FOVColor = Color3.fromRGB(255, 0, 0),
    Smoothness = 1,
}

local menuOpen = false
local lastShot = 0

local function IsTargetVisible(target)
    if not target then return false end
    if not Settings.WallCheck then return true end
    
    local character = target.Parent
    if not character then return false end
    
    local humanoid = character:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return false end
    
    local cameraPos = Camera.CFrame.Position
    local targetPos = target.Position
    local direction = (targetPos - cameraPos).Unit
    local distance = (targetPos - cameraPos).Magnitude
    
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    raycastParams.IgnoreWater = true
    
    local blacklist = {}
    
    if LocalPlayer.Character then
        table.insert(blacklist, LocalPlayer.Character)
        local localTools = LocalPlayer.Character:GetChildren()
        for _, child in pairs(localTools) do
            if child:IsA("Tool") then
                table.insert(blacklist, child)
            end
        end
    end
    
    if character then
        table.insert(blacklist, character)
        local targetTools = character:GetChildren()
        for _, child in pairs(targetTools) do
            if child:IsA("Tool") then
                table.insert(blacklist, child)
            end
        end
    end
    
    raycastParams.FilterDescendantsInstances = blacklist
    
    local offsets = {
        Vector3.new(0, 0, 0),
        Vector3.new(0, 1.5, 0),
        Vector3.new(0, -1.5, 0),
        Vector3.new(1.5, 0, 0),
        Vector3.new(-1.5, 0, 0),
        Vector3.new(0, 0, 1.5),
        Vector3.new(0, 0, -1.5),
        Vector3.new(1, 1, 0),
        Vector3.new(-1, 1, 0),
        Vector3.new(1, -1, 0),
        Vector3.new(-1, -1, 0),
    }
    
    for _, offset in pairs(offsets) do
        local checkPos = targetPos + offset
        local checkDirection = (checkPos - cameraPos).Unit
        local checkDistance = (checkPos - cameraPos).Magnitude
        
        local raycastResult = workspace:Raycast(cameraPos, checkDirection * checkDistance, raycastParams)
        
        if not raycastResult then
            return true
        end
        
        if raycastResult.Instance:IsDescendantOf(character) then
            return true
        end
    end
    
    return false
end

local function GetClosestTarget()
    local closestTarget = nil
    local closestDistance = Settings.AimRadius
    local mousePos = UserInputService:GetMouseLocation()
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            local character = player.Character
            local humanoid = character:FindFirstChild("Humanoid")
            local aimPart = character:FindFirstChild(Settings.AimPart)
            
            if humanoid and humanoid.Health > 0 and aimPart then
                local screenPos, onScreen = Camera:WorldToViewportPoint(aimPart.Position)
                
                if onScreen then
                    local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                    
                    if distance < closestDistance and IsTargetVisible(aimPart) then
                        closestDistance = distance
                        closestTarget = aimPart
                    end
                end
            end
        end
    end
    
    return closestTarget
end

local function GetGun()
    local character = LocalPlayer.Character
    if not character then return nil end
    
    local tool = character:FindFirstChildOfClass("Tool")
    if tool then return tool end
    
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        tool = backpack:FindFirstChildOfClass("Tool")
        if tool then return tool end
    end
    
    return nil
end

local function FindWeaponModule(tool)
    if not tool then return nil end
    
    for _, module in pairs(getgc(true)) do
        if type(module) == "table" then
            if rawget(module, "fire") or rawget(module, "Fire") or rawget(module, "Shoot") then
                return module
            end
        end
    end
    
    for _, v in pairs(getloadedmodules()) do
        if typeof(v) == "ModuleScript" then
            local env = getsenv(v)
            if env and type(env) == "table" then
                if env.fire or env.Fire or env.Shoot then
                    return env
                end
            end
        end
    end
    
    return nil
end

local function FireAtTarget()
    local target = GetClosestTarget()
    if not target then return false end
    
    local tool = GetGun()
    if not tool then return false end
    
    local currentTime = os.clock() * 1000
    if currentTime - lastShot < Settings.ShootDelay then return false end
    
    local weaponModule = FindWeaponModule(tool)
    
    local originalCFrame = Camera.CFrame
    local direction = (target.Position - Camera.CFrame.Position).Unit
    Camera.CFrame = CFrame.new(Camera.CFrame.Position, Camera.CFrame.Position + direction)
    
    if weaponModule and weaponModule.fire then
        weaponModule.fire(weaponModule)
    elseif weaponModule and weaponModule.Fire then
        weaponModule:Fire()
    elseif tool:FindFirstChild("RemoteEvent") then
        tool.RemoteEvent:FireServer()
    elseif tool:FindFirstChild("Fire") then
        tool.Fire:FireServer()
    else
        local events = tool:GetDescendants()
        for _, event in pairs(events) do
            if event:IsA("RemoteEvent") then
                event:FireServer()
                break
            end
        end
    end
    
    Camera.CFrame = originalCFrame
    lastShot = currentTime
    return true
end

local function HookFireFunction()
    local tool = GetGun()
    if not tool then return end
    
    local weaponModule = FindWeaponModule(tool)
    if not weaponModule then return end
    
    if weaponModule.fire and type(weaponModule.fire) == "function" then
        local originalFire = weaponModule.fire
        weaponModule.fire = function(self, ...)
            local target = GetClosestTarget()
            if target and Settings.SilentAim then
                local originalCFrame = Camera.CFrame
                local direction = (target.Position - Camera.CFrame.Position).Unit
                Camera.CFrame = CFrame.new(Camera.CFrame.Position, Camera.CFrame.Position + direction)
                local result = originalFire(self, ...)
                Camera.CFrame = originalCFrame
                return result
            end
            return originalFire(self, ...)
        end
    end
    
    if weaponModule.Fire and type(weaponModule.Fire) == "function" then
        local originalFire = weaponModule.Fire
        weaponModule.Fire = function(self, ...)
            local target = GetClosestTarget()
            if target and Settings.SilentAim then
                local originalCFrame = Camera.CFrame
                local direction = (target.Position - Camera.CFrame.Position).Unit
                Camera.CFrame = CFrame.new(Camera.CFrame.Position, Camera.CFrame.Position + direction)
                local result = originalFire(self, ...)
                Camera.CFrame = originalCFrame
                return result
            end
            return originalFire(self, ...)
        end
    end
end

local function CreateMenu()
    local screenGui = Instance.new("ScreenGui")
    screenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    screenGui.Name = "SilentAimMenu"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    
    local mainFrame = Instance.new("Frame")
    mainFrame.Size = UDim2.new(0, 380, 0, 520)
    mainFrame.Position = UDim2.new(0.5, -190, 0.5, -260)
    mainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 30)
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Draggable = true
    mainFrame.Visible = false
    mainFrame.Parent = screenGui
    
    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 16)
    mainCorner.Parent = mainFrame
    
    local mainStroke = Instance.new("UIStroke")
    mainStroke.Color = Color3.fromRGB(255, 50, 50)
    mainStroke.Thickness = 2
    mainStroke.Transparency = 0.3
    mainStroke.Parent = mainFrame
    
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 55)
    title.Position = UDim2.new(0, 0, 0, 0)
    title.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    title.BackgroundTransparency = 0.1
    title.BorderSizePixel = 0
    title.Text = "🎯 SILENT AIM"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 26
    title.Font = Enum.Font.GothamBlack
    title.Parent = mainFrame
    
    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 16)
    titleCorner.Parent = title
    
    local titleBottom = Instance.new("Frame")
    titleBottom.Size = UDim2.new(1, 0, 0, 10)
    titleBottom.Position = UDim2.new(0, 0, 1, -10)
    titleBottom.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    titleBottom.BorderSizePixel = 0
    titleBottom.Parent = title
    
    local subtitle = Instance.new("TextLabel")
    subtitle.Size = UDim2.new(1, 0, 0, 25)
    subtitle.Position = UDim2.new(0, 0, 0, 58)
    subtitle.BackgroundTransparency = 1
    subtitle.Text = "Универсальный аимбот для всех игр"
    subtitle.TextColor3 = Color3.fromRGB(150, 150, 170)
    subtitle.TextSize = 14
    subtitle.Font = Enum.Font.Gotham
    subtitle.Parent = mainFrame
    
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 36, 0, 36)
    closeBtn.Position = UDim2.new(1, -45, 0, 10)
    closeBtn.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    closeBtn.BackgroundTransparency = 0.5
    closeBtn.BorderSizePixel = 0
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.TextSize = 20
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.Parent = mainFrame
    
    local closeCorner = Instance.new("UICorner")
    closeCorner.CornerRadius = UDim.new(1, 0)
    closeCorner.Parent = closeBtn
    
    local container = Instance.new("ScrollingFrame")
    container.Size = UDim2.new(1, -24, 0, 420)
    container.Position = UDim2.new(0, 12, 0, 90)
    container.BackgroundTransparency = 1
    container.BorderSizePixel = 0
    container.CanvasSize = UDim2.new(0, 0, 0, 600)
    container.ScrollBarThickness = 3
    container.ScrollBarImageColor3 = Color3.fromRGB(255, 50, 50)
    container.Parent = mainFrame
    
    local function createSection(yPos, title)
        local section = Instance.new("Frame")
        section.Size = UDim2.new(1, 0, 0, 40)
        section.Position = UDim2.new(0, 0, 0, yPos)
        section.BackgroundTransparency = 1
        section.Parent = container
        
        local line = Instance.new("Frame")
        line.Size = UDim2.new(1, 0, 0, 2)
        line.Position = UDim2.new(0, 0, 0.5, -1)
        line.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
        line.BackgroundTransparency = 0.5
        line.BorderSizePixel = 0
        line.Parent = section
        
        local text = Instance.new("TextLabel")
        text.Size = UDim2.new(0, 0, 1, 0)
        text.Position = UDim2.new(0, 0, 0, 0)
        text.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
        text.BackgroundTransparency = 0.9
        text.BorderSizePixel = 0
        text.Text = " " .. title .. " "
        text.TextColor3 = Color3.fromRGB(255, 255, 255)
        text.TextSize = 16
        text.Font = Enum.Font.GothamBold
        text.TextXAlignment = Enum.TextXAlignment.Left
        text.AutomaticSize = Enum.AutomaticSize.X
        text.Parent = section
        
        local textCorner = Instance.new("UICorner")
        textCorner.CornerRadius = UDim.new(0, 8)
        textCorner.Parent = text
        
        return section
    end
    
    local function createToggle(yPos, labelText, getValue, setValue)
        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(1, 0, 0, 50)
        frame.Position = UDim2.new(0, 0, 0, yPos)
        frame.BackgroundTransparency = 1
        frame.Parent = container
        
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38)
        bg.Position = UDim2.new(0, 0, 0.5, -19)
        bg.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
        bg.BorderSizePixel = 0
        bg.Parent = frame
        
        local bgCorner = Instance.new("UICorner")
        bgCorner.CornerRadius = UDim.new(0, 10)
        bgCorner.Parent = bg
        
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0, 200, 1, 0)
        label.Position = UDim2.new(0, 15, 0, 0)
        label.BackgroundTransparency = 1
        label.Text = labelText
        label.TextColor3 = Color3.fromRGB(220, 220, 240)
        label.TextSize = 15
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Font = Enum.Font.Gotham
        label.Parent = bg
        
        local toggleBtn = Instance.new("TextButton")
        toggleBtn.Size = UDim2.new(0, 55, 0, 28)
        toggleBtn.Position = UDim2.new(1, -70, 0.5, -14)
        toggleBtn.BackgroundColor3 = getValue() and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(60, 60, 80)
        toggleBtn.BorderSizePixel = 0
        toggleBtn.Text = ""
        toggleBtn.AutoButtonColor = false
        toggleBtn.Parent = bg
        
        local toggleCorner = Instance.new("UICorner")
        toggleCorner.CornerRadius = UDim.new(1, 0)
        toggleCorner.Parent = toggleBtn
        
        local indicator = Instance.new("Frame")
        indicator.Size = UDim2.new(0, 22, 0, 22)
        indicator.Position = getValue() and UDim2.new(1, -25, 0.5, -11) or UDim2.new(0, 3, 0.5, -11)
        indicator.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        indicator.BackgroundTransparency = 0.2
        indicator.BorderSizePixel = 0
        indicator.Parent = toggleBtn
        
        local indCorner = Instance.new("UICorner")
        indCorner.CornerRadius = UDim.new(1, 0)
        indCorner.Parent = indicator
        
        toggleBtn.MouseButton1Click:Connect(function()
            setValue(not getValue())
            toggleBtn.BackgroundColor3 = getValue() and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(60, 60, 80)
            local targetPos = getValue() and UDim2.new(1, -25, 0.5, -11) or UDim2.new(0, 3, 0.5, -11)
            TweenService:Create(indicator, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = targetPos}):Play()
        end)
    end
    
    local function createSlider(yPos, labelText, minVal, maxVal, default, getValue, setValue, suffix)
        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(1, 0, 0, 55)
        frame.Position = UDim2.new(0, 0, 0, yPos)
        frame.BackgroundTransparency = 1
        frame.Parent = container
        
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 43)
        bg.Position = UDim2.new(0, 0, 0.5, -21)
        bg.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
        bg.BorderSizePixel = 0
        bg.Parent = frame
        
        local bgCorner = Instance.new("UICorner")
        bgCorner.CornerRadius = UDim.new(0, 10)
        bgCorner.Parent = bg
        
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0, 130, 0, 20)
        label.Position = UDim2.new(0, 15, 0, 5)
        label.BackgroundTransparency = 1
        label.Text = labelText
        label.TextColor3 = Color3.fromRGB(220, 220, 240)
        label.TextSize = 14
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Font = Enum.Font.Gotham
        label.Parent = bg
        
        local valueLabel = Instance.new("TextLabel")
        valueLabel.Size = UDim2.new(0, 60, 0, 20)
        valueLabel.Position = UDim2.new(1, -75, 0, 5)
        valueLabel.BackgroundTransparency = 1
        valueLabel.Text = tostring(getValue()) .. (suffix or "")
        valueLabel.TextColor3 = Color3.fromRGB(255, 100, 100)
        valueLabel.TextSize = 14
        valueLabel.Font = Enum.Font.GothamBold
        valueLabel.TextXAlignment = Enum.TextXAlignment.Right
        valueLabel.Parent = bg
        
        local slider = Instance.new("Frame")
        slider.Size = UDim2.new(1, -100, 0, 4)
        slider.Position = UDim2.new(0, 50, 0, 30)
        slider.BackgroundColor3 = Color3.fromRGB(40, 40, 55)
        slider.BorderSizePixel = 0
        slider.Parent = bg
        
        local sliderCorner = Instance.new("UICorner")
        sliderCorner.CornerRadius = UDim.new(1, 0)
        sliderCorner.Parent = slider
        
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new((getValue() - minVal) / (maxVal - minVal), 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
        fill.BorderSizePixel = 0
        fill.Parent = slider
        
        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(1, 0)
        fillCorner.Parent = fill
        
        local dragBtn = Instance.new("TextButton")
        dragBtn.Size = UDim2.new(0, 16, 0, 16)
        dragBtn.Position = UDim2.new((getValue() - minVal) / (maxVal - minVal), -8, 0.5, -8)
        dragBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        dragBtn.BackgroundTransparency = 0.1
        dragBtn.BorderSizePixel = 0
        dragBtn.Text = ""
        dragBtn.AutoButtonColor = false
        dragBtn.Parent = slider
        
        local dragCorner = Instance.new("UICorner")
        dragCorner.CornerRadius = UDim.new(1, 0)
        dragCorner.Parent = dragBtn
        
        local dragging = false
        
        dragBtn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
            end
        end)
        
        dragBtn.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
        
        UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local mousePos = UserInputService:GetMouseLocation()
                local sliderPos = slider.AbsolutePosition
                local sliderSize = slider.AbsoluteSize.X
                
                local percent = math.clamp((mousePos.X - sliderPos.X) / sliderSize, 0, 1)
                local value = math.round(minVal + (maxVal - minVal) * percent)
                
                setValue(value)
                valueLabel.Text = tostring(value) .. (suffix or "")
                fill.Size = UDim2.new(percent, 0, 1, 0)
                dragBtn.Position = UDim2.new(percent, -8, 0.5, -8)
            end
        end)
    end
    
    local function createDropdown(yPos, labelText, options, getValue, setValue)
        local frame = Instance.new("Frame")
        frame.Size = UDim2.new(1, 0, 0, 50)
        frame.Position = UDim2.new(0, 0, 0, yPos)
        frame.BackgroundTransparency = 1
        frame.Parent = container
        
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1, 0, 0, 38)
        bg.Position = UDim2.new(0, 0, 0.5, -19)
        bg.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
        bg.BorderSizePixel = 0
        bg.Parent = frame
        
        local bgCorner = Instance.new("UICorner")
        bgCorner.CornerRadius = UDim.new(0, 10)
        bgCorner.Parent = bg
        
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0, 140, 1, 0)
        label.Position = UDim2.new(0, 15, 0, 0)
        label.BackgroundTransparency = 1
        label.Text = labelText
        label.TextColor3 = Color3.fromRGB(220, 220, 240)
        label.TextSize = 15
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Font = Enum.Font.Gotham
        label.Parent = bg
        
        local dropdownBtn = Instance.new("TextButton")
        dropdownBtn.Size = UDim2.new(0, 150, 0, 28)
        dropdownBtn.Position = UDim2.new(1, -165, 0.5, -14)
        dropdownBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
        dropdownBtn.BorderSizePixel = 0
        dropdownBtn.Text = getValue()
        dropdownBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
        dropdownBtn.TextSize = 14
        dropdownBtn.Font = Enum.Font.Gotham
        dropdownBtn.AutoButtonColor = false
        dropdownBtn.Parent = bg
        
        local dCorner = Instance.new("UICorner")
        dCorner.CornerRadius = UDim.new(0, 8)
        dCorner.Parent = dropdownBtn
        
        local arrow = Instance.new("TextLabel")
        arrow.Size = UDim2.new(0, 20, 1, 0)
        arrow.Position = UDim2.new(1, -25, 0, 0)
        arrow.BackgroundTransparency = 1
        arrow.Text = "▼"
        arrow.TextColor3 = Color3.fromRGB(255, 100, 100)
        arrow.TextSize = 12
        arrow.Font = Enum.Font.Gotham
        arrow.Parent = dropdownBtn
        
        local dropdownList = Instance.new("Frame")
        dropdownList.Size = UDim2.new(0, 150, 0, 0)
        dropdownList.Position = UDim2.new(1, -165, 0, 35)
        dropdownList.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
        dropdownList.BorderSizePixel = 0
        dropdownList.Visible = false
        dropdownList.ClipsDescendants = true
        dropdownList.ZIndex = 10
        dropdownList.Parent = bg
        
        local dListCorner = Instance.new("UICorner")
        dListCorner.CornerRadius = UDim.new(0, 8)
        dListCorner.Parent = dropdownList
        
        local function updateList()
            for _, child in pairs(dropdownList:GetChildren()) do
                if child:IsA("TextButton") then
                    child:Destroy()
                end
            end
            
            for i, option in pairs(options) do
                local optionBtn = Instance.new("TextButton")
                optionBtn.Size = UDim2.new(1, 0, 0, 30)
                optionBtn.Position = UDim2.new(0, 0, 0, (i-1) * 30)
                optionBtn.BackgroundColor3 = option == getValue() and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(30, 30, 45)
                optionBtn.BorderSizePixel = 0
                optionBtn.Text = option
                optionBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
                optionBtn.TextSize = 13
                optionBtn.Font = Enum.Font.Gotham
                optionBtn.AutoButtonColor = false
                optionBtn.ZIndex = 10
                optionBtn.Parent = dropdownList
                
                optionBtn.MouseButton1Click:Connect(function()
                    setValue(option)
                    dropdownBtn.Text = option
                    dropdownList.Visible = false
                end)
            end
        end
        
        updateList()
        
        dropdownBtn.MouseButton1Click:Connect(function()
            dropdownList.Visible = not dropdownList.Visible
            if dropdownList.Visible then
                dropdownList.Size = UDim2.new(0, 150, 0, #options * 30)
            else
                dropdownList.Size = UDim2.new(0, 150, 0, 0)
            end
        end)
    end
    
    createSection(0, "ОСНОВНЫЕ НАСТРОЙКИ")
    createToggle(50, "Silent Aim", function() return Settings.SilentAim end, function(v) Settings.SilentAim = v end)
    createToggle(105, "Auto Shoot", function() return Settings.AutoShoot end, function(v) Settings.AutoShoot = v end)
    createToggle(160, "Trigger Bot", function() return Settings.TriggerBot end, function(v) Settings.TriggerBot = v end)
    createToggle(215, "Wall Check", function() return Settings.WallCheck end, function(v) Settings.WallCheck = v end)
    createToggle(270, "Show FOV", function() return Settings.ShowFOV end, function(v) Settings.ShowFOV = v end)
    
    createSection(330, "НАСТРОЙКИ ПРИЦЕЛИВАНИЯ")
    createSlider(380, "Aim Radius (px)", 50, 2000, Settings.AimRadius, function() return Settings.AimRadius end, function(v) Settings.AimRadius = v end, "px")
    createSlider(440, "FOV Size", 30, 500, Settings.FOV, function() return Settings.FOV end, function(v) Settings.FOV = v end, "px")
    createSlider(500, "Smoothness", 1, 20, Settings.Smoothness, function() return Settings.Smoothness end, function(v) Settings.Smoothness = v end)
    createSlider(560, "Shoot Delay", 0, 500, Settings.ShootDelay, function() return Settings.ShootDelay end, function(v) Settings.ShootDelay = v end, "ms")
    createDropdown(620, "Aim Part", {"Head", "HumanoidRootPart", "Torso", "UpperTorso"}, function() return Settings.AimPart end, function(v) Settings.AimPart = v end)
    
    local menuBtn = Instance.new("TextButton")
    menuBtn.Size = UDim2.new(0, 65, 0, 65)
    menuBtn.Position = UDim2.new(0, 100, 0, 100)
    menuBtn.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
    menuBtn.BackgroundTransparency = 0.15
    menuBtn.BorderSizePixel = 0
    menuBtn.Text = "🎯"
    menuBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    menuBtn.TextSize = 32
    menuBtn.Font = Enum.Font.GothamBlack
    menuBtn.AutoButtonColor = false
    menuBtn.ZIndex = 100
    menuBtn.Parent = screenGui
    
    local btnCorner = Instance.new("UICorner")
    btnCorner.CornerRadius = UDim.new(1, 0)
    btnCorner.Parent = menuBtn
    
    local btnStroke = Instance.new("UIStroke")
    btnStroke.Color = Color3.fromRGB(255, 255, 255)
    btnStroke.Thickness = 2
    btnStroke.Transparency = 0.5
    btnStroke.Parent = menuBtn
    
    local glow = Instance.new("ImageLabel")
    glow.Size = UDim2.new(1.3, 0, 1.3, 0)
    glow.Position = UDim2.new(0.5, 0, 0.5, 0)
    glow.AnchorPoint = Vector2.new(0.5, 0.5)
    glow.BackgroundTransparency = 1
    glow.Image = "rbxassetid://6014261993"
    glow.ImageColor3 = Color3.fromRGB(255, 50, 50)
    glow.ImageTransparency = 0.7
    glow.ZIndex = 99
    glow.Parent = menuBtn
    
    local isDragging = false
    local dragStart = nil
    local startPos = nil
    local hasMoved = false
    
    menuBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            isDragging = false
            hasMoved = false
            dragStart = input.Position
            startPos = menuBtn.Position
        end
    end)
    
    menuBtn.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if not hasMoved then
                menuOpen = not menuOpen
                mainFrame.Visible = menuOpen
            end
            isDragging = false
            dragStart = nil
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) and dragStart then
            local delta = input.Position - dragStart
            if delta.Magnitude > 5 then
                hasMoved = true
            end
            
            if hasMoved then
                local newX = startPos.X.Offset + delta.X
                local newY = startPos.Y.Offset + delta.Y
                
                newX = math.clamp(newX, 0, Camera.ViewportSize.X - 65)
                newY = math.clamp(newY, 0, Camera.ViewportSize.Y - 65)
                
                menuBtn.Position = UDim2.new(0, newX, 0, newY)
            end
        end
    end)
    
    closeBtn.MouseButton1Click:Connect(function()
        menuOpen = false
        mainFrame.Visible = false
    end)
    
    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        if input.KeyCode == Enum.KeyCode.RightShift then
            menuOpen = not menuOpen
            mainFrame.Visible = menuOpen
        end
    end)
    
    local fovCircle = Instance.new("ImageLabel")
    fovCircle.Size = UDim2.new(0, Settings.FOV, 0, Settings.FOV)
    fovCircle.Position = UDim2.new(0.5, -Settings.FOV/2, 0.5, -Settings.FOV/2)
    fovCircle.BackgroundTransparency = 1
    fovCircle.Image = "rbxassetid://266543268"
    fovCircle.ImageColor3 = Settings.FOVColor
    fovCircle.ImageTransparency = 0.7
    fovCircle.Visible = Settings.ShowFOV
    fovCircle.ZIndex = 50
    fovCircle.Parent = screenGui
    
    RunService.RenderStepped:Connect(function()
        fovCircle.Size = UDim2.new(0, Settings.FOV * 2, 0, Settings.FOV * 2)
        fovCircle.Position = UDim2.new(0.5, -Settings.FOV, 0.5, -Settings.FOV)
        fovCircle.Visible = Settings.ShowFOV and Settings.SilentAim
    end)
end

RunService.RenderStepped:Connect(function()
    if Settings.AutoShoot and Settings.SilentAim then
        FireAtTarget()
    end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if Settings.TriggerBot and Settings.SilentAim then
        if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
            FireAtTarget()
        end
    end
end)

task.spawn(function()
    while task.wait(1) do
        if Settings.SilentAim then
            HookFireFunction()
        end
    end
end)

CreateMenu()
