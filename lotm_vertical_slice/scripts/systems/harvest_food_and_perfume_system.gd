class_name HarvestFoodAndPerfumeSystem
extends Node

## HarvestCraft-Inspired Culinary & Food Buff System + Subtle +5% NPC-Targeted Perfumes.
## - 6 classic kitchen utensils & 24 artisan meals/beverages across 4 tiers.
## - Restores HP, MP/Spirit, Stamina, reduces Fatigue, grants timed HP/MP Regen & attribute buffs.
## - Tracks Well-Fed Diversity streak for eating varied meals.
## - 6 craftable Perfumes granting an exact +5% (0.05) affinity / 1.05x trade yield + +5 Luck
##   ONLY for matching NPC groups (0.0 for non-matching NPCs — subtle, balanced, never OP).

signal food_consumed(food_id: String, result: Dictionary)
signal perfume_applied(perfume_id: String, perfume_data: Dictionary)
signal perfume_expired(perfume_id: String)
signal well_fed_diversity_changed(streak: int, unique_meals: Array)

const PERFUME_AFFINITY_BONUS: float = 0.05
const PERFUME_TRADE_YIELD_MULT: float = 1.05
const PERFUME_LUCK_BONUS: int = 5
const DEFAULT_PERFUME_DURATION_SEC: float = 600.0
const MAX_DIVERSITY_WINDOW: int = 8

## 6 Classic Kitchen Utensils
const KITCHEN_UTENSILS: Dictionary = {
	"skillet": {
		"id": "skillet",
		"name": "Cast-Iron Skillet",
		"description": "Heavy forged pan for searing meats, toasting bread, and pan-roasting.",
		"station_id": "cooking_hearth",
	},
	"cooking_pot": {
		"id": "cooking_pot",
		"name": "Copper Cooking Pot",
		"description": "Deep simmering vessel for chowders, stews, risottos, and hearty soups.",
		"station_id": "cooking_hearth",
	},
	"bakeware": {
		"id": "bakeware",
		"name": "Artisan Bakeware",
		"description": "Glazed stoneware baking tray for tarts, pies, brioche, and pastries.",
		"station_id": "cooking_hearth",
	},
	"juicer": {
		"id": "juicer",
		"name": "Brass Press Juicer",
		"description": "Hand-cranked fruit press for ciders, citrus teas, and nectar infusions.",
		"station_id": "cooking_hearth",
	},
	"cutting_board": {
		"id": "cutting_board",
		"name": "Oak Cutting Board",
		"description": "Seasoned hardwood prep board for salads, herb garnishes, and cold cuts.",
		"station_id": "cooking_hearth",
	},
	"mixing_bowl": {
		"id": "mixing_bowl",
		"name": "Glazed Mixing Bowl",
		"description": "Wide ceramic bowl for batters, compotes, creams, and pastry doughs.",
		"station_id": "cooking_hearth",
	},
}

