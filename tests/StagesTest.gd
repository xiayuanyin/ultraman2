extends SceneTree

const TICK := 1.0 / 60.0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error(label)

func check_training(scene) -> void:
	check(scene.hud.guide()[0] == "D", "The first hint teaches movement")
	var target: Dictionary = scene.enemies[0]
	scene.player.pos.x = target.pos.x - 75
	for tick in 120:
		scene._physics_process(TICK)
	check(scene.player.hp == 100 and scene.hud.guide()[0] == "J", "The first monster waits for a beginner to attack")
	scene._start_attack()
	for tick in 60:
		scene._physics_process(TICK)
	check(scene.is_warning(target) and scene.hud.guide()[0] == "空格", "The monster warns before fighting back")
	scene._damage_enemy(target, target.hp, scene.Moves.STRAIGHT, target.pos + Vector2.UP * 100)
	var crystal: Dictionary = scene.pickups.filter(func(item): return item.has("rainbow")).front()
	scene.player.pos.x = crystal.pos.x
	scene.player.hp = 90
	scene._update_pickups(TICK)
	check(crystal in scene.pickups and scene.hud.guide()[0] == "空格", "The optional crystal invites a jump")
	scene.jump_buffer = true
	for tick in 10:
		scene._physics_process(TICK)
	check(crystal not in scene.pickups and scene.player.hp == 100 and scene.player.energy == 100, "Jumping collects the crystal and caps health and energy")

func check_retry(scene) -> void:
	var energy: float = scene.entry_energy
	var target: Dictionary = scene.enemies[0]
	scene._damage_enemy(target, target.hp, scene.Moves.STRAIGHT, target.pos + Vector2.UP * 100)
	scene.player.energy = 0
	scene.player.hp = 0
	scene._update_enemies(TICK)
	check(scene.finished and scene.menu.visible and scene.restart_button.has_focus(), "Defeat offers the current stage again")
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	scene._input(accept)
	check(not scene.finished and not scene.menu.visible and scene.stage_index == 1, "Retry keeps the second stage")
	check(scene.player.hp == 100 and scene.player.energy == energy, "Retry restores health and entry energy")
	check(scene.hud.stars.is_empty() and not scene.enemies[0].dead, "Retry restores monsters and clears only this stage's stars")

func clear_stage(scene) -> void:
	for actor in scene.fighters.monsters:
		actor.monster_pose(0.2, 0.3, false, 1.0, 0.0, -1, 1.0)
		for joint in actor.joints:
			var part = actor.model_joints.get(joint)
			var pose: Transform3D = actor.transforms[actor.joints[joint].bone_idx]
			check(part != null and part.transform.orthonormalized().is_equal_approx(pose), "Monster %d follows %s" % [actor.variant, joint])
		for side in ["near_", "far_"]:
			var arm = actor.model_joints.get(side + "lower")
			var wrist = actor.model_joints.get(side + "wrist")
			check(arm != null and wrist != null and (arm.transform * Vector3.UP).is_equal_approx(wrist.position), "Forearm reaches wrist")
	for enemy in scene.enemies:
		if not enemy.dead:
			scene._damage_enemy(enemy, enemy.hp, scene.Moves.STRAIGHT, enemy.pos + Vector2.UP * 100)
	check(scene.hud.stars.size() == 4 and scene.hud.guide()[0] == "D", "Four stars lead to the gate")
	scene.player.pos.x = scene.WORLD_END - 100.0
	scene._update_enemies(TICK)
	check(scene.finished or scene.hud.stars.is_empty(), "A new stage starts with empty star slots")

func run() -> void:
	var scene = load("res://Main.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.active_gamepad = -1
	check(scene.stage_index == 0 and scene.enemies.size() == 4, "Stage one loads the training roster")
	check_training(scene)
	clear_stage(scene)
	check(scene.stage_index == 1 and not scene.finished, "Clearing stage one advances to stage two")
	check(scene.enemies[0].sprite_id == 1 and scene.enemies[1].sprite_id == 2, "Stage two loads new monster sprites")
	check_retry(scene)
	clear_stage(scene)
	check(scene.stage_index == 2 and not scene.finished, "Clearing stage two advances to stage three")
	check(scene.enemies[2].sprite_id == 4 and scene.enemies[3].max_hp == 270, "Stage three loads the guardian roster")
	clear_stage(scene)
	check(scene.finished and scene.stage_index == 2, "Clearing final stage completes the campaign")
	scene.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: beginner hints, rainbow crystal, stars, retry, three-stage progression and monster rosters")
	quit(0 if failures.is_empty() else 1)
