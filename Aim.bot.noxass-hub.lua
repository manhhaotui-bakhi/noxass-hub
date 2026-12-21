local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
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
	AutoOpenMenu = true,
	AutoEnable = true,
	AimbotEnabled = true,
	EspEnabled = true,
	LowTextureEnabled = true, -- Giam texture & hieu ung trang tri cho do lag
	ConDauDurtMeChongEnabled = true, -- FTAP: Con dau durt me chong
	BombOrbitRadius = 36,     -- Ban kinh quy dao tim bomb (studs)
	RequiredBombs = 2,        -- Can >= 2 bomb trong vong quy dao
	BackoffMultiplier = 1.2,  -- Lui lai 1.2 lan kich thuoc nhan vat
	DashSpeedMultiplier = 2.1,-- Toc do lao = 2.1 lan toc do di chuyen
	PinDuration = 1.6,        -- Thoi gian ghim nhan vat tai tam vong tron (giay)
	SkipCooldown = 6.0,       -- Thoi gian tam bo qua muc tieu vua doi (giay)
	FOV = 140,                -- 1 - 250
	MinFOV = 1,
	MaxFOV = 250,
	TeamCheck = true,
	WallCheck = false,
	ShowFOV = true,
	MaxDistance = 800,
	EspColor = Color3.fromRGB(255, 85, 165),
}

CONFIG.AimbotEnabled = CONFIG.AutoEnable

local AimingHold = false
local MenuOpen = CONFIG.AutoOpenMenu
local LockSuspended = false
local LockedPlayer = nil
local SkippedTargets = {} -- [Player] = expireClock

local IgnoredPlayerNames = {
	-- Vi du: ["ten_dong_doi"] = true,
}

local EspFolder = Instance.new("Folder")
EspFolder.Name = "NoxassEspFolder"
EspFolder.Parent = CoreGui

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassAimbotGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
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

-- =================== NUT BO AIM CO DINH, MO MO BEN CANH NUT CHAT ===================
local UnaimBtn = Instance.new("TextButton")
UnaimBtn.Name = "TopBarUnaimBtn"
UnaimBtn.Size = UDim2.fromOffset(44, 34)
UnaimBtn.Position = UDim2.fromOffset(224, 6)
UnaimBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
UnaimBtn.BackgroundTransparency = 0.55
UnaimBtn.Text = "Bỏ"
UnaimBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
UnaimBtn.TextTransparency = 0.15
UnaimBtn.TextSize = 11
UnaimBtn.Font = Enum.Font.GothamBold
UnaimBtn.Active = true
UnaimBtn.Parent = ScreenGui
addCorner(UnaimBtn, 10)
addStroke(UnaimBtn, Color3.fromRGB(210, 220, 235), 1.2, 0.55)

-- =================== NUT DOI MUC TIEU MO MO DUOI NUT BO/AIM ===================
local SwitchTargetBtn = Instance.new("TextButton")
SwitchTargetBtn.Name = "TopBarSwitchTargetBtn"
SwitchTargetBtn.Size = UDim2.fromOffset(44, 28)
SwitchTargetBtn.Position = UDim2.fromOffset(224, 44)
SwitchTargetBtn.BackgroundColor3 = Color3.fromRGB(24, 28, 36)
SwitchTargetBtn.BackgroundTransparency = 0.62
SwitchTargetBtn.Text = "Đổi"
SwitchTargetBtn.TextColor3 = Color3.fromRGB(235, 242, 252)
SwitchTargetBtn.TextTransparency = 0.2
SwitchTargetBtn.TextSize = 10
SwitchTargetBtn.Font = Enum.Font.GothamBold
SwitchTargetBtn.Active = true
SwitchTargetBtn.Parent = ScreenGui
addCorner(SwitchTargetBtn, 9)
addStroke(SwitchTargetBtn, Color3.fromRGB(180, 200, 230), 1.1, 0.62)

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
MainFrame.Size = UDim2.fromOffset(236, 320)
MainFrame.Position = UDim2.new(0.5, -118, 0.5, -160)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
MainFrame.Visible = MenuOpen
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
Title.Text = "noxass hub - Aimbot v4"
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

