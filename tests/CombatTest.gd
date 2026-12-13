extends SceneTree

const Moves = preload("res://scripts/Moves.gd")
const TICK := 1.0 / 60.0
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func setup(facing: float, distance: float, heavy := false) -> Dictionary:
	game._load_stage(0)
	game.player.pos = Vector2(640, game.GROUND_Y)
	game.player.facing = facing
	game.camera_x = 200
	game.stage_banner_time = 0
	game.player.combo = 0
	game.player.combo_time = 0.0
	game.player.energy = 0.0
	game.skill_cooldown = 0.0
	game.pickups.clear()
	for foe in game.enemies:
		foe.dead = true
	var enemy: Dictionary = game.enemies[3 if heavy else 0]
	enemy.dead = false
	enemy.pos = game.player.pos + Vector2(distance * facing, 0)
	enemy.facing = facing if distance < 0 else -facing
	enemy.hp = 500
	enemy.max_hp = 500
	enemy.attack = 10.0
	return enemy

func contact(enforce_hit: bool) -> void:
	var strike: Dictionary = Moves.ATTACKS[game.move]
	for i in strike.contact - 1:
		game._update_player(TICK)
	check(game.hitstop == 0 and game.effects.sparks.is_empty(), "No premature impact")
	game._update_player(TICK)
	check(game.hitstop == (strike.stop if enforce_hit else 0), "Hitstop duration for %s" % strike.name)
	check(game.effects.sparks.is_empty() == not enforce_hit, "Contact-only particles for %s" % strike.name)

func check_bindings() -> void:
	var buttons := {JOY_BUTTON_X: "attack", JOY_BUTTON_A: "jump", JOY_BUTTON_Y: "skill", JOY_BUTTON_B: "finisher", JOY_BUTTON_DPAD_LEFT: "move_left", JOY_BUTTON_DPAD_RIGHT: "move_right", JOY_BUTTON_START: "pause"}
	for button in buttons:
		var event := InputEventJoypadButton.new()
		event.device = 2
		event.button_index = button
		event.pressed = true
		for action in buttons.values():
			check(event.is_action_pressed(action) == (action == buttons[button]), "Button %s mapping for %s" % [button, action])
		game._input(event)
	check(game.using_gamepad and game.hud.guide()[0] == "→", "Gamepad input switches prompts")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	check(stick.is_action_pressed("move_left") and not stick.is_action_pressed("move_right"), "Left stick follows the horizontal axis")
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_L
	game._input(key)
	check(key.is_action_pressed("skill") and not game.using_gamepad, "Keyboard input restores prompts")
	key.physical_keycode = KEY_ESCAPE
	check(key.is_action_pressed("pause"), "Esc pauses independently of the finisher")

func play_rhythm(presses: Array, ticks: int) -> Array:
	var moves := []
	for tick in ticks:
		if tick in presses:
			Input.action_press("attack")
		await physics_frame
		game._physics_process(TICK)
		Input.action_release("attack")
		if game.move >= 0 and game.move_frame == 1:
			moves.append(game.move)
	await physics_frame
	return moves

func check_rhythm() -> void:
	var target := setup(1, 82)
	var sequence := await play_rhythm([0, 7, 15, 20], 80)
	check(sequence == [Moves.STRAIGHT, Moves.HOOK, Moves.LIFT, Moves.CROSS] and target.hp == 432, "Quick taps queue a full chain even during hitstop: %s" % [sequence])
	for facing in [-1.0, 1.0]:
		target = setup(facing, 82)
		sequence = await play_rhythm([0, 21, 31], 75)
		check(sequence == [Moves.STRAIGHT, Moves.COMET, Moves.CROSS] and target.hp == 436 and game.player.combo == 5, "Delayed second press lands three punches and a cross: %s HP %s" % [sequence, target.hp])
		target = setup(facing, 82)
		var behind: Dictionary = game.enemies[1]
		behind.dead = false
		behind.pos = game.player.pos - Vector2(facing * 100, 0)
		behind.attack = 10
		sequence = await play_rhythm([0, 8, 31], 58)
		check(sequence == [Moves.STRAIGHT, Moves.HOOK, Moves.ORBIT] and target.hp == 440 and behind.hp == 81, "Buffered pause after hook sweeps both sides once: %s" % [sequence])
	setup(1.0, 350.0)
	sequence = await play_rhythm([0, 49], 52)
	check(sequence == [Moves.STRAIGHT, Moves.STRAIGHT], "Long gap resets the chain")
	check(Moves.next_attack(Moves.STRAIGHT, 20, false) == Moves.HOOK and Moves.next_attack(Moves.HOOK, 48, false) == Moves.ORBIT, "Fast and delayed timing boundaries")

