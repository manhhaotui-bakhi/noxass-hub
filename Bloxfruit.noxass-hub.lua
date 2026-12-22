-- Blox Fruits Kill Aura + Demon V4 Ground Aura + Menu (Farm / Lặt vặt) + Auto Farm
-- Đặt ở LocalScript (StarterPlayerScripts) hoặc chạy qua executor

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

-- Cấu hình
local Config = {
	Enabled = true,
	AttackPlayers = false,
	AutoFarm = false,
	UltimateSpeed = false,
	UltimateMultiplier = 2.35, -- +135% tốc độ (1 + 1.35)
	FarmSpeed = 32,
	RadiusMultiplier = 7,
	FallbackRadius = 84,
	AttackCooldown = 0.0001,
	ToggleKey = Enum.KeyCode.K,
	MenuKey = Enum.KeyCode.RightShift,
	ShowAuraRing = true,
	ParticleCount = 26,
	ESP = {
		Enabled = false,
		Player = true,
		Mob = false,
		Chest = false,
		Fruit = true,
		Island = false,
	},
}

local lastAttackTime = 0
local auraModel = nil
local auraCore = nil
local auraBorder = nil
local auraSpokes = {}
local auraParticles = {}
local lockedRadius = nil
local lockedFootY = nil
local espFolder = nil
local lastEspUpdate = 0
local lastQuestCheck = 0
local activeQuest = nil
local orbitAngle = 0
local hadQuestBefore = false
local questCompletedCooldown = 0

-- Bảng mốc nhiệm vụ cơ bản theo Level (dùng cho Auto Farm)
local QuestTable = {
	{ MinLv = 1, Name = "Bandit Quest Giver", QuestName = "BanditQuest1", QuestId = 1, MobName = "Bandit", NpcPos = Vector3.new(1059, 16, 1544), AreaPos = Vector3.new(1145, 16, 1489) },
	{ MinLv = 15, Name = "Monkey Quest Giver", QuestName = "BugQuest1", QuestId = 1, MobName = "Monkey", NpcPos = Vector3.new(-1598, 36, 153), AreaPos = Vector3.new(-1520, 36, 120) },
	{ MinLv = 30, Name = "Gorilla King Quest", QuestName = "BugQuest1", QuestId = 2, MobName = "Gorilla", NpcPos = Vector3.new(-1142, 401, -514), AreaPos = Vector3.new(-1220, 401, -560) },
	{ MinLv = 60, Name = "Pirate Quest Giver", QuestName = "DesertQuest", QuestId = 1, MobName = "Pirate", NpcPos = Vector3.new(1145, 4, 4350), AreaPos = Vector3.new(1210, 4, 4290) },
	{ MinLv = 100, Name = "Desert Adventurer", QuestName = "DesertQuest", QuestId = 2, MobName = "Desert Bandit", NpcPos = Vector3.new(894, 6, 4390), AreaPos = Vector3.new(960, 6, 4340) },
	{ MinLv = 250, Name = "Ice Side Quest Giver", QuestName = "IceSideQuest", QuestId = 1, MobName = "Snow Bandit", NpcPos = Vector3.new(1347, 87, -1329), AreaPos = Vector3.new(1390, 87, -1260) },
	{ MinLv = 700, Name = "Area 1 Quest Giver", QuestName = "Area1Quest", QuestId = 1, MobName = "Raider", NpcPos = Vector3.new(-427, 73, 1836), AreaPos = Vector3.new(-380, 73, 1790) },
	{ MinLv = 1500, Name = "Port Town Quest Giver", QuestName = "MarineQuest2", QuestId = 1, MobName = "Marine", NpcPos = Vector3.new(-292, 44, 5578), AreaPos = Vector3.new(-240, 44, 5520) },
}

local function getPlayerLevel()
	local data = LocalPlayer:FindFirstChild("Data")
	local level = data and data:FindFirstChild("Level")
	if level and typeof(level.Value) == "number" then
		return level.Value
	end
	return 1
