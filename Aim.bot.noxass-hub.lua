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
	LowTextureEnabled = true,
	FOV = 140,
	MinFOV = 1,
	MaxFOV = 250,
	TeamCheck = true,
	WallCheck = false,
	ShowFOV = true,
	MaxDistance = 800,
	EspColor = Color3.fromRGB(255, 85, 165),
	FlatSkyColor = Color3.fromRGB(182, 188, 198),
}

CONFIG.AimbotEnabled = CONFIG.AutoEnable

local AimingHold = false
local MenuOpen = CONFIG.AutoOpenMenu
local LockSuspended = false
local LockedPlayer = nil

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

-- =================== NUT DOI MUC TIEU (CYCLE TARGET) ===================
local CycleBtn = Instance.new("TextButton")
CycleBtn.Name = "TopBarCycleTargetBtn"
CycleBtn.Size = UDim2.fromOffset(44, 34)
CycleBtn.Position = UDim2.fromOffset(224, 44)
CycleBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
CycleBtn.BackgroundTransparency = 0.55
CycleBtn.Text = "Đổi"
CycleBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
CycleBtn.TextTransparency = 0.15
CycleBtn.TextSize = 11
CycleBtn.Font = Enum.Font.GothamBold
CycleBtn.Active = true
CycleBtn.Parent = ScreenGui
addCorner(CycleBtn, 10)
addStroke(CycleBtn, Color3.fromRGB(180, 210, 235), 1.2, 0.55)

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
MainFrame.Size = UDim2.fromOffset(236, 276)
MainFrame.Position = UDim2.new(0.5, -118, 0.5, -138)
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

local FovLabel = Instance.new("TextLabel")
FovLabel.Size = UDim2.new(1, -20, 0, 22)
FovLabel.Position = UDim2.fromOffset(10, 182)
FovLabel.BackgroundTransparency = 1
FovLabel.Text = "Tâm bắn (FOV): " .. tostring(CONFIG.FOV)
FovLabel.TextColor3 = Color3.fromRGB(220, 228, 238)
FovLabel.TextSize = 12
FovLabel.Font = Enum.Font.GothamSemibold
FovLabel.TextXAlignment = Enum.TextXAlignment.Left
FovLabel.Parent = MainFrame

local SliderBg = Instance.new("Frame")
SliderBg.Size = UDim2.new(1, -20, 0, 16)
SliderBg.Position = UDim2.fromOffset(10, 210)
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
SliderHint.Position = UDim2.fromOffset(10, 238)
SliderHint.BackgroundTransparency = 1
SliderHint.Text = "Ghim đầu cố định (1 - 250) • Giảm lag"
SliderHint.TextColor3 = Color3.fromRGB(150, 160, 175)
SliderHint.TextSize = 11
SliderHint.Font = Enum.Font.Gotham
SliderHint.TextXAlignment = Enum.TextXAlignment.Left
SliderHint.Parent = MainFrame

-- =================== GIAM TEXTURE, AN TRANG TRI & DOI BAU TROI PHANG ===================
local LowTexApplied = false
local SavedLighting = nil
local SavedParts = {}
local SavedEffects = {}
local SavedSurfaceAppearances = {}
local SavedMaterialVariants = {}
local SavedSkyObjects = {}
local CustomFlatSky = nil
local FlatSkyEnforced = false
local FlatSkyGuardConn = nil
local FlatSkyPollThread = nil
local SkyWatchBindName = "NoxassFlatSkyWatchBind"

local function isPlayerOrToolPart(obj)
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and obj:IsDescendantOf(plr.Character) then
			return true
		end
	end
	if Camera and obj:IsDescendantOf(Camera) then
		return true
	end
	return false
end

local function isCollidableSurface(part)
	if not part:IsA("BasePart") then return false end
	if part.CanCollide then return true end
	if part:IsA("Terrain") then return true end
	return false
end

