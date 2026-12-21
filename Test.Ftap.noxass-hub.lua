local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassHubGui", "NoxassBombControlGui", "NoxassBombEspFolder", "NoxassTransformGui", "NoxassConDauZoneFolder" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== CAU HINH ===================
local CONFIG = {
	LogoSize = 46,
	DefaultMaxBombs = 100,
	CatchHandRadius = 12,
	GrabScanInterval = 0.25,
	-- Phao quy dao test
	OrbitalMinBombs = 3,
	DefaultUfoHeight = 140,
	MinUfoHeight = 35,
	MaxUfoHeight = 450,
	FallSpeed = 32,
	StrikePower = 250,
	Ring2Radius = 5.5,
	Ring3Radius = 11.5,
	MaxSpreadOffset = 14.0,
	StrikeTriggerMultiplier = 2.0,
	StrikeMaxDuration = 2.0,
	Theme = {
		BgDark = Color3.fromRGB(20, 22, 26),
		BgCard = Color3.fromRGB(30, 33, 38),
		BgBtn = Color3.fromRGB(42, 46, 52),
		BorderGray = Color3.fromRGB(90, 96, 106),
		BorderLightGray = Color3.fromRGB(165, 172, 182),
		TextMain = Color3.fromRGB(242, 245, 248),
		TextSub = Color3.fromRGB(165, 172, 182),
		ActiveGray = Color3.fromRGB(88, 128, 96),
	}
}

-- =================== TRANG THAI ===================
local State = {
	MenuOpen = false,
	OrbitalRunning = false,
}

local Bombs = {}
local ActiveConnections = {}

-- Bien Phao quy dao test
local OrbitalGroundPos = nil
local OrbitalSpawnPos = nil
local OrbitalUfoHeight = CONFIG.DefaultUfoHeight
local OrbitalCharHeight = 6.0
local OrbitalTimer = 0
local OrbitalPhase = "idle" -- "idle" | "falling" | "striking"

local function notify(title, text, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title or "noxass hub",
			Text = text or "",
			Duration = duration or 3
		})
	end)
end

local function trackConnection(conn)
	table.insert(ActiveConnections, conn)
	return conn
end

local function getCharacterParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil, nil end
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, root, head, hum
end

local function getCharacterHeight(char, root)
	if char then
		local ok, _, size = pcall(function()
			return char:GetBoundingBox()
		end)
		if ok and size and size.Y > 1 then
			return size.Y
		end
	end
	if root then
		return math.max(root.Size.Y * 2.5, 5.5)
	end
	return 6.0
end

local function isPlayerCharacterPart(part)
	if not part or not part:IsA("BasePart") then return false end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character and part:IsDescendantOf(plr.Character) then
			return true
		end
	end
	return false
end

local function isIgnoredWorldPart(part)
	if not part or not part:IsA("BasePart") then return true end
	local char = LocalPlayer.Character
	if char and part:IsDescendantOf(char) then return true end
	if isPlayerCharacterPart(part) then return true end
	return false
end

local function getCombinedName(obj)
	local names = {}
	if obj and obj.Name then table.insert(names, string.lower(obj.Name)) end
	if obj and obj.Parent and obj.Parent ~= Workspace and obj.Parent.Name then
		table.insert(names, string.lower(obj.Parent.Name))
	end
	return table.concat(names, " ")
end

local function matchesProjectileKeyword(nameStr)
	if not nameStr then return false end
	local s = string.lower(nameStr)
	return string.find(s, "rocket") or string.find(s, "missile") or string.find(s, "bomb")
		or string.find(s, "tnt") or string.find(s, "explosive") or string.find(s, "grenade")
		or string.find(s, "proj") or string.find(s, "warhead") or string.find(s, "nuke")
		or string.find(s, "cleaver") or string.find(s, "knife") or string.find(s, "blade")
		or string.find(s, "dao") or string.find(s, "campfire") or string.find(s, "bonfire")
		or string.find(s, "luatrai") or string.find(s, "lua_trai") or string.find(s, "flame")
