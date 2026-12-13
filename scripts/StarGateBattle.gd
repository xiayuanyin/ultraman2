extends RefCounted

const Moves = preload("res://scripts/Moves.gd")
const Effects = preload("res://scripts/CombatEffects.gd")
const BURST_RADIUS := 120.0
const SPIKE_STEP := 100.0
const DASH_TIME := 0.20
const CYAN := Color("69e8ff")
const HONEY := Color("ffd276")
const PURPLE := Color("d69dff")
const LIME := Color("bbf37d")
const ICE := Color("a5e8ff")

var game: Node2D
var run
var armor := false
var shell_recoil := 0.0
var shield_layers := 0
var shield_time := 0.0
var temporary_shield := 0.0
var dash_time := 0.0
var dash_origin := 0.0
var dash_end := 0.0
var dash_hits: Array[int] = []
var dash_return_pending := false
var dash_return_timer := 0.0
var dash_returning := false
var ice_time := 0.0
var ice_span := Vector2.ZERO
var ammo: Array[int] = []
var next_shot := 0
var shot_time := 0.0
var merged_satellite := false
var merged_pos := Vector2.ZERO
var bees := 0
var bee_time := 0.0
var meteor_refunded := false
var air_slash := false
var bolts: Array[Dictionary] = []
var embers: Array[Vector2] = []
var ember_time := 0.0
var delayed_stars: Array[Dictionary] = []
var flashes: Array[Dictionary] = []
var spikes_active := false
var spike_time := 0.0
var spike_index := 0
var spike_origin := Vector2.ZERO
var spike_facing := 1.0
var spike_enemy_hits: Array[int] = []
var spike_pass := 0
var spike_repeat_pending := false
var spike_repeat_timer := 0.0
var beam_active := false
var beam_time := 0.0
var beam_tick := -1
var beam_focus: Dictionary = {}
var beam_origin := Vector2.ZERO
var beam_direction := 1.0
var beam_end := 0.0
var normal_contacts := 0
var drum_hit_time := 0.0
var flower_time := 0.0
var chapter_stars := 0
var shadow_hits: Array[Dictionary] = []

func _init(owner: Node2D) -> void:
	game = owner
	run = game.build

func reset_chapter() -> void:
	armor = run.hero == 1
	shell_recoil = 0.0
	shield_layers = 0
	shield_time = 0.0
	temporary_shield = 0.0
	dash_time = 0.0
	dash_hits.clear()
	dash_return_pending = false
	dash_return_timer = 0.0
	dash_returning = false
	normal_contacts = 0
	drum_hit_time = 0.0
	flower_time = 0.0
	chapter_stars = 0
	spikes_active = false
	spike_repeat_pending = false
	spike_pass = 0
	beam_active = false
	ice_time = 0.0
	ammo.clear()
	merged_satellite = false
	bees = 0
	bolts.clear()
	embers.clear()
	ember_time = 0.0
	delayed_stars.clear()
	air_slash = false
	meteor_refunded = false
	flashes.clear()
	shadow_hits.clear()

func dash_target() -> float:
	return clampf(game.player.pos.x + game.player.facing * run.dash_distance(), 120.0, game.WORLD_END)

func dash_covers(enemy: Dictionary, start: float, end: float) -> bool:
	return absf(enemy.pos.y - game.GROUND_Y) < 116.0 and enemy.pos.x >= minf(start, end) - 36.0 and enemy.pos.x <= maxf(start, end) + 36.0

func spike_count() -> int:
	return 5 if run.has("F1") else 3

func spike_distance(enemy: Dictionary, origin: float, facing: float) -> float:
	if absf(enemy.pos.y - game.GROUND_Y) >= 74.0:
		return -1.0
	var along: float = (enemy.pos.x - origin) * facing
	return absf(along) if run.has("F2") else along

func lesser_hint(enemy: Dictionary) -> String:
	var offset: float = enemy.pos.x - game.player.pos.x
	match run.lesser:
		"V":
			if absf(offset) <= run.vortex_radius():
				return "远吸" if absf(offset) > Moves.VORTEX_RANGE else "引力星爆"
		"D":
			var end := dash_target()
			if offset * game.player.facing >= 0 and dash_covers(enemy, game.player.pos.x, end):
				return "彗光穿行"
			if run.has("D2") and enemy.pos.distance_to(Vector2(end, game.GROUND_Y)) <= BURST_RADIUS:
				return "终点爆开"
		"F":
			var along := spike_distance(enemy, game.player.pos.x, game.player.facing)
			if along >= 0 and along <= spike_count() * SPIKE_STEP:
				return "霜牙地刺"
	return ""

func start_dash() -> void:
	dash_time = DASH_TIME
	dash_origin = game.player.pos.x
	dash_end = dash_target()
	dash_hits.clear()
	dash_return_pending = false
	dash_returning = false
	game.player.vel = Vector2.ZERO
	game.sound.play("swing", 1.48)
	if run.has("D3"):
		ice_span = Vector2(minf(dash_origin, dash_end), maxf(dash_origin, dash_end))
		ice_time = 2.0 + DASH_TIME

