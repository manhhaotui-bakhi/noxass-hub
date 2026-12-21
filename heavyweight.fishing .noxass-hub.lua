-- Noxass Hub (3 Scripts + Triangle Launchers + Full Close + Hold Cast -> Wait Bar -> Soft Spam + FOV Fix)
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
	MenuOpen = true,
	ActiveScript = nil, -- nil | "Aimbot" | "FTAP" | "HeavyFish"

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

	-- Heavy Fish (Giữ quăng cần -> Đợi hiện thanh -> Mới spam từ từ giữ vùng xanh lá)
	FishMode = 1, -- 1: Spam từ từ giữ giữa xanh | 2: Cố định xanh vào lá
	FishEnabled = false,
	FishAutoCast = true,
	FishCastHoldTime = 0.68, -- Giữ để quăng cần
	FishCastCooldown = 1.1, -- Thời gian chờ trước khi quăng lại nếu chưa có thanh
	FishSpamInterval = 0.14, -- Spam từ từ (giây) để không vọt qua vùng đỏ
	FishSpamHoldTime = 0.055, -- Nhịp giữ ngắn khi spam
	FishDeadzone = 0.04,
	FishKp = 1.15,
	FishKd = 0.45,
	FishLockSmoothness = 1.0,
	FishLoopDelay = 0.04,
}

-- Dọn UI cũ nếu re-execute
for _, name in ipairs({ "NoxassHubGui", "NoxassMiniGui", "GeminiFishHub" }) do
	local old = PlayerGui:FindFirstChild(name)
	if old then old:Destroy() end
end

-- ==================== LOGIC DÙNG CHUNG ====================
local FovCircle = Drawing and Drawing.new("Circle") or nil
if FovCircle then
	FovCircle.Thickness = 1.5
	FovCircle.NumSides = 48
	FovCircle.Filled = false
	FovCircle.Color = Color3.fromRGB(255, 170, 220)
	FovCircle.Visible = false
end

local function setFovVisible(v)
	if FovCircle then
		pcall(function() FovCircle.Visible = v end)
	end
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

local function isIgnoredGui(obj)
	local cur = obj
	while cur do
		if cur.Name == "NoxassHubGui" or cur.Name == "NoxassMiniGui" or cur.Name == "GeminiFishHub" then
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

local cachedCastBtn = nil
local cachedGreenBar = nil
local cachedBlueBar = nil
local cachedContainer = nil
local lastScanTick = 0

local function findCastButton(force)
	if not force and cachedCastBtn and cachedCastBtn.Parent and cachedCastBtn.Visible then
		return cachedCastBtn
	end
	local bestBtn, bestScore = nil, -1
	for _, gui in ipairs(PlayerGui:GetDescendants()) do
		if not isIgnoredGui(gui) and (gui:IsA("TextButton") or gui:IsA("ImageButton")) and gui.Visible then
			local n = string.lower(gui.Name)
			local t = gui:IsA("TextButton") and string.lower(gui.Text or "") or ""
			local score = 0
			if string.find(n, "cast") or string.find(n, "fish") or string.find(n, "cau") or string.find(n, "reel") then
				score += 5
			end
			if string.find(t, "câu cá") or string.find(t, "cast") or string.find(t, "fish") then
				score += 5
			end
			-- Ưu tiên nút nằm nửa bên phải màn hình (như nút câu cá trên mobile)
			local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
			if gui.AbsolutePosition.X > vp.X * 0.65 and gui.AbsoluteSize.X >= 45 then
				score += 3
			end
			if score > bestScore then
				bestScore = score
				bestBtn = gui
			end
		end
	end
	cachedCastBtn = (bestScore >= 3) and bestBtn or nil
	return cachedCastBtn
end

