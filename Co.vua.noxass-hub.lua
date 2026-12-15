local Players = game:GetService("Players")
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

local CONFIG = {
	LogoSize = 46,
	SearchDepth = 3,
	MaxFrontDistance = 35,
	MinForwardDot = -0.2,
	MinPiecesRequired = 2,
	AutoSuggestInterval = 2.0,
}

local State = {
	ChatOpen = true,
	MySide = "w",
	AutoSuggest = false,
	LastBoardHash = "",
}

local ArrowFolder = Instance.new("Folder")
ArrowFolder.Name = "NoxassChessArrowFolder"
ArrowFolder.Parent = CoreGui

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

local function clearMoveArrow()
	for _, child in ipairs(ArrowFolder:GetChildren()) do
		pcall(function() child:Destroy() end)
	end
end

local function drawMoveArrow(fromPos, toPos)
	clearMoveArrow()
	if not fromPos or not toPos then return end

	pcall(function()
		local startPt = fromPos + Vector3.new(0, 0.85, 0)
		local endPt = toPos + Vector3.new(0, 0.85, 0)
		local diff = endPt - startPt
		local dist = diff.Magnitude
		if dist < 0.05 then return end

		local dir = diff.Unit
		local shaftLen = math.max(0.2, dist - 0.8)
		local shaftMid = startPt + dir * (shaftLen * 0.5)

		local shaft = Instance.new("Part")
		shaft.Name = "ChessArrowShaft"
		shaft.Material = Enum.Material.Neon
		shaft.Color = Color3.fromRGB(255, 215, 65)
		shaft.CanCollide = false
		shaft.Anchored = true
		shaft.Size = Vector3.new(0.24, 0.24, shaftLen)
		shaft.CFrame = CFrame.lookAt(shaftMid, endPt)
		shaft.Parent = ArrowFolder

		local tipPos = startPt + dir * (shaftLen + 0.4)
		local tip = Instance.new("Part")
		tip.Name = "ChessArrowTip"
		tip.Shape = Enum.PartType.Cone
		tip.Material = Enum.Material.Neon
		tip.Color = Color3.fromRGB(255, 95, 95)
		tip.CanCollide = false
		tip.Anchored = true
		tip.Size = Vector3.new(0.95, 0.65, 0.65)
		tip.CFrame = CFrame.lookAt(tipPos, endPt) * CFrame.Angles(0, math.rad(90), 0)
		tip.Parent = ArrowFolder
	end)
end

local function parsePieceCode(nameStr)
	local s = string.lower(nameStr or "")
	local isBlack = string.find(s, "black") or string.find(s, "dark") or string.find(s, "purple") or string.find(s, "_b") or string.find(s, "b_")
	local isWhite = string.find(s, "white") or string.find(s, "light") or string.find(s, "_w") or string.find(s, "w_")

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

local function isBoardLikeObject(obj)
	local s = string.lower(obj.Name or "")
	return string.find(s, "chess") or string.find(s, "board") or string.find(s, "square") or string.find(s, "tile")
end

local function getObjectPos(obj)
	if obj:IsA("BasePart") then
		return obj.Position
	elseif obj:IsA("Model") then
		if obj.PrimaryPart then
			return obj.PrimaryPart.Position
		end
		local part = obj:FindFirstChildWhichIsA("BasePart", true)
		return part and part.Position or nil
	end
	return nil
end

