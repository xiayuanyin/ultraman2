extends Node2D

const VIEW_SIZE := Vector2(1280, 720)
const GROUND_Y := 570.0
const WORLD_END := 3600.0
const GRAVITY := 1700.0
const LAND_TIME := 0.16
const JUMP_GRACE := 6
const Moves = preload("res://scripts/Moves.gd")
const FighterView = preload("res://scripts/FighterView.gd")
const FOCUS := Vector2(490, GROUND_Y)
const AdventureHUD = preload("res://scripts/AdventureHUD.gd")
const Foreground = preload("res://scripts/Foreground.gd")
const Effects = preload("res://scripts/CombatEffects.gd")
const StarGateRun = preload("res://scripts/StarGateRun.gd")
const StarGateBattle = preload("res://scripts/StarGateBattle.gd")
const StarGateMenu = preload("res://scripts/StarGateMenu.gd")
const StarGateEnemies = preload("res://scripts/StarGateEnemies.gd")
const AWAKENED_METEOR_TIMES := [0.50, 0.82, 1.08, 1.34, 1.78]
const AWAKENED_METEOR_DAMAGE := [24, 24, 18, 18, 88]
const GENERATED_BACKGROUND = preload("res://assets/generated/city-training-bg.png")
const NIGHT_BACKGROUND = preload("res://assets/generated/night_training_bg.png")
const DESERT_BACKGROUND = preload("res://assets/generated/desert_ruins_bg.png")
const PRACTICE_BACKGROUND = preload("res://assets/generated/star_gate/T00.png")

const STAGE_NAMES := ["海湾训练场", "夜袭工业区", "遗迹核心"]
const STAGE_BACKGROUNDS: Array[Texture2D] = [GENERATED_BACKGROUND, NIGHT_BACKGROUND, DESERT_BACKGROUND]
const STAGE_ROSTERS := [
	[[1000.0, 90, 0], [1820.0, 115, 0], [2120.0, 115, 0], [2960.0, 180, 4]],
	[[900.0, 120, 1], [1600.0, 145, 2], [2350.0, 155, 1], [3100.0, 230, 2]],
	[[850.0, 135, 3], [1500.0, 150, 3], [2200.0, 175, 4], [3100.0, 270, 4]],
]
const TRIAL_ROSTER := [[810.0, 165, 5], [1820.0, 245, 6]]
const PREVIEW_ROSTER := [[810.0, 380, 0], [1030.0, 380, 0], [1300.0, 380, 0]]
const STAR_GATE_STAGE_NAMES := ["海湾训练场", "夜袭工业区", "遗迹核心", "潮汐泵城", "天风索桥", "雷鸣钟楼", "极光温室", "熔心铸场", "无声星台"]
const STAR_GATE_STAGE_BACKGROUNDS: Array[Texture2D] = [
	GENERATED_BACKGROUND, NIGHT_BACKGROUND, DESERT_BACKGROUND,
	preload("res://assets/generated/star_gate/BG04.png"),
	preload("res://assets/generated/star_gate/BG05.png"),
	preload("res://assets/generated/star_gate/BG06.png"),
	preload("res://assets/generated/star_gate/BG07.png"),
	preload("res://assets/generated/star_gate/BG08.png"),
	preload("res://assets/generated/star_gate/BG09.png"),
]
const STAR_GATE_STAGE_ROSTERS := [
	[[1000.0, 90, 0], [1820.0, 115, 0], [2120.0, 115, 0], [2960.0, 180, 4]],
	[[900.0, 120, 1], [1600.0, 145, 2], [2350.0, 155, 1], [3100.0, 230, 2]],
	[[850.0, 135, 3], [1500.0, 150, 3], [2200.0, 175, 4], [3100.0, 270, 4]],
	[[900.0, 155, 5], [1750.0, 130, 1], [2010.0, 170, 5], [3100.0, 260, 6]],
	[[850.0, 170, 7], [1750.0, 150, 0], [2010.0, 180, 7], [3100.0, 260, 8]],
	[[850.0, 190, 9], [1750.0, 180, 2], [2010.0, 190, 9], [3100.0, 420, 10]],
	[[850.0, 200, 11], [1750.0, 280, 12], [2010.0, 210, 11], [3100.0, 300, 12]],
	[[850.0, 210, 13], [1750.0, 190, 3], [2010.0, 220, 13], [3100.0, 350, 14]],
	[[850.0, 230, 15], [1750.0, 220, 9], [2010.0, 230, 15], [3100.0, 560, 16]],
]

@export var star_gate_enabled := false
var player := {"pos": Vector2(300, GROUND_Y), "vel": Vector2.ZERO, "facing": 1.0, "on_floor": true, "air_jump_available": false, "hp": 100, "energy": 0.0, "combo": 0, "combo_time": 0.0, "attack_step": -1, "hit_flash": 0.0}
var enemies: Array = []
var float_texts: Array = []
var camera_x := 0.0
var zoom := FighterView.ZOOM
var view_focus := FOCUS
var offset := Vector2.ZERO
var camera_push := 0.0
var level_time := 0.0
var shake := 0.0
var shake_age := 0.0
var finished := false
var attack_buffer: Array[int] = []
var attack_gap := Moves.CHAIN_FRAMES + 1
var skill_buffer := false
# The current input tick is followed by six advancing combat ticks.
var jump_frames := 0
var jump_buffer: bool:
	get:
		return jump_frames > 0
	set(value):
		jump_frames = JUMP_GRACE + 1 if value else 0
var finisher_buffer := false
var active_gamepad := -1:
	set(device):
		if active_gamepad != device:
			active_gamepad = device
			hud.queue_redraw()
var using_gamepad: bool:
	get:
		return active_gamepad >= 0
var menu_accept_pressed := false
var paused := false
var bay: Sprite2D
var fighters := FighterView.new()
var foreground := Foreground.new()
var hud := AdventureHUD.new()
var effects := Effects.new()
var move := -1
var move_frame := 0
var move_origin_x := 0.0
var hitstop := 0
var lift_connected := false
var last_blades: Array[PackedVector2Array] = []
var skill_cooldown := 0.0
var ready_time := 0.0
var finisher_time := 0.0
var meteor_times: Array = Moves.METEOR_TIMES
var meteor_damage: Array = Moves.METEOR_DAMAGE
var meteor_duration := Moves.METEOR_DURATION
var meteor_wave := 0
var meteor_marks: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var max_combo := 0
var last_action := ""
var last_action_time := 0.0
var menu: CanvasLayer
var menu_panel: Panel
var menu_options: VBoxContainer
var resume_button: Button
var restart_button: Button
var sound = preload("res://scripts/AudioManager.gd").new()
var stage_index := 0
var entry_energy := 0.0
var stage_banner_time := 0.0
var combat_labels := true
var build := StarGateRun.new()
var battle := StarGateBattle.new(self)
var enemy_moves := StarGateEnemies.new(self)
var chooser: Control
var trial := false
var moved := false
var jumped := false
var attacked := false
var used_shield := false
var preview_only := false
var pending_cards: Array[String] = []
var gate_confirm_pending := false
var rewards_at_gate := false
var awakening_at_gate := false
var upgrade_origin := Vector2.ZERO
var upgrade_animation := 0.0
var upgrade_category := ""
var unused_upgrades: Dictionary = {}
var used_upgrade_category := ""
var first_use_animation := 0.0

func stage_names() -> Array:
	return STAR_GATE_STAGE_NAMES if star_gate_enabled else STAGE_NAMES

func stage_backgrounds() -> Array:
	return STAR_GATE_STAGE_BACKGROUNDS if star_gate_enabled else STAGE_BACKGROUNDS

func stage_rosters() -> Array:
	return STAR_GATE_STAGE_ROSTERS if star_gate_enabled else STAGE_ROSTERS

func _ready() -> void:
	if preview_only:
		sound.volume = 0.0
		combat_labels = false
	add_child(sound)
	if star_gate_enabled and not preview_only:
		bay = Sprite2D.new()
		bay.texture = GENERATED_BACKGROUND
		bay.centered = false
		bay.scale = Vector2(1800, 760) / bay.texture.get_size()
		bay.z_index = -1
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/Bay.gdshader")
		bay.material = material
		add_child(bay)
	fighters.z_index = 1
	add_child(fighters)
	foreground.z_index = 2
	add_child(foreground)
	foreground.game = self
	hud.game = self
	hud.z_index = 3
	add_child(hud)
	_load_stage(0)
	if preview_only:
		hud.hide()
		set_process_input(false)
		set_physics_process(false)
		return
	_build_menu()
	if star_gate_enabled:
		var layer := CanvasLayer.new()
		layer.layer = 15
		add_child(layer)
		chooser = StarGateMenu.new(self)
		layer.add_child(chooser)
		chooser.open_loadout()
	menu_accept_pressed = Input.is_action_just_pressed("ui_accept")
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var gamepads := Input.get_connected_joypads()
	if not gamepads.is_empty():
		active_gamepad = gamepads[0]
	_refresh_frame()

