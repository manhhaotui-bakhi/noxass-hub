local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local RAW_BASE = "https://raw.githubusercontent.com/manhhaotui-bakhi/noxass-hub/main/"

for _, name in ipairs({
	"NoxassScriptHubMenuGui",
	"NoxassReopenMenuGui",
	"PixelBladeStandaloneFishGui",
	"PixelBladeAutoFishGui",
	"NoxassHubGui",
	"NoxassBombEspFolder"
}) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Menu Script Noxass Hub",
			Text = text,
			Duration = 3
		})
	end)
end

-- =================== FALLBACK AUTO CAU CA (PIXEL BLADE) ===================
local function runPixelBladeAutoFishFallback()
	local CONFIG = {
		LoopDelay = 0.08,
		CastCooldown = 1.35,
		TapCooldown = 0.24,
		TapXRatio = 0.72,
		TapYRatio = 0.65,
	}

	local Enabled = true
	local lastCast = 0
	local lastTap = 0

	local function tapAt(x, y)
		if not VirtualInputManager then return end
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
			task.wait(0.03)
			VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
	end

	local function findAutoFishBtn()
		local roots = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
		for _, root in ipairs(roots) do
			if root then
				for _, obj in ipairs(root:GetDescendants()) do
					if obj:IsA("GuiButton") and obj.Visible then
						local txt = string.lower(obj.Text or "")
						local nm = string.lower(obj.Name or "")
						if string.find(txt, "tự động câu") or string.find(txt, "auto fish")
							or string.find(nm, "autofish") or string.find(nm, "auto_fish") then
							return obj
						end
					end
				end
			end
		end
		return nil
	end

	local function pressBtn(btn)
		if not btn or not btn:IsA("GuiButton") or not btn.Visible then return false end
		return pcall(function()
			if firesignal then
				firesignal(btn.MouseButton1Click)
				firesignal(btn.Activated)
			else
				local c = btn.AbsolutePosition + (btn.AbsoluteSize * 0.5)
				tapAt(c.X, c.Y)
			end
		end)
	end

	local function isMinigameActive()
		local roots = { LocalPlayer:FindFirstChild("PlayerGui"), CoreGui }
		for _, root in ipairs(roots) do
			if root then
				for _, obj in ipairs(root:GetDescendants()) do
					if obj:IsA("TextLabel") and obj.Visible then
						local t = string.lower(obj.Text or "")
						if string.find(t, "mồi nhử") or string.find(t, "hoàn hảo")
							or string.find(t, "tốt") or string.find(t, "tệ") or string.find(t, "2x") then
							return true
						end
					end
				end
			end
		end
		return false
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "PixelBladeStandaloneFishGui"
	gui.ResetOnSpawn = false
	gui.Parent = CoreGui

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, 165, 0, 40)
	btn.Position = UDim2.new(0.03, 0, 0.22, 0)
	btn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
	btn.TextColor3 = Color3.fromRGB(240, 244, 248)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = "🎣 Câu Cá Pixel Blade: ON"
	btn.Parent = gui
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

	btn.MouseButton1Click:Connect(function()
		Enabled = not Enabled
		if Enabled then
			btn.Text = "🎣 Câu Cá Pixel Blade: ON"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
		else
			btn.Text = "🎣 Câu Cá Pixel Blade: OFF"
			btn.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		end
	end)

	task.spawn(function()
		while gui.Parent do
			task.wait(CONFIG.LoopDelay)
			if Enabled then
				local now = os.clock()
				local autoBtn = findAutoFishBtn()
				if autoBtn and (now - lastCast) >= CONFIG.CastCooldown then
					lastCast = now
					pressBtn(autoBtn)
				end

				if isMinigameActive() and (now - lastTap) >= CONFIG.TapCooldown then
					lastTap = now
					local cam = workspace.CurrentCamera
					local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
					tapAt(vp.X * CONFIG.TapXRatio, vp.Y * CONFIG.TapYRatio)
				end
			end
		end
	end)
end

local function loadRemoteOrFallback(fileName, fallbackFn)
	local ok, src = pcall(function()
		return game:HttpGet(RAW_BASE .. fileName)
	end)
	if ok and type(src) == "string" and #src > 10 then
		local chunk, loadErr = loadstring(src)
		if chunk then
			local runOk, runErr = pcall(chunk)
			if runOk then return end
			warn("Lỗi chạy script " .. fileName .. ": " .. tostring(runErr))
		else
			warn("Lỗi biên dịch script " .. fileName .. ": " .. tostring(loadErr))
		end
	end
	if fallbackFn then
		pcall(fallbackFn)
	end
end

-- =================== DANH SACH MAP DA CO SCRIPT ===================
local MAP_SCRIPTS = {
	{
		Id = "PixelBlade",
		Title = "Pixel Blade",
		Badge = "Auto Câu Cá",
		PlaceIds = {},
		Launch = function()
			loadRemoteOrFallback("Pixel.blade.noxass-hub.lua", runPixelBladeAutoFishFallback)
		end
	},
	{
		Id = "FlingThingsAndPeople",
		Title = "Fling Things and People",
		Badge = "Noxass Hub v1.1",
		PlaceIds = {},
		Launch = function()
			loadRemoteOrFallback("Noxass-hubv1.1.lua", nil)
		end
	}
}

local function isInTargetGame(item)
	if not item.PlaceIds or #item.PlaceIds == 0 then return true end
	for _, pid in ipairs(item.PlaceIds) do
		if game.PlaceId == pid then return true end
	end
	return false
end

