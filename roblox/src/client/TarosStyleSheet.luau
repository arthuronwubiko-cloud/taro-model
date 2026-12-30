--!strict
-- Pillar IV Token-Driven StyleSheet Theme Layer (2026 Roblox UI Styling Standard)
-- Pure token themes: "VictorianTarotGold" and "HighContrastPvP".
-- Defines chrome classes (.TarosPanel, .TarosPanelAlt, .TarosCard, .TarosButton,
-- .TarosButtonPrimary, .TarosButtonDanger, .TarosTitle, .TarosBody, .TarosCaption, .TarosDivider)
-- AND semantic classes (.BarHealth, .BarEnergy, .BarExp, .BarMastery, .RarityCommon,
-- .RarityUncommon, .RarityRare, .RarityLegendary, .RarityMythical).
-- Live-updates StyleRule properties via SetProperty(...) so switching themes re-skins every open
-- tab instantaneously with zero frame rebuild. All RGB channels strictly <= 217 (matte ink).

export type ThemeId = "VictorianTarotGold" | "HighContrastPvP"

export type ThemeTokens = {
	id: ThemeId,
	displayName: string,
	surface: Color3,
	surfaceAlt: Color3,
	cardSurface: Color3,
	surface0: Color3, -- AbyssBackdrop (16, 15, 20)
	surface1: Color3, -- SlateCard (26, 24, 31)
	surface2: Color3, -- ElevatedInset (38, 35, 45)
	surface3: Color3, -- ActiveHeader (52, 47, 58)
	buttonBg: Color3,
	buttonPrimaryBg: Color3,
	buttonPrimaryText: Color3,
	buttonDangerBg: Color3,
	buttonDangerStroke: Color3,
	accent: Color3,
	textPrimary: Color3,
	textBody: Color3,
	textCaption: Color3,
	cardStroke: Color3,
	divider: Color3,
	barHealth: Color3,
	barEnergy: Color3,
	barExp: Color3,
	barMastery: Color3,
	threatParryable: Color3,
	threatUnblockable: Color3,
	iframeTint: Color3,
	rarityCommon: Color3,
	rarityUncommon: Color3,
	rarityRare: Color3,
	rarityLegendary: Color3,
	rarityMythical: Color3,
	fontTitle: Enum.Font,
	fontBody: Enum.Font,
	fontCaption: Enum.Font,
}

type RuleDef = {
	selector: string,
	props: (t: ThemeTokens) -> { [string]: any },
	transitionSec: number?,
}

local TarosStyleSheet = {}

