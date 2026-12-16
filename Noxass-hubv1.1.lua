local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassHubGui", "NoxassBombEspFolder" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== CAU HINH V2 (CHONG LAG) ===================
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 17.5,
	OrbitHeightOffset = 10.8,
	OrbitSpeed = 1.85,
	HeadOrbitRadius = 12.5,
	HeadOrbitHeight = 7.5,
	HeadOrbitSpeed = 1.85,
	OrbitSteerWeight = 0.72,
	DefaultMaxBombs = 100,
	BoostedMaxBombs = 1000,
	PullForce = 380,
	FirePower = 1800,
	ImpactDamageBoost = 20, -- Tang 20x sat thuong / dot cho bom, dao, lua trai
	CatchHandRadius = 9.5,
	GrabScanInterval = 0.25,
	EspRefreshInterval = 0.90,
	WorldScanInterval = 0.25, -- Quet dinh ky chong lag
	MaxWorldScan = 65,
	AvoidRadius = 7.5,
	AvoidPushSpeed = 18,
	-- Bom huy diet
	DestroyerMaxSearchDist = 180,
	DestroyerOrbitRadius = 11.5,
	DestroyerOrbitSpeed = 5.2,
	DestroyerConvergeTime = 2.6,
	DestroyerChaseSpeed = 185,
	-- Phao quy dao (gom toan bo bom -> xoay tach -> dung 2s -> gom 1s -> ban)
	OrbitalMinBombs = 1,
	OrbitalSearchRadius = 280,
	OrbitalMinRadius = 16.5, -- Gioi han vong tron nho nhat rong them ti
	OrbitalGapPerBomb = 3.8,
	OrbitalSpinDuration = 1.2,
	OrbitalHoldDuration = 2.0, -- Dung lai 2s
	OrbitalGatherDuration = 1.0, -- Gom lai trong 1s
	OrbitalHoverHeight = 15,
	-- Orbit Aura
	OrbitAuraRadius = 75,
	OrbitAuraSpinSpeed = 3.6,
	OrbitAuraThrowSpeed = 1800,
	-- Vo Ha Han (Infinity)
	InfinityRadius = 26,
	InfinityBaseRadius = 12,
	InfinityThreshold = 21, -- > 21 thi tach nhau va mo rong ra ti
	InfinityExpandStep = 0.85,
	InfinityRepelSpeed = 240,
	-- Bom nguyen thuy
	PrimalMinBombs = 1,
	PrimalAscendDuration = 1.0,
	PrimalHoverAboveHeight = 42.0,
	PrimalOrbitAboveDuration = 1.8,
	PrimalStartOrbitRadius = 15.0,
	PrimalEndOrbitRadius = 1.2,
	PrimalOrbitAboveSpeed = 6.5,
	PrimalStrikeSpeed = 1400,
	DefaultMaxZoom = LocalPlayer.CameraMaxZoomDistance,
	DefaultMinZoom = LocalPlayer.CameraMinZoomDistance,
	DefaultCameraMode = LocalPlayer.CameraMode,
	Theme = {
		BgDark = Color3.fromRGB(24, 26, 30),
		BgCard = Color3.fromRGB(34, 37, 42),
		BgBtn = Color3.fromRGB(46, 50, 56),
		BorderGray = Color3.fromRGB(95, 100, 108),
		BorderLightGray = Color3.fromRGB(168, 173, 181),
		TextMain = Color3.fromRGB(238, 241, 245),
		TextSub = Color3.fromRGB(165, 170, 178),
		ActiveGray = Color3.fromRGB(122, 128, 138),
		PinkEsp = Color3.fromRGB(255, 105, 180),
	}
}

-- =================== TRANG THAI ===================
local State = {
	MenuOpen = false,
	NapBomActive = false,
	EspBombActive = false,
	UnlockCamActive = false,
	OrbitAuraActive = false,
	InfinityActive = false,
	Damage20xActive = false,
	Limit1000Active = false,
	OrbitalRunning = false,
	PrimalRunning = false,
}

local Bombs = {}
local CachedLooseParts = {}
local OrbitAngle = 0
local ActiveConnections = {}
local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassBombEspFolder"
EspFolder.Parent = CoreGui

-- Bien Phao quy dao
local OrbitalTimer = 0
local OrbitalTargetRoot = nil
local OrbitalBombs = {}
local OrbitalCircleRadius = CONFIG.OrbitalMinRadius
local OrbitalLockedRing = {}

-- Bien Bom nguyen thuy
local PrimalTimer = 0
local PrimalTargetRoot = nil

local function notify(title, text, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title or "noxass hub",
			Text = text or "",
			Duration = duration or 3
		})
	end)
end

local function trackConnection(conn)
	table.insert(ActiveConnections, conn)
	return conn
end

local function getMaxBombCap()
	return State.Limit1000Active and CONFIG.BoostedMaxBombs or CONFIG.DefaultMaxBombs
end

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	return char, root, head
end

local function isPlayerCharacterPart(part)
	if not part or not part:IsA("BasePart") then return false end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and part:IsDescendantOf(plr.Character) then
			return true
		end
	end
	return false
end

local function isIgnoredWorldPart(part)
	if not part or not part:IsA("BasePart") then return true end
	if part.Anchored then return true end
	local char = LocalPlayer.Character
	if char and part:IsDescendantOf(char) then return true end
	if isPlayerCharacterPart(part) then return true end
	if part.Size.Magnitude > 25 then return true end
	return false
end

local function getCombinedName(obj)
	local names = {}
	if obj and obj.Name then table.insert(names, string.lower(obj.Name)) end
	if obj and obj.Parent and obj.Parent ~= Workspace and obj.Parent.Name then
		table.insert(names, string.lower(obj.Parent.Name))
	end
	return table.concat(names, " ")
end

local function getSpecialKind(part)
	if not part then return nil end
	local s = getCombinedName(part)
	if string.find(s, "bomb") or string.find(s, "tnt") or string.find(s, "explos")
		or string.find(s, "grenade") or string.find(s, "missile") or string.find(s, "rocket")
		or string.find(s, "nuke") or string.find(s, "bom")
		or part:GetAttribute("IsBomb") or part:GetAttribute("Bomb") then
		return "BOMB"
	elseif string.find(s, "cleaver") or string.find(s, "knife") or string.find(s, "blade")
		or string.find(s, "sword") or string.find(s, "dao") then
		return "KNIFE"
	elseif string.find(s, "campfire") or string.find(s, "bonfire") or string.find(s, "luatrai")
		or string.find(s, "lua_trai") or string.find(s, "fire") or string.find(s, "flame")
		or part:GetAttribute("IsCampfire") or part:GetAttribute("Campfire") then
		return "CAMPFIRE"
	end
	return nil