func advance_dash(delta: float) -> void:
	if dash_return_pending:
		dash_return_timer -= delta
		if dash_return_timer > 0.00001:
			return
		dash_return_pending = false
		dash_returning = true
		dash_time = DASH_TIME
		var far_end := dash_end
		dash_end = dash_origin
		dash_origin = far_end
		game.player.facing *= -1.0
		dash_hits.clear()
		if run.has("D3"):
			ice_time = 2.0 + DASH_TIME
	dash_time = maxf(0.0, dash_time - delta)
	if is_zero_approx(dash_time):
		dash_time = 0.0
	var before: float = game.player.pos.x
	var at := lerpf(dash_origin, dash_end, 1.0 - dash_time / DASH_TIME)
	game.player.pos.x = at
	game.effects.rush(game.player.pos, game.player.facing, int(dash_time * 60))
	flash_line(Vector2(before, game.GROUND_Y - 108), Vector2(at, game.GROUND_Y - 108), CYAN, 0.17)
	for index in game.enemies.size():
		var enemy: Dictionary = game.enemies[index]
		if game.targetable(enemy) and index not in dash_hits and dash_covers(enemy, before, at):
			dash_hits.append(index)
			if dash_returning:
				game._bonus_damage(enemy, 32, Moves.DASH)
			else:
				game._damage_enemy(enemy, 42, Moves.DASH, game._armor_box(enemy).get_center())
	if dash_time == 0.0 and not dash_returning:
		if run.has("D2"):
			flash_ring(game.player.pos, BURST_RADIUS, CYAN)
			bonus_area(game.player.pos, BURST_RADIUS, 20, Moves.DASH)
		if run.has("DX"):
			dash_return_pending = true
			dash_return_timer = 0.25
	if dash_time == 0.0:
		game.effects.dust(game.player.pos, -game.player.facing, 2)
		game.fighters.hero.brake = 1.0
		for enemy in game.enemies:
			if game.targetable(enemy) and absf(enemy.pos.y - game.GROUND_Y) < 70.0:
				game.separate_enemy(enemy, game.player.facing)

func speed_multiplier(enemy: Dictionary) -> float:
	if ice_time > 0.0 and enemy.pos.y >= game.GROUND_Y - 1.0 and enemy.pos.x >= ice_span.x and enemy.pos.x <= ice_span.y:
		return 0.5
	return 1.0

func start_shield() -> void:
	shield_layers = run.shield_layers()
	shield_time = 4.0
	if run.has("SX"):
		bees = 3
		bee_time = 0.24
	game.sound.play("charge", 1.48)

func start_spikes() -> void:
	spikes_active = true
	spike_time = 0.0
	spike_index = 0
	spike_origin = Vector2(game.player.pos.x, game.GROUND_Y)
	spike_facing = game.player.facing
	spike_enemy_hits.clear()
	spike_pass = 0
	spike_repeat_pending = false
	spike_repeat_timer = 0.0
	game.sound.play("charge", 1.12)

func start_beam() -> void:
	beam_active = true
	beam_time = 0.0
	beam_tick = -1
	beam_focus = {}
	beam_origin = game.player.pos + Vector2.UP * 100
	beam_direction = game.player.facing
	beam_end = game.world_screen_edge(beam_direction)
	game.player.vel = Vector2.ZERO
	game.sound.play("charge", 1.05)

func _end_shield() -> void:
	shield_layers = 0
	shield_time = 0.0
	if run.has("S3"):
		heal(10)

func block_hit(attacker: Dictionary) -> bool:
	if dash_time > 0.0:
		return true
	if shield_layers > 0:
		shield_layers -= 1
		_shatter(attacker, HONEY, 68.0 + 12 * shield_layers)
		flash_ring(game.player.pos, 180.0, HONEY)
		for enemy in game.enemies:
			if game.targetable(enemy) and enemy.pos.distance_to(game.player.pos) <= 180.0:
				game._damage_enemy(enemy, 48, Moves.VORTEX, game._armor_box(enemy).get_center())
		if run.has("S2") and not attacker.is_empty() and not attacker.dead:
			var contact: Vector2 = game._armor_box(attacker).get_center()
			var direction: float = signf(contact.x - game.player.pos.x)
			for tooth in range(-1, 2):
				flash_line(game.player.pos + Vector2(52 * direction, -100 + tooth * 20), contact + Vector2(0, tooth * 8), HONEY)
			game._bonus_damage(attacker, 24, Moves.HOOK)
		if shield_layers == 0:
			_end_shield()
		return true
	if temporary_shield > 0.0:
		temporary_shield = 0.0
		_shatter(attacker, PURPLE, 58.0)
		return true
	if armor:
		armor = false
		shell_recoil = 0.36
		flash_ring(game.player.pos, 102.0, HONEY)
		game.sound.play("land", 1.35)
		return true
	return false

func _shatter(attacker: Dictionary, tint: Color, radius: float) -> void:
	var side: float = game.incoming_side(attacker) if not attacker.is_empty() else game.player.facing
	flashes.append({"from": game.player.pos + Vector2.UP * 96, "side": side, "radius": radius,
		"color": tint, "time": 0.34, "total": 0.34})
	game.sound.play("crack", 1.0 if tint == HONEY else 1.34)

