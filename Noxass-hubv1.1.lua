local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

if CoreGui:FindFirstChild("NoxassHubGui") then
	CoreGui.NoxassHubGui:Destroy()
end

-- =================== CAU HINH ===================
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 6.5,
	OrbitHeightOffset = 5.2,
	OrbitSpeed = 4.2,
	HeadOrbitRadius = 3.2,
	HeadOrbitHeight = 2.6,
	HeadOrbitSpeed = 6.5,
	PullForce = 260,
	FireSpeed = 145,
	GrabRadius = 34,
	OrbitalMinBombs = 3,
	OrbitalRingRadius = 9.5,
	OrbitalDropHeight = 14,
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
	ControlBombActive = false,
	AimPoint = nil,
}

-- Moi phan tu: { part = BasePart, headOrbit = bool, headAngle = number, mode = "orbit"|"launch"|"orbital", targetPos = Vector3|nil, phase = number }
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
		headAngle = (#Bombs + 1) * 1.15,
		mode = "orbit",
		targetPos = nil,
		phase = 0,
	}
	table.insert(Bombs, entry)
	return entry
end

local function findGrabbedOrNearbyBomb()
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return nil end
	local anchor = (head and head.Position) or root.Position

	-- Uu tien bom dang nam trong Tool hoac sat tay/nguoi khi grab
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
	local bestDist = 24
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

local function getCurrentTargetPoint()
	if State.AimPoint then
		return State.AimPoint
	end
	local cam = Workspace.CurrentCamera
	local char, root = getCharacterParts()
	if cam then
		local mousePos = UserInputService:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mousePos.X, mousePos.Y)
		local params = RaycastParams.new()
		if char then
			params.FilterDescendantsInstances = { char }
			params.FilterType = Enum.RaycastFilterType.Exclude
		end
		local result = Workspace:Raycast(ray.Origin, ray.Direction * 250, params)
		if result then
			return result.Position
		end
		return ray.Origin + ray.Direction * 45
	end
	if root then
		return root.Position + root.CFrame.LookVector * 30
	end
	return Vector3.zero
end

local function moveBombToward(part, targetPos, speedOverride)
	if not part or not part.Parent or part.Anchored then return end
	local diff = targetPos - part.Position
	local dist = diff.Magnitude
	if dist > 0.05 then
		local speed = speedOverride or math.clamp(dist * 14, 24, CONFIG.PullForce)
		pcall(function()
			part.AssemblyLinearVelocity = diff.Unit * speed
		end)
	end
end

-- =================== 5 CHUC NANG CHINH ===================

-- 1. Nap bom 👍: Qua bom dang bi grab bay len va quay vong tron xung quanh dau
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
		notify("noxass hub v1.1", "👍 Da nap bom bay len quay quanh dau!", 2.5)
	end
end

-- 2. Khai hoa 🔥: Ban cac qua bom da nap/gom ve vi tri muc tieu
local function actionKhaiHoa()
	if #Bombs == 0 then
		notify("noxass hub v1.1", "Chua co bom nao de khai hoa!", 2.5)
		return
	end
	local dest = getCurrentTargetPoint()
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

-- 3. Ngam ban 🌀: Bat/tat che do ngam va chon diem muc tieu
local function toggleNgamBan()
	State.AimLockActive = not State.AimLockActive
	if State.AimLockActive then
		State.AimPoint = getCurrentTargetPoint()
		notify("noxass hub v1.1", "🌀 Da bat Ngam ban! Cham/click vi tri de chot muc tieu.", 3)
	else
		State.AimPoint = nil
		notify("noxass hub v1.1", "🌀 Da tat Ngam ban.", 2)
	end
end

-- 4. Dieu khien bom 🤖: Bat/tat tu dong quet & dieu khien bom xung quanh
local function toggleDieuKhienBom()
	State.ControlBombActive = not State.ControlBombActive
	if State.ControlBombActive then
		notify("noxass hub v1.1", "🤖 Da bat Dieu khien bom.", 2.5)
	else
		notify("noxass hub v1.1", "🤖 Da tat Dieu khien bom.", 2.5)
	end
end

