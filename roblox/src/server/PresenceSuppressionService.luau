--!strict
-- Same-Pathway Higher-Sequence Presence Suppression Service (135 studs)
-- Acyclic dependencies: requires DevArsenalConfig, SealedArtifactRegistry, and AllyService only.
-- Mutual Allies are 100% immune. Never locks Parry, Dash, or skills.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CooldownCalculator = require(Shared:WaitForChild("CooldownCalculator"))
local DevArsenalConfig = require(Shared:WaitForChild("DevArsenalConfig"))
local SealedArtifactRegistry = require(Shared:WaitForChild("SealedArtifactRegistry"))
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

local INACTIVE_STATE: SuppressionState = {
	active = false,
	gap = 0,
	speedPenalty = 0,
	postureRegenPenalty = 0,
	cooldownPenalty = 0,
	sourceName = nil,
}

function PresenceSuppressionService.computeSuppressionForPair(
	sourceSeq: number,
	targetSeq: number,
	samePathway: boolean,
	areMutualAllies: boolean,
	sourceIsSeq0Enabled: boolean,
	sourcePotencyMult: number?,
	targetResistMult: number?
): (boolean, number, number, number, number)
	if areMutualAllies then
		return false, 0, 0, 0, 0
	end
	if not sourceIsSeq0Enabled and not samePathway then
		return false, 0, 0, 0, 0
	end
	local gap = targetSeq - sourceSeq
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

	local tPath = targetSession.profile.activePathwayId
	local tSeq = tonumber(targetSession.profile.pathwaySequence)
	local effectiveTargetSeq = tSeq or 9
	local targetResistMult = SealedArtifactRegistry.getModifiers(targetSession.profile.activeArtifactId).suppressionResistMult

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
				if oHrp and (oHrp.Position - tHrp.Position).Magnitude <= PresenceSuppressionService.SUPPRESSION_RANGE then
					local oPath = oSession.profile.activePathwayId
					local oSeq = tonumber(oSession.profile.pathwaySequence)
					if oSeq ~= nil and oPath ~= nil then
						local isSeq0Dev = (oSeq == 0 or DevArsenalConfig.isDeveloperPathway(oPath))
						local sourceIsSeq0Enabled = isSeq0Dev and oSession.devFlags ~= nil and oSession.devFlags.seq0Suppression == true
						local samePathway = (tPath ~= nil and tSeq ~= nil and tPath == oPath)
						if samePathway or sourceIsSeq0Enabled then
							local sourcePotencyMult = SealedArtifactRegistry.getModifiers(oSession.profile.activeArtifactId).suppressionPotencyMult
							local active, gap, spdPen, posPen, cdPen = PresenceSuppressionService.computeSuppressionForPair(
								oSeq,
								effectiveTargetSeq,
								samePathway,
								false,
								sourceIsSeq0Enabled,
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
