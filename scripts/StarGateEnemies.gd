extends RefCounted

const Effects = preload("res://scripts/CombatEffects.gd")
const START_RANGE := [275.0, 330.0, 325.0, 410.0, 390.0, 350.0, 165.0, 400.0, 390.0, 340.0, 215.0, 410.0]
const ATTACKS := [
	["pounce"], ["inhale", "gust"], ["dive"], ["wave"], ["lightning"], ["slam", "wave"],
	["mirror"], ["burrow"], ["bubble", "second_bubble"], ["charge", "return_charge"],
	["palm", "replay"], ["wave", "lightning"],
]
const DURATION := {
	"pounce": 0.38, "inhale": 0.36, "gust": 0.48, "dive": 0.31, "wave": 0.68,
	"lightning": 0.21, "slam": 0.21, "mirror": 0.27, "burrow": 0.28, "bubble": 0.28,
	"second_bubble": 0.28, "charge": 0.43, "return_charge": 0.43, "palm": 0.23, "replay": 0.21,
}
const RADIUS := {"pounce": 87.0, "lightning": 43.0, "slam": 129.0, "burrow": 82.0,
	"bubble": 92.0, "second_bubble": 66.0, "palm": 97.0, "replay": 97.0}
const MELEE_TELL := 0.55
const DANGER := Color("ff805e")
enum Phase {WARNING, ATTACK, RECOVERY}

var game: Node2D
var attacker: Dictionary = {}
var melee: Dictionary = {}
var first_tell := false
var next_melee := 0.0
var sequence: Array = []
var beat := 0
var kind := ""
var phase := Phase.RECOVERY
var elapsed := 0.0
var warning_time := 0.82
var origin := Vector2.ZERO
var direction := 1.0
var target := 0.0
var remembered := 0.0
var hit := false

func _init(owner: Node2D) -> void:
	game = owner

func reset_chapter() -> void:
	attacker = {}
	melee = {}
	first_tell = game.star_gate_enabled and game.stage_index == 0 and not game.trial
	next_melee = 0.0
	var staged: bool = game.star_gate_enabled and not game.preview_only and not game.trial and (game.stage_index == 0 or game.stage_index >= 3)
	for index in game.enemies.size():
		var enemy: Dictionary = game.enemies[index]
		enemy.tell_time = MELEE_TELL
		enemy.strike_pose = 0.0
		enemy.attack_wait = 0.28 + index * 0.13
		enemy.active = not staged or index == 0

func melee_range(enemy: Dictionary) -> float:
	return 100.0 if enemy.heavy else 87.0

func cancel_melee(enemy: Dictionary) -> void:
	if is_same(melee, enemy):
		melee = {}
		enemy.attack = 1.0
		enemy.tell_time = MELEE_TELL

func end_melee(enemy: Dictionary) -> void:
	cancel_melee(enemy)
	enemy.attack = 1.82
	enemy.strike_pose = 0.13
	next_melee = game.level_time + 0.60

func advance_melee(enemy: Dictionary, delta: float) -> void:
	if not game.star_gate_enabled or is_same(enemy, melee):
		enemy.attack -= delta
		return
	if enemy.attack - delta > MELEE_TELL + 0.00001:
		enemy.attack -= delta
		return
	if not melee.is_empty() or (not attacker.is_empty() and phase != Phase.RECOVERY) or game.level_time + MELEE_TELL + 0.00001 < next_melee:
		return
	melee = enemy
	enemy.tell_time = 0.85 if first_tell else MELEE_TELL
	first_tell = false
	enemy.attack = enemy.tell_time

func begin_tick() -> void:
	if not melee.is_empty() and (melee.dead or melee.stun > 0 or melee.freeze > 0 or absf(melee.pos.x - game.player.pos.x) > melee_range(melee)):
		cancel_melee(melee)
	if not game.trial and (game.stage_index == 0 or game.stage_index >= 3):
		if game.enemies[0].dead and (game.stage_index >= 3 or game.build.first_claimed):
			game.enemies[1].active = true
			game.enemies[2].active = true
		if game.enemies[1].dead and game.enemies[2].dead:
			game.enemies[3].active = true
	if not attacker.is_empty() and (attacker.dead or attacker.freeze > 0.0
			or (attacker.stun > 0.0 and phase != Phase.RECOVERY and not guarding(attacker))):
		_finish()

