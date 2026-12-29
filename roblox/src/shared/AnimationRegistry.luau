--!strict
-- R15 Animation Clip Registry (Leaf Module)
-- Defines 28 canonical R15 combat, defense, mobility, naval, boss archetype, and beast morph clips.
-- 3-Layer Hybrid Pipeline Ready:
--   Layer 1: ASSET_ID_OVERRIDES[clipId] (artist-uploaded rbxassetid:// animation IDs)
--   Layer 2: buildKeyframeSequence(clipId) (real procedural KeyframeSequence + Pose + KeyframeMarkers)
--   Layer 3: Motor6D fallback driven from clip keyframes inside AnimationController.luau

export type ClipCategory = "melee" | "blade" | "polearm" | "defense" | "mobility" | "naval" | "boss" | "beast"

export type PoseSpec = {
	jointName: string,
	parentName: string,
	cframe: { number }, -- { px, py, pz, rxDeg, ryDeg, rzDeg }
}

export type MarkerSpec = {
	name: "HitFrame" | "ParryWindow" | "Footstep",
	value: string?,
}

export type KeyframeSpec = {
	time: number,
	poses: { PoseSpec },
	markers: { MarkerSpec }?,
}

export type ClipDef = {
	id: string,
	label: string,
	category: ClipCategory,
	duration: number,
	looped: boolean,
	priority: string, -- Enum.AnimationPriority name
	fadeIn: number,
	fadeOut: number,
	keyframes: { KeyframeSpec },
}

local AnimationRegistry = {}

-- Layer 1: Leave empty ("") to use Layer 2 procedural KeyframeSequence clips.
-- Populate with published "rbxassetid://..." IDs when final artist rigs are uploaded.
AnimationRegistry.ASSET_ID_OVERRIDES = {
	m1_melee_1 = "",
	m1_melee_2 = "",
	m1_melee_3 = "",
	m1_melee_4 = "",
	m1_melee_5 = "",
	m1_blade_1 = "",
	m1_blade_2 = "",
	m1_blade_3 = "",
	m1_polearm_1 = "",
	m1_polearm_2 = "",
	parry_stance = "",
	parry_deflect = "",
	guard_brace = "",
	guard_break = "",
	dash_burst = "",
	air_step = "",
	swim_stroke = "",
	turret_reload = "",
	boss_bulwark_slam = "",
	boss_trickster_blink = "",
	boss_umbral_sweep = "",
	boss_verdant_bloom = "",
	boss_cataclysm_charge = "",
	boss_psionic_verdict = "",
	beast_idle = "",
	beast_sprint = "",
	beast_roar = "",
	beast_claw_slash = "",
} :: { [string]: string }

local function p(joint: string, parent: string, px: number, py: number, pz: number, rx: number, ry: number, rz: number): PoseSpec
	return {
		jointName = joint,
		parentName = parent,
		cframe = { px, py, pz, rx, ry, rz },
	}
end

local function m(name: "HitFrame" | "ParryWindow" | "Footstep", value: string?): MarkerSpec return { name = name, value = value } end

local function kf(t: number, poses: { PoseSpec }, markers: { MarkerSpec }?): KeyframeSpec
	return {
		time = t,
		poses = poses,
		markers = markers,
	}
end

local CLIPS: { [string]: ClipDef } = {
	-- === Player Melee M1 Chain (5) ===
	m1_melee_1 = {
		id = "m1_melee_1",
		label = "Lead Jab",
		category = "melee",
		duration = 0.28,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 4, -18, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -25, 10, 12),
			}),
			kf(0.11, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.15, 8, 22, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.18, -88, 0, 6),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -18, 0, -18),
			}, { m("HitFrame", "melee_1") }),
			kf(0.28, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_melee_2 = {
		id = "m1_melee_2",
		label = "Cross Hook",
		category = "melee",
		duration = 0.30,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 6, 20, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -22, -16, -24),
			}),
			kf(0.13, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.18, 10, -28, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.15, -82, 24, -12),
			}, { m("HitFrame", "melee_2") }),
			kf(0.30, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_melee_3 = {
		id = "m1_melee_3",
		label = "Rising Uppercut",
		category = "melee",
		duration = 0.34,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.09,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.22, 0, 10, -14, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 34, 0, 18),
			}, { m("Footstep", "plant") }),
			kf(0.15, {
				p("LowerTorso", "HumanoidRootPart", 0, 0.08, -0.12, -8, 22, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.12, 0, -118, 10, 6),
			}, { m("HitFrame", "melee_3") }),
			kf(0.34, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_melee_4 = {
		id = "m1_melee_4",
		label = "Spinning Backfist",
		category = "melee",
		duration = 0.36,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.09,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 8, -42, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -40, -35, 35),
			}, { m("Footstep", "pivot") }),
			kf(0.18, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.2, 6, 48, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -86, 42, 14),
			}, { m("HitFrame", "melee_4") }),
			kf(0.36, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_melee_5 = {
		id = "m1_melee_5",
		label = "Power Bomb Finisher",
		category = "melee",
		duration = 0.48,
		looped = false,
		priority = "Action2",
		fadeIn = 0.05,
		fadeOut = 0.12,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, 0.25, 0.1, -18, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.1, 0, -142, 0, 22),
				p("LeftUpperArm", "UpperTorso", 0, 0.1, 0, -142, 0, -22),
			}),
			kf(0.22, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.32, -0.28, 28, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, -0.12, -0.24, -48, 0, 12),
				p("LeftUpperArm", "UpperTorso", 0, -0.12, -0.24, -48, 0, -12),
			}, { m("HitFrame", "power_bomb"), m("Footstep", "slam") }),
			kf(0.48, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},

	-- === Player Blade M1 Chain (3) ===
	m1_blade_1 = {
		id = "m1_blade_1",
		label = "Diagonal Cleave",
		category = "blade",
		duration = 0.34,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, -6, -34, 6),
				p("RightUpperArm", "UpperTorso", 0, 0.08, 0, -125, -24, 38),
			}),
			kf(0.14, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.16, 12, 36, -6),
				p("RightUpperArm", "UpperTorso", 0, -0.05, -0.14, -42, 34, -18),
			}, { m("HitFrame", "blade_1") }),
			kf(0.34, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_blade_2 = {
		id = "m1_blade_2",
		label = "Reverse Cut",
		category = "blade",
		duration = 0.34,
		looped = false,
		priority = "Action",
		fadeIn = 0.04,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 8, 36, -6),
				p("RightUpperArm", "UpperTorso", 0, -0.06, 0, -35, 38, -22),
			}),
			kf(0.15, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.18, -8, -38, 8),
				p("RightUpperArm", "UpperTorso", 0, 0.06, -0.12, -118, -28, 34),
			}, { m("HitFrame", "blade_2") }),
			kf(0.34, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_blade_3 = {
		id = "m1_blade_3",
		label = "Lunge Thrust",
		category = "blade",
		duration = 0.42,
		looped = false,
		priority = "Action2",
		fadeIn = 0.04,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0.15, 0, -28, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.16, -86, -12, 8),
			}, { m("Footstep", "coil") }),
			kf(0.19, {
				p("UpperTorso", "LowerTorso", 0, -0.06, -0.34, 18, 12, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.28, -90, 0, 0),
			}, { m("HitFrame", "blade_3") }),
			kf(0.42, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},

	-- === Player Polearm M1 Chain (2) ===
	m1_polearm_1 = {
		id = "m1_polearm_1",
		label = "Long Reach Sweep",
		category = "polearm",
		duration = 0.40,
		looped = false,
		priority = "Action",
		fadeIn = 0.05,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 4, -44, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -76, -24, 28),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -68, -12, -24),
			}),
			kf(0.18, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.22, 10, 44, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.18, -88, 28, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.10, -74, 30, -18),
			}, { m("HitFrame", "polearm_1") }),
			kf(0.40, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	m1_polearm_2 = {
		id = "m1_polearm_2",
		label = "Vaulting Pike Thrust",
		category = "polearm",
		duration = 0.44,
		looped = false,
		priority = "Action2",
		fadeIn = 0.05,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.1, 0.18, -8, -18, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.2, -92, -8, 10),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.14, -76, 12, -16),
			}, { m("Footstep", "brace") }),
			kf(0.20, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.04, -0.36, 16, 16, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.3, -90, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.22, -86, 10, -8),
			}, { m("HitFrame", "polearm_2") }),
			kf(0.44, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},

	-- === Defense, Mobility & Naval (8) ===
	parry_stance = {
		id = "parry_stance",
		label = "Parry Stance",
		category = "defense",
		duration = 0.35,
		looped = false,
		priority = "Action2",
		fadeIn = 0.03,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, -0.04, 0, 6, -24, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -98, -22, 34),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.08, -72, 22, -26),
			}, { m("ParryWindow", "open") }),
			kf(0.22, {
				p("UpperTorso", "LowerTorso", 0, -0.04, 0, 6, -24, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -98, -22, 34),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.08, -72, 22, -26),
			}, { m("ParryWindow", "close") }),
			kf(0.35, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	parry_deflect = {
		id = "parry_deflect",
		label = "Parry Deflect Riposte",
		category = "defense",
		duration = 0.32,
		looped = false,
		priority = "Action3",
		fadeIn = 0.02,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.1, -10, 32, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.08, -0.16, -116, 28, 36),
			}, { m("ParryWindow", "deflect"), m("HitFrame", "deflect_shock") }),
			kf(0.16, {
				p("UpperTorso", "LowerTorso", 0, 0, 0.04, -4, 18, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.08, -78, 12, 18),
			}),
			kf(0.32, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	guard_brace = {
		id = "guard_brace",
		label = "Guard Brace",
		category = "defense",
		duration = 0.45,
		looped = true,
		priority = "Action",
		fadeIn = 0.05,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.14, 0, 10, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.12, -88, -28, 22),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.12, -88, 28, -22),
			}),
			kf(0.45, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.12, 0, 8, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.12, -84, -26, 20),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.12, -84, 26, -20),
			}),
		},
	},
	guard_break = {
		id = "guard_break",
		label = "Guard Break Stagger",
		category = "defense",
		duration = 0.65,
		looped = false,
		priority = "Action4",
		fadeIn = 0.02,
		fadeOut = 0.14,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0.22, -26, 0, 10),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.12, -46, -42, 68),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.12, -46, 42, -68),
			}, { m("Footstep", "stagger") }),
			kf(0.32, {
				p("UpperTorso", "LowerTorso", 0, -0.06, 0.18, -18, 0, -8),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.08, -28, -32, 54),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.08, -28, 32, -54),
			}),
			kf(0.65, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	dash_burst = {
		id = "dash_burst",
		label = "Flash Dash Burst",
		category = "mobility",
		duration = 0.28,
		looped = false,
		priority = "Action2",
		fadeIn = 0.02,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.18, -0.12, 34, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.12, 56, 0, 18),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.12, 56, 0, -18),
			}, { m("Footstep", "dash_kick") }),
			kf(0.28, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	air_step = {
		id = "air_step",
		label = "Air Step Kick",
		category = "mobility",
		duration = 0.26,
		looped = false,
		priority = "Action2",
		fadeIn = 0.02,
		fadeOut = 0.08,
		keyframes = {
			kf(0.00, {
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, -58, 0, 4),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, 34, 0, -4),
			}, { m("Footstep", "air_pop") }),
			kf(0.14, {
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, 38, 0, 4),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, -54, 0, -4),
				p("LowerTorso", "HumanoidRootPart", 0, 0.14, 0, -10, 0, 0),
			}),
			kf(0.26, {
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	swim_stroke = {
		id = "swim_stroke",
		label = "Sea Swim Stroke",
		category = "mobility",
		duration = 0.80,
		looped = true,
		priority = "Movement",
		fadeIn = 0.10,
		fadeOut = 0.12,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 68, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -140, 0, 18),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 20, 0, -18),
			}),
			kf(0.40, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 68, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 20, 0, 18),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -140, 0, -18),
			}, { m("Footstep", "splash") }),
			kf(0.80, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 68, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -140, 0, 18),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 20, 0, -18),
			}),
		},
	},
	turret_reload = {
		id = "turret_reload",
		label = "Naval Turret Reload",
		category = "naval",
		duration = 0.62,
		looped = false,
		priority = "Action",
		fadeIn = 0.05,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 12, -14, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -68, -22, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -56, 18, -16),
			}),
			kf(0.32, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.1, 16, 12, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.14, -96, 8, 8),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.10, -88, 12, -8),
			}, { m("HitFrame", "breech_lock") }),
			kf(0.62, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},

	-- === Boss Archetype Windups / Slams / Recoveries (6) ===
	boss_bulwark_slam = {
		id = "boss_bulwark_slam",
		label = "Bulwark Earth Slam",
		category = "boss",
		duration = 1.05,
		looped = false,
		priority = "Action3",
		fadeIn = 0.08,
		fadeOut = 0.16,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0.18, 0.16, -24, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.15, 0, -155, 0, 26),
				p("LeftUpperArm", "UpperTorso", 0, 0.15, 0, -155, 0, -26),
			}, { m("ParryWindow", "windup") }),
			kf(0.56, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.45, -0.34, 34, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, -0.18, -0.28, -36, 0, 14),
				p("LeftUpperArm", "UpperTorso", 0, -0.18, -0.28, -36, 0, -14),
			}, { m("HitFrame", "bulwark_slam"), m("Footstep", "quake") }),
			kf(1.05, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	boss_trickster_blink = {
		id = "boss_trickster_blink",
		label = "Trickster Blink Flurry",
		category = "boss",
		duration = 0.72,
		looped = false,
		priority = "Action3",
		fadeIn = 0.04,
		fadeOut = 0.12,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.24, 0.1, 24, -36, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -64, -32, 32),
			}, { m("ParryWindow", "blink_tell") }),
			kf(0.32, {
				p("LowerTorso", "HumanoidRootPart", 0, 0.10, -0.36, 12, 42, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.22, -96, 26, 8),
			}, { m("HitFrame", "trickster_strike") }),
			kf(0.72, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	boss_umbral_sweep = {
		id = "boss_umbral_sweep",
		label = "Umbral Crescent Sweep",
		category = "boss",
		duration = 0.88,
		looped = false,
		priority = "Action3",
		fadeIn = 0.06,
		fadeOut = 0.14,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, -8, -56, 10),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -90, -48, 38),
			}, { m("ParryWindow", "umbral_tell") }),
			kf(0.44, {
				p("UpperTorso", "LowerTorso", 0, 0, -0.26, 14, 58, -10),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.18, -82, 46, -12),
			}, { m("HitFrame", "umbral_sweep") }),
			kf(0.88, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	boss_verdant_bloom = {
		id = "boss_verdant_bloom",
		label = "Verdant Bloom Cast",
		category = "boss",
		duration = 0.96,
		looped = false,
		priority = "Action3",
		fadeIn = 0.08,
		fadeOut = 0.14,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, -0.14, 0, 22, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -60, 20, -18),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.1, -60, -20, 18),
			}),
			kf(0.48, {
				p("UpperTorso", "LowerTorso", 0, 0.16, 0, -16, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.12, 0, -128, -28, 52),
				p("LeftUpperArm", "UpperTorso", 0, 0.12, 0, -128, 28, -52),
			}, { m("HitFrame", "verdant_bloom") }),
			kf(0.96, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	boss_cataclysm_charge = {
		id = "boss_cataclysm_charge",
		label = "Cataclysm Windup Charge",
		category = "boss",
		duration = 1.15,
		looped = false,
		priority = "Action4",
		fadeIn = 0.08,
		fadeOut = 0.18,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.2, 0.24, -14, -22, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.14, -44, -24, 34),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.14, -44, 24, -34),
			}, { m("ParryWindow", "cataclysm_tell") }),
			kf(0.65, {
				p("LowerTorso", "HumanoidRootPart", 0, 0.06, -0.52, 32, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.26, -108, 0, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.26, -108, 0, -16),
			}, { m("HitFrame", "cataclysm_impact"), m("Footstep", "thunder") }),
			kf(1.15, {
				p("LowerTorso", "HumanoidRootPart", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	boss_psionic_verdict = {
		id = "boss_psionic_verdict",
		label = "Psionic Verdict Pulse",
		category = "boss",
		duration = 1.00,
		looped = false,
		priority = "Action4",
		fadeIn = 0.08,
		fadeOut = 0.16,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0.1, 0, -14, 0, 0),
				p("Head", "UpperTorso", 0, 0, 0, -16, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.1, 0, -135, 0, 40),
				p("LeftUpperArm", "UpperTorso", 0, 0.1, 0, -135, 0, -40),
			}),
			kf(0.50, {
				p("UpperTorso", "LowerTorso", 0, 0.04, -0.18, 12, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.2, -92, -16, 12),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.2, -92, 16, -12),
			}, { m("HitFrame", "psionic_verdict") }),
			kf(1.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("Head", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},

	-- === Beast Morph Gaits (4) ===
	beast_idle = {
		id = "beast_idle",
		label = "Beast Morph Idle",
		category = "beast",
		duration = 1.40,
		looped = true,
		priority = "Idle",
		fadeIn = 0.15,
		fadeOut = 0.15,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.18, 0, 14, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.06, -30, 0, 26),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.06, -30, 0, -26),
			}),
			kf(0.70, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.10, 0, 10, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.04, -0.06, -24, 0, 30),
				p("LeftUpperArm", "UpperTorso", 0, 0.04, -0.06, -24, 0, -30),
			}),
			kf(1.40, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.18, 0, 14, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.06, -30, 0, 26),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.06, -30, 0, -26),
			}),
		},
	},
	beast_sprint = {
		id = "beast_sprint",
		label = "Beast Morph Sprint",
		category = "beast",
		duration = 0.56,
		looped = true,
		priority = "Movement",
		fadeIn = 0.08,
		fadeOut = 0.10,
		keyframes = {
			kf(0.00, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.22, -0.1, 36, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -68, 0, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.1, 38, 0, -16),
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, 42, 0, 0),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, -54, 0, 0),
			}, { m("Footstep", "beast_left") }),
			kf(0.28, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.12, -0.1, 36, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, 38, 0, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.1, -68, 0, -16),
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, -54, 0, 0),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, 42, 0, 0),
			}, { m("Footstep", "beast_right") }),
			kf(0.56, {
				p("LowerTorso", "HumanoidRootPart", 0, -0.22, -0.1, 36, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, -0.1, -68, 0, 16),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.1, 38, 0, -16),
				p("RightUpperLeg", "LowerTorso", 0, 0, 0, 42, 0, 0),
				p("LeftUpperLeg", "LowerTorso", 0, 0, 0, -54, 0, 0),
			}),
		},
	},
	beast_roar = {
		id = "beast_roar",
		label = "Beast Morph War Pulse",
		category = "beast",
		duration = 0.78,
		looped = false,
		priority = "Action3",
		fadeIn = 0.06,
		fadeOut = 0.14,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, -0.1, -0.1, 18, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, -45, 22, -20),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -45, -22, 20),
			}),
			kf(0.28, {
				p("UpperTorso", "LowerTorso", 0, 0.12, 0.14, -28, 0, 0),
				p("Head", "UpperTorso", 0, 0, 0, -24, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0.12, -24, -44, 62),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0.12, -24, 44, -62),
			}, { m("HitFrame", "beast_pulse") }),
			kf(0.78, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("Head", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
	beast_claw_slash = {
		id = "beast_claw_slash",
		label = "Beast Claw Slash",
		category = "beast",
		duration = 0.42,
		looped = false,
		priority = "Action2",
		fadeIn = 0.03,
		fadeOut = 0.09,
		keyframes = {
			kf(0.00, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 10, -40, 0),
				p("RightUpperArm", "UpperTorso", 0, 0.1, 0, -132, -30, 42),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, -42, 0, -28),
			}),
			kf(0.18, {
				p("UpperTorso", "LowerTorso", 0, -0.06, -0.24, 20, 42, 0),
				p("RightUpperArm", "UpperTorso", 0, -0.06, -0.2, -38, 40, -18),
				p("LeftUpperArm", "UpperTorso", 0, 0, -0.14, -92, -16, -24),
			}, { m("HitFrame", "beast_claw") }),
			kf(0.42, {
				p("UpperTorso", "LowerTorso", 0, 0, 0, 0, 0, 0),
				p("RightUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
				p("LeftUpperArm", "UpperTorso", 0, 0, 0, 0, 0, 0),
			}),
		},
	},
}

