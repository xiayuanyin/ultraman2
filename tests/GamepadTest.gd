extends SceneTree

const PAD := 2
var game
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func tick() -> void:
	Input.flush_buffered_events()
	await physics_frame
	await process_frame

func tap(button: JoyButton, quick := false) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = PAD
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		if not quick or not pressed:
			await tick()

func stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	await tick()

func run() -> void:
	change_scene_to_file("res://Main.tscn")
	await scene_changed
	game = current_scene
	await process_frame
	game.active_gamepad = -1
	await stick(JOY_AXIS_LEFT_X, 0.12)
	check(not game.using_gamepad and game.player.vel.x == 0, "Stick drift leaves keyboard prompts and movement alone")
	await stick(JOY_AXIS_LEFT_X, 0.4)
	check(game.using_gamepad and game.player.vel.x > 0, "Partial stick movement switches prompts and moves right")
	await stick(JOY_AXIS_LEFT_X, 0.0)
	check(game.player.vel.x == 0, "Centering the stick stops movement")
	game.player.energy = 100
	await tap(JOY_BUTTON_START)
	check(game.paused and game.resume_button.has_focus(), "Start opens the pause menu on Continue")
	game.active_gamepad = -1
	await stick(JOY_AXIS_LEFT_Y, 0.9)
	await stick(JOY_AXIS_LEFT_Y, 0.0)
	check(game.using_gamepad and game.restart_button.has_focus(), "Vertical stick input navigates the menu and switches prompts")
	await tap(JOY_BUTTON_DPAD_DOWN)
	var volume: float = game.sound.volume
	await tap(JOY_BUTTON_DPAD_LEFT)
	check(game.sound.volume < volume, "D-pad adjusts the focused volume slider")
	await tap(JOY_BUTTON_DPAD_DOWN)
	await tap(JOY_BUTTON_A)
	check(game.paused and not game.combat_labels, "A toggles the focused setting")
	await tap(JOY_BUTTON_B, true)
	check(not game.paused and game.player.energy == 100 and game.finisher_time == 0, "B resumes without spending energy")
	await tap(JOY_BUTTON_START)
	await tap(JOY_BUTTON_A, true)
	check(not game.paused and game.player.on_floor, "A resumes without jumping")
	game.player.hp = 0
	await tick()
	check(game.finished and game.restart_button.has_focus(), "Defeat focuses Retry")
	await tap(JOY_BUTTON_A)
	check(not game.finished and game.player.hp == 100 and game.player.on_floor, "A retries without jumping")
	await tap(JOY_BUTTON_A)
	check(not game.player.on_floor, "The next A jumps in gameplay")
	game.player.energy = 100
	await tap(JOY_BUTTON_B)
	check(game.finisher_time > 0, "B still fires the finisher during gameplay")
	Input.joy_connection_changed.emit(PAD + 1, false)
	check(not game.paused and game.using_gamepad, "Removing an unused controller does not pause gameplay")
	Input.joy_connection_changed.emit(PAD, false)
	check(game.paused and not game.using_gamepad, "Disconnect pauses and restores keyboard prompts")
	Input.joy_connection_changed.emit(PAD, true)
	check(game.paused and game.using_gamepad, "Reconnect restores prompts and waits for confirmation")
	await tap(JOY_BUTTON_START)
	game._load_stage(2)
	game.player.pos.x = game.WORLD_END
	for enemy in game.enemies:
		enemy.dead = true
	await tick()
	check(game.finished and game.restart_button.has_focus(), "Victory focuses Replay")
	await tap(JOY_BUTTON_A, true)
	await tick()
	check(current_scene != game and current_scene.stage_index == 0 and current_scene.player.on_floor, "Quick A replays from the ground")
	if failures == 0:
		print("PASS: gamepad movement, menus, retry, combat, reconnect and replay")
	quit(0 if failures == 0 else 1)