TarosStyleSheet.THEMES = {
	VictorianTarotGold = {
		id = "VictorianTarotGold",
		displayName = "Victorian Tarot Gold",
		surface = Color3.fromRGB(16, 15, 20),
		surfaceAlt = Color3.fromRGB(26, 24, 31),
		cardSurface = Color3.fromRGB(26, 24, 31),
		surface0 = Color3.fromRGB(16, 15, 20),
		surface1 = Color3.fromRGB(26, 24, 31),
		surface2 = Color3.fromRGB(38, 35, 45),
		surface3 = Color3.fromRGB(52, 47, 58),
		buttonBg = Color3.fromRGB(38, 35, 45),
		buttonPrimaryBg = Color3.fromRGB(214, 172, 48),
		buttonPrimaryText = Color3.fromRGB(16, 15, 20),
		buttonDangerBg = Color3.fromRGB(158, 48, 58),
		buttonDangerStroke = Color3.fromRGB(204, 86, 94),
		accent = Color3.fromRGB(214, 174, 48),
		textPrimary = Color3.fromRGB(214, 192, 98),
		textBody = Color3.fromRGB(214, 214, 216),
		textCaption = Color3.fromRGB(178, 186, 204),
		cardStroke = Color3.fromRGB(72, 82, 106),
		divider = Color3.fromRGB(64, 72, 96),
		barHealth = Color3.fromRGB(48, 204, 62),
		barEnergy = Color3.fromRGB(28, 178, 214),
		barExp = Color3.fromRGB(156, 72, 214),
		barMastery = Color3.fromRGB(214, 172, 48),
		threatParryable = Color3.fromRGB(214, 158, 48),
		threatUnblockable = Color3.fromRGB(204, 58, 62),
		iframeTint = Color3.fromRGB(214, 210, 198),
		rarityCommon = Color3.fromRGB(178, 186, 198),
		rarityUncommon = Color3.fromRGB(92, 198, 138),
		rarityRare = Color3.fromRGB(82, 174, 214),
		rarityLegendary = Color3.fromRGB(214, 168, 58),
		rarityMythical = Color3.fromRGB(186, 96, 214),
		fontTitle = Enum.Font.GothamBlack,
		fontBody = Enum.Font.GothamBold,
		fontCaption = Enum.Font.Gotham,
	} :: ThemeTokens,
	HighContrastPvP = {
		id = "HighContrastPvP",
		displayName = "High-Contrast PvP",
		surface = Color3.fromRGB(10, 13, 20),
		surfaceAlt = Color3.fromRGB(14, 19, 28),
		cardSurface = Color3.fromRGB(14, 18, 28),
		surface0 = Color3.fromRGB(10, 13, 20),
		surface1 = Color3.fromRGB(14, 19, 28),
		surface2 = Color3.fromRGB(22, 30, 44),
		surface3 = Color3.fromRGB(34, 46, 64),
		buttonBg = Color3.fromRGB(22, 30, 44),
		buttonPrimaryBg = Color3.fromRGB(0, 194, 208),
		buttonPrimaryText = Color3.fromRGB(10, 13, 20),
		buttonDangerBg = Color3.fromRGB(186, 44, 56),
		buttonDangerStroke = Color3.fromRGB(216, 92, 98),
		accent = Color3.fromRGB(0, 208, 216),
		textPrimary = Color3.fromRGB(0, 208, 216),
		textBody = Color3.fromRGB(216, 216, 216),
		textCaption = Color3.fromRGB(186, 204, 214),
		cardStroke = Color3.fromRGB(82, 204, 216),
		divider = Color3.fromRGB(68, 164, 186),
		barHealth = Color3.fromRGB(54, 214, 98),
		barEnergy = Color3.fromRGB(0, 204, 216),
		barExp = Color3.fromRGB(178, 102, 216),
		barMastery = Color3.fromRGB(216, 188, 64),
		threatParryable = Color3.fromRGB(216, 184, 54),
		threatUnblockable = Color3.fromRGB(214, 48, 56),
		iframeTint = Color3.fromRGB(216, 216, 216),
		rarityCommon = Color3.fromRGB(196, 204, 214),
		rarityUncommon = Color3.fromRGB(78, 214, 142),
		rarityRare = Color3.fromRGB(64, 204, 216),
		rarityLegendary = Color3.fromRGB(216, 184, 54),
		rarityMythical = Color3.fromRGB(204, 98, 216),
		fontTitle = Enum.Font.GothamBlack,
		fontBody = Enum.Font.GothamBold,
		fontCaption = Enum.Font.Gotham,
	} :: ThemeTokens,
}

local RULE_DEFS: { RuleDef } = {}
local STYLE_QUERY_DEFS: { { name: string, query: string, targetSelector: string, props: { [string]: any } } } = {}
do
	local okMod, mod = pcall(function() return script and script.Parent and script.Parent:FindFirstChild("TarosStyleRuleDefs") end)
	if okMod and mod then
		local okReq, defs = pcall(require, mod)
		if okReq and defs then
			RULE_DEFS = defs.RULE_DEFS or {}
			STYLE_QUERY_DEFS = defs.STYLE_QUERY_DEFS or {}
		end
	end
end
local activeThemeId: ThemeId = "VictorianTarotGold"
local boundTargets: { [string]: GuiObject } = {}
local activeCoreSheet: Instance? = nil
local activeBaseSheet: Instance? = nil
local themeDeriveSheets: { [string]: Instance } = {}
local activeDerive: Instance? = nil
local activeRules: { [string]: Instance } = {}
local styleEngineAvailable = false
local taggedClasses: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

local function normalizeThemeId(themeId: any): ThemeId
	if themeId == "HighContrastPvP" then return "HighContrastPvP" end
	return "VictorianTarotGold"
end

local function createCoreTokensSheet(): Instance?
	local ok, sheet = pcall(function()
		local s = Instance.new("StyleSheet")
		s.Name = "CoreTokensSheet"
		s:SetAttribute("CornerPanel", UDim.new(0, 10))
		s:SetAttribute("CornerCard", UDim.new(0, 8))
		s:SetAttribute("CornerButton", UDim.new(0, 6))
		s:SetAttribute("StrokeThickness", 1.2)
		s:SetAttribute("TransitionHoverSec", 0.12)
		s:SetAttribute("TextStrokeTransparency", 1)
		return s
	end)
	return if ok and sheet then sheet else nil