func heal(amount: int) -> void:
	var recovered := mini(amount, 100 - int(game.player.hp))
	game.player.hp += recovered
	if recovered > 0:
		game.float_texts.append({"pos": game.player.pos + Vector2(18, -178), "text": "+%d" % recovered, "life": 0.65, "color": LIME})
		flashes.append({"from": game.player.pos + Vector2.UP * 126, "heart": true, "time": 0.65, "total": 0.65})
		game.sound.play("pickup", 1.38)

func charge_cross() -> void:
	game._gain_energy(10.0)
	flash_line(game.player.pos + Vector2(90 * game.player.facing, -122), game.player.pos + Vector2(0, -106), CYAN)

func on_star_collected() -> void:
	chapter_stars += 1
	if run.hero == 3 and chapter_stars == 2:
		flower_time = 0.7
		heal(15)

func on_primary_hit(enemy: Dictionary, damage: int, strike: int) -> void:
	if run.has("JX") and not enemy.dead:
		shadow_hits.append({"enemy": enemy, "damage": floori(damage * 0.4), "strike": strike, "time": 0.15})

func vortex_prelude() -> void:
	flashes.append({"from": game.player.pos, "reach": run.vortex_radius(), "inward": true,
		"color": PURPLE, "time": 0.30, "total": 0.30})
	game.sound.play("charge", 1.52)
	for enemy in game.enemies:
		if game.targetable(enemy) and absf(enemy.pos.x - game.player.pos.x) <= run.vortex_radius():
			game._bonus_damage(enemy, 24, Moves.VORTEX)

func on_vortex_hit(landed: bool) -> void:
	if landed and run.has("V2"):
		for direction in [-1.0, 1.0]:
			_add_bolt(game.player.pos, direction, run.vortex_radius(), 16, Moves.VORTEX)
	if landed and run.has("V3"):
		temporary_shield = 3.0
		for direction in [-1.0, 1.0]:
			flash_line(game.player.pos + Vector2(direction * 122, -45), game.player.pos + Vector2.UP * 106, PURPLE)

func on_normal_contact(contact: Variant) -> void:
	if contact == null or run.hero != 4:
		return
	normal_contacts += 1
	if normal_contacts % 3 != 0:
		return
	drum_hit_time = 0.26
	flash_ring(contact, 110.0, HONEY)
	for enemy in game.enemies:
		if game.targetable(enemy) and game._armor_box(enemy).get_center().distance_to(contact) <= 110.0:
			game._bonus_damage(enemy, 12, Moves.CROSS)

func on_move(strike: int) -> void:
	if strike in [Moves.STRAIGHT, Moves.DASH] and run.has("J1"):
		_add_bolt(game.player.pos, game.player.facing, 180.0, 10, Moves.STRAIGHT)
	if strike == Moves.AIR and run.has("J3"):
		air_slash = true

func on_cross() -> void:
	if run.has("J2"):
		var at: Vector2 = game.player.pos + Vector2(-84 * game.player.facing, -98)
		flash_line(at - Vector2(40, 38), at + Vector2(40, 38), HONEY)
		flash_line(at - Vector2(40, -38), at + Vector2(40, -38), PURPLE)
		for enemy in game.enemies:
			var behind: float = (game.player.pos.x - enemy.pos.x) * game.player.facing
			if game.targetable(enemy) and behind > 0.0 and behind <= 140.0 and absf(enemy.pos.y - game.player.pos.y) < 92.0:
				game._bonus_damage(enemy, 18, Moves.CROSS)

func on_lift(enemy: Dictionary) -> void:
	if run.has("J6") and not enemy.dead:
		delayed_stars.append({"enemy": enemy, "time": 0.18})

func on_land() -> void:
	if air_slash:
		air_slash = false
		flash_ring(game.player.pos, 140.0, HONEY)
		bonus_area(game.player.pos, 140.0, 16, Moves.AIR)

func _add_bolt(feet: Vector2, direction: float, reach: float, damage: int, strike: int) -> void:
	bolts.append({"pos": feet, "facing": direction, "remaining": reach, "damage": damage, "strike": strike, "hits": []})

func bonus_area(center: Vector2, radius: float, damage: int, strike: int) -> void:
	for enemy in game.enemies:
		if game.targetable(enemy) and enemy.pos.distance_to(center) <= radius:
			game._bonus_damage(enemy, damage, strike)

func end_meteors(centers: Array[Vector2]) -> void:
	if run.has("M1"):
		for at in centers:
			flash_ring(at, 140.0, HONEY)
		_damage_around_marks(centers, 140.0, 18)
	if run.has("M2") and not centers.is_empty():
		embers.assign(centers)
		ember_time = 2.0

func _damage_around_marks(centers: Array[Vector2], radius: float, damage: int) -> void:
	for enemy in game.enemies:
		if not game.targetable(enemy):
			continue
		for center in centers:
			if enemy.pos.distance_to(center) <= radius:
				game._bonus_damage(enemy, damage, Moves.METEOR)
				break

func ammo_left() -> int:
	var remaining := 0
	for count in ammo:
		remaining += count
	return remaining

func ultimate_running() -> bool:
	return beam_active or merged_satellite or ammo_left() > 0

func start_satellites() -> void:
	ammo.resize(run.satellite_count())
	ammo.fill(3)
	next_shot = 0
	shot_time = 0.4
	game.sound.play("charge", 1.35)

