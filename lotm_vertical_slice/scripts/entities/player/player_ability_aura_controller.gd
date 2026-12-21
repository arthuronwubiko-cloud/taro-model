class_name PlayerAbilityAuraController
extends RefCounted

## Handles Blox skills (Z/X/C), racial bloodline abilities, Armament/Observation Aura visuals,
## and Pathway Evolution visual progression (cuffs, motes, dorsal crest, astral halo, sovereign mantle).

var _player: PlayerController

func _init(player_ref: PlayerController) -> void:
	_player = player_ref

func get_evolution_mastery_ratio() -> float:
	if _player.skill_tree != null:
		return clampf(float(_player.skill_tree.unlocked_nodes.size()) / float(maxi(1, SkillTreeSystem.NODES.size())), 0.0, 1.0)
	return _player._evo_mastery_ratio

func get_evolution_vfx_tier() -> int:
	var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
	var mastery: float = get_evolution_mastery_ratio()
	if _player.aura_haki != null:
		return _player.aura_haki.get_evolution_vfx_tier(s_rank, mastery)
	return EvolutionVfxUtils.compute_tier(s_rank, mastery)

func get_active_pathway_vfx_colors() -> Dictionary:
	var p_name: String = _player.progression.pathway if _player.progression != null else _player._evo_pathway_name
	var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
	return EvolutionVfxUtils.get_active_pathway_vfx_colors(p_name, s_rank)

func refresh_pathway_evolution_visuals(force: bool = false) -> void:
	var p_name: String = _player.progression.pathway if _player.progression != null else _player._evo_pathway_name
	var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
	var m_ratio: float = 0.0
	if _player.skill_tree != null:
		m_ratio = clampf(float(_player.skill_tree.unlocked_nodes.size()) / float(maxi(1, SkillTreeSystem.NODES.size())), 0.0, 1.0)
	elif _player.progression == null:
		m_ratio = _player._evo_mastery_ratio
	var armored: bool = _player.combat != null and not _player.combat.equipped_armor.is_empty()
	var sig: String = "%s|%d|%.2f|%s|%s" % [p_name, s_rank, m_ratio, _player.body_type, str(armored)]
	if not force and sig == _player._last_evo_signature:
		return
	_player._last_evo_signature = sig
	apply_pathway_evolution_visuals(p_name, s_rank, m_ratio)

func restore_pre_haki_materials() -> void:
	for m in _player._pre_haki_materials.keys():
		if is_instance_valid(m):
			(m as MeshInstance3D).material_override = _player._pre_haki_materials[m] as Material
	_player._pre_haki_materials.clear()