end

local function getQuestForLevel(lv)
	local chosen = QuestTable[1]
	for _, entry in ipairs(QuestTable) do
		if lv >= entry.MinLv then
			chosen = entry
		end
	end
	return chosen
end

local function getEffectiveFarmSpeed()
	local baseSpeed = math.clamp(Config.FarmSpeed, 30, 35)
	if Config.UltimateSpeed then
		return baseSpeed * Config.UltimateMultiplier
	end
	return baseSpeed
end

local function moveTowardsPos(targetPos, dt)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then
		return
	end

	local goal = targetPos + Vector3.new(0, 3, 0)
	local delta = goal - hrp.Position
	local dist = delta.Magnitude
	if dist <= 1.5 then
		hrp.AssemblyLinearVelocity = Vector3.zero
		return
	end

	local speed = getEffectiveFarmSpeed()
	local step = math.min(dist, speed * math.max(dt, 0.016))
	local dir = delta.Unit

	hum.PlatformStand = false
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(hrp.Position + dir * step)
end

local function getCurrentQuestTitle()
	local gui = LocalPlayer:FindFirstChild("PlayerGui")
	local main = gui and gui:FindFirstChild("Main")
	local questFrame = main and main:FindFirstChild("Quest")
	if questFrame and questFrame.Visible then
		local container = questFrame:FindFirstChild("Container")
		local questTitle = container and container:FindFirstChild("QuestTitle")
		local title = questTitle and questTitle:FindFirstChild("Title")
		if title and title:IsA("TextLabel") and title.Text ~= "" then
			return title.Text
		end
		return "ACTIVE"
	end
	return nil
end

local function takeQuest(entry)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local commF = remotes and remotes:FindFirstChild("CommF_")
	if commF then
		pcall(function()
			commF:InvokeServer("StartQuest", entry.QuestName, entry.QuestId)
		end)
	end
end

local function findQuestMob(mobName, originPos)
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then
		return nil
	end

	local bestMob = nil
	local bestHrp = nil
	local bestDist = math.huge

	for _, mob in ipairs(enemies:GetChildren()) do
		local hum = mob:FindFirstChildOfClass("Humanoid")
		local hrp = mob:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health > 0 and hrp then
			local matched = (mobName == nil) or string.find(string.lower(mob.Name), string.lower(mobName), 1, true) ~= nil
			if matched then
				local d = originPos and (hrp.Position - originPos).Magnitude or 0
				if d < bestDist then
					bestDist = d
					bestMob = mob
					bestHrp = hrp
				end
			end
		end
	end

	-- Nếu không khớp tên quest hiện tại (vd quest tiếng Việt/khác tên), ưu tiên mob sống gần nhất
	if not bestMob then
		for _, mob in ipairs(enemies:GetChildren()) do
			local hum = mob:FindFirstChildOfClass("Humanoid")
			local hrp = mob:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and hrp then
				local d = originPos and (hrp.Position - originPos).Magnitude or 0
				if d < bestDist then
					bestDist = d
					bestMob = mob
					bestHrp = hrp
				end
			end
		end
	end

	return bestMob, bestHrp
end