func satellite_at(index: int) -> Vector2:
	var angle: float = game.level_time * 1.65 + TAU * index / ammo.size()
	return game.player.pos + Vector2(cos(angle) * 80, -183 + sin(angle) * 25)

func _satellites(delta: float) -> void:
	if ammo_left() == 0:
		return
	var target := _nearest_enemy(game.player.pos, INF, {})
	if target.is_empty():
		return
	shot_time -= delta
	if shot_time > 0.00001:
		return
	shot_time += 0.4
	while ammo[next_shot] == 0:
		next_shot = (next_shot + 1) % ammo.size()
	var at := satellite_at(next_shot)
	var hit: Vector2 = game._armor_box(target).get_center()
	ammo[next_shot] -= 1
	flash_line(at, hit, LIME, 0.20)
	if run.has("O3") and ammo[next_shot] == 0:
		flash_line(at, hit, ICE, 0.12)
	game._bonus_damage(target, 20, Moves.LIFT)
	if run.has("O3") and ammo[next_shot] == 0 and not target.dead:
		freeze(target, 0.60)
	if run.has("O2"):
		var extra := _nearest_enemy(target.pos, 180.0, target)
		if not extra.is_empty():
			flash_line(hit, game._armor_box(extra).get_center(), LIME, 0.2)
			game._bonus_damage(extra, 10, Moves.LIFT)
	next_shot = (next_shot + 1) % ammo.size()
	if ammo_left() == 0 and run.has("OX"):
		merged_satellite = true
		merged_pos = game.player.pos + Vector2.UP * 170
	game.sound.play("swing", 1.71)

func _update_merged_satellite(delta: float) -> void:
	if not merged_satellite:
		return
	var target := _nearest_enemy(game.player.pos, INF, {})
	if target.is_empty():
		merged_pos = merged_pos.move_toward(game.player.pos + Vector2.UP * 170, 560.0 * delta)
		return
	var point: Vector2 = game._armor_box(target).get_center()
	merged_pos = merged_pos.move_toward(point, 780.0 * delta)
	if merged_pos.distance_to(point) <= 12.0:
		merged_satellite = false
		flash_ring(point, 78.0, LIME)
		game._bonus_damage(target, 60, Moves.LIFT)

func _update_bees(delta: float) -> void:
	if bees == 0:
		return
	bee_time -= delta
	if bee_time > 0.00001:
		return
	var from: Vector2 = game.player.pos + Vector2((bees - 2) * 42, -171)
	bees -= 1
	bee_time += 0.24
	var target := _nearest_enemy(game.player.pos, INF, {})
	if not target.is_empty():
		flash_line(from, game._armor_box(target).get_center(), HONEY, 0.24)
		game._bonus_damage(target, 18, Moves.HOOK)

func _nearest_enemy(from: Vector2, radius: float, except: Dictionary) -> Dictionary:
	var nearest: Dictionary = {}
	for enemy in game.enemies:
		if not game.targetable(enemy) or is_same(enemy, except) or not game.meteor_visible(enemy.pos.x):
			continue
		var space := from.distance_to(enemy.pos)
		if space <= radius:
			nearest = enemy
			radius = space
	return nearest

func update(delta: float) -> void:
	if shield_layers > 0:
		shield_time -= delta
		if shield_time <= 0.00001:
			_end_shield()
	shell_recoil = maxf(0, shell_recoil - delta)
	temporary_shield = maxf(0.0, temporary_shield - delta)
	ice_time = maxf(0.0, ice_time - delta)
	drum_hit_time = maxf(0.0, drum_hit_time - delta)
	flower_time = maxf(0.0, flower_time - delta)
	_update_freeze(delta)
	_update_spikes(delta)
	_update_beam(delta)
	_satellites(delta)
	_update_merged_satellite(delta)
	_update_bees(delta)
	for bolt in bolts:
		var travel := minf(bolt.remaining, 780.0 * delta)
		var previous: Vector2 = bolt.pos
		bolt.pos.x += travel * bolt.facing
		bolt.remaining -= travel
		for index in game.enemies.size():
			var enemy: Dictionary = game.enemies[index]
			if not game.targetable(enemy) or index in bolt.hits or absf(enemy.pos.y - bolt.pos.y) > 144.0:
				continue
			var ahead: float = (enemy.pos.x - previous.x) * bolt.facing
			if ahead >= 0.0 and ahead <= travel + minf(21.0, bolt.remaining):
				bolt.hits.append(index)
				game._bonus_damage(enemy, bolt.damage, bolt.strike)
	bolts = bolts.filter(func(bolt): return bolt.remaining > 0.0)
	if ember_time > 0.0:
		var before := ceili(ember_time * 2.0 - 0.00001)
		ember_time = maxf(0.0, ember_time - delta)
		if ceili(ember_time * 2.0 - 0.00001) < before:
			_damage_around_marks(embers, 120.0, 6)
	for drop in delayed_stars:
		drop.time -= delta
		if drop.time <= 0.0 and game.targetable(drop.enemy):
			var at: Vector2 = game._armor_box(drop.enemy).get_center()
			flash_line(at + Vector2.UP * 68, at, HONEY)
			game._bonus_damage(drop.enemy, 14, Moves.LIFT)
	delayed_stars = delayed_stars.filter(func(drop): return drop.time > 0.0)
	for shadow in shadow_hits:
		shadow.time -= delta
		if shadow.time <= 0.0 and game.targetable(shadow.enemy):
			var at: Vector2 = game._armor_box(shadow.enemy).get_center()
			flashes.append({"from": at, "shadow": true, "time": 0.30, "total": 0.30})
			game._bonus_damage(shadow.enemy, shadow.damage, shadow.strike)
	shadow_hits = shadow_hits.filter(func(shadow): return shadow.time > 0.0)
	for flash in flashes:
		flash.time -= delta
	flashes = flashes.filter(func(flash): return flash.time > 0.0)

