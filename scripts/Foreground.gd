extends Node2D

const Effects = preload("res://scripts/CombatEffects.gd")
const Moves = preload("res://scripts/Moves.gd")
var game: Node2D

func _draw() -> void:
	if not is_instance_valid(game):
		return
	draw_set_transform(game.screen_at(Vector2.ZERO), 0.0, Vector2.ONE * game.zoom)
	if game.finisher_time > 0.0:
		_meteor_storm()
	elif game.move == Moves.ORBIT:
		_orbit()
	elif game.move == Moves.VORTEX and game.move_frame < game.move_contact():
		var windup: float = float(game.move_frame) / game.move_contact()
		var core: Vector2 = game.player.pos + game.fighters.hero.screen_point(game.fighters.hero.core, game.player.facing)
		for side in [-1, 1]:
			var tint := Color("5bfaff" if side < 0 else "ff78ff", smoothstep(0, 0.2, windup))
			var size := Vector2(game.vortex_radius() * (1.0 - windup * 0.87), 57 - windup * 38)
			_sweep(core, size, side * 0.23, side * windup * 8, 3.4, Color(tint, tint.a * 0.6))
		Effects.glow(self, core, Vector2.ONE * (12 + 24 * windup), Color("fa80ff", windup * 0.45))
		if game.build.has("V1"):
			for dash in 30:
				draw_arc(game.player.pos, Moves.VORTEX_RANGE, PI + PI * dash / 30.0, PI + PI * (dash + 0.45) / 30.0, 3, Color("d0c4f5", 0.45), 2.0, true)
	game.effects.render(self)
	if game.star_gate_enabled:
		game.battle.draw_world(self)
		if game.finisher_time <= 0.0:
			game.enemy_moves.draw_world(self)
	for enemy in game.enemies:
		if game.targetable(enemy) and not game.preview_only:
			_enemy_status(enemy)
	if game.combat_labels:
		for number in game.float_texts:
			draw_string_outline(ThemeDB.fallback_font, number.pos, number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 5, Color(0.13, 0.07, 0.06, number.life * 2.0))
			draw_string(ThemeDB.fallback_font, number.pos, number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(number.color, minf(1.0, number.life * 3.2)))

func _orbit() -> void:
	var phase := clampf((game.move_frame - 4.0) / 14.0, 0, 1)
	if phase <= 0 or phase >= 1:
		return
	var alpha := sin(phase * PI)
	var radius: float = Moves.ORBIT_RANGE * smoothstep(0, 0.36, phase)
	var center: Vector2 = game.player.pos + Vector2.UP * 104
	for side in [-1, 1]:
		var tint := Color("18ffca" if side < 0 else "bc62ff", alpha)
		var size: Vector2 = Vector2(radius * game.player.facing, 34) * side
		_sweep(center, size, side * game.player.facing * 0.22, phase * TAU * 1.3 + 2.75, 4.1, tint)

func _sweep(center: Vector2, size: Vector2, tilt: float, head: float, span: float, color: Color) -> void:
	var path := PackedVector2Array()
	var rim := PackedVector2Array()
	var colors := PackedColorArray()
	var whites := PackedColorArray()
	for index in 41:
		var weight := index / 40.0
		var angle := head - span * (1.0 - weight)
		var point := (Vector2.from_angle(angle) * size).rotated(tilt)
		path.append(center + point)
		rim.append(center + point * 1.1)
		var opacity := color.a * weight
		if game.move == Moves.VORTEX:
			opacity *= smoothstep(22, 68, absf(point.x))
		colors.append(Color(color, opacity))
		whites.append(Color(Color.WHITE, opacity * weight))
	draw_polyline_colors(path, colors, 5.0, true)
	draw_polyline_colors(path, whites, 2.0, true)
	draw_polyline_colors(rim, colors, 1.7, true)
	if game.move == Moves.VORTEX:
		return
	Effects.glow(self, path[-1], Vector2.ONE * 43, color)
	Effects.flare(self, path[-1], Vector2(34, 0), 4.0, Color(Color.WHITE, color.a))
	Effects.flare(self, path[-1], Vector2(0, 20), 3.0, Color(Color.WHITE, color.a))

