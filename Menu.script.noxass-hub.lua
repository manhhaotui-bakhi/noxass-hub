local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

for _, name in ipairs({ "NoxassChessAdvisorGui", "NoxassChessArrowFolder" }) do
	local old = CoreGui:FindFirstChild(name)
	if old then
		pcall(function() old:Destroy() end)
	end
end

local CHESS_CONFIG = {
	LogoSize = 46,
	SearchDepth = 3,
	MaxScanRadius = 45,
	AutoSuggestInterval = 2.5,
}

local State = {
	ChatOpen = true,
	MySide = "w",
	AutoSuggest = false,
	ShowArrow = true,
	LastBoardHash = "",
	BoardBounds = nil,
	LastMove = nil,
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

-- =================== MUI TEN 3D & 2D CHI NUOC DI ===================
local ArrowFolder = Instance.new("Folder")
ArrowFolder.Name = "NoxassChessArrowFolder"
ArrowFolder.Parent = CoreGui

local fromMarkerPart = Instance.new("Part")
fromMarkerPart.Name = "FromSquareMarker"
fromMarkerPart.Shape = Enum.PartType.Cylinder
fromMarkerPart.Material = Enum.Material.Neon
fromMarkerPart.Color = Color3.fromRGB(255, 210, 75)
fromMarkerPart.Transparency = 0.35
fromMarkerPart.CanCollide = false
fromMarkerPart.Anchored = true
fromMarkerPart.Size = Vector3.new(0.4, 2.2, 2.2)
fromMarkerPart.Parent = ArrowFolder

local toMarkerPart = Instance.new("Part")
toMarkerPart.Name = "ToSquareMarker"
toMarkerPart.Shape = Enum.PartType.Cylinder
toMarkerPart.Material = Enum.Material.Neon
toMarkerPart.Color = Color3.fromRGB(75, 235, 145)
toMarkerPart.Transparency = 0.25
toMarkerPart.CanCollide = false
toMarkerPart.Anchored = true
toMarkerPart.Size = Vector3.new(0.6, 2.5, 2.5)
toMarkerPart.Parent = ArrowFolder

local shaftPart = Instance.new("Part")
shaftPart.Name = "MoveArrowShaft"
shaftPart.Material = Enum.Material.Neon
shaftPart.Color = Color3.fromRGB(80, 220, 255)
shaftPart.Transparency = 0.2
shaftPart.CanCollide = false
shaftPart.Anchored = true
shaftPart.Size = Vector3.new(0.35, 0.35, 1)
shaftPart.Parent = ArrowFolder

local headConePart = Instance.new("Part")
headConePart.Name = "MoveArrowHead"
headConePart.Material = Enum.Material.Neon
headConePart.Color = Color3.fromRGB(80, 255, 165)
headConePart.Transparency = 0.1
headConePart.CanCollide = false
headConePart.Anchored = true
headConePart.Size = Vector3.new(1.1, 0.45, 1.3)
headConePart.Parent = ArrowFolder

local function clearArrowVisuals()
	for _, p in ipairs({ fromMarkerPart, toMarkerPart, shaftPart, headConePart }) do
		if p and p.Parent then
			pcall(function() p.Parent = nil end)
		end
	end
end

local function cellToWorldPos(r, c, bounds)
	if not bounds then return nil end
	local fx = (c - 0.5) / 8
	local fz = (r - 0.5) / 8
	local wx = bounds.minX + (fx * bounds.spanX)
	local wz = bounds.minZ + (fz * bounds.spanZ)
	return Vector3.new(wx, bounds.y + 0.8, wz)
end

local function updateMoveArrow3D(move, bounds)
	if not State.ShowArrow or not move or not bounds then
		clearArrowVisuals()
		return
	end

	local pFrom = cellToWorldPos(move.r1, move.c1, bounds)
	local pTo = cellToWorldPos(move.r2, move.c2, bounds)
	if not pFrom or not pTo then
		clearArrowVisuals()
		return
	end

	pcall(function()
		fromMarkerPart.Parent = ArrowFolder
		fromMarkerPart.CFrame = CFrame.new(pFrom) * CFrame.Angles(0, 0, math.rad(90))

		toMarkerPart.Parent = ArrowFolder
		toMarkerPart.CFrame = CFrame.new(pTo + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90))

		local delta = pTo - pFrom
		local dist = math.max(delta.Magnitude, 0.2)
		local dir = delta.Unit

		shaftPart.Parent = ArrowFolder
		shaftPart.Size = Vector3.new(0.32, 0.32, dist)
		shaftPart.CFrame = CFrame.lookAt(pFrom + (dir * (dist * 0.5)) + Vector3.new(0, 0.6, 0), pTo + Vector3.new(0, 0.6, 0))

		headConePart.Parent = ArrowFolder
		headConePart.CFrame = CFrame.lookAt(pTo + Vector3.new(0, 0.75, 0), pTo + dir + Vector3.new(0, 0.75, 0))
	end)
