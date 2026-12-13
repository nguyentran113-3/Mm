-- LocalScript Full: Midnight Mic EQ Floating Menu + Pre-amp + 3-Band EQ + Mega Boost + 3D Emitter
-- Đặt vào StarterPlayerScripts hoặc StarterGui

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

-- ── Helper chuyển đổi dB <-> Linear Gain ──
local function dbToGain(db: number): number
	return 10 ^ (db / 20)
end

-- ── Trạng thái mặc định (theo thông số main.txt / core state) ──
local state = {
	preampDb = 7.6,
	gainLinear = 2.35,
	eqBassDb = 5.5,
	eqMidDb = 2.8,
	eqTrebleDb = 3.8,
	monitorEnabled = true,
	megaBoost = false,
	minimized = false,
}

local savedPreampDb = state.preampDb
local savedGainLinear = state.gainLinear

-- ── Khởi tạo Audio Pipeline (Roblox Audio API) ──
local audioFolder = Instance.new("Folder")
audioFolder.Name = "MidnightMicAudioPipeline"
audioFolder.Parent = playerGui

local function safeNew(className: string, name: string, parent: Instance?): Instance?
	local ok, inst = pcall(function()
		local obj = Instance.new(className)
		obj.Name = name
		obj.Parent = parent or audioFolder
		return obj
	end)
	return ok and inst or nil
end

local function wireNodes(src: Instance?, dst: Instance?, name: string)
	if not src or not dst then return end
	local w = safeNew("Wire", name, audioFolder)
	if w and w:IsA("Wire") then
		w.SourceInstance = src
		w.TargetInstance = dst
	end
end

local micInput = safeNew("AudioDeviceInput", "MicInput", audioFolder) :: AudioDeviceInput?
if micInput then
	micInput.Player = localPlayer
	micInput.Active = true
end

local preampFader = safeNew("AudioFader", "PreAmpFader", audioFolder) :: AudioFader?
local gainFader = safeNew("AudioFader", "MicGainFader", audioFolder) :: AudioFader?
local eqNode = safeNew("AudioEqualizer", "MicEqualizer", audioFolder) :: AudioEqualizer?
local compNode = safeNew("AudioCompressor", "MicSoftCeilingComp", audioFolder) :: AudioCompressor?

local outputNode = safeNew("AudioDeviceOutput", "LocalMonitorOutput", audioFolder) :: AudioDeviceOutput?
if outputNode then
	outputNode.Player = localPlayer
end

local emitter: AudioEmitter? = nil
local emitterWire: Wire? = nil

local function attachEmitterToCharacter(char: Model)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then return end

	if emitterWire then
		emitterWire:Destroy()
		emitterWire = nil
	end
	if emitter then
		emitter:Destroy()
		emitter = nil
	end

	local ok, em = pcall(function()
		local obj = Instance.new("AudioEmitter")
		obj.Name = "MicMegaEmitter"
		obj.Parent = root
		return obj
	end)
	if ok and em and em:IsA("AudioEmitter") then
		emitter = em
		local w = safeNew("Wire", "Wire_To_3DEmitter", audioFolder)
		if w and w:IsA("Wire") then
			w.SourceInstance = compNode or eqNode or gainFader or preampFader
			w.TargetInstance = emitter
			emitterWire = w
		end
	end
end

