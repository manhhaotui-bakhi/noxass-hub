local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassHubGui", "NoxassBombControlGui", "NoxassBombEspFolder", "NoxassTransformGui" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end
local oldWorldLadders = Workspace:FindFirstChild("NoxassSpiderLaddersFolder")
if oldWorldLadders then
	pcall(function() oldWorldLadders:Destroy() end)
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
	DefaultMaxBombs = 100,
	PullForce = 380,
	FirePower = 1800,
	ImpactDamageBoost = 10,
	CatchHandRadius = 10.5,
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
	-- Dieu khien bom + Vuot cam theo bom
	BombControlMoveSpeed = 30,
	BombControlStrafeSpeed = 28,
	BombControlVerticalSpeed = 24,
	BombCamDist = 15,
	BombSwipeSensitivityX = 0.0065,
	BombSwipeSensitivityY = 0.0055,
	-- Bien hinh Chan nhen 12 thang trong vung quy dao
	SpiderRequiredLadders = 12,
	SpiderLegCount = 4,
	SpiderSegmentsPerLeg = 3,
	SpiderLiftHeight = 11.5,
	SpiderLegSpan = 10.5,
	SpiderStepHeight = 4.6,
	SpiderStepSpeed = 10.5,
	SpiderWalkSpeed = 26,
	DefaultMaxZoom = LocalPlayer.CameraMaxZoomDistance,
	DefaultMinZoom = LocalPlayer.CameraMinZoomDistance,
	DefaultCameraMode = LocalPlayer.CameraMode,
	Theme = {
		BgDark = Color3.fromRGB(20, 22, 26),
		BgCard = Color3.fromRGB(30, 33, 38),
		BgBtn = Color3.fromRGB(42, 46, 52),
		BorderGray = Color3.fromRGB(90, 96, 106),
		BorderLightGray = Color3.fromRGB(165, 172, 182),
		TextMain = Color3.fromRGB(242, 245, 248),
		TextSub = Color3.fromRGB(165, 172, 182),
		ActiveGray = Color3.fromRGB(88, 128, 96),
		PinkEsp = Color3.fromRGB(255, 105, 180),
	}
}

-- =================== TRANG THAI ===================
local State = {
	MenuOpen = false,
	TransformPickerOpen = false,
	NapBomActive = false,
	EspBombActive = false,
	UnlockCamActive = false,
	BombControlActive = false,
	OrbitalRunning = false,
	PrimalRunning = false,
	SelectedMorph = nil, -- nil | "spider"
	SpiderTransformed = false, -- true khi da du 12 thang & kich hoat bien hinh
	SpiderStanding = false, -- true khi bam nhay de dung/vuon len
}

local Bombs = {}
local LockedFromOrbit = {}
local OrbitAngle = 0
local ActiveConnections = {}
local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassBombEspFolder"
EspFolder.Parent = CoreGui

local OrbitLaddersInZone = {} -- Danh sach thang dang nam trong vung quy dao
local MorphedLadders = {} -- 12 thang duoc khoa de ghep chan nhen
local SpiderLegsData = {}
local SpiderAnimTime = 0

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

-- Bien Dieu khien bom
local ControlledBombPart = nil
local ControlledBombPos = nil
local ControlledBombYaw = 0
local ControlledBombPitch = -0.22
local ActiveButtonInputs = {}
local CamSwipeInput = nil
local LastCamSwipePos = Vector2.zero
local MoveHold = {
	Forward = false,
	Backward = false,
	Left = false,
	Right = false,
	Up = false,
	Down = false,
}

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

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil, nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, root, head, hum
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

local function isMorphedLadderPart(part)
	for _, p in ipairs(MorphedLadders) do
		if p == part then return true end
	end
	return false
end

local function isIgnoredWorldPart(part)
	if not part or not part:IsA("BasePart") then return true end
	if isMorphedLadderPart(part) then return true end
	if part.Anchored then return true end
	local char = LocalPlayer.Character
	if char and part:IsDescendantOf(char) then return true end
	if isPlayerCharacterPart(part) then return true end
	if part.Size.Magnitude > 22 then return true end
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

local function isLadderObject(obj)
	if not obj then return false end
	if obj:IsA("TrussPart") then return true end
	local s = getCombinedName(obj)
	return string.find(s, "ladder") or string.find(s, "truss") or string.find(s, "thang")
		or obj:GetAttribute("IsLadder") or obj:GetAttribute("Ladder")
end

local function resolveLadderPart(obj)
	if not obj then return nil end
	if obj:IsA("BasePart") then
		if isIgnoredWorldPart(obj) then return nil end
		if isLadderObject(obj) then return obj end
		if obj.Parent and obj.Parent ~= Workspace and isLadderObject(obj.Parent) then
			return obj
		end
		return nil
	end
	if obj:IsA("Model") or obj:IsA("Tool") then
		if Players:GetPlayerFromCharacter(obj) then return nil end
		if not isLadderObject(obj) then return nil end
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

local function isKnifeOrCampfire(part)
	if not part then return false end
	local s = getCombinedName(part)
	return string.find(s, "cleaver") or string.find(s, "knife") or string.find(s, "dao")
		or string.find(s, "campfire") or string.find(s, "bonfire")
		or string.find(s, "luatrai") or string.find(s, "lua_trai")
		or part:GetAttribute("IsCampfire") or part:GetAttribute("Campfire")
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
		notify("noxass hub", "Bật ESP viền hồng!", 2.5)
	else
		clearEspVisuals()
		notify("noxass hub", "Tắt ESP.", 2.5)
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
		local filterList = { char }
		for _, lp in ipairs(MorphedLadders) do
			table.insert(filterList, lp)
		end
		params.FilterDescendantsInstances = filterList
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

