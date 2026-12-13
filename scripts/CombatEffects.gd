extends RefCounted

const LIGHT = preload("res://assets/kenney/particles/light_01.png")
const RING = preload("res://assets/kenney/particles/circle_03.png")
const SMOKE = preload("res://assets/kenney/particles/white_puff.png")
const Moves = preload("res://scripts/Moves.gd")
const PALETTE := [Color("#ffddae"), Color("#ffb76d"), Color("#70e9ff"), Color("#ffb970"), Color("#9aefff"), Color("#61dfff"), Color("#ecabff"), Color("#78ffdd"), Color("#ff9664"), Color("#ffe272")]
const ACCENTS := [Color("ff691f"), Color("ff3928"), Color("1472ff"), Color("ff7233"), Color("1869ff"), Color("156aff"), Color("a328ff"), Color("00a78e"), Color("ff3a1b"), Color("ff4921")]
static var bloom := _make_bloom()
var rng := RandomNumberGenerator.new()

static func _make_bloom() -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	texture.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.52), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.035), Color(1, 1, 1, 0)])
	return texture

static func glow(canvas: CanvasItem, at: Vector2, size: Vector2, color: Color) -> void:
	canvas.draw_texture_rect(bloom, Rect2(at - size, size * 2.0), false, color)

static func shard(canvas: CanvasItem, at: Vector2, reach: Vector2, width: float, color: Color) -> void:
	if width < 0.1 or reach.length_squared() < 1.0:
		return
	var edge := reach.orthogonal().normalized() * width
	var base := at + reach * 0.23
	var points := PackedVector2Array([at, base + edge, at + reach, base - edge])
	canvas.draw_polygon(points, PackedColorArray([Color(Color.WHITE, color.a), color, Color(color, color.a * 0.25), Color(color.lightened(0.65), color.a)]))

static func star(canvas: CanvasItem, center: Vector2, size: float, lit := true, tint := Color.TRANSPARENT) -> void:
	var outline := PackedVector2Array()
	for tip in 10:
		outline.append(Vector2.from_angle(-PI / 2 + tip * PI / 5) * (1.0 if tip % 2 == 0 else 0.56))
	var points := PackedVector2Array()
	for tip in 10:
		var corner := outline[tip]
		var before := corner.lerp(outline[tip - 1], 0.20)
		var after := corner.lerp(outline[(tip + 1) % 10], 0.20)
		points.append(before)
		points.append((before + corner * 2 + after) / 4)
		points.append(after)
	for layer in 3:
		var scale: float = [1.1, 0.98, 0.86][layer]
		var color: Color = [Color("20204d"), Color("ff9629"), Color("ffdf4e")][layer] if lit else [Color("0c1638"), Color("7494bd"), Color("344f7d")][layer]
		if tint.a > 0.0:
			color = [tint.darkened(0.70), tint.darkened(0.21), tint.lightened(0.18)][layer]
		var origin := center + Vector2.UP * (0.07 * size if layer == 2 else 0.0)
		var shape := Transform2D(0.0, Vector2.ONE * scale * size, 0.0, origin) * points
		canvas.draw_colored_polygon(shape, color)
		shape.append(shape[0])
		canvas.draw_polyline(shape, color, 1.0, true)
	if lit:
		canvas.draw_line(center + Vector2(-0.49, -0.22) * size, center + Vector2(-0.29, -0.25) * size, Color("fffbb0") if tint.a <= 0.0 else tint.lightened(0.65), size * 0.07, true)