local function findFishingBars(now, force)
	if not force and (now - lastScanTick) < 0.45 then
		if cachedGreenBar and cachedBlueBar and cachedGreenBar.Parent and cachedBlueBar.Parent and cachedGreenBar.Visible and cachedBlueBar.Visible then
			return cachedGreenBar, cachedBlueBar, cachedContainer
		end
	end
	lastScanTick = now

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
	cachedGreenBar, cachedBlueBar, cachedContainer = greenBar, blueBar, container
	return greenBar, blueBar, container
end

local isHolding = false
local isCasting = false
local lastSpamTick = 0
local lastCastTick = 0
local prevError = 0
local holdToken = 0

local function getCastScreenPos(btn)
	local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
	if btn and btn.AbsoluteSize.X > 0 and btn.AbsoluteSize.Y > 0 then
		return btn.AbsolutePosition + (btn.AbsoluteSize * 0.5) + GuiService:GetGuiInset()
	end
	return Vector2.new(vp.X * 0.88, vp.Y * 0.42)
end

local function setHoldState(state)
	if state == isHolding then return end
	isHolding = state
	local btn = findCastButton(false)
	if btn then
		pcall(function()
			if state then
				if firesignal then firesignal(btn.MouseButton1Down) end
			else
				if firesignal then firesignal(btn.MouseButton1Up) end
			end
		end)
	end
	if VirtualInputManager then
		local pos = getCastScreenPos(btn)
		pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, state, game, 1) end)
	end
end

local function resetFishState()
	holdToken += 1
	prevError = 0
	lastSpamTick = 0
	lastCastTick = 0
	lastScanTick = 0
	isCasting = false
	cachedCastBtn = nil
	cachedGreenBar = nil
	cachedBlueBar = nil
	cachedContainer = nil
	if isHolding then
		isHolding = false
		local btn = findCastButton(true)
		if btn then
			pcall(function() if firesignal then firesignal(btn.MouseButton1Up) end end)
		end
		if VirtualInputManager then
			local pos = getCastScreenPos(btn)
			pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1) end)
		end
	end
end

local function scheduleRelease(delaySec, modeCheck)
	holdToken += 1
	local token = holdToken
	task.delay(delaySec, function()
		if token == holdToken and HubConfig.FishEnabled and (not modeCheck or HubConfig.FishMode == modeCheck) then
			setHoldState(false)
		end
	end)
end

-- Pha 1: Giữ nút câu để quăng cần -> thả ra chờ hiện thanh máu / thanh xanh lá
local function holdToCastRod()
	if isCasting then return end
	isCasting = true
	holdToken += 1
	local token = holdToken

	local btn = findCastButton(true)
	local pos = getCastScreenPos(btn)
	if btn then
		pcall(function() if firesignal then firesignal(btn.MouseButton1Down) end end)
	end
	if VirtualInputManager then
		pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1) end)
	end
	isHolding = true

	task.delay(HubConfig.FishCastHoldTime, function()
		if token == holdToken then
			isHolding = false
			if VirtualInputManager then
				pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1) end)
			end
			if btn then
				pcall(function()
					if firesignal then
						firesignal(btn.MouseButton1Up)
						firesignal(btn.Activated)
						firesignal(btn.MouseButton1Click)
					end
				end)
			end
		end
		isCasting = false
	end)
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

-- ==================== MENU TỔNG (3 SCRIPT + TAM GIÁC ▶ + TẮT HẲN) ====================
local HubGui = Instance.new("ScreenGui")
HubGui.Name = "NoxassHubGui"
HubGui.ResetOnSpawn = false
HubGui.Parent = PlayerGui

local HubFrame = Instance.new("Frame")
HubFrame.Size = UDim2.new(0, 275, 0, 200)
HubFrame.Position = UDim2.new(0, 16, 0.28, 0)
HubFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 32)
HubFrame.BorderSizePixel = 0
HubFrame.Active = true
HubFrame.Draggable = true
HubFrame.Parent = HubGui
Instance.new("UICorner", HubFrame).CornerRadius = UDim.new(0, 12)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -54, 0, 34)
Title.Position = UDim2.new(0, 12, 0, 4)
Title.BackgroundTransparency = 1
Title.Text = "🎀 Noxass Hub"
Title.TextColor3 = Color3.fromRGB(255, 205, 235)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = HubFrame

