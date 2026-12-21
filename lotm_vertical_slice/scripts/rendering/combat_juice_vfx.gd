class_name CombatJuiceVFX
extends RefCounted

## Action-RPG Combat Juice & Creature Taming 3D Visual Feedback (Headless-Safe).
## - Crisp billboard 3D damage/combat popups (CRIT!, PARRY!, STAGGER!, normal hits)
## - Dodge-roll wind/afterimage streak ribbon along movement vector
## - Subtle rotating golden lock-on reticle synced to targeted enemy torso
## - Lightweight rotating 4-point star/prism sparkle halo for Shiny creatures

const COLOR_NORMAL := Color(0.97, 0.98, 1.0, 1.0)
const COLOR_CRIT := Color(1.0, 0.84, 0.22, 1.0)
const COLOR_PARRY := Color(0.28, 0.95, 1.0, 1.0)
const COLOR_STAGGER := Color(0.76, 0.48, 1.0, 1.0)
const OUTLINE_DARK := Color(0.0706, 0.0784, 0.1020, 0.96)

const POPUP_LIFETIME := 0.75
const DODGE_STREAK_LIFETIME := 0.22
const IMPACT_BURST_LIFETIME := 0.32
const PARRY_FLASH_LIFETIME := 0.25
const DANGER_RING_DEFAULT_LIFETIME := 0.65


static func spawn_damage_popup(
	parent: Node,
	world_pos: Vector3,
	text: String,
	color: Color,
	is_crit: bool = false
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var lbl := Label3D.new()
	lbl.name = "CombatDamagePopup"
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.double_sided = true
	lbl.outline_size = 8
	lbl.outline_modulate = OUTLINE_DARK
	lbl.modulate = color
	lbl.font_size = 42 if is_crit else 32
	lbl.pixel_size = 0.0085
	lbl.render_priority = 6
	lbl.scale = Vector3.ONE * (1.35 if is_crit else 1.0)
	lbl.set_meta("combat_juice_kind", "damage_popup")
	lbl.set_meta("is_crit", is_crit)
	lbl.set_meta("lifetime", POPUP_LIFETIME)

	var scatter := Vector3(
		randf_range(-0.32, 0.32),
		randf_range(0.06, 0.22),
		randf_range(-0.32, 0.32)
	)
	var start_pos := world_pos + scatter

	if DisplayServer.get_name() == "headless":
		lbl.visible = false

	parent.add_child(lbl)
	if lbl.is_inside_tree():
		lbl.global_position = start_pos
		var rise_offset := Vector3(scatter.x * 0.45, 1.15 if is_crit else 0.85, scatter.z * 0.45)
		var tw: Tween = lbl.create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "position", lbl.position + rise_offset, POPUP_LIFETIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "modulate:a", 0.0, POPUP_LIFETIME * 0.55) \
			.set_delay(POPUP_LIFETIME * 0.45)
		tw.tween_property(lbl, "outline_modulate:a", 0.0, POPUP_LIFETIME * 0.55) \
			.set_delay(POPUP_LIFETIME * 0.45)
		tw.chain().tween_callback(func():
			if is_instance_valid(lbl):
				if DisplayServer.get_name() == "headless":
					lbl.visible = false
					lbl.text = ""
				lbl.queue_free()
		)
	else:
		lbl.position = start_pos

	return lbl


