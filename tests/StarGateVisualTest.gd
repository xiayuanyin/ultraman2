extends SceneTree

const TICK := 1.0 / 60.0
var game
var destination: String

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	game._refresh_frame()
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.get_size() == Vector2i(1280, 720))
	assert(image.save_png(destination.path_join(label + ".png")) == OK)

func tick(count: int) -> void:
	for frame in count:
		game._physics_process(TICK)

func setup(distance: float, hero := 0) -> void:
	game.build.select_hero(hero)
	game.begin_run()
	game.effects.rng.seed = 42
	game.player.pos.x = 900
	game.camera_x = 440
	game.pickups.clear()
	game.stage_banner_time = 0
	game.enemies[0].pos.x = 900 + distance

func run() -> void:
	var args := OS.get_cmdline_user_args()
	destination = args[0] if not args.is_empty() else OS.get_cache_dir().path_join("star-gate-visual")
	DirAccess.make_dir_recursive_absolute(destination)
	root.size = Vector2i(1280, 720)
	game = load("res://StarGate.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.sound.set_volume(0)
	game.combat_labels = false
	await capture("00-loadout")
	game.chooser.row = 1
	game.chooser._show_hero()
	for frame in 34:
		await RenderingServer.frame_post_draw
	await capture("00-loadout-skill")
	setup(150)
	await capture("01-approach")
	game._begin_move(game.Moves.STRAIGHT)
	tick(6)
	await capture("02-miss")
	setup(110)
	game._buffer_attack()
	tick(6)
	await capture("03-hit")
	tick(21)
	await capture("04-rhythm")
	game.enemies[0].pos.x = game.player.pos.x + 82
	tick(22)
	game._gain_energy(100)
	tick(15)
	await capture("05-warning")
	tick(14)
	await capture("05-warning-jump")
	game._open_draft(game.build.first_offers(), false)
	for frame in 9:
		await RenderingServer.frame_post_draw
	await capture("06-draft")
	if game.chooser.preview:
		game.chooser.preview._seek(42)
		game.chooser.preview.set_process(false)
		await capture("06-draft-stills")
	game.choose_upgrade("V1")
	game.enemies[0].dead = true
	game.enemies[1].pos.x = 1020
	game.enemies[2].pos.x = 1320
	tick(1)
	game.ready_time = 0
	await capture("07-boundary")
	game._cast_lesser()
	tick(9)
	game.finisher_buffer = true
	tick(5)
	await capture("07-pull")
	tick(14)
	await capture("08-burst")
	tick(24)
	await capture("09-meteor")
	setup(82, 1)
	game._cast_lesser()
	tick(15)
	await capture("10-shield")
	game._receive_hit(game.enemies[0])
	tick(5)
	await capture("11-block")
	setup(82, 1)
	game._cast_lesser()
	tick(233)
	await capture("12-expiry")
	for index in [0, 3]:
		setup(87)
		for i in index + 1:
			game.enemies[i].dead = i != index
		game.enemies[index].active = true
		game.enemies[index].pos.x = 987
		game._begin_move(game.Moves.CROSS)
		tick(26)
		await capture("13-recoil-%d" % index)
	setup(240, 2)
	game._cast_lesser()
	tick(7)
	await capture("14-dash")
	tick(10)
	game.player.facing = -1.0
	game.player.energy = 100.0
	game._start_finisher()
	tick(12)
	await capture("15-beam")
	setup(180, 3)
	game.build.cards.append("F1")
	game._cast_lesser()
	tick(37)
	await capture("16-ice")
	for chapter in [4, 5, 8]:
		game._load_stage(chapter)
		game.stage_banner_time = 0
		game.player.pos.x = 630
		game.camera_x = 170
		tick(44)
		await capture("17-warning-%d" % chapter)
	print("Captured Star Gate at ", destination)
	quit()
