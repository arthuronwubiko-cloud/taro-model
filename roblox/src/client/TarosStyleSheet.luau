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
}

local TarosStyleSheet = {}

TarosStyleSheet.THEMES = {
	VictorianTarotGold = {
		id = "VictorianTarotGold",
		displayName = "Victorian Tarot Gold",
		surface = Color3.fromRGB(16, 18, 26),
		surfaceAlt = Color3.fromRGB(22, 24, 34),
		cardSurface = Color3.fromRGB(20, 23, 34),
		buttonBg = Color3.fromRGB(30, 34, 48),
		buttonPrimaryBg = Color3.fromRGB(214, 172, 48),
		buttonPrimaryText = Color3.fromRGB(16, 16, 22),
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
		buttonBg = Color3.fromRGB(20, 28, 42),
		buttonPrimaryBg = Color3.fromRGB(0, 194, 208),
		buttonPrimaryText = Color3.fromRGB(10, 14, 20),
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

local RULE_DEFS: { RuleDef } = {
	-- Chrome classes
	{
		selector = ".TarosSurface",
		props = function(t) return { BackgroundColor3 = t.surface } end,
	},
	{
		selector = ".TarosPanel",
		props = function(t) return { BackgroundColor3 = t.surface } end,
	},
	{
		selector = ".TarosPanel ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.accent } end,
	},
	{
		selector = ".TarosPanelAlt",
		props = function(t) return { BackgroundColor3 = t.surfaceAlt } end,
	},
	{
		selector = ".TarosPanelAlt ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.cardStroke } end,
	},
	{
		selector = ".TarosCard",
		props = function(t) return { BackgroundColor3 = t.cardSurface } end,
	},
	{
		selector = ".TarosCard ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.cardStroke } end,
	},
	{
		selector = ".TarosButton",
		props = function(t)
			return {
				BackgroundColor3 = t.buttonBg,
				TextColor3 = t.textBody,
				Font = t.fontBody,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosButton ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.cardStroke } end,
	},
	{
		selector = ".TarosButtonPrimary",
		props = function(t)
			return {
				BackgroundColor3 = t.buttonPrimaryBg,
				TextColor3 = t.buttonPrimaryText,
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosButtonPrimary ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.accent } end,
	},
	{
		selector = ".TarosButtonDanger",
		props = function(t)
			return {
				BackgroundColor3 = t.buttonDangerBg,
				TextColor3 = t.textBody,
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosButtonDanger ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.buttonDangerStroke } end,
	},
	{
		selector = ".TarosTitle",
		props = function(t)
			return {
				TextColor3 = t.textPrimary,
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosModalTitle",
		props = function(t)
			return {
				TextColor3 = t.textPrimary,
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosBody",
		props = function(t)
			return {
				TextColor3 = t.textBody,
				Font = t.fontBody,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosCaption",
		props = function(t)
			return {
				TextColor3 = t.textCaption,
				Font = t.fontCaption,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosDivider",
		props = function(t) return { BackgroundColor3 = t.divider } end,
	},
	{
		selector = ".TarosAccentStroke ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.accent } end,
	},
	-- Semantic HUD bar classes
	{
		selector = ".BarHealth",
		props = function(t) return { BackgroundColor3 = t.barHealth } end,
	},
	{
		selector = ".BarEnergy",
		props = function(t) return { BackgroundColor3 = t.barEnergy } end,
	},
	{
		selector = ".BarExp",
		props = function(t) return { BackgroundColor3 = t.barExp } end,
	},
	{
		selector = ".BarMastery",
		props = function(t) return { BackgroundColor3 = t.barMastery } end,
	},
	-- Semantic Rarity classes
	{
		selector = ".RarityCommon",
		props = function(t) return { TextColor3 = t.rarityCommon } end,
	},
	{
		selector = ".RarityCommon ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.rarityCommon } end,
	},
	{
		selector = ".RarityUncommon",
		props = function(t) return { TextColor3 = t.rarityUncommon } end,
	},
	{
		selector = ".RarityUncommon ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.rarityUncommon } end,
	},
	{
		selector = ".RarityRare",
		props = function(t) return { TextColor3 = t.rarityRare } end,
	},
	{
		selector = ".RarityRare ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.rarityRare } end,
	},
	{
		selector = ".RarityLegendary",
		props = function(t) return { TextColor3 = t.rarityLegendary } end,
	},
	{
		selector = ".RarityLegendary ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.rarityLegendary } end,
	},
	{
		selector = ".RarityMythical",
		props = function(t) return { TextColor3 = t.rarityMythical } end,
	},
	{
		selector = ".RarityMythical ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.rarityMythical } end,
	},
	-- Semantic Map / Nautical Chart classes (matte parchment & brass; adapts to HighContrastPvP)
	{
		selector = ".TarosMapCanvas",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(186, 198, 208) else Color3.fromRGB(204, 188, 152) } end,
	},
	{
		selector = ".TarosMapSea",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(36, 78, 108) else Color3.fromRGB(152, 174, 178) } end,
	},
	{
		selector = ".TarosMapInkTitle",
		props = function(t) return { TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapInkBody",
		props = function(t) return { TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22), Font = t.fontBody, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapInkDot",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22) } end,
	},
	{
		selector = ".TarosMapStrip",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 24, 34) else Color3.fromRGB(48, 36, 26), TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152), Font = t.fontBody, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapPill",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.surface else Color3.fromRGB(26, 22, 18) } end,
	},
	{
		selector = ".TarosMapOverlay",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.surface else Color3.fromRGB(24, 20, 16) } end,
	},
	{
		selector = ".TarosMapParchmentText",
		props = function(t) return { TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152), Font = t.fontBody, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapParchmentTitle",
		props = function(t) return { TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapBrassBtn",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.buttonPrimaryBg else Color3.fromRGB(168, 132, 54), TextColor3 = Color3.fromRGB(22, 18, 14), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapPinnedBtn",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(38, 168, 86) else Color3.fromRGB(48, 124, 72), TextColor3 = Color3.fromRGB(214, 214, 216), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapToggleIdle",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.buttonBg else Color3.fromRGB(48, 42, 34), TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapToggleActive",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 108, 118) else Color3.fromRGB(38, 86, 84), TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosMapPhenomenon",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(44, 34, 58) else Color3.fromRGB(68, 54, 48) } end,
	},
	{
		selector = ".TarosMapPlayerDot",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 198, 216) else Color3.fromRGB(48, 128, 186) } end,
	},
	{
		selector = ".TarosMapFlashpoint",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(168, 34, 44) else Color3.fromRGB(98, 28, 32) } end,
	},
	{
		selector = ".TarosMapAllyDot",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 194, 208) else Color3.fromRGB(56, 164, 156) } end,
	},
	-- Semantic combat / HUD / gamepad / status state classes
	{
		selector = ".TarosStateSelected",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(22, 58, 72) else Color3.fromRGB(58, 48, 22) } end,
	},
	{
		selector = ".TarosStateCounter",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(16, 86, 118) else Color3.fromRGB(24, 68, 88) } end,
	},
	{
		selector = ".TarosStateLocked",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(16, 18, 24) else Color3.fromRGB(22, 22, 28) } end,
	},
	{
		selector = ".TarosStateIdle",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 22, 32) else Color3.fromRGB(18, 20, 30) } end,
	},
	{
		selector = ".TarosStateActive",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(38, 168, 86) else Color3.fromRGB(40, 128, 68) } end,
	},
	{
		selector = ".TarosStateActiveSoft",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(26, 98, 56) else Color3.fromRGB(40, 96, 54) } end,
	},
	{
		selector = ".TarosStateIdleGreen",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 38, 30) else Color3.fromRGB(28, 48, 34) } end,
	},
	{
		selector = ".TarosStateSprintOn",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(48, 196, 102) else Color3.fromRGB(68, 208, 112) } end,
	},
	{
		selector = ".TarosStateSprintOff",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(36, 98, 68) else Color3.fromRGB(58, 128, 86) } end,
	},
	{
		selector = ".TarosStateQueued",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(10, 58, 72) else Color3.fromRGB(16, 44, 58), TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 208, 216) else Color3.fromRGB(64, 198, 216) } end,
	},
	{
		selector = ".TarosStateUnqueued",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.cardSurface else Color3.fromRGB(22, 26, 38), TextColor3 = t.textBody } end,
	},
	{
		selector = ".TarosStateAura",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(142, 48, 204) else Color3.fromRGB(118, 42, 186) } end,
	},
	{
		selector = ".TarosStateInstinct",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 148, 198) else Color3.fromRGB(32, 132, 186) } end,
	},
	{
		selector = ".TarosStatePillIdle",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.surfaceAlt else Color3.fromRGB(26, 28, 40) } end,
	},
	{
		selector = ".TarosStateBroken",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(148, 28, 36) else Color3.fromRGB(98, 30, 36) } end,
	},
	{
		selector = ".TarosStateBlockOn",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(96, 158, 216) else Color3.fromRGB(132, 156, 212) } end,
	},
	{
		selector = ".TarosStateBlockOff",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(52, 68, 94) else Color3.fromRGB(82, 92, 118) } end,
	},
	{
		selector = ".TarosPipReady",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 208, 216) else Color3.fromRGB(82, 204, 216) } end,
	},
	{
		selector = ".TarosPipBroken",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(214, 52, 58) else Color3.fromRGB(196, 58, 62) } end,
	},
	{
		selector = ".TarosPipEmpty",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(28, 38, 54) else Color3.fromRGB(48, 56, 72) } end,
	},
	{
		selector = ".TarosBarWarn",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(216, 188, 64) else Color3.fromRGB(214, 178, 62) } end,
	},
	{
		selector = ".TarosBarDanger",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(214, 48, 56) else Color3.fromRGB(208, 68, 68) } end,
	},
	{
		selector = ".TarosSlashLight",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(217, 212, 198) } end,
	},
	{
		selector = ".TarosSlashGold",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(217, 186, 92) } end,
	},
	{
		selector = ".TarosDamageNormal",
		props = function(t) return { TextColor3 = Color3.fromRGB(217, 210, 200), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosDamageCrit",
		props = function(t) return { TextColor3 = Color3.fromRGB(217, 186, 68), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosSealBanner",
		props = function(t) return { BackgroundColor3 = Color3.fromRGB(22, 18, 30), TextColor3 = Color3.fromRGB(217, 206, 112), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosHighlightGold",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(216, 188, 72) } end,
	},
	{
		selector = ".TarosHomePin",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(112, 212, 168) } end,
	},
	{
		selector = ".TarosParityOk",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(58, 198, 108) } end,
	},
	{
		selector = ".TarosParityBad",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(208, 56, 62) } end,
	},
	-- Global zero-glow typography safety rules
	{
		selector = "TextLabel",
		props = function(_t) return { TextStrokeTransparency = 1 } end,
	},
	{
		selector = "TextButton",
		props = function(_t) return { TextStrokeTransparency = 1 } end,
	},
}