static func spawn_dodge_streak(
	parent: Node,
	origin: Vector3,
	forward_dir: Vector3,
	tint: Color = Color(0.55, 0.88, 1.0, 0.72)
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var dir := forward_dir.normalized() if forward_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var root := Node3D.new()
	root.name = "CombatDodgeStreak"
	root.set_meta("combat_juice_kind", "dodge_streak")
	root.set_meta("lifetime", DODGE_STREAK_LIFETIME)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = tint

	var ribbon_h := MeshInstance3D.new()
	ribbon_h.name = "DodgeWindRibbonH"
	var box_h := BoxMesh.new()
	box_h.size = Vector3(0.46, 0.05, 2.25)
	ribbon_h.mesh = box_h
	ribbon_h.material_override = mat
	ribbon_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon_h)

	var ribbon_v := MeshInstance3D.new()
	ribbon_v.name = "DodgeWindRibbonV"
	var box_v := BoxMesh.new()
	box_v.size = Vector3(0.08, 0.58, 1.85)
	ribbon_v.mesh = box_v
	ribbon_v.material_override = mat
	ribbon_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ribbon_v)

	if DisplayServer.get_name() == "headless":
		ribbon_h.visible = false
		ribbon_v.visible = false

	var yaw := atan2(-dir.x, -dir.z)
	root.rotation = Vector3(0.0, yaw, 0.0)
	var start_pos := origin + Vector3(0.0, 0.88, 0.0) - dir * 0.55

	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = start_pos
		var tw: Tween = root.create_tween()
		tw.set_parallel(true)
		tw.tween_property(root, "position", root.position + dir * 1.15, DODGE_STREAK_LIFETIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(root, "scale", Vector3(0.45, 0.65, 1.35), DODGE_STREAK_LIFETIME)
		tw.tween_property(mat, "albedo_color:a", 0.0, DODGE_STREAK_LIFETIME)
		tw.chain().tween_callback(func():
			if is_instance_valid(root):
				if DisplayServer.get_name() == "headless":
					if is_instance_valid(ribbon_h):
						ribbon_h.mesh = null
					if is_instance_valid(ribbon_v):
						ribbon_v.mesh = null
				root.queue_free()
		)
	else:
		root.position = start_pos

	return root


static func create_lock_on_reticle() -> Node3D:
	var reticle := Node3D.new()
	reticle.name = "CombatLockOnReticle"
	reticle.visible = false
	reticle.set_meta("combat_juice_kind", "lock_on_reticle")
	reticle.set_meta("pulse_phase", 0.0)

	var spinner := Node3D.new()
	spinner.name = "ReticleSpinner"
	reticle.add_child(spinner)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold_mat.no_depth_test = true
	gold_mat.albedo_color = Color(1.0, 0.84, 0.24, 0.90)
	gold_mat.render_priority = 4

	var ring := MeshInstance3D.new()
	ring.name = "ReticleRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.31
	torus.rings = 16
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = gold_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spinner.add_child(ring)

	var diamond_offsets: Array[Vector3] = [
		Vector3(0.0, 0.36, 0.0),
		Vector3(0.36, 0.0, 0.0),
		Vector3(0.0, -0.36, 0.0),
		Vector3(-0.36, 0.0, 0.0),
	]
	for i in range(diamond_offsets.size()):
		var pip := MeshInstance3D.new()
		pip.name = "ReticleDiamondPip_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.11, 0.11, 0.04)
		pip.mesh = box
		pip.position = diamond_offsets[i]
		pip.rotation_degrees = Vector3(0.0, 0.0, 45.0)
		pip.material_override = gold_mat
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spinner.add_child(pip)

	return reticle


static func update_lock_on_reticle(reticle: Node3D, target: Node3D, delta: float) -> void:
	if reticle == null or not is_instance_valid(reticle):
		return
	if target == null or not is_instance_valid(target):
		reticle.visible = false
		return

	var hp_val: Variant = target.get("hp")
	if hp_val != null and float(hp_val) <= 0.0:
		reticle.visible = false
		return

	var torso_y := 1.25
	var body_val: Variant = target.get("body_mesh")
	if body_val is Node3D and is_instance_valid(body_val as Node3D):
		torso_y = clampf((body_val as Node3D).position.y + 0.22, 0.85, 2.6)

	var offset := Vector3(0.0, torso_y, 0.0)
	if reticle.is_inside_tree() and target.is_inside_tree():
		reticle.global_position = target.global_position + offset
	else:
		reticle.position = target.position + offset

	reticle.visible = true
	var dt := maxf(delta, 0.0)
	reticle.rotation.y += dt * 1.85

	var spinner := reticle.get_node_or_null("ReticleSpinner") as Node3D
	if spinner != null:
		spinner.rotation.z += dt * 1.25
		var phase: float = float(reticle.get_meta("pulse_phase", 0.0)) + dt * 5.0
		reticle.set_meta("pulse_phase", phase)
		var pulse := 1.0 + sin(phase) * 0.09
		spinner.scale = Vector3.ONE * pulse


static func attach_shiny_sparkle_aura(host: Node3D, accent: Color) -> Node3D:
	if host == null or not is_instance_valid(host):
		return null

	var existing := host.get_node_or_null("ShinySparkleAura") as Node3D
	if existing != null and is_instance_valid(existing):
		return existing

	var aura := Node3D.new()
	aura.name = "ShinySparkleAura"
	aura.set_meta("combat_juice_kind", "shiny_sparkle_aura")
	aura.set_meta("accent_color", accent)
	aura.set_meta("sparkle_phase", 0.0)

	var star_mat := StandardMaterial3D.new()
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	star_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bright_accent := accent.lightened(0.22)
	star_mat.albedo_color = Color(bright_accent.r, bright_accent.g, bright_accent.b, 0.88)

	var crown_mat := StandardMaterial3D.new()
	crown_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crown_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crown_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	crown_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	crown_mat.albedo_color = Color(bright_accent.r, bright_accent.g, bright_accent.b, 0.45)

	var halo_ring := MeshInstance3D.new()
	halo_ring.name = "ShinyCrownRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.56
	torus.outer_radius = 0.61
	torus.rings = 16
	torus.ring_segments = 6
	halo_ring.mesh = torus
	halo_ring.position = Vector3(0.0, 1.62, 0.0)
	halo_ring.material_override = crown_mat
	halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.add_child(halo_ring)

	for i in range(4):
		var angle := float(i) * (TAU / 4.0)
		var star_root := Node3D.new()
		star_root.name = "ShinyStar_%d" % i
		star_root.position = Vector3(
			cos(angle) * 0.82,
			1.45 + (0.18 if i % 2 == 0 else -0.10),
			sin(angle) * 0.82
		)

		var spike_v := MeshInstance3D.new()
		spike_v.name = "StarSpikeV"
		var box_v := BoxMesh.new()
		box_v.size = Vector3(0.055, 0.28, 0.055)
		spike_v.mesh = box_v
		spike_v.material_override = star_mat
		spike_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_root.add_child(spike_v)

		var spike_h := MeshInstance3D.new()
		spike_h.name = "StarSpikeH"
		var box_h := BoxMesh.new()
		box_h.size = Vector3(0.28, 0.055, 0.055)
		spike_h.mesh = box_h
		spike_h.material_override = star_mat
		spike_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_root.add_child(spike_h)

		var spike_d := MeshInstance3D.new()
		spike_d.name = "StarSpikeD"
		var box_d := BoxMesh.new()
		box_d.size = Vector3(0.055, 0.055, 0.28)
		spike_d.mesh = box_d
		spike_d.material_override = star_mat
		spike_d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star_root.add_child(spike_d)

		aura.add_child(star_root)

	host.add_child(aura)
	return aura


static func update_shiny_sparkle_aura(aura: Node3D, delta: float) -> void:
	if aura == null or not is_instance_valid(aura):
		return
	var dt := maxf(delta, 0.0)
	aura.rotation.y += dt * 1.45
	var phase: float = float(aura.get_meta("sparkle_phase", 0.0)) + dt * 4.2
	aura.set_meta("sparkle_phase", phase)
	for i in range(4):
		var star := aura.get_node_or_null("ShinyStar_%d" % i) as Node3D
		if star != null:
			var pulse := 0.82 + 0.34 * absf(sin(phase + float(i) * 1.1))
			star.scale = Vector3.ONE * pulse
			star.rotation.y += dt * 2.2


static func spawn_impact_burst(
	parent: Node,
	world_pos: Vector3,
	color: Color,
	count: int = 8
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var shard_count := clampi(count, 1, 24)
	var root := Node3D.new()
	root.name = "CombatImpactBurst"
	root.set_meta("combat_juice_kind", "impact_burst")
	root.set_meta("lifetime", IMPACT_BURST_LIFETIME)
	root.set_meta("shard_count", shard_count)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color

	var is_headless := DisplayServer.get_name() == "headless"
	var shards: Array[MeshInstance3D] = []
	var dirs: Array[Vector3] = []
	var golden_angle := 2.3999632
	for i in range(shard_count):
		var theta := float(i) * golden_angle + randf_range(-0.22, 0.22)
		var elev := randf_range(0.16, 0.78)
		var dir := Vector3(cos(theta), elev, sin(theta)).normalized()
		dirs.append(dir)

		var shard := MeshInstance3D.new()
		shard.name = "ImpactShard_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(0.055, 0.055, 0.26)
		shard.mesh = box
		shard.material_override = mat
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.rotation = Vector3(-asin(clampf(dir.y, -1.0, 1.0)), atan2(-dir.x, -dir.z), 0.0)
		if is_headless:
			shard.visible = false
		root.add_child(shard)
		shards.append(shard)

	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = world_pos
		var tw: Tween = root.create_tween()
		tw.set_parallel(true)
		for i in range(shards.size()):
			var s := shards[i]
			var travel := dirs[i] * randf_range(0.65, 1.35)
			tw.tween_property(s, "position", travel, IMPACT_BURST_LIFETIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "scale", Vector3(0.14, 0.14, 0.14), IMPACT_BURST_LIFETIME)
		tw.tween_property(mat, "albedo_color:a", 0.0, IMPACT_BURST_LIFETIME)
		tw.chain().tween_callback(func():
			if is_instance_valid(root):
				if DisplayServer.get_name() == "headless":
					for s in shards:
						if is_instance_valid(s):
							s.mesh = null
				root.queue_free()
		)
	else:
		root.position = world_pos

	return root


static func spawn_parry_flash(parent: Node, world_pos: Vector3) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var root := Node3D.new()
	root.name = "CombatParryFlash"
	root.set_meta("combat_juice_kind", "parry_flash")
	root.set_meta("lifetime", PARRY_FLASH_LIFETIME)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gold_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gold_mat.no_depth_test = true
	gold_mat.albedo_color = Color(1.0, 0.86, 0.30, 0.94)

	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cyan_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cyan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyan_mat.no_depth_test = true
	cyan_mat.albedo_color = Color(0.28, 0.95, 1.0, 0.96)

	var is_headless := DisplayServer.get_name() == "headless"

	var outer_ring := MeshInstance3D.new()
	outer_ring.name = "ParryGoldRing"
	var outer_torus := TorusMesh.new()
	outer_torus.inner_radius = 0.24
	outer_torus.outer_radius = 0.34
	outer_torus.rings = 18
	outer_torus.ring_segments = 8
	outer_ring.mesh = outer_torus
	outer_ring.material_override = gold_mat
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_headless:
		outer_ring.visible = false
	root.add_child(outer_ring)

	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "ParryCyanRing"
	var inner_torus := TorusMesh.new()
	inner_torus.inner_radius = 0.14
	inner_torus.outer_radius = 0.22
	inner_torus.rings = 16
	inner_torus.ring_segments = 8
	inner_ring.mesh = inner_torus
	inner_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	inner_ring.material_override = cyan_mat
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_headless:
		inner_ring.visible = false
	root.add_child(inner_ring)

	root.scale = Vector3.ONE * 0.35
	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = world_pos
		var tw: Tween = root.create_tween()
		tw.set_parallel(true)
		tw.tween_property(root, "scale", Vector3.ONE * 2.65, PARRY_FLASH_LIFETIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(gold_mat, "albedo_color:a", 0.0, PARRY_FLASH_LIFETIME)
		tw.tween_property(cyan_mat, "albedo_color:a", 0.0, PARRY_FLASH_LIFETIME)
		tw.chain().tween_callback(func():
			if is_instance_valid(root):
				if DisplayServer.get_name() == "headless":
					if is_instance_valid(outer_ring):
						outer_ring.mesh = null
					if is_instance_valid(inner_ring):
						inner_ring.mesh = null
				root.queue_free()
		)
	else:
		root.position = world_pos

	return root


static func spawn_danger_ring(
	parent: Node,
	world_pos: Vector3,
	radius: float,
	duration: float = DANGER_RING_DEFAULT_LIFETIME,
	color: Color = Color(1.0, 0.24, 0.18, 0.72)
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null

	var r := maxf(radius, 0.5)
	var dur := maxf(duration, 0.08)
	var root := Node3D.new()
	root.name = "CombatDangerRing"
	root.set_meta("combat_juice_kind", "danger_ring")
	root.set_meta("lifetime", dur)
	root.set_meta("radius", r)

	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	outer_mat.albedo_color = Color(color.r, color.g, color.b, clampf(color.a + 0.18, 0.0, 1.0))

	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fill_mat.albedo_color = Color(color.r, color.g, color.b, color.a * 0.42)

	var is_headless := DisplayServer.get_name() == "headless"

	var border_ring := MeshInstance3D.new()
	border_ring.name = "DangerBorderRing"
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.12, r - 0.14)
	torus.outer_radius = r
	torus.rings = 24
	torus.ring_segments = 6
	border_ring.mesh = torus
	border_ring.material_override = outer_mat
	border_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_headless:
		border_ring.visible = false
	root.add_child(border_ring)

	var fill_disc := MeshInstance3D.new()
	fill_disc.name = "DangerFillDisc"
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.03
	cyl.radial_segments = 24
	fill_disc.mesh = cyl
	fill_disc.scale = Vector3(0.12, 1.0, 0.12)
	fill_disc.material_override = fill_mat
	fill_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_headless:
		fill_disc.visible = false
	root.add_child(fill_disc)

	var ground_pos := world_pos + Vector3(0.0, 0.08, 0.0)
	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = ground_pos
		var tw: Tween = root.create_tween()
		tw.set_parallel(true)
		tw.tween_property(fill_disc, "scale", Vector3(1.0, 1.0, 1.0), dur) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(fill_mat, "albedo_color:a", color.a * 0.78, dur * 0.78)
		tw.tween_property(outer_mat, "albedo_color:a", 0.0, dur * 0.22).set_delay(dur * 0.78)
		tw.tween_property(fill_mat, "albedo_color:a", 0.0, dur * 0.22).set_delay(dur * 0.78)
		tw.chain().tween_callback(func():
			if is_instance_valid(root):
				if DisplayServer.get_name() == "headless":
					if is_instance_valid(border_ring):
						border_ring.mesh = null
					if is_instance_valid(fill_disc):
						fill_disc.mesh = null
				root.queue_free()
		)
	else:
		root.position = ground_pos

	return root

