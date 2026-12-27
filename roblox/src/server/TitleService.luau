--!strict
-- Server-Authoritative Title Service:
--   * Passive event-driven unlocks across all 158 titles
--   * Replicates EquippedTitleText, EquippedTitleHex, EquippedTitleGradientHex, EquippedTitlePlainWhite as Player Attributes
--   * Enforces equipping/unequipping ONLY via Safe-Zone Title Specialist NPCs (#0 Tarot Sanctuary & #6 Wrecked Galley)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TitleRegistry = require(Shared:WaitForChild("TitleRegistry"))
local AdminRBACService = require(script.Parent:WaitForChild("AdminRBACService"))

export type TitleProfileSlice = {
	unlockedTitles: { [string]: boolean },
	equippedTitleId: string?,
	titlePlainWhite: boolean,
}

local TitleService = {}

-- Server-side AdminWhitelist (add creator UserIds here; unified with AdminRBACService)
TitleService.ADMIN_WHITELIST = {
	-- [12345678] = true,
}

local function isAuthorizedAdmin(player: Player): boolean
	return TitleService.ADMIN_WHITELIST[player.UserId] == true or AdminRBACService.isAdmin(player)
end

local function countUnlocked(unlocked: { [string]: boolean }): number
	local n = 0
	for _, v in pairs(unlocked) do
		if v then n += 1 end
	end
	return n
end

-- Sync server-authoritative Player Attributes for TextChatService & OverheadTitleGui
function TitleService.replicateEquippedAttributes(player: Player, slice: TitleProfileSlice)
	local titleId = slice.equippedTitleId
	local def = if titleId then TitleRegistry.get(titleId) else nil
	if def and slice.unlockedTitles[def.id] then
		player:SetAttribute("EquippedTitleText", def.name)
		player:SetAttribute("EquippedTitleHex", if slice.titlePlainWhite then "#FFFFFF" else def.hex)
		player:SetAttribute("EquippedTitleGradientHex", if slice.titlePlainWhite then "" else (def.gradientHex2 or ""))
		player:SetAttribute("EquippedTitlePlainWhite", slice.titlePlainWhite == true)
	else
		player:SetAttribute("EquippedTitleText", "")
		player:SetAttribute("EquippedTitleHex", "#FFFFFF")
		player:SetAttribute("EquippedTitleGradientHex", "")
		player:SetAttribute("EquippedTitlePlainWhite", false)
	end
end

-- Unlock a title once & fire the non-vocal slide-in banner
function TitleService.unlock(player: Player, slice: TitleProfileSlice, titleId: string): boolean
	local def = TitleRegistry.get(titleId)
	if not def then
		return false
	end
	if def.adminOnly and not isAuthorizedAdmin(player) then
		return false
	end
	if slice.unlockedTitles[titleId] then
		return false
	end

	slice.unlockedTitles[titleId] = true
	Remotes.getEvent("TitleUnlocked"):FireClient(player, {
		id = def.id,
		number = def.number,
		name = def.name,
		hex = def.hex,
		gradientHex2 = def.gradientHex2,
	})

	-- Check #105 Lord of the Tarot (50+ unique titles) and #145 Centurion of Titles (100+ unique titles)
	local unlockedTotal = countUnlocked(slice.unlockedTitles)
	if titleId ~= "t105" and unlockedTotal >= 50 then
		TitleService.unlock(player, slice, "t105")
	end
	if titleId ~= "t145" and unlockedTotal >= 100 then
		TitleService.unlock(player, slice, "t145")
	end

	return true
end

local RACE_TITLE_MAP: { [string]: string } = {
	Sanguine = "t107",
	Automaton = "t108",
	Mermen = "t109",
	Angelic = "t110",
	Elven = "t111",
	Devil = "t112",
	Giant = "t113",
}

local CODEX_MILESTONE_TITLES: { [string]: string } = {
	codex_25 = "t141",
	codex_50 = "t142",
	codex_75 = "t143",
	codex_100 = "t144",
}

function TitleService.checkFeatureUnlocks(player: Player, slice: TitleProfileSlice, ctx: {
	raceId: string?,
	triTagActive: boolean?,
	relicCount: number?,
	temperStars: number?,
	ownedShipsCount: number?,
	launchedArmedShip: boolean?,
	orderAction: string?,
	bountyAction: string?,
	dummyComboTotal: number?,
	clearedMercyShield: boolean?,
	codexMilestoneId: string?,
	herbsCollected: number?,
	stormSailed: boolean?,
})
	if typeof(ctx.raceId) == "string" and ctx.raceId ~= "" then
		TitleService.unlock(player, slice, "t106")
		local rt = RACE_TITLE_MAP[ctx.raceId]
		if rt then
			TitleService.unlock(player, slice, rt)
		end
	end
	if ctx.triTagActive then
		TitleService.unlock(player, slice, "t114")
	end
	if typeof(ctx.relicCount) == "number" then
		if ctx.relicCount >= 1 then TitleService.unlock(player, slice, "t115") end
		if ctx.relicCount >= 6 then TitleService.unlock(player, slice, "t116") end
		if ctx.relicCount >= 12 then TitleService.unlock(player, slice, "t117") end
	end
	if typeof(ctx.temperStars) == "number" then
		if ctx.temperStars >= 1 then TitleService.unlock(player, slice, "t118") end
		if ctx.temperStars >= 5 then TitleService.unlock(player, slice, "t119") end
	end
	if typeof(ctx.ownedShipsCount) == "number" then
		if ctx.ownedShipsCount >= 1 then TitleService.unlock(player, slice, "t121") end
		if ctx.ownedShipsCount >= 9 then TitleService.unlock(player, slice, "t128") end
		if ctx.ownedShipsCount >= 14 then TitleService.unlock(player, slice, "t129") end
	end
	if ctx.launchedArmedShip then
		TitleService.unlock(player, slice, "t122")
	end
	if ctx.orderAction == "CreateOrder" then
		TitleService.unlock(player, slice, "t133")
		TitleService.unlock(player, slice, "t134")
	elseif ctx.orderAction == "AcceptOrder" then
		TitleService.unlock(player, slice, "t134")
	elseif ctx.orderAction == "SetOrderColor" then
		TitleService.unlock(player, slice, "t135")
	end
	if ctx.bountyAction == "AcceptBounty" then
		TitleService.unlock(player, slice, "t136")
	elseif ctx.bountyAction == "CompleteBounty" then
		TitleService.unlock(player, slice, "t137")
	end
	if typeof(ctx.dummyComboTotal) == "number" and ctx.dummyComboTotal > 0 then
		TitleService.unlock(player, slice, "t138")
		if ctx.dummyComboTotal >= 10000 then
			TitleService.unlock(player, slice, "t139")
		end
	end
	if ctx.clearedMercyShield then
		TitleService.unlock(player, slice, "t140")
	end
	if typeof(ctx.codexMilestoneId) == "string" then
		local ct = CODEX_MILESTONE_TITLES[ctx.codexMilestoneId]
		if ct then
			TitleService.unlock(player, slice, ct)
		end
	end
	if typeof(ctx.herbsCollected) == "number" and ctx.herbsCollected >= 10 then
		TitleService.unlock(player, slice, "t157")
	end
	if ctx.stormSailed then
		TitleService.unlock(player, slice, "t158")
	end
end

-- Event hooks for automatic progression & economy unlocks
function TitleService.checkProgressionUnlocks(player: Player, slice: TitleProfileSlice, level: number, aura: number, verits: number, tarots: number)
	if level >= 200 then TitleService.unlock(player, slice, "t002") end
	if level >= 725 then TitleService.unlock(player, slice, "t003") end
	if level >= 1430 then TitleService.unlock(player, slice, "t004") end
	if level >= 1850 then TitleService.unlock(player, slice, "t005") end

	if aura >= 100000 then TitleService.unlock(player, slice, "t011") end
	if aura >= 500000 then TitleService.unlock(player, slice, "t012") end
	if aura >= 1000000 then TitleService.unlock(player, slice, "t013") end
	if aura >= 2500000 then TitleService.unlock(player, slice, "t014") end
	if aura >= 5000000 then TitleService.unlock(player, slice, "t015") end
	if aura >= 10000000 then TitleService.unlock(player, slice, "t016") end

	if verits >= 1000000 then TitleService.unlock(player, slice, "t064") end
	if verits >= 10000000 then TitleService.unlock(player, slice, "t065") end
	if verits >= 25000000 then TitleService.unlock(player, slice, "t066") end

	if tarots >= 1000 then TitleService.unlock(player, slice, "t067") end
	if tarots >= 10000 then TitleService.unlock(player, slice, "t068") end

	if isAuthorizedAdmin(player) then
		TitleService.unlock(player, slice, "t_admin_creator")
		TitleService.unlock(player, slice, "t_admin_seq0")
	end
end

-- Verify player is near one of the two Safe-Zone Title Specialist NPCs (#0 Tarot Sanctuary or #6 Wrecked Galley)
function TitleService.isNearTitleSpecialist(player: Player): boolean
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	local hub = Islands.getByIndex(0)
	local galley = Islands.getByIndex(6)
	if hub and (hrp.Position - (hub.center + Vector3.new(0, 3, -30))).Magnitude <= 35 then
		return true
	end
	if galley and (hrp.Position - (galley.center + Vector3.new(18, 3, galley.radius * 0.32))).Magnitude <= 35 then
		return true
	end
	return false
end

function TitleService.handleAction(player: Player, slice: TitleProfileSlice, payload: any): (boolean, string)
	if typeof(payload) ~= "table" then
		return false, "Invalid title request."
	end
	if not TitleService.isNearTitleSpecialist(player) then
		return false, "Visit the Title Specialist in #0 Tarot Sanctuary or #6 Wrecked Galley Safe Zone!"
	end

	if payload.action == "Equip" and typeof(payload.titleId) == "string" then
		local def = TitleRegistry.get(payload.titleId)
		if not def or not slice.unlockedTitles[def.id] then
			return false, "You have not unlocked this title yet."
		end
		slice.equippedTitleId = def.id
		TitleService.replicateEquippedAttributes(player, slice)
		return true, "Equipped Title: [" .. def.name .. "]"

	elseif payload.action == "Unequip" then
		slice.equippedTitleId = nil
		TitleService.replicateEquippedAttributes(player, slice)
		return true, "Unequipped overhead & chat title."

	elseif payload.action == "TogglePlainWhite" then
		slice.titlePlainWhite = not slice.titlePlainWhite
		TitleService.replicateEquippedAttributes(player, slice)
		return true, if slice.titlePlainWhite then "Title color set to Plain White." else "Title color restored to Custom/Gradient."
	end

	return false, "Unknown title action."
end

return TitleService