end

local function resolveProjectilePart(obj, allowHeldInChar)
	if not obj then return nil end

	if obj:IsA("BasePart") then
		if isIgnoredWorldPart(obj) or obj.Anchored or obj.Size.Magnitude > 22 then return nil end
		if matchesProjectileKeyword(obj.Name)
			or obj:GetAttribute("IsBomb") or obj:GetAttribute("Bomb")
			or obj:GetAttribute("IsRocket") or obj:GetAttribute("IsMissile")
			or obj:GetAttribute("IsCampfire") or obj:GetAttribute("Campfire") then
			return obj
		end
		local parent = obj.Parent
		if parent and parent ~= Workspace then
			if matchesProjectileKeyword(parent.Name) then
				return obj
			end
			if allowHeldInChar and (parent:IsA("Model") or parent:IsA("Folder") or parent:IsA("Tool")) then
				return obj
			end
		end
		return nil
	end

	if obj:IsA("Model") or obj:IsA("Tool") then
		if Players:GetPlayerFromCharacter(obj) then return nil end
		local nameMatched = matchesProjectileKeyword(obj.Name)
		if not nameMatched and not allowHeldInChar then return nil end
		local primary = obj:IsA("Model") and obj.PrimaryPart or nil
		if primary and primary:IsA("BasePart") and not isIgnoredWorldPart(primary) and not primary.Anchored and primary.Size.Magnitude <= 22 then
			return primary
		end
		for _, child in ipairs(obj:GetChildren()) do
			if child:IsA("BasePart") and not isIgnoredWorldPart(child) and not child.Anchored and child.Size.Magnitude <= 22 then
				return child
			end
		end
	end

	return nil
end

local function getBombEntry(part)
	for _, entry in ipairs(Bombs) do
		if entry.part == part then return entry end
	end
	return nil
end

local function addBomb(part)
	if not part or not part.Parent or isIgnoredWorldPart(part) or part.Anchored then return nil end
	if getBombEntry(part) then return getBombEntry(part) end
	if #Bombs >= CONFIG.DefaultMaxBombs then return nil end
	local entry = {
		part = part,
		ring = 1,
		angle = 0,
		radius = 0,
		mode = "idle",
		strikeTimer = 0,
	}
	table.insert(Bombs, entry)
	return entry
end

local function scanNearbyBombs()
	local char, root, head = getCharacterParts()
	if not char then return {} end
	local found = {}

	for _, item in ipairs(char:GetChildren()) do
		local p = resolveProjectilePart(item, true)
		if p then table.insert(found, addBomb(p)) end
	end

	local anchorPos = (head and head.Position) or (root and root.Position)
	if anchorPos then
		for _, obj in ipairs(Workspace:GetChildren()) do
			local p = resolveProjectilePart(obj, false)
			if p and (p.Position - anchorPos).Magnitude <= CONFIG.CatchHandRadius * 3 then
				table.insert(found, addBomb(p))
			elseif obj:IsA("Model") or obj:IsA("Folder") then
				for _, ch in ipairs(obj:GetChildren()) do
					local cp = resolveProjectilePart(ch, false)
					if cp and (cp.Position - anchorPos).Magnitude <= CONFIG.CatchHandRadius * 3 then
						table.insert(found, addBomb(cp))
					end
				end
			end
		end
	end

	local valid = {}
	for i = #Bombs, 1, -1 do
		local e = Bombs[i]
		if not e.part or not e.part.Parent or e.part.Anchored then
			table.remove(Bombs, i)
		else
			table.insert(valid, e)
		end
	end
	return valid
end

