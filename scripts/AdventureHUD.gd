extends Node2D

const Effects = preload("res://scripts/CombatEffects.gd")
const Moves = preload("res://scripts/Moves.gd")
const Run = preload("res://scripts/StarGateRun.gd")
const KEYBOARD := ["A", "D", "空格", "J", "L", "K"]
const GAMEPAD := ["←", "→", "A", "X", "Y", "B"]
const INK := Color("17204b")
const BLUE := Color("23386a")
const SKY := Color("85edff")
const GOLD := Color("ffdd52")
const CREAM := Color("fff9df")
const FLIGHT := 0.82

var game: Node2D
var stars: Array[Dictionary] = []
var rainbow_time := -INF
var font: Font = preload("res://assets/fonts/StarGateUI.otf")
var box := StyleBoxFlat.new()

func _box(rect: Rect2, fill: Color, edge: Color, radius: int, border := 2) -> void:
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(radius)
	box.set_border_width_all(border)
	draw_style_box(box, rect)

func _text(at: Vector2, value: String, size: int, color := Color.WHITE, stroke := 0) -> void:
	var start := (at + Vector2(-font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, size * 0.34)).round()
	if stroke > 0:
		draw_string_outline(font, start + Vector2(0, 3), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, stroke + 1, INK)
		draw_string_outline(font, start, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, stroke, INK)
	draw_string_outline(font, start, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 1, color)
	draw_string(font, start, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	var danger := warning_enemy()
	var ready := show_ready(danger)
	if ready and not game.paused and not game.finished:
		_ready_alert()
	_gauge(43, game.player.hp, Color("ff5a78"), "生命")
	_gauge(86, int(game.player.energy), Color("24dbfa"), "能量")
	_box(Rect2(493, 15, 294, 89), INK, SKY, 28, 3)
	_text(Vector2(640, 42), "新怪试招场" if game.trial else "第 %d 章    %s" % [game.stage_index + 1, game.stage_names()[game.stage_index]], 23, CREAM)
	for slot in game.enemies.size():
		var age: float = game.level_time - stars[slot].time if slot < stars.size() else -1.0
		var pop := 10.0 * sin(PI * clampf((age - FLIGHT) / 0.28, 0, 1))
		Effects.star(self, _star_target(slot), 20 + pop, age >= FLIGHT)
	if game.star_gate_enabled:
		_text(Vector2(151, 129), "%s   Lv.%d" % [Run.HEROES[game.build.hero].name, game.build.cards.size() + 1], 18, CREAM, 2)
		if game.battle.armor:
			_text(Vector2(151, 154), "背甲就绪", 16, GOLD, 2)
	if game.paused or game.finished:
		_menu()
		return
	_box(Rect2(1096, 22, 158, 48), INK, SKY, 20)
	_key(Vector2(1138, 45), "Start" if game.using_gamepad else "Esc", false, SKY)
	_text(Vector2(1204, 45), "暂停", 20)
	if game.player.combo > 1:
		var bounce := maxf(0, game.player.combo_time - 1.78) * 30
		_text(Vector2(1159, 122), "%d 连击" % game.player.combo, 36 + int(bounce), GOLD, 6)
	if game.combat_labels and game.last_action_time > 0 and game.finisher_time <= 0:
		_text(Vector2(1159, 174), game.last_action, 22, CREAM, 4)
	var hint := guide(danger)
	_controls(hint[0] if not ready else "")
	if danger.is_empty() and not ready and not game.gate_lit():
		_rhythm()
	if game.star_gate_enabled and danger.is_empty():
		_upgrade_feedback()
	var banner := smoothstep(0.0, 0.38, game.stage_banner_time) if danger.is_empty() else 0.0
	if banner > 0 and not ready and game.finisher_time <= 0:
		_title(game.stage_names()[game.stage_index] if game.star_gate_enabled else ["光之冒险", "点亮第二座星门", "最后一座星门"][game.stage_index], banner)
		if game.star_gate_enabled and not game.trial and game.stage_index > 0:
			_text(Vector2(640, 241), Run.CHAPTER_STORY[game.stage_index], 20, Color(CREAM, banner), 2)
	if game.finisher_time > 0:
		if game.combat_labels:
			_text(Vector2(640, 145), "天穹星陨" if game.meteor_wave < game.meteor_times.size() else "终星坠落！", 32, GOLD, 5)
	elif not ready and not hint[1].is_empty():
		_bubble(hint[1], 164.0 + banner * 116.0)
	for slot in stars.size():
		var age: float = game.level_time - stars[slot].time
		if age < FLIGHT:
			_fly_star(stars[slot].origin, _star_target(slot), age)

func _ready_alert() -> void:
	var age: float = Moves.READY_DURATION - game.ready_time
	var strength := smoothstep(0, 0.12, age) * smoothstep(0, 0.3, game.ready_time)
	if strength <= 0.01:
		return
	var center := Vector2(640, 163)
	_box(Rect2(center - Vector2(136, 25), Vector2(272, 50)), INK, GOLD, 24)
	Effects.star(self, center - Vector2(108, 0), 14 + strength * 3)
	_text(center + Vector2(13, 0), "%s 已就绪" % Run.SKILLS[game.build.ultimate].name, 21, GOLD)

func warning_enemy() -> Dictionary:
	var moves = game.enemy_moves
	if game.finisher_time == 0 and not moves.attacker.is_empty() and moves.phase == moves.Phase.ATTACK and not moves.hit:
		if moves.kind in ["wave", "gust", "charge", "return_charge"] and moves.threatens_player() and moves.hit_delay() >= 0:
			return moves.attacker
	for enemy in game.enemies:
		if game.is_warning(enemy):
			return enemy
	return {}

func show_ready(danger: Dictionary) -> bool:
	return danger.is_empty() and game.ready_time > 0 and not game.battle.ultimate_running() and not game.finisher_buffer and not game._all_enemies_defeated()

func _danger_hint(enemy: Dictionary, keys: Array) -> Array[String]:
	var special: bool = game.star_gate_enabled and enemy.sprite_id >= 5
	var threatened: bool = not special or game.enemy_moves.threatens_player()
	var delay: float = game.enemy_moves.hit_delay() if special else enemy.attack
	if game.battle.shield_layers > 0 and game.battle.shield_time > delay:
		return ["", "蜜晶护罩还剩 %d 层" % game.battle.shield_layers]
	if game.battle.temporary_shield > delay and threatened:
		return ["", "星壳能挡住这次攻击！"]
	if not game.player.on_floor or game.battle.dash_time > 0 or game.battle.beam_active:
		return ["", ""]
	if threatened and not game.used_shield and game.build.lesser == "S" and game.skill_cooldown <= 0 and game.player.hit_flash <= 0:
		return [keys[4], "按 %s，打开蜜晶护罩格挡！" % keys[4]]
	if special:
		match game.enemy_moves.kind:
			"inhale":
				return ["", "小心吸力，准备跳跃！"]
			"mirror":
				return ["", "镜板合起来了，绕到背后！"]
		if not threatened:
			return ["", "站在预警线外！"]
		if game.enemy_moves.kind not in ["wave", "gust", "charge", "return_charge"]:
			return ["", "看地上的预警，走出落点！"]
		if delay > 0.46:
			return ["", "看准时机，准备跳跃！"]
	elif enemy.attack > 0.55:
		return ["", "怪兽抬手了，准备跳跃！"]
	return [keys[2], "按 %s，跳起来躲开！" % keys[2]]

func guide(danger := warning_enemy()) -> Array[String]:
	var keys := GAMEPAD if game.using_gamepad else KEYBOARD
	if not danger.is_empty():
		return _danger_hint(danger, keys)
	if game.finisher_time > 0 or game.battle.beam_active or game.battle.dash_time > 0 or game.battle.dash_return_pending or game.finisher_buffer:
		return ["", ""]
	var gap := INF
	var target: Dictionary = {}
	var skill := ""
	var teach: bool = game.stage_index == 2 or game.unused_upgrades.has(game.build.lesser)
	for enemy in game.enemies:
		if not game.targetable(enemy):
			continue
		var distance: float = enemy.pos.x - game.player.pos.x
		if absf(distance) < absf(gap):
			gap = distance
			target = enemy
		if teach and game.skill_cooldown <= 0 and game.player.on_floor and game.move < 0:
			var option: String = game.battle.lesser_hint(enemy)
			if skill.is_empty() or option == "远吸":
				skill = option
	if target.is_empty():
		if game.star_gate_enabled:
			if not game.trial and game.gate_available():
				return ["", "按 %s 进入星门" % ("A" if game.using_gamepad else "Enter")]
			return ["", ""]
		return [keys[1], "集齐啦！向右跑进星门！"]
	if game.stage_index == 0 and game.stage_banner_time > 0.38 and gap > 480:
		return [keys[1], "按住 %s 向右跑，收集蓝水晶！" % keys[1]]
	if not skill.is_empty():
		if skill == "终点爆开":
			return [keys[4], "按 %s 穿行，终点爆开！" % keys[4]]
		if skill == "远吸":
			return [keys[4], "按 %s 远吸，拉住外圈的怪兽！" % keys[4]]
		return [keys[4], "按 %s 释放%s！" % [keys[4], skill]]
	if game.battle.shield_layers > 0:
		return ["", ""]
	if game.move >= 0 or not game.player.on_floor or not game.attack_buffer.is_empty() or game.battle.spikes_active:
		return ["", ""]
	if game.level_time - rainbow_time < 1.25:
		return ["", "拿到彩虹水晶！能量满啦！"]
	var direction: String = keys[0] if gap < 0 else keys[1]
	if gap * game.player.facing < 0:
		return [direction, "按 %s 转身！" % direction]
	if gap > 180:
		for pickup in game.pickups:
			var ahead: float = pickup.pos.x - game.player.pos.x
			if pickup.has("rainbow") and ahead >= -70 and ahead <= 225:
				if ahead > 100 and game.player.vel.x < 100:
					return [keys[1], "靠近彩虹水晶，再跳起来！"]
				return [keys[2], "按 %s，跳起来拿彩虹水晶！" % keys[2]]
	if game.attack_gap <= Moves.CHAIN_FRAMES and game.player.attack_step >= 0:
		return ["", ""]
	if game.opening_hits(target, Moves.STRAIGHT):
		return [keys[3], "按住 %s 连击！" % keys[3]]
	if game.opening_hits(target, Moves.DASH):
		return [direction, "按住 %s 再按 %s 突进！" % ["←" if gap < 0 else "→", keys[3]]]
	if game.player.energy >= 100 and game.meteor_visible(target.pos.x) and not game.battle.ultimate_running() and not teach and game.ready_time <= 0:
		return [keys[5], "按 %s 释放%s！" % [keys[5], Run.SKILLS[game.build.ultimate].name]]
	return [direction, "按住 %s 靠近怪兽！" % direction]

func _gauge(height: int, value: int, tint: Color, label: String) -> void:
	_box(Rect2(24, height - 20, 320, 42), INK, Color("6992c8"), 20)
	_text(Vector2(90, height), label, 18)
	_box(Rect2(122, height - 10, 160, 21), Color("0a1434"), BLUE, 10)
	if value > 0:
		var width := maxf(4, value * 1.56)
		_box(Rect2(124, height - 8, width, 17), tint, tint, 8, 0)
		if width > 10:
			draw_line(Vector2(129, height - 4), Vector2(119 + width, height - 4), tint.lightened(0.55), 3, true)
	_text(Vector2(310, height), str(value), 19, GOLD if label == "能量" and value == 100 else Color.WHITE)
	var center := Vector2(49, height)
	if label == "生命":
		for side in [-1, 1]:
			draw_circle(center + Vector2(side * 6, -4), 8.5, tint, true, -1, true)
		draw_colored_polygon(PackedVector2Array([center + Vector2(-13, 0), center + Vector2(13, 0), center + Vector2(0, 14)]), tint)
		draw_circle(center + Vector2(-8, -7), 2.5, Color("ffcdd9"), true, -1, true)
	else:
		var bolt := PackedVector2Array([Vector2(-2,-14), Vector2(10,-14), Vector2(3,-3), Vector2(11,-3), Vector2(-6,15), Vector2(-2,3), Vector2(-11,3)])
		draw_colored_polygon(Transform2D(0, center) * bolt, GOLD)

func _key(at: Vector2, key: String, down: bool, color: Color) -> void:
	var width := 36 if key.length() == 1 else (72 if key.length() > 3 else 56)
	var rect := Rect2(at - Vector2(width * 0.5, 16), Vector2(width, 32))
	_box(Rect2(rect.position + Vector2.DOWN * 4, rect.size), color.darkened(0.4), INK, 9, 1)
	if down:
		rect.position.y += 4
	_box(rect, color, color.lightened(0.45), 9)
	_text(rect.get_center(), key, 19, INK)

func _controls(focus: String) -> void:
	var compact: bool = game.star_gate_enabled and ((game.moved and game.jumped and game.attacked) or game.stage_index > 0 or game.gate_lit())
	_box(Rect2(683 if compact else 99, 634, 498 if compact else 1082, 70), INK, Color("669ada"), 30, 3)
	var keys := GAMEPAD if game.using_gamepad else KEYBOARD
	var positions := [144, 187, 362, 540, 742, 961]
	var titles := ["", "移动", "跳跃", "普攻", Run.SKILLS[game.build.lesser].name, Run.SKILLS[game.build.ultimate].name]
	var actions := ["move_left", "move_right", "jump", "attack", "skill", "finisher"]
	for index in range(4 if compact else 0, keys.size()):
		var key: String = keys[index]
		var ready: bool = (index != 5 or (game.player.energy >= 100 and not game.battle.ultimate_running())) and (index != 4 or game.skill_cooldown <= 0)
		var selected: bool = key == focus and game.finisher_time <= 0
		var color := GOLD if selected else (SKY if ready else Color("8b9fc3"))
		var at := Vector2(positions[index], 668)
		if selected:
			draw_texture_rect(Effects.LIGHT, Rect2(at - Vector2(55, 33), Vector2(110, 66)), false, Color(GOLD, 0.54 + 0.24 * sin(game.level_time * 9)))
		_key(at, key, Input.is_action_pressed(actions[index]), color)
		if index == 0:
			continue
		var label: String = titles[index]
		if index == 5:
			label = titles[5] if ready else ("剩 %d 发" % game.battle.ammo_left() if game.battle.ammo_left() > 0 else "能量 %d / 100" % int(game.player.energy))
			if game.battle.merged_satellite:
				label = "合星追击"
		elif index == 4 and game.battle.shield_layers > 0:
			label = "护罩 %d 层" % game.battle.shield_layers
		elif index == 4 and ready and not game.player.on_floor:
			label = "落地释放"
		elif index == 4 and not ready:
			label = "%.1f 秒" % (ceilf(game.skill_cooldown * 10.0) / 10.0)
			var progress: float = 1.0 - game.skill_cooldown / game.lesser_cooldown()
			draw_line(at + Vector2(36, 20), at + Vector2(36 + progress * 86, 20), SKY, 3, true)
		_text(at + Vector2([0, 63, 74, 64, 79, 97][index], 0), label, 21, color if selected or not ready else Color.WHITE)
		if game.star_gate_enabled and index in [4, 5]:
			var id: String = game.build.lesser if index == 4 else game.build.ultimate
			draw_texture_rect(game.build.icon(id), Rect2(at + Vector2(-15, -61), Vector2(30, 30)), false)

func rhythm_label() -> String:
	if game.attack_gap > Moves.CHAIN_FRAMES or not game.attack_buffer.is_empty() or Input.is_action_pressed("attack"):
		return ""
	if game.player.attack_step not in [Moves.STRAIGHT, Moves.DASH, Moves.HOOK] or not game.player.on_floor:
		return ""
	if game.attack_gap < Moves.DELAY_FRAMES:
		return "快接"
	return "回旋" if game.player.attack_step == Moves.HOOK else "连拳"

func _rhythm() -> void:
	var label := rhythm_label()
	if label.is_empty() or (not game.enemy_moves.attacker.is_empty() and game.enemy_moves.phase != game.enemy_moves.Phase.RECOVERY):
		return
	var at: Vector2 = game.screen_at(game.player.pos) + Vector2(0, 32)
	at.x = clampf(at.x, 69, 1211)
	var gap: int = game.attack_gap
	var quick := gap < Moves.DELAY_FRAMES
	_box(Rect2(at - Vector2(62, 17), Vector2(124, 41)), INK, SKY if quick else GOLD, 12, 1)
	_text(at + Vector2(0, -2), ("X  " if game.using_gamepad else "J  ") + label, 17, SKY if quick else GOLD)
	for i in 2:
		var start := at + Vector2(-50 + 45 * i, 14)
		draw_line(start, start + Vector2(40 if i == 0 else 55, 0), SKY if i == 0 else GOLD, 3, true)
	var point := at + Vector2(-50 + gap * 100.0 / Moves.CHAIN_FRAMES, 14)
	draw_circle(point, 4, Color.WHITE, true, -1, true)

func _upgrade_feedback() -> void:
	if game.upgrade_animation > 0.0:
		var id: String = game.upgrade_category
		var elapsed: float = 1.0 - game.upgrade_animation / 0.76
		var target := Vector2(_upgrade_key_x(id), 622)
		var control := Vector2(game.upgrade_origin.x, 640.0)
		var at: Vector2 = game.upgrade_origin.bezier_interpolate(control, target, target, elapsed)
		var size := lerpf(38.0, 18.0, elapsed)
		var tint: Color = Run.SKILLS[id].color
		Effects.glow(self, at, Vector2.ONE * size, tint)
		if id == "J":
			Effects.star(self, at, size * 0.36)
		else:
			draw_texture_rect(game.build.icon(id), Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size), false)
	if game.first_use_animation > 0.0:
		var id: String = game.used_upgrade_category
		var at := Vector2(_upgrade_key_x(id), 622)
		var opacity := sin(PI * game.first_use_animation / 0.76)
		Effects.glow(self, at, Vector2.ONE * 50, Color(Run.SKILLS[id].color, opacity))
		if id != "J":
			draw_texture_rect(game.build.icon(id), Rect2(at - Vector2.ONE * 19, Vector2.ONE * 38), false, Color(Color.WHITE, opacity))