-- ====== CORE: ap dat bau troi xam phang & lighting phang ======
local function applyFlatSkyLightingNow()
	pcall(function()
		Lighting.ClockTime = 14
		Lighting.Brightness = 2
		Lighting.Ambient = CONFIG.FlatSkyColor
		Lighting.OutdoorAmbient = CONFIG.FlatSkyColor
		Lighting.FogColor = CONFIG.FlatSkyColor
		Lighting.FogStart = 120
		Lighting.FogEnd = 900
		Lighting.GlobalShadows = false
		if pcall(function() return Lighting.EnvironmentSpecularScale end) then
			Lighting.EnvironmentSpecularScale = 0
		end
		if pcall(function() return Lighting.EnvironmentDiffuseScale end) then
			Lighting.EnvironmentDiffuseScale = 0
		end
	end)
end

-- Kiem tra xem co Sky/Atmosphere/Clouds "la" dang ton tai khong
local function hasForeignSkyObjects()
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.Name ~= "NoxassFlatSky" then
			if ch:IsA("Sky") or ch:IsA("Atmosphere") or ch:IsA("Clouds") then
				return true
			end
		end
	end
	return false
end

-- Ep lai CustomFlatSky neu bi xoa / bi thay
local function ensureFlatSkyExists()
	if not FlatSkyEnforced then return end

	-- Neu co sky la -> ghi nho & an di
	for _, ch in ipairs(Lighting:GetChildren()) do
		if ch.Name ~= "NoxassFlatSky" and (ch:IsA("Sky") or ch:IsA("Atmosphere") or ch:IsA("Clouds")) then
			local found = false
			for _, data in ipairs(SavedSkyObjects) do
				if data.Inst == ch then found = true break end
			end
			if not found then
				table.insert(SavedSkyObjects, { Inst = ch, Parent = ch.Parent })
			end
			pcall(function() ch.Parent = nil end)
		end
	end

	-- Tao lai CustomFlatSky neu chua co / da bi xoa
	if not CustomFlatSky or not CustomFlatSky.Parent then
		if CustomFlatSky then
			pcall(function() CustomFlatSky:Destroy() end)
		end
		local sky = Instance.new("Sky")
		sky.Name = "NoxassFlatSky"
		sky.CelestialBodiesShown = false
		sky.StarCount = 0
		sky.SunTextureId = ""
		sky.MoonTextureId = ""
		sky.SkyboxBk = ""
		sky.SkyboxDn = ""
		sky.SkyboxFt = ""
		sky.SkyboxLf = ""
		sky.SkyboxRt = ""
		sky.SkyboxUp = ""
		sky.Parent = Lighting
		CustomFlatSky = sky
	end

	applyFlatSkyLightingNow()
end

