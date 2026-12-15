local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassHubGui", "NoxassBombEspFolder", "NoxassTornadoFolder" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== CAU HINH ===================
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 17.5,
	OrbitHeightOffset = 10.8,
	OrbitSpeed = 1.85,
	HeadOrbitRadius = 12.5,
	HeadOrbitHeight = 7.5,
	HeadOrbitSpeed = 1.85,
	SelfSafeRadius = 12.0,
	OrbitSteerWeight = 0.72,
	DefaultMaxBombs = 100,
	BoostedMaxBombs = 1000,
	PullForce = 380,
	FirePower = 1800,
	ImpactDamageBoost = 10,
	CatchHandRadius = 9.5,
	GrabScanInterval = 0.22,
	EspRefreshInterval = 0.85,
	AvoidRadius = 7.2,
	AvoidPushSpeed = 18,
	-- Bom huy diet
	DestroyerMaxSearchDist = 180,
	DestroyerOrbitRadius = 11.5,
	DestroyerOrbitSpeed = 5.2,
	DestroyerConvergeTime = 2.6,
	DestroyerChaseSpeed = 185,
	-- Phao quy dao
	OrbitalMinBombs = 1,
	OrbitalClimbHeight = 24,
	OrbitalClimbDuration = 0.75,
	OrbitalGatherDuration = 0.65,
	OrbitalSpinDuration = 1.65,
	OrbitalTotalDuration = 3.05,
	OrbitalGatherRadius = 3.2,
	OrbitalSpinRadius = 8.5,
	OrbitalSpinSpeed = 9.5,
	-- Bom nguyen thuy
	PrimalMinBombs = 1,
	PrimalAscendDuration = 1.0,
	PrimalHoverAboveHeight = 42.0,
	PrimalOrbitAboveDuration = 1.8,
	PrimalStartOrbitRadius = 15.0,
	PrimalEndOrbitRadius = 1.2,
	PrimalOrbitAboveSpeed = 6.5,
	PrimalStrikeSpeed = 1400,
	-- Tornado: xuat hien o tam ngam, 500 stud, xoay loc xoay, het thoi gian tat & hat ra
	TornadoDuration = 30.0,
	TornadoRadius = 500.0,
	TornadoHeight = 26.0,
	TornadoMaxParts = 120,
	TornadoSpinSpeed = 8.5,
	-- Mo do vat: ghim nguoi bi chon xuong dat, 1000 stud lao vao 8s, het 8s hat toan bo ra
	TombRadius = 1000.0,
	TombDuration = 8.0,
	TombMaxParts = 150,
	-- Combo Anim: bay len -> cui/mo 2 tay 2 chan -> ngang dau -> tay phai keo >=2 qua -> tay trai keo >=1 lua trai -> vung phong tam ngam
	ComboLiftHeight = 14.0,
	ComboLiftDuration = 0.55,
	ComboBowDuration = 0.55,
	ComboRightBombDuration = 0.65,
	ComboLeftFireDuration = 0.65,
	ComboSwingThrowDuration = 0.45,
	ComboMinBombs = 2,
	ComboMinCampfires = 1,
	ComboMaxCampfires = 2,
	ComboPullRadius = 220.0,
	ComboThrowSpeed = 1800,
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
	AntiGrabActive = false,
	Limit1000Active = false,
	OrbitalRunning = false,
	PrimalRunning = false,
	TornadoRunning = false,
	TombRunning = false,
	ComboRunning = false,
}

local Bombs = {}
local OrbitAngle = 0
local ActiveConnections = {}
local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassBombEspFolder"
EspFolder.Parent = CoreGui

local TornadoFolder = Instance.new("Folder")
TornadoFolder.Name = "NoxassTornadoFolder"
TornadoFolder.Parent = CoreGui

-- Bien Phao quy dao
local OrbitalTargetHoverPos = nil
local OrbitalCenterPos = nil
local OrbitalRightVec = Vector3.new(1, 0, 0)
local OrbitalUpVec = Vector3.new(0, 1, 0)
local OrbitalTimer = 0
local OrbitalTargetRoot = nil
local OrbitalBodyVel = nil

-- Bien Bom nguyen thuy
local PrimalTimer = 0
local PrimalTargetRoot = nil

-- Bien Tornado
local TornadoTimer = 0
local TornadoCenterPos = nil
local TornadoParts = {}
local TornadoVisualPart = nil

-- Bien Mo do vat
local TombTimer = 0
local TombTargetPlayer = nil
local TombTargetRoot = nil
local TombPinPos = nil
local TombParts = {}
local TombSavedHipHeight = nil

-- Bien Combo Anim
local ComboTimer = 0
local ComboHoverVel = nil
local ComboSavedJoints = {}
local ComboBombs = {}
local ComboCampfires = {}

-- Bien Anti Grab
local AntiGrabAnchorPos = nil
local AntiGrabLastSafePos = nil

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
	if part.Size.Magnitude > 18 then return true end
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

