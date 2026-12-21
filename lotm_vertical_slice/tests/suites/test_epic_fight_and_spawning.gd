extends TarosTestSuite

## Comprehensive verification suite for:
## 1. EpicFightMotionSystem (Dual Stances, 5 Weapon-Class Motion Profiles,
##    Step-Dodge vs Acrobatic Roll, Guard & Perfect Parry, Full-Body Pose Offsets,
##    HumanoidAnimator + PlayerController integration).
## 2. CreatureSpawningSystem (Dynamic 24m exclusion, 24..128m shell,
##    50m Town Safe Zone, Light-Level <= 7 vs >= 9 filtering, 8 Biome pack tables
##    with real 34 CreatureAssetLibrary species, separate mob caps, exact Insomnia
##    +0.5/3d multiplier, 32m/128m despawn + Boss/Tamed/Named/Shiny persistence,
##    and WorldManager menu_safe_mode integration).

const EpicFightScript := preload("res://scripts/systems/epic_fight_motion_system.gd")
const SpawnerScript := preload("res://scripts/systems/creature_spawning_system.gd")
const SleepScript := preload("res://scripts/systems/sleep_and_insomnia_system.gd")
const WorldScript := preload("res://scripts/world/world_manager.gd")
const HumanoidRigScript := preload("res://scripts/entities/humanoid_rig.gd")
const HumanoidAnimScript := preload("res://scripts/entities/humanoid_animator.gd")


func suite_name() -> String:
	return "epic_fight_and_spawning"


func test_epic_fight_dual_stances_and_idle_decay() -> void:
	var ef: EpicFightMotionSystem = track_node(EpicFightScript.new()) as EpicFightMotionSystem
	assert_eq(ef.current_stance, EpicFightMotionSystem.STANCE_EXPLORATION, "Starts in Exploration stance")
	assert_false(ef.is_combat_stance(), "Not in combat stance initially")

	# Toggle into Combat Stance
	var s1 := ef.toggle_combat_stance()
	assert_eq(s1, EpicFightMotionSystem.STANCE_COMBAT, "toggle_combat_stance() switches to Combat")
	assert_true(ef.is_combat_stance(), "is_combat_stance() true after toggle")

	# Compare grounded Combat ready stance vs relaxed Exploration pose offsets
	var pose_combat := ef.compute_joint_pose_offsets({"stance": EpicFightMotionSystem.STANCE_COMBAT, "action": "idle"}, 0.0)
	var pose_explore := ef.compute_joint_pose_offsets({"stance": EpicFightMotionSystem.STANCE_EXPLORATION, "action": "idle"}, 0.0)
	for req_key in ["hips_y", "spine_yaw", "chest_pitch", "r_arm_pitch", "r_arm_yaw", "l_arm_pitch", "knee_bend"]:
		assert_true(pose_combat.has(req_key), "Pose offsets include '%s'" % req_key)
	assert_true(float(pose_combat["hips_y"]) < float(pose_explore["hips_y"]), "Combat stance lowers hips compared to Exploration")
	assert_true(float(pose_combat["knee_bend"]) > float(pose_explore["knee_bend"]) + 0.15, "Combat stance bends knees")
	assert_approx(rad_to_deg(float(pose_combat["spine_yaw"])), 22.0, 1.5, "Combat stance angles torso ~22 deg")
	assert_true(float(pose_combat["r_arm_pitch"]) > float(pose_explore["r_arm_pitch"]) + 0.4, "Combat stance raises weapon arm forward")

	# Smooth decay back to Exploration after calm idle
	ef.combat_idle_timeout_sec = 2.0
	ef.tick(1.0, false)
	assert_true(ef.is_combat_stance(), "Still in combat stance before calm idle timeout")
	ef.tick(1.2, false)
	assert_eq(ef.current_stance, EpicFightMotionSystem.STANCE_EXPLORATION, "Decays smoothly back to Exploration after calm idle")

	# Auto-enter Combat Stance on attack
	ef.begin_attack("katana", 1)
	assert_eq(ef.current_stance, EpicFightMotionSystem.STANCE_COMBAT, "Attacking auto-enters Combat Stance")


