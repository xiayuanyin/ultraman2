extends Skeleton3D

const Moves = preload("res://scripts/Moves.gd")
const FIST_LENGTH := 0.18
const PIXELS := 64.0
const HERO_MODELS := [
	"res://assets/models/zero.glb",
	"res://assets/models/star_gate/H1.glb",
	"res://assets/models/star_gate/H2.glb",
	"res://assets/models/star_gate/H3.glb",
	"res://assets/models/star_gate/H4.glb",
]
const MONSTER_MODELS := [
	"res://assets/models/thorn_monster.glb",
	"res://assets/models/tidefin_monster.glb",
	"res://assets/models/bastion_monster.glb",
	"res://assets/models/relic_monster.glb",
	"res://assets/models/regent_monster.glb",
	"res://assets/models/star_gate/N01.glb",
	"res://assets/models/star_gate/N02.glb",
	"res://assets/models/star_gate/N03.glb",
	"res://assets/models/star_gate/N04.glb",
	"res://assets/models/star_gate/N05.glb",
	"res://assets/models/star_gate/N06.glb",
	"res://assets/models/star_gate/N07.glb",
	"res://assets/models/star_gate/N08.glb",
	"res://assets/models/star_gate/N09.glb",
	"res://assets/models/star_gate/N10.glb",
	"res://assets/models/star_gate/N11.glb",
	"res://assets/models/star_gate/N12.glb",
]

# pelvis shift, torso lean, torso twist, near wrist x/y/z, far wrist x/y/z,
# near blade angle, far blade angle, front/rear foot shifts, crouch.
const GUARD := [0.0, 0.0, -0.10, 0.50, 1.80, 0.50, 0.63, 1.94, -0.37, 0.0, 0.0, 0.0, 0.0, 0.0]
const HERO_GUARD := [0.0, 0.0, -0.48, 0.32, 1.68, 0.43, 0.69, 1.91, -0.22, 0.56, 0.64, 0.0, 0.0, 0.0]
const WINDUPS := [
	[-0.09, 0.12, -0.42, 0.23, 1.83, 0.57, 0.47, 1.98, -0.32, 0.0, 0.0, 0.0, 0.0, 0.02],
	[-0.15, 0.19, 0.64, 0.60, 1.94, 0.46, -0.63, 1.77, -0.42, 0.0, 0.0, 0.0, 0.0, 0.06],
	[-0.10, -0.12, -0.54, -0.42, 0.99, 0.56, 0.53, 1.61, -0.38, -2.05, 0.0, 0.0, 0.0, 0.24],
	[-0.18, 0.17, 0.39, -0.49, 2.13, 0.55, -0.22, 1.16, -0.51, 2.55, -2.7, 0.20, 0.0, 0.15],
	[-0.06, 0.13, -0.24, -0.23, 2.48, 0.48, 0.56, 1.95, -0.30, 2.0, 0.0, 0.10, -0.12, 0.16],
	[-0.13, 0.19, -0.30, 0.23, 1.69, 0.55, 0.45, 1.87, -0.32, 0.0, 0.0, 0.15, -0.08, 0.14],
	[-0.12, 0.08, 0.0, 0.30, 2.04, 0.42, 0.34, 2.03, -0.34, 0.0, 0.0, 0.0, 0.0, 0.19],
	[-0.16, 0.15, -1.14, -0.66, 1.43, 0.56, 0.42, 2.23, -0.34, -2.82, 1.62, 0.08, -0.16, 0.26],
]
const CONTACTS := [
	[0.09, -0.19, -0.38, 1.20, 1.87, 0.33, 0.48, 1.84, -0.45, 0.02, 0.0, 0.0, 0.0, 0.01],
	[0.16, -0.24, 0.61, 0.31, 1.75, 0.46, 1.23, 1.85, 0.13, 0.0, -0.06, 0.0, 0.0, 0.07],
	[0.11, -0.16, 0.15, 0.92, 1.46, 0.37, 0.18, 1.90, -0.49, 0.84, 0.0, 0.15, 0.0, 0.08],
	[0.26, -0.34, -0.34, 1.06, 1.64, 0.34, 0.93, 1.92, -0.25, 0.28, -0.38, 0.30, 0.0, 0.15],
	[0.16, -0.33, -0.20, 0.91, 1.17, 0.39, 0.26, 1.98, -0.49, -0.80, 0.0, 0.12, -0.18, 0.11],
	[0.19, -0.32, -0.28, 1.25, 1.79, 0.38, 0.42, 1.75, -0.43, 0.04, 0.0, 0.21, -0.27, 0.09],
	[0.0, -0.14, 0.0, 0.99, 1.13, 0.47, -0.72, 1.19, -0.45, 0.0, 0.0, 0.0, 0.0, 0.21],
	[0.08, -0.14, 0.32, 1.19, 1.58, 0.41, -0.98, 1.69, -0.34, 0.15, 3.29, 0.18, -0.1, 0.16],
]
const FOLLOW := [
	[0.03, -0.10, -0.22, 0.94, 1.83, 0.45, 0.57, 1.89, -0.37, 0.08, 0.0, 0.0, 0.0, 0.0],
	[0.13, -0.24, 0.82, 0.26, 1.76, 0.48, 0.98, 1.85, 0.49, 0.0, -0.10, 0.0, 0.0, 0.05],
	[0.09, 0.02, 0.37, 0.69, 2.56, 0.46, 0.48, 1.38, -0.38, 1.5, 0.0, 0.15, 0.0, 0.0],
	[0.23, -0.37, -0.61, 0.85, 1.35, 0.68, 0.87, 1.10, -0.37, -0.9, -1.32, 0.30, 0.0, 0.17],
	[0.12, -0.32, -0.46, 0.68, 0.97, 0.59, 0.34, 1.52, -0.45, -1.35, 0.0, 0.12, -0.18, 0.14],
	[0.17, -0.32, -0.28, 1.07, 1.75, 0.42, 0.5, 1.77, -0.36, 0.04, 0.0, 0.21, -0.27, 0.10],
	[0.0, -0.13, 0.0, 1.03, 1.10, 0.46, -0.78, 1.10, -0.42, 0.0, 0.0, 0.0, 0.0, 0.21],
	[0.13, -0.1, 1.27, 0.25, 2.26, 0.42, -0.59, 1.04, -0.44, 1.9, 4.53, 0.22, -0.03, 0.05],
]
const SUMMON := [-0.08, 0.12, -0.22, 0.43, 2.83, 0.35, -0.57, 2.67, -0.26, 1.26, 1.92, 0.11, -0.10, 0.0]
const SLAM := [0.12, -0.32, -0.41, 0.97, 0.92, 0.38, -0.65, 1.44, -0.36, -0.76, 3.55, 0.26, -0.12, 0.38]