func draw_crystal(canvas: CanvasItem, at: Vector2, clock: float, rainbow: bool) -> void:
	var phase := clock * 3.5 + at.x * 0.03
	var center := at + Vector2(0, sin(phase) * 5)
	var halo := Vector2.ONE * (50.0 + cos(phase) * 4.0)
	var tint := Color("ffe885") if rainbow else Color(0.17, 0.98, 1.0, 0.86)
	canvas.draw_texture_rect(LIGHT, Rect2(center - halo, halo * 2), false, tint)
	var corners := PackedVector2Array([Vector2(0, -20), Vector2(13, -3), Vector2(0, 17), Vector2(-13, -3)])
	var size := 1.55 if rainbow else 1.0
	var edge := Transform2D(0.0, Vector2.ONE * size, 0, center) * corners
	var facets := [Color("8effff"), Color("1185ef"), Color("34d6ff"), Color("e9ffff")]
	if rainbow:
		facets = [Color("ff76bc"), Color("9f76ff"), Color("37e5ff"), Color("fff183")]
		for index in 6:
			var angle := index * PI / 3 + clock * 1.6
			var point := center + Vector2.from_angle(angle) * (38 + sin(phase + index) * 4)
			star(canvas, point, 5 + index % 2 * 2)
	for index in 4:
		canvas.draw_colored_polygon(PackedVector2Array([edge[index], edge[(index + 1) % 4], center + Vector2(2, -4)]), facets[index])
	edge.append(edge[0])
	canvas.draw_polyline(edge, Color("123975"), 4.0, true)
	canvas.draw_polyline(edge, Color("fff5b8") if rainbow else Color("c6ffff"), 1.9, true)
	var glint := center + Vector2(10, -13) * size
	flare(canvas, glint, Vector2(0, 8 + sin(phase) * 4), 2, Color.WHITE)
	flare(canvas, glint, Vector2(6, 0), 1.5, Color.WHITE)

func draw_gate(canvas: CanvasItem, center: Vector2, clock: float, open: bool) -> void:
	var tint := Color("68ffec") if open else Color("9babc5")
	canvas.draw_circle(center, 94, Color("17254c", 0.72), true, -1, true)
	canvas.draw_arc(center, 92, 0, TAU, 80, Color("17254c"), 12, true)
	canvas.draw_arc(center, 92, 0, TAU, 80, tint, 5, true)
	for section in 4:
		var angle := section * PI / 2.0 + (clock if open else 0.0)
		canvas.draw_arc(center, 81, angle, angle + 1.2, 24, tint, 2, true)
	if open:
		canvas.draw_texture_rect(LIGHT, Rect2(center - Vector2.ONE * 124, Vector2.ONE * 248), false, tint)
		for index in 10:
			var ray := Vector2.from_angle(index * PI / 5 + clock * 0.6)
			var progress := fmod(clock * 0.6 + index * 0.31, 1.0)
			flare(canvas, center + ray * (45 + progress * 58), ray * 9, 2.2, Color(Color.WHITE, sin(PI * progress)))
	star(canvas, center + Vector2.UP * sin(clock * 3) * 4, 51, open)

var sparks: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var trails: Array[Dictionary] = []

func clear() -> void:
	sparks.clear()
	bursts.clear()
	trails.clear()

func impact(at: Vector2, axis: Vector2, move: int, power: int, contact := false) -> void:
	var color: Color = PALETTE[move]
	for i in 7 + power * 5:
		var ray := axis.rotated(rng.randf_range(-1.32, 1.32))
		if i % 4 == 0:
			ray = ray.rotated(PI)
		var duration := rng.randf_range(0.12, 0.27)
		var velocity := ray * rng.randf_range(145, 275 + power * 70)
		var tint := color
		var glint := contact and i % 3 == 0
		if contact:
			velocity *= 1.95 if glint else 1.35
			duration += 0.08 if glint else 0.0
			tint = ACCENTS[move] if i % 2 == 0 else color.lightened(0.28)
		sparks.append({"pos": at, "vel": velocity, "life": duration, "total": duration, "color": tint, "width": rng.randf_range(1.0, 2.8), "contact": contact, "glint": glint})
	var duration := 0.13 + 0.04 * power if contact else 0.23
	bursts.append({"pos": at, "color": color, "life": duration, "total": duration, "radius": 17.0 + power * 8.0, "angle": axis.angle(), "move": move, "kind": "contact" if contact else "glow"})

func supernova(at: Vector2, radius := Moves.VORTEX_RANGE) -> void:
	bursts.append({"pos": at, "color": PALETTE[Moves.VORTEX], "life": 0.65, "total": 0.65, "radius": radius, "kind": "supernova"})