-- =================== DO CAO UFO & TAM DUONG NGAM ===================
local function findUfoHeightAboveGround(groundPos)
	local bestY = nil
	local bestDist = math.huge

	for _, obj in ipairs(Workspace:GetChildren()) do
		local name = string.lower(obj.Name or "")
		if string.find(name, "ufo") or string.find(name, "saucer") or string.find(name, "alien") then
			local pos = nil
			if obj:IsA("BasePart") then
				pos = obj.Position
			elseif obj:IsA("Model") then
				local ok, cf = pcall(function() return obj:GetBoundingBox() end)
				if ok and cf then pos = cf.Position end
			end
			if pos and pos.Y > groundPos.Y + 10 then
				local horizDist = Vector2.new(pos.X - groundPos.X, pos.Z - groundPos.Z).Magnitude
				if horizDist < bestDist then
					bestDist = horizDist
					bestY = pos.Y - groundPos.Y
				end
			end
		end
	end

	if bestY then
		return math.clamp(bestY, CONFIG.MinUfoHeight, CONFIG.MaxUfoHeight)
	end
	return CONFIG.DefaultUfoHeight
end

local function getGroundAimPoint()
	local cam = Workspace.CurrentCamera
	local char, root = getCharacterParts()
	local origin = (root and root.Position) or Vector3.zero
	local dir = Vector3.new(0, 0, -1)

	if cam then
		local vp = cam.ViewportSize
		local ray = cam:ViewportPointToRay(vp.X * 0.5, vp.Y * 0.5)
		origin = ray.Origin
		dir = ray.Direction.Unit
	elseif root then
		dir = root.CFrame.LookVector.Unit
	end

	local params = RaycastParams.new()
	if char then
		params.FilterDescendantsInstances = { char }
		params.FilterType = Enum.RaycastFilterType.Exclude
	end

	local hit = Workspace:Raycast(origin, dir * 600, params)
	local basePoint = hit and hit.Position or (origin + dir * 45)
	local downHit = Workspace:Raycast(basePoint + Vector3.new(0, 20, 0), Vector3.new(0, -250, 0), params)
	if downHit then
		return downHit.Position
	end
	return basePoint
end

-- =================== PHAN TANG QUY DAO (1 / 3 / CON LAI) ===================
local function assignBombRings(list)
	local count = #list
	if count >= 5 then
		-- 1 qua trung tam (ring 1), 3 qua vong 2 (ring 2), con lai vong 3 (ring 3)
		list[1].ring = 1
		list[1].radius = 0
		list[1].angle = 0

		local ring2Count = 3
		for i = 2, math.min(count, 4) do
			local idx = i - 2
			list[i].ring = 2
			list[i].radius = CONFIG.Ring2Radius
			list[i].angle = (idx / ring2Count) * math.pi * 2
		end

		local ring3Count = math.max(count - 4, 1)
		for i = 5, count do
			local idx = i - 5
			list[i].ring = 3
			list[i].radius = CONFIG.Ring3Radius
			list[i].angle = (idx / ring3Count) * math.pi * 2
		end
	else
		-- 3 - 4 qua: 1 qua trung tam, con lai vong ngoai
		list[1].ring = 1
		list[1].radius = 0
		list[1].angle = 0

		local outerCount = math.max(count - 1, 1)
		for i = 2, count do
			local idx = i - 2
			list[i].ring = 2
			list[i].radius = CONFIG.Ring2Radius
			list[i].angle = (idx / outerCount) * math.pi * 2
		end
	end
end

