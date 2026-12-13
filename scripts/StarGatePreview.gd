extends SubViewport

const Moves = preload("res://scripts/Moves.gd")
const TICK := 1.0 / 60.0
const SHOWCASE_FRAMES := 270

var demo: Node2D
var card := ""
var source
var frame := 0
var accumulator := 0.0
var upgraded := false
var preview_frames: Dictionary = {}

func _ready() -> void:
	size = Vector2i(1280, 720)
	world_2d = World2D.new()
	stop()

func show_card(id: String, build) -> void:
	card = id
	source = build
	_start()

func show_hero(build, skill := "") -> void:
	card = skill
	source = build
	_start()

func _start() -> void:
	_prepare_demo()
	begin_take(card.length() == 2)
	_enable_rendering()
	set_process(true)

func _prepare_demo() -> void:
	if demo == null:
		demo = load("res://Main.tscn").instantiate()
		demo.star_gate_enabled = true
		demo.preview_only = true
		add_child(demo)

func _enable_rendering() -> void:
	demo.fighters.stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	render_target_update_mode = SubViewport.UPDATE_ALWAYS

func stop() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if demo:
		demo.fighters.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)

func still(id: String, build) -> Texture2D:
	var key := "%s:%s:%s" % [id, build.hero, build.cards]
	return preview_frames.get(key)

func capture_still(id: String, build) -> void:
	var key := "%s:%s:%s" % [id, build.hero, build.cards]
	if preview_frames.has(key):
		return
	card = id
	source = build
	_prepare_demo()
	begin_take(true)
	_enable_rendering()
	var moment: int = {
		"V1": 57, "V2": 57, "V3": 57, "VX": 45,
		"D1": 27, "D2": 31, "D3": 48, "DX": 53,
		"S1": 46, "S2": 54, "S3": 61, "SX": 18,
		"F1": 55, "F2": 51, "F3": 104, "FX": 153,
		"M1": 101, "M2": 140, "M3": 47, "MX": 97,
		"B1": 22, "B2": 42, "B3": 44, "BX": 44,
		"O1": 36, "O2": 42, "O3": 139, "OX": 166,
		"J1": 25, "J2": 34, "J3": 43, "J4": 22, "J5": 38, "J6": 42, "JX": 36,
	}[id]
	if id == "OX":
		moment = 72 * demo.build.satellite_count() + 19
	_seek(moment - 15)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var snapshot := get_texture().get_image()
	if not snapshot.is_empty():
		snapshot.resize(576, 324, Image.INTERPOLATE_LANCZOS)
		preview_frames[key] = ImageTexture.create_from_image(snapshot)
	stop()

func begin_take(with_upgrade: bool) -> void:
	upgraded = with_upgrade
	frame = -18
	accumulator = 0.0
	demo.stage_banner_time = 0.0
	demo.level_time = 0.0
	demo.effects.rng.seed = 19
	demo.build.hero = source.hero
	demo.build.lesser = source.lesser
	demo.build.ultimate = source.ultimate
	demo.build.cards.assign(source.cards)
	if upgraded and card.length() == 2 and not demo.build.has(card):
		demo.build.cards.append(card)
	demo.fighters.load_hero(demo.build.hero)
	demo._load_stage(0)
	demo.player.pos.x = 1090.0
	demo.camera_x = 540.0
	demo.zoom = 2.0 if card.is_empty() else (1.23 if card.begins_with("V") or card in ["F1", "D1", "DX"] else 1.58)
	demo.view_focus = Vector2(490.0, 564.0 if card.is_empty() else 510.0)
	demo.fighters.set_zoom(demo.zoom)
	demo.player.hp = 100
	demo.player.energy = 100.0
	demo.pickups.clear()
	demo.battle.armor = card.is_empty() and demo.build.hero == 1
	var positions: Array = [-225.0, 225.0]
	match card:
		"":
			demo.camera_x = 570.0
			positions = [86.0]
			demo.player.energy = 28.0
			demo.player.hp = 72
			if demo.build.hero == 3:
				demo.hud.stars.append({"origin": Vector2.ZERO, "time": -2.0})
				demo.battle.chapter_stars = 1
			elif demo.build.hero == 4:
				demo.battle.normal_contacts = 2
		"V1", "V2", "V3": positions = [-160.0, 420.0]
		"D":
			demo.player.pos.x = 925.0
			demo.camera_x = 477.0
			positions = [145.0]
		"S": positions = [-134.0, 115.0]
		"B", "F": positions = [120.0, 255.0]
		"D1", "D2", "D3", "DX":
			demo.player.pos.x = 925.0
			demo.camera_x = 477.0
			positions = [135.0, 410.0 if card == "D1" else 360.0]
			if card == "DX":
				positions = [115.0]
		"S1", "S2", "S3", "SX":
			positions = [-134.0, 115.0]
			demo.player.hp = 72
		"F1": positions = [130.0, 275.0, 480.0]
		"F2": positions = [-204.0, 204.0]
		"F3", "FX": positions = [194.0]
		"B1": positions = [160.0, 340.0]
		"B2": positions = [-220.0, 220.0]
		"B3": positions = [209.0, 290.0, 399.0]
		"BX": positions = [185.0, 330.0]
		"O2": positions = [180.0, 320.0]
		"J1": positions = [157.0]
		"J2": positions = [-112.0, 77.0]
		"J3": positions = [-94.0, 93.0]
		"J4":
			positions = []
			demo.player.hp = 72
		"J5", "J6", "JX": positions = [78.0]
	for index in demo.enemies.size():
		var enemy: Dictionary = demo.enemies[index]
		enemy.dead = index >= positions.size()
		enemy.hp = 380
		enemy.max_hp = 380
		if not enemy.dead:
			enemy.pos.x = demo.player.pos.x + positions[index]
			enemy.facing = -signf(positions[index])
		if card.is_empty() and demo.build.hero == 3:
			enemy.hp = 13
	demo._refresh_frame()
	if card.length() == 2:
		var change: int = {"V2": 24, "V3": 24, "VX": 24, "S2": 34, "S3": 34,
			"F1": 28, "F3": 86, "FX": 106, "M1": 78, "M2": 78, "M3": 30, "MX": 65,
			"B3": 44, "O2": 24, "O3": 120, "OX": 72 * demo.build.satellite_count()}.get(card, 0)
		_seek(change - 18)

