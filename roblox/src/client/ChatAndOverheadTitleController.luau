--!strict
-- Unified Client Controller for:
--   1. Dedicated OverheadTitleGui (BillboardGui, MaxDistance = 140, UIGradient shimmer, Plain-White toggle)
--   2. Single TextChatService.OnIncomingMessage + OnChatWindowAdded binding (server-authoritative attributes)
--   3. Non-vocal Sea Action RPG slide-in TITLE UNLOCKED banner + crystalline-brass chime (AudioPlayer -> Wire -> AudioEmitter)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local TarosStyleSheet = require(script.Parent:WaitForChild("TarosStyleSheet"))

local ChatAndOverheadTitleController = {}

local CHAT_SHIMMER_CAP = 40
local OVERHEAD_MAX_DISTANCE = 140

-- Fixed 40-entry ring buffer for chat UIGradient shimmers (drops/destroys oldest)
local chatShimmerRing: { UIGradient? } = {}
local chatRingHead = 1

-- Overhead BillboardGui shimmers keyed by Player so camera distance > 140 studs is skipped
type OverheadShimmerEntry = {
	grad: UIGradient,
	head: BasePart,
}
local overheadShimmers: { [Player]: OverheadShimmerEntry } = {}

-- Active unlock-banner shimmers (auto-pruned when banner is destroyed)
local bannerShimmers: { UIGradient } = {}

local function pushChatShimmer(grad: UIGradient)
	local evicted = chatShimmerRing[chatRingHead]
	if evicted and evicted ~= grad and evicted.Parent then evicted:Destroy() end
	chatShimmerRing[chatRingHead] = grad
	chatRingHead = (chatRingHead % CHAT_SHIMMER_CAP) + 1
end

local MATTE_MAX = 217 / 255
local function clampMatteInk(c: Color3): Color3 return Color3.new(math.min(c.R, MATTE_MAX), math.min(c.G, MATTE_MAX), math.min(c.B, MATTE_MAX)) end

local function createShimmerGradient(parent: Instance, hex1: string, hex2: string): UIGradient?
	local old = parent:FindFirstChildOfClass("UIGradient")
	if old then old:Destroy() end
	if hex2 == "" then return nil end
	local c1 = clampMatteInk(TitleRegistry.hexToColor3(hex1))
	local c2 = clampMatteInk(TitleRegistry.hexToColor3(hex2))
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(0.5, c2),
		ColorSequenceKeypoint.new(1, c1),
	})
	grad.Parent = parent
	return grad
end

local function applyBannerShimmer(parent: GuiObject, hex1: string, hex2: string)
	local grad = createShimmerGradient(parent, hex1, hex2)
	if grad then table.insert(bannerShimmers, grad) end
end

