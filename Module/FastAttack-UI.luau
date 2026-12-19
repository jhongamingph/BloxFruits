local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local _ENV = (getgenv or getrenv or getfenv)()

local BlacklistedExecutors = {
    "xeno",
    "solara"
}

local function DetectExecutorName()
    if type(identifyexecutor) == "function" then
        local ok, name, version = pcall(identifyexecutor)
        if ok and type(name) == "string" and #name > 0 then
            return name, version
        end
    end

    if type(getexecutorname) == "function" then
        local ok, name, version = pcall(getexecutorname)
        if ok and type(name) == "string" and #name > 0 then
            return name, version
        end
    end

    local envTable = type(_ENV) == "table" and _ENV or {}
    if envTable.Xeno or envTable.xeno then
        return "Xeno", nil
    end
    if envTable.Solara or envTable.solara then
        return "Solara", nil
    end

    return "Unknown", nil
end

local function IsExecutorBlacklisted(executorName)
    if type(executorName) ~= "string" then
        return false, nil
    end
    local normalized = string.lower(executorName)
    for _, blocked in ipairs(BlacklistedExecutors) do
        if string.find(normalized, blocked, 1, true) then
            return true, executorName
        end
    end
    return false, nil
end

local function BlockAndKick(detectedName)
    local displayName = tostring(detectedName or "Blacklisted Executor")
    local kickMessage = string.format(
        "%s Executor is not supported for this script",
        displayName
    )

    if _ENV.FastAttackThread then
        pcall(task.cancel, _ENV.FastAttackThread)
        _ENV.FastAttackThread = nil
    end
    _G.FastAttack = false

    pcall(function()
        if LocalPlayer then
            LocalPlayer:Kick(kickMessage)
        end
    end)

    task.delay(0.1, function()
        pcall(function()
            if LocalPlayer then
                LocalPlayer:Kick(kickMessage)
            end
        end)
    end)
end

do
    local execName = DetectExecutorName()
    local blocked, matchedName = IsExecutorBlacklisted(execName)
    if blocked then
        BlockAndKick(matchedName)
        return
    end
end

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

local function CopyToClipboard(text)
    local payload = tostring(text or "")
    local clipboardFn = setclipboard or toclipboard or set_clipboard or (Clipboard and Clipboard.set)
    if type(clipboardFn) == "function" then
        local ok = pcall(clipboardFn, payload)
        if ok then
            return true
        end
    end
    return false
end

local function GetCurrentDayName()
    local daysByWday = {
        [1] = "Sunday",
        [2] = "Monday",
        [3] = "Tuesday",
        [4] = "Wednesday",
        [5] = "Thursday",
        [6] = "Friday",
        [7] = "Saturday"
    }

    local okDate, dateInfo = pcall(function()
        return os.date("*t")
    end)
    if okDate and type(dateInfo) == "table" and daysByWday[dateInfo.wday] then
        return daysByWday[dateInfo.wday]
    end

    local okStr, dayStr = pcall(function()
        return os.date("%A")
    end)
    if okStr and type(dayStr) == "string" and #dayStr > 0 then
        return dayStr
    end

    return "Saturday"
end

local function BuildSubtitleRichText()
    local dayName = GetCurrentDayName()
    return string.format(
        '<font color="rgb(168, 85, 247)">Blox Fruits</font> <font color="rgb(160, 168, 182)">•</font> <font color="rgb(36, 165, 92)">v.Freemium</font> <font color="rgb(160, 168, 182)">•</font> <font color="rgb(255, 159, 67)">%s</font>',
        dayName
    )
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
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GetGuiParent()

local HeaderPadTop = 4
local HeaderGap = 1
local TitleHeight = 14
local SubtitleHeight = 12
local HeaderPadBottom = 4
local MinimizedHeight = HeaderPadTop + TitleHeight + HeaderGap + SubtitleHeight + HeaderPadBottom -- 35px
local BodyTopOffset = MinimizedHeight + 6
local BodyHeight = 134
local BottomPadding = 6
local ExpandedHeight = BodyTopOffset + BodyHeight + BottomPadding

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 320, 0, ExpandedHeight)
MainFrame.Position = UDim2.new(0.5, -160, 0.5, -math.floor(ExpandedHeight / 2))
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 27)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = false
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
TopBar.Size = UDim2.new(1, 0, 0, MinimizedHeight)
TopBar.BackgroundColor3 = Color3.fromRGB(28, 31, 38)
TopBar.BorderSizePixel = 0
TopBar.Active = true
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 8)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "TitleLabel"
TitleLabel.Size = UDim2.new(1, -88, 0, TitleHeight)
TitleLabel.Position = UDim2.new(0, 12, 0, HeaderPadTop)
TitleLabel.BackgroundTransparency = 1
TitleLabel.RichText = false
TitleLabel.Text = "Phantom Dynamics"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.TextYAlignment = Enum.TextYAlignment.Center
TitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
TitleLabel.Parent = TopBar