end

local function isBombItem(part)
	return getSpecialKind(part) == "BOMB"
end

local function isKnifeOrCampfire(part)
	local k = getSpecialKind(part)
	return k == "KNIFE" or k == "CAMPFIRE"
end

local function isSpecialDamageItem(part)
	local k = getSpecialKind(part)
	return k == "BOMB" or k == "KNIFE" or k == "CAMPFIRE"
end

local function matchesProjectileKeyword(nameStr)
	if not nameStr then return false end
	local s = string.lower(nameStr)
	return string.find(s, "rocket") or string.find(s, "missile") or string.find(s, "bomb")
		or string.find(s, "tnt") or string.find(s, "explosive") or string.find(s, "grenade")
		or string.find(s, "proj") or string.find(s, "warhead") or string.find(s, "nuke")
		or string.find(s, "cleaver") or string.find(s, "knife") or string.find(s, "blade")
		or string.find(s, "dao") or string.find(s, "campfire") or string.find(s, "bonfire")
		or string.find(s, "luatrai") or string.find(s, "lua_trai") or string.find(s, "flame")
end

local function resolveProjectilePart(obj, allowHeldInChar)
	if not obj then return nil end

	if obj:IsA("BasePart") then
		if isIgnoredWorldPart(obj) then return nil end
		if matchesProjectileKeyword(obj.Name)
			or obj:GetAttribute("IsBomb") or obj:GetAttribute("Bomb")
			or obj:GetAttribute("IsRocket") or obj:GetAttribute("IsMissile")
			or obj:GetAttribute("IsCampfire") or obj:GetAttribute("Campfire") then
			return obj
		end
		local parent = obj.Parent
		if parent and parent ~= Workspace then
			if matchesProjectileKeyword(parent.Name) then
				return obj
			end
			if allowHeldInChar and (parent:IsA("Model") or parent:IsA("Folder") or parent:IsA("Tool")) then
				return obj
			end
		end
		return nil
	end

	if obj:IsA("Model") or obj:IsA("Tool") then
		if Players:GetPlayerFromCharacter(obj) then return nil end
		local nameMatched = matchesProjectileKeyword(obj.Name)
		if not nameMatched and not allowHeldInChar then return nil end
		local primary = obj:IsA("Model") and obj.PrimaryPart or nil
		if primary and primary:IsA("BasePart") and not isIgnoredWorldPart(primary) then
			return primary
		end
		for _, child in ipairs(obj:GetChildren()) do
			if child:IsA("BasePart") and not isIgnoredWorldPart(child) then
				return child
			end
		end
	end

	return nil
end

local function refreshLoosePartCache(rootPos)
	table.clear(CachedLooseParts)
	local count = 0
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("BasePart") and not isIgnoredWorldPart(desc) then
			if (desc.Position - rootPos).Magnitude <= CONFIG.OrbitalSearchRadius then
				count += 1
				CachedLooseParts[count] = desc
				if count >= CONFIG.MaxWorldScan then
					break
				end
			end
		end
	end
end

local function applyBoostedProjectileVelocity(part, dirUnit, speed)
	if not part or not part.Parent or part.Anchored then return end
	local unitDir = (dirUnit and dirUnit.Magnitude > 0.01) and dirUnit.Unit or Vector3.new(0, 0, -1)
	local mult = State.Damage20xActive and CONFIG.ImpactDamageBoost or 10
	pcall(function()
		part.AssemblyLinearVelocity = unitDir * speed
		part.AssemblyAngularVelocity = unitDir * (speed * 0.45 * math.min(mult, 20))
	end)
end

local function triggerSkillEndReturn(entry)
	if not entry or not entry.part then return end
	if isKnifeOrCampfire(entry.part) then
		entry.mode = "return_orbit"
		entry.phase = 0
		entry.aimTargetPart = nil
		entry.launchDir = nil
	else
		entry.mode = "orbit"
		entry.phase = 0
		entry.aimTargetPart = nil
		entry.launchDir = nil
	end
end

-- =================== ESP BOM, DAO & LUA TRAI VIEN HONG ===================
local function clearEspVisuals()
	for _, child in ipairs(EspFolder:GetChildren()) do
		pcall(function() child:Destroy() end)
	end
end

local function scanAllProjectilesForEsp()
	local found = {}
	local seen = {}

	local function pushPart(p)
		if p and p:IsA("BasePart") and not p.Anchored and not seen[p] then
			seen[p] = true
			table.insert(found, p)
		end
	end

	local function checkContainer(container)
		if not container then return end
		for _, obj in ipairs(container:GetChildren()) do
			local p = resolveProjectilePart(obj, false)
			if p then
				pushPart(p)
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					local cp = resolveProjectilePart(child, false)
					if cp then
						pushPart(cp)
					end
				end
			end
		end
	end

	for _, folderName in ipairs({ "Bombs", "Rockets", "Missiles", "Campfires", "Active", "Items" }) do
		checkContainer(Workspace:FindFirstChild(folderName))
	end
	checkContainer(Workspace)
	return found
end

local function refreshEspPinkBorders()
	clearEspVisuals()
	if not State.EspBombActive then return end

	for idx, part in ipairs(scanAllProjectilesForEsp()) do
		if part and part.Parent then
			pcall(function()
				local adorneeTarget = (part.Parent and (part.Parent:IsA("Model") or part.Parent:IsA("Tool"))) and part.Parent or part
				local hl = Instance.new("Highlight")
				hl.Name = "NoxassPinkEsp_" .. tostring(idx)
				hl.Adornee = adorneeTarget
				hl.FillColor = CONFIG.Theme.PinkEsp
				hl.FillTransparency = 0.65
				hl.OutlineColor = CONFIG.Theme.PinkEsp
				hl.OutlineTransparency = 0
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				hl.Parent = EspFolder
			end)
		end
	end
end

local function toggleEspBomb()
	State.EspBombActive = not State.EspBombActive
	if State.EspBombActive then
		refreshEspPinkBorders()
		notify("noxass hub v2", "🩷 Bật ESP viền hồng!", 2.5)
	else
		clearEspVisuals()
		notify("noxass hub v2", "🩷 Tắt ESP.", 2.5)
	end
end