end

-- =================== NHAN DIEN QUAN CO TU MAP ===================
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
	local sumY, countY = 0, 0
	for _, item in ipairs(rawPieces) do
		minX = math.min(minX, item.pos.X)
		maxX = math.max(maxX, item.pos.X)
		minZ = math.min(minZ, item.pos.Z)
		maxZ = math.max(maxZ, item.pos.Z)
		sumY += item.pos.Y
		countY += 1
	end

	local spanX = math.max(maxX - minX, 1)
	local spanZ = math.max(maxZ - minZ, 1)
	local bounds = {
		minX = minX,
		maxX = maxX,
		minZ = minZ,
		maxZ = maxZ,
		spanX = spanX,
		spanZ = spanZ,
		y = countY > 0 and (sumY / countY) or 0,
	}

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

	return board, nil, bounds
end

-- =================== BO NAO AI CO VUA (MINIMAX ALPHA-BETA) ===================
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

-- =================== GIAO DIEN LOGO ♟️ & KHUNG CHAT AI ===================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NoxassChessAdvisorGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreGui

-- Mui ten 2D tren man hinh chi tu o di den o dich
local Arrow2DLine = Instance.new("Frame")
Arrow2DLine.Name = "ChessScreenArrowLine"
Arrow2DLine.BackgroundColor3 = Color3.fromRGB(80, 235, 175)
Arrow2DLine.BorderSizePixel = 0
Arrow2DLine.AnchorPoint = Vector2.new(0.5, 0.5)
Arrow2DLine.Visible = false
Arrow2DLine.ZIndex = 5
Arrow2DLine.Parent = ScreenGui

local FromTag2D = Instance.new("TextLabel")
FromTag2D.Size = UDim2.new(0, 68, 0, 22)
FromTag2D.BackgroundColor3 = Color3.fromRGB(45, 42, 24)
FromTag2D.TextColor3 = Color3.fromRGB(255, 220, 95)
FromTag2D.Font = Enum.Font.GothamBold
FromTag2D.TextSize = 11
FromTag2D.Visible = false
FromTag2D.ZIndex = 6
FromTag2D.Parent = ScreenGui
Instance.new("UICorner", FromTag2D).CornerRadius = UDim.new(0, 6)

local ToTag2D = Instance.new("TextLabel")
ToTag2D.Size = UDim2.new(0, 74, 0, 22)
ToTag2D.BackgroundColor3 = Color3.fromRGB(22, 52, 38)
ToTag2D.TextColor3 = Color3.fromRGB(115, 245, 165)
ToTag2D.Font = Enum.Font.GothamBold
ToTag2D.TextSize = 11
ToTag2D.Visible = false
ToTag2D.ZIndex = 6
ToTag2D.Parent = ScreenGui
Instance.new("UICorner", ToTag2D).CornerRadius = UDim.new(0, 6)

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
ChatFrame.Size = UDim2.new(0, 295, 0, 285)
ChatFrame.Position = UDim2.new(0, 72, 0.16, 0)
ChatFrame.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
ChatFrame.Visible = State.ChatOpen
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

local ControlBar = Instance.new("Frame")
ControlBar.Size = UDim2.new(1, -16, 0, 30)
ControlBar.Position = UDim2.new(0, 8, 0, 46)
ControlBar.BackgroundTransparency = 1
ControlBar.Parent = ChatFrame

local SideBtn = Instance.new("TextButton")
SideBtn.Size = UDim2.new(0.32, 0, 1, 0)
SideBtn.BackgroundColor3 = Color3.fromRGB(46, 50, 56)
SideBtn.Text = "Trắng ♔"
SideBtn.TextColor3 = Color3.fromRGB(238, 241, 245)
SideBtn.Font = Enum.Font.GothamSemibold
SideBtn.TextSize = 11
SideBtn.Parent = ControlBar
Instance.new("UICorner", SideBtn).CornerRadius = UDim.new(0, 8)

