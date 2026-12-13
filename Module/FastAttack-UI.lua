local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local _ENV = (getgenv or getrenv or getfenv)()

local function GetGuiParent()
    local ok, parent = pcall(function()
        return gethui and gethui() or CoreGui
    end)
    if ok and parent then
        return parent
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local ExistingGui = GetGuiParent():FindFirstChild("BloxFruitsFastAttackUI")
if ExistingGui then
    ExistingGui:Destroy()
end

if _ENV.FastAttackThread then
    pcall(task.cancel, _ENV.FastAttackThread)
    _ENV.FastAttackThread = nil
end

_G.FastAttack = false

local Controller = {
    Enabled = false,
    Delay = 0.00,
    Running = false,
    Destroyed = false,
    LoopThread = nil,
    Connections = {}
}

local function TrackConnection(conn)
    table.insert(Controller.Connections, conn)
    return conn
end

local function InitExistingFastAttack()
    _G.FastAttack = true

    if _G.FastAttack then
        local _ENV = (getgenv or getrenv or getfenv)()

        local function SafeWaitForChild(parent, childName, timeout)
            local success, result = pcall(function()
                return parent:WaitForChild(childName, timeout or 5)
            end)
            return success and result or nil
        end

        local Player = Players.LocalPlayer
        if not Player then return end

        local Modules = SafeWaitForChild(ReplicatedStorage, "Modules")
        if not Modules then return end

        local Net = SafeWaitForChild(Modules, "Net")
        if not Net then return end

        local RegisterAttack = SafeWaitForChild(Net, "RE/RegisterAttack")
        local RegisterHit = SafeWaitForChild(Net, "RE/RegisterHit")

        local Enemies = SafeWaitForChild(workspace, "Enemies")
        local Characters = SafeWaitForChild(workspace, "Characters")

        local Settings = {
            AutoClick = true,
            ClickDelay = 0.00,
            MaxTargets = 12
        }

        local FastAttack = _ENV.rz_FastAttack or {
            Distance = 100,
            attackMobs = true,
            attackPlayers = true
        }

        local function IsAlive(char)
            if not char then return false end
            local hum = char:FindFirstChildOfClass("Humanoid")
            return hum and hum.Health > 0
        end

        local function IsValidPlayer(char)
            if char == Player.Character or not IsAlive(char) then return false end

            if char:FindFirstChildOfClass("ForceField") then
                return false
            end

            return true
        end

        local function GetTargets()
            local targets = {}
            local primaryPart = nil

            local myChar = Player.Character
            if not IsAlive(myChar) then return nil, targets end

            local myRoot = myChar:FindFirstChild("HumanoidRootPart")
            if not myRoot then return nil, targets end

            if FastAttack.attackMobs and Enemies then
                for _, enemy in ipairs(Enemies:GetChildren()) do
                    if #targets >= Settings.MaxTargets then break end
                    if IsAlive(enemy) then
                        local part = enemy:FindFirstChild("Head")
                        if part and (part.Position - myRoot.Position).Magnitude <= FastAttack.Distance then
                            if not primaryPart then primaryPart = part end
                            table.insert(targets, { enemy, part })
                        end
                    end
                end
            end

            if FastAttack.attackPlayers and Characters then
                for _, char in ipairs(Characters:GetChildren()) do
                    if #targets >= Settings.MaxTargets then break end
                    if IsValidPlayer(char) then
                        local targetRoot = char:FindFirstChild("Head")
                        if targetRoot and (targetRoot.Position - myRoot.Position).Magnitude <= FastAttack.Distance then
                            if not primaryPart then primaryPart = targetRoot end
                            table.insert(targets, { char, targetRoot })
                        end
                    end
                end
            end

            return primaryPart, targets
        end

        function FastAttack:BladeHits()
            local myChar = Player.Character
            if not IsAlive(myChar) then return end

            local tool = myChar:FindFirstChildOfClass("Tool")
            if not tool or tool.ToolTip == "Gun" then return end

            local primaryPart, targets = GetTargets()
            if primaryPart and #targets > 0 then
                pcall(function()
                    tool:Activate()
                end)

                RegisterAttack:FireServer(Settings.ClickDelay)
                RegisterHit:FireServer(primaryPart, targets)
            end
        end

        if not _ENV.FastAttackThread then
            _ENV.FastAttackThread = task.spawn(function()
                while true do
                    if Settings.AutoClick then
                        pcall(function()
                            FastAttack:BladeHits()
                        end)
                    end
                    task.wait(Settings.ClickDelay)
                end
            end)
        end

        _ENV.rz_FastAttack = FastAttack
        _ENV._FastAttackSettings = Settings
    end
end

InitExistingFastAttack()

if _ENV.FastAttackThread then
    pcall(task.cancel, _ENV.FastAttackThread)
    _ENV.FastAttackThread = nil