local activeThemeId: ThemeId = "VictorianTarotGold"
local boundTargets: { [string]: GuiObject } = {}
local activeBaseSheet: Instance? = nil
local themeDeriveSheets: { [string]: Instance } = {}
local activeDerive: Instance? = nil
local activeRules: { [string]: Instance } = {}
local styleEngineAvailable = false
local taggedClasses: { [Instance]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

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
		s:SetAttribute("ColorSurfaceAlt", tokens.surfaceAlt)
		s:SetAttribute("ColorCardSurface", tokens.cardSurface)
		s:SetAttribute("ColorAccent", tokens.accent)
		s:SetAttribute("ColorText", tokens.textBody)
		s:SetAttribute("StrokeColor", tokens.cardStroke)
		s:SetAttribute("ColorBarHealth", tokens.barHealth)
		s:SetAttribute("ColorBarEnergy", tokens.barEnergy)
		s:SetAttribute("ColorBarExp", tokens.barExp)
		s:SetAttribute("ColorBarMastery", tokens.barMastery)
		return s
	end)
	if ok and sheet then
		return sheet
	end
	return nil
end

local function addStyleRule(parentSheet: Instance, selector: string, props: { [string]: any }): Instance?
	local ok, created = pcall(function()
		local rule = Instance.new("StyleRule")
		rule.Name = "Rule_" .. string.gsub(selector, "[^%w_]", "_")
		rule.Selector = selector
		local anyRule: any = rule
		if type(anyRule.SetProperties) == "function" then
			anyRule:SetProperties(props)
		elseif type(anyRule.SetProperty) == "function" then
			for k, v in pairs(props) do
				anyRule:SetProperty(k, v)
			end
		end
		rule.Parent = parentSheet
		return rule
	end)
	if ok and created then
		return created
	end
	return nil
