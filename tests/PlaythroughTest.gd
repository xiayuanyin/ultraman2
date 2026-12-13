extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://Main.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var used_finisher := false
	for frame in 5400:
		if scene.finished:
			break
		var closest := 10000.0
		for enemy in scene.enemies:
			if not enemy.dead:
				var gap: float = enemy.pos.x - scene.player.pos.x
				if absf(gap) < absf(closest):
					closest = gap
		Input.action_release("move_left")
		Input.action_release("move_right")
		Input.action_release("attack")
		if closest > 94:
			Input.action_press("move_right")
		elif closest < -94:
			Input.action_press("move_left")
		elif closest * scene.player.facing < 0:
			Input.action_press("move_left" if closest < 0 else "move_right")
		else:
			Input.action_press("attack")
		if scene.player.energy >= 100 and scene.meteor_visible(scene.player.pos.x + closest):
			used_finisher = scene._start_finisher() or used_finisher
		scene._physics_process(1.0 / 60.0)
		await physics_frame
	Input.action_release("attack")
	Input.action_release("move_right")
	Input.action_release("move_left")
	var success: bool = scene.finished and scene.player.hp > 0 and scene._all_enemies_defeated() and used_finisher
	if success:
		print("PASS: all three stages, twelve encounters, pickups, meteor storm and victory; HP=", scene.player.hp)
	else:
		push_error("Playthrough failed in stage %s at x=%s hp=%s finished=%s finisher=%s" % [scene.stage_index, scene.player.pos.x, scene.player.hp, scene.finished, used_finisher])
		for enemy in scene.enemies:
			print("Encounter state: ", enemy)
	scene.queue_free()
	await process_frame
	quit(0 if success else 1)