local AimbotBtn = Instance.new("TextButton")
AimbotBtn.Size = UDim2.new(1, -20, 0, 36)
AimbotBtn.Position = UDim2.fromOffset(10, 48)
AimbotBtn.TextSize = 13
AimbotBtn.Font = Enum.Font.GothamBold
AimbotBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
AimbotBtn.Parent = MainFrame
addCorner(AimbotBtn, 9)
local aimStroke = addStroke(AimbotBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

local EspBtn = Instance.new("TextButton")
EspBtn.Size = UDim2.new(1, -20, 0, 36)
EspBtn.Position = UDim2.fromOffset(10, 92)
EspBtn.TextSize = 13
EspBtn.Font = Enum.Font.GothamBold
EspBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
EspBtn.Parent = MainFrame
addCorner(EspBtn, 9)
local espStroke = addStroke(EspBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

local TextureBtn = Instance.new("TextButton")
TextureBtn.Size = UDim2.new(1, -20, 0, 36)
TextureBtn.Position = UDim2.fromOffset(10, 136)
TextureBtn.TextSize = 13
TextureBtn.Font = Enum.Font.GothamBold
TextureBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
TextureBtn.Parent = MainFrame
addCorner(TextureBtn, 9)
local texStroke = addStroke(TextureBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

local FtapBtn = Instance.new("TextButton")
FtapBtn.Size = UDim2.new(1, -20, 0, 36)
FtapBtn.Position = UDim2.fromOffset(10, 180)
FtapBtn.TextSize = 12
FtapBtn.Font = Enum.Font.GothamBold
FtapBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
FtapBtn.Parent = MainFrame
addCorner(FtapBtn, 9)
local ftapStroke = addStroke(FtapBtn, Color3.fromRGB(130, 140, 155), 1.3, 0)

local FovLabel = Instance.new("TextLabel")
FovLabel.Size = UDim2.new(1, -20, 0, 22)
FovLabel.Position = UDim2.fromOffset(10, 226)
FovLabel.BackgroundTransparency = 1
FovLabel.Text = "Tâm bắn (FOV): " .. tostring(CONFIG.FOV)
FovLabel.TextColor3 = Color3.fromRGB(220, 228, 238)
FovLabel.TextSize = 12
FovLabel.Font = Enum.Font.GothamSemibold
FovLabel.TextXAlignment = Enum.TextXAlignment.Left
FovLabel.Parent = MainFrame

local SliderBg = Instance.new("Frame")
SliderBg.Size = UDim2.new(1, -20, 0, 16)
SliderBg.Position = UDim2.fromOffset(10, 254)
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
SliderHint.Size = UDim2.new(1, -20, 0, 22)
SliderHint.Position = UDim2.fromOffset(10, 282)
SliderHint.BackgroundTransparency = 1
SliderHint.Text = "Ghim đầu (1 - 250) • Con dâu dựt mẹ chồng"
SliderHint.TextColor3 = Color3.fromRGB(150, 160, 175)
SliderHint.TextSize = 11
SliderHint.Font = Enum.Font.Gotham
SliderHint.TextXAlignment = Enum.TextXAlignment.Left
SliderHint.Parent = MainFrame

-- =================== GIAM TEXTURE & HIEU UNG TRANG TRI ===================
local LowTexApplied = false
local SavedLighting = nil
local SavedParts = {}
local SavedEffects = {}

local function applyLowTexture(enable)
	if enable then
		if SavedLighting == nil then
			SavedLighting = {
				GlobalShadows = Lighting.GlobalShadows,
				EnvironmentSpecularScale = pcall(function() return Lighting.EnvironmentSpecularScale end) and Lighting.EnvironmentSpecularScale or nil,
				EnvironmentDiffuseScale = pcall(function() return Lighting.EnvironmentDiffuseScale end) and Lighting.EnvironmentDiffuseScale or nil,
			}
		end
		pcall(function()
			Lighting.GlobalShadows = false
			if SavedLighting.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = 0 end
			if SavedLighting.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = 0 end
		end)

		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("BasePart") then
				if SavedParts[obj] == nil then
					SavedParts[obj] = { Material = obj.Material, CastShadow = obj.CastShadow }
				end
				pcall(function()
					obj.Material = Enum.Material.SmoothPlastic
					obj.CastShadow = false
				end)
			elseif obj:IsA("Decal") or obj:IsA("Texture") then
				if SavedEffects[obj] == nil then
					SavedEffects[obj] = { Enabled = obj.Transparency, Kind = "Tex", Transparency = obj.Transparency }
				end
				pcall(function() obj.Transparency = 1 end)
			elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") or obj:IsA("PointLight") or obj:IsA("SurfaceLight") or obj:IsA("SpotLight") then
				if SavedEffects[obj] == nil then
					SavedEffects[obj] = { Enabled = obj.Enabled, Kind = "Fx" }
				end
				pcall(function() obj.Enabled = false end)
			elseif obj:IsA("PostEffect") then
				if SavedEffects[obj] == nil then
					SavedEffects[obj] = { Enabled = obj.Enabled, Kind = "Fx" }
				end
				pcall(function() obj.Enabled = false end)
			end
		end
		LowTexApplied = true
	elseif LowTexApplied then
		if SavedLighting then
			pcall(function()
				Lighting.GlobalShadows = SavedLighting.GlobalShadows
				if SavedLighting.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = SavedLighting.EnvironmentSpecularScale end
				if SavedLighting.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = SavedLighting.EnvironmentDiffuseScale end
			end)
		end
		for obj, data in pairs(SavedParts) do
			if obj and obj.Parent then
				pcall(function()
					obj.Material = data.Material
					obj.CastShadow = data.CastShadow
				end)
			end
		end
		for obj, data in pairs(SavedEffects) do
			if obj and obj.Parent then
				pcall(function()
					if data.Kind == "Tex" then
						obj.Transparency = data.Transparency
					else
						obj.Enabled = data.Enabled
					end
				end)
			end
		end
		LowTexApplied = false
	end
end

-- =================== CAP NHAT TRANG THAI UI ===================
local function refreshUnaimBtn()
	if LockSuspended then
		UnaimBtn.Text = "Aim"
		UnaimBtn.BackgroundColor3 = Color3.fromRGB(130, 58, 68)
		UnaimBtn.BackgroundTransparency = 0.45
	else
		UnaimBtn.Text = "Bỏ"
		UnaimBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
		UnaimBtn.BackgroundTransparency = 0.55
	end
end

local function refreshToggles()
	if CONFIG.AimbotEnabled then
		AimbotBtn.Text = LockSuspended and "Aimbot: TẠM BỎ" or "Aimbot: ON (Ghim đầu)"
		AimbotBtn.BackgroundColor3 = LockSuspended and Color3.fromRGB(120, 88, 48) or Color3.fromRGB(68, 128, 86)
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

	if CONFIG.LowTextureEnabled then
		TextureBtn.Text = "Giảm Texture: ON"
		TextureBtn.BackgroundColor3 = Color3.fromRGB(58, 102, 148)
		texStroke.Color = Color3.fromRGB(175, 218, 255)
	else
		TextureBtn.Text = "Giảm Texture: OFF"
		TextureBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		texStroke.Color = Color3.fromRGB(110, 120, 135)
	end

	if CONFIG.ConDauDurtMeChongEnabled then
		FtapBtn.Text = "Con dâu dựt mẹ chồng: ON"
		FtapBtn.BackgroundColor3 = Color3.fromRGB(168, 62, 102)
		ftapStroke.Color = Color3.fromRGB(255, 195, 218)
	else
		FtapBtn.Text = "Con dâu dựt mẹ chồng: OFF"
		FtapBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		ftapStroke.Color = Color3.fromRGB(110, 120, 135)
	end

	refreshUnaimBtn()
end

local function setFovValue(val)
	val = math.clamp(math.floor(val + 0.5), CONFIG.MinFOV, CONFIG.MaxFOV)
	CONFIG.FOV = val
	local ratio = (val - CONFIG.MinFOV) / (CONFIG.MaxFOV - CONFIG.MinFOV)
	SliderFill.Size = UDim2.new(ratio, 0, 1, 0)
	FovLabel.Text = "Tâm bắn (FOV): " .. tostring(val)
	FovCircle.Size = UDim2.fromOffset(val * 2, val * 2)
end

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

-- =================== KIEM TRA MUC TIEU TAC DONG DUOC ===================
local function isSkippedTarget(plr)
	local exp = SkippedTargets[plr]
	if not exp then return false end
	if os.clock() >= exp then
		SkippedTargets[plr] = nil
		return false
	end
	return true
end

local function isEnemyTargetable(plr)
	if not plr or plr == LocalPlayer then return false end
	if IgnoredPlayerNames[string.lower(plr.Name)] then return false end

	if CONFIG.TeamCheck then
		if LocalPlayer.Team and plr.Team and plr.Team == LocalPlayer.Team then
			return false
		end
		if LocalPlayer.TeamColor and plr.TeamColor and plr.TeamColor == LocalPlayer.TeamColor and not LocalPlayer.Neutral then
			return false
		end
	end

	local char = plr.Character
	if not char then return false end
	if char:FindFirstChildOfClass("ForceField") then return false end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end

	local root = char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end

	return true
end

local function getHeadPart(plr)
	if not isEnemyTargetable(plr) then return nil end
	local char = plr.Character
	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head end
	local root = char:FindFirstChild("HumanoidRootPart")
	return (root and root:IsA("BasePart")) and root or nil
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
		if isEnemyTargetable(plr) and plr.Character then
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

-- =================== FTAP: CON DAU DURT ME CHONG ===================
local FtapBusy = false

local function getCharacterRadius()
	local char = LocalPlayer.Character
	if not char then return 3 end
	local ok, size = pcall(function()
		local _, s = char:GetBoundingBox()
		return s
	end)
	if ok and size then
		return math.max(2.2, math.max(size.X, size.Z) * 0.5)
	end
	return 3
end

local function raycastGroundFromAim()
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end
	local vp = Camera.ViewportSize
	local ray = Camera:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character, EspFolder }

	local result = Workspace:Raycast(ray.Origin, ray.Direction * CONFIG.MaxDistance, params)
	if result then
		return result.Position, result.Normal
	end
	return nil
end

local function countBombsInOrbit(centerPos)
	local count = 0
	local bombs = {}
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") then
			local n = string.lower(obj.Name)
			if string.find(n, "bomb", 1, true) or string.find(n, "tnt", 1, true) or string.find(n, "explos", 1, true) then
				if (obj.Position - centerPos).Magnitude <= CONFIG.BombOrbitRadius then
					count += 1
					table.insert(bombs, obj)
				end
			end
		end
	end
	return count, bombs
end

local function createEspGroundRing(groundPos, radius)
	local part = Instance.new("Part")
	part.Name = "NoxassConDauRing"
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(220, 224, 232) -- Xam nhat + vien trang
	part.Transparency = 0.55
	part.Size = Vector3.new(0.18, radius * 2, radius * 2)
	part.CFrame = CFrame.new(groundPos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90))
	part.Parent = EspFolder

	local sel = Instance.new("SelectionSphere")
	sel.Color3 = Color3.fromRGB(255, 255, 255)
	sel.SurfaceColor3 = Color3.fromRGB(145, 150, 160)
	sel.SurfaceTransparency = 0.72
	sel.Adornee = part
	sel.Parent = part

	return part
end

local function triggerConDauDurtMeChong()
	if FtapBusy or not CONFIG.ConDauDurtMeChongEnabled then return end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not hum or not root or hum.Health <= 0 then return end

	local groundPos = raycastGroundFromAim()
	if not groundPos then return end

	local bombCount, bombs = countBombsInOrbit(groundPos)
	if bombCount < CONFIG.RequiredBombs then return end

	FtapBusy = true
	task.spawn(function()
		local radius = getCharacterRadius()
		local ring = createEspGroundRing(groundPos, radius)

		-- 1. Lui lai 1.2 lan kich thuoc nhan vat
		local backDist = radius * CONFIG.BackoffMultiplier
		local flatDir = Vector3.new(root.Position.X - groundPos.X, 0, root.Position.Z - groundPos.Z)
		if flatDir.Magnitude < 0.1 then
			flatDir = -Vector3.new(Camera.CFrame.LookVector.X, 0, Camera.CFrame.LookVector.Z)
		end
		flatDir = flatDir.Unit
		local backPos = Vector3.new(groundPos.X, root.Position.Y, groundPos.Z) + flatDir * backDist
		pcall(function()
			root.CFrame = CFrame.lookAt(backPos, Vector3.new(groundPos.X, root.Position.Y, groundPos.Z))
		end)

		-- 2. Lao voi toc do 2.1 lan toc do di chuyen toi tam vong tron
		local baseSpeed = hum.WalkSpeed > 0 and hum.WalkSpeed or 16
		local dashSpeed = baseSpeed * CONFIG.DashSpeedMultiplier
		local targetPinPos = Vector3.new(groundPos.X, root.Position.Y, groundPos.Z)
		local oldAutoRotate = hum.AutoRotate
		hum.AutoRotate = false

		local elapsed = 0
		while elapsed < 1.2 and root and root.Parent and hum.Health > 0 do
			local dt = RunService.RenderStepped:Wait()
			elapsed += dt
			local toTarget = targetPinPos - root.Position
			local dist = toTarget.Magnitude
			if dist <= math.max(1.2, radius * 0.45) then
				break
			end
			local step = math.min(dist, dashSpeed * dt)
			local dir = toTarget.Unit
			pcall(function()
				root.AssemblyLinearVelocity = dir * dashSpeed
				root.CFrame = CFrame.lookAt(root.Position + dir * step, targetPinPos)
			end)
		end

		-- 3. No (thu kich hoat bomb gan nhat) + ghim nhan vat tai tam vong tron
		pcall(function()
			for _, b in ipairs(bombs) do
				if b and b.Parent then
					b.AssemblyLinearVelocity = Vector3.zero
				end
			end
			local exp = Instance.new("Explosion")
			exp.Position = groundPos
			exp.BlastRadius = radius * 2.2
			exp.BlastPressure = 0
			exp.Parent = Workspace
			task.delay(0.4, function()
				if exp and exp.Parent then exp:Destroy() end
			end)
		end)

		pcall(function()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = CFrame.new(targetPinPos)
			root.Anchored = true
		end)

		task.wait(CONFIG.PinDuration)

		pcall(function()
			if root and root.Parent then root.Anchored = false end
			if hum and hum.Parent then hum.AutoRotate = oldAutoRotate end
			if ring and ring.Parent then ring:Destroy() end
		end)
		FtapBusy = false
	end)
end

-- =================== DOI MUC TIEU (BO QUA TAM THOI, FALLBACK VE MUC TIEU CU) ===================
local function pickNewLockedPlayer(ignoreSkipped)
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end

	local vp = Camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local originPos = Camera.CFrame.Position

	local bestPlr = nil
	local bestDist = CONFIG.FOV
	local fallbackPlr = nil
	local fallbackDist = CONFIG.FOV

	for _, plr in ipairs(Players:GetPlayers()) do
		local part = getHeadPart(plr)
		if part and (part.Position - originPos).Magnitude <= CONFIG.MaxDistance then
			local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
			if onScreen and screenPos.Z > 0 then
				local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
				if dist2D <= CONFIG.FOV and isVisible(part, originPos) then
					if dist2D <= fallbackDist then
						fallbackDist = dist2D
						fallbackPlr = plr
					end
					if not (ignoreSkipped and isSkippedTarget(plr)) and dist2D <= bestDist then
						bestDist = dist2D
						bestPlr = plr
					end
				end
			end
		end
	end

	return bestPlr or fallbackPlr
end

SwitchTargetBtn.MouseButton1Click:Connect(function()
	local prev = LockedPlayer
	if prev then
		SkippedTargets[prev] = os.clock() + CONFIG.SkipCooldown
	end
	local nextPlr = pickNewLockedPlayer(true)
	if nextPlr and nextPlr ~= prev then
		LockedPlayer = nextPlr
	else
		-- Neu khong co muc tieu khac hop le -> xoa skip de aim tiep muc tieu cu
		if prev then
			SkippedTargets[prev] = nil
		end
		LockedPlayer = prev or pickNewLockedPlayer(false)
	end
end)

UnaimBtn.MouseButton1Click:Connect(function()
	LockSuspended = not LockSuspended
	if LockSuspended then
		LockedPlayer = nil
	end
	refreshToggles()
end)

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
	if not CONFIG.AimbotEnabled then
		LockedPlayer = nil
	end
	refreshToggles()
end)