func _load_stage(index: int) -> void:
	var available_stages: Array = stage_rosters()
	stage_index = clampi(index, 0, available_stages.size() - 1)
	if bay:
		bay.visible = stage_index == 0 and not preview_only
	entry_energy = player.energy
	hud.stars.clear()
	hud.rainbow_time = -INF
	enemies.clear()
	pickups.clear()
	var roster: Array = TRIAL_ROSTER if trial else available_stages[stage_index]
	if preview_only:
		roster = PREVIEW_ROSTER
	for data in roster:
		enemies.append({"pos": Vector2(data[0], GROUND_Y), "hp": data[1], "max_hp": data[1], "vel": Vector2.ZERO, "stun": 0.0, "attack": 1.0, "dead": false, "sprite_id": data[2], "heavy": data[2] in [2, 4, 6, 8, 10, 12, 14, 16], "facing": -1.0, "reaction": 0.0, "reaction_time": 0.0, "hit_move": -1, "hit_direction": 1.0, "landing": false, "brace": 0.0, "settle": 0.0, "death": 0.0, "freeze": 0.0, "frost_shatter": false, "step_distance": 0.0})
	fighters.load_roster(enemies, stage_index, preview_only)
	enemy_moves.reset_chapter()
	if star_gate_enabled:
		battle.reset_chapter()
		fighters.hero.equip(build)
	fighters.hero.step_distance = 0
	fighters.hero.brake = 0
	for x in [480, 580, 680, 2480 if stage_index > 0 else 0]:
		if x > 0:
			pickups.append({"pos": Vector2(x, GROUND_Y - 52), "value": 25.0})
	pickups.append({"pos": Vector2(roster[0][0] + 370, GROUND_Y - 230), "value": 100.0, "rainbow": true})
	player.pos = Vector2(300, GROUND_Y)
	player.vel = Vector2.ZERO
	player.on_floor = true
	player.air_jump_available = false
	player.facing = 1.0
	player.combo = 0
	player.combo_time = 0.0
	player.hit_flash = 0.0
	ready_time = 0.0
	finisher_time = 0.0
	meteor_wave = 0
	meteor_marks.clear()
	camera_x = 0.0
	camera_push = 0.0
	shake = 0.0
	shake_age = 0.0
	_reset_chain()
	skill_buffer = false
	jump_buffer = false
	finisher_buffer = false
	gate_confirm_pending = false
	move = -1
	hitstop = 0
	effects.clear()
	float_texts.clear()
	stage_banner_time = 2.2
	last_action_time = 0.0

func begin_run(training := false) -> void:
	trial = training
	moved = false
	jumped = false
	attacked = false
	used_shield = false
	build.reset_progress()
	unused_upgrades.clear()
	upgrade_animation = 0.0
	first_use_animation = 0.0
	chooser.close()
	player.hp = 100
	player.energy = 0.0
	level_time = 0.0
	max_combo = 0
	skill_cooldown = 0.0
	fighters.load_hero(build.hero)
	_load_stage(0)
	_refresh_frame()

func _offer_first_star() -> bool:
	if stage_index != 0 or build.first_claimed or hud.stars.is_empty():
		return false
	var busy: bool = move >= 0 and move_frame < move_total()
	if busy or battle.dash_time > 0.0 or battle.dash_return_pending or finisher_time > 0.0 or battle.beam_active or hitstop > 0 or not player.on_floor:
		return false
	if level_time - hud.stars[0].time < AdventureHUD.FLIGHT:
		return false
	for enemy in enemies:
		if targetable(enemy) and absf(enemy.pos.x - player.pos.x) < 260.0 and (enemy.attack < 1.0 or enemy.hp < enemy.max_hp):
			return false
	_open_draft(build.first_offers(), false)
	return true

func _open_draft(offers: Array[String], at_gate: bool, awakening := false) -> void:
	pending_cards = offers
	rewards_at_gate = at_gate
	awakening_at_gate = awakening
	skill_buffer = false
	jump_buffer = false
	finisher_buffer = false
	attack_buffer.clear()
	chooser.open_draft()

func choose_upgrade(id: String) -> void:
	if id not in pending_cards or build.has(id):
		return
	build.cards.append(id)
	fighters.hero.equip(build)
	upgrade_category = id.left(1)
	upgrade_origin = chooser.selected_card_center()
	upgrade_animation = 0.76
	unused_upgrades[upgrade_category] = true
	if awakening_at_gate:
		build.awakened = true
	pending_cards.clear()
	chooser.close()
	awakening_at_gate = false
	if rewards_at_gate:
		_load_stage(stage_index + 1)
	else:
		build.first_claimed = true
		skill_cooldown = 0.0
	_show_action(StarGateRun.CARDS[id][0])
	sound.play("star", 1.3)
	_refresh_frame()

func gate_available() -> bool:
	return player.pos.x >= WORLD_END - 100.0 and gate_lit()

func gate_lit() -> bool:
	return not hud.stars.is_empty() and hud.stars.size() == enemies.size() and level_time - hud.stars.back().time >= AdventureHUD.FLIGHT

func _confirm_gate() -> void:
	sound.play_gate_chime(stage_index)
	if stage_index == stage_names().size() - 1:
		finished = true
		_show_result()
	else:
		if stage_index == 5 and not build.awakened:
			_open_draft(build.awakening_offers(), true, true)
		else:
			_open_draft(build.gate_offers(), true)

func vortex_radius() -> float:
	return build.vortex_radius()

func move_contact() -> int:
	return Moves.ATTACKS[move].contact + (21 if move == Moves.VORTEX and build.has("VX") else 0)

func move_total() -> int:
	return Moves.ATTACKS[move].total + (21 if move == Moves.VORTEX and build.has("VX") else 0)

func lesser_cooldown() -> float:
	return StarGateRun.SKILLS[build.lesser].cooldown

func _cast_lesser() -> void:
	_reset_chain()
	_mark_upgrade_used(build.lesser)
	skill_cooldown = lesser_cooldown()
	if build.lesser == "V":
		_begin_move(Moves.VORTEX)
	elif build.lesser == "F":
		move = -1
		_show_action(StarGateRun.SKILLS[build.lesser].name)
		battle.start_spikes()
	else:
		move = -1
		_show_action(StarGateRun.SKILLS[build.lesser].name)
		if build.lesser == "D":
			battle.start_dash()
		else:
			used_shield = true
			battle.start_shield()

func _retry_stage() -> void:
	finished = false
	player.hp = 100
	player.energy = entry_energy
	skill_cooldown = 0.0
	_load_stage(stage_index)
	resume_button.show()
	restart_button.text = "从第一关开始"
	_set_paused(false)
	_refresh_frame()

