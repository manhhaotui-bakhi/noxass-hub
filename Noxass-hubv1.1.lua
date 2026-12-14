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
	OrbitRadius = 16.5,              -- Rong hon ti xiu & tach deu
	OrbitHeightOffset = 10.2,        -- Cao & tach xa mat dat/nhan vat
	OrbitSpeed = 1.85,
	HeadOrbitRadius = 10.5,
	HeadOrbitHeight = 6.6,
	HeadOrbitSpeed = 1.85,
	PullForce = 320,
	FirePower = 1000,
	SummonCount = 10,
	SummonRadius = 160,
	CatchRadius = 18,
	GrabScanInterval = 0.12,
	EspRefreshInterval = 0.65,
	AvoidRadius = 7.2,
	AvoidPushSpeed = 18,
	-- Cham vat the: dung im tam thoi, het cham thi xoay tiep
	ObstacleStopHoldTime = 0.28,
	-- Bom huy diet (thay cho Aim bot): bay qua quay quanh -> gom dan -> bam theo nguoi chay -> cham vao no
	DestroyerMaxSearchDist = 140,
	DestroyerOrbitRadius = 11.5,
	DestroyerOrbitSpeed = 5.2,
	DestroyerConvergeTime = 2.6,
	DestroyerChaseSpeed = 165,
	-- Phao quy dao
	OrbitalMinBombs = 2,
	OrbitalClimbHeight = 24,
	OrbitalClimbDuration = 0.7,
	OrbitalAimSpinDuration = 3.0,
	OrbitalTotalDuration = 3.7,
	OrbitalCircleRadius = 8.5,
	OrbitalSpinSpeed = 8.5,
	-- Bom nguyen thuy: bay len tu tu -> chon 1 nguoi khong o trong nha -> ban len troi -> lao vao nguoi bi chon
	PrimalMinBombs = 1,
	PrimalClimbHeight = 26.0,
	PrimalClimbDuration = 1.35,
	PrimalSkyDuration = 0.75,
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
local PrimalTargetRoot = nil
local PrimalSkyApexPos = nil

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
	if part.Size.Magnitude > 18 then return true end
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
		or string.find(s, "warhead")
		or string.find(s, "nuke")
end

local function resolveProjectilePart(obj, allowHeldInChar)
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
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") and not isIgnoredWorldPart(desc) then
				return desc
			end
		end
	end

	return nil
end

-- =================== ESP BOM VIEN HONG ===================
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

	local function checkContainer(container, deep)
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
					elseif deep and (child:IsA("Model") or child:IsA("Folder")) then
						for _, sub in ipairs(child:GetChildren()) do
							local sp = resolveProjectilePart(sub, false)
							if sp then
								pushPart(sp)
							end
						end
					end
				end
			end
		end
	end

	checkContainer(Workspace:FindFirstChild("Bombs"), true)
	checkContainer(Workspace:FindFirstChild("Rockets"), true)
	checkContainer(Workspace:FindFirstChild("Missiles"), true)
	checkContainer(Workspace:FindFirstChild("Active"), true)
	checkContainer(Workspace:FindFirstChild("Items"), true)
	checkContainer(Workspace, true)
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
		notify("noxass hub v1", "🩷 Bật ESP bom: toàn bộ bom có viền hồng!", 2.5)
	else
		clearEspVisuals()
		notify("noxass hub v1", "🩷 Tắt ESP bom.", 2.5)
	end
end