func make_glow_mat(col: Color, energy: float, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.metallic = 0.65
	m.roughness = 0.24
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func apply_pathway_evolution_visuals(pathway_name: String, seq_rank: int, mastery_ratio: float = 0.0) -> void:
	if _player.avatar_root == null:
		return
	if _player.evolution_visual_root == null:
		_player.evolution_visual_root = Node3D.new()
		_player.evolution_visual_root.name = "PathwayEvolutionRoot"
		_player.avatar_root.add_child(_player.evolution_visual_root)

	_player._evo_pathway_name = pathway_name if not pathway_name.is_empty() else "Unawakened Mortal"
	_player._evo_seq_rank = clampi(seq_rank, 0, 10)
	_player._evo_mastery_ratio = clampf(mastery_ratio, 0.0, 1.0)
	_player._last_evo_signature = "%s|%d|%.2f|%s|%s" % [_player._evo_pathway_name, _player._evo_seq_rank, _player._evo_mastery_ratio, _player.body_type, str(_player.combat != null and not _player.combat.equipped_armor.is_empty())]
	_clear_evolution_nodes()

	var pal: Dictionary = EvolutionVfxUtils.get_pathway_palette(_player._evo_pathway_name)
	var primary_col := Color(pal.get("primary", Color(0.16, 0.19, 0.26)))
	var accent_col := Color(pal.get("accent", Color(0.78, 0.61, 0.24)))
	var emissive_col := Color(pal.get("emissive", Color(0.62, 0.40, 0.98)))
	if _player._evo_pathway_name == "Unawakened Mortal" and _player._evo_mastery_ratio >= 0.85:
		accent_col = Color(0.78, 0.61, 0.24)
		emissive_col = Color(0.95, 0.80, 0.34)

	var haki_was_active: bool = _player.aura_haki != null and _player.aura_haki.armament_active
	if haki_was_active:
		restore_pre_haki_materials()

	var is_transcendent: bool = (_player._evo_seq_rank <= 3 or _player._evo_mastery_ratio >= 0.85)
	var is_mid_seq: bool = (not is_transcendent and (_player._evo_seq_rank <= 6 or _player._evo_mastery_ratio >= 0.55))
	var is_low_seq: bool = (not is_transcendent and not is_mid_seq and (_player._evo_seq_rank <= 9 or _player._evo_mastery_ratio >= 0.25))

	_apply_tier_coat_and_collar(primary_col, emissive_col, is_transcendent, is_mid_seq)
	_apply_eye_and_skin_glow(emissive_col, is_transcendent, is_mid_seq, is_low_seq)

	if not is_low_seq and not is_mid_seq and not is_transcendent:
		if _player._evo_mastery_ratio > 0.25:
			_add_martial_brass_crest()
		_finalize_aura_refresh(haki_was_active)
		return

	var trim_energy: float = 1.3 if is_low_seq else (1.8 if is_mid_seq else 2.5)
	var trim_mat: StandardMaterial3D = make_glow_mat(emissive_col, trim_energy, 1.0)
	_build_tier2_arcane_trims(emissive_col, trim_mat, trim_energy)
	if is_mid_seq or is_transcendent:
		_build_tier3_dorsal_crest(emissive_col, accent_col, trim_mat, trim_energy)
	if is_transcendent:
		_build_tier4_halo_and_mantle(primary_col, accent_col, emissive_col)
	_finalize_aura_refresh(haki_was_active)

func _clear_evolution_nodes() -> void:
	for c in _player.evolution_visual_root.get_children():
		c.queue_free()
	_player._evo_halo_group = null
	_player._evo_halo_rings.clear()
	_player._evo_orbit_rings.clear()
	_player._evo_motes.clear()
	_player._evo_dorsal_crest = null
	_player._evo_cuff_left = null
	_player._evo_cuff_right = null
	_player._evo_mantle_group = null

func _apply_tier_coat_and_collar(primary_col: Color, emissive_col: Color, is_transcendent: bool, is_mid_seq: bool) -> void:
	var armored: bool = _player.combat != null and not _player.combat.equipped_armor.is_empty()
	var base_col: Color = Color(_player.combat.equipped_armor.get("color", _player._base_coat_color)) if armored else _player._base_coat_color
	var coat_col: Color = base_col
	if is_transcendent and not armored:
		coat_col = base_col.lerp(primary_col, 0.72)
	elif is_mid_seq and not armored:
		coat_col = base_col.lerp(primary_col, 0.28)
	var coat_mat: StandardMaterial3D = _player._make_anime_mat(coat_col, 0.50 if is_transcendent else (0.55 if armored else 0.66), 0.62 if is_transcendent else 0.5, 0.35 if is_transcendent else (0.25 if armored else 0.0))
	if is_transcendent:
		coat_mat.emission_enabled = true
		coat_mat.emission = emissive_col
		coat_mat.emission_energy_multiplier = 0.16
	for coat_part in [_player.torso_mesh, _player.chest_relief_mesh, _player.collar_mesh, _player.lapels_mesh, _player.coat_mesh, _player.left_arm, _player.right_arm, _player.left_forearm, _player.right_forearm]:
		if coat_part:
			coat_part.material_override = coat_mat
	if _player.lapels_mesh and _player._resolve_attire_archetype() in ["agbada", "isiagu", "haori"]:
		_player.lapels_mesh.material_override = _player._make_anime_mat(_player._base_accent_color, 0.40, 0.5, 0.40)

	if _player.collar_mesh:
		if is_transcendent:
			_player.collar_mesh.scale = Vector3(1.06, 1.65, 1.06)
			_player.collar_mesh.position = Vector3(0.0, 1.495, 0.015)
		elif is_mid_seq:
			_player.collar_mesh.scale = Vector3(1.03, 1.45, 1.03)
			_player.collar_mesh.position = Vector3(0.0, 1.485, 0.012)
		else:
			_player.collar_mesh.scale = Vector3.ONE
			_player.collar_mesh.position = Vector3(0.0, 1.47, 0.01)

func _apply_eye_and_skin_glow(emissive_col: Color, is_transcendent: bool, is_mid_seq: bool, is_low_seq: bool) -> void:
	var eye_energy: float = 0.75
	var eye_col: Color = _player._base_eye_color
	var skin_rune_strength: float = 0.0
	if is_transcendent:
		var t: float = clampf(maxf(float(3 - _player._evo_seq_rank) / 3.0, (_player._evo_mastery_ratio - 0.85) / 0.15), 0.0, 1.0)
		eye_energy = lerpf(2.4, 3.2, t)
		eye_col = _player._base_eye_color.lerp(emissive_col, 0.90)
		skin_rune_strength = lerpf(1.05, 1.65, t)
	elif is_mid_seq:
		var t: float = clampf(float(6 - _player._evo_seq_rank) / 2.0, 0.0, 1.0)
		eye_energy = lerpf(1.75, 2.15, t)
		eye_col = _player._base_eye_color.lerp(emissive_col, 0.72)
		skin_rune_strength = lerpf(0.45, 0.85, t)
	elif is_low_seq:
		var t: float = clampf(float(9 - _player._evo_seq_rank) / 2.0, 0.0, 1.0)
		eye_energy = lerpf(1.15, 1.60, t)
		eye_col = _player._base_eye_color.lerp(emissive_col, 0.48)
		skin_rune_strength = 0.0

	_player._eye_base_lum_col = eye_col
	_player._eye_base_lum_energy = eye_energy
	refresh_eye_luminescence()

	if _player._skin_sss_material != null:
		_player._skin_sss_material.set_shader_parameter("sequence_glow_strength", skin_rune_strength)
		_player._skin_sss_material.set_shader_parameter("sequence_glow_color", emissive_col)

func _add_martial_brass_crest() -> void:
	var crest := MeshInstance3D.new()
	crest.name = "MartialBrassCrest"
	var cm := BoxMesh.new()
	cm.size = Vector3(0.08, 0.08, 0.02)
	crest.mesh = cm
	crest.position = Vector3(-0.08, 1.33, -0.145)
	crest.rotation_degrees.z = 45.0
	crest.material_override = _player._make_anime_mat(Color(0.78, 0.61, 0.24), 0.26, 0.55, 0.85)
	_player.evolution_visual_root.add_child(crest)

func _build_tier2_arcane_trims(emissive_col: Color, trim_mat: StandardMaterial3D, trim_energy: float) -> void:
	var cuff_torus := TorusMesh.new()
	cuff_torus.inner_radius = 0.056
	cuff_torus.outer_radius = 0.072
	var cuff_y: float = -0.49 * (0.97 if _player.body_type == "female" else 1.0)
	var cuff_scale: Vector3 = Vector3(0.86, 1.0, 0.86) if _player.body_type == "female" else Vector3.ONE
	_player._evo_cuff_left = MeshInstance3D.new()
	_player._evo_cuff_left.name = "ArcaneCuffTrim_L"
	_player._evo_cuff_left.mesh = cuff_torus
	_player._evo_cuff_left.material_override = trim_mat
	if _player.left_shoulder != null and is_instance_valid(_player.left_shoulder):
		_player._evo_cuff_left.transform = _player.left_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))
	_player.evolution_visual_root.add_child(_player._evo_cuff_left)

	_player._evo_cuff_right = MeshInstance3D.new()
	_player._evo_cuff_right.name = "ArcaneCuffTrim_R"
	_player._evo_cuff_right.mesh = cuff_torus
	_player._evo_cuff_right.material_override = trim_mat
	if _player.right_shoulder != null and is_instance_valid(_player.right_shoulder):
		_player._evo_cuff_right.transform = _player.right_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))
	_player.evolution_visual_root.add_child(_player._evo_cuff_right)

	var sash_trim := MeshInstance3D.new()
	sash_trim.name = "ArcaneSashTrim"
	var st_mesh := TorusMesh.new()
	st_mesh.inner_radius = 0.165 if _player.body_type == "female" else 0.188
	st_mesh.outer_radius = 0.182 if _player.body_type == "female" else 0.206
	sash_trim.mesh = st_mesh
	sash_trim.scale = Vector3(1.06, 0.70, 0.72)
	sash_trim.position = Vector3(0.0, 1.145 if _player.body_type == "female" else 1.07, 0.0)
	sash_trim.material_override = trim_mat
	_player.evolution_visual_root.add_child(sash_trim)

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.036
	mote_mesh.height = 0.072
	var mote_mat: StandardMaterial3D = make_glow_mat(emissive_col, trim_energy + 0.5, 0.92)
	for i in range(2):
		var mote := MeshInstance3D.new()
		mote.name = "SpiritMote_%d" % i
		mote.mesh = mote_mesh
		mote.material_override = mote_mat
		_player.evolution_visual_root.add_child(mote)
		_player._evo_motes.append(mote)

