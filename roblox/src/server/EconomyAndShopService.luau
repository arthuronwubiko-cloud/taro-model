--!strict
-- Economy & Shop Service (Extracted from Main.server.luau)
-- Owns: idempotent ProcessReceipt, FruitAction (Gacha/Stock/Perm/Consume/Erase),
-- WeaponAction (100 V| Harbor Grapple + Swords/Guns), HarborAction (HomePoint/Boats/Warp),
-- TitleAction, PromoCodeAction, FeatureAction (non-combat economy/settings/market),
-- CombatStyleAction, BlacksmithAction (+1..+5 Star-Temper), RaceArtifactAction, and ItemAction.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local CombatStyleRegistry = require(Shared:WaitForChild("CombatStyleRegistry"))
local Islands = require(Shared:WaitForChild("Islands"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local StatConfig = require(Shared:WaitForChild("StatConfig"))
local AccessoriesAndPassives = require(Shared:WaitForChild("AccessoriesAndPassives"))
local BossAccessoryRegistry = require(Shared:WaitForChild("BossAccessoryRegistry"))
local ItemEffectCatalog = require(Shared:WaitForChild("ItemEffectCatalog"))
local WeaponsCatalog = require(Shared:WaitForChild("WeaponsCatalog"))
local HarborGrappleConfig = require(Shared:WaitForChild("HarborGrappleConfig"))
local Herbs = Shared:WaitForChild("Herbs")
local SpiritHerbRegistry = require(Herbs:WaitForChild("SpiritHerbRegistry"))
local PathwaysFolder = Shared:WaitForChild("Pathways")
local PathwayRegistry = require(PathwaysFolder:WaitForChild("PathwayRegistry"))
local PotionRegistry = require(Shared:WaitForChild("PotionRegistry"))
local RaceRegistry = require(Shared:WaitForChild("RaceRegistry"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local GamepadComfortConfig = require(Shared:WaitForChild("GamepadComfortConfig"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))
local FoundryScrollConfig = require(Shared:WaitForChild("FoundryScrollConfig"))

export type EconomyDeps = {
	PlayerDataService: any,
	CombatService: any,
	PhenomenaClockService: any,
	LoadoutExclusivityService: any,
	StatService: any,
	TitleService: any,
	TelemetryService: any,
	SpawnStreamGuard: any,
	WorldBuilder: any,
	CrossServerBroadcastService: any?,
	BoatService: any?,
}

local EconomyAndShopService = {}

local deps: EconomyDeps
local initialized = false
local warpCooldowns: { [Player]: number } = {}
local phialSipCooldowns: { [Player]: number } = {}
local NPC_PROXIMITY_RADIUS = 60

local function getCurrentHerbStockIds(): { string }
	local allIds: { string } = {}
	for _, fDef in ipairs(SpiritHerbRegistry.PLAYABLE or {}) do
		table.insert(allIds, fDef.id)
	end
	return AccessoriesAndPassives.getRotatingFruitStock(Workspace:GetServerTimeNow(), allIds)
end

local function resetHerbRuntimeState(player: Player, session: any)
	deps.CombatService.setPlayerFlying(player, session, false, 0)
	session.beastTransformed = false
	local sAny = session :: any
	sAny.beastForm = "Base"
	player:SetAttribute("BeastForm", "Base")
end

local function isFloatingMarketActiveAndNear(player: Player, maxRadius: number): (boolean, string?)
	local snap = deps.PhenomenaClockService.getSnapshot()
	if snap.activePhenomenonId ~= "floating_market" then
		return false, "Floating Market (#21) is currently vaulted! Returns on Days 0, 5, 10, 15."
	end
	local marketPos = snap.activePhenomenonCenter or Vector3.new(0, 0, 30000)
	if not deps.CombatService.isNearPosition(player, marketPos, maxRadius) then
		return false, "Visit the Floating Market (#21) to purchase auction wares!"
	end
	return true, nil
end

local function purchaseMarketBoundRelic(player: Player, session: any, relicId: string, logPrefix: string)
	local pds = deps.PlayerDataService
	local p = session.profile :: any
	local rel = BoundRelicRegistry.get(relicId)
	if not rel or rel.sourceType ~= "BossOrMarket" or (rel.marketTarotPrice or 0) <= 0 then
		pds.notify(player, "That Bound Relic drops strictly from its Island Boss (Pity 8)!", Color3.fromRGB(217, 156, 86))
		return
	end
	local okM, errM = isFloatingMarketActiveAndNear(player, 240)
	if not okM then
		pds.notify(player, errM or "Travel to #21 Floating Market!", Color3.fromRGB(217, 156, 86))
		return
	end
	p.ownedRelics = p.ownedRelics or {}
	if p.ownedRelics[rel.id] then
		pds.notify(player, rel.name .. " is already owned — click Equip!", Color3.fromRGB(168, 214, 182))
		return
	end
	if (p.tarots or 0) < rel.marketTarotPrice then
		pds.notify(player, string.format("Need %d Tarots for %s!", rel.marketTarotPrice, rel.name), Color3.fromRGB(217, 118, 118))
		return
	end
	p.tarots -= rel.marketTarotPrice
	p.ownedRelics[rel.id] = true
	p.activeRelicId = rel.id
	deps.TelemetryService.logEconomy(player, "Sink", "Tarots", rel.marketTarotPrice, p.tarots, "Shop", logPrefix .. rel.id)
	session.dirty = true
	deps.CombatService.applyExtraEquipmentStats(player, session)
	pds.notify(player, string.format("MARKET RELIC ACQUIRED: [%s] %s!", rel.grade or "Bound", rel.name), rel.accentColor)
	pds.syncClient(player)
end

local function setupProcessReceipt()
	local permProductIds: { [number]: string } = {}
	for _, herbDef in ipairs(SpiritHerbRegistry.ALL or {}) do
		local prodId = (herbDef :: any).devProductId
		if typeof(prodId) == "number" and prodId > 0 then
			permProductIds[prodId] = herbDef.id
		end
	end
	MarketplaceService.ProcessReceipt = function(receiptInfo: any): Enum.ProductPurchaseDecision
		if type(receiptInfo) ~= "table" or not RemoteSanitizer.isFiniteNumber(receiptInfo.PlayerId) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local lockedOk, decision = RemoteSanitizer.withPlayerTxLock(receiptInfo.PlayerId, "ProcessReceipt", function()
			local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
			if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
			local session = deps.PlayerDataService.getSession(player)
			if not session or session.loadFailed then return Enum.ProductPurchaseDecision.NotProcessedYet end
			local receiptId = RemoteSanitizer.cleanString(tostring(receiptInfo.PurchaseId or ""), 80)
			if not receiptId then return Enum.ProductPurchaseDecision.NotProcessedYet end
			local p = session.profile
			p.processedReceipts = p.processedReceipts or {}
			if p.processedReceipts[receiptId] == true then return Enum.ProductPurchaseDecision.PurchaseGranted end
			local herbId = permProductIds[receiptInfo.ProductId]
			if not herbId then
				warn("[Taros] ProcessReceipt: unknown ProductId", receiptInfo.ProductId, "for", player.Name)
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			local alreadyOwned = (session.profile.ownedPermHerbs[herbId] == true)
			session.profile.ownedPermHerbs[herbId] = true
			p.processedReceipts[receiptId] = true
			session.dirty = true
			deps.PlayerDataService.savePlayer(player, false)
			if session.dirty then
				p.processedReceipts[receiptId] = nil
				if not alreadyOwned then session.profile.ownedPermHerbs[herbId] = nil end
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			deps.TelemetryService.logCustom(player, "PermHerbPurchase_" .. herbId, 1)
			local hDef = SpiritHerbRegistry.get(herbId)
			deps.PlayerDataService.notify(player, "PERMANENT HERB UNLOCKED: " .. (if hDef then hDef.name else herbId) .. "!", if hDef then hDef.color else Color3.fromRGB(217, 186, 68))
			deps.PlayerDataService.syncClient(player)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end)
		return if lockedOk then decision else Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

local function handleFruitAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("FruitAction", player.UserId, 4, 1.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local act = RemoteSanitizer.cleanString(payload.action, 24)
	if not act then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "Herb_" .. act, function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		if act == "RollGacha" then
			local cost = SpiritHerbRegistry.getGachaVeritCost(session.profile.level)
			if session.profile.verits < cost then
				pds.notify(player, string.format("Need %d V| for Spirit Herb Gacha!", cost), Color3.fromRGB(217, 128, 128))
				return
			end
			session.profile.verits -= cost
			local pAny = session.profile :: any
			local curPity = if typeof(pAny.herbGachaPity) == "table"
				then pAny.herbGachaPity
				else { rare = pAny.herbGachaRarePity or 0, legendary = pAny.herbGachaLegPity or 0, mythical = pAny.herbGachaMythPity or 0 }
			local f, triggeredRarity, nextPity = SpiritHerbRegistry.rollGachaWithPity(curPity)
			pAny.herbGachaPity = nextPity
			pAny.herbGachaRarePity, pAny.herbGachaLegPity, pAny.herbGachaMythPity = nextPity.rare, nextPity.legendary, nextPity.mythical
			session.profile.herbStorageBag[f.id] = (session.profile.herbStorageBag[f.id] or 0) + 1
			session.dirty = true
			if f.rarity == "Mythical" then
				deps.TitleService.unlock(player, session.profile :: any, "t075")
				if deps.CrossServerBroadcastService and type(deps.CrossServerBroadcastService.publishMythicalHerbPull) == "function" then
					pcall(deps.CrossServerBroadcastService.publishMythicalHerbPull, player.Name, f.name)
				end
			end
			if f.rarity == "Legendary" then deps.TitleService.unlock(player, session.profile :: any, "t076") end
			local pTag = if triggeredRarity then (" [PITY: " .. tostring(triggeredRarity) .. "!]") else ""
			pds.notify(player, string.format("HERB GACHA%s: [%s] %s stored in your Bag!", pTag, f.rarity, f.name), f.color)
			pds.syncClient(player)
		elseif act == "BuyStock" and typeof(payload.fruitId) == "string" then
			if deps.LoadoutExclusivityService.isInCombat(session :: any) then
				pds.notify(player, "Cannot buy/equip Stock Herb while in combat!", Color3.fromRGB(217, 128, 128))
				return
			end
			local f = SpiritHerbRegistry.get(payload.fruitId)
			if not f or f.secondSeaPreviewOnly then
				pds.notify(player, "Invalid Spirit Herb.", Color3.fromRGB(217, 128, 128))
				return
			end
			local inStock = false
			for _, sid in ipairs(getCurrentHerbStockIds()) do
				if sid == f.id then inStock = true break end
			end
			if not inStock then
				pds.notify(player, f.name .. " is not in the current 4-hour stock rotation!", Color3.fromRGB(217, 168, 92))
				return
			end
			if session.profile.verits < f.veritPrice then
				pds.notify(player, string.format("Need %d V| for %s!", f.veritPrice, f.name), Color3.fromRGB(217, 128, 128))
				return
			end
			session.profile.verits -= f.veritPrice
			session.profile.activeHerbId = f.id
			if not session.profile.masteryArchive["herb:" .. f.id] then session.profile.masteryArchive["herb:" .. f.id] = 1 end
			resetHerbRuntimeState(player, session)
			session.dirty = true
			deps.TitleService.unlock(player, session.profile :: any, "t073")
			pds.updateVisuals(player)
			pds.notify(player, string.format("STOCK PURCHASE: Equipped [%s] %s!", f.rarity, f.name), f.color)
			pds.syncClient(player)
		elseif act == "BuyPerm" and typeof(payload.fruitId) == "string" then
			local f = SpiritHerbRegistry.get(payload.fruitId)
			if not f or f.secondSeaPreviewOnly then return end
			if session.profile.ownedPermHerbs[f.id] then
				pds.notify(player, "You already own Permanent " .. f.name .. "!", Color3.fromRGB(217, 198, 92))
				return
			end
			local prodId = (f :: any).devProductId
			if typeof(prodId) == "number" and prodId > 0 then
				local ok, err = pcall(function() MarketplaceService:PromptProductPurchase(player, prodId) end)
				if not ok then
					warn("[Taros] PromptProductPurchase failed:", err)
					pds.notify(player, "Store prompt failed. Try again shortly.", Color3.fromRGB(217, 128, 128))
				end
			elseif RunService:IsStudio() then
				session.profile.ownedPermHerbs[f.id] = true
				session.dirty = true
				pds.notify(player, "[Studio] Unlocked Permanent " .. f.name .. "!", f.color)
				pds.syncClient(player)
			else
				pds.notify(player, "Permanent Robux Product ID not configured yet for " .. f.name .. ".", Color3.fromRGB(217, 186, 92))
			end
		elseif act == "EquipPerm" and typeof(payload.fruitId) == "string" then
			local ok, msg = deps.LoadoutExclusivityService.equipPermanentHerb(session.profile :: any, session :: any, payload.fruitId)
			if ok then
				resetHerbRuntimeState(player, session)
				session.dirty = true
				pds.updateVisuals(player)
				pds.syncClient(player)
			end
			pds.notify(player, msg, if ok then Color3.fromRGB(112, 208, 217) else Color3.fromRGB(217, 128, 128))
		elseif act == "ConsumePhysical" and typeof(payload.fruitId) == "string" then
			local ok, msg = deps.LoadoutExclusivityService.consumePhysicalHerb(session.profile :: any, session :: any, payload.fruitId)
			if ok then
				resetHerbRuntimeState(player, session)
				session.dirty = true
				deps.TitleService.unlock(player, session.profile :: any, "t073")
				pds.updateVisuals(player)
				pds.syncClient(player)
			end
			pds.notify(player, msg, Color3.fromRGB(192, 102, 217))
		elseif act == "EraseFruit" then
			local ok, msg = deps.LoadoutExclusivityService.eraseSpiritHerb(session.profile :: any)
			if ok then
				resetHerbRuntimeState(player, session)
				session.dirty = true
				deps.TitleService.unlock(player, session.profile :: any, "t082")
				pds.updateVisuals(player)
				pds.syncClient(player)
			end
			pds.notify(player, msg, Color3.fromRGB(210, 212, 216))
		end
	end)
end

local function handleWeaponAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("WeaponAction", player.UserId, 5, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local wIdClean = RemoteSanitizer.cleanString(payload.weaponId, 48)
	if not wIdClean then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "WeaponAction", function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		if wIdClean == HarborGrappleConfig.id then
			if payload.action == "Buy" then
				if session.profile.ownedGrapple then return end
				if session.profile.verits < HarborGrappleConfig.veritPrice then
					pds.notify(player, "Need 100 V| for Harbor Grapple!", Color3.fromRGB(217, 128, 128))
					return
				end
				session.profile.verits -= HarborGrappleConfig.veritPrice
				session.profile.ownedGrapple = true
				session.profile.equippedWeapon = HarborGrappleConfig.id
				if (session.profile.onboardingFunnelStep or 1) < 3 then
					session.profile.onboardingFunnelStep = 3
					deps.TelemetryService.logFunnelStep(player, "FirstSeaOnboarding", 3, "BoughtHarborGrapple")
				end
				session.dirty = true
				pds.attachSlot3Model(player)
				pds.notify(player, "Purchased & Equipped Harbor Grapple (100 V|) in Slot [3]!", HarborGrappleConfig.spoolAccentColor)
				pds.syncClient(player)
			elseif payload.action == "Equip" and session.profile.ownedGrapple then
				session.profile.equippedWeapon = HarborGrappleConfig.id
				pds.attachSlot3Model(player)
				pds.syncClient(player)
			end
			return
		end
		local wpn = WeaponsCatalog.WEAPONS[wIdClean]
		if not wpn then return end
		if payload.action == "Buy" then
			if session.profile.ownedWeapons[wpn.id] then return end
			local tPrice = wpn.tarotPrice or 0
			if session.profile.verits < wpn.veritPrice then
				pds.notify(player, string.format("Need %d V| to buy %s!", wpn.veritPrice, wpn.name), Color3.fromRGB(217, 128, 128))
				return
			end
			if tPrice > 0 and session.profile.tarots < tPrice then
				pds.notify(player, string.format("Need %d Tarots to buy %s!", tPrice, wpn.name), Color3.fromRGB(217, 128, 128))
				return
			end
			session.profile.verits -= wpn.veritPrice
			if tPrice > 0 then
				session.profile.tarots -= tPrice
				deps.TelemetryService.logEconomy(player, "Sink", "Tarots", tPrice, session.profile.tarots, "Shop", "weapon_" .. wpn.id)
			end
			session.profile.ownedWeapons[wpn.id] = true
			session.profile.equippedWeapon = wpn.id
			session.dirty = true
			pds.attachSlot3Model(player)
			pds.notify(player, "Purchased & Equipped " .. wpn.name .. "!", Color3.fromRGB(217, 198, 98))
			pds.syncClient(player)
		elseif payload.action == "Equip" and session.profile.ownedWeapons[wpn.id] then
			session.profile.equippedWeapon = wpn.id
			pds.attachSlot3Model(player)
			pds.syncClient(player)
		end
	end)
end

local function handleHarborAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("HarborAction", player.UserId, 5, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local pds = deps.PlayerDataService
	local session = pds.getSession(player)
	if not session or session.loadFailed then return end
	if payload.action == "SetHomePoint" and typeof(payload.islandId) == "string" then
		local isl = Islands.getById(payload.islandId)
		if not isl then return end
		local nearAnchor = deps.CombatService.isNearPosition(player, Islands.getDockPosition(isl), NPC_PROXIMITY_RADIUS)
			or deps.CombatService.isNearPosition(player, Islands.getHomeSpawnPosition(isl), NPC_PROXIMITY_RADIUS)
		if not nearAnchor then
			pds.notify(player, "Move closer to the island's Home Point Anchor!", Color3.fromRGB(217, 148, 92))
			return
		end
		session.profile.homeIslandId = isl.id
		session.dirty = true
		pds.notify(player, "HOME POINT ANCHORED: " .. isl.name .. " (Saved to DataStore!)", Color3.fromRGB(98, 208, 217))
		pds.syncClient(player)
	elseif payload.action == "SpawnBoat" and typeof(payload.islandId) == "string" then
		local boatId = if typeof(payload.boatId) == "string" then payload.boatId else "Ship_Dinghy"
		local bs = deps.BoatService
		if bs and type(bs.buyVessel) == "function" and type(bs.spawnOwnedBoat) == "function" then
			local owned = session.profile.ownedBoats and session.profile.ownedBoats[boatId] == true
			if not owned then
				local tier = Islands.getBoatTier(boatId)
				if session.profile.ownedBoats and session.profile.ownedBoats[tier.id] == true then
					bs.spawnOwnedBoat(player, tier.id, payload.islandId)
					return
				end
				if not bs.buyVessel(player, tier.id) then return end
			end
			bs.spawnOwnedBoat(player, boatId, payload.islandId)
			return
		end
		local tier = Islands.getBoatTier(boatId)
		local isl = Islands.getById(payload.islandId)
		if isl then
			deps.WorldBuilder.spawnBoat(tier.id, CFrame.new(Islands.getBoatSpawnPosition(isl)), player)
		else
			deps.WorldBuilder.spawnBoat(payload.islandId, tier.id, player)
		end
		pds.notify(player, "Launched " .. tier.name .. " at the dock!", Color3.fromRGB(98, 204, 217))
		pds.syncClient(player)
	elseif payload.action == "WarpIsland" and typeof(payload.islandId) == "string" then
		if deps.LoadoutExclusivityService.isInCombat(session :: any) then
			pds.notify(player, string.format("Cannot warp while in combat (%ds remaining)!", math.max(1, math.ceil((session.combatTagUntil or 0) - os.clock()))), Color3.fromRGB(217, 128, 128))
			return
		end
		local now = os.clock()
		if now < (warpCooldowns[player] or 0) then
			pds.notify(player, string.format("Warp recharging (%.1fs)!", (warpCooldowns[player] or 0) - now), Color3.fromRGB(217, 168, 92))
			return
		end
		local isl = Islands.getById(payload.islandId)
		if isl and player.Character then
			warpCooldowns[player] = now + 5.0
			deps.SpawnStreamGuard.safeSpawnCharacter(player, player.Character, CFrame.new(Islands.getHomeSpawnPosition(isl)))
			pds.notify(player, "Arrived at #" .. tostring(isl.index) .. " " .. isl.name .. "!", isl.accentColor)
		end
	end
end

local PROMO_CODES: { [string]: (Player, any) -> string } = {
	FIRSTSEA = function(_p, s) s.profile.verits += 5000 return "+5,000 Verits (V|)!" end,
	FIRSTSEA2026 = function(_p, s) s.profile.verits += 10000; s.profile.tarots += 100 return "+10,000 Verits (V|) & +100 Tarots!" end,
	VERITBOOST = function(_p, s) s.profile.verits += 15000 return "+15,000 Verits (V|)!" end,
	TAROTS500 = function(_p, s) s.profile.tarots += 500 return "+500 Tarots!" end,
	LINEAGEREROLL = function(_p, s) s.profile.tarots += 100 return "+100 Tarots (Race/Lineage Reroll)!" end,
	STATRESET = function(_p, s)
		local fresh, pts = deps.StatService.refundAll(s.profile.level, s.profile.stats)
		s.profile.stats, s.profile.statPoints = fresh, pts + StatConfig.POINTS_PER_LEVEL
		return "Free Stat Reset applied!"
	end,
	RELICHUNTER = function(_p, s) s.profile.tarots += 75; s.profile.verits += 5000 return "+75 Tarots & +5,000 Verits (V|)!" end,
	AURA2X = function(_p, s) s.profile.aura += 25000 return "+25,000 Aura!" end,
}

local PROMO_CODE_ALIASES: { [string]: string } = {
	VERITSBOOST = "VERITBOOST",
}

local function handlePromoCodeAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("PromoCodeAction", player.UserId, 4, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 8) then return end
	local rawCode = RemoteSanitizer.cleanString(payload.code, 32)
	if not rawCode then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "PromoCode", function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		local normalized = string.upper(string.gsub(rawCode, "%s+", ""))
		local code = PROMO_CODE_ALIASES[normalized] or normalized
		if session.profile.redeemedCodes[code] or session.profile.redeemedCodes[normalized] then
			pds.notify(player, "Promo Code already redeemed!", Color3.fromRGB(217, 148, 92))
			return
		end
		local handler = PROMO_CODES[code]
		if not handler then
			pds.notify(player, "Invalid Promo Code.", Color3.fromRGB(217, 118, 118))
			return
		end
		session.profile.redeemedCodes[code] = true
		local bv, bt = session.profile.verits, session.profile.tarots
		local rewardText = handler(player, session)
		if session.profile.verits - bv > 0 then deps.TelemetryService.logEconomy(player, "Source", "Verits", session.profile.verits - bv, session.profile.verits, "TimedReward", "promo_" .. code) end
		if session.profile.tarots - bt > 0 then deps.TelemetryService.logEconomy(player, "Source", "Tarots", session.profile.tarots - bt, session.profile.tarots, "TimedReward", "promo_" .. code) end
		session.dirty = true
		deps.TitleService.unlock(player, session.profile :: any, "t072")
		pds.applyDerivedStats(player, true)
		deps.CombatService.applyExtraEquipmentStats(player, session)
		pds.notify(player, "CODE REDEEMED (" .. code .. "): " .. rewardText, Color3.fromRGB(102, 212, 152))
		pds.syncClient(player)
	end)
end

local function handleFeatureAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("FeatureAction", player.UserId, 10, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 16) then return end
	local featAct = RemoteSanitizer.cleanString(payload.action, 32)
	if not featAct then return end
	local pds = deps.PlayerDataService
	local function runFeature()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		if deps.CombatService.handleFeatureCombat(player, session, featAct, payload) then return end
		local p = session.profile :: any
		if featAct == "LearnFlashStep" then
			if not deps.CombatService.isNearIslandArea(player, 3) then
				pds.notify(player, "Visit behind the Boiler Wall on Island #3 Iron Foundry to learn Flash-Step [T]!", Color3.fromRGB(217, 182, 92))
				return
			end
			if p.flashStepUnlocked == true then pds.notify(player, "Flash-Step [T] is already unlocked!", Color3.fromRGB(168, 214, 217)) return end
			if session.profile.verits < 100000 then pds.notify(player, "Need 100,000 V| to learn Flash-Step [T]!", Color3.fromRGB(217, 128, 128)) return end
			session.profile.verits -= 100000
			p.flashStepUnlocked, session.dirty = true, true
			deps.TelemetryService.logEconomy(player, "Sink", "Verits", 100000, session.profile.verits, "Shop", "learn_flash_step")
			pds.notify(player, "FLASH-STEP [T] UNLOCKED! Press [T] to blink toward your aim!", Color3.fromRGB(112, 217, 198))
			pds.syncClient(player)
		elseif featAct == "SaveSettings" then
			if typeof(payload.mobileUiScale) == "number" then p.mobileUiScale = math.clamp(payload.mobileUiScale, 0.75, 1.25) end
			if typeof(payload.fastMode) == "boolean" then p.fastMode = payload.fastMode end
			if typeof(payload.uiTheme) == "string" then p.uiTheme = ProfileSchema.sanitizeUiTheme(payload.uiTheme) end
			if payload.controllerSkillMode ~= nil then p.controllerSkillMode = GamepadComfortConfig.sanitizeSkillMode(payload.controllerSkillMode) end
			if payload.controllerAssistMode ~= nil then p.controllerAssistMode = GamepadComfortConfig.sanitizeAssistMode(payload.controllerAssistMode) end
			if payload.hapticStrength ~= nil then p.hapticStrength = GamepadComfortConfig.sanitizeHapticStrength(payload.hapticStrength) end
			session.dirty = true
			pds.syncClient(player)
		elseif featAct == "RollPassive" then
			if session.profile.tarots < 100 then pds.notify(player, "Need 100 Tarots to roll a Combat Passive!", Color3.fromRGB(217, 132, 132)) return end
			session.profile.tarots -= 100
			local pickId = AccessoriesAndPassives.PASSIVE_ORDER[math.random(1, #AccessoriesAndPassives.PASSIVE_ORDER)]
			p.activePassiveId, session.dirty = pickId, true
			local def = AccessoriesAndPassives.getPassive(pickId)
			deps.CombatService.syncSwimBonusAttr(player, session)
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.notify(player, "ROLLED PASSIVE: " .. (if def then def.name else pickId) .. "!", if def then def.color else Color3.fromRGB(214, 214, 214))
			pds.syncClient(player)
		elseif featAct == "RollLineage" then
			local cost = RaceRegistry.REROLL_TAROT_COST
			if session.profile.tarots < cost then pds.notify(player, string.format("Need %d Tarots to reroll Race!", cost), Color3.fromRGB(217, 132, 132)) return end
			session.profile.tarots -= cost
			local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
			p.lineageId, p.raceId = picked.id, picked.id
			p.lineageTier, p.raceVersion = math.max(1, p.lineageTier or 1), math.max(1, p.raceVersion or 1)
			deps.TelemetryService.logEconomy(player, "Sink", "Tarots", cost, session.profile.tarots, "Shop", "race_roll_" .. picked.id)
			session.dirty = true
			deps.CombatService.syncSwimBonusAttr(player, session)
			pds.applyDerivedStats(player, false)
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.updateVisuals(player)
			pds.notify(player, string.format("RACE AWAKENED: %s (1/8 · V%d)!", picked.name, p.raceVersion), picked.color)
			pds.syncClient(player)
		elseif featAct == "BuyAuraColor" and typeof(payload.colorId) == "string" then
			local def = AccessoriesAndPassives.AURA_COLORS[payload.colorId]
			if not def then return end
			p.ownedAuraColors = p.ownedAuraColors or { obsidian = true }
			if not p.ownedAuraColors[def.id] then
				if session.profile.tarots < def.tarotCost then pds.notify(player, string.format("Need %d Tarots for %s Aura!", def.tarotCost, def.name), Color3.fromRGB(217, 132, 132)) return end
				session.profile.tarots -= def.tarotCost
				p.ownedAuraColors[def.id] = true
			end
			p.activeAuraColorId, session.dirty = def.id, true
			pds.updateVisuals(player)
			pds.notify(player, "AURA COLOR EQUIPPED: " .. def.name, def.color)
			pds.syncClient(player)
		elseif featAct == "ClaimDaily" then
			local today = math.floor(os.time() / 86400)
			if p.lastDailyClaimDay == today then pds.notify(player, "Daily Reward already claimed today! Come back tomorrow.", Color3.fromRGB(217, 186, 92)) return end
			p.dailyStreak = ((p.dailyStreak or 0) % 7) + 1
			p.lastDailyClaimDay = today
			local rew = AccessoriesAndPassives.DAILY_REWARDS[p.dailyStreak]
			session.profile.verits += rew.verits
			session.profile.tarots += rew.tarots
			session.dirty = true
			pds.notify(player, "DAILY REWARD CLAIMED: " .. rew.label, Color3.fromRGB(102, 217, 162))
			pds.syncClient(player)
		elseif featAct == "BuyObservation" then
			if session.profile.foresightUnlocked then pds.notify(player, "Foresight (K) is already unlocked!", Color3.fromRGB(128, 204, 217)) return end
			if session.profile.verits < 750000 then pds.notify(player, "Need 750,000 V| to learn Foresight (K)!", Color3.fromRGB(217, 128, 128)) return end
			session.profile.verits -= 750000
			session.profile.foresightUnlocked = true
			session.foresightDodges = CombatConfig.INSTINCT_MAX_DODGES
			session.dirty = true
			deps.TitleService.unlock(player, session.profile :: any, "t026")
			pds.notify(player, "FORESIGHT (K) UNLOCKED! Title #026 earned.", Color3.fromRGB(128, 206, 217))
			pds.syncClient(player)
		elseif featAct == "BuyBlackMarket" and typeof(payload.itemId) == "string" then
			local okM, errM = isFloatingMarketActiveAndNear(player, 210)
			if not okM then pds.notify(player, errM or "Floating Market vaulted.", Color3.fromRGB(217, 174, 88)) return end
			local catalog: { [string]: { name: string, verits: number, tarots: number, aura: number?, addTarots: number?, xp: number?, mastery: number?, refundStats: boolean?, relicId: string? } } = {
				aura_cask = { name = "Condensed Aura Cask", verits = 120000, tarots = 0, aura = 18000 },
				tarot_bundle = { name = "Ciphered Tarot Pack", verits = 250000, tarots = 0, addTarots = 120 },
				xp_catalyst = { name = "Astrolabe Chronicle", verits = 85000, tarots = 0, xp = 25000 },
				mastery_scroll = { name = "Savant's Practice Scroll", verits = 0, tarots = 200, mastery = 30 },
				stat_tome = { name = "Scholar's Refund Tome", verits = 0, tarots = 350, refundStats = true },
				relic_blasphemy_monocle = { name = "Blasphemy Monocle Shard (0-08)", verits = 0, tarots = 350, relicId = "relic_blasphemy_monocle" },
				relic_prophecy_quill = { name = "Prophecy Quill Replica (0-05)", verits = 0, tarots = 350, relicId = "relic_prophecy_quill" },
			}
			local item = catalog[payload.itemId]
			if not item then pds.notify(player, "Unknown Floating Market item.", Color3.fromRGB(217, 128, 128)) return end
			if item.relicId then purchaseMarketBoundRelic(player, session, item.relicId, "artifact_") return end
			if item.verits > 0 and session.profile.verits < item.verits then pds.notify(player, string.format("Need %d V| for %s!", item.verits, item.name), Color3.fromRGB(217, 128, 128)) return end
			if item.tarots > 0 and session.profile.tarots < item.tarots then pds.notify(player, string.format("Need %d Tarots for %s!", item.tarots, item.name), Color3.fromRGB(217, 128, 128)) return end
			session.profile.verits -= item.verits
			session.profile.tarots -= item.tarots
			if item.aura then session.profile.aura += item.aura end
			if item.addTarots then session.profile.tarots += item.addTarots end
			if item.xp then
				session.profile.xp += item.xp
				while session.profile.level < StatConfig.MAX_LEVEL and session.profile.xp >= StatConfig.getXpForNextLevel(session.profile.level) do
					session.profile.xp -= StatConfig.getXpForNextLevel(session.profile.level)
					session.profile.level += 1
					session.profile.statPoints += StatConfig.POINTS_PER_LEVEL
				end
			end
			if item.mastery then
				local mKey = if session.activeHotbarSlot == 2 and session.profile.activeHerbId then ("herb:" .. session.profile.activeHerbId)
					elseif session.activeHotbarSlot == 3 then ("weapon:" .. session.profile.equippedWeapon)
					elseif session.activeHotbarSlot == 4 and session.profile.activePathwayId then ("pathway:" .. session.profile.activePathwayId)
					else ("melee:" .. CombatStyleRegistry.get(session.profile.activeCombatStyleId).id)
				local seaId = session.profile.currentSeaId or 1
				local newMas = MasteryConfig.clampMasteryForSea((session.profile.masteryArchive[mKey] or 1) + item.mastery, seaId)
				session.profile.masteryArchive[mKey] = newMas
				-- Mandatory Rank Tonic Gate: NEVER auto-promote pathwayRank on mastery alone!
				-- Players must brew/drink their next Rank Potion at Alchemist Reid.
			end
			if item.refundStats then
				local fresh, pts = deps.StatService.refundAll(session.profile.level, session.profile.stats)
				session.profile.stats, session.profile.statPoints = fresh, pts + StatConfig.POINTS_PER_LEVEL
				pds.applyDerivedStats(player, false)
				deps.CombatService.applyExtraEquipmentStats(player, session)
			end
			session.dirty = true
			pds.notify(player, "FLOATING MARKET PURCHASE: " .. item.name .. "!", Color3.fromRGB(217, 198, 92))
			pds.syncClient(player)
		elseif featAct == "ClaimPhenomenonVault" then
			local snap = deps.PhenomenaClockService.getSnapshot()
			local rewards: { [string]: { tarots: number, verits: number, aura: number, label: string } } = {
				boiling_salt_flats = { tarots = 150, verits = 65000, aura = 15000, label = "Salt-Flat Tarot Vault" },
				aurora_ice_ribbon = { tarots = 225, verits = 110000, aura = 25000, label = "Aurora Sky-Cache" },
				grand_clock_chronos = { tarots = 350, verits = 200000, aura = 45000, label = "Chronos Apex Clocktower Vault" },
			}
			local rew = if snap.activePhenomenonId then rewards[snap.activePhenomenonId] else nil
			if not rew or not snap.activePhenomenonCenter then pds.notify(player, "No vaulted Phenomenon Reward (#23/#25/#26) is currently open!", Color3.fromRGB(217, 186, 92)) return end
			if not deps.CombatService.isNearPosition(player, snap.activePhenomenonCenter, 240) then pds.notify(player, "Travel to " .. (snap.activePhenomenonName or "the active Phenomenon") .. " to claim its Vault!", Color3.fromRGB(217, 168, 92)) return end
			local dayKey = math.floor(Workspace:GetServerTimeNow() / 2400)
			if p.lastPhenomenonVaultDay == dayKey then pds.notify(player, "You have already claimed today's Phenomenon Vault!", Color3.fromRGB(217, 186, 92)) return end
			p.lastPhenomenonVaultDay = dayKey
			session.profile.tarots += rew.tarots
			session.profile.verits += rew.verits
			session.profile.aura += rew.aura
			session.dirty = true
			pds.notify(player, string.format("%s CLAIMED! +%d Tarots, +%d V|, +%d Aura!", string.upper(rew.label), rew.tarots, rew.verits, rew.aura), Color3.fromRGB(217, 198, 86))
			pds.syncClient(player)
		elseif featAct == "BuyEndgameSink" and typeof(payload.sinkId) == "string" then
			EconomyAndShopService.purchaseEndgameSink(player, payload.sinkId)
		end
	end
	if featAct == "RollPassive" or featAct == "RollLineage" or featAct == "BuyAuraColor" or featAct == "ClaimDaily" or featAct == "BuyObservation" or featAct == "BuyBlackMarket" or featAct == "ClaimPhenomenonVault" or featAct == "LearnFlashStep" or featAct == "BuyEndgameSink" then
		RemoteSanitizer.withPlayerTxLock(player.UserId, "Feature_" .. featAct, runFeature)
	else
		runFeature()
	end
end

export type EndgameSinkDef = {
	id: string,
	name: string,
	minSea: number,
	veritCost: number,
	specialItems: { [string]: number }?,
	reagents: { [string]: number }?,
	label: string,
}

EconomyAndShopService.ENDGAME_VERIT_SINKS = {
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

function EconomyAndShopService.purchaseEndgameSink(player: Player, sinkId: string): (boolean, string)
	local cleanId = RemoteSanitizer.cleanString(sinkId, 48)
	local sink = if cleanId then EconomyAndShopService.ENDGAME_VERIT_SINKS[cleanId] else nil
	if not sink then
		return false, "Unknown Sea 2/3 Verits exchange item."
	end
	local pds = deps.PlayerDataService
	local session = pds.getSession(player)
	if not session or session.loadFailed or not session.profile then
		return false, "Session unavailable."
	end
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
		for rId, qty in pairs(sink.reagents) do
			if type(pds.addReagent) == "function" then
				pds.addReagent(player, rId, qty)
			else
				p.alchemyReagents = p.alchemyReagents or {}
				p.alchemyReagents[rId] = (tonumber(p.alchemyReagents[rId]) or 0) + qty
			end
		end
	end
	if deps.TelemetryService and type(deps.TelemetryService.logEconomy) == "function" then
		deps.TelemetryService.logEconomy(player, "Sink", "Verits", sink.veritCost, p.verits, "Shop", "endgame_sink_" .. sink.id)
	end
	session.dirty = true
	local okMsg = string.format("EXCHANGED %d V|: %s (%s)", sink.veritCost, sink.name, sink.label)
	pds.notify(player, okMsg, Color3.fromRGB(214, 186, 86))
	pds.syncClient(player)
	return true, okMsg
end

local function handleCombatStyleAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("CombatStyleAction", player.UserId, 5, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local csAct = RemoteSanitizer.cleanString(payload.action, 24)
	local csId = RemoteSanitizer.cleanString(payload.styleId, 48)
	if not csAct or not csId then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "CombatStyle_" .. csAct, function()
		local session = pds.getSession(player)
		local styleDef = CombatStyleRegistry.BY_ID[csId]
		if not session or session.loadFailed or not styleDef then return end
		if styleDef.lockedInSea1 then pds.notify(player, styleDef.name .. " unlocks in the Sea 2/3 Horizon!", Color3.fromRGB(217, 178, 96)) return end
		if csAct == "Buy" then
			if session.profile.ownedCombatStyles[styleDef.id] then return end
			if not deps.CombatService.isNearIslandArea(player, styleDef.trainerIsland) then pds.notify(player, string.format("Visit the style trainer on Island #%d to learn %s!", styleDef.trainerIsland, styleDef.name), Color3.fromRGB(217, 182, 92)) return end
			if styleDef.prereqStyleId and styleDef.prereqMastery > 0 then
				local prereqMas = session.profile.masteryArchive["melee:" .. styleDef.prereqStyleId] or 0
				if prereqMas < styleDef.prereqMastery then
					pds.notify(player, string.format("Need %s Mastery Lv %d first (currently Lv %d)!", CombatStyleRegistry.get(styleDef.prereqStyleId).name, styleDef.prereqMastery, prereqMas), Color3.fromRGB(217, 152, 96))
					return
				end
			end
			if session.profile.verits < styleDef.veritPrice then pds.notify(player, string.format("Need %d V| to learn %s!", styleDef.veritPrice, styleDef.name), Color3.fromRGB(217, 128, 128)) return end
			if styleDef.veritPrice > 0 then
				session.profile.verits -= styleDef.veritPrice
				deps.TelemetryService.logEconomy(player, "Sink", "Verits", styleDef.veritPrice, session.profile.verits, "Shop", "style_" .. styleDef.id)
			end
			session.profile.ownedCombatStyles[styleDef.id] = true
			session.profile.masteryArchive["melee:" .. styleDef.id] = math.max(1, session.profile.masteryArchive["melee:" .. styleDef.id] or 1)
			session.profile.activeCombatStyleId, session.dirty = styleDef.id, true
			pds.notify(player, "Learned & Equipped " .. styleDef.name .. "!", styleDef.accentColor)
			pds.syncClient(player)
		elseif csAct == "Equip" then
			if not session.profile.ownedCombatStyles[styleDef.id] then pds.notify(player, "You have not learned " .. styleDef.name .. " yet.", Color3.fromRGB(217, 152, 96)) return end
			if deps.LoadoutExclusivityService.isInCombat(session :: any) then pds.notify(player, "Leave combat before switching Fighting Style!", Color3.fromRGB(217, 128, 128)) return end
			if not (deps.CombatService.isNearIslandArea(player, 0) or deps.CombatService.isNearIslandArea(player, styleDef.trainerIsland)) then pds.notify(player, string.format("Visit #0 Sanctuary or Island #%d trainer to swap Fighting Style!", styleDef.trainerIsland), Color3.fromRGB(217, 182, 92)) return end
			session.profile.activeCombatStyleId, session.dirty = styleDef.id, true
			pds.notify(player, "Equipped Fighting Style: " .. styleDef.name .. "!", styleDef.accentColor)
			pds.syncClient(player)
		end
	end)
end

function EconomyAndShopService.craftAndApplyFoundryScroll(
	player: Player,
	weaponId: string,
	scrollTierId: string,
	rngFn: (() -> number)?
): (boolean, string, FoundryScrollConfig.WeaponInscription?)
	local cleanWid = RemoteSanitizer.cleanString(weaponId, 64)
	local cleanTier = RemoteSanitizer.cleanString(scrollTierId, 32)
	if not cleanWid or not cleanTier then
		return false, "Invalid weapon or scroll tier", nil
	end
	local tier = FoundryScrollConfig.getTier(cleanTier)
	if not tier then
		return false, "Unknown Foundry Scroll tier", nil
	end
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
			resultMsg = string.format(
				"Need %d V|, %d Tarots & %dx Humanoid Contraband (%s)!",
				tier.veritCost,
				tier.tarotCost,
				tier.contrabandCost,
				tier.contrabandItemId
			)
			return
		end

		if tier.veritCost > 0 then
			p.verits = haveVerits - tier.veritCost
			if deps.TelemetryService and type(deps.TelemetryService.logEconomy) == "function" then
				deps.TelemetryService.logEconomy(player, "Sink", "Verits", tier.veritCost, p.verits, "Shop", "foundry_scroll_" .. tier.id)
			end
		end
		if tier.tarotCost > 0 then
			p.tarots = haveTarots - tier.tarotCost
			if deps.TelemetryService and type(deps.TelemetryService.logEconomy) == "function" then
				deps.TelemetryService.logEconomy(player, "Sink", "Tarots", tier.tarotCost, p.tarots, "Shop", "foundry_scroll_" .. tier.id)
			end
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

		if deps.CombatService and type(deps.CombatService.applyExtraEquipmentStats) == "function" then
			deps.CombatService.applyExtraEquipmentStats(player, session)
		end

		local dispName = if cleanWid == HarborGrappleConfig.id
			then "Harbor Grapple"
			elseif WeaponsCatalog.WEAPONS[cleanWid] then WeaponsCatalog.WEAPONS[cleanWid].name
			else cleanWid
		local ksSuffix = if ins.keystone then (" · Keystone: " .. ins.keystone) else ""
		resultOk = true
		resultIns = ins
		resultMsg = string.format("INSCRIBED %s with %s (%d affixes%s)!", dispName, tier.name, tier.affixCount, ksSuffix)
		pds.syncClient(player)
	end)

	if pds and type(pds.notify) == "function" then
		pds.notify(player, resultMsg, if resultOk then Color3.fromRGB(214, 186, 86) else Color3.fromRGB(217, 130, 120))
	end
	return resultOk, resultMsg, resultIns
end

local function handleBlacksmithAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("BlacksmithAction", player.UserId, 4, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local bsAct = RemoteSanitizer.cleanString(payload.action, 28)
	if bsAct == "CraftFoundryScroll" or bsAct == "ApplyFoundryScroll" then
		if typeof(payload.weaponId) ~= "string" or typeof(payload.scrollTierId) ~= "string" then return end
		if deps.CombatService and type(deps.CombatService.isNearIslandArea) == "function" and not deps.CombatService.isNearIslandArea(player, 3) then
			deps.PlayerDataService.notify(player, "Visit the Foundry Master Blacksmith on Island #3 Iron Foundry!", Color3.fromRGB(217, 182, 92))
			return
		end
		EconomyAndShopService.craftAndApplyFoundryScroll(player, payload.weaponId, payload.scrollTierId)
		return
	end
	if bsAct ~= "TemperWeapon" or typeof(payload.weaponId) ~= "string" then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "Blacksmith_" .. bsAct, function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		local wid = payload.weaponId
		local isOwned = (session.profile.ownedWeapons[wid] == true) or (wid == HarborGrappleConfig.id and session.profile.ownedGrapple == true)
		if not isOwned then pds.notify(player, "You do not own this weapon.", Color3.fromRGB(217, 130, 120)) return end
		if not deps.CombatService.isNearIslandArea(player, 3) then pds.notify(player, "Visit the Foundry Master Blacksmith on Island #3 Iron Foundry!", Color3.fromRGB(217, 182, 92)) return end
		local seaId = session.profile.currentSeaId or 1
		local cap = MasteryConfig.getWeaponTemperCap(seaId)
		local nextStar = (session.profile.weaponTemperLevel[wid] or 0) + 1
		if nextStar > cap then pds.notify(player, string.format("Already tempered to max +%d for Sea %d!", cap, seaId), Color3.fromRGB(217, 196, 92)) return end
		local recipe = MasteryConfig.getTemperRecipe(nextStar)
		if not recipe then return end
		local curMas = (session.profile.masteryArchive and session.profile.masteryArchive["weapon:" .. wid]) or 1
		if curMas < recipe.masteryReq then pds.notify(player, string.format("Need Weapon Mastery %d for +%d temper! (Current: %d)", recipe.masteryReq, nextStar, curMas), Color3.fromRGB(217, 168, 92)) return end
		if session.profile.verits < recipe.verits or session.profile.tarots < recipe.tarots then pds.notify(player, string.format("Need %d V| & %d Tarots for +%d temper!", recipe.verits, recipe.tarots, nextStar), Color3.fromRGB(217, 128, 128)) return end
		if recipe.verits > 0 then session.profile.verits -= recipe.verits; deps.TelemetryService.logEconomy(player, "Sink", "Verits", recipe.verits, session.profile.verits, "Shop", "temper_" .. wid .. "_" .. tostring(nextStar)) end
		if recipe.tarots > 0 then session.profile.tarots -= recipe.tarots; deps.TelemetryService.logEconomy(player, "Sink", "Tarots", recipe.tarots, session.profile.tarots, "Shop", "temper_" .. wid .. "_" .. tostring(nextStar)) end
		session.profile.weaponTemperLevel[wid], session.dirty = nextStar, true
		local dispName = if wid == HarborGrappleConfig.id then "Harbor Grapple" elseif WeaponsCatalog.WEAPONS[wid] then WeaponsCatalog.WEAPONS[wid].name else wid
		pds.notify(player, string.format("STAR-TEMPERED %s -> +%d! (+%d%% DMG, 100%% success)", dispName, nextStar, recipe.bonusPct), Color3.fromRGB(217, 186, 86))
		pds.syncClient(player)
	end)
end

local function handleRaceArtifactAction(player: Player, payload: any)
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
			if session.profile.tarots < cost then pds.notify(player, string.format("Need %d Tarots to reroll Race!", cost), Color3.fromRGB(217, 132, 132)) return end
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
			if not def or not p.ownedRelics[def.id] then pds.notify(player, "You do not own that Bound Relic yet.", Color3.fromRGB(217, 132, 132)) return end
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

local function handleItemAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("ItemAction", player.UserId, 6, 1.5) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
	local itAct = RemoteSanitizer.cleanString(payload.action, 32)
	if not itAct then return end
	local pds = deps.PlayerDataService
	RemoteSanitizer.withPlayerTxLock(player.UserId, "Item_" .. itAct, function()
		local session = pds.getSession(player)
		if not session or session.loadFailed then return end
		local p, now = session.profile :: any, os.clock()
		if itAct == "EquipAccessory" and typeof(payload.accessoryId) == "string" then
			local bAcc = BossAccessoryRegistry.get(payload.accessoryId)
			local lAcc = if not bAcc then AccessoriesAndPassives.getAccessory(payload.accessoryId) else nil
			p.ownedAccessories = p.ownedAccessories or {}
			if (not bAcc and not lAcc) or not p.ownedAccessories[payload.accessoryId] then pds.notify(player, "You do not own that Boss Accessory yet.", Color3.fromRGB(217, 132, 132)) return end
			p.equippedAccessoryId, session.dirty = payload.accessoryId, true
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.updateVisuals(player)
			pds.notify(player, "EQUIPPED ACCESSORY: " .. (if bAcc then bAcc.name elseif lAcc then lAcc.name else payload.accessoryId), if bAcc then bAcc.accentColor else Color3.fromRGB(212, 186, 98))
			pds.syncClient(player)
		elseif itAct == "UnequipAccessory" then
			p.equippedAccessoryId, session.dirty = nil, true
			deps.CombatService.applyExtraEquipmentStats(player, session)
			pds.updateVisuals(player)
			pds.notify(player, "Boss Accessory unequipped.", Color3.fromRGB(196, 204, 217))
			pds.syncClient(player)
		elseif itAct == "SipPhial" and typeof(payload.reagentId) == "string" then
			if deps.LoadoutExclusivityService.isInCombat(session :: any) then pds.notify(player, "Cannot sip a Spirit Phial while in combat!", Color3.fromRGB(217, 132, 132)) return end
			local cdUntil = phialSipCooldowns[player] or 0
			if now < cdUntil then pds.notify(player, string.format("Phial sip on cooldown (%.1fs left).", cdUntil - now), Color3.fromRGB(217, 186, 92)) return end
			local pct = ({ SpiritEtherPhial_S1 = 0.50, HighHarborPhial_S2 = 0.75, StarlightPhial_S3 = 1.00 })[payload.reagentId]
			if not pct then return end
			p.alchemyReagents = p.alchemyReagents or {}
			local have = p.alchemyReagents[payload.reagentId] or 0
			if have < 1 then pds.notify(player, "No " .. PotionRegistry.getReagentDisplayName(payload.reagentId) .. " available!", Color3.fromRGB(217, 132, 132)) return end
			p.alchemyReagents[payload.reagentId] = if have - 1 > 0 then have - 1 else nil
			phialSipCooldowns[player] = now + PotionRegistry.PHIAL_SIP_COOLDOWN_SEC
			session.energy = math.min(session.maxEnergy, session.energy + session.maxEnergy * pct)
			session.dirty = true
			pds.notify(player, string.format("Phial Sipped! +%d%% Blue Energy (30s CD).", math.floor(pct * 100)), Color3.fromRGB(112, 204, 217))
			pds.syncClient(player)
		elseif itAct == "ConsumeSaltBuff" and typeof(payload.reagentId) == "string" then
			local spec = ({
				TarotSalt_S1 = { qty = 2, bonus = 0.15, sec = 900 },
				QuicksilverTarotSalt_S2 = { qty = 2, bonus = 0.20, sec = 1200 },
				AstralAmbrosia_S3 = { qty = 1, bonus = 0.25, sec = 1500 },
			})[payload.reagentId]
			if not spec then return end
			p.alchemyReagents = p.alchemyReagents or {}
			local have = p.alchemyReagents[payload.reagentId] or 0
			if have < spec.qty then pds.notify(player, string.format("Need %dx %s for Tuning Buff!", spec.qty, PotionRegistry.getReagentDisplayName(payload.reagentId)), Color3.fromRGB(217, 132, 132)) return end
			p.alchemyReagents[payload.reagentId] = if have - spec.qty > 0 then have - spec.qty else nil
			p.tuningBuffBonusPct, p.tuningBuffExpiresAt, session.dirty = spec.bonus, os.time() + spec.sec, true
			pds.notify(player, string.format("Tuning Buff Active: +%d%% for %dm!", math.floor(spec.bonus * 100), math.floor(spec.sec / 60)), Color3.fromRGB(214, 186, 92))
			pds.syncClient(player)
		elseif itAct == "UseSpecialItem" and typeof(payload.itemId) == "string" then
			local sp = ItemEffectCatalog.getSpecial(payload.itemId)
			p.specialItems = p.specialItems or {}
			local have = p.specialItems[payload.itemId] or 0
			if not sp or have < 1 then pds.notify(player, "You do not have that Special Utility Item.", Color3.fromRGB(217, 132, 132)) return end
			p.specialItems[payload.itemId] = if have - 1 > 0 then have - 1 else nil
			if sp.id == "naval_tarot_chest" then
				local tGain, seaId = math.random(25, 65), p.currentSeaId or 1
				local phId = if seaId == 3 then "StarlightPhial_S3" elseif seaId == 2 then "HighHarborPhial_S2" else "SpiritEtherPhial_S1"
				p.tarots = (p.tarots or 0) + tGain
				local phGain = math.random(1, 2)
				pds.addReagent(player, phId, phGain)
				deps.TelemetryService.logEconomy(player, "Source", "Tarots", tGain, p.tarots, "Gameplay", "naval_tarot_chest")
				pds.notify(player, string.format("Naval Tarot Chest Opened: +%d Tarots & +%dx Phial!", tGain, phGain), sp.accentColor)
			elseif sp.id == "sealed_accessory_coffer" then
				p.ownedAccessories = p.ownedAccessories or {}
				local pool = {}
				for _, a in ipairs(BossAccessoryRegistry.BY_SEA[p.currentSeaId or 1] or BossAccessoryRegistry.BY_SEA[1]) do
					if not p.ownedAccessories[a.id] then table.insert(pool, a) end
				end
				if #pool > 0 then
					local picked = pool[math.random(1, #pool)]
					p.ownedAccessories[picked.id] = true
					pds.notify(player, "Accessory Coffer Opened: " .. picked.name .. "!", picked.accentColor)
				else
					p.tarots = (p.tarots or 0) + 175
					deps.TelemetryService.logEconomy(player, "Source", "Tarots", 175, p.tarots, "Gameplay", "coffer_complete_salvage")
					pds.notify(player, "Accessory Coffer Salvage (Set Complete): +175 Tarots!", sp.accentColor)
				end
			elseif sp.id == "arcane_stat_token" then
				local fresh, pts = deps.StatService.refundAll(p.level, p.stats)
				p.stats, p.statPoints = fresh, pts + StatConfig.POINTS_PER_LEVEL
				pds.applyDerivedStats(player, false)
				deps.CombatService.applyExtraEquipmentStats(player, session)
				pds.notify(player, "Arcane Stat Token Used: All Stat Points Refunded (0 Tarots)!", sp.accentColor)
			elseif sp.id == "lineage_reroll_sigil" then
				local picked = RaceRegistry.rollEqualOdds(p.raceId or p.lineageId)
				p.raceId, p.lineageId = picked.id, picked.id
				deps.CombatService.syncSwimBonusAttr(player, session)
				pds.applyDerivedStats(player, false)
				deps.CombatService.applyExtraEquipmentStats(player, session)
				pds.updateVisuals(player)
				pds.notify(player, "Lineage Sigil Used: Race Awakened -> " .. picked.name .. "!", picked.color)
			elseif sp.id == "chronos_mastery_hourglass" then
				p.masteryHourglassSecRemaining = math.min(86400, (p.masteryHourglassSecRemaining or 0) + 1800)
				pds.notify(player, "Chronos Mastery Hourglass Active: +30m of 2.0x Mastery EXP!", sp.accentColor)
			elseif sp.id == "sunken_purification_candle" then
				if p.activePathwayId then
					p.archivedPathways = p.archivedPathways or {}
					p.archivedPathways[p.activePathwayId] = {
						rank = p.pathwayRank or 9,
						masteryLevel = (p.masteryArchive and p.masteryArchive["pathway:" .. p.activePathwayId]) or 1,
						masteryExp = 0, masteryTuningProgress = p.rank7MasteryPct or 0, moveProficiency = {},
					}
				end
				p.activePathwayId, p.pathwayRank, p.rank7MasteryPct = nil, nil, 0
				pds.updateVisuals(player)
				pds.notify(player, "Purification Candle Used: Pathway Archived & Reset to Mortal.", sp.accentColor)
			elseif sp.id == "leviathan_brine_heart" then
				p.rank7MasteryPct = math.min(100, (p.rank7MasteryPct or 0) + 10)
				session.energy = session.maxEnergy
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum then hum.Health = hum.MaxHealth end
				pds.notify(player, string.format("Sea Heart: +10%% Tuning (%d%%) & Full Restore!", math.floor(p.rank7MasteryPct)), sp.accentColor)
			end
			session.dirty = true
			pds.syncClient(player)
		elseif itAct == "BuyMarketRelic" and typeof(payload.relicId) == "string" then
			purchaseMarketBoundRelic(player, session, payload.relicId, "market_relic_")
		end
	end)
end

function EconomyAndShopService.cleanupPlayer(player: Player)
	warpCooldowns[player] = nil
	phialSipCooldowns[player] = nil
end

function EconomyAndShopService.init(serviceDeps: EconomyDeps)
	deps = serviceDeps
	if initialized then return end
	initialized = true
	setupProcessReceipt()
	Remotes.getEvent("FruitAction").OnServerEvent:Connect(handleFruitAction)
	Remotes.getEvent("WeaponAction").OnServerEvent:Connect(handleWeaponAction)
	Remotes.getEvent("HarborAction").OnServerEvent:Connect(handleHarborAction)
	Remotes.getEvent("TitleAction").OnServerEvent:Connect(function(player: Player, payload: any)
		if not RemoteSanitizer.checkRateLimit("TitleAction", player.UserId, 6, 2.0) then return end
		if not RemoteSanitizer.assertSafeTable(payload, 2, 12) then return end
		local session = deps.PlayerDataService.getSession(player)
		if not session or session.loadFailed then return end
		local ok, msg = deps.TitleService.handleAction(player, session.profile :: any, payload)
		if ok then
			session.dirty = true
			deps.PlayerDataService.syncClient(player)
		end
		deps.PlayerDataService.notify(player, msg, if ok then Color3.fromRGB(217, 198, 98) else Color3.fromRGB(217, 128, 128))
	end)
	Remotes.getEvent("PromoCodeAction").OnServerEvent:Connect(handlePromoCodeAction)
	Remotes.getEvent("FeatureAction").OnServerEvent:Connect(handleFeatureAction)
	Remotes.getEvent("CombatStyleAction").OnServerEvent:Connect(handleCombatStyleAction)
	Remotes.getEvent("BlacksmithAction").OnServerEvent:Connect(handleBlacksmithAction)
	Remotes.getEvent("RaceArtifactAction").OnServerEvent:Connect(handleRaceArtifactAction)
	Remotes.getEvent("ItemAction").OnServerEvent:Connect(handleItemAction)
end

return EconomyAndShopService