func _upgrade_key_x(category: String) -> float:
	if category == "J":
		return 540.0
	return 742.0 if category == game.build.lesser else 961.0

func _star_target(slot: int) -> Vector2:
	return Vector2(556 + slot * 56, 78)

func _fly_star(start: Vector2, target: Vector2, age: float) -> void:
	var progress := smoothstep(0.14, FLIGHT, age)
	var control := Vector2(start.x, target.y)
	for index in 7:
		var tail := maxf(0, progress - index * 0.032)
		draw_circle(start.bezier_interpolate(control, target, target, tail), 11 - index, Color(GOLD, 0.65 - index * 0.09), true, -1, true)
	var position_now := start.bezier_interpolate(control, target, target, progress)
	draw_texture_rect(Effects.LIGHT, Rect2(position_now - Vector2.ONE * 82, Vector2.ONE * 164), false, GOLD)
	Effects.star(self, position_now, 20 + 20 * sin(PI * age / FLIGHT))
	var burst := clampf(age / 0.54, 0, 1)
	for index in 14:
		var ray := Vector2.from_angle(index * TAU / 14)
		var tint: Color = [GOLD, SKY, Color("ff87b6"), CREAM][index % 4]
		var point := start + ray * (40 + burst * (80 + index % 3 * 22)) + Vector2.DOWN * 60 * burst * burst
		Effects.flare(self, point, ray * 14, 4, Color(tint, 1 - burst))