-- 5. Phao quy dao ☠️: Can >= 3 qua; nem ra vi tri chon, toa vong tron (N-1 qua xung quanh, 1 qua roi giua)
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

	local centerTarget = getCurrentTargetPoint()
	local total = #validEntries
	local ringCount = total - 1 -- Vd 6 qua -> 5 qua toa vong tron, 1 qua roi giua

	for idx, entry in ipairs(validEntries) do
		entry.headOrbit = false
		entry.mode = "orbital"
		entry.phase = 0
		if idx <= ringCount then
			local angle = ((idx - 1) / math.max(ringCount, 1)) * (math.pi * 2)
			local ringPos = centerTarget + Vector3.new(
				math.cos(angle) * CONFIG.OrbitalRingRadius,
				2.5,
				math.sin(angle) * CONFIG.OrbitalRingRadius
			)
			entry.targetPos = ringPos
		else
			-- Qua cuoi cung roi thang vao giua tam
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
LogoButton.Position = UDim2.new(0, 20, 0.40, 0)
LogoButton.BackgroundColor3 = CONFIG.Theme.BgCard
LogoButton.Text = "💣"
LogoButton.TextSize = 22
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.AutoButtonColor = false
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 248, 0, 286)
MainFrame.Position = UDim2.new(0, 76, 0.28, 0)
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
		refresh()
	end)

	refresh()
	return refresh
end

makeButton(1, "Khai hỏa 🔥", false, nil, actionKhaiHoa)
makeButton(2, "Nạp bom 👍", false, nil, actionNapBom)
makeButton(3, "Ngắm bắn 🌀", true, function() return State.AimLockActive end, toggleNgamBan)
makeButton(4, "Điều khiển bom 🤖", true, function() return State.ControlBombActive end, toggleDieuKhienBom)
makeButton(5, "Pháo quỹ đạo ☠️", false, nil, actionPhaoQuyDao)

-- KEO THA LOGO
local function makeDraggable(handle, target, onTap)
	local dragging = false
	local startMouse = Vector2.zero
	local startPos = UDim2.new()
	local moved = false

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			startMouse = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
		end
	end)

	trackConnection(RunService.RenderStepped:Connect(function()
		if not dragging then return end
		local cur = UserInputService:GetMouseLocation()
		local delta = cur - startMouse
		if delta.Magnitude > 6 then
			moved = true
		end
		target.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end))

	handle.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch == Enum.UserInputType.Touch then
			if dragging then
				dragging = false
				if not moved and onTap then
					onTap()
				end
			end
		end
	end)
end

makeDraggable(LogoButton, LogoButton, function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

-- Cap nhat diem ngam khi dang bat Ngam ban
trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not State.AimLockActive then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if not gameProcessed then
			State.AimPoint = getCurrentTargetPoint()
		end
	end
end))

-- =================== VONG LAP CHINH ===================
local lastScan = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	local char, root, head = getCharacterParts()
	if not char or (not root and not head) then return end

	local rootPos = (root and root.Position) or head.Position
	local headPos = (head and head.Position) or (rootPos + Vector3.new(0, 2.2, 0))

	if State.ControlBombActive and (os.clock() - lastScan) >= 0.45 then
		lastScan = os.clock()
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if isBombInstance(obj) and not getBombEntry(obj) then
				if (obj.Position - rootPos).Magnitude <= CONFIG.GrabRadius then
					addBomb(obj, false)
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
			if entry.mode == "launch" and entry.targetPos then
				moveBombToward(part, entry.targetPos, CONFIG.FireSpeed)
				if (part.Position - entry.targetPos).Magnitude < 2.2 then
					entry.mode = "orbit"
					entry.targetPos = nil
				end
			elseif entry.mode == "orbital" and entry.targetPos then
				entry.phase += dt
				if entry.phase < 0.85 then
					moveBombToward(part, entry.targetPos, CONFIG.FireSpeed * 0.85)
				else
					-- Roi thang xuong vi tri da chon
					local dropPos = Vector3.new(entry.targetPos.X, entry.targetPos.Y - 14, entry.targetPos.Z)
					moveBombToward(part, dropPos, CONFIG.FireSpeed * 0.7)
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
				moveBombToward(part, p, CONFIG.PullForce)
			elseif State.ControlBombActive then
				local slice = (math.pi * 2) / math.max(total, 1)
				local ang = OrbitAngle + slice * i
				local p = rootPos + Vector3.new(
					math.cos(ang) * CONFIG.OrbitRadius,
					CONFIG.OrbitHeightOffset,
					math.sin(ang) * CONFIG.OrbitRadius
				)
				moveBombToward(part, p, CONFIG.PullForce)
			end
		end
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	Bombs = {}
	State.AimPoint = nil
end))

notify("noxass hub v1.1", "Da tai xong 5 chuc nang! Viền xam & xam nhat san sang.", 3.5)
