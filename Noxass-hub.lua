local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- Xoa giao dien cu neu chay lai script
if CoreGui:FindFirstChild("NoxassHubGui") then
	CoreGui.NoxassHubGui:Destroy()
end

-- ==================== CAU HINH THONG SO ====================
local CONFIG = {
	LogoSize = 46,
	OrbitRadius = 6.5,       -- Ban kinh bom xoay quanh dau
	OrbitHeightOffset = 5.5, -- Do cao bom so voi nhan vat
	OrbitSpeed = 4.2,        -- Toc do xoay quanh dau (rad/s)
	FireSpeed = 135,         -- Toc do bay khi khai hoa
	FireUpLift = 12,         -- Do nang nhe khi ban
	ZoomFOV = 28,            -- FOV nho = zoom gan (~2.5x so voi 70)
	NormalFOV = 70,
	BombMoveStep = 0.65,     -- Buoc dich chuyen khi bam nut dieu khien bom
	BombVerticalStep = 0.55  -- Buoc len/xuong khi dieu khien bom
}

-- ==================== TRANG THAI HE THONG ====================
local LoadedBombs = {}      -- Danh sach cac part bom da nap
local OrbitAngle = 0
local AimActive = false
local BombControlActive = false
local BombOffsetPos = Vector3.zero -- Do lech tuy chinh cua cum bom khi dieu khien
local SavedCoreGuiStates = {}

-- ==================== TAO SCREENGUI & LOGO ====================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassHubGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local BombLogo = Instance.new("TextButton")
BombLogo.Name = "BombLogo"
BombLogo.Parent = ScreenGui
BombLogo.Size = UDim2.new(0, CONFIG.LogoSize, 0, CONFIG.LogoSize)
BombLogo.Position = UDim2.new(0.06, 0, 0.16, 0)
BombLogo.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
BombLogo.Text = "💣"
BombLogo.TextColor3 = Color3.fromRGB(255, 255, 255)
BombLogo.Font = Enum.Font.GothamBold
BombLogo.TextSize = 24
BombLogo.Active = true
BombLogo.Draggable = true
BombLogo.ZIndex = 20

local LogoCorner = Instance.new("UICorner")
LogoCorner.CornerRadius = UDim.new(1, 0)
LogoCorner.Parent = BombLogo

local LogoStroke = Instance.new("UIStroke")
LogoStroke.Color = Color3.fromRGB(255, 80, 80)
LogoStroke.Thickness = 2
LogoStroke.Parent = BombLogo

-- ==================== KHUNG MENU CHINH (THEO ANH 1) ====================
local MainFrame = Instance.new("Frame")
MainFrame.Name = "NoxassMainFrame"
MainFrame.Parent = ScreenGui
MainFrame.Size = UDim2.new(0, 290, 0, 340)
MainFrame.Position = UDim2.new(0.5, -145, 0.5, -170)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Visible = false
MainFrame.ZIndex = 10

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(220, 55, 65)
MainStroke.Thickness = 1.5
MainStroke.Parent = MainFrame

-- Muc (e): noxass hub
local TopBar = Instance.new("Frame")
TopBar.Name = "SectionE_TopBar"
TopBar.Parent = MainFrame
TopBar.Size = UDim2.new(1, -16, 0, 38)
TopBar.Position = UDim2.new(0, 8, 0, 8)
TopBar.BackgroundColor3 = Color3.fromRGB(30, 22, 28)
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 11

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 8)
TopCorner.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "NoxassHubTitle"
TitleLabel.Parent = TopBar
TitleLabel.Size = UDim2.new(1, -16, 1, 0)
TitleLabel.Position = UDim2.new(0, 8, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "noxass hub"
TitleLabel.TextColor3 = Color3.fromRGB(255, 110, 120)
TitleLabel.Font = Enum.Font.GothamBlack
TitleLabel.TextSize = 16
TitleLabel.TextXAlignment = Enum.TextXAlignment.Center
TitleLabel.ZIndex = 12

-- Ham tao nhanh nut o a, b, c, d
local function CreateMenuSlot(name, yPos, height, bgColor, text)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Parent = MainFrame
	btn.Size = UDim2.new(1, -24, 0, height)
	btn.Position = UDim2.new(0, 12, 0, yPos)
	btn.BackgroundColor3 = bgColor
	btn.BorderSizePixel = 0
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.AutoButtonColor = true
	btn.ZIndex = 11

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 70, 88)
	stroke.Thickness = 1
	stroke.Parent = btn

	return btn
