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

-- =================== CAU HINH ===================
-- Muc truoc: OrbitRadius = 19.0, OrbitHeightOffset = 9.36, OrbitSpeed = 0.6
-- Muc truoc: HeadOrbitRadius = 9.2, HeadOrbitHeight = 4.94, HeadOrbitSpeed = 0.85
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 19.0 * 3,          -- Rong them 3 lan nua (57.0)
	OrbitHeightOffset = 9.36 * 2,    -- Cao them 2 lan nua (18.72)
	OrbitSpeed = 0.6 / 20,           -- Cham them 20 lan nua (0.03)
	HeadOrbitRadius = 9.2 * 3,       -- Rong them 3 lan nua (27.6)
	HeadOrbitHeight = 4.94 * 2,      -- Cao them 2 lan nua (9.88)
	HeadOrbitSpeed = 0.85 / 20,      -- Cham them 20 lan nua (0.0425)
	AvoidRadius = 7.5,               -- Ban kinh ne qua bom moi & ne nhau
	AvoidPushSpeed = 28,             -- Luc day ne de khong va cham no som
	SniperSpeed = 340,
	FireSpeed = 165,
	OrbitalMinBombs = 3,
	OrbitalRingRadius = 22.0,
	OrbitalDropHeight = 20.0,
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
	AimLockActive = false,
	UnlockCamActive = false,
}

-- Moi phan tu: { part = BasePart, headOrbit = bool, headAngle = number, mode = "orbit"|"sniper"|"launch"|"orbital", targetPos = Vector3|nil, phase = number, dodgeTimer = number, dodgeDir = Vector3 }
local Bombs = {}
local OrbitAngle = 0
local ActiveConnections = {}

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

-- Khi them qua bom moi, cac qua cu se ne qua moi ra de tranh va nhau va no
local function triggerDodgeFromNewBomb(newPart, newEntry)
	if not newPart or not newPart.Parent then return end
	local newPos = newPart.Position
	for idx, entry in ipairs(Bombs) do
		if entry ~= newEntry and entry.part and entry.part.Parent and not entry.part.Anchored then
			-- Day lech goc quay de cac qua tu gian cach nhau
			entry.headAngle = (entry.headAngle + 0.55) % (math.pi * 2)

			local delta = entry.part.Position - newPos
			local dist = delta.Magnitude
			if dist < CONFIG.AvoidRadius * 1.6 then
				local pushDir = dist > 0.05 and delta.Unit or Vector3.new(math.cos(idx), 0.35, math.sin(idx)).Unit
				entry.dodgeTimer = 0.65
				entry.dodgeDir = Vector3.new(pushDir.X, math.max(pushDir.Y, 0.25), pushDir.Z).Unit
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
		headAngle = (#Bombs + 1) * 1.45,
		mode = "orbit",
		targetPos = nil,
		phase = 0,
		dodgeTimer = 0,
		dodgeDir = Vector3.zero,
	}
	table.insert(Bombs, entry)
	triggerDodgeFromNewBomb(part, entry)
	return entry
end

local function findGrabbedOrNearbyBomb()
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return nil end
	local anchor = (head and head.Position) or root.Position

	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") then
			for _, desc in ipairs(item:GetDescendants()) do
				if isBombInstance(desc) then
					return desc
				end
			end
		elseif isBombInstance(item) then
			return item
		end
	end

	local bestPart = nil
	local bestDist = 28
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if isBombInstance(obj) then
			local d = (obj.Position - anchor).Magnitude
			if d <= bestDist then
				bestDist = d
				bestPart = obj
			end
		end
	end
	return bestPart
end