-- 1. Dedicated OverheadTitleGui above every player's Head (MaxDistance = 140)
local function updatePlayerOverhead(targetPlayer: Player)
	local char = targetPlayer.Character
	if not char or not char.Parent then
		overheadShimmers[targetPlayer] = nil
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		overheadShimmers[targetPlayer] = nil
		return
	end
	local head = char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") or not head.Parent then return end

	local titleText = tostring(targetPlayer:GetAttribute("EquippedTitleText") or "")
	local titleHex = tostring(targetPlayer:GetAttribute("EquippedTitleHex") or "#FFFFFF")
	local gradHex2 = tostring(targetPlayer:GetAttribute("EquippedTitleGradientHex") or "")

	local existing = head:FindFirstChild("OverheadTitleGui") :: BillboardGui?
	if titleText == "" then
		overheadShimmers[targetPlayer] = nil
		if existing then existing:Destroy() end
		return
	end

	if not existing then
		existing = Instance.new("BillboardGui")
		existing.Name = "OverheadTitleGui"
		existing.Size = UDim2.fromOffset(260, 32)
		existing.StudsOffset = Vector3.new(0, 2.7, 0)
		existing.AlwaysOnTop = false
		existing.MaxDistance = OVERHEAD_MAX_DISTANCE
		existing.Brightness = 1.0
		existing.LightInfluence = 0.30
		existing.Adornee = head
		existing.Parent = head

		local pill = Instance.new("Frame")
		pill.Name = "TitlePill"
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundTransparency = 0.35
		pill.BorderSizePixel = 0
		pill.Parent = existing
		TarosStyleSheet.tag(pill, "TarosTitlePill")

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = pill

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0, 3)
		pad.PaddingBottom = UDim.new(0, 3)
		pad.Parent = pill

		local pillStroke = Instance.new("UIStroke")
		pillStroke.Name = "PillStroke"
		pillStroke.Color = Color3.fromRGB(178, 152, 86)
		pillStroke.Thickness = 1.2
		pillStroke.Transparency = 0.2
		pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pillStroke.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TitleLabel"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.TextScaled = true
		lbl.TextStrokeTransparency = 1
		lbl.Parent = pill
		TarosStyleSheet.tag(lbl, "TarosTitleInk")

		local txtConstraint = Instance.new("UITextSizeConstraint")
		txtConstraint.MinTextSize = 10
		txtConstraint.MaxTextSize = 16
		txtConstraint.Parent = lbl
	end

	local existingGui = existing
	if not existingGui then return end
	local pill = existingGui:FindFirstChild("TitlePill") :: Frame?
	local pillStroke = if pill then pill:FindFirstChild("PillStroke") :: UIStroke? else nil
	local lbl = existingGui:FindFirstChild("TitleLabel", true) :: TextLabel?
	local matteColor = clampMatteInk(TitleRegistry.hexToColor3(titleHex))
	if pillStroke then pillStroke.Color = matteColor end
	if lbl then
		lbl.Text = "[" .. titleText .. "]"
		lbl.TextStrokeTransparency = 1
		TarosStyleSheet.setSemanticInk(lbl, if gradHex2 ~= "" then Color3.fromRGB(217, 217, 217) else matteColor)
		local grad = createShimmerGradient(lbl, titleHex, gradHex2)
		if grad then
			overheadShimmers[targetPlayer] = { grad = grad, head = head }
		else
			overheadShimmers[targetPlayer] = nil
		end
	end
end

local function watchPlayer(targetPlayer: Player)
	local function bindChar(char: Model)
		if not char or not char.Parent then return end
		char.Destroying:Connect(function()
			if targetPlayer.Character == nil or targetPlayer.Character == char then overheadShimmers[targetPlayer] = nil end
		end)
		task.defer(function()
			if targetPlayer.Parent and char.Parent and targetPlayer.Character == char then updatePlayerOverhead(targetPlayer) end
		end)
	end

	targetPlayer.CharacterAdded:Connect(bindChar)
	targetPlayer.CharacterRemoving:Connect(function() overheadShimmers[targetPlayer] = nil end)
	targetPlayer:GetAttributeChangedSignal("EquippedTitleText"):Connect(function()
		if targetPlayer.Parent then updatePlayerOverhead(targetPlayer) end
	end)
	targetPlayer:GetAttributeChangedSignal("EquippedTitleHex"):Connect(function()
		if targetPlayer.Parent then updatePlayerOverhead(targetPlayer) end
	end)
	targetPlayer:GetAttributeChangedSignal("EquippedTitleGradientHex"):Connect(function()
		if targetPlayer.Parent then updatePlayerOverhead(targetPlayer) end
	end)
	if targetPlayer.Character and targetPlayer.Character.Parent then bindChar(targetPlayer.Character) end
end

-- 2. Single Unified TextChatService Prefix & Gradient Binding
local function initTextChat()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties
		local props = Instance.new("TextChatMessageProperties")
		if message.TextSource then
			local sender = Players:GetPlayerByUserId(message.TextSource.UserId)
			if sender then
				local titleText = tostring(sender:GetAttribute("EquippedTitleText") or "")
				local titleHex = tostring(sender:GetAttribute("EquippedTitleHex") or "#FFFFFF")
				local gradHex2 = tostring(sender:GetAttribute("EquippedTitleGradientHex") or "")
				if titleText ~= "" then
					if gradHex2 ~= "" then
						-- Omit inline <font color="..."> so TextChatService UIGradient renders without tint override
						props.PrefixText = string.format("<b>[%s]</b> %s", titleText, message.PrefixText)
					else
						props.PrefixText = string.format('<font color="%s"><b>[%s]</b></font> %s', titleHex, titleText, message.PrefixText)
					end
				end
			end
		end
		return props
	end

	-- Animated UIGradient shimmer on Mythical / Rank 0 chat prefixes (capped at 40-entry ring buffer)
	local function deriveWindowProps(): ChatWindowMessageProperties
		local cfg = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		if cfg then return cfg:DeriveNewMessageProperties() end
		return TextChatService.ChatWindowConfiguration:DeriveNewMessageProperties()
	end

	TextChatService.OnChatWindowAdded = function(message: TextChatMessage): ChatWindowMessageProperties
		local props = deriveWindowProps()
		if message.TextSource then
			local sender = Players:GetPlayerByUserId(message.TextSource.UserId)
			if sender then
				local gradHex2 = tostring(sender:GetAttribute("EquippedTitleGradientHex") or "")
				local titleHex = tostring(sender:GetAttribute("EquippedTitleHex") or "#FFFFFF")
				if gradHex2 ~= "" then
					local prefixProps = deriveWindowProps()
					local grad = Instance.new("UIGradient")
					local c1 = TitleRegistry.hexToColor3(titleHex)
					local c2 = TitleRegistry.hexToColor3(gradHex2)
					grad.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, c1),
						ColorSequenceKeypoint.new(0.5, c2),
						ColorSequenceKeypoint.new(1, c1),
					})
					grad.Parent = prefixProps
					pushChatShimmer(grad)
					props.PrefixTextProperties = prefixProps
				end
			end
		end
		return props
	end
