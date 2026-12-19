class_name EvolutionVfxUtils
extends RefCounted

## Shared pathway evolution VFX tier calculation and color palette lookup.
## Deduplicates get_evolution_vfx_tier and pathway palette definitions across systems and entities.

const PATHWAY_EVOLUTION_PALETTES := {
	"Unawakened Mortal": {"primary": Color(0.16, 0.19, 0.26), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.78, 0.61, 0.24)},
	"Seer of Fog": {"primary": Color(0.15, 0.12, 0.25), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.62, 0.40, 0.98)},
	"Chronos Weaver": {"primary": Color(0.11, 0.18, 0.25), "accent": Color(0.88, 0.76, 0.42), "emissive": Color(0.39, 0.82, 1.0)},
	"Rift Walker": {"primary": Color(0.11, 0.14, 0.24), "accent": Color(0.45, 0.94, 0.87), "emissive": Color(0.55, 0.36, 0.96)},
	"Mind Architect": {"primary": Color(0.18, 0.15, 0.28), "accent": Color(0.85, 0.71, 0.31), "emissive": Color(0.89, 0.72, 0.14)},
	"Solar Herald": {"primary": Color(0.26, 0.18, 0.10), "accent": Color(0.96, 0.76, 0.29), "emissive": Color(1.0, 0.82, 0.40)},
	"Tempest Sovereign": {"primary": Color(0.09, 0.16, 0.27), "accent": Color(0.49, 0.83, 0.99), "emissive": Color(0.22, 0.74, 0.97)},
	"Ivory Scholar": {"primary": Color(0.26, 0.24, 0.22), "accent": Color(0.92, 0.88, 0.80), "emissive": Color(0.96, 0.90, 0.77)},
	"Penitent Shade": {"primary": Color(0.13, 0.12, 0.18), "accent": Color(0.58, 0.64, 0.72), "emissive": Color(0.65, 0.55, 0.98)},
	"Nocturne Veil": {"primary": Color(0.12, 0.10, 0.17), "accent": Color(0.55, 0.36, 0.96), "emissive": Color(0.75, 0.52, 0.99)},
	"Pale Ferryman": {"primary": Color(0.12, 0.18, 0.20), "accent": Color(0.60, 0.96, 0.89), "emissive": Color(0.37, 0.92, 0.83)},
	"Dusk Colossus": {"primary": Color(0.24, 0.14, 0.13), "accent": Color(0.85, 0.47, 0.08), "emissive": Color(0.96, 0.62, 0.09)},
	"Calamity Witch": {"primary": Color(0.21, 0.11, 0.18), "accent": Color(0.96, 0.25, 0.37), "emissive": Color(0.98, 0.44, 0.52)},
	"War Marshal": {"primary": Color(0.25, 0.11, 0.13), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.94, 0.27, 0.27)},
	"Arcane Hermit": {"primary": Color(0.13, 0.14, 0.25), "accent": Color(0.77, 0.71, 0.99), "emissive": Color(0.51, 0.55, 0.97)},
	"Forge Savant": {"primary": Color(0.20, 0.15, 0.12), "accent": Color(0.98, 0.45, 0.09), "emissive": Color(0.98, 0.57, 0.24)},
	"Fate Spinner": {"primary": Color(0.15, 0.13, 0.22), "accent": Color(0.92, 0.70, 0.08), "emissive": Color(0.75, 0.52, 0.99)},
	"Verdant Matron": {"primary": Color(0.10, 0.20, 0.15), "accent": Color(0.78, 0.61, 0.24), "emissive": Color(0.29, 0.87, 0.50)},
	"Crimson Lunar": {"primary": Color(0.26, 0.09, 0.13), "accent": Color(0.96, 0.25, 0.37), "emissive": Color(0.88, 0.11, 0.28)},
	"Abyssal Maw": {"primary": Color(0.20, 0.10, 0.10), "accent": Color(0.86, 0.15, 0.15), "emissive": Color(0.98, 0.45, 0.09)},
	"Bound Wraith": {"primary": Color(0.12, 0.16, 0.21), "accent": Color(0.40, 0.91, 0.98), "emissive": Color(0.13, 0.83, 0.93)},
	"Shadow Sovereign": {"primary": Color(0.11, 0.11, 0.15), "accent": Color(0.62, 0.40, 0.98), "emissive": Color(0.49, 0.23, 0.93)},
	"Law Arbiter": {"primary": Color(0.18, 0.15, 0.12), "accent": Color(0.92, 0.70, 0.08), "emissive": Color(0.98, 0.80, 0.08)},
	"Mirage Dancer": {"primary": Color(0.19, 0.12, 0.24), "accent": Color(0.96, 0.45, 0.71), "emissive": Color(0.91, 0.47, 0.98)},
	"Gilded Miser": {"primary": Color(0.23, 0.18, 0.10), "accent": Color(0.98, 0.75, 0.14), "emissive": Color(0.99, 0.88, 0.28)},
	"Iron Orator": {"primary": Color(0.17, 0.19, 0.23), "accent": Color(0.58, 0.64, 0.72), "emissive": Color(0.89, 0.91, 0.94)},
	"Ash Nomad": {"primary": Color(0.20, 0.14, 0.12), "accent": Color(0.92, 0.35, 0.05), "emissive": Color(0.99, 0.73, 0.45)},
	"Waking Dreamer": {"primary": Color(0.15, 0.13, 0.25), "accent": Color(0.65, 0.71, 0.99), "emissive": Color(0.78, 0.82, 0.99)},
	"Soul Broker": {"primary": Color(0.12, 0.18, 0.16), "accent": Color(0.20, 0.83, 0.60), "emissive": Color(0.43, 0.91, 0.72)},
	"Thorn Penitent": {"primary": Color(0.15, 0.18, 0.12), "accent": Color(0.52, 0.80, 0.09), "emissive": Color(0.64, 0.90, 0.21)},
	"Star Magistrate": {"primary": Color(0.11, 0.14, 0.24), "accent": Color(0.99, 0.90, 0.54), "emissive": Color(0.58, 0.77, 0.99)}
}