local function actionPhaoQuyDaoTest()
	if State.OrbitalRunning then
		notify("noxass hub", "Pháo quỹ đạo đang chạy!", 2)
		return
	end

	local list = scanNearbyBombs()
	if #list < CONFIG.OrbitalMinBombs then
		notify("noxass hub", "Cần ít nhất 3 bom để chạy Pháo quỹ đạo!", 2.5)
		return
	end

	local char, root = getCharacterParts()
	if not char or not root then return end

	local groundPos = getGroundAimPoint()
	local ufoHeight = findUfoHeightAboveGround(groundPos)
	local charHeight = getCharacterHeight(char, root)

	OrbitalGroundPos = groundPos
	OrbitalUfoHeight = ufoHeight
	OrbitalCharHeight = charHeight
	OrbitalSpawnPos = groundPos + Vector3.new(0, ufoHeight, 0)
	OrbitalTimer = 0
	OrbitalPhase = "falling"
	State.OrbitalRunning = true

	assignBombRings(list)

	for _, entry in ipairs(list) do
		entry.mode = "falling"
		entry.strikeTimer = 0
		local startOffset = Vector3.new(
			math.cos(entry.angle) * (entry.radius * 0.25),
			0,
			math.sin(entry.angle) * (entry.radius * 0.25)
		)
		pcall(function()
			entry.part.AssemblyLinearVelocity = Vector3.zero
			entry.part.AssemblyAngularVelocity = Vector3.zero
			entry.part.CFrame = CFrame.new(OrbitalSpawnPos + startOffset)
		end)
	end

	notify("noxass hub", "Pháo quỹ đạo (" .. tostring(#list) .. " bom) cao " .. tostring(math.floor(ufoHeight)) .. " stud!", 3)
end

-- =================== GIAO DIEN MENU (GIU NGUYEN NHU CU) ===================
local function makeDraggable(dragHandle, targetFrame)
	local dragging = false
	local dragInput = nil
	local dragStart = Vector2.zero
	local startPos = targetFrame.Position

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragInput = input
			dragStart = input.Position
			startPos = targetFrame.Position
		end
	end)

	dragHandle.InputChanged:Connect(function(input)
		if input == dragInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input == dragInput then
			dragging = false
			dragInput = nil
		end
	end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassHubGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

local function addStroke(instance, thickness, light)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 1.4
	s.Color = light and CONFIG.Theme.BorderLightGray or CONFIG.Theme.BorderGray
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = instance
	return s
end

local function addCorner(instance, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = instance
	return c
end

local LogoButton = Instance.new("TextButton")
LogoButton.Name = "NoxassLogoButton"
LogoButton.Size = UDim2.new(0, CONFIG.LogoSize, 0, CONFIG.LogoSize)
LogoButton.Position = UDim2.new(0, 16, 0.35, 0)
LogoButton.BackgroundColor3 = CONFIG.Theme.BgCard
LogoButton.BackgroundTransparency = 0
LogoButton.Text = "NH"
LogoButton.TextSize = 15
LogoButton.Font = Enum.Font.GothamBold
LogoButton.TextColor3 = CONFIG.Theme.TextMain
LogoButton.TextTransparency = 0
LogoButton.Parent = ScreenGui
addCorner(LogoButton, CONFIG.LogoSize / 2)
addStroke(LogoButton, 2, true)

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainMenuFrame"
MainFrame.Size = UDim2.new(0, 245, 0, 250)
MainFrame.Position = UDim2.new(0, 72, 0.14, 0)
MainFrame.BackgroundColor3 = CONFIG.Theme.BgDark
MainFrame.BackgroundTransparency = 0
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.Parent = ScreenGui
addCorner(MainFrame, 14)
addStroke(MainFrame, 1.8, false)

local HeaderFrame = Instance.new("Frame")
HeaderFrame.Size = UDim2.new(1, 0, 0, 42)
HeaderFrame.BackgroundColor3 = CONFIG.Theme.BgCard
HeaderFrame.BackgroundTransparency = 0
HeaderFrame.BorderSizePixel = 0
HeaderFrame.Parent = MainFrame
addCorner(HeaderFrame, 14)
addStroke(HeaderFrame, 1.2, true)
makeDraggable(HeaderFrame, MainFrame)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -44, 0, 19)
TitleLabel.Position = UDim2.new(0, 12, 0, 4)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "noxass hub"
TitleLabel.TextColor3 = CONFIG.Theme.TextMain
TitleLabel.TextTransparency = 0
TitleLabel.TextSize = 14
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = HeaderFrame

local VersionLabel = Instance.new("TextLabel")
VersionLabel.Size = UDim2.new(1, -44, 0, 13)
VersionLabel.Position = UDim2.new(0, 13, 0, 23)
VersionLabel.BackgroundTransparency = 1
VersionLabel.Text = "v2 test"
VersionLabel.TextColor3 = CONFIG.Theme.TextSub
VersionLabel.TextTransparency = 0
VersionLabel.TextSize = 10
VersionLabel.Font = Enum.Font.GothamMedium
VersionLabel.TextXAlignment = Enum.TextXAlignment.Left
VersionLabel.Parent = HeaderFrame

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -35, 0.5, -14)
CloseBtn.BackgroundColor3 = CONFIG.Theme.BgBtn
CloseBtn.BackgroundTransparency = 0
CloseBtn.Text = "X"
CloseBtn.TextColor3 = CONFIG.Theme.TextMain
CloseBtn.TextTransparency = 0
CloseBtn.TextSize = 13
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = HeaderFrame
addCorner(CloseBtn, 8)
addStroke(CloseBtn, 1.2, true)

local ScrollHolder = Instance.new("ScrollingFrame")
ScrollHolder.Name = "MenuScrollHolder"
ScrollHolder.Size = UDim2.new(1, -14, 1, -50)
ScrollHolder.Position = UDim2.new(0, 7, 0, 46)
ScrollHolder.BackgroundTransparency = 1
ScrollHolder.BorderSizePixel = 0
ScrollHolder.ScrollBarThickness = 4
ScrollHolder.ScrollBarImageColor3 = CONFIG.Theme.BorderLightGray
ScrollHolder.ScrollingDirection = Enum.ScrollingDirection.Y
ScrollHolder.ElasticBehavior = Enum.ElasticBehavior.Always
ScrollHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollHolder.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScrollHolder.Parent = MainFrame

local ListHolder = Instance.new("Frame")
ListHolder.Size = UDim2.new(1, -6, 0, 0)
ListHolder.AutomaticSize = Enum.AutomaticSize.Y
ListHolder.BackgroundTransparency = 1
ListHolder.Parent = ScrollHolder

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 6)
Layout.FillDirection = Enum.FillDirection.Vertical
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = ListHolder