func _title(title: String, scale_factor: float) -> void:
	var size := 66 if title.length() == 4 else 48
	var half := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	draw_set_transform(Vector2(640, 185), -0.035, Vector2.ONE * scale_factor)
	for side in [-1, 1]:
		for feather in 3:
			var start := Vector2(side * (half + 15), -19 + feather * 16)
			var end := start + Vector2(side * (68 - feather * 14), -15 + feather * 4)
			var wing := PackedVector2Array([start, end, end + Vector2(-side * 14, 16), start + Vector2(0, 12), start])
			draw_polyline(wing, INK, 7, true)
			draw_colored_polygon(wing.slice(0, 4), CREAM if feather < 2 else SKY)
		Effects.star(self, Vector2(side * (half + 92), -34), 15 + 3 * sin(game.level_time * 3))
	_text(Vector2(0, 6), title, size, Color("ef813d"), 10)
	_text(Vector2.ZERO, title, size, GOLD, 7)
	draw_set_transform(Vector2.ZERO)

func _buddy(at: Vector2) -> void:
	var center := at + Vector2.UP * sin(game.level_time * 3.2) * 4
	Effects.star(self, center, 46)
	for side in [-1, 1]:
		var eye := center + Vector2(side * 9, -2)
		draw_circle(eye + Vector2(side * 6, 8), 3.8, Color("ff9370"), true, -1, true)
		if fmod(game.level_time, 3.8) < 0.15:
			draw_line(eye - Vector2(3, 0), eye + Vector2(3, 0), INK, 3, true)
		else:
			draw_circle(eye, 4, INK, true, -1, true)
			draw_circle(eye - Vector2(1, 1), 1.4, Color.WHITE, true, -1, true)
	draw_arc(center + Vector2(0, 3), 5, 0.22, PI - 0.22, 12, INK, 2.5, true)

