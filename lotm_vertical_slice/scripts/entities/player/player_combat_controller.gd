class_name PlayerCombatController
extends RefCounted

## Handles 3-hit combo melee/ranged combat, motion pose sampling, weapon trail arcs,
## dodge rolls, target locking, parries, incoming damage evaluation, and respawning.

var _player: PlayerController

func _init(player_ref: PlayerController) -> void:
	_player = player_ref

func tick_timers(delta: float) -> void:
	if _player.attack_cooldown > 0.0:
		_player.attack_cooldown = maxf(0.0, _player.attack_cooldown - delta)
	if _player.dash_cooldown > 0.0:
		_player.dash_cooldown = maxf(0.0, _player.dash_cooldown - delta)
	if _player.combo_reset_timer > 0.0:
		_player.combo_reset_timer = maxf(0.0, _player.combo_reset_timer - delta)
		if _player.combo_reset_timer <= 0.0:
			_player.combo_step = 0
	if _player.dodge_iframe_timer > 0.0:
		_player.dodge_iframe_timer = maxf(0.0, _player.dodge_iframe_timer - delta)
	if _player.perfect_dodge_buff_timer > 0.0:
		_player.perfect_dodge_buff_timer = maxf(0.0, _player.perfect_dodge_buff_timer - delta)
	if _player.spell_weave_timer > 0.0:
		_player.spell_weave_timer = maxf(0.0, _player.spell_weave_timer - delta)
	if _player.rift_ambush_timer > 0.0:
		_player.rift_ambush_timer = maxf(0.0, _player.rift_ambush_timer - delta)
	if _player.duelist_crit_timer > 0.0:
		_player.duelist_crit_timer = maxf(0.0, _player.duelist_crit_timer - delta)
	if _player.archon_buff_timer > 0.0:
		_player.archon_buff_timer = maxf(0.0, _player.archon_buff_timer - delta)

func update_lock_on_facing(delta: float) -> void:
	if is_instance_valid(_player.locked_target) and not _player.ui_blocking_input:
		if _player.global_position.distance_to(_player.locked_target.global_position) > 32.0:
			_player.locked_target = null
		else:
			var to_t: Vector3 = _player.locked_target.global_position - _player.global_position
			to_t.y = 0.0
			if to_t.length() > 0.2:
				var desired_yaw: float = atan2(-to_t.x, -to_t.z)
				_player.rotation.y = lerp_angle(_player.rotation.y, desired_yaw, delta * 10.0)

func toggle_target_lock() -> void:
	if is_instance_valid(_player.locked_target):
		_player.locked_target = null
		_player.status_message.emit("Target Lock Released.")
		return
	var best: EnemyEntity = null
	var best_d: float = 28.0
	for node in _player.get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e: EnemyEntity = node as EnemyEntity
			var d: float = _player.global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	if best:
		_player.locked_target = best
		_player.status_message.emit("Locked onto [%s]!" % best.tier)
	else:
		_player.status_message.emit("No enemy within 28m to lock onto.")