end

local function updateSheetRules(sheet: Instance, tokens: ThemeTokens)
	local rulesBySel: { [string]: Instance } = {}
	for _, ch in ipairs(sheet:GetChildren()) do
		if ch:IsA("StyleRule") then
			local sel = (ch :: any).Selector
			if typeof(sel) == "string" then
				rulesBySel[sel] = ch
			end
		end
	end
	for _, def in ipairs(RULE_DEFS) do
		local rule = rulesBySel[def.selector] or activeRules[def.selector]
		if rule then
			local props = def.props(tokens)
			pcall(function()
				local anyRule: any = rule
				if type(anyRule.SetProperty) == "function" then
					for propName, propVal in pairs(props) do
						anyRule:SetProperty(propName, propVal)
					end
				elseif type(anyRule.SetProperties) == "function" then
					anyRule:SetProperties(props)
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
		else
			local plain = string.sub(def.selector, 2)
			RULE_DEF_BY_CLASS[plain] = def
		end
	end
end

local function clampMatteColor(c: Color3): Color3
	return Color3.fromRGB(
		math.clamp(math.floor(c.R * 255 + 0.5), 0, 217),
		math.clamp(math.floor(c.G * 255 + 0.5), 0, 217),
		math.clamp(math.floor(c.B * 255 + 0.5), 0, 217)
	)
end

local function applyClassPropsDirect(inst: Instance, className: string, t: ThemeTokens)
	if not inst.Parent then
		return
	end
	local def = RULE_DEF_BY_CLASS[className]
	if def then
		local props = def.props(t)
		local isText = inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")
		if props.BackgroundColor3 ~= nil and inst:IsA("GuiObject") then
			inst.BackgroundColor3 = props.BackgroundColor3
		end
		if props.TextColor3 ~= nil and isText then
			(inst :: any).TextColor3 = props.TextColor3
		end
		if props.Font ~= nil and isText then
			(inst :: any).Font = props.Font
		end
		if props.TextStrokeTransparency ~= nil and isText then
			(inst :: any).TextStrokeTransparency = props.TextStrokeTransparency
		end
	end
	local sDef = STROKE_DEF_BY_CLASS[className]
	if sDef then
		local st = inst:FindFirstChildOfClass("UIStroke")
		if st then
			local sProps = sDef.props(t)
			if sProps.ApplyStrokeMode ~= nil then
				st.ApplyStrokeMode = sProps.ApplyStrokeMode
			end
			if sProps.Color ~= nil then
				st.Color = sProps.Color
			end
		end
	end
end

local function applyFallbackColors(tokens: ThemeTokens)
	if boundTargets.modalFrame then
		applyClassPropsDirect(boundTargets.modalFrame, "TarosPanel", tokens)
	end
	if boundTargets.currencyCard then
		applyClassPropsDirect(boundTargets.currencyCard, "TarosCard", tokens)
	end
	if boundTargets.islandBanner and boundTargets.islandBanner:IsA("TextLabel") then
		applyClassPropsDirect(boundTargets.islandBanner, "TarosCard", tokens)
		boundTargets.islandBanner.TextStrokeTransparency = 1
	end
	if boundTargets.clockBanner and boundTargets.clockBanner:IsA("TextLabel") then
		applyClassPropsDirect(boundTargets.clockBanner, "TarosCard", tokens)
		boundTargets.clockBanner.TextStrokeTransparency = 1
	end
	if boundTargets.modalTitle then
		applyClassPropsDirect(boundTargets.modalTitle, "TarosTitle", tokens)
	end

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

		for _, def in ipairs(RULE_DEFS) do
			local rule = addStyleRule(baseSheet, def.selector, def.props(initialTokens))
			if rule then
				activeRules[def.selector] = rule
			end
		end

		local link = Instance.new("StyleLink")
		link.Name = "TarosStyleLink"
		link.StyleSheet = baseSheet
		link.Parent = screenGui
	end)

	styleEngineAvailable = ok

	if styleEngineAvailable then
		local okCs, cs = pcall(function()
			return game:GetService("CollectionService")
		end)
		if okCs and cs then
			for inst, clsMap in pairs(taggedClasses) do
				if inst and inst.Parent then
					for clsName in pairs(clsMap) do
						pcall(function()
							cs:AddTag(inst, clsName)
						end)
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
	if boundTargets.currencyCard then
		TarosStyleSheet.tag(boundTargets.currencyCard, "TarosCard")
	end
	if boundTargets.islandBanner then
		TarosStyleSheet.tag(boundTargets.islandBanner, "TarosCard")
	end
	if boundTargets.clockBanner then
		TarosStyleSheet.tag(boundTargets.clockBanner, "TarosCard")
	end
	if boundTargets.modalTitle then
		TarosStyleSheet.tag(boundTargets.modalTitle, "TarosModalTitle")
		TarosStyleSheet.tag(boundTargets.modalTitle, "TarosTitle")
	end

	TarosStyleSheet.applyTheme(activeBaseSheet, activeThemeId)
	return activeBaseSheet