func _build_menu() -> void:
	menu = CanvasLayer.new()
	menu_panel = Panel.new()
	menu_options = VBoxContainer.new()
	resume_button = Button.new()
	restart_button = Button.new()
	add_child(menu)
	menu.layer = 12
	menu_panel.position = Vector2(394, 304)
	menu_panel.size = Vector2(492, 338)
	menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_theme_stylebox_override("panel", _panel_style(Color("102641"), Color("82dff3"), 2, 18))
	menu.add_child(menu_panel)
	var container := menu_options
	var menu_theme := Theme.new()
	menu_theme.default_font = hud.font
	container.theme = menu_theme
	container.position = Vector2(430, 331)
	container.size = Vector2(420, 255)
	container.add_theme_constant_override("separation", 12)
	menu.add_child(container)
	resume_button.text = "继续游戏"
	resume_button.custom_minimum_size = Vector2(420, 58)
	_style_menu_button(resume_button, true)
	resume_button.pressed.connect(func(): _set_paused(false))
	container.add_child(resume_button)
	restart_button.text = "从第一关开始"
	restart_button.custom_minimum_size = Vector2(420, 58)
	_style_menu_button(restart_button, false)
	restart_button.pressed.connect(func():
		if finished and player.hp == 0:
			_retry_stage()
		else:
			get_tree().reload_current_scene()
	)
	container.add_child(restart_button)
	var volume_label := Label.new()
	volume_label.text = "音效音量"
	volume_label.add_theme_font_size_override("font_size", 18)
	volume_label.add_theme_color_override("font_color", Color("a9c9df"))
	container.add_child(volume_label)
	var volume_slider := HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 1
	volume_slider.step = 0.01
	volume_slider.value = sound.volume
	volume_slider.custom_minimum_size = Vector2(420, 32)
	volume_slider.add_theme_stylebox_override("slider", _panel_style(Color("24465f"), Color("5e9ab1"), 1, 4))
	volume_slider.add_theme_stylebox_override("grabber_area", _panel_style(Color("58d9eb"), Color("58d9eb"), 0, 4))
	volume_slider.add_theme_stylebox_override("grabber_area_highlight", _panel_style(Color("8ceeff"), Color("8ceeff"), 0, 4))
	var slider_wrap := Control.new()
	slider_wrap.custom_minimum_size = Vector2(420, 32)
	var volume_meter := ProgressBar.new()
	volume_meter.max_value = 1.0
	volume_meter.value = sound.volume
	volume_meter.show_percentage = false
	volume_meter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	volume_meter.add_theme_stylebox_override("background", _panel_style(Color("1b3044"), Color("3a5b6c"), 1, 4))
	volume_meter.add_theme_stylebox_override("fill", _panel_style(Color("58d9eb"), Color("8ceeff"), 1, 4))
	volume_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slider_wrap.add_child(volume_meter)
	volume_slider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	volume_slider.value_changed.connect(func(value: float):
		sound.set_volume(value)
		volume_meter.value = value
	)
	slider_wrap.add_child(volume_slider)
	container.add_child(slider_wrap)
	var numbers := CheckButton.new()
	numbers.text = "伤害数字与招式名"
	numbers.button_pressed = combat_labels
	numbers.toggled.connect(func(value: bool): combat_labels = value)
	container.add_child(numbers)
	menu.hide()

func _panel_style(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.02, 0.08, 0.14, 0.35)
	style.shadow_size = 14
	return style