local CloseMenuBtn = Instance.new("TextButton")
CloseMenuBtn.Size = UDim2.new(0, 32, 0, 30)
CloseMenuBtn.Position = UDim2.new(1, -40, 0, 6)
CloseMenuBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 95)
CloseMenuBtn.Text = "✕"
CloseMenuBtn.TextColor3 = Color3.new(1, 1, 1)
CloseMenuBtn.Font = Enum.Font.GothamBold
CloseMenuBtn.TextSize = 14
CloseMenuBtn.Parent = HubFrame
Instance.new("UICorner", CloseMenuBtn).CornerRadius = UDim.new(0, 8)

-- UI mini riêng của script đang bật (chỉ hiện sau khi bấm ▶)
local MiniGui = Instance.new("ScreenGui")
MiniGui.Name = "NoxassMiniGui"
MiniGui.ResetOnSpawn = false
MiniGui.Enabled = false
MiniGui.Parent = PlayerGui

local MiniFrame = Instance.new("Frame")
MiniFrame.Size = UDim2.new(0, 250, 0, 134)
MiniFrame.Position = UDim2.new(0, 16, 0.34, 0)
MiniFrame.BackgroundColor3 = Color3.fromRGB(22, 24, 36)
MiniFrame.BorderSizePixel = 0
MiniFrame.Active = true
MiniFrame.Draggable = true
MiniFrame.Parent = MiniGui
Instance.new("UICorner", MiniFrame).CornerRadius = UDim.new(0, 12)

local MiniTitle = Instance.new("TextLabel")
MiniTitle.Size = UDim2.new(1, -106, 0, 28)
MiniTitle.Position = UDim2.new(0, 10, 0, 4)
MiniTitle.BackgroundTransparency = 1
MiniTitle.Text = "Script"
MiniTitle.TextColor3 = Color3.fromRGB(255, 210, 235)
MiniTitle.Font = Enum.Font.GothamBold
MiniTitle.TextSize = 13
MiniTitle.TextXAlignment = Enum.TextXAlignment.Left
MiniTitle.Parent = MiniFrame

local MiniMenuBtn = Instance.new("TextButton")
MiniMenuBtn.Size = UDim2.new(0, 62, 0, 24)
MiniMenuBtn.Position = UDim2.new(1, -98, 0, 6)
MiniMenuBtn.BackgroundColor3 = Color3.fromRGB(115, 75, 195)
MiniMenuBtn.Text = "☰ Menu"
MiniMenuBtn.TextColor3 = Color3.new(1, 1, 1)
MiniMenuBtn.Font = Enum.Font.GothamBold
MiniMenuBtn.TextSize = 11
MiniMenuBtn.Parent = MiniFrame
Instance.new("UICorner", MiniMenuBtn).CornerRadius = UDim.new(0, 6)

local MiniCloseBtn = Instance.new("TextButton")
MiniCloseBtn.Size = UDim2.new(0, 26, 0, 24)
MiniCloseBtn.Position = UDim2.new(1, -32, 0, 6)
MiniCloseBtn.BackgroundColor3 = Color3.fromRGB(190, 55, 95)
MiniCloseBtn.Text = "✕"
MiniCloseBtn.TextColor3 = Color3.new(1, 1, 1)
MiniCloseBtn.Font = Enum.Font.GothamBold
MiniCloseBtn.TextSize = 12
MiniCloseBtn.Parent = MiniFrame
Instance.new("UICorner", MiniCloseBtn).CornerRadius = UDim.new(0, 6)