end

local function SyncDelay(newDelay)
    local clamped = math.clamp(tonumber(newDelay) or 0, 0, 1)
    Controller.Delay = tonumber(string.format("%.2f", clamped))
    if _ENV._FastAttackSettings then
        _ENV._FastAttackSettings.ClickDelay = Controller.Delay
    end
end

local function StopFastAttack()
    Controller.Enabled = false
    Controller.Running = false
    _G.FastAttack = false

    if _ENV._FastAttackSettings then
        _ENV._FastAttackSettings.AutoClick = false
    end

    if Controller.LoopThread then
        pcall(task.cancel, Controller.LoopThread)
        Controller.LoopThread = nil
    end

    if _ENV.FastAttackThread then
        pcall(task.cancel, _ENV.FastAttackThread)
        _ENV.FastAttackThread = nil
    end
end

local function StartFastAttack()
    if Controller.Destroyed then
        return
    end

    StopFastAttack()

    Controller.Enabled = true
    Controller.Running = true
    _G.FastAttack = true
    SyncDelay(Controller.Delay)

    if _ENV._FastAttackSettings then
        _ENV._FastAttackSettings.AutoClick = true
    end

    local currentThread
    currentThread = task.spawn(function()
        while Controller.Enabled and Controller.Running and not Controller.Destroyed and Controller.LoopThread == currentThread do
            if _ENV.rz_FastAttack and type(_ENV.rz_FastAttack.BladeHits) == "function" then
                pcall(function()
                    _ENV.rz_FastAttack:BladeHits()
                end)
            end
            task.wait(Controller.Delay)
        end
        if Controller.LoopThread == currentThread then
            Controller.LoopThread = nil
            Controller.Running = false
        end
    end)

    Controller.LoopThread = currentThread
    _ENV.FastAttackThread = currentThread
end

