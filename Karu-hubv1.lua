-- Karu hub v1.2 (Grab chủ động bằng nút -> Bấm "bắn" mới phóng)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

-- Xóa GUI cũ nếu có để tránh chạy chồng 2 bản
local playerGui = player:WaitForChild("PlayerGui")
local oldGui = playerGui:FindFirstChild("KaruHubV1")
if oldGui then oldGui:Destroy() end

local speed = 100
local speedStep = 100
local mode = "nearest" -- "nearest" | "selected"
local selectedTarget = nil
local selectedBomb = nil
local currentBombPart = nil

local grabArmArmed = false
local isGrabbed = false
local grabConn = nil
local grabHighlight = nil

local isShooting = false
local shootConn = nil
local panelOpen = false
local listLoadedOnce = false

local function makeDraggable(dragHandle, targetFrame)
	dragHandle.Active = true
	targetFrame.Active = true

	local dragging = false
	local dragInput = nil
	local dragStart = Vector3.zero
	local startPos = targetFrame.Position
	local moved = false

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = targetFrame.Position
			dragInput = input

			local conn
			conn = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if conn then conn:Disconnect() end
				end
			end)
		end
	end)

	dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == dragInput then
			local delta = input.Position - dragStart
			if delta.Magnitude > 8 then
				moved = true
			end
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)

	return function()
		return moved
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "KaruHubV1"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.fromOffset(58, 58)
toggleBtn.Position = UDim2.fromOffset(20, 120)
toggleBtn.Text = "Karu"
toggleBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 16
toggleBtn.Parent = gui
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)

local toggleStroke = Instance.new("UIStroke")
toggleStroke.Color = Color3.fromRGB(80, 80, 88)
toggleStroke.Thickness = 2
toggleStroke.Parent = toggleBtn

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(220, 312)
panel.Position = UDim2.fromOffset(90, 120)
panel.BackgroundColor3 = Color3.fromRGB(115, 118, 124)
panel.Visible = false
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)

local title = Instance.new("TextButton")
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundColor3 = Color3.fromRGB(45, 47, 52)
title.Text = "Karu hub v1.2"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 15
title.AutoButtonColor = false
title.Parent = panel
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 12)

local function makeBtn(text, yPos)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -20, 0, 38)
	b.Position = UDim2.fromOffset(10, yPos)
	b.Text = text
	b.BackgroundColor3 = Color3.fromRGB(150, 153, 160)
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Parent = panel
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(45, 200, 110)
	st.Thickness = 2
	st.Enabled = false
	st.Parent = b
	return b, st
end

local grabBtn, grabStroke = makeBtn("grab bom", 44)
local shootBtn, shootStroke = makeBtn("bắn", 88)
local nearestBtn, nearestStroke = makeBtn("người chơi gần nhất", 132)
local selectBtn, selectStroke = makeBtn("chọn người chơi", 176)

local speedFrame = Instance.new("Frame")
speedFrame.Size = UDim2.new(1, -20, 0, 56)
speedFrame.Position = UDim2.fromOffset(10, 236)
speedFrame.BackgroundColor3 = Color3.fromRGB(150, 153, 160)
speedFrame.Parent = panel
Instance.new("UICorner", speedFrame).CornerRadius = UDim.new(0, 10)

local speedLabel = Instance.new("TextLabel")
speedLabel.Size = UDim2.new(1, 0, 0, 20)
speedLabel.BackgroundTransparency = 1
speedLabel.Text = "tốc độ"
speedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
speedLabel.Font = Enum.Font.GothamBold
speedLabel.TextSize = 12
speedLabel.Parent = speedFrame

local minusBtn = Instance.new("TextButton")
minusBtn.Size = UDim2.fromOffset(34, 30)
minusBtn.Position = UDim2.fromOffset(10, 22)
minusBtn.Text = "-"
minusBtn.Font = Enum.Font.GothamBold
minusBtn.TextSize = 18
minusBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
minusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
minusBtn.Parent = speedFrame
Instance.new("UICorner", minusBtn).CornerRadius = UDim.new(1, 0)

