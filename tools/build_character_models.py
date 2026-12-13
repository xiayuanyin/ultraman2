import math
import os

import bpy
import bmesh
from mathutils import Matrix, Vector


PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODEL_DIR = os.path.join(PROJECT_ROOT, "assets", "models")
SOURCE_DIR = os.path.join(PROJECT_ROOT, "assets", "models_source")
BLEND_PATH = os.path.join(SOURCE_DIR, "character_models.blend")

GODOT_TO_BLENDER = Matrix(
    (
        (1.0, 0.0, 0.0, 0.0),
        (0.0, 0.0, -1.0, 0.0),
        (0.0, 1.0, 0.0, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    )
)

MONSTER_COLORS = [
    ("#246653", "#9fc759", "#efff53"),
    ("#23508a", "#39c9ce", "#81faff"),
    ("#661f32", "#da5830", "#ffc136"),
    ("#3e4855", "#e7ac53", "#20ffdc"),
    ("#392863", "#a295df", "#ff467c"),
]

MONSTER_SCENES = [
    ("Monster_Thorn", "thorn_monster.glb", 0),
    ("Monster_Tidefin", "tidefin_monster.glb", 1),
    ("Monster_Bastion", "bastion_monster.glb", 2),
    ("Monster_Relic", "relic_monster.glb", 3),
    ("Monster_Regent", "regent_monster.glb", 4),
]

JOINT_NAMES = [
    "pelvis",
    "torso",
    "head",
    "near_collar",
    "near_upper",
    "near_lower",
    "near_wrist",
    "near_blade",
    "near_thigh",
    "near_shin",
    "near_foot",
    "far_collar",
    "far_upper",
    "far_lower",
    "far_wrist",
    "far_blade",
    "far_thigh",
    "far_shin",
    "far_foot",
]


def godot_vector(x, y, z):
    return Vector((x, y, z))


def to_blender_vector(point):
    return Vector((point.x, -point.z, point.y))


def godot_matrix(position, basis):
    result = basis.to_4x4()
    result.translation = position
    return result


def blender_matrix(godot_transform):
    return GODOT_TO_BLENDER @ godot_transform @ GODOT_TO_BLENDER.inverted()


def basis_from_columns(x_axis, y_axis, z_axis):
    return Matrix(
        (
            (x_axis.x, y_axis.x, z_axis.x),
            (x_axis.y, y_axis.y, z_axis.y),
            (x_axis.z, y_axis.z, z_axis.z),
        )
    )


def segment_basis(start, end):
    up = (end - start).normalized()
    right = up.cross(godot_vector(0.0, 0.0, 1.0)).normalized()
    back = right.cross(up).normalized()
    return basis_from_columns(right, end - start, back)


def pose_frames(monster_kind=-1):
    if monster_kind < 0:
        p = [0.0, 0.0, -0.48, 0.32, 1.68, 0.43, 0.69, 1.91, -0.22, 0.56, 0.64, 0.0, 0.0, 0.04]
        heavy = False
        pelvis_y = 1.29
        shoulder_height = 0.65
        shoulder_depth = 0.30
    else:
        heavy = monster_kind in (2, 4)
        p = [0.0, 0.0, -0.10, 0.63, 1.32, 0.50, 0.54, 1.43, -0.37, 0.0, 0.0, 0.0, 0.0, 0.19 if heavy else 0.06]
        pelvis_y = 1.21
        shoulder_height = 0.58
        shoulder_depth = 0.53 if heavy else 0.34

    pelvis = godot_vector(p[0], pelvis_y - p[13], 0.0)
    chest = Matrix.Rotation(p[1], 3, "Z") @ Matrix.Rotation(p[2], 3, "Y")
    frames = {
        "pelvis": godot_matrix(pelvis, Matrix.Rotation(p[1] * 0.36, 3, "Z")),
        "torso": godot_matrix(pelvis + godot_vector(0.0, 0.10, 0.0), chest),
        "head": godot_matrix(pelvis + chest @ godot_vector(0.03, 0.79 if monster_kind >= 0 else 0.94, 0.0), Matrix.Rotation(-0.34 if monster_kind < 0 else 0.0, 3, "Y")),
    }

    hands = [godot_vector(p[3], p[4], p[5]), godot_vector(p[6], p[7], p[8])]
    for index in range(2):
        side = "near" if index == 0 else "far"
        z_sign = 1.0 if index == 0 else -1.0
        shoulder = pelvis + chest @ godot_vector(0.0, shoulder_height, z_sign * shoulder_depth)
        hand = hands[index]
        elbow = (shoulder + hand) * 0.5 + godot_vector(-0.13, -0.26 if monster_kind < 0 else -0.19, z_sign * 0.11)
        frames[side + "_collar"] = godot_matrix(shoulder, chest)
        frames[side + "_upper"] = godot_matrix(shoulder, segment_basis(shoulder, elbow))
        frames[side + "_lower"] = godot_matrix(elbow, segment_basis(elbow, hand))
        aim = godot_vector(math.cos(p[9 + index]), math.sin(p[9 + index]), 0.0)
        frames[side + "_wrist"] = godot_matrix(hand, segment_basis(hand, hand + aim))
        frames[side + "_blade"] = godot_matrix(hand, segment_basis(hand, hand + aim))

        step = 0.0
        foot = godot_vector((0.39 if heavy else 0.30) * z_sign + p[11 + index] + step * 0.34, 0.115, z_sign * (0.54 if heavy else 0.28))
        hip = pelvis + godot_vector(0.0, -0.04, foot.z * 0.6)
        knee = (hip + foot) * 0.5 + godot_vector(0.18 + p[13] * 0.5, 0.0, 0.0)
        frames[side + "_thigh"] = godot_matrix(hip, segment_basis(hip, knee))
        frames[side + "_shin"] = godot_matrix(knee, segment_basis(knee, foot))
        frames[side + "_foot"] = godot_matrix(foot, Matrix.Identity(3))

    return frames


def make_material(name, hex_color, metallic=0.18, roughness=0.36, emission=0.0):
    srgb = [int(hex_color[index:index + 2], 16) / 255.0 for index in (1, 3, 5)]
    color = tuple(value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4 for value in srgb)
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    principled = material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*color, 1.0)
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Roughness"].default_value = roughness
    if emission > 0.0:
        if "Emission Color" in principled.inputs:
            principled.inputs["Emission Color"].default_value = (*color, 1.0)
            principled.inputs["Emission Strength"].default_value = emission
        else:
            principled.inputs["Emission"].default_value = (*color, 1.0)
    return material