func _bubble(message: String, height: float) -> void:
	var width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 88
	var left := 660.0 - width * 0.5
	_box(Rect2(left, height - 25, width, 60), INK, INK, 29)
	_box(Rect2(left, height - 30, width, 60), CREAM, INK, 29, 4)
	_text(Vector2(682, height), message, 24, INK)
	_buddy(Vector2(left + 6, height))

func _menu() -> void:
	var star_gate_victory: bool = game.star_gate_enabled and not game.trial and game.finished and game.player.hp > 0
	draw_rect(Rect2(Vector2.ZERO, game.VIEW_SIZE), Color("0a1231", 0.43 if star_gate_victory else 0.73))
	if star_gate_victory:
		_draw_star_chart()
		return
	if game.finished and game.player.hp > 0:
		for index in 70:
			var point := Vector2(fmod(index * 373.0, 1280), fmod(index * 97 + game.level_time * (60 + index % 5 * 10), 750))
			var tint: Color = [GOLD, Color("ff86aa"), SKY, Color("98ffb6")][index % 4]
			draw_line(point, point + Vector2.from_angle(index + game.level_time * 3) * 12, tint, 6, true)
		var stars_found: int = 2 if game.trial else 12
		for index in stars_found:
			Effects.star(self, Vector2(640 + (index - (stars_found - 1) * 0.5) * 40, 132 + 5 * sin(game.level_time * 3 + index)), 20)
	else:
		_buddy(Vector2(640, 139))
	if not game.finished:
		var keys := GAMEPAD if game.using_gamepad else KEYBOARD
		_text(Vector2(640, 77), "%s %s 移动    %s 跳跃    %s 普攻    %s 小绝招    %s 必杀技" % keys, 20, CREAM, 3)
	var title := "休息一下"
	var normal := "X" if game.using_gamepad else "J"
	var note := "%s · 停 · %s  流星连拳      %s %s · 停 · %s  星环回旋" % [normal, normal, normal, normal, normal]
	if game.finished:
		title = ("试招完成！" if game.trial else "找回了 %d 颗星星！" % (game.stage_names().size() * 4)) if game.player.hp > 0 else "再试一次吧！"
		note = "最高连击 %d 次    你是星光小英雄！" % game.max_combo if game.player.hp > 0 else "恢复全部生命，从第 %d 关再出发！" % (game.stage_index + 1)
	_text(Vector2(640, 219), title, 44, GOLD, 6)
	_text(Vector2(640, 272), note, 21, CREAM, 3)
	var controls := "↑↓ 选择    ←→ 音量    %s 确认" % ("A" if game.using_gamepad else "回车")
	if not game.finished:
		controls += "    B / Start 继续" if game.using_gamepad else "    Esc 继续"
	_text(Vector2(640, 674), controls, 20, CREAM, 3)