func check_resources() -> void:
	var target := setup(1, 172)
	game._gain_energy(99.9)
	Input.action_press("finisher")
	await physics_frame
	game._physics_process(TICK)
	check(not game.finisher_buffer and not game._start_finisher() and game.ready_time == 0, "Almost full cannot fire or pre-buffer")
	await physics_frame
	game._gain_energy(8)
	game._physics_process(TICK)
	Input.action_release("finisher")
	var flash: float = game.ready_time
	game._gain_energy(10)
	check(flash > 0 and game.ready_time == flash and game.player.energy == 100 and game.finisher_time == 0, "Ready alert triggers once and holding does not auto-fire")
	Input.action_press("skill")
	await physics_frame
	game._physics_process(TICK)
	Input.action_release("skill")
	check(game.move == Moves.VORTEX and game.skill_cooldown == 10.0 and game.player.energy == 100, "Dedicated skill starts a ten-second cooldown without spending energy")
	await physics_frame
	for tick in 15:
		game._physics_process(TICK)
	check(target.hp == 500 and target.pos.x < game.player.pos.x + 130 and target.pos.y < game.GROUND_Y, "Pull precedes the blast and floats light enemies")
	var remaining: float = game.skill_cooldown
	var position: Vector2 = target.pos
	game._set_paused(true)
	game._physics_process(TICK)
	game._set_paused(false)
	check(game.skill_cooldown == remaining and target.pos == position, "Pause freezes cooldown and pull")
	Input.action_press("skill")
	Input.action_press("finisher")
	await physics_frame
	game._physics_process(TICK)
	Input.action_release("skill")
	Input.action_release("finisher")
	await physics_frame
	for tick in 7:
		game._physics_process(TICK)
	check(target.hp == 446 and game.hitstop == 7 and game.finisher_buffer, "Queued ultimate waits for the vortex to explode")
	for tick in 8:
		game._physics_process(TICK)
	check(game.finisher_time > 0 and game.ready_time == 0 and game.player.energy == 0 and not game.skill_buffer, "Finisher consumes charge and dismisses alert, cooldown rejects second vortex")
	for tick in range(31, 166):
		game._physics_process(TICK)
	Input.action_press("skill")
	await physics_frame
	game._physics_process(TICK)
	Input.action_release("skill")
	check(game.move == -1 and not game.skill_buffer and is_equal_approx(game.skill_cooldown, 10.0 - 167 * TICK), "A second press after the meteors cannot restart or queue the skill")
	await physics_frame
	for tick in range(167, 599):
		game._physics_process(TICK)
	check(game.skill_cooldown > 0 and game.move != Moves.VORTEX, "Cooldown includes meteors and hitstop, still locked on frame 599")
	Input.action_press("skill")
	await physics_frame
	game._physics_process(TICK)
	Input.action_release("skill")
	check(game.move == Moves.VORTEX and game.skill_cooldown == 10.0, "Skill available again on frame 600")
	await physics_frame