if localPlayer.Character then
	task.spawn(attachEmitterToCharacter, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(function(char)
	task.spawn(attachEmitterToCharacter, char)
end)

-- Nối dây chuỗi xử lý chính -> LocalMonitorOutput
local prevNode: Instance? = micInput
for _, nextNode in ipairs({ preampFader, gainFader, eqNode, compNode, outputNode }) do
	if nextNode then
		wireNodes(prevNode, nextNode, "Wire_" .. (prevNode and prevNode.Name or "Start") .. "_To_" .. nextNode.Name)
		prevNode = nextNode
	end
end

-- ── Hàm cập nhật thông số Audio ──
local function applyAudioParams()
	if preampFader then
		preampFader.Volume = dbToGain(state.preampDb)
	end
	if gainFader then
		gainFader.Volume = state.gainLinear
	end
	if eqNode then
		pcall(function() (eqNode :: any).LowGain = state.eqBassDb end)
		pcall(function() (eqNode :: any).MidGain = state.eqMidDb end)
		pcall(function() (eqNode :: any).HighGain = state.eqTrebleDb end)
	end
	if compNode then
		pcall(function()
			if state.megaBoost then
				(compNode :: any).Threshold = -45
				(compNode :: any).Ratio = 1.15
				(compNode :: any).Attack = 0.005
				(compNode :: any).Release = 0.08
			else
				(compNode :: any).Threshold = -12
				(compNode :: any).Ratio = 4
				(compNode :: any).Attack = 0.01
				(compNode :: any).Release = 0.15
			end
		end)
	end
	if outputNode then
		pcall(function()
			(outputNode :: any).Muted = not state.monitorEnabled
		end)
	end
end

-- ── Xây dựng Menu Nổi Mượt ──
local gui = Instance.new("ScreenGui")
gui.Name = "MidnightMicFloatingMenu"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local PANEL_WIDTH = 320
local EXPANDED_HEIGHT = 408
local COLLAPSED_HEIGHT = 40

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainPanel"
mainFrame.Size = UDim2.fromOffset(PANEL_WIDTH, EXPANDED_HEIGHT)
mainFrame.Position = UDim2.fromOffset(24, 84)
mainFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = mainFrame

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(70, 82, 115)
stroke.Thickness = 1
stroke.Transparency = 0.35
stroke.Parent = mainFrame

-- Header kéo thả
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, COLLAPSED_HEIGHT)
header.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
header.BorderSizePixel = 0
header.Parent = mainFrame

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 12)
headerCorner.Parent = header

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -86, 1, 0)
titleLabel.Position = UDim2.fromOffset(14, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextColor3 = Color3.fromRGB(235, 240, 255)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "MIDNIGHT MIC EQ"
titleLabel.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(28, 24)
minBtn.Position = UDim2.new(1, -72, 0.5, -12)
minBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 60)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.TextColor3 = Color3.fromRGB(220, 226, 245)
minBtn.Text = "-"
minBtn.Parent = header

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 6)
minCorner.Parent = minBtn

local monBtn = Instance.new("TextButton")
monBtn.Size = UDim2.fromOffset(38, 24)
monBtn.Position = UDim2.new(1, -40, 0.5, -12)
monBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 95)
monBtn.Font = Enum.Font.GothamBold
monBtn.TextSize = 10
monBtn.TextColor3 = Color3.new(1, 1, 1)
monBtn.Text = "MON"
monBtn.Parent = header

local monCorner = Instance.new("UICorner")
monCorner.CornerRadius = UDim.new(0, 6)
monCorner.Parent = monBtn

-- Kéo thả mượt
local dragging = false
local dragStartPos = Vector2.zero
local panelStartPos = mainFrame.Position
local targetPanelPos = mainFrame.Position

header.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
		dragging = true
		dragStartPos = Vector2.new(input.Position.X, input.Position.Y)
		panelStartPos = mainFrame.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
		local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStartPos
		targetPanelPos = UDim2.fromOffset(panelStartPos.X.Offset + delta.X, panelStartPos.Y.Offset + delta.Y)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
		dragging = false
	end
end)

-- Vùng nội dung
local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, -24, 1, -52)
body.Position = UDim2.fromOffset(12, 46)
body.BackgroundTransparency = 1
body.ClipsDescendants = true
body.Parent = mainFrame

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = body

-- Nút MEGA BOOST (Siêu to khổng lồ / ồn)
local boostBtn = Instance.new("TextButton")
boostBtn.Name = "MegaBoostButton"
boostBtn.Size = UDim2.new(1, 0, 0, 34)
boostBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 72)
boostBtn.Font = Enum.Font.GothamBold
boostBtn.TextSize = 12
boostBtn.TextColor3 = Color3.fromRGB(240, 244, 255)
boostBtn.LayoutOrder = 0
boostBtn.Text = "MEGA BOOST (SIÊU TO): OFF [Phím B]"
boostBtn.Parent = body