local CLIP_ORDER: { string } = {
	-- Melee (5)
	"m1_melee_1",
	"m1_melee_2",
	"m1_melee_3",
	"m1_melee_4",
	"m1_melee_5",
	-- Blade (3)
	"m1_blade_1",
	"m1_blade_2",
	"m1_blade_3",
	-- Polearm (2)
	"m1_polearm_1",
	"m1_polearm_2",
	-- Defense, Mobility & Naval (8)
	"parry_stance",
	"parry_deflect",
	"guard_brace",
	"guard_break",
	"dash_burst",
	"air_step",
	"swim_stroke",
	"turret_reload",
	-- Boss Archetypes (6)
	"boss_bulwark_slam",
	"boss_trickster_blink",
	"boss_umbral_sweep",
	"boss_verdant_bloom",
	"boss_cataclysm_charge",
	"boss_psionic_verdict",
	-- Beast Morph Gaits (4)
	"beast_idle",
	"beast_sprint",
	"beast_roar",
	"beast_claw_slash",
}

AnimationRegistry.CLIPS = CLIPS
AnimationRegistry.CLIP_ORDER = CLIP_ORDER

function AnimationRegistry.getClip(clipId: string): ClipDef? return CLIPS[clipId] end

function AnimationRegistry.getClipCount(): number return #CLIP_ORDER end