func meteor(at: Vector2, floor_y: float, final: bool) -> void:
	var duration := 0.55 if final else 0.17
	bursts.append({"pos": Vector2(at.x, floor_y), "color": PALETTE[Moves.METEOR], "life": duration, "total": duration, "radius": 188.0 if final else 59.0, "kind": "meteor", "final": final})

func fist(at: Vector2, axis: Vector2, move: int, frame: int) -> void:
	var duration := 0.24 if move == Moves.COMET else 0.11
	var direction := axis.normalized()
	var tint: Color = PALETTE[move]
	if move == Moves.COMET:
		var angle := (frame / Moves.COMET_INTERVAL - 1) * 0.27
		direction = direction.rotated(angle * signf(direction.x))
		tint = Color("ffe379") if Moves.far_punch(frame) else tint
	var tail := at - direction * (154.0 if move == Moves.COMET else 104.0)
	var edge := direction.orthogonal()
	if move == Moves.HOOK:
		var start := tail
		for step in 14:
			var progress := (step + 1) / 14.0
			var point := tail.lerp(at, progress) + Vector2.DOWN * 39.0 * sin(PI * progress)
			trail(start + Vector2.UP * 32, start, point + Vector2.UP * 32, point, Color("ff8636"), duration, true)
			start = point
		return
	for lane in range(-1, 2):
		var start := tail + edge * lane * 18.0 - direction * 12.0 * lane
		var end := at + edge * lane * 8.0
		var width := 10.0 if lane == 0 else 3.0
		trail(start - edge, start, end - edge * width, end, tint, duration)

func landing(at: Vector2, heavy: bool) -> void:
	for side in [-1, 1]:
		dust(at, side, 3 if heavy else 1)
	var duration := 0.23 if heavy else 0.17
	bursts.append({"pos": at, "color": Color("ffca88" if heavy else "ffe7c4"), "life": duration, "total": duration, "radius": 103.0 if heavy else 72.0, "kind": "landing"})

func rush(at: Vector2, facing: float, frame: int) -> void:
	var height := 42.0 + (frame * 37) % 83
	var tip := at + Vector2(facing * 10, -height)
	var tail := tip - Vector2(facing * (85 + frame * 8 + frame % 3 * 22), (78.0 - height) * 0.55)
	var color := Color("36dfff") if frame % 2 == 0 else Color("727cff")
	trail(tail + Vector2.DOWN, tail, tip + Vector2.DOWN * 13, tip, color, 0.18)

func dust(at: Vector2, direction: float, power: int) -> void:
	for i in 2 + power:
		bursts.append({"pos": at + Vector2(direction * (i * 13 + 4), -3 - i % 3 * 3), "color": Color("#ffd7af"), "life": 0.28, "total": 0.28, "radius": 12.0 + i * 5, "angle": 0.0, "kind": "dust"})

func trail(from_root: Vector2, from_tip: Vector2, to_root: Vector2, to_tip: Vector2, color: Color, duration: float, sweep := false) -> void:
	trails.append({"shape": PackedVector2Array([from_root, from_tip, to_tip, to_root]), "color": color, "life": duration, "total": duration, "sweep": sweep})

func slash(previous: PackedVector2Array, hand: Vector2, tip: Vector2, color: Color) -> void:
	var start := previous[1] - previous[0]
	var end := tip - hand
	var steps := maxi(1, ceili(absf(start.angle_to(end)) / 0.16))
	var last_hand := previous[0]
	var last_tip := previous[1]
	for step in range(1, steps + 1):
		var weight := float(step) / steps
		var grip := previous[0].lerp(hand, weight)
		var edge := grip + start.slerp(end, weight)
		trail(last_hand, last_tip, grip, edge, color, 0.155, true)
		last_hand = grip
		last_tip = edge