local speedVal = Instance.new("TextLabel")
speedVal.Size = UDim2.new(1, -96, 0, 30)
speedVal.Position = UDim2.fromOffset(48, 22)
speedVal.Text = tostring(speed)
speedVal.Font = Enum.Font.GothamBold
speedVal.TextSize = 16
speedVal.BackgroundColor3 = Color3.fromRGB(45, 47, 52)
speedVal.TextColor3 = Color3.fromRGB(255, 255, 255)
speedVal.Parent = speedFrame
Instance.new("UICorner", speedVal).CornerRadius = UDim.new(0, 6)

local plusBtn = Instance.new("TextButton")
plusBtn.Size = UDim2.fromOffset(34, 30)
plusBtn.Position = UDim2.new(1, -44, 0, 22)
plusBtn.Text = "+"
plusBtn.Font = Enum.Font.GothamBold
plusBtn.TextSize = 18
plusBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
plusBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
plusBtn.Parent = speedFrame
Instance.new("UICorner", plusBtn).CornerRadius = UDim.new(1, 0)

local listContainer = Instance.new("Frame")
listContainer.Size = UDim2.fromOffset(170, 313)
listContainer.Position = UDim2.fromOffset(318, 120)
listContainer.BackgroundColor3 = Color3.fromRGB(90, 93, 100)
listContainer.Visible = false
listContainer.Parent = gui
Instance.new("UICorner", listContainer).CornerRadius = UDim.new(0, 10)

local listDragBar = Instance.new("TextButton")
listDragBar.Size = UDim2.new(1, 0, 0, 28)
listDragBar.BackgroundColor3 = Color3.fromRGB(45, 47, 52)
listDragBar.Text = "danh sách"
listDragBar.TextColor3 = Color3.fromRGB(255, 255, 255)
listDragBar.Font = Enum.Font.GothamBold
listDragBar.TextSize = 13
listDragBar.AutoButtonColor = false
listDragBar.Parent = listContainer
Instance.new("UICorner", listDragBar).CornerRadius = UDim.new(0, 10)

local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(1, -8, 1, -76)
listFrame.Position = UDim2.fromOffset(4, 32)
listFrame.BackgroundTransparency = 1
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.Parent = listContainer

local restartListBtn = Instance.new("TextButton")
restartListBtn.Size = UDim2.new(1, -12, 0, 36)
restartListBtn.Position = UDim2.new(0, 6, 1, -42)
restartListBtn.Text = "khởi động lại"
restartListBtn.Font = Enum.Font.GothamBold
restartListBtn.TextSize = 13
restartListBtn.BackgroundColor3 = Color3.fromRGB(45, 47, 52)
restartListBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
restartListBtn.Parent = listContainer
Instance.new("UICorner", restartListBtn).CornerRadius = UDim.new(0, 8)

local wasToggleDragged = makeDraggable(toggleBtn, toggleBtn)
makeDraggable(title, panel)
makeDraggable(listDragBar, listContainer)

local function refreshModeUI()
	nearestStroke.Enabled = (mode == "nearest")
	selectStroke.Enabled = (mode == "selected")
end

local function clearHighlight()
	if grabHighlight then
		grabHighlight:Destroy()
		grabHighlight = nil
	end
end

local function setHighlight(inst)
	clearHighlight()
	if not inst or not inst.Parent then return end
	local hl = Instance.new("Highlight")
	hl.FillColor = Color3.fromRGB(255, 180, 40)
	hl.OutlineColor = Color3.fromRGB(255, 230, 120)
	hl.FillTransparency = 0.65
	hl.OutlineTransparency = 0
	hl.Adornee = inst
	hl.Parent = gui
	grabHighlight = hl
end