-- Bat dau co che "guard": chan moi thay doi Lighting/Sky tu script game
local function startFlatSkyGuard()
	if FlatSkyEnforced then return end
	FlatSkyEnforced = true

	ensureFlatSkyExists()

	if not FlatSkyGuardConn then
		FlatSkyGuardConn = Lighting.ChildAdded:Connect(function(ch)
			if not FlatSkyEnforced then return end
			if ch.Name == "NoxassFlatSky" then return end
			if ch:IsA("Sky") or ch:IsA("Atmosphere") or ch:IsA("Clouds") then
				local found = false
				for _, data in ipairs(SavedSkyObjects) do
					if data.Inst == ch then found = true break end
				end
				if not found then
					table.insert(SavedSkyObjects, { Inst = ch, Parent = ch.Parent })
				end
				pcall(function() ch.Parent = nil end)
				-- Dam bao sky cua minh van con
				task.defer(ensureFlatSkyExists)
			end
		end)
	end

	-- Theo doi Lighting.Changed: neu script khac doi Ambient/Fog/ClockTime -> ep lai
	if not Lighting:FindFirstChild("NoxassSkyPropGuard") then
		-- Dung 1 attribute de danh dau (khong can tao object)
	end
	if not _G.__NoxassLightingChangedConn or typeof(_G.__NoxassLightingChangedConn) ~= "RBXScriptConnection" or not _G.__NoxassLightingChangedConn.Connected then
		_G.__NoxassLightingChangedConn = Lighting.Changed:Connect(function(prop)
			if not FlatSkyEnforced then return end
			if prop == "ClockTime" or prop == "Brightness" or prop == "Ambient"
				or prop == "OutdoorAmbient" or prop == "FogColor"
				or prop == "FogStart" or prop == "FogEnd"
				or prop == "GlobalShadows"
				or prop == "EnvironmentSpecularScale"
				or prop == "EnvironmentDiffuseScale" then
				-- Tranh ep lai ngay trong callback cua chinh minh -> defer 1 nhip
				task.defer(function()
					if FlatSkyEnforced then
						applyFlatSkyLightingNow()
					end
				end)
			end
		end)
	end

	-- Vong poll nhe 0.4s: neu sky la xuat hien (vd bi them vao nhung ChildAdded bi miss) hoac CustomFlatSky bi xoa -> ep lai
	if not FlatSkyPollThread then
		FlatSkyPollThread = task.spawn(function()
			while FlatSkyEnforced do
				task.wait(0.4)
				if not FlatSkyEnforced then break end
				if hasForeignSkyObjects() or not CustomFlatSky or not CustomFlatSky.Parent then
					ensureFlatSkyExists()
				end
			end
			FlatSkyPollThread = nil
		end)
	end

	-- Bind o priority RAT THAP (sau tat ca) de kiem tra moi frame neu can
	pcall(function() RunService:UnbindFromRenderStep(SkyWatchBindName) end)
	RunService:BindToRenderStep(SkyWatchBindName, Enum.RenderPriority.Last.Value + 100, function()
		if not FlatSkyEnforced then return end
		if hasForeignSkyObjects() or not CustomFlatSky or not CustomFlatSky.Parent then
			ensureFlatSkyExists()
		end
	end)
end

local function stopFlatSkyGuard()
	FlatSkyEnforced = false

	if FlatSkyGuardConn then
		pcall(function() FlatSkyGuardConn:Disconnect() end)
		FlatSkyGuardConn = nil
	end

	if _G.__NoxassLightingChangedConn then
		pcall(function() _G.__NoxassLightingChangedConn:Disconnect() end)
		_G.__NoxassLightingChangedConn = nil
	end

	pcall(function() RunService:UnbindFromRenderStep(SkyWatchBindName) end)

	if FlatSkyPollThread then
		pcall(function() task.cancel(FlatSkyPollThread) end)
		FlatSkyPollThread = nil
	end
end

local function applyFlatSky(enable)
	if enable then
		startFlatSkyGuard()
	else
		stopFlatSkyGuard()
		if CustomFlatSky then
			pcall(function() CustomFlatSky:Destroy() end)
			CustomFlatSky = nil
		end
		for _, data in ipairs(SavedSkyObjects) do
			if data.Inst and data.Inst.Parent == nil then
				pcall(function() data.Inst.Parent = data.Parent or Lighting end)
			end
		end
		SavedSkyObjects = {}
	end
end

