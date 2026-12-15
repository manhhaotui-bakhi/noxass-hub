local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
	LoopInterval = 0.08,
	CastCooldown = 1.2,
	MinigameTapCooldown = 0.22,
}

local AutoFishEnabled = false
local lastCastTime = 0
local lastTapTime = 0

local function tapScreenPos(x, y)
	if not VirtualInputManager then return end
	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
		task.wait(0.03)
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
end

local function findAutoFishGuiButton()
	local containers = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
	for _, root in ipairs(containers) do
		if root then
			for _, desc in ipairs(root:GetDescendants()) do
				if desc:IsA("GuiButton") and desc.Visible then
					local txt = string.lower(desc.Text or "")
					local nm = string.lower(desc.Name or "")
					if string.find(txt, "tự động câu") or string.find(txt, "auto fish") or string.find(nm, "autofish") or string.find(nm, "auto_fish") then
						return desc
					end
				end
			end
		end
	end
	return nil
end

local function clickGuiButton(btn)
	if not btn or not btn:IsA("GuiButton") or not btn.Visible then return false end
	local ok = pcall(function()
		if firesignal then
			firesignal(btn.MouseButton1Click)
			firesignal(btn.Activated)
		else
			local pos = btn.AbsolutePosition + (btn.AbsoluteSize * 0.5)
			tapScreenPos(pos.X, pos.Y)
		end
	end)
	return ok
end

local function hasActiveFishingMinigame()
	local containers = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
	for _, root in ipairs(containers) do
		if root then
			for _, desc in ipairs(root:GetDescendants()) do
				if desc:IsA("TextLabel") and desc.Visible then
					local t = string.lower(desc.Text or "")
					if string.find(t, "mồi nhử") or string.find(t, "hoàn hảo") or string.find(t, "tốt") or string.find(t, "tệ") or string.find(t, "2x") then
						return true
					end
				end
			end
		end
	end
	return false
end

task.spawn(function()
	while true do
		task.wait(CONFIG.LoopInterval)
		if AutoFishEnabled then
			local now = os.clock()
			local autoBtn = findAutoFishGuiButton()
			if autoBtn and (now - lastCastTime) >= CONFIG.CastCooldown then
				lastCastTime = now
				clickGuiButton(autoBtn)
			end

			if hasActiveFishingMinigame() and (now - lastTapTime) >= CONFIG.MinigameTapCooldown then
				lastTapTime = now
				local cam = workspace.CurrentCamera
				local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
				-- Cham nhip khu vuc vong tron ben phai / giat day
				tapScreenPos(vp.X * 0.72, vp.Y * 0.65)
			end
		end
	end
end)

-- Nut bat/tat nho gon tren man hinh
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PixelBladeAutoFishGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = CoreGui

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 140, 0, 38)
ToggleBtn.Position = UDim2.new(0.03, 0, 0.2, 0)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 45)
ToggleBtn.TextColor3 = Color3.fromRGB(240, 244, 248)
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 13
ToggleBtn.Text = "🎣 Auto Câu: OFF"
ToggleBtn.Parent = ScreenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = ToggleBtn

ToggleBtn.MouseButton1Click:Connect(function()
	AutoFishEnabled = not AutoFishEnabled
	if AutoFishEnabled then
		ToggleBtn.Text = "🎣 Auto Câu: ON"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
	else
		ToggleBtn.Text = "🎣 Auto Câu: OFF"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 45)
	end
end)
