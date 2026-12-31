-- Biến trạng thái
local autoFarmEnabled = false
local killAuraEnabled = false
local currentQuest = nil
local questMobName = nil
local attackRange = 50 -- Tầm đánh của Kill Aura (có thể điều chỉnh)

-- Hàm lấy level (logic đơn giản hóa, cần điều chỉnh cho đúng game)
local function getPlayerLevel()
    -- Blox Fruits thường lưu level trong một IntValue hoặc tương tự
    -- Bạn cần tìm đúng đối tượng này trong game (ví dụ: player.leaderstats.Level)
    -- return player.leaderstats.Level.Value
    return 1 -- Tạm thời trả về 1 để minh họa
end

-- Hàm nhận nhiệm vụ (dùng remote event)
local function acceptQuest(questName)
    -- Tên remote event có thể thay đổi. Đây là ví dụ từ các script tham khảo[reference:2]
    local commF = game:GetService("ReplicatedStorage"):FindFirstChild("CommF_")
    if commF then
        commF:InvokeServer("StartQuest", questName)
        print("Đã gửi yêu cầu nhận nhiệm vụ:", questName)
    end
end

-- Hàm tìm quái vật gần nhất theo tên
local function findNearestMob(mobName)
    local nearestMob = nil
    local minDistance = math.huge
    local playerPos = player.Character and player.Character:GetPivot().Position
    
    if not playerPos then return nil end
    
    for _, mob in pairs(workspace:GetDescendants()) do
        if mob:IsA("Model") and mob:FindFirstChild("Humanoid") and mob.Humanoid.Health > 0 then
            -- Kiểm tra tên quái (cần logic so khớp chính xác hơn)
            if mob.Name == mobName or mob.Name:find(mobName) then
                local mobPos = mob:GetPivot().Position
                local distance = (mobPos - playerPos).Magnitude
                if distance < minDistance then
                    minDistance = distance
                    nearestMob = mob
                end
            end
        end
    end
    return nearestMob
end

-- Hàm Kill Aura: tự động đánh các quái xung quanh
local function activateKillAura()
    if not killAuraEnabled then return end
    
    local playerChar = player.Character
    if not playerChar then return end
    local playerPos = playerChar:GetPivot().Position
    
    for _, enemy in pairs(workspace:GetDescendants()) do
        if enemy:IsA("Model") and enemy:FindFirstChild("Humanoid") and enemy.Humanoid.Health > 0 then
            local enemyPos = enemy:GetPivot().Position
            if (enemyPos - playerPos).Magnitude <= attackRange then
                -- Gửi yêu cầu tấn công. Tên remote có thể là "Attack" hoặc "CombatRemote"[reference:3]
                local combatRemote = game:GetService("ReplicatedStorage"):FindFirstChild("CombatRemote")
                if combatRemote then
                    combatRemote:FireServer(enemy) -- Tham số có thể khác
                end
            end
        end
    end
end

-- Vòng lặp chính của Auto Farm
local function autoFarmLoop()
    while autoFarmEnabled do
        task.wait(1) -- Chờ 1 giây giữa các lần kiểm tra
        
        -- Bước 1: Lấy level và xác định nhiệm vụ
        local level = getPlayerLevel()
        -- Bảng dữ liệu nhiệm vụ (cần bạn tự điền đầy đủ)
        local questData = {
            {minLevel = 1, maxLevel = 9, questName = "BanditQuest1", mobName = "Bandit"},
            {minLevel = 10, maxLevel = 29, questName = "JungleQuest", mobName = "Monkey"},
            -- ... thêm nhiều mục khác cho đến level 2800
        }
        
        local foundQuest = nil
        for _, q in ipairs(questData) do
            if level >= q.minLevel and level <= q.maxLevel then
                foundQuest = q
                break
            end
        end
        
        if not foundQuest then
            print("Không tìm thấy nhiệm vụ phù hợp cho level:", level)
            task.wait(5)
            continue
        end
        
        -- Bước 2: Nhận nhiệm vụ nếu chưa có hoặc sai nhiệm vụ
        if currentQuest ~= foundQuest.questName then
            acceptQuest(foundQuest.questName)
            currentQuest = foundQuest.questName
            questMobName = foundQuest.mobName
            task.wait(2) -- Chờ một chút để quest được nhận
        end
        
        -- Bước 3: Tìm và bay đến quái vật
        local targetMob = findNearestMob(questMobName)
        if targetMob and player.Character then
            local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
            if rootPart then
                -- Bay lên trên đầu quái vật (ví dụ: cao hơn 20 studs)[reference:4]
                local floatHeight = 20
                local targetPosition = targetMob:GetPivot().Position + Vector3.new(0, floatHeight, 0)
                rootPart.CFrame = CFrame.new(targetPosition)
            end
        end
        
        -- Bước 4: Kích hoạt Kill Aura
        activateKillAura()
    end
end

-- Kết nối sự kiện cho nút
toggleBtn.MouseButton1Click:Connect(function()
    autoFarmEnabled = not autoFarmEnabled
    killAuraEnabled = autoFarmEnabled -- Bật Kill Aura cùng lúc với Auto Farm
    
    if autoFarmEnabled then
        toggleBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 0) -- Đổi màu khi bật
        print("Auto Farm đã BẬT")
        task.spawn(autoFarmLoop) -- Chạy vòng lặp trong một coroutine mới
    else
        toggleBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40) -- Trả lại màu gốc
        print("Auto Farm đã TẮT")
    end
end)
