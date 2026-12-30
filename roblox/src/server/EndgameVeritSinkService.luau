--!strict
-- Extracted Sea 2/3 Endgame Verit Sinks & Foundry Scroll Crafting Service
-- Keeps EconomyAndShopService.luau strictly < 1,100 LOC.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FoundryScrollConfig = require(Shared:WaitForChild("FoundryScrollConfig"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))

local EndgameVeritSinkService = {}

export type EndgameSinkDef = {
	id: string,
	name: string,
	minSea: number,
	veritCost: number,
	specialItems: { [string]: number }?,
	reagents: { [string]: number }?,
	label: string,
}

EndgameVeritSinkService.ENDGAME_VERIT_SINKS = {
	sea2_foundry_catalyst = {
		id = "sea2_foundry_catalyst",
		name = "Foundry Cipher Catalyst",
		minSea = 2,
		veritCost = 1250000,
		specialItems = { contraband_cipher_ledger = 1 },
		reagents = { HighHarborPhial_S2 = 1 },
		label = "+1x Cipher Ledger & +1x High Harbor Phial",
	},
	sea2_ship_blueprint = {
		id = "sea2_ship_blueprint",
		name = "Grand Port Hull Schematic",
		minSea = 2,
		veritCost = 2500000,
		specialItems = { ship_schematic_upgrade_s2 = 1, naval_tarot_chest = 1 },
		label = "+1x Sea 2 Ship Schematic & +1x Naval Tarot Chest",
	},
	sea2_potion_catalyst = {
		id = "sea2_potion_catalyst",
		name = "High-Harbor Alchemy Catalyst",
		minSea = 2,
		veritCost = 950000,
		reagents = { HighHarborPhial_S2 = 3, QuicksilverTarotSalt_S2 = 2 },
		label = "+3x High Harbor Phial & +2x Quicksilver Salt",
	},
	sea3_sovereign_seal_catalyst = {
		id = "sea3_sovereign_seal_catalyst",
		name = "Sovereign Admiralty Wax Cache",
		minSea = 3,
		veritCost = 6500000,
		specialItems = { contraband_admiralty_wax = 2 },
		label = "+2x Admiralty Wax (Sovereign-Seal Scroll crafting)",
	},
	sea3_ship_schematic = {
		id = "sea3_ship_schematic",
		name = "Firmament Ship Schematic",
		minSea = 3,
		veritCost = 12000000,
		specialItems = { ship_schematic_upgrade_s3 = 1, chronos_mastery_hourglass = 1 },
		label = "+1x Sea 3 Ship Schematic & +1x Chronos Hourglass",
	},
	sea3_astral_catalyst = {
		id = "sea3_astral_catalyst",
		name = "Astral Distillation Catalyst",
		minSea = 3,
		veritCost = 4500000,
		reagents = { StarlightPhial_S3 = 4, AstralAmbrosia_S3 = 3 },
		label = "+4x Starlight Phial & +3x Astral Ambrosia",
	},
} :: { [string]: EndgameSinkDef }

function EndgameVeritSinkService.purchaseEndgameSink(deps: any, player: Player, sinkId: string): (boolean, string)
	local cleanId = RemoteSanitizer.cleanString(sinkId, 48)
	local sink = if cleanId then EndgameVeritSinkService.ENDGAME_VERIT_SINKS[cleanId] else nil
	if not sink then return false, "Unknown Sea 2/3 Verits exchange item." end
	local pds = deps.PlayerDataService
	local session = pds.getSession(player)
	if not session or session.loadFailed or not session.profile then return false, "Session unavailable." end
	local p = session.profile :: any
	local seaId = math.max(1, tonumber(p.currentSeaId) or 1)
	if seaId < sink.minSea then
		local msg = string.format("%s unlocks in Sea %d!", sink.name, sink.minSea)
		pds.notify(player, msg, Color3.fromRGB(217, 174, 88))
		return false, msg
	end
	if (tonumber(p.verits) or 0) < sink.veritCost then
		local msg = string.format("Need %d V| for %s!", sink.veritCost, sink.name)
		pds.notify(player, msg, Color3.fromRGB(217, 128, 128))
		return false, msg
	end
	p.verits = (tonumber(p.verits) or 0) - sink.veritCost
	if sink.specialItems then
		p.specialItems = p.specialItems or {}
		for itemId, qty in pairs(sink.specialItems) do
			p.specialItems[itemId] = (tonumber(p.specialItems[itemId]) or 0) + qty
		end
	end
	if sink.reagents then
		local addReagentFn: ((Player, string, number) -> ())? = if type(pds.addReagent) == "function" then pds.addReagent else nil
		for rId, qty in pairs(sink.reagents) do
			if addReagentFn then
				addReagentFn(player, rId, qty)
			else
				p.alchemyReagents = p.alchemyReagents or {}
				p.alchemyReagents[rId] = (tonumber(p.alchemyReagents[rId]) or 0) + qty
			end
		end
	end
	local logEconFn: ((Player, string, string, number, number, string, string) -> ())? = if deps.TelemetryService and type(deps.TelemetryService.logEconomy) == "function" then deps.TelemetryService.logEconomy else nil
	if logEconFn then logEconFn(player, "Sink", "Verits", sink.veritCost, p.verits, "Shop", "endgame_sink_" .. sink.id) end
	session.dirty = true
	local okMsg = string.format("EXCHANGED %d V|: %s (%s)", sink.veritCost, sink.name, sink.label)
	pds.notify(player, okMsg, Color3.fromRGB(214, 186, 86))
	pds.syncClient(player)
	return true, okMsg
