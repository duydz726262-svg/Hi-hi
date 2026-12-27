-- ============================================================
-- DZ CLIENT - MEME SEA FARMER (AUTO + JSON CONFIG + HOP <12)
-- UI: Flat 2D Professional Dark Theme (Compact Mobile)
-- ============================================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local OtherEvent = ReplicatedStorage:WaitForChild("OtherEvent")
local SkillEventsFolder = OtherEvent:WaitForChild("SkillEvents")
local MainEvents = OtherEvent:WaitForChild("MainEvents")
local HitboxRemote = SkillEventsFolder:WaitForChild("Server_Hitbox")
local SkillRemote = SkillEventsFolder:WaitForChild("Server_Skills")
local AbilityRemote = MainEvents:WaitForChild("Ability")
local TeamChoose = MainEvents:WaitForChild("TeamChoose")
local PlayerDummy = workspace:WaitForChild("PlayerDummy")
local PlayerData = LocalPlayer:WaitForChild("PlayerData", 30)

-- ================== CONFIG ==================
local baseLoop = -8999999999
local hitboxPerHold = 15
local spamDelay = 0.01
local maxDistance = 1000
local TP_HEIGHT = 30
local RISE_SPEED = 100
local RISE_DURATION = 2
local TP_HOLD_TIME = 3
local MAX_SERVER_PLAYERS = 12

local LOGO_URL = "https://raw.githubusercontent.com/DUY7102010/DZhub/refs/heads/main/1791600141157.png"
local LOGO_CACHE = "DZ_logo_cache.png"
local DISPLAY_NAME = "Auto Bounty Meme Sea"

local RELOAD_URL = "https://raw.githubusercontent.com/duydz726262-svg/Hi-hi/refs/heads/main/Javsjxbskssnsk.luau"
-- ============================================

local CONFIG_PATH = "DZ_Config.json"
local selectedTeam = "Floppa"

local function loadConfig()
    local ok, data = pcall(function()
        if isfile and isfile(CONFIG_PATH) then
            local raw = readfile(CONFIG_PATH)
            if raw and #raw > 0 then
                return HttpService:JSONDecode(raw)
            end
        end
        return nil
    end)
    if ok and data and type(data) == "table" and data.Team then
        selectedTeam = data.Team
    end
end

local function saveConfig()
    pcall(function()
        if writefile then
            writefile(CONFIG_PATH, HttpService:JSONEncode({ Team = selectedTeam }))
        end
    end)
end

loadConfig()

local state = {
    spamPlayer = false,
    currentTarget = nil,
    running = true,
    teleCurrent = 0,
    teleTotal = 0,
    teleportLock = false,
    teleportTarget = nil,
    teleportConn = nil,
}

local function log(m) print("[DZ] " .. tostring(m)) end

local function makeVector(pos)
    if vector and vector.create then
        return vector.create(pos.X, pos.Y, pos.Z)
    end
    return Vector3.new(pos.X, pos.Y, pos.Z)
end

-- ================== NUMBER FORMAT ==================
local function formatNumber(n)
    if typeof(n) ~= "number" then return tostring(n or "?") end
    local absN = math.abs(n)
    if absN >= 1000000 then
        return string.format("%.1fm", n / 1000000)
    elseif absN >= 1000 then
        local v = n / 1000
        if math.floor(v) == v then
            return string.format("%dk", v)
        else
            return string.format("%.1fk", v)
        end
    else
        return tostring(math.floor(n))
    end
end

local function getNumberValue(inst)
    if not inst then return nil end
    if inst:IsA("ValueBase") then
        local ok, v = pcall(function() return inst.Value end)
        if ok and typeof(v) == "number" then return v end
    end
    return nil
end

local function getBounty() return getNumberValue(PlayerData:FindFirstChild("Bounty")) end
local function getHonor() return getNumberValue(PlayerData:FindFirstChild("Honor")) end

local function isInGame()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local lg = PlayerGui:FindFirstChild("LoadingGui")
    local loader = PlayerDummy:FindFirstChild("Loader")
    return hrp ~= nil and (not lg or not lg.Enabled) and loader == nil
end

-- ================== STEPS ==================
local function step1_waitMenu()
    log("Waiting for menu...")
    local t = 0
    while t < 60 do
        if not state.running then return false end
        if LocalPlayer:GetAttribute("LoadedData") then
            local lg = PlayerGui:FindFirstChild("LoadingGui")
            local pb = lg and lg:FindFirstChild("PlayBackground")
            local play = pb and pb:FindFirstChild("Play")
            if lg and lg.Enabled and play and play.Visible then return true end
        end
        task.wait(0.5); t += 0.5
    end
    return false
end

