-- Noxass Hub (Multi-Tab: Aimbot | FTAP | Heavy Fish)
-- Dán thay toàn bộ script cũ (không rút gọn)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local Camera = Workspace.CurrentCamera

-- ==================== CẤU HÌNH CHUNG ====================
local HubConfig = {
	ActiveTab = "HeavyFish", -- "Aimbot" | "FTAP" | "HeavyFish"

	-- Aimbot
	AimEnabled = false,
	AimSmooth = 0.22,
	AimFOV = 160,
	AimPart = "Head",
	TeamCheck = true,

	-- FTAP (Fling Things and People)
	FtapAutoGrab = false,
	FtapAuraRadius = 22,
	FtapPower = 180,

	-- Heavy Fish (giữ nguyên logic từ bản trước)
	FishMode = 1, -- 1: Spam/PD giữ giữa xanh | 2: Cố định xanh vào lá
	FishEnabled = false,
	FishAutoCast = true,
	FishSpamInterval = 0.045,
	FishDeadzone = 0.03,
	FishKp = 1.6,
	FishKd = 0.35,
	FishLockSmoothness = 1.0,
}

-- ==================== UI HUB (MOBILE) ====================
local oldGui = PlayerGui:FindFirstChild("NoxassHubGui")
if oldGui then oldGui:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassHubGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local Main = Instance.new("Frame")
Main.Size = UDim2.new(0, 290, 0, 235)
Main.Position = UDim2.new(0, 14, 0.24, 0)
Main.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)

local Header = Instance.new("TextLabel")
Header.Size = UDim2.new(1, -16, 0, 28)
Header.Position = UDim2.new(0, 8, 0, 4)
Header.BackgroundTransparency = 1
Header.Text = "🎀 Noxass Hub"
Header.TextColor3 = Color3.fromRGB(255, 205, 235)
Header.Font = Enum.Font.GothamBold
Header.TextSize = 15
Header.TextXAlignment = Enum.TextXAlignment.Left
Header.Parent = Main

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -16, 0, 30)
TabBar.Position = UDim2.new(0, 8, 0, 34)
TabBar.BackgroundTransparency = 1
TabBar.Parent = Main

local function makeTabBtn(text, xScale, order)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0.32, 0, 1, 0)
	b.Position = UDim2.new(xScale, 0, 0, 0)
	b.BackgroundColor3 = Color3.fromRGB(38, 42, 60)
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = TabBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	return b
end

local TabAim = makeTabBtn("Aimbot", 0, 1)
local TabFtap = makeTabBtn("FTAP", 0.34, 2)
local TabFish = makeTabBtn("Heavy Fish", 0.68, 3)

local function makePage()
	local p = Instance.new("Frame")
	p.Size = UDim2.new(1, -16, 1, -76)
	p.Position = UDim2.new(0, 8, 0, 70)
	p.BackgroundTransparency = 1
	p.Visible = false
	p.Parent = Main
	return p
end

local PageAim = makePage()
local PageFtap = makePage()
local PageFish = makePage()

local function makeToggle(parent, y, label, onColor, offColor)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.Position = UDim2.new(0, 0, 0, y)
	btn.BackgroundColor3 = offColor or Color3.fromRGB(185, 60, 105)
	btn.Text = label
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	return btn
end

-- ==================== MODULE 1: AIMBOT ====================
local AimToggle = makeToggle(PageAim, 0, "Aimbot: OFF")
local AimTeamBtn = makeToggle(PageAim, 42, "Team Check: ON", Color3.fromRGB(45, 155, 110), Color3.fromRGB(70, 75, 95))
AimTeamBtn.BackgroundColor3 = Color3.fromRGB(45, 155, 110)

local FovCircle = Drawing and Drawing.new("Circle") or nil
if FovCircle then
	FovCircle.Thickness = 1.5
	FovCircle.NumSides = 48
	FovCircle.Filled = false
	FovCircle.Color = Color3.fromRGB(255, 170, 220)
	FovCircle.Visible = false
end

local function getClosestTarget()
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end
	local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	local bestPart, bestDist = nil, HubConfig.AimFOV

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			if HubConfig.TeamCheck and plr.Team and LocalPlayer.Team and plr.Team == LocalPlayer.Team then
				continue
			end
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local part = char and (char:FindFirstChild(HubConfig.AimPart) or char:FindFirstChild("HumanoidRootPart"))
			if hum and hum.Health > 0 and part then
				local pos, onScreen = Camera:WorldToViewportPoint(part.Position)
				if onScreen and pos.Z > 0 then
					local d = (Vector2.new(pos.X, pos.Y) - center).Magnitude
					if d < bestDist then
						bestDist = d
						bestPart = part
					end
				end
			end
		end
	end
	return bestPart
end

