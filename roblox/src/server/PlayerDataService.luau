--!strict
-- Server-authoritative Player Profile, DataStore Persistence, Avatar Weapon/Aura Sync

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local Pathways = require(Shared:WaitForChild("Pathways"))
local SkillTree = require(Shared:WaitForChild("SkillTree"))
local WeaponsAndForging = require(Shared:WaitForChild("WeaponsAndForging"))
local Remotes = require(Shared:WaitForChild("Remotes"))

export type SavedProfile = {
	level: number,
	xp: number,
	gold: number,
	pathway: string,
	sequence: number,
	skillPoints: number,
	unlockedSkills: { [string]: boolean },
	materials: { [string]: number },
	ownedWeapons: { [string]: boolean },
	equippedWeapon: string,
}

export type RuntimeSession = {
	profile: SavedProfile,
	stamina: number,
	maxStamina: number,
	spirit: number,
	maxSpirit: number,
	auraActive: boolean,
	sprinting: boolean,
	comboStep: number,
	lastSwingTime: number,
	parryUntil: number,
	parryCooldownUntil: number,
	iframeUntil: number,
	dodgeCooldownUntil: number,
	dodgeCounterUntil: number,
	skillCooldowns: { [string]: number },
	dirty: boolean,
}

local DATASTORE_NAME = "TarosSave_v1"
local dataStore: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		dataStore = result
	else
		warn("[Taros] DataStore unavailable (unpublished Studio place?) — running with in-memory session fallback.")
	end
end

local PlayerDataService = {}
local sessions: { [Player]: RuntimeSession } = {}

local function createDefaultProfile(): SavedProfile
	return {
		level = 1,
		xp = 0,
		gold = 40,
		pathway = "Unawakened Mortal",
		sequence = 10,
		skillPoints = SkillTree.STARTING_SKILL_POINTS,
		unlockedSkills = {},
		materials = {
			Iron = 3,
			Copper = 2,
			Tin = 1,
		},
		ownedWeapons = {
			iron_shortsword = true,
		},
		equippedWeapon = "iron_shortsword",
	}
end

local function sanitizeProfile(raw: any): SavedProfile
	local def = createDefaultProfile()
	if typeof(raw) ~= "table" then
		return def
	end
	def.level = if typeof(raw.level) == "number" then math.max(1, math.floor(raw.level)) else def.level
	def.xp = if typeof(raw.xp) == "number" then math.max(0, math.floor(raw.xp)) else def.xp
	def.gold = if typeof(raw.gold) == "number" then math.max(0, math.floor(raw.gold)) else def.gold
	def.pathway = if typeof(raw.pathway) == "string" and Pathways.isValid(raw.pathway) then raw.pathway else def.pathway
	def.sequence = if typeof(raw.sequence) == "number" then math.clamp(math.floor(raw.sequence), 0, 10) else def.sequence
	def.skillPoints = if typeof(raw.skillPoints) == "number" then math.max(0, math.floor(raw.skillPoints)) else def.skillPoints

	if typeof(raw.unlockedSkills) == "table" then
		local cleanSkills: { [string]: boolean } = {}
		for nodeId, val in pairs(raw.unlockedSkills) do
			if val == true and SkillTree.NODES[nodeId] then
				cleanSkills[nodeId] = true
			end
		end
		def.unlockedSkills = cleanSkills
	end

	if typeof(raw.materials) == "table" then
		local cleanMats: { [string]: number } = {}
		for matName, count in pairs(raw.materials) do
			if typeof(matName) == "string" and typeof(count) == "number" and count > 0 then
				cleanMats[matName] = math.floor(count)
			end
		end
		def.materials = cleanMats
	end

	if typeof(raw.ownedWeapons) == "table" then
		local cleanWpns: { [string]: boolean } = { iron_shortsword = true }
		for wpnId, val in pairs(raw.ownedWeapons) do
			if val == true and WeaponsAndForging.WEAPONS[wpnId] then
				cleanWpns[wpnId] = true
			end
		end
		def.ownedWeapons = cleanWpns
	end

	if typeof(raw.equippedWeapon) == "string" and def.ownedWeapons[raw.equippedWeapon] then
		def.equippedWeapon = raw.equippedWeapon
	end

	return def
end

function PlayerDataService.getSession(player: Player): RuntimeSession?
	return sessions[player]
end

function PlayerDataService.getXpForNextLevel(level: number): number
	return 80 + (level - 1) * 45
end

