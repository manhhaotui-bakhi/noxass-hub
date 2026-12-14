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
-- Toc do quay ~1.9 (nam trong khoang 1.8 - 2) va ban kinh/do cao gan lai vua tam cho ngau
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 11.5,              -- Gan lai vua tam, ngau gon
	OrbitHeightOffset = 7.5,         -- Do cao vua mat
	OrbitSpeed = 1.9,                -- Toc do quay ~1.8 - 2
	HeadOrbitRadius = 7.2,           -- Gan lai quanh dau cho chac
	HeadOrbitHeight = 4.6,
	HeadOrbitSpeed = 1.9,            -- Toc do quay ~1.8 - 2
	PullForce = 400,
	FirePower = 1000,
	AutoGrabRadius = 18,             -- Khoang cach tu dong nap khi lai gan
	AutoGrabInterval = 0.35,         -- Quet nhe, khong gay lag
	AvoidRadius = 4.5,
	AvoidPushSpeed = 24,
	OrbitalMinBombs = 2,
	OrbitalClimbHeight = 24,         -- Do cao bay len tu tu
	OrbitalClimbDuration = 0.55,     -- Thoi gian bay len tu tu
	OrbitalTotalDuration = 2.0,      -- Tong thoi gian gom -> quay -> tach dan -> ban trong ~2s
	OrbitalCircleRadius = 7.5,
	OrbitalSpinSpeed = 9.0,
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
}

-- mode: "orbit" | "fire" | "orbital"
local Bombs = {}
local OrbitAngle = 0
local ActiveConnections = {}

local OrbitalStartPos = nil
local OrbitalTargetHoverPos = nil
local OrbitalCenterPos = nil
local OrbitalRightVec = Vector3.new(1, 0, 0)
local OrbitalUpVec = Vector3.new(0, 1, 0)
local OrbitalAimDir = Vector3.new(0, 0, -1)
local OrbitalTimer = 0
local OrbitalBodyVel = nil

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

local function isBombInstance(obj)
	if not obj or not obj:IsA("BasePart") then return false end
	if obj.Anchored then return false end
	local nameLower = string.lower(obj.Name)
	if string.find(nameLower, "bomb") or string.find(nameLower, "tnt") or string.find(nameLower, "explosive") or string.find(nameLower, "grenade") then
		return true
	end
	if obj:GetAttribute("IsBomb") or obj:GetAttribute("Bomb") or obj:FindFirstChild("Bomb") or obj:FindFirstChild("Fuse") then
		return true
	end
	local parent = obj.Parent
	if parent and parent ~= Workspace and not Players:GetPlayerFromCharacter(parent) then
		local pName = string.lower(parent.Name)
		if string.find(pName, "bomb") or string.find(pName, "tnt") or string.find(pName, "explosive") then
			return true
		end
	end
	return false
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

local function addBomb(part, headOrbit)
	if not part or not part.Parent or part.Anchored then return nil end
	local existing = getBombEntry(part)
	if existing then
		if headOrbit then
			existing.headOrbit = true
			existing.mode = "orbit"
		end
		return existing
	end
	local entry = {
		part = part,
		headOrbit = headOrbit and true or false,
		headAngle = (#Bombs + 1) * 1.2,
		mode = "orbit",
		launchDir = nil,
		phase = 0,
		dodgeTimer = 0,
		dodgeDir = Vector3.zero,
		slotIndex = #Bombs + 1,
		slotTotal = 1,
		firedInOrbital = false,
	}
	table.insert(Bombs, entry)
	triggerDodgeFromNewBomb(part, entry)
	return entry
end

-- Tim bom khi dang grab / cam tren tay hoac gan tay khi grab
local function getGrabbedBombs()
	local char, root, rightArm = getCharacterParts()
	local found = {}
	if not char then return found end

	local rightHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or rightArm
	local grabAnchor = (rightHand and rightHand.Position) or (root and root.Position)

	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") then
			for _, desc in ipairs(item:GetDescendants()) do
				if isBombInstance(desc) then
					table.insert(found, desc)
				end
			end
		elseif isBombInstance(item) then
			table.insert(found, item)
		end
	end

	-- Kiem tra vat gan tay khi dang grab trong Fling Things and People
	if grabAnchor then
		for _, obj in ipairs(Workspace:GetChildren()) do
			if isBombInstance(obj) and (obj.Position - grabAnchor).Magnitude <= 9 then
				table.insert(found, obj)
			end
		end
		local activeFolder = Workspace:FindFirstChild("Active") or Workspace:FindFirstChild("Thrown") or Workspace:FindFirstChild("Parts")
		if activeFolder then
			for _, obj in ipairs(activeFolder:GetChildren()) do
				if isBombInstance(obj) and (obj.Position - grabAnchor).Magnitude <= 9 then
					table.insert(found, obj)
				end
			end
		end
	end

	return found
end

-- Quet bom nhe quanh nguoi (chi quet lop nong de khong bi lag)
local function scanNearbyBombsLight(originPos, radius)
	local found = {}
	local function checkContainer(container)
		if not container then return end
		for _, obj in ipairs(container:GetChildren()) do
			if isBombInstance(obj) then
				if (obj.Position - originPos).Magnitude <= radius then
					table.insert(found, obj)
				end
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, child in ipairs(obj:GetChildren()) do
					if isBombInstance(child) and (child.Position - originPos).Magnitude <= radius then
						table.insert(found, child)
					end
				end
			end
		end
	end

	checkContainer(Workspace)
	checkContainer(Workspace:FindFirstChild("Active"))
	checkContainer(Workspace:FindFirstChild("Parts"))
	checkContainer(Workspace:FindFirstChild("Items"))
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
		pcall(function()
			OrbitalBodyVel:Destroy()
		end)
		OrbitalBodyVel = nil
	end
	local char, root = getCharacterParts()
	if char then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				hum.PlatformStand = false
			end)
		end
	end
	if root then
		pcall(function()
			root.Anchored = false
		end)
	end