function AnimationRegistry.getClipsByCategory(category: ClipCategory): { ClipDef }
	local out: { ClipDef } = {}
	for _, id in ipairs(CLIP_ORDER) do
		local def = CLIPS[id]
		if def and def.category == category then table.insert(out, def) end
	end
	return out
end

function AnimationRegistry.getAllClipIds(): { string } return table.clone(CLIP_ORDER) end

local function specToCFrame(cfArr: { number }): CFrame
	local px = cfArr[1] or 0
	local py = cfArr[2] or 0
	local pz = cfArr[3] or 0
	local rx = math.rad(cfArr[4] or 0)
	local ry = math.rad(cfArr[5] or 0)
	local rz = math.rad(cfArr[6] or 0)
	return CFrame.new(px, py, pz) * CFrame.Angles(rx, ry, rz)
end

local MARKER_END_MARGIN_SEC = 0.016

-- Constructs a real Roblox KeyframeSequence with nested R15 Poses and KeyframeMarkers
-- ("HitFrame", "ParryWindow", "Footstep"). Enforces CubicV2 easing (ZERO deprecated Cubic)
-- and places markers strictly before the final keyframe (Feb 2027 AJU compliance).
-- Returns nil safely if headless mocks omit these classes.
function AnimationRegistry.buildKeyframeSequence(clipId: string): any?
	local def = CLIPS[clipId]
	if not def then return nil end

	local ok, result = pcall(function()
		local ks: any = Instance.new("KeyframeSequence")
		ks.Name = "TarosAnim_" .. def.id
		ks.Loop = def.looped
		local prioEnum = (Enum :: any).AnimationPriority
		if prioEnum and prioEnum[def.priority] ~= nil then ks.Priority = prioEnum[def.priority] end
		local easingEnum = (Enum :: any).PoseEasingStyle
		local safeCubicV2 = if easingEnum and easingEnum.CubicV2 ~= nil then easingEnum.CubicV2 else nil
		local maxMarkerTime = math.max(0, def.duration - MARKER_END_MARGIN_SEC)

		for _, kfSpec in ipairs(def.keyframes) do
			local keyframe: any = Instance.new("Keyframe")
			local kfTime = kfSpec.time
			if kfSpec.markers and #kfSpec.markers > 0 and kfTime >= def.duration - 1e-4 then kfTime = maxMarkerTime end
			keyframe.Name = string.format("KF_%.2f", kfTime)
			keyframe.Time = kfTime

			local poseMap: { [string]: any } = {}
			local rootPose: any = Instance.new("Pose")
			rootPose.Name = "HumanoidRootPart"
			rootPose.CFrame = CFrame.new()
			if safeCubicV2 ~= nil then rootPose.EasingStyle = safeCubicV2 end
			rootPose.Parent = keyframe
			poseMap["HumanoidRootPart"] = rootPose

			for _, poseSpec in ipairs(kfSpec.poses) do
				local pose: any = Instance.new("Pose")
				pose.Name = poseSpec.jointName
				pose.CFrame = specToCFrame(poseSpec.cframe)
				if safeCubicV2 ~= nil then pose.EasingStyle = safeCubicV2 end
				local parentPose = poseMap[poseSpec.parentName]
				if not parentPose then
					parentPose = Instance.new("Pose")
					parentPose.Name = poseSpec.parentName
					parentPose.CFrame = CFrame.new()
					if safeCubicV2 ~= nil then parentPose.EasingStyle = safeCubicV2 end
					parentPose.Parent = rootPose
					poseMap[poseSpec.parentName] = parentPose
				end
				pose.Parent = parentPose
				poseMap[poseSpec.jointName] = pose
			end

			if kfSpec.markers then
				for _, mSpec in ipairs(kfSpec.markers) do
					local marker: any = Instance.new("KeyframeMarker")
					marker.Name = mSpec.name
					marker.Value = mSpec.value or ""
					marker.Parent = keyframe
				end
			end

			keyframe.Parent = ks
		end

		return ks
	end)

	if ok then return result end
	return nil
end

return AnimationRegistry