local function scanBoardInFrontOfPlayer()
	local char = LocalPlayer.Character
	local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart"))
	if not root then
		clearMoveArrow()
		return nil, nil, "Không tìm thấy nhân vật nên chưa soi được."
	end

	local origin = root.Position
	local lookDir = root.CFrame.LookVector.Unit
	local cam = Workspace.CurrentCamera
	local camLook = cam and cam.CFrame.LookVector.Unit or lookDir

	local frontBoardAnchor = nil
	local bestBoardDist = CONFIG.MaxFrontDistance
	local frontPieces = {}
	local sampleNames = {}

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if (obj:IsA("BasePart") or obj:IsA("Model")) and not Players:GetPlayerFromCharacter(obj) then
			local pos = getObjectPos(obj)
			if pos then
				local rel = pos - origin
				local dist = rel.Magnitude
				if dist > 0.2 and dist <= CONFIG.MaxFrontDistance then
					local unitRel = rel.Unit
					local dot = math.max(lookDir:Dot(unitRel), camLook:Dot(unitRel))
					if dot >= CONFIG.MinForwardDot then
						if isBoardLikeObject(obj) and dist < bestBoardDist then
							bestBoardDist = dist
							frontBoardAnchor = pos
						end

						local code = parsePieceCode(obj.Name)
						if not code and obj.Parent and obj.Parent ~= Workspace then
							code = parsePieceCode(obj.Parent.Name)
						end
						if code then
							table.insert(frontPieces, { code = code, pos = pos, dist = dist })
							if #sampleNames < 5 then
								table.insert(sampleNames, obj.Name)
							end
						end
					end
				end
			end
		end
	end

	if #frontPieces < CONFIG.MinPiecesRequired then
		clearMoveArrow()
		local info = frontBoardAnchor and "Có bàn cờ trước mặt nhưng chưa nhận diện được tên quân cờ trong game."
			or "Chưa thấy bàn cờ hoặc quân cờ nào ở trước mặt (hãy quay mặt/camera thẳng vào bàn cờ nhé)."
		return nil, nil, info
	end

	local minX, maxX = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, item in ipairs(frontPieces) do
		minX = math.min(minX, item.pos.X)
		maxX = math.max(maxX, item.pos.X)
		minZ = math.min(minZ, item.pos.Z)
		maxZ = math.max(maxZ, item.pos.Z)
	end

	local spanX = math.max(maxX - minX, 2)
	local spanZ = math.max(maxZ - minZ, 2)
	local midZ = (minZ + maxZ) * 0.5
	local centerY = frontPieces[1].pos.Y

	local board = {}
	local sqPos = {}
	for r = 1, 8 do
		board[r] = {}
		sqPos[r] = {}
		for c = 1, 8 do
			board[r][c] = "."
			local wx = minX + ((c - 0.5) / 8) * spanX
			local wz = minZ + ((r - 0.5) / 8) * spanZ
			sqPos[r][c] = Vector3.new(wx, centerY, wz)
		end
	end

	for _, item in ipairs(frontPieces) do
		local c = math.clamp(math.floor(((item.pos.X - minX) / spanX) * 7.99) + 1, 1, 8)
		local r = math.clamp(math.floor(((item.pos.Z - minZ) / spanZ) * 7.99) + 1, 1, 8)
		local code = item.code
		if string.upper(code) == code and item.pos.Z < midZ - (spanZ * 0.15) then
			code = string.lower(code)
		end
		board[r][c] = code
		sqPos[r][c] = item.pos
	end

	return board, sqPos, nil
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
LogoBtn.Size = UDim2.new(0, CONFIG.LogoSize, 0, CONFIG.LogoSize)
LogoBtn.Position = UDim2.new(0, 16, 0.28, 0)
LogoBtn.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
LogoBtn.Text = "♟️"
LogoBtn.TextSize = 24
LogoBtn.Font = Enum.Font.GothamBold
LogoBtn.TextColor3 = Color3.fromRGB(240, 244, 248)
LogoBtn.Parent = ScreenGui
Instance.new("UICorner", LogoBtn).CornerRadius = UDim.new(0, CONFIG.LogoSize / 2)