func _style_menu_button(button: Button, primary: bool) -> void:
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color("eaf8ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color("bdf7ff"))
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	var fill := Color("1d4f6a") if primary else Color("17334d")
	button.add_theme_stylebox_override("normal", _panel_style(fill, Color("397590"), 1, 10))
	button.add_theme_stylebox_override("hover", _panel_style(Color("276a87"), Color("8beeff"), 2, 10))
	button.add_theme_stylebox_override("pressed", _panel_style(Color("123148"), Color("bdf7ff"), 2, 10))
	button.add_theme_stylebox_override("focus", _panel_style(fill, Color("bdf7ff"), 2, 10))

func _set_paused(value: bool) -> void:
	paused = value
	menu.visible = paused
	sound.set_paused(paused)
	foreground.queue_redraw()
	hud.queue_redraw()
	if paused:
		jump_buffer = false
		gate_confirm_pending = false
		resume_button.grab_focus()

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected and not using_gamepad:
		active_gamepad = device
	elif not connected and device == active_gamepad:
		active_gamepad = -1
		if chooser != null and chooser.visible:
			chooser.accept_released = false
			chooser.confirm_pending = false
			chooser.queue_redraw()
		elif not paused and not finished:
			_set_paused(true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		active_gamepad = -1
	elif event is InputEventJoypadButton and event.pressed:
		active_gamepad = event.device
	elif event is InputEventJoypadMotion:
		if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
			active_gamepad = event.device
		elif (menu.visible or (chooser != null and chooser.visible)) and (event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down")):
			active_gamepad = event.device
	if chooser != null and chooser.visible and chooser.handle_confirm(event):
		get_viewport().set_input_as_handled()
		return
	if star_gate_enabled and not trial and not finished and not paused and gate_available() and event.is_action_pressed("ui_accept"):
		gate_confirm_pending = true
		get_viewport().set_input_as_handled()
		return
	if menu.visible and event.is_action_pressed("ui_accept"):
		menu_accept_pressed = true
		if finished and player.hp == 0 and restart_button.has_focus():
			get_viewport().set_input_as_handled()
			_retry_stage()

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if chooser != null and chooser.visible:
		chooser.update_input()
		return
	var accept_used := menu_accept_pressed
	menu_accept_pressed = false
	if not finished and (Input.is_action_just_pressed("pause") or (paused and Input.is_action_just_pressed("ui_cancel"))):
		_set_paused(not paused)
		return
	if paused:
		foreground.queue_redraw()
		return
	var confirm_gate := gate_confirm_pending
	gate_confirm_pending = false
	if star_gate_enabled and not trial and not finished:
		if _offer_first_star():
			return
		if confirm_gate and gate_available() and player.on_floor and hitstop == 0 and finisher_time == 0.0 and not battle.beam_active and battle.dash_time == 0.0 and not battle.dash_return_pending:
			_confirm_gate()
			return
	if not finished:
		skill_cooldown = maxf(0.0, skill_cooldown - delta)
		if is_zero_approx(skill_cooldown):
			skill_cooldown = 0.0
	if not finished and finisher_time <= 0.0 and not battle.beam_active:
		attack_gap += 1
		if Input.is_action_just_pressed("attack"):
			_buffer_attack()
		if player.on_floor and skill_cooldown <= 0 and Input.is_action_just_pressed("skill"):
			skill_buffer = true
		if not accept_used and Input.is_action_just_pressed("jump"):
			jump_buffer = true
		finisher_buffer = finisher_buffer or (player.energy >= 100 and not battle.ultimate_running() and Input.is_action_just_pressed("finisher"))
	_advance_combat(delta)

func _advance_combat(delta: float) -> void:
	if hitstop > 0:
		hitstop -= 1
		effects.update(delta, true)
		hud.queue_redraw()
		queue_redraw()
		foreground.queue_redraw()
		return
	level_time += delta
	_update_effects(delta)
	if finished:
		_refresh_frame()
		return
	if star_gate_enabled:
		while battle.chapter_stars < hud.stars.size() and level_time - hud.stars[battle.chapter_stars].time >= AdventureHUD.FLIGHT:
			sound.play_gate_note(stage_index, battle.chapter_stars)
			battle.on_star_collected()
		battle.update(delta)
	if finisher_time > 0.0:
		_update_finisher(delta)
	elif not (finisher_buffer and _start_finisher()):
		_update_camera(delta)
		_update_player(delta)
		# Hold the contact pose before moving enemies or pickups.
		if hitstop == 0:
			_update_enemies(delta)
			if not finished:
				_update_pickups(delta)
	_refresh_frame()

func _update_player(delta: float) -> void:
	player.hit_flash = maxf(0.0, player.hit_flash - delta)
	player.combo_time = maxf(0.0, player.combo_time - delta)
	if player.combo_time == 0.0:
		player.combo = 0
	var direction := 0.0 if preview_only else Input.get_axis("move_left", "move_right")
	var started_skill := false
	if battle.beam_active:
		jump_buffer = false
		_pose_hero()
		return
	if skill_buffer and (move < 0 or move_frame >= move_contact()):
		skill_buffer = false
		started_skill = true
		_cast_lesser()
	if battle.dash_time > 0.0 or battle.dash_return_pending:
		jump_buffer = false
		battle.advance_dash(delta)
		_pose_hero()
		return
	var jump_cancel := move == Moves.LIFT and move_frame >= Moves.ATTACKS[Moves.LIFT].contact and lift_connected
	var air_jump: bool = star_gate_enabled and build.hero == 2 and not player.on_floor and player.air_jump_available
	if jump_buffer and ((player.on_floor and (move < 0 or jump_cancel)) or air_jump):
		jumped = true
		jump_buffer = false
		player.attack_step = -1
		player.vel.y = -650.0 if air_jump else -700.0
		if air_jump:
			move = -1
			player.air_jump_available = false
			for side in [-1.0, 1.0]:
				battle.flash_line(player.pos, player.pos + Vector2(side * 53, -26), battle.CYAN, 0.30)
		elif jump_cancel:
			move = -1
			player.vel.x = player.facing * 290.0
		if not air_jump:
			player.air_jump_available = star_gate_enabled and build.hero == 2
		player.on_floor = false
		effects.dust(player.pos, -player.facing, 1)
		sound.play("swing", 1.5)
	elif jump_buffer:
		if move == Moves.VORTEX or (not player.on_floor and player.vel.y < 0):
			jump_buffer = false
		else:
			jump_frames -= 1
	var previous_speed: float = absf(player.vel.x)
	if move < 0:
		if direction != 0:
			moved = true
			player.facing = signf(direction)
		player.vel.x = move_toward(player.vel.x, direction * 390.0, (2100.0 if player.on_floor else 1050.0) * delta)
	else:
		if player.on_floor:
			player.vel.x = 0.0
		elif direction != 0:
			player.vel.x = move_toward(player.vel.x, direction * 390.0, 1450.0 * delta)
	if move < 0 and not started_skill and not preview_only and (not attack_buffer.is_empty() or Input.is_action_pressed("attack")):
		_start_attack()
	player.vel.y += GRAVITY * delta
	var motion: Vector2 = player.vel * delta
	if move >= 0:
		if move_frame >= move_total():
			move = -1
		else:
			move_frame += 1
			if move_frame <= move_contact():
				motion.x += player.facing * Moves.ATTACKS[move].advance / move_contact()
	var before: float = player.pos.x
	_move_player(motion)
	fighters.hero.brake = maxf(0, fighters.hero.brake - 6 * delta)
	if player.on_floor and move < 0:
		fighters.hero.step_distance += (player.pos.x - before) * player.facing
		if previous_speed > 0 and is_zero_approx(player.vel.x):
			fighters.hero.brake = 1.0
	_pose_hero()
	if move >= 0:
		_sample_strike()

func _ground_motion(dx: float) -> float:
	if dx != 0:
		for enemy in enemies:
			var ahead: float = (enemy.pos.x - player.pos.x) * signf(dx)
			if targetable(enemy) and absf(enemy.pos.y - player.pos.y) < 70 and ahead > 0:
				dx = signf(dx) * minf(absf(dx), maxf(0.0, ahead - (83.0 if enemy.heavy else 71.0)))
	return dx

func _move_player(motion: Vector2) -> void:
	if player.on_floor:
		motion.x = _ground_motion(motion.x)
	player.pos += motion
	player.pos.x = clampf(player.pos.x, 120.0, WORLD_END)
	if player.pos.y >= GROUND_Y:
		if not player.on_floor and player.vel.y > 320:
			effects.dust(player.pos, -player.facing, 1)
			sound.play("land", 1.36)
		var landed: bool = not player.on_floor
		player.pos.y = GROUND_Y
		player.vel.y = 0.0
		player.on_floor = true
		player.air_jump_available = false
		if landed and star_gate_enabled:
			battle.on_land()

func _reset_chain() -> void:
	attack_buffer.clear()
	attack_gap = Moves.CHAIN_FRAMES + 1
	player.attack_step = -1

func _buffer_attack() -> void:
	if attack_buffer.size() < 3:
		attack_buffer.append(attack_gap)
		attack_gap = 0

func _start_attack() -> void:
	var gap := 0
	if attack_buffer.is_empty():
		attack_gap = 0
	else:
		gap = attack_buffer.pop_front()
	var moving := Input.get_axis("move_left", "move_right") != 0
	_begin_move(Moves.next_attack(player.attack_step, gap, moving) if player.on_floor else Moves.AIR)

func _begin_move(strike: int) -> void:
	move = strike
	player.attack_step = move
	lift_connected = false
	move_frame = 0
	move_origin_x = player.pos.x
	last_blades.clear()
	_show_action(Moves.ATTACKS[move].name)
	if star_gate_enabled:
		battle.on_move(strike)
		if strike != Moves.VORTEX:
			attacked = true
			_mark_upgrade_used("J")
	if move == Moves.VORTEX:
		sound.play("charge", 1.22)
		return
	sound.play("swing", [1.32, 1.05, 1.39, 0.80, 1.42, 1.0, 0.92, 0.71, 1.54][move])

func _pose_hero() -> void:
	var travel: float = (player.pos.x - move_origin_x) * player.facing
	var stride: float = float(player.vel.x) * player.facing / 390.0
	var hero = fighters.hero
	hero.dash_pose = battle.dash_time > 0 or battle.dash_return_pending
	hero.guard_raise = smoothstep(3.45, 3.86, battle.shield_time)
	hero.stomp = 1 - smoothstep(0.1, 0.32, battle.spike_time) if battle.spikes_active and battle.spike_pass == 0 else 0
	hero.recoil = sin(battle.shell_recoil / 0.36 * PI)
	if star_gate_enabled and build.hero >= 2:
		hero.update_parts(not player.on_floor and not player.air_jump_available, battle.drum_hit_time)
	var pose_frame := move_frame
	if move == Moves.VORTEX and build.has("VX"):
		pose_frame = roundi(move_frame * 24.0 / move_contact()) if move_frame < move_contact() else move_frame - 21
	fighters.hero.zero_pose(move, pose_frame, level_time, stride, not player.on_floor, finisher_time, 0.22 * player.hit_flash + smoothstep(0.78, 0.90, player.hit_flash), travel, meteor_duration, meteor_times[-1], battle.beam_active)

func _sample_strike() -> void:
	var arm_count := 2 if move in [Moves.CROSS, Moves.ORBIT] else 1
	var strike: Dictionary = Moves.ATTACKS[move]
	var contact := move_contact()
	var frame := Moves.comet_frame(move_frame) if move == Moves.COMET else move_frame
	if move == Moves.COMET and frame == 1 and move_frame > 1:
		last_blades.clear()
		sound.play("swing", 1.28 if Moves.far_punch(move_frame) else 1.65)
	if move == Moves.DASH and move_frame <= strike.contact and absf(player.pos.x - move_origin_x) > 1.0:
		effects.rush(player.pos, player.facing, move_frame)
	var blades: Array[PackedVector2Array] = []
	for i in arm_count:
		var side := 1 if move == Moves.HOOK or (move == Moves.COMET and Moves.far_punch(move_frame)) else i
		var points: PackedVector3Array = fighters.hero.tips[side]
		var hand: Vector2 = player.pos + fighters.hero.screen_point(points[0], player.facing)
		var blade_end: Vector2 = player.pos + fighters.hero.screen_point(points[1], player.facing)
		var knuckle: Vector2 = player.pos + fighters.hero.screen_point(points[2], player.facing)
		var armed := move in [Moves.LIFT, Moves.CROSS, Moves.AIR, Moves.ORBIT]
		blades.append(PackedVector2Array([hand, blade_end if armed else knuckle]))
		if move in [Moves.STRAIGHT, Moves.HOOK, Moves.COMET] and frame == strike.contact:
			effects.fist(knuckle, knuckle - hand, move, move_frame)
		if last_blades.size() == arm_count and absi(frame - strike.contact) <= 3:
			var old: PackedVector2Array = last_blades[i]
			if armed:
				effects.slash(old, hand, blade_end, Color("#22dcff") if i == 0 else Color("#cc64ff"))
			elif move != Moves.VORTEX and frame <= strike.contact and old[1].distance_to(knuckle) > 4.0:
				var edge := (knuckle - old[1]).orthogonal().normalized()
				effects.trail(old[1] - edge * 2, old[1] + edge * 2, knuckle - edge * 6, knuckle + edge * 6, Effects.PALETTE[move], 0.075)
	if move == Moves.VORTEX and build.has("VX") and frame == strike.contact:
		battle.vortex_prelude()
	if frame == contact:
		_hit_enemies(blades)
	last_blades = blades

func _armor_box(enemy: Dictionary) -> Rect2:
	var high := 137.0 if enemy.heavy else 133.0
	var half := 37.0 if enemy.heavy else 28.0
	var bias: float = enemy.facing * 5.0
	return Rect2(enemy.pos + Vector2(bias - half, -high), Vector2(half * 2.0, high - 67.0))

func _strike_contact(enemy: Dictionary, blades: Array[PackedVector2Array]) -> Variant:
	var box := _armor_box(enemy)
	if move == Moves.ORBIT:
		var center: Vector2 = player.pos + Vector2.UP * 104
		if absf(enemy.pos.x - player.pos.x) <= Moves.ORBIT_RANGE and absf(box.get_center().y - center.y) <= 48:
			return box.get_center()
		return null
	if move == Moves.VORTEX:
		if absf(enemy.pos.x - player.pos.x) <= vortex_radius():
			return box.get_center()
		return null
	return _edge_contact(box, blades)

func opening_hits(enemy: Dictionary, strike: int) -> bool:
	if not targetable(enemy) or (enemy.pos.x - player.pos.x) * player.facing <= 0 or enemy.pos.y < GROUND_Y - 1:
		return false
	if enemy.vel.x * player.facing > 0 and enemy.stun > 0:
		return false
	var rig = fighters.hero
	var pose: Array = rig.CONTACTS[strike]
	var advance := _ground_motion(player.facing * Moves.ATTACKS[strike].advance)
	var origin: Vector2 = player.pos + Vector2(advance, 0)
	var hand := Vector3(pose[3], pose[4], pose[5])
	var aim := Vector3(cos(pose[9]), sin(pose[9]), 0)
	var edge := PackedVector2Array([origin + rig.screen_point(hand, player.facing),
		origin + rig.screen_point(hand + aim * rig.FIST_LENGTH, player.facing)])
	# Leave room for a moving target before promising a first hit.
	var margin := 6.0 if strike == Moves.STRAIGHT else 25.0
	var box := _armor_box(enemy)
	if absf(box.get_center().x - player.pos.x) - box.size.x * 0.5 + margin > absf(edge[1].x - player.pos.x):
		return false
	return _edge_contact(box, [edge]) != null

func _edge_contact(box: Rect2, blades: Array) -> Variant:
	for edge in blades:
		if box.has_point(edge[0]):
			return edge[0]
		var center := Vector3(box.get_center().x, box.get_center().y, 0)
		var hl := Vector3(box.size.x * 0.5, box.size.y * 0.5, 1)
		var point: Variant = AABB(center - hl, hl * 2.0).intersects_segment(Vector3(edge[0].x, edge[0].y, 0), Vector3(edge[1].x, edge[1].y, 0))
		if point != null:
			return Vector2(point.x, point.y)
	return null

func _hit_enemies(blades: Array[PackedVector2Array]) -> void:
	var strike: Dictionary = Moves.ATTACKS[move]
	var contact: Variant = null
	if move == Moves.VORTEX:
		effects.supernova(player.pos, vortex_radius())
		for side in [-1, 1]:
			effects.dust(player.pos, side, 2)
		sound.play("pulse", 0.72)
	if move == Moves.DASH:
		effects.dust(player.pos, -player.facing, 4)
	for enemy in enemies:
		if not targetable(enemy):
			continue
		var point: Variant = _strike_contact(enemy, blades)
		if point == null:
			continue
		if contact == null:
			contact = point
		_damage_enemy(enemy, strike.damage, move, point)
		if star_gate_enabled and move != Moves.VORTEX:
			battle.on_primary_hit(enemy, strike.damage, move)
			if move == Moves.LIFT:
				battle.on_lift(enemy)
	var landed := contact != null
	if star_gate_enabled:
		if move == Moves.CROSS:
			battle.on_cross()
			if landed and build.hero == 0:
				battle.charge_cross()
		elif move == Moves.VORTEX:
			battle.on_vortex_hit(landed)
		if move != Moves.VORTEX:
			battle.on_normal_contact(contact)
	if landed:
		hitstop = strike.stop
		lift_connected = move == Moves.LIFT
		var recoil := 0.5 if star_gate_enabled and move not in [Moves.CROSS, Moves.VORTEX] else 1.0
		_kick(recoil * [2.4, 4.0, 4.7, 7.5, 4.7, 5.3, 10.0, 6.4, 3.0][move])
		camera_push = recoil * player.facing * [3.0, 5.0, 6.0, 19.0, 5.0, 10.0, 0.0, 4.0, 4.0][move]
		sound.play(strike.sound, effects.rng.randf_range(0.96, 1.04))

func targetable(enemy: Dictionary) -> bool:
	return not enemy.dead and enemy.active and not enemy_moves.buried(enemy)

func separate_enemy(enemy: Dictionary, prefer_player_side: float) -> void:
	var spacing := 83.0 if enemy.heavy else 71.0
	var gap: float = player.pos.x - enemy.pos.x
	if absf(gap) >= spacing:
		return
	var side := signf(gap) if not is_zero_approx(gap) else prefer_player_side
	var clear_x: float = enemy.pos.x + side * spacing
	player.pos.x = clampf(clear_x, 120.0, WORLD_END)
	if not is_equal_approx(clear_x, player.pos.x):
		enemy.pos.x = clampf(player.pos.x - side * spacing, 85.0, WORLD_END + 45.0)
		if absf(player.pos.x - enemy.pos.x) < spacing:
			player.pos.x = clampf(enemy.pos.x - side * spacing, 120.0, WORLD_END)

func _damage_enemy(enemy: Dictionary, damage: int, strike: int, contact: Vector2, count_combo := true) -> void:
	if not targetable(enemy):
		return
	damage = enemy_moves.damage(enemy, damage)
	enemy.hp = maxi(0, enemy.hp - damage)
	var direction := signf(enemy.pos.x - player.pos.x)
	if direction == 0.0:
		direction = player.facing
	var reactions := [0.21, 0.28, 0.38, 0.53, 0.44, 0.31, 0.52, 0.45, 0.24, 0.56]
	var horizontal := [0, 79, 45, 445, 139, 194, 520, 330, 24, 460]
	var vertical := [0, 0, -450, -369, -252, -73, -422, -230, 0, -410]
	var pin := strike == Moves.METEOR and meteor_wave < meteor_times.size()
	var launch: float = vertical[strike]
	if pin or (enemy.heavy and enemy.pos.y >= GROUND_Y):
		launch = 0.0
	enemy.vel = Vector2.ZERO if pin else Vector2(direction * horizontal[strike] * (0.62 if enemy.heavy else 1.0), launch)
	enemy.reaction = reactions[strike]
	enemy.reaction_time = enemy.reaction
	enemy.stun = enemy.reaction
	enemy.strike_pose = 0.0
	enemy_moves.cancel_melee(enemy)
	enemy.hit_move = strike
	enemy.hit_direction = direction
	enemy.landing = launch < -100.0 and strike in [Moves.CROSS, Moves.AIR, Moves.VORTEX, Moves.ORBIT, Moves.METEOR]
	enemy.brace = 0.16 if strike in [Moves.CROSS, Moves.VORTEX, Moves.METEOR] and not pin and enemy.heavy and not enemy.landing else 0.0
	enemy.settle = 0.0
	if count_combo:
		player.combo += 1
		max_combo = maxi(max_combo, player.combo)
		player.combo_time = 2.0
		if strike != Moves.METEOR:
			_gain_energy(8.0 + minf(player.combo, 20) * 0.6)
		if star_gate_enabled and player.combo == 6 and build.has("J5"):
			battle.temporary_shield = 3.0
	var axis := Vector2(direction, [-0.08, -0.15, -1.35, -0.38, 0.65, -0.14, -0.65, -0.18, -0.07, 0.0][strike]).normalized()
	effects.impact(contact, axis, strike, 2 if pin else [1, 2, 2, 4, 2, 2, 4, 3, 2, 5][strike], true)
	var label_pos := contact + Vector2(27 * direction, -13)
	if strike == Moves.COMET:
		label_pos.x += direction * (move_frame / Moves.COMET_INTERVAL - 1) * 35
	elif strike == Moves.METEOR:
		label_pos.x += (meteor_wave - 2) * 34
	float_texts.append({"pos": label_pos, "text": str(damage), "life": 0.48, "color": Color("#fff1c8")})
	if enemy.hp == 0:
		_defeat_enemy(enemy, direction, strike)

func _bonus_damage(enemy: Dictionary, damage: int, strike: int) -> void:
	if not targetable(enemy):
		return
	damage = enemy_moves.damage(enemy, damage)
	var point := _armor_box(enemy).get_center()
	var direction := signf(enemy.pos.x - player.pos.x)
	enemy.hp = maxi(0, enemy.hp - damage)
	effects.impact(point, Vector2(direction, -0.2).normalized(), strike, 1)
	float_texts.append({"pos": point + Vector2(7, -21), "text": str(damage), "life": 0.48, "color": Effects.PALETTE[strike]})
	if enemy.hp == 0:
		_defeat_enemy(enemy, direction, strike)

func _defeat_enemy(enemy: Dictionary, direction: float, strike: int) -> void:
	enemy.dead = true
	enemy.death = 0.52
	hud.stars.append({"origin": screen_at(enemy.pos + Vector2.UP * 90), "time": level_time})
	if not star_gate_enabled:
		sound.play("star", 0.9 + hud.stars.size() * 0.12)
	enemy.vel.x += direction * 82
	enemy.vel.y -= 175.0 if not enemy.heavy and strike != Moves.STRAIGHT else 0.0
	pickups.append({"pos": Vector2(enemy.pos.x, GROUND_Y - 54), "value": 22.0})

func _gain_energy(amount: float) -> void:
	var was_ready: bool = player.energy >= 100
	player.energy = minf(100, player.energy + amount)
	if not was_ready and player.energy >= 100:
		ready_time = Moves.READY_DURATION
		sound.play("ready")

func _show_action(label: String) -> void:
	last_action = label
	last_action_time = 1.0

func _mark_upgrade_used(category: String) -> void:
	if unused_upgrades.erase(category):
		if upgrade_category == category:
			upgrade_animation = 0.0
		used_upgrade_category = category
		first_use_animation = 0.76

func _start_finisher() -> bool:
	if player.energy < 100 or finisher_time > 0 or finished or paused or hitstop > 0:
		return false
	if move == Moves.VORTEX and move_frame < move_contact():
		return false
	if battle.dash_time > 0.0 or battle.dash_return_pending or battle.ultimate_running():
		return false
	player.energy = 0.0
	ready_time = 0.0
	finisher_buffer = false
	_mark_upgrade_used(build.ultimate)
	if build.ultimate == "O":
		battle.start_satellites()
		_show_action(StarGateRun.SKILLS["O"].name)
		return true
	if build.ultimate == "B":
		move = -1
		_reset_chain()
		skill_buffer = false
		jump_buffer = false
		player.vel = Vector2.ZERO
		battle.start_beam()
		_show_action(StarGateRun.SKILLS["B"].name)
		return true
	move = -1
	_reset_chain()
	skill_buffer = false
	jump_buffer = false
	player.vel = Vector2.ZERO
	player.combo_time = 2.0
	var awakened := build.has("MX")
	meteor_times = AWAKENED_METEOR_TIMES if awakened else Moves.METEOR_TIMES
	meteor_damage = AWAKENED_METEOR_DAMAGE if awakened else Moves.METEOR_DAMAGE
	meteor_duration = 2.38 if awakened else Moves.METEOR_DURATION
	finisher_time = meteor_duration
	meteor_wave = 0
	battle.meteor_refunded = false
	meteor_marks.clear()
	for enemy in enemies:
		if targetable(enemy) and meteor_visible(enemy.pos.x):
			meteor_marks.append({"enemy": enemy, "at": _armor_box(enemy).get_center()})
	if meteor_marks.is_empty():
		meteor_marks.append({"enemy": null, "at": Vector2(camera_x + view_focus.x, GROUND_Y - 90)})
	_pose_hero()
	_show_action("天穹星陨")
	sound.play("charge")
	return true

func meteor_visible(world_x: float) -> bool:
	var screen_x := view_focus.x + (world_x - camera_x - view_focus.x) * zoom
	return screen_x >= 0.0 and screen_x < VIEW_SIZE.x

func world_screen_edge(direction: float) -> float:
	return camera_x + view_focus.x + ((VIEW_SIZE.x if direction > 0.0 else 0.0) - view_focus.x) / zoom

func _update_finisher(delta: float) -> void:
	finisher_time = maxf(0.0, finisher_time - delta)
	var elapsed := meteor_duration - finisher_time
	while meteor_wave < meteor_times.size() and elapsed + 0.00001 >= meteor_times[meteor_wave]:
		var damage: int = meteor_damage[meteor_wave]
		meteor_wave += 1
		var final := meteor_wave == meteor_times.size()
		var landed := false
		var centers: Array[Vector2] = []
		for mark in meteor_marks:
			effects.meteor(mark.at, GROUND_Y, final)
			if mark.enemy != null and targetable(mark.enemy):
				landed = true
				if final:
					centers.append(Vector2(mark.at.x, GROUND_Y))
				_damage_enemy(mark.enemy, damage, Moves.METEOR, mark.at)
				if star_gate_enabled and build.has("M3") and not battle.meteor_refunded:
					battle.meteor_refunded = true
					_gain_energy(20.0)
					battle.refund_arc(mark.at)
				if final:
					hitstop = Moves.METEOR_HITSTOP
		if landed:
			sound.play("cross" if final else "edge", 0.68 if final else 1.25 - meteor_wave * 0.15)
			_kick(12.0 if final else 4.0)
			if final:
				sound.play("pulse", 0.55)
				if star_gate_enabled:
					battle.end_meteors(centers)
	if hitstop == 0:
		_update_enemies(delta, false)
	if finisher_time <= 0.0:
		player.hit_flash = maxf(player.hit_flash, 0.40)
		meteor_marks.clear()

func _update_pickups(delta: float) -> void:
	for pickup in pickups:
		var target: Vector2 = player.pos + Vector2(0, -65)
		if pickup.has("rainbow"):
			if not player.on_floor and pickup.pos.distance_to(target) < 115:
				player.hp = mini(100, player.hp + 20)
				_gain_energy(pickup.value)
				effects.impact(pickup.pos, Vector2.UP, Moves.CROSS, 3)
				pickup.value = 0
				sound.play("star", 1.4)
				hud.rainbow_time = level_time
			continue
		if pickup.pos.distance_to(target) < 160:
			pickup.pos = pickup.pos.move_toward(target, 380 * delta)
		if pickup.pos.distance_to(target) < 30:
			sound.play("pickup", 1.2)
			_gain_energy(pickup.value)
			if star_gate_enabled and build.has("J4"):
				battle.heal(3)
			effects.impact(pickup.pos, Vector2.UP, Moves.LIFT, 0)
			pickup.value = 0
	pickups = pickups.filter(func(pickup): return pickup.value > 0)

func is_warning(enemy: Dictionary) -> bool:
	if finisher_time > 0.0 or enemy.dead or not enemy.active or enemy.freeze > 0.0:
		return false
	if star_gate_enabled and enemy.sprite_id >= 5:
		return is_same(enemy_moves.attacker, enemy) and enemy_moves.phase == StarGateEnemies.Phase.WARNING and (enemy.stun <= 0 or enemy_moves.guarding(enemy))
	return enemy.attack <= enemy.tell_time and enemy.stun <= 0.0 and enemy.pos.y >= GROUND_Y - 1 and absf(enemy.pos.x - player.pos.x) <= enemy_moves.melee_range(enemy)

func incoming_side(enemy: Dictionary) -> float:
	var side := signf(enemy.pos.x - player.pos.x)
	if is_same(enemy, enemy_moves.attacker):
		if enemy_moves.kind in ["charge", "return_charge", "mirror", "gust"]:
			return -enemy_moves.direction
		if enemy_moves.kind in ["palm", "replay", "lightning", "bubble", "second_bubble"]:
			side = signf(enemy_moves.target - player.pos.x)
	return side if side != 0 else -enemy.facing

func _receive_hit(enemy: Dictionary, damage := 8) -> void:
	if player.hit_flash > 0.0 or (star_gate_enabled and battle.block_hit(enemy)):
		return
	player.hp = maxi(0, player.hp - damage)
	player.hit_flash = 0.9
	sound.play("hook")
	var side := incoming_side(enemy)
	effects.impact(player.pos + Vector2(side * 22, -100), Vector2(-side, -0.35), Moves.HOOK, 1, true)
	_kick(5.0)

func _update_enemies(delta: float, advance_game := true) -> void:
	if advance_game and star_gate_enabled and not preview_only:
		enemy_moves.begin_tick()
	for enemy in enemies:
		if not enemy.active:
			continue
		if enemy.dead:
			enemy.death = maxf(0.0, enemy.death - delta)
			if enemy.death == 0.0:
				continue
		enemy.strike_pose = maxf(0.0, enemy.strike_pose - delta)
		enemy.stun = maxf(0.0, enemy.stun - delta)
		enemy.reaction_time = maxf(0.0, enemy.reaction_time - delta)
		enemy.settle = maxf(0.0, enemy.settle - delta)
		var airborne: bool = enemy.pos.y < GROUND_Y - 0.1
		var dist: float = player.pos.x - enemy.pos.x
		if not advance_game and not enemy.dead and meteor_wave < meteor_times.size():
			continue
		if targetable(enemy) and move == Moves.VORTEX and move_frame < move_contact() and absf(dist) <= vortex_radius():
			enemy_moves.cancel_melee(enemy)
			var remaining := move_contact() - move_frame
			if enemy.heavy and absf(dist) > 94 and move_frame % 5 == 0:
				effects.dust(enemy.pos, -signf(dist), 1)
			enemy.pos.x += signf(dist) * maxf(0.0, absf(dist) - 86.0) / remaining
			var lift := 0.0 if enemy.heavy else 65.0 * smoothstep(0, 20, move_frame)
			enemy.pos.y = move_toward(enemy.pos.y, GROUND_Y - lift, 540.0 * delta)
			enemy.vel = Vector2.ZERO
			enemy.stun = 0.15
			enemy.landing = false
			enemy.brace = 0.0
			continue
		if not enemy.dead and enemy.freeze > 0.0:
			continue
		var special: bool = star_gate_enabled and enemy.sprite_id >= 5
		if special and advance_game and not preview_only and not enemy.dead and enemy_moves.step(enemy, delta):
			continue
		if advance_game and not preview_only and not enemy.dead and enemy.stun <= 0.0 and not airborne:
			if absf(dist) >= 600.0:
				enemy.vel.x = 0.0
				continue
			enemy.facing = signf(dist) if dist != 0.0 else enemy.facing
			if absf(dist) > enemy_moves.melee_range(enemy):
				enemy_moves.cancel_melee(enemy)
				enemy.vel.x = move_toward(enemy.vel.x, enemy.facing * 78.0 * battle.speed_multiplier(enemy), 400.0 * delta)
			else:
				enemy.vel.x = move_toward(enemy.vel.x, 0.0, 645.0 * delta)
				var training: bool = not trial and stage_index == 0 and is_same(enemy, enemies[0]) and enemy.hp == enemy.max_hp
				if not special and not training:
					enemy_moves.advance_melee(enemy, delta)
				if enemy.attack <= 0.00001:
					enemy_moves.end_melee(enemy)
					if absf(dist) < 124.0 and absf(player.pos.y - enemy.pos.y) < 74.0:
						_receive_hit(enemy)
		elif not advance_game and enemy.reaction_time <= 0.0 and not airborne and not enemy.dead:
			continue
		else:
			enemy.vel.x = move_toward(enemy.vel.x, 0.0, (240.0 if airborne else 710.0) * delta)
		enemy.vel.y += GRAVITY * delta
		if not airborne and enemy.stun <= 0 and not enemy.dead:
			enemy.step_distance += enemy.vel.x * delta * enemy.facing
		enemy.pos += enemy.vel * delta
		enemy.pos.x = clampf(enemy.pos.x, 85.0, WORLD_END + 45.0)
		if enemy.pos.y >= GROUND_Y:
			enemy.pos.y = GROUND_Y
			enemy.vel.y = 0.0
			if enemy.brace > 0.0:
				enemy.brace = maxf(0.0, enemy.brace - delta)
				if enemy.brace == 0.0:
					_land_enemy(enemy)
			elif enemy.landing:
				enemy.landing = false
				_land_enemy(enemy)
	if not advance_game or preview_only:
		return
	if player.hp <= 0:
		finished = true
	elif trial and _all_enemies_defeated():
		finished = true
	elif not star_gate_enabled and player.pos.x >= WORLD_END - 100.0 and _all_enemies_defeated():
		if stage_index < STAGE_NAMES.size() - 1:
			_load_stage(stage_index + 1)
		else:
			finished = true
	if finished:
		_show_result()

func _show_result() -> void:
	if star_gate_enabled and not trial and player.hp > 0:
		menu_panel.position.y = 423
		menu_panel.size.y = 214
		menu_options.position.y = 436
	menu.show()
	resume_button.hide()
	restart_button.text = "再试这一关" if player.hp == 0 else "再玩一次"
	restart_button.grab_focus()
	if player.hp > 0:
		sound.play("ready", 1.25)

func _land_enemy(enemy: Dictionary) -> void:
	enemy.settle = LAND_TIME
	effects.landing(enemy.pos, enemy.heavy)
	sound.play("land", 0.76 if enemy.heavy else 1.0)
	_kick(3.3 if enemy.heavy else 2.0)

func _kick(strength: float) -> void:
	if strength >= shake:
		shake = strength
		shake_age = 0.0

func _all_enemies_defeated() -> bool:
	for enemy in enemies:
		if not enemy.dead:
			return false
	return true

func _update_effects(delta: float) -> void:
	effects.update(delta)
	if stage_index == 0:
		if player.pos != Vector2(300, GROUND_Y) or move >= 0 or stage_banner_time < 2.2:
			stage_banner_time = maxf(0.0, minf(stage_banner_time, 0.38) - delta)
	else:
		stage_banner_time = maxf(0.0, stage_banner_time - delta)
	last_action_time = maxf(0.0, last_action_time - delta)
	upgrade_animation = maxf(0.0, upgrade_animation - delta)
	first_use_animation = maxf(0.0, first_use_animation - delta)
	ready_time = maxf(0.0, ready_time - delta)
	shake = move_toward(shake, 0.0, 38.0 * delta)
	shake_age += delta
	camera_push = move_toward(camera_push * exp(-15.0 * delta), 0.0, 5.0 * delta)
	for text in float_texts:
		text.pos.y -= 55.0 * delta
		text.life -= delta
	float_texts = float_texts.filter(func(t): return t.life > 0.0)

func _update_camera(delta: float) -> void:
	if preview_only:
		return
	var target := clampf(player.pos.x - VIEW_SIZE.x * 0.36, 0.0, WORLD_END - VIEW_SIZE.x / zoom)
	camera_x = lerpf(camera_x, target, 1.0 - pow(0.001, delta))

func screen_at(point: Vector2) -> Vector2:
	return view_focus + (point + offset - view_focus) * zoom

func _refresh_frame() -> void:
	var recoil := Vector2(sin(shake_age * 96.0) * 0.64, -cos(shake_age * 76.0) * 0.76)
	offset = Vector2(-camera_x + camera_push, 0) + recoil * shake
	_pose_hero()
	if star_gate_enabled and build.hero == 1:
		fighters.hero.set_armor_piece(battle.armor)
	elif star_gate_enabled and build.hero == 4:
		fighters.hero.show_drum_pips(3 if battle.drum_hit_time > 0.0 else battle.normal_contacts % 3)
	fighters.place(fighters.hero, screen_at(player.pos), player.facing, 0.60)
	for i in enemies.size():
		var enemy: Dictionary = enemies[i]
		var actor = fighters.monsters[i]
		if star_gate_enabled and not trial and finished and player.hp > 0:
			var parade_x: float = [166, 302, 978, 1114][i]
			var bounce := maxf(0.0, sin(level_time * 6.5 + i * 0.75)) * 32.0
			actor.visible = true
			actor.monster_pose(level_time, 0.0, bounce > 8.0, 0.0, 0.0, -1, 0.0)
			actor.set_hit_flash(Color.WHITE, 0.0)
			var facing := 1.0 if parade_x < 640 else -1.0
			fighters.place(actor, Vector2(parade_x, 555 - bounce), facing, -0.18)
			actor.scale = Vector3(facing, 1.0, 1.0) * 0.76
			continue
		actor.visible = enemy.active and (not enemy.dead or enemy.death > 0.0)
		if not actor.visible:
			continue
		var elapsed: float = enemy.reaction - enemy.reaction_time
		var peak := 0.083 if enemy.heavy else 0.05
		var release := smoothstep(0.0, peak, elapsed)
		var reaction := release * smoothstep(0.0, maxf(enemy.reaction - peak, 0.001), enemy.reaction_time)
		var compression := smoothstep(0.0, LAND_TIME - 0.025, enemy.settle)
		if enemy.brace > 0.0:
			compression = 1.0 - smoothstep(0.0, 0.075, enemy.brace)
		if enemy.reaction_time > 0.0:
			compression += (1.0 - release) * 0.52
		var tell: float = 1.0 - enemy.attack / enemy.tell_time if is_warning(enemy) else 0.0
		if enemy.strike_pose > 0:
			tell = enemy.strike_pose / 0.13
		var pattern := ""
		if enemy.strike_pose > 0:
			pattern = "melee"
		if is_same(enemy, enemy_moves.attacker):
			tell = enemy_moves.pose_strength(enemy)
			pattern = enemy_moves.kind if enemy_moves.phase != StarGateEnemies.Phase.RECOVERY else "recovery"
		actor.step_distance = enemy.step_distance
		actor.monster_pose(level_time + i, enemy.vel.x * enemy.facing / 110.0 if enemy.stun <= 0.0 else 0.0, enemy.pos.y < GROUND_Y - 1, tell, reaction, enemy.hit_move, enemy.hit_direction * enemy.facing, compression, pattern)
		if enemy.hit_move >= 0:
			var flash := 1.0 - smoothstep(0.0, 0.075, elapsed)
			actor.set_hit_flash(Effects.PALETTE[enemy.hit_move], flash)
		var size := maxf(0.01, smoothstep(0.0, 0.46, enemy.death)) if enemy.dead else 1.0
		var center: Vector2 = enemy.pos + Vector2.UP * 90.0 * (1.0 - size)
		if enemy_moves.buried(enemy):
			center.y += 117.0
		fighters.place(actor, screen_at(center), enemy.facing, i * -0.075)
		actor.scale = Vector3(enemy.facing, 1, 1) * size
	queue_redraw()
	foreground.queue_redraw()
	hud.queue_redraw()

func _draw() -> void:
	_draw_background()
	draw_set_transform(screen_at(Vector2.ZERO), 0, Vector2.ONE * zoom)
	_draw_platform()
	for pickup in pickups:
		if absf(screen_at(pickup.pos).x - VIEW_SIZE.x * 0.5) < VIEW_SIZE.x * 0.5 + 100:
			effects.draw_crystal(self, pickup.pos, level_time, pickup.has("rainbow"))
	for i in enemies.size():
		var enemy: Dictionary = enemies[i]
		if enemy.active and (not enemy.dead or enemy.death > 0.0):
			_draw_shadow(enemy.pos, 56.0 if enemy.heavy else 42.0, fighters.monsters[i], enemy.facing)
	_draw_shadow(player.pos, 40.0, fighters.hero, player.facing)
	if finisher_time > 0.0:
		var center := view_focus + (VIEW_SIZE * 0.5 - view_focus) / zoom - offset
		effects.eclipse(self, center, meteor_duration - finisher_time, meteor_duration, meteor_times[-1])
	elif move == Moves.VORTEX and move_frame < move_contact():
		effects.vortex(self, player.pos, float(move_frame) / move_contact(), vortex_radius())
	elif star_gate_enabled and enemy_moves.melee.is_empty() and enemy_moves.attacker.is_empty() and build.lesser == "V" and build.has("V1") and skill_cooldown == 0 and player.on_floor and move < 0:
		for enemy in enemies:
			var distance := absf(enemy.pos.x - player.pos.x)
			if targetable(enemy) and distance > Moves.VORTEX_RANGE and distance <= vortex_radius():
				effects.vortex_boundary(self, player.pos, vortex_radius(), 0.82)
				break
	effects.render_backlight(self)

func _draw_background() -> void:
	if preview_only:
		draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color("101d3a"))
		draw_texture_rect_region(PRACTICE_BACKGROUND, Rect2(0, 0, 1280, 720), Rect2(0, 0, PRACTICE_BACKGROUND.get_width(), PRACTICE_BACKGROUND.get_height() * 0.31))
		return
	var background: Texture2D = stage_backgrounds()[stage_index]
	var drift := clampf(camera_x * 0.20, 0, 510)
	if bay and bay.visible:
		bay.position.x = -drift
	else:
		draw_texture_rect(background, Rect2(-drift, 0, 1800, 760), false)
	if star_gate_enabled and gate_lit():
		_draw_open_landmark(drift)
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), [Color(0.12, 0.22, 0.30, 0.12), Color(0.055, 0.09, 0.16, 0.18), Color(0.14, 0.09, 0.09, 0.13)][stage_index % 3])