func _enemy_status(enemy: Dictionary) -> void:
	var center: Vector2 = enemy.pos + Vector2(0, -184 if enemy.heavy else -175)
	var bar := Rect2(center - Vector2(33, 2), Vector2(66, 5))
	draw_rect(bar.grow(2), Color("#152231"))
	draw_rect(bar, Color("#50323d"))
	bar.size.x *= float(enemy.hp) / enemy.max_hp
	draw_rect(bar, Color("#ff826d"))
	if game.is_warning(enemy):
		var phase: float = game.enemy_moves.warning(enemy) if enemy.sprite_id >= 5 else 1.0 - enemy.attack / enemy.tell_time
		center.y -= 24
		draw_circle(center, 17, Color("#301e41"), true, -1, true)
		draw_circle(center, 14, Color("#ff6652"), true, -1, true)
		draw_arc(center, 17, -PI * 0.5, -PI * 0.5 + phase * TAU, 30, Color("#ffdf58"), 3, true)
		draw_string(ThemeDB.fallback_font, center + Vector2(-4, 8), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

func _meteor_storm() -> void:
	var elapsed: float = game.meteor_duration - game.finisher_time
	var wave: int = game.meteor_wave
	if wave >= game.meteor_times.size():
		return
	var final: bool = wave == game.meteor_times.size() - 1
	var remaining: float = game.meteor_times[wave] - elapsed
	var progress := clampf(1.0 - remaining / (0.45 if final else 0.28), 0.0, 1.0)
	for i in game.meteor_marks.size():
		var mark: Dictionary = game.meteor_marks[i]
		var alive: bool = mark.enemy != null and game.targetable(mark.enemy)
		var alpha := smoothstep(0, 0.12, elapsed - i * 0.045) if alive else 0.0
		var target: Vector2 = mark.at if alive else Vector2(mark.at.x, game.GROUND_Y)
		var radius := (87.0 if final else 55.0) * (1.4 - progress * 0.66)
		for index in 4:
			var angle := index * PI * 0.5 + elapsed * 3.6
			var ray := Vector2.from_angle(angle)
			draw_arc(target, radius, angle - 0.54, angle + 0.54, 18, Color("ffcb60", alpha), 3.0, true)
			Effects.shard(self, target + ray * (radius - 8), ray * 29, 4, Color("fff3a6", alpha))
		var floor_mark := Vector2(target.x, game.GROUND_Y)
		var size := Vector2(radius * 1.55, radius * 0.26)
		draw_texture_rect(Effects.RING, Rect2(floor_mark - size, size * 2), false, Color("ff982b", alpha))
		if progress > 0:
			var slope := 0.0 if final else (0.48 if wave % 2 == 0 else -0.48)
			var direction := Vector2(slope, -1).normalized()
			var head := target + direction * (1.0 - progress * progress) * 570.0
			_fireball(head, direction, 51.0 if final else 23.0, elapsed)

func _fireball(head: Vector2, direction: Vector2, radius: float, elapsed: float) -> void:
	var normal := direction.orthogonal()
	Effects.glow(self, head, Vector2.ONE * radius * 3.0, Color("ff5110", 0.94))
	for index in 11:
		var lane := (index - 5) / 5.0
		var tip := head + normal * lane * radius * 0.86
		var length := radius * (7.6 - absf(lane) * 4.8 + sin(index * 2.17 + elapsed * 41))
		var reach := direction * length + normal * lane * radius * 0.52
		Effects.shard(self, tip, reach, radius * 0.38, Color("ff4319", 0.82))
		Effects.shard(self, tip, reach * 0.78, radius * 0.18, Color("ffd12f"))
		if index % 2 == 0:
			Effects.shard(self, tip, reach * 0.66, radius * 0.065, Color("fffad8"))
	draw_circle(head, radius, Color("ff6018"), true, -1, true)
	draw_circle(head, radius * 0.87, Color("ffce43"), true, -1, true)
	draw_circle(head, radius * 0.72, Color("fff8ce"), true, -1, true)
	for index in 7:
		var ray := Vector2.from_angle(TAU * index / 7 + elapsed * 9)
		Effects.shard(self, head + ray * radius * 0.26, ray * radius * 0.92, radius * 0.21, Color("ff8625"))
	Effects.flare(self, head, normal * radius * 2.6, radius * 0.17, Color.WHITE)
	Effects.glow(self, head, Vector2.ONE * radius, Color.WHITE)