func update(delta: float, hitstop := false) -> void:
	for spark in sparks:
		spark.life -= delta
		spark.pos += spark.vel * delta
		spark.vel += Vector2(0, 520 * delta)
	for burst in bursts:
		if not hitstop or burst.kind != "dust":
			burst.life -= delta
	sparks = sparks.filter(func(spark): return spark.life > 0.0)
	bursts = bursts.filter(func(burst): return burst.life > 0.0)
	if hitstop:
		return
	for streak in trails:
		streak.life -= delta
	trails = trails.filter(func(streak): return streak.life > 0.0)

func vortex_boundary(canvas: CanvasItem, feet: Vector2, radius: float, alpha: float) -> void:
	for side in [-1, 1]:
		var edge := feet + Vector2(side * radius, 0)
		var arc := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			arc.append(edge - Vector2(side * 48 * t * t, 125 * t))
		canvas.draw_polyline(arc, Color("7226cc", alpha), 8.0, true)
		canvas.draw_polyline(arc, Color("efd4ff", alpha), 2.5, true)
		star(canvas, edge, 10, true, Color("f8d6ff", alpha))
		for index in 8:
			var phase := index / 8.0
			var at := edge - Vector2(side * radius * phase, 3)
			flare(canvas, at, Vector2(16, 0), 2.0, Color("dec7ff", alpha * (1.0 - phase)))

func vortex(canvas: CanvasItem, feet: Vector2, progress: float, radius := Moves.VORTEX_RANGE) -> void:
	var center := feet + Vector2.UP * 136
	var alpha := smoothstep(0.0, 0.26, progress)
	glow(canvas, center, Vector2(670, 460), Color("100323", alpha))
	glow(canvas, center, Vector2(370, 270), Color("8120ff", alpha))
	vortex_boundary(canvas, feet, radius, alpha)
	for side in [-1, 1]:
		for grain in 14:
			var travel := fmod(grain * 0.37 + progress * 1.6, 1.0)
			var dust_at := feet + Vector2(side * (1.0 - travel) * radius, -5 - sin(PI * travel) * (8 + grain % 5 * 6))
			shard(canvas, dust_at, Vector2(side * 21, 2), 2.3, Color("ffe2be", sin(PI * travel) * alpha))
	var field := Vector2(radius, 56)
	canvas.draw_texture_rect(RING, Rect2(feet - field, field * 2), false, Color("d787ff", alpha))
	var core := 32.0 + 62.0 * sin(progress * PI)
	canvas.draw_circle(center, core, Color("100721", alpha), true, -1, true)
	for arm in 4:
		var path := PackedVector2Array()
		var colors := PackedColorArray()
		var highlights := PackedColorArray()
		var tint := Color("48ecff" if arm % 2 == 0 else "ff65eb")
		for index in 65:
			var weight := index / 64.0
			var angle := TAU * arm / 4 + progress * 7.0 + weight * weight * 6.4
			var reach := lerpf(radius, core * 0.28, weight)
			var point := Vector2.from_angle(angle) * Vector2(reach, reach * 0.62)
			path.append(center + point.rotated(-0.28))
			colors.append(Color(tint, alpha * weight * 0.80))
			highlights.append(Color(Color.WHITE, alpha * weight * weight))
		canvas.draw_polyline_colors(path, colors, 9.0, true)
		canvas.draw_polyline_colors(path, highlights, 3.0, true)
	for index in 38:
		var phase := fmod(index * 0.618 + progress * 1.7, 1.0)
		var ray := Vector2.from_angle(index * 2.4 + progress * 3.0 + phase)
		var point := center + ray * Vector2(1, 0.65) * lerpf(radius, core, phase)
		shard(canvas, point, ray.rotated(-0.65) * (18 + index % 5 * 8), 3.5, Color("f6eaff", sin(phase * PI) * alpha))
	glow(canvas, center, Vector2.ONE * core * 0.86, Color("f782ff", alpha))
	flare(canvas, center, Vector2(290, -25), 6, Color("f7afff", alpha))