local function removeBombEntry(part)
	for i = #Bombs, 1, -1 do
		if Bombs[i].part == part then
			table.remove(Bombs, i)
		end
	end
end

local function addBomb(part, headOrbit)
	if not part or not part.Parent or isIgnoredWorldPart(part) then return nil end
	if LockedFromOrbit[part] then return nil end
	local existing = getBombEntry(part)
	if existing then
		if headOrbit then
			existing.headOrbit = true
			existing.mode = "orbit"
		end
		return existing
	end
	if #Bombs >= CONFIG.DefaultMaxBombs then return nil end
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
		if p and not seen[p] and not LockedFromOrbit[p] then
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
	if LockedFromOrbit[part] then return end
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

local function applyCameraState()
	if State.BombControlActive then return end
	pcall(function()
		local cam = Workspace.CurrentCamera
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			if hum then
				cam.CameraSubject = hum
			end
		end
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

-- =================== DEM THANG TRONG VUNG QUY DAO & CHAN NHEN ===================
local function isPartInOrbitZone(part, rootPos)
	if not part or not part.Parent or not rootPos then return false end
	local pos = part.Position
	local horizDist = Vector2.new(pos.X - rootPos.X, pos.Z - rootPos.Z).Magnitude
	local vertDiff = math.abs(pos.Y - (rootPos.Y + CONFIG.OrbitHeightOffset))
	return horizDist <= (CONFIG.OrbitRadius + 6.5) and vertDiff <= (CONFIG.OrbitHeightOffset + 10.0)
end

local function scanLaddersInOrbitZone(rootPos)
	local found = {}
	local seen = {}
	if not rootPos then return found end

	local function tryAdd(obj)
		local p = resolveLadderPart(obj)
		if p and not seen[p] and isPartInOrbitZone(p, rootPos) then
			seen[p] = true
			table.insert(found, p)
		end
	end

	for _, entry in ipairs(Bombs) do
		if entry.part and isLadderObject(entry.part) then
			tryAdd(entry.part)
		end
	end

	for _, obj in ipairs(Workspace:GetChildren()) do
		tryAdd(obj)
		if obj:IsA("Model") or obj:IsA("Folder") then
			for _, child in ipairs(obj:GetChildren()) do
				tryAdd(child)
			end
		end
	end

	return found
end

local function setSpiderCharacterState(transformed, standing)
	local char, root, _, hum = getCharacterParts()
	if not char or not root then return end

	if not transformed then
		local bv = root:FindFirstChild("NoxassSpiderLift")
		if bv then pcall(function() bv:Destroy() end) end
		if hum then
			pcall(function()
				hum.PlatformStand = false
				hum.WalkSpeed = 16
				hum.JumpPower = 50
				hum.JumpHeight = 7.2
			end)
		end
		pcall(function() root.Anchored = false end)
		return
	end

	local bv = root:FindFirstChild("NoxassSpiderLift")
	if not bv then
		bv = Instance.new("BodyVelocity")
		bv.Name = "NoxassSpiderLift"
		bv.MaxForce = Vector3.new(0, 1e6, 0)
		bv.Velocity = Vector3.zero
		bv.Parent = root
	end

	if hum then
		pcall(function()
			hum.WalkSpeed = standing and CONFIG.SpiderWalkSpeed or 0
			hum.JumpPower = standing and 0 or 50
			hum.JumpHeight = standing and 0 or 7.2
		end)
	end
end

local function releaseMorphedLadders()
	for _, lp in ipairs(MorphedLadders) do
		if lp and lp.Parent then
			LockedFromOrbit[lp] = nil
			pcall(function()
				lp.Anchored = false
				lp.CanCollide = true
				local dropDir = Vector3.new(math.random(-8, 8) * 0.1, -0.5, math.random(-8, 8) * 0.1).Unit
				lp.AssemblyLinearVelocity = dropDir * math.random(12, 28)
			end)
		end
	end
	table.clear(MorphedLadders)
	table.clear(SpiderLegsData)
end

local function activateSpiderMorphWith12Ladders(laddersList)
	local char, root = getCharacterParts()
	if not char or not root then return end

	table.clear(MorphedLadders)
	table.clear(SpiderLegsData)

	for i = 1, CONFIG.SpiderRequiredLadders do
		local lp = laddersList[i]
		table.insert(MorphedLadders, lp)
		LockedFromOrbit[lp] = true
		removeBombEntry(lp)
		pcall(function()
			lp.CanCollide = false
			lp.AssemblyLinearVelocity = Vector3.zero
			lp.AssemblyAngularVelocity = Vector3.zero
		end)
	end

	-- Keo nhan vat len cao
	pcall(function()
		root.CFrame = root.CFrame + Vector3.new(0, CONFIG.SpiderLiftHeight, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	end)

	local idx = 0
	for legIdx = 1, CONFIG.SpiderLegCount do
		local angle = (((legIdx - 1) / CONFIG.SpiderLegCount) * math.pi * 2) + (math.pi / 4)
		local segs = {}
		for sIdx = 1, CONFIG.SpiderSegmentsPerLeg do
			idx += 1
			table.insert(segs, MorphedLadders[idx])
		end
		local initFoot = root.Position + Vector3.new(math.cos(angle) * CONFIG.SpiderLegSpan, -CONFIG.SpiderLiftHeight, math.sin(angle) * CONFIG.SpiderLegSpan)
		table.insert(SpiderLegsData, {
			index = legIdx,
			baseAngle = angle,
			phaseOffset = (legIdx % 2 == 0) and 0 or math.pi,
			segments = segs,
			footPos = initFoot,
			prevFootPos = initFoot,
			nextFootPos = initFoot,
			stepProgress = 1,
			stepping = false,
		})
	end

	State.SpiderTransformed = true
	State.SpiderStanding = true
	SpiderAnimTime = 0
	setSpiderCharacterState(true, true)
	notify("noxass hub", "Đủ 12 thang! Đã biến hình & kéo lên cao!", 3)
end

local function toggleMorphAction()
	if State.SelectedMorph ~= "spider" then
		notify("noxass hub", "Hãy chọn Chân nhện trong menu Biến hóa trước!", 2.5)
		return
	end

	if State.SpiderTransformed then
		State.SpiderTransformed = false
		State.SpiderStanding = false
		releaseMorphedLadders()
		setSpiderCharacterState(false, false)
		notify("noxass hub", "Đã tách 12 thang và rơi xuống!", 2.5)
		return
	end

	local _, root = getCharacterParts()
	local inZone = scanLaddersInOrbitZone(root and root.Position)
	if #inZone < CONFIG.SpiderRequiredLadders then
		notify("noxass hub", "Chưa đủ thang trong vùng quỹ đạo (" .. tostring(#inZone) .. "/" .. tostring(CONFIG.SpiderRequiredLadders) .. ")!", 3)
		return
	end

	activateSpiderMorphWith12Ladders(inZone)
end

-- =================== GIAO DIEN CHINH, MENU BIEN HOA & NUT BIEN HOA ===================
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
LogoButton.BackgroundTransparency = 0
LogoButton.Text = "NH"
LogoButton.TextSize = 15
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.TextTransparency = 0
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 245, 0, 250)
MainFrame.Position = UDim2.new(0, 72, 0.14, 0)
MainFrame.BackgroundColor3 = CONFIG.Theme.BgDark
MainFrame.BackgroundTransparency = 0
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 14)
addStroke(MainFrame, 1.8, false)

local HeaderFrame = Instance.new("Frame")
HeaderFrame.Size = UDim2.new(1, 0, 0, 42)
HeaderFrame.BackgroundColor3 = CONFIG.Theme.BgCard
HeaderFrame.BackgroundTransparency = 0
HeaderFrame.BorderSizePixel = 0
HeaderFrame.Parent = MainFrame
addCorner(HeaderFrame, 14)
addStroke(HeaderFrame, 1.2, true)
makeDraggable(HeaderFrame, MainFrame)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 0, 19)
TitleLabel.Position = UDim2.new(0, 12, 0, 4)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "noxass hub"
TitleLabel.TextColor3 = CONFIG.Theme.TextMain
TitleLabel.TextTransparency = 0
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
VersionLabel.TextTransparency = 0
VersionLabel.TextSize = 10
VersionLabel.Font = Enum.Font.GothamMedium
VersionLabel.TextXAlignment = Enum.TextXAlignment.Left
VersionLabel.Parent = HeaderFrame

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -35, 0.5, -14)
CloseBtn.BackgroundColor3 = CONFIG.Theme.BgBtn
CloseBtn.BackgroundTransparency = 0
CloseBtn.Text = "X"
CloseBtn.TextColor3 = CONFIG.Theme.TextMain
CloseBtn.TextTransparency = 0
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