local function step2_chooseTeam()
    local lastTeam = PlayerData:FindFirstChild("LastTeam")
    local teamVal = lastTeam and lastTeam:IsA("ValueBase") and lastTeam.Value or nil
    log("LastTeam = " .. tostring(teamVal) .. " | selected = " .. selectedTeam)
    if teamVal ~= selectedTeam then
        pcall(function() TeamChoose:FireServer(selectedTeam) end)
        task.wait(0.4)
    end
    return true
end

local function step3_pressPlay()
    if typeof(firesignal) ~= "function" then return false end
    local ok = pcall(function()
        local b = PlayerGui.LoadingGui.PlayBackground.Play
        firesignal(b.Activated)
    end)
    log("firesignal = " .. tostring(ok))
    return ok
end

local function step4_waitInGame()
    local t = 0
    while t < 20 do
        if not state.running then return false end
        if isInGame() then return true end
        task.wait(0.3); t += 0.3
    end
    return false
end

local function step5_waitAndAura()
    task.wait(3)
    if not state.running then return false end
    pcall(function() AbilityRemote:InvokeServer("Aura") end)
    return true
end

local function step6_riseAndPinCam()
    local camera = workspace.CurrentCamera
    local camCFrame = camera.CFrame
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame = camCFrame

    local camConn
    camConn = RunService.RenderStepped:Connect(function()
        if camera and camera.Parent then
            camera.CameraType = Enum.CameraType.Scriptable
            camera.CFrame = camCFrame
        end
    end)

    state.spamPlayer = true

    local character = LocalPlayer.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false, camConn end

    local startPos = hrp.Position
    local startTime = tick()
    local targetHeight = RISE_SPEED * RISE_DURATION

    local conn
    conn = RunService.Heartbeat:Connect(function()
        if not hrp or not hrp.Parent then conn:Disconnect(); return end
        local elapsed = tick() - startTime
        if elapsed >= RISE_DURATION then conn:Disconnect(); return end
        local newY = startPos.Y + (targetHeight * (elapsed / RISE_DURATION))
        hrp.CFrame = CFrame.new(startPos.X, newY, startPos.Z)
    end)

    task.wait(RISE_DURATION)
    if conn then conn:Disconnect() end
    return true, camConn
end

local function getTargetPlayerModel()
    local character = LocalPlayer.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    local referencePos = hrp and hrp.Position or Vector3.zero
    local bestTarget, bestPos = nil, nil
    local shortestDistance = maxDistance

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            if char then
                local humanoid = char:FindFirstChildOfClass("Humanoid")
                if humanoid and humanoid.Health > 0 then
                    local part = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
                    if part then
                        local dist = (part.Position - referencePos).Magnitude
                        if dist < shortestDistance then
                            shortestDistance = dist
                            bestTarget = char
                            bestPos = part.Position
                        end
                    end
                end
            end
        end
    end
    return bestTarget, bestPos
end

local function fireSkillState(stateName, targetVec)
    local character = LocalPlayer.Character
    if not character then return end
    SkillRemote:FireServer(character, "Popcat", "Z", stateName, { Mouse_Position = targetVec })
end

local function fireHitbox(targetModel, targetVec, rootVec, loopValue)
    HitboxRemote:FireServer(targetModel, "Popcat", "Z", {
        Skill_Type = "Enemy_Effect",
        Loop = loopValue,
        Mouse_Position = targetVec,
        Moving_Speed = 250,
        Weapon_Effect = true,
        RootPart_Position = rootVec
    })
end

local currentLoop = baseLoop

local function attack(targetModel, targetPos)
    local character = LocalPlayer.Character
    local hrp = character and character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local targetVec = makeVector(targetPos)
    local rootVec = makeVector(hrp.Position)

    fireSkillState("Hold", targetVec)
    for i = 1, hitboxPerHold do
        fireHitbox(targetModel, targetVec, rootVec, currentLoop)
        currentLoop = currentLoop + 1
    end
    fireSkillState("Release", targetVec)
end

task.spawn(function()
    while state.running do
        if state.spamPlayer then
            local targetModel, targetPos = getTargetPlayerModel()
            if targetModel and targetPos then
                state.currentTarget = targetModel
                attack(targetModel, targetPos)
            end
            task.wait(spamDelay)
        else
            task.wait(0.1)
        end
    end
end)

-- ================== TELEPORT LOCK ==================
local function stopTeleportLock()
    if state.teleportConn then
        state.teleportConn:Disconnect()
        state.teleportConn = nil
    end
    state.teleportLock = false
    state.teleportTarget = nil
end