func _draw_nova(canvas: CanvasItem, feet: Vector2, radius: float, fade: float) -> void:
	var center := feet + Vector2.UP * 105
	var spread := radius * (1.0 - 0.88 * pow(fade, 5))
	glow(canvas, center, Vector2(660, 410), Color("220451", fade))
	glow(canvas, center, Vector2(460, 315), Color("b626ff", fade))
	for side in [-1, 1]:
		for index in 8:
			var angle := -1.53 + index * 0.268
			var ray := Vector2(side * cos(angle), sin(angle))
			var base := center + ray * spread * 0.68
			var spike := ray * spread * (0.23 + 0.07 * cos(index * 2.75))
			var tint := Color("4bf9ff" if index % 3 == 0 else "ef5dff", fade)
			shard(canvas, base, spike, 8 * fade, tint)
			shard(canvas, base, spike * 0.83, 2.5 * fade, Color(Color.WHITE, fade))
			shard(canvas, base + spike * 1.12, spike * 0.16, 5 * fade, tint)
		var arc := PackedVector2Array()
		for index in 51:
			var angle := -1.78 + index * 0.053
			arc.append(center + Vector2(cos(angle) * side, sin(angle) * 0.72) * spread)
		canvas.draw_polyline(arc, Color("8d34ff", fade * 0.64), 16 * fade, true)
		canvas.draw_polyline(arc, Color("ff8cf9", fade), 6 * fade, true)
		canvas.draw_polyline(arc, Color(Color.WHITE, fade), 4 * fade, true)


func eclipse(canvas: CanvasItem, center: Vector2, elapsed: float, duration := Moves.METEOR_DURATION, final_time: float = Moves.METEOR_TIMES[-1]) -> void:
	var alpha := smoothstep(0.0, 0.20, elapsed) * smoothstep(0, 0.51, duration - elapsed)
	canvas.draw_rect(Rect2(center - Vector2(560, 320), Vector2(1120, 640)), Color("0c082e", 0.83 * alpha))
	var sun := center + Vector2.UP * 133
	var size := 10.0 + 58.0 * smoothstep(0, 0.38, elapsed) + 14 * smoothstep(final_time - 0.39, final_time, elapsed)
	glow(canvas, sun, Vector2(615, 370), Color("ab2240", alpha))
	glow(canvas, sun, Vector2.ONE * size * 3.3, Color("ff7c10", alpha))
	for index in 48:
		var phase := fmod(index * 0.618 + elapsed * (0.52 + index % 4 * 0.12), 1.0)
		var point := center + Vector2(fposmod(index * 193 - phase * 320, 1100) - 550, phase * 560 - 300)
		var tint := Color("ff934f" if index % 3 == 0 else "ffe6ab", alpha * sin(PI * phase))
		shard(canvas, point, Vector2(0.57, -1) * (16 + index % 6 * 13), 2.4, tint)
	for index in 32:
		var ray := Vector2.from_angle(TAU * index / 32 + elapsed * 0.46)
		var reach := size * (0.47 + 0.29 * sin(index * 7.62 + elapsed * 9.0))
		shard(canvas, sun + ray * size * 0.9, ray.rotated(0.24) * reach, size * 0.14, Color("ffba32", alpha))
		if index % 4 == 0:
			var tip := ray * (size * 1.25 + reach)
			shard(canvas, sun + ray * size, tip, size * 0.10, Color("ff9424", alpha))
			shard(canvas, sun + ray * size, tip * 0.84, size * 0.036, Color("fff7ad", alpha))
	canvas.draw_circle(sun, size, Color("250927", alpha), true, -1, true)
	canvas.draw_arc(sun, size, 0, TAU, 96, Color("ff8b1d", alpha), 11, true)
	canvas.draw_arc(sun, size, 0, TAU, 96, Color("fffbc4", alpha), 4, true)
	for index in 6:
		var start := index * TAU / 6.0 - elapsed * 1.75
		canvas.draw_arc(sun, size * 1.64, start, start + 0.87, 24, Color("ffce73", 0.75 * alpha), 1.7, true)
	flare(canvas, sun, Vector2(445, 0), 5, Color("ffc949", alpha))
	var burst := smoothstep(final_time - 0.12, final_time, elapsed)
	glow(canvas, sun, Vector2.ONE * size * 2.7, Color("fff7ad", alpha * burst))