func _draw_star_chart() -> void:
	_box(Rect2(99, 48, 1082, 314), Color(INK, 0.94), SKY, 22)
	_text(Vector2(640, 87), "九座星门合奏 · 36 颗星星", 37, GOLD, 3)
	var acts := ["第一幕", "第二幕", "第三幕"]
	for act in 3:
		_text(Vector2(274 + act * 366, 131), acts[act], 19, SKY)
	for chapter in 9:
		var x: float = 152.0 + chapter * 122.0
		if chapter > 0:
			draw_line(Vector2(x - 122, 177), Vector2(x, 177), Color(SKY, 0.45), 2, true)
		for slot in 4:
			var at := Vector2(x + (slot - 1.5) * 21, 177 + sin(game.level_time * 4.5 + chapter + slot * 0.2) * 4)
			Effects.star(self, at, 8)
	var title: String = "%s  Lv.%d     最高连击 %d 次" % [Run.HEROES[game.build.hero].name, game.build.cards.size() + 1, game.max_combo]
	_text(Vector2(640, 221), title, 22, CREAM)
	for index in game.build.cards.size():
		var id: String = game.build.cards[index]
		var category := id.left(1)
		var rect := Rect2(117 + index * 117, 254, 109, 84)
		var tint: Color = Run.SKILLS[category].color
		_box(rect, Color("213554"), GOLD if id.ends_with("X") else Color(tint, 0.65), 9, 2)
		var icon_rect := Rect2(rect.get_center().x - 16, rect.position.y + 8, 32, 32)
		if category == "J":
			Effects.star(self, icon_rect.get_center(), 11)
		else:
			draw_texture_rect(game.build.icon(category), icon_rect, false)
		_text(Vector2(rect.get_center().x, 312), Run.CARDS[id][0], 16, CREAM)
	_buddy(Vector2(640, 393))
	_text(Vector2(640, 674), "%s 再玩一次" % ("A" if game.using_gamepad else "Enter"), 20, CREAM, 3)