def add_joint_groups(scene, frames):
    groups = {}
    for name in JOINT_NAMES:
        group = bpy.data.objects.new("joint__" + name, None)
        group.empty_display_type = "PLAIN_AXES"
        group.empty_display_size = 0.10
        scene.collection.objects.link(group)
        group.matrix_world = blender_matrix(frames[name])
        groups[name] = group
    return groups


def build_mesh(name, joint, vertices, faces, material, groups, location=(0.0, 0.0, 0.0), smooth=False):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata([to_blender_vector(Vector(vertex)) for vertex in vertices], [], faces)
    mesh.validate(verbose=False)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    if smooth:
        for polygon in mesh.polygons:
            polygon.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = to_blender_vector(Vector(location))
    obj.parent = groups[joint]
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.data.materials.append(material)
    return obj


def add_sphere(name, joint, location, radii, material, groups, segments=12, rings=8):
    radii = Vector(radii)
    vertices = [godot_vector(0.0, radii.y, 0.0)]
    for ring in range(1, rings):
        latitude = math.pi * 0.5 - math.pi * ring / rings
        for segment in range(segments):
            longitude = math.tau * segment / segments
            point = godot_vector(
                math.cos(latitude) * math.cos(longitude) * radii.x,
                math.sin(latitude) * radii.y,
                math.cos(latitude) * math.sin(longitude) * radii.z,
            )
            vertices.append(point)
    bottom_index = len(vertices)
    vertices.append(godot_vector(0.0, -radii.y, 0.0))
    faces = []
    for segment in range(segments):
        faces.append((0, 1 + segment, 1 + (segment + 1) % segments))
    for ring in range(rings - 2):
        start = 1 + ring * segments
        next_start = start + segments
        for segment in range(segments):
            next_segment = (segment + 1) % segments
            faces.append((start + segment, next_start + segment, next_start + next_segment, start + next_segment))
    last_ring = 1 + (rings - 2) * segments
    for segment in range(segments):
        faces.append((last_ring + segment, bottom_index, last_ring + (segment + 1) % segments))
    return build_mesh(name, joint, vertices, faces, material, groups, location, smooth=True)


def shell(name, joint, sections, material, groups, sides=12):
    vertices = []
    faces = []
    for height, center, radius, depth in sections:
        for index in range(sides):
            turn = math.tau * index / sides
            vertices.append((center + radius * math.cos(turn), height, depth * math.sin(turn)))
    for row in range(len(sections) - 1):
        for index in range(sides):
            start = row * sides + index
            end = row * sides + (index + 1) % sides
            faces.append((start, end, end + sides, start + sides))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    return build_mesh(name, joint, vertices, faces, material, groups)


def facet(name, joint, outline, depth, rise, material, groups):
    count = len(outline)
    center_x = sum(point[0] for point in outline) / count
    center_y = sum(point[1] for point in outline) / count
    vertices = [(point[0], point[1], depth) for point in outline]
    vertices.extend([(center_x, center_y, depth + rise), (center_x, center_y, depth - rise)])
    faces = []
    for index in range(count):
        following = (index + 1) % count
        faces.extend([(index, following, count), (following, index, count + 1)])
    return build_mesh(name, joint, vertices, faces, material, groups)


