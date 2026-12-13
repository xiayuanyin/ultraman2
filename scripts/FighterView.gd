extends Node2D

const Rig = preload("res://scripts/FighterRig.gd")
const SIZE := Vector2i(1280, 720)
const ZOOM := 1.2

var stage := SubViewport.new()
var hero := Rig.new()
var monsters: Array = []
var camera := Camera3D.new()
var sun: DirectionalLight3D
var rim: DirectionalLight3D

func _ready() -> void:
	stage.size = SIZE
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage.msaa_3d = Viewport.MSAA_4X
	add_child(stage)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	set_zoom(ZOOM)
	camera.position.z = 16.0
	stage.add_child(camera)
	camera.make_current()
	var scene_light := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d0e5ff")
	environment.ambient_light_energy = 0.68
	scene_light.environment = environment
	stage.add_child(scene_light)
	sun = _light(Vector3(-32, -40, 0), Color("#fff1da"), 1.62)
	rim = _light(Vector3(-18, 139, -23), Color("#87d8ff"), 1.72)
	stage.add_child(hero)
	var picture := Sprite2D.new()
	picture.texture = stage.get_texture()
	picture.centered = false
	add_child(picture)

func _light(angle: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_color = color
	light.light_energy = energy
	stage.add_child(light)
	return light

func set_zoom(value: float) -> void:
	camera.size = SIZE.y / (Rig.PIXELS * value)

func load_hero(index: int) -> void:
	if hero.hero_kind == index:
		return
	stage.remove_child(hero)
	hero.queue_free()
	hero = Rig.new(-1, index)
	stage.add_child(hero)

func load_roster(enemies: Array, index: int, practice := false) -> void:
	if practice and monsters.size() == enemies.size():
		return
	for actor in monsters:
		stage.remove_child(actor)
		actor.queue_free()
	monsters.clear()
	for enemy in enemies:
		var actor := Rig.new(enemy.sprite_id, 0, practice)
		stage.add_child(actor)
		monsters.append(actor)
	sun.light_color = [Color("#fff0d9"), Color("#92caff"), Color("#ffd2a3")][index % 3]
	sun.light_energy = [1.55, 1.34, 1.45][index % 3]
	rim.light_energy = [1.58, 1.25, 1.42][index % 3]
	rim.light_color = [Color("#92e7ff"), Color("#cc83ff"), Color("#8bcfff")][index % 3]

func place(actor: Node3D, at: Vector2, facing: float, z: float) -> void:
	var point := (at - Vector2(SIZE) * 0.5) * (camera.size / SIZE.y)
	actor.position = Vector3(point.x, -point.y, z)
	# The model's two sides have matching armor. Mirror the combat pose in screen space.
	actor.scale.x = facing
