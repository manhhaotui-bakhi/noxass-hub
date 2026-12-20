local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

for _, name in ipairs({ "NoxassAimbotGui", "NoxassEspFolder" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== CAU HINH MAC DINH ===================
local CONFIG = {
	AutoEnable = true,     -- Tu dong bat Aimbot khi chay script
	AimbotEnabled = true,  -- Trang thai Aimbot
	EspEnabled = false,    -- Trang thai ESP Player
	FOV = 120,             -- Ban kinh vong tam (1 - 280)
	MinFOV = 1,
	MaxFOV = 280,
	Smoothness = 0.28,     -- 0.05 (muot) -> 1.0 (khoa cung)
	TargetPart = "Head",   -- "Head" | "HumanoidRootPart"
	TeamCheck = true,
	WallCheck = false,
	ShowFOV = true,
	MaxDistance = 600,
	EspColor = Color3.fromRGB(255, 85, 165),
}

CONFIG.AimbotEnabled = CONFIG.AutoEnable

local AimingHold = false
local MenuOpen = false
local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassEspFolder"
EspFolder.Parent = CoreGui

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassAimbotGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true -- QUAN TRONG: Can khit tam '+' tren mobile/PC
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local function addCorner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = inst
	return c
end

local function addStroke(inst, color, thickness, trans)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.fromRGB(130, 140, 155)
	s.Thickness = thickness or 1.4
	s.Transparency = trans or 0
	s.Parent = inst
	return s
end

-- =================== VONG FOV CAN GIUA TAM '+' ===================
local FovCircle = Instance.new("Frame")
FovCircle.Name = "FovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.fromScale(0.5, 0.5)
FovCircle.Size = UDim2.fromOffset(CONFIG.FOV * 2, CONFIG.FOV * 2)
FovCircle.BackgroundTransparency = 1
FovCircle.Visible = CONFIG.ShowFOV
FovCircle.Parent = ScreenGui
addCorner(FovCircle, 9999)
addStroke(FovCircle, Color3.fromRGB(255, 255, 255), 1.5, 0.25)

-- =================== NUT MO MENU (KEO THA DUOC) ===================
local MenuBtn = Instance.new("TextButton")
MenuBtn.Name = "MenuToggleBtn"
MenuBtn.Size = UDim2.fromOffset(112, 38)
MenuBtn.Position = UDim2.new(0.82, -56, 0.16, 0)
MenuBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
MenuBtn.Text = "Noxass Menu"
MenuBtn.TextColor3 = Color3.fromRGB(242, 245, 248)
MenuBtn.TextSize = 13
MenuBtn.Font = Enum.Font.GothamBold
MenuBtn.Parent = ScreenGui
addCorner(MenuBtn, 10)
addStroke(MenuBtn, Color3.fromRGB(165, 175, 190), 1.5, 0)

-- =================== BANG MENU CHINH ===================
local MainFrame = Instance.new("Frame")
MainFrame.Name = "AimbotMenuFrame"
MainFrame.Size = UDim2.fromOffset(230, 224)
MainFrame.Position = UDim2.new(0.5, -115, 0.5, -112)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 12)
addStroke(MainFrame, Color3.fromRGB(95, 105, 120), 1.6, 0)

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = Color3.fromRGB(30, 34, 42)
Header.BorderSizePixel = 0
Header.Parent = MainFrame
addCorner(Header, 12)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -40, 1, 0)
Title.Position = UDim2.fromOffset(12, 0)
Title.BackgroundTransparency = 1
Title.Text = "noxass hub - Aimbot"
Title.TextColor3 = Color3.fromRGB(242, 245, 248)
Title.TextSize = 13
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(26, 26)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -13)
CloseBtn.BackgroundColor3 = Color3.fromRGB(46, 52, 62)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(242, 245, 248)
CloseBtn.TextSize = 12
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = Header
addCorner(CloseBtn, 8)

-- Ham keo tha
local function makeDraggable(handle, target)
	local dragging, dragStart, startPos, dragInput
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragInput then
			dragging = false
			dragInput = nil
		end
	end)
end

makeDraggable(MenuBtn, MenuBtn)
makeDraggable(Header, MainFrame)