func _build_tier3_dorsal_crest(emissive_col: Color, accent_col: Color, trim_mat: StandardMaterial3D, trim_energy: float) -> void:
	var hem_shimmer := MeshInstance3D.new()
	hem_shimmer.name = "EtherealHemShimmer"
	var hem_torus := TorusMesh.new()
	hem_torus.inner_radius = 0.245 if _player.body_type == "female" else 0.225
	hem_torus.outer_radius = 0.268 if _player.body_type == "female" else 0.245
	hem_shimmer.mesh = hem_torus
	hem_shimmer.scale = Vector3(1.06, 0.65, 0.76)
	hem_shimmer.position = Vector3(0.0, 0.59, 0.02)
	hem_shimmer.material_override = make_glow_mat(emissive_col, trim_energy, 0.72)
	_player.evolution_visual_root.add_child(hem_shimmer)

	_player._evo_dorsal_crest = Node3D.new()
	_player._evo_dorsal_crest.name = "DorsalSigilCrest"
	_player._evo_dorsal_crest.position = Vector3(0.0, 1.34, 0.28)
	_player.evolution_visual_root.add_child(_player._evo_dorsal_crest)
	var sigil_ring := MeshInstance3D.new()
	var sr := TorusMesh.new()
	sr.inner_radius = 0.14
	sr.outer_radius = 0.165
	sigil_ring.mesh = sr
	sigil_ring.rotation_degrees.x = 90.0
	sigil_ring.material_override = trim_mat
	_player._evo_dorsal_crest.add_child(sigil_ring)
	var sigil_core := MeshInstance3D.new()
	sigil_core.mesh = _player._build_sigil_crest_mesh()
	sigil_core.material_override = make_glow_mat(accent_col, trim_energy + 0.3, 0.90)
	_player._evo_dorsal_crest.add_child(sigil_core)

func _build_tier4_halo_and_mantle(primary_col: Color, accent_col: Color, emissive_col: Color) -> void:
	_player._evo_halo_group = Node3D.new()
	_player._evo_halo_group.name = "AstralHaloCrown"
	var head_pos: Vector3 = _player.head_joint.position if _player.head_joint != null else Vector3(0.0, 1.67, 0.0)
	_player._evo_halo_group.position = head_pos + Vector3(0.0, 0.08, 0.16)
	_player.evolution_visual_root.add_child(_player._evo_halo_group)

	var halo_mat: StandardMaterial3D = make_glow_mat(emissive_col, 2.8, 0.95)
	var crown_mat: StandardMaterial3D = make_glow_mat(accent_col, 2.4, 1.0)
	for r_idx in range(2):
		var r_pivot := Node3D.new()
		r_pivot.name = "HaloRing_%d" % r_idx
		var r_mesh := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.22 if r_idx == 0 else 0.30
		tm.outer_radius = 0.242 if r_idx == 0 else 0.322
		r_mesh.mesh = tm
		r_mesh.rotation_degrees.x = 90.0
		r_mesh.material_override = halo_mat if r_idx == 0 else crown_mat
		r_pivot.add_child(r_mesh)
		if r_idx == 1:
			for sp in range(6):
				var spike := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.004
				cm.bottom_radius = 0.018
				cm.height = 0.09
				spike.mesh = cm
				var a: float = float(sp) / 6.0 * TAU
				spike.position = Vector3(cos(a) * 0.34, sin(a) * 0.34, 0.0)
				spike.rotation.z = a - PI * 0.5
				spike.material_override = crown_mat
				r_pivot.add_child(spike)
		_player._evo_halo_group.add_child(r_pivot)
		_player._evo_halo_rings.append(r_pivot)

	for o_idx in range(2):
		var orbit := Node3D.new()
		orbit.name = "OrbitingSequenceRing_%d" % o_idx
		orbit.position = Vector3(0.0, 1.24, 0.0)
		orbit.rotation_degrees = Vector3(24.0 if o_idx == 0 else -22.0, 0.0, 18.0 if o_idx == 0 else -20.0)
		var om := MeshInstance3D.new()
		var ot := TorusMesh.new()
		ot.inner_radius = 0.56 if o_idx == 0 else 0.66
		ot.outer_radius = 0.578 if o_idx == 0 else 0.678
		om.mesh = ot
		om.material_override = make_glow_mat(emissive_col if o_idx == 0 else accent_col, 2.2, 0.85)
		orbit.add_child(om)
		_player.evolution_visual_root.add_child(orbit)
		_player._evo_orbit_rings.append(orbit)

	_player._evo_mantle_group = Node3D.new()
	_player._evo_mantle_group.name = "PathwayMantleTransform"
	_player.evolution_visual_root.add_child(_player._evo_mantle_group)
	var mantle_mat: StandardMaterial3D = _player._make_anime_mat(primary_col, 0.42, 0.70, 0.32)
	mantle_mat.emission_enabled = true
	mantle_mat.emission = emissive_col
	mantle_mat.emission_energy_multiplier = 0.28
	var sh_x: float = 0.36 if _player.body_type == "female" else 0.43
	for side in [-1.0, 1.0]:
		var pauldron := MeshInstance3D.new()
		pauldron.mesh = _player._build_mantle_pauldron_mesh(0.18, 0.09, 0.24)
		pauldron.position = Vector3(side * sh_x, 1.48, 0.0)
		pauldron.rotation_degrees.z = -side * 16.0
		pauldron.material_override = mantle_mat
		_player._evo_mantle_group.add_child(pauldron)
		var wing_drape := MeshInstance3D.new()
		wing_drape.mesh = _player._build_mantle_drape_mesh()
		wing_drape.position = Vector3(side * 0.24, 1.02, 0.22)
		wing_drape.rotation_degrees = Vector3(12.0, -side * 18.0, side * 8.0)
		wing_drape.material_override = mantle_mat
		_player._evo_mantle_group.add_child(wing_drape)