end

local function createTokenSheet(name: string, tokens: ThemeTokens, coreSheet: Instance?): Instance?
	local ok, sheet = pcall(function()
		local s = Instance.new("StyleSheet")
		s.Name = name
		s:SetAttribute("ColorSurface", tokens.surface)
		s:SetAttribute("ColorSurfaceAlt", tokens.surfaceAlt)
		s:SetAttribute("ColorCardSurface", tokens.cardSurface)
		s:SetAttribute("Surface0_AbyssBackdrop", tokens.surface0)
		s:SetAttribute("Surface1_SlateCard", tokens.surface1)
		s:SetAttribute("Surface2_ElevatedInset", tokens.surface2)
		s:SetAttribute("Surface3_ActiveHeader", tokens.surface3)
		s:SetAttribute("ColorAccent", tokens.accent)
		s:SetAttribute("ColorText", tokens.textBody)
		s:SetAttribute("StrokeColor", tokens.cardStroke)
		s:SetAttribute("ColorBarHealth", tokens.barHealth)
		s:SetAttribute("ColorBarEnergy", tokens.barEnergy)
		s:SetAttribute("ColorBarExp", tokens.barExp)
		s:SetAttribute("ColorBarMastery", tokens.barMastery)
		if coreSheet then
			local coreDerive = Instance.new("StyleDerive")
			coreDerive.Name = "CoreTokensDerive"
			coreDerive.StyleSheet = coreSheet :: any
			coreDerive.Parent = s
		end
		return s
	end)
	if ok and sheet then return sheet end
	return nil
end

local function addStyleRule(parentSheet: Instance, selector: string, props: { [string]: any }, priorityIndex: number?, transitionSec: number?): Instance?
	local ok, created = pcall(function()
		local rule = Instance.new("StyleRule")
		rule.Name = "Rule_" .. string.gsub(selector, "[^%w_]", "_")
		rule.Selector = selector
		local anyRule: any = rule
		if type(anyRule.SetProperties) == "function" then
			(anyRule.SetProperties :: (any, { [string]: any }) -> ())(anyRule, props)
		elseif type(anyRule.SetProperty) == "function" then
			local setProp = anyRule.SetProperty :: (any, string, any) -> ()
			for k, v in pairs(props) do
				setProp(anyRule, k, v)
			end
		end
		if transitionSec and transitionSec > 0 and type(anyRule.SetPropertyTransition) == "function" then
			local info = TweenInfo.new(transitionSec)
			local setTrans = anyRule.SetPropertyTransition :: (any, string, TweenInfo) -> ()
			for k in pairs(props) do
				if k == "BackgroundColor3" or k == "TextColor3" or k == "Color" then pcall(function() setTrans(anyRule, k, info) end) end
			end
		end
		rule.Parent = parentSheet
		if priorityIndex ~= nil then pcall(function() anyRule.Priority = priorityIndex end) end
		return rule
	end)
	if ok and created then return created end
	return nil
end

local function addStyleQueries(parentSheet: Instance)
	for _, qDef in ipairs(STYLE_QUERY_DEFS) do
		pcall(function()
			local q = Instance.new("StyleQuery") :: any
			q.Name = qDef.name
			q.Query = qDef.query
			q.Parent = parentSheet
			addStyleRule(q, qDef.targetSelector, qDef.props, 900)
		end)
	end
end

local function updateSheetRules(sheet: Instance, tokens: ThemeTokens)
	local rulesBySel: { [string]: Instance } = {}
	for _, ch in ipairs(sheet:GetChildren()) do
		if ch:IsA("StyleRule") then
			local sel = (ch :: any).Selector
			if typeof(sel) == "string" then rulesBySel[sel] = ch end
		end
	end
	for _, def in ipairs(RULE_DEFS) do
		local rule = rulesBySel[def.selector] or activeRules[def.selector]
		if rule then
			local props = def.props(tokens)
			pcall(function()
				local anyRule: any = rule
				if type(anyRule.SetProperty) == "function" then
					local setProp = anyRule.SetProperty :: (any, string, any) -> ()
					for propName, propVal in pairs(props) do
						setProp(anyRule, propName, propVal)
					end
				elseif type(anyRule.SetProperties) == "function" then
					(anyRule.SetProperties :: (any, { [string]: any }) -> ())(anyRule, props)
				end
			end)
		end
	end
