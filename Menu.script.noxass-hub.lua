local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local LocalPlayer = Players.LocalPlayer

local RAW_BASE = "https://raw.githubusercontent.com/manhhaotui-bakhi/noxass-hub/main/"

for _, name in ipairs({
	"NoxassScriptHubMenuGui",
	"NoxassReopenMenuGui",
	"PixelBladeStandaloneFishGui",
	"PixelBladeAutoFishGui",
	"NoxassChessAdvisorGui",
	"NoxassHubGui",
	"NoxassBombEspFolder",
	"NoxassTornadoFolder"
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

-- =================== FALLBACK AI CO VUA (AUREUS CHESS CLUB) ===================
local function runChessAiFallback()
	local CHESS_CONFIG = {
		LogoSize = 46,
		SearchDepth = 3,
		MaxScanRadius = 45,
		AutoSuggestInterval = 2.5,
	}

	local ChessState = {
		ChatOpen = true,
		MySide = "w",
		AutoSuggest = false,
		LastBoardHash = "",
	}

	local PIECE_VALUES = {
		P = 100, N = 320, B = 330, R = 500, Q = 900, K = 20000,
		p = -100, n = -320, b = -330, r = -500, q = -900, k = -20000,
	}

	local PIECE_VN_NAME = {
		P = "Tốt", N = "Mã", B = "Tượng", R = "Xe", Q = "Hậu", K = "Vua",
		p = "Tốt", n = "Mã", b = "Tượng", r = "Xe", q = "Hậu", k = "Vua",
	}

	local FILES = { "a", "b", "c", "d", "e", "f", "g", "h" }

	local function coordToAlgebraic(r, c)
		return FILES[c] .. tostring(9 - r)
	end

	local function parsePieceCode(nameStr)
		local s = string.lower(nameStr or "")
		local isBlack = string.find(s, "black") or string.find(s, "dark") or string.find(s, "purple") or string.find(s, "_b") or string.sub(s, 1, 1) == "b"
		local isWhite = string.find(s, "white") or string.find(s, "light") or string.find(s, "_w") or string.sub(s, 1, 1) == "w"

		local pType = nil
		if string.find(s, "pawn") or string.find(s, "tot") then pType = "P"
		elseif string.find(s, "knight") or string.find(s, "horse") or string.find(s, "ma") then pType = "N"
		elseif string.find(s, "bishop") or string.find(s, "tuong") then pType = "B"
		elseif string.find(s, "rook") or string.find(s, "castle") or string.find(s, "xe") then pType = "R"
		elseif string.find(s, "queen") or string.find(s, "hau") then pType = "Q"
		elseif string.find(s, "king") or string.find(s, "vua") then pType = "K"
		end

		if not pType then return nil end
		if isBlack and not isWhite then
			return string.lower(pType)
		end
		return pType
	end

	local function scanNearestChessBoard()
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local myPos = root and root.Position or Vector3.zero

		local rawPieces = {}
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if (obj:IsA("BasePart") or obj:IsA("Model")) and not Players:GetPlayerFromCharacter(obj) then
				local code = parsePieceCode(obj.Name)
				if code then
					local pos = obj:IsA("BasePart") and obj.Position or (obj.PrimaryPart and obj.PrimaryPart.Position)
					if not pos and obj:IsA("Model") then
						local bp = obj:FindFirstChildWhichIsA("BasePart")
						pos = bp and bp.Position
					end
					if pos and (myPos == Vector3.zero or (pos - myPos).Magnitude <= CHESS_CONFIG.MaxScanRadius) then
						table.insert(rawPieces, { code = code, pos = pos })
					end
				end
			end
		end

		if #rawPieces < 4 then
			return nil, "Chưa thấy đủ quân cờ quanh nhân vật (hãy lại gần bàn cờ đang chơi nhé!)."
		end

		local minX, maxX = math.huge, -math.huge
		local minZ, maxZ = math.huge, -math.huge
		for _, item in ipairs(rawPieces) do
			minX = math.min(minX, item.pos.X)
			maxX = math.max(maxX, item.pos.X)
			minZ = math.min(minZ, item.pos.Z)
			maxZ = math.max(maxZ, item.pos.Z)
		end

		local spanX = math.max(maxX - minX, 1)
		local spanZ = math.max(maxZ - minZ, 1)

		local board = {}
		for r = 1, 8 do
			board[r] = {}
			for c = 1, 8 do
				board[r][c] = "."
			end
		end

		for _, item in ipairs(rawPieces) do
			local c = math.clamp(math.floor(((item.pos.X - minX) / spanX) * 7.99) + 1, 1, 8)
			local r = math.clamp(math.floor(((item.pos.Z - minZ) / spanZ) * 7.99) + 1, 1, 8)
			board[r][c] = item.code
		end

		return board, nil
	end

	local function isWhitePiece(p) return p ~= "." and string.upper(p) == p end
	local function isBlackPiece(p) return p ~= "." and string.lower(p) == p end

	local function cloneBoard(b)
		local nb = {}
		for r = 1, 8 do
			nb[r] = {}
			for c = 1, 8 do nb[r][c] = b[r][c] end
		end
		return nb
	end

	local function evaluateBoard(b)
		local score = 0
		for r = 1, 8 do
			for c = 1, 8 do
				local p = b[r][c]
				if p ~= "." then
					local val = PIECE_VALUES[p] or 0
					if (r == 4 or r == 5) and (c == 4 or c == 5) then
						val += isWhitePiece(p) and 18 or -18
					end
					score += val
				end
			end
		end
		return score
	end

	local function generateMovesForSide(b, side)
		local moves = {}
		local wantWhite = (side == "w")

		local function canLand(r, c)
			if r < 1 or r > 8 or c < 1 or c > 8 then return false, false end
			local target = b[r][c]
			if target == "." then return true, false end
			if wantWhite and isBlackPiece(target) then return true, true end
			if not wantWhite and isWhitePiece(target) then return true, true end
			return false, false
		end

		local function addSlide(r, c, dirs)
			for _, d in ipairs(dirs) do
				local nr, nc = r + d[1], c + d[2]
				while nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 do
					local ok, cap = canLand(nr, nc)
					if ok then
						table.insert(moves, { r1 = r, c1 = c, r2 = nr, c2 = nc, captured = b[nr][nc] })
					end
					if not ok or cap then break end
					nr += d[1]
					nc += d[2]
				end
			end
		end

		for r = 1, 8 do
			for c = 1, 8 do
				local p = b[r][c]
				if p ~= "." and ((wantWhite and isWhitePiece(p)) or (not wantWhite and isBlackPiece(p))) then
					local up = string.upper(p)
					if up == "P" then
						local dir = wantWhite and -1 or 1
						local startRow = wantWhite and 7 or 2
						if r + dir >= 1 and r + dir <= 8 and b[r + dir][c] == "." then
							table.insert(moves, { r1 = r, c1 = c, r2 = r + dir, c2 = c, captured = "." })
							if r == startRow and b[r + dir * 2][c] == "." then
								table.insert(moves, { r1 = r, c1 = c, r2 = r + dir * 2, c2 = c, captured = "." })
							end
						end
						for _, dc in ipairs({ -1, 1 }) do
							local nr, nc = r + dir, c + dc
							if nr >= 1 and nr <= 8 and nc >= 1 and nc <= 8 then
								local ok, cap = canLand(nr, nc)
								if ok and cap then
									table.insert(moves, { r1 = r, c1 = c, r2 = nr, c2 = nc, captured = b[nr][nc] })
								end
							end
						end
					elseif up == "N" then
						for _, d in ipairs({ {-2,-1},{-2,1},{-1,-2},{-1,2},{1,-2},{1,2},{2,-1},{2,1} }) do
							local ok = canLand(r + d[1], c + d[2])
							if ok then
								table.insert(moves, { r1 = r, c1 = c, r2 = r + d[1], c2 = c + d[2], captured = b[r + d[1]][c + d[2]] })
							end
						end
					elseif up == "B" then
						addSlide(r, c, { {-1,-1},{-1,1},{1,-1},{1,1} })
					elseif up == "R" then
						addSlide(r, c, { {-1,0},{1,0},{0,-1},{0,1} })
					elseif up == "Q" then
						addSlide(r, c, { {-1,-1},{-1,1},{1,-1},{1,1},{-1,0},{1,0},{0,-1},{0,1} })
					elseif up == "K" then
						for dr = -1, 1 do
							for dc = -1, 1 do
								if dr ~= 0 or dc ~= 0 then
									local ok = canLand(r + dr, c + dc)
									if ok then
										table.insert(moves, { r1 = r, c1 = c, r2 = r + dr, c2 = c + dc, captured = b[r + dr][c + dc] })
									end
								end
							end
						end
					end
				end
			end
		end

		return moves
	end

	local function makeMove(b, m)
		local nb = cloneBoard(b)
		local piece = nb[m.r1][m.c1]
		nb[m.r1][m.c1] = "."
		if piece == "P" and m.r2 == 1 then piece = "Q" end
		if piece == "p" and m.r2 == 8 then piece = "q" end
		nb[m.r2][m.c2] = piece
		return nb
	end

	local function minimax(b, depth, alpha, beta, maximizingWhite)
		if depth == 0 then return evaluateBoard(b), nil end
		local side = maximizingWhite and "w" or "b"
		local moves = generateMovesForSide(b, side)
		if #moves == 0 then return evaluateBoard(b), nil end

		local bestMove = moves[1]
		if maximizingWhite then
			local maxEval = -math.huge
			for _, m in ipairs(moves) do
				local eval = minimax(makeMove(b, m), depth - 1, alpha, beta, false)
				if eval > maxEval then maxEval = eval; bestMove = m end
				alpha = math.max(alpha, eval)
				if beta <= alpha then break end
			end
			return maxEval, bestMove
		else
			local minEval = math.huge
			for _, m in ipairs(moves) do
				local eval = minimax(makeMove(b, m), depth - 1, alpha, beta, true)
				if eval < minEval then minEval = eval; bestMove = m end
				beta = math.min(beta, eval)
				if beta <= alpha then break end
			end
			return minEval, bestMove
		end
	end

	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "NoxassChessAdvisorGui"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.Parent = CoreGui

	local LogoBtn = Instance.new("TextButton")
	LogoBtn.Name = "ChessLogoBtn"
	LogoBtn.Size = UDim2.new(0, CHESS_CONFIG.LogoSize, 0, CHESS_CONFIG.LogoSize)
	LogoBtn.Position = UDim2.new(0, 16, 0.28, 0)
	LogoBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
	LogoBtn.Text = "♟️"
	LogoBtn.TextSize = 24
	LogoBtn.Font = Enum.Font.GothamBold
	LogoBtn.TextColor3 = Color3.fromRGB(240, 244, 248)
	LogoBtn.Parent = ScreenGui
	Instance.new("UICorner", LogoBtn).CornerRadius = UDim.new(0, CHESS_CONFIG.LogoSize / 2)

	local ChatFrame = Instance.new("Frame")
	ChatFrame.Name = "ChessAiChatFrame"
	ChatFrame.Size = UDim2.new(0, 290, 0, 275)
	ChatFrame.Position = UDim2.new(0, 72, 0.16, 0)
	ChatFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
	ChatFrame.Visible = ChessState.ChatOpen
	ChatFrame.Active = true
	ChatFrame.Parent = ScreenGui
	Instance.new("UICorner", ChatFrame).CornerRadius = UDim.new(0, 14)

	local TopBar = Instance.new("Frame")
	TopBar.Size = UDim2.new(1, 0, 0, 40)
	TopBar.BackgroundColor3 = Color3.fromRGB(34, 37, 42)
	TopBar.BorderSizePixel = 0
	TopBar.Parent = ChatFrame
	Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 14)

	local TitleLbl = Instance.new("TextLabel")
	TitleLbl.Size = UDim2.new(1, -44, 1, 0)
	TitleLbl.Position = UDim2.new(0, 12, 0, 0)
	TitleLbl.BackgroundTransparency = 1
	TitleLbl.Text = "♟️ Trợ lý AI Cờ Vua"
	TitleLbl.TextColor3 = Color3.fromRGB(238, 241, 245)
	TitleLbl.Font = Enum.Font.GothamBold
	TitleLbl.TextSize = 14
	TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	TitleLbl.Parent = TopBar

	local CloseBtn = Instance.new("TextButton")
	CloseBtn.Size = UDim2.new(0, 26, 0, 26)
	CloseBtn.Position = UDim2.new(1, -33, 0.5, -13)
	CloseBtn.BackgroundColor3 = Color3.fromRGB(48, 52, 60)
	CloseBtn.Text = "✕"
	CloseBtn.TextColor3 = Color3.fromRGB(238, 241, 245)
	CloseBtn.Font = Enum.Font.GothamBold
	CloseBtn.TextSize = 12
	CloseBtn.Parent = TopBar
	Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)

	do
		local dragging, dragInput, dragStart, startPos
		TopBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				dragInput = input
				dragStart = input.Position
				startPos = ChatFrame.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if input == dragInput and dragging then
				local delta = input.Position - dragStart
				ChatFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input == dragInput then dragging = false; dragInput = nil end
		end)
	end

	local SideBar = Instance.new("Frame")
	SideBar.Size = UDim2.new(1, -16, 0, 30)
	SideBar.Position = UDim2.new(0, 8, 0, 46)
	SideBar.BackgroundTransparency = 1
	SideBar.Parent = ChatFrame

	local SideBtn = Instance.new("TextButton")
	SideBtn.Size = UDim2.new(0.48, 0, 1, 0)
	SideBtn.BackgroundColor3 = Color3.fromRGB(46, 50, 56)
	SideBtn.Text = "Phe: Trắng ♔"
	SideBtn.TextColor3 = Color3.fromRGB(238, 241, 245)
	SideBtn.Font = Enum.Font.GothamSemibold
	SideBtn.TextSize = 12
	SideBtn.Parent = SideBar
	Instance.new("UICorner", SideBtn).CornerRadius = UDim.new(0, 8)

	local AutoBtn = Instance.new("TextButton")
	AutoBtn.Size = UDim2.new(0.49, 0, 1, 0)
	AutoBtn.Position = UDim2.new(0.51, 0, 0, 0)
	AutoBtn.BackgroundColor3 = Color3.fromRGB(46, 50, 56)
	AutoBtn.Text = "Tự soi: OFF"
	AutoBtn.TextColor3 = Color3.fromRGB(165, 170, 178)
	AutoBtn.Font = Enum.Font.GothamSemibold
	AutoBtn.TextSize = 12
	AutoBtn.Parent = SideBar
	Instance.new("UICorner", AutoBtn).CornerRadius = UDim.new(0, 8)

	local ChatScroll = Instance.new("ScrollingFrame")
	ChatScroll.Size = UDim2.new(1, -16, 1, -126)
	ChatScroll.Position = UDim2.new(0, 8, 0, 82)
	ChatScroll.BackgroundColor3 = Color3.fromRGB(30, 33, 39)
	ChatScroll.BorderSizePixel = 0
	ChatScroll.ScrollBarThickness = 4
	ChatScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ChatScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	ChatScroll.Parent = ChatFrame
	Instance.new("UICorner", ChatScroll).CornerRadius = UDim.new(0, 10)

	local ChatLayout = Instance.new("UIListLayout")
	ChatLayout.Padding = UDim.new(0, 6)
	ChatLayout.SortOrder = Enum.SortOrder.LayoutOrder
	ChatLayout.Parent = ChatScroll

	local ChatPad = Instance.new("UIPadding")
	ChatPad.PaddingTop = UDim.new(0, 8)
	ChatPad.PaddingBottom = UDim.new(0, 8)
	ChatPad.PaddingLeft = UDim.new(0, 8)
	ChatPad.PaddingRight = UDim.new(0, 8)
	ChatPad.Parent = ChatScroll

	local msgOrder = 0
	local function pushChatMessage(sender, text, accentColor)
		msgOrder += 1
		local bubble = Instance.new("Frame")
		bubble.LayoutOrder = msgOrder
		bubble.Size = UDim2.new(1, -4, 0, 0)
		bubble.AutomaticSize = Enum.AutomaticSize.Y
		bubble.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
		bubble.Parent = ChatScroll
		Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 8)

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = bubble

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 0)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.TextWrapped = true
		lbl.RichText = true
		lbl.Text = "<b>" .. sender .. ":</b> " .. text
		lbl.TextColor3 = accentColor or Color3.fromRGB(238, 241, 245)
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = bubble

		task.defer(function()
			ChatScroll.CanvasPosition = Vector2.new(0, ChatScroll.AbsoluteCanvasSize.Y)
		end)
	end

	local ScanBtn = Instance.new("TextButton")
	ScanBtn.Size = UDim2.new(1, -16, 0, 34)
	ScanBtn.Position = UDim2.new(0, 8, 1, -40)
	ScanBtn.BackgroundColor3 = Color3.fromRGB(65, 120, 175)
	ScanBtn.Text = "🔍 Soi bàn cờ & Gợi ý nước đi"
	ScanBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
	ScanBtn.Font = Enum.Font.GothamBold
	ScanBtn.TextSize = 13
	ScanBtn.Parent = ChatFrame
	Instance.new("UICorner", ScanBtn).CornerRadius = UDim.new(0, 10)

	local function analyzeAndReply(isAuto)
		local board, err = scanNearestChessBoard()
		if not board then
			if not isAuto then
				pushChatMessage("AI Cờ Vua", err, Color3.fromRGB(255, 190, 140))
			end
			return
		end

		local hashParts = { ChessState.MySide }
		for r = 1, 8 do
			table.insert(hashParts, table.concat(board[r], ""))
		end
		local boardHash = table.concat(hashParts, "|")
		if isAuto and boardHash == ChessState.LastBoardHash then return end
		ChessState.LastBoardHash = boardHash

		local evalScore, bestMove = minimax(board, CHESS_CONFIG.SearchDepth, -math.huge, math.huge, ChessState.MySide == "w")
		if not bestMove then
			pushChatMessage("AI Cờ Vua", "Không tìm được nước đi hợp lệ (kiểm tra lại phe Trắng/Đen nhé!).", Color3.fromRGB(255, 190, 140))
			return
		end

		local movingPiece = board[bestMove.r1][bestMove.c1]
		local fromSq = coordToAlgebraic(bestMove.r1, bestMove.c1)
		local toSq = coordToAlgebraic(bestMove.r2, bestMove.c2)
		local pieceName = PIECE_VN_NAME[movingPiece] or "Quân"

		local reason = "kiểm soát thế trận tốt hơn."
		if bestMove.captured ~= "." then
			reason = "ăn được quân <b>" .. (PIECE_VN_NAME[bestMove.captured] or "địch") .. "</b> của đối thủ!"
		elseif (bestMove.r2 == 4 or bestMove.r2 == 5) and (bestMove.c2 == 4 or bestMove.c2 == 5) then
			reason = "chiếm giữ ô trung tâm quan trọng."
		end

		pushChatMessage(
			"AI Cờ Vua",
			string.format("Đi <b>%s</b> từ <b>%s → %s</b> để %s (Điểm thế cờ: %+d)", pieceName, fromSq, toSq, reason, evalScore),
			Color3.fromRGB(165, 235, 195)
		)
	end

	SideBtn.MouseButton1Click:Connect(function()
		if ChessState.MySide == "w" then
			ChessState.MySide = "b"
			SideBtn.Text = "Phe: Đen ♚"
		else
			ChessState.MySide = "w"
			SideBtn.Text = "Phe: Trắng ♔"
		end
		ChessState.LastBoardHash = ""
		pushChatMessage("Hệ thống", "Đã đổi sang soi cho " .. (ChessState.MySide == "w" and "phe Trắng ♔" or "phe Đen ♚"))
	end)

	AutoBtn.MouseButton1Click:Connect(function()
		ChessState.AutoSuggest = not ChessState.AutoSuggest
		AutoBtn.Text = ChessState.AutoSuggest and "Tự soi: ON" or "Tự soi: OFF"
		AutoBtn.TextColor3 = ChessState.AutoSuggest and Color3.fromRGB(165, 235, 195) or Color3.fromRGB(165, 170, 178)
		pushChatMessage("AI Cờ Vua", ChessState.AutoSuggest and "Đã bật chế độ tự soi bàn cờ liên tục!" or "Đã tắt tự soi.")
	end)

	ScanBtn.MouseButton1Click:Connect(function() analyzeAndReply(false) end)
	LogoBtn.MouseButton1Click:Connect(function()
		ChessState.ChatOpen = not ChessState.ChatOpen
		ChatFrame.Visible = ChessState.ChatOpen
	end)
	CloseBtn.MouseButton1Click:Connect(function()
		ChessState.ChatOpen = false
		ChatFrame.Visible = false
	end)

	task.spawn(function()
		while ScreenGui.Parent do
			task.wait(CHESS_CONFIG.AutoSuggestInterval)
			if ChessState.AutoSuggest and ChessState.ChatOpen then
				analyzeAndReply(true)
			end
		end
	end)

	pushChatMessage("AI Cờ Vua", "Chào Chủ nhân! Bấm <b>🔍 Soi bàn cờ & Gợi ý nước đi</b> để mình phân tích nước đi tốt nhất nha~")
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
		Badge = "Noxass Hub v1.3",
		PlaceIds = {},
		Launch = function()
			loadRemoteOrFallback("Noxass-hubv1.1.lua", nil)
		end
	},
	{
		Id = "AureusChessClub",
		Title = "Câu lạc bộ cờ vua",
		Badge = "AI Cờ Vua ♟️",
		PlaceIds = {},
		Launch = function()
			loadRemoteOrFallback("Chess.ai.noxass-hub.lua", runChessAiFallback)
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
MainPanel.Size = UDim2.new(0, 270, 0, 250)
MainPanel.Position = UDim2.new(0.5, -135, 0.5, -125)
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

notify("Đã mở Menu Script Noxass Hub (kèm AI Cờ Vua ♟️)!")
