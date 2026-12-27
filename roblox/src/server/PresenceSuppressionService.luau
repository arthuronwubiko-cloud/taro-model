--!strict
-- Same-Pathway Higher-Rank Presence Suppression Service (135 studs)
-- Acyclic dependencies: requires CooldownCalculator, DevArsenalConfig, BoundRelicRegistry, and AllyService only.
-- Mutual Allies are 100% immune. Never locks Parry, Dash, or skills.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local BoundRelicRegistry = require(Shared:WaitForChild("BoundRelicRegistry"))
local AllyService = require(script.Parent:WaitForChild("AllyService"))

export type SuppressionState = {
	active: boolean,
	gap: number,
	speedPenalty: number,
	postureRegenPenalty: number,
	cooldownPenalty: number,
	sourceName: string?,
}

local PresenceSuppressionService = {}

PresenceSuppressionService.SUPPRESSION_RANGE = 135
PresenceSuppressionService.GAP1_SPEED_PENALTY = 0.10
PresenceSuppressionService.GAP1_POSTURE_REGEN_PENALTY = 0.15
PresenceSuppressionService.GAP2_SPEED_PENALTY = 0.15
PresenceSuppressionService.GAP2_POSTURE_REGEN_PENALTY = 0.22

local SUPPRESSION_RANGE_SQ = 135 * 135

local INACTIVE_STATE: SuppressionState = {
	active = false,
	gap = 0,
	speedPenalty = 0,
	postureRegenPenalty = 0,
	cooldownPenalty = 0,
	sourceName = nil,
}

@native
local function toSimdVec(x: number, y: number, z: number): any
	if vector and type(vector.create) == "function" then
		return vector.create(x, y, z)
	end
	return Vector3.new(x, y, z)
end

@native
local function isWithinRange135(origin: any, targetPos: Vector3, rangeSq: number): boolean
	local ox = origin.x or origin.X or 0
	local oy = origin.y or origin.Y or 0
	local oz = origin.z or origin.Z or 0
	local dx = targetPos.X - ox
	local dy = targetPos.Y - oy
	local dz = targetPos.Z - oz
	return (dx * dx + dy * dy + dz * dz) <= rangeSq
end

function PresenceSuppressionService.computeSuppressionForPair(
	sourceRank: number,
	targetRank: number,
	samePathway: boolean,
	areMutualAllies: boolean,
	sourceIsRank0Enabled: boolean,
	sourcePotencyMult: number?,
	targetResistMult: number?
): (boolean, number, number, number, number)
	if areMutualAllies then
		return false, 0, 0, 0, 0
	end
	if not sourceIsRank0Enabled and not samePathway then
		return false, 0, 0, 0, 0
	end
	local gap = targetRank - sourceRank
	if gap < 1 then
		return false, 0, 0, 0, 0
	end

	local baseSpd = if gap >= 2
		then PresenceSuppressionService.GAP2_SPEED_PENALTY
		else PresenceSuppressionService.GAP1_SPEED_PENALTY
	local basePosture = if gap >= 2
		then PresenceSuppressionService.GAP2_POSTURE_REGEN_PENALTY
		else PresenceSuppressionService.GAP1_POSTURE_REGEN_PENALTY

	local potMult = math.max(0.5, tonumber(sourcePotencyMult) or 1.0)
	local resMult = math.clamp(tonumber(targetResistMult) or 1.0, 0.25, 1.5)
	local speedPenalty = math.clamp(baseSpd * potMult * resMult, 0, 0.28)
	local postureRegenPenalty = math.clamp(basePosture * potMult * resMult, 0, 0.40)
	local cooldownPenalty = CooldownCalculator.ComputeSuppressionCooldownPenalty(gap, potMult, resMult)

	return true, gap, speedPenalty, postureRegenPenalty, cooldownPenalty
end

@native
function PresenceSuppressionService.evaluateForPlayer(player: Player, sessionsByPlayer: { [Player]: any }): SuppressionState
	local targetSession = sessionsByPlayer[player]
	if not targetSession or not targetSession.profile then
		return INACTIVE_STATE
	end
	local tChar = player.Character
	local tHrp = tChar and tChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not tHrp then
		return INACTIVE_STATE
	end

	local tPos = tHrp.Position
	local tVec = toSimdVec(tPos.X, tPos.Y, tPos.Z)
	local range = PresenceSuppressionService.SUPPRESSION_RANGE
	local rangeSq = if range == 135 then SUPPRESSION_RANGE_SQ else range * range

	local tProfile = targetSession.profile :: any
	local tPath = tProfile.activePathwayId
	local tRank = tonumber(tProfile.pathwayRank)
	local effectiveTargetRank = tRank or 9
	local targetResistMult = BoundRelicRegistry.getModifiers(tProfile.activeRelicId).suppressionResistMult

	local bestState: SuppressionState = {
		active = false,
		gap = 0,
		speedPenalty = 0,
		postureRegenPenalty = 0,
		cooldownPenalty = 0,
		sourceName = nil,
	}

	for other, oSession in pairs(sessionsByPlayer) do
		if other ~= player and other.Parent and oSession and oSession.profile then
			if not AllyService.areAllies(player, other) then
				local oChar = other.Character
				local oHrp = oChar and oChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if oHrp and isWithinRange135(tVec, oHrp.Position, rangeSq) then
					local oProfile = oSession.profile :: any
					local oPath = oProfile.activePathwayId
					local oRank = tonumber(oProfile.pathwayRank)
					if oRank ~= nil and oPath ~= nil then
						local isRank0Dev = (oRank == 0 or DevArsenalConfig.isDeveloperPathway(oPath))
						local sourceIsRank0Enabled = isRank0Dev and oSession.devFlags ~= nil and oSession.devFlags.rank0Suppression == true
						local samePathway = (tPath ~= nil and tRank ~= nil and tPath == oPath)
						if samePathway or sourceIsRank0Enabled then
							local sourcePotencyMult = BoundRelicRegistry.getModifiers(oProfile.activeRelicId).suppressionPotencyMult
							local active, gap, spdPen, posPen, cdPen = PresenceSuppressionService.computeSuppressionForPair(
								oRank,
								effectiveTargetRank,
								samePathway,
								false,
								sourceIsRank0Enabled,
								sourcePotencyMult,
								targetResistMult
							)
							if active and (spdPen > bestState.speedPenalty or (spdPen == bestState.speedPenalty and gap > bestState.gap)) then
								bestState = {
									active = true,
									gap = gap,
									speedPenalty = spdPen,
									postureRegenPenalty = posPen,
									cooldownPenalty = cdPen,
									sourceName = other.Name,
								}
							end
						end
					end
				end
			end
		end
	end

	return bestState
end

return PresenceSuppressionService
