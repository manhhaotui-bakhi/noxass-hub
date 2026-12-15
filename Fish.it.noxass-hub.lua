local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "FishItAutoPerfectFastGui" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

local CONFIG = {
	AutoCastDelay = 1.15,
	PerfectTapDelay = 0.08,
	FastBiteTapInterval = 0.055, -- Click sieu nhanh luc ca can cau
	LoopStep = 0.03,
	TapXRatio = 0.72,
	TapYRatio = 0.65,
}

local Enabled = false
local lastCast = 0
local lastTap = 0

local function notify(msg)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Fish It Auto + Perfect",
			Text = msg,
			Duration = 2.5
		})
	end)
end

local function fastTap(x, y)
	if not VirtualInputManager then return end
	pcall(function()
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
		task.wait(0.012)
		VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end)
end

local function findCastButton()
	local roots = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
	for _, root in ipairs(roots) do
		if root then
			for _, obj in ipairs(root:GetDescendants()) do
				if obj:IsA("GuiButton") and obj.Visible then
					local txt = string.lower(obj.Text or "")
					local nm = string.lower(obj.Name or "")
					if string.find(txt, "cast") or string.find(txt, "câu")
						or string.find(nm, "cast") or string.find(nm, "throw") then
						return obj
					end
				end
			end
		end
	end
	return nil
end

local function getFishState()
	local isPerfectZone = false
	local isBiting = false

	local roots = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
	for _, root in ipairs(roots) do
		if root then
			for _, obj in ipairs(root:GetDescendants()) do
				if obj.Visible then
					local txt = string.lower(obj.Text or "")
					local nm = string.lower(obj.Name or "")

					if string.find(txt, "perfect") or string.find(txt, "hoàn hảo")
						or string.find(nm, "perfect") then
						isPerfectZone = true
					end

					if string.find(txt, "reel") or string.find(txt, "bite") or string.find(txt, "pull")
						or string.find(txt, "kéo") or string.find(txt, "giật") or string.find(txt, "cắn")
						or string.find(nm, "reel") or string.find(nm, "bite") or string.find(nm, "minigame") then
						isBiting = true
					end
				end
			end
		end
	end

	return isPerfectZone, isBiting
end

local function pressGuiButton(btn)
	if not btn or not btn:IsA("GuiButton") or not btn.Visible then return false end
	return pcall(function()
		if firesignal then
			firesignal(btn.MouseButton1Click)
			firesignal(btn.Activated)
		else
			local c = btn.AbsolutePosition + (btn.AbsoluteSize * 0.5)
			fastTap(c.X, c.Y)
		end
	end)
end

local gui = Instance.new("ScreenGui")
gui.Name = "FishItAutoPerfectFastGui"
gui.ResetOnSpawn = false
gui.Parent = CoreGui

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 195, 0, 42)
btn.Position = UDim2.new(0.03, 0, 0.28, 0)
btn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
btn.TextColor3 = Color3.fromRGB(240, 244, 248)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 12
btn.Text = "⚡ Auto + Perfect + Fast: OFF"
btn.Parent = gui
Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

btn.MouseButton1Click:Connect(function()
	Enabled = not Enabled
	if Enabled then
		btn.Text = "⚡ Auto + Perfect + Fast: ON"
		btn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
		notify("Đã bật Tự động câu + canh Perfect + click siêu nhanh lúc cắn câu!")
	else
		btn.Text = "⚡ Auto + Perfect + Fast: OFF"
		btn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		notify("Đã tắt Auto + Perfect + Fast.")
	end
end)

task.spawn(function()
	while gui.Parent do
		task.wait(CONFIG.LoopStep)
		if Enabled then
			local now = os.clock()
			local isPerfectZone, isBiting = getFishState()
			local cam = Workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local tx, ty = vp.X * CONFIG.TapXRatio, vp.Y * CONFIG.TapYRatio

			if isPerfectZone then
				if (now - lastTap) >= CONFIG.PerfectTapDelay then
					lastTap = now
					fastTap(tx, ty)
				end
			elseif isBiting then
				if (now - lastTap) >= CONFIG.FastBiteTapInterval then
					lastTap = now
					fastTap(tx, ty)
				end
			else
				local castBtn = findCastButton()
				if castBtn and (now - lastCast) >= CONFIG.AutoCastDelay then
					lastCast = now
					pressGuiButton(castBtn)
				elseif (now - lastTap) >= (CONFIG.FastBiteTapInterval * 2) then
					lastTap = now
					fastTap(tx, ty)
				end
			end
		end
	end
end)

notify("Đã tải script Auto + Perfect + Click siêu nhanh cho Fish It!")