end

local RULE_DEF_BY_CLASS: { [string]: RuleDef } = {}
local STROKE_DEF_BY_CLASS: { [string]: RuleDef } = {}
for _, def in ipairs(RULE_DEFS) do
	if string.sub(def.selector, 1, 1) == "." then
		local base, isStroke = string.match(def.selector, "^%.([%w_]+)(%s*::UIStroke)$")
		if base and isStroke then
			STROKE_DEF_BY_CLASS[base] = def
		elseif not string.find(def.selector, "::", 1, true) and not string.find(def.selector, ":", 1, true) then
			local plain = string.sub(def.selector, 2)
			RULE_DEF_BY_CLASS[plain] = def
		end
	end
end

local function clampMatteColor(c: Color3): Color3 return Color3.fromRGB(math.clamp(math.floor(c.R * 255 + 0.5), 0, 217), math.clamp(math.floor(c.G * 255 + 0.5), 0, 217), math.clamp(math.floor(c.B * 255 + 0.5), 0, 217)) end

local function applyClassPropsDirect(inst: Instance, className: string, t: ThemeTokens)
	if not inst.Parent then return end
	local def = RULE_DEF_BY_CLASS[className]
	if def then
		local props = def.props(t)
		local isText = inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")
		if props.BackgroundColor3 ~= nil and inst:IsA("GuiObject") then inst.BackgroundColor3 = props.BackgroundColor3 end
		if props.TextColor3 ~= nil and isText then (inst :: any).TextColor3 = props.TextColor3 end
		if props.Font ~= nil and isText then (inst :: any).Font = props.Font end
		if props.TextStrokeTransparency ~= nil and isText then (inst :: any).TextStrokeTransparency = props.TextStrokeTransparency end
		if props.AutoButtonColor ~= nil and inst:IsA("GuiButton") then inst.AutoButtonColor = props.AutoButtonColor end
	end
	local sDef = STROKE_DEF_BY_CLASS[className]
	if sDef then
		local st = inst:FindFirstChildOfClass("UIStroke")
		if st then
			local sProps = sDef.props(t)
			if sProps.ApplyStrokeMode ~= nil then st.ApplyStrokeMode = sProps.ApplyStrokeMode end
			if sProps.Color ~= nil then st.Color = sProps.Color end
		end
	end
end

local function applyFallbackColors(tokens: ThemeTokens)
	if boundTargets.modalFrame then applyClassPropsDirect(boundTargets.modalFrame, "TarosPanel", tokens) end
	if boundTargets.currencyCard then applyClassPropsDirect(boundTargets.currencyCard, "TarosCard", tokens) end
	if boundTargets.islandBanner and boundTargets.islandBanner:IsA("TextLabel") then
		applyClassPropsDirect(boundTargets.islandBanner, "TarosCard", tokens)
		boundTargets.islandBanner.TextStrokeTransparency = 1
	end
	if boundTargets.clockBanner and boundTargets.clockBanner:IsA("TextLabel") then
		applyClassPropsDirect(boundTargets.clockBanner, "TarosCard", tokens)
		boundTargets.clockBanner.TextStrokeTransparency = 1
	end
	if boundTargets.modalTitle then applyClassPropsDirect(boundTargets.modalTitle, "TarosTitle", tokens) end

	-- Re-skin every tagged open instance instantaneously (zero frame rebuild!)
	for inst, clsMap in pairs(taggedClasses) do
		if inst and inst.Parent then
			for clsName in pairs(clsMap) do
				applyClassPropsDirect(inst, clsName, tokens)
			end
		end
	end
end

function TarosStyleSheet.getTokens(themeId: string?): ThemeTokens
	local resolved = normalizeThemeId(themeId or activeThemeId)
	return TarosStyleSheet.THEMES[resolved]
end

function TarosStyleSheet.getRarityClass(rarity: string?): string
	local r = string.lower(tostring(rarity or "common"))
	if string.find(r, "myth", 1, true) then
		return "RarityMythical"
	elseif string.find(r, "legend", 1, true) then
		return "RarityLegendary"
	elseif string.find(r, "rare", 1, true) then
		return "RarityRare"
	elseif string.find(r, "uncommon", 1, true) then
		return "RarityUncommon"
	end
	return "RarityCommon"
end

