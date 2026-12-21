-- Heavyweight Fishing - Auto Fish Helper (Mode 1: Spam/PD Keep Center | Mode 2: Lock In Green)
-- Dán thay toàn bộ script cũ (không rút gọn)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- ==================== CẤU HÌNH ====================
local Config = {
	Mode = 1, -- 1: Spam/PD giữ giữa vùng xanh lá | 2: Cố định thanh xanh dương ở vùng xanh lá
	Enabled = false,
	AutoCast = true,
	SpamInterval = 0.045, -- Giây giữa các nhịp spam/hold
	Deadzone = 0.03, -- Sai số cho phép quanh tâm (0.0 -> 1.0)
	Kp = 1.6,
	Kd = 0.35,
	LockSmoothness = 1.0, -- 1.0 = khóa cứng ngay tâm
	DebugLog = false,
}

-- ==================== TÌM UI TỰ ĐỘNG ====================
local function isDescendantOfIgnored(obj)
	local cur = obj
	while cur do
		if cur.Name == "GeminiFishHub" then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function colorDist(c1, c2)
	local dr = c1.R - c2.R
	local dg = c1.G - c2.G
	local db = c1.B - c2.B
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
		if not isDescendantOfIgnored(gui) and (gui:IsA("TextButton") or gui:IsA("ImageButton")) and gui.Visible then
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
		if not isDescendantOfIgnored(gui) and gui:IsA("GuiObject") and gui.Visible then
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
						if gui.Parent and gui.Parent:IsA("GuiObject") then
							container = gui.Parent
						end
					end
				elseif isBlue then
					if size.X > 0 and size.Y > 0 and area < bestBlueArea then
						bestBlueArea = area
						blueBar = gui
					end
				end
			end
		end
	end

	-- Fallback theo tên phổ biến nếu màu bị gradient
	if not greenBar or not blueBar then
		for _, gui in ipairs(PlayerGui:GetDescendants()) do
			if not isDescendantOfIgnored(gui) and gui:IsA("GuiObject") and gui.Visible then
				local n = string.lower(gui.Name)
				if not greenBar and (string.find(n, "green") or string.find(n, "hitbox") or string.find(n, "area")) then
					greenBar = gui
				end
				if not blueBar and (string.find(n, "blue") or string.find(n, "indicator") or string.find(n, "bobber")) then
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

-- ==================== ĐIỀU KHIỂN NÚT CÂU ====================
local isHolding = false
local lastSpamTick = 0
local lastCastTick = 0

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
		if state then
			pcall(function() firesignal(btn.MouseButton1Down) end)
		else
			pcall(function() firesignal(btn.MouseButton1Up) end)
		end
	end

	if VirtualInputManager then
		local pos = Vector2.new(800, 420)
		if btn then
			local inset = GuiService:GetGuiInset()
			pos = btn.AbsolutePosition + (btn.AbsoluteSize * 0.5) + inset
		end
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(pos.X, pos.Y, 0, state, game, 1)
		end)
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
	task.delay(0.05, function()
		setHoldState(false)
	end)
end

