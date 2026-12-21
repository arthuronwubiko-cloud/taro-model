class_name CoreLoopSystem
extends Node

signal state_changed(stage: int, title: String, objective: String, hint: String, progress: float, target_label: String)
signal upgrade_options_available()
signal loop_completed()

enum Stage {
	AWAKEN,
	EQUIP,
	PRACTICE,
	CONFRONT,
	UPGRADE,
	COMPLETE
}

const STAGES := [
	{
		"title": "Awaken the First Path",
		"objective": "Reach the nearest Unknown Pathway Shrine and press E.",
		"hint": "Violet light marks the shrine. Follow the objective panel."
	},
	{
		"title": "Claim Your First Weapon",
		"objective": "Buy or forge a weapon in Slot [2].",
		"hint": "Merchant Amara sells weapons; Forgemaster Kaelen can forge one."
	},
	{
		"title": "Learn the Combat Rhythm",
		"objective": "Land 3 attacks on the Trial Mossback.",
		"hint": "Use Left Click / R2. The third hit is your heavy finisher."
	},
	{
		"title": "Defeat the Trial Mossback",
		"objective": "Defeat the Mossback and secure your first reward.",
		"hint": "Keep moving, dodge with Q / R3, and use the 3-hit combo."
	},
	{
		"title": "Choose Your First Upgrade",
		"objective": "Choose Vanguard, Grapple, or Arcane.",
		"hint": "Each choice permanently opens a different build path."
	}
]

const UPGRADE_NODES := {
	"vanguard": "c_root",
	"grapple": "g_root",
	"arcane": "p_root"
}

var progression: ProgressionSystem
var combat: CombatAndCraftingSystem
var story: StoryAndFactionSystem
var skill_tree: SkillTreeSystem
var player: PlayerController
var world: WorldManager

var active: bool = false
var game_active: bool = false
var completed: bool = false
var stage: int = Stage.AWAKEN
var attack_count: int = 0
var elapsed_seconds: float = 0.0
var trial_enemy: EnemyEntity = null
var target_label: String = ""
var enemy_spawn_hook: Callable = Callable()

func setup(
	prog: ProgressionSystem,
	comb: CombatAndCraftingSystem,
	story_system: StoryAndFactionSystem,
	skills: SkillTreeSystem,
	ply: PlayerController,
	wld: WorldManager
) -> void:
	progression = prog
	combat = comb
	story = story_system
	skill_tree = skills
	player = ply
	world = wld

func start() -> void:
	active = true
	game_active = true
	completed = false
	stage = Stage.AWAKEN
	attack_count = 0
	elapsed_seconds = 0.0
	_sync_from_existing_progress()

func resume() -> void:
	game_active = true
	if completed:
		active = false
		return
	active = true
	_sync_from_existing_progress()

func set_game_active(enabled: bool) -> void:
	game_active = enabled
	if not enabled and is_instance_valid(trial_enemy):
		trial_enemy.queue_free()
		trial_enemy = null

func record_attack(enemy: EnemyEntity = null) -> void:
	if not active or not game_active or stage != Stage.PRACTICE:
		return
	if enemy != null and enemy != trial_enemy:
		return
	attack_count = mini(3, attack_count + 1)
	_emit_state()
	if attack_count >= 3:
		_advance_to(Stage.CONFRONT)

func choose_upgrade(choice: String) -> Dictionary:
	if not active or stage != Stage.UPGRADE:
		return {"ok": false, "message": "The first upgrade choice is not available."}
	var key := choice.to_lower().strip_edges()
	if not UPGRADE_NODES.has(key):
		return {"ok": false, "message": "Choose Vanguard, Grapple, or Arcane."}
	if skill_tree == null or progression == null:
		return {"ok": false, "message": "Upgrade system unavailable."}

	var node_id := String(UPGRADE_NODES[key])
	if not skill_tree.has_skill(node_id):
		skill_tree.grant_skill_points(1)
		var unlock_result := skill_tree.unlock_node(node_id, progression)
		if not bool(unlock_result.get("ok", false)):
			return {"ok": false, "message": String(unlock_result.get("message", "Upgrade unavailable."))}

	progression.gold_pounds += 75
	progression.add_xp(100)
	progression.stats_changed.emit()
	if story:
		story.set_stat_max("core_loop", 1, progression)
	completed = true
	active = false
	stage = Stage.COMPLETE
	target_label = ""
	_emit_state()
	loop_completed.emit()
	return {"ok": true, "message": "First Loop complete — %s path unlocked!" % key.capitalize()}

func to_save_dict() -> Dictionary:
	return {
		"active": active,
		"completed": completed,
		"stage": stage,
		"attack_count": attack_count,
		"elapsed_seconds": elapsed_seconds
	}