local btnOrbital = Instance.new("TextButton")
btnOrbital.LayoutOrder = 1
btnOrbital.Size = UDim2.new(1, 0, 0, 35)
btnOrbital.BackgroundColor3 = CONFIG.Theme.BgCard
btnOrbital.BackgroundTransparency = 0
btnOrbital.Text = ""
btnOrbital.AutoButtonColor = false
btnOrbital.Parent = ListHolder
addCorner(btnOrbital, 10)
addStroke(btnOrbital, 1.4, true)

local btnOrbitalLabel = Instance.new("TextLabel")
btnOrbitalLabel.Size = UDim2.new(1, -20, 1, 0)
btnOrbitalLabel.Position = UDim2.new(0, 12, 0, 0)
btnOrbitalLabel.BackgroundTransparency = 1
btnOrbitalLabel.Text = "Pháo quỹ đạo"
btnOrbitalLabel.TextColor3 = CONFIG.Theme.TextMain
btnOrbitalLabel.TextSize = 13
btnOrbitalLabel.Font = Enum.Font.GothamSemibold
btnOrbitalLabel.TextXAlignment = Enum.TextXAlignment.Left
btnOrbitalLabel.Parent = btnOrbital

btnOrbital.MouseButton1Click:Connect(function()
	actionPhaoQuyDaoTest()
end)

LogoButton.MouseButton1Click:Connect(function()
	State.MenuOpen = not State.MenuOpen
	MainFrame.Visible = State.MenuOpen
end)