local function isKnifeOrCampfire(part)
	if not part then return false end
	local s = getCombinedName(part)
	return string.find(s, "cleaver") or string.find(s, "knife") or string.find(s, "dao")
		or string.find(s, "campfire") or string.find(s, "bonfire")
		or string.find(s, "luatrai") or string.find(s, "lua_trai")
		or part:GetAttribute("IsCampfire") or part:GetAttribute("Campfire")
end

local function isCampfireOnly(obj, part)
	local s = string.lower((obj and obj.Name or "") .. " " .. (part and part.Name or ""))
	return string.find(s, "campfire") or string.find(s, "bonfire")
		or string.find(s, "luatrai") or string.find(s, "lua_trai") or string.find(s, "flame")
		or (part and (part:GetAttribute("IsCampfire") or part:GetAttribute("Campfire")))
end

local function isBombLike(obj, part)
	local s = string.lower((obj and obj.Name or "") .. " " .. (part and part.Name or ""))
	return string.find(s, "bomb") or string.find(s, "tnt") or string.find(s, "grenade")
		or string.find(s, "explosive") or string.find(s, "rocket") or string.find(s, "missile")
		or (part and (part:GetAttribute("IsBomb") or part:GetAttribute("Bomb")))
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

local function resolveAnyGrabbablePart(obj)
	if not obj then return nil end
	if obj:IsA("BasePart") then
		if isIgnoredWorldPart(obj) then return nil end
		return obj
	elseif obj:IsA("Model") or obj:IsA("Tool") then
		if Players:GetPlayerFromCharacter(obj) then return nil end
		if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") and not isIgnoredWorldPart(obj.PrimaryPart) then
			return obj.PrimaryPart
		end
		for _, c in ipairs(obj:GetChildren()) do
			if c:IsA("BasePart") and not isIgnoredWorldPart(c) then
				return c
			end
		end
	end
	return nil
end

local function applyBoostedProjectileVelocity(part, dirUnit, speed)
	if not part or not part.Parent or part.Anchored then return end
	local unitDir = (dirUnit and dirUnit.Magnitude > 0.01) and dirUnit.Unit or Vector3.new(0, 0, -1)
	pcall(function()
		part.AssemblyLinearVelocity = unitDir * speed
		part.AssemblyAngularVelocity = unitDir * (speed * 0.45 * CONFIG.ImpactDamageBoost)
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
		notify("noxass hub", "🩷 Bật ESP viền hồng!", 2.5)
	else
		clearEspVisuals()
		notify("noxass hub", "🩷 Tắt ESP.", 2.5)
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

local function collectNearbyGrabbableParts(centerPos, radius, maxCount)
	local results = {}
	local seen = {}

	local function tryPush(p)
		if #results >= maxCount then return end
		if p and p:IsA("BasePart") and not p.Anchored and not seen[p] and not isIgnoredWorldPart(p) then
			if (p.Position - centerPos).Magnitude <= radius then
				seen[p] = true
				table.insert(results, p)
			end
		end
	end

	for _, obj in ipairs(Workspace:GetChildren()) do
		if #results >= maxCount then break end
		if obj:IsA("BasePart") then
			tryPush(obj)
		elseif obj:IsA("Model") or obj:IsA("Folder") then
			if not Players:GetPlayerFromCharacter(obj) then
				local primary = obj:IsA("Model") and obj.PrimaryPart or nil
				if primary then
					tryPush(primary)
				else
					for _, child in ipairs(obj:GetChildren()) do
						if child:IsA("BasePart") then
							tryPush(child)
							break
						end
					end
				end
			end
		end
	end

	return results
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

local function clearOrbitalMover()
	if OrbitalBodyVel then
		pcall(function() OrbitalBodyVel:Destroy() end)
		OrbitalBodyVel = nil
	end
	local char, root = getCharacterParts()
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function() hum.PlatformStand = false end)
		end
	end
	if root then
		pcall(function() root.Anchored = false end)
	end
end

local function createOrbitalHoverVel()
	local char, root = getCharacterParts()
	if not char or not root then return nil end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "NoxassOrbitalHover"
	bv.MaxForce = Vector3.new(0, 1e6, 0)
	bv.Velocity = Vector3.new(0, 0, 0)
	bv.Parent = root
	return bv
end

local function cleanupTornado()
	State.TornadoRunning = false
	TornadoTimer = 0
	TornadoCenterPos = nil
	TornadoParts = {}
	if TornadoVisualPart then
		pcall(function() TornadoVisualPart:Destroy() end)
		TornadoVisualPart = nil
	end
	for _, c in ipairs(TornadoFolder:GetChildren()) do
		pcall(function() c:Destroy() end)
	end
end

local function cleanupTomb()
	State.TombRunning = false
	TombTimer = 0
	TombParts = {}
	TombPinPos = nil
	if TombTargetPlayer and TombTargetPlayer.Character then
		local tChar = TombTargetPlayer.Character
		local tHum = tChar:FindFirstChildOfClass("Humanoid")
		local tRoot = tChar:FindFirstChild("HumanoidRootPart")
		if tHum then
			pcall(function()
				tHum.PlatformStand = false
				if TombSavedHipHeight then
					tHum.HipHeight = TombSavedHipHeight
				end
			end)
		end
		if tRoot then
			pcall(function()
				tRoot.Anchored = false
			end)
		end
	end
	TombTargetPlayer = nil
	TombTargetRoot = nil
	TombSavedHipHeight = nil