EspBtn.MouseButton1Click:Connect(function()
	CONFIG.EspEnabled = not CONFIG.EspEnabled
	refreshEsp()
	refreshToggles()
end)

TextureBtn.MouseButton1Click:Connect(function()
	CONFIG.LowTextureEnabled = not CONFIG.LowTextureEnabled
	applyLowTexture(CONFIG.LowTextureEnabled)
	refreshToggles()
end)

FtapBtn.MouseButton1Click:Connect(function()
	CONFIG.ConDauDurtMeChongEnabled = not CONFIG.ConDauDurtMeChongEnabled
	refreshToggles()
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		AimingHold = true
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		triggerConDauDurtMeChong()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		AimingHold = false
	end
end)

-- =================== AIM QUAY CA NHAN VAT + SUNG (1 VONG LAP CHUAN) ===================
local LOCK_BIND_NAME = "NoxassHardPinBind"
local SavedAutoRotate = nil

local function setCharacterAutoRotate(enabled)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if not enabled then
		if SavedAutoRotate == nil then
			SavedAutoRotate = hum.AutoRotate
		end
		hum.AutoRotate = false
	elseif SavedAutoRotate ~= nil then
		hum.AutoRotate = SavedAutoRotate
		SavedAutoRotate = nil
	end
end

local function pinCharacterAndGunToTarget(targetPos)
	local char = LocalPlayer.Character
	if not char then return end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.AutoRotate then
		hum.AutoRotate = false
	end

	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local camPos = Camera and Camera.CFrame.Position or root.Position
		local aimDirXZ = Vector3.new(targetPos.X - camPos.X, 0, targetPos.Z - camPos.Z)
		if aimDirXZ.Magnitude < 0.05 then
			aimDirXZ = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z)
		end
		if aimDirXZ.Magnitude > 0.05 then
			local targetYaw = math.atan2(-aimDirXZ.X, -aimDirXZ.Z)
			local pos = root.Position
			root.CFrame = CFrame.new(pos) * CFrame.Angles(0, targetYaw, 0)
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end

	local tool = char:FindFirstChildOfClass("Tool")
	if tool then
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("BasePart") and not d.Anchored then
				pcall(function()
					d.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end
end

local function isVisible(targetPart, originPos)
	if not CONFIG.WallCheck then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character, targetPart.Parent }
	local dir = targetPart.Position - originPos
	return Workspace:Raycast(originPos, dir, params) == nil