local AutoBtn = Instance.new("TextButton")
AutoBtn.Size = UDim2.new(0.33, 0, 1, 0)
AutoBtn.Position = UDim2.new(0.335, 0, 0, 0)
AutoBtn.BackgroundColor3 = Color3.fromRGB(46, 50, 56)
AutoBtn.Text = "Tự soi: OFF"
AutoBtn.TextColor3 = Color3.fromRGB(165, 170, 178)
AutoBtn.Font = Enum.Font.GothamSemibold
AutoBtn.TextSize = 11
AutoBtn.Parent = ControlBar
Instance.new("UICorner", AutoBtn).CornerRadius = UDim.new(0, 8)

local ArrowToggleBtn = Instance.new("TextButton")
ArrowToggleBtn.Size = UDim2.new(0.32, 0, 1, 0)
ArrowToggleBtn.Position = UDim2.new(0.68, 0, 0, 0)
ArrowToggleBtn.BackgroundColor3 = Color3.fromRGB(45, 95, 75)
ArrowToggleBtn.Text = "Mũi tên: ON"
ArrowToggleBtn.TextColor3 = Color3.fromRGB(165, 235, 195)
ArrowToggleBtn.Font = Enum.Font.GothamSemibold
ArrowToggleBtn.TextSize = 11
ArrowToggleBtn.Parent = ControlBar
Instance.new("UICorner", ArrowToggleBtn).CornerRadius = UDim.new(0, 8)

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
ScanBtn.Text = "🔍 Soi bàn cờ & Chỉ mũi tên nước đi"
ScanBtn.TextColor3 = Color3.fromRGB(245, 248, 252)
ScanBtn.Font = Enum.Font.GothamBold
ScanBtn.TextSize = 13
ScanBtn.Parent = ChatFrame
Instance.new("UICorner", ScanBtn).CornerRadius = UDim.new(0, 10)

local function analyzeAndReply(isAuto)
	local board, err, bounds = scanNearestChessBoard()
	if not board then
		if not isAuto then
			pushChatMessage("AI Cờ Vua", err, Color3.fromRGB(255, 190, 140))
		end
		return
	end

	State.BoardBounds = bounds

	local hashParts = { State.MySide }
	for r = 1, 8 do
		table.insert(hashParts, table.concat(board[r], ""))
	end
	local boardHash = table.concat(hashParts, "|")
	if isAuto and boardHash == State.LastBoardHash then
		return
	end
	State.LastBoardHash = boardHash

	local evalScore, bestMove = minimax(board, CHESS_CONFIG.SearchDepth, -math.huge, math.huge, State.MySide == "w")
	if not bestMove then
		pushChatMessage("AI Cờ Vua", "Không tìm được nước đi hợp lệ (kiểm tra lại phe Trắng/Đen nhé!).", Color3.fromRGB(255, 190, 140))
		return
	end

	State.LastMove = bestMove
	updateMoveArrow3D(bestMove, bounds)

	local movingPiece = board[bestMove.r1][bestMove.c1]
	local fromSq = coordToAlgebraic(bestMove.r1, bestMove.c1)
	local toSq = coordToAlgebraic(bestMove.r2, bestMove.c2)
	local pieceName = PIECE_VN_NAME[movingPiece] or "Quân"

	local reason = "kiểm soát thế trận tốt hơn."
	if bestMove.captured ~= "." then
		reason = "ăn <b>" .. (PIECE_VN_NAME[bestMove.captured] or "địch") .. "</b>!"
	elseif (bestMove.r2 == 4 or bestMove.r2 == 5) and (bestMove.c2 == 4 or bestMove.c2 == 5) then
		reason = "chiếm ô trung tâm."
	end

	pushChatMessage(
		"AI Cờ Vua",
		string.format("Mũi tên chỉ: <b>%s</b> từ <b>%s → %s</b> để %s (%+d)", pieceName, fromSq, toSq, reason, evalScore),
		Color3.fromRGB(165, 235, 195)
	)
end