local function stepAutoFarm(dt)
	if not Config.AutoFarm then
		activeQuest = nil
		hadQuestBefore = false
		questCompletedCooldown = 0
		return
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local entry = getQuestForLevel(getPlayerLevel())
	activeQuest = entry

	local questText = getCurrentQuestTitle()
	local now = os.clock()

	-- Chưa có nhiệm vụ: nếu vừa làm xong nv thì thả rơi xuống trước, rồi nhận lại nhiệm vụ
	if not questText then
		if hadQuestBefore then
			hadQuestBefore = false
			questCompletedCooldown = now + 1.2
			return -- Không kéo bay lên, để nhân vật rơi xuống tự nhiên
		end

		if now < questCompletedCooldown then
			return -- Đang rơi xuống sau khi xong nhiệm vụ
		end

		local distNpc = (root.Position - entry.NpcPos).Magnitude
		if distNpc > 10 then
			moveTowardsPos(entry.NpcPos, dt)
		else
			root.AssemblyLinearVelocity = Vector3.zero
			if now - lastQuestCheck > 1.4 then
				lastQuestCheck = now
				takeQuest(entry)
			end
		end
		return
	end

	-- Đã nhận nhiệm vụ -> chỉ lúc này mới bay thẳng lên trên đầu mob nhiệm vụ
	hadQuestBefore = true
	local mob, mobHrp = findQuestMob(entry.MobName, root.Position)
	if mob and mobHrp then
		local hoverPos = mobHrp.Position + Vector3.new(0, 7.5, 0)
		moveTowardsPos(hoverPos, dt)
	else
		orbitAngle = orbitAngle + dt * 0.9
		local searchCenter = entry.AreaPos
		local searchPos = searchCenter + Vector3.new(math.cos(orbitAngle) * 28, 8, math.sin(orbitAngle) * 28)
		moveTowardsPos(searchPos, dt)
	end
end

local function getCharacterRadius(character)
	if lockedRadius then
		return lockedRadius
	end
	if not character then
		lockedRadius = Config.FallbackRadius
		return lockedRadius
	end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	local baseSize = 6
	if hrp then
		baseSize = math.max(hrp.Size.X, hrp.Size.Z, 6)
	end

	lockedRadius = baseSize * Config.RadiusMultiplier
	return lockedRadius
end

local function getFootY(character, root)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character, auraModel }

	-- Dò mặt đất / bề mặt bên dưới (bỏ qua mặt tường dựng đứng để vòng không bị lật)
	local hit = workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -180, 0), rayParams)
	local targetY = nil

	if hit and hit.Normal.Y >= 0.35 then
		targetY = hit.Position.Y + 0.08
	end

	-- Kiểm tra Terrain Water gần mặt biển
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local waterProbe = workspace:Raycast(Vector3.new(root.Position.X, 60, root.Position.Z), Vector3.new(0, -140, 0), rayParams)
		if waterProbe and waterProbe.Material == Enum.Material.Water then
			local waterY = waterProbe.Position.Y + 0.1
			if not targetY or waterY >= targetY - 1.5 then
				targetY = waterY
			end
		elseif root.Position.Y <= 12 and (not targetY or math.abs(root.Position.Y - 0) < math.abs(root.Position.Y - targetY)) then
			local hum = character and character:FindFirstChildOfClass("Humanoid")
			local state = hum and hum:GetState()
			if state == Enum.HumanoidStateType.Swimming then
				targetY = 0.1
			end
		end
	end

	if not targetY then
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		local hip = (hum and hum.HipHeight > 0) and hum.HipHeight or 2.0
		targetY = root.Position.Y - hip - (root.Size.Y * 0.5)
	end

	-- Khóa mượt độ cao để nhảy/bay không bị giật
	if not lockedFootY then
		lockedFootY = targetY
	else
		lockedFootY = lockedFootY + (targetY - lockedFootY) * 0.25
	end

	return lockedFootY
end

local function destroyAura()
	if auraModel then
		auraModel:Destroy()
		auraModel = nil
	end
	auraCore = nil
	auraBorder = nil
	auraSpokes = {}
	auraParticles = {}
	lockedFootY = nil
end

