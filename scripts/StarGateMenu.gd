extends Control

const Run = preload("res://scripts/StarGateRun.gd")
const Preview = preload("res://scripts/StarGatePreview.gd")
const INK := Color("111c32")
const PANEL := Color("18283e")
const EDGE := Color("456480")
const IVORY := Color("fff4dc")
const DIM := Color("acc4d8")
const GOLD := Color("ffda81")
const CARD_SIZE := Vector2(316, 414)
const START := Rect2(789, 610, 195, 58)
const TRIAL := Rect2(1000, 610, 202, 58)

var game: Node2D
var preview: SubViewport
var still_preview: SubViewport
var textures: Dictionary = {}
var font: Font = preload("res://assets/fonts/StarGateUI.otf")
var style := StyleBoxFlat.new()
var drafting := false
var row := 0
var action := 0
var focus_card := 0
var accept_released := false
var confirm_pending := false

func _init(owner: Node2D) -> void:
	game = owner

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hide()
	if DisplayServer.get_name() != "headless":
		preview = Preview.new()
		add_child(preview)
		still_preview = Preview.new()
		add_child(still_preview)

func open_loadout() -> void:
	game.fighters.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	drafting = false
	row = 0
	action = 0
	accept_released = false
	confirm_pending = false
	show()
	_show_hero()
	queue_redraw()

func open_draft() -> void:
	game.fighters.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	drafting = true
	focus_card = 0
	accept_released = false
	confirm_pending = false
	show()
	_show_preview()
	if still_preview:
		_capture_stills(game.pending_cards.duplicate())

func _capture_stills(offers: Array[String]) -> void:
	for id in offers:
		if not visible or not drafting or game.pending_cards != offers:
			return
		await still_preview.capture_still(id, game.build)
		queue_redraw()

func close() -> void:
	game.fighters.stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if preview:
		preview.stop()
	hide()

func _show_preview() -> void:
	if preview:
		preview.show_card(game.pending_cards[focus_card], game.build)
	queue_redraw()

func _show_hero() -> void:
	if preview:
		var skill: String = game.build.lesser if row == 1 else (game.build.ultimate if row == 2 else "")
		preview.show_hero(game.build, skill)
	queue_redraw()

func handle_confirm(event: InputEvent) -> bool:
	if event.is_action_released("ui_accept"):
		accept_released = true
		return true
	if event.is_action_pressed("ui_accept"):
		if accept_released:
			confirm_pending = true
			accept_released = false
		return true
	return false

func update_input() -> void:
	if not Input.is_action_pressed("ui_accept"):
		accept_released = true
	var confirmed := confirm_pending
	confirm_pending = false
	var direction := int(Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("move_right")) - int(Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("move_left"))
	if drafting:
		if direction != 0:
			focus_card = posmod(focus_card + direction, game.pending_cards.size())
			_show_preview()
		if confirmed:
			game.choose_upgrade(game.pending_cards[focus_card])
	else:
		var previous_row := row
		row = posmod(row + int(Input.is_action_just_pressed("ui_down")) - int(Input.is_action_just_pressed("ui_up")), 4)
		if direction != 0:
			match row:
				0: game.build.select_hero(posmod(game.build.hero + direction, Run.HEROES.size()))
				1: game.build.lesser = Run.LESSER[posmod(Run.LESSER.find(game.build.lesser) + direction, Run.LESSER.size())]
				2: game.build.ultimate = Run.ULTIMATE[posmod(Run.ULTIMATE.find(game.build.ultimate) + direction, Run.ULTIMATE.size())]
				3: action = posmod(action + direction, 2)
		if previous_row != row or (direction != 0 and row < 3):
			_show_hero()
		if confirmed:
			game.begin_run(row == 3 and action == 1)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if drafting:
		for index in game.pending_cards.size():
			if _card_rect(index).has_point(event.position):
				if index == focus_card:
					game.choose_upgrade(game.pending_cards[index])
				else:
					focus_card = index
					_show_preview()
				accept_event()
				return
	else:
		for index in Run.HEROES.size():
			if _option_rect(0, index).has_point(event.position):
				row = 0
				game.build.select_hero(index)
				_show_hero()
		for index in Run.LESSER.size():
			if _option_rect(1, index).has_point(event.position):
				row = 1
				game.build.lesser = Run.LESSER[index]
				_show_hero()
		for index in Run.ULTIMATE.size():
			if _option_rect(2, index).has_point(event.position):
				row = 2
				game.build.ultimate = Run.ULTIMATE[index]
				_show_hero()
		if START.has_point(event.position) or TRIAL.has_point(event.position):
			game.begin_run(TRIAL.has_point(event.position))
		accept_event()
		queue_redraw()