func test_epic_fight_all_five_weapon_archetypes() -> void:
	var ef: EpicFightMotionSystem = track_node(EpicFightScript.new()) as EpicFightMotionSystem

	# 1. Sword / Katana / Saber: 3-hit diagonal cross-slash + spinning crescent finisher
	var sw1 := EpicFightMotionSystem.get_attack_profile("sword", 1)
	var sw3 := EpicFightMotionSystem.get_attack_profile("katana", 3)
	var sab2 := EpicFightMotionSystem.get_attack_profile("saber", 2)
	assert_eq(String(sw1["archetype"]), EpicFightMotionSystem.ARCHETYPE_SWORD, "Sword resolves to sword archetype")
	assert_eq(String(sw3["archetype"]), EpicFightMotionSystem.ARCHETYPE_SWORD, "Katana resolves to sword archetype")
	assert_eq(String(sab2["archetype"]), EpicFightMotionSystem.ARCHETYPE_SWORD, "Saber resolves to sword archetype")
	assert_true(float(sw3["arc_deg"]) >= 240.0, "Sword step 3 is a spinning crescent finisher (>=240 deg arc)")
	assert_true(float(sw3["root_motion_lunge"]) > float(sw1["root_motion_lunge"]), "Sword finisher has stronger forward lunge")

	# 2. Spear / Halberd / Scythe: lunging thrust -> wide sweeping cleave -> overhead arc
	var sp1 := EpicFightMotionSystem.get_attack_profile("spear", 1)
	var sp2 := EpicFightMotionSystem.get_attack_profile("halberd", 2)
	var sp3 := EpicFightMotionSystem.get_attack_profile("scythe", 3)
	assert_eq(String(sp1["archetype"]), EpicFightMotionSystem.ARCHETYPE_SPEAR, "Spear resolves to spear archetype")
	assert_eq(String(sp2["archetype"]), EpicFightMotionSystem.ARCHETYPE_SPEAR, "Halberd resolves to spear archetype")
	assert_eq(String(sp3["archetype"]), EpicFightMotionSystem.ARCHETYPE_SPEAR, "Scythe resolves to spear archetype")
	assert_true(float(sp1["root_motion_lunge"]) >= 2.0 and float(sp1["arc_deg"]) <= 50.0, "Spear step 1 is tight lunging straight thrust")
	assert_true(float(sp2["arc_deg"]) >= 150.0, "Spear step 2 is wide sweeping cleave")
	assert_true(float(sp3["shoulder_swing_deg"]) >= 150.0, "Spear step 3 is overhead arc")

	# 3. Greatsword / Warhammer / Battleaxe: heavy windup + torso-twisted slam + strong 0.075s hitstop
	var gs1 := EpicFightMotionSystem.get_attack_profile("greatsword", 1)
	var wh2 := EpicFightMotionSystem.get_attack_profile("warhammer", 2)
	var ba3 := EpicFightMotionSystem.get_attack_profile("battleaxe", 3)
	assert_eq(String(gs1["archetype"]), EpicFightMotionSystem.ARCHETYPE_GREATSWORD, "Greatsword resolves to heavy archetype")
	assert_eq(String(wh2["archetype"]), EpicFightMotionSystem.ARCHETYPE_GREATSWORD, "Warhammer resolves to heavy archetype")
	assert_eq(String(ba3["archetype"]), EpicFightMotionSystem.ARCHETYPE_GREATSWORD, "Battleaxe resolves to heavy archetype")
	assert_true(float(gs1["windup_sec"]) >= 0.30, "Heavy weapon has weighty windup (>= 0.30s)")
	assert_approx(float(gs1["hitstop_sec"]), 0.075, 0.001, "Greatsword hitstop is strong 0.075s")
	assert_approx(float(wh2["hitstop_sec"]), 0.075, 0.001, "Warhammer hitstop is strong 0.075s")
	assert_true(float(wh2["knee_drop"]) >= 0.25, "Ground slam drops knees deeply")

	# 4. Dagger / Claws / Gauntlets: rapid dual-arm flurry + low dash strike
	var dg1 := EpicFightMotionSystem.get_attack_profile("dagger", 1)
	var cl2 := EpicFightMotionSystem.get_attack_profile("claws", 2)
	var gn3 := EpicFightMotionSystem.get_attack_profile("gauntlets", 3)
	assert_eq(String(dg1["archetype"]), EpicFightMotionSystem.ARCHETYPE_DAGGER, "Dagger resolves to dagger archetype")
	assert_eq(String(cl2["archetype"]), EpicFightMotionSystem.ARCHETYPE_DAGGER, "Claws resolves to dagger archetype")
	assert_eq(String(gn3["archetype"]), EpicFightMotionSystem.ARCHETYPE_DAGGER, "Gauntlets resolves to dagger archetype")
	assert_true(float(dg1["windup_sec"]) < float(sw1["windup_sec"]), "Dagger windup is faster than Sword")
	assert_true(float(dg1["total_duration_sec"]) < float(gs1["total_duration_sec"]) * 0.45, "Dagger flurry is dramatically faster than Greatsword")
	assert_true(float(gn3["root_motion_lunge"]) >= 2.2 and float(gn3["knee_drop"]) >= 0.24, "Dagger/Gauntlets step 3 is a low dash strike")

	# 5. Bow / Firearm / Staff: side-angled draw/recoil kickback + arcane channel float
	var bw1 := EpicFightMotionSystem.get_attack_profile("bow", 1)
	var fm2 := EpicFightMotionSystem.get_attack_profile("firearm", 2)
	var st3 := EpicFightMotionSystem.get_attack_profile("staff", 3)
	assert_eq(String(bw1["archetype"]), EpicFightMotionSystem.ARCHETYPE_RANGED_ARCANE, "Bow resolves to ranged_arcane")
	assert_eq(String(fm2["archetype"]), EpicFightMotionSystem.ARCHETYPE_RANGED_ARCANE, "Firearm resolves to ranged_arcane")
	assert_eq(String(st3["archetype"]), EpicFightMotionSystem.ARCHETYPE_RANGED_ARCANE, "Staff resolves to ranged_arcane")
	assert_true(float(bw1["recoil_kickback"]) > 0.2 and float(bw1["channel_float"]) > 0.1, "Ranged/Staff has recoil kickback + arcane channel float")

	# Verify pose offsets shift cleanly across windup -> active -> recovery
	var p_wind := ef.compute_joint_pose_offsets({"stance": "combat", "action": "attack", "weapon_category": "greatsword", "combo_step": 1}, 0.15)
	var p_act := ef.compute_joint_pose_offsets({"stance": "combat", "action": "attack", "weapon_category": "greatsword", "combo_step": 1}, 0.50)
	var p_rec := ef.compute_joint_pose_offsets({"stance": "combat", "action": "attack", "weapon_category": "greatsword", "combo_step": 1}, 0.90)
	assert_eq(String(p_wind["phase"]), "windup", "Early t samples windup phase")
	assert_eq(String(p_act["phase"]), "active", "Mid t samples active phase")
	assert_eq(String(p_rec["phase"]), "recovery", "Late t samples recovery phase")
	assert_true(absf(float(p_act["spine_yaw"]) - float(p_wind["spine_yaw"])) > 0.5, "Active strike twists torso forcefully from windup")