end

function EndgameVeritSinkService.craftAndApplyFoundryScroll(deps: any, player: Player, weaponId: string, scrollTierId: string, rngFn: (() -> number)?): (boolean, string, FoundryScrollConfig.WeaponInscription?)
	local cleanWid = RemoteSanitizer.cleanString(weaponId, 64)
	local cleanTier = RemoteSanitizer.cleanString(scrollTierId, 32)
	if not cleanWid or not cleanTier then return false, "Invalid weapon or scroll tier", nil end
	local tier = FoundryScrollConfig.getTier(cleanTier)
	if not tier then return false, "Unknown Foundry Scroll tier", nil end
	local pds = deps.PlayerDataService
	local resultOk = false
	local resultMsg = "Transaction busy"
	local resultIns: FoundryScrollConfig.WeaponInscription? = nil

	RemoteSanitizer.withPlayerTxLock(player.UserId, "FoundryScroll_" .. cleanTier, function()
		local session = pds.getSession(player)
		if not session or session.loadFailed or not session.profile then
			resultMsg = "No active profile"
			return
		end
		local p = session.profile :: any
		p.ownedWeapons = p.ownedWeapons or {}
		p.weaponTemperLevel = p.weaponTemperLevel or {}
		p.weaponInscriptions = p.weaponInscriptions or {}
		p.specialItems = p.specialItems or {}

		local isOwned = (p.ownedWeapons[cleanWid] == true) or (cleanWid == HarborGrappleConfig.id and p.ownedGrapple == true)
		if not isOwned then
			resultMsg = "You do not own that weapon."
			return
		end

		local unlocked, unlockReason = FoundryScrollConfig.isTierUnlocked(p.specialItems, tier.id)
		if not unlocked then
			resultMsg = unlockReason or "Scroll tier locked."
			return
		end

		local stars = math.clamp(math.floor(tonumber(p.weaponTemperLevel[cleanWid]) or 0), 0, 5)
		if stars < tier.minTemperRequired then
			resultMsg = string.format("%s requires +%d Star-Tempering on this weapon!", tier.name, tier.minTemperRequired)
			return
		end

		local haveVerits = tonumber(p.verits) or 0
		local haveTarots = tonumber(p.tarots) or 0
		local haveContraband = tonumber(p.specialItems[tier.contrabandItemId]) or 0
		if haveVerits < tier.veritCost or haveTarots < tier.tarotCost or haveContraband < tier.contrabandCost then
			resultMsg = string.format("Need %d V|, %d Tarots & %dx Humanoid Contraband (%s)!", tier.veritCost, tier.tarotCost, tier.contrabandCost, tier.contrabandItemId)
			return
		end

		local logEconFn: ((Player, string, string, number, number, string, string) -> ())? = if deps.TelemetryService and type(deps.TelemetryService.logEconomy) == "function" then deps.TelemetryService.logEconomy else nil
		if tier.veritCost > 0 then
			p.verits = haveVerits - tier.veritCost
			if logEconFn then logEconFn(player, "Sink", "Verits", tier.veritCost, p.verits, "Shop", "foundry_scroll_" .. tier.id) end
		end
		if tier.tarotCost > 0 then
			p.tarots = haveTarots - tier.tarotCost
			if logEconFn then logEconFn(player, "Sink", "Tarots", tier.tarotCost, p.tarots, "Shop", "foundry_scroll_" .. tier.id) end
		end
		if tier.contrabandCost > 0 then
			local rem = haveContraband - tier.contrabandCost
			p.specialItems[tier.contrabandItemId] = if rem > 0 then rem else nil
		end

		local craftKey = FoundryScrollConfig.getCraftCountKey(tier.id)
		p.specialItems[craftKey] = (tonumber(p.specialItems[craftKey]) or 0) + 1

		local ins = FoundryScrollConfig.rollInscription(tier.id, rngFn)
		if not ins then
			resultMsg = "Failed to roll inscription."
			return
		end
		p.weaponInscriptions[cleanWid] = ins
		session.dirty = true

		local applyStatsFn: ((Player, any) -> ())? = if deps.CombatService and type(deps.CombatService.applyExtraEquipmentStats) == "function" then deps.CombatService.applyExtraEquipmentStats else nil
		if applyStatsFn then applyStatsFn(player, session) end

		local dispName = if cleanWid == HarborGrappleConfig.id then "Harbor Grapple" elseif WeaponsCatalog.WEAPONS[cleanWid] then WeaponsCatalog.WEAPONS[cleanWid].name else cleanWid
		local ksSuffix = if ins.keystone then (" · Keystone: " .. ins.keystone) else ""
		resultOk = true
		resultIns = ins
		resultMsg = string.format("INSCRIBED %s with %s (%d affixes%s)!", dispName, tier.name, tier.affixCount, ksSuffix)
		pds.syncClient(player)
	end)

	local notifyFn: ((Player, string, Color3) -> ())? = if pds and type(pds.notify) == "function" then pds.notify else nil
	if notifyFn then notifyFn(player, resultMsg, if resultOk then Color3.fromRGB(214, 186, 86) else Color3.fromRGB(217, 130, 120)) end
	return resultOk, resultMsg, resultIns