local SubtitleLabel = Instance.new("TextLabel")
SubtitleLabel.Name = "SubtitleLabel"
SubtitleLabel.Size = UDim2.new(1, -88, 0, SubtitleHeight)
SubtitleLabel.Position = UDim2.new(0, 12, 0, HeaderPadTop + TitleHeight + HeaderGap)
SubtitleLabel.BackgroundTransparency = 1
SubtitleLabel.RichText = true
SubtitleLabel.Text = BuildSubtitleRichText()
SubtitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
SubtitleLabel.TextSize = 11
SubtitleLabel.Font = Enum.Font.GothamMedium
SubtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubtitleLabel.TextYAlignment = Enum.TextYAlignment.Center
SubtitleLabel.TextTruncate = Enum.TextTruncate.AtEnd
SubtitleLabel.Parent = TopBar

local lastDayCheck = 0
local lastDayValue = GetCurrentDayName()
TrackConnection(RunService.Heartbeat:Connect(function(dt)
    if Controller.Destroyed then return end
    lastDayCheck += dt
    if lastDayCheck >= 30 then
        lastDayCheck = 0
        local currentDay = GetCurrentDayName()
        if currentDay ~= lastDayValue then
            lastDayValue = currentDay
            SubtitleLabel.Text = BuildSubtitleRichText()
        end
    end
end))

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
BodyHolder.Size = UDim2.new(1, -24, 0, BodyHeight)
BodyHolder.Position = UDim2.new(0, 12, 0, BodyTopOffset)
BodyHolder.BackgroundTransparency = 1
BodyHolder.Active = true
BodyHolder.Parent = MainFrame

local InviteLinkText = "discord.gg/curVTGzuJA"
local HoldDurationSeconds = 0.55
local HoldCancelDriftPx = 12

local SubtitleBanner = Instance.new("Frame")
SubtitleBanner.Name = "SubtitleBanner"
SubtitleBanner.Size = UDim2.new(1, 0, 0, 22)
SubtitleBanner.Position = UDim2.new(0, 0, 0, 0)
SubtitleBanner.BackgroundColor3 = Color3.fromRGB(27, 30, 37)
SubtitleBanner.BorderSizePixel = 0
SubtitleBanner.Parent = BodyHolder

local SubtitleCorner = Instance.new("UICorner")
SubtitleCorner.CornerRadius = UDim.new(0, 5)
SubtitleCorner.Parent = SubtitleBanner

local SubtitleStroke = Instance.new("UIStroke")
SubtitleStroke.Color = Color3.fromRGB(48, 52, 62)
SubtitleStroke.Thickness = 1
SubtitleStroke.Parent = SubtitleBanner

local HoldProgressFill = Instance.new("Frame")
HoldProgressFill.Name = "HoldProgressFill"
HoldProgressFill.Size = UDim2.new(0, 0, 1, 0)
HoldProgressFill.Position = UDim2.new(0, 0, 0, 0)
HoldProgressFill.BackgroundColor3 = Color3.fromRGB(64, 150, 255)
HoldProgressFill.BackgroundTransparency = 0.65
HoldProgressFill.BorderSizePixel = 0
HoldProgressFill.ZIndex = 1
HoldProgressFill.Parent = SubtitleBanner

local HoldProgressCorner = Instance.new("UICorner")
HoldProgressCorner.CornerRadius = UDim.new(0, 5)
HoldProgressCorner.Parent = HoldProgressFill

local SubtitleTrigger = Instance.new("TextButton")
SubtitleTrigger.Name = "SubtitleTrigger"
SubtitleTrigger.Size = UDim2.new(1, -16, 1, 0)
SubtitleTrigger.Position = UDim2.new(0, 8, 0, 0)
SubtitleTrigger.BackgroundTransparency = 1
SubtitleTrigger.BorderSizePixel = 0
SubtitleTrigger.Text = InviteLinkText
SubtitleTrigger.TextColor3 = Color3.fromRGB(120, 200, 255)
SubtitleTrigger.TextSize = 12
SubtitleTrigger.Font = Enum.Font.GothamMedium
SubtitleTrigger.TextXAlignment = Enum.TextXAlignment.Center
SubtitleTrigger.TextYAlignment = Enum.TextYAlignment.Center
SubtitleTrigger.TextTruncate = Enum.TextTruncate.AtEnd
SubtitleTrigger.AutoButtonColor = false
SubtitleTrigger.ZIndex = 2
SubtitleTrigger.Parent = SubtitleBanner

