extends "res://tests/StarGateTest.gd"

var game

func reset(distance := 82.0, facing := 1.0) -> Dictionary:
	game.build.select_hero(0)
	game.begin_run()
	game.active_gamepad = -1
	game.stage_banner_time = 0
	game.pickups.clear()
	game.player.pos.x = 1000
	game.camera_x = 540
	game.player.facing = facing
	var enemy: Dictionary = game.enemies[0]
	enemy.pos.x = game.player.pos.x + facing * distance
	enemy.facing = -facing
	return enemy

func check_ranges() -> void:
	for facing in [-1.0, 1.0]:
		for distance in [120, 121, 125, 130, 150, 179]:
			var enemy := reset(distance, facing)
			var hint: Array = game.hud.guide()
			var dash: bool = hint[1].contains("突进")
			check(dash == (distance > 120) and (not dash or hint[1].contains("←" if facing < 0 else "→")), "Mirrored opening at %d" % distance)
			var direction := "move_left" if facing < 0 else "move_right"
			if dash:
				Input.action_press(direction)
			game._buffer_attack()
			game._physics_process(TICK)
			Input.action_release(direction)
			tick(game, 7)
			check(enemy.hp == (72 if dash else 79), "First contact at %d" % distance)
	for sample in [["F1", 40], ["F2", 0], ["D1", 42], ["D2", 20], ["D3", 0], ["S1", 0]]:
		var enemy := reset(353)
		enemy.hp = 500
		enemy.max_hp = 500
		game.build.lesser = sample[0].left(1)
		game.build.cards.append(sample[0])
		game.unused_upgrades[game.build.lesser] = true
		var hint: Array = game.hud.guide()
		check((hint[0] == "L") == (sample[1] > 0), "353 range " + sample[0])
		if sample[0] == "D2":
			check(hint[1].contains("终点"), "Endpoint-only hint")
		game._cast_lesser()
		tick(game, 50)
		check(enemy.hp == 500 - sample[1], "Unchanged damage " + sample[0])

func check_jump() -> void:
	for early in range(1, 8):
		reset()
		game._begin_move(game.Moves.STRAIGHT)
		game.move_frame = game.move_total() + 1 - early
		game.jump_buffer = true
		tick(game, early + 1)
		check(game.player.on_floor == (early == 7), "Recovery jump %d frames early" % early)
		reset()
		game.player.on_floor = false
		game.player.pos.y -= (early - 0.5) * 10 + early * (early + 1) * game.GRAVITY * TICK * TICK / 2
		game.player.vel.y = 600
		game.jump_buffer = true
		tick(game, early + 1)
		check(game.player.on_floor == (early == 7), "Landing jump %d frames early" % early)
	reset()
	game._begin_move(game.Moves.STRAIGHT)
	game.move_frame = game.move_total() - 5
	game.hitstop = 7
	game.jump_buffer = true
	tick(game, 14)
	check(not game.player.on_floor and not game.jump_buffer, "Hitstop preserves all six future frames")
	reset()
	game.jump_buffer = true
	game._set_paused(true)
	game._set_paused(false)
	tick(game, 1)
	check(game.player.on_floor, "Pause discards jump")
	game.jump_buffer = true
	game._open_draft(game.build.first_offers(), false)
	game.choose_upgrade("V1")
	tick(game, 1)
	check(game.player.on_floor, "Draft discards jump")

func check_warnings() -> void:
	var enemy := reset()
	enemy.hp -= 1
	game._gain_energy(100)
	tick(game, 28)
	check(game.is_warning(enemy) and game.hud.guide()[1].contains("跳跃") and not game.hud.show_ready(game.hud.warning_enemy()), "Danger overrides full energy")
	game.build.lesser = "S"
	check(game.hud.guide()[0] == "L", "Blockable warning teaches shield")
	game._cast_lesser()
	check(game.hud.guide()[0] == "" and game.hud.guide()[1].contains("1"), "Show remaining layers")
	tick(game, 49)
	check(game.battle.shield_layers == 1, "First tell lasts 0.85 seconds")
	tick(game, 3)
	check(game.battle.shield_layers == 0 and game.player.hp == 100, "Shield absorbs the scheduled strike")
	enemy = reset()
	enemy.hp -= 1
	tick(game, 30)
	game._damage_enemy(enemy, 11, game.Moves.STRAIGHT, enemy.pos)
	check(not game.is_warning(enemy), "Hit interrupts melee")
	tick(game, 18)
	check(not game.is_warning(enemy), "Interrupted attack stays cancelled")
	enemy = reset()
	enemy.hp = 10
	game.player.energy = 100
	game._start_finisher()
	tick(game, 80)
	check(game.hitstop == 0 and game.shake == 0 and game.hud.stars.size() == 1, "Dead meteor target cannot shake camera again")