func _draw_platform() -> void:
	if preview_only:
		draw_line(Vector2(-60, GROUND_Y), Vector2(WORLD_END + 60, GROUND_Y), Color("aabbd2", 0.78), 2, true)
		return
	var deck: Color = [Color("#324653"), Color("#252e3d"), Color("#453f41")][stage_index % 3]
	var at := GROUND_Y - 20
	draw_rect(Rect2(-80, at, WORLD_END + 230, 205), deck)
	draw_rect(Rect2(-80, at, WORLD_END + 230, 64), deck.lightened(0.18))
	draw_rect(Rect2(-80, at, WORLD_END + 230, 3), Color(deck.lightened(0.6), 0.81))
	draw_rect(Rect2(-80, GROUND_Y + 38, WORLD_END + 230, 3), deck.darkened(0.50))
	draw_rect(Rect2(-80, GROUND_Y + 46, WORLD_END + 230, 5), deck.lightened(0.20))
	for i in range(-1, int(WORLD_END / 92) + 3):
		var x := i * 92.0
		if i % 2 == 0:
			draw_line(Vector2(x, at), Vector2(x + 16, GROUND_Y + 38), deck.darkened(0.18), 1.5)
			draw_rect(Rect2(x + 20, GROUND_Y + 25, 30, 3), Color("#e0c782"))
			draw_circle(Vector2(x + 12, at + 7), 2.0, deck.lightened(0.38))
		if i % 4 == 0:
			draw_rect(Rect2(x + 42, GROUND_Y + 61, 110, 13), deck.darkened(0.26))
			draw_line(Vector2(x + 50, GROUND_Y + 65), Vector2(x + 144, GROUND_Y + 65), deck.lightened(0.14), 2.0)
	var gate := Vector2(WORLD_END - 100.0, GROUND_Y - 97.0)
	if not trial and screen_at(gate).x < VIEW_SIZE.x + 160:
		effects.draw_gate(self, gate, level_time, gate_lit() if star_gate_enabled else _all_enemies_defeated())
		if star_gate_enabled:
			for slot in 4:
				var on: bool = slot < battle.chapter_stars
				var point := gate + Vector2((slot - 1.5) * 20.0, -119.0)
				Effects.star(self, point, 6 + (3 if on else 0), on)

