--!strict
-- Checkpoint 5 Unified Server Service:
--   * Secret Orders (Crews): 5,000 V| fee, up to 30 members, ship OrderHeraldryPanel tinting, auto-ally
--   * 15-Minute PvP Mercy Shield (900s on PvP death, auto-clears if attacking a player) & 10% Aura Bounty Contracts
--   * Indestructible #0 Sanctuary DPS Training Dummy (Last Hit / 5s Rolling DPS / Combo Total / 3 Defense Modes)
--   * Full 8-Tab Discovery Codex with 25% / 50% / 75% / 100% Tarot Milestones

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local PbrPalette = require(Shared:WaitForChild("PbrPalette"))
local SecretOrderConfig = require(Shared:WaitForChild("SecretOrderConfig"))
local DiscoveryCodexConfig = require(Shared:WaitForChild("DiscoveryCodexConfig"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RemoteSanitizer = require(Shared:WaitForChild("RemoteSanitizer"))

type OrderRecord = {
	id: string,
	name: string,
	leaderUserId: number,
	colorId: string,
	members: { [number]: boolean },
}

type DummyHitSample = {
	t: number,
	dmg: number,
}

type DummyPlayerStats = {
	lastHit: number,
	comboTotal: number,
	lastHitAt: number,
	hits: { DummyHitSample },
}

local SocialCodexService = {}

local ordersById: { [string]: OrderRecord } = {}
local pendingOrderInvites: { [number]: { orderId: string, fromName: string, expiresAt: number } } = {}
local activeBountyTarget: { [number]: number } = {} -- hunterUserId -> targetUserId
local bountyCooldownUntil: { [number]: number } = {}

-- #0 Sanctuary DPS Training Dummy state (combo/DPS scoped strictly per player to prevent Title #139 leeching)
local dummyModel: Model? = nil
local dummyMode: SecretOrderConfig.DummyModeId = "Unarmored"
local dummyPosture = 0
local dummyPostureLastHitAt = 0
local dummyComboByUser: { [number]: DummyPlayerStats } = {}
local lastDummyAttackerUid: number? = nil
local initialized = false

local function lazyService(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then return nil end
	local ok, svc = pcall(require, mod)
	return if ok then svc else nil
end

local function getSession(player: Player): any?
	local pds: any = lazyService("PlayerDataService")
	local fn: any = if pds then pds.getSession else nil
	if type(fn) == "function" then return (fn :: (...any) -> any)(player) end
	return nil
end

local function notify(player: Player, text: string, color: Color3?)
	local pds: any = lazyService("PlayerDataService")
	local fn: any = if pds then pds.notify else nil
	if type(fn) == "function" then (fn :: (...any) -> ())(player, text, color) end
end

local function syncPlayerData(player: Player)
	local pds: any = lazyService("PlayerDataService")
	local fn: any = if pds then pds.syncClient else nil
	if type(fn) == "function" then (fn :: (...any) -> ())(player) end
end

local function broadcastOrderFeat(orderName: string, featText: string)
	local xSvc = lazyService("CrossServerBroadcastService")
	if xSvc and type(xSvc.publishSecretOrderFeat) == "function" then pcall(xSvc.publishSecretOrderFeat, orderName, featText) end
end

local function countMembers(ord: OrderRecord): number
	local n = 0
	for _, present in pairs(ord.members) do
		if present then
			n += 1
		end
	end
	return n
end

local function ensureOrderForProfile(player: Player, profile: any): OrderRecord?
	local oid = profile.secretOrderId
	if typeof(oid) ~= "string" or oid == "" then return nil end
	local ord = ordersById[oid]
	if not ord then
		ord = {
			id = oid,
			name = profile.secretOrderName or "Secret Order",
			leaderUserId = player.UserId,
			colorId = profile.secretOrderColorId or "tarot_gold",
			members = {},
		}
		ordersById[oid] = ord
	end
	ord.members[player.UserId] = true
	return ord
end

function SocialCodexService.areOrderMembers(pA: Player, pB: Player): boolean
	if pA == pB then return true end
	local sA = getSession(pA)
	local sB = getSession(pB)
	if not sA or not sB or not sA.profile or not sB.profile then return false end
	local idA = sA.profile.secretOrderId
	local idB = sB.profile.secretOrderId
	return typeof(idA) == "string" and idA ~= "" and idA == idB
end

function SocialCodexService.applyHeraldryTintToShip(owner: Player?, shipModel: Model)
	if not owner then return end
	local s = getSession(owner)
	if not s or not s.profile then return end
	local hDef = SecretOrderConfig.getHeraldry(s.profile.secretOrderColorId)
	for _, desc in ipairs(shipModel:GetDescendants()) do
		if desc:IsA("BasePart") and desc:GetAttribute("OrderTintMask") == true then desc.Color = PbrPalette.clampAlbedo(hDef.color, false) end
	end
end

local function tintAllShipsForOrder(orderId: string, colorId: string)
	local boatSvc: any = lazyService("BoatService")
	local getBoatsFn: any = if boatSvc then boatSvc.getActiveBoats else nil
	if type(getBoatsFn) ~= "function" then return end
	local hDef = SecretOrderConfig.getHeraldry(colorId)
	for _, rawBoat in ipairs((getBoatsFn :: () -> { any })()) do
		local boat: any = rawBoat
		local ownerUid = (boat:GetAttribute("OwnerUserId") :: number?) or 0
		local owner = if ownerUid ~= 0 then Players:GetPlayerByUserId(ownerUid) else nil
		local s = if owner then getSession(owner) else nil
		if s and s.profile and s.profile.secretOrderId == orderId then
			for _, desc in ipairs(boat:GetDescendants()) do
				if desc:IsA("BasePart") and desc:GetAttribute("OrderTintMask") == true then desc.Color = PbrPalette.clampAlbedo(hDef.color, false) end
			end
		end
	end
end

-- =========================================================================
-- 15-Minute PvP Mercy Shield & 10% Aura Bounty Contracts
-- =========================================================================
function SocialCodexService.hasMercyShield(player: Player): boolean
	local s = getSession(player)
	if not s or not s.profile then return false end
	return os.time() < (s.profile.pvpMercyUntil or 0)
end

function SocialCodexService.grantMercyShield(player: Player)
	local s = getSession(player)
	if not s or not s.profile then return end
	local untilTs = os.time() + SecretOrderConfig.PVP_MERCY_SHIELD_SEC
	s.profile.pvpMercyUntil = untilTs
	s.dirty = true
	player:SetAttribute("PvpMercyUntil", untilTs)
	notify(player, "15m PVP MERCY SHIELD ACTIVE (Attacking a player clears it early).", Color3.fromRGB(118, 206, 214))
	SocialCodexService.syncPlayer(player)
end

function SocialCodexService.clearMercyShield(player: Player, reason: string?)
	local s = getSession(player)
	if not s or not s.profile then return end
	if (s.profile.pvpMercyUntil or 0) <= os.time() then return end
	s.profile.pvpMercyUntil = 0
	s.dirty = true
	player:SetAttribute("PvpMercyUntil", 0)
	notify(player, reason or "PvP Mercy Shield cleared — you are now open to PvP!", Color3.fromRGB(214, 152, 76))
	SocialCodexService.syncPlayer(player)
end

SocialCodexService.PVE_MOB_AURA_CAP = 250_000
SocialCodexService.PVE_BOSS_AURA_CAP = 2_500_000
SocialCodexService.PVP_LOSS_FLOOR = 2_500_000
SocialCodexService.MAX_PVP_AURA = 10_000_000
SocialCodexService.PVP_MAX_LEVEL_DIFF = 500
SocialCodexService.PAIR_TRANSFER_LIMIT = 3
SocialCodexService.PAIR_TRANSFER_WINDOW_SEC = 259_200 -- 72h rolling window

local function makePairKey(uidA: number, uidB: number): string
	if uidA <= uidB then return string.format("%d_%d", uidA, uidB) end
	return string.format("%d_%d", uidB, uidA)
end

-- Applies PvE Aura gains clamped to protected floors: 250,000 for mobs, 2,500,000 for bosses.
function SocialCodexService.applyPveAuraGain(profile: any, rawAmount: number, isBoss: boolean): number
	if typeof(profile) ~= "table" then return 0 end
	local gain = math.max(0, math.floor(tonumber(rawAmount) or 0))
	local cur = math.max(0, math.floor(tonumber(profile.aura) or 0))
	local cap = if isBoss then SocialCodexService.PVE_BOSS_AURA_CAP else SocialCodexService.PVE_MOB_AURA_CAP
	if cur >= cap or gain == 0 then return 0 end
	local nextAura = math.min(cap, cur + gain)
	local actual = nextAura - cur
	profile.aura = nextAura
	return actual
end

-- Rolling 72h (259,200s) 3/3 per-opponent-pair Aura transfer guard stored in profile.auraTransferLedger.
function SocialCodexService.checkAndRecordAuraTransfer(attackerProfile: any, attackerUid: number, targetUid: number, nowUtc: number?): (boolean, number)
	if typeof(attackerProfile) ~= "table" then return false, 0 end
	local ts = if typeof(nowUtc) == "number" then nowUtc else os.time()
	attackerProfile.auraTransferLedger = attackerProfile.auraTransferLedger or {}
	local pairKey = makePairKey(attackerUid, targetUid)
	local entry = attackerProfile.auraTransferLedger[pairKey]
	if typeof(entry) ~= "table" or typeof(entry.windowStartUtc) ~= "number" or (ts - entry.windowStartUtc) >= SocialCodexService.PAIR_TRANSFER_WINDOW_SEC then
		entry = { count = 0, windowStartUtc = ts }
		attackerProfile.auraTransferLedger[pairKey] = entry
	end
	local curCount = math.max(0, math.floor(tonumber(entry.count) or 0))
	if curCount >= SocialCodexService.PAIR_TRANSFER_LIMIT then return false, curCount end
	entry.count = curCount + 1
	return true, entry.count
end

-- Computes PvP Aura delta enforcing protected 2.5M floor and <= 500 level-diff guard.
function SocialCodexService.resolvePvpAuraTransfer(
	attackerProfile: any,
	targetProfile: any,
	attackerUid: number,
	targetUid: number,
	isContract: boolean,
	nowUtc: number?
): {
	allowed: boolean,
	reason: string?,
	attackerGain: number,
	victimLoss: number,
	pairCount: number,
}
	local aLvl = math.max(1, math.floor(tonumber(attackerProfile.level) or 1))
	local tLvl = math.max(1, math.floor(tonumber(targetProfile.level) or 1))
	if math.abs(aLvl - tLvl) > SocialCodexService.PVP_MAX_LEVEL_DIFF then return { allowed = false, reason = "LEVEL_DIFF_GUARD", attackerGain = 0, victimLoss = 0, pairCount = 0 } end

	local withinQuota, pairCount = SocialCodexService.checkAndRecordAuraTransfer(attackerProfile, attackerUid, targetUid, nowUtc)
	if not withinQuota then return { allowed = false, reason = "PAIR_QUOTA_72H", attackerGain = 0, victimLoss = 0, pairCount = pairCount } end

	local tAura = math.max(0, math.floor(tonumber(targetProfile.aura) or 0))
	local aAura = math.max(0, math.floor(tonumber(attackerProfile.aura) or 0))

	-- Protected < 2,500,000 Aura floor: victims below 2.5M lose 0 Aura on PvP defeat.
	-- Zero-sum PvP Aura transfer: if victim loses 0 Aura, killer gains 0 PvP Aura (prevents alt-account printing).
	local victimLoss = 0
	if tAura > SocialCodexService.PVP_LOSS_FLOOR then
		local rawLoss = math.max(500, math.floor(math.min(25000, tAura * 0.02)))
		local clampedAfter = math.max(SocialCodexService.PVP_LOSS_FLOOR, tAura - rawLoss)
		victimLoss = tAura - clampedAfter
		targetProfile.aura = clampedAfter
	end

	local actualGain = 0
	if victimLoss > 0 then
		local bonusGain = if isContract then math.max(250, math.floor(victimLoss * SecretOrderConfig.BOUNTY_AURA_BONUS_PCT + 0.5)) else 0
		local totalGain = victimLoss + bonusGain
		local nextAttacker = math.min(SocialCodexService.MAX_PVP_AURA, aAura + totalGain)
		actualGain = math.max(0, nextAttacker - aAura)
		attackerProfile.aura = nextAttacker
	end

	return {
		allowed = true,
		reason = nil,
		attackerGain = actualGain,
		victimLoss = victimLoss,
		pairCount = pairCount,
	}
end

function SocialCodexService.onPvpKill(attacker: Player, target: Player)
	-- Always grant victim 15m Mercy Shield
	SocialCodexService.grantMercyShield(target)

	local aSession = getSession(attacker)
	local tSession = getSession(target)
	if not aSession or not aSession.profile or not tSession or not tSession.profile then return end

	local isContract = activeBountyTarget[attacker.UserId] == target.UserId
	if isContract then activeBountyTarget[attacker.UserId] = nil end

	local tx = SocialCodexService.resolvePvpAuraTransfer(aSession.profile, tSession.profile, attacker.UserId, target.UserId, isContract, os.time())
	if not tx.allowed then
		if tx.reason == "LEVEL_DIFF_GUARD" then
			notify(attacker, string.format("PVP VICTORY vs %s (No Aura transfer: >%d level gap)", target.Name, SocialCodexService.PVP_MAX_LEVEL_DIFF), Color3.fromRGB(186, 186, 196))
		elseif tx.reason == "PAIR_QUOTA_72H" then
			notify(attacker, string.format("PVP VICTORY vs %s (3/3 rolling 72h Aura transfer limit reached)", target.Name), Color3.fromRGB(186, 186, 196))
		end
		syncPlayerData(attacker)
		SocialCodexService.syncPlayer(attacker)
		return
	end

	aSession.dirty = true
	if tx.victimLoss > 0 then
		tSession.dirty = true
		syncPlayerData(target)
		SocialCodexService.syncPlayer(target)
	end

	local awardedAura = tx.attackerGain
	if isContract then
		if awardedAura == 0 then
			local rivalAura = math.max(0, math.floor(tonumber(tSession.profile.aura) or 0))
			local contractBase = math.max(500, math.floor(math.min(25000, rivalAura * 0.02)))
			local contractBonus = math.max(250, math.floor(contractBase * SecretOrderConfig.BOUNTY_AURA_BONUS_PCT + 0.5))
			local aAura = math.max(0, math.floor(tonumber(aSession.profile.aura) or 0))
			local nextAura = math.min(SocialCodexService.MAX_PVP_AURA, aAura + contractBase + contractBonus)
			awardedAura = math.max(0, nextAura - aAura)
			aSession.profile.aura = nextAura
		end
		local veritsBonus = SecretOrderConfig.BOUNTY_BASE_VERITS
		aSession.profile.verits = (aSession.profile.verits or 0) + veritsBonus
		local tel: any = lazyService("TelemetryService")
		local logFn: any = if tel then tel.logEconomy else nil
		if type(logFn) == "function" then (logFn :: (...any) -> ())(attacker, "Source", "Verits", veritsBonus, aSession.profile.verits, "Gameplay", "aura_bounty_contract") end
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(attacker, aSession.profile, { bountyAction = "CompleteBounty" }) end
		notify(attacker, string.format("AURA CONTRACT FULFILLED! +%d Aura (+10%% Bonus · %d/3 72h) · +%d V|", awardedAura, tx.pairCount, veritsBonus), Color3.fromRGB(214, 184, 82))
	else
		notify(attacker, string.format("PVP VICTORY vs %s! +%d Aura (%d/3 72h)", target.Name, awardedAura, tx.pairCount), Color3.fromRGB(108, 212, 148))
	end
	syncPlayerData(attacker)
	SocialCodexService.syncPlayer(attacker)
end

-- =========================================================================
-- #0 Tarot Sanctuary Indestructible DPS Training Dummy
-- =========================================================================
local function getOrCreateDummyStats(userId: number): DummyPlayerStats
	local stats = dummyComboByUser[userId]
	if not stats then
		stats = {
			lastHit = 0,
			comboTotal = 0,
			lastHitAt = 0,
			hits = {},
		}
		dummyComboByUser[userId] = stats
	end
	return stats
end

local function updateDummyBillboard(attackerUserId: number?)
	if not dummyModel or not dummyModel.PrimaryPart then return end
	local bb = dummyModel.PrimaryPart:FindFirstChild("DummyStatsBillboard") :: BillboardGui?
	if not bb then return end
	local now = os.clock()
	if (now - dummyPostureLastHitAt) > 5.0 then dummyPosture = 0 end
	local uid = attackerUserId or lastDummyAttackerUid
	local stats = if uid then dummyComboByUser[uid] else nil
	local sum5 = 0
	local lastHit = 0
	local comboTotal = 0
	if stats then
		for i = #stats.hits, 1, -1 do
			if (now - stats.hits[i].t) > 5.0 then
				table.remove(stats.hits, i)
			else
				sum5 += stats.hits[i].dmg
			end
		end
		if (now - stats.lastHitAt) > 5.0 then stats.comboTotal = 0 end
		lastHit = stats.lastHit
		comboTotal = stats.comboTotal
	end
	local dps5 = sum5 / 5.0
	local mDef = SecretOrderConfig.DUMMY_MODES[dummyMode]
	local titleLbl = bb:FindFirstChild("ModeLabel") :: TextLabel?
	if titleLbl then
		titleLbl.Text = string.format("DPS DUMMY [%s]", mDef.label)
		titleLbl.TextStrokeTransparency = 1
	end
	local statsLbl = bb:FindFirstChild("StatsLabel") :: TextLabel?
	if statsLbl then
		local posTxt = if mDef.postureMax > 0 then string.format(" · Pos %d/%d", math.floor(dummyPosture), mDef.postureMax) else ""
		statsLbl.Text = string.format("Hit: %d · 5s DPS: %.1f · Combo: %d%s", math.floor(lastHit), dps5, math.floor(comboTotal), posTxt)
		statsLbl.TextStrokeTransparency = 1
	end
end

function SocialCodexService.spawnTrainingDummy(parentFolder: Instance, pos: Vector3): Model
	if dummyModel and dummyModel.Parent then dummyModel:Destroy() end
	local npcBuilder: any = lazyService("NpcRigBuilder")
	local buildRigFn: any = if npcBuilder then npcBuilder.buildRig else nil
	local model: Model
	if type(buildRigFn) == "function" then
		model = (buildRigFn :: (...any) -> Model)({
			name = "SanctuaryDpsDummy",
			title = "DPS TRAINING DUMMY",
			position = pos,
			skinColor = Color3.fromRGB(186, 152, 118),
			torsoColor = Color3.fromRGB(72, 54, 42),
			limbColor = Color3.fromRGB(58, 46, 38),
			accentColor = Color3.fromRGB(208, 176, 82),
			eyeColor = Color3.fromRGB(208, 176, 82),
			anchored = true,
		})
	else
		model = Instance.new("Model")
		model.Name = "SanctuaryDpsDummy"
		local hrp = Instance.new("Part")
		hrp.Name = "HumanoidRootPart"
		hrp.Size = Vector3.new(2.4, 5.2, 1.4)
		hrp.CFrame = CFrame.new(pos + Vector3.new(0, 2.6, 0))
		hrp.Anchored = true
		PbrPalette.applySurface(hrp, "TarosAgedTimber", Color3.fromRGB(118, 86, 56))
		hrp.Parent = model
		model.PrimaryPart = hrp
	end
	model:SetAttribute("IsDpsDummy", true)
	model.Parent = parentFolder

	local root = model.PrimaryPart
	if root then
		local bb = Instance.new("BillboardGui")
		bb.Name = "DummyStatsBillboard"
		bb.Size = UDim2.fromOffset(250, 48)
		bb.StudsOffset = Vector3.new(0, 5.8, 0)
		bb.MaxDistance = 160
		bb.Brightness = 0.85
		bb.LightInfluence = 0.35
		bb.AlwaysOnTop = false
		bb.Parent = root

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
		bg.BackgroundTransparency = 0.18
		bg.BorderSizePixel = 0
		bg.Parent = bb
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(208, 176, 82)
		st.Thickness = 1.2
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg

		local mLbl = Instance.new("TextLabel")
		mLbl.Name = "ModeLabel"
		mLbl.Size = UDim2.new(1, -8, 0, 20)
		mLbl.Position = UDim2.fromOffset(4, 3)
		mLbl.BackgroundTransparency = 1
		mLbl.Font = Enum.Font.GothamBlack
		mLbl.TextSize = 11
		mLbl.TextColor3 = Color3.fromRGB(214, 186, 98)
		mLbl.TextStrokeTransparency = 1
		mLbl.Text = "DPS DUMMY [0% DR (Raw DPS)]"
		mLbl.Parent = bb

		local sLbl = Instance.new("TextLabel")
		sLbl.Name = "StatsLabel"
		sLbl.Size = UDim2.new(1, -8, 0, 20)
		sLbl.Position = UDim2.fromOffset(4, 24)
		sLbl.BackgroundTransparency = 1
		sLbl.Font = Enum.Font.GothamBold
		sLbl.TextSize = 11
		sLbl.TextColor3 = Color3.fromRGB(214, 212, 206)
		sLbl.TextStrokeTransparency = 1
		sLbl.Text = "Hit: 0 · 5s DPS: 0.0 · Combo: 0"
		sLbl.Parent = bb

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DummyModePrompt"
		prompt.ActionText = "Cycle Defense Mode"
		prompt.ObjectText = "DPS Training Dummy"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = root
		prompt.Triggered:Connect(function(player: Player)
			dummyMode = SecretOrderConfig.nextDummyMode(dummyMode)
			dummyPosture = 0
			updateDummyBillboard()
			notify(player, "DPS Dummy Mode -> " .. SecretOrderConfig.DUMMY_MODES[dummyMode].label, Color3.fromRGB(214, 186, 98))
		end)
	end

	dummyModel = model
	return model
end

function SocialCodexService.damageDummyInRadius(attacker: Player, center: Vector3, radius: number, rawDmg: number, isCrit: boolean, isGuardBreak: boolean, label: string?): boolean
	if not dummyModel or not dummyModel.Parent or not dummyModel.PrimaryPart then return false end
	local dPos = dummyModel.PrimaryPart.Position
	if (dPos - center).Magnitude > (radius + 4.5) then return false end
	local now = os.clock()
	if (now - dummyPostureLastHitAt) > 5.0 then dummyPosture = 0 end
	dummyPostureLastHitAt = now

	local attackerUid = if attacker then attacker.UserId else 0
	local userStats = getOrCreateDummyStats(attackerUid)
	if (now - userStats.lastHitAt) > 5.0 then userStats.comboTotal = 0 end

	local mDef = SecretOrderConfig.DUMMY_MODES[dummyMode]
	local dr = mDef.damageReduction
	local tag = label
	if dummyMode == "Blocking" then
		if isGuardBreak then
			dr = 0
			dummyPosture = 0
			tag = "GUARD BREAK!"
		else
			dummyPosture += 24
			if dummyPosture >= mDef.postureMax then
				dummyPosture = 0
				dr = 0
				tag = "POSTURE BROKEN!"
			else
				tag = "BLOCKED"
			end
		end
	end

	local applied = math.max(1, math.floor(rawDmg * (1.0 - dr) + 0.5))
	userStats.lastHit = applied
	userStats.comboTotal += applied
	userStats.lastHitAt = now
	table.insert(userStats.hits, { t = now, dmg = applied })
	lastDummyAttackerUid = attackerUid
	updateDummyBillboard(attackerUid)

	local attackerSession = if attacker then getSession(attacker) else nil
	if attackerSession and attackerSession.profile then
		local prof = attackerSession.profile
		if typeof(prof.unlockedTitles) ~= "table" then prof.unlockedTitles = {} end
		local unlocked = prof.unlockedTitles
		local myComboTotal = userStats.comboTotal
		local need138 = myComboTotal > 0 and unlocked.t138 ~= true
		local need139 = myComboTotal >= 10000 and unlocked.t139 ~= true
		if need138 or need139 then
			local titleSvc: any = lazyService("TitleService")
			local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
			if type(chkFn) == "function" then
				local had138 = unlocked.t138 == true
				local had139 = unlocked.t139 == true
				(chkFn :: (...any) -> ())(attacker, prof, { dummyComboTotal = myComboTotal })
				if (unlocked.t138 == true and not had138) or (unlocked.t139 == true and not had139) then
					attackerSession.dirty = true
					syncPlayerData(attacker)
					SocialCodexService.syncPlayer(attacker)
				end
			end
		end
	end

	local enemyAI: any = lazyService("EnemyAIServer")
	local fbFn: any = if enemyAI then enemyAI.fireCombatFeedbackNearby else nil
	if type(fbFn) == "function" then (fbFn :: (...any) -> ())(dPos, 160, {
		kind = "DamageNumber",
		position = dPos + Vector3.new(0, 3.0, 0),
		amount = applied,
		isCrit = isCrit,
		label = tag,
	}, { attacker }) end
	return true
end

-- =========================================================================
-- Sync & Action Handler
-- =========================================================================
function SocialCodexService.syncPlayer(player: Player)
	local s = getSession(player)
	if not s or not s.profile then return end
	local p = s.profile
	local ord = ensureOrderForProfile(player, p)

	local membersList: { { userId: number, name: string, aura: number } } = {}
	local orderAura = 0
	if ord then
		for _, plr in ipairs(Players:GetPlayers()) do
			if ord.members[plr.UserId] then
				local ms = getSession(plr)
				local a = if ms and ms.profile then (ms.profile.aura or 0) else 0
				orderAura += a
				table.insert(membersList, { userId = plr.UserId, name = plr.Name, aura = a })
			end
		end
	end

	local bountyUid = activeBountyTarget[player.UserId]
	local bountyPlayer = if bountyUid then Players:GetPlayerByUserId(bountyUid) else nil
	local pending = pendingOrderInvites[player.UserId]
	local pendingOrderName = if pending and os.clock() < pending.expiresAt and ordersById[pending.orderId] then ordersById[pending.orderId].name else nil

	Remotes.getEvent("SocialCodexSync"):FireClient(player, {
		order = if ord
			then {
				id = ord.id,
				name = ord.name,
				colorId = ord.colorId,
				memberCount = countMembers(ord),
				maxMembers = SecretOrderConfig.MAX_MEMBERS,
				totalAura = orderAura,
				members = membersList,
			}
			else nil,
		pendingInviteOrder = pendingOrderName,
		pendingInviteFrom = if pendingOrderName and pending then pending.fromName else nil,
		mercyRemainingSec = math.max(0, (p.pvpMercyUntil or 0) - os.time()),
		activeBountyTargetName = if bountyPlayer then bountyPlayer.Name else nil,
		dummyMode = dummyMode,
		codex = DiscoveryCodexConfig.computeSummary(p),
		claimedMilestones = p.claimedCodexMilestones or {},
	})
end

local function filterOrderText(player: Player, rawText: any, maxBytes: number): (string?, boolean)
	local clean = RemoteSanitizer.cleanString(rawText, maxBytes)
	if not clean then return nil, false end
	if TextService == nil or typeof((TextService :: any).FilterStringAsync) ~= "function" then return clean, true end
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(clean, player.UserId, Enum.TextFilterContext.PublicChat)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(filtered) == "string" and #filtered > 0 then
		if string.find(filtered, "#") ~= nil then return nil, false end
		return filtered, true
	end
	-- Fail-closed on live servers (Roblox Community Standards / TOS compliance);
	-- only allow fallback in unpublished Studio environments.
	if RunService:IsStudio() then return clean, true end
	return nil, false
end

local function handleAction(player: Player, payload: any)
	if not RemoteSanitizer.checkRateLimit("SocialCodexAction", player.UserId, 8, 2.0) then return end
	if not RemoteSanitizer.assertSafeTable(payload, 2, 16) then return end
	local action = RemoteSanitizer.cleanString(payload.action, 32)
	if not action then return end
	local s = getSession(player)
	if not s or not s.profile then return end
	local p = s.profile

	if action == "CreateOrder" then
		if typeof(p.secretOrderId) == "string" and p.secretOrderId ~= "" then
			notify(player, "Leave your current Secret Order before founding a new one!", Color3.fromRGB(214, 152, 76))
			return
		end
		local baseName = SecretOrderConfig.sanitizeOrderName(payload.name)
		if not baseName then
			notify(player, "Order name must be 3-24 letters/numbers!", Color3.fromRGB(208, 92, 92))
			return
		end
		local cleanName, passedFilter = filterOrderText(player, baseName, 24)
		if not passedFilter or not cleanName then
			notify(player, "Order name did not pass safety filtering. Choose another name.", Color3.fromRGB(208, 92, 92))
			return
		end
		local tagOpt: string? = nil
		if payload.tag ~= nil then
			local safeTag, tagOk = filterOrderText(player, payload.tag, 6)
			if not tagOk then
				notify(player, "Order tag did not pass safety filtering. Choose another tag.", Color3.fromRGB(208, 92, 92))
				return
			end
			tagOpt = safeTag
		end
		if (p.verits or 0) < SecretOrderConfig.CREATION_FEE_VERITS then
			notify(player, string.format("Need %d V| to found a Secret Order!", SecretOrderConfig.CREATION_FEE_VERITS), Color3.fromRGB(208, 92, 92))
			return
		end
		local colorId = if typeof(payload.colorId) == "string" and SecretOrderConfig.HERALDRY_BY_ID[payload.colorId] then payload.colorId else "tarot_gold"
		p.verits -= SecretOrderConfig.CREATION_FEE_VERITS
		local oid = "ord_" .. string.sub(HttpService:GenerateGUID(false), 1, 8)
		ordersById[oid] = {
			id = oid,
			name = cleanName,
			leaderUserId = player.UserId,
			colorId = colorId,
			members = { [player.UserId] = true },
		}
		p.secretOrderId = oid
		p.secretOrderName = cleanName
		p.secretOrderColorId = colorId
		if tagOpt then p.secretOrderTag = tagOpt end
		s.dirty = true
		tintAllShipsForOrder(oid, colorId)
		local tel: any = lazyService("TelemetryService")
		local logFn: any = if tel then tel.logEconomy else nil
		if type(logFn) == "function" then (logFn :: (...any) -> ())(player, "Sink", "Verits", SecretOrderConfig.CREATION_FEE_VERITS, p.verits, "Shop", "create_secret_order") end
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { orderAction = "CreateOrder" }) end
		broadcastOrderFeat(cleanName, "Founded a new Secret Order!")
		notify(player, string.format("SECRET ORDER FOUNDED: [%s]! Ship heraldry tinted & members auto-allied.", cleanName), Color3.fromRGB(214, 184, 82))
		syncPlayerData(player)
		SocialCodexService.syncPlayer(player)
	elseif action == "InviteOrder" then
		local ord = ensureOrderForProfile(player, p)
		if not ord then
			notify(player, "Join or found a Secret Order first!", Color3.fromRGB(214, 152, 76))
			return
		end
		if countMembers(ord) >= SecretOrderConfig.MAX_MEMBERS then
			notify(player, "Secret Order is full (30/30 members)!", Color3.fromRGB(208, 92, 92))
			return
		end
		local targetUid = RemoteSanitizer.intRange(payload.targetUserId, 1, 9007199254740991)
		local target = if targetUid then Players:GetPlayerByUserId(targetUid) else nil
		if not target or target == player then return end
		pendingOrderInvites[target.UserId] = {
			orderId = ord.id,
			fromName = player.Name,
			expiresAt = os.clock() + 30,
		}
		notify(player, "Invited " .. target.Name .. " to " .. ord.name .. "!", Color3.fromRGB(118, 206, 214))
		notify(target, string.format("%s invited you to Secret Order [%s]! Open Menu -> Order to accept.", player.Name, ord.name), Color3.fromRGB(214, 184, 82))
		SocialCodexService.syncPlayer(target)
	elseif action == "AcceptOrder" then
		local inv = pendingOrderInvites[player.UserId]
		if not inv or os.clock() > inv.expiresAt then
			notify(player, "No active Secret Order invite!", Color3.fromRGB(214, 152, 76))
			return
		end
		local ord = ordersById[inv.orderId]
		if not ord or countMembers(ord) >= SecretOrderConfig.MAX_MEMBERS then
			pendingOrderInvites[player.UserId] = nil
			notify(player, "That Secret Order is unavailable or full.", Color3.fromRGB(208, 92, 92))
			return
		end
		pendingOrderInvites[player.UserId] = nil
		ord.members[player.UserId] = true
		p.secretOrderId = ord.id
		p.secretOrderName = ord.name
		p.secretOrderColorId = ord.colorId
		s.dirty = true
		tintAllShipsForOrder(ord.id, ord.colorId)
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { orderAction = "AcceptOrder" }) end
		local newCount = countMembers(ord)
		if newCount == 5 or newCount == 10 or newCount == 20 or newCount == SecretOrderConfig.MAX_MEMBERS then broadcastOrderFeat(ord.name, string.format("Reached %d/%d Order members!", newCount, SecretOrderConfig.MAX_MEMBERS)) end
		notify(player, "JOINED SECRET ORDER: [" .. ord.name .. "]!", Color3.fromRGB(108, 212, 148))
		syncPlayerData(player)
		SocialCodexService.syncPlayer(player)
	elseif action == "LeaveOrder" then
		local oid = p.secretOrderId
		if typeof(oid) == "string" and ordersById[oid] then ordersById[oid].members[player.UserId] = nil end
		p.secretOrderId = nil
		p.secretOrderName = nil
		s.dirty = true
		notify(player, "You left your Secret Order.", Color3.fromRGB(186, 186, 198))
		syncPlayerData(player)
		SocialCodexService.syncPlayer(player)
	elseif action == "SetOrderColor" then
		local ord = ensureOrderForProfile(player, p)
		local cid = RemoteSanitizer.cleanString(payload.colorId, 32)
		if not ord or not cid or not SecretOrderConfig.HERALDRY_BY_ID[cid] then return end
		if ord.leaderUserId ~= player.UserId then
			notify(player, "Only the Secret Order Leader can change Order Heraldry!", Color3.fromRGB(208, 92, 92))
			return
		end
		ord.colorId = cid
		p.secretOrderColorId = cid
		s.dirty = true
		for _, plr in ipairs(Players:GetPlayers()) do
			if ord.members[plr.UserId] then
				local ms = getSession(plr)
				if ms and ms.profile then
					ms.profile.secretOrderColorId = cid
					ms.dirty = true
				end
			end
		end
		tintAllShipsForOrder(ord.id, cid)
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { orderAction = "SetOrderColor" }) end
		notify(player, "Order Heraldry updated to " .. SecretOrderConfig.getHeraldry(cid).name .. "!", SecretOrderConfig.getHeraldry(cid).color)
		syncPlayerData(player)
		SocialCodexService.syncPlayer(player)
	elseif action == "AcceptBounty" then
		local now = os.clock()
		if now < (bountyCooldownUntil[player.UserId] or 0) then
			notify(player, string.format("Bounty Contract board recharging (%.0fs)!", (bountyCooldownUntil[player.UserId] or 0) - now), Color3.fromRGB(214, 152, 76))
			return
		end
		local allySvc = lazyService("AllyService")
		local bestTarget: Player? = nil
		local bestAura = -1
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and not SocialCodexService.hasMercyShield(other) then
				local allyFn: any = if allySvc then allySvc.areAllies else nil
				local allied = if type(allyFn) == "function" then (allyFn :: (...any) -> boolean)(player, other) else false
				if not allied then
					local osess = getSession(other)
					local oa = if osess and osess.profile then (osess.profile.aura or 0) else 0
					if oa > bestAura then
						bestAura = oa
						bestTarget = other
					end
				end
			end
		end
		if not bestTarget then
			notify(player, "No eligible unshielded open-world bounty targets in this server.", Color3.fromRGB(214, 152, 76))
			return
		end
		activeBountyTarget[player.UserId] = bestTarget.UserId
		bountyCooldownUntil[player.UserId] = now + SecretOrderConfig.BOUNTY_COOLDOWN_SEC
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { bountyAction = "AcceptBounty" }) end
		notify(player, string.format("AURA CONTRACT ACCEPTED: Hunt %s (+10%% Aura + %d V|)!", bestTarget.Name, SecretOrderConfig.BOUNTY_BASE_VERITS), Color3.fromRGB(214, 184, 82))
		SocialCodexService.syncPlayer(player)
	elseif action == "ClearMercyShield" then
		SocialCodexService.clearMercyShield(player)
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { clearedMercyShield = true }) end
	elseif action == "ToggleDummyMode" then
		dummyMode = SecretOrderConfig.nextDummyMode(dummyMode)
		dummyPosture = 0
		updateDummyBillboard()
		notify(player, "DPS Dummy Mode -> " .. SecretOrderConfig.DUMMY_MODES[dummyMode].label, Color3.fromRGB(214, 186, 98))
		SocialCodexService.syncPlayer(player)
	elseif action == "RecordIslandDiscovery" then
		local islandId = RemoteSanitizer.cleanString(payload.islandId, 48)
		if not islandId then return end
		local isl = Islands.getById(islandId)
		if not isl then return end
		p.discoveredIslands = p.discoveredIslands or {}
		local changed = false
		if not p.discoveredIslands[isl.id] then
			p.discoveredIslands[isl.id] = true
			changed = true
		end
		if (s :: any).bootEntered == true then
			if p.lastIslandId ~= isl.id then
				p.lastIslandId = isl.id
				changed = true
			end
			player:SetAttribute("LastIslandId", ProfileSchema.sanitizeAttributeString(isl.id))
		end
		if changed then
			s.dirty = true
			SocialCodexService.syncPlayer(player)
		end
	elseif action == "ClaimCodexMilestone" then
		local milestoneId = RemoteSanitizer.cleanString(payload.milestoneId, 32)
		if not milestoneId then return end
		local mDef = DiscoveryCodexConfig.MILESTONE_BY_ID[milestoneId]
		if not mDef then return end
		p.claimedCodexMilestones = p.claimedCodexMilestones or {}
		if p.claimedCodexMilestones[mDef.id] then
			notify(player, "Milestone already claimed!", Color3.fromRGB(186, 186, 198))
			return
		end
		local summary = DiscoveryCodexConfig.computeSummary(p)
		if summary.overallPct < mDef.pctReq then
			notify(player, string.format("Need %d%% Discovery Codex (currently %.1f%%)!", mDef.pctReq, summary.overallPct), Color3.fromRGB(214, 152, 76))
			return
		end
		p.claimedCodexMilestones[mDef.id] = true
		p.tarots = (p.tarots or 0) + mDef.tarotsReward
		s.dirty = true
		local tel: any = lazyService("TelemetryService")
		local logFn: any = if tel then tel.logEconomy else nil
		if type(logFn) == "function" then (logFn :: (...any) -> ())(player, "Source", "Tarots", mDef.tarotsReward, p.tarots, "Gameplay", "codex_" .. mDef.id) end
		local titleSvc: any = lazyService("TitleService")
		local chkFn: any = if titleSvc then titleSvc.checkFeatureUnlocks else nil
		if type(chkFn) == "function" then (chkFn :: (...any) -> ())(player, p, { codexMilestoneId = mDef.id }) end
		if typeof(p.secretOrderName) == "string" and p.secretOrderName ~= "" then broadcastOrderFeat(p.secretOrderName, string.format("%s claimed Codex Milestone: %s!", player.Name, mDef.label)) end
		notify(player, string.format("CODEX MILESTONE CLAIMED: %s!", mDef.label), Color3.fromRGB(214, 184, 82))
		syncPlayerData(player)
		SocialCodexService.syncPlayer(player)
	end
end

function SocialCodexService.init()
	if initialized then return end
	initialized = true
	Remotes.getEvent("SocialCodexAction").OnServerEvent:Connect(handleAction)
	Players.PlayerRemoving:Connect(function(plr: Player)
		pendingOrderInvites[plr.UserId] = nil
		activeBountyTarget[plr.UserId] = nil
		bountyCooldownUntil[plr.UserId] = nil
		dummyComboByUser[plr.UserId] = nil
		if lastDummyAttackerUid == plr.UserId then lastDummyAttackerUid = nil end
		RemoteSanitizer.clearPlayer(plr.UserId)
	end)
end

return SocialCodexService