local function ensureAuraRing(character, radius)
	if not Config.ShowAuraRing or not Config.Enabled then
		if auraModel then
			auraModel.Parent = nil
		end
		return
	end

	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	if not auraModel then
		auraModel = Instance.new("Folder")
		auraModel.Name = "DemonV4KillAura"

		-- Nền đen xì sát mặt đất / mặt nước
		auraCore = Instance.new("Part")
		auraCore.Name = "AuraCoreBlack"
		auraCore.Shape = Enum.PartType.Cylinder
		auraCore.Material = Enum.Material.SmoothPlastic
		auraCore.Color = Color3.fromRGB(10, 10, 12)
		auraCore.Transparency = 0.12
		auraCore.Anchored = true
		auraCore.CanCollide = false
		auraCore.CastShadow = false
		auraCore.Parent = auraModel

		-- Viền đỏ quỷ V4
		auraBorder = Instance.new("Part")
		auraBorder.Name = "AuraBorderRed"
		auraBorder.Shape = Enum.PartType.Cylinder
		auraBorder.Material = Enum.Material.Neon
		auraBorder.Color = Color3.fromRGB(220, 20, 35)
		auraBorder.Transparency = 0.15
		auraBorder.Anchored = true
		auraBorder.CanCollide = false
		auraBorder.CastShadow = false
		auraBorder.Parent = auraModel

		-- 4 tia mảnh xoay nhẹ kiểu quỷ V4 (không spawn particle nên không lag)
		for i = 1, 4 do
			local spoke = Instance.new("Part")
			spoke.Name = "AuraSpoke_" .. i
			spoke.Material = Enum.Material.Neon
			spoke.Color = Color3.fromRGB(255, 35, 50)
			spoke.Transparency = 0.35
			spoke.Anchored = true
			spoke.CanCollide = false
			spoke.CastShadow = false
			spoke.Parent = auraModel
			table.insert(auraSpokes, spoke)
		end

		-- Hạt đỏ & đen bay lên trong vùng (pool cố định, tăng thêm xíu, không lag)
		for i = 1, Config.ParticleCount do
			local isDark = (i % 3 == 0)
			local p = Instance.new("Part")
			p.Name = "AuraParticle_" .. i
			p.Shape = Enum.PartType.Ball
			p.Material = isDark and Enum.Material.SmoothPlastic or Enum.Material.Neon
			p.Color = isDark and Color3.fromRGB(14, 14, 18) or Color3.fromRGB(255, 30, 45)
			p.Transparency = isDark and 0.15 or 0.25
			p.Anchored = true
			p.CanCollide = false
			p.CastShadow = false
			p.Size = isDark and Vector3.new(0.62, 0.62, 0.62) or Vector3.new(0.48, 0.48, 0.48)
			p.Parent = auraModel
			table.insert(auraParticles, {
				part = p,
				isDark = isDark,
				phase = (i / Config.ParticleCount),
				angle = i * 2.39996,
				distRatio = 0.15 + ((i * 37) % 82) / 100,
				speed = 0.32 + ((i * 13) % 28) / 100,
			})
		end
	end

	auraModel.Parent = workspace

	local footY = getFootY(character, root)
	local diameter = radius * 2
	local centerPos = Vector3.new(root.Position.X, footY, root.Position.Z)

	auraCore.Size = Vector3.new(0.16, diameter, diameter)
	auraCore.CFrame = CFrame.new(centerPos) * CFrame.Angles(0, 0, math.rad(90))

	auraBorder.Size = Vector3.new(0.24, diameter + 1.4, diameter + 1.4)
	auraBorder.CFrame = CFrame.new(centerPos - Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local spin = os.clock() * 1.15
	for i, spoke in ipairs(auraSpokes) do
		local angle = spin + (math.pi * 0.5 * (i - 1))
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local spokePos = centerPos + dir * (radius * 0.5) + Vector3.new(0, 0.05, 0)
		spoke.Size = Vector3.new(0.22, 0.08, radius * 0.92)
		spoke.CFrame = CFrame.lookAt(spokePos, spokePos + dir)
	end

	local t = os.clock()
	for _, item in ipairs(auraParticles) do
		local progress = (t * item.speed + item.phase) % 1
		local height = progress * 16
		local r = radius * item.distRatio
		local a = item.angle + t * 0.48
		local pPos = centerPos + Vector3.new(math.cos(a) * r, height, math.sin(a) * r)
		item.part.CFrame = CFrame.new(pPos)
		item.part.Transparency = (item.isDark and 0.1 or 0.15) + progress * 0.72
	end
end

local function isValidTarget(model, rootPos, radius)
	if not model or not model:IsA("Model") or model == LocalPlayer.Character then
		return false
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return false
	end

	local isPlayer = Players:GetPlayerFromCharacter(model) ~= nil
	if isPlayer and not Config.AttackPlayers then
		return false
	end

	local distance = (hrp.Position - rootPos).Magnitude
	return distance <= radius
end

local function getEquippedWeapon(character)
	if not character then
		return nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") then
			return child
		end
	end
	return nil
end

local function findCombatRemotes()
	local netFolder = ReplicatedStorage:FindFirstChild("Modules")
		and ReplicatedStorage.Modules:FindFirstChild("Net")

	local registerAttack = nil
	local registerHit = nil

	if netFolder then
		registerAttack = netFolder:FindFirstChild("RE/RegisterAttack")
		registerHit = netFolder:FindFirstChild("RE/RegisterHit")
	end

	return registerAttack, registerHit
end

local function performKillAura()
	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if not Config.Enabled then
		ensureAuraRing(character, 0)
		return
	end

	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local radius = getCharacterRadius(character)
	ensureAuraRing(character, radius)

	local now = os.clock()
	if now - lastAttackTime < Config.AttackCooldown then
		return
	end

	local targets = {}

	local enemiesFolder = workspace:FindFirstChild("Enemies")
	if enemiesFolder then
		for _, mob in ipairs(enemiesFolder:GetChildren()) do
			if isValidTarget(mob, root.Position, radius) then
				local hrp = mob:FindFirstChild("HumanoidRootPart")
				local head = mob:FindFirstChild("Head") or hrp
				if hrp and head then
					table.insert(targets, { model = mob, hrp = hrp, head = head })
				end
			end
		end
	end

	if Config.AttackPlayers then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and isValidTarget(plr.Character, root.Position, radius) then
				local char = plr.Character
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local head = char:FindFirstChild("Head") or hrp
				if hrp and head then
					table.insert(targets, { model = char, hrp = hrp, head = head })
				end
			end
		end
	end

	if #targets == 0 then
		return
	end

	lastAttackTime = now

	local tool = getEquippedWeapon(character)
	if tool and tool:FindFirstChild("LeftClickRemote") then
		pcall(function()
			tool.LeftClickRemote:FireServer(Vector3.new(0, -1, 0), 1)
		end)
	elseif tool then
		pcall(function()
			tool:Activate()
		end)
	end

	local registerAttack, registerHit = findCombatRemotes()
	if registerAttack and registerHit then
		local primary = targets[1]
		local extraHits = {}
		for i = 2, #targets do
			table.insert(extraHits, { targets[i].model, targets[i].head })
		end

		pcall(function()
			registerAttack:FireServer(Config.AttackCooldown)
			registerHit:FireServer(primary.head, extraHits)
		end)
	end
end

-- Hệ thống ESP nhẹ (Lặt vặt)
local function ensureEspFolder()
	local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil
	end
	if not espFolder or not espFolder.Parent then
		espFolder = Instance.new("Folder")
		espFolder.Name = "NoxassEspFolder"
		espFolder.Parent = gui
	end
	return espFolder
end

local function clearEsp()
	if espFolder then
		espFolder:ClearAllChildren()
	end
end

local function addEspTag(adornee, text, color)
	if not adornee or not adornee:IsA("BasePart") then
		return
	end
	local folder = ensureEspFolder()
	if not folder then
		return
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = adornee
	billboard.Size = UDim2.new(0, 140, 0, 24)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = folder

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
	label.TextColor3 = color
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.Parent = billboard
end

local function refreshEsp()
	local now = os.clock()
	if now - lastEspUpdate < 0.8 then
		return
	end
	lastEspUpdate = now

	clearEsp()
	if not Config.ESP.Enabled then
		return
	end

	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	if Config.ESP.Player then
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
				local dist = myRoot and hrp and math.floor((hrp.Position - myRoot.Position).Magnitude) or 0
				addEspTag(hrp, "[PLR] " .. plr.Name .. " (" .. dist .. "m)", Color3.fromRGB(255, 80, 90))
			end
		end
	end

	if Config.ESP.Mob then
		local enemies = workspace:FindFirstChild("Enemies")
		if enemies then
			for _, mob in ipairs(enemies:GetChildren()) do
				local hum = mob:FindFirstChildOfClass("Humanoid")
				local hrp = mob:FindFirstChild("HumanoidRootPart")
				if hum and hum.Health > 0 and hrp then
					local dist = myRoot and math.floor((hrp.Position - myRoot.Position).Magnitude) or 0
					addEspTag(hrp, "[MOB] " .. mob.Name .. " (" .. dist .. "m)", Color3.fromRGB(255, 170, 70))
				end
			end
		end
	end

	if Config.ESP.Chest then
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "chest") then
				local dist = myRoot and math.floor((obj.Position - myRoot.Position).Magnitude) or 0
				addEspTag(obj, "[CHEST] (" .. dist .. "m)", Color3.fromRGB(255, 225, 80))
			end
		end
	end

	if Config.ESP.Fruit then
		for _, obj in ipairs(workspace:GetChildren()) do
			if obj:IsA("Tool") and string.find(string.lower(obj.Name), "fruit") then
				local handle = obj:FindFirstChild("Handle")
				if handle then
					local dist = myRoot and math.floor((handle.Position - myRoot.Position).Magnitude) or 0
					addEspTag(handle, "[FRUIT] " .. obj.Name .. " (" .. dist .. "m)", Color3.fromRGB(190, 90, 255))
				end
			end
		end
	end

	if Config.ESP.Island then
		local locations = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
		if locations then
			for _, loc in ipairs(locations:GetChildren()) do
				if loc:IsA("BasePart") then
					local dist = myRoot and math.floor((loc.Position - myRoot.Position).Magnitude) or 0
					addEspTag(loc, "[ISLAND] " .. loc.Name .. " (" .. dist .. "m)", Color3.fromRGB(80, 220, 255))
				end
			end
		end
	end