AimToggle.MouseButton1Click:Connect(function()
	HubConfig.AimEnabled = not HubConfig.AimEnabled
	AimToggle.Text = HubConfig.AimEnabled and "Aimbot: ON" or "Aimbot: OFF"
	AimToggle.BackgroundColor3 = HubConfig.AimEnabled and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
end)

AimTeamBtn.MouseButton1Click:Connect(function()
	HubConfig.TeamCheck = not HubConfig.TeamCheck
	AimTeamBtn.Text = HubConfig.TeamCheck and "Team Check: ON" or "Team Check: OFF"
	AimTeamBtn.BackgroundColor3 = HubConfig.TeamCheck and Color3.fromRGB(45, 155, 110) or Color3.fromRGB(70, 75, 95)
end)

-- ==================== MODULE 2: FTAP ====================
local FtapGrabBtn = makeToggle(PageFtap, 0, "FTAP Auto Grab: OFF")
local FtapFlingBtn = makeToggle(PageFtap, 42, "FTAP Impulse Aura (1x)", Color3.fromRGB(60, 110, 195), Color3.fromRGB(60, 110, 195))

local function flingNearbyParts()
	local char = LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and not obj.Anchored and not obj:IsDescendantOf(char) then
			local dist = (obj.Position - root.Position).Magnitude
			if dist <= HubConfig.FtapAuraRadius then
				local dir = (obj.Position - root.Position).Unit
				pcall(function()
					if obj.ReceiveAge == 0 or not obj:IsDescendantOf(Players) then
						obj.AssemblyLinearVelocity = dir * HubConfig.FtapPower + Vector3.new(0, HubConfig.FtapPower * 0.45, 0)
					end
				end)
			end
		end
	end
end

FtapGrabBtn.MouseButton1Click:Connect(function()
	HubConfig.FtapAutoGrab = not HubConfig.FtapAutoGrab
	FtapGrabBtn.Text = HubConfig.FtapAutoGrab and "FTAP Auto Grab: ON" or "FTAP Auto Grab: OFF"
	FtapGrabBtn.BackgroundColor3 = HubConfig.FtapAutoGrab and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
end)

FtapFlingBtn.MouseButton1Click:Connect(function()
	flingNearbyParts()
end)

-- ==================== MODULE 3: HEAVY FISH ====================
local FishToggle = makeToggle(PageFish, 0, "Auto Fish: OFF")
local FishModeBtn = makeToggle(PageFish, 42, "Mode 1: Spam giữ giữa xanh", Color3.fromRGB(48, 95, 175), Color3.fromRGB(48, 95, 175))
local FishCastBtn = makeToggle(PageFish, 84, "Auto Cast: ON", Color3.fromRGB(42, 70, 62), Color3.fromRGB(70, 46, 52))

local function isIgnoredGui(obj)
	local cur = obj
	while cur do
		if cur.Name == "NoxassHubGui" or cur.Name == "GeminiFishHub" then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function colorDist(c1, c2)
	local dr, dg, db = c1.R - c2.R, c1.G - c2.G, c1.B - c2.B
	return math.sqrt(dr * dr + dg * dg + db * db)
end

local function looksGreen(c)
	return (c.G > 0.45 and c.G > c.R * 1.25 and c.G > c.B * 1.15) or colorDist(c, Color3.fromRGB(80, 220, 120)) < 0.35
end

local function looksBlue(c)
	return (c.B > 0.55 and c.B > c.R * 1.35) or colorDist(c, Color3.fromRGB(40, 170, 255)) < 0.32
end

local function findCastButton()
	for _, gui in ipairs(PlayerGui:GetDescendants()) do
		if not isIgnoredGui(gui) and (gui:IsA("TextButton") or gui:IsA("ImageButton")) and gui.Visible then
			local n = string.lower(gui.Name)
			if string.find(n, "cast") or string.find(n, "fish") or string.find(n, "cau") or string.find(n, "reel") then
				return gui
			end
			if gui:IsA("TextButton") then
				local t = string.lower(gui.Text or "")
				if string.find(t, "câu cá") or string.find(t, "cast") or string.find(t, "fish") then
					return gui
				end
			end
		end
	end
	return nil
end