func perform_blox_dash() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if _player.dash_cooldown > 0.0 or (_player._last_dash_ms > 0 and (now_ms - _player._last_dash_ms) < 250):
		return
	var dash_cost: float = _player.skill_tree.get_dodge_stamina_cost() if _player.skill_tree else 18.0
	if _player.progression and _player.progression.stamina < dash_cost:
		_player.status_message.emit("Not enough Stamina to Dodge!")
		return
	if _player.progression:
		_player.progression.stamina -= dash_cost
	_player._last_dash_ms = now_ms
	_player.dash_cooldown = 0.85
	_player.dodge_iframe_timer = 0.35

	var input_vec := Vector2.ZERO
	if Input.is_action_pressed("move_forward"): input_vec.y -= 1.0
	if Input.is_action_pressed("move_back"): input_vec.y += 1.0
	if Input.is_action_pressed("move_left"): input_vec.x -= 1.0
	if Input.is_action_pressed("move_right"): input_vec.x += 1.0
	if input_vec.length() < 0.05:
		var pads: PackedInt32Array = Input.get_connected_joypads()
		if not pads.is_empty():
			var lx: float = Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X)
			var ly: float = Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y)
			var dodge_stick: Vector2 = ControllerConfig.process_stick(Vector2(lx, ly), _player.pad_left_deadzone, _player.pad_outer_deadzone, "Linear")
			if dodge_stick.length() > 0.0:
				input_vec = dodge_stick
		elif _player.crossplay and _player.crossplay.virtual_move_axis.length() > 0.05:
			input_vec = _player.crossplay.virtual_move_axis
	var dodge_dir: Vector3 = (_player.transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	if dodge_dir.length() < 0.1:
		dodge_dir = -_player.transform.basis.z.normalized()
	_player.velocity = dodge_dir * 19.5 + Vector3(0, 2.0, 0)
	if _player.humanoid_anim:
		_player.humanoid_anim.trigger_dodge()
	if _player.world:
		_player.world.spawn_vfx_burst(_player.global_position + Vector3(0, 0.8, 0), Color(0.82, 0.92, 1.0, 0.55), 0.55)
	_player.status_message.emit("Dodge Roll [i-Frames]!")

func trigger_parry_stance() -> void:
	if _player.combat == null:
		return
	var bonus: float = _player.skill_tree.get_parry_window_bonus() if _player.skill_tree else 0.0
	if _player.racial and _player.racial.buff_remaining > 0.0 and _player.racial.active_race == "SYLVAN_ELF":
		bonus += 0.08 * (_player.skill_tree.get_racial_potency_mult() if _player.skill_tree else 1.0)
	_player.combat.trigger_parry(bonus)
	if _player.humanoid_anim:
		_player.humanoid_anim.trigger_parry()

func start_combat_motion(weapon_name: String, weapon_type: String) -> void:
	_player.active_motion_profile = CombatMotionProfiles.get_profile(weapon_name, weapon_type)
	_player.motion_duration = float(_player.active_motion_profile.get("duration", 0.36))
	_player.motion_elapsed = 0.0
	_player.motion_active = true
	_player._slash_trail_emitted = false
	_player.swing_anim_timer = _player.motion_duration

func emit_weapon_trail_arc() -> void:
	if _player.world == null or not _player.is_inside_tree():
		return
	var style: String = String(_player.active_motion_profile.get("style", "blade"))
	if style in ["firearm", "pistol", "long_firearm", "heavy_firearm", "bow", "crossbow"]:
		return
	var forward: Vector3 = -_player.transform.basis.z.normalized()
	var reach: float = float(_player.active_motion_profile.get("reach", 1.0))
	var evo_tier: int = _player.get_evolution_vfx_tier()
	var seq_rank: int = _player.progression.sequence_rank if _player.progression != null else 10
	var seq_factor: float = clampf(float(10 - clampi(seq_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var pal: Dictionary = _player.get_active_pathway_vfx_colors()
	var core_col := Color(0.918, 0.878, 0.800)
	var trail_col := Color(0.784, 0.608, 0.235)
	if _player.progression != null and _player.progression.pathway != "Unawakened Mortal":
		trail_col = (pal.get("emissive", trail_col) as Color).lerp(trail_col, 0.25 if seq_factor > 0.2 else 0.5)
		core_col = core_col.lerp(pal.get("emissive", core_col) as Color, seq_factor * 0.35)
	if _player.aura_haki != null and _player.aura_haki.armament_active:
		trail_col = trail_col.lerp(_player.aura_haki.get_armament_vfx_color(seq_rank), 0.72)

	var roll_deg: float = -22.0 if _player.combo_step == 1 else (24.0 if _player.combo_step == 2 else -8.0)
	var arc_rad: float = 2.35 if _player.combo_step < 3 else 3.15
	var arc_radius: float = (1.55 + reach * 0.45) * (1.0 + seq_factor * 0.28 + float(evo_tier) * 0.08) * (1.25 if _player.combo_step == 3 else 1.0)
	var arc_thick: float = 0.24 if _player.combo_step < 3 else 0.36
	var hdr: float = (1.95 if _player.combo_step < 3 else 2.55) + seq_factor * 0.75
	var swing_basis: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(roll_deg))
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.18, 0.0) + forward * (0.35 * reach)
	_player.world.spawn_slash_arc_vfx(origin, swing_basis, core_col, trail_col, arc_radius, arc_thick, arc_rad, 0.18, _player.combo_step == 2, hdr)
	if _player.combo_step == 3 and evo_tier >= 2:
		_player.world.spawn_shockwave_ring(_player.global_position + forward * 1.4 + Vector3(0.0, 0.22, 0.0), trail_col, arc_radius * 0.95, 0.22, Vector3.UP, core_col, hdr)

func update_player_motion(delta: float, cam_ctrl: PlayerCameraController) -> void:
	if _player.swing_anim_timer > 0.0:
		_player.swing_anim_timer = maxf(0.0, _player.swing_anim_timer - delta)
	cam_ctrl.update_shake(delta)
	if not _player.motion_active:
		return

	_player.motion_elapsed += delta
	var phase: float = clampf(_player.motion_elapsed / maxf(_player.motion_duration, 0.001), 0.0, 1.0)
	if not _player._slash_trail_emitted and phase >= float(_player.active_motion_profile.get("windup_end", 0.30)):
		_player._slash_trail_emitted = true
		emit_weapon_trail_arc()
	var pose: Dictionary = CombatMotionProfiles.sample_pose(_player.active_motion_profile, phase, _player.combo_step)
	if _player.right_shoulder:
		_player.right_shoulder.rotation = pose["right_shoulder"] as Vector3
	if _player.left_shoulder:
		_player.left_shoulder.rotation = pose["left_shoulder"] as Vector3
	if _player.left_hip and _player.right_hip:
		_player.left_hip.rotation.x = float(pose["leg_swing"])
		_player.right_hip.rotation.x = -float(pose["leg_swing"])
	if _player.avatar_root:
		_player.avatar_root.rotation.x = float((pose["torso"] as Vector3).z) * 0.45
		_player.avatar_root.rotation.z = float((pose["torso"] as Vector3).x) * 0.45
	if _player.head_joint:
		_player.head_joint.rotation = pose["head"] as Vector3
	if _player.weapon_joint:
		_player.weapon_joint.rotation = Vector3(
			float((pose["right_shoulder"] as Vector3).z) * 0.22,
			float((pose["right_shoulder"] as Vector3).y) * 0.12,
			float(pose["weapon_roll"])
		)

	if phase >= 1.0:
		_player.motion_active = false
		_player.active_motion_profile.clear()

func perform_attack() -> void:
	if _player.attack_cooldown > 0.0 or _player.melee_impact_pending or _player.combat == null or _player.progression == null:
		return
	var attack_spec: Dictionary = _resolve_attack_weapon_spec()
	var is_ranged: bool = bool(attack_spec["is_ranged"])
	var max_range: float = float(attack_spec["max_range"])
	var label_name: String = String(attack_spec["label_name"])
	var wtype: String = String(attack_spec["wtype"])
	var motion_weapon_name: String = String(attack_spec["motion_weapon_name"])

	var motion_profile: Dictionary = CombatMotionProfiles.get_profile(motion_weapon_name, wtype)
	var motion_reach: float = float(motion_profile.get("reach", 1.0))
	if not is_ranged:
		max_range = maxf(max_range, 4.4 + motion_reach * 0.34)
	_player.attack_cooldown = maxf(_player.attack_cooldown, float(motion_profile.get("duration", 0.36)) * 0.86)

	_player.combo_step = (_player.combo_step % 3) + 1
	_player.combo_reset_timer = 1.45
	start_combat_motion(motion_weapon_name, wtype)
	if _player.humanoid_anim:
		_player.humanoid_anim.trigger_combo(_player.combo_step)
	var attack_forward: Vector3 = -_player.transform.basis.z.normalized()
	if _player.crossplay:
		_player._network_action_nonce += 1
		var target_position: Vector3 = _player.global_position + attack_forward * 4.0
		if is_instance_valid(_player.locked_target):
			target_position = _player.locked_target.global_position
		_player.crossplay.submit_authoritative_combat_action("attack", target_position, _player._network_action_nonce)

	var mods: Dictionary = _consume_attack_combo_modifiers(wtype)
	var combo_mult: float = float(mods["combo_mult"])
	var guard_break: float = float(mods["guard_break"])
	var torpor_mult: float = float(mods["torpor_mult"])
	var combo_tag: String = String(mods["combo_tag"])

	if is_ranged:
		_execute_ranged_attack(label_name, wtype, max_range, attack_forward, combo_mult, guard_break, torpor_mult, combo_tag)
		return

	_player.melee_impact_pending = true
	var impact_delay: float = _player.motion_duration * clampf(float(motion_profile.get("impact", 0.62)), 0.05, 0.95)
	await _player.get_tree().create_timer(impact_delay).timeout
	if not is_instance_valid(_player):
		return
	_player.melee_impact_pending = false
	_execute_melee_cleave(label_name, max_range, combo_mult, guard_break, torpor_mult, combo_tag)

func _resolve_attack_weapon_spec() -> Dictionary:
	var is_ranged: bool = false
	var max_range: float = 4.4
	var label_name: String = "Combat Strike"
	var wtype: String = ""
	var motion_weapon_name: String = "Iron Knuckle Gauntlets"
	if _player.combat.active_slot == 2 and _player.combat.has_any_weapon():
		var w: Dictionary = _player.combat.get_equipped_weapon()
		label_name = String(w["name"])
		wtype = String(w["type"])
		motion_weapon_name = label_name
		is_ranged = wtype in ["firearm", "bow", "crossbow", "arcane"]
		_player.attack_cooldown = 0.22 if wtype == "firearm" else 0.30
		max_range = 75.0 if is_ranged else 4.6
		if wtype in ["bow", "crossbow"]:
			_player._bow_draw_timer = 0.28
			_player._update_equipped_weapon_shot_flex(0.0, true)
	elif _player.combat.active_slot == 4:
		label_name = "%s Bolt" % _player.progression.pathway
		motion_weapon_name = "Dragonsteel Astral Blade"
		wtype = "arcane"
		is_ranged = true
		_player.attack_cooldown = 0.34
		max_range = 60.0
	else:
		_player.attack_cooldown = 0.26
	if _player.skill_tree and (_player.combat.active_slot == 1 or wtype in ["gauntlet", "claw"]):
		_player.attack_cooldown *= _player.skill_tree.get_brawler_cooldown_mult()
	return {
		"is_ranged": is_ranged,
		"max_range": max_range,
		"label_name": label_name,
		"wtype": wtype,
		"motion_weapon_name": motion_weapon_name
	}

func _consume_attack_combo_modifiers(wtype: String) -> Dictionary:
	var combo_mult: float = 1.0 if _player.combo_step == 1 else (1.25 if _player.combo_step == 2 else 1.70)
	if _player.combo_step == 3 and _player.skill_tree:
		combo_mult *= _player.skill_tree.get_heavy_finisher_mult()
	if _player.skill_tree:
		combo_mult *= _player.skill_tree.get_aerial_damage_mult(not _player.is_on_floor())
	var arm_active: bool = _player.aura_haki != null and _player.aura_haki.armament_active
	var guard_break: float = (1.0 if _player.combo_step < 3 else 2.25) * (_player.skill_tree.get_guard_break_mult(false, not _player.is_on_floor(), arm_active) if _player.skill_tree else 1.0)
	var torpor_mult: float = _player.skill_tree.get_torpor_mult(_player.combo_step == 3, false) if _player.skill_tree else 1.0
	if wtype == "gauntlet":
		torpor_mult *= 1.35
	var combo_tag: String = (["Slash I", "Cleave II", "HEAVY FINISHER III"][_player.combo_step - 1]) as String
	if _player.perfect_dodge_buff_timer > 0.0:
		combo_mult *= (_player.skill_tree.get_perfect_dodge_counter_mult() if _player.skill_tree else 1.35)
		_player.perfect_dodge_buff_timer = 0.0
		combo_tag += " + COUNTER!"
	if _player.rift_ambush_timer > 0.0:
		combo_mult *= 1.25
		_player.rift_ambush_timer = 0.0
		combo_tag += " + AMBUSH!"
	if _player.duelist_crit_timer > 0.0:
		combo_mult *= 1.25
		_player.duelist_crit_timer = 0.0
		combo_tag += " + DUELIST!"
	if _player.archon_buff_timer > 0.0:
		combo_mult *= 1.25
		_player.archon_buff_timer = 0.0
		combo_tag += " + ARCHON!"
	return {
		"combo_mult": combo_mult,
		"guard_break": guard_break,
		"torpor_mult": torpor_mult,
		"combo_tag": combo_tag
	}

func _execute_ranged_attack(
	label_name: String,
	wtype: String,
	max_range: float,
	attack_forward: Vector3,
	combo_mult: float,
	guard_break: float,
	torpor_mult: float,
	combo_tag: String
) -> void:
	var seq_factor: float = clampf(float(10 - clampi(_player.progression.sequence_rank, 0, 10)) / 10.0, 0.0, 1.0)
	if _player.world != null and _player.is_inside_tree() and wtype == "arcane":
		var pal: Dictionary = _player.get_active_pathway_vfx_colors()
		var p_em: Color = pal.get("emissive", Color(0.620, 0.400, 0.980)) as Color
		var p_core: Color = pal.get("core", Color(0.918, 0.878, 0.800)) as Color
		_player.world.spawn_slash_arc_vfx(_player.global_position + Vector3(0.0, 1.25, 0.0) + attack_forward * 0.9, _player.transform.basis, p_core, p_em, 1.3 + seq_factor * 0.7, 0.25, 2.0, 0.16, _player.combo_step == 2, 2.1 + seq_factor * 0.7)
	var hit: Dictionary = _player._raycast_from_camera(max_range)
	if not hit.is_empty():
		var collider: Object = hit["collider"] as Object
		if collider is EnemyEntity:
			var enemy: EnemyEntity = collider as EnemyEntity
			var had_shield: bool = enemy.shield_hp > 0.0
			var hit_pos: Vector3 = hit["position"] as Vector3
			var is_headshot: bool = float(hit_pos.y) > (enemy.global_position.y + 1.35)
			var dmg: float = _player.combat.compute_attack_damage(_player.progression, is_headshot, combo_mult)
			var kb_dir: Vector3 = (enemy.global_position - _player.global_position).normalized()
			enemy.take_damage(dmg, kb_dir * 8.0, "", guard_break, torpor_mult)
			_player.spell_weave_timer = 1.25
			if _player.combat.active_slot == 4 and _player.skill_tree and _player.skill_tree.has_archon_weave():
				_player.archon_buff_timer = 4.0
			if _player.skill_tree and _player.skill_tree.has_spirit_siphon():
				_player.progression.spirituality = minf(_player.progression.max_spirituality, _player.progression.spirituality + 8.0)
				_player.progression.stats_changed.emit()
			if _player.world:
				var hit_col := Color(1.0, 0.85, 0.35, 0.85)
				if wtype == "arcane":
					hit_col = _player.get_active_pathway_vfx_colors().get("emissive", hit_col) as Color
				_player.world.spawn_vfx_burst(hit_pos, hit_col, 0.55 + seq_factor * 0.35)
			var tag: String = " [HEADSHOT!]" if is_headshot else ""
			_player.combat_hit_landed.emit(enemy)
			if _player.combat_feedback:
				if had_shield and enemy.shield_hp <= 0.0:
					_player.combat_feedback.trigger_shield_shatter_feedback(hit_pos, 1.0 + float(_player.get_evolution_vfx_tier()) * 0.16)
				else:
					_player.combat_feedback.register_hit(dmg, hit_pos, _player.combo_step == 3, "finisher" if _player.combo_step == 3 else "strike")
			_player.status_message.emit("%s (%s) hit %s for %.0f dmg%s" % [label_name, combo_tag, enemy.tier, dmg, tag])
			return
	_player.status_message.emit("Fired %s" % label_name)

func _execute_melee_cleave(
	label_name: String,
	max_range: float,
	combo_mult: float,
	guard_break: float,
	torpor_mult: float,
	combo_tag: String
) -> void:
	var forward: Vector3 = -_player.transform.basis.z.normalized()
	_player.velocity += forward * (4.5 if _player.combo_step < 3 else 7.5)
	var melee_hits: int = 0
	var landed_enemy: EnemyEntity = null
	var any_shield_shattered: bool = false
	var shattered_pos := Vector3.ZERO
	var dmg: float = _player.combat.compute_attack_damage(_player.progression, false, combo_mult)
	if _player.aura_haki:
		dmg *= _player.aura_haki.get_armament_damage_mult()
	if _player.skill_tree:
		dmg *= _player.skill_tree.get_melee_damage_mult()
	for node in _player.get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e: EnemyEntity = node as EnemyEntity
			var to_e: Vector3 = e.global_position - _player.global_position
			var d: float = to_e.length()
			if d <= max_range and (d < 1.8 or forward.dot(to_e.normalized()) > 0.25):
				if landed_enemy == null:
					landed_enemy = e
				var had_shield: bool = e.shield_hp > 0.0
				var kb_strength: float = 7.0 if _player.combo_step < 3 else 14.5
				e.take_damage(dmg, to_e.normalized() * kb_strength, "", guard_break, torpor_mult)
				if had_shield and e.shield_hp <= 0.0 and not any_shield_shattered:
					any_shield_shattered = true
					shattered_pos = e.global_position + Vector3(0.0, 1.2, 0.0)
				if _player.combo_step == 3 and _player.skill_tree and _player.skill_tree.has_sovereign_heavy_stagger():
					e.stun_timer = maxf(e.stun_timer, 0.7)
				melee_hits += 1
				_player.spell_weave_timer = 1.25
				if _player.skill_tree and _player.skill_tree.has_spirit_siphon():
					_player.progression.spirituality = minf(_player.progression.max_spirituality, _player.progression.spirituality + 8.0)
				if _player.aura_haki:
					_player.aura_haki.record_armament_hit(1)
	if _player.combo_step == 3 and _player.skill_tree and _player.skill_tree.has_juggernaut_shockwave():
		for node in _player.get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e: EnemyEntity = node as EnemyEntity
				if e.global_position.distance_to(_player.global_position) <= 7.5:
					var sk_kb: Vector3 = (e.global_position - _player.global_position).normalized() * 12.0
					e.take_damage(dmg * 0.45, sk_kb, "", guard_break * 1.2, torpor_mult)
		if _player.world:
			_player.world.spawn_vfx_burst(_player.global_position + Vector3(0, 0.6, 0), Color(1.0, 0.55, 0.15, 0.85), 1.6, true)
	if landed_enemy != null:
		_player.combat_hit_landed.emit(landed_enemy)
		if _player.combat_feedback:
			if any_shield_shattered:
				_player.combat_feedback.trigger_shield_shatter_feedback(shattered_pos, 1.0 + float(_player.get_evolution_vfx_tier()) * 0.18)
			else:
				_player.combat_feedback.register_hit(dmg, landed_enemy.global_position, _player.combo_step == 3, "finisher" if _player.combo_step == 3 else "strike")
	if melee_hits > 0 and _player.skill_tree and _player.skill_tree.has_spirit_siphon():
		_player.progression.stats_changed.emit()
	if _player.world:
		var evo_tier: int = _player.get_evolution_vfx_tier()
		var burst_col := Color(1.0, 0.78, 0.22, 0.82) if _player.combo_step == 3 else Color(0.92, 0.94, 1.0, 0.65)
		if _player.progression != null and _player.progression.sequence_rank <= 9:
			burst_col = burst_col.lerp(_player.get_active_pathway_vfx_colors().get("emissive", burst_col) as Color, 0.45)
		var melee_include_extras: bool = (_player.combat_feedback == null or landed_enemy == null)
		_player.world.spawn_vfx_burst(_player.global_position + forward * 1.8 + Vector3(0, 1.1, 0), burst_col, (0.95 if _player.combo_step == 3 else 0.55) * (1.0 + float(evo_tier) * 0.12), _player.combo_step == 3, forward, melee_include_extras)
	if melee_hits > 0:
		_player.status_message.emit("%s [%s] cleaved %d foe%s for %.0f dmg!" % [label_name, combo_tag, melee_hits, "" if melee_hits == 1 else "s", dmg])
	else:
		_player.status_message.emit("%s [%s]" % [label_name, combo_tag])

func receive_enemy_attack(raw_damage: float, attacker: EnemyEntity) -> void:
	if _player.combat == null or _player.progression == null or _player.creative_mode or _player.god_mode:
		return
	if _try_evade_incoming_hit():
		return

	var reflect_mult: float = _player.skill_tree.get_parry_reflect_mult() if _player.skill_tree else 1.0
	var eval: Dictionary = _player.combat.evaluate_incoming_hit(raw_damage, reflect_mult)
	var eval_res: String = String(eval.get("result", "HIT"))
	var dmg: float = float(eval["damage_taken"])
	var total_dr: float = _player.combat.get_armor_damage_reduction()
	if _player.skill_tree:
		total_dr += _player.skill_tree.get_damage_reduction_bonus()
	if _player.racial and _player.racial.buff_remaining > 0.0 and _player.racial.active_race == "DRAGONBORN":
		total_dr += 0.25 * (_player.skill_tree.get_racial_potency_mult() if _player.skill_tree else 1.0)
	dmg *= (1.0 - clampf(total_dr, 0.0, 0.80))
	if _player.aura_haki:
		dmg *= _player.aura_haki.get_armament_defense_mult()
	if _player.racial and _player.racial.buff_remaining > 0.0 and _player.racial.active_race == "IRONFORGE_DWARF":
		dmg *= 0.55
	_player.progression.hp = maxf(0.0, _player.progression.hp - dmg)

	if eval_res in ["CRITICAL_PARRY", "SEMI_PARRY"]:
		var parry_pos: Vector3 = (attacker.global_position + Vector3(0, 1.2, 0)) if is_instance_valid(attacker) else (_player.global_position + Vector3(0, 1.15, 0))
		if _player.combat_feedback != null:
			_player.combat_feedback.trigger_parry_feedback(parry_pos, eval_res == "CRITICAL_PARRY", float(eval["reflect_damage"]))
		elif _player.world != null:
			_player.world.spawn_vfx_burst(parry_pos, Color(0.784, 0.608, 0.235, 0.92), 1.4, true)
	elif _player.combat_feedback != null:
		_player.combat_feedback.register_hit(dmg, _player.global_position + Vector3(0, 1.1, 0), dmg >= 20.0)

	if dmg > 0.0:
		var hit_share: float = clampf(dmg / ProgressionSystem.BASE_MAX_HP, 0.0, 1.0)
		_player.pad_rumble(0.35 + hit_share, 0.15 + hit_share * 1.6, 0.18 + hit_share * 0.3)
	if float(eval["reflect_damage"]) > 0.0 and is_instance_valid(attacker):
		var kb: Vector3 = (attacker.global_position - _player.global_position).normalized() * 12.0
		if eval_res == "CRITICAL_PARRY":
			_player.pad_rumble(0.9, 0.6, 0.22)
			attacker.apply_parry_break(float(eval["reflect_damage"]), 2.2, kb)
			if _player.skill_tree and _player.skill_tree.has_blademaster_reset():
				_player.combat.skill_cooldowns["Z"] = 0.0
				_player.combat.skill_cooldowns["X"] = 0.0
				_player.duelist_crit_timer = 4.0
			if _player.story_system:
				_player.story_system.unlock_achievement("master_parry")
				_player.story_system.notify("parry", 1, _player.progression)
		else:
			attacker.take_damage(float(eval["reflect_damage"]), kb, "", 1.2)
			attacker.stun_timer = 0.6
	if _player.progression.hp <= 0.0:
		respawn_character()
	else:
		_player.progression.stats_changed.emit()

func _try_evade_incoming_hit() -> bool:
	if _player.racial and _player.racial.buff_remaining > 0.0 and _player.racial.active_race == "SPIRIT_KIN":
		var phase_chance: float = clampf(0.60 * (_player.skill_tree.get_racial_potency_mult() if _player.skill_tree else 1.0), 0.1, 0.9)
		if randf() < phase_chance:
			if _player.world:
				_player.world.spawn_vfx_burst(_player.global_position + Vector3(0, 1.1, 0), Color(0.65, 0.55, 1.0, 0.85), 1.1, true)
			_player.status_message.emit("Astral Veil Phase — Slipped past incoming strike!")
			return true
	if _player.aura_haki and _player.aura_haki.try_observation_dodge():
		if _player.skill_tree and _player.skill_tree.has_sage_dodge_heal():
			_player.progression.hp = minf(_player.progression.max_hp, _player.progression.hp + _player.progression.max_hp * 0.10)
			_player.progression.stats_changed.emit()
		if _player.world:
			var obs_col: Color = _player.aura_haki.get_observation_vfx_color(_player.progression.sequence_rank)
			_player.world.spawn_vfx_burst(_player.global_position + Vector3(0, 1.1, 0), obs_col, 1.2 + float(_player.get_evolution_vfx_tier()) * 0.15, true)
		return true
	if _player.dodge_iframe_timer > 0.0:
		_player.perfect_dodge_buff_timer = 3.0
		var stam_restore: float = _player.skill_tree.get_perfect_dodge_stamina_restore() if _player.skill_tree else 25.0
		_player.progression.stamina = minf(_player.progression.max_stamina, _player.progression.stamina + stam_restore)
		if _player.skill_tree and _player.skill_tree.has_blademaster_reset():
			_player.combat.skill_cooldowns["Z"] = 0.0
			_player.combat.skill_cooldowns["X"] = 0.0
			_player.duelist_crit_timer = 4.0
		if _player.world:
			_player.world.spawn_vfx_burst(_player.global_position + Vector3(0, 1.1, 0), Color(0.35, 0.95, 1.0, 0.85), 1.1, true)
		if _player.story_system:
			_player.story_system.unlock_achievement("perfect_dodge")
			_player.story_system.notify("dodge", 1, _player.progression)
		_player.pad_rumble(0.5, 0.0, 0.12)
		_player.status_message.emit("PERFECT DODGE! (+%.0f Stamina & Counter Buff!)" % stam_restore)
		return true
	return false

func respawn_character() -> String:
	if not _player.active_vehicle.is_empty():
		_player.exit_active_vehicle()
	if _player.active_mount != null and is_instance_valid(_player.active_mount):
		_player.exit_active_mount()
	_player.is_grappling = false
	_player._grapple_launch_timer = 0.0
	_player._grapple_recoil_timer = 0.0
	_player._grapple_fov_kick = 0.0
	_player._fov_impulse_timer = 0.0
	_player._fov_impulse_deg = 0.0
	if _player.grapple_rope != null:
		_player.grapple_rope.visible = false
	if _player._grapple_hook_head != null:
		_player._grapple_hook_head.visible = false
	if _player.progression != null:
		_player.progression.hp = _player.progression.max_hp
		_player.progression.stamina = _player.progression.max_stamina
		_player.progression.spirituality = _player.progression.max_spirituality
		_player.progression.stats_changed.emit()
	if _player.world != null:
		_player.world.update_chunks_around(_player.respawn_position)
	if _player.is_inside_tree():
		_player.global_position = _player.respawn_position
	else:
		_player.position = _player.respawn_position
	_player.velocity = Vector3.ZERO
	var msg: String = "Respawned at Camp Bed / Hub Bed (Inventory Kept)!"
	_player.status_message.emit(msg)
	return msg
