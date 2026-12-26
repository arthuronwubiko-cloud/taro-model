--!strict
-- Pillar IV Token-Driven StyleSheet Theme Layer (2026 Roblox UI Styling Standard)
-- Supports live swapping between "VictorianTarotGold" and "HighContrastPvP" via a single StyleLink
-- parented to the root ScreenGui. All StyleSheet/StyleLink/StyleRule/StyleDerive calls are pcall-guarded
-- with direct fallback recoloring so older Studio builds also switch cleanly.
-- Enforces matte ink typography (TextStrokeTransparency = 1) and Border-only UIStrokes.

export type ThemeId = "VictorianTarotGold" | "HighContrastPvP"

export type ThemeTokens = {
	id: ThemeId,
	displayName: string,
	surface: Color3,
	cardSurface: Color3,
	accent: Color3,
	textPrimary: Color3,
	cardStroke: Color3,
}

local TarosStyleSheet = {}

TarosStyleSheet.THEMES = {
	VictorianTarotGold = {
		id = "VictorianTarotGold",
		displayName = "Victorian Tarot Gold",
		surface = Color3.fromRGB(16, 18, 26),
		cardSurface = Color3.fromRGB(16, 18, 28),
		accent = Color3.fromRGB(214, 174, 48),
		textPrimary = Color3.fromRGB(216, 214, 206),
		cardStroke = Color3.fromRGB(64, 72, 96),
	} :: ThemeTokens,
	HighContrastPvP = {
		id = "HighContrastPvP",
		displayName = "High-Contrast PvP",
		surface = Color3.fromRGB(10, 13, 20),
		cardSurface = Color3.fromRGB(10, 13, 20),
		accent = Color3.fromRGB(0, 208, 216),
		textPrimary = Color3.fromRGB(216, 216, 216),
		cardStroke = Color3.fromRGB(82, 204, 216),
	} :: ThemeTokens,
}

local activeThemeId: ThemeId = "VictorianTarotGold"
local boundTargets: { [string]: GuiObject } = {}
local activeBaseSheet: Instance? = nil
local themeDeriveSheets: { [string]: Instance } = {}
local activeDerive: Instance? = nil
local styleEngineAvailable = false

local function normalizeThemeId(themeId: any): ThemeId
	if themeId == "HighContrastPvP" then
		return "HighContrastPvP"
	end
	return "VictorianTarotGold"
end

local function createTokenSheet(name: string, tokens: ThemeTokens): Instance?
	local ok, sheet = pcall(function()
		local s = Instance.new("StyleSheet")
		s.Name = name
		s:SetAttribute("ColorSurface", tokens.surface)
		s:SetAttribute("ColorCardSurface", tokens.cardSurface)
		s:SetAttribute("ColorAccent", tokens.accent)
		s:SetAttribute("ColorText", tokens.textPrimary)
		s:SetAttribute("StrokeColor", tokens.cardStroke)
		return s
	end)
	if ok and sheet then
		return sheet
	end
	return nil
end

local function addStyleRule(parentSheet: Instance, selector: string, props: { [string]: any })
	pcall(function()
		local rule = Instance.new("StyleRule")
		rule.Name = "Rule_" .. string.gsub(selector, "[^%w_]", "_")
		rule.Selector = selector
		rule:SetProperties(props)
		rule.Parent = parentSheet
	end)
end

local function applyFallbackColors(tokens: ThemeTokens)
	local modalFrame = boundTargets.modalFrame
	if modalFrame then
		modalFrame.BackgroundColor3 = tokens.surface
		local st = modalFrame:FindFirstChildOfClass("UIStroke")
		if st then
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = tokens.accent
		end
	end

	local currencyCard = boundTargets.currencyCard
	if currencyCard then
		currencyCard.BackgroundColor3 = tokens.cardSurface
		local st = currencyCard:FindFirstChildOfClass("UIStroke")
		if st then
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = tokens.cardStroke
		end
	end

	local islandBanner = boundTargets.islandBanner
	if islandBanner and islandBanner:IsA("TextLabel") then
		islandBanner.BackgroundColor3 = tokens.surface
		islandBanner.TextStrokeTransparency = 1
		local st = islandBanner:FindFirstChildOfClass("UIStroke")
		if st then
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = tokens.cardStroke
		end
	end

	local clockBanner = boundTargets.clockBanner
	if clockBanner and clockBanner:IsA("TextLabel") then
		clockBanner.BackgroundColor3 = tokens.surface
		clockBanner.TextStrokeTransparency = 1
		local st = clockBanner:FindFirstChildOfClass("UIStroke")
		if st then
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = tokens.cardStroke
		end
	end

	local modalTitle = boundTargets.modalTitle
	if modalTitle and modalTitle:IsA("TextLabel") then
		modalTitle.TextStrokeTransparency = 1
		modalTitle.TextColor3 = if tokens.id == "HighContrastPvP"
			then Color3.fromRGB(0, 208, 216)
			else Color3.fromRGB(214, 186, 98)
	end