end

-- O (a): Nut khai hoa (ban bom di)
local BtnFire = CreateMenuSlot("SlotA_Fire", 56, 56, Color3.fromRGB(165, 35, 35), "🔥 KHAI HỎA")

-- O (b): Nap bom (xoay quanh dau cho khai hoa)
local BtnLoadBomb = CreateMenuSlot("SlotB_LoadBomb", 122, 62, Color3.fromRGB(36, 36, 48), "💣 NẠP BOM (0)")

-- O (c): Ngam ban (zoom ~2.5x + tam chu thap do)
local BtnAim = CreateMenuSlot("SlotC_Aim", 194, 62, Color3.fromRGB(36, 36, 48), "🎯 NGẮM BẮN: TẮT")

-- O (d): Dieu khien bom
local BtnControlBomb = CreateMenuSlot("SlotD_ControlBomb", 266, 62, Color3.fromRGB(36, 36, 48), "🕹️ ĐIỀU KHIỂN BOM")

-- ==================== TAM NGAM DO KIEU SNIPER (CHO O c) ====================
local CrosshairHolder = Instance.new("Frame")
CrosshairHolder.Name = "SniperCrosshair"
CrosshairHolder.Parent = ScreenGui
CrosshairHolder.Size = UDim2.new(0, 120, 0, 120)
CrosshairHolder.Position = UDim2.new(0.5, -60, 0.5, -60)
CrosshairHolder.BackgroundTransparency = 1
CrosshairHolder.Visible = false
CrosshairHolder.ZIndex = 30

local function MakeCrossPart(sizeX, sizeY, posX, posY)
	local p = Instance.new("Frame")
	p.Parent = CrosshairHolder
	p.Size = UDim2.new(0, sizeX, 0, sizeY)
	p.Position = UDim2.new(0, posX, 0, posY)
	p.BackgroundColor3 = Color3.fromRGB(255, 30, 45)
	p.BorderSizePixel = 0
	p.ZIndex = 31
	return p
end

-- 4 canh chu thap + cham tam do
MakeCrossPart(2, 26, 59, 20)   -- Tren
MakeCrossPart(2, 26, 59, 74)   -- Duoi
MakeCrossPart(26, 2, 20, 59)   -- Trai
MakeCrossPart(26, 2, 74, 59)   -- Phai
MakeCrossPart(4, 4, 58, 58)    -- Tam do

-- ==================== GIAO DIEN DIEU KHIEN BOM (CHO O d) ====================
local BombControlGui = Instance.new("Frame")
BombControlGui.Name = "BombControlOverlay"
BombControlGui.Parent = ScreenGui
BombControlGui.Size = UDim2.new(1, 0, 1, 0)
BombControlGui.BackgroundTransparency = 1
BombControlGui.Visible = false
BombControlGui.ZIndex = 25

local function MakePadButton(parent, name, text, sizeX, sizeY, posX, posY, bgColor)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Parent = parent
	b.Size = UDim2.new(0, sizeX, 0, sizeY)
	b.Position = UDim2.new(0, posX, 0, posY)
	b.BackgroundColor3 = bgColor or Color3.fromRGB(32, 32, 42)
	b.BackgroundTransparency = 0.15
	b.Text = text
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.ZIndex = 26

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b

	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(255, 110, 110)
	s.Thickness = 1.5
	s.Parent = b

	return b
