local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer

if CoreGui:FindFirstChild("NoxassHubGui") then
	CoreGui.NoxassHubGui:Destroy()
end

-- =================== CAU HINH ===================
-- Rong 1.2 lan va cao them 1 it so voi muc truoc (OrbitRadius = 47.5, OrbitHeightOffset = 28.08)
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 47.5 * 1.2,          -- Rong 1.2 lan (57.0)
	OrbitHeightOffset = 28.08 + 2.2,   -- Cao them 1 it (30.28)
	OrbitSpeed = 1.9,
	HeadOrbitRadius = 23.0 * 1.2,      -- Rong 1.2 lan (27.6)
	HeadOrbitHeight = 14.82 + 1.5,     -- Cao them 1 it (16.32)
	HeadOrbitSpeed = 1.9,
	PullForce = 400,
	FirePower = 1000,
	SummonCount = 10,
	AimBotLeadTime = 0.42,
	AimBotSpeed = 1050,
	NearBombRadius = 16,
	NearBombInterval = 0.6,            -- Quet thưa hon de giam lag
	AvoidRadius = 4.5,
	AvoidPushSpeed = 24,
	-- Phao quy dao (3s chon vi tri + xoay vong 3s)
	OrbitalMinBombs = 2,
	OrbitalClimbHeight = 24,
	OrbitalClimbDuration = 0.7,
	OrbitalAimSpinDuration = 3.0,
	OrbitalTotalDuration = 3.7,
	OrbitalCircleRadius = 7.5,
	OrbitalSpinSpeed = 8.5,
	-- Bom nguyen thuy 🤓 (can >= 3 qua: bay len tu tu -> gom lai -> tach xoay quanh minh 3s -> moi qua aim 1 nguoi lao toi)
	PrimalMinBombs = 3,
	PrimalClimbHeight = 26.0,
	PrimalClimbDuration = 1.1,
	PrimalGatherDuration = 0.6,
	PrimalSpinDuration = 3.0,
	PrimalOrbitRadius = 13.5,
	PrimalSpinSpeed = 6.5,
	PrimalStrikeSpeed = 950,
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
	}
}

-- =================== TRANG THAI ===================
local State = {
	MenuOpen = false,
	NapBomActive = false,
	TuDongNapActive = false,
	UnlockCamActive = false,
	OrbitalRunning = false,
	PrimalRunning = false,
}

-- mode: "orbit" | "fire" | "orbital" | "primal_spin" | "primal_aim" | "aimbot"
local Bombs = {}
local OrbitAngle = 0
local ActiveConnections = {}

local OrbitalTargetHoverPos = nil
local OrbitalCenterPos = nil
local OrbitalRightVec = Vector3.new(1, 0, 0)
local OrbitalUpVec = Vector3.new(0, 1, 0)
local OrbitalAimDir = Vector3.new(0, 0, -1)
local OrbitalTimer = 0
local OrbitalBodyVel = nil

local PrimalTargetHoverPos = nil
local PrimalTimer = 0
local PrimalBodyVel = nil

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
	if part.Size.Magnitude > 45 then return true end
	return false
end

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
		or string.find(s, "ammo")
		or string.find(s, "orb")
		or string.find(s, "ball")
end

local function resolveProjectilePart(obj, allowLooseUnanchored)
	if not obj then return nil end

	if obj:IsA("BasePart") then
		if isIgnoredWorldPart(obj) then return nil end
		if matchesProjectileKeyword(obj.Name)
			or obj:GetAttribute("IsBomb") or obj:GetAttribute("Bomb")
			or obj:GetAttribute("IsRocket") or obj:GetAttribute("IsMissile") then
			return obj
		end
		local parent = obj.Parent
		if parent and parent ~= Workspace then
			if matchesProjectileKeyword(parent.Name) then
				return obj
			end
			if allowLooseUnanchored and (parent:IsA("Model") or parent:IsA("Folder") or parent:IsA("Tool")) then
				return obj
			end
		end
		if allowLooseUnanchored and obj.Parent == Workspace then
			return obj
		end
		return nil
	end

	if obj:IsA("Model") or obj:IsA("Tool") then
		if Players:GetPlayerFromCharacter(obj) then return nil end
		local nameMatched = matchesProjectileKeyword(obj.Name)
		local primary = obj:IsA("Model") and obj.PrimaryPart or nil
		if primary and primary:IsA("BasePart") and not isIgnoredWorldPart(primary) then
			if nameMatched or matchesProjectileKeyword(primary.Name) or allowLooseUnanchored then
				return primary
			end
		end
		for _, desc in ipairs(obj:GetChildren()) do
			if desc:IsA("BasePart") and not isIgnoredWorldPart(desc) then
				if nameMatched or matchesProjectileKeyword(desc.Name) or allowLooseUnanchored then
					return desc
				end
			end
		end
	end

	return nil