func from_save_dict(data: Dictionary) -> void:
	completed = bool(data.get("completed", false))
	stage = clampi(int(data.get("stage", Stage.AWAKEN)), Stage.AWAKEN, Stage.COMPLETE)
	attack_count = clampi(int(data.get("attack_count", 0)), 0, 3)
	elapsed_seconds = maxf(float(data.get("elapsed_seconds", 0.0)), 0.0)
	active = bool(data.get("active", not completed))
	game_active = false
	if completed:
		active = false
		return
	_sync_from_existing_progress()

func _process(delta: float) -> void:
	if not active or not game_active or completed:
		return
	elapsed_seconds += delta
	match stage:
		Stage.AWAKEN:
			if story and story.get_stat("shrine") >= 1:
				_advance_to(Stage.EQUIP)
		Stage.EQUIP:
			if combat and combat.has_any_weapon():
				_advance_to(Stage.PRACTICE)
				_spawn_trial_enemy()
		Stage.PRACTICE:
			if attack_count >= 3:
				_advance_to(Stage.CONFRONT)
			elif not is_instance_valid(trial_enemy):
				trial_enemy = null
				_spawn_trial_enemy()
		Stage.CONFRONT:
			if not is_instance_valid(trial_enemy):
				_advance_to(Stage.UPGRADE)
		Stage.UPGRADE:
			pass

func _sync_from_existing_progress() -> void:
	if completed:
		return
	if story and story.get_stat("shrine") < 1:
		_advance_to(Stage.AWAKEN)
	elif combat and not combat.has_any_weapon():
		_advance_to(Stage.EQUIP)
	elif attack_count < 3:
		_advance_to(Stage.PRACTICE)
		_spawn_trial_enemy()
	elif stage == Stage.CONFRONT:
		_advance_to(Stage.CONFRONT)
		_spawn_trial_enemy()
	elif is_instance_valid(trial_enemy):
		_advance_to(Stage.CONFRONT)
	else:
		_advance_to(Stage.UPGRADE)

func _advance_to(next_stage: int) -> void:
	stage = clampi(next_stage, Stage.AWAKEN, Stage.UPGRADE)
	if stage == Stage.PRACTICE:
		attack_count = 0
		target_label = "Trial Mossback"
	elif stage == Stage.CONFRONT:
		target_label = "Trial Mossback"
	elif stage == Stage.UPGRADE:
		target_label = "First Upgrade"
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		upgrade_options_available.emit()
	else:
		target_label = ""
	_emit_state()

func _spawn_trial_enemy() -> void:
	if trial_enemy != null and is_instance_valid(trial_enemy):
		return
	if player == null or world == null:
		return
	var forward := -player.transform.basis.z.normalized()
	var pos := player.global_position + forward * 11.0
	pos.y = world.get_terrain_height(pos.x, pos.z) + 1.5
	trial_enemy = EnemyEntity.new()
	trial_enemy.name = "CoreLoop_Trial_Mossback"
	trial_enemy.is_duel_opponent = true
	world.get_parent().add_child(trial_enemy)
	trial_enemy.setup_species("Mossback_Strider", 5, pos, player, progression)
	if enemy_spawn_hook.is_valid():
		enemy_spawn_hook.call(trial_enemy, "Mossback_Strider")
	trial_enemy.defeated.connect(_on_trial_enemy_defeated)
	trial_enemy.duel_defeated.connect(func(_species_name: String):
		if stage == Stage.CONFRONT:
			_advance_to(Stage.UPGRADE)
	)
	world.spawn_vfx_burst(pos + Vector3(0, 1.0, 0), Color(0.86, 0.78, 0.30, 0.92), 1.8, true)
	if player:
		player.status_message.emit("TRAINING ENEMY: Trial Mossback — practice 3 attacks, then defeat it.")

func _on_trial_enemy_defeated(_tier: String, _reward: Dictionary) -> void:
	if story:
		story.notify("kills", 1, progression)
		story.notify("kill:Mossback_Strider", 1, progression)
	if stage == Stage.CONFRONT:
		_advance_to(Stage.UPGRADE)

func _emit_state() -> void:
	if stage < 0 or stage >= STAGES.size():
		return
	var data: Dictionary = STAGES[stage]
	var progress := float(stage) / float(STAGES.size() - 1)
	if stage == Stage.PRACTICE:
		progress = (float(stage) + float(attack_count) / 3.0) / float(STAGES.size() - 1)
	state_changed.emit(
		stage,
		String(data["title"]),
		String(data["objective"]).replace("3 attacks", "%d / 3 attacks" % attack_count),
		String(data["hint"]),
		progress,
		target_label
	)