func check_rhythm_and_locks() -> void:
	reset()
	for step in [game.Moves.STRAIGHT, game.Moves.HOOK]:
		game.player.attack_step = step
		for gap in [1, 20, 21, 48, 49]:
			game.attack_gap = gap
			var label := "快接" if gap < 21 else ("连拳" if step == game.Moves.STRAIGHT else "回旋")
			check(game.hud.rhythm_label() == ("" if gap == 49 else label), "Branch frame %d" % gap)
	game.attack_gap = 21
	game._buffer_attack()
	check(game.hud.rhythm_label().is_empty(), "Queued attack hides branch")
	for lock in ["D", "B", "M", "retry"]:
		reset()
		game.jump_buffer = true
		if lock == "D":
			game.build.lesser = "D"
			game._cast_lesser()
		elif lock == "retry":
			game._retry_stage()
		else:
			game.build.ultimate = lock
			game.player.energy = 100
			game._start_finisher()
		tick(game, 2)
		check(not game.jump_buffer and game.player.on_floor, "No jump after " + lock)
	var enemy := reset(-82)
	game._receive_hit(enemy)
	check(game.effects.sparks[0].pos.x < game.player.pos.x, "A rear hit flashes behind the hero")

func check_timing() -> void:
	var enemy := reset()
	game.player.energy = 75
	var warning := -1
	var jump := -1
	for frame in 170:
		if frame == 0:
			Input.action_press("attack")
		elif frame == 54:
			Input.action_release("attack")
		await physics_frame
		game._physics_process(TICK)
		if game.is_warning(enemy):
			if warning == -1:
				warning = frame
				check(game.ready_time > 0 and game.player.energy == 100 and not game.hud.show_ready(game.hud.warning_enemy()), "Reproduced simultaneous readiness and warning")
			if game.hud.guide()[0] == "空格" and jump == -1:
				jump = frame
				game.jump_buffer = true
	check(jump > warning and warning >= 0 and game.player.hp == 100, "Following the jump hint avoids the first attack")
	enemy = reset()
	game.build.first_claimed = true
	enemy.dead = true
	for index in [1, 2]:
		game.enemies[index].pos.x = game.player.pos.x + (82 if index == 1 else -82)
	var strikes: Array[int] = []
	for frame in 130:
		tick(game, 1)
		for index in [1, 2]:
			if game.enemies[index].strike_pose == 0.13:
				strikes.append(frame)
	check(strikes.size() == 2 and strikes[1] - strikes[0] >= 36, "Twin melee strikes are staggered by at least 0.6 seconds")
	reset()
	game._load_stage(3)
	game.build.lesser = "S"
	game.build.first_claimed = true
	game.enemies[0].dead = true
	game.enemies[1].pos.x = game.player.pos.x - 80
	game.enemies[2].pos.x = game.player.pos.x + 145
	game.enemies[2].attack_wait = 0
	tick(game, 35)
	check(game.is_warning(game.enemies[2]) and not game.is_warning(game.enemies[1]), "Special and melee tells never overlap")
	game.player.pos.x += 120
	check(game.hud.guide()[0] != "L", "No shield hint after leaving the landing zone")

func check_previews() -> void:
	var preview = load("res://scripts/StarGatePreview.gd").new()
	test_root.add_child(preview)
	reset()
	for id in game.build.CARDS:
		var category: String = id.left(1)
		if category in game.build.LESSER:
			game.build.lesser = category
		elif category in game.build.ULTIMATE:
			game.build.ultimate = category
		preview.show_card(id, game.build)
		check(preview.upgraded and preview.demo.build.has(id), "Preview starts on the selected card " + id)
		if id == "M1":
			check(preview.demo.meteor_wave == 2 and preview.demo.player.energy == 0, "Seek simulates both initial meteors")
		if id == "OX":
			check(preview.demo.battle.ammo_left() == 1, "Seek simulates the previous satellite shots")
		preview._seek(90)
		if id == "V3":
			check(preview.demo.player.hp == 100 and preview.demo.battle.temporary_shield == 0, "Star shell blocks the preview hit")
	preview.stop()
	preview.queue_free()

func run() -> void:
	game = load("res://StarGate.tscn").instantiate()
	test_root.add_child(game)
	game.set_physics_process(false)
	check_ranges()
	check_jump()
	check_warnings()
	check_rhythm_and_locks()
	await check_timing()
	check_previews()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: mirrored hints, skill reach, buffered jumps, warning priority and meteor cleanup")
	quit(0 if failures.is_empty() else 1)