func _update_spikes(delta: float) -> void:
	if not spikes_active:
		if spike_repeat_pending:
			spike_repeat_timer -= delta
			if spike_repeat_timer <= 0.0:
				spike_repeat_pending = false
				spikes_active = true
				spike_time = 0.0
				spike_index = 0
				spike_enemy_hits.clear()
				spike_pass = 1
		return
	spike_time += delta
	var count := spike_count()
	while spike_index < count and spike_time + 0.00001 >= 0.12 + spike_index * 0.11:
		var distance := (spike_index + 1) * SPIKE_STEP
		var near_edge := 0.0 if spike_index == 0 else distance - SPIKE_STEP / 2
		var far_edge := distance if spike_index == count - 1 else distance + SPIKE_STEP / 2
		spike_index += 1
		game.sound.play("edge", 1.0 + spike_index * 0.09)
		for enemy_index in game.enemies.size():
			var enemy: Dictionary = game.enemies[enemy_index]
			if not game.targetable(enemy) or enemy_index in spike_enemy_hits:
				continue
			var along := spike_distance(enemy, spike_origin.x, spike_facing)
			if along >= near_edge and along <= far_edge:
				spike_enemy_hits.append(enemy_index)
				game._bonus_damage(enemy, 24 if spike_pass > 0 else 40, Moves.LIFT)
				if spike_pass == 0 and not enemy.dead:
					freeze(enemy, 1.20, run.has("F3"))
	if spike_time >= 0.12 + count * 0.11 + 0.30:
		spikes_active = false
		if spike_pass == 0 and run.has("FX"):
			spike_repeat_pending = true
			spike_repeat_timer = 1.0

func freeze(enemy: Dictionary, duration: float, shatter := false) -> void:
	game.enemy_moves.cancel_melee(enemy)
	enemy.freeze = maxf(enemy.freeze, duration * (0.5 if enemy.heavy else 1.0))
	enemy.freeze_duration = enemy.freeze
	enemy.frost_shatter = enemy.frost_shatter or shatter
	enemy.vel = Vector2.ZERO

func _update_freeze(delta: float) -> void:
	for enemy in game.enemies:
		if enemy.dead or enemy.freeze <= 0.0:
			continue
		enemy.freeze = maxf(0.0, enemy.freeze - delta)
		if enemy.freeze <= 0.00001:
			enemy.freeze = 0.0
			flashes.append({"from": enemy.pos, "thaw": true, "time": 0.26, "total": 0.26})
		if enemy.frost_shatter and enemy.freeze <= 0.00001:
			enemy.frost_shatter = false
			for side in [-1.0, 1.0]:
				flash_line(enemy.pos + Vector2.UP * 45, enemy.pos + Vector2(side * 43, -79), ICE, 0.28)
			game._bonus_damage(enemy, 18, Moves.LIFT)

func beam_width() -> float:
	return 200.0 if run.has("B1") else 100.0

func _update_beam(delta: float) -> void:
	if not beam_active:
		return
	beam_time += delta
	var tick := mini(4, floori(beam_time / 0.18 + 0.00001))
	var thickness := beam_width()
	while beam_tick < tick:
		beam_tick += 1
		game.sound.play("pulse", 1.82 if beam_tick < 4 else 0.88)
		var find_focus: bool = run.has("B3") and beam_focus.is_empty()
		var nearest := INF
		for enemy in game.enemies:
			if not game.targetable(enemy):
				continue
			var box: Rect2 = game._armor_box(enemy)
			if box.end.y < beam_origin.y - thickness / 2.0 or box.position.y > beam_origin.y + thickness / 2.0:
				continue
			var along: float = (enemy.pos.x - beam_origin.x) * beam_direction
			if along >= 0.0 and (beam_end - enemy.pos.x) * beam_direction >= 0.0:
				if find_focus and along < nearest:
					beam_focus = enemy
					nearest = along
				if beam_tick == 4:
					game._damage_enemy(enemy, 30, Moves.CROSS, box.get_center(), false)
				else:
					game._bonus_damage(enemy, 30, Moves.COMET)
				if run.has("BX"):
					game._bonus_damage(enemy, 10, Moves.COMET)
			elif run.has("B2") and along < 0.0 and along >= -300.0:
				game._bonus_damage(enemy, 15, Moves.COMET)
	if beam_time + 0.00001 >= 0.9:
		beam_active = false
	if beam_tick == 4:
		if not beam_focus.is_empty():
			flash_ring(beam_focus.pos, 100.0, Color("ff83cc"))
			bonus_area(beam_focus.pos, 100.0, 25, Moves.COMET)
			beam_focus = {}
		beam_tick = 5

