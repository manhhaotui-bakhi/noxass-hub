local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

for _, name in ipairs({ "NoxassAimbotGui" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== CAU HINH AIMBOT ===================
local CONFIG = {
	Enabled = false,
	FOV = 160,
	Smoothness = 0.28, -- 0.05 (rat muot) -> 1.0 (khoa cung)
	TargetPart = "Head", -- "Head" | "HumanoidRootPart"
	TeamCheck = true,
	WallCheck = false, -- true neu muon khong lock qua tuong
	ShowFOV = true,
	MaxDistance = 600,
}

local AimingHold = false
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassAimbotGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = CoreGui

-- Vong FOV hien thi tren man hinh
local FovCircle = Instance.new("Frame")
FovCircle.Name = "FovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.BackgroundTransparency = 1
FovCircle.Size = UDim2.fromOffset(CONFIG.FOV * 2, CONFIG.FOV * 2)
FovCircle.Visible = CONFIG.ShowFOV
FovCircle.Parent = ScreenGui

local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = FovCircle

local fovStroke = Instance.new("UIStroke")
fovStroke.Thickness = 1.3
fovStroke.Color = Color3.fromRGB(255, 255, 255)
fovStroke.Transparency = 0.35
fovStroke.Parent = FovCircle

-- Nut bat/tat Aimbot (keo tha duoc)
local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.fromOffset(124, 38)
ToggleBtn.Position = UDim2.new(0.82, -62, 0.16, 0)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
ToggleBtn.Text = "Aimbot: OFF"
ToggleBtn.TextColor3 = Color3.fromRGB(242, 245, 248)
ToggleBtn.TextSize = 13
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.Parent = ScreenGui

local btnCorner = Instance.new("UICorner")
btnCorner.CornerRadius = UDim.new(0, 10)
btnCorner.Parent = ToggleBtn

local btnStroke = Instance.new("UIStroke")
btnStroke.Thickness = 1.5
btnStroke.Color = Color3.fromRGB(130, 140, 155)
btnStroke.Parent = ToggleBtn

-- Keo tha nut
do
	local dragging, dragStart, startPos
	ToggleBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = ToggleBtn.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			ToggleBtn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local function refreshBtn()
	if CONFIG.Enabled then
		ToggleBtn.Text = "Aimbot: ON"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(68, 128, 86)
		btnStroke.Color = Color3.fromRGB(185, 240, 200)
	else
		ToggleBtn.Text = "Aimbot: OFF"
		ToggleBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
		btnStroke.Color = Color3.fromRGB(130, 140, 155)
	end
end

ToggleBtn.MouseButton1Click:Connect(function()
	CONFIG.Enabled = not CONFIG.Enabled
	refreshBtn()
end)

-- Nhan giu chuot phai (PC) de aim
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

local function isVisible(targetPart, originPos)
	if not CONFIG.WallCheck then return true end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character, targetPart.Parent }
	local dir = targetPart.Position - originPos
	local result = Workspace:Raycast(originPos, dir, params)
	return result == nil
end

local function getClosestTarget()
	Camera = Workspace.CurrentCamera
	if not Camera then return nil end

	local viewportSize = Camera.ViewportSize
	local center = Vector2.new(viewportSize.X * 0.5, viewportSize.Y * 0.5)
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
				local worldDist = (part.Position - originPos).Magnitude
				if worldDist <= CONFIG.MaxDistance then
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

RunService.RenderStepped:Connect(function()
	Camera = Workspace.CurrentCamera
	if not Camera then return end

	local vp = Camera.ViewportSize
	FovCircle.Visible = CONFIG.ShowFOV
	FovCircle.Position = UDim2.fromOffset(vp.X * 0.5, vp.Y * 0.5)
	FovCircle.Size = UDim2.fromOffset(CONFIG.FOV * 2, CONFIG.FOV * 2)

	local shouldAim = CONFIG.Enabled and (UserInputService.TouchEnabled or AimingHold)
	if not shouldAim then return end

	local target = getClosestTarget()
	if target then
		local currentCF = Camera.CFrame
		local desiredCF = CFrame.lookAt(currentCF.Position, target.Position)
		Camera.CFrame = currentCF:Lerp(desiredCF, math.clamp(CONFIG.Smoothness, 0.01, 1))
	end
end)