func _draw_crater(canvas: CanvasItem, base: Vector2, radius: float, fade: float, final: bool) -> void:
	var spread := 1.0 - 0.8 * pow(fade, 5)
	var height := (430.0 if final else 84.0) * smoothstep(0, 0.78, fade)
	glow(canvas, base + Vector2.UP * height * 0.33, Vector2(radius * 1.7, height), Color("ff421c", fade))
	for index in 9:
		var offset := (index - 4) / 4.0
		var foot := base + Vector2(offset * radius * spread * 0.58, 0)
		var peak := Vector2(offset * radius * 0.85, -height * (1.0 - absf(offset) * 0.69) * (0.8 + 0.2 * cos(index * 3.1)))
		shard(canvas, foot, peak, radius * 0.22 * fade, Color("ff5a14", fade))
		shard(canvas, foot, peak * 0.9, radius * 0.115 * fade, Color("ffeb64", fade))
		shard(canvas, foot, peak * 0.75, radius * 0.05 * fade, Color(Color.WHITE, fade))
		var ember := foot + peak * 0.83 + Vector2(offset, -0.5) * (1.0 - fade) * radius
		shard(canvas, ember, peak.normalized() * 29, 4 * fade, Color("ffcd61", fade))
	if final:
		for index in 3:
			var size := Vector2(radius, 39) * (0.65 + index * 0.15) * spread
			var center := base + Vector2.UP * (1.0 - fade) * (275 + index * 185)
			canvas.draw_texture_rect(RING, Rect2(center - size, size * 2), false, Color("ffe974", fade))

func render_backlight(canvas: CanvasItem) -> void:
	for burst in bursts:
		if burst.kind == "meteor":
			_draw_crater(canvas, burst.pos, burst.radius, burst.life / burst.total, burst.final)
			continue
		if burst.kind == "supernova":
			_draw_nova(canvas, burst.pos, burst.radius, burst.life / burst.total)
			continue
		if burst.kind != "contact" or burst.radius < 40.0:
			continue
		var at: Vector2 = burst.pos
		var fade: float = burst.life / burst.total
		var size: float = burst.radius * (4.8 - 1.8 * fade)
		glow(canvas, at, Vector2(2.3, 1.7) * size, Color("101336", fade * 0.94))
		glow(canvas, at, Vector2(1.4, 1.0) * size, Color(ACCENTS[burst.move], fade * 0.88))
		for index in 17:
			var ray := Vector2.from_angle(burst.angle + index * TAU / 17.0 + sin(index * 4.1) * 0.13)
			var length := size * (0.55 + 0.38 * cos(index * 2.25))
			var color := Color.WHITE if index % 3 == 0 else Color(burst.color)
			shard(canvas, at + ray * size * 0.53, ray * length, 4.8 * fade, Color(color, fade * fade * 0.83))