end

-- 3. Non-Vocal Sea Action RPG Slide-In Banner + Crystalline-Brass Chime (AudioPlayer -> Wire -> AudioEmitter)
local bannerUiScale: UIScale? = nil
local bannerScaleHooked = false

local function playUnlockChime()
	pcall(function()
		local playerNode: any = Instance.new("AudioPlayer")
		playerNode.Name = "TitleUnlockChimePlayer"
		playerNode.AssetId = "rbxassetid://9114222045"
		playerNode.Volume = 0.45
		playerNode.Looping = false
		playerNode.Parent = SoundService

		local emitterNode: any = Instance.new("AudioEmitter")
		emitterNode.Name = "TitleUnlockChimeEmitter"
		emitterNode.Parent = SoundService

		local wire: any = Instance.new("Wire")
		wire.Name = "TitleUnlockChimeWire"
		wire.SourceInstance = playerNode
		wire.TargetInstance = emitterNode
		wire.Parent = SoundService

		local cleaned = false
		local function cleanup()
			if cleaned then return end
			cleaned = true
			if wire and wire.Parent then wire:Destroy() end
			if emitterNode and emitterNode.Parent then emitterNode:Destroy() end
			if playerNode and playerNode.Parent then playerNode:Destroy() end
		end

		playerNode.Ended:Connect(cleanup)
		task.delay(4.5, cleanup)
		playerNode:Play()
	end)
end

local function ensureBannerGui(): ScreenGui
	local lp = Players.LocalPlayer
	local playerGui = lp:WaitForChild("PlayerGui")
	local gui = playerGui:FindFirstChild("TarosTitleBannerGui") :: ScreenGui?
	local resolvedGui: ScreenGui
	if not gui then
		local newGui = Instance.new("ScreenGui")
		newGui.Name = "TarosTitleBannerGui"
		newGui.ResetOnSpawn = false
		newGui.IgnoreGuiInset = false
		newGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		newGui.DisplayOrder = 50
		newGui.Parent = playerGui
		resolvedGui = newGui
	else
		gui.IgnoreGuiInset = false
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		resolvedGui = gui
	end

	local sc = resolvedGui:FindFirstChild("TitleBannerScale") :: UIScale?
	local resolvedScale: UIScale
	if not sc then
		local newSc = Instance.new("UIScale")
		newSc.Name = "TitleBannerScale"
		newSc.Parent = resolvedGui
		resolvedScale = newSc
	else
		resolvedScale = sc
	end
	local initScale = tonumber(lp:GetAttribute("UiScale")) or 1.0
	resolvedScale.Scale = math.clamp(initScale, 0.75, 1.25)
	bannerUiScale = resolvedScale

	if not bannerScaleHooked then
		bannerScaleHooked = true
		lp:GetAttributeChangedSignal("UiScale"):Connect(function()
			if bannerUiScale and bannerUiScale.Parent then
				local s = tonumber(lp:GetAttribute("UiScale")) or 1.0
				bannerUiScale.Scale = math.clamp(s, 0.75, 1.25)
			end
		end)
	end

	return resolvedGui
end