-- =================== CHON MUC TIEU GAN TAM NGAM ===================
local function getCrosshairAimData()
	local cam = Workspace.CurrentCamera
	local char, root = getCharacterParts()
	local aimOrigin = (root and root.Position) or Vector3.zero
	local aimDir = Vector3.new(0, 0, -1)
	local centerScreen = Vector2.new(640, 360)

	if cam then
		local vpSize = cam.ViewportSize
		centerScreen = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
		local ray = cam:ViewportPointToRay(centerScreen.X, centerScreen.Y)
		aimOrigin = ray.Origin
		aimDir = ray.Direction.Unit
	elseif root then
		aimDir = root.CFrame.LookVector.Unit
	end

	local params = RaycastParams.new()
	if char then
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Exclude
	end
	local result = Workspace:Raycast((root and root.Position) or aimOrigin, aimDir * 500, params)
	local farPoint = result and result.Position or (((root and root.Position) or aimOrigin) + aimDir * 120)
	return farPoint, aimDir, centerScreen, aimOrigin
end

local function findPlayerClosestToCrosshair()
	local cam = Workspace.CurrentCamera
	local _, aimDir, centerScreen, aimOrigin = getCrosshairAimData()
	local bestPlr = nil
	local bestRoot = nil
	local bestScore = math.huge

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local pRoot = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
			if pRoot and pRoot:IsA("BasePart") and (not hum or hum.Health > 0) then
				local toTarget = pRoot.Position - aimOrigin
				local dist = toTarget.Magnitude
				if dist > 0.1 then
					local screenScore = math.huge
					if cam then
						local screenPos, onScreen = cam:WorldToViewportPoint(pRoot.Position)
						if onScreen and screenPos.Z > 0 then
							screenScore = (Vector2.new(screenPos.X, screenPos.Y) - centerScreen).Magnitude + (dist * 0.15)
						end
					end
					local angleDeg = math.deg(math.acos(math.clamp(aimDir:Dot(toTarget.Unit), -1, 1)))
					local score = math.min(screenScore, (angleDeg * 18) + (dist * 0.25))
					if score < bestScore then
						bestScore = score
						bestRoot = pRoot
						bestPlr = plr
					end
				end
			end
		end
	end

	return bestRoot, bestPlr
end

local function getOtherPlayerRoots(maxDistFromMe)
	local _, root = getCharacterParts()
	local myPos = root and root.Position or nil
	local targets = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local pRoot = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
			if pRoot and pRoot:IsA("BasePart") and (not hum or hum.Health > 0) then
				if not myPos or not maxDistFromMe or ((pRoot.Position - myPos).Magnitude <= maxDistFromMe) then
					table.insert(targets, pRoot)
				end
			end
		end
	end

	return targets
end

-- =================== QUAN LY DAN (BOM, DAO, LUA TRAI) ===================
local function getBombEntry(part)
	for _, entry in ipairs(Bombs) do
		if entry.part == part then return entry end
	end
	return nil
end