end

-- Bay len tu tu bang BodyVelocity (khong bi dung/giat)
local function startGradualHover(startPos, targetPos)
	clearHoverMover()
	local char, root = getCharacterParts()
	if not char or not root then return end

	local bv = Instance.new("BodyVelocity")
	bv.Name = "NoxassOrbitalHover"
	bv.MaxForce = Vector3.new(0, 1e6, 0)
	bv.Velocity = Vector3.new(0, 0, 0)
	bv.Parent = root
	OrbitalBodyVel = bv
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
		notify("noxass hub v1.1", "Chua co bom nao de khai hoa!", 2.5)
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
	notify("noxass hub v1.1", "🔥 Khai hoa " .. tostring(firedCount) .. " qua (luc 1000)!", 2.5)
end

local function toggleNapBom()
	State.NapBomActive = not State.NapBomActive
	if State.NapBomActive then
		for _, b in ipairs(getGrabbedBombs()) do
			addBomb(b, true)
		end
		notify("noxass hub v1.1", "👍 Bat Nap bom: grab bom la bay len dau!", 2.5)
	else
		notify("noxass hub v1.1", "👍 Tat Nap bom.", 2.5)
	end
end

local function toggleTuDongNap()
	State.TuDongNapActive = not State.TuDongNapActive
	if State.TuDongNapActive then
		notify("noxass hub v1.1", "🧲 Bat Tu dong nap (nhe, khong lag)!", 2.5)
	else
		notify("noxass hub v1.1", "🧲 Tat Tu dong nap.", 2.5)
	end
end

-- Phao quy dao ☠️: Bay len tu tu -> gom vao -> quay tron -> tach dan -> ban tat ca trong ~2s
local function actionPhaoQuyDao()
	if State.OrbitalRunning then
		notify("noxass hub v1.1", "☠️ Phao quy dao dang chay!", 2)
		return
	end

	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries < CONFIG.OrbitalMinBombs then
		notify("noxass hub v1.1", "☠️ Can it nhat " .. tostring(CONFIG.OrbitalMinBombs) .. " qua bom!", 2.5)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	local _, aimDir = getCrosshairAimData()
	local flatForward = Vector3.new(aimDir.X, 0, aimDir.Z)
	if flatForward.Magnitude < 0.05 then
		flatForward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flatForward.Magnitude < 0.05 then flatForward = Vector3.new(0, 0, -1) end
	flatForward = flatForward.Unit

	local rightVec = flatForward:Cross(Vector3.new(0, 1, 0)).Unit
	local upVec = rightVec:Cross(flatForward).Unit

	OrbitalStartPos = root.Position
	OrbitalTargetHoverPos = root.Position + Vector3.new(0, CONFIG.OrbitalClimbHeight, 0)
	OrbitalCenterPos = OrbitalTargetHoverPos + (flatForward * 10)
	OrbitalRightVec = rightVec
	OrbitalUpVec = upVec
	OrbitalAimDir = aimDir.Unit
	OrbitalTimer = 0
	State.OrbitalRunning = true

	startGradualHover(OrbitalStartPos, OrbitalTargetHoverPos)

	local total = #validEntries
	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.slotIndex = idx
		entry.slotTotal = total
		entry.phase = 0
		entry.firedInOrbital = false
	end

	notify("noxass hub v1.1", "☠️ Bay len tu tu, quay tron & tach dan ban trong 2s!", 2.5)
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	applyCameraState()
	if State.UnlockCamActive then
		notify("noxass hub v1.1", "📷 Da bat Unlock cam.", 2.5)
	else
		notify("noxass hub v1.1", "📷 Da tat Unlock cam.", 2.5)
	end
end

-- =================== GIAO DIEN (VIEN XAM & XAM NHAT) ===================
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
MainFrame.Size = UDim2.new(0, 248, 0, 286)
MainFrame.Position = UDim2.new(0, 76, 0.065, 0)
MainFrame.BackgroundColor3 = CONFIG.Theme.BgDark
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 14)
addStroke(MainFrame, 1.8, false)