func step(enemy: Dictionary, delta: float) -> bool:
	if not is_same(enemy, attacker):
		if enemy.stun > 0.0 or enemy.pos.y < game.GROUND_Y - 1.0:
			return false
		enemy.attack_wait = maxf(0.0, enemy.attack_wait - delta)
		if not melee.is_empty() or not attacker.is_empty() or enemy.attack_wait > 0.0 or absf(enemy.pos.x - game.player.pos.x) > START_RANGE[enemy.sprite_id - 5]:
			return false
		attacker = enemy
		sequence = ATTACKS[enemy.sprite_id - 5].duplicate()
		if enemy.hp * 2 <= enemy.max_hp:
			if enemy.sprite_id == 10:
				sequence.reverse()
			elif enemy.sprite_id == 16:
				sequence.append("replay")
		beat = 0
		_start_beat()
		return true

	var before := elapsed
	elapsed += delta
	match phase:
		Phase.WARNING:
			if kind == "dive":
				enemy.pos.y = origin.y - 135.0 * smoothstep(0.0, warning_time, elapsed)
			if elapsed >= warning_time:
				elapsed = 0.0
				phase = Phase.ATTACK
				if kind == "burrow":
					enemy.pos.x = target
		Phase.ATTACK:
			var length: float = DURATION[kind]
			_perform(clampf(before / length, 0.0, 1.0), clampf(elapsed / length, 0.0, 1.0), delta)
			if elapsed + 0.00001 >= length:
				if kind in ["pounce", "dive", "charge", "return_charge", "mirror", "burrow"] and game.player.on_floor:
					game.separate_enemy(enemy, direction)
				beat += 1
				if beat < sequence.size() and not enemy.dead:
					_start_beat()
				else:
					elapsed = 0.0
					phase = Phase.RECOVERY
		Phase.RECOVERY:
			var length := 1.5 if enemy.sprite_id == 16 else (1.0 if enemy.sprite_id == 12 else 0.72)
			if elapsed >= length:
				_finish()
			return enemy.stun <= 0.0
	return true

func _start_beat() -> void:
	kind = sequence[beat]
	phase = Phase.WARNING
	elapsed = 0.0
	warning_time = 0.85 if beat == 0 else (0.67 if kind == "replay" and attacker.sprite_id == 15 else 0.59)
	hit = false
	origin = Vector2(attacker.pos.x, game.GROUND_Y)
	direction = 1.0 if game.player.pos.x >= origin.x else -1.0
	attacker.vel = Vector2.ZERO
	target = clampf(game.player.pos.x, 120.0, game.WORLD_END)
	match kind:
		"charge":
			remembered = origin.x
			target = clampf(origin.x + direction * 365.0, 100.0, game.WORLD_END + 18.0)
			if absf(target - origin.x) < 130.0:
				direction = -direction
				target = clampf(origin.x + direction * 365.0, 100.0, game.WORLD_END + 18.0)
		"return_charge":
			target = remembered
			direction = signf(target - origin.x)
		"mirror":
			target = clampf(origin.x + direction * 92.0, 100.0, game.WORLD_END + 18.0)
		"bubble":
			var offset := direction * 240.0
			remembered = target + offset if target + offset <= game.WORLD_END and target + offset >= 120.0 else target - offset
		"second_bubble", "replay":
			target = remembered
		"palm":
			target = clampf(target, origin.x - 160.0, origin.x + 160.0)
			remembered = target
		"lightning":
			remembered = target
		"slam":
			target = origin.x
	attacker.facing = direction

func _perform(before: float, progress: float, delta: float) -> void:
	var feet: Vector2 = game.player.pos
	var low: bool = feet.y >= game.GROUND_Y - 68.0
	match kind:
		"pounce":
			attacker.pos = Vector2(lerpf(origin.x, target, progress), origin.y - sin(progress * PI) * 142.0)
			if progress >= 0.999:
				_hit(low and absf(feet.x - target) <= RADIUS[kind])
		"dive":
			attacker.pos = Vector2(lerpf(origin.x, target, progress), origin.y - (1.0 - progress) * 135.0)
			_hit(absf(feet.y - attacker.pos.y) <= 85.0 and absf(feet.x - attacker.pos.x) <= 65.0)
		"charge", "return_charge", "mirror":
			attacker.pos.x = lerpf(origin.x, target, progress)
			var last := lerpf(origin.x, target, before)
			_hit(low and feet.x >= minf(last, attacker.pos.x) - 60.0 and feet.x <= maxf(last, attacker.pos.x) + 60.0)
		"inhale":
			var space := (feet.x - origin.x) * direction
			if low and space >= 36.0 and space <= 330.0:
				game._move_player(Vector2(-direction * 240.0 * delta, 0.0))
		"wave", "gust":
			var space := absf(feet.x - origin.x) if _two_sides() else (feet.x - origin.x) * direction
			_hit(low and space >= maxf(0.0, before * _wave_reach() - 32.0) and space <= progress * _wave_reach() + 38.0)
		_:
			if before == 0.0:
				_hit((low or kind == "lightning") and absf(feet.x - target) <= RADIUS[kind])