local function startTeleportLock(targetPlr)
    stopTeleportLock()
    state.teleportLock = true
    state.teleportTarget = targetPlr

    state.teleportConn = RunService.Heartbeat:Connect(function()
        if not state.teleportLock or not state.teleportTarget then return end
        local myChar = LocalPlayer.Character
        local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local targetChar = state.teleportTarget.Character
        local targetHrp = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")

        if not myHrp or not targetHrp or not targetHum or targetHum.Health <= 0 then
            stopTeleportLock()
            return
        end

        local myHum = myChar:FindFirstChildOfClass("Humanoid")
        if myHum then
            myHum.PlatformStand = true
            myHum.AutoRotate = false
        end

        local lockPos = targetHrp.Position + Vector3.new(0, TP_HEIGHT, 0)
        myHrp.CFrame = CFrame.new(lockPos)
        myHrp.AssemblyLinearVelocity = Vector3.zero
        myHrp.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function step7_teleSnapshot()
    local snapshot = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then table.insert(snapshot, plr) end
    end

    state.teleTotal = #snapshot
    state.teleCurrent = 0
    log("Teleporting to: " .. #snapshot .. " player(s)")
    if #snapshot == 0 then return true end

    for idx, plr in ipairs(snapshot) do
        if not state.running then break end
        state.teleCurrent = idx
        local char = plr.Character
        local humanoid = char and char:FindFirstChildOfClass("Humanoid")
        if char and humanoid and humanoid.Health > 0 then
            startTeleportLock(plr)
            local startTime = tick()
            while tick() - startTime < TP_HOLD_TIME do
                if not state.running then break end
                local tc = plr.Character
                local th = tc and tc:FindFirstChild("HumanoidRootPart")
                local thum = tc and tc:FindFirstChildOfClass("Humanoid")
                if not th or not thum or thum.Health <= 0 then break end
                task.wait(0.05)
            end
            stopTeleportLock()
        end
    end
    stopTeleportLock()
    return true
end

local function step8_hopServer()
    log("Hopping server (<12 players, most populated)...")
    local function findTarget()
        local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
        local ok, res = pcall(function()
            return HttpService:JSONDecode(game:HttpGet(url))
        end)
        if not ok or not res or not res.data then return nil end
        local bestId, bestCount = nil, -1
        for _, srv in ipairs(res.data) do
            if type(srv) == "table" and srv.id and srv.id ~= game.JobId then
                local playing = srv.playing or 0
                local maxPlayers = srv.maxPlayers or 99
                if playing < MAX_SERVER_PLAYERS and playing < maxPlayers and playing > bestCount then
                    bestCount = playing
                    bestId = srv.id
                end
            end
        end
        return bestId, bestCount
    end

    task.spawn(function()
        while state.running do
            local targetId, count = findTarget()
            if targetId then
                log("Hopping to " .. targetId .. " (" .. count .. " players)")
                pcall(function()
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, targetId, LocalPlayer)
                end)
                task.wait(2)
            else
                task.wait(1.5)
            end
        end
    end)
end

local function autoFlow()
    local camConn
    if not isInGame() then
        if not step1_waitMenu() then return end
        if not state.running then return end
        step2_chooseTeam()
        if not state.running then return end
        if not step3_pressPlay() then return end
        if not state.running then return end
        if not step4_waitInGame() then return end
    end
    if not step5_waitAndAura() then return end
    if not state.running then return end
    local ok6, conn6 = step6_riseAndPinCam()
    camConn = conn6
    if not ok6 then return end
    if not state.running then return end
    step7_teleSnapshot()
    if camConn then camConn:Disconnect() end
    if not state.running then return end
    step8_hopServer()
end

-- ================== LOGO LOADER ==================
local logoAssetId = nil

local function getLogoAsset()
    if logoAssetId then return logoAssetId end
    local asset = nil

    pcall(function()
        if isfile and isfile(LOGO_CACHE) then
            if getcustomasset then
                asset = getcustomasset(LOGO_CACHE)
            elseif getsynasset then
                asset = getsynasset(LOGO_CACHE)
            end
        end
    end)

    if not asset then
        pcall(function()
            local data = game:HttpGet(LOGO_URL)
            if data and #data > 0 then
                if writefile then
                    writefile(LOGO_CACHE, data)
                end
                if getcustomasset then
                    asset = getcustomasset(LOGO_CACHE)
                elseif getsynasset then
                    asset = getsynasset(LOGO_CACHE)
                end
            end
        end)
    end

    if not asset then
        asset = LOGO_URL
    end

    logoAssetId = asset
    return asset
end

local function applyLogoToFrame(holder)
    local asset = getLogoAsset()
    if not asset then return end

    local img = Instance.new("ImageLabel")
    img.Name = "LogoImage"
    img.Size = UDim2.new(1, 0, 1, 0)
    img.BackgroundTransparency = 1
    img.BorderSizePixel = 0
    img.ScaleType = Enum.ScaleType.Crop
    img.Image = asset
    img.ZIndex = 2
    img.Parent = holder

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(1, 0)
    corner.Parent = img
end

-- ================== UI: COMPACT FLAT 2D ==================
local function createUI()
    local old = PlayerGui:FindFirstChild("DZ_UI")
    if old then old:Destroy() end

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "DZ_UI"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 10
    screenGui.IgnoreGuiInset = true
    screenGui.Parent = PlayerGui

    local COL_BG        = Color3.fromRGB(12, 12, 15)
    local COL_CARD      = Color3.fromRGB(20, 20, 26)
    local COL_CARD_2    = Color3.fromRGB(16, 16, 21)
    local COL_BORDER    = Color3.fromRGB(38, 38, 48)
    local COL_TEXT      = Color3.fromRGB(238, 238, 245)
    local COL_SUB       = Color3.fromRGB(140, 142, 160)
    local COL_DIM       = Color3.fromRGB(95, 98, 115)
    local COL_PINK      = Color3.fromRGB(245, 130, 175)
    local COL_PINK_DARK = Color3.fromRGB(60, 28, 42)
    local COL_ACCENT    = Color3.fromRGB(190, 130, 255)

    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 440, 0, 230)
    main.Position = UDim2.new(0.5, -220, 0.5, -115)
    main.BackgroundColor3 = COL_BG
    main.BackgroundTransparency = 0.04
    main.BorderSizePixel = 0
    main.Parent = screenGui

    local mainCorner = Instance.new("UICorner")
    mainCorner.CornerRadius = UDim.new(0, 14)
    mainCorner.Parent = main

    local mainStroke = Instance.new("UIStroke")
    mainStroke.Color = COL_BORDER
    mainStroke.Thickness = 1
    mainStroke.Transparency = 0.25
    mainStroke.Parent = main

    -- ===== TOP BAR =====
    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, 0, 0, 32)
    topBar.BackgroundTransparency = 1
    topBar.Parent = main

    local logoHolder = Instance.new("Frame")
    logoHolder.Size = UDim2.new(0, 18, 0, 18)
    logoHolder.Position = UDim2.new(0, 12, 0, 7)
    logoHolder.BackgroundColor3 = COL_CARD
    logoHolder.BorderSizePixel = 0
    logoHolder.ClipsDescendants = true
    logoHolder.Parent = topBar
    local lc = Instance.new("UICorner"); lc.CornerRadius = UDim.new(1, 0); lc.Parent = logoHolder
    local ls = Instance.new("UIStroke"); ls.Color = COL_PINK; ls.Thickness = 1; ls.Transparency = 0.4; ls.Parent = logoHolder
    applyLogoToFrame(logoHolder)

    local logoText = Instance.new("TextLabel")
    logoText.Size = UDim2.new(0, 90, 1, 0)
    logoText.Position = UDim2.new(0, 36, 0, 0)
    logoText.BackgroundTransparency = 1
    logoText.Text = "DZ Client"
    logoText.TextColor3 = COL_TEXT
    logoText.TextSize = 12
    logoText.Font = Enum.Font.GothamBold
    logoText.TextXAlignment = Enum.TextXAlignment.Left
    logoText.Parent = topBar

    local subText = Instance.new("TextLabel")
    subText.Size = UDim2.new(0, 120, 1, 0)
    subText.Position = UDim2.new(0, 98, 0, 0)
    subText.BackgroundTransparency = 1
    subText.Text = "Meme Sea"
    subText.TextColor3 = COL_DIM
    subText.TextSize = 10
    subText.Font = Enum.Font.Gotham
    subText.TextXAlignment = Enum.TextXAlignment.Left
    subText.Parent = topBar

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 22, 0, 22)
    closeBtn.Position = UDim2.new(1, -30, 0, 5)
    closeBtn.BackgroundColor3 = COL_CARD
    closeBtn.BorderSizePixel = 0
    closeBtn.Text = "X"
    closeBtn.TextColor3 = COL_SUB
    closeBtn.TextSize = 11
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.Parent = topBar
    local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 6); cc.Parent = closeBtn
    closeBtn.MouseButton1Click:Connect(function() screenGui:Destroy() end)

    -- ===== LEFT COLUMN =====
    local leftCol = Instance.new("Frame")
    leftCol.Size = UDim2.new(0, 150, 1, -42)
    leftCol.Position = UDim2.new(0, 12, 0, 36)
    leftCol.BackgroundColor3 = COL_CARD_2
    leftCol.BorderSizePixel = 0
    leftCol.Parent = main
    local lcC = Instance.new("UICorner"); lcC.CornerRadius = UDim.new(0, 10); lcC.Parent = leftCol

    local avatar = Instance.new("Frame")
    avatar.Size = UDim2.new(0, 92, 0, 92)
    avatar.Position = UDim2.new(0.5, -46, 0, 8)
    avatar.BackgroundColor3 = Color3.fromRGB(28, 26, 36)
    avatar.BorderSizePixel = 0
    avatar.ClipsDescendants = true
    avatar.Parent = leftCol
    local avC = Instance.new("UICorner"); avC.CornerRadius = UDim.new(0, 10); avC.Parent = avatar
    local avS = Instance.new("UIStroke"); avS.Color = COL_PINK; avS.Thickness = 1.2; avS.Transparency = 0.5; avS.Parent = avatar
    applyLogoToFrame(avatar)

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(1, -16, 0, 18)
    nameLabel.Position = UDim2.new(0, 8, 0, 104)
    nameLabel.BackgroundTransparency = 1
    nameLabel.Text = DISPLAY_NAME
    nameLabel.TextColor3 = COL_TEXT
    nameLabel.TextSize = 11
    nameLabel.Font = Enum.Font.GothamBold
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.TextScaled = true
    nameLabel.TextWrapped = false
    nameLabel.Parent = leftCol

    local statusRow = Instance.new("Frame")
    statusRow.Size = UDim2.new(1, -16, 0, 14)
    statusRow.Position = UDim2.new(0, 8, 0, 124)
    statusRow.BackgroundTransparency = 1
    statusRow.Parent = leftCol

    local statusDot = Instance.new("Frame")
    statusDot.Size = UDim2.new(0, 5, 0, 5)
    statusDot.Position = UDim2.new(0, 0, 0.5, -2.5)
    statusDot.BackgroundColor3 = COL_PINK
    statusDot.BorderSizePixel = 0
    statusDot.Parent = statusRow
    local sdC = Instance.new("UICorner"); sdC.CornerRadius = UDim.new(1, 0); sdC.Parent = statusDot

    local statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -10, 1, 0)
    statusLabel.Position = UDim2.new(0, 10, 0, 0)
    statusLabel.BackgroundTransparency = 1
    statusLabel.Text = "Running"
    statusLabel.TextColor3 = COL_SUB
    statusLabel.TextSize = 9
    statusLabel.Font = Enum.Font.Gotham
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.Parent = statusRow

    -- ===== BOUNTY + HONOR: 2 Ô RIÊNG BIỆT =====
    local statsBox = Instance.new("Frame")
    statsBox.Size = UDim2.new(1, -16, 0, 42)
    statsBox.Position = UDim2.new(0, 8, 0, 142)
    statsBox.BackgroundColor3 = COL_CARD
    statsBox.BorderSizePixel = 0
    statsBox.Parent = leftCol
    local sbC = Instance.new("UICorner"); sbC.CornerRadius = UDim.new(0, 6); sbC.Parent = statsBox

    local bountyCell = Instance.new("Frame")
    bountyCell.Size = UDim2.new(0.5, -1, 1, 0)
    bountyCell.BackgroundTransparency = 1
    bountyCell.Parent = statsBox

    local honorCell = Instance.new("Frame")
    honorCell.Size = UDim2.new(0.5, -1, 1, 0)
    honorCell.Position = UDim2.new(0.5, 1, 0, 0)
    honorCell.BackgroundTransparency = 1
    honorCell.Parent = statsBox

    local divider = Instance.new("Frame")
    divider.Size = UDim2.new(0, 1, 0, 26)
    divider.Position = UDim2.new(0.5, -0.5, 0.5, -13)
    divider.BackgroundColor3 = COL_BORDER
    divider.BackgroundTransparency = 0.3
    divider.BorderSizePixel = 0
    divider.Parent = statsBox

    local bountyLbl = Instance.new("TextLabel")
    bountyLbl.Size = UDim2.new(1, 0, 0, 12)
    bountyLbl.Position = UDim2.new(0, 6, 0, 4)
    bountyLbl.BackgroundTransparency = 1
    bountyLbl.Text = "Bounty"
    bountyLbl.TextColor3 = COL_DIM
    bountyLbl.TextSize = 8
    bountyLbl.Font = Enum.Font.Gotham
    bountyLbl.TextXAlignment = Enum.TextXAlignment.Left
    bountyLbl.Parent = bountyCell

    local bountyNum = Instance.new("TextLabel")
    bountyNum.Size = UDim2.new(1, -12, 0, 18)
    bountyNum.Position = UDim2.new(0, 6, 0, 18)
    bountyNum.BackgroundTransparency = 1
    bountyNum.Text = "-"
    bountyNum.TextColor3 = COL_TEXT
    bountyNum.TextSize = 13
    bountyNum.Font = Enum.Font.GothamBold
    bountyNum.TextXAlignment = Enum.TextXAlignment.Left
    bountyNum.TextScaled = true
    bountyNum.Parent = bountyCell

    local honorLbl = Instance.new("TextLabel")
    honorLbl.Size = UDim2.new(1, 0, 0, 12)
    honorLbl.Position = UDim2.new(0, 6, 0, 4)
    honorLbl.BackgroundTransparency = 1
    honorLbl.Text = "Honor"
    honorLbl.TextColor3 = COL_DIM
    honorLbl.TextSize = 8
    honorLbl.Font = Enum.Font.Gotham
    honorLbl.TextXAlignment = Enum.TextXAlignment.Left
    honorLbl.Parent = honorCell

    local honorNum = Instance.new("TextLabel")
    honorNum.Size = UDim2.new(1, -12, 0, 18)
    honorNum.Position = UDim2.new(0, 6, 0, 18)
    honorNum.BackgroundTransparency = 1
    honorNum.Text = "-"
    honorNum.TextColor3 = COL_TEXT
    honorNum.TextSize = 13
    honorNum.Font = Enum.Font.GothamBold
    honorNum.TextXAlignment = Enum.TextXAlignment.Left
    honorNum.TextScaled = true
    honorNum.Parent = honorCell

    -- ===== RIGHT COLUMN =====
    local rightCol = Instance.new("Frame")
    rightCol.Size = UDim2.new(1, -174, 1, -42)
    rightCol.Position = UDim2.new(0, 170, 0, 36)
    rightCol.BackgroundTransparency = 1
    rightCol.Parent = main

    local headerTitle = Instance.new("TextLabel")
    headerTitle.Size = UDim2.new(0, 120, 0, 22)
    headerTitle.Position = UDim2.new(0, 0, 0, 0)
    headerTitle.BackgroundTransparency = 1
    headerTitle.Text = "Dashboard"
    headerTitle.TextColor3 = COL_TEXT
    headerTitle.TextSize = 17
    headerTitle.Font = Enum.Font.GothamBold
    headerTitle.TextXAlignment = Enum.TextXAlignment.Left
    headerTitle.Parent = rightCol

    local modeBadge = Instance.new("Frame")
    modeBadge.Size = UDim2.new(0, 54, 0, 18)
    modeBadge.Position = UDim2.new(0, 102, 0, 2)
    modeBadge.BackgroundColor3 = COL_PINK_DARK
    modeBadge.BorderSizePixel = 0
    modeBadge.Parent = rightCol
    local mbC = Instance.new("UICorner"); mbC.CornerRadius = UDim.new(0, 5); mbC.Parent = modeBadge
    local mbT = Instance.new("TextLabel")
    mbT.Size = UDim2.new(1, 0, 1, 0)
    mbT.BackgroundTransparency = 1
    mbT.Text = "Auto"
    mbT.TextColor3 = COL_PINK
    mbT.TextSize = 9
    mbT.Font = Enum.Font.GothamBold
    mbT.Parent = modeBadge

    local progBg = Instance.new("Frame")
    progBg.Size = UDim2.new(1, 0, 0, 3)
    progBg.Position = UDim2.new(0, 0, 0, 28)
    progBg.BackgroundColor3 = COL_CARD
    progBg.BorderSizePixel = 0
    progBg.Parent = rightCol
    local pbC = Instance.new("UICorner"); pbC.CornerRadius = UDim.new(1, 0); pbC.Parent = progBg

    local progFill = Instance.new("Frame")
    progFill.Size = UDim2.new(0, 0, 1, 0)
    progFill.BackgroundColor3 = COL_PINK
    progFill.BorderSizePixel = 0
    progFill.Parent = progBg
    local pfC = Instance.new("UICorner"); pfC.CornerRadius = UDim.new(1, 0); pfC.Parent = progFill

    local function infoCard(xPos, title, valueDefault, subDefault)
        local card = Instance.new("Frame")
        card.Size = UDim2.new(0.5, -4, 0, 56)
        card.Position = UDim2.new(xPos, 0, 0, 38)
        card.BackgroundColor3 = COL_CARD
        card.BorderSizePixel = 0
        card.Parent = rightCol
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = card

        local t = Instance.new("TextLabel")
        t.Size = UDim2.new(1, -12, 0, 12)
        t.Position = UDim2.new(0, 8, 0, 6)
        t.BackgroundTransparency = 1
        t.Text = title
        t.TextColor3 = COL_DIM
        t.TextSize = 9
        t.Font = Enum.Font.Gotham
        t.TextXAlignment = Enum.TextXAlignment.Left
        t.Parent = card

        local v = Instance.new("TextLabel")
        v.Size = UDim2.new(1, -12, 0, 20)
        v.Position = UDim2.new(0, 8, 0, 18)
        v.BackgroundTransparency = 1
        v.Text = valueDefault
        v.TextColor3 = COL_TEXT
        v.TextSize = 15
        v.Font = Enum.Font.GothamBold
        v.TextXAlignment = Enum.TextXAlignment.Left
        v.Parent = card

        local s = Instance.new("TextLabel")
        s.Size = UDim2.new(1, -12, 0, 12)
        s.Position = UDim2.new(0, 8, 0, 40)
        s.BackgroundTransparency = 1
        s.Text = subDefault
        s.TextColor3 = COL_DIM
        s.TextSize = 8
        s.Font = Enum.Font.Gotham
        s.TextXAlignment = Enum.TextXAlignment.Left
        s.Parent = card

        return v, s, card
    end

    local teleValue, teleSub = infoCard(0, "Teleport", "-", "idle")
    local playerValue, playerSub = infoCard(0.5, "Players", "-", "in server")

    local bottomCard = Instance.new("Frame")
    bottomCard.Size = UDim2.new(1, 0, 0, 86)
    bottomCard.Position = UDim2.new(0, 0, 0, 100)
    bottomCard.BackgroundColor3 = COL_CARD
    bottomCard.BorderSizePixel = 0
    bottomCard.Parent = rightCol
    local bcC = Instance.new("UICorner"); bcC.CornerRadius = UDim.new(0, 8); bcC.Parent = bottomCard

    local teamTitle = Instance.new("TextLabel")
    teamTitle.Size = UDim2.new(1, -12, 0, 12)
    teamTitle.Position = UDim2.new(0, 8, 0, 6)
    teamTitle.BackgroundTransparency = 1
    teamTitle.Text = "Select Team"
    teamTitle.TextColor3 = COL_DIM
    teamTitle.TextSize = 9
    teamTitle.Font = Enum.Font.Gotham
    teamTitle.TextXAlignment = Enum.TextXAlignment.Left
    teamTitle.Parent = bottomCard

    local function makeTeamChip(text, xPos)
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 68, 0, 22)
        btn.Position = UDim2.new(0, xPos, 0, 20)
        btn.BackgroundColor3 = COL_CARD_2
        btn.BorderSizePixel = 0
        btn.Text = text
        btn.TextColor3 = COL_SUB
        btn.TextSize = 10
        btn.Font = Enum.Font.GothamBold
        btn.AutoButtonColor = false
        btn.Parent = bottomCard
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = btn
        local s = Instance.new("UIStroke"); s.Color = COL_BORDER; s.Thickness = 1; s.Parent = btn
        return btn, s
    end

    local floppaBtn, floppaS = makeTeamChip("Floppa", 8)
    local cheemsBtn, cheemsS = makeTeamChip("Cheems", 82)

    local function refreshTeamUI()
        if selectedTeam == "Floppa" then
            floppaBtn.BackgroundColor3 = COL_PINK_DARK
            floppaBtn.TextColor3 = COL_PINK
            floppaS.Color = COL_PINK; floppaS.Transparency = 0.5
            cheemsBtn.BackgroundColor3 = COL_CARD_2
            cheemsBtn.TextColor3 = COL_SUB
            cheemsS.Color = COL_BORDER; cheemsS.Transparency = 0
        else
            cheemsBtn.BackgroundColor3 = COL_PINK_DARK
            cheemsBtn.TextColor3 = COL_PINK
            cheemsS.Color = COL_PINK; cheemsS.Transparency = 0.5
            floppaBtn.BackgroundColor3 = COL_CARD_2
            floppaBtn.TextColor3 = COL_SUB
            floppaS.Color = COL_BORDER; floppaS.Transparency = 0
        end
    end

    floppaBtn.MouseButton1Click:Connect(function()
        selectedTeam = "Floppa"; saveConfig(); refreshTeamUI()
    end)
    cheemsBtn.MouseButton1Click:Connect(function()
        selectedTeam = "Cheems"; saveConfig(); refreshTeamUI()
    end)
    refreshTeamUI()

    local discordBtn = Instance.new("TextButton")
    discordBtn.Size = UDim2.new(1, -16, 0, 24)
    discordBtn.Position = UDim2.new(0, 8, 0, 50)
    discordBtn.BackgroundColor3 = COL_ACCENT
    discordBtn.BackgroundTransparency = 0.85
    discordBtn.BorderSizePixel = 0
    discordBtn.Text = "Join Discord"
    discordBtn.TextColor3 = COL_ACCENT
    discordBtn.TextSize = 11
    discordBtn.Font = Enum.Font.GothamBold
    discordBtn.AutoButtonColor = false
    discordBtn.Parent = bottomCard
    local dbC = Instance.new("UICorner"); dbC.CornerRadius = UDim.new(0, 6); dbC.Parent = discordBtn
    local dbS = Instance.new("UIStroke"); dbS.Color = COL_ACCENT; dbS.Thickness = 1; dbS.Transparency = 0.5; dbS.Parent = discordBtn

    local function copyText(text)
        if setclipboard then
            pcall(setclipboard, text)
        else
            pcall(function()
                local clip = Instance.new("TextBox")
                clip.Text = text
                clip.Parent = screenGui
                clip:CaptureFocus()
                clip:ReleaseFocus()
                clip:Destroy()
            end)
        end
    end

    discordBtn.MouseEnter:Connect(function()
        TweenService:Create(discordBtn, TweenInfo.new(0.15), { BackgroundTransparency = 0.7 }):Play()
    end)
    discordBtn.MouseLeave:Connect(function()
        TweenService:Create(discordBtn, TweenInfo.new(0.15), { BackgroundTransparency = 0.85 }):Play()
    end)
    discordBtn.MouseButton1Click:Connect(function()
        copyText("https://discord.gg/qhvqtnZRP")
        discordBtn.Text = "Link copied"
        task.wait(1.5)
        discordBtn.Text = "Join Discord"
    end)

    local footer = Instance.new("TextLabel")
    footer.Size = UDim2.new(1, -16, 0, 12)
    footer.Position = UDim2.new(0, 8, 0, 74)
    footer.BackgroundTransparency = 1
    footer.Text = "@real.dzmax  •  DZ Client"
    footer.TextColor3 = COL_DIM
    footer.TextSize = 8
    footer.Font = Enum.Font.Gotham
    footer.TextXAlignment = Enum.TextXAlignment.Left
    footer.Parent = bottomCard

    -- Dragging
    local dragging, dragStart, startMouse = false, nil, nil
    topBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = main.Position
            startMouse = input.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - startMouse
            main.Position = UDim2.new(
                dragStart.X.Scale, dragStart.X.Offset + delta.X,
                dragStart.Y.Scale, dragStart.Y.Offset + delta.Y
            )
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    -- Realtime update
    task.spawn(function()
        while screenGui.Parent do
            local b = getBounty()
            local h = getHonor()
            bountyNum.Text = b and formatNumber(b) or "?"
            honorNum.Text = h and formatNumber(h) or "?"

            local plrCount = #Players:GetPlayers()
            playerValue.Text = tostring(plrCount) .. "/" .. tostring(Players.MaxPlayers)
            playerSub.Text = "in server"

            if state.teleTotal > 0 then
                teleValue.Text = tostring(state.teleCurrent) .. " / " .. tostring(state.teleTotal)
                local ratio = state.teleCurrent / math.max(state.teleTotal, 1)
                TweenService:Create(progFill, TweenInfo.new(0.25), {
                    Size = UDim2.new(ratio, 0, 1, 0)
                }):Play()
                teleSub.Text = state.teleportLock and "locked to target" or "teleporting..."
            else
                teleValue.Text = "-"
                teleSub.Text = "idle"
            end
            task.wait(0.2)
        end
    end)

    main.Size = UDim2.new(0, 420, 0, 220)
    TweenService:Create(main, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 440, 0, 230),
    }):Play()
end

-- ================== AUTO RELOAD ON TELEPORT ==================
local function scheduleReload()
    local code = string.format('loadstring(game:HttpGet("%s"))()', RELOAD_URL)
    local ok = pcall(function()
        if queue_on_teleport then
            queue_on_teleport(code)
        elseif syn and syn.queue_on_teleport then
            syn.queue_on_teleport(code)
        elseif fluxus and fluxus.queue_on_teleport then
            fluxus.queue_on_teleport(code)
        end
    end)
    if not ok then
        warn("[DZ] Executor không hỗ trợ queue_on_teleport")
    end
end

scheduleReload()

task.spawn(function()
    while state.running do
        scheduleReload()
        task.wait(5)
    end
end)

-- ================== START ==================
createUI()

task.spawn(function()
    if not LocalPlayer.Character then
        LocalPlayer.CharacterAdded:Wait()
    end
    LocalPlayer.Character:WaitForChild("HumanoidRootPart", 15)
    autoFlow()
end)

game:BindToClose(function()
    state.running = false
end)