local holdActive = false
local holdInput = nil
local holdStartPos = Vector2.zero
local holdElapsed = 0
local holdCompleted = false
local feedbackToken = 0

local function ResetHoldVisual()
    HoldProgressFill.Size = UDim2.new(0, 0, 1, 0)
    SubtitleBanner.BackgroundColor3 = Color3.fromRGB(27, 30, 37)
    SubtitleStroke.Color = Color3.fromRGB(48, 52, 62)
end

local function CancelHoldState()
    holdActive = false
    holdInput = nil
    holdElapsed = 0
    holdCompleted = false
    ResetHoldVisual()
end

local function ShowCopyFeedback(copied)
    feedbackToken += 1
    local currentToken = feedbackToken
    HoldProgressFill.Size = UDim2.new(0, 0, 1, 0)

    if copied then
        SubtitleBanner.BackgroundColor3 = Color3.fromRGB(25, 58, 42)
        SubtitleStroke.Color = Color3.fromRGB(36, 165, 92)
        SubtitleTrigger.TextColor3 = Color3.fromRGB(145, 245, 185)
        SubtitleTrigger.Text = "Copied"
    else
        SubtitleBanner.BackgroundColor3 = Color3.fromRGB(58, 34, 38)
        SubtitleStroke.Color = Color3.fromRGB(210, 40, 48)
        SubtitleTrigger.TextColor3 = Color3.fromRGB(255, 155, 160)
        SubtitleTrigger.Text = "Clipboard unavailable"
    end

    task.delay(1.4, function()
        if Controller.Destroyed or feedbackToken ~= currentToken or holdActive then
            return
        end
        SubtitleTrigger.Text = InviteLinkText
        SubtitleTrigger.TextColor3 = Color3.fromRGB(120, 200, 255)
        ResetHoldVisual()
    end)
end

TrackConnection(SubtitleTrigger.InputBegan:Connect(function(input)
    if Controller.Destroyed or holdActive then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    holdActive = true
    holdInput = input
    holdStartPos = Vector2.new(input.Position.X, input.Position.Y)
    holdElapsed = 0
    holdCompleted = false
    SubtitleBanner.BackgroundColor3 = Color3.fromRGB(31, 36, 46)
    SubtitleStroke.Color = Color3.fromRGB(64, 150, 255)
    HoldProgressFill.Size = UDim2.new(0, 0, 1, 0)
end))

TrackConnection(UserInputService.InputChanged:Connect(function(input)
    if Controller.Destroyed or not holdActive or holdCompleted then return end
    if holdInput and input ~= holdInput then return end
    if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    local currentPos = Vector2.new(input.Position.X, input.Position.Y)
    if (currentPos - holdStartPos).Magnitude > HoldCancelDriftPx then
        CancelHoldState()
    end
end))

TrackConnection(UserInputService.InputEnded:Connect(function(input)
    if not holdActive then return end
    if holdInput and input == holdInput then
        CancelHoldState()
    elseif not holdInput and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        CancelHoldState()
    end
end))

TrackConnection(UserInputService.TouchEnded:Connect(function(touchInput)
    if holdActive and holdInput and touchInput == holdInput then
        CancelHoldState()
    end
end))

TrackConnection(UserInputService.WindowFocusReleased:Connect(function()
    if holdActive then
        CancelHoldState()
    end
end))

TrackConnection(RunService.RenderStepped:Connect(function(dt)
    if Controller.Destroyed or not holdActive or holdCompleted then return end

    holdElapsed += math.clamp(dt or 0.016, 0.001, 0.1)
    local progress = math.clamp(holdElapsed / HoldDurationSeconds, 0, 1)
    HoldProgressFill.Size = UDim2.new(progress, 0, 1, 0)

    if progress >= 1 then
        holdCompleted = true
        holdActive = false
        holdInput = nil
        local copied = CopyToClipboard(InviteLinkText)
        ShowCopyFeedback(copied)
    end
end))

-- Equal top/bottom/gap spacing for confirmation dialog buttons (matched to reference screenshot)
local ConfirmButtonHeight = 36
local ConfirmButtonGap = 16
local ConfirmVerticalSpacing = 14
local ConfirmPromptHeight = 52
local ConfirmContentHeight = ConfirmPromptHeight + ConfirmVerticalSpacing + ConfirmButtonHeight