StopFastAttack()

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BloxFruitsFastAttackUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GetGuiParent()

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 320, 0, 190)
MainFrame.Position = UDim2.new(0.5, -160, 0.5, -95)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 8)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(48, 52, 62)
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 36)
TopBar.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 8)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "TitleLabel"
TitleLabel.Size = UDim2.new(1, -84, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "Fast Attack • Developer • Blox Fruits"
TitleLabel.TextColor3 = Color3.fromRGB(235, 238, 245)
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "MinimizeButton"
MinimizeButton.Size = UDim2.new(0, 28, 0, 24)
MinimizeButton.Position = UDim2.new(1, -64, 0.5, -12)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(42, 46, 56)
MinimizeButton.BorderSizePixel = 0
MinimizeButton.Text = "-"
MinimizeButton.TextColor3 = Color3.fromRGB(240, 240, 240)
MinimizeButton.TextSize = 16
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.Parent = TopBar

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = MinimizeButton

local CloseConfirmButton = Instance.new("TextButton")
CloseConfirmButton.Name = "CloseConfirmButton"
CloseConfirmButton.Size = UDim2.new(0, 28, 0, 24)
CloseConfirmButton.Position = UDim2.new(1, -32, 0.5, -12)
CloseConfirmButton.BackgroundColor3 = Color3.fromRGB(58, 42, 46)
CloseConfirmButton.BorderSizePixel = 0
CloseConfirmButton.Text = "x"
CloseConfirmButton.TextColor3 = Color3.fromRGB(245, 245, 245)
CloseConfirmButton.TextSize = 14
CloseConfirmButton.Font = Enum.Font.GothamBold
CloseConfirmButton.Parent = TopBar

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseConfirmButton

local BodyHolder = Instance.new("Frame")
BodyHolder.Name = "BodyHolder"
BodyHolder.Size = UDim2.new(1, -24, 1, -48)
BodyHolder.Position = UDim2.new(0, 12, 0, 42)
BodyHolder.BackgroundTransparency = 1
BodyHolder.Parent = MainFrame

local ConfirmOverlay = Instance.new("Frame")
ConfirmOverlay.Name = "ConfirmOverlay"
ConfirmOverlay.Size = UDim2.new(1, 0, 1, -36)
ConfirmOverlay.Position = UDim2.new(0, 0, 0, 36)
ConfirmOverlay.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
ConfirmOverlay.BorderSizePixel = 0
ConfirmOverlay.Visible = false
ConfirmOverlay.ZIndex = 10
ConfirmOverlay.Parent = MainFrame

local ConfirmCorner = Instance.new("UICorner")
ConfirmCorner.CornerRadius = UDim.new(0, 8)
ConfirmCorner.Parent = ConfirmOverlay

local ConfirmText = Instance.new("TextLabel")
ConfirmText.Name = "ConfirmText"
ConfirmText.Size = UDim2.new(1, -24, 0, 56)
ConfirmText.Position = UDim2.new(0, 12, 0, 16)
ConfirmText.BackgroundTransparency = 1
ConfirmText.Text = "Do you want to destroy the Interface?"
ConfirmText.TextColor3 = Color3.fromRGB(240, 242, 247)
ConfirmText.TextSize = 14
ConfirmText.Font = Enum.Font.GothamMedium
ConfirmText.TextWrapped = true
ConfirmText.ZIndex = 11
ConfirmText.Parent = ConfirmOverlay

local YesButton = Instance.new("TextButton")
YesButton.Name = "YesButton"
YesButton.Size = UDim2.new(0, 120, 0, 36)
YesButton.Position = UDim2.new(0.5, -128, 1, -54)
YesButton.BackgroundColor3 = Color3.fromRGB(210, 40, 48)
YesButton.BorderSizePixel = 0
YesButton.Text = "Yes"
YesButton.TextColor3 = Color3.fromRGB(255, 255, 255)
YesButton.TextSize = 14
YesButton.Font = Enum.Font.GothamBold
YesButton.ZIndex = 11
YesButton.Parent = ConfirmOverlay

local YesCorner = Instance.new("UICorner")
YesCorner.CornerRadius = UDim.new(0, 6)
YesCorner.Parent = YesButton

local NoButton = Instance.new("TextButton")
NoButton.Name = "NoButton"
NoButton.Size = UDim2.new(0, 120, 0, 36)
NoButton.Position = UDim2.new(0.5, 8, 1, -54)
NoButton.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
NoButton.BorderSizePixel = 0
NoButton.Text = "No"
NoButton.TextColor3 = Color3.fromRGB(245, 245, 245)
NoButton.TextSize = 14
NoButton.Font = Enum.Font.GothamBold
NoButton.ZIndex = 11
NoButton.Parent = ConfirmOverlay

local NoStroke = Instance.new("UIStroke")
NoStroke.Color = Color3.fromRGB(70, 74, 84)
NoStroke.Thickness = 1
NoStroke.Parent = NoButton

local NoCorner = Instance.new("UICorner")
NoCorner.CornerRadius = UDim.new(0, 6)
NoCorner.Parent = NoButton

local function createslidebtn(parent, labelText, minVal, maxVal, defaultVal, onChanged)
    local Container = Instance.new("Frame")
    Container.Name = "Slider_" .. labelText:gsub("%s+", "")
    Container.Size = UDim2.new(1, 0, 0, 56)
    Container.BackgroundColor3 = Color3.fromRGB(27, 30, 37)
    Container.BorderSizePixel = 0
    Container.Parent = parent

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 6)
    Corner.Parent = Container

    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(0.65, -10, 0, 22)
    Label.Position = UDim2.new(0, 10, 0, 4)
    Label.BackgroundTransparency = 1
    Label.Text = labelText
    Label.TextColor3 = Color3.fromRGB(220, 224, 232)
    Label.TextSize = 13
    Label.Font = Enum.Font.GothamMedium
    Label.TextXAlignment = Enum.TextXAlignment.Left
    Label.Parent = Container

    local ValueLabel = Instance.new("TextLabel")
    ValueLabel.Size = UDim2.new(0.35, -10, 0, 22)
    ValueLabel.Position = UDim2.new(0.65, 0, 0, 4)
    ValueLabel.BackgroundTransparency = 1
    ValueLabel.Text = string.format("%.2f", defaultVal)
    ValueLabel.TextColor3 = Color3.fromRGB(120, 200, 255)
    ValueLabel.TextSize = 13
    ValueLabel.Font = Enum.Font.GothamBold
    ValueLabel.TextXAlignment = Enum.TextXAlignment.Right
    ValueLabel.Parent = Container

    local Track = Instance.new("TextButton")
    Track.Name = "Track"
    Track.Size = UDim2.new(1, -20, 0, 12)
    Track.Position = UDim2.new(0, 10, 0, 33)
    Track.BackgroundColor3 = Color3.fromRGB(15, 17, 21)
    Track.BorderSizePixel = 0
    Track.Text = ""
    Track.AutoButtonColor = false
    Track.Parent = Container

    local TrackCorner = Instance.new("UICorner")
    TrackCorner.CornerRadius = UDim.new(1, 0)
    TrackCorner.Parent = Track

    local Fill = Instance.new("Frame")
    Fill.Name = "Fill"
    Fill.Size = UDim2.new(0, 0, 1, 0)
    Fill.BackgroundColor3 = Color3.fromRGB(64, 150, 255)
    Fill.BorderSizePixel = 0
    Fill.Parent = Track

    local FillCorner = Instance.new("UICorner")
    FillCorner.CornerRadius = UDim.new(1, 0)
    FillCorner.Parent = Fill

    local Knob = Instance.new("Frame")
    Knob.Name = "Knob"
    Knob.Size = UDim2.new(0, 16, 0, 16)
    Knob.Position = UDim2.new(0, -8, 0.5, -8)
    Knob.BackgroundColor3 = Color3.fromRGB(245, 247, 250)
    Knob.BorderSizePixel = 0
    Knob.Parent = Track

    local KnobCorner = Instance.new("UICorner")
    KnobCorner.CornerRadius = UDim.new(1, 0)
    KnobCorner.Parent = Knob

    local dragging = false

    local function SetValue(rawVal)
        local clamped = math.clamp(rawVal, minVal, maxVal)
        local rounded = tonumber(string.format("%.2f", clamped))
        local alpha = (maxVal > minVal) and ((rounded - minVal) / (maxVal - minVal)) or 0

        Fill.Size = UDim2.new(alpha, 0, 1, 0)
        Knob.Position = UDim2.new(alpha, -8, 0.5, -8)
        ValueLabel.Text = string.format("%.2f", rounded)

        if onChanged then
            onChanged(rounded)
        end
    end

    local function UpdateFromInput(input)
        local absPos = Track.AbsolutePosition.X
        local absSize = Track.AbsoluteSize.X
        if absSize <= 0 then return end
        local alpha = math.clamp((input.Position.X - absPos) / absSize, 0, 1)
        SetValue(minVal + alpha * (maxVal - minVal))
    end

    TrackConnection(Track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            UpdateFromInput(input)
        end
    end))

    TrackConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))

    TrackConnection(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            UpdateFromInput(input)
        end
    end))

    SetValue(defaultVal)

    return {
        Container = Container,
        SetValue = SetValue
    }