func refund_arc(from: Vector2) -> void:
	flashes.append({"from": from, "refund": true, "time": 0.38, "total": 0.38})

func flash_line(from: Vector2, to: Vector2, color: Color, duration := 0.27) -> void:
	flashes.append({"from": from, "to": to, "color": color, "time": duration, "total": duration})

func flash_ring(at: Vector2, reach: float, color: Color) -> void:
	flashes.append({"from": at, "reach": reach, "color": color, "time": 0.38, "total": 0.38})

func draw_world(canvas: CanvasItem) -> void:
	_draw_outfit(canvas)
	if spikes_active:
		_draw_spikes(canvas)
	for enemy in game.enemies:
		if not enemy.dead and enemy.freeze > 0.0:
			var growth := smoothstep(-0.03, 0.14, enemy.get("freeze_duration", 1.2) - enemy.freeze)
			var edge: Vector2 = enemy.pos + Vector2.UP * 5
			for index in 3:
				Effects.shard(canvas, edge + Vector2((index - 1) * 22, 0), Vector2((index - 1) * 10, -35 - index * 8) * growth, 10.0 * growth, ICE)
	if beam_active and beam_tick >= 0:
		var endpoint := Vector2(beam_end, beam_origin.y)
		var palm: Vector2 = game.player.pos + game.fighters.hero.screen_point(game.fighters.hero.tips[0][0], beam_direction)
		var pulse := 1.0 - smoothstep(0.0, 0.13, beam_time - mini(beam_tick, 4) * 0.18)
		var fade := smoothstep(0.0, 0.12, 0.9 - beam_time)
		var width := beam_width()
		if (endpoint.x - palm.x) * beam_direction > 0:
			var start := Vector2(palm.x, beam_origin.y)
			canvas.draw_line(start, endpoint, Color("ff4eb8", 0.22 * fade), width, true)
			for side in [-1, 1]:
				var edge := Vector2(0, side * width * 0.5)
				canvas.draw_line(start + edge, endpoint + edge, Color("ffa0db", fade), 3.0, true)
			canvas.draw_line(start, endpoint, Color("ff78c6", fade * 0.78), 21 + 18 * pulse, true)
			canvas.draw_line(palm, endpoint, Color(Color.WHITE, smoothstep(0.08, 0.15, 0.9 - beam_time)), 4 + 6 * pulse, true)
			Effects.glow(canvas, palm, Vector2.ONE * (32 + 22 * pulse), Color("ffd7ef", fade))
		if run.has("B2"):
			var back_end := beam_origin - Vector2(beam_direction * 300.0, 0)
			canvas.draw_line(beam_origin, back_end, Color("ff4eb8", 0.24 * fade), width, true)
			canvas.draw_line(beam_origin, back_end, Color("ff83cc", 0.80 * fade), 24.0, true)
		if run.has("BX"):
			var prism := beam_origin + Vector2(-14 * beam_direction, -37)
			Effects.shard(canvas, prism, Vector2.UP * 27, 14, Color("ffc6f0"))
			canvas.draw_line(prism, Vector2(beam_end, prism.y), Color("ffbce9", 0.86), 7.0, true)
		if not beam_focus.is_empty():
			Effects.shard(canvas, game._armor_box(beam_focus).get_center(), Vector2.UP * 27, 15, Color("ffd5f1"))
	if ice_time > 0.0:
		canvas.draw_line(Vector2(ice_span.x, game.GROUND_Y + 1), Vector2(ice_span.y, game.GROUND_Y + 1), Color(ICE, 0.75), 6, true)
		for x in range(ceili(ice_span.x), floori(ice_span.y), 24):
			Effects.shard(canvas, Vector2(x, game.GROUND_Y), Vector2(14, -9), 4, ICE)
	if ember_time > 0.0:
		for at in embers:
			for index in 7:
				var flicker := sin(game.level_time * 11 + index * 2.4)
				Effects.shard(canvas, at + Vector2((index - 3) * 30, -4), Vector2(flicker * 7, -22 - flicker * 9), 8, Color("ff9849", 0.74))
	for flash in flashes:
		var opacity: float = flash.time / flash.total
		if flash.has("heart"):
			var heart: Vector2 = flash.from + Vector2.UP * (1.0 - opacity) * 38.0
			var tint := Color("ff738c", opacity)
			for side in [-1.0, 1.0]:
				canvas.draw_circle(heart + Vector2(side * 7, -4), 8.0, tint, true, -1, true)
			canvas.draw_colored_polygon(PackedVector2Array([heart + Vector2(-14, 0), heart + Vector2(14, 0), heart + Vector2(0, 15)]), tint)
		elif flash.has("refund"):
			var end: Vector2 = game.player.pos + Vector2.UP * 110
			var point: Vector2 = end.lerp(flash.from, opacity) + Vector2.UP * 60 * sin(PI * opacity)
			Effects.glow(canvas, point, Vector2.ONE * 28, CYAN)
			Effects.star(canvas, point, 8, true, CYAN)
		elif flash.has("side"):
			var side: float = flash.side
			var center: Vector2 = flash.from
			var push := 1.0 - opacity
			var tint := Color(flash.color, opacity)
			var reach: float = flash.radius - 15 * sin(minf(1, push * 3) * PI) + push * 36
			for i in range(-3, 4):
				var ray := Vector2(side * cos(i * 0.37), sin(i * 0.37))
				var point := center + ray * reach
				Effects.shard(canvas, point, ray * (10 + 28 * push), 6 * opacity, tint)
				canvas.draw_line(point, point + ray.orthogonal() * 19, Color(Color.WHITE, opacity), 3, true)
			Effects.glow(canvas, center + Vector2(side * reach, 0), Vector2(40, 53), tint)
		elif flash.has("thaw"):
			for i in range(-3, 4):
				var at: Vector2 = flash.from + Vector2(i * (16 - 9 * opacity), -50 * opacity * opacity)
				Effects.shard(canvas, at, Vector2(i * 3, 16), 5, Color(ICE, opacity))
		elif flash.has("inward"):
			_draw_ring(canvas, flash.from, flash.reach * opacity, Color(PURPLE, opacity))
		elif flash.has("shadow"):
			var at: Vector2 = flash.from + Vector2.UP * 16 * (1.0 - opacity)
			Effects.star(canvas, at, 27.0, true, Color(PURPLE, opacity * 0.65))
			for side in [-1.0, 1.0]:
				canvas.draw_circle(at + Vector2(side * 4, 0), 2.0, Color("231e40", opacity), true, -1, true)
		elif flash.has("to"):
			var start: Vector2 = flash.to.lerp(flash.from, opacity) if flash.color == LIME else flash.from
			canvas.draw_line(start, flash.to, Color(flash.color, opacity * 0.64), 12 * opacity, true)
			canvas.draw_line(start, flash.to, Color(Color.WHITE, opacity), 2.5, true)
		else:
			_draw_ring(canvas, flash.from, flash.reach * lerpf(1.0, 0.22, opacity), Color(flash.color, opacity))
	for bolt in bolts:
		var at: Vector2 = bolt.pos + Vector2.UP * (27.0 if bolt.strike == Moves.VORTEX else 100.0)
		if bolt.strike == Moves.VORTEX:
			var trail := Vector2(-bolt.facing * 68, 0)
			Effects.shard(canvas, at, trail, 7, PURPLE)
			Effects.glow(canvas, at, Vector2.ONE * 26, PURPLE)
			Effects.star(canvas, at, 19.0, true, Color("fff2af"))
		Effects.flare(canvas, at, Vector2(29 * bolt.facing, 0), 5, PURPLE if bolt.strike == Moves.VORTEX else HONEY)
	var core: Vector2 = game.player.pos + Vector2.UP * 102.0
	if flower_time > 0.0:
		var flower: Vector2 = game.player.pos + Vector2(-24.0 * game.player.facing, -77.0)
		var bloom := sin(PI * flower_time / 0.70)
		for petal in 5:
			canvas.draw_circle(flower + Vector2.from_angle(petal * TAU / 5) * (4.0 + 9.0 * bloom), 4.0 + 3.0 * bloom, Color("ff97b0", bloom), true, -1, true)
		canvas.draw_circle(flower, 5.0, Color("fff1a3", bloom), true, -1, true)
	if temporary_shield > 0.0:
		canvas.draw_arc(core, 74, 0, TAU, 64, Color(PURPLE, smoothstep(0, 0.35, temporary_shield)), 3, true)
	for layer in shield_layers:
		var opacity := smoothstep(0, 0.48, shield_time)
		var close := smoothstep(0.0, 0.22, 4.0 - shield_time)
		var radius := Vector2(77, 106) + Vector2.ONE * 13.0 * layer
		var wrist: Vector2 = game.player.pos + game.fighters.hero.screen_point(game.fighters.hero.tips[0][0], game.player.facing)
		var center := wrist.lerp(core + Vector2.DOWN * 7, close)
		_draw_shield(canvas, center, radius * lerpf(0.16, 1.0, close), Color(HONEY, opacity))
		for side in [-1.0, 1.0]:
			for row in range(-2, 3):
				var cell := center + Vector2(side * (radius.x * 0.85 - abs(row) * 3), row * 18) * close
				_draw_shield(canvas, cell, Vector2(10, 12), Color(HONEY, opacity * close * 0.72))
	for index in bees:
		var at := core + Vector2((index - 1) * 42, -73 + sin(game.level_time * 22 + index) * 6)
		for side in [-1.0, 1.0]:
			canvas.draw_circle(at + Vector2(side * 8, -6), 5.0, Color(HONEY, 0.55), true, -1, true)
		_draw_shield(canvas, at, Vector2(8, 10), HONEY)
	for index in ammo.size():
		if ammo[index] <= 0:
			continue
		var at := satellite_at(index)
		Effects.glow(canvas, at, Vector2.ONE * 26.0, LIME)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2.UP * 13, at + Vector2.RIGHT * 9, at + Vector2.DOWN * 13, at + Vector2.LEFT * 9]), LIME)
		for shot in ammo[index]:
			canvas.draw_circle(at + Vector2((shot - 1) * 7, 18.0), 2.0, Color.WHITE, true, -1, true)
	if merged_satellite:
		Effects.glow(canvas, merged_pos, Vector2.ONE * 65.0, LIME)
		canvas.draw_colored_polygon(PackedVector2Array([merged_pos + Vector2.UP * 29, merged_pos + Vector2.RIGHT * 22, merged_pos + Vector2.DOWN * 29, merged_pos + Vector2.LEFT * 22]), LIME)