-- Nut Aimbot ON/OFF
local AimbotBtn = Instance.new("TextButton")
AimbotBtn.Size = UDim2.new(1, -20, 0, 36)
AimbotBtn.Position = UDim2.fromOffset(10, 48)
AimbotBtn.TextSize = 13
AimbotBtn.Font = Enum.Font.GothamBold
AimbotBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
AimbotBtn.Parent = MainFrame
addCorner(AimbotBtn, 9)
local aimStroke = addStroke(AimbotBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

-- Nut ESP Player ON/OFF
local EspBtn = Instance.new("TextButton")
EspBtn.Size = UDim2.new(1, -20, 0, 36)
EspBtn.Position = UDim2.fromOffset(10, 92)
EspBtn.TextSize = 13
EspBtn.Font = Enum.Font.GothamBold
EspBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
EspBtn.Parent = MainFrame
addCorner(EspBtn, 9)
local espStroke = addStroke(EspBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

-- Thanh truot chinh do dai / ban kinh tam ban (1 - 280)
local FovLabel = Instance.new("TextLabel")
FovLabel.Size = UDim2.new(1, -20, 0, 22)
FovLabel.Position = UDim2.fromOffset(10, 140)
FovLabel.BackgroundTransparency = 1
FovLabel.Text = "Tâm bắn (FOV): " .. tostring(CONFIG.FOV)
FovLabel.TextColor3 = Color3.fromRGB(220, 228, 238)
FovLabel.TextSize = 12
FovLabel.Font = Enum.Font.GothamSemibold
FovLabel.TextXAlignment = Enum.TextXAlignment.Left
FovLabel.Parent = MainFrame

local SliderBg = Instance.new("Frame")
SliderBg.Size = UDim2.new(1, -20, 0, 16)
SliderBg.Position = UDim2.fromOffset(10, 168)
SliderBg.BackgroundColor3 = Color3.fromRGB(42, 46, 56)
SliderBg.Parent = MainFrame
addCorner(SliderBg, 8)
addStroke(SliderBg, Color3.fromRGB(100, 110, 125), 1.2, 0)

local SliderFill = Instance.new("Frame")
SliderFill.Size = UDim2.new((CONFIG.FOV - CONFIG.MinFOV) / (CONFIG.MaxFOV - CONFIG.MinFOV), 0, 1, 0)
SliderFill.BackgroundColor3 = Color3.fromRGB(88, 166, 255)
SliderFill.BorderSizePixel = 0
SliderFill.Parent = SliderBg
addCorner(SliderFill, 8)

local SliderHint = Instance.new("TextLabel")
SliderHint.Size = UDim2.new(1, -20, 0, 18)
SliderHint.Position = UDim2.fromOffset(10, 190)
SliderHint.BackgroundTransparency = 1
SliderHint.Text = "Kéo thanh để chỉnh (1 - 280)"
SliderHint.TextColor3 = Color3.fromRGB(150, 160, 175)
SliderHint.TextSize = 11
SliderHint.Font = Enum.Font.Gotham
SliderHint.TextXAlignment = Enum.TextXAlignment.Left
SliderHint.Parent = MainFrame

-- =================== CAP NHAT TRANG THAI UI ===================
local function refreshToggles()
	if CONFIG.AimbotEnabled then
		AimbotBtn.Text = "Aimbot: ON"
		AimbotBtn.BackgroundColor3 = Color3.fromRGB(68, 128, 86)
		aimStroke.Color = Color3.fromRGB(185, 240, 200)
	else
		AimbotBtn.Text = "Aimbot: OFF"
		AimbotBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		aimStroke.Color = Color3.fromRGB(110, 120, 135)
	end

	if CONFIG.EspEnabled then
		EspBtn.Text = "ESP Player: ON"
		EspBtn.BackgroundColor3 = Color3.fromRGB(145, 65, 115)
		espStroke.Color = Color3.fromRGB(255, 185, 225)
	else
		EspBtn.Text = "ESP Player: OFF"
		EspBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		espStroke.Color = Color3.fromRGB(110, 120, 135)
	end
end

local function setFovValue(val)
	val = math.clamp(math.floor(val + 0.5), CONFIG.MinFOV, CONFIG.MaxFOV)
	CONFIG.FOV = val
	local ratio = (val - CONFIG.MinFOV) / (CONFIG.MaxFOV - CONFIG.MinFOV)
	SliderFill.Size = UDim2.new(ratio, 0, 1, 0)
	FovLabel.Text = "Tâm bắn (FOV): " .. tostring(val)
	FovCircle.Size = UDim2.fromOffset(val * 2, val * 2)
end

-- Xu ly keo thanh truot FOV
do
	local sliding = false
	local function updateFromInput(input)
		local absPos = SliderBg.AbsolutePosition.X
		local absSize = math.max(SliderBg.AbsoluteSize.X, 1)
		local rel = math.clamp((input.Position.X - absPos) / absSize, 0, 1)
		setFovValue(CONFIG.MinFOV + rel * (CONFIG.MaxFOV - CONFIG.MinFOV))
	end

	SliderBg.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			updateFromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			updateFromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			sliding = false
		end
	end)
end

-- =================== ESP PLAYER ===================
local function clearEsp()
	for _, ch in ipairs(EspFolder:GetChildren()) do
		pcall(function() ch:Destroy() end)
	end
end

local function refreshEsp()
	clearEsp()
	if not CONFIG.EspEnabled then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hl = Instance.new("Highlight")
			hl.Name = "Esp_" .. plr.Name
			hl.Adornee = plr.Character
			hl.FillColor = CONFIG.EspColor
			hl.FillTransparency = 0.65
			hl.OutlineColor = Color3.fromRGB(255, 255, 255)
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = EspFolder
		end
	end
end

-- Su kien nut bam
MenuBtn.MouseButton1Click:Connect(function()
	MenuOpen = not MenuOpen
	MainFrame.Visible = MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	MenuOpen = false
	MainFrame.Visible = false
end)

AimbotBtn.MouseButton1Click:Connect(function()
	CONFIG.AimbotEnabled = not CONFIG.AimbotEnabled
	refreshToggles()
end)

EspBtn.MouseButton1Click:Connect(function()
	CONFIG.EspEnabled = not CONFIG.EspEnabled
	refreshEsp()
	refreshToggles()
end)

-- PC giu chuot phai de aim
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		AimingHold = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		AimingHold = false
	end
end)

