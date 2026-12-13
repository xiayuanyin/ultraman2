extends SceneTree

const TICK := 1.0 / 60.0
var failures: Array[String] = []
var test_root := Node2D.new()

func _initialize() -> void:
	test_root.name = "StarGateTestRoot"
	get_root().add_child(test_root)
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error("FAIL: " + label)

func tick(scene, frames: int) -> void:
	for _frame in frames:
		scene._advance_combat(TICK)

func practice(scene, lesser: String, ultimate: String, cards: Array, offsets: Array) -> void:
	scene.preview_only = true
	scene.trial = false
	scene.finished = false
	scene.build.select_hero(0)
	scene.fighters.load_hero(0)
	scene.build.lesser = lesser
	scene.build.ultimate = ultimate
	scene.build.cards.assign(cards)
	scene.player.hp = 100
	scene.player.energy = 100.0
	scene._load_stage(0)
	scene.player.pos.x = 950.0
	scene.camera_x = 470.0
	scene.pickups.clear()
	for index in scene.enemies.size():
		var enemy: Dictionary = scene.enemies[index]
		enemy.dead = index >= offsets.size()
		enemy.hp = 400
		enemy.max_hp = 400
		if not enemy.dead:
			enemy.pos.x = scene.player.pos.x + offsets[index]

func check_awakening_effects(scene) -> void:
	practice(scene, "V", "M", ["V3", "VX"], [77.0])
	scene._cast_lesser()
	tick(scene, 24)
	check(scene.enemies[0].hp == 376 and scene.battle.temporary_shield == 0.0, "Vortex awakening deals the 24-point prelude without consuming its main upgrade triggers")
	tick(scene, 21)
	check(scene.enemies[0].hp == 322 and scene.battle.temporary_shield > 0.0, "Vortex awakening still deals exactly one main explosion")

	practice(scene, "D", "O", ["D2", "D3", "DX"], [136.0, 397.0])
	scene._cast_lesser()
	tick(scene, 45)
	check(is_equal_approx(scene.player.pos.x, 950.0) and scene.enemies[0].hp == 326, "Awakened dash hits once on each leg and returns to its cast position")
	check(scene.enemies[1].hp == 380 and scene.battle.ice_time > 1.8, "Dash burst is limited to the outbound endpoint and the path ice refreshes")

	practice(scene, "D", "O", [], [295.0])
	scene.enemies[0].freeze = 6.0
	scene._cast_lesser()
	tick(scene, 12)
	check(absf(scene.player.pos.x - scene.enemies[0].pos.x) >= 71.0, "A dash ending inside an enemy separates the combatants")

	practice(scene, "S", "O", ["S2", "S3", "SX"], [130.0])
	scene.player.hp = 67
	scene._cast_lesser()
	scene._receive_hit(scene.enemies[0])
	tick(scene, 58)
	check(scene.enemies[0].hp == 274 and scene.player.hp == 77, "Three bees land after the 48-point reflection, 24-point thorns and last-layer heal")

	practice(scene, "F", "O", ["F1", "F2", "F3", "FX"], [275.0, -395.0, 508.0])
	scene.enemies[1].heavy = true
	scene._cast_lesser()
	tick(scene, 43)
	check(scene.enemies[0].hp == 360 and scene.enemies[1].hp == 360 and scene.enemies[2].hp == 400, "Five frost spikes hit each target once and mirror within the documented range")
	check(scene.enemies[0].freeze > scene.enemies[1].freeze, "Heavy enemies thaw more quickly")
	scene.player.pos.x += 450.0
	tick(scene, 130)
	check(scene.enemies[0].hp == 318 and scene.enemies[1].hp == 318 and scene.enemies[2].hp == 400, "Frost shatters once and the awakened row repeats at the cast position")

	practice(scene, "V", "M", ["M1", "M2", "M3", "MX"], [180.0, 222.0])
	check(scene._start_finisher(), "Awakened meteors spend full energy")
	tick(scene, 111)
	check(scene.meteor_wave == 5 and scene.enemies[0].hp == 210 and scene.enemies[1].hp == 210, "Awakened meteors add two strikes and overlapping landing rings hit at most once")
	check(scene.player.energy == 20.0 and scene.battle.ember_time > 0.0, "Meteors give exactly one refund and leave embers")
	for frame in 128:
		for enemy in scene.enemies:
			enemy.vel = Vector2.ZERO
		tick(scene, 1)
	check(scene.enemies[0].hp == 186 and scene.enemies[1].hp == 186, "Overlapping embers tick four times per target")

	practice(scene, "F", "B", ["B1", "B2", "B3", "BX"], [161.0, 240.0, -180.0])
	check(scene._start_finisher(), "Beam starts with a full energy gauge")
	tick(scene, 56)
	check(scene.enemies[0].hp == 175 and scene.enemies[1].hp == 175 and scene.enemies[2].hp == 325, "Beam, companion ray, rear ray and area prism each apply their own damage")
	check(scene.player.energy == 0.0 and scene.enemies[0].vel.x > 0.0, "Beam knocks forward and cannot return energy")

	practice(scene, "D", "O", ["O1", "O2", "O3", "OX"], [185.0, 325.0])
	check(scene._start_finisher() and scene.battle.ammo_left() == 9, "Three orbiting satellites start with nine shots")
	tick(scene, 217)
	check(scene.enemies[0].freeze > 0.0 and scene.enemies[1].hp == 310 and scene.battle.merged_satellite, "Final shots freeze, bounce once per shot and merge after ammunition is spent")
	scene.camera_x = 2500.0
	tick(scene, 64)
	check(scene.battle.merged_satellite and scene.enemies[0].hp == 220, "Merged satellite waits when the screen has no target")
	scene.camera_x = 470.0
	tick(scene, 55)
	check(not scene.battle.ultimate_running() and scene.enemies[0].hp == 160 and scene.player.energy == 0.0, "Merged satellite deals 60 once and grants no energy")

	practice(scene, "V", "M", ["J5", "JX"], [78.0])
	scene.player.combo = 5
	scene.player.combo_time = 1.0
	scene.player.energy = 0.0
	scene._begin_move(scene.Moves.STRAIGHT)
	tick(scene, 35)
	check(scene.enemies[0].hp == 385 and scene.player.combo == 6 and scene.battle.temporary_shield > 0.0, "Matched normal hit and shadow trigger J5 once; the shadow deals floor(11 * 40%) damage")