end

-- =================== COMBO ANIM NHAN VAT ===================
local function findComboJoint(char, names)
	for _, n in ipairs(names) do
		local j = char:FindFirstChild(n, true)
		if j and j:IsA("Motor6D") then
			return j
		end
	end
	return nil
end

local function captureComboJoints(char)
	ComboSavedJoints = {}
	local map = {
		neck = { "Neck" },
		rShoulder = { "Right Shoulder", "RightShoulder" },
		lShoulder = { "Left Shoulder", "LeftShoulder" },
		rHip = { "Right Hip", "RightHip" },
		lHip = { "Left Hip", "LeftHip" },
	}
	for key, names in pairs(map) do
		local j = findComboJoint(char, names)
		if j then
			ComboSavedJoints[key] = { joint = j, c0 = j.C0 }
		end
	end
end

local function applyComboJointAngle(key, extraCFrame)
	local item = ComboSavedJoints[key]
	if item and item.joint and item.joint.Parent then
		pcall(function()
			item.joint.C0 = item.c0 * extraCFrame
		end)
	end
end

local function restoreComboJoints()
	for _, item in pairs(ComboSavedJoints) do
		if item.joint and item.joint.Parent then
			pcall(function()
				item.joint.C0 = item.c0
			end)
		end
	end
	ComboSavedJoints = {}
end

local function cleanupCombo()
	State.ComboRunning = false
	ComboTimer = 0
	ComboBombs = {}
	ComboCampfires = {}
	if ComboHoverVel then
		pcall(function() ComboHoverVel:Destroy() end)
		ComboHoverVel = nil
	end
	restoreComboJoints()
end