-- ==================== CỐ ĐỊNH THANH XANH DƯƠNG ====================
local function lockBlueIntoGreen(greenBar, blueBar, container)
	if not greenBar or not blueBar then return end

	local gPos = greenBar.AbsolutePosition
	local gSize = greenBar.AbsoluteSize
	local gCenterX = gPos.X + gSize.X * 0.5
	local gCenterY = gPos.Y + gSize.Y * 0.5

	local isHorizontal = gSize.X >= gSize.Y
	local parent = blueBar.Parent
	if not parent or not parent:IsA("GuiObject") then return end

	local pPos = parent.AbsolutePosition
	local pSize = parent.AbsoluteSize
	if pSize.X <= 0 or pSize.Y <= 0 then return end

	local anchor = blueBar.AnchorPoint
	local desiredAbsX = gCenterX - (blueBar.AbsoluteSize.X * (0.5 - anchor.X))
	local desiredAbsY = gCenterY - (blueBar.AbsoluteSize.Y * (0.5 - anchor.Y))

	local curPos = blueBar.Position
	local targetScaleX = isHorizontal and ((desiredAbsX - pPos.X) / pSize.X) or curPos.X.Scale
	local targetScaleY = (not isHorizontal) and ((desiredAbsY - pPos.Y) / pSize.Y) or curPos.Y.Scale

	targetScaleX = math.clamp(targetScaleX, 0, 1)
	targetScaleY = math.clamp(targetScaleY, 0, 1)

	local s = math.clamp(Config.LockSmoothness, 0.05, 1)
	local newScaleX = curPos.X.Scale + (targetScaleX - curPos.X.Scale) * s
	local newScaleY = curPos.Y.Scale + (targetScaleY - curPos.Y.Scale) * s

	blueBar.Position = UDim2.new(newScaleX, 0, newScaleY, 0)
end

-- ==================== VÒNG LẶP CHÍNH ====================
local prevError = 0
local lastDtTime = os.clock()

RunService.RenderStepped:Connect(function()
	if not Config.Enabled then
		if isHolding then setHoldState(false) end
		return
	end

	local now = os.clock()
	local dt = math.clamp(now - lastDtTime, 0.001, 0.1)
	lastDtTime = now

	local greenBar, blueBar, container = findFishingBars()

	-- Không thấy thanh minigame -> tự quăng câu nếu bật AutoCast
	if not greenBar or not blueBar then
		if isHolding then setHoldState(false) end
		if Config.AutoCast and (now - lastCastTick) > 1.4 then
			lastCastTick = now
			tapCastButton()
		end
		return
	end

	if Config.Mode == 2 then
		-- CHẾ ĐỘ 2: Cố định thanh xanh dương luôn ở giữa vùng xanh lá
		lockBlueIntoGreen(greenBar, blueBar, container)
		-- Vẫn giữ nhịp nhẹ để game nhận tương tác nếu cần
		if (now - lastSpamTick) >= (Config.SpamInterval * 2.5) then
			lastSpamTick = now
			setHoldState(true)
			task.delay(0.03, function()
				if Config.Enabled and Config.Mode == 2 then
					setHoldState(false)
				end
			end)
		end
	else
		-- CHẾ ĐỘ 1: Spam nút câu giữ thanh xanh dương luôn ở giữa vùng xanh lá
		local gPos = greenBar.AbsolutePosition
		local gSize = greenBar.AbsoluteSize
		local bPos = blueBar.AbsolutePosition
		local bSize = blueBar.AbsoluteSize

		local horizontal = gSize.X >= gSize.Y
		local gCenter = horizontal and (gPos.X + gSize.X * 0.5) or (gPos.Y + gSize.Y * 0.5)
		local bCenter = horizontal and (bPos.X + bSize.X * 0.5) or (bPos.Y + bSize.Y * 0.5)
		local span = math.max(1, horizontal and (container and container.AbsoluteSize.X or gSize.X * 3) or (container and container.AbsoluteSize.Y or gSize.Y * 3))

		-- Dương nghĩa là xanh dương đang ở trước/dưới tâm -> cần đẩy lên (hold/spam)
		local errorNorm = (gCenter - bCenter) / span
		local derivative = (errorNorm - prevError) / dt
		prevError = errorNorm

		local command = (errorNorm * Config.Kp) + (derivative * Config.Kd)

		if math.abs(errorNorm) <= Config.Deadzone and math.abs(derivative) < 0.15 then
			-- Đang ở đúng giữa vùng xanh lá: spam nhịp đều giữ cân bằng
			if (now - lastSpamTick) >= Config.SpamInterval then
				lastSpamTick = now
				setHoldState(not isHolding)
			end
		elseif command > 0.02 then
			-- Cần kéo xanh dương về tâm: spam/hold nhanh hơn
			setHoldState(true)
			if (now - lastSpamTick) >= (Config.SpamInterval * 0.6) then
				lastSpamTick = now
				task.delay(0.035, function()
					if Config.Enabled and Config.Mode == 1 then
						setHoldState(false)
					end
				end)
			end
		else
			-- Đang vượt quá tâm: thả nút để rơi về giữa
			setHoldState(false)
		end
	end
end)