func test_epic_fight_step_dodge_vs_roll_and_perfect_parry() -> void:
	var ef: EpicFightMotionSystem = track_node(EpicFightScript.new()) as EpicFightMotionSystem

	# Exploration stance -> Acrobatic Roll
	var d_explore := ef.perform_dodge(Vector3(0.0, 0.0, -1.0), false)
	assert_eq(String(d_explore["type"]), "acrobatic_roll", "Exploration dodge is an Acrobatic Roll")
	assert_true(bool(d_explore["is_roll"]), "is_roll true in Exploration")
	assert_true(float(d_explore["iframe_sec"]) >= 0.30, "Acrobatic Roll grants invulnerability window")

	# Combat stance (not sprinting) -> Directional Step-Dodge
	ef.enter_combat_stance()
	var d_side := ef.perform_dodge(Vector3(1.0, 0.0, 0.0), false)
	assert_eq(String(d_side["type"]), "step_dodge", "Combat stance dodge is a directional Step-Dodge")
	assert_eq(String(d_side["direction_label"]), "sidestep_right", "Right input produces sidestep_right")
	assert_true(float(d_side["duration_sec"]) < float(d_explore["duration_sec"]), "Step-Dodge is snappier than Acrobatic Roll")
	assert_true(float(d_side["iframe_sec"]) >= 0.18, "Step-Dodge grants invulnerability frames")

	# Combat stance while sprinting -> Acrobatic Roll
	var d_sprint := ef.perform_dodge(Vector3(0.0, 0.0, -1.0), true)
	assert_eq(String(d_sprint["type"]), "acrobatic_roll", "Sprinting dodge performs an Acrobatic Roll")

	# Guard & Timed Perfect Parry Counter
	ef.start_guard(10.0)
	var parry_ok := ef.evaluate_guard_parry(10.12)
	assert_eq(String(parry_ok["result"]), "perfect_parry", "Incoming hit within 0.22s triggers Perfect Parry")
	assert_true(bool(parry_ok["counter_ready"]), "Perfect Parry arms counter")
	assert_true(float(parry_ok["hitstop_sec"]) >= 0.07, "Perfect Parry triggers strong hitstop")
	assert_true(float(parry_ok["stagger_impulse"]) >= 10.0, "Perfect Parry applies stagger impulse")
	assert_approx(float(parry_ok["damage_mult"]), 0.0, 0.001, "Perfect Parry negates 100% damage")

	# Late guard -> Normal Guard Block
	var block_late := ef.evaluate_guard_parry(10.65)
	assert_eq(String(block_late["result"]), "guard_block", "Late hit while guarding triggers normal Guard Block")
	assert_false(bool(block_late["counter_ready"]), "Normal Guard Block does not arm Perfect Counter")
	assert_true(float(block_late["damage_mult"]) < 0.5, "Guard Block mitigates incoming damage")

	# Unguarded -> None
	ef.stop_guard()
	var unguarded := ef.evaluate_guard_parry(11.0)
	assert_eq(String(unguarded["result"]), "none", "Unguarded evaluation returns none")