func render(canvas: CanvasItem) -> void:
	for streak in trails:
		var fade: float = streak.life / streak.total
		var points: PackedVector2Array = streak.shape
		var color: Color = streak.color
		if not streak.sweep:
			var reach := points[1] - points[2]
			var width := points[2].distance_to(points[3]) * fade
			shard(canvas, points[2], reach, width, Color(color, fade))
			shard(canvas, points[2], reach * 0.94, width * 0.32, Color(Color.WHITE, fade))
			glow(canvas, points[2] + reach * 0.24, Vector2(reach.length() * 0.72, width * 2.6), Color(color, fade * 0.46))
			continue
		var inner := Color(color, fade * 0.015)
		var outer := Color(color, fade * 0.84)
		var colors := PackedColorArray([inner, outer, outer, inner])
		for corner in [1, 2]:
			if absf((points[corner] - points[0]).cross(points[corner + 1] - points[0])) > 0.01:
				canvas.draw_polygon(PackedVector2Array([points[0], points[corner], points[corner + 1]]), PackedColorArray([colors[0], colors[corner], colors[corner + 1]]))
		var echo_start := points[0].lerp(points[1], 1.18)
		var echo_end := points[3].lerp(points[2], 1.18)
		canvas.draw_line(echo_start, echo_end, Color(color.lightened(0.48), fade * 0.83), 1.7, true)
		canvas.draw_line(points[0].lerp(points[1], 0.74), points[3].lerp(points[2], 0.74), Color(color, fade), 2.2, true)
		glow(canvas, points[2], Vector2.ONE * 33, Color(color, fade * 0.28))
		canvas.draw_line(points[1], points[2], Color(color, fade * 0.3), 17.0 * fade, true)
		canvas.draw_line(points[1], points[2], Color(color, fade * 0.95), 7.5 * fade, true)
		canvas.draw_line(points[1], points[2], Color(Color.WHITE, fade), 3.1 * fade, true)
	for burst in bursts:
		var fade: float = burst.life / burst.total
		var r: float = burst.radius * (1.55 - fade)
		var at: Vector2 = burst.pos
		var color: Color = burst.color
		if burst.kind == "dust":
			canvas.draw_texture_rect(SMOKE, Rect2(at - Vector2(r, r * 0.50), Vector2(r * 2, r * 0.79)), false, Color(color, fade * 0.26))
			continue
		if burst.kind in ["supernova", "meteor"]:
			var radius: float = burst.radius * (1.0 - pow(fade, 6) * 0.86)
			var size := Vector2(radius, radius * 0.15)
			canvas.draw_texture_rect(RING, Rect2(at - size, size * 2), false, Color(color, fade))
			flare(canvas, at, Vector2(radius * 1.24, 0), 12 * fade, Color(color, fade))
			for side in [-1, 1]:
				var front := at + Vector2(side * radius, 0)
				glow(canvas, front, Vector2(85, 43), Color(color, fade))
				flare(canvas, front, Vector2(55, 0), 3, Color(Color.WHITE, fade))
			continue
		if burst.kind == "contact":
			_draw_contact(canvas, at, burst.angle, burst.radius, color, fade, burst.move)
			continue
		if burst.kind == "landing":
			var width: float = burst.radius * (1.0 - 0.69 * fade * fade)
			var size := Vector2(width, width * 0.14)
			canvas.draw_texture_rect(RING, Rect2(at - size, size * 2), false, Color(color, fade * 0.84))
			flare(canvas, at, Vector2(width * 1.3, 0), 5.0 * fade, Color(color, fade))
			continue
		canvas.draw_arc(at, r, burst.angle - 0.95, burst.angle + 1.27, 24, Color(color, fade * 0.80), 2.0, true)
		canvas.draw_arc(at, r * 0.79, burst.angle + 2.65, burst.angle + 3.70, 18, Color(color, fade * 0.49), 1.5, true)
		var core_size: float = 21.0 * fade + burst.radius * 0.62
		canvas.draw_texture_rect(LIGHT, Rect2(at - Vector2.ONE * core_size, Vector2.ONE * core_size * 2), false, Color(color, fade * 0.51))
		canvas.draw_circle(at, 2.0 + fade * 3.7, Color(1.0, 0.96, 0.81, fade), true, -1.0, true)
	for spark in sparks:
		var at: Vector2 = spark.pos
		var fade: float = spark.life / spark.total
		var tail: Vector2 = at - spark.vel * (0.012 + fade * 0.034)
		if not spark.contact:
			canvas.draw_line(tail, at, Color(spark.color, fade * 0.32), spark.width + 3.0, true)
			canvas.draw_line(tail.lerp(at, 0.38), at, Color(spark.color.lightened(0.52), fade), spark.width, true)
			continue
		tail = at - spark.vel * minf(spark.total - spark.life, 0.012 + fade * 0.046)
		if at.distance_squared_to(tail) < 1.0:
			continue
		shard(canvas, at, tail - at, spark.width * 1.6 * fade, Color(spark.color, fade))
		if spark.glint:
			glow(canvas, at, Vector2.ONE * 17, Color(spark.color, fade))
			flare(canvas, at, Vector2(13, 0), 1.7, Color(Color.WHITE, fade))
			flare(canvas, at, Vector2(0, 9), 1.4, Color(Color.WHITE, fade))
		else:
			canvas.draw_circle(at, spark.width * fade, Color(spark.color.lightened(0.64), fade), true, -1.0, true)