-- Menu phu nho hon: chon thu bien hoa duoc
local MorphPickerFrame = Instance.new("Frame")
MorphPickerFrame.Name = "MorphPickerFrame"
MorphPickerFrame.Size = UDim2.new(0, 168, 0, 102)
MorphPickerFrame.Position = UDim2.new(0, 326, 0.22, 0)
MorphPickerFrame.BackgroundColor3 = CONFIG.Theme.BgDark
MorphPickerFrame.BackgroundTransparency = 0
MorphPickerFrame.Visible = false
MorphPickerFrame.Active = true
MorphPickerFrame.Parent = ScreenGui
addCorner(MorphPickerFrame, 12)
addStroke(MorphPickerFrame, 1.5, true)

local MorphTitle = Instance.new("TextLabel")
MorphTitle.Size = UDim2.new(1, -12, 0, 26)
MorphTitle.Position = UDim2.new(0, 6, 0, 4)
MorphTitle.BackgroundTransparency = 1
MorphTitle.Text = "Chọn biến hóa"
MorphTitle.TextColor3 = CONFIG.Theme.TextMain
MorphTitle.TextSize = 13
MorphTitle.Font = Enum.Font.GothamBold
MorphTitle.Parent = MorphPickerFrame

local SpiderOptionBtn = Instance.new("TextButton")
SpiderOptionBtn.Name = "SpiderLegOptionBtn"
SpiderOptionBtn.Size = UDim2.new(1, -18, 0, 36)
SpiderOptionBtn.Position = UDim2.new(0, 9, 0, 38)
SpiderOptionBtn.BackgroundColor3 = CONFIG.Theme.BgBtn
SpiderOptionBtn.BackgroundTransparency = 0
SpiderOptionBtn.Text = "Chân nhện"
SpiderOptionBtn.TextColor3 = CONFIG.Theme.TextMain
SpiderOptionBtn.TextSize = 13
SpiderOptionBtn.Font = Enum.Font.GothamSemibold
SpiderOptionBtn.Parent = MorphPickerFrame
addCorner(SpiderOptionBtn, 9)
addStroke(SpiderOptionBtn, 1.3, true)

-- Nut Biến hóa dat canh nut ngoi / nhay ben phai duoi + bo dem thang -/12 o tren
local TransformGui = Instance.new("ScreenGui")
TransformGui.Name = "NoxassTransformGui"
TransformGui.ResetOnSpawn = false
TransformGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
TransformGui.Parent = CoreGui

local MorphHolder = Instance.new("Frame")
MorphHolder.Name = "MorphActionHolder"
MorphHolder.Size = UDim2.new(0, 84, 0, 66)
MorphHolder.Position = UDim2.new(0.755, 0, 0.745, 0)
MorphHolder.BackgroundTransparency = 1
MorphHolder.Visible = false
MorphHolder.Parent = TransformGui