local boostCorner = Instance.new("UICorner")
boostCorner.CornerRadius = UDim.new(0, 8)
boostCorner.Parent = boostBtn

local activeSliderSetter: ((number) -> ())? = nil
local sliderSetters: { [string]: (number, boolean) -> () } = {}

local function createSlider(
	key: string,
	order: number,
	labelText: string,
	minVal: number,
	maxVal: number,
	initVal: number,
	unit: string,
	onChange: (number) -> ()
)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 44)
	row.BackgroundColor3 = Color3.fromRGB(23, 27, 36)
	row.BorderSizePixel = 0
	row.LayoutOrder = order
	row.Parent = body

	local rCorner = Instance.new("UICorner")
	rCorner.CornerRadius = UDim.new(0, 8)
	rCorner.Parent = row

	local top = Instance.new("Frame")
	top.Size = UDim2.new(1, -16, 0, 20)
	top.Position = UDim2.fromOffset(8, 2)
	top.BackgroundTransparency = 1
	top.Parent = row

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(0.62, 0, 1, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamMedium
	nameLbl.TextSize = 12
	nameLbl.TextColor3 = Color3.fromRGB(205, 212, 232)
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Text = labelText
	nameLbl.Parent = top

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(0.38, 0, 1, 0)
	valLbl.Position = UDim2.fromScale(0.62, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 12
	valLbl.TextColor3 = Color3.fromRGB(115, 195, 255)
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.Parent = top

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -16, 0, 8)
	track.Position = UDim2.fromOffset(8, 28)
	track.BackgroundColor3 = Color3.fromRGB(40, 46, 62)
	track.BorderSizePixel = 0
	track.Parent = row

	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(1, 0)
	tCorner.Parent = track

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(88, 166, 255)
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fCorner = Instance.new("UICorner")
	fCorner.CornerRadius = UDim.new(1, 0)
	fCorner.Parent = fill

	local currentAlpha = math.clamp((initVal - minVal) / (maxVal - minVal), 0, 1)
	local targetAlpha = currentAlpha

	local function setValue(newVal: number, fireCallback: boolean)
		local clamped = math.clamp(newVal, minVal, maxVal)
		local snapped = math.floor(clamped * 10 + 0.5) / 10
		targetAlpha = math.clamp((snapped - minVal) / (maxVal - minVal), 0, 1)
		valLbl.Text = string.format("%.1f%s", snapped, unit)
		if fireCallback then
			onChange(snapped)
		end
	end

	local function updateFromAlpha(a: number, fireCallback: boolean)
		local clampedA = math.clamp(a, 0, 1)
		local rawVal = minVal + (maxVal - minVal) * clampedA
		setValue(rawVal, fireCallback)
	end

	local function setPointerX(px: number)
		local absPos = track.AbsolutePosition.X
		local absSize = math.max(1, track.AbsoluteSize.X)
		updateFromAlpha((px - absPos) / absSize, true)
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			setPointerX(input.Position.X)
			activeSliderSetter = function(x) setPointerX(x) end
		end
	end)

	fill.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
			setPointerX(input.Position.X)
			activeSliderSetter = function(x) setPointerX(x) end
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		currentAlpha += (targetAlpha - currentAlpha) * math.min(1, dt * 24)
		fill.Size = UDim2.new(currentAlpha, 0, 1, 0)
	end)

	sliderSetters[key] = setValue
	setValue(initVal, false)
end

UserInputService.InputChanged:Connect(function(input)
	if activeSliderSetter and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType.Touch) then
		activeSliderSetter(input.Position.X)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType.Touch then
		activeSliderSetter = nil
	end
end)