var variant: int
var hero_kind: int
var heavy: bool
var practice: bool
var blade_near: Node3D
var blade_far: Node3D
var chest_core: StandardMaterial3D
var hit_materials: Array[StandardMaterial3D] = []
var joints: Dictionary = {}
var model_joints: Dictionary = {}
var transforms: Array[Transform3D] = []
var tips: Array[PackedVector3Array] = []
var core := Vector3.ZERO
var shell_piece: Node3D
var armor_parts: Dictionary = {}
var drum_pips: Array[Node3D] = []
var step_distance := 0.0
var brake := 0.0
var dash_pose := false
var guard_raise := 0.0
var stomp := 0.0
var recoil := 0.0
var inlays: Array[MeshInstance3D] = []

func _ready() -> void:
	if variant == -1:
		_attach_model(HERO_MODELS[hero_kind], false)
		blade_near = model_joints.near_blade
		blade_far = model_joints.far_blade
		for joint in ["near_wrist", "pelvis"]:
			var gem := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radial_segments = 8
			mesh.rings = 4
			mesh.radius = 0.075
			mesh.height = 0.21
			gem.mesh = mesh
			gem.position = Vector3(0, 0.035, 0.08 if hero_kind == 0 else 0.16) if joint == "near_wrist" else Vector3(0, 0.07, 0.20 if hero_kind == 0 else 0.30)
			gem.material_override = StandardMaterial3D.new()
			gem.hide()
			model_joints[joint].add_child(gem)
			inlays.append(gem)
		zero_pose(-1, 0, 0.0, 0.0, false, 0.0, 0.0, 0.0)
	else:
		_attach_model(MONSTER_MODELS[variant], true)
		monster_pose(0.0, 0.0, false, 0.0, 0.0, -1, 1.0)
		for material in hit_materials:
			material.emission_energy_multiplier = 0.0