function TarosStyleSheet.attach(screenGui: ScreenGui, targets: { [string]: GuiObject }?): Instance?
	boundTargets = targets or {}

	pcall(function()
		local oldLink = screenGui:FindFirstChild("TarosStyleLink")
		if oldLink then oldLink:Destroy() end
		local oldFolder = screenGui:FindFirstChild("TarosStyleSheets")
		if oldFolder then oldFolder:Destroy() end
	end)

	activeCoreSheet = nil
	activeBaseSheet = nil
	themeDeriveSheets = {}
	activeDerive = nil
	activeRules = {}
	styleEngineAvailable = false

	local initialTokens = TarosStyleSheet.THEMES[activeThemeId]
	local ok = pcall(function()
		local folder = Instance.new("Folder")
		folder.Name = "TarosStyleSheets"
		folder.Parent = screenGui

		-- 3-Sheet StyleDerive hierarchy: CoreTokensSheet -> ThemeSheet -> TarosDesignSheet
		local coreSheet = createCoreTokensSheet()
		if coreSheet then
			coreSheet.Parent = folder
			activeCoreSheet = coreSheet
		end

		for id, tokens in pairs(TarosStyleSheet.THEMES) do
			local sheetName = if id == "HighContrastPvP" then "HighContrastPvPSheet" else "VictorianTarotGoldSheet"
			local tokSheet = createTokenSheet(sheetName, tokens, coreSheet)
			if tokSheet then
				tokSheet.Parent = folder
				themeDeriveSheets[id] = tokSheet
			end
		end

		local designSheet = Instance.new("StyleSheet")
		designSheet.Name = "TarosDesignSheet"
		designSheet.Parent = folder
		activeBaseSheet = designSheet

		local derive = Instance.new("StyleDerive")
		derive.Name = "ActiveThemeDerive"
		derive.StyleSheet = themeDeriveSheets[activeThemeId] :: any
		derive.Parent = designSheet
		activeDerive = derive

		for idx, def in ipairs(RULE_DEFS) do
			local rule = addStyleRule(designSheet, def.selector, def.props(initialTokens), idx, def.transitionSec)
			if rule then activeRules[def.selector] = rule end
		end

		addStyleQueries(designSheet)

		local link = Instance.new("StyleLink")
		link.Name = "TarosStyleLink"
		link.StyleSheet = designSheet
		link.Parent = screenGui
	end)

	styleEngineAvailable = ok

	if styleEngineAvailable then
		local okCs, cs = pcall(function() return game:GetService("CollectionService") end)
		if okCs and cs then
			for inst, clsMap in pairs(taggedClasses) do
				if inst and inst.Parent then
					for clsName in pairs(clsMap) do
						pcall(function() cs:AddTag(inst, clsName) end)
					end
				end
			end
		end
	end

	if boundTargets.modalFrame then
		TarosStyleSheet.tag(boundTargets.modalFrame, "TarosSurface")
		TarosStyleSheet.tag(boundTargets.modalFrame, "TarosPanel")
		TarosStyleSheet.tag(boundTargets.modalFrame, "TarosAccentStroke")
	end
	if boundTargets.currencyCard then TarosStyleSheet.tag(boundTargets.currencyCard, "TarosCard") end
	if boundTargets.islandBanner then TarosStyleSheet.tag(boundTargets.islandBanner, "TarosCard") end
	if boundTargets.clockBanner then TarosStyleSheet.tag(boundTargets.clockBanner, "TarosCard") end
	if boundTargets.modalTitle then
		TarosStyleSheet.tag(boundTargets.modalTitle, "TarosModalTitle")
		TarosStyleSheet.tag(boundTargets.modalTitle, "TarosTitle")
	end

	TarosStyleSheet.applyTheme(activeBaseSheet, activeThemeId)
	return activeBaseSheet
end

function TarosStyleSheet.tag(inst: Instance?, className: string)
	if not inst or className == "" then return end
	local cleanClass = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	local clsMap = taggedClasses[inst]
	if not clsMap then
		clsMap = {}
		taggedClasses[inst] = clsMap
	end
	clsMap[cleanClass] = true

	if styleEngineAvailable then
		local def = RULE_DEF_BY_CLASS[cleanClass]
		if def then
			local props = def.props(TarosStyleSheet.THEMES[activeThemeId])
			for propName in pairs(props) do
				pcall((inst :: any).ResetPropertyToDefault, inst, propName)
			end
		end
		pcall(function()
			local CollectionService = game:GetService("CollectionService")
			CollectionService:AddTag(inst, cleanClass)
		end)
	else
		-- Seed initial token styling directly only when the StyleSheet engine is unavailable
		applyClassPropsDirect(inst, cleanClass, TarosStyleSheet.THEMES[activeThemeId])
	end