func _finalize_aura_refresh(haki_was_active: bool) -> void:
	if haki_was_active and _player.aura_haki != null:
		refresh_armament_aura_visual(_player.aura_haki.armament_stage)
	if _player.aura_haki != null:
		refresh_observation_aura_visual()

func tick_evolution_and_aura(delta: float) -> void:
	if _player.evolution_visual_root == null or delta <= 0.0:
		return
	var speed_scale: float = 0.25 if _player.reduced_motion else 1.0
	_player._evo_anim_time += delta * speed_scale
	if _player.reduced_motion != _player._last_reduced_motion_aura:
		_player._last_reduced_motion_aura = _player.reduced_motion
		if _player.aura_haki != null:
			refresh_observation_aura_visual()

	if _player._grapple_launch_timer > 0.0:
		_player._grapple_launch_timer = maxf(0.0, _player._grapple_launch_timer - delta)
	if _player._grapple_recoil_timer > 0.0:
		_player._grapple_recoil_timer = maxf(0.0, _player._grapple_recoil_timer - delta)
		if not _player.is_grappling:
			_player._update_grapple_recoil_mesh()

	var cuff_y: float = -0.49 * (0.97 if _player.body_type == "female" else 1.0)
	var cuff_scale: Vector3 = Vector3(0.86, 1.0, 0.86) if _player.body_type == "female" else Vector3.ONE
	if _player._evo_cuff_left != null and is_instance_valid(_player._evo_cuff_left) and _player.left_shoulder != null and is_instance_valid(_player.left_shoulder):
		_player._evo_cuff_left.transform = _player.left_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))
	if _player._evo_cuff_right != null and is_instance_valid(_player._evo_cuff_right) and _player.right_shoulder != null and is_instance_valid(_player.right_shoulder):
		_player._evo_cuff_right.transform = _player.right_shoulder.transform * Transform3D(Basis().scaled(cuff_scale), Vector3(0.0, cuff_y, -0.036))

	for i in range(_player._evo_motes.size()):
		var mote: Node3D = _player._evo_motes[i]
		if is_instance_valid(mote):
			var phase: float = _player._evo_anim_time * 1.85 + float(i) * PI
			mote.position = Vector3(cos(phase) * 0.48, 1.24 + sin(phase * 1.6) * 0.14, sin(phase) * 0.42)

	if _player._evo_dorsal_crest != null and is_instance_valid(_player._evo_dorsal_crest):
		_player._evo_dorsal_crest.position.y = 1.34 + sin(_player._evo_anim_time * 2.2) * 0.035
		_player._evo_dorsal_crest.rotation.z = sin(_player._evo_anim_time * 1.1) * 0.08

	if _player._evo_halo_group != null and is_instance_valid(_player._evo_halo_group):
		if _player.head_joint != null and is_instance_valid(_player.head_joint):
			_player._evo_halo_group.position = _player.head_joint.position + Vector3(0.0, 0.08, 0.16)
		for i in range(_player._evo_halo_rings.size()):
			var ring: Node3D = _player._evo_halo_rings[i]
			if is_instance_valid(ring):
				ring.rotation.z += delta * speed_scale * (0.95 if i % 2 == 0 else -0.65)

	for i in range(_player._evo_orbit_rings.size()):
		var orbit: Node3D = _player._evo_orbit_rings[i]
		if is_instance_valid(orbit):
			orbit.rotation.y += delta * speed_scale * (1.35 if i % 2 == 0 else -1.10)

	if _player._observation_aura_root != null and is_instance_valid(_player._observation_aura_root) and _player._observation_aura_root.visible:
		if _player._observation_wave_ring != null and is_instance_valid(_player._observation_wave_ring):
			var pulse: float = 1.0 + sin(_player._evo_anim_time * 3.1) * (0.04 if _player.reduced_motion else 0.14)
			_player._observation_wave_ring.scale = Vector3(pulse, 1.0, pulse)
			_player._observation_wave_ring.rotation.y += delta * speed_scale * 1.65
			if _player._observation_wave_mat != null:
				var c_t: float = 0.5 + 0.5 * sin(_player._evo_anim_time * 2.5)
				var obs_c: Color = Color(0.24, 0.88, 0.98).lerp(Color(0.62, 0.40, 0.98), c_t)
				_player._observation_wave_mat.albedo_color = Color(obs_c.r, obs_c.g, obs_c.b, 0.48 + 0.18 * c_t)
				_player._observation_wave_mat.emission = obs_c

	if _player._bow_draw_timer > 0.0:
		_player._bow_draw_timer = maxf(0.0, _player._bow_draw_timer - delta)

	if not _player._dragon_wing_nodes.is_empty():
		var wing_spread: bool = _player.is_flying or _player.is_aim_gliding
		var flap: float = sin(_player._evo_anim_time * 4.5) * (2.5 if _player.reduced_motion else 8.0) if wing_spread else 0.0
		for entry in _player._dragon_wing_nodes:
			var wnode: Node3D = entry.get("node") as Node3D
			var s_sign: float = float(entry.get("side", 1.0))
			if wnode != null and is_instance_valid(wnode):
				var target_rot := Vector3(
					14.0 if wing_spread else 10.0,
					-s_sign * (12.0 if wing_spread else 35.0) - s_sign * flap,
					s_sign * (22.0 if wing_spread else 14.0) + s_sign * flap * 0.5
				)
				wnode.rotation_degrees = wnode.rotation_degrees.lerp(target_rot, clampf(delta * 8.0, 0.0, 1.0))