local function getCrosshairTargetPoint()
	local cam = Workspace.CurrentCamera
	local char, root = getCharacterParts()
	if cam then
		local vpSize = cam.ViewportSize
		local centerScreen = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
		local ray = cam:ViewportPointToRay(centerScreen.X, centerScreen.Y)
		local params = RaycastParams.new()
		if char then
			params.FilterDescendantsInstances = { char }
			params.FilterType = Enum.RaycastFilterType.Exclude
		end
		local result = Workspace:Raycast(ray.Origin, ray.Direction * 320, params)
		if result then
			return result.Position
		end
		return ray.Origin + ray.Direction * 75
	end
	if root then
		return root.Position + root.CFrame.LookVector * 45
	end
	return Vector3.zero
end

-- Giu bom nam ngay, muot, it giat va cong them luc ne tranh va cham
local function moveBombSmooth(part, targetPos, maxSpeed, dodgeVec)
	if not part or not part.Parent or part.Anchored then return end
	local toTarget = targetPos - part.Position
	local dist = toTarget.Magnitude

	local desiredVel = Vector3.zero
	if dist > 0.08 then
		-- Giam dao dong khi gan diem dich de bom nam im/luot muot, khong giat giat
		local dampSpeed = math.clamp(dist * 5.5, 4, maxSpeed)
		if dist < 0.65 then
			dampSpeed = dist * 4.5
		end
		desiredVel = toTarget.Unit * dampSpeed
	end

	if dodgeVec and dodgeVec.Magnitude > 0.01 then
		desiredVel = desiredVel + (dodgeVec.Unit * CONFIG.AvoidPushSpeed)
	end

	pcall(function()
		local curVel = part.AssemblyLinearVelocity
		-- Noi suy van toc muot de khong bi giat tung khuc
		part.AssemblyLinearVelocity = curVel:Lerp(desiredVel, 0.35)
		part.AssemblyAngularVelocity = part.AssemblyAngularVelocity:Lerp(Vector3.zero, 0.35)
	end)
end

local function applyCameraState()
	pcall(function()
		if State.AimLockActive then
			LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
			LocalPlayer.CameraMinZoomDistance = 0.5
			LocalPlayer.CameraMaxZoomDistance = 0.5
		elseif State.UnlockCamActive then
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
local function actionNapBom()
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then
		notify("noxass hub v1.1", "Khong tim thay nhan vat.", 2.5)
		return
	end
	local targetBomb = findGrabbedOrNearbyBomb()
	if not targetBomb then
		notify("noxass hub v1.1", "Hay grab mot qua bom truoc khi nap!", 2.5)
		return
	end
	local entry = addBomb(targetBomb, true)
	if entry then
		entry.headOrbit = true
		entry.mode = "orbit"
		entry.targetPos = nil
		notify("noxass hub v1.1", "👍 Da nap bom! Cac qua cu tu ne tranh.", 2.5)
	end
end

local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub v1.1", "Chua co bom nao de khai hoa!", 2.5)
		return
	end
	local dest = getCrosshairTargetPoint()
	local firedCount = 0
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			entry.headOrbit = false
			entry.mode = "launch"
			entry.targetPos = dest
			firedCount += 1
		end
	end
	notify("noxass hub v1.1", "🔥 Khai hoa " .. tostring(firedCount) .. " qua bom!", 2.5)
end

local function fireSingleAimBomb()
	local chosenIndex = nil
	for i, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			chosenIndex = i
			break
		end
	end

	if not chosenIndex then
		local fallback = findGrabbedOrNearbyBomb()
		if fallback then
			local added = addBomb(fallback, false)
			if added then
				chosenIndex = #Bombs
			end
		end
	end

	if not chosenIndex then
		notify("noxass hub v1.1", "🌀 Khong co qua bom nao de ban!", 2.5)
		return false
	end

	local entry = table.remove(Bombs, chosenIndex)
	local dest = getCrosshairTargetPoint()
	entry.headOrbit = false
	entry.mode = "sniper"
	entry.targetPos = dest
	entry.phase = 0

	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		entry.phase += dt
		if not entry.part or not entry.part.Parent or entry.part.Anchored or entry.phase > 2.2 then
			if conn then conn:Disconnect() end
			return
		end
		local dir = dest - entry.part.Position
		if dir.Magnitude > 0.25 then
			pcall(function()
				entry.part.AssemblyLinearVelocity = dir.Unit * CONFIG.SniperSpeed
			end)
		else
			if conn then conn:Disconnect() end
		end
	end)
	trackConnection(conn)

	notify("noxass hub v1.1", "🌀 Da ban 1 qua duy nhat toc do sieu nhanh!", 2.5)
	return true
