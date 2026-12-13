extends "res://tests/CombatTest.gd"

var destination := ""

func render_capture(label: String) -> void:
	game._refresh_frame()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	check(frame.get_size() == Vector2i(1280, 720), "Capture is 1280 × 720")
	check(frame.get_pixel(80, 320) != frame.get_pixel(680, 610), "Capture has visible pixels")
	check(frame.save_png(destination.path_join(label + ".png")) == OK, "Save " + label)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run the visual test with a window")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	destination = args[0] if not args.is_empty() else OS.get_cache_dir().path_join("light-adventure")
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(1280, 720)
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.sound.set_volume(0)
	await render_capture("00-welcome")
	game.combat_labels = false
	for strike in 4:
		setup(1, 83)
		game._begin_move(strike)
		contact(true)
		await render_capture("0%d-contact" % (strike + 1))
		if strike == Moves.CROSS:
			for tick in 4:
				game._physics_process(TICK)
			await render_capture("04-cross-burst")
			for tick in game.hitstop + 3:
				game._physics_process(TICK)
			await render_capture("04-recoil")
			for tick in 24:
				game._physics_process(TICK)
			await render_capture("04-landing")
	setup(-1, 83, true)
	game._begin_move(Moves.CROSS)
	contact(true)
	await render_capture("05-guardian-left")
	for tick in game.hitstop + 11:
		game._physics_process(TICK)
	await render_capture("05-guardian-brace")
	setup(1, 181)
	game._begin_move(Moves.LIFT)
	contact(false)
	await render_capture("06-whiff")
	setup(1, 83)
	game._begin_move(Moves.LIFT)
	contact(true)
	game.jump_buffer = true
	game._buffer_attack()
	for i in 11:
		game._physics_process(TICK)
	await render_capture("07-air")
	setup(-1, 149)
	Input.action_press("move_left")
	game._start_attack()
	Input.action_release("move_left")
	contact(true)
	await render_capture("07-dash-left")
	setup(1, 330)
	var heavy: Dictionary = game.enemies[3]
	heavy.pos = game.player.pos + Vector2(-285, 0)
	heavy.facing = 1.0
	heavy.dead = false
	game.skill_buffer = true
	for tick in 14:
		game._physics_process(TICK)
	await render_capture("07-vortex-pull")
	for tick in 16:
		game._physics_process(TICK)
	await render_capture("07-vortex-burst")
	for tick in 12:
		game._physics_process(TICK)
	await render_capture("07-vortex-launch")
	for branch in [Moves.COMET, Moves.ORBIT]:
		setup(1, 88)
		game._begin_move(branch)
		for tick in (14 if branch == Moves.COMET else 11):
			game._physics_process(TICK)
		await render_capture("07-comet" if branch == Moves.COMET else "07-orbit")
	setup(1, 82)
	game._buffer_attack()
	for tick in 28:
		game._physics_process(TICK)
	await render_capture("07-delay")
	game._gain_energy(100)
	game.active_gamepad = 0
	for tick in 15:
		game._physics_process(TICK)
	await render_capture("07-ready-gamepad")
	game.active_gamepad = -1
	setup(1, -201)
	var second: Dictionary = game.enemies[3]
	second.pos = game.player.pos + Vector2(458, 0)
	second.dead = false
	second.attack = 10
	game.player.energy = 100
	game._start_finisher()
	for i in 24:
		game._physics_process(TICK)
	await render_capture("08-meteor-approach")
	for i in 9:
		game._physics_process(TICK)
	await render_capture("09-meteor-impact")
	game._set_paused(true)
	await render_capture("10-pause")
	game._set_paused(false)
	for tick in 41:
		game._physics_process(TICK)
	await render_capture("10-meteor-descent")
	for tick in 10:
		game._physics_process(TICK)
	await render_capture("10-meteor-finale")
	for i in [1, 2]:
		game.finisher_time = 0.0
		game._load_stage(i)
		game.player.pos.x = 660.0
		game.camera_x = 200
		game.stage_banner_time = 0.0
		await render_capture("1%d-stage" % i)
	game.player.pos.x = 3170
	game._update_camera(2.0)
	game._refresh_frame()
	for enemy in game.enemies:
		game._damage_enemy(enemy, enemy.hp, Moves.STRAIGHT, enemy.pos + Vector2.UP * 100)
		for tick in 60 if enemy != game.enemies.back() else 18:
			game._physics_process(TICK)
	await render_capture("13-final-star")
	game.player.pos.x = game.WORLD_END - 100
	game._physics_process(TICK)
	await render_capture("14-victory")
	print("Visual captures: ", destination)
	quit(0 if failures == 0 else 1)
