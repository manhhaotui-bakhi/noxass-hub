-- ==========================================
-- NOXASS HUB - AUTO FARM BLOX FRUITS BY LEVEL
-- ==========================================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

-- Chờ game load xong
repeat task.wait(0.5) until player:FindFirstChild("PlayerGui") and player.Character

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NoXassAutoFarm"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = player:WaitForChild("PlayerGui")

-- ============ NÚT TRÒN ============
local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "ToggleBtn"
toggleBtn.Size = UDim2.new(0, 65, 0, 65)
toggleBtn.Position = UDim2.new(0, 20, 0.5, -32)
toggleBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
toggleBtn.Text = "⚔️"
toggleBtn.TextSize = 30
toggleBtn.TextColor3 = Color3.new(1, 1, 1)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = toggleBtn

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(220, 220, 220)
stroke.Thickness = 3
stroke.Parent = toggleBtn

-- ============ MENU CHÍNH ============
local menuFrame = Instance.new("Frame")
menuFrame.Name = "Menu"
menuFrame.Size = UDim2.new(0, 200, 0, 90)
menuFrame.Position = UDim2.new(0, 95, 0.5, -45)
menuFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
menuFrame.Visible = false
menuFrame.Parent = screenGui

local menuCorner = Instance.new("UICorner")
menuCorner.CornerRadius = UDim.new(0, 10)
menuCorner.Parent = menuFrame

local menuStroke = Instance.new("UIStroke")
menuStroke.Color = Color3.fromRGB(200, 200, 200)
menuStroke.Thickness = 2
menuStroke.Parent = menuFrame

local autoFarmBtn = Instance.new("TextButton")
autoFarmBtn.Size = UDim2.new(1, -20, 0, 50)
autoFarmBtn.Position = UDim2.new(0, 10, 0.5, -25)
autoFarmBtn.BackgroundColor3 = Color3.fromRGB(60, 120, 60)
autoFarmBtn.Text = "Auto Farm Level"
autoFarmBtn.TextSize = 18
autoFarmBtn.TextColor3 = Color3.new(1, 1, 1)
autoFarmBtn.Font = Enum.Font.GothamBold
autoFarmBtn.Parent = menuFrame

local afCorner = Instance.new("UICorner")
afCorner.CornerRadius = UDim.new(0, 8)
afCorner.Parent = autoFarmBtn

-- ============ Ô NHẬP LEVEL ============
local levelFrame = Instance.new("Frame")
levelFrame.Name = "LevelFrame"
levelFrame.Size = UDim2.new(0, 220, 0, 130)
levelFrame.Position = UDim2.new(0, 95, 0.5, 55)
levelFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
levelFrame.Visible = false
levelFrame.Parent = screenGui

local lfCorner = Instance.new("UICorner")
lfCorner.CornerRadius = UDim.new(0, 10)
lfCorner.Parent = levelFrame

local lfStroke = Instance.new("UIStroke")
lfStroke.Color = Color3.fromRGB(200, 200, 200)
lfStroke.Thickness = 2
lfStroke.Parent = levelFrame

local promptLabel = Instance.new("TextLabel")
promptLabel.Size = UDim2.new(1, -20, 0, 25)
promptLabel.Position = UDim2.new(0, 10, 0, 8)
promptLabel.BackgroundTransparency = 1
promptLabel.Text = "Nhập Level hiện tại:"
promptLabel.TextColor3 = Color3.new(1, 1, 1)
promptLabel.TextSize = 16
promptLabel.Font = Enum.Font.Gotham
promptLabel.Parent = levelFrame

local levelBox = Instance.new("TextBox")
levelBox.Size = UDim2.new(1, -20, 0, 35)
levelBox.Position = UDim2.new(0, 10, 0, 38)
levelBox.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
levelBox.Text = ""
levelBox.PlaceholderText = "VD: 150"
levelBox.TextColor3 = Color3.new(1, 1, 1)
levelBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
levelBox.TextSize = 16
levelBox.Font = Enum.Font.Gotham
levelBox.Parent = levelFrame

local lbCorner = Instance.new("UICorner")
lbCorner.CornerRadius = UDim.new(0, 6)
lbCorner.Parent = levelBox

local startBtn = Instance.new("TextButton")
startBtn.Size = UDim2.new(1, -20, 0, 35)
startBtn.Position = UDim2.new(0, 10, 0, 85)
startBtn.BackgroundColor3 = Color3.fromRGB(60, 120, 60)
startBtn.Text = "Bắt đầu Farm"
startBtn.TextSize = 16
startBtn.TextColor3 = Color3.new(1, 1, 1)
startBtn.Font = Enum.Font.GothamBold
startBtn.Parent = levelFrame

local sbCorner = Instance.new("UICorner")
sbCorner.CornerRadius = UDim.new(0, 6)
sbCorner.Parent = startBtn