func equip(run) -> void:
	for i in 2:
		var id: String = run.lesser if i == 0 else run.ultimate
		var gem := inlays[i]
		var material := gem.material_override as StandardMaterial3D
		material.albedo_color = run.SKILLS[id].color
		material.emission_enabled = true
		material.emission = material.albedo_color
		var awake: bool = run.has(id + "X")
		material.emission_energy_multiplier = 1.25 if awake else 0.48
		gem.scale = Vector3(1, 1, 0.52) * (1.45 if awake else 0.88)
		gem.show()

func _init(kind: int = -1, selected_hero: int = 0, practice_model := false) -> void:
	variant = kind
	hero_kind = selected_hero
	practice = practice_model
	heavy = variant in [2, 4, 6, 8, 10, 12, 14, 16]
	_bone("pelvis")
	_bone("torso", "pelvis")
	_bone("head", "torso")
	for side in ["near", "far"]:
		_bone(side + "_collar", "torso")
		_bone(side + "_upper", side + "_collar")
		_bone(side + "_lower", side + "_upper")
		_bone(side + "_wrist", side + "_lower")
		_bone(side + "_blade", side + "_wrist")
		_bone(side + "_thigh", "pelvis")
		_bone(side + "_shin", side + "_thigh")
		_bone(side + "_foot", side + "_shin")

func _bone(label: String, parent := "") -> void:
	var index := add_bone(label)
	if parent != "":
		set_bone_parent(index, joints[parent].bone_idx)
	transforms.append(Transform3D.IDENTITY)
	var attachment := BoneAttachment3D.new()
	attachment.bone_idx = index
	attachment.name = label
	add_child(attachment)
	joints[label] = attachment

func _set_joint(label: String, at: Vector3, basis := Basis.IDENTITY) -> void:
	var index: int = joints[label].bone_idx
	var frame := Transform3D(basis, at)
	transforms[index] = frame
	if model_joints.has(label):
		model_joints[label].transform = frame
	var parent := get_bone_parent(index)
	if parent >= 0:
		frame = transforms[parent].affine_inverse() * frame
	set_bone_pose(index, frame)

func _segment(label: String, at: Vector3, end: Vector3) -> void:
	var up := (end - at).normalized()
	var right := up.cross(Vector3.BACK).normalized()
	_set_joint(label, at, Basis(right, up, right.cross(up)))
	if model_joints.has(label):
		model_joints[label].scale.y = at.distance_to(end)

func _attach_model(path: String, monster: bool) -> void:
	var model_scene := load(path) as PackedScene
	if model_scene == null:
		push_error("Unable to load fighter model: " + path)
		return
	var model_root := model_scene.instantiate()
	model_root.transform = Transform3D.IDENTITY
	add_child(model_root)
	model_joints.clear()
	var material_copies := {}
	_collect_model_nodes(model_root, monster, material_copies)

func _collect_model_nodes(node: Node, monster: bool, material_copies: Dictionary) -> void:
	if node is Node3D and node.name.begins_with("joint__"):
		var joint: String = node.name.trim_prefix("joint__")
		if joint.rsplit("_", true, 1)[-1].is_valid_int():
			joint = joint.left(joint.rfind("_"))
		model_joints[joint] = node
	if node is MeshInstance3D:
		if not monster and node.name.begins_with("ShellCharge"):
			shell_piece = node
		elif not monster and node.name.begins_with("DrumPip"):
			drum_pips.append(node)
		_localize_materials(node, monster, material_copies)
	if node is Node3D:
		for label in ["WindmillRotor", "BellPivot0", "BellPivot1", "ChestDoor", "Throat", "Bellows", "Sail", "FanTail", "WhaleJaw", "Wing boot", "Bud bell", "DrumFace"]:
			if node.name.begins_with(label):
				if not armor_parts.has(label):
					armor_parts[label] = []
				armor_parts[label].append(node)
				break
	for child in node.get_children():
		_collect_model_nodes(child, monster, material_copies)

func _localize_materials(part: MeshInstance3D, monster: bool, material_copies: Dictionary) -> void:
	if part.mesh == null:
		return
	for surface in part.mesh.get_surface_count():
		var source := part.get_surface_override_material(surface)
		if source == null:
			source = part.mesh.surface_get_material(surface)
		if not source is StandardMaterial3D:
			continue
		var far := String(part.get_parent().name).begins_with("joint__far_")
		var source_id: int = source.get_instance_id() * (-1 if far else 1)
		if not material_copies.has(source_id):
			var copy := source.duplicate() as StandardMaterial3D
			material_copies[source_id] = copy
			if far:
				copy.albedo_color = copy.albedo_color.darkened(0.18)
				copy.metallic_specular *= 0.55
			if practice:
				var value := copy.albedo_color.get_luminance()
				copy.albedo_color = Color(value, value, value)
				copy.emission = Color("cdd4db")
			var material_name := source.resource_name
			if monster and (material_name.begins_with("HitHide") or material_name.begins_with("HitPlate")):
				copy.emission_enabled = true
				copy.emission_energy_multiplier = 0.0
				hit_materials.append(copy)
			elif not monster and not far and material_name.begins_with("HeroCore"):
				chest_core = copy
		part.set_surface_override_material(surface, material_copies[source_id])