func _seek(target: int) -> void:
	while frame < target:
		step()

func _process(delta: float) -> void:
	accumulator += minf(delta, 0.09)
	while accumulator >= TICK:
		accumulator -= TICK
		step()
		var end := 150 if card.is_empty() else SHOWCASE_FRAMES
		if card in ["V1", "V2", "V3", "D1", "D2", "DX"]:
			end = 115
		elif card == "M2" and demo.build.has("MX"):
			end = 294
		elif card.begins_with("O"):
			end = 72 * demo.build.satellite_count() + 80
		if frame >= end:
			begin_take(card.length() == 2 and not upgraded)
			break

func step() -> void:
	if card.is_empty():
		_show_trait()
	if frame == 0:
		match card.left(1):
			"V", "D", "S", "F": demo._cast_lesser()
			"M", "O", "B": demo._start_finisher()
		match card:
			"J1": demo._begin_move(Moves.STRAIGHT)
			"J2": demo._begin_move(Moves.CROSS)
			"J3":
				demo.player.pos.y -= 170.0
				demo.player.on_floor = false
				demo._begin_move(Moves.AIR)
			"J4": demo.pickups.append({"pos": demo.player.pos + Vector2(34, -55), "value": 25.0})
			"J5":
				demo.player.combo = 5
				demo.player.combo_time = 2.0
				demo._begin_move(Moves.STRAIGHT)
			"J6": demo._begin_move(Moves.LIFT)
			"JX": demo._begin_move(Moves.STRAIGHT)
			"B1":
				demo.enemies[1].pos.y -= 139.0
				demo.enemies[1].vel.y = -140.0
	if card.begins_with("S") and (frame == 34 or (frame == 70 and (card == "S1" or demo.battle.shield_layers > 0))):
		var attacker: Dictionary = demo.enemies[1 if frame == 34 else 0]
		demo.battle.flash_line(attacker.pos + Vector2.UP * 102, demo.player.pos + Vector2.UP * 102, Color("ff7958"), 0.16)
		demo._receive_hit(attacker)
	if card in ["V1", "V2", "V3"] and frame == 80:
		var attacker: Dictionary = demo.enemies[0]
		demo.battle.flash_line(demo._armor_box(attacker).get_center(), demo.player.pos + Vector2.UP * 100, Color("ff7958"), 0.16)
		demo._receive_hit(attacker)
	if card == "D3" and frame > 15 and frame < 120:
		var walker: Dictionary = demo.enemies[0]
		if walker.pos.y >= demo.GROUND_Y - 1.0:
			walker.pos.x += 38.0 * demo.battle.speed_multiplier(walker) * TICK
	demo._advance_combat(TICK)
	frame += 1

func _show_trait() -> void:
	match demo.build.hero:
		0:
			if frame == 0:
				demo._begin_move(Moves.CROSS)
		1:
			if frame == 34:
				var enemy: Dictionary = demo.enemies[0]
				demo.battle.flash_line(demo._armor_box(enemy).get_center(), demo.player.pos + Vector2.UP * 103, Color("ff7958"), 0.16)
				demo._receive_hit(enemy)
		2:
			if frame == 0 or frame == 22:
				demo.jump_buffer = true
		3:
			if frame == 0:
				demo._begin_move(Moves.CROSS)
		4:
			if frame == 0:
				demo._begin_move(Moves.STRAIGHT)