func toggle_armament_from_input() -> void:
	if _player.aura_haki == null:
		return
	_player.status_message.emit(_player.aura_haki.toggle_armament())
	if _player.aura_haki.armament_active and _player.world != null and _player.is_inside_tree():
		var s_rank: int = _player.progression.sequence_rank if _player.progression != null else 10
		var ring_col: Color = _player.aura_haki.get_armament_vfx_color(s_rank)
		_player.world.spawn_shockwave_ring(_player.global_position + Vector3(0.0, 0.25, 0.0), ring_col, 1.8 + float(_player.aura_haki.armament_stage) * 0.25, 0.26, Vector3.UP, Color(0.918, 0.878, 0.800), 2.3)

func toggle_observation_from_input() -> void:
	if _player.aura_haki == null:
		return
	_player.status_message.emit(_player.aura_haki.toggle_observation())
	if _player.aura_haki.observation_active and _player.world != null and _player.is_inside_tree():
		var s_rank: int = _player.progression.sequence_rank if _player.progression != null else 10
		var obs_col: Color = _player.aura_haki.get_observation_vfx_color(s_rank)
		_player.world.spawn_shockwave_ring(_player.global_position + Vector3(0.0, 1.25, 0.0), obs_col, 2.2, 0.28, Vector3.UP, Color(0.620, 0.400, 0.980), 2.2)

func refresh_eye_luminescence() -> void:
	var final_col: Color = _player._eye_base_lum_col
	var final_energy: float = _player._eye_base_lum_energy
	if _player.aura_haki != null and _player.aura_haki.observation_active:
		var obs_col: Color = _player.aura_haki.get_observation_vfx_color(_player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank)
		final_col = _player._eye_base_lum_col.lerp(obs_col, 0.72)
		final_energy = maxf(_player._eye_base_lum_energy, 2.15 + float(get_evolution_vfx_tier()) * 0.28)
	for e in _player.eye_meshes:
		if e and e.material_override is StandardMaterial3D:
			var emat: StandardMaterial3D = e.material_override as StandardMaterial3D
			emat.albedo_color = final_col
			emat.emission_enabled = true
			emat.emission = final_col
			emat.emission_energy_multiplier = final_energy

func refresh_observation_aura_visual() -> void:
	var obs_on: bool = _player.aura_haki != null and _player.aura_haki.observation_unlocked and _player.aura_haki.observation_active
	if _player._observation_aura_root != null and is_instance_valid(_player._observation_aura_root):
		_player._observation_aura_root.visible = obs_on
		if obs_on and _player._observation_halo_mat != null and _player.aura_haki != null:
			var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
			var obs_params: Dictionary = _player.aura_haki.get_observation_shader_params(s_rank, get_evolution_mastery_ratio(), _player.reduced_motion)
			for key in obs_params.keys():
				_player._observation_halo_mat.set_shader_parameter(String(key), obs_params[key])
	if _player._armament_shader_mat != null and is_instance_valid(_player._armament_shader_mat) and _player.aura_haki != null and _player.aura_haki.armament_active:
		var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
		var pal: Dictionary = get_active_pathway_vfx_colors()
		var path_accent: Color = pal.get("emissive", Color(0.784, 0.608, 0.235)) as Color
		var arm_params: Dictionary = _player.aura_haki.get_armament_shader_params(s_rank, get_evolution_mastery_ratio(), _player.reduced_motion, path_accent)
		for key in arm_params.keys():
			_player._armament_shader_mat.set_shader_parameter(String(key), arm_params[key])
	refresh_eye_luminescence()