local ConfirmOverlay = Instance.new("Frame")
ConfirmOverlay.Name = "ConfirmOverlay"
ConfirmOverlay.Size = UDim2.new(1, 0, 1, -MinimizedHeight)
ConfirmOverlay.Position = UDim2.new(0, 0, 0, MinimizedHeight)
ConfirmOverlay.BackgroundColor3 = Color3.fromRGB(16, 18, 22)
ConfirmOverlay.BorderSizePixel = 0
ConfirmOverlay.Active = true
ConfirmOverlay.Visible = false
ConfirmOverlay.ZIndex = 10
ConfirmOverlay.Parent = MainFrame

local ConfirmCorner = Instance.new("UICorner")
ConfirmCorner.CornerRadius = UDim.new(0, 8)
ConfirmCorner.Parent = ConfirmOverlay

local ConfirmContentGroup = Instance.new("Frame")
ConfirmContentGroup.Name = "ConfirmContentGroup"
ConfirmContentGroup.Size = UDim2.new(1, -24, 0, ConfirmContentHeight)
ConfirmContentGroup.Position = UDim2.new(0.5, 0, 0.5, 0)
ConfirmContentGroup.AnchorPoint = Vector2.new(0.5, 0.5)
ConfirmContentGroup.BackgroundTransparency = 1
ConfirmContentGroup.ZIndex = 11
ConfirmContentGroup.Parent = ConfirmOverlay

local ConfirmPromptGroup = Instance.new("Frame")
ConfirmPromptGroup.Name = "ConfirmPromptGroup"
ConfirmPromptGroup.Size = UDim2.new(1, 0, 0, ConfirmPromptHeight)
ConfirmPromptGroup.Position = UDim2.new(0, 0, 0, 0)
ConfirmPromptGroup.BackgroundTransparency = 1
ConfirmPromptGroup.ZIndex = 11
ConfirmPromptGroup.Parent = ConfirmContentGroup

local ConfirmTitle = Instance.new("TextLabel")
ConfirmTitle.Name = "ConfirmTitle"
ConfirmTitle.Size = UDim2.new(1, 0, 0, 24)
ConfirmTitle.Position = UDim2.new(0, 0, 0, 0)
ConfirmTitle.BackgroundTransparency = 1
ConfirmTitle.Text = "Are u sure?"
ConfirmTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
ConfirmTitle.TextSize = 16
ConfirmTitle.Font = Enum.Font.GothamBold
ConfirmTitle.TextXAlignment = Enum.TextXAlignment.Center
ConfirmTitle.TextYAlignment = Enum.TextYAlignment.Center
ConfirmTitle.ZIndex = 12
ConfirmTitle.Parent = ConfirmPromptGroup

local ConfirmText = Instance.new("TextLabel")
ConfirmText.Name = "ConfirmText"
ConfirmText.Size = UDim2.new(1, 0, 0, 24)
ConfirmText.Position = UDim2.new(0, 0, 0, 26)
ConfirmText.BackgroundTransparency = 1
ConfirmText.Text = "Do u want to destroy interface"
ConfirmText.TextColor3 = Color3.fromRGB(205, 210, 220)
ConfirmText.TextSize = 13
ConfirmText.Font = Enum.Font.GothamMedium
ConfirmText.TextXAlignment = Enum.TextXAlignment.Center
ConfirmText.TextYAlignment = Enum.TextYAlignment.Center
ConfirmText.TextTruncate = Enum.TextTruncate.AtEnd
ConfirmText.ZIndex = 12
ConfirmText.Parent = ConfirmPromptGroup

local ConfirmButtonsRow = Instance.new("Frame")
ConfirmButtonsRow.Name = "ConfirmButtonsRow"
ConfirmButtonsRow.Size = UDim2.new(1, 0, 0, ConfirmButtonHeight)
ConfirmButtonsRow.Position = UDim2.new(0, 0, 0, ConfirmPromptHeight + ConfirmVerticalSpacing)
ConfirmButtonsRow.BackgroundTransparency = 1
ConfirmButtonsRow.ZIndex = 11
ConfirmButtonsRow.Parent = ConfirmContentGroup

local YesButton = Instance.new("TextButton")
YesButton.Name = "YesButton"
YesButton.Size = UDim2.new(0.5, -math.floor(ConfirmButtonGap / 2), 1, 0)
YesButton.Position = UDim2.new(0, 0, 0, 0)
YesButton.BackgroundColor3 = Color3.fromRGB(210, 40, 48)
YesButton.BorderSizePixel = 0
YesButton.Text = "Yes"
YesButton.TextColor3 = Color3.fromRGB(255, 255, 255)
YesButton.TextSize = 14
YesButton.Font = Enum.Font.GothamBold
YesButton.ZIndex = 12
YesButton.Parent = ConfirmButtonsRow