local LadderCounterBadge = Instance.new("TextLabel")
LadderCounterBadge.Name = "LadderCounterBadge"
LadderCounterBadge.Size = UDim2.new(1, 0, 0, 18)
LadderCounterBadge.Position = UDim2.new(0, 0, 0, 0)
LadderCounterBadge.BackgroundColor3 = Color3.fromRGB(24, 28, 34)
LadderCounterBadge.BackgroundTransparency = 0.15
LadderCounterBadge.Text = "0/12"
LadderCounterBadge.TextColor3 = Color3.fromRGB(255, 215, 110)
LadderCounterBadge.TextSize = 11
LadderCounterBadge.Font = Enum.Font.GothamBold
LadderCounterBadge.Parent = MorphHolder
addCorner(LadderCounterBadge, 6)
addStroke(LadderCounterBadge, 1.2, true)

local MorphActionBtn = Instance.new("TextButton")
MorphActionBtn.Name = "MorphActionButton"
MorphActionBtn.Size = UDim2.new(1, 0, 0, 44)
MorphActionBtn.Position = UDim2.new(0, 0, 0, 21)
MorphActionBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 66)
MorphActionBtn.BackgroundTransparency = 0.15
MorphActionBtn.Text = "Biến hóa"
MorphActionBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
MorphActionBtn.TextSize = 12
MorphActionBtn.Font = Enum.Font.GothamBold
MorphActionBtn.Parent = MorphHolder
addCorner(MorphActionBtn, 12)
addStroke(MorphActionBtn, 1.6, true)

local function updateLadderCounterBadge(count)
	local safeCount = count or 0
	LadderCounterBadge.Text = tostring(safeCount) .. "/" .. tostring(CONFIG.SpiderRequiredLadders)
	if safeCount >= CONFIG.SpiderRequiredLadders or State.SpiderTransformed then
		LadderCounterBadge.TextColor3 = Color3.fromRGB(130, 255, 165)
	else
		LadderCounterBadge.TextColor3 = Color3.fromRGB(255, 215, 110)
	end
end

SpiderOptionBtn.MouseButton1Click:Connect(function()
	State.SelectedMorph = "spider"
	State.TransformPickerOpen = false
	MorphPickerFrame.Visible = false
	MorphHolder.Visible = true
	local _, root = getCharacterParts()
	updateLadderCounterBadge(#scanLaddersInOrbitZone(root and root.Position))
	notify("noxass hub", "Đã chọn Chân nhện! Đặt đủ 12 thang vào vùng quỹ đạo rồi bấm Biến hóa.", 3)
end)

MorphActionBtn.MouseButton1Click:Connect(function()
	toggleMorphAction()
end)

-- UI Dieu khien bom (Ben trai: Thang, Lui, Xich Trai, Xich Phai | Ben phai: Len, Xuong, Khai hoa)
local ControlGui = Instance.new("ScreenGui")
ControlGui.Name = "NoxassBombControlGui"
ControlGui.ResetOnSpawn = false
ControlGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ControlGui.Enabled = false
ControlGui.Parent = CoreGui

local LeftPad = Instance.new("Frame")
LeftPad.Name = "LeftMovePad"
LeftPad.Size = UDim2.new(0, 180, 0, 176)
LeftPad.Position = UDim2.new(0.03, 0, 0.50, 0)
LeftPad.BackgroundTransparency = 1
LeftPad.Parent = ControlGui

local RightPad = Instance.new("Frame")
RightPad.Name = "RightActionPad"
RightPad.Size = UDim2.new(0, 156, 0, 176)
RightPad.Position = UDim2.new(0.75, 0, 0.50, 0)
RightPad.BackgroundTransparency = 1
RightPad.Parent = ControlGui

local function makePadButton(parent, text, pos, size, bgColor, holdKey)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bgColor or Color3.fromRGB(36, 40, 48)
	b.BackgroundTransparency = 0.25
	b.Text = text
	b.TextColor3 = Color3.fromRGB(245, 248, 252)
	b.TextTransparency = 0
	b.TextSize = 13
	b.Font = Enum.Font.GothamBold
	b.Parent = parent
	addCorner(b, 10)
	addStroke(b, 1.4, true)

	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ActiveButtonInputs[input] = true
			if holdKey then
				MoveHold[holdKey] = true
			end
		end
	end)

	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ActiveButtonInputs[input] = nil
			if holdKey then
				MoveHold[holdKey] = false
			end
		end
	end)

	return b
end

makePadButton(LeftPad, "Thẳng", UDim2.new(0.33, 0, 0.02, 0), UDim2.new(0, 58, 0, 50), Color3.fromRGB(38, 44, 56), "Forward")
makePadButton(LeftPad, "Lùi", UDim2.new(0.33, 0, 0.68, 0), UDim2.new(0, 58, 0, 50), Color3.fromRGB(38, 44, 56), "Backward")
makePadButton(LeftPad, "Trái", UDim2.new(0.01, 0, 0.35, 0), UDim2.new(0, 58, 0, 50), Color3.fromRGB(38, 44, 56), "Left")
makePadButton(LeftPad, "Phải", UDim2.new(0.65, 0, 0.35, 0), UDim2.new(0, 58, 0, 50), Color3.fromRGB(38, 44, 56), "Right")

makePadButton(RightPad, "Lên", UDim2.new(0.04, 0, 0.02, 0), UDim2.new(0, 70, 0, 44), Color3.fromRGB(45, 95, 130), "Up")
makePadButton(RightPad, "Xuống", UDim2.new(0.52, 0, 0.02, 0), UDim2.new(0, 70, 0, 44), Color3.fromRGB(45, 95, 130), "Down")
local btnControlFire = makePadButton(RightPad, "KHAI HỎA", UDim2.new(0.04, 0, 0.36, 0), UDim2.new(0, 144, 0, 54), Color3.fromRGB(175, 58, 58), nil)