func set_hit_flash(color: Color, strength: float) -> void:
	for material in hit_materials:
		material.emission = color
		material.emission_energy_multiplier = strength * 0.42

func set_armor_piece(value: bool) -> void:
	if shell_piece:
		shell_piece.visible = value

func show_drum_pips(count: int) -> void:
	for pip in drum_pips:
		pip.visible = int(String(pip.name).substr(7, 1)) < count

func update_parts(double_jump: bool, drum: float) -> void:
	for wing in armor_parts.get("Wing boot", []):
		wing.rotation.z = -0.44 if double_jump else 0.34
		wing.scale.x = 1.14 if double_jump else 0.62
	for bud in armor_parts.get("Bud bell", []):
		bud.position.x = -0.37 + 0.05 * sin(step_distance * TAU / 112.0)
	for face in armor_parts.get("DrumFace", []):
		face.position.y = 0.281 - 0.072 * smoothstep(0.12, 0.26, drum) + 0.03 * sin(drum * 24.0)

func _between(a: Array, b: Array, weight: float) -> Array:
	var pose := []
	for i in a.size():
		pose.append(lerpf(a[i], b[i], weight))
	return pose

func zero_pose(move: int, frame: int, clock: float, stride: float, airborne: bool, charge: float, hurt: float, travel: float, meteor_duration := Moves.METEOR_DURATION, descent: float = Moves.METEOR_TIMES[-1], beam := false) -> void:
	var pose := HERO_GUARD.duplicate()
	if charge > 0:
		var elapsed := meteor_duration - charge
		pose = _between(HERO_GUARD, SUMMON, smoothstep(0, 0.34, elapsed))
		pose = _between(pose, SLAM, smoothstep(descent - 0.18, descent, elapsed))
		pose = _between(pose, HERO_GUARD, 1.0 - smoothstep(0, 0.32, charge))
		chest_core.emission_energy_multiplier = 1.5 + 3.0 * smoothstep(0, 0.35, elapsed) * smoothstep(0, 0.5, charge)
	else:
		chest_core.emission_energy_multiplier = 1.5 + hurt
	if move >= 0 and charge <= 0:
		var contact: int = Moves.ATTACKS[move].contact
		var total: int = Moves.ATTACKS[move].total
		if move == Moves.COMET:
			move = Moves.HOOK if Moves.far_punch(frame) else Moves.STRAIGHT
			total = Moves.COMET_INTERVAL if frame <= 2 * Moves.COMET_INTERVAL else total - 2 * Moves.COMET_INTERVAL
			frame = Moves.comet_frame(frame)
		var wind: int = maxi(2, contact - 3)
		if frame <= wind:
			pose = _between(HERO_GUARD, WINDUPS[move], smoothstep(0.0, wind, frame))
		elif frame <= contact:
			pose = _between(WINDUPS[move], CONTACTS[move], smoothstep(wind, contact, frame))
		elif frame <= contact + 3:
			pose = _between(CONTACTS[move], FOLLOW[move], smoothstep(contact, contact + 3, frame))
		else:
			pose = _between(FOLLOW[move], HERO_GUARD, smoothstep(contact + 3, total, frame))
		if move == Moves.HOOK and frame < contact:
			pose[0] += 0.085 * sin(PI * frame / contact)
		if move == Moves.STRAIGHT and frame < contact:
			pose[1] -= 0.11 * sin(PI * frame / contact)
		if not airborne and move <= Moves.CROSS:
			pose[12] -= travel / PIXELS * (1.0 - smoothstep(contact + 3, total, frame))
	elif charge <= 0:
		pose[13] = sin(clock * 5.0) * 0.025 + 0.04 + brake * 0.13 + recoil * 0.16
		var swing := sin(step_distance * TAU / 112.0) * absf(stride)
		pose[1] = -absf(stride) * 0.24 + hurt * 0.18
		pose[3] -= swing * 0.42
		pose[6] += swing * 0.42
		if dash_pose:
			pose = [0.14, -0.48, -0.17, -0.35, 1.46, 0.42, 0.98, 1.55, -0.23, -2.65, 0.15, 0.40, -0.49, 0.34]
		elif guard_raise > 0:
			pose = _between(pose, [0, 0.02, -0.12, 0.54, 1.93, 0.37, 0.59, 1.61, -0.26, 1.37, 1.0, 0.14, -0.15, 0.14], guard_raise)
		elif stomp > 0:
			pose[13] += stomp * 0.24
			pose[11] += stomp * 0.20
			pose[4] -= stomp * 0.56
	if beam:
		pose = [0.06, -0.18, -0.14, 1.03, 1.63, 0.30, 1.02, 1.53, 0.08, 0.0, 0.0, 0.22, -0.18, 0.07]
	var blades := move in [Moves.LIFT, Moves.CROSS, Moves.AIR, Moves.ORBIT]
	blade_near.visible = blades
	blade_far.visible = move in [Moves.CROSS, Moves.ORBIT]
	_pose(pose, stride if move < 0 and charge == 0 and not dash_pose else 0.0, airborne, false)