local YesCorner = Instance.new("UICorner")
YesCorner.CornerRadius = UDim.new(0, 6)
YesCorner.Parent = YesButton

local NoButton = Instance.new("TextButton")
NoButton.Name = "NoButton"
NoButton.Size = UDim2.new(0.5, -math.floor(ConfirmButtonGap / 2), 1, 0)
NoButton.Position = UDim2.new(0.5, math.ceil(ConfirmButtonGap / 2), 0, 0)
NoButton.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
NoButton.BorderSizePixel = 0
NoButton.Text = "No"
NoButton.TextColor3 = Color3.fromRGB(245, 245, 245)
NoButton.TextSize = 14
NoButton.Font = Enum.Font.GothamBold
NoButton.ZIndex = 12
NoButton.Parent = ConfirmButtonsRow

local NoStroke = Instance.new("UIStroke")
NoStroke.Color = Color3.fromRGB(70, 74, 84)
NoStroke.Thickness = 1
NoStroke.Parent = NoButton

local NoCorner = Instance.new("UICorner")
NoCorner.CornerRadius = UDim.new(0, 6)
NoCorner.Parent = NoButton

local SharedDragEngine = {
    Active = false,
    TargetFrame = nil,
    ActiveInput = nil,
    IsTouch = false,
    DragStartPos = Vector2.zero,
    LatestPointerPos = Vector2.zero,
    FrameStartScaleX = 0,
    FrameStartOffsetX = 0,
    FrameStartScaleY = 0,
    FrameStartOffsetY = 0,
    TargetOffsetX = 0,
    TargetOffsetY = 0,
    LastRawX = 0,
    LastRawY = 0,
    VelocityX = 0,
    VelocityY = 0,
    InteractiveControls = {}
}

local function RegisterInteractiveControl(guiObject)
    if guiObject then
        SharedDragEngine.InteractiveControls[guiObject] = true
    end
end

RegisterInteractiveControl(MinimizeButton)
RegisterInteractiveControl(CloseConfirmButton)
RegisterInteractiveControl(SubtitleTrigger)
RegisterInteractiveControl(YesButton)
RegisterInteractiveControl(NoButton)

local function IsBlockedInteractiveObject(guiObject)
    local current = guiObject
    while current and current ~= MainFrame do
        if SharedDragEngine.InteractiveControls[current] then
            return true
        end
        if current:IsA("TextButton") or current:IsA("ImageButton") or current:IsA("TextBox") then
            if current.Name ~= "Track" then
                return true
            end
        end
        current = current.Parent
    end
    return false
end

local function GetViewportSizeSafe()
    local camera = workspace.CurrentCamera
    if camera and camera.ViewportSize.X > 0 and camera.ViewportSize.Y > 0 then
        return camera.ViewportSize
    end
    local guiService = game:GetService("GuiService")
    local insetMin, insetMax = guiService:GetGuiInset()
    return Vector2.new(1920, 1080) - (insetMax - insetMin)
end

local function ClampOffsetsToViewport(frame, scaleX, rawOffsetX, scaleY, rawOffsetY)
    local viewport = GetViewportSizeSafe()
    local frameW = math.max(frame.AbsoluteSize.X, 1)
    local frameH = math.max(frame.AbsoluteSize.Y, 1)

    local minX = -viewport.X * scaleX
    local maxX = viewport.X * (1 - scaleX) - frameW
    local minY = -viewport.Y * scaleY
    local maxY = viewport.Y * (1 - scaleY) - frameH

    if maxX < minX then
        maxX = minX
    end
    if maxY < minY then
        maxY = minY
    end

    return math.clamp(rawOffsetX, minX, maxX), math.clamp(rawOffsetY, minY, maxY)
end

local function HasInteractiveObjectAtScreenPoint(screenPos, sourceGuiObject)
    if sourceGuiObject and IsBlockedInteractiveObject(sourceGuiObject) then
        return true
    end

    local targetsToQuery = {}
    if ScreenGui and ScreenGui.Parent then
        table.insert(targetsToQuery, ScreenGui)
    end
    local playerGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if playerGui then
        table.insert(targetsToQuery, playerGui)
    end

    for _, container in ipairs(targetsToQuery) do
        local ok, guisAtPoint = pcall(function()
            return container:GetGuiObjectsAtPosition(screenPos.X, screenPos.Y)
        end)
        if ok and type(guisAtPoint) == "table" then
            for _, obj in ipairs(guisAtPoint) do
                if obj and (obj == MainFrame or obj:IsDescendantOf(MainFrame)) then
                    if IsBlockedInteractiveObject(obj) then
                        return true
                    end
                end
            end
        end
    end

    return false