-- Attach a Roblox-native weapon prop to the player's own R15/R6 Roblox avatar hand
function PlayerDataService.attachWeaponModel(player: Player)
	local session = sessions[player]
	local character = player.Character
	if not session or not character then
		return
	end

	local existing = character:FindFirstChild("TarosEquippedWeapon")
	if existing then
		existing:Destroy()
	end

	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end

	local wpn = WeaponsAndForging.getWeapon(session.profile.equippedWeapon)
	local model = Instance.new("Model")
	model.Name = "TarosEquippedWeapon"

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.28, 0.28, 1.1)
	handle.Color = wpn.accentColor
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = model

	local guard = Instance.new("Part")
	guard.Name = "Crossguard"
	guard.Size = Vector3.new(0.95, 0.22, 0.28)
	guard.Color = wpn.accentColor
	guard.Material = Enum.Material.Metal
	guard.CanCollide = false
	guard.Massless = true
	guard.CFrame = handle.CFrame * CFrame.new(0, 0, -0.55)
	guard.Parent = model

	local blade = Instance.new("Part")
	blade.Name = "Blade"
	if wpn.category == "Gauntlet" or wpn.category == "Claw" then
		blade.Size = Vector3.new(0.85, 0.85, wpn.bladeLength * 0.55)
	else
		blade.Size = Vector3.new(0.18, 0.34, wpn.bladeLength)
	end
	blade.Color = wpn.bladeColor
	blade.Material = if wpn.glowing then Enum.Material.Neon else Enum.Material.Metal
	blade.CanCollide = false
	blade.Massless = true
	blade.CFrame = handle.CFrame * CFrame.new(0, 0, -0.65 - blade.Size.Z * 0.5)
	blade.Parent = model

	local function weldParts(a: BasePart, b: BasePart, offset: CFrame)
		b.CFrame = a.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = a
		weld.Part1 = b
		weld.Parent = b
	end

	weldParts(handle, guard, CFrame.new(0, 0, -0.55))
	weldParts(handle, blade, CFrame.new(0, 0, -0.65 - blade.Size.Z * 0.5))

	-- Position nicely in player's Roblox avatar hand (R15 RightHand or R6 Right Arm)
	local handOffset = if hand.Name == "RightHand"
		then CFrame.new(0, -0.2, -0.4) * CFrame.Angles(math.rad(-10), 0, 0)
		else CFrame.new(0, -1.0, -0.45) * CFrame.Angles(math.rad(-10), 0, 0)

	handle.CFrame = hand.CFrame * handOffset
	local gripWeld = Instance.new("WeldConstraint")
	gripWeld.Part0 = hand
	gripWeld.Part1 = handle
	gripWeld.Parent = handle

	model.Parent = character
end

-- Update Armament Aura Highlight on player's own Roblox avatar
function PlayerDataService.updateAuraVisual(player: Player)
	local session = sessions[player]
	local character = player.Character
	if not session or not character then
		return
	end

	local hl = character:FindFirstChild("TarosAuraHighlight") :: Highlight?
	if session.auraActive then
		local palette = Pathways.getPalette(session.profile.pathway)
		if not hl then
			hl = Instance.new("Highlight")
			hl.Name = "TarosAuraHighlight"
			hl.DepthMode = Enum.HighlightDepthMode.Occluded
			hl.Parent = character
		end
		hl.FillColor = palette.primary
		hl.OutlineColor = palette.emissive
		hl.FillTransparency = 0.65
		hl.OutlineTransparency = 0.1
		hl.Enabled = true
	elseif hl then
		hl.Enabled = false
	end
end

function PlayerDataService.applyDerivedStats(player: Player, healDelta: boolean?)
	local session = sessions[player]
	if not session then
		return
	end
	local bonuses = SkillTree.computeBonuses(session.profile.unlockedSkills)
	local seqBonusHp = (10 - session.profile.sequence) * 6
	local seqBonusSp = (10 - session.profile.sequence) * 8

	local newMaxHp = CombatConfig.BASE_MAX_HP + bonuses.maxHpBonus + seqBonusHp
	local newMaxSpirit = CombatConfig.BASE_MAX_SPIRIT + bonuses.maxSpiritBonus + seqBonusSp
	session.maxStamina = CombatConfig.BASE_MAX_STAMINA
	session.maxSpirit = newMaxSpirit
	session.spirit = math.min(session.spirit, session.maxSpirit)

	local character = player.Character
	if character then
		local hum = character:FindFirstChildOfClass("Humanoid")
		if hum then
			local prevMax = hum.MaxHealth
			hum.MaxHealth = newMaxHp
			if healDelta and newMaxHp > prevMax then
				hum.Health = math.min(newMaxHp, hum.Health + (newMaxHp - prevMax))
			elseif hum.Health > newMaxHp then
				hum.Health = newMaxHp
			end
			local sprintMult = if session.sprinting then CombatConfig.SPRINT_SPEED_MULT else 1.0
			hum.WalkSpeed = CombatConfig.BASE_WALK_SPEED * bonuses.moveSpeedMult * sprintMult
		end
	end
end