local function applyLowTexture(enable)
	if enable then
		if SavedLighting == nil then
			SavedLighting = {
				GlobalShadows = Lighting.GlobalShadows,
				ClockTime = Lighting.ClockTime,
				Brightness = Lighting.Brightness,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				FogColor = Lighting.FogColor,
				FogStart = Lighting.FogStart,
				FogEnd = Lighting.FogEnd,
				EnvironmentSpecularScale = pcall(function() return Lighting.EnvironmentSpecularScale end) and Lighting.EnvironmentSpecularScale or nil,
				EnvironmentDiffuseScale = pcall(function() return Lighting.EnvironmentDiffuseScale end) and Lighting.EnvironmentDiffuseScale or nil,
			}
		end
		pcall(function()
			Lighting.GlobalShadows = false
			if SavedLighting.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = 0 end
			if SavedLighting.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = 0 end
		end)

		applyFlatSky(true)

		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("MaterialVariant") then
				if SavedMaterialVariants[obj] == nil then
					SavedMaterialVariants[obj] = { Parent = obj.Parent, Material = obj.Material }
				end
				pcall(function() obj.Parent = nil end)
			elseif obj:IsA("SurfaceAppearance") then
				if SavedSurfaceAppearances[obj] == nil then
					SavedSurfaceAppearances[obj] = { Parent = obj.Parent }
				end
				pcall(function() obj.Parent = nil end)
			elseif obj:IsA("BasePart") then
				if isPlayerOrToolPart(obj) then
					continue
				end
				if SavedParts[obj] == nil then
					SavedParts[obj] = {
						Material = obj.Material,
						MaterialVariant = pcall(function() return obj.MaterialVariant end) and obj.MaterialVariant or "",
						CastShadow = obj.CastShadow,
						Transparency = obj.Transparency,
						LocalTransparencyModifier = obj.LocalTransparencyModifier,
						WasCollidable = isCollidableSurface(obj),
					}
				end
				pcall(function()
					obj.CastShadow = false
					if pcall(function() return obj.MaterialVariant end) then
						obj.MaterialVariant = ""
					end
					if isCollidableSurface(obj) then
						obj.Material = Enum.Material.SmoothPlastic
					else
						obj.Transparency = 1
						obj.LocalTransparencyModifier = 1
					end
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
		applyFlatSky(false)

		if SavedLighting then
			pcall(function()
				Lighting.GlobalShadows = SavedLighting.GlobalShadows
				Lighting.ClockTime = SavedLighting.ClockTime
				Lighting.Brightness = SavedLighting.Brightness
				Lighting.Ambient = SavedLighting.Ambient
				Lighting.OutdoorAmbient = SavedLighting.OutdoorAmbient
				Lighting.FogColor = SavedLighting.FogColor
				Lighting.FogStart = SavedLighting.FogStart
				Lighting.FogEnd = SavedLighting.FogEnd
				if SavedLighting.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = SavedLighting.EnvironmentSpecularScale end
				if SavedLighting.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = SavedLighting.EnvironmentDiffuseScale end
			end)
		end
		for obj, data in pairs(SavedMaterialVariants) do
			if obj then
				pcall(function() obj.Parent = data.Parent end)
			end
		end
		for obj, data in pairs(SavedSurfaceAppearances) do
			if obj then
				pcall(function() obj.Parent = data.Parent end)
			end
		end
		for obj, data in pairs(SavedParts) do
			if obj and obj.Parent then
				pcall(function()
					obj.Material = data.Material
					if pcall(function() return obj.MaterialVariant end) and data.MaterialVariant ~= nil then
						obj.MaterialVariant = data.MaterialVariant
					end
					obj.CastShadow = data.CastShadow
					obj.Transparency = data.Transparency
					obj.LocalTransparencyModifier = data.LocalTransparencyModifier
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
		SavedMaterialVariants = {}
		SavedSurfaceAppearances = {}
		SavedParts = {}
		SavedEffects = {}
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

UnaimBtn.MouseButton1Click:Connect(function()
	LockSuspended = not LockSuspended
	if LockSuspended then
		LockedPlayer = nil
	end
	refreshToggles()
end)

-- =================== XU LY NUT DOI MUC TIEU ===================
local function cycleTarget()
	if LockSuspended or not CONFIG.AimbotEnabled then return end

	Camera = Workspace.CurrentCamera
	if not Camera then return end

	local originPos = Camera.CFrame.Position
	local vp = Camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)

	local candidates = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LockedPlayer then
			local part = getHeadPart(plr)
			if part and (part.Position - originPos).Magnitude <= CONFIG.MaxDistance then
				local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
				if onScreen and screenPos.Z > 0 then
					local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
					if dist2D <= CONFIG.FOV then
						table.insert(candidates, { plr = plr, dist = dist2D })
					end
				end
			end
		end
	end

	if #candidates == 0 then
		LockedPlayer = pickNewLockedPlayer()
		return
	end

	table.sort(candidates, function(a, b) return a.dist < b.dist end)

	for _, c in ipairs(candidates) do
		if c.plr ~= LockedPlayer then
			LockedPlayer = c.plr
			lastLockedHead = getLockedHeadStrict(LockedPlayer)
			return
		end
	end
end

CycleBtn.MouseButton1Click:Connect(function()
	cycleTarget()
	CycleBtn.BackgroundColor3 = Color3.fromRGB(70, 110, 150)
	task.delay(0.12, function()
		CycleBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	end)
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

-- =================== AIM QUAY CA NHAN VAT + SUNG + CAMERA + VIEWMODEL ===================
local LOCK_BIND_NAME = "NoxassHardPinBind"
local LOCK_CAM_LATE_BIND = "NoxassHardPinCamLate"
local VIEWMODEL_BIND_NAME = "NoxassViewModelSyncBind"
local SavedAutoRotate = nil
local SavedCameraType = nil

local lastTargetPos = nil
local lastTargetCF = nil
local smoothTargetPos = nil
local SMOOTH_ALPHA = 0.35

-- Cache view-model da phat hien (tranh GetDescendants moi frame)
local ViewModelCache = {}
local ViewModelCacheDirty = true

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

local function setCameraLockMode(enabled)
	if not Camera then Camera = Workspace.CurrentCamera end
	if not Camera then return end
	if enabled then
		if SavedCameraType == nil and Camera.CameraType ~= Enum.CameraType.Scriptable then
			SavedCameraType = Camera.CameraType
		end
		Camera.CameraType = Enum.CameraType.Scriptable
	elseif SavedCameraType ~= nil then
		if Camera.CameraType == Enum.CameraType.Scriptable then
			Camera.CameraType = SavedCameraType
		end
		SavedCameraType = nil
	end
end

local function computeSmoothTarget(targetPos, dt)
	if not smoothTargetPos then
		smoothTargetPos = targetPos
	else
		local alpha = math.clamp(SMOOTH_ALPHA * (dt * 60), 0.05, 0.85)
		smoothTargetPos = smoothTargetPos:Lerp(targetPos, alpha)
	end
	return smoothTargetPos
end

-- Quet view-model trong Camera (va ca trong Workspace neu game dat o do)
-- Tra ve danh sach {part = BasePart, isPrimary, ownerModel}
local function scanViewModelParts()
	local parts = {}
	if not Camera then return parts end

	-- 1) Trong Camera: uu tien cac Model co PrimaryPart / HumanoidRootPart / Handle
	local function collectFrom(container)
		if not container then return end
		for _, ch in ipairs(container:GetChildren()) do
			if ch:IsA("Model") then
				local mp = ch.PrimaryPart or ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Handle") or ch:FindFirstChildWhichIsA("BasePart")
				if mp and mp:IsA("BasePart") then
					table.insert(parts, { part = mp, model = ch, isPrimary = true })
				end
			elseif ch:IsA("BasePart") and ch.Name ~= "NoxassFlatSky" then
				-- view-model dang le ra trong Camera, mot so game dat part truc tiep
				-- Loai tru cac part cua nhan vat
				local isChar = false
				if LocalPlayer.Character then
					isChar = ch:IsDescendantOf(LocalPlayer.Character)
				end
				if not isChar then
					table.insert(parts, { part = ch, model = ch.Parent, isPrimary = false })
				end
			end
		end
	end

	collectFrom(Camera)
	collectFrom(Workspace)

	return parts
end

local function rebuildViewModelCache()
	ViewModelCache = scanViewModelParts()
	ViewModelCacheDirty = false
end

-- Dong bo view-model: xoay theo vector aim (camPos -> aimPos), dong thoi khoa angular
local function syncViewModelToAim(aimPos, camPos)
	if ViewModelCacheDirty or #ViewModelCache == 0 then
		rebuildViewModelCache()
	end

	if #ViewModelCache == 0 then return end

	local aimDir = aimPos - camPos
	if aimDir.Magnitude < 0.001 then return end
	local lookCF = CFrame.lookAt(camPos, aimPos)

	for i = #ViewModelCache, 1, -1 do
		local entry = ViewModelCache[i]
		local part = entry.part
		if not part or not part.Parent then
			table.remove(ViewModelCache, i)
		else
			pcall(function()
				part.AssemblyAngularVelocity = Vector3.zero
				-- Khong dat CFrame truc tiep neu part dang duoc Motor6D/constraint dieu khien,
				-- chi khoa angular va huong toi uu:
				-- Day la phan quan trong: neu la PrimaryPart cua Model view-model
				-- thi giu nguyen CFrame cua no, chi "keo" huong = cach set
				-- AngularVelocity mong muon de constraint/Motor6D quay theo.
				-- Tuy nhien neu view-model la part tach roi (khong co Motor6D) -> dat lai CFrame.
				local hasMotor = false
				for _, c in ipairs(part:GetChildren()) do
					if c:IsA("Motor6D") or c:IsA("Weld") or c:IsA("WeldConstraint") then
						hasMotor = true
						break
					end
				end

				if not hasMotor then
					-- Part tu do: ep CFrame bam aim
					part.CFrame = lookCF
				else
					-- Co Motor/Weld: khong duoc phe constraint -> chi khung angular
					-- va day angular velocity ve huong aim mong muon
					local curLook = part.CFrame.LookVector
					local desiredLook = aimDir.Unit
					-- Tinh angular velocity de xoay look vector ve desired
					local dot = math.clamp(curLook:Dot(desiredLook), -1, 1)
					if dot < 0.99999 then
						local axis = curLook:Cross(desiredLook)
						if axis.Magnitude > 0.0001 then
							axis = axis.Unit
							local angle = math.acos(dot)
							-- Dat angular velocity ti le goc
							part.AssemblyAngularVelocity = axis * angle * 10
						end
					end
				end
			end)
		end
	end
end

-- ====== HAM CHINH: dong bo Character + Tool + ViewModel + Camera ======
local function pinCharacterAndGunToTarget(targetPos, dt)
	local char = LocalPlayer.Character
	if not char then return end

	local aimPos = targetPos
	if dt then
		aimPos = computeSmoothTarget(targetPos, dt)
	else
		smoothTargetPos = targetPos
	end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.AutoRotate then
		hum.AutoRotate = false
	end

	-- 1) Xoay nhan vat
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local toTarget = aimPos - root.Position
		if toTarget.Magnitude > 0.05 then
			local lookCF = CFrame.lookAt(root.Position, aimPos)
			root.CFrame = lookCF
			pcall(function()
				root.AssemblyAngularVelocity = Vector3.zero
				root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
			end)
		end
	end

	-- 2) Khoa angular than
	for _, name in ipairs({ "UpperTorso", "Torso", "LowerTorso" }) do
		local part = char:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			pcall(function()
				part.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end

	-- 3) Tool chinh (neu co)
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then
		local handle = tool:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			pcall(function()
				handle.AssemblyAngularVelocity = Vector3.zero
				if not handle.Anchored then
					local grip = char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand")
					if grip and grip:IsA("BasePart") then
						handle.CFrame = CFrame.lookAt(handle.Position, aimPos)
					end
				end
			end)
		end
		for _, desc in ipairs(tool:GetDescendants()) do
			if desc:IsA("BasePart") and not desc.Anchored then
				pcall(function()
					desc.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end

	-- 4) Camera huong ve target
	if Camera then
		local camPos = Camera.CFrame.Position
		if root and root:IsA("BasePart") and (camPos - root.Position).Magnitude > 35 then
			camPos = root.Position + Vector3.new(0, 1.5, 0)
		end
		Camera.CFrame = CFrame.lookAt(camPos, aimPos)

		-- 5) Dong bo view-model theo aim
		syncViewModelToAim(aimPos, camPos)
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