func test_epic_fight_humanoid_animator_integration() -> void:
	const PlayerScript := preload("res://scripts/entities/player_controller.gd")
	var player: PlayerController = track_child(PlayerScript.new()) as PlayerController
	player._build_player_visuals_and_camera()
	assert_not_null(player.epic_fight_motion, "PlayerController mounts EpicFightMotionSystem")
	assert_not_null(player.humanoid_anim, "PlayerController mounts HumanoidAnimator")
	assert_eq(player.humanoid_anim.epic_fight_motion, player.epic_fight_motion, "HumanoidAnimator binds PlayerController's EpicFightMotionSystem cleanly")
	player.epic_fight_motion.begin_attack("greatsword", 2)
	player.epic_fight_motion.tick(0.42, true)
	player.humanoid_anim.update(0.016, {
		"vel_local": Vector3.ZERO,
		"max_speed": 7.5,
		"on_floor": true,
	})
	assert_true(not player.humanoid_anim.last_epic_fight_offsets.is_empty(), "HumanoidAnimator samples EpicFightMotionSystem pose offsets during update()")
	assert_eq(player.toggle_combat_stance(), EpicFightMotionSystem.STANCE_EXPLORATION, "PlayerController.toggle_combat_stance() toggles back to Exploration")


func test_spawner_exclusion_sphere_safe_zone_and_light_levels() -> void:
	var spawner: CreatureSpawningSystem = track_node(SpawnerScript.new()) as CreatureSpawningSystem
	assert_approx(CreatureSpawningSystem.MIN_PLAYER_SPAWN_DIST, 24.0, 0.001, "MIN_PLAYER_SPAWN_DIST is 24.0m")
	assert_approx(CreatureSpawningSystem.MAX_SPAWN_DIST, 128.0, 0.001, "MAX_SPAWN_DIST is 128.0m")
	assert_approx(CreatureSpawningSystem.SOFT_DESPAWN_DIST, 32.0, 0.001, "SOFT_DESPAWN_DIST is 32.0m")
	assert_approx(CreatureSpawningSystem.TOWN_SAFE_ZONE_RADIUS, 50.0, 0.001, "TOWN_SAFE_ZONE_RADIUS is 50.0m")

	var player_pos := Vector3(120.0, 0.0, 0.0)
	# 1. Inside 24m player exclusion sphere -> rejected
	var too_close := spawner.is_valid_spawn_position(player_pos + Vector3(15.0, 0.0, 0.0), player_pos, "hostile", 3)
	assert_false(bool(too_close["valid"]), "Rejects spawn closer than 24m to player")
	assert_eq(String(too_close["reason"]), "too_close_to_player", "Reason is too_close_to_player")

	# 2. Beyond 128m active spawn shell -> rejected
	var too_far := spawner.is_valid_spawn_position(player_pos + Vector3(145.0, 0.0, 0.0), player_pos, "hostile", 3)
	assert_false(bool(too_far["valid"]), "Rejects spawn beyond 128m active shell")
	assert_eq(String(too_far["reason"]), "outside_spawn_shell", "Reason is outside_spawn_shell")

	# 3. Inside 50m Dawnlight Town / Academy Safe Zone -> hostile ALWAYS rejected even if > 24m from player & dark
	var near_town_player := Vector3(60.0, 0.0, 0.0)
	var in_town := spawner.is_valid_spawn_position(Vector3(20.0, 0.0, 0.0), near_town_player, "hostile", 2)
	assert_false(bool(in_town["valid"]), "NEVER spawns hostiles inside 50m Dawnlight Town Safe Zone")
	assert_eq(String(in_town["reason"]), "inside_town_safe_zone", "Reason is inside_town_safe_zone")

	# 4. Light-level rules: Day (15) vs Night (4) vs Cave (3) vs Torch (14)
	var day_time := 600.0 # Noon (day phase)
	var night_time := 1100.0 # Deep night phase
	var wild_pos := Vector3(160.0, 0.0, 0.0)
	var day_light := spawner.compute_light_level(wild_pos, day_time, false)
	var night_light := spawner.compute_light_level(wild_pos, night_time, false)
	var cave_light := spawner.compute_light_level(wild_pos, day_time, true)
	assert_true(day_light >= 9, "Daytime sunlight is >= 9 (got %d)" % day_light)
	assert_true(night_light <= 7, "Nighttime light is <= 7 (got %d)" % night_light)
	assert_true(cave_light <= 4, "Unlit cave defaults to <= 4 even at noon (got %d)" % cave_light)

	# Hostile rejected in bright day, accepted at night/cave
	var host_day := spawner.is_valid_spawn_position(wild_pos, player_pos, "hostile", day_light)
	assert_false(bool(host_day["valid"]), "Hostile rejected when light_level > 7")
	var host_night := spawner.is_valid_spawn_position(wild_pos, player_pos, "hostile", night_light)
	assert_true(bool(host_night["valid"]), "Hostile accepted in 24..128m shell outside Safe Zone at night (light <= 7)")

	# Passive accepted in day (>= 9), rejected at night (<= 7)
	var pass_day := spawner.is_valid_spawn_position(wild_pos, player_pos, "passive", day_light)
	assert_true(bool(pass_day["valid"]), "Passive wildlife accepted in daylight (light >= 9)")
	var pass_night := spawner.is_valid_spawn_position(wild_pos, player_pos, "passive", night_light)
	assert_false(bool(pass_night["valid"]), "Passive wildlife rejected in dark (light < 9)")

	# Nearby torch raises night/cave light level above 7 and blocks hostile spawning!
	spawner.register_light_source("campfire_01", wild_pos, 15, 24.0, "campfire")
	var lit_night := spawner.compute_light_level(wild_pos, night_time, false)
	assert_true(lit_night >= 14, "Campfire raises local night light to >= 14 (got %d)" % lit_night)
	var host_lit := spawner.is_valid_spawn_position(wild_pos, player_pos, "hostile", lit_night)
	assert_false(bool(host_lit["valid"]), "Lit campfire prevents hostile spawn at night")