func refresh_armament_aura_visual(stage: int) -> void:
	if _player.aura_haki == null:
		return
	var coated: Array[MeshInstance3D] = [_player.left_arm, _player.right_arm]
	for extra in [_player.left_hand, _player.right_hand, _player.left_forearm, _player.right_forearm, _player.torso_mesh, _player.chest_relief_mesh, _player.lapels_mesh, _player.collar_mesh, _player.coat_mesh, _player.left_leg, _player.right_leg, _player.left_shin, _player.right_shin]:
		if extra != null and is_instance_valid(extra):
			coated.append(extra)
	if not _player.aura_haki.armament_active:
		restore_pre_haki_materials()
		_player._armament_shader_mat = null
		if _player.humanoid_rig != null:
			_player.humanoid_rig.apply_armament_stage(false, stage)
		return
	if _player._pre_haki_materials.is_empty():
		for mesh in coated:
			if is_instance_valid(mesh):
				_player._pre_haki_materials[mesh] = mesh.material_override
	for mesh in _player._pre_haki_materials.keys():
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).material_override = _player._pre_haki_materials[mesh] as Material

	var haki_mat := ShaderMaterial.new()
	haki_mat.shader = PlayerController.AURA_HAKI_SHADER
	var s_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
	var pal: Dictionary = get_active_pathway_vfx_colors()
	var path_accent: Color = pal.get("emissive", Color(0.784, 0.608, 0.235)) as Color
	var params: Dictionary = _player.aura_haki.get_armament_shader_params(s_rank, get_evolution_mastery_ratio(), _player.reduced_motion, path_accent)
	for key in params.keys():
		haki_mat.set_shader_parameter(String(key), params[key])
	_player._armament_shader_mat = haki_mat

	if _player.left_hand: _player.left_hand.material_override = haki_mat
	if _player.right_hand: _player.right_hand.material_override = haki_mat
	if stage >= 1:
		if _player.left_forearm: _player.left_forearm.material_override = haki_mat
		if _player.right_forearm: _player.right_forearm.material_override = haki_mat
	if stage >= 2:
		if _player.left_arm: _player.left_arm.material_override = haki_mat
		if _player.right_arm: _player.right_arm.material_override = haki_mat
	if stage >= 3 and _player.torso_mesh:
		_player.torso_mesh.material_override = haki_mat
		if _player.chest_relief_mesh: _player.chest_relief_mesh.material_override = haki_mat
		if _player.lapels_mesh: _player.lapels_mesh.material_override = haki_mat
	if stage >= 4 and _player.left_leg and _player.right_leg:
		_player.left_leg.material_override = haki_mat
		_player.right_leg.material_override = haki_mat
		if _player.left_shin: _player.left_shin.material_override = haki_mat
		if _player.right_shin: _player.right_shin.material_override = haki_mat
		if stage >= 5 and _player.coat_mesh:
			_player.coat_mesh.material_override = haki_mat
			if _player.collar_mesh: _player.collar_mesh.material_override = haki_mat
	if _player.humanoid_rig != null:
		_player.humanoid_rig.apply_armament_stage(true, stage)