def build_zero(scene):
    groups = add_joint_groups(scene, pose_frames())
    silver = make_material("HeroSilver", "#c3c8d0", 0.41, 0.39)
    trim = make_material("HeroTrim", "#e4e7eb", 0.43, 0.32)
    steel = make_material("HeroSteel", "#677486", 0.56, 0.36)
    graphite = make_material("HeroGraphite", "#161927", 0.14, 0.46)
    red = make_material("HeroRed", "#c31826", 0.06, 0.54)
    blue = make_material("HeroBlue", "#164a94", 0.10, 0.52)
    blade = make_material("HeroBlade", "#46eaff", 0.0, 0.24, 1.35)
    gold = make_material("HeroGold", "#ffda69", 0.08, 0.23, 0.78)
    green = make_material("HeroEmerald", "#17e989", 0.12, 0.19, 0.66)
    core = make_material("HeroCore", "#0798ee", 0.18, 0.19, 1.5)

    def loft(name, joint, rows, material):
        count = len(rows[0])
        vertices = [point for row in rows for point in row]
        faces = [tuple(reversed(range(count))), tuple(range(len(vertices) - count, len(vertices)))]
        for start in range(0, len(vertices) - count, count):
            for index in range(count):
                first = start + index
                second = start + (index + 1) % count
                faces.append((first, second, second + count, first + count))
        build_mesh(name, joint, vertices, faces, material, groups, smooth=True)

    angles = [math.tau * index / 36 for index in range(36)]

    def suit(name, joint, sections, material, sweep=None):
        rows = []
        for height, center, radius, depth in sections:
            row = []
            for angle in angles:
                level = height + (sweep(angle, height) if sweep else 0)
                row.append((center + radius * math.cos(angle), level, depth * math.sin(angle)))
            rows.append(row)
        loft(name, joint, rows, material)
        return sections

    def oval(name, joint, center, size, material):
        add_sphere(name, joint, center, size, material, groups, 24, 14)

    def ridge(name, joint, path, material, direction):
        rows = []
        for forward, height, lateral, width, thickness in path:
            row = []
            for index in range(12):
                angle = math.tau * index / 12
                broad = width * math.cos(angle)
                raised = thickness * math.sin(angle)
                if direction == 'side':
                    row.append((forward, height + broad, lateral + raised))
                elif direction == 'front':
                    row.append((forward + raised, height + broad, lateral))
                else:
                    row.append((forward + raised, height, lateral + broad))
            rows.append(row)
        loft(name, joint, rows, material)

    suit("Cowl", "head", [(-0.143, 0.083, 0.042, 0.039), (-0.134, 0.076, 0.07, 0.063), (-0.111, 0.046, 0.111, 0.086),
         (-0.081, 0.018, 0.149, 0.107), (-0.045, 0.003, 0.168, 0.129), (0.002, -0.004, 0.175, 0.14), (0.056, -0.009, 0.181, 0.151),
         (0.113, -0.012, 0.171, 0.148), (0.161, -0.016, 0.149, 0.13), (0.196, -0.021, 0.115, 0.105), (0.222, -0.022, 0.067, 0.063), (0.232, -0.023, 0.014, 0.014)], silver)
    suit("Nape", "torso", [(0.58, 0, 0.118, 0.128), (0.666, 0.004, 0.102, 0.103), (0.73, 0.009, 0.092, 0.094), (0.842, 0.016, 0.10, 0.101)], blue)
    ridge("Median crest", "head", [(0.163, 0.105, 0, 0.008, 0.012), (0.148, 0.141, 0, 0.029, 0.022), (0.124, 0.17, 0, 0.039, 0.025),
          (0.087, 0.199, 0, 0.042, 0.023), (0.039, 0.218, 0, 0.039, 0.02), (-0.013, 0.232, 0, 0.036, 0.015), (-0.07, 0.239, 0, 0.02, 0.009),
          (-0.128, 0.246, 0, 0.003, 0.002)], silver, 'side')
    ridge("Nose bridge", "head", [(0.159, -0.055, 0, 0.021, 0.01), (0.172, -0.031, 0, 0.029, 0.014), (0.18, -0.002, 0, 0.02, 0.017),
          (0.18, 0.038, 0, 0.012, 0.014), (0.17, 0.081, 0, 0.018, 0.014), (0.155, 0.115, 0, 0.024, 0.018), (0.14, 0.144, 0, 0.018, 0.012)], silver, 'vertical')
    oval("Beam housing", "head", (0.154, 0.137, 0), (0.023, 0.03, 0.024), steel)
    oval("Beam lamp", "head", (0.167, 0.137, 0), (0.014, 0.023, 0.017), green)
    for side in (-1, 1):
        crest = [(-0.259, 0.31, 0.164, 0.002, 0.001), (-0.23, 0.286, 0.16, 0.009, 0.006), (-0.191, 0.26, 0.151, 0.017, 0.011),
                 (-0.142, 0.234, 0.136, 0.03, 0.017), (-0.084, 0.217, 0.123, 0.041, 0.02), (-0.021, 0.207, 0.113, 0.045, 0.022),
                 (0.037, 0.19, 0.098, 0.042, 0.022), (0.089, 0.159, 0.08, 0.037, 0.021), (0.131, 0.12, 0.054, 0.024, 0.017), (0.16, 0.084, 0.032, 0.004, 0.004)]
        ridge("Zero Slugger", "head", [(forward, height, side*depth, width, thick) for forward, height, depth, width, thick in crest], silver, 'side')
        ridge("Crest flute", "head", [(forward, height-0.006, side*(depth+thick*0.97), width*0.26, thick*0.14)
              for forward, height, depth, width, thick in crest[1:-1]], blue, 'side')
        oval("Ear recess", "head", (-0.058, 0.023, side*0.136), (0.052, 0.064, 0.019), steel)
        oval("Ear disc", "head", (-0.058, 0.023, side*0.149), (0.043, 0.055, 0.014), silver)
        for offset in (-0.018, 0, 0.018):
            oval("Ear vent", "head", (-0.057+offset, 0.021, side*0.162), (0.0035, 0.027-abs(offset)*0.42, 0.0025), graphite)
        eye = [(0.14, 0.026, 0.002), (0.18, 0.025, 0.008), (0.23, 0.025, 0.014), (0.33, 0.027, 0.02), (0.47, 0.032, 0.025),
               (0.61, 0.039, 0.029), (0.75, 0.047, 0.032), (0.87, 0.057, 0.031), (0.96, 0.067, 0.028), (1.04, 0.078, 0.022),
               (1.10, 0.09, 0.015), (1.14, 0.099, 0.009), (1.18, 0.112, 0.002)]
        for name, material, offset, border, rise in [("Eye surround", silver, 0.004, 0.016, 0.014),
                ("Lens seal", graphite, 0.012, 0.007, 0.01), ("Amber lens", gold, 0.017, 0, 0.012)]:
            rows = []
            for turn, center, radius in eye:
                row = []
                for index in range(20):
                    angle = math.tau * index / 20
                    level = center + (radius+border)*math.cos(angle)
                    bulge = offset + rise*math.sin(angle)*min(1, (radius+border)/0.026) - 0.72*(level-0.05)**2
                    row.append((-0.008+(0.18+bulge)*math.cos(turn), level, side*(0.147+bulge)*math.sin(turn)))
                rows.append(row)
            loft(name, "head", rows, material)
        ridge("Brow", "head", [(-0.01+(0.185+radius*0.16)*math.cos(turn), center+radius+0.013,
              side*(0.152+radius*0.17)*math.sin(turn), 0.003+radius*0.31, 0.006+radius*0.2) for turn, center, radius in eye], trim, 'front')
        ridge("Cheekbone", "head", [(0.167, -0.027, side*0.02, 0.003, 0.005), (0.15, -0.017, side*0.061, 0.011, 0.012),
              (0.119, -0.01, side*0.098, 0.012, 0.012), (0.079, 0.002, side*0.123, 0.012, 0.011), (0.011, 0.071, side*0.144, 0.003, 0.004)], trim, 'side')
        ridge("Jaw recess", "head", [(0.141, -0.124, side*0.042, 0.002, 0.002), (0.153, -0.097, side*0.051, 0.008, 0.005),
              (0.151, -0.072, side*0.061, 0.009, 0.006), (0.149, -0.054, side*0.068, 0.004, 0.003)], steel, 'vertical')
        ridge("Mandible", "head", [(0.128, -0.12, side*0.034, 0.006, 0.008), (0.106, -0.103, side*0.064, 0.011, 0.009),
              (0.072, -0.083, side*0.098, 0.011, 0.009), (0.021, -0.055, side*0.121, 0.009, 0.008), (-0.013, -0.012, side*0.139, 0.002, 0.003)], steel, 'side')
    for name, material, elevation, thickness, depth in [("Mouth inset", graphite, -0.069, 0.007, 0.17),
            ("Upper lip", silver, -0.06, 0.006, 0.172), ("Lower lip", silver, -0.078, 0.006, 0.167)]:
        ridge(name, "head", [(depth-0.017*abs(step)**1.7, elevation+0.002*abs(step)-0.003*step**4,
              0.049*step, thickness*(1-0.78*abs(step)**3), 0.008) for step in [index/8 for index in range(-8, 9)]], material, 'front')
    ridge("Chin", "head", [(0.111, -0.141, 0, 0.02, 0.006), (0.128, -0.129, 0, 0.039, 0.017), (0.143, -0.101, 0, 0.049, 0.022),
          (0.15, -0.084, 0, 0.05, 0.019), (0.15, -0.074, 0, 0.04, 0.012)], silver, 'vertical')

    def chevron(angle, height):
        return abs(math.sin(angle))**1.35 * min(0.091, max(0, 0.53-height)*0.39, max(0, height-0.03)*0.61)

    suit("Pelvis", "pelvis", [(-0.17, 0, 0.061, 0.094), (-0.126, 0, 0.129, 0.194), (-0.054, -0.009, 0.175, 0.255),
         (0.028, -0.008, 0.183, 0.249), (0.089, 0, 0.168, 0.222), (0.137, 0, 0.149, 0.2)], red)
    abdomen = suit("Abdomen", "torso", [(-0.093, 0, 0.133, 0.18), (-0.058, 0, 0.157, 0.202), (0.013, 0, 0.163, 0.216), (0.066, 0.002, 0.157, 0.208),
         (0.11, 0.003, 0.157, 0.21), (0.15, 0.004, 0.164, 0.219), (0.18, 0.005, 0.17, 0.229), (0.205, 0.006, 0.179, 0.243)], red, chevron)
    suit("Chest", "torso", [(0.202, 0.006, 0.179, 0.243), (0.267, 0.007, 0.193, 0.259), (0.355, 0.008, 0.202, 0.277), (0.43, 0.01, 0.208, 0.299),
         (0.501, 0.007, 0.211, 0.316), (0.549, 0, 0.196, 0.323), (0.596, -0.004, 0.164, 0.29), (0.637, 0, 0.13, 0.216), (0.665, 0, 0.115, 0.138)], blue, chevron)
    for side in (-1, 1):
        for band in range(3):
            rows = []
            for index in range(33):
                turn = index*math.pi/32
                outward, front = math.sin(turn), math.cos(turn)
                depth = 0.003 + (0.344-0.03*band)*outward
                level = 0.374 + 0.069*band + (0.182-0.023*band)*max(0, (outward-0.53)/0.47)**1.2 + 0.019*(1-front)
                forward = (0.211-0.004*band)*front + 0.007
                row = []
                for sample in range(16):
                    angle = math.tau*sample/16
                    width = 0.042*math.copysign(abs(math.cos(angle))**0.5, math.cos(angle))
                    bevel = 0.029*math.copysign(abs(math.sin(angle))**0.5, math.sin(angle))
                    row.append((forward+front*bevel, level+width+0.48*outward*bevel, side*(depth+outward*bevel)))
                rows.append(row)
            loft("Protector", "torso", rows, silver)
            for start in (2, 18):
                for name, material, width, lift in [("Plate edge", trim, 0.021, 0.005), ("Plate recess", steel, 0.012, 0.006)]:
                    inset = []
                    for index in range(start, start+13):
                        turn = index*math.pi/32
                        forward, level, depth = rows[index][4]
                        span = width * (0.22 if index in (start, start+12) else 1)
                        inset.append([(forward+math.cos(turn)*(lift+0.004*math.sin(angle)), level+span*math.cos(angle),
                                       depth+side*math.sin(turn)*(lift+0.004*math.sin(angle))) for angle in angles[::3]])
                    loft(name, "torso", inset, material)
    ridge("Sternum", "torso", [(0.207, 0.249, 0, 0.002, 0.003), (0.22, 0.336, 0, 0.076, 0.028), (0.229, 0.4, 0, 0.081, 0.028),
          (0.23, 0.49, 0, 0.06, 0.026), (0.215, 0.55, 0, 0.048, 0.014)], silver, 'vertical')
    oval("Timer mount", "torso", (0.229, 0.467, 0), (0.038, 0.082, 0.067), steel)
    oval("Timer rim", "torso", (0.242, 0.467, 0), (0.033, 0.076, 0.062), trim)
    oval("Timer seal", "torso", (0.252, 0.467, 0), (0.028, 0.063, 0.049), graphite)
    oval("Color timer", "torso", (0.263, 0.467, 0), (0.026, 0.055, 0.042), core)

    def stripe(joint, sections, side, widths, material=silver, lift=0.003):
        rows = []
        for (height, center, radius, depth), (turn, width) in zip(sections, widths, strict=True):
            row = []
            for angle in angles:
                bearing = turn + width*math.cos(angle)
                offset = lift + 0.003*math.sin(angle)
                level = height + chevron(math.pi/2-bearing, height) if joint == "torso" else height
                row.append((center+(radius+offset)*math.sin(bearing), level, side*(depth+offset)*math.cos(bearing)))
            rows.append(row)
        loft("Suit stripe", joint, rows, material)

    for prefix, side in (("near_", 1), ("far_", -1)):
        collar, upper, lower, wrist, thigh, shin, foot = [prefix + label for label in ("collar", "upper", "lower", "wrist", "thigh", "shin", "foot")]
        stripe("torso", abdomen[1:], side, [(0.13, 0.05), (0.24, 0.41), (0.25, 0.58), (0.32, 0.71), (0.41, 0.82), (0.46, 0.94), (0.46, 1.11)], blue)
        stripe("torso", abdomen[1:], side, [(0.62, 0.01), (0.69, 0.1), (0.76, 0.1), (0.89, 0.12), (1.01, 0.11), (1.09, 0.1), (1.21, 0.014)], silver, 0.007)
        stripe("torso", abdomen[1:], side, [(1.45, 0.008), (1.31, 0.078), (1.15, 0.104), (0.91, 0.13), (0.65, 0.12), (0.44, 0.1), (0.15, 0.04)], silver, 0.008)
        oval("Deltoid", collar, (0, -0.02, 0), (0.136, 0.122, 0.121), blue)
        biceps = suit("Upper arm", upper, [(-0.19, 0, 0.074, 0.073), (0.02, 0, 0.109, 0.107), (0.27, 0.002, 0.116, 0.11),
             (0.52, -0.008, 0.103, 0.098), (0.76, -0.006, 0.086, 0.082), (0.98, 0, 0.074, 0.073), (1.08, 0, 0.062, 0.06)], blue)
        oval("Elbow", lower, (0, 0, 0), (0.081, 0.157, 0.083), blue)
        forearm = suit("Forearm", lower, [(-0.06, 0, 0.065, 0.066), (0.092, 0.002, 0.083, 0.083), (0.234, 0.006, 0.093, 0.089),
             (0.41, 0.004, 0.088, 0.084), (0.65, 0.002, 0.07, 0.071), (0.802, 0, 0.062, 0.063)], blue)
        suit("Glove cuff", lower, [(0.73, 0, 0.068, 0.069), (0.75, 0, 0.071, 0.072), (0.798, 0, 0.069, 0.07), (0.95, 0, 0.06, 0.059), (1.07, 0, 0.061, 0.06)], blue)
        if side == 1:
            suit("Bracelet", lower, [(0.694, 0, 0.068, 0.067), (0.72, 0, 0.08, 0.08), (0.839, 0, 0.075, 0.076), (0.871, 0, 0.063, 0.063)], silver)
            oval("Bracelet bezel", lower, (0, 0.763, 0.075), (0.052, 0.108, 0.017), steel)
            oval("Bracelet gem", lower, (0, 0.763, 0.087), (0.035, 0.077, 0.012), blade)
        suit("Glove", wrist, [(-0.032, 0, 0.056, 0.055), (0.01, 0, 0.063, 0.062), (0.052, -0.006, 0.082, 0.072), (0.103, -0.009, 0.081, 0.072), (0.13, 0, 0.057, 0.057)], blue)
        for index in range(4):
            oval("Knuckle", wrist, (-0.023, 0.12-0.006*index, side*(0.057-0.037*index)), (0.052, 0.042, 0.022), blue)
        oval("Thumb", wrist, (0.036, 0.077, side*0.046), (0.035, 0.054, 0.035), blue)
        facet("Energy edge", prefix + "blade", [(-0.055, 0.115), (-0.071, 0.42), (0, 0.89), (0.066, 0.34), (0.049, 0.115)], 0, 0.044, blade, groups)
        quad = suit("Thigh", thigh, [(-0.13, 0, 0.091, 0.088), (0.012, 0, 0.139, 0.123), (0.17, 0, 0.152, 0.14), (0.34, -0.005, 0.146, 0.133),
             (0.58, -0.008, 0.127, 0.112), (0.8, -0.007, 0.102, 0.096), (0.99, 0, 0.088, 0.086), (1.07, 0, 0.075, 0.073)], red)
        knee = suit("Knee", shin, [(-0.135, 0, 0.051, 0.05), (-0.082, 0, 0.081, 0.078), (-0.036, 0, 0.091, 0.086),
                    (0, 0, 0.101, 0.094), (0.044, 0, 0.09, 0.084), (0.096, 0, 0.074, 0.07)], red)
        stripe(shin, knee, side, [(-0.42, 0.52), (-0.41, 0.64), (-0.4, 0.69), (-0.38, 0.7), (-0.35, 0.72), (-0.29, 0.72)], blue)
        calf = suit("Calf", shin, [(-0.035, 0, 0.086, 0.084), (0.119, 0.004, 0.09, 0.086), (0.268, 0.018, 0.115, 0.104), (0.39, 0.022, 0.111, 0.1),
             (0.61, 0.011, 0.086, 0.08), (0.813, 0.002, 0.066, 0.066), (1.043, 0, 0.069, 0.069)], red)
        stripe(upper, biceps[1:6], side, [(0.03, 0.71), (0.06, 0.76), (0.02, 0.59), (-0.08, 0.33), (-0.17, 0.02)])
        stripe(upper, biceps[1:6], side, [(-1.75, 0.02), (-1.91, 0.62), (-1.96, 0.78), (-2.01, 0.83), (-2.08, 0.66)], red)
        stripe(lower, forearm[:5], side, [(2.15, 0.58), (2.06, 0.75), (2.01, 0.65), (1.97, 0.48), (1.86, 0.012)], red)
        stripe(thigh, quad[1:], side, [(-1.02, 0.24), (-0.99, 0.27), (-0.91, 0.28), (-0.78, 0.34), (-0.52, 0.57), (-0.39, 0.73), (-0.36, 0.53)], blue)
        stripe(thigh, quad[1:7], side, [(-0.69, 0.11), (-0.61, 0.15), (-0.49, 0.16), (-0.29, 0.17), (0.19, 0.17), (0.47, 0.01)], silver, 0.006)
        stripe(shin, calf, side, [(-0.39, 0.7), (-0.26, 0.73), (-0.02, 0.65), (0.24, 0.53), (0.61, 0.39), (0.88, 0.22), (1.23, 0.01)], blue)
        suit("Boot", foot, [(-0.103, 0.074, 0.173, 0.08), (-0.085, 0.074, 0.177, 0.083), (-0.056, 0.068, 0.168, 0.082),
             (-0.032, 0.045, 0.14, 0.079), (0.004, 0.011, 0.095, 0.074), (0.052, -0.004, 0.074, 0.07), (0.082, 0, 0.059, 0.056)], red)
        suit("Sole", foot, [(-0.115, 0.074, 0.17, 0.079), (-0.109, 0.074, 0.177, 0.082), (-0.097, 0.074, 0.178, 0.083)], graphite)