static func flare(canvas: CanvasItem, at: Vector2, reach: Vector2, width: float, color: Color) -> void:
	if width < 0.1 or color.a <= 0.01:
		return
	var edge := reach.orthogonal().normalized() * width
	var clear := Color(color, 0.0)
	var colors := PackedColorArray([color, color, clear])
	canvas.draw_polygon(PackedVector2Array([at + edge, at - edge, at + reach]), colors)
	canvas.draw_polygon(PackedVector2Array([at - edge, at + edge, at - reach]), colors)

func _draw_contact(canvas: CanvasItem, at: Vector2, angle: float, radius: float, color: Color, fade: float, move: int) -> void:
	var accent: Color = ACCENTS[move]
	var axis := Vector2.from_angle(angle)
	var flash := smoothstep(0.24, 0.94, fade)
	var travel := 1.0 - fade * fade
	var ring := radius * (0.64 + 1.55 * travel)
	glow(canvas, at, Vector2.ONE * radius * 2.3, Color(accent, flash * 0.94))
	for index in 3:
		var start := angle + index * TAU / 3.0 + travel * 0.85 - 0.85
		var end := start + 1.65 * fade
		canvas.draw_arc(at, ring, start, end, 22, Color(accent, fade * 0.72), 6.0 * fade, true)
		canvas.draw_arc(at, ring, start, end, 22, Color(color.lightened(0.55), fade), 2.2 * fade, true)
		if radius >= 40.0:
			canvas.draw_arc(at, ring * 1.18, start - 0.5, end - 0.5, 22, Color(color, fade), 1.6, true)
	var count := 14 if radius >= 40.0 else 9
	for index in count:
		var ray := axis.rotated(index * TAU / count + 0.22 * sin(index * 7.1))
		var length := radius * (1.75 + 0.85 * cos(index * 2.34))
		var tip := ray * length * (0.95 + travel * 0.45)
		var root := at + tip * travel * 0.77
		var spike := tip * (1.0 - travel * 0.77)
		shard(canvas, root, spike, radius * 0.18 * fade, Color(accent, fade))
		shard(canvas, root, spike * 0.85, radius * 0.08 * fade, Color(color.lightened(0.62), fade))
	if move == Moves.CROSS:
		for slant in [-1, 1]:
			var cut := Vector2(axis.x, slant * 0.78).normalized() * radius * (2.36 + travel * 1.28)
			var tint := Color("17dcff" if slant < 0 else "d359ff", fade)
			flare(canvas, at, cut, 20.0 * fade, tint)
			flare(canvas, at, cut * 1.12, 6.5 * fade, Color(Color.WHITE, fade))
			flare(canvas, at + cut.orthogonal().normalized() * 12, cut * 0.86, 1.5, Color(Color.WHITE, fade))
	else:
		var reach := radius * (4.3 if move == Moves.DASH else 2.35)
		flare(canvas, at, axis * reach, radius * 0.36 * fade, Color(color, flash))
		flare(canvas, at, axis * reach, radius * 0.14 * fade, Color(Color.WHITE, flash))
		flare(canvas, at, axis.orthogonal() * radius * 1.55, 4.0 * fade, Color(Color.WHITE, flash))
	glow(canvas, at, Vector2.ONE * radius * 1.14, Color(color, flash))
	glow(canvas, at, Vector2.ONE * radius * 0.87, Color(Color.WHITE, flash))
	flare(canvas, at, Vector2(radius * 1.95, 0), radius * 0.11, Color(Color.WHITE, flash))
	flare(canvas, at, Vector2(0, radius * 1.13), radius * 0.08, Color(Color.WHITE, flash))