function PlayerDataService.syncClient(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local hp = if hum then hum.Health else CombatConfig.BASE_MAX_HP
	local maxHp = if hum then hum.MaxHealth else CombatConfig.BASE_MAX_HP

	Remotes.getEvent("StateSync"):FireClient(player, {
		profile = session.profile,
		hp = math.floor(hp + 0.5),
		maxHp = math.floor(maxHp + 0.5),
		stamina = math.floor(session.stamina + 0.5),
		maxStamina = session.maxStamina,
		spirit = math.floor(session.spirit + 0.5),
		maxSpirit = session.maxSpirit,
		auraActive = session.auraActive,
		sprinting = session.sprinting,
		xpForNext = PlayerDataService.getXpForNextLevel(session.profile.level),
	})
end

function PlayerDataService.notify(player: Player, text: string, color: Color3?)
	Remotes.getEvent("ToastMessage"):FireClient(player, {
		text = text,
		color = color or Color3.fromRGB(245, 206, 98),
	})
end

function PlayerDataService.grantRewards(player: Player, xpGain: number, goldGain: number, matDrops: { [string]: number }?)
	local session = sessions[player]
	if not session then
		return
	end
	local bonuses = SkillTree.computeBonuses(session.profile.unlockedSkills)
	local finalGold = math.max(1, math.floor(goldGain * bonuses.goldMult + 0.5))

	session.profile.xp += xpGain
	session.profile.gold += finalGold
	session.dirty = true

	local leveledUp = false
	while session.profile.xp >= PlayerDataService.getXpForNextLevel(session.profile.level) do
		session.profile.xp -= PlayerDataService.getXpForNextLevel(session.profile.level)
		session.profile.level += 1
		session.profile.skillPoints += 1
		leveledUp = true
	end

	local dropParts: { string } = {}
	if matDrops then
		for matName, qty in pairs(matDrops) do
			session.profile.materials[matName] = (session.profile.materials[matName] or 0) + qty
			table.insert(dropParts, string.format("+%d %s", qty, matName))
		end
	end

	local rewardMsg = string.format("+%d XP · +%d Gold", xpGain, finalGold)
	if #dropParts > 0 then
		rewardMsg ..= " · " .. table.concat(dropParts, ", ")
	end
	PlayerDataService.notify(player, rewardMsg, Color3.fromRGB(130, 238, 162))

	if leveledUp then
		PlayerDataService.notify(
			player,
			string.format("LEVEL UP! Level %d (+1 Skill Point — press [K])", session.profile.level),
			Color3.fromRGB(255, 222, 92)
		)
	end

	PlayerDataService.applyDerivedStats(player, leveledUp)
	PlayerDataService.syncClient(player)
end

function PlayerDataService.loadPlayer(player: Player)
	local loaded: any = nil
	if dataStore then
		local ok, data = pcall(function()
			return (dataStore :: DataStore):GetAsync("player_" .. tostring(player.UserId))
		end)
		if ok then
			loaded = data
		end
	end

	local profile = sanitizeProfile(loaded)
	local session: RuntimeSession = {
		profile = profile,
		stamina = CombatConfig.BASE_MAX_STAMINA,
		maxStamina = CombatConfig.BASE_MAX_STAMINA,
		spirit = CombatConfig.BASE_MAX_SPIRIT,
		maxSpirit = CombatConfig.BASE_MAX_SPIRIT,
		auraActive = false,
		sprinting = false,
		comboStep = 0,
		lastSwingTime = 0,
		parryUntil = 0,
		parryCooldownUntil = 0,
		iframeUntil = 0,
		dodgeCooldownUntil = 0,
		dodgeCounterUntil = 0,
		skillCooldowns = {},
		dirty = false,
	}
	sessions[player] = session

	local function onCharacterAdded(character: Model)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
		task.defer(function()
			PlayerDataService.applyDerivedStats(player, false)
			hum.Health = hum.MaxHealth
			PlayerDataService.attachWeaponModel(player)
			PlayerDataService.updateAuraVisual(player)
			PlayerDataService.syncClient(player)
		end)
		hum.HealthChanged:Connect(function()
			PlayerDataService.syncClient(player)
		end)
	end

	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end

	PlayerDataService.syncClient(player)
end

function PlayerDataService.savePlayer(player: Player)
	local session = sessions[player]
	if not session or not dataStore then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local ok, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, session.profile)
	end)
	if ok then
		session.dirty = false
	else
		warn("[Taros] Save skipped/failed for", player.Name, err)
	end
end

function PlayerDataService.unloadPlayer(player: Player)
	PlayerDataService.savePlayer(player)
	sessions[player] = nil
end

function PlayerDataService.saveAll()
	for _, player in ipairs(Players:GetPlayers()) do
		PlayerDataService.savePlayer(player)
	end
end

return PlayerDataService