local function loadPlayersSnapshot()
	for _, child in ipairs(listFrame:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local y = 0
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			local item = Instance.new("TextButton")
			item.Size = UDim2.new(1, -8, 0, 32)
			item.Position = UDim2.fromOffset(4, y)
			item.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
			item.TextScaled = true
			item.BackgroundColor3 = (selectedTarget == plr) and Color3.fromRGB(50, 140, 85) or Color3.fromRGB(45, 47, 52)
			item.TextColor3 = Color3.fromRGB(255, 255, 255)
			item.Parent = listFrame
			Instance.new("UICorner", item).CornerRadius = UDim.new(0, 6)
			item.MouseButton1Click:Connect(function()
				selectedTarget = plr
				mode = "selected"
				refreshModeUI()
				for _, btn in ipairs(listFrame:GetChildren()) do
					if btn:IsA("TextButton") then
						btn.BackgroundColor3 = Color3.fromRGB(45, 47, 52)
					end
				end
				item.BackgroundColor3 = Color3.fromRGB(50, 140, 85)
			end)
			y += 36
		end
	end
	listFrame.CanvasSize = UDim2.fromOffset(0, y)
	listLoadedOnce = true
end

local function isBombName(name)
	local nameLower = string.lower(name or "")
	return string.find(nameLower, "bom") or string.find(nameLower, "bomb") or string.find(nameLower, "rocket")
end

local function resolveBomb(inst)
	if not inst then return nil end
	if isBombName(inst.Name) then
		if inst:IsA("BasePart") and inst.Parent and inst.Parent:IsA("Model") and isBombName(inst.Parent.Name) then
			return inst.Parent
		end
		return inst
	end
	if inst.Parent and isBombName(inst.Parent.Name) then
		return inst.Parent
	end
	return nil
end

local function getRoot(partOrModel)
	if not partOrModel then return nil end
	if partOrModel:IsA("BasePart") then return partOrModel end
	if partOrModel:IsA("Model") then
		return partOrModel.PrimaryPart or partOrModel:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function getNearestPlayer()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	local best, bestDist = nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				local d = (hrp.Position - root.Position).Magnitude
				if d < bestDist then
					bestDist = d
					best = plr
				end
			end
		end
	end
	return best
end

local function stopGrab()
	isGrabbed = false
	grabStroke.Enabled = false
	if grabConn then
		grabConn:Disconnect()
		grabConn = nil
	end
end

local function startGrab(bombInst)
	stopGrab()
	local rootPart = getRoot(bombInst)
	if not rootPart or not rootPart.Parent then return end

	selectedBomb = bombInst
	currentBombPart = rootPart
	isGrabbed = true
	grabArmArmed = false
	grabStroke.Enabled = true
	grabBtn.Text = "nhả grab"
	shootBtn.Text = "bắn (sẵn sàng)"
	setHighlight(bombInst)

	grabConn = RunService.RenderStepped:Connect(function(dt)
		if isShooting then return end
		if not currentBombPart or not currentBombPart.Parent then
			stopGrab()
			clearHighlight()
			selectedBomb = nil
			currentBombPart = nil
			grabBtn.Text = "grab bom"
			shootBtn.Text = "bắn"
			return
		end

		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local holdCF = hrp and (hrp.CFrame * CFrame.new(0, 2.5, -7)) or (camera.CFrame * CFrame.new(0, -0.5, -8))

		if not currentBombPart.Anchored then
			currentBombPart.AssemblyLinearVelocity = Vector3.zero
			currentBombPart.AssemblyAngularVelocity = Vector3.zero
		end
		currentBombPart.CFrame = currentBombPart.CFrame:Lerp(holdCF, math.clamp(dt * 18, 0, 1))
	end)
end

local function stopShoot(restoreCam)
	isShooting = false
	shootStroke.Enabled = false
	if shootConn then
		shootConn:Disconnect()
		shootConn = nil
	end
	if currentBombPart and currentBombPart.Parent and not currentBombPart.Anchored then
		currentBombPart.AssemblyLinearVelocity = Vector3.zero
	end
	currentBombPart = nil
	if selectedBomb and not selectedBomb.Parent then
		selectedBomb = nil
	end
	clearHighlight()
	grabBtn.Text = "grab bom"
	shootBtn.Text = "bắn"

	if restoreCam and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraType = Enum.CameraType.Custom
			camera.CameraSubject = hum
		end
	end
end

local function isPointInUI(pos)
	for _, frame in ipairs({panel, toggleBtn, listContainer}) do
		if frame.Visible then
			local ap = frame.AbsolutePosition
			local as = frame.AbsoluteSize
			if pos.X >= ap.X and pos.X <= ap.X + as.X and pos.Y >= ap.Y and pos.Y <= ap.Y + as.Y then
				return true
			end
		end
	end
	return false
end

grabBtn.MouseButton1Click:Connect(function()
	if isShooting then return end
	if isGrabbed then
		stopGrab()
		clearHighlight()
		selectedBomb = nil
		currentBombPart = nil
		grabBtn.Text = "grab bom"
		shootBtn.Text = "bắn"
		return
	end
	grabArmArmed = not grabArmArmed
	grabStroke.Enabled = grabArmArmed
	grabBtn.Text = grabArmArmed and "chạm vào bom..." or "grab bom"
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or isShooting or not grabArmArmed then return end
	if UserInputService:GetFocusedTextBox() then return end
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		local pos = input.Position
		if isPointInUI(pos) then return end

		local ray = camera:ViewportPointToRay(pos.X, pos.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		if player.Character then params.FilterDescendantsInstances = {player.Character} end
		local res = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		if res and res.Instance then
			local found = resolveBomb(res.Instance)
			if found then
				startGrab(found)
			end
		end
	end
end)

toggleBtn.MouseButton1Click:Connect(function()
	if wasToggleDragged() then return end
	panelOpen = not panelOpen
	panel.Visible = panelOpen
	toggleStroke.Color = panelOpen and Color3.fromRGB(45, 200, 110) or Color3.fromRGB(80, 80, 88)
	if not panelOpen then
		listContainer.Visible = false
	end
end)

nearestBtn.MouseButton1Click:Connect(function()
	mode = "nearest"
	refreshModeUI()
end)

selectBtn.MouseButton1Click:Connect(function()
	listContainer.Visible = not listContainer.Visible
	if listContainer.Visible and not listLoadedOnce then
		loadPlayersSnapshot()
	end
end)

restartListBtn.MouseButton1Click:Connect(function()
	loadPlayersSnapshot()
end)

minusBtn.MouseButton1Click:Connect(function()
	speed = math.max(100, speed - speedStep)
	speedVal.Text = tostring(speed)
end)

plusBtn.MouseButton1Click:Connect(function()
	speed = speed + speedStep
	speedVal.Text = tostring(speed)
end)

shootBtn.MouseButton1Click:Connect(function()
	if isShooting then
		stopShoot(true)
		return
	end

	-- Bắt buộc phải grab trước mới cho bắn
	if not isGrabbed or not selectedBomb then return end

	local bombPart = getRoot(selectedBomb)
	if not bombPart or not bombPart.Parent then
		stopGrab()
		clearHighlight()
		selectedBomb = nil
		grabBtn.Text = "grab bom"
		shootBtn.Text = "bắn"
		return
	end

	local targetPlr = (mode == "selected" and selectedTarget) or getNearestPlayer()
	if not targetPlr then return end

	local targetHrp = targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart")
	if not targetHrp then return end

	stopGrab()
	currentBombPart = bombPart
	isShooting = true
	shootStroke.Enabled = true
	shootBtn.Text = "dừng"
	camera.CameraType = Enum.CameraType.Scriptable

	shootConn = RunService.RenderStepped:Connect(function(dt)
		if not currentBombPart or not currentBombPart.Parent then
			stopShoot(true)
			return
		end
		local hrp = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			stopShoot(true)
			return
		end
		local dir = (hrp.Position - currentBombPart.Position)
		local dist = dir.Magnitude
		if dist < 4 then
			stopShoot(true)
			return
		end
		if not currentBombPart.Anchored then
			currentBombPart.AssemblyLinearVelocity = dir.Unit * speed
		end
		camera.CFrame = CFrame.lookAt(
			camera.CFrame.Position:Lerp(
				currentBombPart.Position - dir.Unit * 12 + Vector3.new(0, 4, 0),
				math.clamp(dt * 10, 0, 1)
			),
			currentBombPart.Position
		)
	end)
end)

refreshModeUI()
