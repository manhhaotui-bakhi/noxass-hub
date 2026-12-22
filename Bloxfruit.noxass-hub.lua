-- Blox Fruits Kill Aura + Demon V4 Ground Aura + Menu (Farm / Lặt vặt)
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
	RadiusMultiplier = 7,
	FallbackRadius = 80,
	AttackCooldown = 0.005,
	ToggleKey = Enum.KeyCode.K,
	MenuKey = Enum.KeyCode.RightShift,
	ShowAuraRing = true,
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
local espFolder = nil
local lastEspUpdate = 0

-- Bảng mốc nhiệm vụ cơ bản theo Level (hỗ trợ bay tới NPC / khu vực nhận nhiệm vụ)
local QuestTable = {
	{ MinLv = 1, Name = "Bandit Quest Giver", NpcPos = Vector3.new(1059, 16, 1544), AreaPos = Vector3.new(1145, 16, 1489) },
	{ MinLv = 15, Name = "Monkey Quest Giver", NpcPos = Vector3.new(-1598, 36, 153), AreaPos = Vector3.new(-1520, 36, 120) },
	{ MinLv = 30, Name = "Gorilla King Quest", NpcPos = Vector3.new(-1142, 401, -514), AreaPos = Vector3.new(-1220, 401, -560) },
	{ MinLv = 60, Name = "Pirate Quest Giver", NpcPos = Vector3.new(1145, 4, 4350), AreaPos = Vector3.new(1210, 4, 4290) },
	{ MinLv = 100, Name = "Desert Adventurer", NpcPos = Vector3.new(894, 6, 4390), AreaPos = Vector3.new(960, 6, 4340) },
	{ MinLv = 250, Name = "Ice Side Quest Giver", NpcPos = Vector3.new(1347, 87, -1329), AreaPos = Vector3.new(1390, 87, -1260) },
	{ MinLv = 700, Name = "Area 1 Quest Giver", NpcPos = Vector3.new(-427, 73, 1836), AreaPos = Vector3.new(-380, 73, 1790) },
	{ MinLv = 1500, Name = "Port Town Quest Giver", NpcPos = Vector3.new(-292, 44, 5578), AreaPos = Vector3.new(-240, 44, 5520) },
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

local function teleportToPos(pos)
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
end

local function getCharacterRadius(character)
	if not character then
		return Config.FallbackRadius
	end

	local _, size = character:GetBoundingBox()
	local baseSize = math.max(size.X, size.Z)
	if baseSize <= 0 then
		baseSize = 6
	end

	return baseSize * Config.RadiusMultiplier
end

local function getFootY(character, root)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hip = (humanoid and humanoid.HipHeight > 0) and humanoid.HipHeight or 2.0
	local footY = root.Position.Y - hip - (root.Size.Y * 0.5)

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character, auraModel }

	local hit = workspace:Raycast(root.Position + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), rayParams)
	if hit then
		footY = math.max(footY, hit.Position.Y + 0.08)
	end

	return footY
end

local function destroyAura()
	if auraModel then
		auraModel:Destroy()
		auraModel = nil
	end
	auraCore = nil
	auraBorder = nil
	auraSpokes = {}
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

		-- Nền đen xì sát mặt đất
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