func art(id: String) -> Texture2D:
	return _texture(Run.ART + id + ".png")

func _texture(path: String) -> Texture2D:
	if not textures.has(path):
		textures[path] = load(path) if ResourceLoader.exists(path, "Texture2D") else null
	return textures[path]

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(1280, 720)), Color("09162a"))
	if drafting:
		_draw_draft()
	else:
		_draw_loadout()

func _draw_loadout() -> void:
	_text(Vector2(78, 99), "星门回响", 46, IVORY)
	draw_line(Vector2(78, 123), Vector2(1202, 123), EDGE, 2)
	var hero: Dictionary = Run.HEROES[game.build.hero]
	var portrait := Rect2(78, 150, 384, 386)
	_box(portrait, INK, EDGE)
	var model_shot := _texture(hero.image)
	_fit(model_shot, Rect2(82, 153, 376, 152))
	if preview:
		_fit(preview.get_texture(), Rect2(82, 319, 376, 212))
	var mode: String = Run.SKILLS[game.build.lesser].name if row == 1 else (Run.SKILLS[game.build.ultimate].name if row == 2 else hero.trait)
	_box(Rect2(92, 332, 109, 27), INK, EDGE)
	_text(Vector2(146, 352), mode, 15, GOLD, 109, true)
	_text(Vector2(78, 585), hero.name, 37, IVORY)
	_text(Vector2(78, 623), hero.trait, 22, GOLD)
	_text(Vector2(78, 656), hero.detail, 17, DIM)
	_text(Vector2(501, 158), "伙伴", 20, DIM)
	for index in Run.HEROES.size():
		var rect := _option_rect(0, index)
		var selected: bool = index == game.build.hero
		_box(rect, Color("274157") if selected else PANEL, GOLD if selected and row == 0 else EDGE, 3 if selected and row == 0 else 1)
		_fit(_texture(Run.HEROES[index].image), Rect2(rect.position + Vector2(8, 2), Vector2(112, 79)))
		_text(rect.get_center() + Vector2(0, 43), Run.HEROES[index].name, 19, IVORY, rect.size.x, true)
		if selected:
			_checkmark(rect)
	for skill_row in [1, 2]:
		var options: Array = Run.LESSER if skill_row == 1 else Run.ULTIMATE
		var chosen: String = game.build.lesser if skill_row == 1 else game.build.ultimate
		var line := 306.0 if skill_row == 1 else 432.0
		_text(Vector2(501, line), "小绝招" if skill_row == 1 else "必杀技", 20, DIM)
		for index in options.size():
			var id: String = options[index]
			var rect := _option_rect(skill_row, index)
			var tint: Color = Run.SKILLS[id].color
			var focused: bool = id == chosen and row == skill_row
			_box(rect, PANEL, GOLD if focused else EDGE, 3 if focused else 1)
			if id == chosen:
				_checkmark(rect)
			_fit(art(id), Rect2(rect.position + Vector2(7, 7), Vector2(46, 46)))
			_text(rect.position + Vector2(57, 38), Run.SKILLS[id].name, 16, tint if id == chosen else IVORY)
		_wrapped(Vector2(502, line + 95), Run.SKILLS[chosen].detail, 690.0)
	_box(START, Color("80dfeb"), IVORY if row == 3 and action == 0 else Color("80dfeb"), 3)
	_box(TRIAL, PANEL, GOLD if row == 3 and action == 1 else EDGE, 3 if row == 3 and action == 1 else 1)
	_text(START.get_center() + Vector2(0, 8), "出发", 23, INK, START.size.x, true)
	_text(TRIAL.get_center() + Vector2(0, 8), "试招场", 22, IVORY, TRIAL.size.x, true)
	_text(Vector2(501, 580), "↑↓ 选择一行     ←→ 切换     %s 出发" % ("A" if game.using_gamepad else "Enter"), 17, DIM)

