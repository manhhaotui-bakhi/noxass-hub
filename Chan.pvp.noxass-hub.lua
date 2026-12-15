local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassChanPvpKillAuraGui" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

local PVP_AURA_CONFIG = {
	AuraRadius = 18.0,
	PartScanRadius = 32.0,
	StrikeInterval = 0.16,
	StrikeSpeed = 1400,
	FaceTarget = true,
	AutoActivateTool = true,
	ShowAuraRing = true,
}

local Enabled = false
local lastStrike = 0
local auraRing = nil

local function notify(msg)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Noxass - Chặn PVP",
			Text = msg,
			Duration = 2.5
		})
	end)
end

local function getCharRoot()
	local char = LocalPlayer.Character
	if not char then return nil, nil end
	return char, char:FindFirstChild("HumanoidRootPart")
end

local function clearRing()
	if auraRing then
		pcall(function() auraRing:Destroy() end)
		auraRing = nil
	end
end

local function createRing()
	clearRing()
	if not PVP_AURA_CONFIG.ShowAuraRing then return end

	local p = Instance.new("Part")
	p.Name = "ChanPvpAuraRing"
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 105, 145)
	p.Transparency = 0.72
	p.CanCollide = false
	p.Anchored = true
	p.Size = Vector3.new(0.3, PVP_AURA_CONFIG.AuraRadius * 2, PVP_AURA_CONFIG.AuraRadius * 2)
	p.Parent = CoreGui
	auraRing = p
end

local function findNearestTarget(myPos)
	local bestRoot = nil
	local bestDist = PVP_AURA_CONFIG.AuraRadius

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local r = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
			if r and r:IsA("BasePart") and (not hum or hum.Health > 0) then
				local d = (r.Position - myPos).Magnitude
				if d <= bestDist then
					bestDist = d
					bestRoot = r
				end
			end
		end
	end

	return bestRoot
end

local function faceTowardTarget(root, targetPos)
	if not PVP_AURA_CONFIG.FaceTarget or not root then return end
	local flatGoal = Vector3.new(targetPos.X, root.Position.Y, targetPos.Z)
	if (flatGoal - root.Position).Magnitude > 0.15 then
		pcall(function()
			root.CFrame = CFrame.lookAt(root.Position, flatGoal)
		end)
	end
end

local function activateHeldTools(char)
	if not PVP_AURA_CONFIG.AutoActivateTool or not char then return end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			pcall(function()
				child:Activate()
			end)
		end
	end
end

local function nudgeNearbyUnanchored(myPos, targetPos, char)
	for _, obj in ipairs(Workspace:GetChildren()) do
		local p = nil
		if obj:IsA("BasePart") and not obj.Anchored then
			p = obj
		elseif obj:IsA("Model") or obj:IsA("Tool") then
			if not Players:GetPlayerFromCharacter(obj) then
				p = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
			end
		end

		if p and p:IsA("BasePart") and not p.Anchored then
			if not char or not p:IsDescendantOf(char) then
				if (p.Position - myPos).Magnitude <= PVP_AURA_CONFIG.PartScanRadius then
					local dir = targetPos - p.Position
					if dir.Magnitude > 0.1 then
						pcall(function()
							p.AssemblyLinearVelocity = dir.Unit * PVP_AURA_CONFIG.StrikeSpeed
						end)
					end
				end
			end
		end
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "NoxassChanPvpKillAuraGui"
gui.ResetOnSpawn = false
gui.Parent = CoreGui

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 175, 0, 40)
btn.Position = UDim2.new(0.03, 0, 0.35, 0)
btn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
btn.TextColor3 = Color3.fromRGB(240, 244, 248)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 13
btn.Text = "⚔️ Kill Aura: OFF"
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

btn.MouseButton1Click:Connect(function()
	Enabled = not Enabled
	if Enabled then
		btn.Text = "⚔️ Kill Aura: ON"
		btn.BackgroundColor3 = Color3.fromRGB(165, 55, 75)
		createRing()
		notify("Đã bật Kill Aura cho Chặn PVP (" .. tostring(PVP_AURA_CONFIG.AuraRadius) .. " Stud)!")
	else
		btn.Text = "⚔️ Kill Aura: OFF"
		btn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		clearRing()
		notify("Đã tắt Kill Aura.")
	end
end)

RunService.Heartbeat:Connect(function()
	if not Enabled then
		clearRing()
		return
	end

	local char, root = getCharRoot()
	if not char or not root then return end
	local myPos = root.Position

	if auraRing and auraRing.Parent then
		pcall(function()
			auraRing.CFrame = CFrame.new(myPos.X, myPos.Y - 2.2, myPos.Z) * CFrame.Angles(0, 0, math.rad(90))
		end)
	end

	local now = os.clock()
	if (now - lastStrike) < PVP_AURA_CONFIG.StrikeInterval then return end

	local target = findNearestTarget(myPos)
	if not target then return end

	lastStrike = now
	faceTowardTarget(root, target.Position)
	activateHeldTools(char)
	nudgeNearbyUnanchored(myPos, target.Position, char)
end)

LocalPlayer.CharacterAdded:Connect(function()
	if Enabled then
		task.wait(0.3)
		createRing()
	end
end)

notify("Đã sẵn sàng Kill Aura cho Chặn PVP!")