end

local function ExtractPointerPosition(input)
    if not input then
        return SharedDragEngine.LatestPointerPos
    end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.MouseButton1 then
        local mouseLoc = UserInputService:GetMouseLocation()
        if ScreenGui and ScreenGui.IgnoreGuiInset then
            return Vector2.new(mouseLoc.X, mouseLoc.Y)
        end
        return Vector2.new(input.Position.X, input.Position.Y)
    end
    return Vector2.new(input.Position.X, input.Position.Y)
end

local function StepDragTarget(pointerPos)
    if not SharedDragEngine.Active or not SharedDragEngine.TargetFrame then
        return
    end
    local deltaX = pointerPos.X - SharedDragEngine.DragStartPos.X
    local deltaY = pointerPos.Y - SharedDragEngine.DragStartPos.Y
    local clampedX, clampedY = ClampOffsetsToViewport(
        SharedDragEngine.TargetFrame,
        SharedDragEngine.FrameStartScaleX,
        SharedDragEngine.FrameStartOffsetX + deltaX,
        SharedDragEngine.FrameStartScaleY,
        SharedDragEngine.FrameStartOffsetY + deltaY
    )
    SharedDragEngine.TargetOffsetX = clampedX
    SharedDragEngine.TargetOffsetY = clampedY
end

local function BeginSharedDrag(input, sourceGuiObject, targetFrame)
    if Controller.Destroyed or SharedDragEngine.Active or not targetFrame then
        return
    end

    local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
    local isTouch = input.UserInputType == Enum.UserInputType.Touch
    if not isMouse and not isTouch then
        return
    end

    local startPos = ExtractPointerPosition(input)
    if HasInteractiveObjectAtScreenPoint(startPos, sourceGuiObject) then
        return
    end

    SharedDragEngine.Active = true
    SharedDragEngine.TargetFrame = targetFrame
    SharedDragEngine.ActiveInput = input
    SharedDragEngine.IsTouch = isTouch
    SharedDragEngine.DragStartPos = startPos
    SharedDragEngine.LatestPointerPos = startPos
    SharedDragEngine.FrameStartScaleX = targetFrame.Position.X.Scale
    SharedDragEngine.FrameStartOffsetX = targetFrame.Position.X.Offset
    SharedDragEngine.FrameStartScaleY = targetFrame.Position.Y.Scale
    SharedDragEngine.FrameStartOffsetY = targetFrame.Position.Y.Offset
    SharedDragEngine.TargetOffsetX = SharedDragEngine.FrameStartOffsetX
    SharedDragEngine.TargetOffsetY = SharedDragEngine.FrameStartOffsetY
    SharedDragEngine.LastRawX = SharedDragEngine.FrameStartOffsetX
    SharedDragEngine.LastRawY = SharedDragEngine.FrameStartOffsetY
    SharedDragEngine.VelocityX = 0
    SharedDragEngine.VelocityY = 0
end

local function EndSharedDrag(finalInput)
    if not SharedDragEngine.Active then
        return
    end

    local targetFrame = SharedDragEngine.TargetFrame
    if finalInput then
        SharedDragEngine.LatestPointerPos = ExtractPointerPosition(finalInput)
    end
    StepDragTarget(SharedDragEngine.LatestPointerPos)

    if targetFrame and targetFrame.Parent then
        local finalX, finalY = ClampOffsetsToViewport(
            targetFrame,
            SharedDragEngine.FrameStartScaleX,
            math.round(SharedDragEngine.TargetOffsetX),
            SharedDragEngine.FrameStartScaleY,
            math.round(SharedDragEngine.TargetOffsetY)
        )
        targetFrame.Position = UDim2.new(
            SharedDragEngine.FrameStartScaleX,
            finalX,
            SharedDragEngine.FrameStartScaleY,
            finalY
        )
    end

    SharedDragEngine.Active = false
    SharedDragEngine.TargetFrame = nil
    SharedDragEngine.ActiveInput = nil
    SharedDragEngine.IsTouch = false
    SharedDragEngine.VelocityX = 0
    SharedDragEngine.VelocityY = 0
end

local function AttachUniversalDragZone(handleObject, targetFrame)
    handleObject.Active = true
    TrackConnection(handleObject.InputBegan:Connect(function(input)
        BeginSharedDrag(input, handleObject, targetFrame)
    end))
end