end

local function getLockedHeadStrict(plr)
	if not plr or not plr.Parent or plr == LocalPlayer then return nil end
	local char = plr.Character
	if not char then return nil end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return nil end

	local head = char:FindFirstChild("Head")
	if head and head:IsA("BasePart") then return head end

	local root = char:FindFirstChild("HumanoidRootPart")
	return (root and root:IsA("BasePart")) and root or nil
end

local espAccum = 0
pcall(function() RunService:UnbindFromRenderStep(LOCK_BIND_NAME) end)

RunService:BindToRenderStep(LOCK_BIND_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt)
	Camera = Workspace.CurrentCamera
	if not Camera then return end

	FovCircle.Visible = CONFIG.ShowFOV
	FovCircle.Position = UDim2.fromScale(0.5, 0.5)
	FovCircle.Size = UDim2.fromOffset(CONFIG.FOV * 2, CONFIG.FOV * 2)

	if CONFIG.EspEnabled then
		espAccum += dt
		if espAccum >= 0.75 then
			espAccum = 0
			refreshEsp()
		end
	end

	local shouldAim = CONFIG.AimbotEnabled and (not LockSuspended) and (UserInputService.TouchEnabled or AimingHold)
	if not shouldAim then
		setCharacterAutoRotate(true)
		return
	end

	local lockedHead = getLockedHeadStrict(LockedPlayer)
	if not lockedHead or isSkippedTarget(LockedPlayer) then
		LockedPlayer = pickNewLockedPlayer(true)
		lockedHead = getLockedHeadStrict(LockedPlayer)
	end

	if lockedHead then
		setCharacterAutoRotate(false)
		local camPos = Camera.CFrame.Position
		Camera.CameraType = Enum.CameraType.Custom
		Camera.CFrame = CFrame.lookAt(camPos, lockedHead.Position)
		pinCharacterAndGunToTarget(lockedHead.Position)
	else
		setCharacterAutoRotate(true)
	end
end)

refreshToggles()
setFovValue(CONFIG.FOV)
if CONFIG.LowTextureEnabled then
	applyLowTexture(true)
end
if CONFIG.EspEnabled then
	refreshEsp()
end