end

local function getBombEntry(part)
	for _, entry in ipairs(Bombs) do
		if entry.part == part then
			return entry
		end
	end
	return nil
end

local function triggerDodgeFromNewBomb(newPart, newEntry)
	if not newPart or not newPart.Parent then return end
	local newPos = newPart.Position
	for idx, entry in ipairs(Bombs) do
		if entry ~= newEntry and entry.part and entry.part.Parent and not entry.part.Anchored then
			entry.headAngle = (entry.headAngle + 0.45) % (math.pi * 2)
			local delta = entry.part.Position - newPos
			local dist = delta.Magnitude
			if dist < CONFIG.AvoidRadius * 1.5 then
				local pushDir = dist > 0.05 and delta.Unit or Vector3.new(math.cos(idx), 0.2, math.sin(idx)).Unit
				entry.dodgeTimer = 0.45
				entry.dodgeDir = pushDir
			end
		end
	end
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
		dodgeTimer = 0,
		dodgeDir = Vector3.zero,
		slotIndex = #Bombs + 1,
		slotTotal = 1,
		firedSpecial = false,
	}
	table.insert(Bombs, entry)
	triggerDodgeFromNewBomb(part, entry)
	return entry
end

local function getGrabbedBombs()
	local char, root, head = getCharacterParts()
	local found = {}
	if not char then return found end

	local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local leftHand = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")

	for _, item in ipairs(char:GetChildren()) do
		local resolved = resolveProjectilePart(item, true)
		if resolved then
			table.insert(found, resolved)
		elseif item:IsA("Tool") then
			for _, desc in ipairs(item:GetChildren()) do
				local p = resolveProjectilePart(desc, true)
				if p then
					table.insert(found, p)
				end
			end
		end
	end

	local handPoints = {}
	if rightHand then table.insert(handPoints, rightHand.Position) end
	if leftHand then table.insert(handPoints, leftHand.Position) end
	if #handPoints == 0 then
		local anchor = (head and head.Position) or (root and root.Position)
		if anchor then table.insert(handPoints, anchor) end
	end

	for _, obj in ipairs(Workspace:GetChildren()) do
		local p = resolveProjectilePart(obj, false)
		if p then
			for _, hp in ipairs(handPoints) do
				if (p.Position - hp).Magnitude <= 12 then
					table.insert(found, p)
					break
				end
			end
		end
	end

	return found
end

-- Quet nhe chi cac cap con truc tiep de giam lag
local function scanNearBombsLight(originPos, radius)
	local found = {}
	local function checkContainer(container)
		if not container then return end
		for _, obj in ipairs(container:GetChildren()) do
			local p = resolveProjectilePart(obj, false)
			if p and (p.Position - originPos).Magnitude <= radius then
				table.insert(found, p)
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					local cp = resolveProjectilePart(child, false)
					if cp and (cp.Position - originPos).Magnitude <= radius then
						table.insert(found, cp)
					end
				end
			end
		end
	end

	checkContainer(Workspace)
	checkContainer(Workspace:FindFirstChild("Active"))
	checkContainer(Workspace:FindFirstChild("Parts"))
	checkContainer(Workspace:FindFirstChild("Items"))
	checkContainer(Workspace:FindFirstChild("Rockets"))
	checkContainer(Workspace:FindFirstChild("Missiles"))
	checkContainer(Workspace:FindFirstChild("Bombs"))
	return found
end