func _hit(in_range: bool) -> void:
	if in_range and not hit:
		hit = true
		game._receive_hit(attacker, 12 if attacker.sprite_id in [10, 16] else 8)

func _two_sides() -> bool:
	return kind == "wave" and attacker.sprite_id == 10

func _wave_reach() -> float:
	return 340.0 if kind == "gust" else 414.0

func _finish() -> void:
	attacker.attack_wait = 0.62
	attacker = {}

func hit_delay() -> float:
	var wait := maxf(0, warning_time - elapsed) if phase == Phase.WARNING else -elapsed
	var distance := absf(game.player.pos.x - origin.x)
	match kind:
		"wave", "gust":
			return wait + maxf(0, distance - 38) / _wave_reach() * DURATION[kind]
		"charge", "return_charge", "mirror":
			return wait + maxf(0, distance - 60) / maxf(1, absf(target - origin.x)) * DURATION[kind]
		"pounce", "dive":
			return wait + DURATION[kind]
	return wait

func threatens_player() -> bool:
	var x: float = game.player.pos.x
	match kind:
		"inhale":
			return false
		"wave", "gust":
			var along := absf(x - origin.x) if _two_sides() else (x - origin.x) * direction
			return along >= 0 and along <= _wave_reach() + 38
		"charge", "return_charge", "mirror":
			return x >= minf(origin.x, target) - 60 and x <= maxf(origin.x, target) + 60
		"dive":
			return absf(x - target) <= 65
	return absf(x - target) <= RADIUS[kind]

func warning(enemy: Dictionary) -> float:
	return clampf(elapsed / warning_time, 0.0, 1.0) if is_same(enemy, attacker) and phase == Phase.WARNING else 0.0

func pose_strength(enemy: Dictionary) -> float:
	if is_same(enemy, attacker) and phase == Phase.ATTACK:
		return 1.0 - smoothstep(0.0, DURATION[kind], elapsed)
	return warning(enemy)

func buried(enemy: Dictionary) -> bool:
	return is_same(enemy, attacker) and kind == "burrow" and phase == Phase.WARNING and elapsed > 0.17

func guarding(enemy: Dictionary) -> bool:
	return is_same(enemy, attacker) and kind == "mirror" and phase == Phase.WARNING

func damage(enemy: Dictionary, amount: int) -> int:
	if guarding(enemy) and (game.player.pos.x - enemy.pos.x) * enemy.facing > 0.0:
		return maxi(1, roundi(amount * 0.30))
	return amount