end

function EndgameVeritSinkService.handleRaceArtifactAction(deps: any, purchaseMarketBoundRelic: any, player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("RaceArtifactAction", player.UserId, 5, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local raAct = RemoteSanitizer.cleanString(payload.action, 24)
	if not raAct then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "RaceRelic_" .. raAct, function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		local p = session.profile :: any
		if raAct == "RollRace" then
			local cost = RaceRegistry.REROLL_TAROT_COST
			if session.profile.tarots < cost then
				pds.notify(player, string.format("Need %d Tarots to reroll Race!", cost), Color3.fromRGB(217, 132, 132))
				return
			end
			session.profile.tarots -= cost
			local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
			p.raceId, p.lineageId = picked.id, picked.id
			p.raceVersion, p.lineageTier = math.max(1, p.raceVersion or 1), math.max(1, p.lineageTier or 1)
			deps.TelemetryService.logEconomy(player, "Sink", "Tarots", cost, session.profile.tarots, "Shop", "race_roll_" .. picked.id)
			session.dirty = true
			deps.CombatService.syncSwimBonusAttr(player, session)
			pds.applyDerivedStats(player, false)
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.updateVisuals(player)
			pds.notify(player, string.format("RACE AWAKENED: %s (1/8 · V%d)!", picked.name, p.raceVersion), picked.color)
			pds.syncClient(player)
		elseif raAct == "ToggleOrnament" then
			p.showRaceOrnament, session.dirty = not (p.showRaceOrnament ~= false), true
			pds.updateVisuals(player)
			pds.notify(player, if p.showRaceOrnament then "V1 Race Ornament: VISIBLE" else "V1 Race Ornament: HIDDEN", Color3.fromRGB(204, 214, 217))
			pds.syncClient(player)
		elseif raAct == "BuyArtifact" and typeof(payload.artifactId) == "string" then
			purchaseMarketBoundRelic(player, session, payload.artifactId, "artifact_")
		elseif raAct == "EquipArtifact" and typeof(payload.artifactId) == "string" then
			local def = BoundRelicRegistry.get(payload.artifactId)
			p.ownedRelics = p.ownedRelics or {}
			if not def or not p.ownedRelics[def.id] then
				pds.notify(player, "You do not own that Bound Relic yet.", Color3.fromRGB(217, 132, 132))
				return
			end
			p.activeRelicId, session.dirty = def.id, true
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.notify(player, "EQUIPPED BOUND RELIC: " .. def.name, def.accentColor)
			pds.syncClient(player)
		elseif raAct == "UnequipArtifact" then
			p.activeRelicId, session.dirty = nil, true
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.notify(player, "Bound Relic unequipped.", Color3.fromRGB(196, 204, 216))
			pds.syncClient(player)
		end
	end)
end

return EndgameVeritSinkService