static func compute_sequence_escalation_factor(sequence_rank: int = 10) -> float:
	var seq: int = clampi(sequence_rank, 0, 10)
	return float(10 - seq) / 10.0

static func compute_tier(sequence_rank: int = 10, mastery_ratio: float = 0.0) -> int:
	var seq: int = clampi(sequence_rank, 0, 10)
	var m: float = clampf(mastery_ratio, 0.0, 1.0)
	if seq <= 3 or m >= 0.85:
		return 3
	if seq <= 6 or m >= 0.55:
		return 2
	if seq <= 9 or m >= 0.25:
		return 1
	return 0

static func get_pathway_palette(pathway_name: String) -> Dictionary:
	if PATHWAY_EVOLUTION_PALETTES.has(pathway_name):
		return PATHWAY_EVOLUTION_PALETTES[pathway_name] as Dictionary
	var h: int = absi(pathway_name.hash())
	var hue: float = float(h % 360) / 360.0
	var em: Color = Color.from_hsv(hue, 0.72, 0.96)
	return {"primary": em.darkened(0.68), "accent": Color(0.78, 0.61, 0.24), "emissive": em}

static func get_active_pathway_vfx_colors(pathway_name: String, sequence_rank: int) -> Dictionary:
	var pal: Dictionary = get_pathway_palette(pathway_name)
	var seq_factor: float = compute_sequence_escalation_factor(sequence_rank)
	var emissive_col: Color = pal.get("emissive", Color(0.784, 0.608, 0.235)) as Color
	var accent_col: Color = pal.get("accent", Color(0.784, 0.608, 0.235)) as Color
	var primary_col: Color = pal.get("primary", Color(0.16, 0.19, 0.26)) as Color
	if pathway_name == "Unawakened Mortal":
		emissive_col = Color(0.784, 0.608, 0.235)
	var core_col: Color = Color(0.918, 0.878, 0.800).lerp(emissive_col, 0.22 + seq_factor * 0.35)
	return {
		"primary": primary_col,
		"accent": accent_col,
		"emissive": emissive_col,
		"core": core_col
	}
