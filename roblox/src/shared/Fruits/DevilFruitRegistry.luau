--!strict
-- Unified 112-Fruit Registry (+ 5 Second-Sea Previews), Weighted Gacha Roller & Stock Generator

local Types = require(script.Parent:WaitForChild("DevilFruitTypes"))
local BatchCU = require(script.Parent:WaitForChild("Fruits_Common_Uncommon"))
local BatchR = require(script.Parent:WaitForChild("Fruits_Rare"))
local BatchLM = require(script.Parent:WaitForChild("Fruits_Legendary_Mythical"))

local DevilFruitRegistry = {}

DevilFruitRegistry.Types = Types
DevilFruitRegistry.ALL = {} :: { Types.DevilFruitDef }
DevilFruitRegistry.PLAYABLE = {} :: { Types.DevilFruitDef }
DevilFruitRegistry.BY_ID = {} :: { [string]: Types.DevilFruitDef }
DevilFruitRegistry.BY_RARITY = {
	Common = {},
	Uncommon = {},
	Rare = {},
	Legendary = {},
	Mythical = {},
} :: { [string]: { Types.DevilFruitDef } }

local function ingest(batch: { Types.DevilFruitDef })
	for _, f in ipairs(batch) do
		table.insert(DevilFruitRegistry.ALL, f)
		DevilFruitRegistry.BY_ID[f.id] = f
		if not f.secondSeaPreviewOnly then
			table.insert(DevilFruitRegistry.PLAYABLE, f)
			table.insert(DevilFruitRegistry.BY_RARITY[f.rarity], f)
		end
	end
end

ingest(BatchCU)
ingest(BatchR)
ingest(BatchLM)

function DevilFruitRegistry.get(fruitId: string): Types.DevilFruitDef?
	return DevilFruitRegistry.BY_ID[fruitId]
end

-- Exact Lowered High-Tier Rarity Curve: Common 55.3%, Uncommon 27.0%, Rare 14.0%, Legendary 3.2%, Mythical 0.5%
function DevilFruitRegistry.rollGacha(): Types.DevilFruitDef
	local r = math.random() * 100
	local rarity: Types.FruitRarity
	if r < 0.5 then
		rarity = "Mythical"
	elseif r < 3.7 then
		rarity = "Legendary"
	elseif r < 17.7 then
		rarity = "Rare"
	elseif r < 44.7 then
		rarity = "Uncommon"
	else
		rarity = "Common"
	end
	local pool = DevilFruitRegistry.BY_RARITY[rarity]
	return pool[math.random(1, #pool)]
end

function DevilFruitRegistry.getGachaVeritCost(playerLevel: number): number
	return 25000 + playerLevel * 150
end

function DevilFruitRegistry.getM1RarityBonus(fruitId: string): number
	local f = DevilFruitRegistry.BY_ID[fruitId]
	if not f then return 0 end
	return Types.M1_RARITY_BONUS[f.rarity] or 0.35
end

return DevilFruitRegistry