func monster_pose(clock: float, stride: float, airborne: bool, tell: float, reaction: float, move: int, away: float, compression := 0.0, pattern := "") -> void:
	var pose := GUARD.duplicate()
	pose[0] = away * reaction * (0.18 if heavy else 0.27)
	pose[1] = reaction * (0.34 if heavy else 0.66) * -away - tell * 0.35
	pose[2] = reaction * (0.84 if move == Moves.HOOK else 0.38) * away
	pose[3] = 0.63 + tell * 0.42 + reaction * away * 0.40
	pose[4] = 1.32 + tell * 0.41 - reaction * 0.20
	pose[6] = 0.54 + tell * 0.48
	pose[7] = 1.43 + tell * 0.43 + reaction * 0.30
	pose[13] = (0.19 if heavy else 0.06) + tell * 0.13 + compression * 0.21
	pose[4] -= compression * 0.26
	pose[7] -= compression * 0.16
	if variant < 5:
		if pattern == "melee":
			pose[3] = 0.63 + 0.45 * tell
			pose[4] = 1.32 + 0.25 * tell
		else:
			pose[3] -= 0.78 * tell
			pose[4] += 0.34 * tell
			pose[6] -= 0.42 * tell
			pose[1] += 0.50 * tell
			pose[2] -= 0.46 * tell
	elif variant == 5:
		pose[13] += tell * 0.24
		for fan in armor_parts.get("FanTail", []):
			fan.rotation.z = tell * 0.47
	elif variant == 6:
		pose[1] += tell * 0.26
		for jaw in armor_parts.get("WhaleJaw", []):
			jaw.rotation.z = -tell * 0.35
		for rib in armor_parts.get("Bellows", []):
			rib.scale.z = 1.0 + tell * 0.30
	elif variant == 7:
		for sail in armor_parts.get("Sail", []):
			sail.scale.y = 1.0 + tell * 0.23
	elif variant == 8:
		for rotor in armor_parts.get("WindmillRotor", []):
			rotor.rotation.z = sin(clock * 0.65) * 0.22 + tell * TAU
	elif variant == 9 and pattern == "lightning":
		pose[1] -= 0.30 * tell
	elif variant == 10:
		var wrist := 0 if pattern == "wave" else 1
		pose[4 + wrist * 3] += 0.83 * tell
		for bell in armor_parts.get("BellPivot%d" % wrist, []):
			bell.rotation.z = sin(clock * 24.0) * tell * 0.23
	elif variant == 11 and pattern == "mirror":
		pose[3] = 0.83
		pose[4] = 1.48
		pose[6] = 0.74
		pose[7] = 1.59
	elif variant == 12:
		pose[13] += tell * 0.32
	elif variant == 13:
		for pouch in armor_parts.get("Throat", []):
			pouch.scale = Vector3.ONE * (1.0 + tell * 0.34)
	elif variant == 14:
		pose[1] -= tell * 0.32
	elif variant == 15 and pattern in ["palm", "replay"]:
		pose[4] += tell * 0.77
	elif variant == 16:
		pose[4] += tell * (0.62 if pattern == "lightning" else 0.20)
		pose[7] += tell * (0.46 if pattern == "replay" else 0.12)
		for door in armor_parts.get("ChestDoor", []):
			door.position.y = 0.31 if pattern == "recovery" else -tell * 0.08
		pose[3] += 0.22
		pose[4] -= 0.35
	if move == Moves.STRAIGHT:
		pose[1] += reaction * (0.20 if heavy else 0.38) * away
		pose[13] += reaction * 0.09
	elif move == Moves.LIFT and airborne:
		pose[1] -= reaction * away * 0.16
		pose[4] += reaction * 0.38
	elif move in [Moves.CROSS, Moves.VORTEX, Moves.METEOR] and heavy:
		var plant := compression * smoothstep(0.0, 0.75, reaction)
		pose[1] += plant * away * 0.60
		pose[3] += plant * 0.70
		pose[4] -= plant * 0.65
		pose[9] -= plant * 0.56
		pose[12] += plant * away * 0.19
	_pose(pose, stride, airborne, true)