local function collectComboWeapons(centerPos, maxRadius)
	local bombsList, firesList, otherList = {}, {}, {}
	local seen = {}

	for _, obj in ipairs(Workspace:GetChildren()) do
		local p = resolveAnyGrabbablePart(obj)
		if p and not seen[p] and (p.Position - centerPos).Magnitude <= maxRadius then
			seen[p] = true
			if isCampfireOnly(obj, p) then
				table.insert(firesList, p)
			elseif isBombLike(obj, p) then
				table.insert(bombsList, p)
			else
				table.insert(otherList, p)
			end
		end
	end

	while #bombsList < CONFIG.ComboMinBombs and #otherList > 0 do
		table.insert(bombsList, table.remove(otherList, 1))
	end

	local chosenFires = {}
	for i = 1, math.min(CONFIG.ComboMaxCampfires, #firesList) do
		table.insert(chosenFires, firesList[i])
	end
	while #chosenFires < CONFIG.ComboMinCampfires and #otherList > 0 do
		table.insert(chosenFires, table.remove(otherList, 1))
	end

	local chosenBombs = {}
	for i = 1, math.max(CONFIG.ComboMinBombs, #bombsList) do
		if bombsList[i] then
			table.insert(chosenBombs, bombsList[i])
		end
	end

	return chosenBombs, chosenFires
end

local function steerComboPart(part, goalPos, speed)
	if not part or not part.Parent or part.Anchored then return end
	local delta = goalPos - part.Position
	pcall(function()
		part.AssemblyLinearVelocity = delta.Magnitude > 0.2 and (delta.Unit * math.clamp(delta.Magnitude * 9, 30, speed)) or Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end)
end

local function actionComboAnim()
	if State.ComboRunning then
		notify("noxass hub", "🕺 Combo đang chạy rồi Chủ nhân ơi!", 2)
		return
	end
	local char, root = getCharacterParts()
	if not char or not root then
		notify("noxass hub", "🕺 Không tìm thấy nhân vật!", 2.5)
		return
	end

	cleanupCombo()
	captureComboJoints(char)

	ComboHoverVel = Instance.new("BodyVelocity")
	ComboHoverVel.Name = "NoxassComboHover"
	ComboHoverVel.MaxForce = Vector3.new(0, 1e6, 0)
	ComboHoverVel.Velocity = Vector3.new(0, CONFIG.ComboLiftHeight / CONFIG.ComboLiftDuration, 0)
	ComboHoverVel.Parent = root

	ComboBombs, ComboCampfires = collectComboWeapons(root.Position, CONFIG.ComboPullRadius)
	ComboTimer = 0
	State.ComboRunning = true
	notify("noxass hub", "🕺 Combo bật: >=2 quả & >=1 lửa trại -> vung phóng tâm ngắm!", 3)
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

local function enforceAntiGrab()
	local char, root = getCharacterParts()
	if not char or not root then return end

	pcall(function()
		for _, obj in ipairs(char:GetDescendants()) do
			if obj:IsA("BodyMover") or obj:IsA("LinearVelocity") or obj:IsA("VectorForce")
				or obj:IsA("AlignPosition") or obj:IsA("Torque") or obj:IsA("Constraint") then
				if obj.Name ~= "NoxassOrbitalHover" and obj.Name ~= "NoxassComboHover" then
					obj:Destroy()
				end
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

		local velMag = root.AssemblyLinearVelocity.Magnitude
		if velMag > 65 or root.AssemblyAngularVelocity.Magnitude > 25 then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			if AntiGrabLastSafePos then
				root.CFrame = CFrame.new(AntiGrabLastSafePos) * CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
			end
		elseif velMag < 35 then
			AntiGrabLastSafePos = root.Position
		end
	end)
end

-- =================== CAC CHUC NANG ===================
local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub", "Chưa có bom/dao/lửa trại nào để khai hỏa!", 2.5)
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
	notify("noxass hub", "🔥 Khai hỏa " .. tostring(fired) .. " đạn (x10 sát thương)!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombsOnly()) do
			addBomb(b, true)
		end
		notify("noxass hub", "👍 Bật Nạp bom/dao/lửa trại!", 2.5)
	else
		notify("noxass hub", "👍 Tắt Nạp bom.", 2.5)
	end
end

local function toggleLimit1000()
	State.Limit1000Active = not State.Limit1000Active
	notify("noxass hub", State.Limit1000Active and "📦 Giới hạn spawn: 1000!" or "📦 Giới hạn spawn: 100.", 2.5)
end

local function actionBomHuyDiet()
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then table.insert(valid, entry) end
	end
	if #valid == 0 then notify("noxass hub", "🎯 Cần nạp bom/dao/lửa trại trước!", 2.5); return end
	local targets = getOtherPlayerRoots(CONFIG.DestroyerMaxSearchDist)
	if #targets == 0 then targets = getOtherPlayerRoots(nil) end
	if #targets == 0 then notify("noxass hub", "🎯 Không tìm thấy người chơi khác!", 2.5); return end
	local chosen = findPlayerClosestToCrosshair() or targets[1]
	for idx, entry in ipairs(valid) do
		entry.headOrbit = false
		entry.mode = "destroyer_orbit"
		entry.aimTargetPart = chosen
		entry.slotIndex = idx
		entry.slotTotal = #valid
		entry.phase = 0
	end
	notify("noxass hub", "🎯 Bom hủy diệt khóa " .. tostring(chosen.Parent.Name) .. " (xong dao/lửa tự về)!", 3)
end

local function actionPhaoQuyDao()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub", "☠️ Chiêu đang chạy!", 2)
		return
	end
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then table.insert(valid, entry) end
	end
	if #valid < CONFIG.OrbitalMinBombs then
		notify("noxass hub", "☠️ Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
		return
	end
	local char, root = getCharacterParts()
	if not char or not root then return end

	clearOrbitalMover()
	OrbitalTargetHoverPos = root.Position + Vector3.new(0, CONFIG.OrbitalClimbHeight, 0)
	OrbitalTargetRoot = findPlayerClosestToCrosshair() or getOtherPlayerRoots(nil)[1]
	OrbitalTimer = 0
	State.OrbitalRunning = true
	OrbitalBodyVel = createOrbitalHoverVel()

	for idx, entry in ipairs(valid) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.aimTargetPart = OrbitalTargetRoot
		entry.slotIndex = idx
		entry.slotTotal = #valid
		entry.phase = 0
	end

	notify("noxass hub", "☠️ Pháo quỹ đạo: bay lên -> gom & xoay -> phóng mục tiêu!", 3)
end

local function actionBomNguyenThuy()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub", "🤓 Chiêu đang chạy!", 2)
		return
	end
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then table.insert(valid, entry) end
	end
	if #valid < CONFIG.PrimalMinBombs then
		notify("noxass hub", "🤓 Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
		return
	end
	local targetRoot = findPlayerClosestToCrosshair() or getOtherPlayerRoots(nil)[1]
	if not targetRoot then
		notify("noxass hub", "🤓 Không tìm thấy mục tiêu nào!", 2.5)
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
	notify("noxass hub", "🤓 Bom nguyên thủy khóa " .. tostring(targetRoot.Parent.Name) .. " (xong dao/lửa tự về)!", 3)
end

local function actionTornado()
	if State.TornadoRunning then
		cleanupTornado()
		notify("noxass hub", "🌪️ Đã tắt Tornado sớm!", 2)
		return
	end
	local farPoint = getCrosshairAimData()
	cleanupTornado()
	State.TornadoRunning = true
	TornadoTimer = 0
	TornadoCenterPos = farPoint + Vector3.new(0, 4, 0)

	local funnel = Instance.new("Part")
	funnel.Name = "NoxassTornadoFunnel"
	funnel.Shape = Enum.PartType.Cylinder
	funnel.Material = Enum.Material.Neon
	funnel.Color = Color3.fromRGB(165, 225, 255)
	funnel.Transparency = 0.55
	funnel.CanCollide = false
	funnel.Anchored = true
	funnel.Size = Vector3.new(CONFIG.TornadoHeight, 6, 6)
	funnel.CFrame = CFrame.new(TornadoCenterPos + Vector3.new(0, CONFIG.TornadoHeight * 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90))
	funnel.Parent = TornadoFolder
	TornadoVisualPart = funnel

	TornadoParts = collectNearbyGrabbableParts(TornadoCenterPos, CONFIG.TornadoRadius, CONFIG.TornadoMaxParts)
	notify("noxass hub", "🌪️ Tornado tại tâm ngắm! Hút " .. tostring(#TornadoParts) .. " đồ vật (500 stud).", 3)
end

local function actionMoDoVat()
	if State.TombRunning then
		notify("noxass hub", "⚰️ Mộ đồ vật đang chạy (8s)!", 2)
		return
	end
	local tRoot, tPlr = findPlayerClosestToCrosshair()
	if not tRoot or not tPlr or not tPlr.Character then
		notify("noxass hub", "⚰️ Hãy hướng tâm ngắm gần người chơi mục tiêu!", 2.5)
		return
	end

	cleanupTomb()
	TombTargetPlayer = tPlr
	TombTargetRoot = tRoot
	TombTimer = 0
	State.TombRunning = true

	local groundRay = Workspace:Raycast(tRoot.Position + Vector3.new(0, 2, 0), Vector3.new(0, -30, 0))
	local pinY = groundRay and (groundRay.Position.Y + 1.1) or (tRoot.Position.Y - 1.2)
	TombPinPos = Vector3.new(tRoot.Position.X, pinY, tRoot.Position.Z)

	local tHum = tPlr.Character:FindFirstChildOfClass("Humanoid")
	if tHum then
		TombSavedHipHeight = tHum.HipHeight
		pcall(function()
			tHum.PlatformStand = true
		end)
	end

	pcall(function()
		tRoot.CFrame = CFrame.new(TombPinPos) * CFrame.Angles(math.rad(88), 0, 0)
		tRoot.AssemblyLinearVelocity = Vector3.zero
		tRoot.AssemblyAngularVelocity = Vector3.zero
	end)

	TombParts = collectNearbyGrabbableParts(TombPinPos, CONFIG.TombRadius, CONFIG.TombMaxParts)
	notify("noxass hub", "⚰️ Ghìm " .. tostring(tPlr.Name) .. " | " .. tostring(#TombParts) .. " đồ (1000 stud / 8s)!", 3)
end

local function toggleAntiGrab()
	State.AntiGrabActive = not State.AntiGrabActive
	local _, root = getCharacterParts()
	if State.AntiGrabActive and root then
		AntiGrabLastSafePos = root.Position
		AntiGrabAnchorPos = root.Position
	else
		AntiGrabAnchorPos = nil
	end
	notify("noxass hub", State.AntiGrabActive and "🛡️ Đã bật Anti Grab!" or "🛡️ Đã tắt Anti Grab.", 2.5)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	notify("noxass hub", State.UnlockCamActive and "📷 Đã bật Unlock cam." or "📷 Đã tắt Unlock cam.", 2.5)
end

-- =================== GIAO DIEN ===================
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
		if input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) and dragging then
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
MainFrame.Size = UDim2.new(0, 245, 0, 235)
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
VersionLabel.Text = "v1.3"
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
makeButton(7, "Tornado 🌪️", false, nil, actionTornado)
makeButton(8, "Mộ đồ vật ⚰️", false, nil, actionMoDoVat)
makeButton(9, "Combo Bom & Lửa 🕺", false, nil, actionComboAnim)
makeButton(10, "Anti Grab 🛡️", true, function() return State.AntiGrabActive end, toggleAntiGrab)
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
local tornadoRescanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))
	local farAimPoint, currentAimDir = getCrosshairAimData()

	if State.AntiGrabActive then
		enforceAntiGrab()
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

	local flatForward = Vector3.new(currentAimDir.X, 0, currentAimDir.Z)
	if flatForward.Magnitude < 0.05 and root then
		flatForward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flatForward.Magnitude < 0.05 then flatForward = Vector3.new(0, 0, -1) end
	flatForward = flatForward.Unit
	OrbitalRightVec = flatForward:Cross(Vector3.new(0, 1, 0)).Unit
	OrbitalUpVec = OrbitalRightVec:Cross(flatForward).Unit
	if OrbitalTargetHoverPos then
		OrbitalCenterPos = OrbitalTargetHoverPos + (flatForward * 10)
	end

	-- Xu ly Combo Bom & Lua 🕺
	if State.ComboRunning and root then
		ComboTimer += dt
		local t1 = CONFIG.ComboLiftDuration
		local t2 = t1 + CONFIG.ComboBowDuration
		local t3 = t2 + CONFIG.ComboRightBombDuration
		local t4 = t3 + CONFIG.ComboLeftFireDuration
		local t5 = t4 + CONFIG.ComboSwingThrowDuration

		local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
		local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
		local rHandPos = (rightHand and rightHand.Position) or (rootPos + root.CFrame.RightVector * 3 + Vector3.new(0, 2, 0))
		local lHandPos = (leftHand and leftHand.Position) or (rootPos - root.CFrame.RightVector * 3 + Vector3.new(0, 2, 0))

		if ComboTimer <= t1 then
			if ComboHoverVel then
				ComboHoverVel.Velocity = Vector3.new(0, CONFIG.ComboLiftHeight / CONFIG.ComboLiftDuration, 0)
			end
		elseif ComboTimer <= t2 then
			if ComboHoverVel then ComboHoverVel.Velocity = Vector3.zero end
			local p = (ComboTimer - t1) / CONFIG.ComboBowDuration
			applyComboJointAngle("neck", CFrame.Angles(math.rad(28 * p), 0, 0))
			applyComboJointAngle("rShoulder", CFrame.Angles(0, 0, math.rad(-24 * p)))
			applyComboJointAngle("lShoulder", CFrame.Angles(0, 0, math.rad(24 * p)))
			applyComboJointAngle("rHip", CFrame.Angles(0, 0, math.rad(-14 * p)))
			applyComboJointAngle("lHip", CFrame.Angles(0, 0, math.rad(14 * p)))
		elseif ComboTimer <= t3 then
			if ComboHoverVel then ComboHoverVel.Velocity = Vector3.zero end
			local p = (ComboTimer - t2) / CONFIG.ComboRightBombDuration
			applyComboJointAngle("neck", CFrame.Angles(math.rad(28 * (1 - p) - 10 * p), 0, 0))
			applyComboJointAngle("rShoulder", CFrame.Angles(math.rad(-75 * p), 0, math.rad(-24 * (1 - p))))
			applyComboJointAngle("lShoulder", CFrame.Angles(0, 0, math.rad(24)))
			applyComboJointAngle("rHip", CFrame.Angles(0, 0, math.rad(-14)))
			applyComboJointAngle("lHip", CFrame.Angles(0, 0, math.rad(14)))

			for idx, bomb in ipairs(ComboBombs) do
				local goal = rHandPos + Vector3.new(0, 2.5 + idx * 1.6, 0) + (root.CFrame.LookVector * (2.5 + idx))
				steerComboPart(bomb, goal, 175)
			end
		elseif ComboTimer <= t4 then
			if ComboHoverVel then ComboHoverVel.Velocity = Vector3.zero end
			local p = (ComboTimer - t3) / CONFIG.ComboLeftFireDuration
			applyComboJointAngle("neck", CFrame.Angles(math.rad(-10), 0, 0))
			applyComboJointAngle("rShoulder", CFrame.Angles(math.rad(-75), 0, 0))
			applyComboJointAngle("lShoulder", CFrame.Angles(math.rad(-75 * p), 0, math.rad(24 * (1 - p))))
			applyComboJointAngle("rHip", CFrame.Angles(0, 0, math.rad(-14)))
			applyComboJointAngle("lHip", CFrame.Angles(0, 0, math.rad(14)))

			for idx, bomb in ipairs(ComboBombs) do
				steerComboPart(bomb, headPos + Vector3.new(2.5, 4.5 + idx * 1.5, 0), 175)
			end
			for idx, fire in ipairs(ComboCampfires) do
				local goal = lHandPos + Vector3.new(0, 2.5 + idx * 1.6, 0) + (root.CFrame.LookVector * (2.5 + idx))
				steerComboPart(fire, goal, 175)
			end
		elseif ComboTimer <= t5 then
			if ComboHoverVel then ComboHoverVel.Velocity = Vector3.new(0, -14, 0) end
			local p = (ComboTimer - t4) / CONFIG.ComboSwingThrowDuration
			applyComboJointAngle("neck", CFrame.Angles(math.rad(-10 * (1 - p) + 8 * p), 0, 0))
			applyComboJointAngle("rShoulder", CFrame.Angles(math.rad(-75 * (1 - p) - 45 * p), 0, 0))
			applyComboJointAngle("lShoulder", CFrame.Angles(math.rad(-75 * (1 - p) - 45 * p), 0, 0))
			applyComboJointAngle("rHip", CFrame.Angles(0, 0, math.rad(-14 * (1 - p))))
			applyComboJointAngle("lHip", CFrame.Angles(0, 0, math.rad(14 * (1 - p))))

			for _, bomb in ipairs(ComboBombs) do
				if bomb and bomb.Parent and not bomb.Anchored then
					applyBoostedProjectileVelocity(bomb, farAimPoint - bomb.Position, CONFIG.ComboThrowSpeed)
				end
			end
			for _, fire in ipairs(ComboCampfires) do
				if fire and fire.Parent and not fire.Anchored then
					applyBoostedProjectileVelocity(fire, farAimPoint - fire.Position, CONFIG.ComboThrowSpeed)
				end
			end
		else
			cleanupCombo()
			notify("noxass hub", "💥 Combo hoàn tất — đã phóng thẳng tâm ngắm!", 2.5)
		end
	end

	-- Xu ly Phao quy dao
	if State.OrbitalRunning then
		OrbitalTimer += dt
		if OrbitalBodyVel and root then
			if OrbitalTimer <= CONFIG.OrbitalClimbDuration then
				local climbSpeed = CONFIG.OrbitalClimbHeight / CONFIG.OrbitalClimbDuration
				OrbitalBodyVel.Velocity = Vector3.new(0, climbSpeed, 0)
			else
				local yDiff = (OrbitalTargetHoverPos and (OrbitalTargetHoverPos.Y - root.Position.Y)) or 0
				OrbitalBodyVel.Velocity = Vector3.new(0, math.clamp(yDiff * 6, -15, 15), 0)
			end
		end

		if not OrbitalTargetRoot or not OrbitalTargetRoot.Parent then
			OrbitalTargetRoot = findPlayerClosestToCrosshair()
		end

		if OrbitalTimer >= CONFIG.OrbitalTotalDuration then
			local targetPos = (OrbitalTargetRoot and OrbitalTargetRoot.Parent and OrbitalTargetRoot.Position) or farAimPoint
			for _, entry in ipairs(Bombs) do
				if entry.mode == "orbital" and entry.part and entry.part.Parent and not entry.part.Anchored then
					local delta = targetPos - entry.part.Position
					local dir = delta.Magnitude > 0.2 and delta.Unit or currentAimDir
					entry.mode = "fire"
					entry.launchDir = dir
					entry.phase = 0
				end
			end
			clearOrbitalMover()
			State.OrbitalRunning = false
			OrbitalTargetRoot = nil
			notify("noxass hub", "☠️ Pháo quỹ đạo đã phóng vào mục tiêu!", 2)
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

	-- Xu ly Tornado
	if State.TornadoRunning then
		TornadoTimer += dt
		if not TornadoCenterPos then
			TornadoCenterPos = farAimPoint + Vector3.new(0, 4, 0)
		end

		if TornadoVisualPart and TornadoVisualPart.Parent then
			pcall(function()
				TornadoVisualPart.CFrame = CFrame.new(TornadoCenterPos + Vector3.new(0, CONFIG.TornadoHeight * 0.45, 0))
					* CFrame.Angles(0, TornadoTimer * 5, math.rad(90))
			end)
		end

		tornadoRescanAccum += dt
		if tornadoRescanAccum >= 0.8 then
			tornadoRescanAccum = 0
			local fresh = collectNearbyGrabbableParts(TornadoCenterPos, CONFIG.TornadoRadius, CONFIG.TornadoMaxParts)
			local seen = {}
			for _, p in ipairs(TornadoParts) do
				if p and p.Parent and not p.Anchored then seen[p] = true end
			end
			for _, p in ipairs(fresh) do
				if not seen[p] and #TornadoParts < CONFIG.TornadoMaxParts then
					seen[p] = true
					table.insert(TornadoParts, p)
				end
			end
		end

		if TornadoTimer >= CONFIG.TornadoDuration then
			for idx, p in ipairs(TornadoParts) do
				if p and p.Parent and not p.Anchored then
					local outDir = (p.Position - TornadoCenterPos)
					if outDir.Magnitude < 0.2 then
						local a = (idx / math.max(#TornadoParts, 1)) * math.pi * 2
						outDir = Vector3.new(math.cos(a), 0.7, math.sin(a))
					end
					pcall(function()
						p.AssemblyLinearVelocity = outDir.Unit * 165 + Vector3.new(0, 80, 0)
						p.AssemblyAngularVelocity = Vector3.new(15, 22, 15)
					end)
				end
			end
			cleanupTornado()
			notify("noxass hub", "🌪️ Tornado kết thúc — đã hất đồ vật ra ngoài!", 2.5)
		else
			for idx = #TornadoParts, 1, -1 do
				local p = TornadoParts[idx]
				if not p or not p.Parent or p.Anchored then
					table.remove(TornadoParts, idx)
				else
					local heightRatio = math.clamp((idx % 20) / 19, 0, 1)
					local yOff = heightRatio * CONFIG.TornadoHeight
					local vortexRad = 3.0 + (heightRatio * 14.0)
					local ang = (TornadoTimer * CONFIG.TornadoSpinSpeed) + (idx * 0.55)
					local goal = TornadoCenterPos + Vector3.new(math.cos(ang) * vortexRad, yOff, math.sin(ang) * vortexRad)
					local delta = goal - p.Position
					pcall(function()
						p.AssemblyLinearVelocity = delta.Magnitude > 0.1 and (delta.Unit * math.clamp(delta.Magnitude * 7.5, 24, 125)) or Vector3.zero
						p.AssemblyAngularVelocity = Vector3.new(0, 18, 0)
					end)
				end
			end
		end
	end

	-- Xu ly Mo do vat
	if State.TombRunning then
		TombTimer += dt
		local tRoot = TombTargetRoot
		if not tRoot or not tRoot.Parent then
			cleanupTomb()
		else
			pcall(function()
				tRoot.CFrame = CFrame.new(TombPinPos or tRoot.Position) * CFrame.Angles(math.rad(88), 0, 0)
				tRoot.AssemblyLinearVelocity = Vector3.zero
				tRoot.AssemblyAngularVelocity = Vector3.zero
			end)

			if TombTimer >= CONFIG.TombDuration then
				for idx, p in ipairs(TombParts) do
					if p and p.Parent and not p.Anchored then
						local spreadAng = (idx / math.max(#TombParts, 1)) * math.pi * 2
						local pushDir = Vector3.new(math.cos(spreadAng) * 0.85, 1.15, math.sin(spreadAng) * 0.85).Unit
						pcall(function()
							p.AssemblyLinearVelocity = pushDir * 240
							p.AssemblyAngularVelocity = Vector3.new(25, 25, 25)
						end)
					end
				end
				local tHum = TombTargetPlayer and TombTargetPlayer.Character and TombTargetPlayer.Character:FindFirstChildOfClass("Humanoid")
				if tHum then
					pcall(function()
						tHum.PlatformStand = false
						if TombSavedHipHeight then tHum.HipHeight = TombSavedHipHeight end
					end)
				end
				pcall(function()
					tRoot.Anchored = false
					tRoot.AssemblyLinearVelocity = Vector3.new(math.random(-45, 45), 240, math.random(-45, 45))
					tRoot.AssemblyAngularVelocity = Vector3.new(18, 22, 18)
				end)
				cleanupTomb()
				notify("noxass hub", "⚰️ Hết 8s — đã hất toàn bộ đồ vật & hất văng mục tiêu!", 2.5)
			else
				local pileCenter = (TombPinPos or tRoot.Position) + Vector3.new(0, 1.2, 0)
				for idx = #TombParts, 1, -1 do
					local p = TombParts[idx]
					if not p or not p.Parent or p.Anchored then
						table.remove(TombParts, idx)
					else
						local ang = (TombTimer * 6.0) + (idx * 0.75)
						local r = 1.0 + ((idx % 4) * 0.65)
						local h = 0.5 + ((idx % 6) * 0.85)
						local goal = pileCenter + Vector3.new(math.cos(ang) * r, h, math.sin(ang) * r)
						local delta = goal - p.Position
						pcall(function()
							p.AssemblyLinearVelocity = delta.Magnitude > 0.1 and (delta.Unit * math.clamp(delta.Magnitude * 11.0, 55, 220)) or Vector3.zero
							p.AssemblyAngularVelocity = Vector3.zero
						end)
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
			elseif entry.mode == "orbital" then
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				if OrbitalTimer <= CONFIG.OrbitalClimbDuration then
					local cRatio = math.clamp(OrbitalTimer / CONFIG.OrbitalClimbDuration, 0, 1)
					local liftGoal = rootPos + Vector3.new(math.cos(OrbitAngle + baseAng) * CONFIG.OrbitRadius, CONFIG.OrbitHeightOffset + (cRatio * CONFIG.OrbitalClimbHeight), math.sin(OrbitAngle + baseAng) * CONFIG.OrbitRadius)
					moveBombSmooth(part, liftGoal, CONFIG.PullForce * 1.2, Vector3.zero, false)
				elseif OrbitalCenterPos then
					local afterClimb = OrbitalTimer - CONFIG.OrbitalClimbDuration
					if afterClimb <= CONFIG.OrbitalGatherDuration then
						local gRatio = math.clamp(afterClimb / CONFIG.OrbitalGatherDuration, 0, 1)
						local curR = CONFIG.OrbitRadius * (1 - gRatio) + (CONFIG.OrbitalGatherRadius * gRatio)
						moveBombSmooth(part, OrbitalCenterPos + Vector3.new(math.cos(OrbitAngle + baseAng) * curR, 0, math.sin(OrbitAngle + baseAng) * curR), CONFIG.PullForce * 1.4, Vector3.zero, false)
					else
						local spinAng = baseAng + ((afterClimb - CONFIG.OrbitalGatherDuration) * CONFIG.OrbitalSpinSpeed)
						local offset = (OrbitalRightVec * (math.cos(spinAng) * CONFIG.OrbitalSpinRadius)) + (OrbitalUpVec * (math.sin(spinAng) * CONFIG.OrbitalSpinRadius))
						moveBombSmooth(part, OrbitalCenterPos + offset, CONFIG.PullForce * 1.5, Vector3.zero, false)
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
	State.OrbitalRunning = false
	State.PrimalRunning = false
	OrbitalTargetRoot = nil
	PrimalTargetRoot = nil
	AntiGrabLastSafePos = nil
	clearOrbitalMover()
	cleanupTornado()
	cleanupTomb()
	cleanupCombo()
	for _, fn in ipairs(refreshCallbacks) do fn() end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub", "Sẵn sàng v1.3! Đã thêm nút Combo Bom & Lửa 🕺 (>=2 quả, >=1 lửa trại)!", 3.5)
