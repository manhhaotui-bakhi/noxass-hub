-- Blox Fruits Kill Aura (Radius = 2.5x Character Size)
-- Đặt ở LocalScript (StarterPlayerScripts) hoặc chạy qua executor

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- Cấu hình
local Config = {
	Enabled = true,
	RadiusMultiplier = 2.5,
	FallbackRadius = 15,
	AttackCooldown = 0.14,
	ToggleKey = Enum.KeyCode.K,
	ShowAuraRing = true,
}

local lastAttackTime = 0
local auraPart = nil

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

local function ensureAuraRing(character, radius)
	if not Config.ShowAuraRing then
		if auraPart then
			auraPart:Destroy()
			auraPart = nil
		end
		return
	end

	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	if not auraPart or not auraPart.Parent then
		auraPart = Instance.new("Part")
		auraPart.Name = "KillAuraRing"
		auraPart.Shape = Enum.PartType.Cylinder
		auraPart.Material = Enum.Material.Neon
		auraPart.Color = Color3.fromRGB(255, 85, 127)
		auraPart.Transparency = 0.75
		auraPart.Anchored = true
		auraPart.CanCollide = false
		auraPart.CastShadow = false
		auraPart.Parent = workspace
	end

	local diameter = radius * 2
	auraPart.Size = Vector3.new(0.25, diameter, diameter)
	auraPart.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.2, 0))
		* CFrame.Angles(0, 0, math.rad(90))
end

local function isValidMob(model, rootPos, radius)
	if not model or not model:IsA("Model") then
		return false
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then
		return false
	end

	if humanoid.Health <= 0 then
		return false
	end

	-- Bỏ qua người chơi khác
	if Players:GetPlayerFromCharacter(model) then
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
	if not Config.Enabled then
		if auraPart then
			auraPart.Transparency = 1
		end
		return
	end

	local character = LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local radius = getCharacterRadius(character)
	ensureAuraRing(character, radius)

	local now = os.clock()
	if now - lastAttackTime < Config.AttackCooldown then
		return
	end

	local enemiesFolder = workspace:FindFirstChild("Enemies")
	if not enemiesFolder then
		return
	end

	local targets = {}
	for _, mob in ipairs(enemiesFolder:GetChildren()) do
		if isValidMob(mob, root.Position, radius) then
			local hrp = mob:FindFirstChild("HumanoidRootPart")
			local head = mob:FindFirstChild("Head") or hrp
			if hrp and head then
				table.insert(targets, {
					model = mob,
					hrp = hrp,
					head = head,
				})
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

-- Phím bật/tắt nhanh (mặc định: K)
local UserInputService = game:GetService("UserInputService")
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
	if auraPart then
		auraPart:Destroy()
		auraPart = nil
	end
end)

RunService.Heartbeat:Connect(performKillAura)