-- =================== GIAO DIEN MENU SCRIPT TONG ===================
local HubScreenGui = Instance.new("ScreenGui")
HubScreenGui.Name = "NoxassScriptHubMenuGui"
HubScreenGui.ResetOnSpawn = false
HubScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
HubScreenGui.Parent = CoreGui

local MainPanel = Instance.new("Frame")
MainPanel.Size = UDim2.new(0, 265, 0, 225)
MainPanel.Position = UDim2.new(0.5, -132, 0.5, -112)
MainPanel.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
MainPanel.BorderSizePixel = 0
MainPanel.Active = true
MainPanel.Parent = HubScreenGui
Instance.new("UICorner", MainPanel).CornerRadius = UDim.new(0, 14)

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 42)
TopBar.BackgroundColor3 = Color3.fromRGB(34, 37, 42)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainPanel
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 14)

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -46, 1, 0)
TitleLbl.Position = UDim2.new(0, 12, 0, 0)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "Menu Script Noxass Hub"
TitleLbl.TextColor3 = Color3.fromRGB(238, 241, 245)
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 14
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.Parent = TopBar

local CloseMenuBtn = Instance.new("TextButton")
CloseMenuBtn.Size = UDim2.new(0, 28, 0, 28)
CloseMenuBtn.Position = UDim2.new(1, -35, 0.5, -14)
CloseMenuBtn.BackgroundColor3 = Color3.fromRGB(48, 52, 60)
CloseMenuBtn.Text = "✕"
CloseMenuBtn.TextColor3 = Color3.fromRGB(238, 241, 245)
CloseMenuBtn.Font = Enum.Font.GothamBold
CloseMenuBtn.TextSize = 13
CloseMenuBtn.Parent = TopBar
Instance.new("UICorner", CloseMenuBtn).CornerRadius = UDim.new(0, 8)

local ListScroll = Instance.new("ScrollingFrame")
ListScroll.Size = UDim2.new(1, -16, 1, -54)
ListScroll.Position = UDim2.new(0, 8, 0, 48)
ListScroll.BackgroundTransparency = 1
ListScroll.BorderSizePixel = 0
ListScroll.ScrollBarThickness = 4
ListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
ListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
ListScroll.Parent = MainPanel

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = ListScroll

local ReopenGui = Instance.new("ScreenGui")
ReopenGui.Name = "NoxassReopenMenuGui"
ReopenGui.ResetOnSpawn = false
ReopenGui.Parent = CoreGui

local ReopenBtn = Instance.new("TextButton")
ReopenBtn.Size = UDim2.new(0, 84, 0, 30)
ReopenBtn.Position = UDim2.new(0.03, 0, 0.14, 0)
ReopenBtn.BackgroundColor3 = Color3.fromRGB(34, 37, 42)
ReopenBtn.Text = "≡ Menu"
ReopenBtn.TextColor3 = Color3.fromRGB(238, 241, 245)
ReopenBtn.Font = Enum.Font.GothamBold
ReopenBtn.TextSize = 12
ReopenBtn.Parent = ReopenGui
Instance.new("UICorner", ReopenBtn).CornerRadius = UDim.new(0, 8)

ReopenBtn.MouseButton1Click:Connect(function()
	MainPanel.Visible = not MainPanel.Visible
end)

local pendingScriptItem = nil

local function activateMapScript(item)
	if not item or not item.Launch then return end
	if isInTargetGame(item) then
		pendingScriptItem = nil
		notify("Đang bật script: " .. item.Title)
		task.spawn(item.Launch)
	else
		pendingScriptItem = item
		notify("Đã lưu " .. item.Title .. " — vào đúng map sẽ tự bật!")
	end
end

for idx, item in ipairs(MAP_SCRIPTS) do
	local rowBtn = Instance.new("TextButton")
	rowBtn.LayoutOrder = idx
	rowBtn.Size = UDim2.new(1, -6, 0, 44)
	rowBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 54)
	rowBtn.Text = ""
	rowBtn.Parent = ListScroll
	Instance.new("UICorner", rowBtn).CornerRadius = UDim.new(0, 10)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.60, -10, 1, 0)
	nameLbl.Position = UDim2.new(0, 10, 0, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = item.Title
	nameLbl.TextColor3 = Color3.fromRGB(238, 241, 245)
	nameLbl.Font = Enum.Font.GothamSemibold
	nameLbl.TextSize = 13
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = rowBtn

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Size = UDim2.new(0.38, -8, 1, 0)
	tagLbl.Position = UDim2.new(0.61, 0, 0, 0)
	tagLbl.BackgroundTransparency = 1
	tagLbl.Text = item.Badge
	tagLbl.TextColor3 = Color3.fromRGB(145, 220, 185)
	tagLbl.Font = Enum.Font.GothamBold
	tagLbl.TextSize = 11
	tagLbl.TextXAlignment = Enum.TextXAlignment.Right
	tagLbl.Parent = rowBtn

	rowBtn.MouseButton1Click:Connect(function()
		MainPanel.Visible = false
		activateMapScript(item)
	end)
end

CloseMenuBtn.MouseButton1Click:Connect(function()
	MainPanel.Visible = false
end)

LocalPlayer.CharacterAdded:Connect(function()
	if pendingScriptItem and isInTargetGame(pendingScriptItem) then
		local item = pendingScriptItem
		pendingScriptItem = nil
		task.wait(0.5)
		notify("Đã vào map — bật script: " .. item.Title)
		task.spawn(item.Launch)
	end
end)

notify("Đã mở Menu Script Noxass Hub!")