end

function TarosStyleSheet.tag(inst: Instance?, className: string)
	if not inst or className == "" then
		return
	end
	local cleanClass = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	local clsMap = taggedClasses[inst]
	if not clsMap then
		clsMap = {}
		taggedClasses[inst] = clsMap
	end
	clsMap[cleanClass] = true

	if styleEngineAvailable then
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
	if not inst or className == "" then
		return
	end
	local cleanClass = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	local clsMap = taggedClasses[inst]
	if clsMap then
		clsMap[cleanClass] = nil
	end
	if styleEngineAvailable then
		pcall(function()
			local CollectionService = game:GetService("CollectionService")
			CollectionService:RemoveTag(inst, cleanClass)
		end)
	end
end

function TarosStyleSheet.setClass(inst: Instance?, className: string, exclusiveGroup: { string }?)
	if not inst then
		return
	end
	local cleanNew = if string.sub(className, 1, 1) == "." then string.sub(className, 2) else className
	if exclusiveGroup then
		for _, oldCls in ipairs(exclusiveGroup) do
			local cleanOld = if string.sub(oldCls, 1, 1) == "." then string.sub(oldCls, 2) else oldCls
			if cleanOld ~= cleanNew then
				TarosStyleSheet.untag(inst, cleanOld)
			end
		end
	end
	TarosStyleSheet.tag(inst, cleanNew)