-- =================== QUAN LY BOM & VA CHAM VAT THE ===================
local function isTargetInsideHouse(targetPart)
	if not targetPart or not targetPart.Parent then return true end
	local pos = targetPart.Position

	-- Kiem tra mai/tran nha phia tren nguoi choi
	local params = RaycastParams.new()
	local filterList = {}
	if LocalPlayer.Character then table.insert(filterList, LocalPlayer.Character) end
	if targetPart.Parent then table.insert(filterList, targetPart.Parent) end
	params.FilterDescendantsInstances = filterList
	params.FilterType = Enum.RaycastFilterType.Exclude

	local upHit = Workspace:Raycast(pos + Vector3.new(0, 0.5, 0), Vector3.new(0, 28, 0), params)
	if upHit and upHit.Instance then
		local hitObj = upHit.Instance
		local hitName = string.lower(hitObj.Name)
		local parentName = hitObj.Parent and string.lower(hitObj.Parent.Name) or ""
		if string.find(hitName, "roof") or string.find(hitName, "ceiling") or string.find(hitName, "house") or string.find(hitName, "wall")
			or string.find(parentName, "house") or string.find(parentName, "building") or string.find(parentName, "home") then
			return true
		end
		-- Neu co vat the lon o tren dau (mai/san nha)
		if hitObj.Size.Magnitude >= 8 then
			return true
		end
	end

	-- Kiem tra ten model/folder cha co chua tu khoa nha/cua/building
	local cur = targetPart.Parent
	while cur and cur ~= Workspace do
		local n = string.lower(cur.Name)
		if string.find(n, "house") or string.find(n, "building") or string.find(n, "home") or string.find(n, "interior") then
			return true
		end
		cur = cur.Parent
	end

	return false
end

local function getOtherPlayerRoots(onlyOutsideHouse, maxDistFromMe)
	local char, root = getCharacterParts()
	local myPos = root and root.Position or nil
	local targets = {}

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local pRoot = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
			if pRoot and pRoot:IsA("BasePart") and (not hum or hum.Health > 0) then
				local distOk = true
				if myPos and maxDistFromMe then
					distOk = ((pRoot.Position - myPos).Magnitude <= maxDistFromMe)
				end
				local houseOk = true
				if onlyOutsideHouse then
					houseOk = not isTargetInsideHouse(pRoot)
				end
				if distOk and houseOk then
					table.insert(targets, pRoot)
				end
			end
		end
	end

	return targets
end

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
		if hit.Anchored or hit.Size.Magnitude >= 5 then
			local char = LocalPlayer.Character
			if char and hit:IsDescendantOf(char) then return end
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr.Character and hit:IsDescendantOf(plr.Character) then
					return
				end
			end
			-- Va vao vat the/tuong/dat: dung im tam thoi, het cham moi xoay tiep
			if entry.mode == "orbit" or entry.mode == "orbital" then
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
		touchHooked = false,
		slotIndex = #Bombs + 1,
		slotTotal = 1,
		firedSpecial = false,
	}
	hookPartObstacleStop(entry, part)
	table.insert(Bombs, entry)
	return entry
end

local function getGrabbedBombs()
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
			for _, desc in ipairs(item:GetDescendants()) do
				local p = resolveProjectilePart(desc, true)
				if p then
					push(p)
				end
			end
		end
	end

	local anchor = (root and root.Position) or (head and head.Position)
	if anchor then
		local function scanNearContainer(container, deep)
			if not container then return end
			for _, obj in ipairs(container:GetChildren()) do
				local p = resolveProjectilePart(obj, false)
				if p and (p.Position - anchor).Magnitude <= CONFIG.CatchRadius then
					push(p)
				elseif obj:IsA("Model") or obj:IsA("Folder") then
					for _, child in ipairs(obj:GetChildren()) do
						local cp = resolveProjectilePart(child, false)
						if cp and (cp.Position - anchor).Magnitude <= CONFIG.CatchRadius then
							push(cp)
						elseif deep and (child:IsA("Model") or child:IsA("Folder")) then
							for _, sub in ipairs(child:GetChildren()) do
								local sp = resolveProjectilePart(sub, false)
								if sp and (sp.Position - anchor).Magnitude <= CONFIG.CatchRadius then
									push(sp)
								end
							end
						end
					end
				end
			end
		end

		scanNearContainer(Workspace:FindFirstChild("Bombs"), true)
		scanNearContainer(Workspace:FindFirstChild("Rockets"), true)
		scanNearContainer(Workspace:FindFirstChild("Missiles"), true)
		scanNearContainer(Workspace:FindFirstChild("Active"), true)
		scanNearContainer(Workspace, true)
	end

	return found
end