end

-- Ben trai: Di thang, Lui, Trai, Phai
local LeftPad = Instance.new("Frame")
LeftPad.Name = "LeftMovePad"
LeftPad.Parent = BombControlGui
LeftPad.Size = UDim2.new(0, 180, 0, 180)
LeftPad.Position = UDim2.new(0, 28, 1, -210)
LeftPad.BackgroundTransparency = 1
LeftPad.ZIndex = 26

local BtnForward = MakePadButton(LeftPad, "Forward", "▲", 56, 56, 62, 4)
local BtnBack    = MakePadButton(LeftPad, "Back", "▼", 56, 56, 62, 120)
local BtnLeft    = MakePadButton(LeftPad, "Left", "◀", 56, 56, 4, 62)
local BtnRight   = MakePadButton(LeftPad, "Right", "▶", 56, 56, 120, 62)

-- Ben phai: Len cao, Xuong thap, Khai hoa
local RightPad = Instance.new("Frame")
RightPad.Name = "RightActionPad"
RightPad.Parent = BombControlGui
RightPad.Size = UDim2.new(0, 175, 0, 210)
RightPad.Position = UDim2.new(1, -203, 1, -240)
RightPad.BackgroundTransparency = 1
RightPad.ZIndex = 26

local BtnUp       = MakePadButton(RightPad, "Up", "⬆ LÊN", 78, 54, 0, 8)
local BtnDown     = MakePadButton(RightPad, "Down", "⬇ XUỐNG", 88, 54, 84, 8)
local BtnCtrlFire = MakePadButton(RightPad, "CtrlFire", "🔥 KHAI HỎA", 172, 64, 0, 76, Color3.fromRGB(175, 35, 35))
local BtnExitCtrl = MakePadButton(RightPad, "ExitCtrl", "↩ THOÁT ĐIỀU KHIỂN", 172, 44, 0, 150, Color3.fromRGB(50, 50, 62))