end

local function toggleNgamBan()
	if not State.AimLockActive then
		State.AimLockActive = true
		applyCameraState()
		notify("noxass hub v1.1", "🌀 Goc nhin thu 1! Di tam vao muc tieu roi bam Ngam ban lan nua hoac cham man hinh.", 3.5)
	else
		fireSingleAimBomb()
		State.AimLockActive = false
		applyCameraState()
	end
end

local function toggleUnlockCam()
	State.UnlockCamActive = not State.UnlockCamActive
	if State.UnlockCamActive then
		State.AimLockActive = false
	end
	applyCameraState()
	if State.UnlockCamActive then
		notify("noxass hub v1.1", "📷 Da bat Unlock cam (goc nhin thu 3 muot).", 2.5)
	else
		notify("noxass hub v1.1", "📷 Da tat Unlock cam.", 2.5)
	end
end

local function actionPhaoQuyDao()
	local validEntries = {}
	for _, entry in ipairs(Bombs) do
		if entry.part and entry.part.Parent and not entry.part.Anchored then
			table.insert(validEntries, entry)
		end
	end

	if #validEntries < CONFIG.OrbitalMinBombs then
		notify("noxass hub v1.1", "☠️ Can it nhat " .. tostring(CONFIG.OrbitalMinBombs) .. " qua bom (hien co " .. tostring(#validEntries) .. ").", 3)
		return
	end

	local centerTarget = getCrosshairTargetPoint()
	local total = #validEntries
	local ringCount = total - 1

	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.phase = 0
		if idx <= ringCount then
			local angle = ((idx - 1) / math.max(ringCount, 1)) * (math.pi * 2)
			local ringPos = centerTarget + Vector3.new(
				math.cos(angle) * CONFIG.OrbitalRingRadius,
				4.0,
				math.sin(angle) * CONFIG.OrbitalRingRadius
			)
			entry.targetPos = ringPos
		else
			entry.targetPos = centerTarget + Vector3.new(0, CONFIG.OrbitalDropHeight, 0)
		end
	end

	notify("noxass hub v1.1", "☠️ Phao quy dao kich hoat! " .. tostring(ringCount) .. " qua toa vong tron + 1 qua roi giua.", 3.5)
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
LogoButton.Position = UDim2.new(0, 20, 0.34, 0)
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
MainFrame.Position = UDim2.new(0, 76, 0.14, 0)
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
Layout.Padding = UDim.new(0, 7)
Layout.FillDirection = Enum.FillDirection.Vertical
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = ListHolder

local refreshCallbacks = {}

local function makeButton(order, text, isToggle, getActiveFn, onClickFn)
	local btn = Instance.new("TextButton")
	btn.LayoutOrder = order
	btn.Size = UDim2.new(1, 0, 0, 38)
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
makeButton(2, "Nạp bom 👍", false, nil, actionNapBom)
makeButton(3, "Ngắm bắn 🌀", true, function() return State.AimLockActive end, toggleNgamBan)
makeButton(4, "Pháo quỹ đạo ☠️", false, nil, actionPhaoQuyDao)
makeButton(5, "Unlock cam 📷", true, function() return State.UnlockCamActive end, toggleUnlockCam)

local function toggleMenu()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end

LogoButton.MouseButton1Click:Connect(toggleMenu)
LogoButton.Activated:Connect(function()
	if not MainFrame.Visible and State.MenuOpen then
		MainFrame.Visible = true
	end
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not State.AimLockActive then return end
	if gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		fireSingleAimBomb()
		State.AimLockActive = false
		applyCameraState()
		for _, fn in ipairs(refreshCallbacks) do
			fn()
		end
	end
end))

-- =================== VONG LAP CHINH ===================
trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))

	if State.UnlockCamActive and not State.AimLockActive then
		pcall(function()
			if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
				LocalPlayer.CameraMode = Enum.CameraMode.Classic
			end
			if LocalPlayer.CameraMinZoomDistance < 4 then
				LocalPlayer.CameraMinZoomDistance = 4
			end
		end)
	end

	OrbitAngle = (OrbitAngle + CONFIG.OrbitSpeed * dt) % (math.pi * 2)

	local total = #Bombs
	for i = total, 1, -1 do
		local entry = Bombs[i]
		local part = entry.part
		if not part or not part.Parent or part.Anchored then
			table.remove(Bombs, i)
		else
			-- Tinh luc ne tranh cac qua bom khac (dac biet khi co qua moi them vao)
			local avoidVec = Vector3.zero
			if entry.dodgeTimer and entry.dodgeTimer > 0 then
				entry.dodgeTimer = math.max(0, entry.dodgeTimer - dt)
				avoidVec = avoidVec + (entry.dodgeDir * 1.1)
			end
			for j = 1, total do
				if i ~= j then
					local other = Bombs[j]
					if other and other.part and other.part.Parent and not other.part.Anchored then
						local diff = part.Position - other.part.Position
						local d = diff.Magnitude
						if d < CONFIG.AvoidRadius then
							local push = d > 0.05 and diff.Unit or Vector3.new(math.cos(i - j), 0.2, math.sin(i - j)).Unit
							local weight = (CONFIG.AvoidRadius - d) / CONFIG.AvoidRadius
							avoidVec = avoidVec + (push * (weight * 1.4))
						end
					end
				end
			end

			if entry.mode == "launch" and entry.targetPos then
				moveBombSmooth(part, entry.targetPos, CONFIG.FireSpeed, Vector3.zero)
				if (part.Position - entry.targetPos).Magnitude < 2.5 then
					entry.mode = "orbit"
					entry.targetPos = nil
				end
			elseif entry.mode == "orbital" and entry.targetPos then
				entry.phase += dt
				if entry.phase < 0.85 then
					moveBombSmooth(part, entry.targetPos, CONFIG.FireSpeed * 0.85, avoidVec)
				else
					local dropPos = Vector3.new(entry.targetPos.X, entry.targetPos.Y - 20, entry.targetPos.Z)
					moveBombSmooth(part, dropPos, CONFIG.FireSpeed * 0.7, Vector3.zero)
					if entry.phase > 2.4 then
						entry.mode = "orbit"
						entry.targetPos = nil
						entry.phase = 0
					end
				end
			elseif entry.headOrbit then
				entry.headAngle = (entry.headAngle + CONFIG.HeadOrbitSpeed * dt) % (math.pi * 2)
				local p = headPos + Vector3.new(
					math.cos(entry.headAngle) * CONFIG.HeadOrbitRadius,
					CONFIG.HeadOrbitHeight,
					math.sin(entry.headAngle) * CONFIG.HeadOrbitRadius
				)
				moveBombSmooth(part, p, 45, avoidVec)
			else
				local slice = (math.pi * 2) / math.max(total, 1)
				local ang = OrbitAngle + slice * i
				local p = rootPos + Vector3.new(
					math.cos(ang) * CONFIG.OrbitRadius,
					CONFIG.OrbitHeightOffset,
					math.sin(ang) * CONFIG.OrbitRadius
				)
				moveBombSmooth(part, p, 45, avoidVec)
			end
		end
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	Bombs = {}
	State.AimLockActive = false
	for _, fn in ipairs(refreshCallbacks) do
		fn()
	end
	if State.UnlockCamActive then
		task.delay(0.25, applyCameraState)
	end
end))

notify("noxass hub v1.1", "Da cap nhat rong x3, cao x2, cham x20, ne bom & nam ngay!", 3.5)