local MiniAction1 = Instance.new("TextButton")
MiniAction1.Size = UDim2.new(1, -20, 0, 34)
MiniAction1.Position = UDim2.new(0, 10, 0, 38)
MiniAction1.BackgroundColor3 = Color3.fromRGB(45, 175, 105)
MiniAction1.Text = "Toggle"
MiniAction1.TextColor3 = Color3.new(1, 1, 1)
MiniAction1.Font = Enum.Font.GothamBold
MiniAction1.TextSize = 12
MiniAction1.Parent = MiniFrame
Instance.new("UICorner", MiniAction1).CornerRadius = UDim.new(0, 8)

local MiniAction2 = Instance.new("TextButton")
MiniAction2.Size = UDim2.new(1, -20, 0, 30)
MiniAction2.Position = UDim2.new(0, 10, 0, 78)
MiniAction2.BackgroundColor3 = Color3.fromRGB(55, 85, 165)
MiniAction2.Text = "Option"
MiniAction2.TextColor3 = Color3.new(1, 1, 1)
MiniAction2.Font = Enum.Font.GothamBold
MiniAction2.TextSize = 11
MiniAction2.Parent = MiniFrame
Instance.new("UICorner", MiniAction2).CornerRadius = UDim.new(0, 8)

local function refreshMiniUI()
	local s = HubConfig.ActiveScript
	if not s then
		MiniGui.Enabled = false
		return
	end
	MiniGui.Enabled = true

	if s == "Aimbot" then
		MiniTitle.Text = "🎯 Aimbot"
		MiniAction1.Text = HubConfig.AimEnabled and "Aimbot: ON" or "Aimbot: OFF"
		MiniAction1.BackgroundColor3 = HubConfig.AimEnabled and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
		MiniAction2.Text = HubConfig.TeamCheck and "Team Check: ON" or "Team Check: OFF"
		MiniAction2.BackgroundColor3 = Color3.fromRGB(55, 85, 165)
	elseif s == "FTAP" then
		MiniTitle.Text = "💥 FTAP"
		MiniAction1.Text = HubConfig.FtapAutoGrab and "Auto Fling: ON" or "Auto Fling: OFF"
		MiniAction1.BackgroundColor3 = HubConfig.FtapAutoGrab and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
		MiniAction2.Text = "Xung kích 1 lần (Aura)"
		MiniAction2.BackgroundColor3 = Color3.fromRGB(60, 110, 195)
	elseif s == "HeavyFish" then
		MiniTitle.Text = "🎣 Heavy Fish"
		MiniAction1.Text = HubConfig.FishEnabled and "Auto Fish: ON" or "Auto Fish: OFF"
		MiniAction1.BackgroundColor3 = HubConfig.FishEnabled and Color3.fromRGB(45, 175, 105) or Color3.fromRGB(185, 60, 105)
		MiniAction2.Text = (HubConfig.FishMode == 1) and "Mode 1: Spam giữ xanh" or "Mode 2: Cố định xanh"
		MiniAction2.BackgroundColor3 = (HubConfig.FishMode == 1) and Color3.fromRGB(48, 95, 175) or Color3.fromRGB(120, 75, 200)
	end
end

local function launchScriptFromMenu(scriptKey)
	HubConfig.AimEnabled = false
	HubConfig.FtapAutoGrab = false
	HubConfig.FishEnabled = false
	resetFishState()
	setFovVisible(false)

	HubConfig.ActiveScript = scriptKey
	if scriptKey == "Aimbot" then
		HubConfig.AimEnabled = true
	elseif scriptKey == "FTAP" then
		HubConfig.FtapAutoGrab = true
	elseif scriptKey == "HeavyFish" then
		HubConfig.FishEnabled = false
		setFovVisible(false)
	end

	HubConfig.MenuOpen = false
	HubGui.Enabled = false
	refreshMiniUI()
end