CloseBtn.MouseButton1Click:Connect(function()
	State.MenuOpen = false
	MainFrame.Visible = false
end)

-- =================== VONG LAP CHINH ===================
local scanAccum = 0

trackConnection(RunService.Heartbeat:Connect(function(dt)
	scanAccum += dt
	if scanAccum >= CONFIG.GrabScanInterval then
		scanAccum = 0
		scanNearbyBombs()
	end

	if not State.OrbitalRunning or not OrbitalGroundPos then return end

	OrbitalTimer += dt
	local heightAboveGround = math.max(0, (OrbitalSpawnPos and OrbitalSpawnPos.Y or (OrbitalGroundPos.Y + OrbitalUfoHeight)) - (CONFIG.FallSpeed * OrbitalTimer) - OrbitalGroundPos.Y)
	local spreadRatio = math.clamp(1 - (heightAboveGround / math.max(OrbitalUfoHeight, 1)), 0, 1)
	local strikeThreshold = OrbitalCharHeight * CONFIG.StrikeTriggerMultiplier

	if OrbitalPhase == "falling" and heightAboveGround <= strikeThreshold then
		OrbitalPhase = "striking"
		for _, entry in ipairs(Bombs) do
			if entry.part and entry.part.Parent and not entry.part.Anchored then
				entry.mode = "striking"
				entry.strikeTimer = 0
			end
		end
	end

	local activeCount = 0
	for i = #Bombs, 1, -1 do
		local entry = Bombs[i]
		local part = entry.part
		if not part or not part.Parent or part.Anchored then
			table.remove(Bombs, i)
		else
			activeCount += 1
			if entry.mode == "striking" then
				entry.strikeTimer += dt
				local toTarget = (OrbitalGroundPos + Vector3.new(0, 0.5, 0)) - part.Position
				local dir = toTarget.Magnitude > 0.1 and toTarget.Unit or Vector3.new(0, -1, 0)
				pcall(function()
					part.AssemblyLinearVelocity = dir * CONFIG.StrikePower
					part.AssemblyAngularVelocity = dir * (CONFIG.StrikePower * 0.25)
				end)
				if entry.strikeTimer >= CONFIG.StrikeMaxDuration or toTarget.Magnitude <= 3.0 then
					entry.mode = "done"
				end
			elseif entry.mode == "falling" then
				local spreadScale = math.min(entry.radius * (0.25 + spreadRatio * 1.15), CONFIG.MaxSpreadOffset)
				local targetPos = Vector3.new(
					OrbitalGroundPos.X + math.cos(entry.angle) * spreadScale,
					OrbitalGroundPos.Y + heightAboveGround,
					OrbitalGroundPos.Z + math.sin(entry.angle) * spreadScale
				)
				local delta = targetPos - part.Position
				local vel = Vector3.new(
					math.clamp(delta.X * 7, -65, 65),
					-CONFIG.FallSpeed + math.clamp(delta.Y * 2.5, -25, 25),
					math.clamp(delta.Z * 7, -65, 65)
				)
				pcall(function()
					part.AssemblyLinearVelocity = vel
					part.AssemblyAngularVelocity = Vector3.zero
				end)
			end
		end
	end

	local finishedAll = true
	for _, entry in ipairs(Bombs) do
		if entry.mode ~= "done" then
			finishedAll = false
			break
		end
	end

	if finishedAll or activeCount == 0 then
		State.OrbitalRunning = false
		OrbitalPhase = "idle"
		notify("noxass hub", "Pháo quỹ đạo test đã oanh tạc xong!", 2.5)
	end
end))

trackConnection(LocalPlayer.CharacterAdded:Connect(function()
	State.OrbitalRunning = false
	OrbitalPhase = "idle"
	OrbitalTimer = 0
end))

notify("noxass hub", "Bản test Pháo quỹ đạo sẵn sàng (cần >= 3 bom)!", 3)