AttachUniversalDragZone(TopBar, MainFrame)
AttachUniversalDragZone(TitleLabel, MainFrame)
AttachUniversalDragZone(SubtitleLabel, MainFrame)
AttachUniversalDragZone(BodyHolder, MainFrame)
AttachUniversalDragZone(SubtitleBanner, MainFrame)
AttachUniversalDragZone(ConfirmOverlay, MainFrame)
AttachUniversalDragZone(ConfirmContentGroup, MainFrame)
AttachUniversalDragZone(ConfirmPromptGroup, MainFrame)
AttachUniversalDragZone(ConfirmTitle, MainFrame)
AttachUniversalDragZone(ConfirmText, MainFrame)
AttachUniversalDragZone(ConfirmButtonsRow, MainFrame)

TrackConnection(UserInputService.InputChanged:Connect(function(input)
    if Controller.Destroyed or not SharedDragEngine.Active then
        return
    end

    if SharedDragEngine.IsTouch then
        if input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        if SharedDragEngine.ActiveInput and input ~= SharedDragEngine.ActiveInput then
            return
        end
    else
        if input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
    end

    SharedDragEngine.LatestPointerPos = ExtractPointerPosition(input)
    StepDragTarget(SharedDragEngine.LatestPointerPos)
end))

TrackConnection(UserInputService.InputEnded:Connect(function(input)
    if not SharedDragEngine.Active then
        return
    end

    if SharedDragEngine.IsTouch then
        if input.UserInputType == Enum.UserInputType.Touch then
            if not SharedDragEngine.ActiveInput or input == SharedDragEngine.ActiveInput then
                EndSharedDrag(input)
            end
        end
    else
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            EndSharedDrag(input)
        end
    end
end))

TrackConnection(UserInputService.TouchEnded:Connect(function(touchInput)
    if SharedDragEngine.Active and SharedDragEngine.IsTouch then
        if not SharedDragEngine.ActiveInput or touchInput == SharedDragEngine.ActiveInput then
            EndSharedDrag(touchInput)
        end
    end
end))

TrackConnection(UserInputService.WindowFocusReleased:Connect(function()
    if SharedDragEngine.Active then
        EndSharedDrag(nil)
    end
end))

TrackConnection(RunService.RenderStepped:Connect(function(dt)
    if Controller.Destroyed or not SharedDragEngine.Active or not SharedDragEngine.TargetFrame then
        return
    end

    local frame = SharedDragEngine.TargetFrame
    if not frame.Parent then
        EndSharedDrag(nil)
        return
    end

    StepDragTarget(SharedDragEngine.LatestPointerPos)

    local clampedDt = math.clamp(dt or 0.016, 0.001, 0.05)
    local currentX = frame.Position.X.Offset
    local currentY = frame.Position.Y.Offset

    local rawDeltaX = SharedDragEngine.TargetOffsetX - SharedDragEngine.LastRawX
    local rawDeltaY = SharedDragEngine.TargetOffsetY - SharedDragEngine.LastRawY
    SharedDragEngine.LastRawX = SharedDragEngine.TargetOffsetX
    SharedDragEngine.LastRawY = SharedDragEngine.TargetOffsetY

    local instVelX = rawDeltaX / clampedDt
    local instVelY = rawDeltaY / clampedDt
    local velBlend = 1 - math.exp(-24 * clampedDt)
    SharedDragEngine.VelocityX += (instVelX - SharedDragEngine.VelocityX) * velBlend
    SharedDragEngine.VelocityY += (instVelY - SharedDragEngine.VelocityY) * velBlend

    local speed = math.sqrt(SharedDragEngine.VelocityX ^ 2 + SharedDragEngine.VelocityY ^ 2)
    local baseStiffness = SharedDragEngine.IsTouch and 52 or 44
    local dynamicStiffness = baseStiffness + math.clamp(speed * 0.012, 0, 28)
    local alpha = 1 - math.exp(-dynamicStiffness * clampedDt)

    local nextX = currentX + (SharedDragEngine.TargetOffsetX - currentX) * alpha
    local nextY = currentY + (SharedDragEngine.TargetOffsetY - currentY) * alpha

    if math.abs(SharedDragEngine.TargetOffsetX - nextX) < 0.15 then
        nextX = SharedDragEngine.TargetOffsetX
    end
    if math.abs(SharedDragEngine.TargetOffsetY - nextY) < 0.15 then
        nextY = SharedDragEngine.TargetOffsetY
    end

    local safeX, safeY = ClampOffsetsToViewport(
        frame,
        SharedDragEngine.FrameStartScaleX,
        nextX,
        SharedDragEngine.FrameStartScaleY,
        nextY
    )

    frame.Position = UDim2.new(SharedDragEngine.FrameStartScaleX, safeX, SharedDragEngine.FrameStartScaleY, safeY)
end))

