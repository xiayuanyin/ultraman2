extends "res://tests/CombatTest.gd"

func hold(ticks: int) -> void:
	for i in ticks:
		await process_frame
		game.camera_x = 200
		game._physics_process(TICK)
		game.camera_x = 200
		game._refresh_frame()

func arrange(distance: float, heavy := false) -> Dictionary:
	var opponent := setup(1.0, distance, heavy)
	game.player.energy = 0.0
	game.finisher_time = 0.0
	game.last_action_time = 0.0
	game._refresh_frame()
	return opponent

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Record with Godot's window and --write-movie")
		quit(1)
		return
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.combat_labels = false
	game.sound.set_volume(0.65)
	seed(314)
	var enemy := arrange(190)
	await hold(14)
	game._begin_move(Moves.LIFT)
	await hold(49)
	check(enemy.hp == 500, "Recorded whiff")
	enemy = arrange(82)
	await hold(14)
	Input.action_press("attack")
	for i in 95:
		await hold(1)
		if game.hitstop > 0 and game.move == Moves.CROSS:
			break
	Input.action_release("attack")
	await hold(54)
	check(enemy.hp == 432, "Recorded full chain and light landing")
	enemy = arrange(84, true)
	await hold(13)
	game._begin_move(Moves.CROSS)
	await hold(49)
	check(enemy.hp == 477 and enemy.pos.y == game.GROUND_Y, "Recorded grounded guardian")
	enemy = arrange(82)
	await hold(13)
	game._begin_move(Moves.LIFT)
	await hold(9)
	game._buffer_attack()
	game.jump_buffer = true
	await hold(57)
	check(enemy.hp == 463, "Recorded launch and air follow-up")
	enemy = arrange(336)
	game.skill_buffer = true
	await hold(68)
	check(enemy.hp == 446, "Recorded gravity pull and blast")
	enemy = arrange(-214)
	var guardian: Dictionary = game.enemies[3]
	guardian.pos = game.player.pos + Vector2(456, 0)
	guardian.dead = false
	guardian.attack = 10
	game.player.energy = 100
	await hold(11)
	game._start_finisher()
	await hold(132)
	check(enemy.hp == 364 and guardian.hp == 44, "Recorded three meteor waves on both sides")
	quit(0 if failures == 0 else 1)