-- ==================== LOGIC HOAT DONG ====================
local function UpdateBombCountLabel()
	BtnLoadBomb.Text = "💣 NẠP BOM (" .. tostring(#LoadedBombs) .. ")"
end

local function ClearBodyForces(part)
	for _, obj in ipairs(part:GetChildren()) do
		if obj:IsA("BodyVelocity") or obj:IsA("BodyGyro") or obj:IsA("BodyPosition") or obj:IsA("LinearVelocity") or obj:IsA("AlignPosition") then
			obj:Destroy()
		end
	end
end

-- Tim vat the dang duoc Grab trong Workspace (ho tro nhieu ten GrabPart/BodyGrab)
local function FindGrabbedPart()
	local char = LocalPlayer.Character
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("BasePart") and (desc.Name == "GrabPart" or desc.Name == "HeldPart") then
			return desc
		end
		if desc:IsA("Model") and (desc.Name == "GrabParts" or desc.Name:lower():find("grab")) then
			local targetPart = desc:FindFirstChildWhichIsA("BasePart", true)
			if targetPart and char and char:FindFirstChild("HumanoidRootPart") then
				return targetPart
			end
		end
	end
	return nil
end

-- O (b): Nap bom xoay quanh dau
BtnLoadBomb.MouseButton1Click:Connect(function()
	local targetPart = FindGrabbedPart()
	if not targetPart then
		warn("[noxass hub] Chua thay vat the/bom nao dang duoc Grab! Hay cam 1 qua bom roi bam Nap Bom.")
		return
	end

	-- Tranh nap trung 1 part
	for _, p in ipairs(LoadedBombs) do
		if p == targetPart then
			return
		end
	end

	ClearBodyForces(targetPart)
	targetPart.Anchored = false
	targetPart.CanCollide = false

	local bp = Instance.new("BodyPosition")
	bp.Name = "NoxassOrbitBP"
	bp.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bp.P = 18000
	bp.D = 900
	bp.Position = targetPart.Position
	bp.Parent = targetPart

	table.insert(LoadedBombs, targetPart)
	UpdateBombCountLabel()
end)

-- Ham khai hoa cac qua bom da nap
local function FireLoadedBombs()
	if #LoadedBombs == 0 then
		warn("[noxass hub] Chua co qua bom nao duoc nap! Hay dung o Nap Bom truoc.")
		return
	end

	local aimDir = Camera.CFrame.LookVector
	local launchVel = (aimDir * CONFIG.FireSpeed) + Vector3.new(0, CONFIG.FireUpLift, 0)

	for _, part in ipairs(LoadedBombs) do
		if part and part.Parent then
			ClearBodyForces(part)
			part.Anchored = false
			part.CanCollide = true

			local bv = Instance.new("BodyVelocity")
			bv.Name = "NoxassFireBV"
			bv.MaxForce = Vector3.new(1e7, 1e7, 1e7)
			bv.Velocity = launchVel
			bv.Parent = part

			task.delay(0.35, function()
				if bv and bv.Parent then
					bv:Destroy()
				end
			end)
		end
	end

	table.clear(LoadedBombs)
	BombOffsetPos = Vector3.zero
	UpdateBombCountLabel()
end

-- O (a): Khai hoa
BtnFire.MouseButton1Click:Connect(FireLoadedBombs)
BtnCtrlFire.MouseButton1Click:Connect(FireLoadedBombs)

-- O (c): Ngam ban (Zoom ~2.5x + Tam chu thap do)
BtnAim.MouseButton1Click:Connect(function()
	AimActive = not AimActive
	CrosshairHolder.Visible = AimActive

	local targetFov = AimActive and CONFIG.ZoomFOV or CONFIG.NormalFOV
	TweenService:Create(Camera, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingOut), {
		FieldOfView = targetFov
	}):Play()

	if AimActive then
		BtnAim.Text = "🎯 NGẮM BẮN: BẬT"
		BtnAim.BackgroundColor3 = Color3.fromRGB(145, 35, 50)
	else
		BtnAim.Text = "🎯 NGẮM BẮN: TẮT"
		BtnAim.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
	end
end)

-- Ham an/hien UI Roblox (giu lai logo Roblox va Chat)
local CoreTypesToToggle = {
	Enum.CoreGuiType.PlayerList,
	Enum.CoreGuiType.Health,
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.EmotesMenu,
	Enum.CoreGuiType.Captures
}

local function SetRobloxUIHiddenForBombControl(hide)
	if hide then
		table.clear(SavedCoreGuiStates)
		for _, coreType in ipairs(CoreTypesToToggle) do
			pcall(function()
				SavedCoreGuiStates[coreType] = StarterGui:GetCoreGuiEnabled(coreType)
				StarterGui:SetCoreGuiEnabled(coreType, false)
			end)
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
		end)
	else
		for coreType, oldState in pairs(SavedCoreGuiStates) do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(coreType, oldState)
			end)
		end
	end
end

-- O (d): Bat/tat che do dieu khien bom
local function ToggleBombControl(forceState)
	if forceState ~= nil then
		BombControlActive = forceState
	else
		BombControlActive = not BombControlActive
	end

	BombControlGui.Visible = BombControlActive
	MainFrame.Visible = not BombControlActive and MainFrame.Visible
	SetRobloxUIHiddenForBombControl(BombControlActive)

	if BombControlActive then
		MainFrame.Visible = false
		BtnControlBomb.Text = "🕹️ ĐIỀU KHIỂN BOM: ĐANG MỞ"
		BtnControlBomb.BackgroundColor3 = Color3.fromRGB(40, 120, 80)
	else
		BtnControlBomb.Text = "🕹️ ĐIỀU KHIỂN BOM"
		BtnControlBomb.BackgroundColor3 = Color3.fromRGB(36, 36, 48)
	end