RunService.RenderStepped:Connect(function()
	if not State.ShowArrow or not State.LastMove or not State.BoardBounds then
		Arrow2DLine.Visible = false
		FromTag2D.Visible = false
		ToTag2D.Visible = false
		return
	end

	local cam = Workspace.CurrentCamera
	local pFrom = cellToWorldPos(State.LastMove.r1, State.LastMove.c1, State.BoardBounds)
	local pTo = cellToWorldPos(State.LastMove.r2, State.LastMove.c2, State.BoardBounds)
	if not cam or not pFrom or not pTo then return end

	local sFrom, onScreenFrom = cam:WorldToViewportPoint(pFrom)
	local sTo, onScreenTo = cam:WorldToViewportPoint(pTo)
	if not onScreenFrom or not onScreenTo or sFrom.Z <= 0 or sTo.Z <= 0 then
		Arrow2DLine.Visible = false
		FromTag2D.Visible = false
		ToTag2D.Visible = false
		return
	end

	local v1 = Vector2.new(sFrom.X, sFrom.Y)
	local v2 = Vector2.new(sTo.X, sTo.Y)
	local diff = v2 - v1
	local len = diff.Magnitude

	Arrow2DLine.Visible = true
	Arrow2DLine.Size = UDim2.new(0, math.max(len, 4), 0, 4)
	Arrow2DLine.Position = UDim2.new(0, (v1.X + v2.X) * 0.5, 0, (v1.Y + v2.Y) * 0.5)
	Arrow2DLine.Rotation = math.deg(math.atan2(diff.Y, diff.X))

	FromTag2D.Visible = true
	FromTag2D.Text = "Từ " .. coordToAlgebraic(State.LastMove.r1, State.LastMove.c1)
	FromTag2D.Position = UDim2.new(0, v1.X - 34, 0, v1.Y - 26)

	ToTag2D.Visible = true
	ToTag2D.Text = "→ " .. coordToAlgebraic(State.LastMove.r2, State.LastMove.c2)
	ToTag2D.Position = UDim2.new(0, v2.X - 37, 0, v2.Y - 26)
end)

SideBtn.MouseButton1Click:Connect(function()
	if State.MySide == "w" then
		State.MySide = "b"
		SideBtn.Text = "Đen ♚"
	else
		State.MySide = "w"
		SideBtn.Text = "Trắng ♔"
	end
	State.LastBoardHash = ""
	pushChatMessage("Hệ thống", "Đã đổi sang phe " .. (State.MySide == "w" and "Trắng ♔" or "Đen ♚"))
end)

AutoBtn.MouseButton1Click:Connect(function()
	State.AutoSuggest = not State.AutoSuggest
	AutoBtn.Text = State.AutoSuggest and "Tự soi: ON" or "Tự soi: OFF"
	AutoBtn.TextColor3 = State.AutoSuggest and Color3.fromRGB(165, 235, 195) or Color3.fromRGB(165, 170, 178)
end)

ArrowToggleBtn.MouseButton1Click:Connect(function()
	State.ShowArrow = not State.ShowArrow
	ArrowToggleBtn.Text = State.ShowArrow and "Mũi tên: ON" or "Mũi tên: OFF"
	ArrowToggleBtn.BackgroundColor3 = State.ShowArrow and Color3.fromRGB(45, 95, 75) or Color3.fromRGB(46, 50, 56)
	if State.ShowArrow then
		updateMoveArrow3D(State.LastMove, State.BoardBounds)
	else
		clearArrowVisuals()
	end
end)

ScanBtn.MouseButton1Click:Connect(function() analyzeAndReply(false) end)
LogoBtn.MouseButton1Click:Connect(function()
	State.ChatOpen = not State.ChatOpen
	ChatFrame.Visible = State.ChatOpen
end)
CloseBtn.MouseButton1Click:Connect(function()
	State.ChatOpen = false
	ChatFrame.Visible = false
end)

task.spawn(function()
	while ScreenGui.Parent do
		task.wait(CHESS_CONFIG.AutoSuggestInterval)
		if State.AutoSuggest and State.ChatOpen then
			analyzeAndReply(true)
		end
	end
end)

pushChatMessage("AI Cờ Vua", "Bấm <b>🔍 Soi bàn cờ & Chỉ mũi tên nước đi</b> để hiện mũi tên chỉ con nào đi tới đâu nha~")