func test_spawner_biome_packs_insomnia_caps_and_despawn_persistence() -> void:
	var spawner: CreatureSpawningSystem = track_node(SpawnerScript.new()) as CreatureSpawningSystem
	var sleep_sys: SleepAndInsomniaSystem = track_node(SleepScript.new()) as SleepAndInsomniaSystem
	spawner.sleep_system = sleep_sys

	# 1. Verify all 8 biome tables spawn real CreatureAssetLibrary species in packs of 1..4
	var required_biomes: Array[String] = [
		"Dawnlight Wilderness",
		"Emerald Whisperwoods",
		"Sunscorch Desert",
		"Frostpeak Tundra",
		"Tinkertown",
		"Harbor / Ocean",
		"Obsidian Ashlands",
		"Natural Caves",
	]
	for b in required_biomes:
		var pack := spawner.roll_biome_pack(b, 3, "", 42)
		assert_false(pack.is_empty(), "Biome '%s' rolls a valid dark pack" % b)
		var sp := String(pack.get("species", ""))
		assert_true(CreatureAssetLibrary.has_species(sp), "Rolled species '%s' in '%s' exists in CreatureAssetLibrary" % [sp, b])
		var psize := int(pack.get("pack_size", 0))
		assert_true(psize >= 1 and psize <= 4, "Pack size in '%s' is 1..4 (got %d)" % [b, psize])
		assert_eq((pack.get("members", []) as Array).size(), psize, "Member array matches pack_size")

	# 2. Separate canonical mob caps + exact Insomnia +0.5/3d multiplier
	assert_eq(CreatureSpawningSystem.get_canonical_mob_cap("hostile"), 70, "Canonical HOSTILE cap is 70")
	assert_eq(CreatureSpawningSystem.get_canonical_mob_cap("passive"), 15, "Canonical PASSIVE cap is 15")
	assert_eq(CreatureSpawningSystem.get_canonical_mob_cap("aquatic"), 12, "Canonical AQUATIC cap is 12")
	assert_eq(CreatureSpawningSystem.get_canonical_mob_cap("ambient"), 10, "Canonical AMBIENT cap is 10")

	sleep_sys.set_days_without_sleep(0)
	assert_approx(spawner.get_insomnia_hostile_multiplier(), 1.0, 0.001, "Day 0 insomnia multiplier is 1.0x")
	sleep_sys.set_days_without_sleep(3)
	assert_approx(spawner.get_insomnia_hostile_multiplier(), 1.5, 0.001, "Day 3 insomnia multiplier is 1.5x")
	sleep_sys.set_days_without_sleep(6)
	assert_approx(spawner.get_insomnia_hostile_multiplier(), 2.0, 0.001, "Day 6 insomnia multiplier is 2.0x")
	assert_approx(spawner.get_effective_hostile_spawn_rate(1.0), 2.0, 0.001, "Hostile spawn rate multiplies by 2.0x at Day 6")
	assert_eq(spawner.get_effective_mob_cap("passive", true), 15, "Passive cap unaffected by insomnia")

	# 3. Despawn rules: <= 32m keep, > 32m soft despawn (unengaged), > 128m instant despawn
	var ppos := Vector3.ZERO
	var near_mob := {"species": "Thorn_Raptor", "pos": Vector3(28.0, 0.0, 0.0), "engaged": false, "idle_sec": 60.0}
	var mid_mob := {"species": "Thorn_Raptor", "pos": Vector3(55.0, 0.0, 0.0), "engaged": false, "idle_sec": 35.0}
	var mid_engaged := {"species": "Thorn_Raptor", "pos": Vector3(55.0, 0.0, 0.0), "engaged": true, "idle_sec": 60.0}
	var far_mob := {"species": "Thorn_Raptor", "pos": Vector3(140.0, 0.0, 0.0), "engaged": false, "idle_sec": 0.0}
	assert_eq(spawner.evaluate_despawn(near_mob, ppos), "keep", "Mob <= 32m never despawns")
	assert_eq(spawner.evaluate_despawn(mid_mob, ppos), "soft_despawn", "Unengaged idle mob > 32m soft-despawns")
	assert_eq(spawner.evaluate_despawn(mid_engaged, ppos), "keep", "Engaged mob > 32m does not soft-despawn")
	assert_eq(spawner.evaluate_despawn(far_mob, ppos), "instant_despawn", "Non-persistent mob > 128m instant-despawns")

	# 4. Persistence: Bosses, Shiny!, Tamed, and Named creatures NEVER despawn even at 500m!
	var boss_mob := {"species": "Alpha_Taros_Rex", "pos": Vector3(500.0, 0.0, 0.0), "is_boss": true}
	var shiny_mob := {"species": "Frost_Direwolf", "pos": Vector3(500.0, 0.0, 0.0), "is_shiny": true, "shiny_variant": "Solar-Gilded"}
	var tamed_mob := {"species": "Glimmer_Stag", "pos": Vector3(500.0, 0.0, 0.0), "is_tamed": true}
	var named_mob := {"species": "Mossback_Strider", "pos": Vector3(500.0, 0.0, 0.0), "custom_name": "Bramble"}
	assert_eq(spawner.evaluate_despawn(boss_mob, ppos), "keep", "Boss creature NEVER despawns")
	assert_eq(spawner.evaluate_despawn(shiny_mob, ppos), "keep", "Shiny! creature NEVER despawns")
	assert_eq(spawner.evaluate_despawn(tamed_mob, ppos), "keep", "Tamed creature NEVER despawns")
	assert_eq(spawner.evaluate_despawn(named_mob, ppos), "keep", "Named creature NEVER despawns")

	# 5. Menu-safe freeze: tick_spawner does nothing when is_menu_or_paused == true
	var menu_res := spawner.tick_spawner(10.0, Vector3(120.0, 0.0, 0.0), 1100.0, true, "Emerald Whisperwoods")
	assert_false(bool(menu_res["spawned"]), "tick_spawner spawns ZERO creatures during menu_safe_mode / pause")

	# 6. WorldManager integration check
	var wld: WorldManager = track_child(WorldScript.new()) as WorldManager
	assert_not_null(wld.creature_spawner, "WorldManager mounts CreatureSpawningSystem")