func _draw_spikes(canvas: CanvasItem) -> void:
	for side in [-1.0, 1.0] if run.has("F2") else [1.0]:
		var facing: float = spike_facing * side
		var reach := minf(spike_count() * SPIKE_STEP, spike_time * SPIKE_STEP / 0.11)
		canvas.draw_line(spike_origin, spike_origin + Vector2(facing * reach, 0), ICE, 3, true)
		for i in spike_index:
			var age := spike_time - (0.12 + i * 0.11)
			var height := 122 * smoothstep(-0.02, 0.10, age) * (1.0 - smoothstep(0.28, 0.42, age))
			if height < 0.5:
				continue
			var at := spike_origin + Vector2(facing * (i + 1) * SPIKE_STEP, 0)
			var tip := at + Vector2(facing * 14, -height)
			var ridge := at + Vector2(-8 * facing, 0)
			for edge in [-1, 1]:
				var base := at + Vector2(edge * 41, 0)
				if spike_pass == 0:
					canvas.draw_colored_polygon(PackedVector2Array([base, tip, ridge]), Color("43bfff" if edge == 1 else "9cefff", 0.68))
				canvas.draw_line(base, tip, ICE, 3, true)
				var fraction := clampf(age / 0.37, 0, 1)
				Effects.shard(canvas, base + Vector2(edge * fraction * 15, -33 * sin(PI * fraction)), Vector2(edge * 8, -9), 4, ICE)
			if spike_pass == 0:
				canvas.draw_line(ridge, tip, Color.WHITE, 4, true)