local function pickNewLockedPlayer()
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end

	local vp = Camera.ViewportSize
	local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	local originPos = Camera.CFrame.Position

	local bestPlr = nil
	local bestDist = CONFIG.FOV

	for _, plr in ipairs(Players:GetPlayers()) do
		local part = getHeadPart(plr)
		if part and (part.Position - originPos).Magnitude <= CONFIG.MaxDistance then
			local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
			if onScreen and screenPos.Z > 0 then
				local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
				if dist2D <= bestDist and isVisible(part, originPos) then
					bestDist = dist2D
					bestPlr = plr
				end
			end
		end
	end

	return bestPlr
end

local espAccum = 0
local lastLockedHead = nil

pcall(function() RunService:UnbindFromRenderStep(LOCK_BIND_NAME) end)
pcall(function() RunService:UnbindFromRenderStep(LOCK_CAM_LATE_BIND) end)
pcall(function() RunService:UnbindFromRenderStep(VIEWMODEL_BIND_NAME) end)

-- =================== RENDER STEP: CAP NHAT MUC TIEU & CAMERA ===================
RunService:BindToRenderStep(LOCK_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt)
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
		lastLockedHead = nil
		lastTargetPos = nil
		lastTargetCF = nil
		smoothTargetPos = nil
		setCharacterAutoRotate(true)
		setCameraLockMode(false)
		return
	end

	local lockedHead = getLockedHeadStrict(LockedPlayer)
	if not lockedHead then
		LockedPlayer = pickNewLockedPlayer()
		lockedHead = getLockedHeadStrict(LockedPlayer)
	end

	lastLockedHead = lockedHead
	if lockedHead then
		lastTargetPos = lockedHead.Position
		setCharacterAutoRotate(false)
		setCameraLockMode(true)
		pinCharacterAndGunToTarget(lastTargetPos, dt)
	else
		smoothTargetPos = nil
		setCharacterAutoRotate(true)
		setCameraLockMode(false)
	end