local function findFishingBars()
	local greenBar, blueBar, container = nil, nil, nil
	local bestGreenArea, bestBlueArea = 0, math.huge

	for _, gui in ipairs(PlayerGui:GetDescendants()) do
		if not isIgnoredGui(gui) and gui:IsA("GuiObject") and gui.Visible then
			local size = gui.AbsoluteSize
			local area = size.X * size.Y
			if area > 20 then
				local bg = gui.BackgroundColor3
				local nameLower = string.lower(gui.Name)

				local isGreen = looksGreen(bg) or string.find(nameLower, "green") or string.find(nameLower, "safe") or string.find(nameLower, "zone") or string.find(nameLower, "target")
				local isBlue = looksBlue(bg) or string.find(nameLower, "blue") or string.find(nameLower, "pointer") or string.find(nameLower, "cursor") or string.find(nameLower, "bar")

				if gui:IsA("ImageLabel") or gui:IsA("ImageButton") then
					local ic = gui.ImageColor3
					if looksGreen(ic) then isGreen = true end
					if looksBlue(ic) then isBlue = true end
				end

				if isGreen and not isBlue then
					if area > bestGreenArea then
						bestGreenArea = area
						greenBar = gui
						if gui.Parent and gui.Parent:IsA("GuiObject") then container = gui.Parent end
					end
				elseif isBlue and size.X > 0 and size.Y > 0 and area < bestBlueArea then
					bestBlueArea = area
					blueBar = gui
				end
			end
		end
	end

	if container == nil and greenBar and greenBar.Parent and greenBar.Parent:IsA("GuiObject") then
		container = greenBar.Parent
	end
	return greenBar, blueBar, container
end

local isHolding = false
local lastSpamTick = 0
local lastCastTick = 0
local prevError = 0

local function setHoldState(state)
	if state == isHolding then return end
	isHolding = state
	local btn = findCastButton()
	if btn then
		pcall(function()
			for _, conn in ipairs(getconnections and getconnections(state and btn.MouseButton1Down or btn.MouseButton1Up) or {}) do
				conn:Fire()
			end
		end)
		if state then pcall(function() firesignal(btn.MouseButton1Down) end) else pcall(function() firesignal(btn.MouseButton1Up) end) end
	end
	if VirtualInputManager then
		local pos = Vector2.new(800, 420)
		if btn then
			pos = btn.AbsolutePosition + (btn.AbsoluteSize * 0.5) + GuiService:GetGuiInset()
		end
		pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, state, game, 1) end)
	end
end

local function tapCastButton()
	local btn = findCastButton()
	if btn then
		pcall(function()
			if firesignal then
				firesignal(btn.Activated)
				firesignal(btn.MouseButton1Click)
			end
		end)
	end
	setHoldState(true)
	task.delay(0.05, function() setHoldState(false) end)
end

local function lockBlueIntoGreen(greenBar, blueBar)
	if not greenBar or not blueBar then return end
	local parent = blueBar.Parent
	if not parent or not parent:IsA("GuiObject") then return end
	local pPos, pSize = parent.AbsolutePosition, parent.AbsoluteSize
	if pSize.X <= 0 or pSize.Y <= 0 then return end

	local gPos, gSize = greenBar.AbsolutePosition, greenBar.AbsoluteSize
	local gCenterX = gPos.X + gSize.X * 0.5
	local gCenterY = gPos.Y + gSize.Y * 0.5
	local isHorizontal = gSize.X >= gSize.Y

	local anchor = blueBar.AnchorPoint
	local desiredAbsX = gCenterX - (blueBar.AbsoluteSize.X * (0.5 - anchor.X))
	local desiredAbsY = gCenterY - (blueBar.AbsoluteSize.Y * (0.5 - anchor.Y))

	local curPos = blueBar.Position
	local targetScaleX = isHorizontal and math.clamp((desiredAbsX - pPos.X) / pSize.X, 0, 1) or curPos.X.Scale
	local targetScaleY = (not isHorizontal) and math.clamp((desiredAbsY - pPos.Y) / pSize.Y, 0, 1) or curPos.Y.Scale

	local s = math.clamp(HubConfig.FishLockSmoothness, 0.05, 1)
	blueBar.Position = UDim2.new(curPos.X.Scale + (targetScaleX - curPos.X.Scale) * s, 0, curPos.Y.Scale + (targetScaleY - curPos.Y.Scale) * s, 0)
end

FishToggle.MouseButton1Click:Connect(function()
	HubConfig.FishEnabled = not HubConfig.FishEnabled
	FishToggle.Text = HubConfig.FishEnabled and "Auto Fish: ON" or "Auto Fish: OFF"
	FishToggle.BackgroundColor3 = HubConfig.FishEnabled and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
	if not HubConfig.FishEnabled then setHoldState(false) end
end)

FishModeBtn.MouseButton1Click:Connect(function()
	if HubConfig.FishMode == 1 then
		HubConfig.FishMode = 2
		FishModeBtn.Text = "Mode 2: Cố định xanh vào lá"
		FishModeBtn.BackgroundColor3 = Color3.fromRGB(120, 75, 200)
	else
		HubConfig.FishMode = 1
		FishModeBtn.Text = "Mode 1: Spam giữ giữa xanh"
		FishModeBtn.BackgroundColor3 = Color3.fromRGB(48, 95, 175)
	end
end)