end

function TarosStyleSheet.untag(inst: Instance?, className: string)
	if not inst or className == "" then return end
	local cleanClass = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	local clsMap = taggedClasses[inst]
	if clsMap then clsMap[cleanClass] = nil end
	if styleEngineAvailable then pcall(function()
		local CollectionService = game:GetService("CollectionService")
		CollectionService:RemoveTag(inst, cleanClass)
	end) end
end

function TarosStyleSheet.setClass(inst: Instance?, className: string, exclusiveGroup: { string }?)
	if not inst then return end
	local cleanNew = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	if exclusiveGroup then
		for _, oldCls in ipairs(exclusiveGroup) do
			local cleanOld = if string.sub(oldCls, 1, 1) == "." then string.sub(oldCls, 2) else oldCls
			if cleanOld ~= cleanNew then TarosStyleSheet.untag(inst, cleanOld) end
		end
	end
	TarosStyleSheet.tag(inst, cleanNew)
end

function TarosStyleSheet.setSemanticInk(inst: Instance?, color: Color3?)
	if not inst or not color then return end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then (inst :: any).TextColor3 = clampMatteColor(color) end
end

function TarosStyleSheet.setSemanticFill(inst: Instance?, color: Color3?)
	if not inst or not color then return end
	if inst:IsA("GuiObject") then inst.BackgroundColor3 = clampMatteColor(color) end
end

function TarosStyleSheet.setSemanticStroke(inst: Instance?, color: Color3?)
	if not inst or not color then return end
	if inst:IsA("UIStroke") then
		inst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		inst.Color = clampMatteColor(color)
	end
end

function TarosStyleSheet.setFont(inst: Instance?, font: Enum.Font)
	if not inst then return end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then (inst :: any).Font = font end
end

function TarosStyleSheet.isEngineAvailable(): boolean return styleEngineAvailable end

function TarosStyleSheet.resetPropertyToDefault(inst: Instance?, propName: string): boolean
	if not inst or propName == "" then return false end
	local ok = pcall(function()
		local fn = (inst :: any).ResetPropertyToDefault
		if type(fn) == "function" then
			(fn :: (Instance, string) -> ())(inst, propName)
		else
			error("ResetPropertyToDefault unavailable")
		end
	end)
	return ok
end

function TarosStyleSheet.getStyled(inst: Instance?, propName: string): any
	if not inst or propName == "" then return nil end
	local ok, val = pcall(function()
		local fn = (inst :: any).GetStyled
		if type(fn) == "function" then return (fn :: (Instance, string) -> any)(inst, propName) end
		return (inst :: any)[propName]
	end)
	if ok then return val end
	return nil
end

-- Supports both applyTheme(sheet, themeId) and backward-compatible applyTheme(themeId)
function TarosStyleSheet.applyTheme(sheetOrThemeId: any, maybeThemeId: string?)
	local targetSheet: Instance? = activeBaseSheet
	local rawThemeId: any = sheetOrThemeId
	if maybeThemeId ~= nil then
		if typeof(sheetOrThemeId) == "Instance" then targetSheet = sheetOrThemeId end
		rawThemeId = maybeThemeId
	end

	local resolved = normalizeThemeId(rawThemeId)
	activeThemeId = resolved
	local tokens = TarosStyleSheet.THEMES[resolved]

	if styleEngineAvailable and targetSheet then
		pcall(function()
			local derive = activeDerive :: any
			local nextSheet = themeDeriveSheets[resolved]
			if derive and nextSheet then derive.StyleSheet = nextSheet end
		end)
		updateSheetRules(targetSheet, tokens)
	else
		-- Fallback re-skin for runtimes without the StyleSheet engine (zero frame rebuild)
		applyFallbackColors(tokens)
	end
end

function TarosStyleSheet.getTheme(): ThemeId return activeThemeId end

function TarosStyleSheet.getBaseSheet(): Instance? return activeBaseSheet end

function TarosStyleSheet.getCoreSheet(): Instance? return activeCoreSheet end

return TarosStyleSheet