end

function TarosStyleSheet.attach(screenGui: ScreenGui, targets: { [string]: GuiObject }?)
	boundTargets = targets or {}

	-- Clean up any prior attached StyleLink or sheets inside this ScreenGui
	pcall(function()
		local oldLink = screenGui:FindFirstChild("TarosStyleLink")
		if oldLink then oldLink:Destroy() end
		local oldFolder = screenGui:FindFirstChild("TarosStyleSheets")
		if oldFolder then oldFolder:Destroy() end
	end)

	activeBaseSheet = nil
	themeDeriveSheets = {}
	activeDerive = nil
	styleEngineAvailable = false

	local ok = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "TarosStyleSheets"
		folder.Parent = screenGui

		local baseSheet = Instance.new("StyleSheet")
		baseSheet.Name = "TarosBaseSheet"
		baseSheet.Parent = folder
		activeBaseSheet = baseSheet

		for id, tokens in pairs(TarosStyleSheet.THEMES) do
			local tokSheet = createTokenSheet("Tokens_" .. id, tokens)
			if tokSheet then
				tokSheet.Parent = folder
				themeDeriveSheets[id] = tokSheet
			end
		end

		local derive = Instance.new("StyleDerive")
		derive.Name = "ActiveThemeDerive"
		derive.StyleSheet = themeDeriveSheets[activeThemeId] :: any
		derive.Parent = baseSheet
		activeDerive = derive

		-- Token-driven StyleRules (strictly Border strokes and zero glowing text)
		addStyleRule(baseSheet, ".TarosSurface", {
			BackgroundColor3 = "$ColorSurface",
		})
		addStyleRule(baseSheet, ".TarosCard", {
			BackgroundColor3 = "$ColorCardSurface",
		})
		addStyleRule(baseSheet, ".TarosCard ::UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = "$StrokeColor",
		})
		addStyleRule(baseSheet, ".TarosAccentStroke ::UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = "$ColorAccent",
		})
		addStyleRule(baseSheet, ".TarosModalTitle", {
			TextColor3 = "$ColorAccent",
			TextStrokeTransparency = 1,
		})
		addStyleRule(baseSheet, "TextLabel", {
			TextStrokeTransparency = 1,
		})
		addStyleRule(baseSheet, "TextButton", {
			TextStrokeTransparency = 1,
		})

		-- Single StyleLink per root ScreenGui
		local link = Instance.new("StyleLink")
		link.Name = "TarosStyleLink"
		link.StyleSheet = baseSheet
		link.Parent = screenGui
	end)

	styleEngineAvailable = ok

	-- Tag key targets so StyleSheet rules apply cleanly when supported
	if styleEngineAvailable then
		pcall(function()
			local CollectionService = game:GetService("CollectionService")
			if boundTargets.modalFrame then
				CollectionService:AddTag(boundTargets.modalFrame, "TarosSurface")
				CollectionService:AddTag(boundTargets.modalFrame, "TarosAccentStroke")
			end
			if boundTargets.currencyCard then
				CollectionService:AddTag(boundTargets.currencyCard, "TarosCard")
			end
			if boundTargets.islandBanner then
				CollectionService:AddTag(boundTargets.islandBanner, "TarosCard")
			end
			if boundTargets.clockBanner then
				CollectionService:AddTag(boundTargets.clockBanner, "TarosCard")
			end
			if boundTargets.modalTitle then
				CollectionService:AddTag(boundTargets.modalTitle, "TarosModalTitle")
			end
		end)
	end

	TarosStyleSheet.applyTheme(activeThemeId)
end

function TarosStyleSheet.applyTheme(themeId: string)
	local resolved = normalizeThemeId(themeId)
	activeThemeId = resolved
	local tokens = TarosStyleSheet.THEMES[resolved]

	if styleEngineAvailable and activeBaseSheet then
		pcall(function()
			local derive = activeDerive :: any
			local nextSheet = themeDeriveSheets[resolved]
			if derive and nextSheet then
				derive.StyleSheet = nextSheet
			end
		end)
	end

	if not styleEngineAvailable then
		applyFallbackColors(tokens)
	end
end

function TarosStyleSheet.getTheme(): ThemeId
	return activeThemeId
end

return TarosStyleSheet
