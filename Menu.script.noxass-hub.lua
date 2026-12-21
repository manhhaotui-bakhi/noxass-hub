-- Noxass Hub (Classic Dark-Gray Scrollable Square Menu + Instant No-Anim Toggle + Full Close)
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

	-- Heavy Fish (Giữ 1.5s để quăng cần -> Đợi hiện thanh -> Mới spam từ từ giữ vùng xanh lá)
	FishMode = 1, -- 1: Spam từ từ giữ giữa xanh | 2: Cố định xanh vào lá
	FishEnabled = false,
	FishAutoCast = true,
	FishCastHoldTime = 1.5, -- Giữ 1.5s để quăng cần
	FishCastCooldown = 1.8, -- Thời gian chờ trước khi quăng lại nếu chưa có thanh
	FishSpamInterval = 0.14, -- Spam từ từ (giây) để không vọt qua vùng đỏ
	FishSpamHoldTime = 0.055, -- Nhịp giữ ngắn khi spam
	FishDeadzone = 0.04,
	FishKp = 1.15,
	FishKd = 0.45,
	FishLockSmoothness = 1.0,
	FishLoopDelay = 0.08, -- Giảm lag rõ rệt trên mobile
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
	local vp = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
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
	if not force and (now - lastScanTick) < 1.0 then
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

local function releaseInputFast(btn)
	local pos = getCastScreenPos(btn)
	if VirtualInputManager then
		pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1) end)
	end
	if btn and firesignal then
		pcall(function() firesignal(btn.MouseButton1Up) end)
	end
end

local function setHoldState(state)
	if state == isHolding then return end
	isHolding = state
	local btn = cachedCastBtn
	if state then
		if VirtualInputManager then
			local pos = getCastScreenPos(btn)
			pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1) end)
		end
		if btn and firesignal then
			pcall(function() firesignal(btn.MouseButton1Down) end)
		end
	else
		releaseInputFast(btn)
	end
end

local function resetFishState()
	holdToken += 1
	prevError = 0
	lastSpamTick = 0
	lastCastTick = 0
	lastScanTick = 0
	isCasting = false
	if isHolding then
		isHolding = false
		releaseInputFast(cachedCastBtn)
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