func _pose(p: Array, stride: float, airborne: bool, monster: bool) -> void:
	var pelvis := Vector3(p[0], (1.21 if monster else 1.29) - p[13], 0)
	var chest := Basis(Vector3.BACK, p[1]) * Basis(Vector3.UP, p[2])
	_set_joint("pelvis", pelvis, Basis(Vector3.BACK, p[1] * 0.36))
	_set_joint("torso", pelvis + Vector3(0, 0.10, 0), chest)
	var head := Basis(Vector3.BACK, p[1] * 0.62 - recoil * 0.26)
	if not monster:
		head *= Basis(Vector3.UP, -0.34)
	_set_joint("head", pelvis + chest * Vector3(0.03, 0.79 if monster else 0.94 - recoil * 0.11, 0), head)
	tips.clear()
	for i in 2:
		var side := "near" if i == 0 else "far"
		var z := 1.0 if i == 0 else -1.0
		var hand := Vector3(p[3 + i * 3], p[4 + i * 3], p[5 + i * 3])
		var shoulder_depth := (0.53 if heavy else 0.34) if monster else 0.30
		var shoulder := pelvis + chest * Vector3(0.0, 0.58 if monster else 0.65, z * shoulder_depth)
		var reach := hand - shoulder
		var bend := Vector3(-0.4, -1.0, z * 0.48).slide(reach.normalized()).normalized()
		var arm := 0.56 if monster else 0.53
		var elbow := (shoulder + hand) * 0.5 + bend * sqrt(maxf(0.004, arm * arm - reach.length_squared() * 0.25))
		_set_joint(side + "_collar", shoulder, chest)
		_segment(side + "_upper", shoulder, elbow)
		_segment(side + "_lower", elbow, hand)
		var aim := Vector3(cos(p[9 + i]), sin(p[9 + i]), 0)
		_segment(side + "_wrist", hand, hand + aim)
		_segment(side + "_blade", hand, hand + aim)
		tips.append(PackedVector3Array([hand, hand + aim * 0.89, hand + aim * FIST_LENGTH]))
		var foot := Vector3((0.39 if heavy else 0.30) * z + p[11 + i], 0.115, z * (0.54 if heavy else 0.28))
		if not airborne and absf(stride) > 0.01:
			var phase := fposmod(step_distance / 112.0 + i * 0.5, 1.0)
			# The support foot moves exactly opposite to the actor's ground travel.
			var offset := 28.0 - phase * 112.0
			if phase >= 0.5:
				offset = lerpf(-28.0, 28.0, smoothstep(0.5, 1.0, phase))
				foot.y += sin((phase - 0.5) * TAU) * 0.35
			foot.x = offset / PIXELS + 0.05 * z
		if airborne:
			foot.y += 0.28 if i == 0 else 0.49
			foot.x += 0.18 if i == 0 else -0.16
		var hip := pelvis + Vector3(0, -0.04, foot.z * 0.6)
		var shin := 0.58 if monster else 0.615
		var flexion := sqrt(maxf(0.012, shin * shin - hip.distance_squared_to(foot) * 0.25))
		var knee := (hip + foot) * 0.5 + Vector3.RIGHT.slide((foot - hip).normalized()).normalized() * flexion
		_segment(side + "_thigh", hip, knee)
		_segment(side + "_shin", knee, foot)
		_set_joint(side + "_foot", foot, Basis(Vector3.BACK, -0.24 if airborne else 0.0))
	core = transforms[joints.torso.bone_idx] * Vector3(0.263, 0.467, 0)

func screen_point(point: Vector3, facing: float) -> Vector2:
	return Vector2(point.x * facing, -point.y) * PIXELS
