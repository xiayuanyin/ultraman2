extends SceneTree

const TICK := 1.0 / 60.0
const INPUTS := ["attack", "move_left", "move_right", "jump", "skill", "finisher", "ui_accept"]
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func tick() -> void:
	game._physics_process(TICK)
	await physics_frame

func tap(action: String) -> void:
	if action == "ui_accept":
		accept_event(true)
		Input.flush_buffered_events()
		await tick()
		accept_event(false)
		Input.flush_buffered_events()
	else:
		Input.action_press(action)
		await tick()
		Input.action_release(action)
	await tick()

func accept_event(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = pressed
	Input.parse_input_event(event)

func fight() -> void:
	var closest: Dictionary = {}
	var gap := INF
	for enemy in game.enemies:
		if enemy.active and not enemy.dead:
			var distance: float = enemy.pos.x - game.player.pos.x
			if absf(distance) < absf(gap):
				closest = enemy
				gap = distance
	var controller = game.enemy_moves
	if not controller.attacker.is_empty() and controller.phase != controller.Phase.RECOVERY:
		var lead: float = controller.warning_time - controller.elapsed
		if controller.phase == controller.Phase.WARNING and lead <= 0.36:
			if controller.kind in ["pounce", "dive", "lightning", "slam", "burrow", "bubble", "second_bubble", "palm", "replay"]:
				var from_target: float = game.player.pos.x - controller.target
				if absf(from_target) < 114.0:
					var away: float = signf(from_target) if absf(from_target) > 5.0 else signf(-gap)
					Input.action_press("move_right" if away > 0.0 else "move_left")
					return
			elif controller.kind in ["charge", "return_charge", "wave", "gust"] and lead <= 0.15:
				Input.action_press("jump")
	if closest.is_empty():
		if game._all_enemies_defeated():
			if not game.gate_available():
				Input.action_press("move_right")
		return
	if absf(gap) > 95.0 or gap * game.player.facing < 0:
		Input.action_press("move_right" if gap > 0 else "move_left")
	else:
		Input.action_press("attack")
	if game.skill_cooldown <= 0.0 and game.player.on_floor and absf(gap) <= 285.0 and gap * game.player.facing >= 0.0:
		Input.action_press("skill")
	if game.player.energy >= 100.0 and not game.battle.ultimate_running() and absf(gap) < 440.0:
		Input.action_press("finisher")

func run() -> void:
	check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "The project entry scene can be loaded")
	await process_frame
	await physics_frame
	game = current_scene
	game.set_physics_process(false)
	check(game.chooser.visible and game.stage_names().size() == 9, "The default scene opens the nine-chapter game")
	await tap("ui_right")
	await tap("ui_right")
	check(game.build.hero == 2 and game.build.lesser == "D" and game.build.ultimate == "B", "Selection changes the hero and recommended loadout")
	await tap("ui_down")
	await tap("ui_down")
	await tap("ui_left")
	check(game.build.ultimate == "O", "The hero can equip a different ultimate")
	await tap("ui_accept")
	check(not game.chooser.visible and game.fighters.hero.hero_kind == 2, "Confirmation starts combat with the selected hero model")
	game.build.rng.seed = 27

	var ordinary := 0
	var awakened := 0
	var stars := 0
	var next_chapter := 0
	var first_choice := true
	var pause_verified := false
	for frame in 32000:
		for action in INPUTS:
			Input.action_release(action)
		if game.finished:
			break
		if game.chooser.visible:
			var offers: Array[String] = game.pending_cards.duplicate()
			check(offers.size() == 3 and offers[0] != offers[1] and offers[0] != offers[2] and offers[1] != offers[2], "Each draft has three distinct cards")
			if offers.size() != 3:
				break
			for id in offers:
				check(not game.build.has(id), "An owned card cannot be offered again")
			if first_choice:
				check(offers == ["D1", "D2", "D3"] and game.hud.stars.size() == 1, "The first settled star offers the three equipped lesser upgrades (offers=%s, stars=%d)" % [offers, game.hud.stars.size()])
				var time: float = game.level_time
				var cooldown: float = game.skill_cooldown
				accept_event(true)
				Input.flush_buffered_events()
				await tick()
				check(game.chooser.visible and game.build.cards.is_empty(), "Confirmation is ignored until the previous button is released")
				accept_event(false)
				Input.flush_buffered_events()
				await tick()
				check(game.level_time == time and game.skill_cooldown == cooldown, "Drafts freeze combat time and cooldown")
				await tap("ui_right")
				first_choice = false
			else:
				await tick()
				check(game.hud.stars.size() == 4 and game.gate_available(), "A gate draft follows confirmation with four settled stars")
				stars += game.hud.stars.size()
				next_chapter += 1
			var hp: int = game.player.hp
			var energy: float = game.player.energy
			if game.awakening_at_gate:
				check(game.stage_index == 5 and offers == ["DX", "OX", "JX"], "Chapter six offers only the equipped awakenings and the basic awakening")
				awakened += 1
			else:
				ordinary += 1
			await tap("ui_accept")
			check(not game.chooser.visible and game.stage_index == next_chapter, "Draft choice advances the run exactly once")
			check(game.player.hp == hp and game.player.energy == energy, "Chapter transitions carry health and energy")
			if next_chapter == 0:
				check(game.skill_cooldown == 0.0 and game.build.has("D2"), "The first draft refreshes the lesser skill immediately")
		else:
			if not pause_verified and game.stage_index == 1:
				game.active_gamepad = 42
				Input.joy_connection_changed.emit(42, false)
				check(game.paused and not game.using_gamepad, "An active controller disconnect pauses combat")
				await tap("pause")
				check(not game.paused, "Keyboard can resume the run after a controller disconnect")
				pause_verified = true
			if game.gate_available() and game.player.on_floor and game.hitstop == 0 and game.finisher_time <= 0.0 and not game.battle.beam_active and game.battle.dash_time <= 0.0 and not game.battle.dash_return_pending:
				await tick()
				await tap("ui_accept")
			else:
				fight()
				await tick()
	if game.finished and game.player.hp > 0:
		stars += game.hud.stars.size()
	elif failures == 0:
		print("Stopped with cards ", game.build.cards, ", combo ", game.max_combo, ", energy ", game.player.energy, ", facing ", game.player.facing)
		for enemy in game.enemies:
			print("Encounter ", enemy.sprite_id, " at ", enemy.pos, " health ", enemy.hp, " active ", enemy.active)
	check(game.finished and game.player.hp > 0 and game.stage_index == 8, "The input-driven run reaches victory in chapter nine (stage=%d, x=%.1f, HP=%d)" % [game.stage_index + 1, game.player.pos.x, game.player.hp])
	check(stars == 36 and ordinary == 8 and awakened == 1 and game.build.cards.size() == 9, "The full run earns 36 stars, eight ordinary cards and one awakening")
	check(game.pending_cards.is_empty() and game.build.awakened, "The final gate ends the run without another draft")
	for action in INPUTS:
		Input.action_release(action)
	if failures == 0:
		print("PASS: default-scene input playthrough, nine chapters, 36 earned stars, Lv.10, eight upgrades and one awakening")
	quit(0 if failures == 0 else 1)