-- Kich hoat tool / remote / prompt / nut trieu hoi bom neu co san
local function triggerGameBombSpawnEvents()
	local char = LocalPlayer.Character
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")

	local function tryActivateTool(container)
		if not container then return end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") then
				local n = string.lower(item.Name)
				if string.find(n, "bomb") or string.find(n, "rocket") or string.find(n, "missile") or string.find(n, "spawn") or string.find(n, "summon") or string.find(n, "toy") then
					pcall(function()
						if item.Parent ~= char and char then
							item.Parent = char
						end
						item:Activate()
					end)
				end
			end
		end
	end

	tryActivateTool(backpack)
	tryActivateTool(char)

	pcall(function()
		local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then
			for _, obj in ipairs(playerGui:GetDescendants()) do
				if obj:IsA("TextButton") or obj:IsA("ImageButton") then
					local nameCheck = string.lower(obj.Name)
					local textCheck = obj:IsA("TextButton") and string.lower(obj.Text) or ""
					if string.find(nameCheck, "bomb") or string.find(nameCheck, "rocket") or string.find(nameCheck, "summon") or string.find(nameCheck, "spawn")
						or string.find(textCheck, "bomb") or string.find(textCheck, "rocket") or string.find(textCheck, "summon") or string.find(textCheck, "spawn") then
						for _, sig in ipairs({ "MouseButton1Click", "Activated" }) do
							if obj[sig] then
								for _, conn in ipairs(getconnections(obj[sig])) do
									pcall(function() conn:Fire() end)
								end
							end
						end
					end
				end
			end
		end
	end)
end

local function getOtherPlayerRoots()
	local targets = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local root = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
			if root and root:IsA("BasePart") and (not hum or hum.Health > 0) then
				table.insert(targets, root)
			end
		end
	end
	return targets
end

local function predictTargetPoint(targetRoot, leadTime)
	if not targetRoot or not targetRoot.Parent then return nil end
	local vel = Vector3.zero
	pcall(function()
		vel = targetRoot.AssemblyLinearVelocity
	end)
	local horizVel = Vector3.new(vel.X, math.clamp(vel.Y * 0.35, -12, 12), vel.Z)
	return targetRoot.Position + (horizVel * (leadTime or CONFIG.AimBotLeadTime))
end

local function getCrosshairAimData()
	local cam = Workspace.CurrentCamera
	local char, root = getCharacterParts()
	local aimDir = Vector3.new(0, 0, -1)

	if cam then
		local vpSize = cam.ViewportSize
		local centerScreen = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
		local ray = cam:ViewportPointToRay(centerScreen.X, centerScreen.Y)
		aimDir = ray.Direction.Unit
	elseif root then
		aimDir = root.CFrame.LookVector.Unit
	end

	local raycastOrigin = (root and root.Position) or Vector3.zero
	local params = RaycastParams.new()
	if char then
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Exclude
	end
	local result = Workspace:Raycast(raycastOrigin, aimDir * 160, params)
	local farPoint = result and result.Position or (raycastOrigin + aimDir * 120)
	return farPoint, aimDir
end

local function moveBombSmooth(part, targetPos, maxSpeed, dodgeVec)
	if not part or not part.Parent or part.Anchored then return end
	local toTarget = targetPos - part.Position
	local dist = toTarget.Magnitude

	local desiredVel = Vector3.zero
	if dist > 0.08 then
		local dampSpeed = math.clamp(dist * 9, 10, maxSpeed)
		if dist < 0.45 then
			dampSpeed = dist * 8
		end
		desiredVel = toTarget.Unit * dampSpeed
	end

	if dodgeVec and dodgeVec.Magnitude > 0.01 then
		desiredVel = desiredVel + (dodgeVec.Unit * CONFIG.AvoidPushSpeed)
	end

	pcall(function()
		local curVel = part.AssemblyLinearVelocity
		part.AssemblyLinearVelocity = curVel:Lerp(desiredVel, 0.5)
		part.AssemblyAngularVelocity = part.AssemblyAngularVelocity:Lerp(Vector3.zero, 0.5)
	end)
end

local function clearHoverMover()
	if OrbitalBodyVel then
		pcall(function() OrbitalBodyVel:Destroy() end)
		OrbitalBodyVel = nil
	end
	if PrimalBodyVel then
		pcall(function() PrimalBodyVel:Destroy() end)
		PrimalBodyVel = nil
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