local function addBomb(part, headOrbit, bypassCap)
	if not part or not part.Parent or isIgnoredWorldPart(part) then return nil end
	local existing = getBombEntry(part)
	if existing then
		if headOrbit then
			existing.headOrbit = true
			existing.mode = "orbit"
		end
		return existing
	end
	local cap = getMaxBombCap()
	if not bypassCap and #Bombs >= cap then return nil end
	local entry = {
		part = part,
		headOrbit = headOrbit and true or false,
		headAngle = (#Bombs + 1) * 1.2,
		mode = "orbit",
		launchDir = nil,
		aimTargetPart = nil,
		phase = 0,
		captureGrace = 0.25,
		slotIndex = #Bombs + 1,
		slotTotal = 1,
	}
	table.insert(Bombs, entry)
	return entry
end

local function getGrabbedBombsOnly()
	local char, root, head = getCharacterParts()
	local found, seen = {}, {}
	if not char then return found end

	local function push(p)
		if p and not seen[p] then
			seen[p] = true
			table.insert(found, p)
		end
	end

	for _, item in ipairs(char:GetChildren()) do
		local resolved = resolveProjectilePart(item, true)
		if resolved then push(resolved)
		elseif item:IsA("Tool") then
			for _, child in ipairs(item:GetChildren()) do
				local p = resolveProjectilePart(child, true)
				if p then push(p) end
			end
		end
	end

	local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	local handPos = (rightHand and rightHand.Position) or (leftHand and leftHand.Position) or (head and head.Position) or (root and root.Position)

	if handPos then
		for _, obj in ipairs(Workspace:GetChildren()) do
			local p = resolveProjectilePart(obj, false)
			if p and (p.Position - handPos).Magnitude <= CONFIG.CatchHandRadius then push(p)
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					local cp = resolveProjectilePart(child, false)
					if cp and (cp.Position - handPos).Magnitude <= CONFIG.CatchHandRadius then push(cp) end
				end
			end
		end
	end

	return found
end

local function moveBombSmooth(part, targetPos, maxSpeed, dodgeVec, gentleCapture)
	if not part or not part.Parent or part.Anchored then return end
	local toTarget = targetPos - part.Position
	local dist = toTarget.Magnitude
	local desiredVel = Vector3.zero
	if dist > 0.35 then
		local capSpeed = gentleCapture and math.min(maxSpeed, 70) or math.min(maxSpeed, 180)
		local dampSpeed = math.clamp(dist * (gentleCapture and 4.8 or 8.5), 10, capSpeed)
		desiredVel = toTarget.Unit * dampSpeed
	end
	if dodgeVec and dodgeVec.Magnitude > 0.01 then
		desiredVel = desiredVel + (dodgeVec.Unit * (gentleCapture and 6 or CONFIG.AvoidPushSpeed))
	end
	pcall(function()
		local alpha = gentleCapture and 0.25 or 0.45
		part.AssemblyLinearVelocity = part.AssemblyLinearVelocity:Lerp(desiredVel, alpha)
		part.AssemblyAngularVelocity = part.AssemblyAngularVelocity:Lerp(Vector3.zero, alpha)
	end)
end

local function applyCameraState()
	pcall(function()
		if State.UnlockCamActive then
			LocalPlayer.CameraMode = Enum.CameraMode.Classic
			LocalPlayer.CameraMinZoomDistance = 4
			LocalPlayer.CameraMaxZoomDistance = math.max(CONFIG.DefaultMaxZoom or 128, 128)
		else
			LocalPlayer.CameraMode = CONFIG.DefaultCameraMode or Enum.CameraMode.Classic
			LocalPlayer.CameraMinZoomDistance = CONFIG.DefaultMinZoom or 0.5
			LocalPlayer.CameraMaxZoomDistance = CONFIG.DefaultMaxZoom or 128
		end
	end)
end

-- Bao ve chong vat vang trung / grab / gay sat thuong khi bat Vo Ha Han
local function enforceInfinityShield()
	local char, root = getCharacterParts()
	if not char or not root then return end

	pcall(function()
		for _, obj in ipairs(char:GetDescendants()) do
			if obj:IsA("BodyMover") or obj:IsA("LinearVelocity") or obj:IsA("VectorForce")
				or obj:IsA("AlignPosition") or obj:IsA("Torque") or obj:IsA("Constraint") then
				obj:Destroy()
			end
		end

		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			if hum.PlatformStand then hum.PlatformStand = false end
			if hum.Sit then hum.Sit = false end
			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end

		if root.AssemblyLinearVelocity.Magnitude > 85 or root.AssemblyAngularVelocity.Magnitude > 30 then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end)
end

-- =================== CAC CHUC NANG V2 ===================
local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub v2", "Chưa có bom/dao/lửa trại nào để khai hỏa!", 2.5)
		return
	end
	local farPoint, _, _, aimOrigin = getCrosshairAimData()
	local fired = 0
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			local delta = farPoint - entry.part.Position
			local dir = delta.Magnitude > 0.2 and delta.Unit or (farPoint - aimOrigin).Unit
			entry.headOrbit = false
			entry.mode = "fire"
			entry.launchDir = dir
			entry.phase = 0
			fired += 1
		end
	end
	notify("noxass hub v2", "🔥 Khai hỏa " .. tostring(fired) .. " đạn!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombsOnly()) do
			addBomb(b, true)
		end
		notify("noxass hub v2", "👍 Bật Nạp bom/dao/lửa trại!", 2.5)
	else
		notify("noxass hub v2", "👍 Tắt Nạp bom.", 2.5)
	end
end

local function toggleLimit1000()
	State.Limit1000Active = not State.Limit1000Active
	notify("noxass hub v2", State.Limit1000Active and "📦 Giới hạn spawn: 1000!" or "📦 Giới hạn spawn: 100.", 2.5)
end

local function actionBomHuyDiet()
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then table.insert(valid, entry) end
	end
	if #valid == 0 then notify("noxass hub v2", "🎯 Cần nạp bom/dao/lửa trại trước!", 2.5); return end
	local targets = getOtherPlayerRoots(CONFIG.DestroyerMaxSearchDist)
	if #targets == 0 then targets = getOtherPlayerRoots(nil) end
	if #targets == 0 then notify("noxass hub v2", "🎯 Không tìm thấy người chơi khác!", 2.5); return end
	local chosen = findPlayerClosestToCrosshair() or targets[1]
	for idx, entry in ipairs(valid) do
		entry.headOrbit = false
		entry.mode = "destroyer_orbit"
		entry.aimTargetPart = chosen
		entry.slotIndex = idx
		entry.slotTotal = #valid
		entry.phase = 0
	end
	notify("noxass hub v2", "🎯 Bom hủy diệt khóa " .. tostring(chosen.Parent.Name) .. "!", 3)
end

-- Phao quy dao: lay toan bo bom -> xoay tach -> dung 2s -> gom lai trong 1s -> ban muc tieu gan tam ngam
local function actionPhaoQuyDao()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub v2", "☠️ Chiêu đang chạy!", 2)
		return
	end
	local char, root = getCharacterParts()
	if not char or not root then return end

	refreshLoosePartCache(root.Position)
	local foundBombs = {}
	local seen = {}

	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored and isBombItem(entry.part) then
			if (entry.part.Position - root.Position).Magnitude <= CONFIG.OrbitalSearchRadius and not seen[entry.part] then
				seen[entry.part] = true
				table.insert(foundBombs, entry.part)
			end
		end
	end

	for _, p in ipairs(CachedLooseParts) do
		if #foundBombs >= 45 then break end
		if p and p.Parent and not p.Anchored and isBombItem(p) and not seen[p] then
			seen[p] = true
			table.insert(foundBombs, p)
		end
	end

	if #foundBombs < CONFIG.OrbitalMinBombs then
		notify("noxass hub v2", "☠️ Không tìm thấy quả bom nào quanh đây!", 2.5)
		return
	end

	OrbitalBombs = foundBombs
	OrbitalCircleRadius = math.max(CONFIG.OrbitalMinRadius, (#OrbitalBombs * CONFIG.OrbitalGapPerBomb) / (2 * math.pi))
	OrbitalTargetRoot = findPlayerClosestToCrosshair() or getOtherPlayerRoots(nil)[1]
	OrbitalTimer = 0
	State.OrbitalRunning = true

	local center = root.Position + Vector3.new(0, CONFIG.OrbitalHoverHeight, 0)
	table.clear(OrbitalLockedRing)
	for i = 1, #OrbitalBombs do
		local ang = ((i - 1) / #OrbitalBombs) * (math.pi * 2)
		OrbitalLockedRing[i] = center + Vector3.new(math.cos(ang) * OrbitalCircleRadius, 0, math.sin(ang) * OrbitalCircleRadius)
	end

	notify("noxass hub v2", "☠️ Gom " .. tostring(#OrbitalBombs) .. " bom! Xoay -> dừng 2s -> gom 1s -> bắn!", 3)
end

-- Quăng Orbit Aura vào mục tiêu gần tâm ngắm nhất
local function actionQuangOrbitAura()
	local char, root = getCharacterParts()
	if not char or not root then return end
	refreshLoosePartCache(root.Position)
	local farPoint, aimDir = getCrosshairAimData()
	local targetRoot = findPlayerClosestToCrosshair()
	local aimPos = (targetRoot and targetRoot.Parent and targetRoot.Position) or farPoint

	local launched = 0
	for _, p in ipairs(CachedLooseParts) do
		if p and p.Parent and not p.Anchored and (p.Position - root.Position).Magnitude <= CONFIG.OrbitAuraRadius then
			local dir = aimPos - p.Position
			if dir.Magnitude < 0.1 then dir = aimDir end
			applyBoostedProjectileVelocity(p, dir, CONFIG.OrbitAuraThrowSpeed)
			launched += 1
		end
	end
	notify("noxass hub v2", "🌀 Đã quăng " .. tostring(launched) .. " mục tiêu vào tâm ngắm!", 2.5)
end

local function actionBomNguyenThuy()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub v2", "🤓 Chiêu đang chạy!", 2)
		return
	end
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then table.insert(valid, entry) end
	end
	if #valid < CONFIG.PrimalMinBombs then
		notify("noxass hub v2", "🤓 Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
		return
	end
	local targetRoot = findPlayerClosestToCrosshair() or getOtherPlayerRoots(nil)[1]
	if not targetRoot then
		notify("noxass hub v2", "🤓 Không tìm thấy mục tiêu nào!", 2.5)
		return
	end
	PrimalTargetRoot = targetRoot
	PrimalTimer = 0
	State.PrimalRunning = true
	for idx, entry in ipairs(valid) do
		entry.headOrbit = false
		entry.mode = "primal_ascend"
		entry.aimTargetPart = targetRoot
		entry.slotIndex = idx
		entry.slotTotal = #valid
		entry.phase = 0
	end
	notify("noxass hub v2", "🤓 Bom nguyên thủy khóa " .. tostring(targetRoot.Parent.Name) .. "!", 3)
end

local function toggleOrbitAura()
	State.OrbitAuraActive = not State.OrbitAuraActive
	notify("noxass hub v2", State.OrbitAuraActive and "🌀 Bật Orbit Aura!" or "🌀 Tắt Orbit Aura.", 2.5)
end

local function toggleInfinityMode()
	State.InfinityActive = not State.InfinityActive
	notify("noxass hub v2", State.InfinityActive and "🌀 Bật Vô Hạ Hạn (chống grab/văng, >21 tách & rộng)!" or "🌀 Tắt Vô Hạ Hạn.", 2.5)
end

local function toggleDamage20x()
	State.Damage20xActive = not State.Damage20xActive
	notify("noxass hub v2", State.Damage20xActive and "🔥 Bật 20x sát thương & đốt (Bom/Dao/Lửa trại)!" or "🔥 Tắt 20x sát thương & đốt.", 2.5)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	notify("noxass hub v2", State.UnlockCamActive and "📷 Đã bật Unlock cam." or "📷 Đã tắt Unlock cam.", 2.5)
end

-- =================== GIAO DIEN V2 ===================
local function makeDraggable(dragHandle, targetFrame)
	local dragging = false
	local dragInput = nil
	local dragStart = Vector2.zero
	local startPos = targetFrame.Position

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = targetFrame.Position
		end
	end)

	dragHandle.InputChanged:Connect(function(input)
		if input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == dragInput then
			dragging = false
			dragInput = nil
		end
	end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassHubGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local function addStroke(instance, thickness, light)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 1.4
	s.Color = light and CONFIG.Theme.BorderLightGray or CONFIG.Theme.BorderGray
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = instance
	return s
end

local function addCorner(instance, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = instance
	return c
end

local LogoButton = Instance.new("TextButton")
LogoButton.Name = "NoxassLogoButton"
LogoButton.Size = UDim2.new(0, CONFIG.LogoSize, 0, CONFIG.LogoSize)
LogoButton.Position = UDim2.new(0, 16, 0.35, 0)
LogoButton.BackgroundColor3 = CONFIG.Theme.BgCard
LogoButton.Text = "🔪"
LogoButton.TextSize = 22
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 248, 0, 245)
MainFrame.Position = UDim2.new(0, 72, 0.14, 0)
MainFrame.BackgroundColor3 = CONFIG.Theme.BgDark
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 14)
addStroke(MainFrame, 1.8, false)

local HeaderFrame = Instance.new("Frame")
HeaderFrame.Size = UDim2.new(1, 0, 0, 42)
HeaderFrame.BackgroundColor3 = CONFIG.Theme.BgCard
HeaderFrame.BorderSizePixel = 0
HeaderFrame.Parent = MainFrame
addCorner(HeaderFrame, 14)
addStroke(HeaderFrame, 1.2, true)
makeDraggable(HeaderFrame, MainFrame)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 0, 19)
TitleLabel.Position = UDim2.new(0, 12, 0, 4)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "🔪 noxass hub"
TitleLabel.TextColor3 = CONFIG.Theme.TextMain
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = HeaderFrame

local VersionLabel = Instance.new("TextLabel")
VersionLabel.Size = UDim2.new(1, -44, 0, 13)
VersionLabel.Position = UDim2.new(0, 13, 0, 23)
VersionLabel.BackgroundTransparency = 1
VersionLabel.Text = "v2"
VersionLabel.TextColor3 = CONFIG.Theme.TextSub
VersionLabel.TextSize = 10
VersionLabel.Font = Enum.Font.GothamMedium
VersionLabel.TextXAlignment = Enum.TextXAlignment.Left
VersionLabel.Parent = HeaderFrame

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -35, 0.5, -14)
CloseBtn.BackgroundColor3 = CONFIG.Theme.BgBtn
CloseBtn.Text = "✕"
CloseBtn.TextColor3 = CONFIG.Theme.TextMain
CloseBtn.TextSize = 13
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = HeaderFrame
addCorner(CloseBtn, 8)
addStroke(CloseBtn, 1.2, true)

local ScrollHolder = Instance.new("ScrollingFrame")
ScrollHolder.Name = "MenuScrollHolder"
ScrollHolder.Size = UDim2.new(1, -14, 1, -50)
ScrollHolder.Position = UDim2.new(0, 7, 0, 46)
ScrollHolder.BackgroundTransparency = 1
ScrollHolder.BorderSizePixel = 0
ScrollHolder.ScrollBarThickness = 4
ScrollHolder.ScrollBarImageColor3 = CONFIG.Theme.BorderLightGray
ScrollHolder.ScrollingDirection = Enum.ScrollingDirection.Y
ScrollHolder.ElasticBehavior = Enum.ElasticBehavior.Always
ScrollHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollHolder.Parent = MainFrame

local ListHolder = Instance.new("Frame")
ListHolder.Size = UDim2.new(1, -6, 0, 0)
ListHolder.AutomaticSize = Enum.AutomaticSize.Y
ListHolder.BackgroundTransparency = 1
ListHolder.Parent = ScrollHolder

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6)
Layout.FillDirection = Enum.FillDirection.Vertical
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = ListHolder

local refreshCallbacks = {}

local function makeButton(order, text, isToggle, getActiveFn, onClickFn)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 35)
	btn.BackgroundColor3 = CONFIG.Theme.BgBtn
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = ListHolder
	addCorner(btn, 10)
	local stroke = addStroke(btn, 1.3, false)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(isToggle and 0.72 or 1, -20, 1, 0)
	label.Position = UDim2.new(0, 12, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = CONFIG.Theme.TextMain
	label.TextSize = 13
	label.Font = Enum.Font.GothamSemibold
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = btn

	local badge
	if isToggle then
		badge = Instance.new("TextLabel")
		badge.Size = UDim2.new(0.24, -8, 1, 0)
		badge.Position = UDim2.new(0.74, 0, 0, 0)
		badge.BackgroundTransparency = 1
		badge.Text = "OFF"
		badge.TextColor3 = CONFIG.Theme.TextSub
		badge.TextSize = 12
		badge.Font = Enum.Font.GothamBold
		badge.TextXAlignment = Enum.TextXAlignment.Right
		badge.Parent = btn
	end

	local function refresh()
		if isToggle and getActiveFn then
			local active = getActiveFn()
			if active then
				btn.BackgroundColor3 = CONFIG.Theme.ActiveGray
				badge.Text = "ON"
				badge.TextColor3 = CONFIG.Theme.TextMain
				stroke.Color = CONFIG.Theme.BorderLightGray
				stroke.Thickness = 1.6
			else
				btn.BackgroundColor3 = CONFIG.Theme.BgBtn
				badge.Text = "OFF"
				badge.TextColor3 = CONFIG.Theme.TextSub
				stroke.Color = CONFIG.Theme.BorderGray
				stroke.Thickness = 1.3
			end
		else
			btn.BackgroundColor3 = CONFIG.Theme.BgCard
			stroke.Color = CONFIG.Theme.BorderLightGray
			stroke.Thickness = 1.4
		end
	end

	btn.MouseButton1Click:Connect(function()
		onClickFn()
		for _, fn in ipairs(refreshCallbacks) do fn() end
	end)

	table.insert(refreshCallbacks, refresh)
	refresh()
	return refresh
end

makeButton(1, "Khai hỏa 🔥", false, nil, actionKhaiHoa)
makeButton(2, "Nạp bom 👍", true, function() return State.NapBomActive end, toggleNapBom)
makeButton(3, "ESP bom 🩷", true, function() return State.EspBombActive end, toggleEspBomb)
makeButton(4, "Bom hủy diệt 🎯", false, nil, actionBomHuyDiet)
makeButton(5, "Pháo quỹ đạo ☠️", false, nil, actionPhaoQuyDao)
makeButton(6, "Bom nguyên thủy 🤓", false, nil, actionBomNguyenThuy)
makeButton(7, "Orbit Aura 🌀", true, function() return State.OrbitAuraActive end, toggleOrbitAura)
makeButton(8, "Quăng Orbit vào tâm 🎯", false, nil, actionQuangOrbitAura)
makeButton(9, "Vô Hạ Hạn 🌀", true, function() return State.InfinityActive end, toggleInfinityMode)
makeButton(10, "Dame/Đốt 20x 🔥", true, function() return State.Damage20xActive end, toggleDamage20x)
makeButton(11, "Giới hạn 100->1000 📦", true, function() return State.Limit1000Active end, toggleLimit1000)
makeButton(12, "Unlock cam 📷", true, function() return State.UnlockCamActive end, toggleUnlockCam)

LogoButton.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

-- =================== VONG LAP CHINH ===================
local grabScanAccum = 0
local espScanAccum = 0
local worldScanAccum = 0
local dmgPulseAccum = 0
local auraSpinAngle = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))
	local farAimPoint, currentAimDir = getCrosshairAimData()

	if State.InfinityActive then
		enforceInfinityShield()
	end

	if State.UnlockCamActive then
		pcall(function()
			if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
				LocalPlayer.CameraMode = Enum.CameraMode.Classic
			end
			if LocalPlayer.CameraMinZoomDistance < 4 then
				LocalPlayer.CameraMinZoomDistance = 4
			end
		end)
	end

	if State.EspBombActive then
		espScanAccum += dt
		if espScanAccum >= CONFIG.EspRefreshInterval then
			espScanAccum = 0
			refreshEspPinkBorders()
		end
	end

	grabScanAccum += dt
	if State.NapBomActive and grabScanAccum >= CONFIG.GrabScanInterval then
		grabScanAccum = 0
		for _, b in ipairs(getGrabbedBombsOnly()) do
			if not getBombEntry(b) then addBomb(b, true) end
		end
	end

	worldScanAccum += dt
	if (State.OrbitAuraActive or State.InfinityActive or State.Damage20xActive) and worldScanAccum >= CONFIG.WorldScanInterval then
		worldScanAccum = 0
		refreshLoosePartCache(rootPos)
	end

	-- Xu ly Phao quy dao: xoay tach -> dung 2s -> gom lai trong 1s -> ban muc tieu gan tam ngam
	if State.OrbitalRunning then
		OrbitalTimer += dt
		if not OrbitalTargetRoot or not OrbitalTargetRoot.Parent then
			OrbitalTargetRoot = findPlayerClosestToCrosshair()
		end

		local spinEnd = CONFIG.OrbitalSpinDuration
		local holdEnd = spinEnd + CONFIG.OrbitalHoldDuration
		local gatherEnd = holdEnd + CONFIG.OrbitalGatherDuration

		if OrbitalTimer < spinEnd then
			local center = rootPos + Vector3.new(0, CONFIG.OrbitalHoverHeight, 0)
			local rot = OrbitalTimer * 3.5
			local totalB = math.max(#OrbitalBombs, 1)
			for i, b in ipairs(OrbitalBombs) do
				if b and b.Parent and not b.Anchored then
					local ang = rot + (((i - 1) / totalB) * math.pi * 2)
					local goal = center + Vector3.new(math.cos(ang) * OrbitalCircleRadius, 0, math.sin(ang) * OrbitalCircleRadius)
					moveBombSmooth(b, goal, CONFIG.PullForce * 1.4, Vector3.zero, false)
				end
			end
		elseif OrbitalTimer < holdEnd then
			-- Dung lai 2s o vong tron to
			local center = rootPos + Vector3.new(0, CONFIG.OrbitalHoverHeight, 0)
			local totalB = math.max(#OrbitalBombs, 1)
			for i, b in ipairs(OrbitalBombs) do
				if b and b.Parent and not b.Anchored then
					local ang = ((i - 1) / totalB) * math.pi * 2
					local goal = center + Vector3.new(math.cos(ang) * OrbitalCircleRadius, 0, math.sin(ang) * OrbitalCircleRadius)
					moveBombSmooth(b, goal, CONFIG.PullForce * 1.5, Vector3.zero, false)
				end
			end
		elseif OrbitalTimer < gatherEnd then
			-- Gom lai trong 1s (tach nhe xiu tranh ket nhau)
			local gatherCenter = rootPos + Vector3.new(0, 11, 0) + (currentAimDir * 7)
			for i, b in ipairs(OrbitalBombs) do
				if b and b.Parent and not b.Anchored then
					local spread = Vector3.new(math.cos(i * 1.7) * 1.8, math.sin(i * 1.7) * 1.8, math.sin(i) * 1.2)
					moveBombSmooth(b, gatherCenter + spread, CONFIG.PullForce * 1.6, Vector3.zero, false)
				end
			end
		else
			-- Ban thang vao muc tieu gan tam ngam nhat
			local targetPos = (OrbitalTargetRoot and OrbitalTargetRoot.Parent and OrbitalTargetRoot.Position) or farAimPoint
			for _, b in ipairs(OrbitalBombs) do
				if b and b.Parent and not b.Anchored then
					local delta = targetPos - b.Position
					local dir = delta.Magnitude > 0.2 and delta.Unit or currentAimDir
					applyBoostedProjectileVelocity(b, dir, CONFIG.FirePower)
				end
			end
			State.OrbitalRunning = false
			OrbitalBombs = {}
			OrbitalTargetRoot = nil
			notify("noxass hub v2", "☠️ Pháo quỹ đạo đã bắn trúng tâm ngắm!", 2)
		end
	end

	-- Xu ly Bom nguyen thuy
	if State.PrimalRunning then
		PrimalTimer += dt
		if not PrimalTargetRoot or not PrimalTargetRoot.Parent then
			PrimalTargetRoot = findPlayerClosestToCrosshair()
		end
		local ascendEnd = CONFIG.PrimalAscendDuration
		local diveStart = ascendEnd + CONFIG.PrimalOrbitAboveDuration
		if PrimalTimer >= diveStart then
			for _, entry in ipairs(Bombs) do
				if (entry.mode == "primal_ascend" or entry.mode == "primal_orbit_above") and entry.part and entry.part.Parent and not entry.part.Anchored then
					entry.mode = "primal_track_strike"
					entry.phase = 0
					entry.aimTargetPart = PrimalTargetRoot
				end
			end
			State.PrimalRunning = false
		elseif PrimalTimer >= ascendEnd then
			for _, entry in ipairs(Bombs) do
				if entry.mode == "primal_ascend" then
					entry.mode = "primal_orbit_above"
					entry.aimTargetPart = PrimalTargetRoot
				end
			end
		end
	end

	auraSpinAngle = (auraSpinAngle + CONFIG.OrbitAuraSpinSpeed * dt) % (math.pi * 2)

	-- Xu ly Vo Ha Han: vat the lai gan neu ko phai bom/dao/lua trai se bi hat di; 3 loai do vao quy dao (>21 tach & mo rong)
	if State.InfinityActive then
		local orbitItems = {}
		for _, p in ipairs(CachedLooseParts) do
			if p and p.Parent and not p.Anchored and (p.Position - rootPos).Magnitude <= CONFIG.InfinityRadius then
				if isSpecialDamageItem(p) then
					table.insert(orbitItems, p)
				else
					local pushDir = p.Position - rootPos
					if pushDir.Magnitude < 0.1 then pushDir = currentAimDir end
					pcall(function()
						p.AssemblyLinearVelocity = pushDir.Unit * CONFIG.InfinityRepelSpeed
					end)
				end
			end
		end

		local nSpecial = #orbitItems
		if nSpecial > 0 then
			local r = CONFIG.InfinityBaseRadius
			local ySpread = 0
			if nSpecial > CONFIG.InfinityThreshold then
				r = CONFIG.InfinityBaseRadius + ((nSpecial - CONFIG.InfinityThreshold) * CONFIG.InfinityExpandStep)
				ySpread = 2.8
			end
			for idx, item in ipairs(orbitItems) do
				local ang = auraSpinAngle + (((idx - 1) / nSpecial) * math.pi * 2)
				local yOff = 2.5 + ((nSpecial > CONFIG.InfinityThreshold) and (math.sin(idx * 1.4) * ySpread) or 0)
				local goal = rootPos + Vector3.new(math.cos(ang) * r, yOff, math.sin(ang) * r)
				moveBombSmooth(item, goal, CONFIG.PullForce * 1.3, Vector3.zero, false)
			end
		end
	end

	-- Xu ly Orbit Aura: gom vat the hoac nguoi choi trong ban kinh quay xung quanh
	if State.OrbitAuraActive and not State.OrbitalRunning then
		local auraTargets = {}
		for _, p in ipairs(CachedLooseParts) do
			if p and p.Parent and not p.Anchored and (p.Position - rootPos).Magnitude <= CONFIG.OrbitAuraRadius then
				table.insert(auraTargets, p)
			end
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer and plr.Character then
				local pRoot = plr.Character:FindFirstChild("HumanoidRootPart")
				if pRoot and not pRoot.Anchored and (pRoot.Position - rootPos).Magnitude <= CONFIG.OrbitAuraRadius then
					table.insert(auraTargets, pRoot)
				end
			end
		end

		local totalAura = #auraTargets
		if totalAura > 0 then
			local auraR = math.max(13, totalAura * 0.45)
			for idx, item in ipairs(auraTargets) do
				local ang = -auraSpinAngle + (((idx - 1) / totalAura) * math.pi * 2)
				local goal = rootPos + Vector3.new(math.cos(ang) * auraR, 4, math.sin(ang) * auraR)
				moveBombSmooth(item, goal, CONFIG.PullForce * 1.2, Vector3.zero, false)
			end
		end
	end

	-- Tang 20x sat thuong / dot cho Bom, Dao, Lua trai
	if State.Damage20xActive then
		dmgPulseAccum += dt
		if dmgPulseAccum >= 0.12 then
			dmgPulseAccum = 0
			for _, p in ipairs(CachedLooseParts) do
				if p and p.Parent and not p.Anchored and isSpecialDamageItem(p) then
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and plr.Character then
							local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")
							if tRoot and (tRoot.Position - p.Position).Magnitude <= 10 then
								pcall(function()
									if typeof(firetouchinterest) == "function" then
										for _ = 1, CONFIG.ImpactDamageBoost do
											firetouchinterest(p, tRoot, 0)
											firetouchinterest(p, tRoot, 1)
										end
									end
									local push = tRoot.Position - p.Position
									if push.Magnitude < 0.1 then push = Vector3.new(0, 1, 0) end
									p.AssemblyLinearVelocity = push.Unit * 170
								end)
							end
						end
					end
				end
			end
		end
	end

	OrbitAngle = (OrbitAngle + CONFIG.OrbitSpeed * dt) % (math.pi * 2)
	local total = #Bombs
	for i = total, 1, -1 do
		local entry = Bombs[i]
		local part = entry.part
		if not part or not part.Parent or part.Anchored then
			table.remove(Bombs, i)
		else
			if entry.captureGrace and entry.captureGrace > 0 then
				entry.captureGrace = math.max(0, entry.captureGrace - dt)
			end
			local gentleCapture = (entry.captureGrace and entry.captureGrace > 0) and true or false
			local avoidVec = Vector3.zero
			for j = 1, total do
				if i ~= j then
					local other = Bombs[j]
					if other and other.part and other.part.Parent and not other.part.Anchored then
						local diff = part.Position - other.part.Position
						local d = diff.Magnitude
						if d < CONFIG.AvoidRadius then
							avoidVec += (d > 0.05 and diff.Unit or Vector3.new(1, 0.15, 0).Unit) * (((CONFIG.AvoidRadius - d) / CONFIG.AvoidRadius) * 1.15)
						end
					end
				end
			end

			if entry.mode == "fire" then
				entry.phase += dt
				applyBoostedProjectileVelocity(part, entry.launchDir or currentAimDir, CONFIG.FirePower)
				if entry.phase > 1.6 then
					triggerSkillEndReturn(entry)
				end
			elseif entry.mode == "destroyer_orbit" then
				entry.phase += dt
				local tRoot = entry.aimTargetPart
				if not tRoot or not tRoot.Parent then
					triggerSkillEndReturn(entry)
				else
					local tPos = tRoot.Position
					local convergeRatio = math.clamp(entry.phase / CONFIG.DestroyerConvergeTime, 0, 1)
					local curR = math.max(0.8, CONFIG.DestroyerOrbitRadius * (1 - convergeRatio * 0.92))
					local ang = ((((entry.slotIndex or i) - 1) / math.max(entry.slotTotal or total, 1)) * math.pi * 2) + (entry.phase * CONFIG.DestroyerOrbitSpeed)
					local goalPos = tPos + Vector3.new(math.cos(ang) * curR, 1.2 * (1 - convergeRatio * 0.7), math.sin(ang) * curR)
					local delta = goalPos - part.Position
					local spd = (tPos - part.Position).Magnitude <= 4.0 and CONFIG.FirePower or math.clamp(delta.Magnitude * 8.5, 32, CONFIG.DestroyerChaseSpeed)
					applyBoostedProjectileVelocity(part, delta.Magnitude > 0.1 and delta or (tPos - part.Position), spd)
					if entry.phase > 4.2 then
						triggerSkillEndReturn(entry)
					end
				end
			elseif entry.mode == "primal_ascend" then
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				local highHoverPos = ((tRoot and tRoot.Parent and tRoot.Position) or rootPos) + Vector3.new(0, CONFIG.PrimalHoverAboveHeight, 0)
				local aRatio = math.clamp(PrimalTimer / CONFIG.PrimalAscendDuration, 0, 1)
				local r = CONFIG.PrimalStartOrbitRadius * (1 - aRatio * 0.4)
				local baseAng = (((entry.slotIndex or i) - 1) / math.max(entry.slotTotal or total, 1)) * (math.pi * 2)
				local delta = (highHoverPos + Vector3.new(math.cos(OrbitAngle + baseAng) * r, 0, math.sin(OrbitAngle + baseAng) * r)) - part.Position
				pcall(function()
					part.AssemblyLinearVelocity = delta.Magnitude > 0.2 and (delta.Unit * math.clamp(delta.Magnitude * 6.5, 45, 220)) or Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			elseif entry.mode == "primal_orbit_above" then
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				local highHoverPos = ((tRoot and tRoot.Parent and tRoot.Position) or rootPos) + Vector3.new(0, CONFIG.PrimalHoverAboveHeight, 0)
				local orbitElapsed = math.max(0, PrimalTimer - CONFIG.PrimalAscendDuration)
				local shrinkRatio = math.clamp(orbitElapsed / CONFIG.PrimalOrbitAboveDuration, 0, 1)
				local curR = CONFIG.PrimalStartOrbitRadius * (1 - shrinkRatio) + (CONFIG.PrimalEndOrbitRadius * shrinkRatio)
				local ang = ((((entry.slotIndex or i) - 1) / math.max(entry.slotTotal or total, 1)) * math.pi * 2) + (orbitElapsed * CONFIG.PrimalOrbitAboveSpeed)
				local delta = (highHoverPos + Vector3.new(math.cos(ang) * curR, 0, math.sin(ang) * curR)) - part.Position
				pcall(function()
					part.AssemblyLinearVelocity = delta.Magnitude > 0.15 and (delta.Unit * math.clamp(delta.Magnitude * 8, 55, 260)) or Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			elseif entry.mode == "primal_track_strike" then
				entry.phase += dt
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				local dir = currentAimDir
				if tRoot and tRoot.Parent then
					local delta = tRoot.Position - part.Position
					if delta.Magnitude > 0.15 then dir = delta.Unit end
				end
				applyBoostedProjectileVelocity(part, dir, CONFIG.PrimalStrikeSpeed)
				if entry.phase > 3.2 then
					triggerSkillEndReturn(entry)
				end
			elseif entry.mode == "return_orbit" then
				local ang = OrbitAngle + (((math.pi * 2) / math.max(total, 1)) * i)
				local returnGoal = rootPos + Vector3.new(math.cos(ang) * CONFIG.OrbitRadius, CONFIG.OrbitHeightOffset, math.sin(ang) * CONFIG.OrbitRadius)
				moveBombSmooth(part, returnGoal, CONFIG.PullForce * 1.4, avoidVec, false)
				if (returnGoal - part.Position).Magnitude <= 5.5 then
					entry.mode = "orbit"
				end
			elseif entry.headOrbit then
				entry.headAngle = (entry.headAngle + CONFIG.HeadOrbitSpeed * dt) % (math.pi * 2)
				moveBombSmooth(part, headPos + Vector3.new(math.cos(entry.headAngle) * CONFIG.HeadOrbitRadius, CONFIG.HeadOrbitHeight, math.sin(entry.headAngle) * CONFIG.HeadOrbitRadius), CONFIG.PullForce, avoidVec, gentleCapture)
			else
				local ang = OrbitAngle + (((math.pi * 2) / math.max(total, 1)) * i)
				moveBombSmooth(part, rootPos + Vector3.new(math.cos(ang) * CONFIG.OrbitRadius, CONFIG.OrbitHeightOffset, math.sin(ang) * CONFIG.OrbitRadius), CONFIG.PullForce, avoidVec, gentleCapture)
			end
		end
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	Bombs = {}
	OrbitalBombs = {}
	State.OrbitalRunning = false
	State.PrimalRunning = false
	OrbitalTargetRoot = nil
	PrimalTargetRoot = nil
	for _, fn in ipairs(refreshCallbacks) do fn() end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v2", "Sẵn sàng v2! Pháo quỹ đạo 2s-1s, Orbit Aura, Vô Hạ Hạn 🌀 & 20x dame!", 3.5)