-- Vuot man hinh de doi huong cam khi dang dieu khien bom
trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not State.BombControlActive then return end
	if ActiveButtonInputs[input] then return end
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton2 or (input.UserInputType == Enum.UserInputType.MouseButton1 and not gameProcessed) then
		if not CamSwipeInput then
			CamSwipeInput = input
			LastCamSwipePos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
end))

trackConnection(UserInputService.InputChanged:Connect(function(input)
	if not State.BombControlActive then return end
	if input == CamSwipeInput and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local curPos = Vector2.new(input.Position.X, input.Position.Y)
		local delta = curPos - LastCamSwipePos
		LastCamSwipePos = curPos
		ControlledBombYaw -= delta.X * CONFIG.BombSwipeSensitivityX
		ControlledBombPitch = math.clamp(ControlledBombPitch - (delta.Y * CONFIG.BombSwipeSensitivityY), -1.15, 0.85)
	end
end))

trackConnection(UserInputService.InputEnded:Connect(function(input)
	ActiveButtonInputs[input] = nil
	if input == CamSwipeInput then
		CamSwipeInput = nil
	end
end))

-- Khi da bien hinh chan nhen: bam nhay se vuon chan nhen len cao
trackConnection(UserInputService.JumpRequest:Connect(function()
	if State.SpiderTransformed then
		State.SpiderStanding = not State.SpiderStanding
		setSpiderCharacterState(true, State.SpiderStanding)
	end
end))

local refreshCallbacks = {}

local function applyControlUiDim(dimmed)
	if not dimmed then
		LogoButton.BackgroundTransparency = 0
		LogoButton.TextTransparency = 0
		MainFrame.BackgroundTransparency = 0
		HeaderFrame.BackgroundTransparency = 0
		TitleLabel.TextTransparency = 0
		VersionLabel.TextTransparency = 0
		CloseBtn.BackgroundTransparency = 0
		CloseBtn.TextTransparency = 0
		for _, child in ipairs(ListHolder:GetChildren()) do
			if child:IsA("TextButton") then
				child.BackgroundTransparency = 0
				for _, sub in ipairs(child:GetChildren()) do
					if sub:IsA("TextLabel") then
						sub.TextTransparency = 0
					end
				end
			end
		end
		for _, fn in ipairs(refreshCallbacks) do fn() end
	else
		LogoButton.BackgroundTransparency = 0.9
		LogoButton.TextTransparency = 0.88
		MainFrame.BackgroundTransparency = 0.92
		HeaderFrame.BackgroundTransparency = 0.92
		TitleLabel.TextTransparency = 0.88
		VersionLabel.TextTransparency = 0.88
		CloseBtn.BackgroundTransparency = 0.92
		CloseBtn.TextTransparency = 0.88
		for _, child in ipairs(ListHolder:GetChildren()) do
			if child:IsA("TextButton") then
				child.BackgroundTransparency = 0.92
				for _, sub in ipairs(child:GetChildren()) do
					if sub:IsA("TextLabel") then
						sub.TextTransparency = 0.88
					end
				end
			end
		end
	end
end

local function resetMoveHold()
	MoveHold.Forward = false
	MoveHold.Backward = false
	MoveHold.Left = false
	MoveHold.Right = false
	MoveHold.Up = false
	MoveHold.Down = false
	table.clear(ActiveButtonInputs)
	CamSwipeInput = nil
end

local function getBombLookVector()
	local cf = CFrame.fromEulerAnglesYXZ(ControlledBombPitch, ControlledBombYaw, 0)
	return cf.LookVector.Unit
end

local function exitBombControl(fireNow)
	local bomb = ControlledBombPart
	local fireDir = getBombLookVector()

	State.BombControlActive = false
	ControlledBombPart = nil
	ControlledBombPos = nil
	resetMoveHold()
	ControlGui.Enabled = false
	applyControlUiDim(false)
	applyCameraState()

	if bomb then
		LockedFromOrbit[bomb] = nil
	end

	if bomb and bomb.Parent and not bomb.Anchored then
		if fireNow then
			pcall(function()
				bomb.CanCollide = true
				bomb.AssemblyLinearVelocity = fireDir * CONFIG.FirePower
				bomb.AssemblyAngularVelocity = fireDir * 70
				if typeof(firetouchinterest) == "function" then
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and plr.Character then
							local tRoot = plr.Character:FindFirstChild("HumanoidRootPart")
							if tRoot and (tRoot.Position - bomb.Position).Magnitude <= 14 then
								firetouchinterest(bomb, tRoot, 0)
								firetouchinterest(bomb, tRoot, 1)
							end
						end
					end
				end
			end)
			notify("noxass hub", "Đã khai hỏa & thoát điều khiển bom!", 2.5)
		else
			notify("noxass hub", "Đã thoát điều khiển bom.", 2)
		end
	end
end

btnControlFire.MouseButton1Click:Connect(function()
	exitBombControl(true)
end)

local function findGrabbedOrNearbyBomb()
	local grabbed = getGrabbedBombsOnly()
	if #grabbed > 0 then
		return grabbed[1]
	end
	local char, root, head = getCharacterParts()
	local centerPos = (head and head.Position) or (root and root.Position)
	if not centerPos then return nil end
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			if (entry.part.Position - centerPos).Magnitude <= 15 then
				return entry.part
			end
		end
	end
	for _, obj in ipairs(Workspace:GetChildren()) do
		local p = resolveProjectilePart(obj, false)
		if p and (p.Position - centerPos).Magnitude <= 13 then
			return p
		end
	end
	return nil
end