end

-- Menu UI gọn nhẹ (nút bật/tắt menu + thanh tab dọc bên trái có thể vuốt)
local function buildMenu()
	local gui = LocalPlayer:WaitForChild("PlayerGui")
	local old = gui:FindFirstChild("NoxassHubMenu")
	if old then
		old:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "NoxassHubMenu"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = gui

	-- Nút UI nổi để tắt/mở menu
	local toggleMenuBtn = Instance.new("TextButton")
	toggleMenuBtn.Name = "ToggleMenuBtn"
	toggleMenuBtn.Size = UDim2.new(0, 118, 0, 34)
	toggleMenuBtn.Position = UDim2.new(0.04, 0, 0.16, 0)
	toggleMenuBtn.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	toggleMenuBtn.BorderColor3 = Color3.fromRGB(220, 20, 35)
	toggleMenuBtn.BorderSizePixel = 2
	toggleMenuBtn.TextColor3 = Color3.fromRGB(255, 70, 85)
	toggleMenuBtn.Font = Enum.Font.GothamBlack
	toggleMenuBtn.TextSize = 12
	toggleMenuBtn.Text = "MENU: BẬT"
	toggleMenuBtn.Active = true
	toggleMenuBtn.Draggable = true
	toggleMenuBtn.Parent = screenGui

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 345, 0, 305)
	main.Position = UDim2.new(0.04, 0, 0.23, 0)
	main.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
	main.BorderColor3 = Color3.fromRGB(220, 20, 35)
	main.BorderSizePixel = 2
	main.Active = true
	main.Draggable = true
	main.Parent = screenGui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -10, 0, 34)
	title.Position = UDim2.new(0, 8, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "NOXASS HUB  |  V4 AURA"
	title.TextColor3 = Color3.fromRGB(255, 65, 80)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = main

	-- Thanh thẳng nằm bên trái menu, dài hơn & có thể vuốt
	local sideScroll = Instance.new("ScrollingFrame")
	sideScroll.Name = "SideTabBar"
	sideScroll.Size = UDim2.new(0, 96, 1, -44)
	sideScroll.Position = UDim2.new(0, 6, 0, 38)
	sideScroll.BackgroundColor3 = Color3.fromRGB(21, 21, 26)
	sideScroll.BorderColor3 = Color3.fromRGB(95, 20, 28)
	sideScroll.ScrollBarThickness = 4
	sideScroll.CanvasSize = UDim2.new(0, 0, 0, 340)
	sideScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	sideScroll.Parent = main

	local sideLayout = Instance.new("UIListLayout")
	sideLayout.Padding = UDim.new(0, 6)
	sideLayout.Parent = sideScroll

	local function makeSideTab(text, active)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -8, 0, 96)
		b.BackgroundColor3 = active and Color3.fromRGB(150, 18, 28) or Color3.fromRGB(32, 32, 38)
		b.BorderColor3 = Color3.fromRGB(120, 20, 30)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.Text = text
		b.Parent = sideScroll
		return b
	end

	local tabFarmBtn = makeSideTab("Farm", true)
	local tabMiscBtn = makeSideTab("Lặt vặt", false)

	local farmPage = Instance.new("ScrollingFrame")
	farmPage.Size = UDim2.new(1, -114, 1, -44)
	farmPage.Position = UDim2.new(0, 108, 0, 38)
	farmPage.BackgroundTransparency = 1
	farmPage.ScrollBarThickness = 4
	farmPage.CanvasSize = UDim2.new(0, 0, 0, 240)
	farmPage.Parent = main

	local miscPage = Instance.new("ScrollingFrame")
	miscPage.Size = UDim2.new(1, -114, 1, -44)
	miscPage.Position = UDim2.new(0, 108, 0, 38)
	miscPage.BackgroundTransparency = 1
	miscPage.ScrollBarThickness = 4
	miscPage.CanvasSize = UDim2.new(0, 0, 0, 300)
	miscPage.Visible = false
	miscPage.Parent = main

	local function makeBtn(parent, y, text, onClick)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 34)
		b.Position = UDim2.new(0, 0, 0, y)
		b.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
		b.BorderColor3 = Color3.fromRGB(90, 20, 28)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamSemibold
		b.TextSize = 12
		b.Text = text
		b.Parent = parent
		b.MouseButton1Click:Connect(function()
			onClick(b)
		end)
		return b
	end

	-- Mục Farm (đã bỏ 2 nút nhận nv lẻ, gộp thẳng vào Auto Farm + Ultimate Speed)
	local auraBtn = makeBtn(farmPage, 0, "Kill Aura: BẬT", function(b)
		Config.Enabled = not Config.Enabled
		b.Text = "Kill Aura: " .. (Config.Enabled and "BẬT" or "TẮT")
	end)

	local atkPlrBtn = makeBtn(farmPage, 42, "Đánh cả người chơi: TẮT", function(b)
		Config.AttackPlayers = not Config.AttackPlayers
		b.Text = "Đánh cả người chơi: " .. (Config.AttackPlayers and "BẬT" or "TẮT")
	end)

	local autoFarmBtn = makeBtn(farmPage, 84, "Auto Farm: TẮT", function(b)
		Config.AutoFarm = not Config.AutoFarm
		b.Text = "Auto Farm: " .. (Config.AutoFarm and "BẬT" or "TẮT")
	end)

	local ultSpeedBtn = makeBtn(farmPage, 126, "Ultimate Speed (+135%): TẮT", function(b)
		Config.UltimateSpeed = not Config.UltimateSpeed
		b.Text = "Ultimate Speed (+135%): " .. (Config.UltimateSpeed and "BẬT" or "TẮT")
	end)

	-- Mục Lặt vặt
	local espToggleBtn = makeBtn(miscPage, 0, "ESP: TẮT", function(b)
		Config.ESP.Enabled = not Config.ESP.Enabled
		b.Text = "ESP: " .. (Config.ESP.Enabled and "BẬT" or "TẮT")
		if not Config.ESP.Enabled then
			clearEsp()
		end
	end)

	local espMenuFrame = Instance.new("Frame")
	espMenuFrame.Size = UDim2.new(1, -6, 0, 125)
	espMenuFrame.Position = UDim2.new(0, 0, 0, 78)
	espMenuFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 27)
	espMenuFrame.BorderColor3 = Color3.fromRGB(220, 20, 35)
	espMenuFrame.Visible = false
	espMenuFrame.Parent = miscPage

	local chooseEspBtn = makeBtn(miscPage, 40, "Chọn loại ESP ▾", function(b)
		espMenuFrame.Visible = not espMenuFrame.Visible
		b.Text = espMenuFrame.Visible and "Chọn loại ESP ▴" or "Chọn loại ESP ▾"
	end)

	local espOptions = {
		{ Key = "Player", Label = "ESP Người chơi" },
		{ Key = "Mob", Label = "ESP Mob" },
		{ Key = "Chest", Label = "ESP Chest" },
		{ Key = "Fruit", Label = "ESP Fruit" },
		{ Key = "Island", Label = "ESP Đảo" },
	}

	for idx, opt in ipairs(espOptions) do
		local optBtn = Instance.new("TextButton")
		optBtn.Size = UDim2.new(1, -8, 0, 21)
		optBtn.Position = UDim2.new(0, 4, 0, 2 + (idx - 1) * 24)
		optBtn.BackgroundColor3 = Config.ESP[opt.Key] and Color3.fromRGB(130, 18, 28) or Color3.fromRGB(36, 36, 42)
		optBtn.TextColor3 = Color3.new(1, 1, 1)
		optBtn.Font = Enum.Font.Gotham
		optBtn.TextSize = 11
		optBtn.Text = opt.Label .. ": " .. (Config.ESP[opt.Key] and "ON" or "OFF")
		optBtn.Parent = espMenuFrame

		optBtn.MouseButton1Click:Connect(function()
			Config.ESP[opt.Key] = not Config.ESP[opt.Key]
			optBtn.Text = opt.Label .. ": " .. (Config.ESP[opt.Key] and "ON" or "OFF")
			optBtn.BackgroundColor3 = Config.ESP[opt.Key] and Color3.fromRGB(130, 18, 28) or Color3.fromRGB(36, 36, 42)
		end)
	end

	local function setMenuVisible(state)
		main.Visible = state
		toggleMenuBtn.Text = main.Visible and "MENU: BẬT" or "MENU: TẮT"
	end

	toggleMenuBtn.MouseButton1Click:Connect(function()
		setMenuVisible(not main.Visible)
	end)

	tabFarmBtn.MouseButton1Click:Connect(function()
		farmPage.Visible = true
		miscPage.Visible = false
		tabFarmBtn.BackgroundColor3 = Color3.fromRGB(150, 18, 28)
		tabMiscBtn.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
	end)

	tabMiscBtn.MouseButton1Click:Connect(function()
		farmPage.Visible = false
		miscPage.Visible = true
		tabMiscBtn.BackgroundColor3 = Color3.fromRGB(150, 18, 28)
		tabFarmBtn.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Config.MenuKey then
			setMenuVisible(not main.Visible)
		end
	end)
end

-- Phím bật/tắt nhanh Kill Aura (mặc định: K)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Config.ToggleKey then
		Config.Enabled = not Config.Enabled
		print("[KillAura] Enabled =", tostring(Config.Enabled))
	end
end)

-- Dọn vòng aura khi respawn
LocalPlayer.CharacterAdded:Connect(function()
	lockedRadius = nil
	destroyAura()
end)

buildMenu()

RunService.Heartbeat:Connect(function(dt)
	performKillAura()
	stepAutoFarm(dt)
	refreshEsp()
end)