## 24 HarvestCraft-Inspired Meals & Beverages across 4 Tiers
const FOOD_CATALOG: Dictionary = {
	# --- Tier 1: Snacks (6) ---
	"honey_glazed_toast": {
		"id": "honey_glazed_toast",
		"name": "Honey-Glazed Toast",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "skillet",
		"hp_restore": 22.0,
		"mp_restore": 12.0,
		"stamina_restore": 25.0,
		"fatigue_reduction": 10.0,
		"hunger_restore": 22.0,
		"hydration_restore": 4.0,
		"hp_regen_per_sec": 1.2,
		"mp_regen_per_sec": 0.6,
		"buff_duration_sec": 180.0,
		"stat_bonuses": {"endurance": 1},
		"ingredients": {"Wheat Flour": 1, "Wild Honey": 1},
	},
	"sunscorch_citrus_tea": {
		"id": "sunscorch_citrus_tea",
		"name": "Sunscorch Citrus Tea",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "juicer",
		"hp_restore": 14.0,
		"mp_restore": 30.0,
		"stamina_restore": 20.0,
		"fatigue_reduction": 16.0,
		"hunger_restore": 10.0,
		"hydration_restore": 34.0,
		"hp_regen_per_sec": 0.6,
		"mp_regen_per_sec": 1.8,
		"buff_duration_sec": 210.0,
		"stat_bonuses": {"wisdom": 2},
		"ingredients": {"Sunscorch Citrus": 1, "Moonlight Herb": 1},
	},
	"golden_apple_cider": {
		"id": "golden_apple_cider",
		"name": "Golden Apple Cider",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "juicer",
		"hp_restore": 18.0,
		"mp_restore": 22.0,
		"stamina_restore": 28.0,
		"fatigue_reduction": 15.0,
		"hunger_restore": 14.0,
		"hydration_restore": 36.0,
		"hp_regen_per_sec": 1.0,
		"mp_regen_per_sec": 1.2,
		"buff_duration_sec": 210.0,
		"stat_bonuses": {"agility": 1, "luck": 1},
		"ingredients": {"Orchard Apple": 2, "Wild Honey": 1},
	},
	"herb_butter_flatbread": {
		"id": "herb_butter_flatbread",
		"name": "Herb Butter Flatbread",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "skillet",
		"hp_restore": 24.0,
		"mp_restore": 10.0,
		"stamina_restore": 26.0,
		"fatigue_reduction": 12.0,
		"hunger_restore": 26.0,
		"hydration_restore": 4.0,
		"hp_regen_per_sec": 1.4,
		"mp_regen_per_sec": 0.5,
		"buff_duration_sec": 180.0,
		"stat_bonuses": {"vitality": 1},
		"ingredients": {"Wheat Flour": 1, "Moonlight Herb": 1},
	},
	"crisp_orchard_salad": {
		"id": "crisp_orchard_salad",
		"name": "Crisp Orchard Salad",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "cutting_board",
		"hp_restore": 20.0,
		"mp_restore": 18.0,
		"stamina_restore": 24.0,
		"fatigue_reduction": 14.0,
		"hunger_restore": 20.0,
		"hydration_restore": 18.0,
		"hp_regen_per_sec": 1.1,
		"mp_regen_per_sec": 1.0,
		"buff_duration_sec": 180.0,
		"stat_bonuses": {"perception": 2},
		"ingredients": {"Orchard Apple": 1, "Wild Herbs": 2},
	},
	"spiced_berry_compote": {
		"id": "spiced_berry_compote",
		"name": "Spiced Berry Compote",
		"tier": "Snacks",
		"tier_rank": 1,
		"utensil": "mixing_bowl",
		"hp_restore": 18.0,
		"mp_restore": 24.0,
		"stamina_restore": 22.0,
		"fatigue_reduction": 13.0,
		"hunger_restore": 18.0,
		"hydration_restore": 16.0,
		"hp_regen_per_sec": 0.9,
		"mp_regen_per_sec": 1.4,
		"buff_duration_sec": 200.0,
		"stat_bonuses": {"wisdom": 1, "endurance": 1},
		"ingredients": {"Dawnspire Berries": 2, "Wild Honey": 1},
	},

	# --- Tier 2: Hearty Meals (6) ---
	"spiced_shepherds_pie": {
		"id": "spiced_shepherds_pie",
		"name": "Spiced Shepherd's Pie",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "bakeware",
		"hp_restore": 48.0,
		"mp_restore": 20.0,
		"stamina_restore": 42.0,
		"fatigue_reduction": 24.0,
		"hunger_restore": 48.0,
		"hydration_restore": 10.0,
		"hp_regen_per_sec": 2.4,
		"mp_regen_per_sec": 0.9,
		"buff_duration_sec": 300.0,
		"stat_bonuses": {"vitality": 3, "endurance": 2},
		"ingredients": {"Raw Prime Meat": 1, "Root Potato": 2, "Wild Herbs": 1},
	},
	"smoked_harbor_chowder": {
		"id": "smoked_harbor_chowder",
		"name": "Smoked Harbor Chowder",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "cooking_pot",
		"hp_restore": 44.0,
		"mp_restore": 28.0,
		"stamina_restore": 38.0,
		"fatigue_reduction": 26.0,
		"hunger_restore": 44.0,
		"hydration_restore": 26.0,
		"hp_regen_per_sec": 2.2,
		"mp_regen_per_sec": 1.5,
		"buff_duration_sec": 300.0,
		"stat_bonuses": {"endurance": 3, "wisdom": 2},
		"ingredients": {"Harbor Salmon": 1, "Root Potato": 1, "Fresh Cream": 1},
	},
	"spiced_pumpkin_soup": {
		"id": "spiced_pumpkin_soup",
		"name": "Spiced Pumpkin Soup",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "cooking_pot",
		"hp_restore": 40.0,
		"mp_restore": 34.0,
		"stamina_restore": 35.0,
		"fatigue_reduction": 25.0,
		"hunger_restore": 40.0,
		"hydration_restore": 28.0,
		"hp_regen_per_sec": 2.0,
		"mp_regen_per_sec": 1.8,
		"buff_duration_sec": 300.0,
		"stat_bonuses": {"vitality": 2, "wisdom": 3},
		"ingredients": {"Harvest Pumpkin": 1, "Fresh Cream": 1, "Wild Herbs": 1},
	},
	"creamy_garlic_pasta": {
		"id": "creamy_garlic_pasta",
		"name": "Creamy Garlic Pasta",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "cooking_pot",
		"hp_restore": 46.0,
		"mp_restore": 24.0,
		"stamina_restore": 46.0,
		"fatigue_reduction": 22.0,
		"hunger_restore": 46.0,
		"hydration_restore": 12.0,
		"hp_regen_per_sec": 2.3,
		"mp_regen_per_sec": 1.1,
		"buff_duration_sec": 300.0,
		"stat_bonuses": {"strength": 2, "endurance": 3},
		"ingredients": {"Wheat Flour": 2, "Fresh Cream": 1, "Wild Garlic": 1},
	},
	"herb_crusted_salmon": {
		"id": "herb_crusted_salmon",
		"name": "Herb-Crusted Salmon",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "skillet",
		"hp_restore": 42.0,
		"mp_restore": 32.0,
		"stamina_restore": 40.0,
		"fatigue_reduction": 24.0,
		"hunger_restore": 42.0,
		"hydration_restore": 14.0,
		"hp_regen_per_sec": 2.1,
		"mp_regen_per_sec": 1.6,
		"buff_duration_sec": 320.0,
		"stat_bonuses": {"agility": 2, "perception": 2, "wisdom": 1},
		"ingredients": {"Harbor Salmon": 1, "Moonlight Herb": 1, "Sunscorch Citrus": 1},
	},
	"ironspire_beef_stew": {
		"id": "ironspire_beef_stew",
		"name": "Ironspire Beef Stew",
		"tier": "Hearty Meals",
		"tier_rank": 2,
		"utensil": "cooking_pot",
		"hp_restore": 52.0,
		"mp_restore": 18.0,
		"stamina_restore": 44.0,
		"fatigue_reduction": 28.0,
		"hunger_restore": 50.0,
		"hydration_restore": 22.0,
		"hp_regen_per_sec": 2.6,
		"mp_regen_per_sec": 0.8,
		"buff_duration_sec": 320.0,
		"stat_bonuses": {"strength": 3, "vitality": 2},
		"ingredients": {"Raw Prime Meat": 2, "Root Potato": 1, "Wild Garlic": 1},
	},

	# --- Tier 3: Artisan Pastries (6) ---
	"dawnspire_berry_tart": {
		"id": "dawnspire_berry_tart",
		"name": "Dawnspire Berry Tart",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "bakeware",
		"hp_restore": 38.0,
		"mp_restore": 48.0,
		"stamina_restore": 44.0,
		"fatigue_reduction": 30.0,
		"hunger_restore": 36.0,
		"hydration_restore": 14.0,
		"hp_regen_per_sec": 2.0,
		"mp_regen_per_sec": 2.6,
		"buff_duration_sec": 360.0,
		"stat_bonuses": {"intelligence": 3, "wisdom": 3},
		"ingredients": {"Wheat Flour": 1, "Dawnspire Berries": 2, "Fresh Cream": 1},
	},
	"cinnamon_brioche": {
		"id": "cinnamon_brioche",
		"name": "Cinnamon Brioche",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "bakeware",
		"hp_restore": 42.0,
		"mp_restore": 40.0,
		"stamina_restore": 48.0,
		"fatigue_reduction": 32.0,
		"hunger_restore": 40.0,
		"hydration_restore": 10.0,
		"hp_regen_per_sec": 2.3,
		"mp_regen_per_sec": 2.1,
		"buff_duration_sec": 360.0,
		"stat_bonuses": {"endurance": 3, "vitality": 2, "luck": 2},
		"ingredients": {"Wheat Flour": 2, "Wild Honey": 1, "Fresh Cream": 1},
	},
	"caramel_pear_galette": {
		"id": "caramel_pear_galette",
		"name": "Caramel Pear Galette",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "bakeware",
		"hp_restore": 40.0,
		"mp_restore": 44.0,
		"stamina_restore": 42.0,
		"fatigue_reduction": 28.0,
		"hunger_restore": 38.0,
		"hydration_restore": 16.0,
		"hp_regen_per_sec": 2.1,
		"mp_regen_per_sec": 2.4,
		"buff_duration_sec": 360.0,
		"stat_bonuses": {"agility": 2, "wisdom": 3},
		"ingredients": {"Wheat Flour": 1, "Orchard Apple": 2, "Wild Honey": 1},
	},
	"honey_almond_croissant": {
		"id": "honey_almond_croissant",
		"name": "Honey Almond Croissant",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "mixing_bowl",
		"hp_restore": 36.0,
		"mp_restore": 42.0,
		"stamina_restore": 50.0,
		"fatigue_reduction": 30.0,
		"hunger_restore": 38.0,
		"hydration_restore": 10.0,
		"hp_regen_per_sec": 2.0,
		"mp_regen_per_sec": 2.2,
		"buff_duration_sec": 360.0,
		"stat_bonuses": {"agility": 3, "perception": 2},
		"ingredients": {"Wheat Flour": 2, "Wild Honey": 2},
	},
	"velvet_cocoa_torte": {
		"id": "velvet_cocoa_torte",
		"name": "Velvet Cocoa Torte",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "mixing_bowl",
		"hp_restore": 44.0,
		"mp_restore": 52.0,
		"stamina_restore": 40.0,
		"fatigue_reduction": 34.0,
		"hunger_restore": 36.0,
		"hydration_restore": 12.0,
		"hp_regen_per_sec": 2.2,
		"mp_regen_per_sec": 2.8,
		"buff_duration_sec": 390.0,
		"stat_bonuses": {"intelligence": 4, "wisdom": 2},
		"ingredients": {"Wheat Flour": 1, "Fresh Cream": 2, "Wild Honey": 1},
	},
	"saffron_fig_strudel": {
		"id": "saffron_fig_strudel",
		"name": "Saffron Fig Strudel",
		"tier": "Artisan Pastries",
		"tier_rank": 3,
		"utensil": "bakeware",
		"hp_restore": 40.0,
		"mp_restore": 46.0,
		"stamina_restore": 44.0,
		"fatigue_reduction": 30.0,
		"hunger_restore": 38.0,
		"hydration_restore": 12.0,
		"hp_regen_per_sec": 2.1,
		"mp_regen_per_sec": 2.5,
		"buff_duration_sec": 390.0,
		"stat_bonuses": {"luck": 3, "wisdom": 3},
		"ingredients": {"Wheat Flour": 1, "Dawnspire Berries": 1, "Saffron Threads": 1},
	},

	# --- Tier 4: Gourmet Banquets (6) ---
	"truffle_mushroom_risotto": {
		"id": "truffle_mushroom_risotto",
		"name": "Truffle Mushroom Risotto",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "cooking_pot",
		"hp_restore": 72.0,
		"mp_restore": 64.0,
		"stamina_restore": 65.0,
		"fatigue_reduction": 42.0,
		"hunger_restore": 68.0,
		"hydration_restore": 24.0,
		"hp_regen_per_sec": 3.6,
		"mp_regen_per_sec": 3.2,
		"buff_duration_sec": 480.0,
		"stat_bonuses": {"vitality": 4, "wisdom": 4, "intelligence": 3},
		"ingredients": {"Forest Truffle": 2, "Fresh Cream": 1, "Wild Garlic": 1},
	},
	"sovereign_roast_platter": {
		"id": "sovereign_roast_platter",
		"name": "Sovereign Roast Platter",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "skillet",
		"hp_restore": 88.0,
		"mp_restore": 46.0,
		"stamina_restore": 75.0,
		"fatigue_reduction": 46.0,
		"hunger_restore": 80.0,
		"hydration_restore": 18.0,
		"hp_regen_per_sec": 4.2,
		"mp_regen_per_sec": 2.2,
		"buff_duration_sec": 540.0,
		"stat_bonuses": {"strength": 5, "vitality": 5, "endurance": 4},
		"ingredients": {"Raw Prime Meat": 3, "Forest Truffle": 1, "Wild Herbs": 2},
	},
	"gilded_venison_wellington": {
		"id": "gilded_venison_wellington",
		"name": "Gilded Venison Wellington",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "bakeware",
		"hp_restore": 82.0,
		"mp_restore": 52.0,
		"stamina_restore": 70.0,
		"fatigue_reduction": 44.0,
		"hunger_restore": 76.0,
		"hydration_restore": 16.0,
		"hp_regen_per_sec": 3.9,
		"mp_regen_per_sec": 2.6,
		"buff_duration_sec": 540.0,
		"stat_bonuses": {"strength": 4, "endurance": 4, "perception": 3},
		"ingredients": {"Raw Prime Meat": 2, "Wheat Flour": 2, "Forest Truffle": 1},
	},
	"astral_saffron_paella": {
		"id": "astral_saffron_paella",
		"name": "Astral Saffron Paella",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "skillet",
		"hp_restore": 76.0,
		"mp_restore": 68.0,
		"stamina_restore": 68.0,
		"fatigue_reduction": 45.0,
		"hunger_restore": 72.0,
		"hydration_restore": 22.0,
		"hp_regen_per_sec": 3.5,
		"mp_regen_per_sec": 3.4,
		"buff_duration_sec": 540.0,
		"stat_bonuses": {"agility": 4, "wisdom": 4, "luck": 4},
		"ingredients": {"Harbor Salmon": 2, "Saffron Threads": 2, "Sunscorch Citrus": 1},
	},
	"imperial_seafood_bouillabaisse": {
		"id": "imperial_seafood_bouillabaisse",
		"name": "Imperial Seafood Bouillabaisse",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "cooking_pot",
		"hp_restore": 78.0,
		"mp_restore": 70.0,
		"stamina_restore": 66.0,
		"fatigue_reduction": 48.0,
		"hunger_restore": 70.0,
		"hydration_restore": 36.0,
		"hp_regen_per_sec": 3.8,
		"mp_regen_per_sec": 3.5,
		"buff_duration_sec": 540.0,
		"stat_bonuses": {"vitality": 4, "endurance": 4, "wisdom": 4},
		"ingredients": {"Harbor Salmon": 2, "Saffron Threads": 1, "Wild Garlic": 2},
	},
	"celestial_honey_ambrosia": {
		"id": "celestial_honey_ambrosia",
		"name": "Celestial Honey Ambrosia",
		"tier": "Gourmet Banquets",
		"tier_rank": 4,
		"utensil": "juicer",
		"hp_restore": 68.0,
		"mp_restore": 86.0,
		"stamina_restore": 72.0,
		"fatigue_reduction": 50.0,
		"hunger_restore": 52.0,
		"hydration_restore": 50.0,
		"hp_regen_per_sec": 3.4,
		"mp_regen_per_sec": 4.4,
		"buff_duration_sec": 540.0,
		"stat_bonuses": {"intelligence": 5, "wisdom": 5, "luck": 3},
		"ingredients": {"Wild Honey": 3, "Dawnspire Berries": 2, "Moonlight Herb": 2},
	},
}