func trigger_blox_skill(key_name: String) -> void:
	if _player.combat == null or _player.progression == null:
		return
	var res: Dictionary = _player.combat.try_trigger_blox_skill(key_name, _player.progression)
	if not bool(res.get("ok", false)):
		_player.status_message.emit(String(res.get("message", "")))
		return
	var dmg: float = float(res["damage"])
	var weave_tag: String = ""
	var weave_mult: float = _player.skill_tree.get_spell_weave_mult() if _player.skill_tree else 1.30
	if _player.spell_weave_timer > 0.0:
		dmg *= weave_mult
		_player.spell_weave_timer = 0.0
		weave_tag = " [SPELL-WEAVE +%d%%!]" % int(round((weave_mult - 1.0) * 100.0))
		if _player.skill_tree and _player.skill_tree.has_archon_weave():
			_player.archon_buff_timer = 5.0
			_player.progression.hp = minf(_player.progression.max_hp, _player.progression.hp + _player.progression.max_hp * 0.12)
			_player.progression.stats_changed.emit()
	if _player.perfect_dodge_buff_timer > 0.0:
		dmg *= (_player.skill_tree.get_perfect_dodge_counter_mult() if _player.skill_tree else 1.25)
		_player.perfect_dodge_buff_timer = 0.0
	if _player.rift_ambush_timer > 0.0:
		dmg *= 1.40
		_player.rift_ambush_timer = 0.0
		weave_tag += " [RIFT AMBUSH +40%!]"
	if _player.archon_buff_timer > 0.0:
		dmg *= 1.25
		weave_tag += " [ARCHON WEAVE!]"

	var seq_rank: int = _player.progression.sequence_rank
	var seq_factor: float = clampf(float(10 - clampi(seq_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var mastery: float = get_evolution_mastery_ratio()
	var evo_tier: int = get_evolution_vfx_tier()
	var scale_mult: float = 1.0 + seq_factor * 0.25 + mastery * 0.15

	var radius: float = float(res["radius"]) * (1.0 + seq_factor * 0.18 + mastery * 0.10)
	var kb_mag: float = float(res["knockback"]) * (1.0 + seq_factor * 0.14)
	if key_name == "C" and _player.skill_tree and _player.skill_tree.has_juggernaut_shockwave():
		radius *= 1.15
		dmg *= 1.15
	var is_hook: bool = _player.combat.active_slot == 3
	var arm_active: bool = _player.aura_haki != null and _player.aura_haki.armament_active
	var gb_mult: float = 1.85 * (_player.skill_tree.get_guard_break_mult(is_hook, not _player.is_on_floor(), arm_active) if _player.skill_tree else 1.0)
	var torpor_mult: float = _player.skill_tree.get_torpor_mult(false, is_hook) if _player.skill_tree else 1.0
	var status_tag: String = "BURNING" if (key_name == "C" and _player.skill_tree and _player.skill_tree.has_cataclysm_burn()) else ""
	var pull_in: bool = key_name == "C" and is_hook and _player.skill_tree != null and _player.skill_tree.has_cyclone_pull()
	var hits: int = 0
	var first_hit_pos := Vector3.ZERO
	var shattered_pos := Vector3.ZERO
	var did_shatter: bool = false
	for node in _player.get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var e: EnemyEntity = node as EnemyEntity
			if e.global_position.distance_to(_player.global_position) <= radius:
				var had_shield: bool = e.shield_hp > 0.0
				var dir_vec: Vector3 = (_player.global_position - e.global_position) if pull_in else (e.global_position - _player.global_position)
				var kb: Vector3 = dir_vec.normalized() * kb_mag
				e.take_damage(dmg, kb, status_tag, gb_mult, torpor_mult)
				if hits == 0:
					first_hit_pos = e.global_position + Vector3(0.0, 1.1, 0.0)
				if had_shield and e.shield_hp <= 0.0 and not did_shatter:
					did_shatter = true
					shattered_pos = e.global_position + Vector3(0.0, 1.2, 0.0)
				hits += 1
				if _player.aura_haki and arm_active:
					_player.aura_haki.record_armament_hit(1)
	if did_shatter and _player.combat_feedback != null:
		_player.combat_feedback.trigger_shield_shatter_feedback(shattered_pos, scale_mult)
	elif hits > 0 and _player.combat_feedback != null:
		_player.combat_feedback.register_hit(dmg, first_hit_pos, key_name == "C", "finisher" if (key_name == "C" and evo_tier >= 2) else "strike")
	if _player.world != null and _player.is_inside_tree():
		spawn_escalated_skill_vfx(key_name, radius, scale_mult, evo_tier, seq_factor)
	_player.status_message.emit("[%s] %s!%s (%d hit%s, %.0f dmg)" % [key_name, res["name"], weave_tag, hits, "" if hits == 1 else "s", dmg])

func spawn_escalated_skill_vfx(key_name: String, radius: float, scale_mult: float, evo_tier: int, seq_factor: float) -> void:
	if _player.world == null:
		return
	var pal: Dictionary = get_active_pathway_vfx_colors()
	var primary_col: Color = pal.get("emissive", Color(0.620, 0.400, 0.980)) as Color
	var accent_col: Color = pal.get("accent", Color(0.784, 0.608, 0.235)) as Color
	var core_col: Color = pal.get("core", Color(0.918, 0.878, 0.800)) as Color
	if _player.combat != null and _player.combat.active_slot == 3:
		var hook_spec: Dictionary = _player.combat.get_equipped_hook_spec()
		primary_col = (hook_spec.get("color", Color(0.784, 0.608, 0.235)) as Color).lerp(primary_col, seq_factor * 0.4)
	elif _player.aura_haki != null and _player.aura_haki.armament_active and _player.combat != null and _player.combat.active_slot <= 2:
		primary_col = primary_col.lerp(_player.aura_haki.get_armament_vfx_color(_player.progression.sequence_rank if _player.progression != null else 10), 0.55)
	var forward: Vector3 = -_player.transform.basis.z.normalized()
	var center: Vector3 = _player.global_position + Vector3(0.0, 1.15, 0.0)
	var hdr: float = 2.0 + seq_factor * 1.1 + float(evo_tier) * 0.25
	match key_name:
		"Z":
			var arc_r: float = clampf(2.1 * scale_mult + float(evo_tier) * 0.45, 2.0, 5.2)
			var slash_basis: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(-18.0))
			_player.world.spawn_slash_arc_vfx(center + forward * 1.1, slash_basis, core_col, primary_col, arc_r, 0.28 + seq_factor * 0.10, 2.5 + seq_factor * 0.6, 0.20, false, hdr)
			_player.world.spawn_vfx_burst(center + forward * 1.5, primary_col, clampf(0.85 * scale_mult, 0.7, 1.8), evo_tier >= 2, forward, false)
			_player.world.spawn_directional_sparks(center + forward * 1.4, forward, primary_col, accent_col, 3 + evo_tier, 0.32, 7.5 + float(evo_tier) * 1.4, evo_tier >= 2)
			if evo_tier >= 2:
				var cross_basis: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(22.0))
				_player.world.spawn_slash_arc_vfx(center + forward * 1.25, cross_basis, core_col, accent_col, arc_r * 1.08, 0.24, 2.65, 0.22, true, hdr)
			if evo_tier >= 3:
				_player.world.spawn_shockwave_ring(center + forward * 1.3, primary_col, arc_r * 0.95, 0.24, forward, core_col, hdr)
		"X":
			var impact_pos: Vector3 = center + forward * 1.9
			var x_basis: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(68.0))
			var x_rad: float = clampf(radius * 0.34 * scale_mult, 1.6, 5.0)
			_player.world.spawn_vfx_burst(impact_pos, primary_col, clampf(radius * 0.20 * scale_mult, 0.9, 2.3), true, forward, false)
			_player.world.spawn_slash_arc_vfx(impact_pos, x_basis, core_col, primary_col, x_rad, 0.34, 3.05, 0.22, false, hdr)
			_player.world.spawn_shockwave_ring(_player.global_position + forward * 1.9 + Vector3(0.0, 0.2, 0.0), primary_col, x_rad * 1.15, 0.28, Vector3.UP, core_col, hdr)
			_player.world.spawn_directional_sparks(impact_pos, forward + Vector3.UP * 0.35, primary_col, core_col, 4 + evo_tier, 0.38, 8.2 + float(evo_tier) * 1.3, true)
			if evo_tier >= 2:
				_player.world.spawn_shockwave_ring(impact_pos, accent_col, x_rad * 0.90, 0.24, forward, core_col, hdr)
		_:
			var c_rad: float = clampf(radius * 0.42 * scale_mult, 2.2, 7.2)
			_player.world.spawn_vfx_burst(center, primary_col, clampf(radius * 0.24 * scale_mult, 1.2, 2.8), true, Vector3.UP, false)
			_player.world.spawn_shockwave_ring(_player.global_position + Vector3(0.0, 0.18, 0.0), primary_col, c_rad, 0.34, Vector3.UP, core_col, hdr)
			_player.world.spawn_directional_sparks(center, Vector3.UP, primary_col, accent_col, 5 + evo_tier, 0.42, 9.0 + float(evo_tier) * 1.5, true)
			var c_basis_a: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(-16.0))
			_player.world.spawn_slash_arc_vfx(center + forward * 0.9, c_basis_a, core_col, primary_col, c_rad * 0.85, 0.38, 3.4, 0.24, false, hdr)
			if evo_tier >= 2:
				var c_basis_b: Basis = _player.transform.basis * Basis(Vector3.FORWARD, deg_to_rad(20.0))
				_player.world.spawn_slash_arc_vfx(center + forward * 0.9, c_basis_b, core_col, accent_col, c_rad * 0.95, 0.34, 3.5, 0.26, true, hdr)
				_player.world.spawn_shockwave_ring(center, accent_col, c_rad * 0.78, 0.30, Vector3.UP, core_col, hdr)
			if evo_tier >= 3:
				_player.trigger_fov_kick(4.5, 0.24)
				if _player.camera_shake_enabled:
					_player.trigger_camera_shake(0.55, 0.18)