end

function TarosStyleSheet.setSemanticInk(inst: Instance?, color: Color3?)
	if not inst or not color then
		return
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		(inst :: any).TextColor3 = clampMatteColor(color)
	end
end

function TarosStyleSheet.setSemanticFill(inst: Instance?, color: Color3?)
	if not inst or not color then
		return
	end
	if inst:IsA("GuiObject") then
		inst.BackgroundColor3 = clampMatteColor(color)
	end
end

function TarosStyleSheet.setFont(inst: Instance?, font: Enum.Font)
	if not inst then
		return
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		(inst :: any).Font = font
	end
end

function TarosStyleSheet.isEngineAvailable(): boolean
	return styleEngineAvailable
end

-- Supports both applyTheme(sheet, themeId) and backward-compatible applyTheme(themeId)
function TarosStyleSheet.applyTheme(sheetOrThemeId: any, maybeThemeId: string?)
	local targetSheet: Instance? = activeBaseSheet
	local rawThemeId: any = sheetOrThemeId
	if maybeThemeId ~= nil then
		if typeof(sheetOrThemeId) == "Instance" then
			targetSheet = sheetOrThemeId
		end
		rawThemeId = maybeThemeId
	end

	local resolved = normalizeThemeId(rawThemeId)
	activeThemeId = resolved
	local tokens = TarosStyleSheet.THEMES[resolved]

	if styleEngineAvailable and targetSheet then
		pcall(function()
			local derive = activeDerive :: any
			local nextSheet = themeDeriveSheets[resolved]
			if derive and nextSheet then
				derive.StyleSheet = nextSheet
			end
		end)
		updateSheetRules(targetSheet, tokens)
	else
		-- Fallback re-skin for runtimes without the StyleSheet engine (zero frame rebuild)
		applyFallbackColors(tokens)
	end
end

function TarosStyleSheet.getTheme(): ThemeId
	return activeThemeId
end

function TarosStyleSheet.getBaseSheet(): Instance?
	return activeBaseSheet
end

return TarosStyleSheet