func _draw_outfit(canvas: CanvasItem) -> void:
	var rig = game.fighters.hero
	var feet: Vector2 = game.player.pos
	var facing: float = game.player.facing
	var color: Color = run.SKILLS[run.lesser].color
	var core: Vector2 = feet + rig.screen_point(rig.core, facing)
	var near_wrist: Vector2 = feet + rig.screen_point(rig.tips[0][0], facing)
	var far_wrist: Vector2 = feet + rig.screen_point(rig.tips[1][0], facing)
	var waist: Vector2 = feet + rig.screen_point(rig.transforms[rig.joints.pelvis.bone_idx].origin, facing)
	var shoulder := core + Vector2(-facing * 37.0, -17.0)
	if game.finisher_buffer and game.move == Moves.VORTEX:
		for wrist in [near_wrist, far_wrist]:
			canvas.draw_arc(wrist, 12, 0, TAU, 24, HONEY, 3.0, true)
			Effects.glow(canvas, wrist, Vector2.ONE * 16, HONEY)
	if run.cards.size() >= 4:
		for side in [-1.0, 1.0]:
			var root := shoulder + Vector2(0.0, side * 8.0)
			var tip := root + Vector2(-facing * (25.0 if side > 0.0 else 38.0), side * 12.0)
			var wing := PackedVector2Array([root, tip, tip + Vector2(facing * 7.0, 8.0), root + Vector2.DOWN * 11])
			canvas.draw_colored_polygon(wing, Color(color, 0.68))
			canvas.draw_line(root, tip, color.lightened(0.42), 2.0, true)
			if absf(game.player.vel.x) > 130.0:
				Effects.shard(canvas, tip, Vector2(-facing * 24.0, side * 2.0), 4.0, Color(color, 0.52))
	for index in run.cards.size():
		var chip := waist + Vector2((index - 4) * 5.3 * facing, 12)
		canvas.draw_circle(chip, 1.8, run.SKILLS[run.cards[index].left(1)].color, true, -1, true)
	if run.has("JX"):
		for hand in [near_wrist, far_wrist]:
			var shadow: Vector2 = hand + Vector2(-facing * 8.0, 5.0)
			canvas.draw_arc(shadow, 9, 0, TAU, 14, Color("ddcaff", 0.72), 2.2, true)
	if run.cards.size() == 9 and game.stage_banner_time > 0.7:
		var open := smoothstep(0.7, 1.75, game.stage_banner_time)
		var previous := Vector2.ZERO
		for point in 9:
			var angle := PI + point * PI / 8.0
			var at := shoulder + Vector2.from_angle(angle) * Vector2(95, 79) * open
			if point > 0:
				canvas.draw_line(previous, at, Color(color, open * 0.50), 1.2, true)
			canvas.draw_circle(at, open * 3.3, Color(color.lightened(0.50), open), true, -1, true)
			previous = at

func _draw_ring(canvas: CanvasItem, at: Vector2, reach: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for index in 49:
		points.append(at + Vector2.from_angle(index * TAU / 48.0) * Vector2(reach, reach * 0.20))
	canvas.draw_polyline(points, tint, 4.0, true)

func _draw_shield(canvas: CanvasItem, at: Vector2, radius: Vector2, tint: Color) -> void:
	var points := PackedVector2Array()
	for side in 7:
		points.append(at + Vector2.from_angle(side * TAU / 6.0 - PI / 6.0) * radius)
	canvas.draw_colored_polygon(points.slice(0, 6), Color(tint, tint.a * 0.055))
	canvas.draw_polyline(points, tint, 3.0 if radius.x > 15 else 1.5, true)