end

BtnControlBomb.MouseButton1Click:Connect(function()
	ToggleBombControl(true)
end)

BtnExitCtrl.MouseButton1Click:Connect(function()
	ToggleBombControl(false)
	MainFrame.Visible = true
end)

-- Dieu khien vi tri bom khi giu nut tren LeftPad / RightPad
local HeldDirection = nil

local function BindHoldButton(button, dirKey)
	button.MouseButton1Down:Connect(function()
		HeldDirection = dirKey
	end)
	button.MouseButton1Up:Connect(function()
		if HeldDirection == dirKey then
			HeldDirection = nil
		end
	end)
	button.MouseLeave:Connect(function()
		if HeldDirection == dirKey then
			HeldDirection = nil
		end
	end)
end

BindHoldButton(BtnForward, "Forward")
BindHoldButton(BtnBack, "Back")
BindHoldButton(BtnLeft, "Left")
BindHoldButton(BtnRight, "Right")
BindHoldButton(BtnUp, "Up")
BindHoldButton(BtnDown, "Down")

-- Bam Logo qua bom de mo/dong Menu
BombLogo.MouseButton1Click:Connect(function()
	if BombControlActive then
		ToggleBombControl(false)
		MainFrame.Visible = true
	else
		MainFrame.Visible = not MainFrame.Visible
	end
end)

-- Vong lap cap nhat quy dao xoay quanh dau & dieu khien bom
RunService.Heartbeat:Connect(function(dt)
	OrbitAngle += CONFIG.OrbitSpeed * dt

	if HeldDirection then
		local flatLook = Vector3.new(Camera.CFrame.LookVector.X, 0, Camera.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.001 then
			flatLook = flatLook.Unit
		else
			flatLook = Vector3.new(0, 0, -1)
		end
		local flatRight = Vector3.new(Camera.CFrame.RightVector.X, 0, Camera.CFrame.RightVector.Z)
		if flatRight.Magnitude > 0.001 then
			flatRight = flatRight.Unit
		else
			flatRight = Vector3.new(1, 0, 0)
		end

		if HeldDirection == "Forward" then
			BombOffsetPos += flatLook * CONFIG.BombMoveStep
		elseif HeldDirection == "Back" then
			BombOffsetPos -= flatLook * CONFIG.BombMoveStep
		elseif HeldDirection == "Left" then
			BombOffsetPos -= flatRight * CONFIG.BombMoveStep
		elseif HeldDirection == "Right" then
			BombOffsetPos += flatRight * CONFIG.BombMoveStep
		elseif HeldDirection == "Up" then
			BombOffsetPos += Vector3.new(0, CONFIG.BombVerticalStep, 0)
		elseif HeldDirection == "Down" then
			BombOffsetPos -= Vector3.new(0, CONFIG.BombVerticalStep, 0)
		end
	end

	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")

	-- Don dep cac bom da bi xoa hoac mat khoi map
	for i = #LoadedBombs, 1, -1 do
		local p = LoadedBombs[i]
		if not p or not p.Parent then
			table.remove(LoadedBombs, i)
		end
	end

	if root and #LoadedBombs > 0 then
		local centerPos = root.Position + Vector3.new(0, CONFIG.OrbitHeightOffset, 0) + BombOffsetPos
		local total = #LoadedBombs

		for idx, part in ipairs(LoadedBombs) do
			local bp = part:FindFirstChild("NoxassOrbitBP")
			if bp then
				local slice = (math.pi * 2) / total
				local angle = OrbitAngle + (slice * (idx - 1))
				local offset = Vector3.new(
					math.cos(angle) * CONFIG.OrbitRadius,
					math.sin(angle * 2) * 0.45,
					math.sin(angle) * CONFIG.OrbitRadius
				)
				bp.Position = centerPos + offset
			end
		end
	end
end)
