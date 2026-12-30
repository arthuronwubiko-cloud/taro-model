--!strict
-- Extracted rule & StyleQuery definitions for TarosStyleSheet (keeps both files < 900 LOC post-stylua).
-- All RGB channels strictly <= 217 (matte ink); zero Neon; TextStrokeTransparency = 1; ApplyStrokeMode.Border.

export type RuleDef = {
	selector: string,
	props: (t: any) -> { [string]: any },
	transitionSec: number?,
}

export type StyleQueryDef = {
	name: string,
	query: string,
	targetSelector: string,
	props: { [string]: any },
}

local TarosStyleRuleDefs = {}

TarosStyleRuleDefs.RULE_DEFS = {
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
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(186, 198, 208) else Color3.fromRGB(204, 188, 152),
			}
		end,
	},
	{
		selector = ".TarosMapSea",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(36, 78, 108) else Color3.fromRGB(152, 174, 178),
			}
		end,
	},
	{
		selector = ".TarosMapInkTitle",
		props = function(t)
			return {
				TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapInkBody",
		props = function(t)
			return {
				TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22),
				Font = t.fontBody,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapInkDot",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(14, 18, 26) else Color3.fromRGB(48, 34, 22),
			}
		end,
	},
	{
		selector = ".TarosMapStrip",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 24, 34) else Color3.fromRGB(48, 36, 26),
				TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152),
				Font = t.fontBody,
				TextStrokeTransparency = 1,
			}
		end,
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
		props = function(t)
			return {
				TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152),
				Font = t.fontBody,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapParchmentTitle",
		props = function(t)
			return {
				TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapBrassBtn",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then t.buttonPrimaryBg else Color3.fromRGB(168, 132, 54),
				TextColor3 = Color3.fromRGB(22, 18, 14),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapPinnedBtn",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(38, 168, 86) else Color3.fromRGB(48, 124, 72),
				TextColor3 = Color3.fromRGB(214, 214, 216),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapToggleIdle",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then t.buttonBg else Color3.fromRGB(48, 42, 34),
				TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapToggleActive",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 108, 118) else Color3.fromRGB(38, 86, 84),
				TextColor3 = if t.id == "HighContrastPvP" then t.textBody else Color3.fromRGB(204, 188, 152),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
	},
	{
		selector = ".TarosMapPhenomenon",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(44, 34, 58) else Color3.fromRGB(68, 54, 48),
			}
		end,
	},
	{
		selector = ".TarosMapPlayerDot",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 198, 216) else Color3.fromRGB(48, 128, 186),
			}
		end,
	},
	{
		selector = ".TarosMapFlashpoint",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(168, 34, 44) else Color3.fromRGB(98, 28, 32),
			}
		end,
	},
	{
		selector = ".TarosMapAllyDot",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 194, 208) else Color3.fromRGB(56, 164, 156),
			}
		end,
	},
	-- Semantic combat / HUD / gamepad / status state classes
	{
		selector = ".TarosStateSelected",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(22, 58, 72) else Color3.fromRGB(58, 48, 22),
			}
		end,
	},
	{
		selector = ".TarosStateCounter",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(16, 86, 118) else Color3.fromRGB(24, 68, 88),
			}
		end,
	},
	{
		selector = ".TarosStateLocked",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(16, 18, 24) else Color3.fromRGB(22, 22, 28),
			}
		end,
	},
	{
		selector = ".TarosStateIdle",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 22, 32) else Color3.fromRGB(18, 20, 30),
			}
		end,
	},
	{
		selector = ".TarosStateActive",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(38, 168, 86) else Color3.fromRGB(40, 128, 68),
			}
		end,
	},
	{
		selector = ".TarosStateActiveSoft",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(26, 98, 56) else Color3.fromRGB(40, 96, 54),
			}
		end,
	},
	{
		selector = ".TarosStateIdleGreen",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(18, 38, 30) else Color3.fromRGB(28, 48, 34),
			}
		end,
	},
	{
		selector = ".TarosStateSprintOn",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(48, 196, 102) else Color3.fromRGB(68, 208, 112),
			}
		end,
	},
	{
		selector = ".TarosStateSprintOff",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(36, 98, 68) else Color3.fromRGB(58, 128, 86),
			}
		end,
	},
	{
		selector = ".TarosStateQueued",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(10, 58, 72) else Color3.fromRGB(16, 44, 58),
				TextColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 208, 216) else Color3.fromRGB(64, 198, 216),
			}
		end,
	},
	{
		selector = ".TarosStateUnqueued",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then t.cardSurface else Color3.fromRGB(22, 26, 38),
				TextColor3 = t.textBody,
			}
		end,
	},
	{
		selector = ".TarosStateAura",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(142, 48, 204) else Color3.fromRGB(118, 42, 186),
			}
		end,
	},
	{
		selector = ".TarosStateInstinct",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 148, 198) else Color3.fromRGB(32, 132, 186),
			}
		end,
	},
	{
		selector = ".TarosStatePillIdle",
		props = function(t) return { BackgroundColor3 = if t.id == "HighContrastPvP" then t.surfaceAlt else Color3.fromRGB(26, 28, 40) } end,
	},
	{
		selector = ".TarosStateBroken",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(148, 28, 36) else Color3.fromRGB(98, 30, 36),
			}
		end,
	},
	{
		selector = ".TarosStateBlockOn",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(96, 158, 216) else Color3.fromRGB(132, 156, 212),
			}
		end,
	},
	{
		selector = ".TarosStateBlockOff",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(52, 68, 94) else Color3.fromRGB(82, 92, 118),
			}
		end,
	},
	{
		selector = ".TarosPipReady",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(0, 208, 216) else Color3.fromRGB(82, 204, 216),
			}
		end,
	},
	{
		selector = ".TarosPipBroken",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(214, 52, 58) else Color3.fromRGB(196, 58, 62),
			}
		end,
	},
	{
		selector = ".TarosPipEmpty",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(28, 38, 54) else Color3.fromRGB(48, 56, 72),
			}
		end,
	},
	{
		selector = ".TarosBarWarn",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(216, 188, 64) else Color3.fromRGB(214, 178, 62),
			}
		end,
	},
	{
		selector = ".TarosBarDanger",
		props = function(t)
			return {
				BackgroundColor3 = if t.id == "HighContrastPvP" then Color3.fromRGB(214, 48, 56) else Color3.fromRGB(208, 68, 68),
			}
		end,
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
		props = function(t)
			return {
				BackgroundColor3 = Color3.fromRGB(22, 18, 30),
				TextColor3 = Color3.fromRGB(217, 206, 112),
				Font = t.fontTitle,
				TextStrokeTransparency = 1,
			}
		end,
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
	-- 4-Tier Dark-Slate Elevation classes (WCAG AA/AAA matte foregrounds)
	{
		selector = ".Surface0_AbyssBackdrop",
		props = function(t) return { BackgroundColor3 = t.surface0 } end,
	},
	{
		selector = ".Surface1_SlateCard",
		props = function(t) return { BackgroundColor3 = t.surface1 } end,
	},
	{
		selector = ".Surface2_ElevatedInset",
		props = function(t) return { BackgroundColor3 = t.surface2 } end,
	},
	{
		selector = ".Surface3_ActiveHeader",
		props = function(t) return { BackgroundColor3 = t.surface3 } end,
	},
	-- Pseudo-instance & interaction state rules (0.12s hover/press transition, AutoButtonColor = false)
	{
		selector = ".TarosButton ::UICorner",
		props = function(_t) return { CornerRadius = UDim.new(0, 6) } end,
	},
	{
		selector = ".TarosCard ::UICorner",
		props = function(_t) return { CornerRadius = UDim.new(0, 8) } end,
	},
	{
		selector = ".TarosPanel ::UICorner",
		props = function(_t) return { CornerRadius = UDim.new(0, 10) } end,
	},
	{
		selector = ".TarosButton:Hover",
		props = function(t) return { BackgroundColor3 = t.surface3, AutoButtonColor = false } end,
		transitionSec = 0.12,
	},
	{
		selector = ".TarosButton:Press",
		props = function(t) return { BackgroundColor3 = t.surface0, AutoButtonColor = false } end,
		transitionSec = 0.12,
	},
	{
		selector = ".TarosButtonPrimary:Hover",
		props = function(t) return { BackgroundColor3 = t.accent, AutoButtonColor = false } end,
		transitionSec = 0.12,
	},
	{
		selector = ".TarosButtonPrimary:Press",
		props = function(t) return { BackgroundColor3 = t.surface3, AutoButtonColor = false } end,
		transitionSec = 0.12,
	},
	-- Additional semantic HUD / Cooldown / Quest / Social / ThreatArc / Tooltip classes
	{
		selector = ".TarosBackdropScrim",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(0, 0, 0) } end,
	},
	{
		selector = ".TarosCooldownWedge",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(16, 15, 20) } end,
	},
	{
		selector = ".TarosCooldownBg",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(26, 24, 31) } end,
	},
	{
		selector = ".TarosCooldownBar",
		props = function(t) return { BackgroundColor3 = t.accent } end,
	},
	{
		selector = ".TarosThreatParryable",
		props = function(t) return { BackgroundColor3 = t.threatParryable, TextColor3 = t.threatParryable } end,
	},
	{
		selector = ".TarosThreatUnblockable",
		props = function(t) return { BackgroundColor3 = t.threatUnblockable, TextColor3 = t.threatUnblockable } end,
	},
	{
		selector = ".TarosIframeBar",
		props = function(t) return { BackgroundColor3 = t.iframeTint } end,
	},
	{
		selector = ".TarosIframeBar ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.iframeTint } end,
	},
	{
		selector = ".TarosCutsceneShield",
		props = function(t) return { BackgroundColor3 = t.iframeTint } end,
	},
	{
		selector = ".TarosCutsceneShield ::UIStroke",
		props = function(t) return { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = t.iframeTint } end,
	},
	{
		selector = ".TarosQuestActive",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(58, 28, 36) } end,
	},
	{
		selector = ".TarosQuestDefault",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(30, 44, 64) } end,
	},
	{
		selector = ".TarosSocialRow",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(26, 44, 36) } end,
	},
	{
		selector = ".TarosSocialSwatch",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(48, 56, 38) } end,
	},
	{
		selector = ".TarosSocialPill",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(44, 58, 78) } end,
	},
	{
		selector = ".TarosTooltipChip",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(36, 44, 58) } end,
	},
	{
		selector = ".TarosTitlePill",
		props = function(t) return { BackgroundColor3 = t.surface0 } end,
	},
	{
		selector = ".TarosBannerDark",
		props = function(_t) return { BackgroundColor3 = Color3.fromRGB(14, 16, 26) } end,
	},
	{
		selector = ".TarosTitleGold",
		props = function(t) return { TextColor3 = t.textPrimary, Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	{
		selector = ".TarosTitleInk",
		props = function(t) return { TextColor3 = Color3.fromRGB(217, 217, 217), Font = t.fontTitle, TextStrokeTransparency = 1 } end,
	},
	-- Global zero-glow typography safety rules
	{
		selector = "TextLabel",
		props = function(_t) return { TextStrokeTransparency = 1 } end,
	},
	{
		selector = "TextButton",
		props = function(_t) return { TextStrokeTransparency = 1, AutoButtonColor = false } end,
	},
}

TarosStyleRuleDefs.STYLE_QUERY_DEFS = {
	{
		name = "Query_ViewportSmall",
		query = "@ViewportDisplaySizeSmall",
		targetSelector = ".TarosPanel",
		props = { AutomaticSize = Enum.AutomaticSize.None },
	},
	{ name = "Query_ViewportMedium", query = "@ViewportDisplaySizeMedium", targetSelector = ".TarosCard", props = {} },
	{ name = "Query_ViewportLarge", query = "@ViewportDisplaySizeLarge", targetSelector = ".TarosPanel", props = {} },
	{
		name = "Query_InputTouch",
		query = "@PreferredInputTouch",
		targetSelector = ".TarosButton",
		props = { AutoButtonColor = false },
	},
	{
		name = "Query_InputGamepad",
		query = "@PreferredInputGamepad",
		targetSelector = ".TarosButton",
		props = { AutoButtonColor = false },
	},
	{
		name = "Query_ReducedMotion",
		query = "@ReducedMotionEnabled",
		targetSelector = ".TarosButton:Hover",
		props = { AutoButtonColor = false },
	},
}

return (TarosStyleRuleDefs :: any) :: { RULE_DEFS: { RuleDef }, STYLE_QUERY_DEFS: { StyleQueryDef } }