-- Menu UI gọn nhẹ (2 mục: Farm / Lặt vặt)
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

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 310, 0, 285)
	main.Position = UDim2.new(0.04, 0, 0.25, 0)
	main.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
	main.BorderColor3 = Color3.fromRGB(220, 20, 35)
	main.BorderSizePixel = 2
	main.Active = true
	main.Draggable = true
	main.Parent = screenGui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -10, 0, 34)
	title.Position = UDim2.new(0, 5, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "NOXASS HUB  |  V4 AURA"
	title.TextColor3 = Color3.fromRGB(255, 65, 80)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 15
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = main

	local tabFarmBtn = Instance.new("TextButton")
	tabFarmBtn.Size = UDim2.new(0.5, -8, 0, 30)
	tabFarmBtn.Position = UDim2.new(0, 6, 0, 38)
	tabFarmBtn.BackgroundColor3 = Color3.fromRGB(150, 18, 28)
	tabFarmBtn.TextColor3 = Color3.new(1, 1, 1)
	tabFarmBtn.Font = Enum.Font.GothamBold
	tabFarmBtn.TextSize = 13
	tabFarmBtn.Text = "Farm"
	tabFarmBtn.Parent = main

	local tabMiscBtn = Instance.new("TextButton")
	tabMiscBtn.Size = UDim2.new(0.5, -8, 0, 30)
	tabMiscBtn.Position = UDim2.new(0.5, 2, 0, 38)
	tabMiscBtn.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
	tabMiscBtn.TextColor3 = Color3.new(1, 1, 1)
	tabMiscBtn.Font = Enum.Font.GothamBold
	tabMiscBtn.TextSize = 13
	tabMiscBtn.Text = "Lặt vặt"
	tabMiscBtn.Parent = main

	local farmPage = Instance.new("Frame")
	farmPage.Size = UDim2.new(1, -12, 1, -78)
	farmPage.Position = UDim2.new(0, 6, 0, 74)
	farmPage.BackgroundTransparency = 1
	farmPage.Parent = main

	local miscPage = Instance.new("Frame")
	miscPage.Size = UDim2.new(1, -12, 1, -78)
	miscPage.Position = UDim2.new(0, 6, 0, 74)
	miscPage.BackgroundTransparency = 1
	miscPage.Visible = false
	miscPage.Parent = main

	local function makeBtn(parent, y, text, onClick)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 34)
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

	-- Mục Farm
	local auraBtn = makeBtn(farmPage, 0, "Kill Aura: BẬT", function(b)
		Config.Enabled = not Config.Enabled
		b.Text = "Kill Aura: " .. (Config.Enabled and "BẬT" or "TẮT")
	end)

	local atkPlrBtn = makeBtn(farmPage, 42, "Đánh cả người chơi: TẮT", function(b)
		Config.AttackPlayers = not Config.AttackPlayers
		b.Text = "Đánh cả người chơi: " .. (Config.AttackPlayers and "BẬT" or "TẮT")
	end)

	makeBtn(farmPage, 84, "Bay tới NPC nhiệm vụ (theo Lv)", function()
		local q = getQuestForLevel(getPlayerLevel())
		teleportToPos(q.NpcPos)
	end)

	makeBtn(farmPage, 126, "Bay tới khu vực nhiệm vụ (theo Lv)", function()
		local q = getQuestForLevel(getPlayerLevel())
		teleportToPos(q.AreaPos)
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
	espMenuFrame.Size = UDim2.new(1, 0, 0, 152)
	espMenuFrame.Position = UDim2.new(0, 0, 0, 42)
	espMenuFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 27)
	espMenuFrame.BorderColor3 = Color3.fromRGB(220, 20, 35)
	espMenuFrame.Visible = false
	espMenuFrame.Parent = miscPage

	makeBtn(miscPage, 42, "Chọn loại ESP ▾", function(b)
		espMenuFrame.Visible = not espMenuFrame.Visible
		b.Text = espMenuFrame.Visible and "Chọn loại ESP ▴" or "Chọn loại ESP ▾"
	end)

	-- Dời nút chọn ESP lên trên frame con để không bị che
	local chooseEspBtn = miscPage:FindFirstChildOfClass("TextButton")
	for _, child in ipairs(miscPage:GetChildren()) do
		if child:IsA("TextButton") and string.find(child.Text, "ESP") and child ~= espToggleBtn then
			chooseEspBtn = child
		end
	end
	if chooseEspBtn then
		chooseEspBtn.Position = UDim2.new(0, 0, 0, 40)
		espMenuFrame.Position = UDim2.new(0, 0, 0, 78)
		espMenuFrame.Size = UDim2.new(1, 0, 0, 125)
	end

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
			main.Visible = not main.Visible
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
	destroyAura()
end)

buildMenu()

RunService.Heartbeat:Connect(function()
	performKillAura()
	refreshEsp()
end)
