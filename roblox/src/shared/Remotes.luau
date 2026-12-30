--!strict
-- Centralized RemoteEvent registry under ReplicatedStorage/TarosRemotes

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "TarosRemotes"

local EVENT_NAMES = {
	"ClientReady", -- Client -> Server: Request immediate StateSync & ClockSnapshot
	"CombatAction", -- Client -> Server: Melee, Parry (R), Dodge (Q), Sprint, Aura (J/K), FlashStep (T), Skills (Z-G), HotbarSlot
	"CombatFeedback", -- Server -> Client: VFX, hit numbers, parry flash, stagger, buffered stun
	"StateSync", -- Server -> Client: Full player profile (Verits, Tarots, Aura, 10 Stats, Herb, Pathway, Titles)
	"BossState", -- Server -> Client: Boss HP bar & phase state
	"ClockSync", -- Server -> Client: 40-min Day/Night & 20-Day Phenomenon countdown
	"OpenStation", -- Server -> Client: Station modal trigger
	"PathwayAction", -- Client -> Server: RollGacha, AscendDemigod, ErasePathway
	"FruitAction", -- Client -> Server: RollGacha, BuyStock, BuyPerm, EquipPerm, ConsumePhysical, EraseHerb
	"StatAction", -- Client -> Server: Allocate (10 stats, 9 pts/lvl), Refund (2,500 Tarots)
	"WeaponAction", -- Client -> Server: BuyFromSwordSeller (Verits V|), Equip
	"QuestAction", -- Client -> Server: Accept, Abandon
	"HarborAction", -- Client -> Server: SpawnBoat (14 tiers), SetHomePoint, WarpIsland
	"TitleAction", -- Client -> Server: Equip, Unequip, TogglePlainWhite (Title Specialist NPC only)
	"TitleUnlocked", -- Server -> Client: Non-vocal slide-in Title Unlocked banner
	"PromoCodeAction", -- Client -> Server: Redeem promo codes
	"FeatureAction", -- Client -> Server: EquipAccessory, RollPassive, RollLineage, BuyAuraColor, ClaimDaily, ClaimChest, SaveSettings
	"ServerTicker", -- Server -> AllClients: Boss kills, Mythical pulls, Wild Herb Notifier radar
	"ToastMessage", -- Server -> Client: { text = string, color = Color3? }
	"AllyAction", -- Client -> Server: Invite, Accept, Decline, Unally
	"AllySync", -- Server -> Client: Mutual allies list, pending invites, duo resonance flag
	"TradeAction", -- Client -> Server: Open, Invite, AcceptInvite, SetOffer, ToggleReady, Confirm, Cancel
	"TradeSync", -- Server -> Client: Active trade session state, offers, parity ratio, countdown
	"FireCannon", -- Client -> Server: Broadside cannon fire on boat
	"BoatRepair", -- Client -> Server: Repair boat hull using Verits (V|)
	"GrappleCast", -- Client -> Server: Harbor Grapple latch / zip validation
	"GrappleSync", -- Server -> Client: Replicated grapple beam/latch state
	"SeaRouterAction", -- Client -> Server: InspectGate, TravelToSea (TeleportService:TeleportAsync)
	"AdminAction", -- Client -> Server: Zero-Trust RBAC operator action (Owner/LeadDev/GameModerator/QA only)
	"LiveOpsSync", -- Server -> Client: LiveOps multipliers, feature toggles & maintenance drain warnings
	"CombatStyleAction", -- Client -> Server: Buy (Verits V| only on trainer island), Equip (owned at #0 Sanctuary or trainer)
	"BlacksmithAction", -- Client -> Server: TemperWeapon (+1..+3 deterministic on #3 Iron Foundry), CraftFoundryScroll / ApplyFoundryScroll
	"AlchemyAction", -- Client -> Server: BrewPotion, DrinkPotion, TransmuteCharacteristic, InspectCompendium
	"OnboardingSync", -- Server -> Client: FirstJoinFocus, PierBeacon, Lv25SanctumHint, QuestRepeatWindow
	"DevArsenalSync", -- Server -> Client: RBAC-verified Developer Arsenal state (Shinmei, Pathway #31, Rank 0)
	"RaceArtifactAction", -- Client -> Server: RollRace (150 Tarots), ToggleOrnament, BuyRelic, EquipRelic, UnequipRelic
	"ItemAction", -- Client -> Server: EquipAccessory, UnequipAccessory, SipPhial, ConsumeSaltBuff, UseSpecialItem, BuyMarketRelic
	"NavalAction", -- Client -> Server: BuyBoat, SpawnBoat, SwitchAmmo, FireSalvo, FireTurret, RepairHull, ClaimPatchKit, DeckhandPatch, ActivatePhaseSlip
	"WeatherSync", -- Server -> Client: Active weather cell, fog density, crosswind & telegraphed lightning warnings
	"SocialCodexAction", -- Client -> Server: CreateOrder, InviteOrder, AcceptOrder, LeaveOrder, SetOrderColor, AcceptBounty, ClearMercyShield, ToggleDummyMode, ClaimCodexMilestone, RecordIslandDiscovery
	"SocialCodexSync", -- Server -> Client: Secret Order roster, active Aura Bounty Contract, Mercy Shield & Codex summary
	"CooldownSync", -- Server -> Client: Post-use cooldown endServerTime, InUse lock & zero-trust DevBypass state
	"BootAction", -- Bidirectional: Client EnterWorld -> Server Entered / RoutingSea
	"SeaMapBoardAction", -- Client -> Server: PinWaypoint, ClearWaypoint, RequestSync on Starter Sea Map Boards
	"SeaMapBoardSync", -- Server -> Client: Live island pins, boss alive flags, active phenomenon timers & waypoint state
	"GenreAction", -- Client -> Server: Genre actions (presets, awakening, ToggleMoveAwakened, ReadyCitadel, LeaveCitadel, cargo, riddle scrolls, ship mods)
	"WorldPulseSync", -- Server -> Client: Live flashpoints, global events & cross-server feat ticker state
	"SparringAction", -- Client -> Server: Consensual sparring ring duel invite/accept/forfeit
	"CombatRecapSync", -- Server -> Client: Post-death/duel combat damage & parry breakdown
	"ThreatArcSync", -- Server -> Client: Off-screen directional threat arc telegraph (>= 450ms early)
	"DialogueAction", -- Client -> Server: Server-validated Dialogue DAG action
	"DialogueSync", -- Server -> Client: Server-validated Dialogue DAG node view & close sync
	"CutsceneSync", -- Server <-> Client: 3-Phase Synchronized Grab/Boss Cutscene Protocol
}

local UNRELIABLE_EVENT_NAMES = {
	"TurretAimUnreliable", -- High-rate naval turret aim & fire binary packets (<= 24B)
	"LagCompUnreliable", -- High-rate lag-comp snapshot binary packets (<= 24B)
	"CooldownSyncUnreliable", -- High-rate compact cooldown mirror packets (<= 10B)
	"VfxPulseUnreliable", -- High-rate spatial VFX pulse notifications (<= 24B)
}

local Remotes = {}
Remotes.EVENT_NAMES = EVENT_NAMES
Remotes.UNRELIABLE_EVENT_NAMES = UNRELIABLE_EVENT_NAMES

local function createUnreliableInstance(name: string, parent: Instance): Instance
	local ok, ev = pcall(function() return Instance.new("UnreliableRemoteEvent") end)
	if ok and ev then
		ev.Name = name
		ev.Parent = parent
		return ev
	end
	local fallback = Instance.new("RemoteEvent")
	fallback.Name = name
	fallback.Parent = parent
	return fallback
end

function Remotes.getFolder(): Folder
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		local targetFolder: Folder
		if existing and existing:IsA("Folder") then
			targetFolder = existing
		else
			local created = Instance.new("Folder")
			created.Name = FOLDER_NAME
			created.Parent = ReplicatedStorage
			targetFolder = created
		end
		for _, eventName in ipairs(EVENT_NAMES) do
			if not targetFolder:FindFirstChild(eventName) then
				local ev = Instance.new("RemoteEvent")
				ev.Name = eventName
				ev.Parent = targetFolder
			end
		end
		for _, eventName in ipairs(UNRELIABLE_EVENT_NAMES) do
			if not targetFolder:FindFirstChild(eventName) then createUnreliableInstance(eventName, targetFolder) end
		end
		return targetFolder
	else
		return ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	end
end

function Remotes.init(): Folder return Remotes.getFolder() end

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

function Remotes.getUnreliableEvent(name: string): any
	local folder = Remotes.getFolder()
	if RunService:IsServer() then
		local ev = folder:FindFirstChild(name)
		if not ev then ev = createUnreliableInstance(name, folder) end
		return ev
	else
		return folder:WaitForChild(name)
	end
end

return Remotes