FishCastBtn.MouseButton1Click:Connect(function()
	HubConfig.FishAutoCast = not HubConfig.FishAutoCast
	FishCastBtn.Text = HubConfig.FishAutoCast and "Auto Cast: ON" or "Auto Cast: OFF"
end)

-- ==================== CHUYỂN TAB ====================
local function selectTab(name)
	HubConfig.ActiveTab = name
	PageAim.Visible = (name == "Aimbot")
	PageFtap.Visible = (name == "FTAP")
	PageFish.Visible = (name == "HeavyFish")

	TabAim.BackgroundColor3 = (name == "Aimbot") and Color3.fromRGB(220, 80, 135) or Color3.fromRGB(38, 42, 60)
	TabFtap.BackgroundColor3 = (name == "FTAP") and Color3.fromRGB(220, 80, 135) or Color3.fromRGB(38, 42, 60)
	TabFish.BackgroundColor3 = (name == "HeavyFish") and Color3.fromRGB(220, 80, 135) or Color3.fromRGB(38, 42, 60)
end

TabAim.MouseButton1Click:Connect(function() selectTab("Aimbot") end)
TabFtap.MouseButton1Click:Connect(function() selectTab("FTAP") end)
TabFish.MouseButton1Click:Connect(function() selectTab("HeavyFish") end)
selectTab(HubConfig.ActiveTab)

-- ==================== VÒNG LẶP CHÍNH ====================
local lastDt = os.clock()
local lastFtapTick = 0

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local dt = math.clamp(now - lastDt, 0.001, 0.1)
	lastDt = now
	Camera = Workspace.CurrentCamera

	-- Aimbot
	if FovCircle and Camera then
		FovCircle.Visible = HubConfig.AimEnabled
		FovCircle.Radius = HubConfig.AimFOV
		FovCircle.Position = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	end
	if HubConfig.AimEnabled and Camera then
		local target = getClosestTarget()
		if target then
			local curCF = Camera.CFrame
			local goalCF = CFrame.lookAt(curCF.Position, target.Position)
			Camera.CFrame = curCF:Lerp(goalCF, math.clamp(HubConfig.AimSmooth, 0.02, 1))
		end
	end

	-- FTAP
	if HubConfig.FtapAutoGrab and (now - lastFtapTick) >= 0.35 then
		lastFtapTick = now
		flingNearbyParts()
	end

	-- Heavy Fish
	if HubConfig.FishEnabled then
		local greenBar, blueBar, container = findFishingBars()
		if not greenBar or not blueBar then
			if isHolding then setHoldState(false) end
			if HubConfig.FishAutoCast and (now - lastCastTick) > 1.4 then
				lastCastTick = now
				tapCastButton()
			end
		elseif HubConfig.FishMode == 2 then
			lockBlueIntoGreen(greenBar, blueBar)
			if (now - lastSpamTick) >= (HubConfig.FishSpamInterval * 2.5) then
				lastSpamTick = now
				setHoldState(true)
				task.delay(0.03, function()
					if HubConfig.FishEnabled and HubConfig.FishMode == 2 then setHoldState(false) end
				end)
			end
		else
			local gPos, gSize = greenBar.AbsolutePosition, greenBar.AbsoluteSize
			local bPos, bSize = blueBar.AbsolutePosition, blueBar.AbsoluteSize
			local horizontal = gSize.X >= gSize.Y
			local gCenter = horizontal and (gPos.X + gSize.X * 0.5) or (gPos.Y + gSize.Y * 0.5)
			local bCenter = horizontal and (bPos.X + bSize.X * 0.5) or (bPos.Y + bSize.Y * 0.5)
			local span = math.max(1, horizontal and (container and container.AbsoluteSize.X or gSize.X * 3) or (container and container.AbsoluteSize.Y or gSize.Y * 3))

			local errorNorm = (gCenter - bCenter) / span
			local derivative = (errorNorm - prevError) / dt
			prevError = errorNorm
			local command = (errorNorm * HubConfig.FishKp) + (derivative * HubConfig.FishKd)

			if math.abs(errorNorm) <= HubConfig.FishDeadzone and math.abs(derivative) < 0.15 then
				if (now - lastSpamTick) >= HubConfig.FishSpamInterval then
					lastSpamTick = now
					setHoldState(not isHolding)
				end
			elseif command > 0.02 then
				setHoldState(true)
				if (now - lastSpamTick) >= (HubConfig.FishSpamInterval * 0.6) then
					lastSpamTick = now
					task.delay(0.035, function()
						if HubConfig.FishEnabled and HubConfig.FishMode == 1 then setHoldState(false) end
					end)
				end
			else
				setHoldState(false)
			end
		end
	elseif isHolding then
		setHoldState(false)
	end
end)
