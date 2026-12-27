--!strict
-- Shared --!strict types for Checkpoint 4 Niche-Aesthetic Naval Architecture,
-- 14 Collector Vessels, 7 Turret Archetypes, 3 Free Tactical Ammo Modes,
-- Deterministic Sea Weather Cells, and Humanoid Naval Patrol Fleets.

export type VesselCategory = "Unarmed" | "Armed"

export type TurretArchetypeId =
	"GatlingRivet"
	| "OperaCulverin"
	| "SwivelCarbine"
	| "TwinAutocannon"
	| "TeslaRailLance"
	| "ArmillaryMortar"
	| "HarpoonBallista"

export type AmmoType = "Iron" | "Chain" | "Grape"

export type WeatherCellId =
	"Calm"
	| "GrandPortSquall"
	| "SaltFogVeil"
	| "StormChoirTempest"
	| "AstralMaelstrom"

export type FleetArchetype = "skiff" | "gunboat" | "ghost"

export type TurretMountSpec = {
	archetype: TurretArchetypeId,
	localOffset: Vector3,
	sideSign: number,
	variant: string?,
	yawArcDeg: number,
}

export type KineticRigSpec = {
	kind: string,
	rpm: number,
	axis: Vector3,
	amplitudeRad: number,
}

export type VesselDef = {
	id: string,
	order: number,
	name: string,
	seaId: number,
	category: VesselCategory,
	isArmed: boolean,
	veritPrice: number,
	tarotPrice: number,
	speed: number,
	nightSpeedBonus: number,
	stormSpeedBonus: number,
	rudderAgilityMult: number,
	maxHullHp: number,
	armorPct: number,
	oocRegenPctPerSec: number,
	seatCount: number,
	gunnerSeatCount: number,
	hullLength: number,
	hullBeam: number,
	hullStyle: string,
	hasSkyTrenchCrystal: boolean,
	hoverOffset: number,
	aggroRadiusMult: number,
	fogSightRadius: number,
	ramBonusPct: number,
	hasPhaseSlip: boolean,
	hullColor: Color3,
	trimColor: Color3,
	sailColor: Color3,
	accentColor: Color3,
	mastCount: number,
	turrets: { TurretMountSpec },
	kineticRigs: { KineticRigSpec },
	kineticFeatureDesc: string,
	desc: string,
}

export type TurretArchetypeDef = {
	id: TurretArchetypeId,
	name: string,
	baseDamage: number,
	cooldownSec: number,
	projectileSpeed: number,
	splashRadius: number,
	range: number,
	pelletCount: number,
	rudderStallSec: number,
	grapplePull: boolean,
	desc: string,
}

export type AmmoSpec = {
	id: AmmoType,
	name: string,
	hullDmgMult: number,
	crewDmgMult: number,
	rudderSlowPct: number,
	slowDurationSec: number,
	spreadDeg: number,
	pelletBonus: number,
	accentColor: Color3,
	desc: string,
}

export type WeatherCellDef = {
	id: WeatherCellId,
	displayName: string,
	swellMult: number,
	fogDensity: number,
	crosswindSpeed: number,
	lightningIntervalSec: number,
	stormLootBonus: number,
	ambientColor: Color3,
	foleyKey: string,
	desc: string,
}

export type WeatherSample = {
	cell: WeatherCellDef,
	crosswindVec: Vector3,
	inSafeHarbor: boolean,
	intensity: number,
}

local NavalTypes = {}

return NavalTypes