def build_monster(scene, kind):
    groups = add_joint_groups(scene, pose_frames(kind))
    hide_color, plate_color, light_color = MONSTER_COLORS[kind]
    hide = make_material("HitHide", hide_color, 0.06, 0.65)
    plate = make_material("HitPlate", plate_color, 0.27, 0.35)
    dark = make_material("MonsterDark", "#191e33", 0.12, 0.53)
    glow = make_material("MonsterGlow", light_color, 0.0, 0.32, 1.45)
    ivory = make_material("Horn tips", "#ffe1ad" if kind in (0, 2, 3) else "#c8f5ff", 0.13, 0.38)
    heavy = kind in (2, 4)
    width = 0.62 if kind == 4 else (0.56 if heavy else 0.39)
    size = 1.32 if kind == 4 else (1.19 if heavy else 1.0)
    muzzle = [0.67, 0.71, 0.69, 0.54, 0.62][kind]

    shell("Haunches", "pelvis", [(-0.24, -0.07, 0.18, width * 0.57), (-0.06, -0.06, 0.36, width * 0.91), (0.16, -0.03, 0.34, width * 0.85)], hide, groups)
    shell("Hunched back", "torso", [(-0.16, -0.05, 0.29, width * 0.72), (0.1, -0.08, 0.39 * size, width * 0.92), (0.41, -0.08, 0.46 * size, width), (0.63, -0.105, 0.4 * size, width * 0.9), (0.77, -0.04, 0.25, width * 0.65)], hide, groups)
    shell("Throat armor", "torso", [(0.06, 0.21, 0.121, width * 0.53), (0.28, 0.24, 0.195, width * 0.71), (0.52, 0.205, 0.21, width * 0.66), (0.66, 0.15, 0.12, width * 0.41)], plate, groups, 8)
    shell("Skull", "head", [(-0.16, 0.17, 0.22, width * 0.51), (-0.02, 0.14, 0.38, width * 0.78), (0.18, 0.115, 0.438, width * 0.89), (0.33, 0.06, 0.35, width * 0.74), (0.42, 0.015, 0.215, width * 0.48)], hide, groups)
    shell("Lower jaw", "head", [(-0.195, 0.32, 0.187, 0.145), (-0.123, 0.345, muzzle - 0.38, 0.229), (-0.058, 0.346, muzzle - 0.366, 0.239)], plate, groups, 8)
    shell("Mouth", "head", [(-0.106, 0.39, muzzle - 0.444, 0.222), (0.042, 0.39, muzzle - 0.423, 0.242)], dark, groups, 8)
    shell("Snout", "head", [(-0.012, 0.39, muzzle - 0.415, 0.247), (0.07, 0.395, muzzle - 0.395, 0.257), (0.173, 0.352, muzzle - 0.411, 0.194)], hide, groups, 10)
    for side in (-1, 1):
        depth = side * width
        facet("Brow", "head", [(-0.17, 0.342), (0.167, 0.407), (0.491, 0.21), (0.417, 0.139), (0.07, 0.214)], depth * 0.72, 0.114, plate, groups)
        facet("Eye socket", "head", [(0.055, 0.263), (0.34, 0.208), (0.496, 0.149), (0.394, 0.057), (0.221, 0.068)], depth * 0.829, 0.062, dark, groups)
        facet("Eye", "head", [(0.15, 0.218), (0.421, 0.15), (0.356, 0.104), (0.254, 0.111)], depth * 0.96, 0.034, glow, groups)
        facet("Fang", "head", [(muzzle - 0.185, 0.041), (muzzle - 0.065, 0.012), (muzzle - 0.136, -0.129)], side * 0.207, 0.054, ivory, groups)
        facet("Cheek scale", "head", [(-0.225, 0.207), (0.081, 0.155), (0.22, 0.002), (0.113, -0.101), (-0.081, -0.057)], depth * 0.817, 0.099, plate, groups)
        facet("Flank", "torso", [(-0.45, 0.41), (0.03, 0.428), (0.242, 0.208), (-0.09, 0.03), (-0.399, 0.108)], depth * 0.807, 0.132, dark, groups)
        for row in range(1 if kind in (0, 4) else 2):
            level = 0.17 + row * 0.15
            facet("Rib scale", "torso", [(-0.39, level + 0.074), (-0.091, level + 0.046), (0.103, level - 0.043), (-0.241, level - 0.047)], depth * 0.956, 0.074, plate, groups)

    for prefix, side in (("near_", 1), ("far_", -1)):
        collar, upper, lower, wrist, thigh, shin, foot = [prefix + label for label in ("collar", "upper", "lower", "wrist", "thigh", "shin", "foot")]
        add_sphere("Shoulder muscle", collar, (-0.06, 0, 0), (0.232 * size, 0.194 * size, 0.216 * size), hide, groups)
        facet("Shoulder mantle", collar, [(-0.358, 0.055), (-0.21, 0.223), (0.077, 0.181), (0.224, 0.005), (0.112, -0.143), (-0.169, -0.168)], side * 0.147 * size, 0.142, plate, groups)
        facet("Shoulder marking", collar, [(-0.246, 0.082), (-0.069, 0.116), (0.102, 0.034), (-0.113, 0.017)], side * 0.29 * size, 0.032, glow, groups)
        shell("Upper arm", upper, [(-0.03, 0, 0.161, 0.169), (0.44, 0, 0.193 * size, 0.183 * size), (0.97, 0, 0.154, 0.155), (1.08, 0, 0.12, 0.134)], hide, groups, 10)
        shell("Forearm shield", lower, [(-0.16, 0, 0.142, 0.146), (0.16, 0, 0.211 * size, 0.207 * size), (0.41, 0, 0.21 * size, 0.203 * size), (0.92, 0, 0.143, 0.148), (1.09, 0, 0.123, 0.123)], plate, groups, 8)
        facet("Bracer marking", lower, [(-0.188, 0.195), (-0.035, 0.072), (0.13, 0.377), (0.012, 0.792)], side * 0.178 * size, 0.073, hide, groups)
        shell("Palm", wrist, [(-0.119, 0, 0.119, 0.136), (0.033, 0, 0.174 * size, 0.173 * size), (0.163, 0, 0.161 * size, 0.151 * size), (0.217, 0, 0.106, 0.109)], hide, groups, 8)
        for digit in (-1, 0, 1):
            base = digit * 0.102
            facet("Hook claw", wrist, [(base - 0.054, 0.144), (base + 0.045, 0.117), (base + 0.052, 0.25), (base - 0.009, 0.372 - abs(digit)*0.04), (base - 0.024, 0.255)], side*(0.1 - abs(digit)*0.025), 0.072, ivory, groups)
        shell("Thigh", thigh, [(-0.13, 0, 0.165, 0.172), (0.28, 0, 0.239 * size, 0.234 * size), (0.81, 0, 0.185, 0.179), (1.06, 0, 0.153, 0.157)], hide, groups, 10)
        facet("Haunch scale", thigh, [(-0.174, 0.2), (0.013, 0.125), (0.207, 0.304), (0.117, 0.601), (-0.083, 0.457)], side * 0.202 * size, 0.077, hide, groups)
        add_sphere("Knee joint", shin, (0, 0, 0), (0.17, 0.344, 0.172), dark, groups)
        shell("Shank", shin, [(-0.12, 0, 0.155, 0.156), (0.21, 0, 0.2 * size, 0.196 * size), (0.63, 0.028, 0.172, 0.177), (1.06, 0, 0.151, 0.15)], dark, groups, 8)
        facet("Knee scale", shin, [(-0.212, 0.012), (-0.051, -0.178), (0.163, 0.068), (0.149, 0.36), (-0.063, 0.734), (-0.214, 0.408)], side * 0.135 * size, 0.112, plate, groups)
        shell("Foot", foot, [(-0.114, 0.046, 0.292 * size, 0.214 * size), (-0.017, 0.058, 0.284 * size, 0.228 * size), (0.114, -0.015, 0.168, 0.164)], hide, groups, 10)
        for toe in (-1, 0, 1):
            reach = (0.467 - 0.053 * abs(toe))*size
            facet("Toe talon", foot, [(0.159, -0.105), (0.151, 0.056), (0.316, 0.022), (reach, -0.101)], toe * 0.132, 0.099, ivory, groups)

    if kind == 0:
        for index in range(3):
            height = 0.76 - index * 0.29
            root = -0.24 if index == 0 else -0.415
            facet("Thorn", "torso", [(root + 0.183, height - 0.079), (root + 0.083, height + 0.148), (root - 0.46 + index * 0.064, height + 0.34 - index * 0.04), (root - 0.078, height - 0.036)], 0, 0.154, plate, groups)
        facet("Crown thorn", "head", [(-0.187, 0.241), (-0.41, 0.681), (0.052, 0.401), (0.224, 0.283)], 0, 0.176, plate, groups)
        for prefix in ("near_", "far_"):
            facet("Elbow thorn", prefix + "lower", [(-0.14, 0.35), (-0.28, -0.34), (0.09, 0.02), (0.13, 0.34)], 0, 0.16, plate, groups)
        facet("Nose thorn", "head", [(0.432, 0.133), (0.651, 0.341), (0.595, 0.103)], 0, 0.105, ivory, groups)
    elif kind == 1:
        facet("Sail", "head", [(-0.291, 0.201), (-0.543, 0.699), (-0.123, 0.603), (0.318, 0.294)], 0, 0.126, plate, groups)
        for side in (-1, 1):
            for index in range(3):
                level = 0.268 - index * 0.145
                facet("Gill fan", "head", [(0.058, level), (-0.614 + index * 0.07, level + 0.181 - index * 0.079), (-0.262, level - 0.084), (-0.057, level - 0.1)], side * 0.286, 0.077, plate, groups)
        facet("Dorsal fin", "torso", [(-0.29, 0.75), (-0.853, 0.855), (-0.646, 0.464), (-0.389, 0.094)], 0, 0.168, plate, groups)
    elif kind == 2:
        facet("Ram horn", "head", [(0.277, 0.26), (0.484, 0.468), (0.612, 0.787), (0.669, 0.42), (0.554, 0.213), (0.441, 0.151)], 0, 0.208, ivory, groups)
        for index in range(3):
            level = 0.518 - index * 0.243
            facet("Lava slab", "torso", [(-0.27, level + 0.16), (-0.611, level + 0.241), (-0.826, level + 0.152), (-0.744, level - 0.053), (-0.406, level - 0.132)], 0, 0.353, plate, groups)
        for prefix, side in (("near_", 1), ("far_", -1)):
            facet("Crag", prefix + "collar", [(-0.44, -0.112), (-0.552, 0.237), (-0.312, 0.372), (0.032, 0.183), (0.19, -0.083)], side * 0.183, 0.189, hide, groups)
            facet("Fissure", prefix + "collar", [(-0.413, 0.231), (-0.177, 0.128), (-0.028, -0.036), (-0.26, 0.057)], side * 0.334, 0.039, glow, groups)
    elif kind == 3:
        for side in (-1, 1):
            facet("Gold headdress", "head", [(-0.466, -0.091), (-0.396, 0.537), (-0.074, 0.684), (0.261, 0.362), (0.047, 0.165), (-0.064, -0.118)], side * 0.293, 0.103, plate, groups)
            facet("Obsidian inlay", "head", [(-0.381, 0.008), (-0.33, 0.468), (-0.103, 0.579), (-0.218, 0.192)], side * 0.374, 0.046, dark, groups)
            facet("Rune", "head", [(-0.313, 0.191), (-0.281, 0.416), (-0.188, 0.48), (-0.23, 0.301)], side * 0.415, 0.016, glow, groups)
            facet("Mask", "head", [(0.407, 0.203), (0.571, 0.122), (0.534, -0.137), (0.401, -0.183), (0.304, 0.027)], side * 0.257, 0.077, plate, groups)
    else:
        for side in (-1, 1):
            facet("Royal crest", "head", [(-0.209, 0.181), (-0.518, 0.519), (-0.621, 0.878), (-0.297, 0.607), (0.144, 0.32)], side * 0.256, 0.139, plate, groups)
            facet("Crest fire", "head", [(-0.468, 0.659), (-0.263, 0.494), (-0.083, 0.315), (-0.339, 0.457)], side * 0.351, 0.037, glow, groups)
        for prefix in ("near_", "far_"):
            shell("Royal mantle", prefix + "collar", [(-0.13, -0.03, 0.32, 0.26), (0.05, -0.08, 0.39, 0.33),
                  (0.22, -0.14, 0.31, 0.29), (0.31, -0.2, 0.14, 0.19)], plate, groups, 12)
            shell("Heel guard", prefix + "foot", [(-0.115, 0, 0.41, 0.29), (-0.05, 0, 0.43, 0.31),
                  (0.09, -0.07, 0.28, 0.23)], dark, groups, 12)
        facet("Crown", "head", [(-0.149, 0.367), (0.038, 0.813), (0.198, 0.329)], 0, 0.152, ivory, groups)
        for index in range(3):
            level = 0.57 - index * 0.238
            facet("Wing scale", "torso", [(-0.259, level + 0.178), (-0.527, level + 0.316), (-1.004 + index * 0.079, level + 0.583 - index * 0.134), (-0.698, level - 0.023), (-0.402, level - 0.161)], 0, 0.212, plate, groups)


def new_model_scene(name, build_fn):
    scene = bpy.data.scenes.new(name)
    bpy.context.window.scene = scene
    build_fn(scene)
    return scene


def export_scene(scene, filename):
    bpy.context.window.scene = scene
    bpy.ops.object.select_all(action="DESELECT")
    for obj in scene.objects:
        obj.select_set(True)
    if scene.objects:
        bpy.context.view_layer.objects.active = scene.objects[0]
    filepath = os.path.join(MODEL_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        use_active_scene=True,
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )
    print("Exported", filepath)


def main():
    os.makedirs(MODEL_DIR, exist_ok=True)
    os.makedirs(SOURCE_DIR, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scenes = []
    scenes.append((new_model_scene("Zero", build_zero), "zero.glb"))
    for scene_name, filename, kind in MONSTER_SCENES:
        scene = new_model_scene(scene_name, lambda active_scene, monster_kind=kind: build_monster(active_scene, monster_kind))
        scenes.append((scene, filename))

    bpy.context.window.scene = scenes[0][0]
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    print("Saved Blender source", BLEND_PATH)
    for scene, filename in scenes:
        export_scene(scene, filename)


if __name__ == "__main__":
    main()
