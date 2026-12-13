extends SceneTree

var game
var scenario := ""
var tick := 0

func _initialize() -> void:
	call_deferred("run")

func _physics_process(_delta: float) -> bool:
	if scenario.is_empty() or scenario == "draft":
		return false
	if tick % 210 == 0:
		game.effects.clear()
		game.player.energy = 100
		game.enemies[0].dead = true
		for i in [1, 2]:
			var enemy: Dictionary = game.enemies[i]
			enemy.active = true
			enemy.hp = 10000
			enemy.pos.x = game.player.pos.x + (i * 300 - 160)
		game._cast_lesser()
		game.finisher_buffer = true
	game._physics_process(1.0 / 60.0)
	tick += 1
	return false

func run() -> void:
	root.size = Vector2i(1280, 720)
	game = load("res://StarGate.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.sound.set_volume(0)
	for mode in ["duo", "awakened", "draft"]:
		game.begin_run()
		if mode == "draft":
			game._open_draft(game.build.first_offers(), false)
		else:
			game.build.first_claimed = true
			game.build.cards.assign(["V1", "V2", "V3"])
			if mode == "awakened":
				game.build.cards.append_array(["MX", "M1", "M2", "M3", "J1", "J2"])
				game._load_stage(8)
			game.player.pos.x = 900
			game.camera_x = 440
			game.pickups.clear()
		tick = 0
		scenario = mode
		await create_timer(4.0).timeout
		for take in 3:
			var times := PackedInt64Array()
			var start := Time.get_ticks_usec()
			var previous := start
			while previous - start < 30000000:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append(now - previous)
				previous = now
			times.sort()
			print("%s %d   %.1f fps   p95 %.3f ms" % [mode, take + 1, times.size() * 1e6 / (previous - start), times[ceili(times.size() * 0.95) - 1] / 1000.0])
	quit()