func _draw_open_landmark(drift: float) -> void:
	var age: float = level_time - hud.stars.back().time - AdventureHUD.FLIGHT
	var light: float = smoothstep(0.0, 0.35, age)
	var tint := Color("ffdb8d", light * 0.66)
	match stage_index:
		1, 2:
			for index in 4:
				if age > index * 0.16:
					var at := Vector2(680.0 + index * 121.0 - drift, 363.0 + sin(index * 1.7) * 17.0)
					Effects.glow(self, at, Vector2(39, 16), tint)
					draw_line(at, at + Vector2(32, -8), tint, 2, true)
		3:
			var wheel := Vector2(885.0 - drift, 338.0)
			for index in 8:
				var spoke := Vector2.from_angle(age * 1.9 + index * TAU / 8) * 60.0
				draw_line(wheel + spoke * 0.32, wheel + spoke, tint, 4, true)
			draw_arc(wheel, 56.0, 0.0, TAU, 44, tint, 3, true)
		4:
			for index in 5:
				var at := Vector2(607.0 + index * 112.0 - drift, 294.0 + sin(PI * index / 4) * 13.0)
				var flutter: float = sin(age * 6.0 + index) * 5.0
				draw_line(at, at + Vector2.UP * 14, tint, 2, true)
				draw_colored_polygon(PackedVector2Array([at + Vector2.UP * 14, at + Vector2(16, -11 + flutter), at + Vector2(1, -5)]), tint)
		5:
			for index in 2:
				var bell := Vector2(975.0 + index * 62.0 - drift, 328.0)
				var reach: float = fposmod(age - index * 0.3, 1.1) * 70.0
				draw_arc(bell, reach + 6, 0.0, TAU, 35, Color(tint, (1.0 - reach / 71.0) * light * 0.54), 3, true)
		6:
			for index in 7:
				var at := Vector2(751.0 + index * 101.0 - drift, 363.0 - sin(PI * index / 6.0) * 82.0)
				var bloom := smoothstep(index * 0.11, index * 0.11 + 0.50, age)
				for petal in 5:
					draw_circle(at + Vector2.from_angle(TAU * petal / 5) * 8.0 * bloom, 4.0 * bloom, Color("a1f3d7", 0.63 * bloom), true, -1, true)
		7:
			draw_arc(Vector2(900.0 - drift, 248), 114, -0.51, 0.34, 20, tint, 9, true)
		8:
			var last := Vector2(902.0 - drift, 248)
			for index in 3:
				var orbit := Vector2.from_angle(age * 2.0 + index * TAU / 3) * Vector2(195, 68)
				Effects.glow(self, last + orbit, Vector2(32, 21), tint)
				Effects.star(self, last + orbit, 7)

func _draw_shadow(at: Vector2, width: float, actor: Skeleton3D, facing: float) -> void:
	var elevation := clampf((GROUND_Y - at.y) / 145.0, 0.0, 1.0)
	draw_set_transform(screen_at(Vector2(at.x, GROUND_Y + 1)), 0.0, Vector2(1.0, 0.21) * zoom)
	if elevation == 0:
		for joint in ["near_foot", "far_foot"]:
			var foot: Vector3 = actor.model_joints[joint].position
			if foot.y < 0.14:
				draw_circle(Vector2(foot.x * facing * actor.PIXELS, 0), width * 0.42, Color("091329", 0.58), true, -1.0, true)
	draw_circle(Vector2.ZERO, width * (1.0 - elevation * 0.37), Color(0.042, 0.076, 0.102, 0.42 - elevation * 0.19), true, -1.0, true)
	draw_set_transform(screen_at(Vector2.ZERO), 0, Vector2.ONE * zoom)