## 6 Subtle +5% NPC-Targeted Perfumes
## Exact spec: +5% (0.05) affinity / 1.05x trade yield + +5 Luck ONLY for matching NPC group,
## and 0.0 / 1.0x / 0 for non-matching NPCs.
const PERFUME_CATALOG: Dictionary = {
	"amber_cedar_cologne": {
		"id": "amber_cedar_cologne",
		"name": "Amber Cedar Cologne",
		"scent_notes": "Warm hearth-amber, smoked cedarwood, and ironwood resin.",
		"target_group_label": "Blacksmiths, Forgemasters, Guildmasters & Watchmen",
		"target_npc_ids": ["npc_forgemaster", "npc_guildmaster_voss", "npc_bjorn"],
		"target_roles": ["blacksmith", "forgemaster", "guildmaster", "watchman"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
	"velvet_rose_elixir": {
		"id": "velvet_rose_elixir",
		"name": "Velvet Rose Elixir",
		"scent_notes": "Damask rose petals, moonlight iris, and parchment musk.",
		"target_group_label": "Nobles, Oracles, Archivists & Academy Scholars",
		"target_npc_ids": ["npc_archivist", "npc_oracle", "npc_prof_rowan", "npc_student_sera"],
		"target_roles": ["enchanter", "arcanist", "noble", "oracle", "archivist", "scholar", "faculty"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
	"sea_salt_bergamot": {
		"id": "sea_salt_bergamot",
		"name": "Sea Salt Bergamot",
		"scent_notes": "Crisp coastal brine, sun-ripened bergamot rind, and driftwood.",
		"target_group_label": "Captains, Sailors, Harbor Traders & Carpenters",
		"target_npc_ids": ["npc_captain", "npc_rell", "npc_isolde", "npc_elena_cross"],
		"target_roles": ["carpenter", "shipwright", "captain", "sailor", "harbor_trader"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
	"spiced_saffron_musk": {
		"id": "spiced_saffron_musk",
		"name": "Spiced Saffron Musk",
		"scent_notes": "Golden saffron threads, cardamom bark, and caravan myrrh.",
		"target_group_label": "Merchants, Nomads, Alchemists, Tailors & Receptionists",
		"target_npc_ids": ["npc_tariq", "npc_guild_receptionist"],
		"target_roles": ["alchemist", "tailor", "merchant", "nomad", "receptionist"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
	"brass_ozone_tincture": {
		"id": "brass_ozone_tincture",
		"name": "Brass Ozone Tincture",
		"scent_notes": "Crisp storm-ozone, polished brass oil, and crushed quartz.",
		"target_group_label": "Tinkertown Machinists, Clocksmiths, Inventors & Masons",
		"target_npc_ids": ["npc_orin", "npc_tilda", "npc_vane"],
		"target_roles": ["mason", "machinist", "clocksmith", "inventor", "engineer"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
	"whisperwood_pine_mist": {
		"id": "whisperwood_pine_mist",
		"name": "Whisperwood Pine Mist",
		"scent_notes": "Crushed evergreen needles, mossy dew, and wild juniper.",
		"target_group_label": "Rangers, Scouts & Academy Duelists",
		"target_npc_ids": ["npc_sylva", "npc_student_kaelen", "npc_cloister_duelist"],
		"target_roles": ["ranger", "scout", "duelist"],
		"affinity_bonus": PERFUME_AFFINITY_BONUS,
		"trade_yield_mult": PERFUME_TRADE_YIELD_MULT,
		"luck_bonus": PERFUME_LUCK_BONUS,
		"duration_sec": DEFAULT_PERFUME_DURATION_SEC,
	},
}

# Active food buff & fatigue state
var fatigue: float = 0.0 # 0.0 (rested) to 100.0 (exhausted)
var active_food_id: String = ""
var active_food_remaining_sec: float = 0.0
var active_hp_regen_per_sec: float = 0.0
var active_mp_regen_per_sec: float = 0.0
var active_food_stat_bonuses: Dictionary = {}

# Well-Fed Diversity tracking (sliding window of recent meal IDs)
var recent_meals_history: Array[String] = []
var well_fed_diversity_streak: int = 0

# Active perfume state
var active_perfume_id: String = ""
var active_perfume_remaining_sec: float = 0.0

# Optional bound progression/combat refs for automatic _process regen
var progression_ref: Node = null
var combat_ref: Node = null


func bind_systems(p_progression: Node = null, p_combat: Node = null) -> void:
	if p_progression != null:
		progression_ref = p_progression
	if p_combat != null:
		combat_ref = p_combat


func get_utensil_ids() -> Array[String]:
	var out: Array[String] = []
	for k in KITCHEN_UTENSILS.keys():
		out.append(String(k))
	return out


func get_food_ids() -> Array[String]:
	var out: Array[String] = []
	for k in FOOD_CATALOG.keys():
		out.append(String(k))
	return out


func get_foods_by_tier(tier_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in FOOD_CATALOG.keys():
		var f: Dictionary = FOOD_CATALOG[k] as Dictionary
		if String(f.get("tier", "")) == tier_name:
			out.append(f.duplicate(true))
	return out


func get_food_spec(food_id: String) -> Dictionary:
	var key: String = food_id.strip_edges().to_lower()
	if FOOD_CATALOG.has(key):
		return (FOOD_CATALOG[key] as Dictionary).duplicate(true)
	for k in FOOD_CATALOG.keys():
		var f: Dictionary = FOOD_CATALOG[k] as Dictionary
		if String(f.get("name", "")).to_lower() == key:
			return f.duplicate(true)
	return {}


func get_perfume_ids() -> Array[String]:
	var out: Array[String] = []
	for k in PERFUME_CATALOG.keys():
		out.append(String(k))
	return out


func get_perfume_spec(perfume_id: String) -> Dictionary:
	var key: String = perfume_id.strip_edges().to_lower()
	if PERFUME_CATALOG.has(key):
		return (PERFUME_CATALOG[key] as Dictionary).duplicate(true)
	for k in PERFUME_CATALOG.keys():
		var p: Dictionary = PERFUME_CATALOG[k] as Dictionary
		if String(p.get("name", "")).to_lower() == key:
			return p.duplicate(true)
	return {}


# ---------------------------------------------------------------------------
# Fatigue & Food Consumption
# ---------------------------------------------------------------------------

func add_fatigue(amount: float) -> float:
	fatigue = clampf(fatigue + maxf(0.0, amount), 0.0, 100.0)
	return fatigue


func reduce_fatigue(amount: float) -> float:
	fatigue = clampf(fatigue - maxf(0.0, amount), 0.0, 100.0)
	return fatigue


func get_fatigue_pct() -> float:
	return clampf(fatigue, 0.0, 100.0)


func eat_food(food_id: String, progression: Node = null, combat: Node = null) -> Dictionary:
	var spec: Dictionary = get_food_spec(food_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown food: %s" % food_id}

	var prog: Node = progression if progression != null else progression_ref
	var cmb: Node = combat if combat != null else combat_ref

	var fid: String = String(spec["id"])
	var hp_gain: float = float(spec.get("hp_restore", 0.0))
	var mp_gain: float = float(spec.get("mp_restore", 0.0))
	var stam_gain: float = float(spec.get("stamina_restore", 0.0))
	var fat_red: float = float(spec.get("fatigue_reduction", 0.0))

	# Update Well-Fed Diversity streak
	recent_meals_history.append(fid)
	while recent_meals_history.size() > MAX_DIVERSITY_WINDOW:
		recent_meals_history.pop_front()
	var unique_meals: Array[String] = []
	for m in recent_meals_history:
		if not unique_meals.has(m):
			unique_meals.append(m)
	well_fed_diversity_streak = unique_meals.size()

	# Diversity bonus scales gently with varied meals (every unique meal beyond 1 adds +10% regen)
	var diversity_mult: float = 1.0 + float(maxi(0, well_fed_diversity_streak - 1)) * 0.10

	# Apply immediate restorations
	if prog != null:
		if "hp" in prog and "max_hp" in prog:
			prog.set("hp", minf(float(prog.get("max_hp")), float(prog.get("hp")) + hp_gain))
		if "spirituality" in prog and "max_spirituality" in prog:
			prog.set("spirituality", minf(float(prog.get("max_spirituality")), float(prog.get("spirituality")) + mp_gain))
		if "stamina" in prog and "max_stamina" in prog:
			prog.set("stamina", minf(float(prog.get("max_stamina")), float(prog.get("stamina")) + stam_gain))
		if prog.has_signal("stats_changed"):
			prog.emit_signal("stats_changed")

	if cmb != null:
		if "hunger" in cmb:
			cmb.set("hunger", minf(100.0, float(cmb.get("hunger")) + float(spec.get("hunger_restore", 20.0))))
		if "hydration" in cmb:
			cmb.set("hydration", minf(100.0, float(cmb.get("hydration")) + float(spec.get("hydration_restore", 10.0))))

	reduce_fatigue(fat_red)

	# Apply timed regen + attribute food buffs
	active_food_id = fid
	active_food_remaining_sec = float(spec.get("buff_duration_sec", 240.0))
	active_hp_regen_per_sec = snappedf(float(spec.get("hp_regen_per_sec", 1.0)) * diversity_mult, 0.05)
	active_mp_regen_per_sec = snappedf(float(spec.get("mp_regen_per_sec", 0.5)) * diversity_mult, 0.05)

	var bonuses: Dictionary = {}
	var raw_bonuses: Dictionary = spec.get("stat_bonuses", {}) as Dictionary
	for stat_k in raw_bonuses.keys():
		bonuses[String(stat_k)] = int(raw_bonuses[stat_k])
	# Well-Fed Diversity milestone (>= 3 distinct meals adds +1 VIT and +1 END per 3 unique meals)
	if well_fed_diversity_streak >= 3:
		var div_bonus: int = well_fed_diversity_streak / 3
		bonuses["vitality"] = int(bonuses.get("vitality", 0)) + div_bonus
		bonuses["endurance"] = int(bonuses.get("endurance", 0)) + div_bonus
	active_food_stat_bonuses = bonuses

	var result := {
		"ok": true,
		"food_id": fid,
		"food_name": String(spec["name"]),
		"tier": String(spec["tier"]),
		"utensil": String(spec["utensil"]),
		"hp_restored": hp_gain,
		"mp_restored": mp_gain,
		"stamina_restored": stam_gain,
		"fatigue_reduced": fat_red,
		"fatigue_remaining": fatigue,
		"hp_regen_per_sec": active_hp_regen_per_sec,
		"mp_regen_per_sec": active_mp_regen_per_sec,
		"buff_duration_sec": active_food_remaining_sec,
		"stat_bonuses": active_food_stat_bonuses.duplicate(true),
		"well_fed_diversity_streak": well_fed_diversity_streak,
	}
	food_consumed.emit(fid, result)
	well_fed_diversity_changed.emit(well_fed_diversity_streak, unique_meals)
	return result


func get_active_food_stat_bonuses() -> Dictionary:
	if active_food_remaining_sec <= 0.0 or active_food_id.is_empty():
		return {}
	return active_food_stat_bonuses.duplicate(true)


func get_active_hp_regen() -> float:
	if active_food_remaining_sec <= 0.0:
		return 0.5 # Base resting regen
	return 0.5 + active_hp_regen_per_sec


func get_active_mp_regen() -> float:
	if active_food_remaining_sec <= 0.0:
		return 0.8 # Base resting spirit regen
	return 0.8 + active_mp_regen_per_sec


func get_vital_state_label() -> String:
	if fatigue >= 75.0:
		return "Fatigued"
	if active_food_remaining_sec > 0.0 and well_fed_diversity_streak >= 3:
		return "Well-Fed (x%d)" % well_fed_diversity_streak
	if active_food_remaining_sec > 0.0:
		return "Well-Fed"
	if not active_perfume_id.is_empty() and active_perfume_remaining_sec > 0.0:
		return "Charmed"
	return "Normal"


# ---------------------------------------------------------------------------
# Subtle +5% NPC-Targeted Perfume System
# ---------------------------------------------------------------------------

func apply_perfume(perfume_id: String, duration_sec: float = DEFAULT_PERFUME_DURATION_SEC) -> Dictionary:
	var spec: Dictionary = get_perfume_spec(perfume_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown perfume: %s" % perfume_id}
	var pid: String = String(spec["id"])
	active_perfume_id = pid
	active_perfume_remaining_sec = maxf(1.0, duration_sec)
	var out: Dictionary = spec.duplicate(true)
	out["ok"] = true
	out["remaining_sec"] = active_perfume_remaining_sec
	perfume_applied.emit(pid, out)
	return out


func clear_perfume() -> void:
	var old_id: String = active_perfume_id
	active_perfume_id = ""
	active_perfume_remaining_sec = 0.0
	if not old_id.is_empty():
		perfume_expired.emit(old_id)


func get_active_perfume() -> Dictionary:
	if active_perfume_id.is_empty() or active_perfume_remaining_sec <= 0.0:
		return {}
	var spec: Dictionary = get_perfume_spec(active_perfume_id)
	if spec.is_empty():
		return {}
	spec["remaining_sec"] = active_perfume_remaining_sec
	return spec


func is_perfume_matching_npc(npc_id: String, npc_role: String = "") -> bool:
	if active_perfume_id.is_empty() or active_perfume_remaining_sec <= 0.0:
		return false
	var spec: Dictionary = PERFUME_CATALOG.get(active_perfume_id, {}) as Dictionary
	if spec.is_empty():
		return false
	var nid: String = npc_id.strip_edges().to_lower()
	var nrole: String = npc_role.strip_edges().to_lower()

	var target_ids: Array = spec.get("target_npc_ids", []) as Array
	if not nid.is_empty():
		for tid in target_ids:
			if String(tid).to_lower() == nid:
				return true

	var target_roles: Array = spec.get("target_roles", []) as Array
	if not nrole.is_empty():
		for trole in target_roles:
			if String(trole).to_lower() == nrole:
				return true
	return false


func get_npc_affinity_bonus(npc_id: String, npc_role: String = "") -> float:
	if is_perfume_matching_npc(npc_id, npc_role):
		return PERFUME_AFFINITY_BONUS
	return 0.0


func get_trade_yield_multiplier(npc_id: String, npc_role: String = "") -> float:
	if is_perfume_matching_npc(npc_id, npc_role):
		return PERFUME_TRADE_YIELD_MULT
	return 1.0


func get_perfume_luck_bonus(npc_id: String = "", npc_role: String = "") -> int:
	if active_perfume_id.is_empty() or active_perfume_remaining_sec <= 0.0:
		return 0
	if npc_id.strip_edges().is_empty() and npc_role.strip_edges().is_empty():
		return PERFUME_LUCK_BONUS
	if is_perfume_matching_npc(npc_id, npc_role):
		return PERFUME_LUCK_BONUS
	return 0


# ---------------------------------------------------------------------------
# Timed Tick & Serialization
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	tick(delta, progression_ref)


func tick(delta: float, progression: Node = null) -> void:
	var dt: float = maxf(0.0, delta)
	if dt <= 0.0:
		return
	var prog: Node = progression if progression != null else progression_ref

	if active_food_remaining_sec > 0.0:
		active_food_remaining_sec = maxf(0.0, active_food_remaining_sec - dt)
		if prog != null:
			if "hp" in prog and "max_hp" in prog and active_hp_regen_per_sec > 0.0:
				prog.set("hp", minf(float(prog.get("max_hp")), float(prog.get("hp")) + active_hp_regen_per_sec * dt))
			if "spirituality" in prog and "max_spirituality" in prog and active_mp_regen_per_sec > 0.0:
				prog.set("spirituality", minf(float(prog.get("max_spirituality")), float(prog.get("spirituality")) + active_mp_regen_per_sec * dt))
		if active_food_remaining_sec <= 0.0:
			active_food_id = ""
			active_hp_regen_per_sec = 0.0
			active_mp_regen_per_sec = 0.0
			active_food_stat_bonuses.clear()

	if active_perfume_remaining_sec > 0.0:
		active_perfume_remaining_sec = maxf(0.0, active_perfume_remaining_sec - dt)
		if active_perfume_remaining_sec <= 0.0:
			clear_perfume()


func to_dict() -> Dictionary:
	return {
		"fatigue": fatigue,
		"active_food_id": active_food_id,
		"active_food_remaining_sec": active_food_remaining_sec,
		"active_hp_regen_per_sec": active_hp_regen_per_sec,
		"active_mp_regen_per_sec": active_mp_regen_per_sec,
		"active_food_stat_bonuses": active_food_stat_bonuses.duplicate(true),
		"recent_meals_history": recent_meals_history.duplicate(),
		"well_fed_diversity_streak": well_fed_diversity_streak,
		"active_perfume_id": active_perfume_id,
		"active_perfume_remaining_sec": active_perfume_remaining_sec,
	}


func from_dict(data: Dictionary) -> void:
	fatigue = clampf(float(data.get("fatigue", 0.0)), 0.0, 100.0)
	active_food_id = String(data.get("active_food_id", ""))
	active_food_remaining_sec = maxf(0.0, float(data.get("active_food_remaining_sec", 0.0)))
	active_hp_regen_per_sec = maxf(0.0, float(data.get("active_hp_regen_per_sec", 0.0)))
	active_mp_regen_per_sec = maxf(0.0, float(data.get("active_mp_regen_per_sec", 0.0)))
	var saved_bonuses: Variant = data.get("active_food_stat_bonuses", {})
	active_food_stat_bonuses = (saved_bonuses as Dictionary).duplicate(true) if saved_bonuses is Dictionary else {}
	recent_meals_history.clear()
	var hist: Variant = data.get("recent_meals_history", [])
	if hist is Array:
		for m in (hist as Array):
			recent_meals_history.append(String(m))
	well_fed_diversity_streak = int(data.get("well_fed_diversity_streak", 0))
	active_perfume_id = String(data.get("active_perfume_id", ""))
	active_perfume_remaining_sec = maxf(0.0, float(data.get("active_perfume_remaining_sec", 0.0)))