-- ==================== GIAO DIỆN MOBILE NHỎ GỌN ====================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "GeminiFishHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = PlayerGui

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 230, 0, 148)
MainFrame.Position = UDim2.new(0, 16, 0.35, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 36)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Draggable = true
MainFrame.Parent = ScreenGui

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = MainFrame

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -16, 0, 30)
Title.Position = UDim2.new(0, 8, 0, 4)
Title.BackgroundTransparency = 1
Title.Text = "🎀 Gemini Auto Fish"
Title.TextColor3 = Color3.fromRGB(255, 210, 235)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = MainFrame

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(1, -16, 0, 34)
ToggleBtn.Position = UDim2.new(0, 8, 0, 38)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(200, 65, 110)
ToggleBtn.Text = "OFF (Bật Auto)"
ToggleBtn.TextColor3 = Color3.new(1, 1, 1)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 13
ToggleBtn.Parent = MainFrame
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 8)

local ModeBtn = Instance.new("TextButton")
ModeBtn.Size = UDim2.new(1, -16, 0, 34)
ModeBtn.Position = UDim2.new(0, 8, 0, 78)
ModeBtn.BackgroundColor3 = Color3.fromRGB(48, 95, 175)
ModeBtn.Text = "Mode 1: Spam giữ giữa xanh"
ModeBtn.TextColor3 = Color3.new(1, 1, 1)
ModeBtn.Font = Enum.Font.GothamBold
ModeBtn.TextSize = 12
ModeBtn.Parent = MainFrame
Instance.new("UICorner", ModeBtn).CornerRadius = UDim.new(0, 8)

local CastBtn = Instance.new("TextButton")
CastBtn.Size = UDim2.new(1, -16, 0, 24)
CastBtn.Position = UDim2.new(0, 8, 0, 118)
CastBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 62)
CastBtn.Text = "Auto Cast: ON"
CastBtn.TextColor3 = Color3.fromRGB(160, 255, 190)
CastBtn.Font = Enum.Font.GothamMedium
CastBtn.TextSize = 11
CastBtn.Parent = MainFrame
Instance.new("UICorner", CastBtn).CornerRadius = UDim.new(0, 6)

ToggleBtn.MouseButton1Click:Connect(function()
	Config.Enabled = not Config.Enabled
	if Config.Enabled then
		ToggleBtn.Text = "ON (Đang chạy)"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 175, 105)
	else
		ToggleBtn.Text = "OFF (Bật Auto)"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(200, 65, 110)
		setHoldState(false)
	end
end)

ModeBtn.MouseButton1Click:Connect(function()
	if Config.Mode == 1 then
		Config.Mode = 2
		ModeBtn.Text = "Mode 2: Cố định xanh vào lá"
		ModeBtn.BackgroundColor3 = Color3.fromRGB(120, 75, 200)
	else
		Config.Mode = 1
		ModeBtn.Text = "Mode 1: Spam giữ giữa xanh"
		ModeBtn.BackgroundColor3 = Color3.fromRGB(48, 95, 175)
	end
end)

CastBtn.MouseButton1Click:Connect(function()
	Config.AutoCast = not Config.AutoCast
	CastBtn.Text = Config.AutoCast and "Auto Cast: ON" or "Auto Cast: OFF"
	CastBtn.TextColor3 = Config.AutoCast and Color3.fromRGB(160, 255, 190) or Color3.fromRGB(220, 150, 150)
end)
