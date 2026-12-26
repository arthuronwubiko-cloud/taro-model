--!strict
-- Centralized RemoteEvent registry under ReplicatedStorage/TarosRemotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "TarosRemotes"

local EVENT_NAMES = {
	"ClientReady",        -- Client -> Server: Request immediate StateSync & ClockSnapshot
	"CombatAction",       -- Client -> Server: Melee, Parry (R), Dodge (Q), Sprint, Haki (J/K), FlashStep (T), Skills (Z-G), HotbarSlot
	"CombatFeedback",     -- Server -> Client: VFX, hit numbers, parry flash, stagger, buffered stun
	"StateSync",          -- Server -> Client: Full player profile (Verits, Tarots, Aura, 10 Stats, Fruit, Pathway, Titles)
	"BossState",          -- Server -> Client: Boss HP bar & phase state
	"ClockSync",          -- Server -> Client: 40-min Day/Night & 20-Day Phenomenon countdown
	"OpenStation",        -- Server -> Client: Station modal trigger
	"PathwayAction",      -- Client -> Server: RollGacha, AscendDemigod, ErasePathway
	"FruitAction",        -- Client -> Server: RollGacha, BuyStock, BuyPerm, EquipPerm, ConsumePhysical, EraseFruit
	"StatAction",         -- Client -> Server: Allocate (10 stats, 9 pts/lvl), Refund (2,500 Tarots)
	"WeaponAction",       -- Client -> Server: BuyFromSwordSeller (Verits V|), Equip
	"QuestAction",        -- Client -> Server: Accept, Abandon
	"HarborAction",       -- Client -> Server: SpawnBoat (6 tiers), SetHomePoint, WarpIsland
	"TitleAction",        -- Client -> Server: Equip, Unequip, TogglePlainWhite (Title Specialist NPC only)
	"TitleUnlocked",      -- Server -> Client: Non-vocal Blox-Fruits slide-in Title Unlocked banner
	"PromoCodeAction",    -- Client -> Server: Redeem ("FIRSTSEA", "FIRSTSEA2026", "VERITBOOST", "VERITSBOOST", "TAROTS500", "STATRESET", "LINEAGEREROLL", "AURA2X", "RELICHUNTER")
	"FeatureAction",      -- Client -> Server: EquipAccessory, RollPassive, RollLineage, BuyAuraColor, ClaimDaily, ClaimChest, SaveSettings
	"ServerTicker",       -- Server -> AllClients: Boss kills, Mythical pulls, Wild Fruit Notifier radar
	"ToastMessage",       -- Server -> Client: { text = string, color = Color3? }
	"AllyAction",         -- Client -> Server: Invite, Accept, Decline, Unally
	"AllySync",           -- Server -> Client: Mutual allies list, pending invites, duo resonance flag
	"TradeAction",        -- Client -> Server: Open, Invite, AcceptInvite, SetOffer, ToggleReady, Confirm, Cancel
	"TradeSync",          -- Server -> Client: Active trade session state, offers, parity ratio, countdown
	"FireCannon",         -- Client -> Server: Broadside cannon fire on boat
	"BoatRepair",         -- Client -> Server: Repair boat hull using Verits (V|)
	"GrappleCast",        -- Client -> Server: Tingen Harbor Grapple latch / zip validation
	"GrappleSync",        -- Server -> Client: Replicated grapple beam/latch state
	"SeaRouterAction",    -- Client -> Server: InspectGate, TravelToSea (TeleportService:TeleportAsync)
	"AdminAction",        -- Client -> Server: Zero-Trust RBAC operator action (Owner/LeadDev/GameModerator/QA only)
	"LiveOpsSync",        -- Server -> Client: LiveOps multipliers, feature toggles & maintenance drain warnings
	"CombatStyleAction",  -- Client -> Server: Buy (Verits V| only on trainer island), Equip (owned at #0 Sanctuary or trainer)
	"BlacksmithAction",   -- Client -> Server: TemperWeapon (+1..+3 deterministic on #3 Smog-Foundry)
	"AlchemyAction",      -- Client -> Server: BrewPotion, DrinkPotion, TransmuteCharacteristic, InspectCompendium
	"OnboardingSync",     -- Server -> Client: FirstJoinFocus, PierBeacon, Lv25SanctumHint, QuestRepeatWindow
	"DevArsenalSync",     -- Server -> Client: RBAC-verified Developer Arsenal state (Shinmei, Pathway #31, Seq 0)
	"RaceArtifactAction", -- Client -> Server: RollRace (150 Tarots), ToggleOrnament, BuyArtifact, EquipArtifact, UnequipArtifact
	"ItemAction",         -- Client -> Server: EquipAccessory, UnequipAccessory, SipPhial, ConsumeSaltBuff, UseSpecialItem, BuyBazaarRelic
	"NavalAction",        -- Client -> Server: BuyBoat, SpawnBoat, SwitchAmmo, FireSalvo, FireTurret, RepairHull, ActivatePhaseSlip
	"WeatherSync",        -- Server -> Client: Active weather cell, fog density, crosswind & telegraphed lightning warnings
	"SocialCodexAction",  -- Client -> Server: CreateOrder, InviteOrder, AcceptOrder, LeaveOrder, SetOrderColor, AcceptBounty, ClearMercyShield, ToggleDummyMode, ClaimCodexMilestone, RecordIslandDiscovery
	"SocialCodexSync",    -- Server -> Client: Secret Order roster, active Aura Bounty Contract, Mercy Shield & Codex summary
	"CooldownSync",       -- Server -> Client: Post-use cooldown endServerTime, InUse lock & zero-trust DevBypass state
	"BootAction",         -- Bidirectional: Client EnterWorld -> Server Entered / RoutingSea
}

local Remotes = {}

function Remotes.getFolder(): Folder
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = ReplicatedStorage
		end
		for _, eventName in ipairs(EVENT_NAMES) do
			if not folder:FindFirstChild(eventName) then
				local ev = Instance.new("RemoteEvent")
				ev.Name = eventName
				ev.Parent = folder
			end
		end
		return folder :: Folder
	else
		return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
end

function Remotes.getEvent(name: string): RemoteEvent
	local folder = Remotes.getFolder()
	if RunService:IsServer() then
		local ev = folder:FindFirstChild(name)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
		return ev :: RemoteEvent
	else
		return folder:WaitForChild(name) :: RemoteEvent
	end
end

return Remotes