func draw_world(canvas: CanvasItem) -> void:
	if attacker.is_empty() or attacker.dead or attacker.freeze > 0 or (attacker.stun > 0 and not guarding(attacker) and phase != Phase.RECOVERY):
		return
	var ground: float = game.GROUND_Y
	if phase == Phase.RECOVERY:
		if attacker.sprite_id == 16:
			var chest: Vector2 = game._armor_box(attacker).get_center()
			Effects.glow(canvas, chest, Vector2.ONE * 42.0, Color("e6db9d", 0.50))
		return
	if kind == "mirror" and phase == Phase.WARNING:
		var at := origin + Vector2(direction * 49, -98)
		for line in range(-2, 3):
			var point := at + Vector2(0, line * 17)
			canvas.draw_line(point + Vector2(-15, 9), point + Vector2(15, -9), Color("edf6ff"), 4, true)
		return
	var color := Color(DANGER, 0.65 + 0.34 * sin(elapsed * 20.0) ** 2)
	if kind == "wave" or kind == "gust":
		for side in [-1.0, 1.0] if _two_sides() else [direction]:
			if phase == Phase.WARNING:
				_ground_mark(canvas, origin.x, origin.x + side * _wave_reach(), color, 0.12)
			else:
				var at := origin + Vector2(side * _wave_reach() * clampf(elapsed / DURATION[kind], 0.0, 1.0), 0)
				var points := PackedVector2Array([at - Vector2(side * 37, 0), at + Vector2(-side * 18, -39), at + Vector2(side * 5, -60), at + Vector2(side * 36, 0)])
				canvas.draw_colored_polygon(points, Color(color, 0.52))
				canvas.draw_polyline(points, color, 4, true)
	elif kind == "lightning":
		var column := Rect2(target - RADIUS[kind], 30.0, RADIUS[kind] * 2, ground - 30.0)
		canvas.draw_rect(column, Color(color, 0.18 if phase == Phase.WARNING else 0.63))
		for side in [-1.0, 1.0]:
			canvas.draw_dashed_line(Vector2(target + RADIUS[kind] * side, 40.0), Vector2(target + RADIUS[kind] * side, ground), color, 3, 12, true, true)
		_ground_mark(canvas, column.position.x, column.end.x, color, 0.42)
	elif kind == "charge" or kind == "return_charge":
		_ground_mark(canvas, origin.x, target, color, 0.16)
	elif kind == "dive":
		canvas.draw_dashed_line(origin + Vector2.UP * 135, Vector2(target, ground), color, 5, 12, true, true)
		_ground_mark(canvas, target - 65, target + 65, color, 0.22)
	elif kind == "inhale":
		for index in 5:
			var space := fposmod(index * 62.0 - elapsed * 182.0, 310.0)
			var point := origin + Vector2(direction * space, -20 - index * 7)
			canvas.draw_polyline(PackedVector2Array([point + Vector2(direction * 22, -10), point, point + Vector2(direction * 22, 10)]), color, 3, true)
	elif RADIUS.has(kind):
		var radius: float = RADIUS[kind]
		_ground_mark(canvas, target - radius, target + radius, color, 0.18 if phase == Phase.WARNING else 0.47)
		var center := Vector2(target, ground)
		var ellipse := PackedVector2Array()
		for index in 37:
			ellipse.append(center + Vector2.from_angle(TAU * index / 36) * Vector2(radius, 24.0))
		canvas.draw_polyline(ellipse, color, 3, true)
		if kind == "burrow" and phase == Phase.WARNING:
			var snow: float = lerpf(origin.x, target, smoothstep(0.16, warning_time * 0.68, elapsed))
			_ground_mark(canvas, snow - 48, snow + 48, Color("eff9ff"), 0.22)
		elif kind == "bubble" and phase == Phase.WARNING:
			_ground_mark(canvas, remembered - 66, remembered + 66, Color(color, 0.65), 0.12)
		elif kind in ["bubble", "second_bubble"] and phase == Phase.ATTACK:
			var rebound := sin(PI * clampf(elapsed / DURATION[kind], 0.0, 1.0))
			var bubble := center + Vector2.UP * (22.0 + 86.0 * rebound)
			canvas.draw_circle(bubble, radius * 0.32, Color(color, 0.32), true, -1, true)
			canvas.draw_arc(bubble, radius * 0.32, 0.0, TAU, 32, color, 3, true)
		elif kind == "palm" or kind == "replay":
			Effects.shard(canvas, center + Vector2(0, -7), Vector2(31, -31), 27.0, color)
	if attacker.sprite_id == 14 and kind in ["charge", "return_charge"]:
		var vent: Vector2 = attacker.pos + Vector2(-attacker.facing * (38 if kind == "charge" else 54), -148)
		for puff in 4:
			var height := fposmod(puff * 13.0 + elapsed * 92.0, 52.0)
			canvas.draw_circle(vent + Vector2(-attacker.facing * height * 0.37, -height), 4.0 + height * 0.14, Color(color, 0.48 * (1.0 - height / 52.0)), true, -1, true)
	elif attacker.sprite_id == 9 and kind == "lightning" and phase == Phase.WARNING:
		var head: Vector2 = attacker.pos + Vector2(0, -170)
		canvas.draw_polyline(PackedVector2Array([head + Vector2(-18, 0), head + Vector2(-5, -11),
			head + Vector2(7, -4), head + Vector2(22, -13)]), color, 2.5, true)

func _ground_mark(canvas: CanvasItem, from: float, to: float, color: Color, fill: float) -> void:
	var left := minf(from, to)
	var right := maxf(from, to)
	var y: float = game.GROUND_Y
	canvas.draw_rect(Rect2(left, y - 19.0, right - left, 19.0), Color(color, fill))
	var points := PackedVector2Array()
	for index in range(ceili((right - left) / 14.0) + 1):
		points.append(Vector2(minf(right, left + index * 14.0), y - (7.0 if index % 2 == 0 else 0.0)))
	canvas.draw_polyline(points, Color("390e30", 0.88), 7, true)
	canvas.draw_polyline(points, Color("ffb278"), 3.5, true)