-- Pha 1: Giữ nút câu 1.5s để quăng cần -> thả ra chờ hiện thanh máu / thanh xanh lá
local function holdToCastRod()
	if isCasting then return end
	isCasting = true
	holdToken += 1
	local token = holdToken

	task.spawn(function()
		local btn = findCastButton(false)
		local pos = getCastScreenPos(btn)
		if VirtualInputManager then
			pcall(function() VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1) end)
		end
		if btn and firesignal then
			pcall(function() firesignal(btn.MouseButton1Down) end)
		end
		isHolding = true

		task.wait(HubConfig.FishCastHoldTime)

		if token == holdToken then
			isHolding = false
			releaseInputFast(btn)
			if btn and firesignal then
				pcall(function()
					firesignal(btn.Activated)
					firesignal(btn.MouseButton1Click)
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

-- ==================== MENU CŨ: ĐEN XÁM, Ô VUÔNG TO, CÓ THỂ VUỐT, KHÔNG ANIMATION ====================
local HubGui = Instance.new("ScreenGui")
HubGui.Name = "NoxassHubGui"
HubGui.ResetOnSpawn = false
HubGui.Parent = PlayerGui

local HubFrame = Instance.new("Frame")
HubFrame.Size = UDim2.new(0, 320, 0, 265)
HubFrame.Position = UDim2.new(0, 16, 0.22, 0)
HubFrame.BackgroundColor3 = Color3.fromRGB(36, 38, 43)
HubFrame.BorderColor3 = Color3.fromRGB(95, 100, 110)
HubFrame.BorderSizePixel = 2
HubFrame.Active = true
HubFrame.Draggable = true
HubFrame.Parent = HubGui

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 40)
TopBar.Position = UDim2.new(0, 0, 0, 0)
TopBar.BackgroundColor3 = Color3.fromRGB(26, 28, 32)
TopBar.BorderSizePixel = 0
TopBar.Parent = HubFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -56, 1, 0)
Title.Position = UDim2.new(0, 12, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "NOXASS HUB"
Title.TextColor3 = Color3.fromRGB(235, 238, 242)
Title.Font = Enum.Font.Code
Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local CloseMenuBtn = Instance.new("TextButton")
CloseMenuBtn.Size = UDim2.new(0, 40, 1, 0)
CloseMenuBtn.Position = UDim2.new(1, -40, 0, 0)
CloseMenuBtn.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
CloseMenuBtn.BorderSizePixel = 0
CloseMenuBtn.Text = "X"
CloseMenuBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseMenuBtn.Font = Enum.Font.Code
CloseMenuBtn.TextSize = 15
CloseMenuBtn.Parent = TopBar

local ScrollList = Instance.new("ScrollingFrame")
ScrollList.Size = UDim2.new(1, -16, 1, -56)
ScrollList.Position = UDim2.new(0, 8, 0, 48)
ScrollList.BackgroundColor3 = Color3.fromRGB(45, 48, 54)
ScrollList.BorderColor3 = Color3.fromRGB(80, 84, 92)
ScrollList.BorderSizePixel = 1
ScrollList.ScrollBarThickness = 6
ScrollList.CanvasSize = UDim2.new(0, 0, 0, 234)
ScrollList.Parent = HubFrame

-- UI mini riêng của script đang bật (đồng bộ phong cách đen xám, ô vuông, không animation)
local MiniGui = Instance.new("ScreenGui")
MiniGui.Name = "NoxassMiniGui"
MiniGui.ResetOnSpawn = false
MiniGui.Enabled = false
MiniGui.Parent = PlayerGui

local MiniFrame = Instance.new("Frame")
MiniFrame.Size = UDim2.new(0, 260, 0, 152)
MiniFrame.Position = UDim2.new(0, 16, 0.30, 0)
MiniFrame.BackgroundColor3 = Color3.fromRGB(36, 38, 43)
MiniFrame.BorderColor3 = Color3.fromRGB(95, 100, 110)
MiniFrame.BorderSizePixel = 2
MiniFrame.Active = true
MiniFrame.Draggable = true
MiniFrame.Parent = MiniGui

local MiniTop = Instance.new("Frame")
MiniTop.Size = UDim2.new(1, 0, 0, 34)
MiniTop.BackgroundColor3 = Color3.fromRGB(26, 28, 32)
MiniTop.BorderSizePixel = 0
MiniTop.Parent = MiniFrame

local MiniTitle = Instance.new("TextLabel")
MiniTitle.Size = UDim2.new(1, -110, 1, 0)
MiniTitle.Position = UDim2.new(0, 10, 0, 0)
MiniTitle.BackgroundTransparency = 1
MiniTitle.Text = "SCRIPT"
MiniTitle.TextColor3 = Color3.fromRGB(235, 238, 242)
MiniTitle.Font = Enum.Font.Code
MiniTitle.TextSize = 13
MiniTitle.TextXAlignment = Enum.TextXAlignment.Left
MiniTitle.Parent = MiniTop

local MiniMenuBtn = Instance.new("TextButton")
MiniMenuBtn.Size = UDim2.new(0, 62, 1, 0)
MiniMenuBtn.Position = UDim2.new(1, -98, 0, 0)
MiniMenuBtn.BackgroundColor3 = Color3.fromRGB(58, 62, 70)
MiniMenuBtn.BorderSizePixel = 0
MiniMenuBtn.Text = "MENU"
MiniMenuBtn.TextColor3 = Color3.fromRGB(235, 238, 242)
MiniMenuBtn.Font = Enum.Font.Code
MiniMenuBtn.TextSize = 12
MiniMenuBtn.Parent = MiniTop

local MiniCloseBtn = Instance.new("TextButton")
MiniCloseBtn.Size = UDim2.new(0, 34, 1, 0)
MiniCloseBtn.Position = UDim2.new(1, -34, 0, 0)
MiniCloseBtn.BackgroundColor3 = Color3.fromRGB(70, 73, 80)
MiniCloseBtn.BorderSizePixel = 0
MiniCloseBtn.Text = "X"
MiniCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MiniCloseBtn.Font = Enum.Font.Code
MiniCloseBtn.TextSize = 13
MiniCloseBtn.Parent = MiniTop

local MiniAction1 = Instance.new("TextButton")
MiniAction1.Size = UDim2.new(1, -20, 0, 42)
MiniAction1.Position = UDim2.new(0, 10, 0, 46)
MiniAction1.BackgroundColor3 = Color3.fromRGB(58, 62, 70)
MiniAction1.BorderColor3 = Color3.fromRGB(100, 105, 115)
MiniAction1.BorderSizePixel = 1
MiniAction1.Text = "Toggle"
MiniAction1.TextColor3 = Color3.fromRGB(240, 242, 245)
MiniAction1.Font = Enum.Font.Code
MiniAction1.TextSize = 13
MiniAction1.Parent = MiniFrame

local MiniAction2 = Instance.new("TextButton")
MiniAction2.Size = UDim2.new(1, -20, 0, 42)
MiniAction2.Position = UDim2.new(0, 10, 0, 98)
MiniAction2.BackgroundColor3 = Color3.fromRGB(58, 62, 70)
MiniAction2.BorderColor3 = Color3.fromRGB(100, 105, 115)
MiniAction2.BorderSizePixel = 1
MiniAction2.Text = "Option"
MiniAction2.TextColor3 = Color3.fromRGB(240, 242, 245)
MiniAction2.Font = Enum.Font.Code
MiniAction2.TextSize = 12
MiniAction2.Parent = MiniFrame

local function refreshMiniUI()
	local s = HubConfig.ActiveScript
	if not s then
		MiniGui.Enabled = false
		return
	end
	MiniGui.Enabled = true

	if s == "Aimbot" then
		MiniTitle.Text = "AIMBOT"
		MiniAction1.Text = HubConfig.AimEnabled and "[ON] Aimbot" or "[OFF] Aimbot"
		MiniAction1.BackgroundColor3 = HubConfig.AimEnabled and Color3.fromRGB(72, 92, 78) or Color3.fromRGB(58, 62, 70)
		MiniAction2.Text = HubConfig.TeamCheck and "[ON] Team Check" or "[OFF] Team Check"
	elseif s == "FTAP" then
		MiniTitle.Text = "FTAP"
		MiniAction1.Text = HubConfig.FtapAutoGrab and "[ON] Auto Fling" or "[OFF] Auto Fling"
		MiniAction1.BackgroundColor3 = HubConfig.FtapAutoGrab and Color3.fromRGB(72, 92, 78) or Color3.fromRGB(58, 62, 70)
		MiniAction2.Text = "Aura Impulse (1x)"
	elseif s == "HeavyFish" then
		MiniTitle.Text = "HEAVY FISH"
		MiniAction1.Text = HubConfig.FishEnabled and "[ON] Auto Fish" or "[OFF] Auto Fish"
		MiniAction1.BackgroundColor3 = HubConfig.FishEnabled and Color3.fromRGB(72, 92, 78) or Color3.fromRGB(58, 62, 70)
		MiniAction2.Text = (HubConfig.FishMode == 1) and "Mode 1: Spam xanh" or "Mode 2: Lock xanh"
	end
end

-- Bật ngay lập tức, không animation, tắt menu tổng luôn
local function launchScriptInstant(scriptKey)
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

-- Tạo ô vuông to có nút bấm bật ngay bên cạnh
local function makeSquareRow(labelText, yPos, scriptKey)
	local box = Instance.new("Frame")
	box.Size = UDim2.new(1, -16, 0, 64)
	box.Position = UDim2.new(0, 8, 0, yPos)
	box.BackgroundColor3 = Color3.fromRGB(56, 60, 68)
	box.BorderColor3 = Color3.fromRGB(95, 100, 110)
	box.BorderSizePixel = 1
	box.Parent = ScrollList

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -86, 1, 0)
	lbl.Position = UDim2.new(0, 10, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = labelText
	lbl.TextColor3 = Color3.fromRGB(238, 240, 245)
	lbl.Font = Enum.Font.Code
	lbl.TextSize = 14
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Parent = box

	local runBtn = Instance.new("TextButton")
	runBtn.Size = UDim2.new(0, 68, 1, -12)
	runBtn.Position = UDim2.new(1, -74, 0, 6)
	runBtn.BackgroundColor3 = Color3.fromRGB(82, 87, 98)
	runBtn.BorderColor3 = Color3.fromRGB(130, 136, 148)
	runBtn.BorderSizePixel = 1
	runBtn.Text = "RUN"
	runBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	runBtn.Font = Enum.Font.Code
	runBtn.TextSize = 14
	runBtn.Parent = box

	runBtn.MouseButton1Click:Connect(function()
		launchScriptInstant(scriptKey)
	end)
end

makeSquareRow("AIMBOT SCRIPT", 8, "Aimbot")
makeSquareRow("FTAP SCRIPT", 80, "FTAP")
makeSquareRow("HEAVY FISH SCRIPT", 152, "HeavyFish")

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

local togglingFish = false
MiniAction1.MouseButton1Click:Connect(function()
	local s = HubConfig.ActiveScript or "HeavyFish"
	HubConfig.ActiveScript = s
	if s == "Aimbot" then
		HubConfig.AimEnabled = not HubConfig.AimEnabled
	elseif s == "FTAP" then
		HubConfig.FtapAutoGrab = not HubConfig.FtapAutoGrab
	elseif s == "HeavyFish" then
		if togglingFish then return end
		togglingFish = true
		local nextState = not HubConfig.FishEnabled
		HubConfig.FishEnabled = nextState
		resetFishState()
		refreshMiniUI()
		if nextState and HubConfig.FishAutoCast then
			lastCastTick = os.clock()
			holdToCastRod()
		end
		togglingFish = false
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