func get_racial_vfx_palette(race_id: String) -> Dictionary:
	match race_id:
		"DRAGONBORN":
			return {"primary": Color(1.0, 0.42, 0.12), "secondary": Color(0.784, 0.608, 0.235)}
		"ABYSSAL_FIEND":
			return {"primary": Color(0.86, 0.16, 0.28), "secondary": Color(0.545, 0.149, 0.208)}
		"SPIRIT_KIN":
			return {"primary": Color(0.620, 0.400, 0.980), "secondary": Color(0.918, 0.878, 0.800)}
		"MERMEN":
			return {"primary": Color(0.16, 0.88, 0.92), "secondary": Color(0.620, 0.400, 0.980)}
		"SYLVAN_ELF":
			return {"primary": Color(0.28, 0.92, 0.55), "secondary": Color(0.784, 0.608, 0.235)}
		"IRONFORGE_DWARF":
			return {"primary": Color(0.784, 0.608, 0.235), "secondary": Color(0.918, 0.878, 0.800)}
		_:
			return {"primary": Color(0.784, 0.608, 0.235), "secondary": Color(0.918, 0.878, 0.800)}

func trigger_racial_ability() -> void:
	if _player.racial == null:
		return
	var res: Dictionary = _player.racial.activate_racial_signature_ability(_player)
	if not bool(res.get("activated", false)):
		_player.status_message.emit(String(res.get("reason", "Ability on cooldown")))
		return
	_player.status_message.emit("Bloodline Ability: %s!" % res["ability_name"])
	if bool(res.get("stamina_reset", false)) and _player.progression:
		_player.progression.stamina = _player.progression.max_stamina
		_player.dash_cooldown = 0.0
		_player.progression.stats_changed.emit()

	var seq_rank: int = _player.progression.sequence_rank if _player.progression != null else _player._evo_seq_rank
	var seq_factor: float = clampf(float(10 - clampi(seq_rank, 0, 10)) / 10.0, 0.0, 1.0)
	var mastery: float = get_evolution_mastery_ratio()
	var evo_tier: int = get_evolution_vfx_tier()
	var race_scale: float = 1.0 + seq_factor * 0.35 + mastery * 0.20

	if _player.world != null and _player.is_inside_tree():
		var rpal: Dictionary = get_racial_vfx_palette(String(res.get("race", _player.racial.active_race)))
		var r_prim: Color = rpal.get("primary", Color(0.95, 0.38, 0.22)) as Color
		var r_sec: Color = rpal.get("secondary", Color(0.918, 0.878, 0.800)) as Color
		if seq_rank <= 9:
			var p_em: Color = get_active_pathway_vfx_colors().get("emissive", r_prim) as Color
			r_prim = r_prim.lerp(p_em, seq_factor * 0.45)
		var center: Vector3 = _player.global_position + Vector3(0.0, 1.2, 0.0)
		var forward: Vector3 = -_player.transform.basis.z.normalized()
		var hdr: float = 2.1 + seq_factor * 0.9
		_player.world.spawn_vfx_burst(center, r_prim, 1.6 * race_scale, true, Vector3.UP, false)
		_player.world.spawn_shockwave_ring(_player.global_position + Vector3(0.0, 0.22, 0.0), r_prim, 2.8 * race_scale, 0.32, Vector3.UP, r_sec, hdr)
		_player.world.spawn_directional_sparks(center, forward + Vector3.UP * 0.3, r_prim, r_sec, 4 + evo_tier, 0.38, 8.2, true)
		if evo_tier >= 2 or res.has("cone_flame_damage"):
			_player.world.spawn_slash_arc_vfx(center + forward * 1.1, _player.transform.basis, r_sec, r_prim, 2.6 * race_scale, 0.34, 2.9, 0.22, false, hdr)

	if res.has("cone_flame_damage") or res.has("lifesteal_pulse_damage"):
		var dmg: float = float(res.get("cone_flame_damage", res.get("lifesteal_pulse_damage", 35.0))) * (1.0 + seq_factor * 0.22 + mastery * 0.12)
		var aoe_radius: float = 12.0 * (1.0 + seq_factor * 0.18 + mastery * 0.10)
		var status_tag: String = String(res.get("applies_status", ""))
		var hits: int = 0
		var did_shatter: bool = false
		var shattered_pos := Vector3.ZERO
		for node in _player.get_tree().get_nodes_in_group("enemies"):
			if node is EnemyEntity:
				var e: EnemyEntity = node as EnemyEntity
				if e.global_position.distance_to(_player.global_position) <= aoe_radius:
					var had_shield: bool = e.shield_hp > 0.0
					var kb: Vector3 = (e.global_position - _player.global_position).normalized() * 14.0
					e.take_damage(dmg, kb, status_tag, 2.0)
					if had_shield and e.shield_hp <= 0.0:
						did_shatter = true
						shattered_pos = e.global_position + Vector3(0.0, 1.0, 0.0)
					hits += 1
		if did_shatter and _player.combat_feedback != null:
			_player.combat_feedback.trigger_shield_shatter_feedback(shattered_pos, race_scale)
		if res.has("heal_amount") and _player.progression and hits > 0:
			var scaled_heal: float = float(res["heal_amount"]) * (0.5 + 0.5 * float(mini(hits, 3)))
			_player.progression.hp = minf(_player.progression.max_hp, _player.progression.hp + scaled_heal)
			_player.progression.stats_changed.emit()
