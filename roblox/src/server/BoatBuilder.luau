--!strict
-- BoatBuilder (Checkpoint 4): delegates directly to Blender-free ProceduralShipBuilder
-- for all 14 bespoke niche vessels (EditableMesh pcall fallback + Motor6D kinetics +
-- GunnerSeats + 7 turret archetypes + non-glowing HullHpBillboard TextStrokeTransparency = 1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Islands = require(Shared:WaitForChild("Islands"))
local NavalVesselRegistry = require(Shared:WaitForChild("NavalVesselRegistry"))
local ProceduralShipBuilder = require(Shared:WaitForChild("ProceduralShipBuilder"))

local BoatBuilder = {}

function BoatBuilder.buildBoat(
	tier: Islands.BoatTier,
	spawnCFrame: CFrame,
	owner: Player?,
	maxHullHpOverride: number?
): Model
	local vessel = NavalVesselRegistry.get(tier.id)
	return ProceduralShipBuilder.buildShipModel(vessel, spawnCFrame, owner, maxHullHpOverride)
end

return BoatBuilder