func check_recoil(direction: float, heavy: bool) -> void:
	var target := setup(direction, 83.0, heavy)
	var actor = game.fighters.monsters[3 if heavy else 0]
	var head = actor.model_joints.head
	var pelvis = actor.model_joints.pelvis
	game._refresh_frame()
	var standing: float = pelvis.position.y
	game._begin_move(Moves.CROSS)
	contact(true)
	game._refresh_frame()
	var held: Transform3D = head.transform
	check(pelvis.position.y < standing, "Impact compresses the stance")
	for tick in game.hitstop:
		game._physics_process(TICK)
		check(head.transform.is_equal_approx(held), "Head holds its contact pose through hitstop")
	var landings := 0
	var previous_hand: float = actor.model_joints.near_wrist.position.y
	for tick in 45:
		game._physics_process(TICK)
		if heavy:
			var hand: float = actor.model_joints.near_wrist.position.y
			check(absf(hand - previous_hand) < 0.4, "Guardian lowers its hand across multiple frames")
			previous_hand = hand
		if tick == (4 if heavy else 2):
			check((head.position.x - held.origin.x) * target.facing * direction > 0.3, "Recoil follows the strike after release")
		for burst in game.effects.bursts:
			if burst.kind == "landing" and burst.life == burst.total:
				landings += 1
				check(burst.pos == target.pos and target.pos.y == game.GROUND_Y, "Ring starts at the grounded target")
				check(pelvis.position.y < standing - 0.15, "Landing bends the knees")
				if heavy:
					check(actor.model_joints.near_wrist.position.y < 0.35, "Guardian plants its hand")
	check(landings == 1 and target.settle == 0.0, "Landing fires once and recovers")
	check(is_equal_approx(pelvis.position.y, standing), "Target returns to its stance")