-- =================== LOGIC AIMBOT ===================
local function isVisible(targetPart, originPos)
	if not CONFIG.WallCheck then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character, targetPart.Parent }
	local dir = targetPart.Position - originPos
	return Workspace:Raycast(originPos, dir, params) == nil
end

local function getClosestTarget()
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end

	local vp = Camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local originPos = Camera.CFrame.Position

	local bestPart = nil
	local bestDist = CONFIG.FOV

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			if CONFIG.TeamCheck and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
				continue
			end
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local part = plr.Character:FindFirstChild(CONFIG.TargetPart) or plr.Character:FindFirstChild("HumanoidRootPart")
			if hum and hum.Health > 0 and part and part:IsA("BasePart") then
				if (part.Position - originPos).Magnitude <= CONFIG.MaxDistance then
					local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
					if onScreen and screenPos.Z > 0 then
						local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
						if dist2D <= bestDist and isVisible(part, originPos) then
							bestDist = dist2D
							bestPart = part
						end
					end
				end
			end
		end
	end

	return bestPart
end

-- Cap nhat ESP dinh ky moi 1s khi dang bat
local espAccum = 0
RunService.RenderStepped:Connect(function(dt)
	Camera = Workspace.CurrentCamera
	if not Camera then return end

	-- Cap nhat vong FOV luon nam chinh giua man hinh
	FovCircle.Visible = CONFIG.ShowFOV
	FovCircle.Position = UDim2.fromScale(0.5, 0.5)
	FovCircle.Size = UDim2.fromOffset(CONFIG.FOV * 2, CONFIG.FOV * 2)

	if CONFIG.EspEnabled then
		espAccum += dt
		if espAccum >= 1.0 then
			espAccum = 0
			refreshEsp()
		end
	end

	local shouldAim = CONFIG.AimbotEnabled and (UserInputService.TouchEnabled or AimingHold)
	if not shouldAim then return end

	local target = getClosestTarget()
	if target then
		local currentCF = Camera.CFrame
		local desiredCF = CFrame.lookAt(currentCF.Position, target.Position)
		Camera.CFrame = currentCF:Lerp(desiredCF, math.clamp(CONFIG.Smoothness, 0.01, 1))
	end
end)

-- Khoi tao ban dau
refreshToggles()
setFovValue(CONFIG.FOV)