func check_hero_and_retry(scene) -> void:
	practice(scene, "F", "B", [], [78.0, -88.0])
	scene.build.hero = 3
	scene.player.hp = 65
	scene._bonus_damage(scene.enemies[0], 400, scene.Moves.STRAIGHT)
	scene._bonus_damage(scene.enemies[1], 400, scene.Moves.STRAIGHT)
	check(scene.player.hp == 65 and scene.hud.stars.size() == 2, "A same-frame double KO awards two stars without healing before they settle")
	tick(scene, 51)
	check(scene.player.hp == 80 and scene.battle.chapter_stars == 2, "Sprout heals once when the second star reaches its slot")

	scene.preview_only = false
	scene.build.select_hero(2)
	scene.begin_run(false)
	scene.player.hp = 58
	scene.entry_energy = 14.0
	scene._bonus_damage(scene.enemies[0], 90, scene.Moves.STRAIGHT)
	tick(scene, 51)
	check(scene._offer_first_star(), "First star draft opens after the flight")
	scene.choose_upgrade("D1")
	scene.player.hp = 0
	scene._physics_process(TICK)
	check(scene.finished, "Damage can end the run after the first reward")
	scene._retry_stage()
	check(scene.player.hp == 100 and scene.player.energy == 14.0 and scene.skill_cooldown == 0.0 and scene.build.cards == ["D1"], "Retry restores the entry state and keeps the first card")
	scene._bonus_damage(scene.enemies[0], 90, scene.Moves.STRAIGHT)
	tick(scene, 51)
	check(not scene._offer_first_star(), "Retry cannot farm the first-star draft")
	scene.jump_buffer = true
	tick(scene, 18)
	check(not scene.player.on_floor and scene.player.air_jump_available, "Swallow gets a second jump after takeoff")
	scene.jump_buffer = true
	tick(scene, 1)
	check(not scene.player.air_jump_available and scene.player.vel.y < -600.0, "The second press spends the air jump")
	tick(scene, 100)
	check(scene.player.on_floor and not scene.player.air_jump_available, "Landing resets air-jump eligibility")