func _draw_draft() -> void:
	var title := "首星强化"
	if game.rewards_at_gate:
		title = "选择一项觉醒" if game.awakening_at_gate else "星门强化"
	_text(Vector2(640, 91), title, 38, IVORY, 700, true)
	_text(Vector2(640, 127), "Lv.%d  →  Lv.%d" % [game.build.cards.size() + 1, game.build.cards.size() + 2], 22, GOLD, 700, true)
	for index in game.pending_cards.size():
		var id: String = game.pending_cards[index]
		var base := id.left(1)
		var info: Dictionary = Run.SKILLS[base]
		var rect := _card_rect(index)
		var focused: bool = index == focus_card
		_box(rect, Color("16273d"), GOLD if focused else EDGE, 3 if focused else 1)
		var corner := Rect2(rect.position + Vector2(16, 16), Vector2(47, 47))
		if base == "J":
			_box(corner, INK, info.color)
			_text(corner.get_center() + Vector2(0, 7), "J", 20, info.color, 47, true)
		else:
			_fit(art(base), corner)
		var result: String = {"V1": "拉得更远", "V2": "爆后追击", "V3": "命中得盾"}.get(id, Run.CARDS[id][0])
		_text(rect.position + Vector2(76, 51), result, 26, IVORY)
		var picture := Rect2(rect.position + Vector2(14, 77), Vector2(288, 190))
		draw_rect(picture, INK)
		if focused and preview:
			_fit(preview.get_texture(), picture)
			var mode := Rect2(picture.position + Vector2(8, 8), Vector2(72, 24))
			_box(mode, INK, EDGE)
			_text(mode.get_center() + Vector2(0, 5), "强化后" if preview.upgraded else "强化前", 14, IVORY, 72, true)
		else:
			var still: Texture2D = still_preview.still(id, game.build) if still_preview else null
			_fit(still if still else art(id), picture)
		draw_line(rect.position + Vector2(18, 284), rect.position + Vector2(298, 284), EDGE, 1)
		var subtitle: String = info.name + " · " + Run.CARDS[id][0] if result != Run.CARDS[id][0] else info.name
		_text(rect.position + Vector2(24, 321), subtitle, 19, info.color)
		_wrapped(rect.position + Vector2(24, 356), Run.CARDS[id][1], 268.0)
	var confirm := "A" if game.using_gamepad else "Enter"
	_text(Vector2(640, 626), "←  →     %s 确认" % confirm, 19, DIM, 540, true)

func _checkmark(rect: Rect2) -> void:
	var at := rect.position + Vector2(rect.size.x - 14, 14)
	draw_circle(at, 9, Color("88efd3"), true, -1, true)
	draw_polyline(PackedVector2Array([at + Vector2(-5, 0), at + Vector2(-1, 4), at + Vector2(5, -4)]), INK, 2.4, true)

func _option_rect(option_row: int, index: int) -> Rect2:
	if option_row == 0:
		return Rect2(500 + 142 * index, 172, 130, 110)
	if option_row == 1:
		return Rect2(500 + 178 * index, 321, 168, 60)
	return Rect2(500 + 234 * index, 447, 220, 60)

func _card_rect(index: int) -> Rect2:
	return Rect2(Vector2(144.0 + index * 338.0, 155.0), CARD_SIZE)

func selected_card_center() -> Vector2:
	return _card_rect(focus_card).get_center()

func _box(rect: Rect2, fill: Color, edge: Color, weight := 1) -> void:
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(weight)
	style.set_corner_radius_all(8)
	draw_style_box(style, rect)

func _fit(texture: Texture2D, rect: Rect2) -> void:
	if not texture:
		return
	var shape := texture.get_size()
	var fitted := shape * minf(rect.size.x / shape.x, rect.size.y / shape.y)
	draw_texture_rect(texture, Rect2(rect.get_center() - fitted / 2.0, fitted), false)

func _text(at: Vector2, value: String, point: int, color: Color, width := -1.0, centered := false) -> void:
	var baseline := at - (Vector2(width * 0.5, 0) if centered else Vector2.ZERO)
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT, width, point, color)

func _wrapped(at: Vector2, value: String, width: float) -> void:
	var paragraph := TextParagraph.new()
	paragraph.width = width
	paragraph.add_string(value, font, 17)
	paragraph.draw(get_canvas_item(), at + Vector2.UP * 20, DIM)