func run() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	check_bindings()
	await check_rhythm()
	await check_resources()
	await physics_frame
	for direction in [-1.0, 1.0]:
		check_recoil(direction, false)
		check_recoil(direction, true)
		for strike in range(4):
			var enemy := setup(direction, 82.0)
			game._begin_move(strike)
			contact(true)
			check(enemy.hp == 500 - Moves.ATTACKS[strike].damage, "Damage applied on contact in either facing")
			check(enemy.reaction_time == enemy.reaction and enemy.hit_move == strike, "Recoil starts on contact")
			check(not game.effects.trails.is_empty(), "Fist and blade sweeps follow the attack")
			var impact: Dictionary = game.effects.bursts.back()
			check(impact.kind == "contact" and impact.move == strike, "Contact selects the correct impact effect")
			for spark in game.effects.sparks:
				check(game._armor_box(enemy).grow(0.01).has_point(spark.pos), "Sparks originate on struck armor")
			if strike == Moves.STRAIGHT:
				check(enemy.vel == Vector2.ZERO, "Straight leaves target planted")
			if strike >= Moves.LIFT:
				check(enemy.vel.y < 0, "Blade launches light target")
				for streak in game.effects.trails:
					var points: PackedVector2Array = streak.shape
					check(absf((points[1] - points[0]).angle_to(points[2] - points[3])) <= 0.161, "Blade trail follows the swing arc")
			if strike == Moves.CROSS:
				check(game.camera_push == direction * 19.0, "Cross pushes camera along swing")
		var chain_enemy := setup(direction, 82.0)
		Input.action_press("attack")
		for i in 100:
			game._physics_process(TICK)
			if game.hitstop > 0 and game.move == Moves.CROSS:
				break
		Input.action_release("attack")
		check(chain_enemy.hp == 432 and game.move == Moves.CROSS and game.hitstop == Moves.ATTACKS[Moves.CROSS].stop, "Holding attack lands a full four-hit chain in either facing (HP %s)" % chain_enemy.hp)
	var enemy := setup(1.0, 178.0)
	game._start_attack()
	contact(false)
	check(enemy.hp == 500 and game.camera_push == 0, "Whiff leaves enemy and camera unchanged")
	check(game.effects.bursts.is_empty() and not game.effects.trails.is_empty(), "Whiff shows motion without a contact flash")
	enemy = setup(1.0, 86.0, true)
	game._begin_move(Moves.CROSS)
	contact(true)
	check(enemy.vel.x > 0 and enemy.vel.y == 0 and enemy.brace > 0, "Guardian slides and braces")
	game._refresh_frame()
	var armor = game.fighters.monsters[3].hit_materials[1]
	var spark: Dictionary = game.effects.sparks[0]
	var spark_origin: Vector2 = spark.pos
	var trail: Dictionary = game.effects.trails[0]
	var trail_life: float = trail.life
	var player_position: Vector2 = game.player.pos
	var enemy_position: Vector2 = enemy.pos
	var offset: Vector2 = game.offset
	var world_time: float = game.level_time
	check(armor.emission_energy_multiplier > 0.0, "Struck armor lights up on contact")
	game._set_paused(true)
	var stop: int = game.hitstop
	game._physics_process(TICK)
	check(game.hitstop == stop and spark.pos == spark_origin, "Pause holds both hitstop and particles")
	game._set_paused(false)
	game._buffer_attack()
	for i in game.hitstop:
		game._physics_process(TICK)
	check(game.move_frame == Moves.ATTACKS[Moves.CROSS].contact, "Pose holds through stop")
	check(game.player.pos == player_position and enemy.pos == enemy_position and enemy.reaction_time == enemy.reaction, "Fighters and recoil hold through stop")
	check(game.level_time == world_time and game.offset == offset and trail.life == trail_life, "World clock, camera and blade trail hold through stop")
	check(spark.pos.distance_to(spark_origin) > 10, "Contact particles move through stop")
	game._physics_process(TICK)
	check(game.shake_age > 0.0 and game.camera_push > 0.0 and game.camera_push < 19.0, "Camera recovers after the contact hold")
	for i in 26:
		game._physics_process(TICK)
		if game.move == Moves.STRAIGHT:
			break
	check(game.move == Moves.STRAIGHT, "Attack buffered during stop starts the next step")
	check(is_zero_approx(armor.emission_energy_multiplier), "Armor flash clears after hitstop")
	enemy = setup(1.0, 83.0)
	game._begin_move(Moves.LIFT)
	contact(true)
	game.jump_buffer = true
	game._buffer_attack()
	for i in 18:
		game._physics_process(TICK)
	check(game.move == Moves.AIR and enemy.hp == 500 - 19 - 18, "Jump and attack buffered on lift perform an air follow-up")
	enemy = setup(1.0, 149.0)
	Input.action_press("move_right")
	game._start_attack()
	Input.action_release("move_right")
	check(game.move == Moves.DASH, "Directional attack starts a dash")
	contact(true)
	check(enemy.hp == 500 - Moves.ATTACKS[Moves.DASH].damage, "Dash has contact feedback")
	for direction in [-1.0, 1.0]:
		setup(direction, 350.0)
		var action := "move_left" if direction < 0 else "move_right"
		Input.action_press(action)
		game._start_attack()
		Input.action_release(action)
		contact(false)
		var wake: PackedVector2Array = game.effects.trails[0].shape
		check((wake[2].x - wake[1].x) * direction > 40.0, "Dash wake streams behind either facing")
		game.effects.update(0.5)
		check(game.effects.trails.is_empty() and game.effects.bursts.is_empty(), "Dash wake and dust expire")
	for distance in [180.0, Moves.VORTEX_RANGE, Moves.VORTEX_RANGE + 1]:
		enemy = setup(-1.0, distance)
		game._begin_move(Moves.VORTEX)
		contact(distance <= Moves.VORTEX_RANGE)
		check(game.effects.bursts[0].kind == "supernova", "Vortex explodes even on a whiff")
		var wave: Dictionary = game.effects.bursts[0]
		check(wave.radius == Moves.VORTEX_RANGE, "Nova shares the pull radius")
		game.effects.update(TICK, true)
		check(wave.life < wave.total, "Nova spreads during hitstop")
	enemy = setup(1, 344)
	var second: Dictionary = game.enemies[3]
	second.pos = game.player.pos + Vector2(-280, 0)
	second.dead = false
	second.attack = 0.01
	game._begin_move(Moves.VORTEX)
	for tick in 23:
		game._physics_process(TICK)
	check(enemy.pos.x == game.player.pos.x + 86 and second.pos.x == game.player.pos.x - 86, "Vortex gathers both sides without crossing the player")
	check(second.pos.y == game.GROUND_Y and enemy.pos.y < game.GROUND_Y and not game.is_warning(second), "Vortex pins heavy monsters to the ground")
	game._physics_process(TICK)
	check(enemy.hp == 446 and second.hp == 126 and enemy.vel.x > 0 and second.vel.x < 0, "Nova knocks both sides away once")
	enemy = setup(-1, 180)
	second = game.enemies[3]
	second.pos = game.player.pos + Vector2(380, -160)
	second.dead = false
	var outside: Dictionary = game.enemies[1]
	outside.dead = false
	outside.pos.x = game.camera_x + game.FOCUS.x + (game.VIEW_SIZE.x - game.FOCUS.x) / game.FighterView.ZOOM + 1
	var outside_hp: int = outside.hp
	game.player.energy = 100
	check(game._start_finisher() and game.meteor_marks.size() == 2, "Only visible targets are locked, including behind the player")
	for tick in 29:
		game._physics_process(TICK)
	check(enemy.hp == 500 and second.hp == 180, "Damage waits for the first meteor")
	game._physics_process(TICK)
	check(enemy.hp == 476 and second.hp == 156 and game.hitstop == 0, "First meteor damages without launching")
	var held: float = game.finisher_time
	game._set_paused(true)
	for tick in 24:
		game._physics_process(TICK)
	check(game.finisher_time == held and game.meteor_wave == 1, "Pausing holds all meteor timings")
	game._set_paused(false)
	for tick in 20:
		game._physics_process(TICK)
	check(enemy.hp == 452 and second.hp == 132 and second.pos.y == game.GROUND_Y - 160, "Second wave keeps airborne targets pinned")
	for tick in 28:
		game._physics_process(TICK)
	check(enemy.hp == 364 and second.hp == 44 and outside.hp == outside_hp, "Final wave hits locked targets for 88 and spares offscreen monsters")
	check(game.hitstop == Moves.METEOR_HITSTOP and game.player.energy == 0 and game.player.combo == 6, "One final hitstop, no energy refund, three hits per target")
	for tick in 60:
		game._physics_process(TICK)
	check(game.meteor_marks.is_empty() and game.finisher_time == 0 and enemy.hp == 364, "Meteor storm ends without duplicate damage or lingering marks")
	enemy = setup(1, 900)
	game.player.energy = 100
	check(game._start_finisher(), "Meteor storm can fire without a target")
	for tick in 78:
		game._physics_process(TICK)
	check(game.meteor_wave == 3 and game.hitstop == 0 and enemy.hp == 500 and not game.effects.bursts.is_empty(), "Empty field gets a visual strike without hitstop or damage")
	for heavy in [false, true]:
		enemy = setup(1.0, 83.0 if heavy else 71.0, heavy)
		enemy.attack = 0.2
		game.player.energy = 100
		game.hitstop = 2
		Input.action_press("finisher")
		game._physics_process(TICK)
		Input.action_release("finisher")
		await physics_frame
		game._physics_process(TICK)
		check(game.finisher_buffer and game.finisher_time == 0, "A short ultimate press survives hitstop")
		game._physics_process(TICK)
		check(not game.is_warning(enemy), "Locked enemies cannot signal an attack during the meteor storm")
		for tick in 30:
			game._physics_process(TICK)
		check(enemy.hp == 476 and game.player.energy == 0 and not game.finisher_buffer, "Buffered ultimate hits at minimum separation")
	enemy = setup(1, 180)
	enemy.hp = 20
	game.player.energy = 100
	game._start_finisher()
	for tick in 81:
		game._physics_process(TICK)
	check(enemy.dead and game.player.combo == 1 and game.hud.stars.size() == 1 and game.pickups.size() == 1 and game.hitstop == 0, "An early defeat grants a single star and pickup")
	game._load_stage(1)
	check(game.meteor_marks.is_empty() and game.meteor_wave == 0 and game.effects.bursts.is_empty(), "Stage reset clears the storm")
	game.sound.set_volume(0.0)
	check(game.sound.volume == 0.0, "Mute")
	for sound in game.sound.impacts.values():
		check(sound.get_length() > 0.0, "Synthesized impact loaded")
		var samples: PackedByteArray = sound.data
		var peak := 0
		for index in range(0, samples.size(), 2):
			peak = maxi(peak, absi(samples.decode_s16(index)))
		check(peak > 0 and peak < 32767, "Synthesized audio is audible without clipping")
	if failures == 0:
		print("PASS: controls, rhythm, cooldown, mirrored contact, hitstop, recoil, gravity pull and three-wave meteor storm")
	quit(0 if failures == 0 else 1)