func check_enemy_patterns(scene) -> void:
	var patterns := [
		["pounce"], ["inhale", "gust"], ["dive"], ["wave"], ["lightning"], ["wave", "slam"],
		["mirror"], ["burrow"], ["bubble", "second_bubble"], ["charge", "return_charge"],
		["palm", "replay"], ["wave", "lightning", "replay"],
	]
	for variant in range(5, 17):
		scene._load_stage(3 + (variant - 5) / 2)
		var roster: Array = scene.enemies.filter(func(enemy): return enemy.sprite_id == variant)
		var enemy: Dictionary = roster[0]
		enemy.active = true
		enemy.attack_wait = 0.0
		enemy.hp = floori(enemy.max_hp / 2.0)
		scene.player.pos.x = enemy.pos.x - 130.0
		scene.player.hp = 100
		scene.player.hit_flash = 0.0
		scene.enemy_moves.step(enemy, TICK)
		check(scene.enemy_moves.warning_time >= 0.8 and scene.enemy_moves.sequence == patterns[variant - 5], "Enemy %d enters the right announced attack sequence" % variant)
		var locked_target: float = scene.enemy_moves.target
		scene.player.pos.x -= 19.0
		for frame in 20:
			scene.enemy_moves.step(enemy, TICK)
		check(scene.enemy_moves.target == locked_target, "Enemy %d does not retarget an announced attack" % variant)
		if variant == 11:
			var before: int = enemy.hp
			scene._bonus_damage(enemy, 20, scene.Moves.HOOK)
			check(enemy.hp == before - 6, "Mirror reduces front damage by 70 percent")
			scene.player.pos.x = enemy.pos.x + 130.0
			scene._bonus_damage(enemy, 20, scene.Moves.HOOK)
			check(enemy.hp == before - 26, "Mirror leaves the rear vulnerable")
		elif variant == 12:
			check(not scene.targetable(enemy), "A buried enemy is temporarily untargetable")
		for frame in 360:
			if scene.enemy_moves.attacker.is_empty():
				break
			scene.enemy_moves.step(enemy, TICK)
		check(scene.enemy_moves.attacker.is_empty() and scene.targetable(enemy), "Enemy %d finishes its warning, attack and recovery" % variant)
		check(scene.hud.stars.is_empty(), "Special attack effects never grant stars")

func run() -> void:
	var scene = load("res://StarGate.tscn").instantiate()
	test_root.add_child(scene)
	scene.set_physics_process(false)
	scene.active_gamepad = -1
	check(scene.star_gate_enabled, "StarGate scene enables the expansion")
	check(scene.chooser != null and scene.chooser.visible, "Loadout chooser opens at launch")
	scene.build.select_hero(1)
	scene.begin_run(true)
	check(scene.trial and scene.build.hero == 1, "Turtle hero starts the trial")
	check(scene.enemies.size() == 2 and scene.enemies[0].sprite_id == 5 and scene.enemies[1].sprite_id == 6, "Trial loads shrimp and whale models")
	check(scene.battle.armor, "Turtle starts with a disposable shell")
	scene.build.lesser = "V"
	scene.player.pos = Vector2(1000, scene.GROUND_Y)
	var enemy: Dictionary = scene.enemies[0]
	enemy.pos = Vector2(1320, scene.GROUND_Y)
	scene._begin_move(scene.Moves.VORTEX)
	for _frame in 40:
		scene.move_frame = scene.Moves.ATTACKS[scene.Moves.VORTEX].contact
		scene._sample_strike()
		break
	check(scene.vortex_radius() == 360.0, "Base vortex keeps the documented range")
	scene.build.cards.append("V1")
	check(scene.vortex_radius() == 460.0, "V1 increases the live vortex range")
	scene.build.cards.append("V3")
	scene.battle.on_vortex_hit(true)
	check(scene.battle.temporary_shield > 0.0, "V3 grants a temporary shield after a hit")
	scene.battle.shield_layers = 1
	var hp: int = scene.player.hp
	scene._receive_hit(enemy)
	check(scene.player.hp == hp and scene.battle.shield_layers == 0, "Active shield blocks incoming damage")
	scene.battle.armor = true
	scene.battle.temporary_shield = 0.0
	scene._receive_hit(enemy)
	check(not scene.battle.armor and scene.player.hp == hp, "Turtle shell blocks one incoming hit")
	check_awakening_effects(scene)
	check_hero_and_retry(scene)
	check_enemy_patterns(scene)
	scene.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: star-gate loadout, trial, all eight awakenings, hero traits, retry and twelve enemy patterns")
	quit(0 if failures.is_empty() else 1)