local function createVerticalHoverVel(name)
	local char, root = getCharacterParts()
	if not char or not root then return nil end
	local bv = Instance.new("BodyVelocity")
	bv.Name = name
	bv.MaxForce = Vector3.new(0, 1e6, 0)
	bv.Velocity = Vector3.new(0, 0, 0)
	bv.Parent = root
	return bv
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
local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub v1", "Chua co bom nao de khai hoa!", 2.5)
		return
	end
	local _, aimDir = getCrosshairAimData()
	local firedCount = 0
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			entry.headOrbit = false
			entry.mode = "fire"
			entry.launchDir = aimDir
			entry.phase = 0
			firedCount += 1
		end
	end
	notify("noxass hub v1", "🔥 Khai hoa " .. tostring(firedCount) .. " qua (luc 1000)!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		local char, root, head = getCharacterParts()
		local anchor = (root and root.Position) or (head and head.Position)
		for _, b in ipairs(getGrabbedBombs()) do
			addBomb(b, true)
		end
		if anchor then
			for _, b in ipairs(scanNearBombsLight(anchor, CONFIG.NearBombRadius)) do
				addBomb(b, false)
			end
		end
		notify("noxass hub v1", "👍 Bat Nap bom!", 2.5)
	else
		notify("noxass hub v1", "👍 Tat Nap bom.", 2.5)
	end
end

local function toggleTuDongNap()
	State.TuDongNapActive = not State.TuDongNapActive
	if State.TuDongNapActive then
		notify("noxass hub v1", "🧲 Bat Tu dong nap (che do nhe, it lag)!", 2.5)
	else
		notify("noxass hub v1", "🧲 Tat Tu dong nap.", 2.5)
	end
end

-- Trieu hoi 10 qua bom & nap vao luon
local function actionTrieuHoi10Bom()
	triggerGameBombSpawnEvents()

	task.delay(0.2, function()
		local char, root, head = getCharacterParts()
		local anchor = (root and root.Position) or (head and head.Position) or Vector3.zero
		local candidates = scanNearBombsLight(anchor, 120)
		local addedCount = 0

		for _, part in ipairs(candidates) do
			if addedCount >= CONFIG.SummonCount then break end
			if not getBombEntry(part) then
				local e = addBomb(part, false)
				if e then
					addedCount += 1
				end
			end
		end

		local totalReady = math.min(#Bombs, CONFIG.SummonCount)
		notify("noxass hub v1", "💣 Đã triệu hồi & nạp " .. tostring(addedCount) .. " quả mới (" .. tostring(totalReady) .. "/10)!", 3)
	end)
end

local function actionAimBot()
	local chosenIndex = nil
	for i, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			chosenIndex = i
			break
		end
	end

	if not chosenIndex then
		local char, root, head = getCharacterParts()
		local anchor = (root and root.Position) or (head and head.Position) or Vector3.zero
		local near = scanNearBombsLight(anchor, 40)
		if near[1] then
			local added = addBomb(near[1], false, true)
			if added then
				chosenIndex = #Bombs
			end
		end
	end

	if not chosenIndex then
		notify("noxass hub v1", "🎯 Không có quả bom nào để bắn!", 2.5)
		return
	end

	local targets = getOtherPlayerRoots()
	if #targets == 0 then
		notify("noxass hub v1", "🎯 Không tìm thấy người chơi khác để aim!", 2.5)
		return
	end

	local pool = {}
	for _, t in ipairs(targets) do table.insert(pool, t) end
	local picked = {}
	local pickCount = math.min(2, #pool)
	for _ = 1, pickCount do
		local rIdx = math.random(1, #pool)
		table.insert(picked, table.remove(pool, rIdx))
	end

	local predictedPoints = {}
	for _, pRoot in ipairs(picked) do
		local pt = predictTargetPoint(pRoot, CONFIG.AimBotLeadTime)
		if pt then
			table.insert(predictedPoints, pt)
		end
	end

	local aimPoint
	if #predictedPoints >= 2 then
		aimPoint = (predictedPoints[1] + predictedPoints[2]) * 0.5
	elseif #predictedPoints == 1 then
		aimPoint = predictedPoints[1]
	else
		aimPoint = select(1, getCrosshairAimData())
	end

	local entry = table.remove(Bombs, chosenIndex)
	entry.headOrbit = false
	entry.mode = "aimbot"
	entry.phase = 0

	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		entry.phase += dt
		if not entry.part or not entry.part.Parent or entry.part.Anchored or entry.phase > 2.2 then
			if conn then conn:Disconnect() end
			return
		end

		local liveGoal = aimPoint
		if #picked == 1 and picked[1] and picked[1].Parent then
			liveGoal = predictTargetPoint(picked[1], CONFIG.AimBotLeadTime) or aimPoint
		elseif #picked >= 2 then
			local p1 = picked[1] and picked[1].Parent and predictTargetPoint(picked[1], CONFIG.AimBotLeadTime)
			local p2 = picked[2] and picked[2].Parent and predictTargetPoint(picked[2], CONFIG.AimBotLeadTime)
			if p1 and p2 then
				liveGoal = (p1 + p2) * 0.5
			elseif p1 or p2 then
				liveGoal = p1 or p2
			end
		end

		local delta = liveGoal - entry.part.Position
		if delta.Magnitude > 0.2 then
			pcall(function()
				entry.part.AssemblyLinearVelocity = delta.Unit * CONFIG.AimBotSpeed
				entry.part.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end)
	trackConnection(conn)

	notify("noxass hub v1", "🎯 Aim bot đã khóa " .. tostring(pickCount) .. " mục tiêu & đoán hướng bắn!", 2.5)
end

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
		notify("noxass hub v1", "☠️ Can it nhat " .. tostring(CONFIG.OrbitalMinBombs) .. " qua!", 2.5)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	clearHoverMover()
	OrbitalTargetHoverPos = root.Position + Vector3.new(0, CONFIG.OrbitalClimbHeight, 0)
	OrbitalTimer = 0
	State.OrbitalRunning = true
	OrbitalBodyVel = createVerticalHoverVel("NoxassOrbitalHover")

	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedSpecial = false
	end

	notify("noxass hub v1", "☠️ Bay len & xoay 3s — di tam chon vi tri!", 3)
end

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
		notify("noxass hub v1", "🤓 Bom nguyên thủy cần từ " .. tostring(CONFIG.PrimalMinBombs) .. " quả trở lên!", 3)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	clearHoverMover()
	PrimalTargetHoverPos = root.Position + Vector3.new(0, CONFIG.PrimalClimbHeight, 0)
	PrimalTimer = 0
	State.PrimalRunning = true
	PrimalBodyVel = createVerticalHoverVel("NoxassPrimalHover")

	local targets = getOtherPlayerRoots()
	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "primal_spin"
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedSpecial = false
		if #targets > 0 then
			entry.aimTargetPart = targets[((idx - 1) % #targets) + 1]
		else
			entry.aimTargetPart = nil
		end
	end

	notify("noxass hub v1", "🤓 Bom nguyên thủy: bay lên từ từ, gom & xoay 3s rồi aim từng người!", 3)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	if State.UnlockCamActive then
		notify("noxass hub v1", "📷 Da bat Unlock cam.", 2.5)
	else
		notify("noxass hub v1", "📷 Da tat Unlock cam.", 2.5)
	end
end

-- =================== GIAO DIEN (VIEN XAM & XAM NHAT, MENU NGAN CO CUON) ===================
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
LogoButton.Position = UDim2.new(0, 20, 0.24, 0)
LogoButton.BackgroundColor3 = CONFIG.Theme.BgCard
LogoButton.Text = "💣"
LogoButton.TextSize = 22
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.AutoButtonColor = true
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 246, 0, 220)
MainFrame.Position = UDim2.new(0, 76, 0.065, 0)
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

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 0, 19)
TitleLabel.Position = UDim2.new(0, 12, 0, 4)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "💣 noxass hub"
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
makeButton(3, "Tự động nạp 🧲", true, function() return State.TuDongNapActive end, toggleTuDongNap)
makeButton(4, "Triệu hồi 10 quả bom 💣", false, nil, actionTrieuHoi10Bom)
makeButton(5, "Aim bot 🎯", false, nil, actionAimBot)
makeButton(6, "Pháo quỹ đạo ☠️", false, nil, actionPhaoQuyDao)
makeButton(7, "Bom nguyên thủy 🤓", false, nil, actionBomNguyenThuy)
makeButton(8, "Unlock cam 📷", true, function() return State.UnlockCamActive end, toggleUnlockCam)

LogoButton.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

-- =================== VONG LAP CHINH ===================
local nearScanAccum = 0
local grabScanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))
	local _, currentAimDir = getCrosshairAimData()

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

	grabScanAccum += dt
	if State.NapBomActive and grabScanAccum >= 0.1 then
		grabScanAccum = 0
		for _, b in ipairs(getGrabbedBombs()) do
			if not getBombEntry(b) then
				addBomb(b, true)
			end
		end
	end

	nearScanAccum += dt
	if (State.NapBomActive or State.TuDongNapActive) and nearScanAccum >= CONFIG.NearBombInterval then
		nearScanAccum = 0
		for _, b in ipairs(scanNearBombsLight(rootPos, CONFIG.NearBombRadius)) do
			if not getBombEntry(b) then
				addBomb(b, false)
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
	OrbitalAimDir = currentAimDir.Unit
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

		if OrbitalTimer >= CONFIG.OrbitalTotalDuration then
			for _, entry in ipairs(Bombs) do
				if entry.mode == "orbital" and entry.part and entry.part.Parent and not entry.part.Anchored then
					entry.mode = "fire"
					entry.launchDir = OrbitalAimDir
					entry.phase = 0
				end
			end
			clearHoverMover()
			State.OrbitalRunning = false
			notify("noxass hub v1", "☠️ Da ban theo vi tri & roi xuong!", 2)
		end
	end

	if State.PrimalRunning then
		PrimalTimer += dt

		if PrimalBodyVel and root then
			if PrimalTimer <= CONFIG.PrimalClimbDuration then
				local climbSpeed = CONFIG.PrimalClimbHeight / CONFIG.PrimalClimbDuration
				PrimalBodyVel.Velocity = Vector3.new(0, climbSpeed, 0)
			else
				local yDiff = (PrimalTargetHoverPos and (PrimalTargetHoverPos.Y - root.Position.Y)) or 0
				PrimalBodyVel.Velocity = Vector3.new(0, math.clamp(yDiff * 6, -15, 15), 0)
			end
		end

		local spinStart = CONFIG.PrimalClimbDuration + CONFIG.PrimalGatherDuration
		local aimStart = spinStart + CONFIG.PrimalSpinDuration

		if PrimalTimer >= aimStart then
			local targets = getOtherPlayerRoots()
			local tIdx = 1
			for _, entry in ipairs(Bombs) do
				if entry.mode == "primal_spin" and entry.part and entry.part.Parent and not entry.part.Anchored then
					entry.mode = "primal_aim"
					entry.phase = 0
					if #targets > 0 then
						if not entry.aimTargetPart or not entry.aimTargetPart.Parent then
							entry.aimTargetPart = targets[tIdx]
							tIdx = (tIdx % #targets) + 1
						end
					else
						entry.aimTargetPart = nil
						entry.launchDir = currentAimDir
					end
				end
			end
			clearHoverMover()
			State.PrimalRunning = false
			notify("noxass hub v1", "🤓 Mỗi quả đang aim 1 người lao tới!", 2.5)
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
			local avoidVec = Vector3.zero
			if entry.dodgeTimer and entry.dodgeTimer > 0 then
				entry.dodgeTimer = math.max(0, entry.dodgeTimer - dt)
				avoidVec = avoidVec + (entry.dodgeDir * 0.9)
			end
			for j = 1, total do
				if i ~= j then
					local other = Bombs[j]
					if other and other.part and other.part.Parent and not other.part.Anchored then
						local diff = part.Position - other.part.Position
						local d = diff.Magnitude
						if d < CONFIG.AvoidRadius then
							local push = d > 0.05 and diff.Unit or Vector3.new(math.cos(i - j), 0.15, math.sin(i - j)).Unit
							local weight = (CONFIG.AvoidRadius - d) / CONFIG.AvoidRadius
							avoidVec = avoidVec + (push * (weight * 1.2))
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
			elseif entry.mode == "primal_aim" then
				entry.phase += dt
				local aimPos = nil
				if entry.aimTargetPart and entry.aimTargetPart.Parent then
					aimPos = predictTargetPoint(entry.aimTargetPart, 0.25)
				end
				local dir
				if aimPos then
					local delta = aimPos - part.Position
					dir = delta.Magnitude > 0.1 and delta.Unit or currentAimDir
				else
					dir = (entry.launchDir or currentAimDir).Unit
				end
				pcall(function()
					part.AssemblyLinearVelocity = dir * CONFIG.PrimalStrikeSpeed
					part.AssemblyAngularVelocity = Vector3.zero
				end)
				if entry.phase > 2.2 then
					entry.mode = "orbit"
					entry.phase = 0
					entry.aimTargetPart = nil
				end
			elseif entry.mode == "orbital" and OrbitalCenterPos then
				local spinElapsed = math.max(0, OrbitalTimer - CONFIG.OrbitalClimbDuration)
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local spinAng = baseAng + (spinElapsed * CONFIG.OrbitalSpinSpeed)

				local spreadFactor = 0
				if spinElapsed > 1.3 then
					spreadFactor = math.clamp((spinElapsed - 1.3) / 1.4, 0, 1)
				end

				local fireTriggerTime = CONFIG.OrbitalClimbDuration + 2.72 + (((entry.slotIndex or i) - 1) / math.max(count, 1)) * 0.25
				if OrbitalTimer >= fireTriggerTime and not entry.firedSpecial then
					entry.firedSpecial = true
					pcall(function()
						part.AssemblyLinearVelocity = OrbitalAimDir.Unit * CONFIG.FirePower
						part.AssemblyAngularVelocity = Vector3.zero
					end)
				elseif not entry.firedSpecial then
					local curRadius = 1.6 + (spreadFactor * CONFIG.OrbitalCircleRadius)
					local offset = (OrbitalRightVec * (math.cos(spinAng) * curRadius))
						+ (OrbitalUpVec * (math.sin(spinAng) * curRadius))
					moveBombSmooth(part, OrbitalCenterPos + offset, CONFIG.PullForce, avoidVec)
				end
			elseif entry.mode == "primal_spin" then
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local spinStart = CONFIG.PrimalClimbDuration + CONFIG.PrimalGatherDuration

				if PrimalTimer < CONFIG.PrimalClimbDuration then
					local pRatio = math.clamp(PrimalTimer / CONFIG.PrimalClimbDuration, 0, 1)
					local r = math.max(CONFIG.OrbitRadius * (1 - pRatio * 0.65), 3.0)
					local ang = OrbitAngle + baseAng
					local targetP = rootPos + Vector3.new(math.cos(ang) * r, 4.5, math.sin(ang) * r)
					moveBombSmooth(part, targetP, CONFIG.PullForce, avoidVec)
				elseif PrimalTimer < spinStart then
					local gRatio = math.clamp((PrimalTimer - CONFIG.PrimalClimbDuration) / CONFIG.PrimalGatherDuration, 0, 1)
					local r = 3.0 - (gRatio * 1.2)
					local ang = OrbitAngle + baseAng + (PrimalTimer * 3.0)
					local targetP = rootPos + Vector3.new(math.cos(ang) * r, 3.5, math.sin(ang) * r)
					moveBombSmooth(part, targetP, CONFIG.PullForce, avoidVec)
				else
					local spinElapsed = PrimalTimer - spinStart
					local spreadRatio = math.clamp(spinElapsed / 0.45, 0, 1)
					local curR = 1.8 + (spreadRatio * (CONFIG.PrimalOrbitRadius - 1.8))
					local ang = baseAng + (spinElapsed * CONFIG.PrimalSpinSpeed)
					local targetP = rootPos + Vector3.new(
						math.cos(ang) * curR,
						3.5 + math.sin(spinElapsed * 3 + i) * 1.5,
						math.sin(ang) * curR
					)
					moveBombSmooth(part, targetP, CONFIG.PullForce, avoidVec)
				end
			elseif entry.headOrbit then
				entry.headAngle = (entry.headAngle + CONFIG.HeadOrbitSpeed * dt) % (math.pi * 2)
				local p = headPos + Vector3.new(
					math.cos(entry.headAngle) * CONFIG.HeadOrbitRadius,
					CONFIG.HeadOrbitHeight,
					math.sin(entry.headAngle) * CONFIG.HeadOrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec)
			else
				local slice = (math.pi * 2) / math.max(total, 1)
				local ang = OrbitAngle + slice * i
				local p = rootPos + Vector3.new(
					math.cos(ang) * CONFIG.OrbitRadius,
					CONFIG.OrbitHeightOffset,
					math.sin(ang) * CONFIG.OrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec)
			end
		end
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	Bombs = {}
	State.OrbitalRunning = false
	State.PrimalRunning = false
	clearHoverMover()
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v1", "Sẵn sàng v1! Vòng tròn rộng 1.2x, cao hơn chút & ít lag hơn!", 3.5)