local function scanSummonCandidates(limit)
	local found = {}
	local seen = {}
	local char, root, head = getCharacterParts()
	local anchor = (root and root.Position) or (head and head.Position) or Vector3.zero
	local maxCheck = math.max((limit or 10) * 6, 60)

	local function push(p)
		if p and not seen[p] then
			seen[p] = true
			table.insert(found, p)
		end
	end

	local function collectFromContainer(container, deep)
		if not container or #found >= maxCheck then return end
		for _, obj in ipairs(container:GetChildren()) do
			if #found >= maxCheck then break end
			local p = resolveProjectilePart(obj, false)
			if p and (p.Position - anchor).Magnitude <= CONFIG.SummonRadius then
				push(p)
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					if #found >= maxCheck then break end
					local cp = resolveProjectilePart(child, false)
					if cp and (cp.Position - anchor).Magnitude <= CONFIG.SummonRadius then
						push(cp)
					elseif deep and (child:IsA("Model") or child:IsA("Folder")) then
						for _, sub in ipairs(child:GetChildren()) do
							if #found >= maxCheck then break end
							local sp = resolveProjectilePart(sub, false)
							if sp and (sp.Position - anchor).Magnitude <= CONFIG.SummonRadius then
								push(sp)
							end
						end
					end
				end
			end
		end
	end

	collectFromContainer(Workspace:FindFirstChild("Bombs"), true)
	collectFromContainer(Workspace:FindFirstChild("Rockets"), true)
	collectFromContainer(Workspace:FindFirstChild("Missiles"), true)
	collectFromContainer(Workspace:FindFirstChild("Active"), true)
	collectFromContainer(Workspace:FindFirstChild("Items"), true)
	collectFromContainer(Workspace, true)
	return found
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

-- Kiem tra vat can phia truoc: neu sap cham vat the thi dung im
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
	if hit and hit.Instance and not hit.Instance.CanCollide == false then
		if hit.Distance < 1.35 and hit.Instance.Size.Magnitude >= 4 then
			return true
		end
	end
	return false
end

