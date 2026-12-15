local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

if CoreGui:FindFirstChild("NoxassHubGui") then
	CoreGui.NoxassHubGui:Destroy()
end
if CoreGui:FindFirstChild("NoxassBombEspFolder") then
	CoreGui.NoxassBombEspFolder:Destroy()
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
	PullForce = 320,
	FirePower = 1000,
	CatchHandRadius = 9.5,
	GrabScanInterval = 0.22,
	EspRefreshInterval = 0.85,
	AvoidRadius = 7.2,
	AvoidPushSpeed = 18,
	ObstacleStopHoldTime = 0.28,
	-- Bom huy diet
	DestroyerMaxSearchDist = 140,
	DestroyerOrbitRadius = 11.5,
	DestroyerOrbitSpeed = 5.2,
	DestroyerConvergeTime = 2.6,
	DestroyerChaseSpeed = 165,
	-- Phao quy dao (gom -> xoay tron -> phong 1 nguoi gan tam ngam)
	OrbitalMinBombs = 1,
	OrbitalGatherDuration = 0.65,
	OrbitalSpinDuration = 1.85,
	OrbitalTotalDuration = 2.50,
	OrbitalGatherRadius = 3.2,
	OrbitalSpinRadius = 8.5,
	OrbitalSpinSpeed = 9.5,
	OrbitalLaunchSpeed = 950,
	-- Bom nguyen thuy (bay len cao ngang nui/ufo -> xoay tron tren dau -> gom nho dan -> lao xuong & bam theo muc tieu gan tam ngam)
	PrimalMinBombs = 1,
	PrimalAscendDuration = 1.0,
	PrimalHoverAboveHeight = 42.0, -- Cao ngang nui / vung UFO phia tren
	PrimalOrbitAboveDuration = 1.8,
	PrimalStartOrbitRadius = 15.0,
	PrimalEndOrbitRadius = 1.2,
	PrimalOrbitAboveSpeed = 6.5,
	PrimalStrikeSpeed = 980,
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
	OrbitalRunning = false,
	PrimalRunning = false,
}

local Bombs = {}
local OrbitAngle = 0
local ActiveConnections = {}
local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassBombEspFolder"
EspFolder.Parent = CoreGui

local OrbitalCenterPos = nil
local OrbitalRightVec = Vector3.new(1, 0, 0)
local OrbitalUpVec = Vector3.new(0, 1, 0)
local OrbitalTimer = 0
local OrbitalTargetRoot = nil

local PrimalTimer = 0
local PrimalTargetRoot = nil

pcall(function()
	if hookmetamethod and getnamecallmethod then
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
			local method = getnamecallmethod()
			if self == LocalPlayer and (method == "Kick" or method == "kick") then
				return nil
			end
			return oldNamecall(self, ...)
		end)
	end
end)