local function createslidebtn(parent, labelText, yOffset, minVal, maxVal, defaultVal, onChanged)
    local Container = Instance.new("Frame")
    Container.Name = "Slider_" .. labelText:gsub("%s+", "")
    Container.Size = UDim2.new(1, 0, 0, 56)
    Container.Position = UDim2.new(0, 0, 0, yOffset)
    Container.BackgroundColor3 = Color3.fromRGB(27, 30, 37)
    Container.BorderSizePixel = 0
    Container.Active = true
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

    RegisterInteractiveControl(Track)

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
    local activeSliderInput = nil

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
        local pointerX = (input and input.UserInputType == Enum.UserInputType.MouseMovement)
            and UserInputService:GetMouseLocation().X
            or input.Position.X
        local alpha = math.clamp((pointerX - absPos) / absSize, 0, 1)
        SetValue(minVal + alpha * (maxVal - minVal))
    end

    TrackConnection(Track.InputBegan:Connect(function(input)
        if dragging or SharedDragEngine.Active then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            activeSliderInput = input
            UpdateFromInput(input)
        end
    end))

    TrackConnection(UserInputService.InputEnded:Connect(function(input)
        if not dragging then return end
        if activeSliderInput and input == activeSliderInput then
            dragging = false
            activeSliderInput = nil
        elseif not activeSliderInput and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            activeSliderInput = nil
        end
    end))

    TrackConnection(UserInputService.TouchEnded:Connect(function(touchInput)
        if dragging and activeSliderInput and touchInput == activeSliderInput then
            dragging = false
            activeSliderInput = nil
        end
    end))

    TrackConnection(UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if activeSliderInput and activeSliderInput.UserInputType == Enum.UserInputType.Touch then
            if input.UserInputType ~= Enum.UserInputType.Touch or input ~= activeSliderInput then
                return
            end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        UpdateFromInput(input)
    end))

    AttachUniversalDragZone(Container, MainFrame)
    AttachUniversalDragZone(Label, MainFrame)
    AttachUniversalDragZone(ValueLabel, MainFrame)

    SetValue(defaultVal)

    return {
        Container = Container,
        SetValue = SetValue
    }
end

local function createbtn(parent, labelText, yOffset, initialState, onToggle)
    local Button = Instance.new("TextButton")
    Button.Name = "Toggle_" .. labelText:gsub("%s+", "")
    Button.Size = UDim2.new(1, 0, 0, 44)
    Button.Position = UDim2.new(0, 0, 0, yOffset)
    Button.BorderSizePixel = 0
    Button.TextSize = 14
    Button.Font = Enum.Font.GothamBold
    Button.AutoButtonColor = false
    Button.Parent = parent

    RegisterInteractiveControl(Button)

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

local DelaySlider = createslidebtn(BodyHolder, "Fast Attack Delay", 28, 0.00, 1.00, 0.00, function(val)
    SyncDelay(val)
end)

local FastAttackToggle = createbtn(BodyHolder, "Fast Attack", 90, false, function(enabled)
    if enabled then
        StartFastAttack()
    else
        StopFastAttack()
    end
end)

local isMinimized = false
TrackConnection(MinimizeButton.MouseButton1Click:Connect(function()
    if Controller.Destroyed then return end
    CancelHoldState()
    EndSharedDrag(nil)
    isMinimized = not isMinimized
    if isMinimized then
        ConfirmOverlay.Visible = false
        BodyHolder.Visible = false
        MainFrame.Size = UDim2.new(0, 320, 0, MinimizedHeight)
    else
        BodyHolder.Visible = true
        MainFrame.Size = UDim2.new(0, 320, 0, ExpandedHeight)
    end
    local clampedX, clampedY = ClampOffsetsToViewport(
        MainFrame,
        MainFrame.Position.X.Scale,
        MainFrame.Position.X.Offset,
        MainFrame.Position.Y.Scale,
        MainFrame.Position.Y.Offset
    )
    MainFrame.Position = UDim2.new(MainFrame.Position.X.Scale, clampedX, MainFrame.Position.Y.Scale, clampedY)
end))

TrackConnection(CloseConfirmButton.MouseButton1Click:Connect(function()
    if Controller.Destroyed then return end
    CancelHoldState()
    EndSharedDrag(nil)
    if isMinimized then
        isMinimized = false
        BodyHolder.Visible = true
        MainFrame.Size = UDim2.new(0, 320, 0, ExpandedHeight)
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

    CancelHoldState()
    EndSharedDrag(nil)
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