-- ============ DATA QUEST (VÍ DỤ - BẠN TỰ ĐIỀN THÊM) ============
-- Format: {min, max, npcPos, questName, questIndex, mobName}
local questData = {
    {min = 1,    max = 9,    pos = Vector3.new(1059, 16, 1547),    quest = "BanditQuest1",  idx = 1, mob = "Bandit"},
    {min = 10,   max = 29,   pos = Vector3.new(-1600, 36, 153),    quest = "JungleQuest",   idx = 1, mob = "Monkey"},
    {min = 30,   max = 59,   pos = Vector3.new(-1600, 36, 153),    quest = "JungleQuest",   idx = 2, mob = "Gorilla"},
    {min = 60,   max = 89,   pos = Vector3.new(895, 16, 4380),     quest = "DesertQuest",   idx = 1, mob = "Desert Bandit"},
    {min = 90,   max = 119,  pos = Vector3.new(895, 16, 4380),     quest = "DesertQuest",   idx = 2, mob = "Desert Officer"},
    -- Bạn tự thêm tiếp cho đến level 2800
}

-- ============ BIẾN TRẠNG THÁI ============
local farming = false
local currentQuest = nil
local currentMob = nil

-- ============ HÀM HỖ TRỢ ============
local function getChar()
    return player.Character or player.CharacterAdded:Wait()
end

local function getHRP()
    local char = getChar()
    return char:FindFirstChild("HumanoidRootPart")
end

local function teleportTo(pos)
    local hrp = getHRP()
    if hrp then
        hrp.CFrame = CFrame.new(pos)
    end
end

local function findQuestByLevel(level)
    for _, q in ipairs(questData) do
        if level >= q.min and level <= q.max then
            return q
        end
    end
    return nil
end

local function acceptQuest(q)
    local CommF = ReplicatedStorage:FindFirstChild("CommF_")
    if CommF then
        pcall(function()
            CommF:InvokeServer("StartQuest", q.quest, q.idx)
        end)
    end
end

local function findMob(mobName)
    local nearest, dist = nil, math.huge
    local hrp = getHRP()
    if not hrp then return nil end
    local myPos = hrp.Position

    for _, v in pairs(workspace:GetDescendants()) do
        if v:IsA("Model") and v:FindFirstChild("Humanoid") and v.Humanoid.Health > 0 then
            if v.Name == mobName then
                local root = v:FindFirstChild("HumanoidRootPart")
                if root then
                    local d = (root.Position - myPos).Magnitude
                    if d < dist then
                        dist = d
                        nearest = v
                    end
                end
            end
        end
    end
    return nearest
end

-- ============ KILL AURA ============
local function killAura()
    if not farming then return end
    local char = getChar()
    local hrp = getHRP()
    if not hrp then return end

    local CombatRemote = ReplicatedStorage:FindFirstChild("CombatRemote")
    for _, v in pairs(workspace:GetDescendants()) do
        if v:IsA("Model") and v:FindFirstChild("Humanoid") and v.Humanoid.Health > 0 then
            if v.Name == currentMob then
                local root = v:FindFirstChild("HumanoidRootPart")
                if root and (root.Position - hrp.Position).Magnitude < 80 then
                    if CombatRemote then
                        pcall(function()
                            -- Tấn công (tùy phiên bản, có thể cần tham số khác)
                            CombatRemote:FireServer("Attack", v)
                        end)
                    end
                end
            end
        end
    end
end

-- ============ VÒNG LẶP FARM ============
local function startFarm(level)
    farming = true
    task.spawn(function()
        while farming do
            task.wait(1)
            local q = findQuestByLevel(level)
            if not q then
                print("[NoXass] Không có quest cho level này!")
                task.wait(3)
                continue
            end

            -- Nếu chưa nhận đúng quest
            if currentQuest ~= q.quest then
                teleportTo(q.pos + Vector3.new(0, 5, 0))
                task.wait(1)
                acceptQuest(q)
                currentQuest = q.quest
                currentMob = q.mob
                task.wait(2)
            end

            -- Tìm quái và bay lên đầu
            local mob = findMob(currentMob)
            if mob then
                local root = mob:FindFirstChild("HumanoidRootPart")
                if root then
                    teleportTo(root.Position + Vector3.new(0, 20, 0))
                end
            end

            -- Đánh
            killAura()
        end
    end)
end

local function stopFarm()
    farming = false
    currentQuest = nil
    currentMob = nil
    print("[NoXass] Đã dừng farm.")
end

-- ============ SỰ KIỆN ============
toggleBtn.MouseButton1Click:Connect(function()
    menuFrame.Visible = not menuFrame.Visible
    if not menuFrame.Visible then
        levelFrame.Visible = false
    end
end)

autoFarmBtn.MouseButton1Click:Connect(function()
    levelFrame.Visible = not levelFrame.Visible
end)

startBtn.MouseButton1Click:Connect(function()
    local lv = tonumber(levelBox.Text)
    if not lv then
        promptLabel.Text = "❌ Nhập số hợp lệ!"
        return
    end
    promptLabel.Text = "Nhập Level hiện tại:"
    startFarm(lv)
    levelFrame.Visible = false
    toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 0)
end)

print("[NoXass] Auto Farm đã load! Bấm nút ⚔️ để mở menu.")