local function notify(title, text, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title or "noxass hub v1",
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
	if not char then return nil, nil, nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	return char, root, head
end

local function isIgnoredWorldPart(part)
	if not part or not part:IsA("BasePart") then return true end
	if part.Anchored then return true end
	local char = LocalPlayer.Character
	if char and part:IsDescendantOf(char) then return true end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and part:IsDescendantOf(plr.Character) then
			return true
		end
	end
	if part.Size.Magnitude > 14 then return true end
	return false
end

-- Ho tro bom, dao phay, rocket & lua trai
local function matchesProjectileKeyword(nameStr)
	if not nameStr then return false end
	local s = string.lower(nameStr)
	return string.find(s, "rocket")
		or string.find(s, "missile")
		or string.find(s, "bomb")
		or string.find(s, "tnt")
		or string.find(s, "explosive")
		or string.find(s, "grenade")
		or string.find(s, "proj")
		or string.find(s, "warhead")
		or string.find(s, "nuke")
		or string.find(s, "cleaver")
		or string.find(s, "knife")
		or string.find(s, "blade")
		or string.find(s, "dao")
		or string.find(s, "campfire")
		or string.find(s, "bonfire")
		or string.find(s, "luatrai")
		or string.find(s, "lua_trai")
		or string.find(s, "flame")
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

	checkContainer(Workspace:FindFirstChild("Bombs"))
	checkContainer(Workspace:FindFirstChild("Rockets"))
	checkContainer(Workspace:FindFirstChild("Missiles"))
	checkContainer(Workspace:FindFirstChild("Campfires"))
	checkContainer(Workspace:FindFirstChild("Active"))
	checkContainer(Workspace:FindFirstChild("Items"))
	checkContainer(Workspace)
	return found
end

local function refreshEspPinkBorders()
	clearEspVisuals()
	if not State.EspBombActive then return end

	local parts = scanAllProjectilesForEsp()
	for idx, part in ipairs(parts) do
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
		notify("noxass hub v1", "🩷 Bật ESP: bom, dao, rocket & lửa trại viền hồng!", 2.5)
	else
		clearEspVisuals()
		notify("noxass hub v1", "🩷 Tắt ESP.", 2.5)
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

	local raycastOrigin = (root and root.Position) or aimOrigin
	local params = RaycastParams.new()
	if char then
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Exclude
	end
	local result = Workspace:Raycast(raycastOrigin, aimDir * 220, params)
	local farPoint = result and result.Position or (raycastOrigin + aimDir * 160)
	return farPoint, aimDir, centerScreen, aimOrigin
end

local function findPlayerClosestToCrosshair()
	local cam = Workspace.CurrentCamera
	local _, aimDir, centerScreen, aimOrigin = getCrosshairAimData()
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
							local pxDist = (Vector2.new(screenPos.X, screenPos.Y) - centerScreen).Magnitude
							screenScore = pxDist + (dist * 0.15)
						end
					end

					local dirUnit = toTarget.Unit
					local dot = math.clamp(aimDir:Dot(dirUnit), -1, 1)
					local angleDeg = math.deg(math.acos(dot))
					local rayScore = (angleDeg * 18) + (dist * 0.25)

					local score = math.min(screenScore, rayScore)
					if score < bestScore then
						bestScore = score
						bestRoot = pRoot
					end
				end
			end
		end
	end

	return bestRoot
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
		if entry.part == part then
			return entry
		end
	end
	return nil
end

local function hookPartObstacleStop(entry, part)
	if not entry or not part or entry.touchHooked then return end
	entry.touchHooked = true
	local conn = part.Touched:Connect(function(hit)
		if not hit or not hit:IsA("BasePart") then return end
		local char = LocalPlayer.Character
		if char and hit:IsDescendantOf(char) then
			if entry.mode == "orbit" then
				local _, root, head = getCharacterParts()
				local anchor = (root and root.Position) or (head and head.Position)
				if anchor then
					local away = part.Position - anchor
					local awayDir = away.Magnitude > 0.05 and away.Unit or Vector3.new(0, 1, 0)
					entry.selfEjectTimer = 0.22
					pcall(function()
						part.AssemblyLinearVelocity = awayDir * 85 + Vector3.new(0, 22, 0)
						part.AssemblyAngularVelocity = Vector3.zero
					end)
				end
			end
			return
		end
		if hit.Anchored or hit.Size.Magnitude >= 5 then
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character and hit:IsDescendantOf(plr.Character) then
					return
				end
			end
			if entry.mode == "orbit" then
				entry.stopHoldTimer = CONFIG.ObstacleStopHoldTime
				pcall(function()
					part.AssemblyLinearVelocity = Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end)
	trackConnection(conn)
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
	if not bypassCap and #Bombs >= 100 then
		return nil
	end
	local entry = {
		part = part,
		headOrbit = headOrbit and true or false,
		headAngle = (#Bombs + 1) * 1.2,
		mode = "orbit",
		launchDir = nil,
		aimTargetPart = nil,
		phase = 0,
		captureGrace = 0.25,
		stopHoldTimer = 0,
		selfEjectTimer = 0,
		touchHooked = false,
		slotIndex = #Bombs + 1,
		slotTotal = 1,
		firedSpecial = false,
	}
	hookPartObstacleStop(entry, part)
	table.insert(Bombs, entry)
	return entry
end

local function getGrabbedBombsOnly()
	local char, root, head = getCharacterParts()
	local found = {}
	local seen = {}
	if not char then return found end

	local function push(p)
		if p and not seen[p] then
			seen[p] = true
			table.insert(found, p)
		end
	end

	for _, item in ipairs(char:GetChildren()) do
		local resolved = resolveProjectilePart(item, true)
		if resolved then
			push(resolved)
		elseif item:IsA("Tool") then
			for _, child in ipairs(item:GetChildren()) do
				local p = resolveProjectilePart(child, true)
				if p then
					push(p)
				end
			end
		end
	end

	local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	local handPos = (rightHand and rightHand.Position) or (leftHand and leftHand.Position) or (head and head.Position) or (root and root.Position)

	if handPos then
		for _, obj in ipairs(Workspace:GetChildren()) do
			local p = resolveProjectilePart(obj, false)
			if p and (p.Position - handPos).Magnitude <= CONFIG.CatchHandRadius then
				push(p)
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					local cp = resolveProjectilePart(child, false)
					if cp and (cp.Position - handPos).Magnitude <= CONFIG.CatchHandRadius then
						push(cp)
					end
				end
			end
		end
	end

	return found
end

local function captureNearbyBombsOnThrowAction()
	if not State.NapBomActive then return end
	local char, root, head = getCharacterParts()
	local anchor = (root and root.Position) or (head and head.Position)
	if not char or not anchor then return end

	for _, b in ipairs(getGrabbedBombsOnly()) do
		addBomb(b, true)
	end

	for _, obj in ipairs(Workspace:GetChildren()) do
		local p = resolveProjectilePart(obj, false)
		if p and (p.Position - anchor).Magnitude <= 14 then
			addBomb(p, true)
		end
	end
end

local function isBlockedAhead(part, targetPos)
	if not part or not part.Parent or not targetPos then return false end
	local delta = targetPos - part.Position
	local dist = delta.Magnitude
	if dist < 0.2 then return false end

	local params = RaycastParams.new()
	local filter = {}
	if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
	if part.Parent then table.insert(filter, part.Parent) end
	params.FilterDescendantsInstances = filter
	params.FilterType = Enum.RaycastFilterType.Exclude

	local hit = Workspace:Raycast(part.Position, delta.Unit * math.min(dist + 1.2, 4.0), params)
	if hit and hit.Instance and hit.Instance.CanCollide ~= false then
		if hit.Distance < 1.35 and hit.Instance.Size.Magnitude >= 4 then
			return true
		end
	end
	return false
end

local function applySelfSafetyAndOrbitSteer(part, orbitVel, targetPos, selfAnchor, entry)
	if not part or not part.Parent or not selfAnchor then return orbitVel end

	local toPart = part.Position - selfAnchor
	local dist = toPart.Magnitude
	local outDir = dist > 0.05 and toPart.Unit or Vector3.new(0, 1, 0)

	if entry and entry.selfEjectTimer and entry.selfEjectTimer > 0 then
		local ejectVel = outDir * 90 + Vector3.new(0, 20, 0)
		return ejectVel:Lerp(orbitVel, 0.35)
	end

	if dist < CONFIG.SelfSafeRadius then
		local pushStrength = math.clamp((CONFIG.SelfSafeRadius - dist) * 15, 40, 105)
		local pushOutVel = outDir * pushStrength + Vector3.new(0, 12, 0)
		return pushOutVel:Lerp(orbitVel, 1 - CONFIG.OrbitSteerWeight)
	end

	if orbitVel.Magnitude > 0.1 and orbitVel.Unit:Dot(-outDir) > 0.2 then
		local tangent = orbitVel - (-outDir * orbitVel:Dot(-outDir))
		if tangent.Magnitude < 4 then
			tangent = outDir:Cross(Vector3.new(0, 1, 0))
			if tangent.Magnitude < 0.05 then tangent = Vector3.new(1, 0, 0) end
			tangent = tangent.Unit * math.max(orbitVel.Magnitude, 24)
		end
		local toOrbit = targetPos and ((targetPos - part.Position).Unit * math.max(orbitVel.Magnitude, 24)) or tangent
		return tangent:Lerp(toOrbit, CONFIG.OrbitSteerWeight)
	end

	return orbitVel
end

local function moveBombSmooth(part, targetPos, maxSpeed, dodgeVec, gentleCapture, entry, protectSelfAnchor)
	if not part or not part.Parent or part.Anchored then return end

	if entry and entry.stopHoldTimer and entry.stopHoldTimer > 0 then
		pcall(function()
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end)
		return
	end

	if isBlockedAhead(part, targetPos) then
		if entry then
			entry.stopHoldTimer = 0.14
		end
		pcall(function()
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end)
		return
	end

	local toTarget = targetPos - part.Position
	local dist = toTarget.Magnitude

	local desiredVel = Vector3.zero
	if dist > 0.35 then
		local capSpeed = gentleCapture and math.min(maxSpeed, 65) or math.min(maxSpeed, 160)
		local dampSpeed = math.clamp(dist * (gentleCapture and 4.5 or 8.0), 8, capSpeed)
		desiredVel = toTarget.Unit * dampSpeed
	end

	if dodgeVec and dodgeVec.Magnitude > 0.01 then
		desiredVel = desiredVel + (dodgeVec.Unit * (gentleCapture and 6 or CONFIG.AvoidPushSpeed))
	end

	if protectSelfAnchor then
		desiredVel = applySelfSafetyAndOrbitSteer(part, desiredVel, targetPos, protectSelfAnchor, entry)
	end

	pcall(function()
		local curVel = part.AssemblyLinearVelocity
		local alpha = gentleCapture and 0.25 or 0.45
		part.AssemblyLinearVelocity = curVel:Lerp(desiredVel, alpha)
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

-- =================== CAC CHUC NANG ===================
-- Khai hoa: aim chuan vao tam ngam
local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub v1", "Chưa có bom/dao/lửa trại nào để khai hỏa!", 2.5)
		return
	end
	local farPoint, _, _, aimOrigin = getCrosshairAimData()
	local firedCount = 0
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			local delta = farPoint - entry.part.Position
			local dir = delta.Magnitude > 0.2 and delta.Unit or (farPoint - aimOrigin).Unit
			entry.headOrbit = false
			entry.mode = "fire"
			entry.launchDir = dir
			entry.phase = 0
			firedCount += 1
		end
	end
	notify("noxass hub v1", "🔥 Khai hỏa " .. tostring(firedCount) .. " đạn chuẩn tâm ngắm!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombsOnly()) do
			addBomb(b, true)
		end
		notify("noxass hub v1", "👍 Bật Nạp bom/dao/lửa trại!", 2.5)
	else
		notify("noxass hub v1", "👍 Tắt Nạp bom.", 2.5)
	end
end

local function actionBomHuyDiet()
	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries == 0 then
		notify("noxass hub v1", "🎯 Cần nạp bom/dao/lửa trại trước!", 2.5)
		return
	end

	local targets = getOtherPlayerRoots(CONFIG.DestroyerMaxSearchDist)
	if #targets == 0 then
		targets = getOtherPlayerRoots(nil)
	end
	if #targets == 0 then
		notify("noxass hub v1", "🎯 Không tìm thấy người chơi khác!", 2.5)
		return
	end

	local chosenTarget = findPlayerClosestToCrosshair() or targets[1]
	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "destroyer_orbit"
		entry.aimTargetPart = chosenTarget
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.stopHoldTimer = 0
	end

	notify("noxass hub v1", "🎯 Bom hủy diệt khóa " .. tostring(chosenTarget.Parent.Name) .. "!", 3)
end

-- Phao quy dao: gom toan bo -> xoay tron -> phong vao 1 nguoi gan tam ngam
local function actionPhaoQuyDao()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub v1", "☠️ Chiêu đang chạy!", 2)
		return
	end

	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries < CONFIG.OrbitalMinBombs then
		notify("noxass hub v1", "☠️ Cần ít nhất 1 quả/dao/lửa trại!", 2.5)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	local targetRoot = findPlayerClosestToCrosshair()
	if not targetRoot then
		local others = getOtherPlayerRoots(nil)
		targetRoot = others[1]
	end

	OrbitalTargetRoot = targetRoot
	OrbitalTimer = 0
	State.OrbitalRunning = true

	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.aimTargetPart = targetRoot
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedSpecial = false
		entry.stopHoldTimer = 0
	end

	local targetName = (targetRoot and targetRoot.Parent and targetRoot.Parent.Name) or "tâm ngắm"
	notify("noxass hub v1", "☠️ Pháo quỹ đạo: gom -> xoay -> phóng vào " .. tostring(targetName) .. "!", 3)
end

-- Bom nguyen thuy: ban toan bo len cao ngang nui/ufo -> xoay tron tren dau -> gom nho dan -> lao xuong & bam theo muc tieu gan tam ngam
local function actionBomNguyenThuy()
	if State.OrbitalRunning or State.PrimalRunning then
		notify("noxass hub v1", "🤓 Chiêu đang chạy!", 2)
		return
	end

	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries < CONFIG.PrimalMinBombs then
		notify("noxass hub v1", "🤓 Cần ít nhất 1 quả/dao/lửa trại để dùng Bom nguyên thủy!", 2.5)
		return
	end

	local targetRoot = findPlayerClosestToCrosshair()
	if not targetRoot then
		local others = getOtherPlayerRoots(nil)
		if #others == 0 then
			notify("noxass hub v1", "🤓 Không tìm thấy mục tiêu nào!", 2.5)
			return
		end
		targetRoot = others[1]
	end

	PrimalTargetRoot = targetRoot
	PrimalTimer = 0
	State.PrimalRunning = true

	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "primal_ascend"
		entry.aimTargetPart = targetRoot
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedSpecial = false
		entry.stopHoldTimer = 0
	end

	notify("noxass hub v1", "🤓 Bom nguyên thủy khóa " .. tostring(targetRoot.Parent.Name) .. ": bay cao xoay & gom lao xuống!", 3)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	if State.UnlockCamActive then
		notify("noxass hub v1", "📷 Đã bật Unlock cam.", 2.5)
	else
		notify("noxass hub v1", "📷 Đã tắt Unlock cam.", 2.5)
	end
end

-- =================== GIAO DIEN (LOGO CO DINH, MENU KEO THA & CUON DUOC) ===================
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
		if input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
			if dragging then
				local delta = input.Position - dragStart
				targetFrame.Position = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + delta.X,
					startPos.Y.Scale,
					startPos.Y.Offset + delta.Y
				)
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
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
LogoButton.AutoButtonColor = true
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 240, 0, 200)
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
VersionLabel.Text = "v1"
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
		for _, fn in ipairs(refreshCallbacks) do
			fn()
		end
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
makeButton(7, "Unlock cam 📷", true, function() return State.UnlockCamActive end, toggleUnlockCam)

LogoButton.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

trackConnection(UserInputService.TouchTap:Connect(function(positions, processedByGame)
	if State.NapBomActive and positions and positions[1] then
		local cam = Workspace.CurrentCamera
		local vpX = cam and cam.ViewportSize.X or 1280
		if positions[1].X >= vpX * 0.65 then
			task.delay(0.08, captureNearbyBombsOnThrowAction)
		end
	end
end))

trackConnection(UserInputService.InputEnded:Connect(function(input)
	if State.NapBomActive and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		local cam = Workspace.CurrentCamera
		local vpX = cam and cam.ViewportSize.X or 1280
		if input.Position.X >= vpX * 0.65 then
			task.delay(0.08, captureNearbyBombsOnThrowAction)
		end
	end
end))

-- =================== VONG LAP CHINH ===================
local grabScanAccum = 0
local espScanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))
	local farAimPoint, currentAimDir = getCrosshairAimData()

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
			if not getBombEntry(b) then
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
	OrbitalCenterPos = rootPos + (flatForward * 12) + Vector3.new(0, 6, 0)

	if State.OrbitalRunning then
		OrbitalTimer += dt
		if not OrbitalTargetRoot or not OrbitalTargetRoot.Parent then
			OrbitalTargetRoot = findPlayerClosestToCrosshair()
		end

		if OrbitalTimer >= CONFIG.OrbitalTotalDuration then
			local launchPos = (OrbitalTargetRoot and OrbitalTargetRoot.Parent and OrbitalTargetRoot.Position) or farAimPoint
			for _, entry in ipairs(Bombs) do
				if entry.mode == "orbital" and entry.part and entry.part.Parent and not entry.part.Anchored then
					local delta = launchPos - entry.part.Position
					local dir = delta.Magnitude > 0.2 and delta.Unit or currentAimDir
					entry.mode = "fire"
					entry.launchDir = dir
					entry.phase = 0
				end
			end
			State.OrbitalRunning = false
			OrbitalTargetRoot = nil
			notify("noxass hub v1", "☠️ Đã phóng toàn bộ vào mục tiêu gần tâm ngắm!", 2)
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
				if (entry.mode == "primal_ascend" or entry.mode == "primal_orbit_above") and entry.part and entry.part.Parent and not entry.part.Anchored then
					entry.mode = "primal_track_strike"
					entry.phase = 0
					entry.aimTargetPart = PrimalTargetRoot
				end
			end
			State.PrimalRunning = false
			notify("noxass hub v1", "🤓 Bom nguyên thủy lao xuống & bám theo mục tiêu!", 2.5)
		elseif PrimalTimer >= ascendEnd then
			for _, entry in ipairs(Bombs) do
				if entry.mode == "primal_ascend" then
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
		if not part or not part.Parent or part.Anchored then
			table.remove(Bombs, i)
		else
			if entry.captureGrace and entry.captureGrace > 0 then
				entry.captureGrace = math.max(0, entry.captureGrace - dt)
			end
			if entry.stopHoldTimer and entry.stopHoldTimer > 0 then
				entry.stopHoldTimer = math.max(0, entry.stopHoldTimer - dt)
			end
			if entry.selfEjectTimer and entry.selfEjectTimer > 0 then
				entry.selfEjectTimer = math.max(0, entry.selfEjectTimer - dt)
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
							local push = d > 0.05 and diff.Unit or Vector3.new(math.cos(i - j), 0.15, math.sin(i - j)).Unit
							local weight = (CONFIG.AvoidRadius - d) / CONFIG.AvoidRadius
							avoidVec = avoidVec + (push * (weight * 1.15))
						end
					end
				end
			end

			if entry.mode == "fire" then
				entry.phase += dt
				local dir = entry.launchDir or currentAimDir
				pcall(function()
					part.AssemblyLinearVelocity = dir.Unit * CONFIG.FirePower
					part.AssemblyAngularVelocity = Vector3.zero
				end)
				if entry.phase > 1.6 then
					entry.mode = "orbit"
					entry.phase = 0
				end
			elseif entry.mode == "destroyer_orbit" then
				entry.phase += dt
				local tRoot = entry.aimTargetPart
				if not tRoot or not tRoot.Parent then
					entry.mode = "orbit"
					entry.phase = 0
				else
					local tPos = tRoot.Position
					local distToTarget = (tPos - part.Position).Magnitude
					local convergeRatio = math.clamp(entry.phase / CONFIG.DestroyerConvergeTime, 0, 1)
					local curR = math.max(0.8, CONFIG.DestroyerOrbitRadius * (1 - convergeRatio * 0.92))
					local count = math.max(entry.slotTotal or total, 1)
					local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
					local ang = baseAng + (entry.phase * CONFIG.DestroyerOrbitSpeed)
					local goalPos = tPos + Vector3.new(
						math.cos(ang) * curR,
						1.2 * (1 - convergeRatio * 0.7),
						math.sin(ang) * curR
					)
					local delta = goalPos - part.Position
					local chaseSpeed = math.clamp(delta.Magnitude * 8, 28, CONFIG.DestroyerChaseSpeed)
					pcall(function()
						part.AssemblyLinearVelocity = delta.Magnitude > 0.1 and (delta.Unit * chaseSpeed) or Vector3.zero
						part.AssemblyAngularVelocity = Vector3.zero
					end)
					if distToTarget <= 3.6 and convergeRatio >= 0.55 then
						local hitDelta = tPos - part.Position
						pcall(function()
							part.AssemblyLinearVelocity = hitDelta.Magnitude > 0.05 and (hitDelta.Unit * 240) or Vector3.zero
						end)
					end
					if entry.phase > 4.2 then
						entry.mode = "orbit"
						entry.phase = 0
						entry.aimTargetPart = nil
					end
				end
			elseif entry.mode == "orbital" and OrbitalCenterPos then
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)

				if OrbitalTimer <= CONFIG.OrbitalGatherDuration then
					local gRatio = math.clamp(OrbitalTimer / CONFIG.OrbitalGatherDuration, 0, 1)
					local curR = CONFIG.OrbitRadius * (1 - gRatio) + (CONFIG.OrbitalGatherRadius * gRatio)
					local ang = OrbitAngle + baseAng
					local gatherGoal = OrbitalCenterPos + Vector3.new(math.cos(ang) * curR, 0, math.sin(ang) * curR)
					moveBombSmooth(part, gatherGoal, CONFIG.PullForce * 1.4, Vector3.zero, false, entry, nil)
				else
					local spinElapsed = OrbitalTimer - CONFIG.OrbitalGatherDuration
					local spinAng = baseAng + (spinElapsed * CONFIG.OrbitalSpinSpeed)
					local offset = (OrbitalRightVec * (math.cos(spinAng) * CONFIG.OrbitalSpinRadius))
						+ (OrbitalUpVec * (math.sin(spinAng) * CONFIG.OrbitalSpinRadius))
					moveBombSmooth(part, OrbitalCenterPos + offset, CONFIG.PullForce * 1.5, Vector3.zero, false, entry, nil)
				end
			elseif entry.mode == "primal_ascend" then
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				local anchorBase = (tRoot and tRoot.Parent and tRoot.Position) or rootPos
				local highHoverPos = anchorBase + Vector3.new(0, CONFIG.PrimalHoverAboveHeight, 0)
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local aRatio = math.clamp(PrimalTimer / CONFIG.PrimalAscendDuration, 0, 1)
				local r = CONFIG.PrimalStartOrbitRadius * (1 - aRatio * 0.4)
				local goalPos = highHoverPos + Vector3.new(math.cos(OrbitAngle + baseAng) * r, 0, math.sin(OrbitAngle + baseAng) * r)
				local delta = goalPos - part.Position
				pcall(function()
					part.AssemblyLinearVelocity = delta.Magnitude > 0.2 and (delta.Unit * math.clamp(delta.Magnitude * 6.5, 45, 220)) or Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			elseif entry.mode == "primal_orbit_above" then
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				local anchorBase = (tRoot and tRoot.Parent and tRoot.Position) or rootPos
				local highHoverPos = anchorBase + Vector3.new(0, CONFIG.PrimalHoverAboveHeight, 0)
				local orbitElapsed = math.max(0, PrimalTimer - CONFIG.PrimalAscendDuration)
				local shrinkRatio = math.clamp(orbitElapsed / CONFIG.PrimalOrbitAboveDuration, 0, 1)
				-- Gom dan dan tu vong lon ve gan tam tren dau muc tieu
				local curR = CONFIG.PrimalStartOrbitRadius * (1 - shrinkRatio) + (CONFIG.PrimalEndOrbitRadius * shrinkRatio)
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local ang = baseAng + (orbitElapsed * CONFIG.PrimalOrbitAboveSpeed)
				local goalPos = highHoverPos + Vector3.new(math.cos(ang) * curR, 0, math.sin(ang) * curR)
				local delta = goalPos - part.Position
				pcall(function()
					part.AssemblyLinearVelocity = delta.Magnitude > 0.15 and (delta.Unit * math.clamp(delta.Magnitude * 8, 55, 260)) or Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			elseif entry.mode == "primal_track_strike" then
				entry.phase += dt
				local tRoot = entry.aimTargetPart or PrimalTargetRoot
				if tRoot and tRoot.Parent then
					local targetPos = tRoot.Position
					local delta = targetPos - part.Position
					local dist = delta.Magnitude
					local speed = math.clamp(dist * 14, 180, CONFIG.PrimalStrikeSpeed)
					pcall(function()
						part.AssemblyLinearVelocity = dist > 0.15 and (delta.Unit * speed) or Vector3.zero
						part.AssemblyAngularVelocity = Vector3.zero
					end)
				else
					pcall(function()
						part.AssemblyLinearVelocity = currentAimDir * CONFIG.PrimalStrikeSpeed
						part.AssemblyAngularVelocity = Vector3.zero
					end)
				end
				if entry.phase > 3.2 then
					entry.mode = "orbit"
					entry.phase = 0
					entry.aimTargetPart = nil
				end
			elseif entry.headOrbit then
				entry.headAngle = (entry.headAngle + CONFIG.HeadOrbitSpeed * dt) % (math.pi * 2)
				local p = headPos + Vector3.new(
					math.cos(entry.headAngle) * CONFIG.HeadOrbitRadius,
					CONFIG.HeadOrbitHeight,
					math.sin(entry.headAngle) * CONFIG.HeadOrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec, gentleCapture, entry, rootPos)
			else
				local slice = (math.pi * 2) / math.max(total, 1)
				local ang = OrbitAngle + slice * i
				local p = rootPos + Vector3.new(
					math.cos(ang) * CONFIG.OrbitRadius,
					CONFIG.OrbitHeightOffset,
					math.sin(ang) * CONFIG.OrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec, gentleCapture, entry, rootPos)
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
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v1", "Sẵn sàng v1! Đã cập nhật Pháo quỹ đạo, Bom nguyên thủy, Khai hỏa & Lửa trại!", 3.5)