local function makeScriptRow(labelText, yPos, scriptKey)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -24, 0, 40)
	row.Position = UDim2.new(0, 12, 0, yPos)
	row.BackgroundColor3 = Color3.fromRGB(32, 36, 52)
	row.BorderSizePixel = 0
	row.Parent = HubFrame
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -54, 1, 0)
	lbl.Position = UDim2.new(0, 12, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = row

	local triBtn = Instance.new("TextButton")
	triBtn.Size = UDim2.new(0, 38, 0, 30)
	triBtn.Position = UDim2.new(1, -44, 0.5, -15)
	triBtn.BackgroundColor3 = Color3.fromRGB(225, 80, 135)
	triBtn.Text = "▶"
	triBtn.TextColor3 = Color3.new(1, 1, 1)
	triBtn.Font = Enum.Font.GothamBold
	triBtn.TextSize = 14
	triBtn.Parent = row
	Instance.new("UICorner", triBtn).CornerRadius = UDim.new(0, 7)

	triBtn.MouseButton1Click:Connect(function()
		launchScriptFromMenu(scriptKey)
	end)
end

makeScriptRow("🎯 Aimbot Script", 48, "Aimbot")
makeScriptRow("💥 FTAP Script", 96, "FTAP")
makeScriptRow("🎣 Heavy Fish Script", 144, "HeavyFish")

MiniMenuBtn.MouseButton1Click:Connect(function()
	resetFishState()
	HubConfig.MenuOpen = true
	HubGui.Enabled = true
	MiniGui.Enabled = false
end)

CloseMenuBtn.MouseButton1Click:Connect(function()
	HubConfig.MenuOpen = false
	HubConfig.ActiveScript = nil
	HubConfig.AimEnabled = false
	HubConfig.FtapAutoGrab = false
	HubConfig.FishEnabled = false
	resetFishState()
	setFovVisible(false)
	HubGui:Destroy()
	MiniGui:Destroy()
end)

MiniCloseBtn.MouseButton1Click:Connect(function()
	HubConfig.ActiveScript = nil
	HubConfig.AimEnabled = false
	HubConfig.FtapAutoGrab = false
	HubConfig.FishEnabled = false
	resetFishState()
	setFovVisible(false)
	MiniGui.Enabled = false
end)

MiniAction1.MouseButton1Click:Connect(function()
	local s = HubConfig.ActiveScript
	if s == "Aimbot" then
		HubConfig.AimEnabled = not HubConfig.AimEnabled
	elseif s == "FTAP" then
		HubConfig.FtapAutoGrab = not HubConfig.FtapAutoGrab
	elseif s == "HeavyFish" then
		HubConfig.FishEnabled = not HubConfig.FishEnabled
		resetFishState()
		-- Bật Auto Fish thì giữ quăng cần ngay lập tức (không chờ cooldown đầu)
		if HubConfig.FishEnabled and HubConfig.FishAutoCast then
			lastCastTick = os.clock()
			holdToCastRod()
		end
	end
	refreshMiniUI()
end)

MiniAction2.MouseButton1Click:Connect(function()
	local s = HubConfig.ActiveScript
	if s == "Aimbot" then
		HubConfig.TeamCheck = not HubConfig.TeamCheck
	elseif s == "FTAP" then
		flingNearbyParts()
	elseif s == "HeavyFish" then
		HubConfig.FishMode = (HubConfig.FishMode == 1) and 2 or 1
		resetFishState()
	end
	refreshMiniUI()
end)

-- ==================== VÒNG LẶP CHÍNH ====================
local lastDt = os.clock()
local lastFtapTick = 0
local alive = true

HubGui.Destroying:Connect(function()
	alive = false
end)

RunService.RenderStepped:Connect(function()
	if not alive then return end
	Camera = Workspace.CurrentCamera

	if HubConfig.ActiveScript == "Aimbot" and HubConfig.AimEnabled and Camera then
		setFovVisible(true)
		if FovCircle then
			FovCircle.Radius = HubConfig.AimFOV
			FovCircle.Position = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
		end
		local target = getClosestTarget()
		if target then
			local curCF = Camera.CFrame
			local goalCF = CFrame.lookAt(curCF.Position, target.Position)
			Camera.CFrame = curCF:Lerp(goalCF, math.clamp(HubConfig.AimSmooth, 0.02, 1))
		end
	else
		setFovVisible(false)
	end

	if HubConfig.FishEnabled and HubConfig.FishMode == 2 then
		local greenBar, blueBar = findFishingBars(os.clock(), false)
		if greenBar and blueBar then
			lockBlueIntoGreen(greenBar, blueBar)
		end
	end
end)

task.spawn(function()
	while alive do
		local now = os.clock()
		local dt = math.clamp(now - lastDt, 0.001, 0.25)
		lastDt = now

		if HubConfig.FtapAutoGrab and (now - lastFtapTick) >= 0.45 then
			lastFtapTick = now
			flingNearbyParts()
		end

		if HubConfig.FishEnabled then
			local greenBar, blueBar, container = findFishingBars(now, false)
			if not greenBar or not blueBar then
				-- Chưa hiện thanh máu/thanh xanh lá: giữ quăng cần -> thả -> chờ cá cắn (không spam)
				if isHolding and not isCasting then setHoldState(false) end
				if HubConfig.FishAutoCast and (not isCasting) and (now - lastCastTick) >= HubConfig.FishCastCooldown then
					lastCastTick = now
					holdToCastRod()
				end
			elseif HubConfig.FishMode == 2 then
				if (now - lastSpamTick) >= (HubConfig.FishSpamInterval * 2.2) then
					lastSpamTick = now
					setHoldState(true)
					scheduleRelease(0.03, 2)
				end
			else
				-- Đã hiện thanh: spam từ từ giữ xanh dương trong vùng xanh lá, tránh vùng đỏ
				local gPos, gSize = greenBar.AbsolutePosition, greenBar.AbsoluteSize
				local bPos, bSize = blueBar.AbsolutePosition, blueBar.AbsoluteSize
				local horizontal = gSize.X >= gSize.Y

				local gStart = horizontal and gPos.X or gPos.Y
				local gEnd = gStart + (horizontal and gSize.X or gSize.Y)
				local gCenter = (gStart + gEnd) * 0.5
				local bCenter = horizontal and (bPos.X + bSize.X * 0.5) or (bPos.Y + bSize.Y * 0.5)
				local span = math.max(1, horizontal and (container and container.AbsoluteSize.X or gSize.X * 3) or (container and container.AbsoluteSize.Y or gSize.Y * 3))

				local nearTopEdge = (horizontal and (bCenter > gEnd - gSize.X * 0.22)) or ((not horizontal) and (bCenter < gStart + gSize.Y * 0.22))

				local errorNorm = (gCenter - bCenter) / span
				local derivative = (errorNorm - prevError) / dt
				prevError = errorNorm
				local command = (errorNorm * HubConfig.FishKp) + (derivative * HubConfig.FishKd)

				if nearTopEdge then
					setHoldState(false)
				elseif math.abs(errorNorm) <= HubConfig.FishDeadzone and math.abs(derivative) < 0.12 then
					if (now - lastSpamTick) >= HubConfig.FishSpamInterval then
						lastSpamTick = now
						setHoldState(true)
						scheduleRelease(HubConfig.FishSpamHoldTime * 0.7, 1)
					end
				elseif command > 0.03 then
					if (now - lastSpamTick) >= HubConfig.FishSpamInterval then
						lastSpamTick = now
						setHoldState(true)
						scheduleRelease(HubConfig.FishSpamHoldTime, 1)
					end
				else
					setHoldState(false)
				end
			end
		elseif isHolding and not isCasting then
			setHoldState(false)
		end

		task.wait(HubConfig.FishLoopDelay)
	end
end)