end)

-- =================== LATE RENDER: ON DINH SAU CAMERA + VIEWMODEL ===================
RunService:BindToRenderStep(LOCK_CAM_LATE_BIND, Enum.RenderPriority.Last.Value, function(dt)
	if not lastLockedHead or not CONFIG.AimbotEnabled or LockSuspended then return end
	if not (UserInputService.TouchEnabled or AimingHold) then return end
	Camera = Workspace.CurrentCamera
	if not Camera then return end

	local lockedHead = getLockedHeadStrict(LockedPlayer)
	if lockedHead then
		lastLockedHead = lockedHead
		lastTargetPos = lockedHead.Position
		pinCharacterAndGunToTarget(lastTargetPos, dt)
	end
end)

-- =================== VIEWMODEL SYNC: CHAY CUOI CUNG SAU TAT CA ===================
-- Day la buoc quan trong: sau khi camera spring / Motor6D cua game da update,
-- ta ep lai huong view-model 1 lan nua de khong bi "tro lai" huong cu.
RunService:BindToRenderStep(VIEWMODEL_BIND_NAME, Enum.RenderPriority.Last.Value + 1, function(dt)
	if not CONFIG.AimbotEnabled or LockSuspended then return end
	if not (UserInputService.TouchEnabled or AimingHold) then return end
	if not smoothTargetPos then return end
	Camera = Workspace.CurrentCamera
	if not Camera then return end

	-- Danh dau cache can quet lai neu so luong con thay doi bat thuong
	if #ViewModelCache == 0 then
		ViewModelCacheDirty = true
	end

	local camPos = Camera.CFrame.Position
	syncViewModelToAim(smoothTargetPos, camPos)
end)

-- ViewModel cache co the bi thay doi khi Tool doi / character respawn
LocalPlayer.CharacterAdded:Connect(function()
	ViewModelCache = {}
	ViewModelCacheDirty = true
end)

-- Dinh ky quet lai cache view-model (0.5s) de bat duoc view-model moi xuat hien
task.spawn(function()
	while true do
		task.wait(0.5)
		if CONFIG.AimbotEnabled and not LockSuspended then
			ViewModelCacheDirty = true
		end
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