end

local function createbtn(parent, labelText, initialState, onToggle)
    local Button = Instance.new("TextButton")
    Button.Name = "Toggle_" .. labelText:gsub("%s+", "")
    Button.Size = UDim2.new(1, 0, 0, 44)
    Button.Position = UDim2.new(0, 0, 0, 68)
    Button.BorderSizePixel = 0
    Button.TextSize = 14
    Button.Font = Enum.Font.GothamBold
    Button.AutoButtonColor = false
    Button.Parent = parent

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 6)
    Corner.Parent = Button

    local state = initialState == true

    local function RefreshVisual()
        if state then
            Button.BackgroundColor3 = Color3.fromRGB(36, 165, 92)
            Button.TextColor3 = Color3.fromRGB(255, 255, 255)
            Button.Text = "ON"
        else
            Button.BackgroundColor3 = Color3.fromRGB(210, 40, 48)
            Button.TextColor3 = Color3.fromRGB(255, 255, 255)
            Button.Text = "OFF"
        end
    end

    local function SetState(newState, skipCallback)
        state = newState == true
        RefreshVisual()
        if not skipCallback and onToggle then
            onToggle(state)
        end
    end

    TrackConnection(Button.MouseButton1Click:Connect(function()
        if Controller.Destroyed then return end
        SetState(not state, false)
    end))

    SetState(state, true)

    return {
        Button = Button,
        SetState = SetState,
        RefreshVisual = RefreshVisual,
        GetState = function()
            return state
        end
    }
end

local DelaySlider = createslidebtn(BodyHolder, "Fast Attack Delay", 0.00, 1.00, 0.00, function(val)
    SyncDelay(val)
end)

local FastAttackToggle = createbtn(BodyHolder, "Fast Attack", false, function(enabled)
    if enabled then
        StartFastAttack()
    else
        StopFastAttack()
    end
end)

local isMinimized = false
TrackConnection(MinimizeButton.MouseButton1Click:Connect(function()
    if Controller.Destroyed then return end
    isMinimized = not isMinimized
    if isMinimized then
        ConfirmOverlay.Visible = false
        BodyHolder.Visible = false
        MainFrame.Size = UDim2.new(0, 320, 0, 36)
    else
        BodyHolder.Visible = true
        MainFrame.Size = UDim2.new(0, 320, 0, 190)
    end
end))

TrackConnection(CloseConfirmButton.MouseButton1Click:Connect(function()
    if Controller.Destroyed then return end
    if isMinimized then
        isMinimized = false
        BodyHolder.Visible = true
        MainFrame.Size = UDim2.new(0, 320, 0, 190)
    end
    ConfirmOverlay.Visible = true
end))

TrackConnection(NoButton.MouseButton1Click:Connect(function()
    if Controller.Destroyed then return end
    ConfirmOverlay.Visible = false
end))

local function DestroyInterface()
    if Controller.Destroyed then return end
    Controller.Destroyed = true

    StopFastAttack()
    FastAttackToggle.SetState(false, true)

    for _, conn in ipairs(Controller.Connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(Controller.Connections)

    if ScreenGui then
        pcall(function()
            ScreenGui:Destroy()
        end)
    end
end

TrackConnection(YesButton.MouseButton1Click:Connect(function()
    DestroyInterface()
end))