local function showUnlockBanner(payload: any)
	if typeof(payload) ~= "table" then return end
	local gui = ensureBannerGui()

	local vp = if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1920, 1080)
	local isCompact = vp.X <= 960 or vp.Y <= 520
	local targetX = if isCompact then 0.485 else 0.5
	local targetY = if isCompact then 78 else 96
	local bannerH = if isCompact then 48 else 56

	local banner = Instance.new("Frame")
	banner.Name = "TitleUnlockBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Size = if isCompact then UDim2.fromOffset(192, bannerH) else UDim2.new(0.50, 0, 0, bannerH)
	banner.Position = UDim2.new(targetX, 0, 0, -76)
	banner.BackgroundTransparency = 0.08
	banner.Parent = gui
	TarosStyleSheet.tag(banner, "TarosBannerDark")
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = if isCompact then Vector2.new(180, 46) else Vector2.new(240, 48)
	sizeLimit.MaxSize = if isCompact then Vector2.new(192, 52) else Vector2.new(360, 56)
	sizeLimit.Parent = banner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = banner
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = clampMatteInk(TitleRegistry.hexToColor3(tostring(payload.hex or "#D9B84A")))
	stroke.Thickness = 2
	stroke.Parent = banner

	local sub = Instance.new("TextLabel")
	sub.Position = UDim2.fromOffset(12, 4)
	sub.Size = UDim2.new(1, -24, 0, 16)
	sub.BackgroundTransparency = 1
	sub.TextSize = 11
	sub.TextStrokeTransparency = 1
	sub.Text = "TITLE UNLOCKED"
	sub.Parent = banner
	TarosStyleSheet.tag(sub, "TarosTitleGold")

	local main = Instance.new("TextLabel")
	main.Position = UDim2.fromOffset(12, 20)
	main.Size = UDim2.new(1, -24, 0, bannerH - 24)
	main.BackgroundTransparency = 1
	main.TextSize = if isCompact then 14 else 17
	main.TextTruncate = Enum.TextTruncate.AtEnd
	main.TextStrokeTransparency = 1
	main.Text = string.format("[%s] %s", tostring(payload.number or ""), tostring(payload.name or ""))
	main.Parent = banner
	TarosStyleSheet.tag(main, "TarosTitleInk")
	TarosStyleSheet.setSemanticInk(main, if payload.gradientHex2 then Color3.fromRGB(217, 217, 217) else clampMatteInk(TitleRegistry.hexToColor3(tostring(payload.hex or "#D9D9D9"))))
	if typeof(payload.gradientHex2) == "string" and payload.gradientHex2 ~= "" then applyBannerShimmer(main, tostring(payload.hex or "#D9B84A"), payload.gradientHex2) end

	-- Non-vocal crystalline chime via AudioPlayer -> Wire -> AudioEmitter
	playUnlockChime()

	TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(targetX, 0, 0, targetY),
	}):Play()

	task.delay(4.2, function()
		if banner and banner.Parent then
			local out = TweenService:Create(banner, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(targetX, 0, 0, -76),
			})
			out:Play()
			out.Completed:Connect(function() banner:Destroy() end)
		end
	end)
end

ChatAndOverheadTitleController.showUnlockBanner = showUnlockBanner

function ChatAndOverheadTitleController.init()
	initTextChat()
	ensureBannerGui()

	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(leaving: Player) overheadShimmers[leaving] = nil end)
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayer(p)
	end

	Remotes.getEvent("TitleUnlocked").OnClientEvent:Connect(showUnlockBanner)

	-- Animate capped chat ring buffer, active banners, and <= 140-stud overhead gradients
	RunService.RenderStepped:Connect(function()
		local offsetVec = Vector2.new(math.sin(os.clock() * 1.8) * 0.45, 0)

		for i = 1, CHAT_SHIMMER_CAP do
			local g = chatShimmerRing[i]
			if g then
				if g.Parent then
					g.Offset = offsetVec
				else
					chatShimmerRing[i] = nil
				end
			end
		end

		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		for targetPlayer, entry in pairs(overheadShimmers) do
			if not entry.grad.Parent or not entry.head.Parent then
				overheadShimmers[targetPlayer] = nil
			elseif camPos and (entry.head.Position - camPos).Magnitude <= OVERHEAD_MAX_DISTANCE then
				entry.grad.Offset = offsetVec
			end
		end

		for i = #bannerShimmers, 1, -1 do
			local g = bannerShimmers[i]
			if g and g.Parent then
				g.Offset = offsetVec
			else
				table.remove(bannerShimmers, i)
			end
		end
	end)
end

return ChatAndOverheadTitleController