local function moveBombSmooth(part, targetPos, maxSpeed, dodgeVec, gentleCapture, entry)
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
		local capSpeed = gentleCapture and math.min(maxSpeed, 65) or math.min(maxSpeed, 150)
		local dampSpeed = math.clamp(dist * (gentleCapture and 4.5 or 7.5), 8, capSpeed)
		desiredVel = toTarget.Unit * dampSpeed
	end

	if dodgeVec and dodgeVec.Magnitude > 0.01 then
		desiredVel = desiredVel + (dodgeVec.Unit * (gentleCapture and 6 or CONFIG.AvoidPushSpeed))
	end

	pcall(function()
		local curVel = part.AssemblyLinearVelocity
		local alpha = gentleCapture and 0.25 or 0.42
		part.AssemblyLinearVelocity = curVel:Lerp(desiredVel, alpha)
		part.AssemblyAngularVelocity = part.AssemblyAngularVelocity:Lerp(Vector3.zero, alpha)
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
		notify("noxass hub v1", "Chưa có quả nào để khai hỏa!", 2.5)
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
	notify("noxass hub v1", "🔥 Khai hỏa " .. tostring(firedCount) .. " quả!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombs()) do
			addBomb(b, true)
		end
		notify("noxass hub v1", "👍 Bật Nạp bom: grab & nạp bom/rocket mượt!", 2.5)
	else
		notify("noxass hub v1", "👍 Tắt Nạp bom.", 2.5)
	end
end

local function actionTrieuHoi10Bom()
	local candidates = scanSummonCandidates(CONFIG.SummonCount)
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

	local countNow = math.min(#Bombs, CONFIG.SummonCount)
	notify("noxass hub v1", "💣 Triệu hồi & nạp " .. tostring(addedCount) .. " quả bom/rocket (đang có " .. tostring(countNow) .. "/10)!", 3)
end

-- Bom huy diet (thay cho Aim bot): chon 1 nguoi gan (khong phai minh) -> bay qua quay quanh -> gom dan -> chay theo nguoi bi chon -> cham vao no
local function actionBomHuyDiet()
	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries == 0 then
		local near = scanSummonCandidates(1)
		if near[1] then
			local added = addBomb(near[1], false, true)
			if added then
				table.insert(validEntries, added)
			end
		end
	end

	if #validEntries == 0 then
		notify("noxass hub v1", "🎯 Không có quả bom nào để làm Bom hủy diệt!", 2.5)
		return
	end

	local targets = getOtherPlayerRoots(false, CONFIG.DestroyerMaxSearchDist)
	if #targets == 0 then
		targets = getOtherPlayerRoots(false, nil)
	end
	if #targets == 0 then
		notify("noxass hub v1", "🎯 Không có người chơi khác ở gần để làm mục tiêu!", 2.5)
		return
	end

	local _, myRoot = getCharacterParts()
	local myPos = myRoot and myRoot.Position or Vector3.zero
	local chosenTarget = targets[1]
	local bestDist = math.huge
	for _, tRoot in ipairs(targets) do
		local d = (tRoot.Position - myPos).Magnitude
		if d < bestDist then
			bestDist = d
			chosenTarget = tRoot
		end
	end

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

	notify("noxass hub v1", "🎯 Bom hủy diệt khóa " .. tostring(chosenTarget.Parent.Name) .. ": quay quanh, gom dần & lao tới nổ!", 3)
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
		notify("noxass hub v1", "☠️ Cần ít nhất " .. tostring(CONFIG.OrbitalMinBombs) .. " quả!", 2.5)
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
		entry.stopHoldTimer = 0
	end

	notify("noxass hub v1", "☠️ Bay lên & xoay 3s — di tâm chọn vị trí!", 3)
end

-- Bom nguyen thuy: bay len tu tu -> chon 1 nguoi khong o trong nha -> ban toan bo bom len troi -> lao vao nguoi bi chon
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
		notify("noxass hub v1", "🤓 Cần ít nhất 1 quả bom để dùng Bom nguyên thủy!", 2.5)
		return
	end

	local outsideTargets = getOtherPlayerRoots(true, nil)
	if #outsideTargets == 0 then
		outsideTargets = getOtherPlayerRoots(false, nil)
	end
	if #outsideTargets == 0 then
		notify("noxass hub v1", "🤓 Không tìm thấy người chơi khác!", 2.5)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	PrimalTargetRoot = outsideTargets[math.random(1, #outsideTargets)]
	PrimalSkyApexPos = root.Position + Vector3.new(0, CONFIG.PrimalClimbHeight + 28, 0)

	clearHoverMover()
	PrimalTargetHoverPos = root.Position + Vector3.new(0, CONFIG.PrimalClimbHeight, 0)
	PrimalTimer = 0
	State.PrimalRunning = true
	PrimalBodyVel = createVerticalHoverVel("NoxassPrimalHover")

	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "primal_rise"
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedSpecial = false
		entry.stopHoldTimer = 0
		entry.aimTargetPart = PrimalTargetRoot
	end

	notify("noxass hub v1", "🤓 Bom nguyên thủy: bay lên từ từ, khóa " .. tostring(PrimalTargetRoot.Parent.Name) .. " & bắn lên trời lao tới!", 3)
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

-- =================== GIAO DIEN (KEO THA DUOC TREN MOBILE & PC) ===================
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
		if input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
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
LogoButton.Text = "💣"
LogoButton.TextSize = 22
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.AutoButtonColor = true
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)
makeDraggable(LogoButton, LogoButton)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 240, 0, 210)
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
makeButton(3, "ESP bom 🩷", true, function() return State.EspBombActive end, toggleEspBomb)
makeButton(4, "Triệu hồi 10 quả bom 💣", false, nil, actionTrieuHoi10Bom)
makeButton(5, "Bom hủy diệt 🎯", false, nil, actionBomHuyDiet)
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
local grabScanAccum = 0
local espScanAccum = 0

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
		for _, b in ipairs(getGrabbedBombs()) do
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
			notify("noxass hub v1", "☠️ Đã bắn theo vị trí & rơi xuống!", 2)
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

		local skyStart = CONFIG.PrimalClimbDuration
		local strikeStart = skyStart + CONFIG.PrimalSkyDuration

		if PrimalTimer >= strikeStart then
			for _, entry in ipairs(Bombs) do
				if (entry.mode == "primal_rise" or entry.mode == "primal_sky") and entry.part and entry.part.Parent and not entry.part.Anchored then
					entry.mode = "primal_strike"
					entry.phase = 0
					if not entry.aimTargetPart or not entry.aimTargetPart.Parent then
						entry.aimTargetPart = PrimalTargetRoot
					end
				end
			end
			clearHoverMover()
			State.PrimalRunning = false
			notify("noxass hub v1", "🤓 Toàn bộ bom đã bay lên trời & lao vào mục tiêu!", 2.5)
		elseif PrimalTimer >= skyStart then
			for _, entry in ipairs(Bombs) do
				if entry.mode == "primal_rise" then
					entry.mode = "primal_sky"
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
					-- Khi da gom cham vao nguoi bi chon thi lao manh cham no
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
			elseif entry.mode == "primal_rise" then
				entry.phase += dt
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local pRatio = math.clamp(entry.phase / CONFIG.PrimalClimbDuration, 0, 1)
				local r = math.max(CONFIG.OrbitRadius * (1 - pRatio * 0.5), 5.0)
				local h = CONFIG.OrbitHeightOffset + (pRatio * 18)
				local ang = OrbitAngle + baseAng
				local targetP = rootPos + Vector3.new(math.cos(ang) * r, h, math.sin(ang) * r)
				moveBombSmooth(part, targetP, CONFIG.PullForce, avoidVec, false, entry)
			elseif entry.mode == "primal_sky" then
				entry.phase += dt
				local skyCenter = (PrimalSkyApexPos or (rootPos + Vector3.new(0, 48, 0)))
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local skyTarget = skyCenter + Vector3.new(math.cos(baseAng) * 6, 4, math.sin(baseAng) * 6)
				local delta = skyTarget - part.Position
				pcall(function()
					part.AssemblyLinearVelocity = delta.Magnitude > 0.2 and (delta.Unit * 140) or Vector3.new(0, 35, 0)
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			elseif entry.mode == "primal_strike" then
				entry.phase += dt
				local aimPos = nil
				if entry.aimTargetPart and entry.aimTargetPart.Parent then
					aimPos = entry.aimTargetPart.Position
				end
				local dir
				if aimPos then
					local delta = aimPos - part.Position
					dir = delta.Magnitude > 0.1 and delta.Unit or currentAimDir
				else
					dir = currentAimDir
				end
				pcall(function()
					part.AssemblyLinearVelocity = dir * CONFIG.PrimalStrikeSpeed
					part.AssemblyAngularVelocity = Vector3.zero
				end)
				if entry.phase > 2.6 then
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
					local curRadius = 1.8 + (spreadFactor * CONFIG.OrbitalCircleRadius)
					local offset = (OrbitalRightVec * (math.cos(spinAng) * curRadius))
						+ (OrbitalUpVec * (math.sin(spinAng) * curRadius))
					moveBombSmooth(part, OrbitalCenterPos + offset, CONFIG.PullForce, avoidVec, false, entry)
				end
			elseif entry.headOrbit then
				entry.headAngle = (entry.headAngle + CONFIG.HeadOrbitSpeed * dt) % (math.pi * 2)
				local p = headPos + Vector3.new(
					math.cos(entry.headAngle) * CONFIG.HeadOrbitRadius,
					CONFIG.HeadOrbitHeight,
					math.sin(entry.headAngle) * CONFIG.HeadOrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec, gentleCapture, entry)
			else
				local slice = (math.pi * 2) / math.max(total, 1)
				local ang = OrbitAngle + slice * i
				local p = rootPos + Vector3.new(
					math.cos(ang) * CONFIG.OrbitRadius,
					CONFIG.OrbitHeightOffset,
					math.sin(ang) * CONFIG.OrbitRadius
				)
				moveBombSmooth(part, p, CONFIG.PullForce, avoidVec, gentleCapture, entry)
			end
		end
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	Bombs = {}
	State.OrbitalRunning = false
	State.PrimalRunning = false
	PrimalTargetRoot = nil
	clearHoverMover()
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v1", "Sẵn sàng v1! Vòng rộng & tách đều, chạm vật dừng xoay tiếp, Bom hủy diệt & Bom nguyên thủy!", 3.5)