local function actionDieuKhienBom()
	if State.BombControlActive then
		exitBombControl(false)
		return
	end
	local bomb = findGrabbedOrNearbyBomb()
	if not bomb or not bomb.Parent or bomb.Anchored then
		notify("noxass hub", "Hãy grab vào quả bom trước rồi bấm Điều khiển bom!", 2.5)
		return
	end

	removeBombEntry(bomb)
	LockedFromOrbit[bomb] = true
	ControlledBombPart = bomb
	ControlledBombPos = bomb.Position

	local cam = Workspace.CurrentCamera
	if cam then
		local lv = cam.CFrame.LookVector
		ControlledBombYaw = math.atan2(-lv.X, -lv.Z)
		ControlledBombPitch = math.clamp(math.asin(math.clamp(lv.Y, -0.9, 0.9)), -1.15, 0.85)
		cam.CameraType = Enum.CameraType.Scriptable
	else
		ControlledBombYaw = 0
		ControlledBombPitch = -0.22
	end

	State.BombControlActive = true
	resetMoveHold()
	ControlGui.Enabled = true
	applyControlUiDim(true)
	notify("noxass hub", "Đang điều khiển bom! Vuốt màn hình để đổi hướng cam & bấm nút để lái.", 3)
end

-- =================== CAC CHUC NANG ===================
local function actionKhaiHoa()
	if State.BombControlActive then
		exitBombControl(true)
		return
	end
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
	notify("noxass hub", "Khai hỏa " .. tostring(fired) .. " đạn!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombsOnly()) do
			addBomb(b, true)
		end
		notify("noxass hub", "Bật Nạp bom/dao/lửa trại!", 2.5)
	else
		notify("noxass hub", "Tắt Nạp bom.", 2.5)
	end
end

local function actionBomHuyDiet()
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored and not LockedFromOrbit[entry.part] then
			table.insert(valid, entry)
		end
	end
	if #valid == 0 then notify("noxass hub", "Cần nạp bom/dao/lửa trại trước!", 2.5); return end
	local targets = getOtherPlayerRoots(CONFIG.DestroyerMaxSearchDist)
	if #targets == 0 then targets = getOtherPlayerRoots(nil) end
	if #targets == 0 then notify("noxass hub", "Không tìm thấy người chơi khác!", 2.5); return end
	local chosen = findPlayerClosestToCrosshair() or targets[1]
	for idx, entry in ipairs(valid) do
		entry.headOrbit = false
		entry.mode = "destroyer_orbit"
		entry.aimTargetPart = chosen
		entry.slotIndex = idx
		entry.slotTotal = #valid
		entry.phase = 0
	end
	notify("noxass hub", "Bom hủy diệt khóa " .. tostring(chosen.Parent.Name) .. "!", 3)
end

local function actionPhaoQuyDao()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub", "Chiêu đang chạy!", 2)
		return
	end
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored and not LockedFromOrbit[entry.part] then
			table.insert(valid, entry)
		end
	end
	if #valid < CONFIG.OrbitalMinBombs then
		notify("noxass hub", "Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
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

	notify("noxass hub", "Pháo quỹ đạo đang chạy!", 3)
end

local function actionBomNguyenThuy()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub", "Chiêu đang chạy!", 2)
		return
	end
	local valid = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored and not LockedFromOrbit[entry.part] then
			table.insert(valid, entry)
		end
	end
	if #valid < CONFIG.PrimalMinBombs then
		notify("noxass hub", "Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
		return
	end
	local targetRoot = findPlayerClosestToCrosshair() or getOtherPlayerRoots(nil)[1]
	if not targetRoot then
		notify("noxass hub", "Không tìm thấy mục tiêu nào!", 2.5)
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
	notify("noxass hub", "Bom nguyên thủy khóa " .. tostring(targetRoot.Parent.Name) .. "!", 3)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	notify("noxass hub", State.UnlockCamActive and "Đã bật Unlock cam." or "Đã tắt Unlock cam.", 2.5)
end

local function toggleBienHoaMenu()
	State.TransformPickerOpen = not State.TransformPickerOpen
	MorphPickerFrame.Visible = State.TransformPickerOpen
end

-- =================== TAO NUT MENU ===================
local function makeButton(order, text, isToggle, getActiveFn, onClickFn)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 35)
	btn.BackgroundColor3 = CONFIG.Theme.BgBtn
	btn.BackgroundTransparency = 0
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
	label.TextTransparency = 0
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
		badge.TextTransparency = 0
		badge.TextSize = 12
		badge.Font = Enum.Font.GothamBold
		badge.TextXAlignment = Enum.TextXAlignment.Right
		badge.Parent = btn
	end

	local function refresh()
		if State.BombControlActive then return end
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

makeButton(1, "Khai hỏa", false, nil, actionKhaiHoa)
makeButton(2, "Nạp bom", true, function() return State.NapBomActive end, toggleNapBom)
makeButton(3, "ESP bom", true, function() return State.EspBombActive end, toggleEspBomb)
makeButton(4, "Bom hủy diệt", false, nil, actionBomHuyDiet)
makeButton(5, "Pháo quỹ đạo", false, nil, actionPhaoQuyDao)
makeButton(6, "Bom nguyên thủy", false, nil, actionBomNguyenThuy)
makeButton(7, "Điều khiển bom", true, function() return State.BombControlActive end, actionDieuKhienBom)
makeButton(8, "Unlock cam", true, function() return State.UnlockCamActive end, toggleUnlockCam)
makeButton(9, "Biến hóa", false, nil, toggleBienHoaMenu)

LogoButton.MouseButton1Click:Connect(function()
	if State.BombControlActive then return end
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
	if not State.MenuOpen then
		State.TransformPickerOpen = false
		MorphPickerFrame.Visible = false
	end
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
	State.TransformPickerOpen = false
	MorphPickerFrame.Visible = false
end)

-- =================== VONG LAP CAMERA RENDERSTEPPED ===================
trackConnection(RunService.RenderStepped:Connect(function()
	if not State.BombControlActive then return end
	if not ControlledBombPart or not ControlledBombPart.Parent then return end

	local cam = Workspace.CurrentCamera
	if not cam then return end

	local targetPos = ControlledBombPos or ControlledBombPart.Position
	local lookDir = getBombLookVector()
	local camPos = targetPos - (lookDir * CONFIG.BombCamDist) + Vector3.new(0, 2.2, 0)
	local lookTarget = targetPos + (lookDir * 18)

	pcall(function()
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		cam.CFrame = CFrame.lookAt(camPos, lookTarget)
	end)
end))

-- =================== ANIMATION DI CHUYEN, DUNG LEN & VUON LEN CHO CHAN NHEN ===================
local function updateSpiderLegsAnimation(dt, root, rootPos, moveDir, yaw)
	if not State.SpiderTransformed or #SpiderLegsData == 0 then return end

	local char = LocalPlayer.Character
	local params = RaycastParams.new()
	if char then
		local filterList = { char }
		for _, lp in ipairs(MorphedLadders) do
			table.insert(filterList, lp)
		end
		params.FilterDescendantsInstances = filterList
		params.FilterType = Enum.RaycastFilterType.Exclude
	end

	local isMoving = moveDir and moveDir.Magnitude > 0.05
	SpiderAnimTime += dt * (isMoving and CONFIG.SpiderStepSpeed or 2.6)

	local stretchBonus = State.SpiderStanding and 3.6 or 0.0
	local idleBob = (not isMoving) and (math.sin(SpiderAnimTime) * 0.9) or 0.0
	local bodyCenter = rootPos + Vector3.new(0, 1.5 + idleBob, 0)

	local avgGroundY = 0
	local groundSamples = 0

	for _, leg in ipairs(SpiderLegsData) do
		local worldAngle = yaw + leg.baseAngle
		local dirXZ = Vector3.new(math.cos(worldAngle), 0, math.sin(worldAngle))
		local strideOffset = isMoving and (dirXZ * (math.sin(SpiderAnimTime + leg.phaseOffset) * 3.8)) or Vector3.zero
		local probeOrigin = rootPos + (dirXZ * CONFIG.SpiderLegSpan) + strideOffset + Vector3.new(0, 12, 0)
		local ray = Workspace:Raycast(probeOrigin, Vector3.new(0, -45, 0), params)
		local groundPos = ray and ray.Position or (rootPos + (dirXZ * CONFIG.SpiderLegSpan) + strideOffset - Vector3.new(0, CONFIG.SpiderLiftHeight, 0))

		avgGroundY += groundPos.Y
		groundSamples += 1

		if isMoving then
			if (groundPos - leg.nextFootPos).Magnitude > 2.4 and not leg.stepping then
				leg.stepping = true
				leg.stepProgress = 0
				leg.prevFootPos = leg.footPos
				leg.nextFootPos = groundPos
			end
			if leg.stepping then
				leg.stepProgress = math.min(1, leg.stepProgress + dt * CONFIG.SpiderStepSpeed)
				local t = leg.stepProgress
				local lift = math.sin(t * math.pi) * CONFIG.SpiderStepHeight
				leg.footPos = leg.prevFootPos:Lerp(leg.nextFootPos, t) + Vector3.new(0, lift, 0)
				if t >= 1 then
					leg.stepping = false
				end
			else
				leg.footPos = leg.footPos:Lerp(groundPos, math.min(1, dt * 14))
			end
		else
			leg.stepping = false
			leg.stepProgress = 1
			local reachLift = math.max(0, math.sin(SpiderAnimTime + leg.phaseOffset)) * (stretchBonus * 0.45)
			leg.footPos = leg.footPos:Lerp(groundPos + Vector3.new(0, reachLift, 0), math.min(1, dt * 10))
		end

		-- Ve 3 dot thang ghep chan nhen: khop vai -> khop giua -> khop duoi -> ban chan
		local p0 = bodyCenter + (dirXZ * 1.6)
		local p3 = leg.footPos
		local archLift = Vector3.new(0, (State.SpiderStanding and 6.2 or 3.6) + stretchBonus + idleBob, 0) + (dirXZ * (2.6 + stretchBonus * 0.35))
		local p1 = p0:Lerp(p3, 0.35) + archLift
		local p2 = p0:Lerp(p3, 0.70) + (archLift * 0.5)

		local joints = { p0, p1, p2, p3 }
		for sIdx = 1, #leg.segments do
			local segPart = leg.segments[sIdx]
			if segPart and segPart.Parent then
				local a = joints[sIdx]
				local b = joints[sIdx + 1]
				local mid = (a + b) * 0.5
				local segLen = math.max(0.6, (b - a).Magnitude)
				pcall(function()
					segPart.Size = Vector3.new(1.5, segLen, 0.45)
					segPart.CFrame = CFrame.lookAt(mid, b) * CFrame.Angles(math.pi * 0.5, 0, 0)
					segPart.AssemblyLinearVelocity = Vector3.zero
				end)
			end
		end
	end

	-- Giu nhan vat o tren cao theo do cao chan nhen + vuon len
	if root and groundSamples > 0 then
		local bv = root:FindFirstChild("NoxassSpiderLift")
		if bv then
			local meanY = avgGroundY / groundSamples
			local desiredY = meanY + CONFIG.SpiderLiftHeight + (State.SpiderStanding and 4.2 or 0.0) + idleBob
			local errY = desiredY - root.Position.Y
			bv.Velocity = Vector3.new(0, math.clamp(errY * 9, -32, 32), 0)
		end
	end
end

-- =================== VONG LAP CHINH ===================
local grabScanAccum = 0
local espScanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head, hum = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))
	local farAimPoint, currentAimDir = getCrosshairAimData()

	-- Quet & cap nhat bo dem thang -/12 trong vung quy dao
	if State.SelectedMorph == "spider" then
		if State.SpiderTransformed then
			updateLadderCounterBadge(CONFIG.SpiderRequiredLadders)
		else
			OrbitLaddersInZone = scanLaddersInOrbitZone(rootPos)
			updateLadderCounterBadge(#OrbitLaddersInZone)
		end
	end

	-- Xu ly di chuyen & animation khi da bien hinh Chan nhen
	if State.SpiderTransformed then
		local yaw = 0
		if root then
			local lv = root.CFrame.LookVector
			yaw = math.atan2(-lv.X, -lv.Z)
		end
		local flatMove = Vector3.zero
		if hum and root then
			local md = hum.MoveDirection
			if md.Magnitude > 0.05 then
				flatMove = Vector3.new(md.X, 0, md.Z).Unit
				root.CFrame = root.CFrame + (flatMove * CONFIG.SpiderWalkSpeed * dt)
				rootPos = root.Position
			end
		end
		updateSpiderLegsAnimation(dt, root, rootPos, flatMove, yaw)
	end

	-- Xu ly Dieu khien bom: di chuyen theo huong vuot cam + xich trai/phai
	if State.BombControlActive then
		if not ControlledBombPart or not ControlledBombPart.Parent or ControlledBombPart.Anchored then
			exitBombControl(false)
			for _, fn in ipairs(refreshCallbacks) do fn() end
		else
			removeBombEntry(ControlledBombPart)
			LockedFromOrbit[ControlledBombPart] = true

			if not ControlledBombPos then
				ControlledBombPos = ControlledBombPart.Position
			elseif (ControlledBombPart.Position - ControlledBombPos).Magnitude > 14 then
				ControlledBombPos = ControlledBombPart.Position
			end

			local forwardFlat = Vector3.new(-math.sin(ControlledBombYaw), 0, -math.cos(ControlledBombYaw)).Unit
			local rightFlat = Vector3.new(math.cos(ControlledBombYaw), 0, -math.sin(ControlledBombYaw)).Unit

			if MoveHold.Forward then
				ControlledBombPos += forwardFlat * CONFIG.BombControlMoveSpeed * dt
			end
			if MoveHold.Backward then
				ControlledBombPos -= forwardFlat * CONFIG.BombControlMoveSpeed * dt
			end
			if MoveHold.Left then
				ControlledBombPos -= rightFlat * CONFIG.BombControlStrafeSpeed * dt
			end
			if MoveHold.Right then
				ControlledBombPos += rightFlat * CONFIG.BombControlStrafeSpeed * dt
			end
			if MoveHold.Up then
				ControlledBombPos += Vector3.new(0, CONFIG.BombControlVerticalSpeed * dt, 0)
			end
			if MoveHold.Down then
				ControlledBombPos -= Vector3.new(0, CONFIG.BombControlVerticalSpeed * dt, 0)
			end

			local delta = ControlledBombPos - ControlledBombPart.Position
			pcall(function()
				ControlledBombPart.CanCollide = false
				ControlledBombPart.AssemblyLinearVelocity = delta * 16
				ControlledBombPart.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end

	if State.UnlockCamActive and not State.BombControlActive then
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
			if not getBombEntry(b) and not LockedFromOrbit[b] then
				addBomb(b, true)
			end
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
				if entry.mode == "orbital" and entry.part and entry.part.Parent and not entry.part.Anchored and not LockedFromOrbit[entry.part] then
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
			notify("noxass hub", "Pháo quỹ đạo đã phóng vào mục tiêu!", 2)
		end
	end

	if State.PrimalRunning then
		PrimalTimer += dt
		if not PrimalTargetRoot or not PrimalTargetRoot.Parent then
			PrimalTargetRoot = findPlayerClosestToCrosshair()
		end
		local ascendEnd = CONFIG.PrimalAscendDuration
		local diveStart = ascendEnd + CONFIG.PrimalOrbitAboveDuration
		if PrimalTimer >= diveStart then
			for _, entry in ipairs(Bombs) do
				if (entry.mode == "primal_ascend" or entry.mode == "primal_orbit_above") and entry.part and entry.part.Parent and not entry.part.Anchored and not LockedFromOrbit[entry.part] then
					entry.mode = "primal_track_strike"
					entry.phase = 0
					entry.aimTargetPart = PrimalTargetRoot
				end
			end
			State.PrimalRunning = false
		elseif PrimalTimer >= ascendEnd then
			for _, entry in ipairs(Bombs) do
				if entry.mode == "primal_ascend" and not LockedFromOrbit[entry.part] then
					entry.mode = "primal_orbit_above"
					entry.aimTargetPart = PrimalTargetRoot
				end
			end
		end
	end

	OrbitAngle = (OrbitAngle + CONFIG.OrbitSpeed * dt) % (math.pi * 2)
	local total = #Bombs
	for i = total, 1, -1 do
		local entry = Bombs[i]
		local part = entry.part
		if not part or not part.Parent or part.Anchored or LockedFromOrbit[part] then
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
					if other and other.part and other.part.Parent and not other.part.Anchored and not LockedFromOrbit[other.part] then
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
	table.clear(LockedFromOrbit)
	State.OrbitalRunning = false
	State.PrimalRunning = false
	State.SpiderTransformed = false
	State.SpiderStanding = false
	releaseMorphedLadders()
	OrbitalTargetRoot = nil
	PrimalTargetRoot = nil
	clearOrbitalMover()
	if State.BombControlActive then
		exitBombControl(false)
	end
	for _, fn in ipairs(refreshCallbacks) do fn() end
	applyCameraState()
end))

notify("noxass hub", "Sẵn sàng v2! Đặt 12 thang vào vùng quỹ đạo để biến hình!", 3.5)