-- Tạo 5 thanh trượt
createSlider("preamp", 1, "Pre-Amp (dB)", -12, 40, state.preampDb, " dB", function(v)
	state.preampDb = v
	applyAudioParams()
end)

createSlider("gain", 2, "Mic Gain", 0.0, 20.0, state.gainLinear, "x", function(v)
	state.gainLinear = v
	applyAudioParams()
end)

createSlider("bass", 3, "EQ Bass", -12, 15, state.eqBassDb, " dB", function(v)
	state.eqBassDb = v
	applyAudioParams()
end)

createSlider("mid", 4, "EQ Mid", -12, 15, state.eqMidDb, " dB", function(v)
	state.eqMidDb = v
	applyAudioParams()
end)

createSlider("treble", 5, "EQ Treble", -12, 15, state.eqTrebleDb, " dB", function(v)
	state.eqTrebleDb = v
	applyAudioParams()
end)

-- Hàm bật/tắt MEGA BOOST
local function toggleMegaBoost(forceState: boolean?)
	local nextState = if forceState ~= nil then forceState else (not state.megaBoost)
	state.megaBoost = nextState

	if nextState then
		savedPreampDb = state.preampDb
		savedGainLinear = state.gainLinear

		state.preampDb = 36.0
		state.gainLinear = 15.0
		boostBtn.Text = "MEGA BOOST (SIÊU TO): ON [Phím B]"
		boostBtn.BackgroundColor3 = Color3.fromRGB(195, 45, 55)
	else
		state.preampDb = savedPreampDb
		state.gainLinear = savedGainLinear
		boostBtn.Text = "MEGA BOOST (SIÊU TO): OFF [Phím B]"
		boostBtn.BackgroundColor3 = Color3.fromRGB(45, 52, 72)
	end

	if sliderSetters["preamp"] then
		sliderSetters["preamp"](state.preampDb, false)
	end
	if sliderSetters["gain"] then
		sliderSetters["gain"](state.gainLinear, false)
	end

	applyAudioParams()
end

boostBtn.MouseButton1Click:Connect(function()
	toggleMegaBoost()
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.B then
		toggleMegaBoost()
	end
end)

-- Thu gọn / mở rộng mượt
local targetPanelSize = mainFrame.Size
minBtn.MouseButton1Click:Connect(function()
	state.minimized = not state.minimized
	if state.minimized then
		minBtn.Text = "+"
		body.Visible = false
		targetPanelSize = UDim2.fromOffset(PANEL_WIDTH, COLLAPSED_HEIGHT)
	else
		minBtn.Text = "-"
		body.Visible = true
		targetPanelSize = UDim2.fromOffset(PANEL_WIDTH, EXPANDED_HEIGHT)
	end
end)

-- Bật / tắt Monitor nghe thử tại máy
monBtn.MouseButton1Click:Connect(function()
	state.monitorEnabled = not state.monitorEnabled
	monBtn.Text = state.monitorEnabled and "MON" or "MUTE"
	monBtn.BackgroundColor3 = state.monitorEnabled and Color3.fromRGB(45, 130, 95) or Color3.fromRGB(155, 55, 65)
	applyAudioParams()
end)

-- Áp dụng thông số ban đầu
applyAudioParams()

-- Vòng lặp làm mượt vị trí và kích thước menu nổi
RunService.RenderStepped:Connect(function(dt)
	local alpha = math.min(1, dt * 18)
	local curPos = mainFrame.Position
	mainFrame.Position = UDim2.fromOffset(
		curPos.X.Offset + (targetPanelPos.X.Offset - curPos.X.Offset) * alpha,
		curPos.Y.Offset + (targetPanelPos.Y.Offset - curPos.Y.Offset) * alpha
	)

	local curSize = mainFrame.Size
	mainFrame.Size = UDim2.fromOffset(
		curSize.X.Offset + (targetPanelSize.X.Offset - curSize.X.Offset) * alpha,
		curSize.Y.Offset + (targetPanelSize.Y.Offset - curSize.Y.Offset) * alpha
	)
end)