local ChatFrame = Instance.new("Frame")
ChatFrame.Name = "ChessAiChatFrame"
ChatFrame.Size = UDim2.new(0, 290, 0, 275)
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
	local ok = pcall(function()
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
		lbl.Text = "<b>" .. tostring(sender) .. ":</b> " .. tostring(text)
		lbl.TextColor3 = accentColor or Color3.fromRGB(238, 241, 245)
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = bubble

		task.defer(function()
			ChatScroll.CanvasPosition = Vector2.new(0, ChatScroll.AbsoluteCanvasSize.Y)
		end)
	end)
	if not ok then
		warn("Lỗi hiển thị tin nhắn chat AI:", text)
	end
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
	local ok, board, sqPos, err = pcall(scanBoardInFrontOfPlayer)
	if not ok then
		clearMoveArrow()
		pushChatMessage("AI Cờ Vua", "Lỗi khi quét bàn cờ: " .. tostring(board), Color3.fromRGB(255, 140, 140))
		return
	end
	if not board or not sqPos then
		if not isAuto then
			pushChatMessage("AI Cờ Vua", err or "Chưa thấy bàn cờ trước mặt.", Color3.fromRGB(255, 190, 140))
		end
		return
	end

	local hashParts = { State.MySide }
	for r = 1, 8 do
		table.insert(hashParts, table.concat(board[r], ""))
	end
	local boardHash = table.concat(hashParts, "|")
	if isAuto and boardHash == State.LastBoardHash then
		return
	end
	State.LastBoardHash = boardHash

	local evalOk, evalScore, bestMove = pcall(minimax, board, CONFIG.SearchDepth, -math.huge, math.huge, State.MySide == "w")
	if not evalOk or not bestMove then
		clearMoveArrow()
		pushChatMessage("AI Cờ Vua", "Có bàn cờ trước mặt nhưng chưa tìm được nước đi hợp lệ cho phe hiện tại.", Color3.fromRGB(255, 190, 140))
		return
	end

	drawMoveArrow(sqPos[bestMove.r1][bestMove.c1], sqPos[bestMove.r2][bestMove.c2])

	local movingPiece = board[bestMove.r1][bestMove.c1]
	local fromSq = coordToAlgebraic(bestMove.r1, bestMove.c1)
	local toSq = coordToAlgebraic(bestMove.r2, bestMove.c2)
	local pieceName = PIECE_VN_NAME[movingPiece] or "Quân"

	local reason = "kiểm soát thế trận tốt hơn."
	if bestMove.captured ~= "." then
		reason = "ăn <b>" .. (PIECE_VN_NAME[bestMove.captured] or "quân địch") .. "</b>!"
	elseif (bestMove.r2 == 4 or bestMove.r2 == 5) and (bestMove.c2 == 4 or bestMove.c2 == 5) then
		reason = "chiếm ô trung tâm."
	end

	pushChatMessage(
		"AI Cờ Vua",
		string.format("➤ Mũi tên chỉ: <b>%s (%s → %s)</b> để %s (Điểm: %+d)", pieceName, fromSq, toSq, reason, evalScore or 0),
		Color3.fromRGB(165, 235, 195)
	)
end

SideBtn.MouseButton1Click:Connect(function()
	if State.MySide == "w" then
		State.MySide = "b"
		SideBtn.Text = "Phe: Đen ♚"
	else
		State.MySide = "w"
		SideBtn.Text = "Phe: Trắng ♔"
	end
	State.LastBoardHash = ""
	pushChatMessage("Hệ thống", "Đã đổi sang soi cho " .. (State.MySide == "w" and "phe Trắng ♔" or "phe Đen ♚"))
end)

AutoBtn.MouseButton1Click:Connect(function()
	State.AutoSuggest = not State.AutoSuggest
	AutoBtn.Text = State.AutoSuggest and "Tự soi: ON" or "Tự soi: OFF"
	AutoBtn.TextColor3 = State.AutoSuggest and Color3.fromRGB(165, 235, 195) or Color3.fromRGB(165, 170, 178)
	pushChatMessage("AI Cờ Vua", State.AutoSuggest and "Đã bật tự soi khi có bàn cờ trước mặt!" or "Đã tắt tự soi.")
end)

ScanBtn.MouseButton1Click:Connect(function()
	analyzeAndReply(false)
end)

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
		task.wait(CONFIG.AutoSuggestInterval)
		if State.AutoSuggest and State.ChatOpen then
			analyzeAndReply(true)
		end
	end
end)

pushChatMessage("AI Cờ Vua", "Ngồi đối diện bàn cờ rồi bấm <b>🔍 Soi bàn cờ & Gợi ý nước đi</b> nha Chủ nhân~")
