local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({
	"NoxassScriptHubMenuGui",
	"PixelBladeAutoFishGui",
	"NoxassHubGui",
	"NoxassBombEspFolder"
}) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

-- =================== DANH SACH MAP DA CO SCRIPT ===================
-- Co the them PlaceId rieng cua tung game vao bang PlaceIds neu can kiem tra dung map
local MAP_SCRIPTS = {
	{
		Id = "PixelBlade",
		Title = "Pixel Blade",
		Badge = "Auto Câu Cá",
		PlaceIds = {}, -- De trong neu muon cho phep chay khi dang o map hoac test nhanh
		Launch = function()
			local CONFIG = {
				LoopInterval = 0.08,
				CastCooldown = 1.2,
				MinigameTapCooldown = 0.22,
			}

			local AutoFishEnabled = true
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

			local fishGui = Instance.new("ScreenGui")
			fishGui.Name = "PixelBladeAutoFishGui"
			fishGui.ResetOnSpawn = false
			fishGui.Parent = CoreGui

			local toggleBtn = Instance.new("TextButton")
			toggleBtn.Size = UDim2.new(0, 150, 0, 38)
			toggleBtn.Position = UDim2.new(0.03, 0, 0.22, 0)
			toggleBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
			toggleBtn.TextColor3 = Color3.fromRGB(240, 244, 248)
			toggleBtn.Font = Enum.Font.GothamBold
			toggleBtn.TextSize = 13
			toggleBtn.Text = "🎣 Auto Câu: ON"
			toggleBtn.Parent = fishGui

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 10)
			corner.Parent = toggleBtn

			toggleBtn.MouseButton1Click:Connect(function()
				AutoFishEnabled = not AutoFishEnabled
				if AutoFishEnabled then
					toggleBtn.Text = "🎣 Auto Câu: ON"
					toggleBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 90)
				else
					toggleBtn.Text = "🎣 Auto Câu: OFF"
					toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 38, 45)
				end
			end)

			task.spawn(function()
				while fishGui.Parent do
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
							tapScreenPos(vp.X * 0.72, vp.Y * 0.65)
						end
					end
				end
			end)
		end
	},
	{
		Id = "FlingThingsAndPeople",
		Title = "Fling Things and People",
		Badge = "Noxass Hub v1",
		PlaceIds = {},
		Launch = function()
			local hubGui = Instance.new("ScreenGui")
			hubGui.Name = "NoxassHubGui"
			hubGui.ResetOnSpawn = false
			hubGui.Parent = CoreGui

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 165, 0, 38)
			btn.Position = UDim2.new(0.03, 0, 0.28, 0)
			btn.BackgroundColor3 = Color3.fromRGB(34, 37, 42)
			btn.TextColor3 = Color3.fromRGB(238, 241, 245)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.Text = "🔪 noxass hub v1 Ready"
			btn.Parent = hubGui

			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 10)
			c.Parent = btn
		end
	}
}

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Menu Script Noxass Hub",
			Text = text,
			Duration = 3
		})
	end)
end

local function isInTargetGame(item)
	if not item.PlaceIds or #item.PlaceIds == 0 then
		return true
	end
	for _, pid in ipairs(item.PlaceIds) do
		if game.PlaceId == pid then
			return true
		end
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
MainPanel.Name = "MainPanel"
MainPanel.Size = UDim2.new(0, 260, 0, 230)
MainPanel.Position = UDim2.new(0.5, -130, 0.5, -115)
MainPanel.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
MainPanel.BorderSizePixel = 0
MainPanel.Active = true
MainPanel.Parent = HubScreenGui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 14)
panelCorner.Parent = MainPanel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(168, 173, 181)
panelStroke.Thickness = 1.5
panelStroke.Parent = MainPanel

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 42)
TopBar.BackgroundColor3 = Color3.fromRGB(34, 37, 42)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainPanel

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 14)
topCorner.Parent = TopBar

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

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = CloseMenuBtn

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

	local rCorner = Instance.new("UICorner")
	rCorner.CornerRadius = UDim.new(0, 10)
	rCorner.Parent = rowBtn

	local rStroke = Instance.new("UIStroke")
	rStroke.Color = Color3.fromRGB(115, 122, 134)
	rStroke.Thickness = 1.2
	rStroke.Parent = rowBtn

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.62, -10, 1, 0)
	nameLbl.Position = UDim2.new(0, 10, 0, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = item.Title
	nameLbl.TextColor3 = Color3.fromRGB(238, 241, 245)
	nameLbl.Font = Enum.Font.GothamSemibold
	nameLbl.TextSize = 13
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Parent = rowBtn

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Size = UDim2.new(0.36, -8, 1, 0)
	tagLbl.Position = UDim2.new(0.63, 0, 0, 0)
	tagLbl.BackgroundTransparency = 1
	tagLbl.Text = item.Badge
	tagLbl.TextColor3 = Color3.fromRGB(145, 220, 185)
	tagLbl.Font = Enum.Font.GothamBold
	tagLbl.TextSize = 11
	tagLbl.TextXAlignment = Enum.TextXAlignment.Right
	tagLbl.Parent = rowBtn

	rowBtn.MouseButton1Click:Connect(function()
		-- Tat menu script tong ngay khi chon
		MainPanel.Visible = false
		activateMapScript(item)
	end)
end

CloseMenuBtn.MouseButton1Click:Connect(function()
	MainPanel.Visible = false
end)

-- Neu dang cho vao dung map thi tu kich hoat khi nhan vat/map san sang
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