local HeaderFrame = Instance.new("Frame")
HeaderFrame.Size = UDim2.new(1, 0, 0, 44)
HeaderFrame.BackgroundColor3 = CONFIG.Theme.BgCard
HeaderFrame.BorderSizePixel = 0
HeaderFrame.Parent = MainFrame
addCorner(HeaderFrame, 14)
addStroke(HeaderFrame, 1.2, true)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 0, 20)
TitleLabel.Position = UDim2.new(0, 12, 0, 5)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "💣 noxass hub"
TitleLabel.TextColor3 = CONFIG.Theme.TextMain
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = HeaderFrame

local VersionLabel = Instance.new("TextLabel")
VersionLabel.Size = UDim2.new(1, -44, 0, 14)
VersionLabel.Position = UDim2.new(0, 13, 0, 24)
VersionLabel.BackgroundTransparency = 1
VersionLabel.Text = "v1.1"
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

local ListHolder = Instance.new("Frame")
ListHolder.Size = UDim2.new(1, -20, 1, -56)
ListHolder.Position = UDim2.new(0, 10, 0, 50)
ListHolder.BackgroundTransparency = 1
ListHolder.Parent = MainFrame

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6)
Layout.FillDirection = Enum.FillDirection.Vertical
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = ListHolder

local refreshCallbacks = {}

local function makeButton(order, text, isToggle, getActiveFn, onClickFn)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 36)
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
makeButton(4, "Pháo quỹ đạo ☠️", false, nil, actionPhaoQuyDao)
makeButton(5, "Unlock cam 📷", true, function() return State.UnlockCamActive end, toggleUnlockCam)

LogoButton.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

-- =================== VONG LAP CHINH ===================
local autoScanAccum = 0
local grabScanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))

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

	-- Che do Nap bom (ON): bat grab qua bom nao nap len dau ngay
	grabScanAccum += dt
	if State.NapBomActive and grabScanAccum >= 0.08 then
		grabScanAccum = 0
		for _, b in ipairs(getGrabbedBombs()) do
			if not getBombEntry(b) then
				addBomb(b, true)
			end
		end
	end

	-- Che do Tu dong nap (ON): quet nhe dinh ky de khong bi lag
	autoScanAccum += dt
	if State.TuDongNapActive and autoScanAccum >= CONFIG.AutoGrabInterval then
		autoScanAccum = 0
		for _, obj in ipairs(scanNearbyBombsLight(rootPos, CONFIG.AutoGrabRadius)) do
			if not getBombEntry(obj) then
				addBomb(obj, false)
			end
		end
	end

	-- Chuoi Phao quy dao trong ~2s: bay len tu tu -> gom vao -> quay tron -> tach dan -> ban tat ca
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
			notify("noxass hub v1.1", "☠️ Da ban tat ca & roi xuong!", 2)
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
				local dir = entry.launchDir or Vector3.new(0, 0, -1)
				pcall(function()
					part.AssemblyLinearVelocity = dir.Unit * CONFIG.FirePower
					part.AssemblyAngularVelocity = Vector3.zero
				end)
				if entry.phase > 1.6 then
					entry.mode = "orbit"
					entry.phase = 0
				end
			elseif entry.mode == "orbital" and OrbitalCenterPos then
				-- 0.0s - 0.65s: gom vao & quay tron
				-- 0.65s - 1.75s: tach ra dan dan
				-- 1.75s - 2.0s: ban tung qua dan
				local count = math.max(entry.slotTotal or total, 1)
				local baseAng = (((entry.slotIndex or i) - 1) / count) * (math.pi * 2)
				local spinAng = baseAng + (OrbitalTimer * CONFIG.OrbitalSpinSpeed)

				local spreadFactor = 0
				if OrbitalTimer > 0.65 then
					spreadFactor = math.clamp((OrbitalTimer - 0.65) / 1.05, 0, 1)
				end

				local fireTriggerTime = 1.68 + (((entry.slotIndex or i) - 1) / math.max(count, 1)) * 0.28
				if OrbitalTimer >= fireTriggerTime and not entry.firedInOrbital then
					entry.firedInOrbital = true
					pcall(function()
						part.AssemblyLinearVelocity = OrbitalAimDir.Unit * CONFIG.FirePower
						part.AssemblyAngularVelocity = Vector3.zero
					end)
				elseif not entry.firedInOrbital then
					local curRadius = 1.6 + (spreadFactor * CONFIG.OrbitalCircleRadius)
					local offset = (OrbitalRightVec * (math.cos(spinAng) * curRadius))
						+ (OrbitalUpVec * (math.sin(spinAng) * curRadius))
					moveBombSmooth(part, OrbitalCenterPos + offset, CONFIG.PullForce, avoidVec)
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
	clearHoverMover()
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v1.1", "Da cap nhat tu dong nap nhe, grab nap bom, quay ~1.9 & Phao quy dao 2s!", 3.5)
